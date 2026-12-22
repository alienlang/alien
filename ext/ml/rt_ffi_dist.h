#ifndef ALIEN_ML_RT_FFI_DIST_H
#define ALIEN_ML_RT_FFI_DIST_H

/* In-process C ABI bindings for generic NCCL AllToAll / AllToAllv on the dedicated async
 * comm stream with CUDA-Graph capture safety and compute<->comm event handoff:
 *   - alien_ml_ffi_nccl_alltoall
 *   - alien_ml_ffi_nccl_alltoallv
 *   - alien_ml_ffi_nccl_comm_wait
 *   - alien_ml_ffi_nccl_comm_sync
 *
 * Also supports single-rank local pass-through (pg_id == RT_FFI_PG_LOCAL or world_size == 1)
 * on both CPU and CUDA sessions for deterministic unit testing and single-GPU execution.
 *
 * Included by ext/ml/alien_ml_rt_lib.c after ffi_enter/ffi_leave/ffi_fail/ffi_check_poison/
 * ffi_join_async_if_pending/ffi_gpu_code_status.
 * Error mapping, argument validation, and slot/overlap checks: ext/ml/kernels/w5a_llama3_dist_leaves.aln.
 */

#ifndef ALIEN_ML_HAVE_W5A_LEAVES
#error "ext/ml/rt_ffi_dist.h requires -DALIEN_ML_HAVE_W5A_LEAVES + w5a_llama3_dist_leaves.o"
#endif

#include <stddef.h>
#include <stdint.h>

typedef struct {
    int64_t st_cuda, req_same;
    uint64_t in_h, out_h;
    int64_t in_flags, out_flags, in_dt, out_dt, in_numel, out_numel;
    uint64_t in_ptr, out_ptr, in_nbytes, out_nbytes;
} W5aDistSlotsReq;
typedef struct {
    int64_t is_v, flags, ev_slot, world_size, has_splits, flags_mask, max_ev, max_world;
} W5aDistArgsReq;
_Static_assert(sizeof(W5aDistSlotsReq) == 112 && offsetof(W5aDistSlotsReq, out_nbytes) == 104 &&
               sizeof(W5aDistArgsReq) == 64 && offsetof(W5aDistArgsReq, max_world) == 56,
               "W5aDist ABI");
_Static_assert(RT_FFI_OK == 0 && RT_FFI_E_INVAL == -1 && RT_FFI_E_RPC == -5 && RT_FFI_E_OOM == -6 &&
               RT_FFI_E_STALE == -7 && RT_FFI_E_DTYPE == -8 && RT_FFI_E_UNSUPPORTED == -9 &&
               RT_FFI_E_POISONED == -10 && RT_FFI_E_CUDA == -11,
               "W5aDist RT_FFI status enum pin");

extern int64_t w5a_ld_dist_map_err(int64_t poisoned, const uint8_t *code, int64_t clen);
extern int64_t w5a_ld_dist_validate_slots(const uint8_t *req, int64_t rlen);
extern int64_t w5a_ld_dist_check_args(const uint8_t *req, int64_t rlen);
extern int64_t w5a_ld_dist_check_a2av_local(int64_t ws, int64_t s0, int64_t r0, int64_t in_n, int64_t out_n);

/* Rejects active capture or poisons on driver query fault before touching comm streams. */
static int32_t ffi_dist_check_capture(RtState *st, const char *op) {
    int cap_st = rt_cuda_capture_state(st);
    if (cap_st > 0) {
        return ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_CAPTURE %s is not allowed during CUDA Graph capture", op);
    }
    if (cap_st < 0) {
        st->poisoned = true;
        return ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED CUDA stream fault before %s", op);
    }
    return RT_FFI_OK;
}

/* Maps a daemon error code string to its RT_FFI_E_* status code. */
static int32_t ffi_dist_map_err(const RtState *st, const char *errcode) {
    const uint8_t *p = (const uint8_t *)(errcode ? errcode : "");
    int64_t n = errcode ? (int64_t)strlen(errcode) : 0;
    int64_t rc = w5a_ld_dist_map_err((st && st->poisoned) ? 1 : 0, p, n);
    return rc != 0 ? (int32_t)rc : ffi_gpu_code_status(errcode);
}

/* Validates handles, backend match, dtype, non-mmap/kv-pool/Metal, backing, and non-overlap. */
static int32_t ffi_dist_validate_slots(const RtState *st, uint64_t in_h, uint64_t out_h,
                                       bool require_same_numel, RtSlot **out_in, RtSlot **out_out) {
    RtSlot *in = rt_lookup_handle((RtState *)st, in_h);
    RtSlot *out = rt_lookup_handle((RtState *)st, out_h);
    if (!in || !out) {
        return ffi_fail(RT_FFI_E_STALE, "ERR_STALE_HANDLE stale tensor handle in alltoall");
    }
    int64_t ifl = (in->is_cuda ? 1 : 0) | (in->is_mmap ? 2 : 0) | (in->is_kv_pool ? 8 : 0) | (in->is_metal ? 16 : 0);
    int64_t ofl = (out->is_cuda ? 1 : 0) | (out->is_mmap ? 2 : 0) | (rt_slot_is_readonly(out) ? 4 : 0) |
                  (out->is_kv_pool ? 8 : 0) | (out->is_metal ? 16 : 0);
    W5aDistSlotsReq req = {
        st->is_cuda ? 1 : 0, require_same_numel ? 1 : 0, in_h, out_h, ifl, ofl,
        (int64_t)in->dtype, (int64_t)out->dtype, in->numel, out->numel,
        in->is_cuda ? (uint64_t)in->dev_ptr : (uint64_t)(uintptr_t)in->host_ptr,
        out->is_cuda ? (uint64_t)out->dev_ptr : (uint64_t)(uintptr_t)out->host_ptr,
        (uint64_t)in->nbytes, (uint64_t)out->nbytes
    };
    int64_t vrc = w5a_ld_dist_validate_slots((const uint8_t *)&req, (int64_t)sizeof(req));
    if (vrc == 1) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG alltoall rejects mmap, kv_pool, or Metal tensors");
    if (vrc == 2) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG alltoall backend mismatch");
    if (vrc == 3) return ffi_fail(RT_FFI_E_DTYPE, "ERR_DTYPE alltoall input/output dtype mismatch");
    int32_t brc = ffi_common_validate_backing(in, "alltoall", "in");
    if (brc != RT_FFI_OK) return brc;
    brc = ffi_common_validate_backing(out, "alltoall", "out");
    if (brc != RT_FFI_OK) return brc;
    if (vrc == 4) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE alltoall input/output numel mismatch (%" PRId64 " vs %" PRId64 ")",
                        in->numel, out->numel);
    }
    if (vrc == 5) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG alltoall requires distinct in_h and out_h");
    if (vrc == 6) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG alltoall overlapping CUDA byte ranges");
    if (vrc == 7) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG alltoall overlapping host buffers");
    *out_in = in;
    *out_out = out;
    return RT_FFI_OK;
}

/* Performs a stream-ordered local copy (CUDA async D2D on compute stream, or CPU memcpy) and
 * invalidates mutable CPU/hybrid-TBE caches (including DLPack-aliased external storage). */
static int32_t ffi_dist_local_copy(RtState *st, RtSlot *in, RtSlot *out, uint64_t out_h) {
    if (in->nbytes == 0) return RT_FFI_OK;
    if (st->is_cuda) {
        if (!st->cu.cuMemcpyDtoDAsync_v2) {
            return ffi_fail(RT_FFI_E_UNSUPPORTED,
                            "ERR_NO_CUDA local CUDA alltoall requires cuMemcpyDtoDAsync_v2");
        }
        CUresult cr = st->cu.cuMemcpyDtoDAsync_v2(out->dev_ptr, in->dev_ptr, in->nbytes, st->cu.stream);
        if (cr != CUDA_SUCCESS) {
            return ffi_fail(st->poisoned ? RT_FFI_E_POISONED : RT_FFI_E_CUDA,
                            "ERR_CUDA local alltoall D2D copy failed (%d)", (int)cr);
        }
        ht_dense_invalidate(st);
        return RT_FFI_OK;
    }
    memcpy(out->host_ptr, in->host_ptr, in->nbytes);
    ht_dense_invalidate(st);
    rt_wpack_invalidate_slot(st, out_h, out->host_ptr);
    if (out->is_external) {
        /* External (DLPack-imported) storage may alias another handle's cached weight pack. */
        rt_wpack_release_state(st);
    }
    return RT_FFI_OK;
}

static int32_t ffi_dist_a2a_common(RtFfiState *handle, int32_t pg_id, uint64_t in_h, uint64_t out_h,
                                   bool is_v, int32_t world_size, const int64_t *send_splits,
                                   const int64_t *recv_splits, int32_t ev_slot, uint32_t flags) {
    const char *op = is_v ? "alltoallv" : "alltoall";
    W5aDistArgsReq areq = {
        is_v ? 1 : 0, (int64_t)flags, ev_slot, world_size, (send_splits && recv_splits) ? 1 : 0,
        (int64_t)RT_FFI_ALLTOALL_FLAGS_MASK, RT_NCCL_COMM_EV_SLOTS, RT_DIST_MAX_WORLD
    };
    int64_t arc = w5a_ld_dist_check_args((const uint8_t *)&areq, (int64_t)sizeof(areq));
    if (arc == 1) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG unknown %s flags 0x%x", op, flags);
    }
    if (arc == 2) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG ev_slot %d out of range [0, %d)",
                        (int)ev_slot, RT_NCCL_COMM_EV_SLOTS);
    }
    if (arc == 3) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG invalid world_size=%d or NULL split arrays",
                        (int)world_size);
    }
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return ffi_leave(rc);

    rc = ffi_dist_check_capture(st, op);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    if (st->is_cuda && !ffi_join_async_if_pending(st)) {
        return ffi_leave(ffi_fail(RT_FFI_E_POISONED,
                                  "ERR_SESSION_POISONED async plan join failed before %s", op));
    }

    bool wire_bf16 = (flags & RT_FFI_ALLTOALL_FLAG_WIRE_BF16) != 0u;
    bool is_async = (flags & RT_FFI_ALLTOALL_FLAG_ASYNC) != 0u;

    RtSlot *in = NULL, *out = NULL;
    rc = ffi_dist_validate_slots(st, in_h, out_h, !is_v, &in, &out);
    if (rc != RT_FFI_OK) return ffi_leave(rc);

    if (pg_id == RT_FFI_PG_LOCAL) {
        if (is_v) {
            if (world_size != 1) {
                return ffi_leave(ffi_fail(RT_FFI_E_INVAL,
                                          "ERR_INVALID_ARG RT_FFI_PG_LOCAL requires world_size == 1 (got %d)",
                                          (int)world_size));
            }
            if (w5a_ld_dist_check_a2av_local(world_size, send_splits[0], recv_splits[0],
                                             in->numel, out->numel) != 0) {
                return ffi_leave(ffi_fail(RT_FFI_E_INVAL,
                                          "ERR_SHAPE local alltoallv split mismatch (send=%" PRId64 " recv=%" PRId64
                                          " in=%" PRId64 " out=%" PRId64 ")",
                                          send_splits[0], recv_splits[0], in->numel, out->numel));
            }
        }
        if (wire_bf16) {
            return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED,
                                      "ERR_UNSUPPORTED WIRE_BF16 requires an active CUDA NCCL process group"));
        }
        return ffi_leave(ffi_dist_local_copy(st, in, out, out_h));
    }

    char errcode[64] = {0}, errbuf[256] = {0};
    RtDistGroup *pg = rt_dist_get_group((int)pg_id, errcode, errbuf, sizeof(errbuf));
    if (!pg) {
        return ffi_leave(ffi_fail(ffi_dist_map_err(st, errcode), "%s %s",
                                  errcode[0] ? errcode : "ERR_INVALID_ARG", errbuf));
    }

    if (pg->is_nccl) {
        if (!st->is_cuda) {
            return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED,
                                      "ERR_UNSUPPORTED NCCL process group requires CUDA session"));
        }
        bool ok = is_v
            ? rt_nccl_comm_alltoallv_async(st, (int)pg_id, in_h, out_h, (int)world_size,
                                           send_splits, recv_splits, wire_bf16, (int)ev_slot,
                                           errcode, errbuf, sizeof(errbuf))
            : rt_nccl_comm_alltoall_async(st, (int)pg_id, in_h, out_h, wire_bf16, (int)ev_slot,
                                          errcode, errbuf, sizeof(errbuf));
        if (!ok) {
            return ffi_leave(ffi_fail(ffi_dist_map_err(st, errcode), "%s %s",
                                      errcode[0] ? errcode : "ERR_DIST_NCCL", errbuf));
        }
        ht_dense_invalidate(st);
        if (!is_async) {
            if (!rt_nccl_comm_wait(st, (int)pg_id, (int)ev_slot, errcode, errbuf, sizeof(errbuf))) {
                /* Drain/quarantine so no background comm op still touches caller buffers on error. */
                rt_nccl_comm_abort_drain(st, pg);
                return ffi_leave(ffi_fail(ffi_dist_map_err(st, errcode), "%s %s",
                                          errcode[0] ? errcode : "ERR_CUDA", errbuf));
            }
        }
        return ffi_leave(RT_FFI_OK);
    }

    if (wire_bf16) {
        return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED,
                                  "ERR_UNSUPPORTED WIRE_BF16 requires a CUDA NCCL process group"));
    }
    if (is_v) {
        if (pg->world_size != (int)world_size) {
            return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG world_size=%d != pg world=%d",
                                      (int)world_size, pg->world_size));
        }
        if (pg->world_size == 1) {
            if (w5a_ld_dist_check_a2av_local(1, send_splits[0], recv_splits[0], in->numel, out->numel) != 0) {
                return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE single-rank alltoallv split mismatch"));
            }
            return ffi_leave(ffi_dist_local_copy(st, in, out, out_h));
        }
    } else {
        if (pg->world_size <= 0 || (in->numel % (int64_t)pg->world_size) != 0) {
            return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE numel %" PRId64 " not divisible by world %d",
                                      in->numel, pg->world_size));
        }
        if (pg->world_size == 1) {
            return ffi_leave(ffi_dist_local_copy(st, in, out, out_h));
        }
    }
    return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED,
                              "ERR_UNSUPPORTED multi-rank %s FFI requires a CUDA NCCL process group", op));
}

RT_FFI_API int32_t alien_ml_ffi_nccl_alltoall(RtFfiState *handle, int32_t pg_id,
                                              uint64_t in_h, uint64_t out_h,
                                              int32_t ev_slot, uint32_t flags) {
    return ffi_dist_a2a_common(handle, pg_id, in_h, out_h, false, 0, NULL, NULL, ev_slot, flags);
}

RT_FFI_API int32_t alien_ml_ffi_nccl_alltoallv(RtFfiState *handle, int32_t pg_id,
                                               uint64_t in_h, uint64_t out_h,
                                               int32_t world_size,
                                               const int64_t *send_splits,
                                               const int64_t *recv_splits,
                                               int32_t ev_slot, uint32_t flags) {
    return ffi_dist_a2a_common(handle, pg_id, in_h, out_h, true, world_size, send_splits, recv_splits,
                               ev_slot, flags);
}

static int32_t ffi_dist_comm_op(RtFfiState *handle, int32_t pg_id, bool do_wait, int32_t ev_slot) {
    if (do_wait && (ev_slot < 0 || ev_slot >= RT_NCCL_COMM_EV_SLOTS)) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG ev_slot %d out of range [0, %d)",
                        (int)ev_slot, RT_NCCL_COMM_EV_SLOTS);
    }
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return ffi_leave(rc);

    rc = ffi_dist_check_capture(st, do_wait ? "nccl_comm_wait" : "nccl_comm_sync");
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    if (pg_id == RT_FFI_PG_LOCAL) {
        return ffi_leave(RT_FFI_OK);
    }
    char errcode[64] = {0}, errbuf[256] = {0};
    RtDistGroup *pg = rt_dist_get_group((int)pg_id, errcode, errbuf, sizeof(errbuf));
    if (!pg) {
        return ffi_leave(ffi_fail(ffi_dist_map_err(st, errcode), "%s %s",
                                  errcode[0] ? errcode : "ERR_INVALID_ARG", errbuf));
    }
    if (!pg->is_nccl) {
        return ffi_leave(RT_FFI_OK);
    }
    if (!st->is_cuda) {
        return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED,
                                  "ERR_UNSUPPORTED NCCL process group requires CUDA session"));
    }
    bool ok = do_wait
        ? rt_nccl_comm_wait(st, (int)pg_id, (int)ev_slot, errcode, errbuf, sizeof(errbuf))
        : rt_nccl_comm_sync(st, (int)pg_id, errcode, errbuf, sizeof(errbuf));
    if (!ok) {
        return ffi_leave(ffi_fail(ffi_dist_map_err(st, errcode), "%s %s",
                                  errcode[0] ? errcode : "ERR_CUDA", errbuf));
    }
    return ffi_leave(RT_FFI_OK);
}

RT_FFI_API int32_t alien_ml_ffi_nccl_comm_wait(RtFfiState *handle, int32_t pg_id, int32_t ev_slot) {
    return ffi_dist_comm_op(handle, pg_id, true, ev_slot);
}

RT_FFI_API int32_t alien_ml_ffi_nccl_comm_sync(RtFfiState *handle, int32_t pg_id) {
    return ffi_dist_comm_op(handle, pg_id, false, 0);
}

#endif /* ALIEN_ML_RT_FFI_DIST_H */
