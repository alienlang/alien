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
 */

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
    if (st && st->poisoned) return RT_FFI_E_POISONED;
    if (!errcode || !errcode[0]) return RT_FFI_E_RPC;
    if (strcmp(errcode, "ERR_SESSION_POISONED") == 0) return RT_FFI_E_POISONED;
    if (strcmp(errcode, "ERR_STALE_HANDLE") == 0) return RT_FFI_E_STALE;
    if (strcmp(errcode, "ERR_DTYPE") == 0 || strcmp(errcode, "ERR_BAD_DTYPE") == 0) return RT_FFI_E_DTYPE;
    if (strcmp(errcode, "ERR_OOM") == 0) return RT_FFI_E_OOM;
    if (strcmp(errcode, "ERR_CAPTURE") == 0 || strcmp(errcode, "ERR_UNSUPPORTED") == 0 ||
        strcmp(errcode, "ERR_NO_CUDA") == 0) return RT_FFI_E_UNSUPPORTED;
    if (strcmp(errcode, "ERR_CUDA") == 0 || strcmp(errcode, "ERR_DIST_NCCL") == 0) return RT_FFI_E_CUDA;
    if (strcmp(errcode, "ERR_INVALID_ARG") == 0 || strcmp(errcode, "ERR_SHAPE") == 0) return RT_FFI_E_INVAL;
    return ffi_gpu_code_status(errcode);
}

/* Validates one tensor slot's backing size, nullness, natural alignment, and address range. */
static int32_t ffi_dist_validate_backing(const RtSlot *s, const char *name) {
    size_t eb = rt_dtype_size(s->dtype);
    if (eb == 0 || s->numel < 0 || (uint64_t)s->numel > SIZE_MAX / eb ||
        s->nbytes != (size_t)s->numel * eb || (!s->is_external && s->nbytes > s->alloc_bytes)) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG alltoall %s has malformed tensor backing", name);
    }
    if (s->nbytes > 0) {
        if (s->is_cuda) {
            if (!s->dev_ptr || ((uint64_t)s->dev_ptr % eb) != 0 ||
                s->nbytes > UINT64_MAX - (uint64_t)s->dev_ptr) {
                return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG alltoall %s misaligned or null CUDA buffer", name);
            }
        } else {
            uintptr_t p = (uintptr_t)s->host_ptr;
            if (!s->host_ptr || (p % eb) != 0 || s->nbytes > UINTPTR_MAX - p) {
                return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG alltoall %s misaligned or null host buffer", name);
            }
        }
    }
    return RT_FFI_OK;
}

/* Validates handles, backend match, dtype, non-mmap/kv-pool/Metal, backing, and non-overlap. */
static int32_t ffi_dist_validate_slots(const RtState *st, uint64_t in_h, uint64_t out_h,
                                       bool require_same_numel, RtSlot **out_in, RtSlot **out_out) {
    RtSlot *in = rt_lookup_handle((RtState *)st, in_h);
    RtSlot *out = rt_lookup_handle((RtState *)st, out_h);
    if (!in || !out) {
        return ffi_fail(RT_FFI_E_STALE, "ERR_STALE_HANDLE stale tensor handle in alltoall");
    }
    if (in->is_mmap || out->is_mmap || rt_slot_is_readonly(out) ||
        in->is_kv_pool || out->is_kv_pool || in->is_metal || out->is_metal) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG alltoall rejects mmap, kv_pool, or Metal tensors");
    }
    if (in->is_cuda != st->is_cuda || out->is_cuda != st->is_cuda) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG alltoall backend mismatch");
    }
    if (in->dtype != out->dtype) {
        return ffi_fail(RT_FFI_E_DTYPE, "ERR_DTYPE alltoall input/output dtype mismatch");
    }
    int32_t brc = ffi_dist_validate_backing(in, "in");
    if (brc != RT_FFI_OK) return brc;
    brc = ffi_dist_validate_backing(out, "out");
    if (brc != RT_FFI_OK) return brc;
    if (require_same_numel && in->numel != out->numel) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE alltoall input/output numel mismatch (%" PRId64 " vs %" PRId64 ")",
                        in->numel, out->numel);
    }
    if (in->numel > 0 || out->numel > 0) {
        if (in_h == out_h) {
            return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG alltoall requires distinct in_h and out_h");
        }
        if (in->is_cuda) {
            if (rt_nccl_dev_ranges_overlap(in->dev_ptr, in->nbytes, out->dev_ptr, out->nbytes)) {
                return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG alltoall overlapping CUDA byte ranges");
            }
        } else if (in->host_ptr && out->host_ptr && in->nbytes > 0 && out->nbytes > 0) {
            uintptr_t a0 = (uintptr_t)in->host_ptr, b0 = (uintptr_t)out->host_ptr;
            uintptr_t a1 = (a0 <= UINTPTR_MAX - in->nbytes) ? (a0 + in->nbytes) : UINTPTR_MAX;
            uintptr_t b1 = (b0 <= UINTPTR_MAX - out->nbytes) ? (b0 + out->nbytes) : UINTPTR_MAX;
            if (a0 < b1 && b0 < a1) {
                return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG alltoall overlapping host buffers");
            }
        }
    }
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

RT_FFI_API int32_t alien_ml_ffi_nccl_alltoall(RtFfiState *handle, int32_t pg_id,
                                              uint64_t in_h, uint64_t out_h,
                                              int32_t ev_slot, uint32_t flags) {
    if ((flags & ~RT_FFI_ALLTOALL_FLAGS_MASK) != 0u) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG unknown alltoall flags 0x%x", flags);
    }
    if (ev_slot < 0 || ev_slot >= RT_NCCL_COMM_EV_SLOTS) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG ev_slot %d out of range [0, %d)",
                        (int)ev_slot, RT_NCCL_COMM_EV_SLOTS);
    }
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return ffi_leave(rc);

    rc = ffi_dist_check_capture(st, "alltoall");
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    if (st->is_cuda && !ffi_join_async_if_pending(st)) {
        return ffi_leave(ffi_fail(RT_FFI_E_POISONED,
                                  "ERR_SESSION_POISONED async plan join failed before alltoall"));
    }

    bool wire_bf16 = (flags & RT_FFI_ALLTOALL_FLAG_WIRE_BF16) != 0u;
    bool is_async = (flags & RT_FFI_ALLTOALL_FLAG_ASYNC) != 0u;

    RtSlot *in = NULL, *out = NULL;
    rc = ffi_dist_validate_slots(st, in_h, out_h, true, &in, &out);
    if (rc != RT_FFI_OK) return ffi_leave(rc);

    if (pg_id == RT_FFI_PG_LOCAL) {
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
        if (!rt_nccl_comm_alltoall_async(st, (int)pg_id, in_h, out_h, wire_bf16, (int)ev_slot,
                                         errcode, errbuf, sizeof(errbuf))) {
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
    if (pg->world_size <= 0 || (in->numel % (int64_t)pg->world_size) != 0) {
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE numel %" PRId64 " not divisible by world %d",
                                  in->numel, pg->world_size));
    }
    if (pg->world_size == 1) {
        return ffi_leave(ffi_dist_local_copy(st, in, out, out_h));
    }
    return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED,
                              "ERR_UNSUPPORTED multi-rank alltoall FFI requires a CUDA NCCL process group"));
}

RT_FFI_API int32_t alien_ml_ffi_nccl_alltoallv(RtFfiState *handle, int32_t pg_id,
                                               uint64_t in_h, uint64_t out_h,
                                               int32_t world_size,
                                               const int64_t *send_splits,
                                               const int64_t *recv_splits,
                                               int32_t ev_slot, uint32_t flags) {
    if ((flags & ~RT_FFI_ALLTOALL_FLAGS_MASK) != 0u) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG unknown alltoallv flags 0x%x", flags);
    }
    if (ev_slot < 0 || ev_slot >= RT_NCCL_COMM_EV_SLOTS) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG ev_slot %d out of range [0, %d)",
                        (int)ev_slot, RT_NCCL_COMM_EV_SLOTS);
    }
    if (world_size <= 0 || world_size > RT_DIST_MAX_WORLD || !send_splits || !recv_splits) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG invalid world_size=%d or NULL split arrays",
                        (int)world_size);
    }
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return ffi_leave(rc);

    rc = ffi_dist_check_capture(st, "alltoallv");
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    if (st->is_cuda && !ffi_join_async_if_pending(st)) {
        return ffi_leave(ffi_fail(RT_FFI_E_POISONED,
                                  "ERR_SESSION_POISONED async plan join failed before alltoallv"));
    }

    bool wire_bf16 = (flags & RT_FFI_ALLTOALL_FLAG_WIRE_BF16) != 0u;
    bool is_async = (flags & RT_FFI_ALLTOALL_FLAG_ASYNC) != 0u;

    RtSlot *in = NULL, *out = NULL;
    rc = ffi_dist_validate_slots(st, in_h, out_h, false, &in, &out);
    if (rc != RT_FFI_OK) return ffi_leave(rc);

    if (pg_id == RT_FFI_PG_LOCAL) {
        if (world_size != 1) {
            return ffi_leave(ffi_fail(RT_FFI_E_INVAL,
                                      "ERR_INVALID_ARG RT_FFI_PG_LOCAL requires world_size == 1 (got %d)",
                                      (int)world_size));
        }
        if (send_splits[0] < 0 || recv_splits[0] < 0 ||
            send_splits[0] != in->numel || recv_splits[0] != out->numel ||
            send_splits[0] != recv_splits[0]) {
            return ffi_leave(ffi_fail(RT_FFI_E_INVAL,
                                      "ERR_SHAPE local alltoallv split mismatch (send=%" PRId64 " recv=%" PRId64
                                      " in=%" PRId64 " out=%" PRId64 ")",
                                      send_splits[0], recv_splits[0], in->numel, out->numel));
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
        if (!rt_nccl_comm_alltoallv_async(st, (int)pg_id, in_h, out_h, (int)world_size,
                                          send_splits, recv_splits, wire_bf16, (int)ev_slot,
                                          errcode, errbuf, sizeof(errbuf))) {
            return ffi_leave(ffi_fail(ffi_dist_map_err(st, errcode), "%s %s",
                                      errcode[0] ? errcode : "ERR_DIST_NCCL", errbuf));
        }
        ht_dense_invalidate(st);
        if (!is_async) {
            if (!rt_nccl_comm_wait(st, (int)pg_id, (int)ev_slot, errcode, errbuf, sizeof(errbuf))) {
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
    if (pg->world_size != (int)world_size) {
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG world_size=%d != pg world=%d",
                                  (int)world_size, pg->world_size));
    }
    if (pg->world_size == 1) {
        if (send_splits[0] < 0 || recv_splits[0] < 0 ||
            send_splits[0] != in->numel || recv_splits[0] != out->numel ||
            send_splits[0] != recv_splits[0]) {
            return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_SHAPE single-rank alltoallv split mismatch"));
        }
        return ffi_leave(ffi_dist_local_copy(st, in, out, out_h));
    }
    return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED,
                              "ERR_UNSUPPORTED multi-rank alltoallv FFI requires a CUDA NCCL process group"));
}

RT_FFI_API int32_t alien_ml_ffi_nccl_comm_wait(RtFfiState *handle, int32_t pg_id, int32_t ev_slot) {
    if (ev_slot < 0 || ev_slot >= RT_NCCL_COMM_EV_SLOTS) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG ev_slot %d out of range [0, %d)",
                        (int)ev_slot, RT_NCCL_COMM_EV_SLOTS);
    }
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return ffi_leave(rc);

    rc = ffi_dist_check_capture(st, "nccl_comm_wait");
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
    if (!rt_nccl_comm_wait(st, (int)pg_id, (int)ev_slot, errcode, errbuf, sizeof(errbuf))) {
        return ffi_leave(ffi_fail(ffi_dist_map_err(st, errcode), "%s %s",
                                  errcode[0] ? errcode : "ERR_CUDA", errbuf));
    }
    return ffi_leave(RT_FFI_OK);
}

RT_FFI_API int32_t alien_ml_ffi_nccl_comm_sync(RtFfiState *handle, int32_t pg_id) {
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return ffi_leave(rc);

    rc = ffi_dist_check_capture(st, "nccl_comm_sync");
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
    if (!rt_nccl_comm_sync(st, (int)pg_id, errcode, errbuf, sizeof(errbuf))) {
        return ffi_leave(ffi_fail(ffi_dist_map_err(st, errcode), "%s %s",
                                  errcode[0] ? errcode : "ERR_CUDA", errbuf));
    }
    return ffi_leave(RT_FFI_OK);
}

#endif /* ALIEN_ML_RT_FFI_DIST_H */
