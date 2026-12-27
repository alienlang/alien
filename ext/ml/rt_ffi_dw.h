#ifndef ALIEN_ML_RT_FFI_DW_H
#define ALIEN_ML_RT_FFI_DW_H

/* Private implementation for alien_ml_rt_lib.c, after ffi_check_poison.
 * The public declarations below belong in rt_ffi_api.h at integration.
 * Config and norm/rows validation: ext/ml/kernels/w5a_metal_dw_recsys_leaves.aln. Target checks, CUDA gate,
 * config conversion and error texts: ext/ml/kernels/rt_dw_stream_leaves.aln. */
#include <float.h>
#include <stddef.h>
#include <stdint.h>
/* Keep stand-alone users of alien_ml_rt_lib.c linkable. This is the shared
 * library's only copy of the native implementation. */
#include "rt_dw_stream.c"

#ifndef ALIEN_ML_HAVE_W5A_LEAVES
#error "ext/ml/rt_ffi_dw.h requires -DALIEN_ML_HAVE_W5A_LEAVES + w5a_metal_dw_recsys_leaves.o"
#endif

/* The definition lives with the runtime's typed tensor write helpers. */
static int32_t ffi_write_slot_locked(RtState *st, RtSlot *s, const void *src, uint64_t nbytes);

typedef struct { uint64_t caps[RT_FFI_DW_TARGETS]; int64_t dtypes[RT_FFI_DW_TARGETS]; } W5aDwCfgOut;
typedef struct { RtSlot *slot; uint64_t handle, nbytes; int32_t dtype, writable; } DwTarget;

/* rt_dw_stream.c pins the LP64 ABI and the other RT_DW_* values. */
_Static_assert(offsetof(RtFfiDwConfig, hash_seed) == 96 && sizeof(RtFfiDwConfig) == 104 && sizeof(RtFfiDwBatch) == 16 &&
               (int)RT_DW_ARGS == RT_FFI_DW_TARGETS && sizeof(W5aDwCfgOut) == 96 && offsetof(W5aDwCfgOut, dtypes) == 48 &&
               sizeof(DwTarget) == 32 && offsetof(DwTarget, handle) == 8 && offsetof(DwTarget, nbytes) == 16 &&
               offsetof(DwTarget, dtype) == 24 && offsetof(DwTarget, writable) == 28 &&
               DT_F32 == 0 && DT_I32 == 2 && DT_I64 == 4 && DT_BF16 == 8, "ALDW FFI and W5a layouts");
_Static_assert(RT_DW_CUDA == 2 && RT_DW_NOMEM == -5 && RT_DW_UNAVAILABLE == -7 && RT_DW_BUSY == -8 &&
               RT_FFI_DW_AGAIN == 2 && RT_FFI_DW_EOF == 3 && RT_FFI_E_INVAL == -1 && RT_FFI_E_BUSY == -2 &&
               RT_FFI_E_OVERFLOW == -4 && RT_FFI_E_RPC == -5 && RT_FFI_E_OOM == -6 && RT_FFI_E_STALE == -7 &&
               RT_FFI_E_DTYPE == -8 && RT_FFI_E_UNSUPPORTED == -9 && RT_FFI_E_CUDA == -11, "ALDW FFI status codes");

extern int64_t w5a_md_ffi_dw_config(const uint8_t *cfg, int64_t clen, int64_t rows, int64_t norm,
                                    uint8_t *out, int64_t olen);
extern int64_t w5a_md_ffi_dw_validate_norm_rows(const uint8_t *norm, int64_t nlen,
                                                const uint8_t *rows, int64_t rlen,
                                                int64_t n_norm, int64_t n_tables);
extern int32_t dw_fs_ffi_msg(int32_t msg, int32_t rc, char *out, int32_t cap);
extern int32_t dw_fs_ffi_cuda_gate(uint32_t facts, int32_t copy);
extern int32_t dw_fs_ffi_targets(DwTarget *t, const W5aDwCfgOut *want);
extern int32_t dw_fs_ffi_config(const RtFfiDwConfig *c, const uint64_t *rows, const double *norm, float *f32, int32_t cuda,
                                rt_dw_stream_config_t *out);

/* Message ids of dw_fs_ffi_msg, which owns the texts. DW_MSG_CONFIG to DW_MSG_CLOSE report the status passed
 * with them; every other id implies its own. The CUDA gate and target checks return further ids. */
enum { DW_MSG_OPEN_ARG = 1, DW_MSG_OPEN_TWICE, DW_MSG_IDS, DW_MSG_BACKEND, DW_MSG_VULKAN, DW_MSG_ENTRY, DW_MSG_NEXT_ARG, DW_MSG_COPY,
       DW_MSG_CONFIG, DW_MSG_START, DW_MSG_POLL, DW_MSG_RELEASE, DW_MSG_RELEASE_LAST, DW_MSG_CLOSE, DW_MSG_STALE };
_Static_assert(DW_MSG_CONFIG == 9 && DW_MSG_STALE == 15, "message ids must match rt_dw_stream_leaves.aln");

struct FfiDwStream {
    rt_dw_stream_t *native;
    uint64_t id;
    W5aDwCfgOut cfg_out;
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

/* Records message msg for failures and returns the RT_FFI_* code of msg and RT_DW_* status rc. */
static int32_t ffi_dw_status(int msg, int rc) {
    char text[128];
    int32_t code = dw_fs_ffi_msg(msg, rc, text, (int32_t)sizeof(text));
    return code < 0 ? ffi_fail(code, "%s", text) : code;
}

/* Only the session's primary compute stream can receive asynchronous copies.
 * Its normal slot-use epochs and stream-switch barriers cover these writes. */
static int32_t ffi_dw_check_cuda(RtState *st, bool copy) {
    CUresult (*is_capturing)(CUstream, int *) = NULL;
    CUcontext current = NULL;
    int status = 0;
    uint32_t facts = !g_ffi_bind_failed && st->cu.ctx && st->cu.cuCtxGetCurrent;
    if (facts && st->cu.cuCtxGetCurrent(&current) == CUDA_SUCCESS && current == st->cu.ctx) facts |= 2u;
    if (st->cu.is_capturing || st->cu.capture_stuck) facts |= 4u;
    if (st->has_user_streams || st->dlpack_stream_active) facts |= 8u;
    if (copy && facts == 3u) {
        rt_cuda_load_opt_sym(st->cu.dl_handle, "cuStreamIsCapturing", &is_capturing);
        if (is_capturing && st->cu.cuMemcpyDtoDAsync_v2)
            facts |= 16u | (is_capturing(st->cu.stream, &status) != CUDA_SUCCESS ? 32u : status != 0 ? 64u : 0u);
    }
    return ffi_dw_status(dw_fs_ffi_cuda_gate(facts, copy), RT_DW_OK);
}

/* Open while the session CUDA context (if any) is current. On success the
 * native stream owns the file; on failure we still own it and close it here. */
static int ffi_dw_start(struct FfiDwStream *dw, const char *path, const RtFfiDwConfig *c,
                        const uint64_t *rows, const double *norm, size_t n) {
    const uint8_t *np = (const uint8_t *)(norm ? norm : (const double *)&dw);
    const uint8_t *rp = (const uint8_t *)(rows ? rows : (const uint64_t *)&dw);
    if (w5a_md_ffi_dw_validate_norm_rows(np, (int64_t)(n * sizeof(double)), rp, (int64_t)((size_t)c->n_tables * sizeof(uint64_t)),
                                         (int64_t)n, (int64_t)c->n_tables) != RT_DW_OK) return RT_DW_INVALID;
    rt_dw_stream_config_t config;
    float *f32 = n ? malloc(n * sizeof(*f32)) : NULL;
    if (n && !f32) return RT_DW_NOMEM;
    (void)dw_fs_ffi_config(c, rows, norm, f32, dw->cuda, &config);
    rt_dw_source_t source = rt_dw_source_file_open(path);
    int rc = !source.read_batch ? (errno == ENOMEM ? RT_DW_NOMEM : RT_DW_IO) : rt_dw_stream_create(&dw->native, source, &config);
    free(f32);
    if (rc != RT_DW_OK) {
        if (source.close) source.close(source.ctx);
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
        return ffi_leave(ffi_dw_status(DW_MSG_OPEN_ARG, 0));
    rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    if (g_ffi_active_slot->dw) return ffi_leave(ffi_dw_status(DW_MSG_OPEN_TWICE, 0));
    if (g_ffi_dw_id == (UINT64_C(1) << 60) - 1)
        return ffi_leave(ffi_dw_status(DW_MSG_IDS, 0));
    struct FfiDwStream dw = {.cuda = st->is_cuda};
    /* Checks array lengths and arithmetic before any allocation or file I/O (INVALID wins over LIMIT). On success
     * nrows <= UINT32_MAX, nnorm <= 2^33 and max_frame_bytes <= 64 GiB, so byte sizes below cannot overflow. */
    int drc = (int)w5a_md_ffi_dw_config((const uint8_t *)c, (int64_t)sizeof(*c), (int64_t)nrows, (int64_t)nnorm,
                                        (uint8_t *)&dw.cfg_out, (int64_t)sizeof(dw.cfg_out));
    if (drc != RT_DW_OK) return ffi_leave(ffi_dw_status(DW_MSG_CONFIG, drc));
    if (st->is_metal || (c->backend != RT_DW_AUTO && c->backend != (dw.cuda ? RT_DW_CUDA : RT_DW_CPU)))
        return ffi_leave(ffi_dw_status(DW_MSG_BACKEND, 0));
#ifdef ALIEN_ML_WITH_VULKAN
    if (st->vulkan) return ffi_leave(ffi_dw_status(DW_MSG_VULKAN, 0));
#endif
    if (dw.cuda && (rc = ffi_dw_check_cuda(st, true)) != RT_FFI_OK) return ffi_leave(rc);
    struct FfiDwStream *entry = malloc(sizeof(*entry));
    if (!entry) return ffi_leave(ffi_dw_status(DW_MSG_ENTRY, 0));
    drc = ffi_dw_start(&dw, path, c, rows, norm, (size_t)nnorm);
    if (drc != RT_DW_OK) {
        free(entry);
        return ffi_leave(ffi_dw_status(DW_MSG_START, drc));
    }
    dw.id = ++g_ffi_dw_id;
    *entry = dw;
    g_ffi_active_slot->dw = entry;
    *out_stream = dw.id;
    return ffi_leave(RT_FFI_OK);
}

/* Resolve without marking use until we actually have a batch. Reject mmap
 * targets (including writable mappings) so a CPU copy cannot fault midway. */
static int32_t ffi_dw_targets(RtState *st, const struct FfiDwStream *dw, const uint64_t *targets, DwTarget *t) {
    for (unsigned i = 0; i < RT_FFI_DW_TARGETS; ++i) {
        RtSlot *s = rt_lookup_handle_peek(st, targets[i]);
        t[i] = (DwTarget){.slot = s, .handle = targets[i]};
        if (!s) continue;
        t[i].nbytes = s->nbytes;
        t[i].dtype = (int32_t)s->dtype;
        t[i].writable = s->is_cuda == dw->cuda && !s->is_mmap && !s->is_metal && !s->is_kv_pool && !s->is_external &&
                        !rt_slot_is_readonly(s);
    }
    return ffi_dw_status(dw_fs_ffi_targets(t, &dw->cfg_out), RT_DW_OK);
}

static int32_t ffi_dw_copy(RtState *st, struct FfiDwStream *dw, const DwTarget *t) {
    if (dw->cuda) ht_dense_invalidate(st);
    for (unsigned i = 0; i < RT_FFI_DW_TARGETS; ++i) {
        const RtDlPtrArg *a = &dw->slab.args[i];
        if (!a->numel) continue;
        RtSlot *s = t[i].slot;
        size_t n = (size_t)a->numel * rt_dtype_size((RtDtype)dw->cfg_out.dtypes[i]);
        if (dw->cuda) {
            s->last_use_epoch = st->comp_epoch ? st->comp_epoch : 1u;
            if (st->cu.cuMemcpyDtoDAsync_v2(s->dev_ptr, a->dev_ptr, n, st->cu.stream) != CUDA_SUCCESS)
                return ffi_dw_status(DW_MSG_COPY, 0);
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
    if (!dw || dw->id != id) return ffi_leave(ffi_dw_status(DW_MSG_STALE, 0));
    if (!targets || n != RT_FFI_DW_TARGETS || !out)
        return ffi_leave(ffi_dw_status(DW_MSG_NEXT_ARG, 0));
    rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    if (dw->cuda && (rc = ffi_dw_check_cuda(st, true)) != RT_FFI_OK) return ffi_leave(rc);
    DwTarget t[RT_FFI_DW_TARGETS];
    rc = ffi_dw_targets(st, dw, targets, t);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    uint64_t compute = dw->cuda ? (uintptr_t)st->cu.stream : 0;
    int drc = rt_dw_stream_acquire_gpu_batch(dw->native, compute, &dw->slab);
    if (drc != RT_DW_OK) return ffi_leave(ffi_dw_status(DW_MSG_POLL, drc));
    dw->leased = true;
    rc = ffi_dw_copy(st, dw, t);
    drc = ffi_dw_release(dw); /* Enqueue slab reuse after even a partially submitted copy. */
    if (drc != RT_DW_OK) {
        st->poisoned = true; /* Only close/destroy may retry the retained lease. */
        return ffi_leave(ffi_dw_status(DW_MSG_RELEASE, drc));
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
    if (rc != RT_DW_OK) return ffi_dw_status(DW_MSG_RELEASE_LAST, rc);
    rc = rt_dw_stream_destroy(dw->native);
    if (rc == RT_DW_OK || rc == RT_DW_CUDA_ERROR) {
        free(dw);
        slot->dw = NULL;
    }
    return ffi_dw_status(DW_MSG_CLOSE, rc);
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
    dw_join(s);
    s->source.close(s->source.ctx);
    if (s->cu.lib) {
        dlclose(s->cu.lib);
        s->cu.lib = NULL;
        s->host_ring = NULL;
    }
    dw_free(s, false);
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
        return ffi_leave(ffi_dw_status(DW_MSG_STALE, 0));
    return ffi_leave(ffi_dw_cleanup_locked(st, slot));
}

#endif
