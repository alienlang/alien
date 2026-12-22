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

#ifndef ALIEN_ML_HAVE_W3D_LEAVES
#error "ext/ml/rt_cuda_streams.h requires -DALIEN_ML_HAVE_W3D_LEAVES + rt_streams_leaves.o"
#endif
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

static CUresult rt_cuda_paged_attn_on_stream_free(RtState *st, CUstream stream);
static CUresult rt_cuda_paged_attn_on_stream_free(RtState *st, CUstream stream); /* rt_cuda_paged_attn.h */
static CUresult rt_cuda_kv_quant_on_stream_free(RtState *st, CUstream stream);

static inline void rt_streams_pack_slot(const RtSlot *s, RtStmSlotDesc *d) {
    if (!s) {
        memset(d, 0, sizeof(*d));
        return;
    }
    d->dev_ptr = (int64_t)(uint64_t)s->dev_ptr;
    d->numel = s->numel;
    d->nbytes = (int64_t)(uint64_t)s->nbytes;
    d->dtype = (int64_t)s->dtype;
    d->is_cuda = s->is_cuda ? 1 : 0;
    d->present = 1;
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

static bool rt_streams_sync_handle(RtState *st, CUstream s, char *errcode, char *errbuf, size_t errsz);

/* The stream pool alone, for the daemon-ordered bulk copy streams (rt_streams_ensure_copy); every other
 * stream feature goes through rt_streams_ensure. */
static RtCudaStreamsState *rt_streams_pool(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded) {
        if (errcode) strcpy(errcode, "ERR_NO_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA streams require --backend cuda");
        return NULL;
    }
    RtCudaStreamsState *ss = (RtCudaStreamsState *)st->streams_state;
    if (!ss) {
        if (!st->cu.is_capturing && !rt_streams_sync_handle(st, st->cu.stream, errcode, errbuf, errsz)) return NULL;
        ss = (RtCudaStreamsState *)calloc(1, sizeof(RtCudaStreamsState));
        if (!ss) {
            if (errcode) strcpy(errcode, "ERR_OOM");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "failed to allocate stream pool state");
            return NULL;
        }
        ss->default_stream = st->cu.stream;
        st->streams_state = ss;
    }
    if (!ss->syms_loaded && st->cu.dl_handle) {
        rt_streams_load_opt_sym(st->cu.dl_handle, "cuStreamCreateWithPriority", &ss->cuStreamCreateWithPriority);
        rt_streams_load_opt_sym(st->cu.dl_handle, "cuCtxGetStreamPriorityRange", &ss->cuCtxGetStreamPriorityRange);
        rt_streams_load_opt_sym(st->cu.dl_handle, "cuStreamWaitEvent", &ss->cuStreamWaitEvent);
        rt_streams_load_opt_sym(st->cu.dl_handle, "cuMemHostAlloc", &ss->cuMemHostAlloc);
        rt_streams_load_opt_sym(st->cu.dl_handle, "cuMemFreeHost", &ss->cuMemFreeHost);
        int lp = 0, gp = 0;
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

static bool rt_streams_ensure_comm(RtState *st, RtCudaStreamsState *ss, char *errcode, char *errbuf, size_t errsz) {
    if (ss->has_comm_stream && ss->comm_stream) return true;
    if (!rt_streams_create_raw(st, ss, ss->prio_greatest, &ss->comm_stream, errcode, errbuf, errsz)) return false;
    ss->has_comm_stream = true;
    return true;
}

static bool rt_streams_resolve(RtState *st, RtCudaStreamsState *ss, int sid,
                               CUstream *out_stream, char *errcode, char *errbuf, size_t errsz) {
    if (sid == 0) {
        *out_stream = ss->default_stream;
        return true;
    }
    if (sid == -2) {
        *out_stream = st->cu.stream;
        return true;
    }
    if (sid == -1) {
        if (!rt_streams_ensure_comm(st, ss, errcode, errbuf, errsz)) return false;
        if (!st->cu.is_capturing) {
            for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
                if (!ss->lanes[i].stream || ss->lanes[i].stream == ss->comm_stream) continue;
                if (!ss->cuStreamWaitEvent || !st->cu.cuEventRecord || (!ss->lane_join_ev[i] && !st->cu.cuEventCreate))
                    return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA_OP",
                                        "comm lane %d join unavailable: missing CUDA event/wait symbol", i);
                CUresult r = (!ss->lane_join_ev[i]) ? st->cu.cuEventCreate(&ss->lane_join_ev[i], 2u) : CUDA_SUCCESS;
                if (r != CUDA_SUCCESS) {
                    ss->lane_join_ev[i] = NULL;
                    return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA_OP",
                                        "cuEventCreate(lane_join_ev[%d]) failed: %d", i, (int)r);
                }
                if ((r = st->cu.cuEventRecord(ss->lane_join_ev[i], ss->lanes[i].stream)) != CUDA_SUCCESS)
                    return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA_OP",
                                        "cuEventRecord(lane_join_ev[%d]) failed: %d", i, (int)r);
                if ((r = ss->cuStreamWaitEvent(ss->comm_stream, ss->lane_join_ev[i], 0)) != CUDA_SUCCESS)
                    return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA_OP",
                                        "cuStreamWaitEvent(comm, lane_join_ev[%d]) failed: %d", i, (int)r);
            }
        }
        *out_stream = ss->comm_stream;
        return true;
    }
    if (sid >= 1 && sid < RT_MAX_STREAMS && ss->stream_used[sid] && ss->streams[sid]) {
        *out_stream = ss->streams[sid];
        return true;
    }
    return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid stream id: %d", sid);
}

static bool rt_streams_sync_handle(RtState *st, CUstream s, char *errcode, char *errbuf, size_t errsz) {
    if (!s) return true;
    CUresult r = st->cu.cuStreamSynchronize(s);
    if (r != CUDA_SUCCESS) {
        st->poisoned = true;
        if (errcode) strcpy(errcode, "ERR_SESSION_POISONED");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuStreamSynchronize failed: %d", r);
        return false;
    }
    if (st->cu.async_dma_pending && st->cu.async_dma_stream == s) {
        st->cu.async_dma_pending = false;
        st->cu.async_dma_stream = NULL;
    }
    st->cuda_syncs++;
    return true;
}

static bool rt_streams_ensure_lane(RtState *st, RtCudaStreamsState *ss, int pg_id, char *errcode, char *errbuf,
                                   size_t errsz);

/* Waits for the comm stream; only teardown may abort every group to make progress.
 * In an ordinary RPC, timeout leaves the work and communicator intact for a later retry. */
static bool rt_streams_wait_comm(RtState *st, bool teardown) {
    if (!st || !st->is_cuda || !st->cu.loaded) return true;
    if (st->poisoned) return false;
    RtCudaStreamsState *ss = st->streams_state ? (RtCudaStreamsState *)st->streams_state : NULL;
    bool has_ss_comm = (ss && ss->has_comm_stream && ss->comm_stream), has_pg_comm = false, has_nccl = false;
    int64_t timeout = 0;
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
        const RtDistGroup *pg = &g_dist_groups[i];
        if (!pg->active || rt_dist_group_foreign(i)) continue;
        if (pg->nccl_comm_stream) has_pg_comm = true;
        if (!pg->is_nccl || (!pg->nccl_comm && !pg->aborted)) continue;
        has_nccl = true;
        if (pg->timeout_ms > timeout) timeout = pg->timeout_ms;
    }
    if ((!has_ss_comm && !has_pg_comm) || !st->cu.cuStreamSynchronize) return true;
    rt_nccl_p2p_resolve(st);
    if (timeout <= 0) timeout = 5000;
    if (!g_nccl_p2p.cuStreamQuery || (!teardown && !has_nccl)) {
        if (has_ss_comm && !rt_streams_sync_handle(st, ss->comm_stream, NULL, NULL, 0)) return false;
        if (ss)
            for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i)
                if (ss->lanes[i].stream && ss->lanes[i].stream != ss->comm_stream &&
                    !rt_streams_sync_handle(st, ss->lanes[i].stream, NULL, NULL, 0))
                    return false;
        for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i)
            if (g_dist_groups[i].active && g_dist_groups[i].nccl_comm_stream && !rt_dist_group_foreign(i) &&
                !rt_streams_sync_handle(st, g_dist_groups[i].nccl_comm_stream, NULL, NULL, 0))
                return false;
        return true;
    }
    const char *ov = getenv("ALIEN_ML_NCCL_TIMEOUT_MS");
    if (ov && ov[0])
        timeout = stm_as_parse_timeout_ms((const uint8_t *)ov, (int64_t)strlen(ov), teardown ? 1 : 0, timeout);
    for (int phase = 0; phase < 2; ++phase) {
        int64_t max_wait = phase == 0 ? timeout : 10000, started = dist_now_ms();
        for (;;) {
            bool all_done = true;
            if (has_ss_comm) {
                CUresult q = g_nccl_p2p.cuStreamQuery(ss->comm_stream);
                if (q != CUDA_SUCCESS && q != RT_CUDA_ERROR_NOT_READY) { st->poisoned = true; return false; }
                if (q != CUDA_SUCCESS) all_done = false;
            }
            if (ss)
                for (int i = 0; all_done && i < RT_MAX_DIST_GROUPS; ++i) {
                    if (!ss->lanes[i].stream || ss->lanes[i].stream == ss->comm_stream) continue;
                    CUresult lq = g_nccl_p2p.cuStreamQuery(ss->lanes[i].stream);
                    if (lq != CUDA_SUCCESS && lq != RT_CUDA_ERROR_NOT_READY) {
                        st->poisoned = true;
                        return false;
                    }
                    if (lq != CUDA_SUCCESS) all_done = false;
                }
            for (int i = 0; all_done && i < RT_MAX_DIST_GROUPS; ++i) {
                if (!g_dist_groups[i].active || !g_dist_groups[i].nccl_comm_stream || rt_dist_group_foreign(i))
                    continue;
                CUresult pq = g_nccl_p2p.cuStreamQuery(g_dist_groups[i].nccl_comm_stream);
                if (pq != CUDA_SUCCESS && pq != RT_CUDA_ERROR_NOT_READY) {
                    st->poisoned = true;
                    return false;
                }
                if (pq != CUDA_SUCCESS) all_done = false;
            }
            if (all_done) return true;
            if (max_wait > 0 && dist_now_ms() - started >= max_wait) break;
            struct timespec sl = {0, 100000L};
            nanosleep(&sl, NULL);
        }
        if (!teardown) return false;
        if (phase == 0)
            for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i)
                if (g_dist_groups[i].active && g_dist_groups[i].is_nccl && !rt_dist_group_foreign(i))
                    rt_nccl_abort_comm(&g_dist_groups[i]);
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

/* Drains async collectives and copy streams before a group or session is destroyed. */
static void rt_cuda_streams_sync_comm(RtState *st) {
    if (!st || st->cu.is_capturing || st->cu.capture_stuck) return;
    (void)rt_streams_wait_comm(st, true);
    (void)rt_streams_sync_copy(st);
}

/* Drains every stream before a graph changes ownership of buffers. Check the bounded
 * NCCL stream first: the default or a user stream may depend on its events. */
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

static void rt_streams_rejoin_one(RtState *st, CUstream s, CUstream origin,
                                  CUresult (*wait_fn)(CUstream, CUevent, unsigned int)) {
    if (!s || s == origin || !st->cu.cap_rejoin_ev || !st->cu.cuEventRecord || !wait_fn) return;
    if (!st->cu.is_mock && st->cu.cuStreamGetCaptureInfo_v2) {
        int cap_st = 0;
        uint64_t cap_id = 0;
        if (st->cu.cuStreamGetCaptureInfo_v2(s, &cap_st, &cap_id, NULL, NULL, NULL) != CUDA_SUCCESS || cap_st != 1 ||
            (st->cu.cap_origin_id != 0 && cap_id != st->cu.cap_origin_id))
            return;
    }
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
    int nr = 0;
    raw[nr++] = st->cu.stream;
    if (ss) {
        raw[nr++] = ss->default_stream;
        for (int i = 1; i < RT_MAX_STREAMS; ++i)
            if (ss->stream_used[i]) raw[nr++] = ss->streams[i];
        if (ss->has_comm_stream) raw[nr++] = ss->comm_stream;
    }
    int n_other = (int)stm_as_dedup_streams((const uint8_t *)raw, (int64_t)((size_t)nr * sizeof(CUstream)),
                                            (uint8_t *)other, (int64_t)sizeof(other), (int64_t)(uintptr_t)origin);
    for (int i = 0; i < n_other; ++i)
        rt_streams_rejoin_one(st, other[i], origin, wait_fn);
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
    int nr = 0;
    raw[nr++] = origin;
    raw[nr++] = st->cu.stream;
    raw[nr++] = st->cu.aux_stream;
    raw[nr++] = st->cu.nvfp4_aux_stream;
    if (ss) {
        raw[nr++] = ss->default_stream;
        for (int i = 1; i < RT_MAX_STREAMS; ++i)
            if (ss->stream_used[i]) raw[nr++] = ss->streams[i];
        if (ss->has_comm_stream) raw[nr++] = ss->comm_stream;
        raw[nr++] = ss->h2d_stream;
        raw[nr++] = ss->d2h_stream;
        for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i)
            raw[nr++] = ss->lanes[i].stream;
        ss->active_sid = st->cu.cap_origin_sid;
    }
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
    if (ss->n_parked == ss->parked_cap) {
        if (ss->parked_cap > INT_MAX / 2) return false;
        int cap = ss->parked_cap ? ss->parked_cap * 2 : 64;
        CUdeviceptr *grown = (CUdeviceptr *)realloc(ss->parked, (size_t)cap * sizeof(*grown));
        if (!grown) return false;
        ss->parked = grown;
        ss->parked_cap = cap;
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
    RtCudaStreamsState *ss = st->streams_state ? (RtCudaStreamsState *)st->streams_state : NULL;
    bool busy = false;
    rt_nccl_p2p_resolve(st);
    CUresult (*qfn)(CUstream) = g_nccl_p2p.cuStreamQuery ? g_nccl_p2p.cuStreamQuery : st->cu.cuStreamSynchronize;
    if (ss && ss->has_comm_stream && ss->comm_stream) {
        CUresult q = qfn(ss->comm_stream);
        if (q == RT_CUDA_ERROR_NOT_READY)
            busy = true;
        else if (q != CUDA_SUCCESS) {
            st->poisoned = true;
            return;
        }
    }
    if (!busy && ss)
        for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
            if (!ss->lanes[i].stream || ss->lanes[i].stream == ss->comm_stream) continue;
            CUresult q = qfn(ss->lanes[i].stream);
            if (q == RT_CUDA_ERROR_NOT_READY) {
                busy = true;
                break;
            } else if (q != CUDA_SUCCESS) {
                st->poisoned = true;
                return;
            }
        }
    if (!busy && g_nccl_comm_stream_active > 0)
        for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
            if (!g_dist_groups[i].active || !g_dist_groups[i].nccl_comm_stream || rt_dist_group_foreign(i)) continue;
            CUresult q = qfn(g_dist_groups[i].nccl_comm_stream);
            if (q == RT_CUDA_ERROR_NOT_READY) {
                busy = true;
                break;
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
    if (st->cu.loaded) {
        bool cap_blk = st->cu.is_capturing || st->cu.capture_stuck, blas_unbound = false;
        if (ss->default_stream) {
            st->cu.stream = ss->default_stream;
            if (st->cublas.loaded && st->cublas.handle && st->cublas.cublasSetStream_v2)
                blas_unbound = rt_cublas_set_stream(st, st->cu.stream) != CUBLAS_STATUS_SUCCESS;
        }
        if (blas_unbound) {
            if (!cap_blk) (void)rt_dist_sync_comm_streams(st, true, false, NULL, NULL, 0);
            if (!st->poisoned && !cap_blk && st->cu.cuStreamSynchronize) {
                if (ss->has_comm_stream && ss->comm_stream &&
                    st->cu.cuStreamSynchronize(ss->comm_stream) != CUDA_SUCCESS)
                    st->poisoned = true;
                for (int i = 1; i < RT_MAX_STREAMS; ++i)
                    if (ss->stream_used[i] && ss->streams[i] &&
                        st->cu.cuStreamSynchronize(ss->streams[i]) != CUDA_SUCCESS)
                        st->poisoned = true;
                if (ss->default_stream && st->cu.cuStreamSynchronize(ss->default_stream) != CUDA_SUCCESS)
                    st->poisoned = true;
            }
            rt_cublas_shutdown(st);
        }
        for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
            if (ss->lanes[i].stream && ss->lanes[i].stream != ss->comm_stream)
                rt_streams_sync_destroy_one(st, &ss->lanes[i].stream);
            ss->lanes[i].stream = NULL;
            ss->lanes[i].seq = 0;
            rt_cuda_destroy_event_safe(st, &ss->lane_join_ev[i]);
        }
        rt_cuda_destroy_event_safe(st, &ss->range_pre_ev);
        rt_cuda_destroy_event_safe(st, &ss->range_post_ev);
        if (ss->has_comm_stream) {
            rt_streams_sync_destroy_one(st, &ss->comm_stream);
            ss->has_comm_stream = false;
        }
        for (int i = 1; i < RT_MAX_STREAMS; ++i)
            if (ss->stream_used[i]) {
                rt_streams_sync_destroy_one(st, &ss->streams[i]);
                ss->stream_used[i] = false;
            }
        rt_streams_sync_destroy_one(st, &ss->h2d_stream);
        rt_streams_sync_destroy_one(st, &ss->d2h_stream);
        rt_cuda_destroy_event_safe(st, &ss->h2d_done_ev);
        rt_cuda_destroy_event_safe(st, &ss->d2h_ready_ev);
        rt_cuda_destroy_event_safe(st, &ss->d2h_done_ev);
        rt_cuda_destroy_event_safe(st, &ss->comp_done_ev);
        ss->has_copy_streams = false;
        if (!st->poisoned && !cap_blk && ss->default_stream && st->cu.cuStreamSynchronize &&
            st->cu.cuStreamSynchronize(ss->default_stream) != CUDA_SUCCESS)
            st->poisoned = true;
        if (!st->poisoned && !cap_blk) rt_streams_free_parked(st);
        for (int i = 1; i < RT_MAX_EVENTS; ++i)
            if (ss->event_used[i] && ss->events[i]) {
                rt_cuda_destroy_event_safe(st, &ss->events[i]);
                ss->event_used[i] = ss->event_recorded[i] = false;
            }
        for (int i = 0; i < RT_BUCKET_RING; ++i) {
            rt_cuda_destroy_event_safe(st, &ss->meta_ev[i]);
            if (ss->dev_meta[i] && st->cu.cuMemFree_v2 && !cap_blk) (void)st->cu.cuMemFree_v2(ss->dev_meta[i]);
            ss->dev_meta[i] = 0;
            if (ss->pinned_meta[i]) {
                if (ss->meta_is_pinned[i]) {
                    if (ss->cuMemFreeHost && !cap_blk)
                        (void)ss->cuMemFreeHost(ss->pinned_meta[i]);
                    else if (cap_blk)
                        (void)rt_cublas_defer_stuck_handle(ss->pinned_meta[i]);
                } else
                    free(ss->pinned_meta[i]);
                ss->pinned_meta[i] = NULL;
                ss->meta_is_pinned[i] = false;
            }
            ss->meta_in_flight[i] = false;
        }
        ss->meta_ready = false;
        if (ss->flat_buf && st->cu.cuMemFree_v2 && !cap_blk) (void)st->cu.cuMemFree_v2(ss->flat_buf);
        ss->flat_buf = 0;
        ss->flat_cap_bytes = 0;
        if (ss->bucket_mod) {
            if (!cap_blk && st->cu.cuModuleUnload)
                (void)st->cu.cuModuleUnload(ss->bucket_mod);
            else if (cap_blk)
                (void)rt_cublas_defer_stuck_handle((void *)ss->bucket_mod);
            ss->bucket_mod = NULL;
        }
    } else {
        for (int i = 0; i < RT_BUCKET_RING; ++i)
            if (ss->pinned_meta[i] && !ss->meta_is_pinned[i]) {
                free(ss->pinned_meta[i]);
                ss->pinned_meta[i] = NULL;
            }
    }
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
        bool is_pinned = false;
        if (ss->cuMemHostAlloc && ss->cuMemFreeHost && ss->cuMemHostAlloc(&hp, slot_bytes, 0) == CUDA_SUCCESS && hp)
            is_pinned = true;
        else if (!(hp = malloc(slot_bytes)))
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_OOM", "failed to alloc bucket host metadata");
        CUdeviceptr dp = 0;
        if (st->cu.cuMemAlloc_v2(&dp, slot_bytes) != CUDA_SUCCESS || !dp) {
            if (is_pinned && ss->cuMemFreeHost)
                (void)ss->cuMemFreeHost(hp);
            else
                free(hp);
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_OOM", "failed to alloc bucket device metadata");
        }
        CUevent ev = NULL;
        if (st->cu.cuEventCreate(&ev, 0x2u) != CUDA_SUCCESS && st->cu.cuEventCreate(&ev, 0) != CUDA_SUCCESS) {
            (void)st->cu.cuMemFree_v2(dp);
            if (is_pinned && ss->cuMemFreeHost)
                (void)ss->cuMemFreeHost(hp);
            else
                free(hp);
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "failed to create bucket ring event");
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

static bool rt_streams_check_event_opt(const RtCudaStreamsState *ss, int eid, const char *label, char *errcode,
                                       char *errbuf, size_t errsz) {
    if (eid == 0) return true;
    if (eid < 1 || eid >= RT_MAX_EVENTS || !ss->event_used[eid] || !ss->events[eid])
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid %s event id: %d", label, eid);
    return true;
}

static bool rt_streams_wait_event_on(RtState *st, RtCudaStreamsState *ss, CUstream stream, int wait_eid, char *errcode,
                                     char *errbuf, size_t errsz) {
    if (wait_eid == 0) return true;
    if (!ss->cuStreamWaitEvent)
        return st->cu.is_mock
                   ? true
                   : rt_dist_errf(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "cuStreamWaitEvent not available");
    CUresult r = ss->cuStreamWaitEvent(stream, ss->events[wait_eid], 0u);
    return r == CUDA_SUCCESS ? true
                             : rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "cuStreamWaitEvent failed: %d", r);
}

static bool rt_streams_record_event_on(RtState *st, RtCudaStreamsState *ss, CUstream stream, int done_eid,
                                       char *errcode, char *errbuf, size_t errsz) {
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
    RtSlot *in = rt_lookup_handle(st, in_h), *out = rt_lookup_handle(st, out_h);
    RtStmSlotDesc sd[2];
    rt_streams_pack_slot(in, &sd[0]);
    rt_streams_pack_slot(out, &sd[1]);
    ncclDataType_t ndt = ncclFloat32;
    bool dt_ok = in && rt_dtype_to_nccl(in->dtype, &ndt);
    int64_t op_id = op_str ? stm_as_parse_nccl_op((const uint8_t *)op_str, (int64_t)strlen(op_str)) : 0;
    RtStmCollReq rq = {kind, pg->world_size, root, op_id, dt_ok ? 1 : 0, 0};
    memset(out_pl, 0, sizeof(*out_pl));
    int64_t rc = stm_as_plan_coll((const uint8_t *)&rq, (int64_t)sizeof(rq), (const uint8_t *)sd, (int64_t)sizeof(sd),
                                  (uint8_t *)out_pl, (int64_t)sizeof(*out_pl));
    if (rc != 0) {
        return rt_dist_errf(errcode, errbuf, errsz, rc == -1 ? "ERR_STALE_HANDLE" : "ERR_INVALID_ARG",
                            "collective kind %d validation failed (code=%lld)", kind, (long long)rc);
    }
    *out_in = in;
    *out_out = out;
    *out_ndt = ndt;
    *out_nop = (ncclRedOp_t)(op_id >= 0 ? op_id : 0);
    return true;
}

static bool rt_streams_nccl_async_op(RtState *st, int kind, int pg_id, uint64_t in_h, uint64_t out_h,
                                     const char *op_str, int root, int wait_eid, int done_eid, char *errcode,
                                     char *errbuf, size_t errsz) {
    RtCudaStreamsState *ss = rt_streams_ensure(st, errcode, errbuf, errsz);
    if (!ss) return false;
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    if (!pg->is_nccl || !pg->nccl_comm || !g_nccl.loaded)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                            "async NCCL requires an active nccl process group");
    if (!rt_streams_check_event_opt(ss, wait_eid, "wait", errcode, errbuf, errsz) ||
        !rt_streams_check_event_opt(ss, done_eid, "done", errcode, errbuf, errsz))
        return false;
    RtSlot *in = NULL, *out = NULL;
    ncclDataType_t ndt = ncclFloat32;
    ncclRedOp_t nop = ncclSum;
    RtStmCollPlan pl;
    if (!rt_streams_validate_single_coll(st, kind, pg, in_h, out_h, op_str, root, &in, &out, &ndt, &nop, &pl, errcode,
                                         errbuf, errsz))
        return false;
    if (!rt_streams_ensure_lane(st, ss, pg_id, errcode, errbuf, errsz)) return false;
    CUstream lane_s = ss->lanes[pg_id].stream;
    if (!rt_streams_wait_event_on(st, ss, lane_s, wait_eid, errcode, errbuf, errsz)) return false;
    ss->comm_seq++;
    ss->lanes[pg_id].seq++;
    if (pl.count > 0 &&
        !rt_dist_nccl_launch_on_stream(pg, kind, (const void *)(uintptr_t)in->dev_ptr, (void *)(uintptr_t)out->dev_ptr,
                                       (size_t)pl.count, ndt, nop, root, lane_s, errcode, errbuf, errsz))
        return false;
    return rt_streams_record_event_on(st, ss, lane_s, done_eid, errcode, errbuf, errsz);
}

/* Forward declarations: full-duplex Host-SHM DMA capture/eager routers (rt_dist_shm_dma.h). */
static int rt_dma_cap_coll(RtState *st, RtDistGroup *pg, int kind, const RtSlot *in, RtSlot *out, int op_code,
                           CUstream stream, char *errcode, char *errbuf, size_t errsz);
static int rt_dma_cap_ar_rmsnorm(RtState *st, RtDistGroup *pg, const RtSlot *in, const RtSlot *res,
                                 const RtSlot *weight, RtSlot *out, uint64_t rows, uint64_t cols, float eps,
                                 CUstream stream, char *errcode, char *errbuf, size_t errsz);
static bool rt_dma_rmsnorm_ensure_fn(RtState *st);
static bool rt_dma_rmsnorm_group_ready(RtState *st, RtDistGroup *pg);
static bool rt_dma_cap_launch_rmsnorm_fb(RtState *st, int pg_id, const char *ar_path, CUdeviceptr in_ptr,
                                         CUdeviceptr res_ptr, CUdeviceptr w_ptr, CUdeviceptr out_ptr, uint64_t rows,
                                         uint64_t cols, float eps, CUstream stream);

/* Capture-safe single-tensor collective on active stream st->cu.stream (eager or CUDA Graph capture).
 * kind: 1 = ALLREDUCE (auto P2P fast path + Host-SHM DMA + NCCL fallback), 2 = ALLGATHER, 3 = REDUCESCATTER. */
static bool rt_streams_nccl_capture_op(RtState *st, int kind, int pg_id, uint64_t in_h, uint64_t out_h,
                                       const char *op_str, char *payload, size_t payload_sz, char *errcode,
                                       char *errbuf, size_t errsz) {
    if (!rt_streams_ensure(st, errcode, errbuf, errsz)) return false;
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    if (!pg->is_nccl || !pg->nccl_comm || !g_nccl.loaded)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                            "capture collective requires an active nccl process group");
    RtSlot *in = NULL, *out = NULL;
    ncclDataType_t ndt = ncclFloat32;
    ncclRedOp_t nop = ncclSum;
    RtStmCollPlan pl;
    if (!rt_streams_validate_single_coll(st, kind, pg, in_h, out_h, op_str, 0, &in, &out, &ndt, &nop, &pl, errcode,
                                         errbuf, errsz))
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
    ncclResult_t nr =
        (kind == 1)
            ? g_nccl.ncclAllReduce(sb, rb, (size_t)pl.count, ndt, nop, pg->nccl_comm, stream)
            : ((kind == 2) ? g_nccl.ncclAllGather(sb, rb, (size_t)pl.count, ndt, pg->nccl_comm, stream)
                           : g_nccl.ncclReduceScatter(sb, rb, (size_t)pl.count, ndt, nop, pg->nccl_comm, stream));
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
    if (!rt_streams_ensure(st, errcode, errbuf, errsz)) return false;
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    if (!pg->is_nccl || !pg->nccl_comm || !g_nccl.loaded)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                            "NCCL_ALLREDUCE_RMSNORM_CAPTURE requires an active nccl process group");
    RtSlot *in = rt_lookup_handle(st, in_h), *res = res_h ? rt_lookup_handle(st, res_h) : NULL;
    RtSlot *w = rt_lookup_handle(st, w_h), *out = rt_lookup_handle(st, out_h);
    RtStmSlotDesc sd[4];
    rt_streams_pack_slot(in, &sd[0]);
    rt_streams_pack_slot(res, &sd[1]);
    rt_streams_pack_slot(w, &sd[2]);
    rt_streams_pack_slot(out, &sd[3]);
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
    if (!rt_dma_cap_launch_rmsnorm_fb(st, pg_id, ar_path, out->dev_ptr, res ? res->dev_ptr : 0u, w->dev_ptr,
                                      out->dev_ptr, rows, cols, eps, stream))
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
    if (csv_single) {
        if (start_idx >= ntoks) return rt_dist_errf(errcode, errbuf, errsz, "ERR_PARSE", "missing bucket handle CSV");
        const char *p = toks[start_idx];
        if (stm_as_parse_csv_u64((const uint8_t *)p, (int64_t)strlen(p), n, (uint8_t *)out_h,
                                 (int64_t)((size_t)n * 8u)) != 0)
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_PARSE", "invalid bucket handle CSV");
        return true;
    }
    if (start_idx + n > ntoks) return rt_dist_errf(errcode, errbuf, errsz, "ERR_PARSE", "too few handles for bucket count %d", n);
    for (int i = 0; i < n; ++i)
        if (!rt_parse_u64(toks[start_idx + i], &out_h[i])) return rt_dist_errf(errcode, errbuf, errsz, "ERR_PARSE", "bad handle token at bucket index %d", i);
    return true;
}

static bool rt_streams_bucket_allreduce_async(RtState *st, int pg_id, const char *op_str, int wait_eid, int done_eid,
                                              int n, const uint64_t *in_hs, const uint64_t *out_hs, char *errcode,
                                              char *errbuf, size_t errsz) {
    RtCudaStreamsState *ss = rt_streams_ensure(st, errcode, errbuf, errsz);
    if (!ss) return false;
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    if (!pg->is_nccl || !pg->nccl_comm || !g_nccl.loaded)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                            "bucket allreduce requires an active nccl process group");
    ncclRedOp_t nop = ncclSum;
    if (!rt_streams_parse_nccl_op(op_str, &nop, errcode, errbuf, errsz) ||
        !rt_streams_check_event_opt(ss, wait_eid, "wait", errcode, errbuf, errsz) ||
        !rt_streams_check_event_opt(ss, done_eid, "done", errcode, errbuf, errsz) ||
        !rt_streams_bucket_count_ok(n, errcode, errbuf, errsz))
        return false;
    RtSlot *in_s[RT_MAX_BUCKET_TENSORS], *out_s[RT_MAX_BUCKET_TENSORS];
    RtStmSlotDesc pairs[RT_MAX_BUCKET_TENSORS * 2];
    for (int i = 0; i < n; ++i) {
        in_s[i] = rt_lookup_handle(st, in_hs[i]);
        out_s[i] = rt_lookup_handle(st, out_hs[i]);
        rt_streams_pack_slot(in_s[i], &pairs[i * 2]);
        rt_streams_pack_slot(out_s[i], &pairs[i * 2 + 1]);
    }
    RtStmArScratch scratch;
    RtStmBucketPlan bp = {0};
    int64_t brc =
        stm_as_plan_bucket_ar((const uint8_t *)pairs, (int64_t)((size_t)n * 2u * sizeof(RtStmSlotDesc)),
                              (uint8_t *)&scratch, (int64_t)sizeof(scratch), (uint8_t *)&bp, (int64_t)sizeof(bp));
    if (brc != 0)
        return rt_dist_errf(
            errcode, errbuf, errsz, brc == -1 ? "ERR_STALE_HANDLE" : (brc == -6 ? "ERR_OOM" : "ERR_INVALID_ARG"),
            "bucket allreduce validation failed (code=%lld idx=%lld)", (long long)brc, (long long)bp.err_idx);
    ncclDataType_t ndt = ncclFloat32;
    if (!rt_dtype_to_nccl((RtDtype)bp.bucket_dt, &ndt))
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "unsupported NCCL dtype for bucket allreduce");
    if (!rt_streams_ensure_comm(st, ss, errcode, errbuf, errsz) ||
        !rt_streams_wait_event_on(st, ss, ss->comm_stream, wait_eid, errcode, errbuf, errsz))
        return false;
    int m = (int)bp.m;
    const uint32_t *ne_idx = scratch.ne_idx;
    if (m == 0) return rt_streams_record_event_on(st, ss, ss->comm_stream, done_eid, errcode, errbuf, errsz);
    if (m == 1) {
        int i0 = (int)ne_idx[0];
        if (!rt_dist_nccl_launch_on_stream(pg, 1, (const void *)(uintptr_t)in_s[i0]->dev_ptr,
                                           (void *)(uintptr_t)out_s[i0]->dev_ptr, (size_t)bp.total_numel, ndt, nop, 0,
                                           ss->comm_stream, errcode, errbuf, errsz))
            return false;
        return rt_streams_record_event_on(st, ss, ss->comm_stream, done_eid, errcode, errbuf, errsz);
    }
    if (!rt_streams_ensure_flat_buf(st, ss, (size_t)bp.total_bytes, errcode, errbuf, errsz)) return false;
    if (!st->cu.is_mock) {
        if (!rt_streams_ensure_bucket_ptx(st, ss, errcode, errbuf, errsz) ||
            !rt_streams_ensure_meta_ring(st, ss, errcode, errbuf, errsz))
            return false;
        if (ss->meta_needs_drain) {
            if (!rt_streams_wait_comm(st, false)) return rt_dist_errf(errcode, errbuf, errsz, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_TIMEOUT", "cannot drain unfenced bucket metadata upload");
            ss->meta_needs_drain = false;
        }
        int ridx = ss->meta_ring_idx;
        ss->meta_ring_idx = (ridx + 1) % RT_BUCKET_RING;
        if (ss->meta_in_flight[ridx]) {
            CUresult sr = st->cu.cuEventSynchronize(ss->meta_ev[ridx]);
            if (sr != CUDA_SUCCESS) {
                st->poisoned = true;
                return rt_dist_errf(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "bucket ring event sync failed: %d",
                                    sr);
            }
            ss->meta_in_flight[ridx] = false;
        }
        uint64_t info[3 + RT_MAX_BUCKET_TENSORS * 3];
        info[0] = (uint64_t)m;
        info[1] = (uint64_t)bp.all_inplace;
        info[2] = (uint64_t)bp.align_mask | (uint64_t)ss->flat_buf;
        for (int i = 0; i < m; ++i) {
            int k = (int)ne_idx[i];
            info[3 + i * 3 + 0] = (uint64_t)in_s[k]->dev_ptr;
            info[3 + i * 3 + 1] = (uint64_t)out_s[k]->dev_ptr;
            info[3 + i * 3 + 2] = (uint64_t)in_s[k]->nbytes;
        }
        RtStmMetaPlan mp = {0};
        const size_t slot_bytes = (size_t)(3 * RT_MAX_BUCKET_TENSORS + 1) * sizeof(uint64_t);
        if (stm_as_pack_bucket_meta((const uint8_t *)info, (int64_t)((size_t)(3 + m * 3) * 8u),
                                    (uint8_t *)ss->pinned_meta[ridx], (int64_t)slot_bytes, (uint8_t *)&mp,
                                    (int64_t)sizeof(mp)) != 0)
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_INTERNAL", "bucket metadata pack failed");
        CUfunction pack_fns[4] = {ss->fn_pack_u8, ss->fn_pack_u16, ss->fn_pack_u32, ss->fn_pack_u64};
        CUfunction unpk_fns[4] = {ss->fn_unpack_u8, ss->fn_unpack_u16, ss->fn_unpack_u32, ss->fn_unpack_u64};
        bool async_meta = ss->meta_is_pinned[ridx] && st->cu.cuMemcpyHtoDAsync_v2;
        if (!async_meta && !rt_streams_wait_comm(st, false))
            return rt_dist_errf(errcode, errbuf, errsz, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_TIMEOUT", "cannot drain comm stream before bucket metadata HtoD");
        CUresult hr = async_meta
                          ? st->cu.cuMemcpyHtoDAsync_v2(ss->dev_meta[ridx], ss->pinned_meta[ridx],
                                                        (size_t)mp.meta_bytes, ss->comm_stream)
                          : st->cu.cuMemcpyHtoD_v2(ss->dev_meta[ridx], ss->pinned_meta[ridx], (size_t)mp.meta_bytes);
        if (hr != CUDA_SUCCESS) return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "bucket metadata HtoD failed: %d", hr);
        if (async_meta) {
            CUresult er = st->cu.cuEventRecord(ss->meta_ev[ridx], ss->comm_stream);
            if (er != CUDA_SUCCESS) {
                ss->meta_needs_drain = !rt_streams_wait_comm(st, false);
                return rt_dist_errf(errcode, errbuf, errsz, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_CUDA",
                                    "bucket metadata event record failed: %d", er);
            }
            ss->meta_in_flight[ridx] = true;
        } else {
            CUresult sr = st->cu.cuStreamSynchronize(NULL);
            if (sr != CUDA_SUCCESS) {
                st->poisoned = true;
                return rt_dist_errf(errcode, errbuf, errsz, "ERR_SESSION_POISONED",
                                    "bucket metadata HtoD sync failed: %d", sr);
            }
            st->cuda_syncs++;
        }
        int32_t m32 = (int32_t)m;
        uint64_t total_words = (uint64_t)mp.total_words;
        CUdeviceptr flat_p = ss->flat_buf, dev_src = ss->dev_meta[ridx],
                    dev_dst = dev_src + (CUdeviceptr)mp.dev_dst_off, dev_offs = dev_src + (CUdeviceptr)mp.dev_offs_off;
        void *pack_p[5] = {&flat_p, &dev_src, &dev_offs, &m32, &total_words};
        void *unpk_p[5] = {&flat_p, &dev_dst, &dev_offs, &m32, &total_words};
        CUresult lr = st->cu.cuLaunchKernel(pack_fns[mp.word_shift], (unsigned)mp.gx, 1u, 1u, 256u, 1u, 1u, 0,
                                            ss->comm_stream, pack_p, NULL);
        if (lr != CUDA_SUCCESS) return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "bucket pack PTX launch failed: %d", lr);
        st->cuda_launches++;
        void *flat_ptr = (void *)(uintptr_t)ss->flat_buf;
        if (!rt_dist_nccl_launch_on_stream(pg, 1, flat_ptr, flat_ptr, (size_t)bp.total_numel, ndt, nop, 0,
                                           ss->comm_stream, errcode, errbuf, errsz))
            return false;
        lr = st->cu.cuLaunchKernel(unpk_fns[mp.word_shift], (unsigned)mp.gx, 1u, 1u, 256u, 1u, 1u, 0, ss->comm_stream,
                                   unpk_p, NULL);
        if (lr != CUDA_SUCCESS) return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "bucket unpack PTX launch failed: %d", lr);
        st->cuda_launches++;
    } else {
        size_t off = 0;
        for (int i = 0; i < m; ++i) {
            RtSlot *si = in_s[ne_idx[i]];
            CUresult r = st->cu.cuMemcpyDtoDAsync_v2
                             ? st->cu.cuMemcpyDtoDAsync_v2(ss->flat_buf + (CUdeviceptr)off, si->dev_ptr, si->nbytes,
                                                           ss->comm_stream)
                             : (st->cu.cuMemcpyDtoD_v2
                                    ? st->cu.cuMemcpyDtoD_v2(ss->flat_buf + (CUdeviceptr)off, si->dev_ptr, si->nbytes)
                                    : CUDA_SUCCESS);
            if (r != CUDA_SUCCESS) return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "mock bucket pack D2D failed: %d", r);
            off += si->nbytes;
        }
        void *flat_ptr = (void *)(uintptr_t)ss->flat_buf;
        if (!rt_dist_nccl_launch_on_stream(pg, 1, flat_ptr, flat_ptr, (size_t)bp.total_numel, ndt, nop, 0,
                                           ss->comm_stream, errcode, errbuf, errsz))
            return false;
        off = 0;
        for (int i = 0; i < m; ++i) {
            RtSlot *so = out_s[ne_idx[i]];
            CUresult r = st->cu.cuMemcpyDtoDAsync_v2
                             ? st->cu.cuMemcpyDtoDAsync_v2(so->dev_ptr, ss->flat_buf + (CUdeviceptr)off, so->nbytes,
                                                           ss->comm_stream)
                             : (st->cu.cuMemcpyDtoD_v2
                                    ? st->cu.cuMemcpyDtoD_v2(so->dev_ptr, ss->flat_buf + (CUdeviceptr)off, so->nbytes)
                                    : CUDA_SUCCESS);
            if (r != CUDA_SUCCESS) return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "mock bucket unpack D2D failed: %d", r);
            off += so->nbytes;
        }
    }
    return rt_streams_record_event_on(st, ss, ss->comm_stream, done_eid, errcode, errbuf, errsz);
}

/* Grouped zero-copy async AllGather (kind=2) or ReduceScatter (kind=3) across n layer tensors
 * on comm_stream via ncclGroupStart/ncclGroupEnd, overlapped with compute via CUDA events. */
static bool rt_streams_bucket_fsdp_async(RtState *st, int kind, int pg_id, const char *op_str, int wait_eid,
                                         int done_eid, int n, const uint64_t *in_hs, const uint64_t *out_hs,
                                         char *errcode, char *errbuf, size_t errsz) {
    RtCudaStreamsState *ss = rt_streams_ensure(st, errcode, errbuf, errsz);
    if (!ss) return false;
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    if (!pg->is_nccl || !pg->nccl_comm || !g_nccl.loaded)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                            "bucket FSDP collective requires an active nccl process group");
    ncclRedOp_t nop = ncclSum;
    if ((kind == 3 && !rt_streams_parse_nccl_op(op_str, &nop, errcode, errbuf, errsz)) ||
        !rt_streams_check_event_opt(ss, wait_eid, "wait", errcode, errbuf, errsz) ||
        !rt_streams_check_event_opt(ss, done_eid, "done", errcode, errbuf, errsz) ||
        !rt_streams_bucket_count_ok(n, errcode, errbuf, errsz))
        return false;
    RtSlot *in_s[RT_MAX_BUCKET_TENSORS], *out_s[RT_MAX_BUCKET_TENSORS];
    ncclDataType_t ndts[RT_MAX_BUCKET_TENSORS];
    RtStmSlotDesc pairs[RT_MAX_BUCKET_TENSORS * 2];
    for (int i = 0; i < n; ++i) {
        in_s[i] = rt_lookup_handle(st, in_hs[i]);
        out_s[i] = rt_lookup_handle(st, out_hs[i]);
        rt_streams_pack_slot(in_s[i], &pairs[i * 2]);
        rt_streams_pack_slot(out_s[i], &pairs[i * 2 + 1]);
        if (in_s[i] && !rt_dtype_to_nccl(in_s[i]->dtype, &ndts[i]))
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                                "unsupported NCCL dtype in FSDP bucket at index %d", i);
    }
    RtStmFsdpScratch scratch;
    RtStmBucketPlan bp = {.bucket_dt = kind, .total_numel = pg->world_size};
    int64_t brc =
        stm_as_plan_bucket_fsdp((const uint8_t *)pairs, (int64_t)((size_t)n * 2u * sizeof(RtStmSlotDesc)),
                                (uint8_t *)&scratch, (int64_t)sizeof(scratch), (uint8_t *)&bp, (int64_t)sizeof(bp));
    if (brc != 0)
        return rt_dist_errf(errcode, errbuf, errsz, brc == -1 ? "ERR_STALE_HANDLE" : "ERR_INVALID_ARG",
                            "FSDP bucket validation failed (code=%lld idx=%lld)", (long long)brc,
                            (long long)bp.err_idx);
    if (!rt_streams_ensure_comm(st, ss, errcode, errbuf, errsz) ||
        !rt_streams_wait_event_on(st, ss, ss->comm_stream, wait_eid, errcode, errbuf, errsz))
        return false;
    int m = (int)bp.m;
    if (m == 0) return rt_streams_record_event_on(st, ss, ss->comm_stream, done_eid, errcode, errbuf, errsz);
    const uint32_t *ne_idx = scratch.ne_idx;
    const uint64_t *counts = scratch.counts;
    bool use_group = (m > 1 && g_nccl.ncclGroupStart && g_nccl.ncclGroupEnd);
    ncclResult_t nr = use_group ? g_nccl.ncclGroupStart() : ncclSuccess;
    if (nr == ncclSuccess) {
        ncclResult_t ferr = ncclSuccess;
        for (int i = 0; i < m && ferr == ncclSuccess; ++i) {
            int k = (int)ne_idx[i];
            const void *sb = (const void *)(uintptr_t)in_s[k]->dev_ptr;
            void *rb = (void *)(uintptr_t)out_s[k]->dev_ptr;
            ferr =
                (kind == 2)
                    ? g_nccl.ncclAllGather(sb, rb, (size_t)counts[i], ndts[k], pg->nccl_comm, ss->comm_stream)
                    : g_nccl.ncclReduceScatter(sb, rb, (size_t)counts[i], ndts[k], nop, pg->nccl_comm, ss->comm_stream);
        }
        ncclResult_t eerr = use_group ? g_nccl.ncclGroupEnd() : ncclSuccess;
        nr = (ferr != ncclSuccess) ? ferr : eerr;
    }
    if (nr != ncclSuccess) {
        rt_nccl_abort_comm(pg);
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_NCCL", "grouped FSDP async NCCL op %d failed: %d", kind,
                            (int)nr);
    }
    return rt_streams_record_event_on(st, ss, ss->comm_stream, done_eid, errcode, errbuf, errsz);
}

static bool rt_dma_sync_all(RtState *st);

static int rt_streams_dispatch_bucket(RtState *st, int vid, char **toks, int ntoks, char *errcode, char *errbuf,
                                      size_t errsz) {
    /* vid: 18=AR_ASYNC(inplace), 19=AR_OUT_ASYNC, 20=AG_ASYNC, 21=RS_ASYNC */
    int pg_id = 0, wait_eid = 0, done_eid = 0, n = 0;
    bool has_op = (vid != 20), two_lists = (vid != 18);
    int hdr = has_op ? 8 : 7, min_toks = hdr + (two_lists ? 2 : 1);
    int wi = has_op ? 5 : 4;
    if (ntoks < min_toks || !rt_parse_int(toks[3], &pg_id) || !rt_parse_int(toks[wi], &wait_eid) ||
        !rt_parse_int(toks[wi + 1], &done_eid) || !rt_parse_int(toks[wi + 2], &n)) {
        strcpy(errcode, "ERR_PARSE");
        snprintf(errbuf, errsz, "bad bucket NCCL arguments");
        return -1;
    }
    if (!rt_streams_bucket_count_ok(n, errcode, errbuf, errsz)) return -1;
    bool csv = two_lists ? (ntoks == hdr + 2 &&
                            (n == 1 || (strchr(toks[hdr], ',') != NULL && strchr(toks[hdr + 1], ',') != NULL)))
                         : (ntoks == hdr + 1 && (n == 1 || strchr(toks[hdr], ',') != NULL));
    if (!csv && ntoks != hdr + (two_lists ? 2 * n : n)) {
        strcpy(errcode, "ERR_PARSE");
        snprintf(errbuf, errsz, "bucket NCCL handle count mismatch");
        return -1;
    }
    uint64_t in_hs[RT_MAX_BUCKET_TENSORS], out_hs[RT_MAX_BUCKET_TENSORS];
    if (!rt_streams_parse_handle_list(toks, ntoks, hdr, n, csv, in_hs, errcode, errbuf, errsz)) return -1;
    if (two_lists &&
        !rt_streams_parse_handle_list(toks, ntoks, csv ? (hdr + 1) : (hdr + n), n, csv, out_hs, errcode, errbuf, errsz))
        return -1;
    if (vid == 18 || vid == 19)
        return rt_streams_bucket_allreduce_async(st, pg_id, toks[4], wait_eid, done_eid, n, in_hs,
                                                 two_lists ? out_hs : in_hs, errcode, errbuf, errsz)
                   ? 1
                   : -1;
    return rt_streams_bucket_fsdp_async(st, vid == 20 ? 2 : 3, pg_id, has_op ? toks[4] : NULL, wait_eid, done_eid, n,
                                        in_hs, out_hs, errcode, errbuf, errsz)
               ? 1
               : -1;
}

RT_NOINLINE static int rt_cuda_streams_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                                    char *payload, size_t payload_sz, char *errcode, char *errbuf,
                                                    size_t errsz) {
    payload[0] = '\0';
    int64_t vid = stm_as_classify_verb((const uint8_t *)verb, (int64_t)strlen(verb), st->cu.is_capturing ? 1 : 0);
    if (vid == 0) return 0;
    if (vid == -2) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "%s is not allowed during CUDA Graph capture", verb);
        return -1;
    }
    int a0 = 0, a1 = 0, a2 = 0, a3 = 0;
    uint64_t h0 = 0, h1 = 0, h2 = 0, h3 = 0, h4 = 0, h5 = 0;
    switch ((int)vid) {
    case 1: { /* STREAM_CREATE */
        if (ntoks < 3 || ntoks > 4 || (ntoks == 4 && !rt_parse_int(toks[3], &a0))) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "STREAM_CREATE expects [prio]");
            return -1;
        }
        RtCudaStreamsState *ss = rt_streams_ensure(st, errcode, errbuf, errsz);
        if (!ss) return -1;
        int sid = (int)stm_as_find_free_slot((const uint8_t *)ss->stream_used, RT_MAX_STREAMS, 1, RT_MAX_STREAMS);
        if (sid < 0) {
            strcpy(errcode, "ERR_OOM");
            snprintf(errbuf, errsz, "stream pool full (max %d)", RT_MAX_STREAMS - 1);
            return -1;
        }
        if (!st->has_user_streams && !st->cu.is_capturing &&
            !rt_streams_sync_handle(st, ss->default_stream, errcode, errbuf, errsz))
            return -1;
        CUstream s = NULL;
        if (!rt_streams_create_raw(st, ss, a0, &s, errcode, errbuf, errsz)) return -1;
        ss->streams[sid] = s;
        ss->stream_used[sid] = true;
        st->has_user_streams = true;
        snprintf(payload, payload_sz, "%d", sid);
        return 1;
    }
    case 2: { /* STREAM_SET */
        if (ntoks != 4 || !rt_parse_int(toks[3], &a0)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "STREAM_SET expects sid");
            return -1;
        }
        if (st->cu.is_capturing || st->cu.aux_forked) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "cannot switch stream during capture or aux fork");
            return -1;
        }
        RtCudaStreamsState *ss = rt_streams_pool(st, errcode, errbuf, errsz);
        if (!ss) return -1;
        CUstream target = NULL;
        if (!rt_streams_resolve(st, ss, a0, &target, errcode, errbuf, errsz)) return -1;
        if (target != ss->default_stream) {
            if (!st->has_user_streams && !rt_streams_sync_handle(st, ss->default_stream, errcode, errbuf, errsz))
                return -1;
            st->has_user_streams = true;
        }
        if (st->cublas.loaded && st->cublas.handle && st->cublas.cublasSetStream_v2 &&
            rt_cublas_set_stream(st, target) != CUBLAS_STATUS_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "cublasSetStream_v2 failed");
            return -1;
        }
        st->cu.stream = target;
        if (a0 != -2) ss->active_sid = a0;
        return 1;
    }
    case 3: { /* STREAM_CAP_SET */
        if (ntoks != 4 || !rt_parse_int(toks[3], &a0) || a0 < 0) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "STREAM_CAP_SET expects sid >= 0");
            return -1;
        }
        if (!st->cu.is_capturing || st->cu.aux_forked) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "STREAM_CAP_SET requires active capture and no aux fork");
            return -1;
        }
        RtCudaStreamsState *ss = rt_streams_pool(st, errcode, errbuf, errsz);
        if (!ss) return -1;
        CUstream target = NULL;
        if (!rt_streams_resolve(st, ss, a0, &target, errcode, errbuf, errsz)) return -1;
        if (target != st->cu.cap_origin_stream && !st->cu.is_mock) {
            if (!st->cu.cuStreamGetCaptureInfo_v2) {
                strcpy(errcode, "ERR_UNSUPPORTED");
                snprintf(errbuf, errsz, "STREAM_CAP_SET requires cuStreamGetCaptureInfo_v2");
                return -1;
            }
            int cs = 0;
            uint64_t cid = 0;
            if (st->cu.cuStreamGetCaptureInfo_v2(target, &cs, &cid, NULL, NULL, NULL) != CUDA_SUCCESS || cs != 1 ||
                (st->cu.cap_origin_id && cid != st->cu.cap_origin_id)) {
                strcpy(errcode, "ERR_INVALID_ARG");
                snprintf(errbuf, errsz, "STREAM_CAP_SET: stream %d is not joined to active CUDA Graph capture", a0);
                return -1;
            }
        }
        if (st->cublas.loaded && st->cublas.handle && st->cublas.cublasSetStream_v2 &&
            rt_cublas_set_stream(st, target) != CUBLAS_STATUS_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "cublasSetStream_v2 failed during capture stream switch");
            return -1;
        }
        st->cu.stream = target;
        ss->active_sid = a0;
        (void)stm_as_cap_dag_op((uint8_t *)&ss->dag, (int64_t)sizeof(ss->dag), 1, 0, rt_streams_cap_slot(ss, target),
                                target == st->cu.cap_origin_stream ? 1 : 0);
        return 1;
    }
    case 4: { /* STREAM_GET */
        if (ntoks != 3) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "STREAM_GET takes no args");
            return -1;
        }
        RtCudaStreamsState *ss = rt_streams_pool(st, errcode, errbuf, errsz);
        if (!ss) return -1;
        snprintf(payload, payload_sz, "%d", ss->active_sid);
        return 1;
    }
    case 5: { /* STREAM_SYNC */
        if (ntoks != 4 || !rt_parse_int(toks[3], &a0)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "STREAM_SYNC expects sid");
            return -1;
        }
        RtCudaStreamsState *ss = rt_streams_ensure(st, errcode, errbuf, errsz);
        if (!ss) return -1;
        if (a0 == -1 && !ss->has_comm_stream) return 1;
        CUstream s = NULL;
        if (!rt_streams_resolve(st, ss, a0, &s, errcode, errbuf, errsz)) return -1;
        if (!rt_streams_sync_handle(st, s, errcode, errbuf, errsz)) return -1;
        rt_p2p_ar_on_stream_sync(s);
        if (!rt_p2p_ar_check_poison(st, errcode, errbuf, errsz) ||
            !rt_dma_cap_check_poison(st, -1, errcode, errbuf, errsz))
            return -1;
        if (a0 == 0 && !rt_dma_sync_all(st)) {
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_TIMEOUT");
            snprintf(errbuf, errsz, "STREAM_SYNC: SHM DMA channel fault or CUDA stream error");
            return -1;
        }
        return 1;
    }
    case 6: { /* STREAM_FREE */
        if (ntoks != 4 || !rt_parse_int(toks[3], &a0)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "STREAM_FREE expects sid");
            return -1;
        }
        if (st->cu.is_capturing) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "cannot free stream during CUDA Graph capture");
            return -1;
        }
        RtCudaStreamsState *ss = rt_streams_ensure(st, errcode, errbuf, errsz);
        if (!ss) return -1;
        if (a0 < 1 || a0 >= RT_MAX_STREAMS || !ss->stream_used[a0]) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "invalid or non-freeable stream id: %d", a0);
            return -1;
        }
        if (!rt_streams_sync_handle(st, ss->streams[a0], errcode, errbuf, errsz)) return -1;
        if (ss->active_sid == a0) {
            if (st->cublas.loaded && st->cublas.handle && st->cublas.cublasSetStream_v2 &&
                rt_cublas_set_stream(st, ss->default_stream) != CUBLAS_STATUS_SUCCESS) {
                strcpy(errcode, "ERR_CUDA");
                snprintf(errbuf, errsz, "cublasSetStream_v2 failed; stream %d not freed", a0);
                return -1;
            }
            st->cu.stream = ss->default_stream;
            ss->active_sid = 0;
        }
        CUstream ds = ss->streams[a0];
        rt_p2p_ar_on_stream_free(ds);
        rt_cublaslt_on_stream_free(st, ds);
        if (st->cu.fp8_lt_on_stream_free) st->cu.fp8_lt_on_stream_free(st, ds);
        CUresult pa_r = st->cu.paged_attn ? rt_cuda_paged_attn_on_stream_free(st, ds) : CUDA_SUCCESS;
        CUresult kv_r = st->cu.kv_quant ? rt_cuda_kv_quant_on_stream_free(st, ds) : CUDA_SUCCESS;
        CUresult dr = st->cu.cuStreamDestroy_v2(ds);
        ss->streams[a0] = NULL;
        ss->stream_used[a0] = false;
        if (dr != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "cuStreamDestroy_v2 failed: %d", dr);
            return -1;
        }
        if (pa_r != CUDA_SUCCESS || kv_r != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "stream workspace cuMemFree_v2 failed: %d", pa_r != CUDA_SUCCESS ? pa_r : kv_r);
            return -1;
        }
        return 1;
    }
    case 7: { /* EVENT_CREATE */
        if (ntoks < 3 || ntoks > 4 || (ntoks == 4 && (!rt_parse_int(toks[3], &a0) || a0 < 0))) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "EVENT_CREATE expects [flags]");
            return -1;
        }
        RtCudaStreamsState *ss = rt_streams_ensure(st, errcode, errbuf, errsz);
        if (!ss) return -1;
        int eid = (int)stm_as_find_free_slot((const uint8_t *)ss->event_used, RT_MAX_EVENTS, 1, RT_MAX_EVENTS);
        if (eid < 0) {
            strcpy(errcode, "ERR_OOM");
            snprintf(errbuf, errsz, "event pool full (max %d)", RT_MAX_EVENTS - 1);
            return -1;
        }
        CUevent ev = NULL;
        CUresult r = st->cu.cuEventCreate(&ev, (unsigned int)a0);
        if (r != CUDA_SUCCESS || !ev) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "cuEventCreate failed: %d", r);
            return -1;
        }
        ss->events[eid] = ev;
        ss->event_used[eid] = true;
        ss->event_recorded[eid] = false;
        ss->dag.ev_cap_src_idx[eid] = -1;
        ss->dag.ev_cap_rec_seq[eid] = 0;
        snprintf(payload, payload_sz, "%d", eid);
        return 1;
    }
    case 8: { /* EVENT_RECORD */
        if (ntoks != 5 || !rt_parse_int(toks[3], &a0) || !rt_parse_int(toks[4], &a1)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "EVENT_RECORD expects eid sid");
            return -1;
        }
        RtCudaStreamsState *ss = rt_streams_ensure(st, errcode, errbuf, errsz);
        if (!ss) return -1;
        if (a0 < 1 || a0 >= RT_MAX_EVENTS || !ss->event_used[a0]) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "invalid event id: %d", a0);
            return -1;
        }
        CUstream s = NULL;
        if (!rt_streams_resolve(st, ss, a1, &s, errcode, errbuf, errsz) ||
            !rt_streams_record_event_on(st, ss, s, a0, errcode, errbuf, errsz))
            return -1;
        if (st->cu.is_capturing)
            (void)stm_as_cap_dag_op((uint8_t *)&ss->dag, (int64_t)sizeof(ss->dag), 2, a0, rt_streams_cap_slot(ss, s),
                                    0);
        return 1;
    }
    case 9: { /* STREAM_WAIT_EVENT */
        if (ntoks != 5 || !rt_parse_int(toks[3], &a0) || !rt_parse_int(toks[4], &a1)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "STREAM_WAIT_EVENT expects sid eid");
            return -1;
        }
        RtCudaStreamsState *ss = rt_streams_ensure(st, errcode, errbuf, errsz);
        if (!ss) return -1;
        if (a1 < 1 || a1 >= RT_MAX_EVENTS || !ss->event_used[a1]) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "invalid event id: %d", a1);
            return -1;
        }
        CUstream s = NULL;
        if (!rt_streams_resolve(st, ss, a0, &s, errcode, errbuf, errsz) ||
            !rt_streams_wait_event_on(st, ss, s, a1, errcode, errbuf, errsz))
            return -1;
        if (st->cu.is_capturing)
            (void)stm_as_cap_dag_op((uint8_t *)&ss->dag, (int64_t)sizeof(ss->dag), 3, a1, rt_streams_cap_slot(ss, s),
                                    s == st->cu.cap_origin_stream ? 1 : 0);
        return 1;
    }
    case 10: { /* EVENT_SYNC */
        if (ntoks != 4 || !rt_parse_int(toks[3], &a0)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "EVENT_SYNC expects eid");
            return -1;
        }
        RtCudaStreamsState *ss = rt_streams_ensure(st, errcode, errbuf, errsz);
        if (!ss) return -1;
        if (a0 < 1 || a0 >= RT_MAX_EVENTS || !ss->event_used[a0]) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "invalid event id: %d", a0);
            return -1;
        }
        CUresult r = st->cu.cuEventSynchronize(ss->events[a0]);
        if (r != CUDA_SUCCESS) {
            st->poisoned = true;
            strcpy(errcode, "ERR_SESSION_POISONED");
            snprintf(errbuf, errsz, "cuEventSynchronize failed: %d", r);
            return -1;
        }
        return rt_dma_cap_check_poison(st, -1, errcode, errbuf, errsz) ? 1 : -1;
    }
    case 11: { /* EVENT_ELAPSED_MS */
        if (ntoks != 5 || !rt_parse_int(toks[3], &a0) || !rt_parse_int(toks[4], &a1)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "EVENT_ELAPSED_MS expects e1 e2");
            return -1;
        }
        RtCudaStreamsState *ss = rt_streams_ensure(st, errcode, errbuf, errsz);
        if (!ss) return -1;
        if (a0 < 1 || a0 >= RT_MAX_EVENTS || !ss->event_used[a0] || !ss->event_recorded[a0] || a1 < 1 ||
            a1 >= RT_MAX_EVENTS || !ss->event_used[a1] || !ss->event_recorded[a1]) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "invalid or unrecorded event ids: %d %d", a0, a1);
            return -1;
        }
        if (!st->cu.cuEventElapsedTime) {
            strcpy(errcode, "ERR_UNSUPPORTED");
            snprintf(errbuf, errsz, "cuEventElapsedTime not available");
            return -1;
        }
        CUresult sr = st->cu.cuEventSynchronize(ss->events[a1]);
        if (sr != CUDA_SUCCESS) {
            st->poisoned = true;
            strcpy(errcode, "ERR_SESSION_POISONED");
            snprintf(errbuf, errsz, "cuEventSynchronize failed: %d", sr);
            return -1;
        }
        float ms = 0.0f;
        CUresult er = st->cu.cuEventElapsedTime(&ms, ss->events[a0], ss->events[a1]);
        if (er != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "cuEventElapsedTime failed: %d", er);
            return -1;
        }
        snprintf(payload, payload_sz, "%.6f", (double)ms);
        return 1;
    }
    case 12: { /* EVENT_FREE */
        if (ntoks != 4 || !rt_parse_int(toks[3], &a0)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "EVENT_FREE expects eid");
            return -1;
        }
        if (st->cu.is_capturing) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "cannot free event during CUDA Graph capture");
            return -1;
        }
        RtCudaStreamsState *ss = rt_streams_ensure(st, errcode, errbuf, errsz);
        if (!ss) return -1;
        if (a0 < 1 || a0 >= RT_MAX_EVENTS || !ss->event_used[a0]) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "invalid event id: %d", a0);
            return -1;
        }
        CUresult dr = st->cu.cuEventDestroy_v2(ss->events[a0]);
        ss->events[a0] = NULL;
        ss->event_used[a0] = ss->event_recorded[a0] = false;
        ss->dag.ev_cap_src_idx[a0] = -1;
        ss->dag.ev_cap_rec_seq[a0] = 0;
        if (dr != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "cuEventDestroy_v2 failed: %d", dr);
            return -1;
        }
        return 1;
    }
    case 13: { /* NCCL_COMM_SYNC */
        if (ntoks != 3) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "NCCL_COMM_SYNC takes no args");
            return -1;
        }
        if (!st->is_cuda || !st->cu.loaded) {
            strcpy(errcode, "ERR_NO_CUDA");
            snprintf(errbuf, errsz, "NCCL_COMM_SYNC requires a CUDA backend");
            return -1;
        }
        if (st->poisoned) {
            strcpy(errcode, "ERR_SESSION_POISONED");
            snprintf(errbuf, errsz, "NCCL_COMM_SYNC: session poisoned after prior CUDA error");
            return -1;
        }
        if (!rt_dma_sync_all(st) || !rt_streams_wait_comm(st, false)) {
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_TIMEOUT");
            snprintf(errbuf, errsz, "NCCL_COMM_SYNC failed or timed out");
            return -1;
        }
        return 1;
    }
    case 14:
    case 16: { /* NCCL_ALLREDUCE_ASYNC / NCCL_REDUCESCATTER_ASYNC */
        if (ntoks != 9 || !rt_parse_int(toks[3], &a0) || !rt_parse_u64(toks[4], &h0) || !rt_parse_u64(toks[5], &h1) ||
            !rt_parse_int(toks[7], &a1) || !rt_parse_int(toks[8], &a2)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "%s expects pg_id in_h out_h op wait_eid done_eid", verb);
            return -1;
        }
        return rt_streams_nccl_async_op(st, vid == 14 ? 1 : 3, a0, h0, h1, toks[6], 0, a1, a2, errcode, errbuf, errsz)
                   ? 1
                   : -1;
    }
    case 15: { /* NCCL_ALLGATHER_ASYNC */
        if (ntoks != 8 || !rt_parse_int(toks[3], &a0) || !rt_parse_u64(toks[4], &h0) || !rt_parse_u64(toks[5], &h1) ||
            !rt_parse_int(toks[6], &a1) || !rt_parse_int(toks[7], &a2)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "NCCL_ALLGATHER_ASYNC expects pg_id in_h out_h wait_eid done_eid");
            return -1;
        }
        return rt_streams_nccl_async_op(st, 2, a0, h0, h1, NULL, 0, a1, a2, errcode, errbuf, errsz) ? 1 : -1;
    }
    case 17: { /* NCCL_BROADCAST_ASYNC */
        if (ntoks != 9 || !rt_parse_int(toks[3], &a0) || !rt_parse_u64(toks[4], &h0) || !rt_parse_u64(toks[5], &h1) ||
            !rt_parse_int(toks[6], &a3) || !rt_parse_int(toks[7], &a1) || !rt_parse_int(toks[8], &a2)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "NCCL_BROADCAST_ASYNC expects pg_id in_h out_h root wait_eid done_eid");
            return -1;
        }
        return rt_streams_nccl_async_op(st, 4, a0, h0, h1, NULL, a3, a1, a2, errcode, errbuf, errsz) ? 1 : -1;
    }
    case 18:
    case 19:
    case 20:
    case 21:
        return rt_streams_dispatch_bucket(st, (int)vid, toks, ntoks, errcode, errbuf, errsz);
    case 22:
    case 24: { /* NCCL_ALLREDUCE_CAPTURE / NCCL_REDUCESCATTER_CAPTURE */
        if (ntoks != 7 || !rt_parse_int(toks[3], &a0) || !rt_parse_u64(toks[4], &h0) || !rt_parse_u64(toks[5], &h1)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "%s expects pg_id in_h out_h op", verb);
            return -1;
        }
        return rt_streams_nccl_capture_op(st, vid == 22 ? 1 : 3, a0, h0, h1, toks[6], payload, payload_sz, errcode,
                                          errbuf, errsz)
                   ? 1
                   : -1;
    }
    case 23: { /* NCCL_ALLGATHER_CAPTURE */
        if (ntoks != 6 || !rt_parse_int(toks[3], &a0) || !rt_parse_u64(toks[4], &h0) || !rt_parse_u64(toks[5], &h1)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "NCCL_ALLGATHER_CAPTURE expects pg_id in_h out_h");
            return -1;
        }
        return rt_streams_nccl_capture_op(st, 2, a0, h0, h1, NULL, payload, payload_sz, errcode, errbuf, errsz) ? 1
                                                                                                                : -1;
    }
    case 25: { /* NCCL_ALLREDUCE_RMSNORM_CAPTURE */
        char *ep = NULL;
        errno = 0;
        double eps_d = (ntoks == 11) ? strtod(toks[10], &ep) : 0.0;
        if (ntoks != 11 || !rt_parse_int(toks[3], &a0) || !rt_parse_u64(toks[4], &h0) || !rt_parse_u64(toks[5], &h1) ||
            !rt_parse_u64(toks[6], &h2) || !rt_parse_u64(toks[7], &h3) || !rt_parse_u64(toks[8], &h4) ||
            !rt_parse_u64(toks[9], &h5) || errno != 0 || ep == toks[10] || !ep || *ep != '\0') {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz,
                     "NCCL_ALLREDUCE_RMSNORM_CAPTURE expects pg_id in_h res_h weight_h out_h rows cols eps");
            return -1;
        }
        return rt_streams_nccl_ar_rmsnorm_capture(st, a0, h0, h1, h2, h3, h4, h5, (float)eps_d, payload, payload_sz,
                                                  errcode, errbuf, errsz)
                   ? 1
                   : -1;
    }
    default:
        return 0;
    }
}

static inline bool rt_streams_is_comm(const RtCudaStreamsState *ss, CUstream s) {
    return ss && s && s == ss->comm_stream;
}

/* rt_dist.h hook: true iff neither the comm stream nor any per-group comm lane has queued work, so the one-shot
 * arena (owned by the compute stream) is never reused while a lane collective may still run (fail closed: a
 * query error counts as busy). */
static bool rt_streams_comm_idle(RtState *st) {
    if (!st || !st->is_cuda || !st->cu.loaded) return true;
    RtCudaStreamsState *ss = st->streams_state ? (RtCudaStreamsState *)st->streams_state : NULL;
    if (!ss && g_nccl_comm_stream_active <= 0) return true;
    rt_nccl_p2p_resolve(st);
    if (!g_nccl_p2p.cuStreamQuery) return false;
    if (ss) {
        if (ss->comm_stream && g_nccl_p2p.cuStreamQuery(ss->comm_stream) != CUDA_SUCCESS) return false;
        for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i)
            if (ss->lanes[i].stream && g_nccl_p2p.cuStreamQuery(ss->lanes[i].stream) != CUDA_SUCCESS) return false;
    }
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i)
        if (g_dist_groups[i].active && g_dist_groups[i].nccl_comm_stream && !rt_dist_group_foreign(i) &&
            g_nccl_p2p.cuStreamQuery(g_dist_groups[i].nccl_comm_stream) != CUDA_SUCCESS)
            return false;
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

static bool rt_streams_ensure_lane(RtState *st, RtCudaStreamsState *ss, int pg_id, char *errcode, char *errbuf,
                                   size_t errsz) {
    if (pg_id < 0 || pg_id >= RT_MAX_DIST_GROUPS) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid pg_id %d for comm lane", pg_id);
    if (ss->lanes[pg_id].stream) return true;
    if (!rt_streams_ensure_comm(st, ss, errcode, errbuf, errsz)) return false;
    CUstream s = NULL;
    CUresult r = CUDA_SUCCESS;
    if (ss->cuStreamCreateWithPriority)
        r = ss->cuStreamCreateWithPriority(&s, 1u, ss->prio_greatest);
    else if (st->cu.cuStreamCreate)
        r = st->cu.cuStreamCreate(&s, 1u);
    ss->lanes[pg_id].stream = (r == CUDA_SUCCESS && s) ? s : ss->comm_stream;
    return true;
}

static inline void rt_streams_lane_mark(RtState *st, RtCudaStreamsState *ss, int pg_id) {
    (void)st;
    (void)ss;
    (void)pg_id;
}
static inline void rt_streams_note_group_op(RtState *st, RtCudaStreamsState *ss, int pg_id) {
    (void)st;
    (void)ss;
    (void)pg_id;
}

static bool rt_streams_record_done_on_lane(RtState *st, RtCudaStreamsState *ss, int pg_id, int done_eid, char *errcode,
                                           char *errbuf, size_t errsz) {
    if (done_eid <= 0) return true;
    CUstream s = (pg_id >= 0 && pg_id < RT_MAX_DIST_GROUPS && ss->lanes[pg_id].stream) ? ss->lanes[pg_id].stream
                                                                                       : ss->comm_stream;
    return rt_streams_record_event_on(st, ss, s, done_eid, errcode, errbuf, errsz);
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
    RtCudaStreamsState *ss = rt_streams_ensure(st, errcode, errbuf, errsz);
    if (!ss) return false;
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    if (!pg->is_nccl || !pg->nccl_comm || !g_nccl.loaded || !g_nccl.ncclAllReduce)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                            "lane allreduce requires an active nccl process group");
    if (!rt_streams_check_event_opt(ss, wait_eid, "wait", errcode, errbuf, errsz) ||
        !rt_streams_check_event_opt(ss, done_eid, "done", errcode, errbuf, errsz) ||
        !rt_streams_ensure_lane(st, ss, pg_id, errcode, errbuf, errsz))
        return false;
    CUstream lane_s = ss->lanes[pg_id].stream;
    if (join_compute) {
        if (!ss->cuStreamWaitEvent || !st->cu.cuEventRecord ||
            ((!ss->range_pre_ev || !ss->range_post_ev) && !st->cu.cuEventCreate))
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA_OP",
                                "PT_AR_RANGE compute join unavailable: missing CUDA event/wait symbol");
        CUresult er = CUDA_SUCCESS;
        if (!ss->range_pre_ev &&
            ((er = st->cu.cuEventCreate(&ss->range_pre_ev, 2u)) != CUDA_SUCCESS || !ss->range_pre_ev)) {
            ss->range_pre_ev = NULL;
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA_OP", "cuEventCreate(range_pre_ev) failed: %d",
                                (int)er);
        }
        if (!ss->range_post_ev &&
            ((er = st->cu.cuEventCreate(&ss->range_post_ev, 2u)) != CUDA_SUCCESS || !ss->range_post_ev)) {
            ss->range_post_ev = NULL;
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA_OP", "cuEventCreate(range_post_ev) failed: %d",
                                (int)er);
        }
        if ((er = st->cu.cuEventRecord(ss->range_pre_ev, st->cu.stream)) != CUDA_SUCCESS ||
            (er = ss->cuStreamWaitEvent(lane_s, ss->range_pre_ev, 0)) != CUDA_SUCCESS)
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA_OP", "PT_AR_RANGE pre-join failed: %d", (int)er);
    }
    if (wait_eid > 0 && !rt_streams_wait_event_on(st, ss, lane_s, wait_eid, errcode, errbuf, errsz)) return false;
    ss->comm_seq++;
    ss->lanes[pg_id].seq++;
    if (count > 0) {
        void *p = (void *)(uintptr_t)ptr;
        ncclResult_t nr = g_nccl.ncclAllReduce(p, p, count, ndt, nop, pg->nccl_comm, lane_s);
        if (nr != ncclSuccess) {
            rt_nccl_abort_comm(pg);
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_NCCL", "ncclAllReduce (lane range) failed: %d",
                                (int)nr);
        }
    }
    if (join_compute) {
        CUresult er = st->cu.cuEventRecord(ss->range_post_ev, lane_s);
        if (er == CUDA_SUCCESS) er = ss->cuStreamWaitEvent(st->cu.stream, ss->range_post_ev, 0);
        if (er != CUDA_SUCCESS)
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA_OP", "PT_AR_RANGE post-join failed: %d", (int)er);
    }
    return rt_streams_record_done_on_lane(st, ss, pg_id, done_eid, errcode, errbuf, errsz);
}

static inline bool rt_nccl_alltoall_async_unused(RtState *st, int pg_id, uint64_t in_h, uint64_t out_h, int wait_eid,
                                                 int done_eid, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "NCCL_ALLTOALL_ASYNC is not allowed during CUDA Graph capture");
    RtCudaStreamsState *ss = rt_streams_ensure(st, errcode, errbuf, errsz);
    if (!ss) return false;
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg || !pg->is_nccl || !pg->nccl_comm || !g_nccl.loaded) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "NCCL_ALLTOALL_ASYNC requires an active nccl process group");
    rt_nccl_p2p_resolve(st);
    if (!g_nccl_p2p.ncclGroupStart || !g_nccl_p2p.ncclGroupEnd || !g_nccl_p2p.ncclSend || !g_nccl_p2p.ncclRecv)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "NCCL P2P symbols unavailable for NCCL_ALLTOALL_ASYNC");
    if (!rt_streams_check_event_opt(ss, wait_eid, "wait", errcode, errbuf, errsz) ||
        !rt_streams_check_event_opt(ss, done_eid, "done", errcode, errbuf, errsz)) return false;
    RtSlot *in = NULL, *out = NULL;
    ncclDataType_t ndt = ncclFloat32;
    ncclRedOp_t nop = ncclSum;
    RtStmCollPlan pl;
    if (!rt_streams_validate_single_coll(st, 5, pg, in_h, out_h, NULL, 0, &in, &out, &ndt, &nop, &pl, errcode, errbuf,
                                         errsz) ||
        !rt_streams_ensure_lane(st, ss, pg_id, errcode, errbuf, errsz))
        return false;
    CUstream cstream = ss->lanes[pg_id].stream;
    if (!rt_streams_wait_event_on(st, ss, cstream, wait_eid, errcode, errbuf, errsz)) return false;
    ss->comm_seq++;
    ss->lanes[pg_id].seq++;
    size_t chunk_elems = (size_t)pl.count, chunk_bytes = chunk_elems * rt_dtype_size(in->dtype);
    if (chunk_elems > 0) {
        ncclResult_t nr = g_nccl_p2p.ncclGroupStart();
        for (int p = 0; p < pg->world_size && nr == ncclSuccess; ++p) {
            nr = g_nccl_p2p.ncclSend((const void *)(uintptr_t)(in->dev_ptr + (size_t)p * chunk_bytes), chunk_elems, ndt,
                                     p, pg->nccl_comm, cstream);
            if (nr == ncclSuccess)
                nr = g_nccl_p2p.ncclRecv((void *)(uintptr_t)(out->dev_ptr + (size_t)p * chunk_bytes), chunk_elems, ndt,
                                         p, pg->nccl_comm, cstream);
        }
        if (nr == ncclSuccess)
            nr = g_nccl_p2p.ncclGroupEnd();
        else
            (void)g_nccl_p2p.ncclGroupEnd();
        if (nr != ncclSuccess) {
            rt_nccl_abort_comm(pg);
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_NCCL", "NCCL_ALLTOALL_ASYNC failed: %d", (int)nr);
        }
    }
    return rt_streams_record_done_on_lane(st, ss, pg_id, done_eid, errcode, errbuf, errsz);
}

#endif /* ALIEN_ML_RT_CUDA_STREAMS_H */
