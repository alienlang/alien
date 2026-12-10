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
 * Included from alien_ml_rt.c after rt_cuda_streams.h and rt_dist.h. */

#include "rt_dist.h"

/* ---------------------------------------------------------------------------
 * Validation helpers
 * ------------------------------------------------------------------------- */

/* Checks that the session is valid for async FSDP collectives. */
static bool rt_fsdp_check_session(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded) {
        strcpy(errcode, "ERR_NO_CUDA");
        snprintf(errbuf, errsz, "FSDP async collective requires a CUDA session");
        return false;
    }
    if (st->poisoned) {
        strcpy(errcode, "ERR_SESSION_POISONED");
        snprintf(errbuf, errsz, "session is poisoned");
        return false;
    }
    if (st->cu.is_capturing) {
        strcpy(errcode, "ERR_CAPTURE");
        snprintf(errbuf, errsz, "FSDP async collectives cannot run during CUDA Graph capture");
        return false;
    }
    /* sm_arch is a string like "sm_80" on RtState (not CudaApi). */
    {
        int sm_ver = 0;
        if (st->sm_arch[0] == 's' && st->sm_arch[1] == 'm' && st->sm_arch[2] == '_') {
            sm_ver = atoi(st->sm_arch + 3);
        }
        if (sm_ver > 0 && sm_ver < 80) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "FSDP async collectives require sm_80+ (got %s)", st->sm_arch);
            return false;
        }
    }
    return true;
}

/* Validates dtype is bf16 or f32 and that in/out match. */
static bool rt_fsdp_check_dtype(RtSlot *s_in, RtSlot *s_out, char *errcode, char *errbuf, size_t errsz) {
    if (s_in->dtype != s_out->dtype) {
        strcpy(errcode, "ERR_DTYPE");
        snprintf(errbuf, errsz, "FSDP async: input and output dtype must match");
        return false;
    }
    if (s_in->dtype != DT_BF16 && s_in->dtype != DT_F32) {
        strcpy(errcode, "ERR_DTYPE");
        snprintf(errbuf, errsz, "FSDP async: only bf16 and f32 dtypes supported");
        return false;
    }
    return true;
}

/* ---------------------------------------------------------------------------
 * FSDP_P2P_RS_ASYNC: ReduceScatter-Avg on comm_stream
 * ------------------------------------------------------------------------- */

/* Runs FSDP ReduceScatter-Avg asynchronously on the comm_stream via NCCL. */
static bool rt_fsdp_rs_async(RtState *st, int pg_id,
                              uint64_t in_h, uint64_t out_h,
                              int wait_eid, int done_eid,
                              char *errcode, char *errbuf, size_t errsz) {
    if (!rt_fsdp_check_session(st, errcode, errbuf, errsz)) return false;

    RtCudaStreamsState *ss = rt_streams_ensure(st, errcode, errbuf, errsz);
    if (!ss) return false;
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return false;

    RtSlot *s_in = rt_lookup_handle(st, in_h);
    RtSlot *s_out = rt_lookup_handle(st, out_h);
    if (!s_in || !s_out || !s_in->is_cuda || !s_out->is_cuda) {
        strcpy(errcode, "ERR_STALE_HANDLE");
        snprintf(errbuf, errsz, "FSDP_P2P_RS_ASYNC: stale or non-CUDA handle");
        return false;
    }
    if (!rt_fsdp_check_dtype(s_in, s_out, errcode, errbuf, errsz)) return false;

    int W = pg->world_size;
    if (W <= 0) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "FSDP_P2P_RS_ASYNC: world_size must be positive");
        return false;
    }
    if ((s_in->numel % (int64_t)W) != 0 || s_out->numel != (s_in->numel / (int64_t)W)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "FSDP_P2P_RS_ASYNC: in.numel must be divisible by W, out.numel == in.numel/W");
        return false;
    }
    if (!pg->is_nccl || !pg->nccl_comm || !g_nccl.loaded) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "FSDP_P2P_RS_ASYNC: requires active NCCL process group");
        return false;
    }

    if (!rt_streams_ensure_comm(st, ss, errcode, errbuf, errsz)) return false;
    if (!rt_streams_check_event_opt(ss, wait_eid, "wait", errcode, errbuf, errsz)) return false;
    if (!rt_streams_check_event_opt(ss, done_eid, "done", errcode, errbuf, errsz)) return false;
    if (!rt_streams_wait_event_on(st, ss, ss->comm_stream, wait_eid, errcode, errbuf, errsz)) return false;

    ncclDataType_t ndt = ncclFloat32;
    if (!rt_dtype_to_nccl(s_in->dtype, &ndt)) {
        strcpy(errcode, "ERR_DTYPE");
        snprintf(errbuf, errsz, "FSDP_P2P_RS_ASYNC: unsupported NCCL dtype");
        return false;
    }

    int64_t shard_count = s_out->numel;
    ncclResult_t nr = g_nccl.ncclReduceScatter(
        (const void *)(uintptr_t)s_in->dev_ptr,
        (void *)(uintptr_t)s_out->dev_ptr,
        (size_t)shard_count, ndt, ncclAvg, pg->nccl_comm, ss->comm_stream);
    if (nr != ncclSuccess) {
        rt_nccl_abort_comm(pg);
        strcpy(errcode, "ERR_DIST_NCCL");
        snprintf(errbuf, errsz, "FSDP_P2P_RS_ASYNC NCCL ReduceScatter failed: %d", (int)nr);
        return false;
    }

    return rt_streams_record_event_on(st, ss, ss->comm_stream, done_eid, errcode, errbuf, errsz);
}

/* ---------------------------------------------------------------------------
 * FSDP_P2P_AG_ASYNC: AllGather on comm_stream
 * ------------------------------------------------------------------------- */

/* Runs FSDP AllGather asynchronously on the comm_stream via NCCL. */
static bool rt_fsdp_ag_async(RtState *st, int pg_id,
                              uint64_t in_h, uint64_t out_h,
                              int wait_eid, int done_eid,
                              char *errcode, char *errbuf, size_t errsz) {
    if (!rt_fsdp_check_session(st, errcode, errbuf, errsz)) return false;

    RtCudaStreamsState *ss = rt_streams_ensure(st, errcode, errbuf, errsz);
    if (!ss) return false;
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return false;

    RtSlot *s_in = rt_lookup_handle(st, in_h);
    RtSlot *s_out = rt_lookup_handle(st, out_h);
    if (!s_in || !s_out || !s_in->is_cuda || !s_out->is_cuda) {
        strcpy(errcode, "ERR_STALE_HANDLE");
        snprintf(errbuf, errsz, "FSDP_P2P_AG_ASYNC: stale or non-CUDA handle");
        return false;
    }
    if (!rt_fsdp_check_dtype(s_in, s_out, errcode, errbuf, errsz)) return false;

    int W = pg->world_size;
    if (W <= 0) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "FSDP_P2P_AG_ASYNC: world_size must be positive");
        return false;
    }
    int64_t expected_out = 0;
    if (__builtin_mul_overflow(s_in->numel, (int64_t)W, &expected_out) || s_out->numel != expected_out) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "FSDP_P2P_AG_ASYNC: out.numel must equal in.numel * W");
        return false;
    }
    if (!pg->is_nccl || !pg->nccl_comm || !g_nccl.loaded) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "FSDP_P2P_AG_ASYNC: requires active NCCL process group");
        return false;
    }

    if (!rt_streams_ensure_comm(st, ss, errcode, errbuf, errsz)) return false;
    if (!rt_streams_check_event_opt(ss, wait_eid, "wait", errcode, errbuf, errsz)) return false;
    if (!rt_streams_check_event_opt(ss, done_eid, "done", errcode, errbuf, errsz)) return false;
    if (!rt_streams_wait_event_on(st, ss, ss->comm_stream, wait_eid, errcode, errbuf, errsz)) return false;

    ncclDataType_t ndt = ncclFloat32;
    if (!rt_dtype_to_nccl(s_in->dtype, &ndt)) {
        strcpy(errcode, "ERR_DTYPE");
        snprintf(errbuf, errsz, "FSDP_P2P_AG_ASYNC: unsupported NCCL dtype");
        return false;
    }

    ncclResult_t nr = g_nccl.ncclAllGather(
        (const void *)(uintptr_t)s_in->dev_ptr,
        (void *)(uintptr_t)s_out->dev_ptr,
        (size_t)s_in->numel, ndt, pg->nccl_comm, ss->comm_stream);
    if (nr != ncclSuccess) {
        rt_nccl_abort_comm(pg);
        strcpy(errcode, "ERR_DIST_NCCL");
        snprintf(errbuf, errsz, "FSDP_P2P_AG_ASYNC NCCL AllGather failed: %d", (int)nr);
        return false;
    }

    return rt_streams_record_event_on(st, ss, ss->comm_stream, done_eid, errcode, errbuf, errsz);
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

    if (strcmp(verb, "FSDP_P2P_RS_ASYNC") == 0) {
        int pg_id = 0, wait_eid = 0, done_eid = 0;
        uint64_t in_h = 0, out_h = 0;
        if (ntoks != 8 || !rt_parse_int(toks[3], &pg_id) ||
            !rt_parse_u64(toks[4], &in_h) || !rt_parse_u64(toks[5], &out_h) ||
            !rt_parse_int(toks[6], &wait_eid) || !rt_parse_int(toks[7], &done_eid)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "FSDP_P2P_RS_ASYNC expects pg_id in_h out_h wait_eid done_eid");
            return -1;
        }
        return rt_fsdp_rs_async(st, pg_id, in_h, out_h, wait_eid, done_eid,
                                 errcode, errbuf, errsz) ? 1 : -1;
    }

    if (strcmp(verb, "FSDP_P2P_AG_ASYNC") == 0) {
        int pg_id = 0, wait_eid = 0, done_eid = 0;
        uint64_t in_h = 0, out_h = 0;
        if (ntoks != 8 || !rt_parse_int(toks[3], &pg_id) ||
            !rt_parse_u64(toks[4], &in_h) || !rt_parse_u64(toks[5], &out_h) ||
            !rt_parse_int(toks[6], &wait_eid) || !rt_parse_int(toks[7], &done_eid)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "FSDP_P2P_AG_ASYNC expects pg_id in_h out_h wait_eid done_eid");
            return -1;
        }
        return rt_fsdp_ag_async(st, pg_id, in_h, out_h, wait_eid, done_eid,
                                 errcode, errbuf, errsz) ? 1 : -1;
    }

    return 0;
}

/* Cleanup stub (no PTX modules to unload in NCCL-only path). */
static void rt_fsdp_p2p_unload(RtState *st) {
    (void)st;
}

#endif /* ALIEN_ML_RT_CUDA_FSDP_OVERLAP_H */
