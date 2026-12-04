#ifndef ALIEN_ML_RT_CUDA_GRAPH_H
#define ALIEN_ML_RT_CUDA_GRAPH_H

#include "rt_common.h"

/* Graph IDs carry a session-local serial as well as the table index. The
 * serial is never reused, even when capture or instantiation fails. */
typedef struct {
    int id;
    int n_handles;
    int active_handles;
    uint64_t allocations;
    uint64_t handles[];
} RtCGraphMeta;

_Static_assert(_Alignof(CudaPoolEntry) >= _Alignof(RtCGraphMeta), "graph metadata alignment");

static RtCGraphMeta *rt_cgraph_meta(const RtCudaGraph *cg) {
    /* The pool entries are first so normal daemon shutdown owns this allocation too. */
    return (RtCGraphMeta *)(void *)(cg->pinned_pool + cg->n_pinned_pool);
}

static bool rt_cgraph_supported(const RtState *st) {
    return st && st->is_cuda && st->cu.loaded && st->cu.stream && st->cu.cuStreamSynchronize &&
           st->cu.cuStreamBeginCapture_v2 && st->cu.cuStreamEndCapture &&
           st->cu.cuGraphInstantiateWithFlags && st->cu.cuGraphLaunch &&
           st->cu.cuGraphExecDestroy && st->cu.cuGraphDestroy;
}

/* Mark an incomplete capture without discarding the stream's capture state.
 * END still has to terminate the driver capture and destroy the graph. */
static void rt_cgraph_mark_failed(RtState *st) {
    if (st->cu.is_capturing) st->cgraphs[st->cu.capturing_gid % RT_MAX_CGRAPHS].n_pinned_pool = -1;
}

/* True iff an nbytes upload into a fresh (256-byte aligned) slot can be captured as the
 * stream-ordered memset nodes of rt_cuda_upload_bytes_cap_safe. Larger uploads would need
 * the legacy-stream cuMemcpyHtoD, which invalidates the capture, so they are refused. */
static bool rt_cuda_upload_capturable(size_t nbytes) {
    return nbytes == 0 || ((nbytes % 4) == 0 && nbytes <= 1024) || nbytes <= 256;
}

/* True iff verb synchronizes or reads back the stream, or frees a graph, which CUDA
 * forbids mid-capture; such verbs are refused instead of poisoning the session. */
static bool rt_cgraph_verb_forbidden(const char *verb) {
    return strcmp(verb, "SYNC") == 0 || strcmp(verb, "DOWNLOAD") == 0 ||
           strcmp(verb, "DOWNLOAD_INLINE") == 0 || strcmp(verb, "CGRAPH_FREE") == 0 ||
           strncmp(verb, "DIST_", 5) == 0;
}

/* Capture constants by value. A synchronous host copy during capture can
 * invalidate the stream; an async copy would retain the caller's temporary. */
static CUresult rt_cuda_upload_bytes_cap_safe(RtState *st, CUdeviceptr dst,
                                              const void *src, size_t nbytes) {
    if (nbytes == 0) return CUDA_SUCCESS;
    if (!st->cu.is_capturing) return st->cu.cuMemcpyHtoD_v2(dst, src, nbytes);
    const uint8_t *p = (const uint8_t *)src;
    if ((dst % 4) == 0 && (nbytes % 4) == 0 && nbytes <= 1024 && st->cu.cuMemsetD32Async) {
        for (size_t off = 0; off < nbytes; off += 4) {
            uint32_t word = rt_device_le32(p + off);
            CUresult r = st->cu.cuMemsetD32Async(dst + off, word, 1, st->cu.stream);
            if (r != CUDA_SUCCESS) {
                rt_cgraph_mark_failed(st);
                return r;
            }
        }
        return CUDA_SUCCESS;
    }
    if (nbytes <= 256 && st->cu.cuMemsetD8Async) {
        for (size_t off = 0; off < nbytes; ++off) {
            CUresult r = st->cu.cuMemsetD8Async(dst + off, p[off], 1, st->cu.stream);
            if (r != CUDA_SUCCESS) {
                rt_cgraph_mark_failed(st);
                return r;
            }
        }
        return CUDA_SUCCESS;
    }
    rt_cgraph_mark_failed(st);
    return RT_CUDA_ERROR_STREAM_CAPTURE_UNSUPPORTED;
}

static bool rt_cgraph_fail(char *code, char *message, size_t size,
                           const char *name, const char *what) {
    if (code) strcpy(code, name);
    if (message && size > 0) snprintf(message, size, "%s", what);
    return false;
}

/* Hands the buffers freed mid-capture (after cu_pool filled up) back to the allocator once
 * no graph can replay them. A poisoned session keeps them quarantined until shutdown. */
static void rt_cgraph_release_cap_pinned(RtState *st) {
    if (st->poisoned) return;
    int n = st->n_cap_pinned;
    CudaPoolEntry *list = st->cap_pinned;
    st->cap_pinned = NULL;
    st->n_cap_pinned = 0;
    st->cap_pinned_cap = 0;
    for (int i = 0; i < n; ++i) rt_cuda_free_dev(st, list[i].dev_ptr, list[i].alloc_bytes);
    free(list);
}

static bool rt_cgraph_begin(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cgraph_supported(st)) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "CUDA Graphs require CUDA Driver API support");
    }
    if (st->poisoned || st->cu.is_capturing) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CUDA Graph capture unavailable in this state");
    }
    int slot = 1;
    while (slot < RT_MAX_CGRAPHS && st->cgraphs[slot].in_use) ++slot;
    /* capturing_gid also remembers the last issued serial between captures. */
    int serial = st->cu.capturing_gid ? st->cu.capturing_gid / RT_MAX_CGRAPHS + 1 : 0;
    if (slot == RT_MAX_CGRAPHS || serial > (INT_MAX - slot) / RT_MAX_CGRAPHS) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_OOM", "CUDA Graph table or id space exhausted");
    }
    if (rt_cuda_sync(st) != CUDA_SUCCESS) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "CUDA sync before graph capture failed");
    }
    /* RELAXED: a capture-time pool miss must be able to cuMemAlloc (and a built-in module
     * may load lazily), which the THREAD_LOCAL and GLOBAL modes prohibit as unsafe calls. */
    CUresult r = st->cu.cuStreamBeginCapture_v2(st->cu.stream, CU_STREAM_CAPTURE_MODE_RELAXED);
    if (r != CUDA_SUCCESS) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuStreamBeginCapture_v2 failed: %d", r);
        return false;
    }
    st->cgraphs[slot] = (RtCudaGraph){ .in_use = true };
    st->cu.is_capturing = true;
    st->cu.capturing_gid = serial * RT_MAX_CGRAPHS + slot;
    return true;
}

static int rt_cgraph_end(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cgraph_supported(st) || !st->cu.is_capturing) {
        rt_cgraph_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "no active CUDA Graph capture");
        return -1;
    }
    int id = st->cu.capturing_gid;
    RtCudaGraph *cg = &st->cgraphs[id % RT_MAX_CGRAPHS];
    CUgraph graph = NULL;
    CUresult r = st->cu.cuStreamEndCapture(st->cu.stream, &graph);
    st->cu.is_capturing = false;
    cg->in_use = false;
    if (r != CUDA_SUCCESS || !graph) {
        if (graph) (void)st->cu.cuGraphDestroy(graph);
        /* The driver documents that an invalidated capture has ended. For other
         * errors we cannot assume the stream is safe for subsequent RPCs. */
        if (r != RT_CUDA_ERROR_STREAM_CAPTURE_INVALIDATED) st->poisoned = true;
        /* No graph will replay: buffers pinned mid-capture go back to the allocator. */
        rt_cgraph_release_cap_pinned(st);
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuStreamEndCapture failed: %d", r);
        return -1;
    }

    if (cg->n_pinned_pool < 0) {
        (void)st->cu.cuGraphDestroy(graph);
        rt_cgraph_release_cap_pinned(st);
        rt_cgraph_fail(errcode, errbuf, errsz, "ERR_CUDA", "discarded incomplete CUDA Graph capture");
        return -1;
    }

    /* Capture can use arbitrary daemon verbs. With no per-node slot list,
     * conservatively snapshot all live handles and quarantine the scratch pool,
     * together with every buffer freed mid-capture after the pool filled up.
     * Slot and pool capacities are bounded by the daemon's fixed tables. */
    int n_pool = st->cu_pool_len + st->n_cap_pinned;
    size_t pool_bytes = (size_t)n_pool * sizeof(CudaPoolEntry);
    size_t refs_bytes = (size_t)st->active_handles * sizeof(uint64_t);
    CudaPoolEntry *pool = malloc(pool_bytes + sizeof(RtCGraphMeta) + refs_bytes);
    if (!pool) {
        (void)st->cu.cuGraphDestroy(graph);
        rt_cgraph_release_cap_pinned(st);
        rt_cgraph_fail(errcode, errbuf, errsz, "ERR_OOM", "cannot retain CUDA Graph storage");
        return -1;
    }
    CUgraphExec exec = NULL;
    r = st->cu.cuGraphInstantiateWithFlags(&exec, graph, 0ULL);
    (void)st->cu.cuGraphDestroy(graph);
    if (r != CUDA_SUCCESS || !exec) {
        if (exec) (void)st->cu.cuGraphExecDestroy(exec);
        free(pool);
        rt_cgraph_release_cap_pinned(st);
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuGraphInstantiateWithFlags failed: %d", r);
        return -1;
    }
    memcpy(pool, st->cu_pool, (size_t)st->cu_pool_len * sizeof(CudaPoolEntry));
    if (st->n_cap_pinned > 0) {
        memcpy(pool + st->cu_pool_len, st->cap_pinned, (size_t)st->n_cap_pinned * sizeof(CudaPoolEntry));
    }
    free(st->cap_pinned);
    st->cap_pinned = NULL;
    st->n_cap_pinned = 0;
    st->cap_pinned_cap = 0;
    *cg = (RtCudaGraph){ .in_use = true, .exec = exec, .pinned_pool = pool,
                         .n_pinned_pool = n_pool };
    st->cu_pool_len = 0;
    st->cu_pool_bytes = 0;
    RtCGraphMeta *meta = rt_cgraph_meta(cg);
    *meta = (RtCGraphMeta){ .id = id, .active_handles = st->active_handles,
                            .allocations = st->cuda_allocs + st->cuda_reuses };
    for (int i = 1; i <= st->last_new_slot; ++i) {
        const RtSlot *s = &st->slots[i];
        if (s->in_use) meta->handles[meta->n_handles++] = rt_make_handle(i, s->gen);
    }
    return id;
}

static RtCudaGraph *rt_cgraph_lookup(RtState *st, int id) {
    if (!st || id <= 0 || id % RT_MAX_CGRAPHS == 0) return NULL;
    RtCudaGraph *cg = &st->cgraphs[id % RT_MAX_CGRAPHS];
    return cg->exec && rt_cgraph_meta(cg)->id == id ? cg : NULL;
}

static bool rt_cgraph_handles_live(RtState *st, RtCGraphMeta *meta) {
    uint64_t allocations = st->cuda_allocs + st->cuda_reuses;
    /* Every allocation moves the watermark. A free without any intervening
     * allocations must lower the active count. Most replay calls hit here. */
    if (meta->allocations == allocations && meta->active_handles == st->active_handles) return true;
    for (int i = 0; i < meta->n_handles; ++i) {
        if (!rt_lookup_handle(st, meta->handles[i])) return false;
    }
    meta->allocations = allocations;
    meta->active_handles = st->active_handles;
    return true;
}

static bool rt_cgraph_run(RtState *st, int id, bool do_sync, int repeat,
                          char *errcode, char *errbuf, size_t errsz) {
    RtCudaGraph *cg = rt_cgraph_lookup(st, id);
    if (!cg || repeat <= 0 || st->poisoned || st->cu.is_capturing) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid CUDA Graph id, repeat, or capture state");
    }
    if (!rt_cgraph_handles_live(st, rt_cgraph_meta(cg))) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "CUDA Graph capture handles must remain live");
    }

    if (do_sync) st->last_batch_ms = 0.0;
    bool use_ev = do_sync && st->cu.has_batch_events && st->cu.cuEventRecord && st->cu.cuEventElapsedTime &&
                  st->cu.cuEventRecord(st->cu.ev_start, st->cu.stream) == CUDA_SUCCESS;
    CUgraphExec exec = cg->exec;
    CUstream stream = st->cu.stream;
    CUresult (*launch)(CUgraphExec, CUstream) = st->cu.cuGraphLaunch;
    for (int it = 0; it < repeat; ++it) {
        CUresult r = launch(exec, stream);
        if (r != CUDA_SUCCESS) {
            st->cuda_launches += (uint64_t)it;
            /* Earlier launches can still be pending. Quarantine on driver
             * failure rather than allowing later commands to reuse buffers. */
            st->poisoned = true;
            if (errcode) strcpy(errcode, "ERR_SESSION_POISONED");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuGraphLaunch failed: %d", r);
            return false;
        }
    }
    st->cuda_launches += (uint64_t)repeat;
    if (do_sync) {
        if (use_ev) use_ev = st->cu.cuEventRecord(st->cu.ev_stop, stream) == CUDA_SUCCESS;
        if (rt_cuda_sync(st) != CUDA_SUCCESS) {
            return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "CUDA sync after graph launch failed");
        }
        if (use_ev) {
            float ms = 0.0f;
            if (st->cu.cuEventElapsedTime(&ms, st->cu.ev_start, st->cu.ev_stop) == CUDA_SUCCESS) {
                st->last_batch_ms = (double)ms / (double)repeat;
            }
        }
    }
    return true;
}

static bool rt_cgraph_free(RtState *st, int id, char *errcode, char *errbuf, size_t errsz) {
    RtCudaGraph *cg = rt_cgraph_lookup(st, id);
    if (!cg || st->cu.is_capturing) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid CUDA Graph id or capture in progress");
    }
    if (st->poisoned || rt_cuda_sync(st) != CUDA_SUCCESS) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "CUDA Graph sync failed; storage quarantined");
    }
    CUgraphExec exec = cg->exec;
    cg->exec = NULL;
    if (st->cu.cuGraphExecDestroy(exec) != CUDA_SUCCESS) {
        /* The driver may report a prior asynchronous error. Do not retry an
         * ambiguous destruction; context shutdown owns the retained storage. */
        st->poisoned = true;
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "CUDA Graph destroy failed; storage quarantined");
    }
    const size_t limit = (size_t)256 * 1024 * 1024;
    for (int i = 0; i < cg->n_pinned_pool; ++i) {
        CudaPoolEntry e = cg->pinned_pool[i];
        if (st->cu_pool_len < RT_MAX_POOL && st->cu_pool_bytes <= limit &&
            e.alloc_bytes <= limit - st->cu_pool_bytes) {
            st->cu_pool[st->cu_pool_len++] = e;
            st->cu_pool_bytes += e.alloc_bytes;
        } else {
            (void)st->cu.cuMemFree_v2(e.dev_ptr);
        }
    }
    free(cg->pinned_pool);
    *cg = (RtCudaGraph){0};
    return true;
}

/* Stream-ordered in-place D2D copy. Slots carry dtype and element count, not rank. */
static bool rt_cuda_copy_into(RtState *st, RtSlot *src, RtSlot *dst,
                              char *errcode, char *errbuf, size_t errsz) {
    if (!st->is_cuda || !st->cu.loaded || !src || !dst || !src->is_cuda || !dst->is_cuda ||
        src->dtype != dst->dtype || src->numel != dst->numel || src->nbytes != dst->nbytes) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "COPY_INTO requires matching CUDA slots");
    }
    if (src->nbytes == 0 || src->dev_ptr == dst->dev_ptr) return true;
    CUresult r;
    if (st->cu.cuMemcpyDtoDAsync_v2) {
        r = st->cu.cuMemcpyDtoDAsync_v2(dst->dev_ptr, src->dev_ptr, src->nbytes, st->cu.stream);
    } else if (!st->cu.is_capturing && st->cu.cuMemcpyDtoD_v2) {
        r = st->cu.cuMemcpyDtoD_v2(dst->dev_ptr, src->dev_ptr, src->nbytes);
    } else {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "capture requires asynchronous D2D copy");
    }
    if (r != CUDA_SUCCESS) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "COPY_INTO failed: %d", r);
        return false;
    }
    return true;
}

#endif /* ALIEN_ML_RT_CUDA_GRAPH_H */
