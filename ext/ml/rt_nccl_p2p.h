#ifndef ALIEN_ML_RT_NCCL_P2P_H
#define ALIEN_ML_RT_NCCL_P2P_H

/* rt_nccl_p2p.h -- NCCL point-to-point and multi-group extensions for alien-ml-rt.
 *
 *  - DIST_SEND / DIST_RECV / DIST_SENDRECV: ncclSend/ncclRecv always issued inside
 *    ncclGroupStart/ncclGroupEnd, so simultaneous bidirectional exchanges (1F1B
 *    pipeline steady state, ring shifts) can never deadlock on stream ordering.
 *  - DIST_ALLTOALL: grouped all-to-all (W-1 send/recv pairs + local self copy).
 *  - DIST_SPLIT: 2D-mesh sub-communicators.  ncclCommSplit only exists in
 *    NCCL >= 2.18, so the split is emulated over the parent communicator: an
 *    in-place ncclAllGather of (color, key), then of each sub-group leader's
 *    ncclUniqueId, then one ncclCommInitRank per rank.  No extra TCP ports.
 *  - Uneven-count NCCL ALLGATHER / REDUCESCATTER (floor shards used by ZeRO-1 and
 *    FSDP when numel % W != 0) via grouped ncclBroadcast / ncclReduce.
 *  - Bounded NCCL completion waits: cuStreamQuery polling with the group timeout
 *    plus ncclCommGetAsyncError; on expiry the communicator is aborted with
 *    ncclCommAbort and the RPC fails with ERR_DIST_TIMEOUT instead of hanging.
 *    Like the TCP backend, DIST_INIT timeout_ms bounds every collective of the group;
 *    ALIEN_ML_NCCL_TIMEOUT_MS overrides it for NCCL waits (0 = unbounded, legacy).
 *  - Eager P2P pre-connection: NCCL 2.10 connects send/recv lazily inside the
 *    host-blocking ncclGroupEnd, which no stream wait can bound.  Groups of up to
 *    RT_NCCL_PRECONNECT_MAX_WORLD ranks therefore exchange one element with every
 *    peer right after ncclCommInitRank (all ranks are known present then), so later
 *    P2P and all-to-all calls only ever block on the stream, where the timeout applies.
 *
 * All optional NCCL entry points are resolved lazily from the already-loaded
 * libnccl handle, so older/mock NCCL libraries keep working for the base verbs.
 * Included at the end of rt_dist.h (the guard makes direct inclusion safe too). */

#include "rt_dist.h"

#define NCCL_P2P_SEND_RECV 1
#define NCCL_ALL_TO_ALL 1
#define RT_NCCL_SPLIT_NOCOLOR (-1)
#define RT_CUDA_ERROR_NOT_READY 600
#define RT_NCCL_UID_BYTES ((int64_t)sizeof(ncclUniqueId))
#define RT_NCCL_PRECONNECT_MAX_WORLD 16

typedef struct {
    bool tried;
    bool p2p_ok;
    int version;
    ncclResult_t (*ncclSend)(const void *, size_t, ncclDataType_t, int, ncclComm_t, CUstream);
    ncclResult_t (*ncclRecv)(void *, size_t, ncclDataType_t, int, ncclComm_t, CUstream);
    ncclResult_t (*ncclGroupStart)(void);
    ncclResult_t (*ncclGroupEnd)(void);
    ncclResult_t (*ncclReduce)(const void *, void *, size_t, ncclDataType_t, ncclRedOp_t, int,
                               ncclComm_t, CUstream);
    ncclResult_t (*ncclCommAbort)(ncclComm_t);
    ncclResult_t (*ncclCommGetAsyncError)(ncclComm_t, ncclResult_t *);
    ncclResult_t (*ncclGetVersion)(int *);
    bool cu_tried;
    CUresult (*cuStreamQuery)(CUstream);
} RtNcclP2pApi;

static RtNcclP2pApi g_nccl_p2p;

/* Resolves optional NCCL/CUDA entry points once; never fails the base NCCL load. */
static void rt_nccl_p2p_resolve(RtState *st) {
    if (!g_nccl_p2p.tried && g_nccl.loaded && g_nccl.dl_handle) {
        void *h = g_nccl.dl_handle;
        g_nccl_p2p.tried = true;
        bool ok = true;
        ok = rt_nccl_load_sym(h, "ncclSend", &g_nccl_p2p.ncclSend) && ok;
        ok = rt_nccl_load_sym(h, "ncclRecv", &g_nccl_p2p.ncclRecv) && ok;
        ok = rt_nccl_load_sym(h, "ncclGroupStart", &g_nccl_p2p.ncclGroupStart) && ok;
        ok = rt_nccl_load_sym(h, "ncclGroupEnd", &g_nccl_p2p.ncclGroupEnd) && ok;
        g_nccl_p2p.p2p_ok = ok;
        (void)rt_nccl_load_sym(h, "ncclReduce", &g_nccl_p2p.ncclReduce);
        (void)rt_nccl_load_sym(h, "ncclCommAbort", &g_nccl_p2p.ncclCommAbort);
        (void)rt_nccl_load_sym(h, "ncclCommGetAsyncError", &g_nccl_p2p.ncclCommGetAsyncError);
        (void)rt_nccl_load_sym(h, "ncclGetVersion", &g_nccl_p2p.ncclGetVersion);
        if (g_nccl_p2p.ncclGetVersion) {
            int v = 0;
            if (g_nccl_p2p.ncclGetVersion(&v) == ncclSuccess) g_nccl_p2p.version = v;
        }
    }
    if (!g_nccl_p2p.cu_tried && st && st->is_cuda && st->cu.loaded && st->cu.dl_handle) {
        g_nccl_p2p.cu_tried = true;
        void *sym = dlsym(st->cu.dl_handle, "cuStreamQuery");
        if (sym) memcpy(&g_nccl_p2p.cuStreamQuery, &sym, sizeof(sym));
    }
}

static inline void *rt_p2p_slot_ptr(const RtSlot *s) {
    return s->is_cuda ? (void *)(uintptr_t)s->dev_ptr : s->host_ptr;
}

static inline void *rt_p2p_ptr_off(void *base, size_t off) {
    return (void *)((uint8_t *)base + off);
}

/* Aborts (not destroys) a group's NCCL communicator: safe with operations in flight.
 * The group stays allocated (aborted) until DIST_DESTROY or session cleanup. */
static void rt_nccl_abort_comm(RtDistGroup *pg) {
    if (!pg) return;
    rt_nccl_p2p_resolve(NULL);
    rt_dist_abort_group(pg);
    if (pg->is_nccl && pg->nccl_comm) {
        if (g_nccl_p2p.ncclCommAbort) (void)g_nccl_p2p.ncclCommAbort(pg->nccl_comm);
        else if (g_nccl.ncclCommDestroy) (void)g_nccl.ncclCommDestroy(pg->nccl_comm);
        pg->nccl_comm = NULL;
    }
}

/* Aborts pg after an NCCL call failed part-way (a failing ncclGroupEnd may already have
 * launched some kernels), then drains the session stream, bounded, so callers never return
 * buffers those kernels still touch to the device pool. A stream that does not drain poisons. */
static void rt_nccl_abort_drain(RtState *st, RtDistGroup *pg) {
    rt_nccl_abort_comm(pg);
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_capturing || st->poisoned) return;
    rt_nccl_p2p_resolve(st);
    if (!g_nccl_p2p.cuStreamQuery) {
        (void)rt_cuda_sync(st); /* Aborted NCCL kernels exit; a failed sync poisons. */
        return;
    }
    int64_t started = dist_now_ms();
    for (;;) {
        CUresult q = g_nccl_p2p.cuStreamQuery(st->cu.stream);
        if (q == CUDA_SUCCESS) return;
        if (q != RT_CUDA_ERROR_NOT_READY || dist_now_ms() - started >= 10000) {
            st->poisoned = true;
            return;
        }
        struct timespec sl = { 0, 100000L };
        nanosleep(&sl, NULL);
    }
}

/* Parses ALIEN_ML_NCCL_TIMEOUT_MS (0 = unbounded); malformed or out-of-range values keep dflt. */
static int64_t rt_nccl_timeout_override(int64_t dflt) {
    const char *ov = getenv("ALIEN_ML_NCCL_TIMEOUT_MS");
    if (!ov || ov[0] == '\0') return dflt;
    char *end = NULL;
    errno = 0;
    long long v = strtoll(ov, &end, 10);
    return (errno == 0 && end != ov && *end == '\0' && v >= 0) ? (int64_t)v : dflt;
}

/* Waits for the session stream with the group's timeout instead of an unbounded
 * cuStreamSynchronize.  A peer that never posts its matching operation (schedule
 * mismatch, crashed rank) aborts the communicator and yields ERR_DIST_TIMEOUT. */
static bool rt_nccl_wait(RtState *st, RtDistGroup *pg, const char *what,
                         char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda) return true;
    if (st->cu.is_capturing) {
        /* Waiting on a capturing stream is illegal; refuse without poisoning (S7 rt_cuda_sync). */
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "%s: NCCL wait is not allowed during CUDA Graph capture", what);
        return false;
    }
    rt_nccl_p2p_resolve(st);
    if (!g_nccl_p2p.cuStreamQuery) {
        if (rt_cuda_sync(st) != CUDA_SUCCESS) {
            rt_dist_abort_group(pg);
            strcpy(errcode, "ERR_SESSION_POISONED");
            snprintf(errbuf, errsz, "cuStreamSynchronize failed after %s", what);
            return false;
        }
        return true;
    }
    int64_t timeout = rt_nccl_timeout_override((pg && pg->timeout_ms > 0) ? (int64_t)pg->timeout_ms : 5000);
    /* Elapsed-time comparison: now + timeout would overflow int64 for a huge override. */
    int64_t started = dist_now_ms();
    int64_t err_since = -1;
    for (uint64_t it = 0;; ++it) {
        CUresult r = g_nccl_p2p.cuStreamQuery(st->cu.stream);
        if (r == CUDA_SUCCESS) {
            st->cuda_syncs++;
            return true;
        }
        if (r != RT_CUDA_ERROR_NOT_READY) {
            st->poisoned = true;
            rt_dist_abort_group(pg);
            strcpy(errcode, "ERR_SESSION_POISONED");
            snprintf(errbuf, errsz, "CUDA stream fault (%d) during %s", (int)r, what);
            return false;
        }
        if ((it & 63) != 63) {
            if (it > 4096) {
                struct timespec sl = { 0, 20000L };
                nanosleep(&sl, NULL);
            }
            continue;
        }
        ncclResult_t ae = ncclSuccess;
        bool async_err = pg && pg->nccl_comm && g_nccl_p2p.ncclCommGetAsyncError &&
                         g_nccl_p2p.ncclCommGetAsyncError(pg->nccl_comm, &ae) == ncclSuccess &&
                         ae != ncclSuccess;
        int64_t now = dist_now_ms();
        bool expired = timeout > 0 && now - started >= timeout;
        /* A peer that finished this collective and already tore its communicator down raises an
         * async error here while our kernel is about to complete (S7): give the stream a short
         * grace window before treating the error as fatal. */
        if (async_err && err_since < 0) err_since = now;
        if (async_err && now - err_since < 1000 && !expired) async_err = false;
        if (!async_err && !expired) continue;
        /* Aborted NCCL kernels exit; drain the stream with a second bounded wait. */
        rt_nccl_abort_drain(st, pg);
        strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED"
                                     : (async_err ? "ERR_DIST_NCCL" : "ERR_DIST_TIMEOUT"));
        snprintf(errbuf, errsz, "%s %s after %" PRId64 " ms; communicator aborted", what,
                 async_err ? "hit an NCCL async error" : "timed out (peer never matched)", now - started);
        return false;
    }
}

/* Resolves an active NCCL group with P2P entry points, rejecting TCP groups and capture. */
static RtDistGroup *rt_p2p_group(RtState *st, int pg_id, char *errcode, char *errbuf, size_t errsz) {
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return NULL;
    if (!pg->is_nccl) {
        strcpy(errcode, "ERR_UNSUPPORTED");
        snprintf(errbuf, errsz, "P2P/all-to-all/split require a nccl process group (pg %d is tcp)", pg_id);
        return NULL;
    }
    if (!pg->nccl_comm) {
        strcpy(errcode, "ERR_DIST_GROUP_ABORTED");
        snprintf(errbuf, errsz, "process group %d has no live NCCL communicator", pg_id);
        return NULL;
    }
    rt_nccl_p2p_resolve(st);
    if (!g_nccl_p2p.p2p_ok) {
        strcpy(errcode, "ERR_DIST_NCCL");
        snprintf(errbuf, errsz, "NCCL library lacks ncclSend/ncclRecv/ncclGroupStart/ncclGroupEnd");
        return NULL;
    }
    if (st && st->is_cuda && st->cu.is_capturing) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "NCCL P2P is not allowed during CUDA graph capture");
        return NULL;
    }
    return pg;
}

/* Allocates a scratch slot and fills it from host memory (device or host session). */
static int rt_p2p_scratch(RtState *st, RtDtype dt, int64_t numel, const void *init, size_t init_off,
                          size_t init_bytes, char *errcode, char *errbuf, size_t errsz) {
    uint64_t h = 0;
    int slot = rt_alloc_slot(st, dt, numel, &h, errbuf, errsz);
    if (slot < 0) {
        strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
        return -1;
    }
    RtSlot *s = &st->slots[slot];
    if (init && init_bytes > 0) {
        if (s->is_cuda) {
            /* A pageable legacy-stream HtoD can return before its DMA lands, and a non-blocking
             * session stream (STREAM_SET) does not wait for it: order the upload on that stream. */
            CUresult cr = st->cu.cuMemcpyHtoDAsync_v2
                ? st->cu.cuMemcpyHtoDAsync_v2(s->dev_ptr + init_off, init, init_bytes, st->cu.stream)
                : st->cu.cuMemcpyHtoD_v2(s->dev_ptr + init_off, init, init_bytes);
            if (cr != CUDA_SUCCESS) {
                rt_free_slot_idx(st, slot);
                strcpy(errcode, "ERR_CUDA");
                snprintf(errbuf, errsz, "cuMemcpyHtoD_v2 failed for NCCL scratch");
                return -1;
            }
        } else {
            memcpy((uint8_t *)s->host_ptr + init_off, init, init_bytes);
        }
    }
    return slot;
}

/* Copies a (synchronized) scratch slot back to host memory. */
static bool rt_p2p_scratch_read(RtState *st, int slot, void *dst, size_t nbytes,
                                char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s = &st->slots[slot];
    if (nbytes == 0) return true;
    if (s->is_cuda) {
        if (st->cu.cuMemcpyDtoH_v2(dst, s->dev_ptr, nbytes) != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "cuMemcpyDtoH_v2 failed for NCCL scratch");
            return false;
        }
    } else {
        memcpy(dst, s->host_ptr, nbytes);
    }
    return true;
}

/* In-place ncclAllGather of `per_rank` elements per rank over pg into host `out`
 * (W * per_rank * es bytes), with this rank's contribution taken from `mine`. */
static bool rt_nccl_host_allgather(RtState *st, RtDistGroup *pg, RtDtype dt, ncclDataType_t ndt,
                                   int64_t per_rank, const void *mine, void *out,
                                   char *errcode, char *errbuf, size_t errsz) {
    int W = pg->world_size;
    size_t es = rt_dtype_size(dt);
    size_t chunk = (size_t)per_rank * es;
    int slot = rt_p2p_scratch(st, dt, per_rank * (int64_t)W, mine, chunk * (size_t)pg->rank, chunk,
                              errcode, errbuf, errsz);
    if (slot < 0) {
        /* Peers are entering this collective: abort so this rank's comm cannot drift out of step. */
        rt_nccl_abort_comm(pg);
        return false;
    }
    void *base = rt_p2p_slot_ptr(&st->slots[slot]);
    CUstream stream = (st && st->is_cuda) ? st->cu.stream : NULL;
    if (g_nccl.ncclAllGather(rt_p2p_ptr_off(base, chunk * (size_t)pg->rank), base, (size_t)per_rank,
                             ndt, pg->nccl_comm, stream) != ncclSuccess) {
        rt_nccl_abort_drain(st, pg);
        rt_free_slot_idx(st, slot);
        strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL");
        snprintf(errbuf, errsz, "ncclAllGather (metadata exchange) failed");
        return false;
    }
    if (!rt_nccl_wait(st, pg, "ncclAllGather metadata exchange", errcode, errbuf, errsz)) {
        rt_free_slot_idx(st, slot);
        return false;
    }
    bool ok = rt_p2p_scratch_read(st, slot, out, chunk * (size_t)W, errcode, errbuf, errsz);
    rt_free_slot_idx(st, slot);
    return ok;
}

/* -------------------------------------------------------------------------
 * Uneven-count NCCL collectives (called from rt_dist.h NCCL branches)
 * ------------------------------------------------------------------------- */

/* Rank-order NCCL all-gather that tolerates different per-rank counts. The caller has
 * already exchanged every rank's count (rt_dist_allgather's NCCL schedule preflight, which
 * also checks seq/op/dtype agreement); uses ncclAllGather when uniform, else grouped
 * ncclBroadcast. */
static bool rt_nccl_allgather_counts(RtState *st, RtDistGroup *pg, RtSlot *in, ncclDataType_t ndt,
                                     const int64_t *counts, uint64_t *out_h,
                                     char *errcode, char *errbuf, size_t errsz) {
    int W = pg->world_size;
    int r = pg->rank;
    size_t es = rt_dtype_size(in->dtype);
    int64_t mine = in->numel;
    rt_nccl_p2p_resolve(st);
    int64_t total = 0;
    bool uniform = true;
    for (int i = 0; i < W; ++i) {
        if (counts[i] < 0 || __builtin_add_overflow(total, counts[i], &total)) {
            rt_nccl_abort_comm(pg);
            strcpy(errcode, "ERR_DIST_SCHEDULE_MISMATCH");
            snprintf(errbuf, errsz, "allgather peer count invalid (rank %d sent %" PRId64 ")", i, counts[i]);
            return false;
        }
        if (counts[i] != counts[0]) uniform = false;
    }
    if (counts[r] != mine) {
        rt_nccl_abort_comm(pg);
        strcpy(errcode, "ERR_DIST_SCHEDULE_MISMATCH");
        snprintf(errbuf, errsz, "allgather count exchange corrupted");
        return false;
    }
    if (!uniform && (!g_nccl_p2p.p2p_ok || !g_nccl.ncclBroadcast)) {
        rt_nccl_abort_comm(pg);
        strcpy(errcode, "ERR_DIST_NCCL");
        snprintf(errbuf, errsz, "uneven NCCL allgather needs ncclGroupStart/ncclGroupEnd");
        return false;
    }
    int out_slot = rt_alloc_slot(st, in->dtype, total, out_h, errbuf, errsz);
    if (out_slot < 0) {
        /* Peers already passed the count exchange and are entering the data phase. */
        rt_nccl_abort_comm(pg);
        strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
        return false;
    }
    RtSlot *out = &st->slots[out_slot];
    const void *sb = rt_p2p_slot_ptr(in);
    void *rb = rt_p2p_slot_ptr(out);
    CUstream stream = (st && st->is_cuda) ? st->cu.stream : NULL;
    bool ok = true;
    if (uniform) {
        ok = g_nccl.ncclAllGather(sb, rb, (size_t)mine, ndt, pg->nccl_comm, stream) == ncclSuccess;
    } else {
        ok = g_nccl_p2p.ncclGroupStart() == ncclSuccess;
        if (ok) {
            size_t off = 0;
            for (int j = 0; j < W; ++j) {
                void *dst = rt_p2p_ptr_off(rb, off);
                if (counts[j] > 0) {
                    const void *src = (j == r) ? sb : dst;
                    if (g_nccl.ncclBroadcast(src, dst, (size_t)counts[j], ndt, j, pg->nccl_comm, stream) != ncclSuccess) {
                        ok = false;
                    }
                }
                off += (size_t)counts[j] * es;
            }
            if (g_nccl_p2p.ncclGroupEnd() != ncclSuccess) ok = false;
        }
    }
    if (!ok) {
        rt_nccl_abort_drain(st, pg);
        rt_free_slot_idx(st, out_slot);
        strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL");
        snprintf(errbuf, errsz, uniform ? "ncclAllGather failed" : "grouped ncclBroadcast allgather failed");
        return false;
    }
    if (!rt_nccl_wait(st, pg, uniform ? "ncclAllGather" : "uneven allgather", errcode, errbuf, errsz)) {
        rt_free_slot_idx(st, out_slot);
        return false;
    }
    return true;
}

/* NCCL reduce-scatter onto floor shards [r*N/W, (r+1)*N/W) when N % W != 0:
 * one grouped ncclReduce per destination rank (same bytes as a ring RS). */
static bool rt_nccl_reducescatter_uneven(RtState *st, RtDistGroup *pg, RtSlot *in, RtSlot *out,
                                         ncclDataType_t ndt, ncclRedOp_t nop,
                                         char *errcode, char *errbuf, size_t errsz) {
    rt_nccl_p2p_resolve(st);
    if (!g_nccl_p2p.p2p_ok || !g_nccl_p2p.ncclReduce) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "NCCL reducescatter with numel %% world_size != 0 needs ncclReduce + groups");
        return false;
    }
    int W = pg->world_size;
    int r = pg->rank;
    size_t es = rt_dtype_size(in->dtype);
    void *sb = rt_p2p_slot_ptr(in);
    void *rb = rt_p2p_slot_ptr(out);
    CUstream stream = (st && st->is_cuda) ? st->cu.stream : NULL;
    bool ok = g_nccl_p2p.ncclGroupStart() == ncclSuccess;
    if (ok) {
        for (int j = 0; j < W; ++j) {
            int64_t s = dist_chunk_start(in->numel, j, W);
            int64_t n = dist_chunk_end(in->numel, j, W) - s;
            if (n <= 0) continue;
            void *src = rt_p2p_ptr_off(sb, (size_t)s * es);
            /* recvbuff is only written on the root; non-roots pass their (unwritten) send chunk. */
            void *dst = (j == r) ? rb : src;
            if (g_nccl_p2p.ncclReduce(src, dst, (size_t)n, ndt, nop, j, pg->nccl_comm, stream) != ncclSuccess) {
                ok = false;
            }
        }
        if (g_nccl_p2p.ncclGroupEnd() != ncclSuccess) ok = false;
    }
    if (!ok) {
        rt_nccl_abort_drain(st, pg); /* The caller frees out next. */
        strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL");
        snprintf(errbuf, errsz, "grouped ncclReduce reducescatter failed");
        return false;
    }
    return rt_nccl_wait(st, pg, "uneven reducescatter", errcode, errbuf, errsz);
}

/* -------------------------------------------------------------------------
 * P2P SEND / RECV / SENDRECV and grouped ALL-TO-ALL
 * ------------------------------------------------------------------------- */

/* Grouped send to send_peer and/or receive from recv_peer (-1 disables a side). */
static bool rt_nccl_sendrecv(RtState *st, int pg_id, int send_peer, uint64_t in_h,
                             int recv_peer, RtDtype rdt, int64_t rnumel, uint64_t *out_h,
                             char *errcode, char *errbuf, size_t errsz) {
    *out_h = 0;
    RtDistGroup *pg = rt_p2p_group(st, pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    int W = pg->world_size;
    if (send_peer < -1 || send_peer >= W || recv_peer < -1 || recv_peer >= W ||
        send_peer == pg->rank || recv_peer == pg->rank || (send_peer < 0 && recv_peer < 0)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "invalid P2P peers send=%d recv=%d (rank %d of %d)",
                 send_peer, recv_peer, pg->rank, W);
        return false;
    }
    RtSlot *in = NULL;
    ncclDataType_t sdt = ncclFloat32, ndt = ncclFloat32;
    if (send_peer >= 0) {
        in = rt_lookup_handle(st, in_h);
        if (!in) {
            strcpy(errcode, "ERR_STALE_HANDLE");
            snprintf(errbuf, errsz, "stale send handle");
            return false;
        }
        if (!rt_dtype_to_nccl(in->dtype, &sdt)) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "unsupported NCCL send dtype");
            return false;
        }
    }
    int out_slot = -1;
    RtSlot *out = NULL;
    if (recv_peer >= 0) {
        if (rnumel < 0 || !rt_dtype_to_nccl(rdt, &ndt)) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "invalid recv dtype/numel");
            return false;
        }
        out_slot = rt_alloc_slot(st, rdt, rnumel, out_h, errbuf, errsz);
        if (out_slot < 0) {
            *out_h = 0;
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
            return false;
        }
        out = &st->slots[out_slot];
    }
    CUstream stream = (st && st->is_cuda) ? st->cu.stream : NULL;
    bool ok = g_nccl_p2p.ncclGroupStart() == ncclSuccess;
    if (ok) {
        if (in && g_nccl_p2p.ncclSend(rt_p2p_slot_ptr(in), (size_t)in->numel, sdt, send_peer,
                                      pg->nccl_comm, stream) != ncclSuccess) {
            ok = false;
        }
        if (out && g_nccl_p2p.ncclRecv(rt_p2p_slot_ptr(out), (size_t)rnumel, ndt, recv_peer,
                                       pg->nccl_comm, stream) != ncclSuccess) {
            ok = false;
        }
        if (g_nccl_p2p.ncclGroupEnd() != ncclSuccess) ok = false;
    }
    if (!ok) {
        rt_nccl_abort_drain(st, pg);
        if (out_slot >= 0) rt_free_slot_idx(st, out_slot);
        *out_h = 0;
        strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL");
        snprintf(errbuf, errsz, "grouped ncclSend/ncclRecv failed");
        return false;
    }
    if (!rt_nccl_wait(st, pg, "ncclSend/ncclRecv", errcode, errbuf, errsz)) {
        if (out_slot >= 0) rt_free_slot_idx(st, out_slot);
        *out_h = 0;
        return false;
    }
    return true;
}

/* Grouped all-to-all: chunk p of the input goes to rank p, chunk p of the output
 * comes from rank p (numel must be divisible by world_size). When dst_h != 0, writes
 * directly into caller-owned distinct buffer dst_h (for CUDA Graph consumers). */
static bool rt_nccl_alltoall(RtState *st, int pg_id, int64_t seq, uint64_t in_h, uint64_t dst_h, uint64_t *out_h,
                             char *errcode, char *errbuf, size_t errsz) {
    *out_h = 0;
    RtDistGroup *pg = rt_p2p_group(st, pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    RtSlot *in = rt_lookup_handle(st, in_h);
    if (!in) {
        strcpy(errcode, "ERR_STALE_HANDLE");
        snprintf(errbuf, errsz, "stale input handle");
        return false;
    }
    if (in->is_cuda != st->is_cuda) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "all-to-all input device mismatch");
        return false;
    }
    ncclDataType_t ndt;
    if (!rt_dtype_to_nccl(in->dtype, &ndt)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "unsupported NCCL dtype");
        return false;
    }
    int W = pg->world_size;
    int r = pg->rank;
    if (in->numel % (int64_t)W != 0) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "all-to-all requires numel (%" PRId64 ") divisible by world_size (%d)",
                 in->numel, W);
        return false;
    }
    RtSlot *out = NULL;
    if (dst_h != 0) {
        out = rt_lookup_handle(st, dst_h);
        if (!out) {
            strcpy(errcode, "ERR_STALE_HANDLE");
            snprintf(errbuf, errsz, "stale all-to-all destination handle");
            return false;
        }
        if (out == in || out->dtype != in->dtype || out->numel != in->numel || out->is_cuda != in->is_cuda) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "all-to-all destination must be distinct with matching dtype/numel/device");
            return false;
        }
        size_t total_bytes = (size_t)in->numel * rt_dtype_size(in->dtype);
        if (total_bytes > 0) {
            uintptr_t ia = in->is_cuda ? (uintptr_t)in->dev_ptr : (uintptr_t)in->host_ptr;
            uintptr_t oa = out->is_cuda ? (uintptr_t)out->dev_ptr : (uintptr_t)out->host_ptr;
            if (ia < oa + total_bytes && oa < ia + total_bytes) {
                strcpy(errcode, "ERR_INVALID_ARG");
                snprintf(errbuf, errsz, "all-to-all input and destination buffers must not overlap");
                return false;
            }
        }
    }
    /* Schedule preflight (S7): mismatched seq/numel/dtype across ranks would give mismatched
     * ncclSend/ncclRecv counts (undefined: hang or stray bytes); detect it on every rank first. */
    DistPreflight npf = { pg_id, 7, seq, in->numel, (int32_t)in->dtype, 0 };
    if (!dist_nccl_preflight(st, pg, &npf, true, NULL, errcode, errbuf, errsz)) {
        if (st->poisoned) strcpy(errcode, "ERR_SESSION_POISONED");
        return false;
    }
    int64_t chunk = in->numel / (int64_t)W;
    size_t cbytes = (size_t)chunk * rt_dtype_size(in->dtype);
    int owned_slot = -1;
    if (dst_h != 0) {
        *out_h = dst_h;
    } else {
        owned_slot = rt_alloc_slot(st, in->dtype, in->numel, out_h, errbuf, errsz);
        if (owned_slot < 0) {
            if (W > 1) rt_nccl_abort_comm(pg);
            *out_h = 0;
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
            return false;
        }
        out = &st->slots[owned_slot];
    }
    void *sb = rt_p2p_slot_ptr(in);
    void *rb = rt_p2p_slot_ptr(out);
    CUstream stream = (st && st->is_cuda) ? st->cu.stream : NULL;
    /* Local chunk: device-to-device copy on the session stream (ordered before NCCL). */
    if (cbytes > 0) {
        if (out->is_cuda) {
            CUresult cr = (CUresult)1; /* CUDA_ERROR_INVALID_VALUE */
            CUdeviceptr d = out->dev_ptr + cbytes * (size_t)r;
            CUdeviceptr s = in->dev_ptr + cbytes * (size_t)r;
            if (st->cu.cuMemcpyDtoDAsync_v2) cr = st->cu.cuMemcpyDtoDAsync_v2(d, s, cbytes, stream);
            else if (st->cu.cuMemcpyDtoD_v2) cr = st->cu.cuMemcpyDtoD_v2(d, s, cbytes);
            if (cr != CUDA_SUCCESS) {
                if (W > 1) rt_nccl_abort_comm(pg);
                if (owned_slot >= 0) rt_free_slot_idx(st, owned_slot);
                *out_h = 0;
                strcpy(errcode, "ERR_CUDA");
                snprintf(errbuf, errsz, "all-to-all self-chunk copy failed: %d", (int)cr);
                return false;
            }
        } else {
            memcpy(rt_p2p_ptr_off(rb, cbytes * (size_t)r), rt_p2p_ptr_off(sb, cbytes * (size_t)r), cbytes);
        }
    }
    bool ok = true;
    if (W > 1) {
        ok = g_nccl_p2p.ncclGroupStart() == ncclSuccess;
        if (ok) {
            for (int k = 1; k < W; ++k) {
                int to = (r + k) % W;
                int from = (r - k + W) % W;
                if (g_nccl_p2p.ncclSend(rt_p2p_ptr_off(sb, cbytes * (size_t)to), (size_t)chunk, ndt, to,
                                        pg->nccl_comm, stream) != ncclSuccess) ok = false;
                if (g_nccl_p2p.ncclRecv(rt_p2p_ptr_off(rb, cbytes * (size_t)from), (size_t)chunk, ndt, from,
                                        pg->nccl_comm, stream) != ncclSuccess) ok = false;
            }
            if (g_nccl_p2p.ncclGroupEnd() != ncclSuccess) ok = false;
        }
    }
    if (!ok) {
        rt_nccl_abort_drain(st, pg);
        if (owned_slot >= 0) rt_free_slot_idx(st, owned_slot);
        *out_h = 0;
        strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL");
        snprintf(errbuf, errsz, "grouped all-to-all ncclSend/ncclRecv failed");
        return false;
    }
    if (!rt_nccl_wait(st, pg, "all-to-all", errcode, errbuf, errsz)) {
        if (owned_slot >= 0) rt_free_slot_idx(st, owned_slot);
        *out_h = 0;
        return false;
    }
    return true;
}

/* -------------------------------------------------------------------------
 * DIST_SPLIT: 2D-mesh sub-communicators over a parent NCCL group
 * ------------------------------------------------------------------------- */

/* Eagerly connects P2P channels to every peer (one grouped 1-element exchange) so that
 * NCCL's lazy, host-blocking connection setup happens while all ranks are present. */
static bool rt_nccl_preconnect(RtState *st, RtDistGroup *pg, char *errcode, char *errbuf, size_t errsz) {
    rt_nccl_p2p_resolve(st);
    int W = pg->world_size;
    if (W <= 1 || W > RT_NCCL_PRECONNECT_MAX_WORLD || !g_nccl_p2p.p2p_ok || !pg->nccl_comm) return true;
    int32_t one = pg->rank;
    int slot = rt_p2p_scratch(st, DT_I32, (int64_t)W + 1, &one, 0, sizeof(one), errcode, errbuf, errsz);
    if (slot < 0) return false;
    void *base = rt_p2p_slot_ptr(&st->slots[slot]);
    CUstream stream = (st && st->is_cuda) ? st->cu.stream : NULL;
    bool ok = g_nccl_p2p.ncclGroupStart() == ncclSuccess;
    if (ok) {
        for (int k = 1; k < W; ++k) {
            int to = (pg->rank + k) % W;
            int from = (pg->rank - k + W) % W;
            if (g_nccl_p2p.ncclSend(base, 1, ncclInt32, to, pg->nccl_comm, stream) != ncclSuccess) ok = false;
            if (g_nccl_p2p.ncclRecv(rt_p2p_ptr_off(base, sizeof(int32_t) * (size_t)(1 + from)), 1, ncclInt32, from,
                                    pg->nccl_comm, stream) != ncclSuccess) ok = false;
        }
        if (g_nccl_p2p.ncclGroupEnd() != ncclSuccess) ok = false;
    }
    if (!ok) {
        /* Abort and drain before the scratch slot returns to the pool. */
        rt_nccl_abort_drain(st, pg);
        rt_free_slot_idx(st, slot);
        strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL");
        snprintf(errbuf, errsz, "NCCL P2P pre-connection failed");
        return false;
    }
    bool waited = rt_nccl_wait(st, pg, "NCCL P2P pre-connection", errcode, errbuf, errsz);
    rt_free_slot_idx(st, slot);
    return waited;
}

/* Collective over parent_id: ranks with equal color >= 0 form new group new_id,
 * ordered by (key, parent rank).  color -1 participates but joins no group.  Every
 * local failure that can happen before ncclCommInitRank is detected first and folded
 * into the (color, key) exchange as color -2, so all ranks fail together instead of
 * leaving peers blocked in the exchange or in ncclCommInitRank. */
static bool rt_nccl_split(RtState *st, int parent_id, int new_id, int color, int key,
                          int *out_rank, int *out_world,
                          char *errcode, char *errbuf, size_t errsz) {
    *out_rank = -1;
    *out_world = 0;
    RtDistGroup *parent = rt_p2p_group(st, parent_id, errcode, errbuf, errsz);
    if (!parent) return false;
    const int32_t bad_color = RT_NCCL_SPLIT_NOCOLOR - 1;
    char local_err[160] = {0};
    if (new_id < 0 || new_id >= RT_MAX_DIST_GROUPS || new_id == parent_id) {
        snprintf(local_err, sizeof(local_err), "split new_pg %d out of range 0..%d or equal to parent",
                 new_id, RT_MAX_DIST_GROUPS - 1);
    } else if (color < RT_NCCL_SPLIT_NOCOLOR) {
        snprintf(local_err, sizeof(local_err), "split color must be >= -1");
    } else if (color >= 0 && g_dist_groups[new_id].active) {
        snprintf(local_err, sizeof(local_err), "split new_pg %d already active", new_id);
    } else if (color >= 0 && st && st->is_cuda && st->cu.loaded && st->cu.cuCtxSetCurrent && st->cu.ctx &&
               st->cu.cuCtxSetCurrent(st->cu.ctx) != CUDA_SUCCESS) {
        snprintf(local_err, sizeof(local_err), "cuCtxSetCurrent failed before split");
    }
    int W = parent->world_size;
    int pr = parent->rank;
    uint8_t *uids = (uint8_t *)malloc((size_t)W * sizeof(ncclUniqueId));
    if (!uids && !local_err[0]) snprintf(local_err, sizeof(local_err), "split uid buffer alloc failed");
    int32_t kv_mine[2] = { local_err[0] ? bad_color : (int32_t)color, (int32_t)key };
    int32_t kv[2 * RT_DIST_MAX_WORLD];
    if (!rt_nccl_host_allgather(st, parent, DT_I32, ncclInt32, 2, kv_mine, kv, errcode, errbuf, errsz)) {
        free(uids);
        return false;
    }
    if (local_err[0]) {
        /* Peers saw color -2 from us and fail below as well; nobody calls ncclCommInitRank. */
        free(uids);
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "%s", local_err);
        return false;
    }
    int members[RT_DIST_MAX_WORLD];
    int nm = 0;
    int bad_peer = -1;
    for (int i = 0; i < W; ++i) {
        if (kv[2 * i] < RT_NCCL_SPLIT_NOCOLOR) bad_peer = i;
        if (color >= 0 && kv[2 * i] == color) {
            /* Insertion sort by (key, parent rank). */
            int pos = nm++;
            while (pos > 0) {
                int prev = members[pos - 1];
                if (kv[2 * prev + 1] < kv[2 * i + 1] ||
                    (kv[2 * prev + 1] == kv[2 * i + 1] && prev < i)) break;
                members[pos] = prev;
                --pos;
            }
            members[pos] = i;
        }
    }
    if (bad_peer >= 0) {
        free(uids);
        strcpy(errcode, "ERR_DIST_SCHEDULE_MISMATCH");
        snprintf(errbuf, errsz, "parent rank %d rejected DIST_SPLIT (bad argument or local failure)", bad_peer);
        return false;
    }
    int sub_rank = -1;
    for (int i = 0; i < nm; ++i) {
        if (members[i] == pr) sub_rank = i;
    }
    if (color >= 0 && sub_rank < 0) {
        free(uids);
        rt_nccl_abort_comm(parent);
        strcpy(errcode, "ERR_DIST_SCHEDULE_MISMATCH");
        snprintf(errbuf, errsz, "split exchange lost this rank's color");
        return false;
    }
    bool leader = (color >= 0 && sub_rank == 0);
    ncclUniqueId my_uid;
    memset(&my_uid, 0, sizeof(my_uid));
    if (leader && g_nccl.ncclGetUniqueId(&my_uid) != ncclSuccess) {
        /* Contribute a zero uid; the members of this sub-group detect it and fail together. */
        memset(&my_uid, 0, sizeof(my_uid));
    }
    if (!rt_nccl_host_allgather(st, parent, DT_U8, ncclUint8, RT_NCCL_UID_BYTES, &my_uid, uids,
                                errcode, errbuf, errsz)) {
        free(uids);
        return false;
    }
    if (color < 0) {
        free(uids);
        return true;
    }
    ncclUniqueId uid;
    memcpy(&uid, uids + (size_t)members[0] * sizeof(ncclUniqueId), sizeof(uid));
    free(uids);
    static const ncclUniqueId zero_uid;
    if (memcmp(&uid, &zero_uid, sizeof(uid)) == 0) {
        strcpy(errcode, "ERR_DIST_NCCL");
        snprintf(errbuf, errsz, "sub-group leader (parent rank %d) failed ncclGetUniqueId", members[0]);
        return false;
    }
    ncclComm_t comm = NULL;
    if (g_nccl.ncclCommInitRank(&comm, nm, uid, sub_rank) != ncclSuccess || !comm) {
        /* A failed init can still hand back a partially built communicator. */
        if (comm) {
            rt_nccl_p2p_resolve(st);
            if (g_nccl_p2p.ncclCommAbort) (void)g_nccl_p2p.ncclCommAbort(comm);
            else if (g_nccl.ncclCommDestroy) (void)g_nccl.ncclCommDestroy(comm);
        }
        strcpy(errcode, "ERR_DIST_NCCL");
        snprintf(errbuf, errsz, "split ncclCommInitRank(%d ranks, sub-rank %d) failed", nm, sub_rank);
        return false;
    }
    RtDistGroup *pg = &g_dist_groups[new_id];
    memset(pg, 0, sizeof(*pg));
    pg->pg_id = new_id;
    pg->rank = sub_rank;
    pg->world_size = nm;
    pg->timeout_ms = parent->timeout_ms;
    pg->is_nccl = true;
    pg->send_fd = -1;
    pg->recv_fd = -1;
    pg->nccl_comm = comm;
    memcpy(pg->auth_token, parent->auth_token, sizeof(pg->auth_token));
    if (!rt_nccl_preconnect(st, pg, errcode, errbuf, errsz)) {
        rt_nccl_abort_comm(pg);
        return false;
    }
    pg->active = true;
    *out_rank = sub_rank;
    *out_world = nm;
    return true;
}

/* -------------------------------------------------------------------------
 * Wire dispatch (0 = not a P2P verb, 1 = OK with payload, -1 = error)
 * ------------------------------------------------------------------------- */

static int rt_nccl_p2p_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                    char *payload, size_t payload_sz,
                                    char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "DIST_", 5) != 0) return 0;
    payload[0] = '\0';
    int pg_id = 0;
    int64_t seq = 0;
    uint64_t out_h = 0;
    if (strcmp(verb, "DIST_SEND") == 0) {
        int peer = 0;
        uint64_t in_h = 0;
        if (ntoks != 7 || !rt_parse_int(toks[3], &pg_id) || !rt_parse_i64(toks[4], &seq) ||
            !rt_parse_int(toks[5], &peer) || !rt_parse_u64(toks[6], &in_h) || peer < 0) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "DIST_SEND expects pg seq peer in_h");
            return -1;
        }
        if (!rt_nccl_sendrecv(st, pg_id, peer, in_h, -1, DT_F32, 0, &out_h, errcode, errbuf, errsz)) return -1;
        snprintf(payload, payload_sz, "0");
        return 1;
    }
    if (strcmp(verb, "DIST_RECV") == 0) {
        int peer = 0;
        int64_t numel = 0;
        RtDtype dt;
        if (ntoks != 8 || !rt_parse_int(toks[3], &pg_id) || !rt_parse_i64(toks[4], &seq) ||
            !rt_parse_int(toks[5], &peer) || !rt_parse_dtype(toks[6], &dt) ||
            !rt_parse_i64(toks[7], &numel) || peer < 0) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "DIST_RECV expects pg seq peer dtype numel");
            return -1;
        }
        if (!rt_nccl_sendrecv(st, pg_id, -1, 0, peer, dt, numel, &out_h, errcode, errbuf, errsz)) return -1;
        snprintf(payload, payload_sz, "%" PRIu64, out_h);
        return 1;
    }
    if (strcmp(verb, "DIST_SENDRECV") == 0) {
        int sp = 0, rp = 0;
        uint64_t in_h = 0;
        int64_t numel = 0;
        RtDtype dt;
        if (ntoks != 10 || !rt_parse_int(toks[3], &pg_id) || !rt_parse_i64(toks[4], &seq) ||
            !rt_parse_int(toks[5], &sp) || !rt_parse_u64(toks[6], &in_h) ||
            !rt_parse_int(toks[7], &rp) || !rt_parse_dtype(toks[8], &dt) ||
            !rt_parse_i64(toks[9], &numel)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "DIST_SENDRECV expects pg seq send_peer in_h recv_peer dtype numel");
            return -1;
        }
        if (!rt_nccl_sendrecv(st, pg_id, sp, in_h, rp, dt, numel, &out_h, errcode, errbuf, errsz)) return -1;
        snprintf(payload, payload_sz, "%" PRIu64, out_h);
        return 1;
    }
    if (strcmp(verb, "DIST_ALLTOALL") == 0) {
        uint64_t in_h = 0, dst_h = 0;
        if ((ntoks != 6 && ntoks != 7) || !rt_parse_int(toks[3], &pg_id) || !rt_parse_i64(toks[4], &seq) ||
            !rt_parse_u64(toks[5], &in_h) || (ntoks == 7 && (!rt_parse_u64(toks[6], &dst_h) || dst_h == 0))) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "DIST_ALLTOALL expects pg seq in_h [dst_h]");
            return -1;
        }
        if (!rt_nccl_alltoall(st, pg_id, seq, in_h, dst_h, &out_h, errcode, errbuf, errsz)) return -1;
        snprintf(payload, payload_sz, "%" PRIu64, out_h);
        return 1;
    }
    if (strcmp(verb, "DIST_SPLIT") == 0) {
        int new_id = 0, color = 0, key = 0, sub_rank = -1, sub_world = 0;
        if (ntoks != 7 || !rt_parse_int(toks[3], &pg_id) || !rt_parse_int(toks[4], &new_id) ||
            !rt_parse_int(toks[5], &color) || !rt_parse_int(toks[6], &key)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "DIST_SPLIT expects parent_pg new_pg color key");
            return -1;
        }
        if (!rt_nccl_split(st, pg_id, new_id, color, key, &sub_rank, &sub_world, errcode, errbuf, errsz)) {
            return -1;
        }
        snprintf(payload, payload_sz, "%d %d %d", sub_rank >= 0 ? new_id : -1, sub_rank, sub_world);
        return 1;
    }
    if (strcmp(verb, "DIST_PG_INFO") == 0) {
        if (ntoks != 4 || !rt_parse_int(toks[3], &pg_id)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "DIST_PG_INFO expects pg");
            return -1;
        }
        if (pg_id < 0 || pg_id >= RT_MAX_DIST_GROUPS || !g_dist_groups[pg_id].active) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "invalid or inactive pg_id %d", pg_id);
            return -1;
        }
        const RtDistGroup *pg = &g_dist_groups[pg_id];
        rt_nccl_p2p_resolve(st);
        int live = 0;
        for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) live += g_dist_groups[i].active ? 1 : 0;
        snprintf(payload, payload_sz, "rank=%d world=%d backend=%s aborted=%d nccl_version=%d p2p=%d live_groups=%d",
                 pg->rank, pg->world_size, pg->is_nccl ? "nccl" : "tcp", pg->aborted ? 1 : 0,
                 g_nccl_p2p.version, g_nccl_p2p.p2p_ok ? 1 : 0, live);
        return 1;
    }
    return 0;
}

#endif /* ALIEN_ML_RT_NCCL_P2P_H */
