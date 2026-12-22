#ifndef ALIEN_ML_RT_CUDA_FSDP_OVERLAP_H
#define ALIEN_ML_RT_CUDA_FSDP_OVERLAP_H

/* rt_cuda_fsdp_overlap.h -- Async FSDP AllGather/ReduceScatter on comm_stream.
 *
 * Provides two verbs for overlapped FSDP communication:
 *   FSDP_P2P_RS_ASYNC <pg_id> <in_h> <out_h> <wait_eid> <done_eid>
 *   FSDP_P2P_AG_ASYNC <pg_id> <in_h> <out_h> <wait_eid> <done_eid>
 *
 * Both run on the dedicated high-priority comm_stream with CUevent
 * synchronization, using NCCL for the actual collective transport.
 * The ReduceScatter computes mean (ncclAvg) matching PyTorch FSDP semantics.
 *
 * Safety checks enforce: matching dtypes (bf16 or f32 only), correct
 * element counts (out = in/W for RS, out = in*W for AG), non-capturing
 * state, sm_arch >= 80, and non-NULL NCCL handles.
 *
 * Included from alien_ml_rt.c after rt_cuda_streams.h and rt_dist.h.
 * Session, sm_arch, dtype, and shape validation: ext/ml/kernels/w5a_llama3_dist_leaves.aln. */

#ifndef ALIEN_ML_HAVE_W5A_LEAVES
#error "ext/ml/rt_cuda_fsdp_overlap.h requires -DALIEN_ML_HAVE_W5A_LEAVES + w5a_llama3_dist_leaves.o"
#endif

#include <stddef.h>
#include <stdint.h>
#include "rt_dist.h"

typedef struct {
    int64_t op_ag, is_cuda, loaded, poisoned, capturing, slots_ok;
    int64_t in_dt, out_dt, in_numel, out_numel, world_size;
} W5aFsdpReq;
_Static_assert(sizeof(W5aFsdpReq) == 88 && offsetof(W5aFsdpReq, world_size) == 80, "W5aFsdp ABI");
_Static_assert(DT_F32 == 0 && DT_BF16 == 8, "W5aFsdp RtDtype enum pin");

extern int64_t w5a_ld_fsdp_validate(const uint8_t *req, int64_t rlen, const uint8_t *sm_arch, int64_t slen);

/* ---------------------------------------------------------------------------
 * Validation helpers
 * ------------------------------------------------------------------------- */

/* Shared validator forwarding w5a_ld_fsdp_validate error codes to exact rt_dist_errf diagnostics. */
static bool rt_fsdp_validate_call(const W5aFsdpReq *req, const char *sm, const char *op,
                                  char *errcode, char *errbuf, size_t errsz) {
    int64_t rc = w5a_ld_fsdp_validate((const uint8_t *)req, (int64_t)sizeof(*req),
                                      (const uint8_t *)sm, (int64_t)strlen(sm));
    if (rc == 0) return true;
    if (rc == 1) return rt_dist_errf(errcode, errbuf, errsz, "ERR_NO_CUDA", "FSDP async collective requires a CUDA session");
    if (rc == 2) return rt_dist_errf(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "session is poisoned");
    if (rc == 3) return rt_dist_errf(errcode, errbuf, errsz, "ERR_CAPTURE", "FSDP async collectives cannot run during CUDA Graph capture");
    if (rc == 4) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "FSDP async collectives require sm_80+ (got %s)", sm);
    if (rc == 5) return rt_dist_errf(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "%s: stale or non-CUDA handle", op);
    if (rc == 6) return rt_dist_errf(errcode, errbuf, errsz, "ERR_DTYPE", "FSDP async: input and output dtype must match");
    if (rc == 7) return rt_dist_errf(errcode, errbuf, errsz, "ERR_DTYPE", "FSDP async: only bf16 and f32 dtypes supported");
    if (rc == 8) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "%s: world_size must be positive", op);
    return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                        req->op_ag ? "FSDP_P2P_AG_ASYNC: out.numel must equal in.numel * W"
                                   : "FSDP_P2P_RS_ASYNC: in.numel must be divisible by W, out.numel == in.numel/W");
}

/* Checks that the session is valid for async FSDP collectives. */
static bool rt_fsdp_check_session(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    /* sm_arch is a string like "sm_80" on RtState (not CudaApi). */
    W5aFsdpReq req = {
        0, (st && st->is_cuda) ? 1 : 0, (st && st->cu.loaded) ? 1 : 0,
        (st && st->poisoned) ? 1 : 0, (st && st->cu.is_capturing) ? 1 : 0,
        1, DT_F32, DT_F32, 1, 1, 1
    };
    return rt_fsdp_validate_call(&req, st ? st->sm_arch : "", "FSDP", errcode, errbuf, errsz);
}

/* Validates dtype is bf16 or f32 and that in/out match. */
static bool rt_fsdp_check_dtype(RtSlot *s_in, RtSlot *s_out, char *errcode, char *errbuf, size_t errsz) {
    W5aFsdpReq req = {0, 1, 1, 0, 0, 1, (int64_t)s_in->dtype, (int64_t)s_out->dtype, 1, 1, 1};
    return rt_fsdp_validate_call(&req, "", "FSDP", errcode, errbuf, errsz);
}

/* ---------------------------------------------------------------------------
 * FSDP_P2P_RS_ASYNC / FSDP_P2P_AG_ASYNC on comm_stream
 * ------------------------------------------------------------------------- */

/* Runs FSDP ReduceScatter-Avg (is_ag=false) or AllGather (is_ag=true) asynchronously on comm_stream via NCCL. */
static bool rt_fsdp_collective_async(RtState *st, bool is_ag, int pg_id,
                                     uint64_t in_h, uint64_t out_h,
                                     int wait_eid, int done_eid,
                                     char *errcode, char *errbuf, size_t errsz) {
    const char *op = is_ag ? "FSDP_P2P_AG_ASYNC" : "FSDP_P2P_RS_ASYNC";
    if (!rt_fsdp_check_session(st, errcode, errbuf, errsz)) return false;

    RtCudaStreamsState *ss = rt_streams_ensure(st, errcode, errbuf, errsz);
    if (!ss) return false;
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return false;

    RtSlot *s_in = rt_lookup_handle(st, in_h);
    RtSlot *s_out = rt_lookup_handle(st, out_h);
    bool slots_ok = s_in && s_out && s_in->is_cuda && s_out->is_cuda;
    W5aFsdpReq req = {
        is_ag ? 1 : 0, 1, 1, 0, 0, slots_ok ? 1 : 0,
        slots_ok ? (int64_t)s_in->dtype : -1, slots_ok ? (int64_t)s_out->dtype : -1,
        slots_ok ? s_in->numel : 0, slots_ok ? s_out->numel : 0, pg->world_size
    };
    if (!rt_fsdp_validate_call(&req, "", op, errcode, errbuf, errsz)) return false;
    if (!pg->is_nccl || !pg->nccl_comm || !g_nccl.loaded) {
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "%s: requires active NCCL process group", op);
    }

    if (!rt_streams_ensure_comm(st, ss, errcode, errbuf, errsz)) return false;
    if (!rt_streams_check_event_opt(ss, wait_eid, "wait", errcode, errbuf, errsz)) return false;
    if (!rt_streams_check_event_opt(ss, done_eid, "done", errcode, errbuf, errsz)) return false;
    if (!rt_streams_wait_event_on(st, ss, ss->comm_stream, wait_eid, errcode, errbuf, errsz)) return false;

    ncclDataType_t ndt = ncclFloat32;
    if (!rt_dtype_to_nccl(s_in->dtype, &ndt)) {
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_DTYPE", "%s: unsupported NCCL dtype", op);
    }

    ncclResult_t nr = is_ag
        ? g_nccl.ncclAllGather((const void *)(uintptr_t)s_in->dev_ptr, (void *)(uintptr_t)s_out->dev_ptr,
                               (size_t)s_in->numel, ndt, pg->nccl_comm, ss->comm_stream)
        : g_nccl.ncclReduceScatter((const void *)(uintptr_t)s_in->dev_ptr, (void *)(uintptr_t)s_out->dev_ptr,
                                   (size_t)s_out->numel, ndt, ncclAvg, pg->nccl_comm, ss->comm_stream);
    if (nr != ncclSuccess) {
        rt_nccl_abort_comm(pg);
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_NCCL",
                            is_ag ? "FSDP_P2P_AG_ASYNC NCCL AllGather failed: %d"
                                  : "FSDP_P2P_RS_ASYNC NCCL ReduceScatter failed: %d",
                            (int)nr);
    }

    return rt_streams_record_event_on(st, ss, ss->comm_stream, done_eid, errcode, errbuf, errsz);
}

/* Runs FSDP ReduceScatter-Avg asynchronously on the comm_stream via NCCL. */
static bool rt_fsdp_rs_async(RtState *st, int pg_id,
                             uint64_t in_h, uint64_t out_h,
                             int wait_eid, int done_eid,
                             char *errcode, char *errbuf, size_t errsz) {
    return rt_fsdp_collective_async(st, false, pg_id, in_h, out_h, wait_eid, done_eid, errcode, errbuf, errsz);
}

/* Runs FSDP AllGather asynchronously on the comm_stream via NCCL. */
static bool rt_fsdp_ag_async(RtState *st, int pg_id,
                             uint64_t in_h, uint64_t out_h,
                             int wait_eid, int done_eid,
                             char *errcode, char *errbuf, size_t errsz) {
    return rt_fsdp_collective_async(st, true, pg_id, in_h, out_h, wait_eid, done_eid, errcode, errbuf, errsz);
}

/* ---------------------------------------------------------------------------
 * RPC Dispatcher: Returns 1 = OK, -1 = ERROR, 0 = unknown verb
 * ------------------------------------------------------------------------- */

/* Dispatches FSDP overlap verbs. Called from the main streams dispatcher. */
static int rt_fsdp_overlap_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                        char *payload, size_t payload_sz,
                                        char *errcode, char *errbuf, size_t errsz) {
    (void)payload_sz;
    payload[0] = '\0';

    bool is_rs = strcmp(verb, "FSDP_P2P_RS_ASYNC") == 0;
    bool is_ag = !is_rs && strcmp(verb, "FSDP_P2P_AG_ASYNC") == 0;
    if (!is_rs && !is_ag) return 0;

    int pg_id = 0, wait_eid = 0, done_eid = 0;
    uint64_t in_h = 0, out_h = 0;
    if (ntoks != 8 || !rt_parse_int(toks[3], &pg_id) ||
        !rt_parse_u64(toks[4], &in_h) || !rt_parse_u64(toks[5], &out_h) ||
        !rt_parse_int(toks[6], &wait_eid) || !rt_parse_int(toks[7], &done_eid)) {
        strcpy(errcode, "ERR_PARSE");
        snprintf(errbuf, errsz, "%s expects pg_id in_h out_h wait_eid done_eid", verb);
        return -1;
    }
    return rt_fsdp_collective_async(st, is_ag, pg_id, in_h, out_h, wait_eid, done_eid,
                                    errcode, errbuf, errsz) ? 1 : -1;
}

/* Cleanup stub (no PTX modules to unload in NCCL-only path). */
static void rt_fsdp_p2p_unload(RtState *st) {
    (void)st;
}

#endif /* ALIEN_ML_RT_CUDA_FSDP_OVERLAP_H */
