#ifndef ALIEN_ML_RT_FFI_DW_H
#define ALIEN_ML_RT_FFI_DW_H

/* Private implementation for alien_ml_rt_lib.c, after ffi_check_poison.
 * The public declarations below belong in rt_ffi_api.h at integration. */
#include <float.h>
/* Keep stand-alone users of alien_ml_rt_lib.c linkable. This is the shared
 * library's only copy of the native implementation. */
#include "rt_dw_stream.c"

/* The definition lives with the runtime's typed tensor write helpers. */
static int32_t ffi_write_slot_locked(RtState *st, RtSlot *s, const void *src, uint64_t nbytes);

/* The public RtFfiDwConfig, RtFfiDwBatch and function declarations are in
 * rt_ffi_api.h. */

_Static_assert(offsetof(RtFfiDwConfig, hash_seed) == 96 && sizeof(RtFfiDwConfig) == 104 &&
               sizeof(RtFfiDwBatch) == 16, "ALDW Alien FFI layout");
_Static_assert((int)RT_DW_ARGS == RT_FFI_DW_TARGETS, "ALDW target count");

struct FfiDwStream {
    rt_dw_stream_t *native;
    uint64_t id;
    size_t capacities[RT_FFI_DW_TARGETS];
    RtDtype dtypes[RT_FFI_DW_TARGETS];
    bool cuda, leased, fork_locked;
    rt_dw_gpu_slab_t slab;
};

/* Only called when the runtime's atfork prepare obtained g_ffi_mu. The worker
 * mutex protects the cancellation writer from closing and recycling its fd
 * between this snapshot and fork. Never block in a prepare handler. */
static void ffi_dw_atfork_prepare(void) {
    for (int i = 0; i < RT_FFI_MAX_CONTEXTS; ++i) {
        struct FfiDwStream *dw = g_ffi_ctxs[i].dw;
        if (dw) dw->fork_locked = pthread_mutex_trylock(&dw->native->mutex) == 0;
    }
}

static void ffi_dw_atfork_parent(void) {
    for (int i = 0; i < RT_FFI_MAX_CONTEXTS; ++i) {
        struct FfiDwStream *dw = g_ffi_ctxs[i].dw;
        if (dw && dw->fork_locked) {
            dw->fork_locked = false;
            pthread_mutex_unlock(&dw->native->mutex);
        }
    }
}

/* The child abandons the inherited runtime instead of joining vanished
 * threads. The source and read end are stable while g_ffi_mu is held. If a
 * worker owned its mutex at fork, leave the possibly recycled writer alone;
 * it is close-on-exec. These are only the child's descriptor table entries. */
static void ffi_dw_atfork_child(void) {
    for (int i = 0; i < RT_FFI_MAX_CONTEXTS; ++i) {
        struct FfiDwStream *dw = g_ffi_ctxs[i].dw;
        if (!dw) continue;
        rt_dw_stream_t *s = dw->native;
        const DwSource *src = s->source.ctx; /* FFI opens only native file sources. */
        close(src->fd);
        close(s->cancel[0]);
        if (dw->fork_locked && s->cancel[1] >= 0) close(s->cancel[1]);
    }
}

/* Serialized by the runtime entry mutex; stream IDs never alias reopened streams. */
static uint64_t g_ffi_dw_id;
#define FFI_DW_LIMIT_BYTES (UINT64_C(64) << 30)

static int32_t ffi_dw_status(const char *op, int rc) {
    switch (rc) {
        case RT_DW_OK: return RT_FFI_OK;
        case RT_DW_AGAIN: return RT_FFI_DW_AGAIN;
        case RT_DW_EOF: return RT_FFI_DW_EOF;
        case RT_DW_INVALID: return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG ALDW %s", op);
        case RT_DW_LIMIT: return ffi_fail(RT_FFI_E_OVERFLOW, "ERR_TOO_LARGE ALDW %s", op);
        case RT_DW_NOMEM: return ffi_fail(RT_FFI_E_OOM, "ERR_OOM ALDW %s", op);
        case RT_DW_CUDA_ERROR: return ffi_fail(RT_FFI_E_CUDA, "ERR_CUDA ALDW %s", op);
        case RT_DW_UNAVAILABLE: return ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_UNSUPPORTED ALDW %s", op);
        case RT_DW_BUSY: return ffi_fail(RT_FFI_E_BUSY, "ERR_BUSY ALDW %s", op);
        case RT_DW_FORMAT: return ffi_fail(RT_FFI_E_RPC, "ERR_FORMAT ALDW %s", op);
        default: return ffi_fail(RT_FFI_E_RPC, "ERR_IO ALDW %s (status %d)", op, rc);
    }
}

/* Only the session's primary compute stream can receive asynchronous copies.
 * Its normal slot-use epochs and stream-switch barriers cover these writes. */
static int32_t ffi_dw_check_cuda(RtState *st, bool copy) {
    if (g_ffi_bind_failed || !st->cu.ctx || !st->cu.cuCtxGetCurrent)
        return ffi_dw_status("cannot bind the session context", RT_DW_CUDA_ERROR);
    CUcontext current = NULL;
    if (st->cu.cuCtxGetCurrent(&current) != CUDA_SUCCESS || current != st->cu.ctx)
        return ffi_dw_status("wrong current CUDA context", RT_DW_CUDA_ERROR);
    if (st->cu.is_capturing || st->cu.capture_stuck ||
        (copy && (st->has_user_streams || st->dlpack_stream_active)))
        return ffi_dw_status("requires the uncaptured session compute stream", RT_DW_UNAVAILABLE);
    if (copy) {
        CUresult (*is_capturing)(CUstream, int *) = NULL;
        rt_cuda_load_opt_sym(st->cu.dl_handle, "cuStreamIsCapturing", &is_capturing);
        int status = 0;
        if (!is_capturing || !st->cu.cuMemcpyDtoDAsync_v2)
            return ffi_dw_status("requires CUDA stream capture query and asynchronous device copies", RT_DW_UNAVAILABLE);
        if (is_capturing(st->cu.stream, &status) != CUDA_SUCCESS)
            return ffi_dw_status("could not query CUDA capture state", RT_DW_CUDA_ERROR);
        if (status != 0)
            return ffi_dw_status("cannot run during CUDA stream capture", RT_DW_UNAVAILABLE);
    }
    return RT_FFI_OK;
}

/* Validate array lengths and arithmetic before conversion, allocation or file I/O.
 * The native stream validates the input layout and wire format independently. */
static int ffi_dw_config(struct FfiDwStream *dw, const RtFfiDwConfig *c, uint64_t rows, uint64_t norm) {
    if (c->batch_size == 0 || c->batch_size > UINT32_MAX || c->d_dense > UINT32_MAX ||
        c->n_tables > UINT32_MAX || c->n_uhm_seqs > UINT32_MAX || c->uhm_max_len > UINT32_MAX ||
        c->n_task_labels > UINT32_MAX || c->backend > RT_DW_CUDA || c->repeat > 1 ||
        (c->sparse_offset_dtype != RT_FFI_I32 && c->sparse_offset_dtype != RT_FFI_I64) ||
        rows != c->n_tables || norm != 2 * c->d_dense ||
        (!c->n_tables && c->max_sparse_ids) || (!c->n_uhm_seqs && c->max_uhm_ids) ||
        c->max_frame_bytes < RT_DW_HEADER_BYTES) return RT_DW_INVALID;
    uint64_t b = c->batch_size, offsets = b * c->n_tables + 1, history = b * c->n_uhm_seqs;
    if (c->max_frame_bytes > FFI_DW_LIMIT_BYTES || c->max_frame_bytes > PTRDIFF_MAX ||
        c->max_uhm_ids > FFI_DW_LIMIT_BYTES / 8 || history >= FFI_DW_LIMIT_BYTES / 8 ||
        (c->sparse_offset_dtype == RT_FFI_I32 && c->max_sparse_ids > INT32_MAX) ||
        (c->uhm_max_len && history > (FFI_DW_LIMIT_BYTES / 8) / c->uhm_max_len) ||
        b * c->d_dense > FFI_DW_LIMIT_BYTES / 4 || norm > SIZE_MAX / sizeof(double) ||
        rows > SIZE_MAX / sizeof(uint64_t)) return RT_DW_LIMIT;
    const uint64_t counts[] = {b * c->d_dense, offsets, c->max_sparse_ids,
                               history * c->uhm_max_len, b * c->n_task_labels, b * c->n_task_labels};
    const RtDtype dtypes[] = {DT_BF16, (RtDtype)c->sparse_offset_dtype, DT_I64, DT_I64, DT_F32, DT_F32};
    for (unsigned i = 0; i < RT_FFI_DW_TARGETS; ++i) {
        size_t width = rt_dtype_size(dtypes[i]);
        if (counts[i] > FFI_DW_LIMIT_BYTES / width || counts[i] > SIZE_MAX / width) return RT_DW_LIMIT;
        dw->capacities[i] = (size_t)counts[i] * width;
        dw->dtypes[i] = dtypes[i];
    }
    return RT_DW_OK;
}

/* Open while the session CUDA context (if any) is current. On success the
 * native stream owns the file; on failure we still own it and close it here. */
static int ffi_dw_start(struct FfiDwStream *dw, const char *path, const RtFfiDwConfig *c,
                        const uint64_t *rows, const double *norm, size_t n) {
    float *f32 = n ? malloc(n * sizeof(*f32)) : NULL;
    if (n && !f32) return RT_DW_NOMEM;
    for (size_t i = 0; i < n; ++i) {
        if (!isfinite(norm[i]) || fabs(norm[i]) > FLT_MAX) {
            free(f32);
            return RT_DW_INVALID;
        }
        f32[i] = (float)norm[i];
    }
    for (uint64_t i = 0; i < c->n_tables; ++i) {
        if (rows[i] == 0 || rows[i] > INT64_MAX) {
            free(f32);
            return RT_DW_INVALID;
        }
    }
    rt_dw_source_t source = rt_dw_source_file_open(path);
    if (!source.read_batch) {
        int rc = errno == ENOMEM ? RT_DW_NOMEM : RT_DW_IO;
        free(f32);
        return rc;
    }
    rt_dw_stream_config_t config = {
        (uint32_t)c->batch_size, (uint32_t)c->d_dense, (uint32_t)c->n_tables, (uint32_t)c->n_uhm_seqs,
        (uint32_t)c->uhm_max_len, (uint32_t)c->n_task_labels, dw->cuda ? RT_DW_CUDA : RT_DW_CPU,
        (uint32_t)c->repeat, (int32_t)c->sparse_offset_dtype, c->max_sparse_ids, c->max_uhm_ids,
        (size_t)c->max_frame_bytes, rows, c->hash_seed, f32, n ? f32 + c->d_dense : NULL
    };
    int rc = rt_dw_stream_create(&dw->native, source, &config);
    free(f32);
    if (rc != RT_DW_OK) {
        source.close(source.ctx);
        return rc;
    }
    rc = rt_dw_stream_start(dw->native);
    if (rc != RT_DW_OK) {
        (void)rt_dw_stream_destroy(dw->native); /* context is current and nothing was leased */
        dw->native = NULL;
    }
    return rc;
}

RT_FFI_API int32_t alien_ml_ffi_dw_open(RtFfiState *handle, const char *path, const RtFfiDwConfig *c,
                                       const uint64_t *rows, uint64_t nrows,
                                       const double *norm, uint64_t nnorm, uint64_t *out_stream) {
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    if (!out_stream || !path || !*path || !c || (nrows && !rows) || (nnorm && !norm))
        return ffi_leave(ffi_dw_status("missing open argument", RT_DW_INVALID));
    rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    if (g_ffi_active_slot->dw) return ffi_leave(ffi_dw_status("session already has an open stream", RT_DW_BUSY));
    if (g_ffi_dw_id == (UINT64_C(1) << 60) - 1)
        return ffi_leave(ffi_dw_status("stream IDs exhausted", RT_DW_LIMIT));
    struct FfiDwStream dw = {.cuda = st->is_cuda};
    int drc = ffi_dw_config(&dw, c, nrows, nnorm);
    if (drc != RT_DW_OK) return ffi_leave(ffi_dw_status("invalid stream configuration", drc));
    if (st->is_metal || (c->backend != RT_DW_AUTO && c->backend != (dw.cuda ? RT_DW_CUDA : RT_DW_CPU)))
        return ffi_leave(ffi_dw_status("stream backend does not match the session", RT_DW_UNAVAILABLE));
#ifdef ALIEN_ML_WITH_VULKAN
    if (st->vulkan) return ffi_leave(ffi_dw_status("Vulkan sessions are not supported", RT_DW_UNAVAILABLE));
#endif
    if (dw.cuda && (rc = ffi_dw_check_cuda(st, true)) != RT_FFI_OK) return ffi_leave(rc);
    struct FfiDwStream *entry = malloc(sizeof(*entry));
    if (!entry) return ffi_leave(ffi_dw_status("allocating stream entry", RT_DW_NOMEM));
    drc = ffi_dw_start(&dw, path, c, rows, norm, (size_t)nnorm);
    if (drc != RT_DW_OK) {
        free(entry);
        return ffi_leave(ffi_dw_status("opening or starting stream", drc));
    }
    dw.id = ++g_ffi_dw_id;
    *entry = dw;
    g_ffi_active_slot->dw = entry;
    *out_stream = dw.id;
    return ffi_leave(RT_FFI_OK);
}

/* Resolve without marking use until we actually have a batch. Reject mmap
 * targets (including writable mappings) so a CPU copy cannot fault midway. */
static int32_t ffi_dw_targets(RtState *st, const struct FfiDwStream *dw, const uint64_t *targets, RtSlot **slots) {
    for (unsigned i = 0; i < RT_FFI_DW_TARGETS; ++i) {
        if (!targets[i] && !dw->capacities[i]) continue;
        RtSlot *s = rt_lookup_handle_peek(st, targets[i]);
        if (!s) return ffi_fail(RT_FFI_E_STALE, "ERR_STALE_HANDLE ALDW target %u", i);
        if (s->dtype != dw->dtypes[i]) return ffi_fail(RT_FFI_E_DTYPE, "ERR_BAD_DTYPE ALDW target %u", i);
        if (s->is_cuda != dw->cuda || s->is_mmap || s->is_metal || s->is_kv_pool || s->is_external || rt_slot_is_readonly(s))
            return ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_UNSUPPORTED ALDW target %u storage", i);
        if (s->nbytes < dw->capacities[i])
            return ffi_fail(RT_FFI_E_OVERFLOW, "ERR_TOO_LARGE ALDW target %u capacity", i);
        for (unsigned j = 0; j < i; ++j)
            if (slots[j] == s) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG duplicate ALDW target %u", i);
        slots[i] = s;
    }
    return RT_FFI_OK;
}

static int32_t ffi_dw_copy(RtState *st, struct FfiDwStream *dw, RtSlot *const *slots) {
    if (dw->cuda) ht_dense_invalidate(st);
    for (unsigned i = 0; i < RT_FFI_DW_TARGETS; ++i) {
        const RtDlPtrArg *a = &dw->slab.args[i];
        if (!a->numel) continue;
        RtSlot *s = slots[i];
        size_t n = (size_t)a->numel * rt_dtype_size(dw->dtypes[i]);
        if (dw->cuda) {
            s->last_use_epoch = st->comp_epoch ? st->comp_epoch : 1u;
            if (st->cu.cuMemcpyDtoDAsync_v2(s->dev_ptr, a->dev_ptr, n, st->cu.stream) != CUDA_SUCCESS)
                return ffi_dw_status("copying a device batch", RT_DW_CUDA_ERROR);
        } else {
            int32_t rc = ffi_write_slot_locked(st, s, (const void *)(uintptr_t)a->dev_ptr, n);
            if (rc != RT_FFI_OK) return rc;
        }
    }
    return RT_FFI_OK;
}

static int ffi_dw_release(struct FfiDwStream *dw) {
    if (!dw->leased) return RT_DW_OK;
    int rc = rt_dw_stream_release_gpu_batch(dw->native, &dw->slab);
    if (rc == RT_DW_OK) dw->leased = false;
    return rc;
}

RT_FFI_API int32_t alien_ml_ffi_dw_next_batch(RtFfiState *handle, uint64_t id, const uint64_t *targets,
                                             uint64_t n, RtFfiDwBatch *out) {
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    struct FfiDwStream *dw = g_ffi_active_slot->dw;
    if (!dw || dw->id != id) return ffi_leave(ffi_fail(RT_FFI_E_STALE, "ERR_STALE_HANDLE ALDW stream"));
    if (!targets || n != RT_FFI_DW_TARGETS || !out)
        return ffi_leave(ffi_dw_status("expected six targets and batch output", RT_DW_INVALID));
    rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    if (dw->cuda && (rc = ffi_dw_check_cuda(st, true)) != RT_FFI_OK) return ffi_leave(rc);
    RtSlot *slots[RT_FFI_DW_TARGETS] = {0};
    rc = ffi_dw_targets(st, dw, targets, slots);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    uint64_t compute = dw->cuda ? (uintptr_t)st->cu.stream : 0;
    int drc = rt_dw_stream_acquire_gpu_batch(dw->native, compute, &dw->slab);
    if (drc != RT_DW_OK) return ffi_leave(ffi_dw_status("polling a batch", drc));
    dw->leased = true;
    rc = ffi_dw_copy(st, dw, slots);
    drc = ffi_dw_release(dw); /* Enqueue slab reuse after even a partially submitted copy. */
    if (drc != RT_DW_OK) {
        st->poisoned = true; /* Only close/destroy may retry the retained lease. */
        return ffi_leave(ffi_dw_status("releasing a batch", drc));
    }
    if (rc == RT_FFI_OK) *out = (RtFfiDwBatch){dw->slab.sequence, dw->slab.args[RT_DW_ARG_SPARSE_IDS].numel};
    return ffi_leave(rc);
}

/* Session teardown calls this with g_ffi_mu held, after aborting capture and
 * before dropping the CUDA context. The entry stays live if native destroy
 * could not start. */
static int32_t ffi_dw_cleanup_locked(RtState *st, FfiCtxSlot *slot) {
    struct FfiDwStream *dw = slot->dw;
    if (!dw) return RT_FFI_OK;
    if (dw->cuda) {
        int32_t rc = ffi_dw_check_cuda(st, false);
        if (rc != RT_FFI_OK) return rc;
    }
    int rc = ffi_dw_release(dw);
    if (rc != RT_DW_OK) return ffi_dw_status("releasing the last batch", rc);
    rc = rt_dw_stream_destroy(dw->native);
    if (rc == RT_DW_OK || rc == RT_DW_CUDA_ERROR) {
        free(dw);
        slot->dw = NULL;
    }
    return ffi_dw_status("closing stream", rc);
}

/* Destroy cannot retain a session forever if the driver revoked its context
 * or an event record failed. Stop and join every host worker before allowing
 * runtime teardown. Leave CUDA objects (including pinned host memory) to the
 * driver instead of freeing possibly in-flight buffers in an unknown context. */
static void ffi_dw_destroy_session_locked(RtState *st, FfiCtxSlot *slot) {
    (void)ffi_dw_cleanup_locked(st, slot);
    struct FfiDwStream *dw = slot->dw;
    if (!dw) return;
    rt_dw_stream_t *s = dw->native;
    pthread_mutex_lock(&s->mutex);
    dw_stop(s);
    pthread_mutex_unlock(&s->mutex);
    if (s->have_producer) pthread_join(s->producer, NULL);
    if (s->have_uploader) pthread_join(s->uploader, NULL);
    s->source.close(s->source.ctx);
    if (s->cu.lib) {
        dlclose(s->cu.lib);
        s->cu.lib = NULL;
        s->host_ring = NULL;
    }
    dw_free(s);
    free(dw);
    slot->dw = NULL;
}

RT_FFI_API int32_t alien_ml_ffi_dw_close(RtFfiState *handle, uint64_t id) {
    RtState *st = NULL;
    /* Permit cleanup after SHUTDOWN or poisoning. Do not ignore a failed CUDA bind. */
    int32_t rc = ffi_enter(handle, true, &st);
    if (rc != RT_FFI_OK) return rc;
    FfiCtxSlot *slot = g_ffi_active_slot;
    if (!slot->dw || slot->dw->id != id)
        return ffi_leave(ffi_fail(RT_FFI_E_STALE, "ERR_STALE_HANDLE ALDW stream"));
    return ffi_leave(ffi_dw_cleanup_locked(st, slot));
}

#endif
