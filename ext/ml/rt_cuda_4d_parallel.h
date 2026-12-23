#ifndef ALIEN_ML_RT_CUDA_4D_PARALLEL_H
#define ALIEN_ML_RT_CUDA_4D_PARALLEL_H

/* -------------------------------------------------------------------------
 * 4D Parallelism Runtime Extension for alien-ml-rt:
 *   - NCCL_P2P_ASYNC pg wait_eid done_eid n_ops dir0 peer0 h0 ...
 *     Non-blocking grouped NCCL point-to-point send/recv of 1..4 arbitrary
 *     (dir, peer, handle) ops inside one ncclGroupStart/ncclGroupEnd on
 *     group pg's dedicated high-priority comm lane.
 *     Supports 1F1B and Interleaved 1F1B (V >= 2) schedules including
 *     simultaneous 4-way (send_fwd, recv_fwd, send_bwd, recv_bwd) exchanges
 *     with CUDA event synchronization and bounded NCCL_COMM_SYNC teardown.
 * ------------------------------------------------------------------------- */

#include "rt_common.h"

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#ifndef ALIEN_ML_HAVE_C9B_DIST_LEAVES
#error "4D P2P requires ALIEN_ML_HAVE_C9B_DIST_LEAVES"
#endif
#endif
#define RT_4D_P2P_MAX_OPS 4
_Static_assert(RT_4D_P2P_MAX_OPS == 4 && sizeof(RtSlot *) == 8 && sizeof(int) == 4, "C9B P2P ABI");
extern int64_t c9b_p2p_count(int64_t, int64_t);
extern int64_t c9b_peer(int64_t, int64_t, int64_t, int64_t);
extern int64_t c9b_alias(RtSlot *const *, int64_t, const int *, int64_t, int64_t);

static bool rt_nccl_p2p_async(RtState *st, int pg_id, int wait_eid, int done_eid, int n_ops,
                              const int *dirs, const int *peers, const uint64_t *handles,
                              char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded) {
        strcpy(errcode, "ERR_UNSUPPORTED");
        snprintf(errbuf, errsz, "NCCL_P2P_ASYNC requires a CUDA session");
        return false;
    }
    if (st->cu.is_capturing) {
        strcpy(errcode, "ERR_CAPTURE");
        snprintf(errbuf, errsz, "NCCL_P2P_ASYNC is not allowed during CUDA Graph capture");
        return false;
    }
    if (!c9b_p2p_count(n_ops, 0)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "NCCL_P2P_ASYNC supports 1..%d ops", RT_4D_P2P_MAX_OPS);
        return false;
    }
    RtCudaStreamsState *ss = rt_streams_ensure(st, errcode, errbuf, errsz);
    if (!ss) return false;
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    if (!pg->is_nccl || !pg->nccl_comm || !g_nccl.loaded) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "NCCL_P2P_ASYNC requires an active nccl process group");
        return false;
    }
    rt_nccl_p2p_resolve(st);
    if (!g_nccl_p2p.ncclGroupStart || !g_nccl_p2p.ncclGroupEnd ||
        !g_nccl_p2p.ncclSend || !g_nccl_p2p.ncclRecv) {
        strcpy(errcode, "ERR_UNSUPPORTED");
        snprintf(errbuf, errsz, "NCCL P2P symbols unavailable for NCCL_P2P_ASYNC");
        return false;
    }
    if (!rt_streams_check_event_opt(ss, wait_eid, "wait", errcode, errbuf, errsz) ||
        !rt_streams_check_event_opt(ss, done_eid, "done", errcode, errbuf, errsz)) {
        return false;
    }
    int world = pg->world_size;
    RtSlot *slots[RT_4D_P2P_MAX_OPS];
    ncclDataType_t ndts[RT_4D_P2P_MAX_OPS];
    bool have_data = false;
    for (int i = 0; i < n_ops; ++i) {
        if (!c9b_peer(dirs[i], peers[i], pg->rank, world)) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "NCCL_P2P_ASYNC invalid dir/peer at op %d (peer=%d rank=%d world=%d)",
                     i, peers[i], pg->rank, world);
            return false;
        }
        slots[i] = rt_lookup_handle(st, handles[i]);
        if (!slots[i]) {
            strcpy(errcode, "ERR_STALE_HANDLE");
            snprintf(errbuf, errsz, "NCCL_P2P_ASYNC stale handle at op %d", i);
            return false;
        }
        if (!slots[i]->is_cuda) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "NCCL_P2P_ASYNC requires CUDA slots");
            return false;
        }
        if (!rt_dtype_to_nccl(slots[i]->dtype, &ndts[i])) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "NCCL_P2P_ASYNC unsupported NCCL dtype");
            return false;
        }
        if (c9b_alias(slots, sizeof(slots), dirs, n_ops * sizeof(*dirs), i)) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "NCCL_P2P_ASYNC recv slot aliases another op in same group");
            return false;
        }
        have_data |= slots[i]->numel > 0;
    }

    if (!rt_streams_ensure_lane(st, ss, pg_id, errcode, errbuf, errsz)) return false;
    RtCommLane *lane = &ss->lanes[pg_id];
    if (!rt_streams_wait_event_on(st, ss, lane->stream, wait_eid, errcode, errbuf, errsz)) return false;
    ss->comm_seq++;
    lane->seq++;
    rt_streams_lane_mark(st, ss, pg_id);

    CUstream cstream = lane->stream;
    if (have_data) {
        bool ok = (g_nccl_p2p.ncclGroupStart() == ncclSuccess);
        if (ok) {
            for (int i = 0; i < n_ops; ++i) {
                if (slots[i]->numel <= 0) continue;
                if (dirs[i] == 0) {
                    if (g_nccl_p2p.ncclSend((const void *)(uintptr_t)slots[i]->dev_ptr, (size_t)slots[i]->numel,
                                            ndts[i], peers[i], pg->nccl_comm, cstream) != ncclSuccess) ok = false;
                } else {
                    if (g_nccl_p2p.ncclRecv((void *)(uintptr_t)slots[i]->dev_ptr, (size_t)slots[i]->numel,
                                            ndts[i], peers[i], pg->nccl_comm, cstream) != ncclSuccess) ok = false;
                }
            }
            if (g_nccl_p2p.ncclGroupEnd() != ncclSuccess) ok = false;
        }
        if (!ok) {
            rt_nccl_abort_comm(pg);
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL");
            snprintf(errbuf, errsz, "NCCL_P2P_ASYNC grouped send/recv failed");
            return false;
        }
    }
    rt_streams_note_group_op(st, ss, pg_id);
    return rt_streams_record_done_on_lane(st, ss, pg_id, done_eid, errcode, errbuf, errsz);
}

static int rt_cuda_4d_parallel_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                            char *payload, size_t payload_sz,
                                            char *errcode, char *errbuf, size_t errsz) {
    (void)payload;
    (void)payload_sz;
    if (strcmp(verb, "NCCL_P2P_ASYNC") != 0) return 0;
    int pg_id = 0, wait_eid = 0, done_eid = 0, n_ops = 0;
    if (ntoks < 7 || !rt_parse_int(toks[3], &pg_id) || !rt_parse_int(toks[4], &wait_eid) ||
        !rt_parse_int(toks[5], &done_eid) || !rt_parse_int(toks[6], &n_ops) ||
        !c9b_p2p_count(n_ops, ntoks)) {
        strcpy(errcode, "ERR_PARSE");
        snprintf(errbuf, errsz, "NCCL_P2P_ASYNC expects pg wait_eid done_eid n_ops (s|r peer h)...");
        return -1;
    }
    int dirs[RT_4D_P2P_MAX_OPS];
    int peers[RT_4D_P2P_MAX_OPS];
    uint64_t handles[RT_4D_P2P_MAX_OPS];
    for (int i = 0; i < n_ops; ++i) {
        const char *ds = toks[7 + 3 * i];
        if (strcmp(ds, "s") == 0) dirs[i] = 0;
        else if (strcmp(ds, "r") == 0) dirs[i] = 1;
        else {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "NCCL_P2P_ASYNC dir must be 's' or 'r'");
            return -1;
        }
        if (!rt_parse_int(toks[8 + 3 * i], &peers[i]) || !rt_parse_u64(toks[9 + 3 * i], &handles[i])) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "NCCL_P2P_ASYNC invalid peer or handle");
            return -1;
        }
    }
    return rt_nccl_p2p_async(st, pg_id, wait_eid, done_eid, n_ops, dirs, peers, handles,
                             errcode, errbuf, errsz) ? 1 : -1;
}

#endif /* ALIEN_ML_RT_CUDA_4D_PARALLEL_H */
