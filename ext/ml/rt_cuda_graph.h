#ifndef ALIEN_ML_RT_CUDA_GRAPH_H
#define ALIEN_ML_RT_CUDA_GRAPH_H

#include "rt_common.h"

/* -------------------------------------------------------------------------
 * Native NVIDIA CUDA Graph Capture, Instantiation, Replay, Pool Pinning & Teardown
 * ------------------------------------------------------------------------- */

static bool rt_cgraph_supported(const RtState *st) {
    return st && st->is_cuda && st->cu.loaded &&
           st->cu.cuStreamBeginCapture_v2 && st->cu.cuStreamEndCapture &&
           st->cu.cuGraphInstantiateWithFlags && st->cu.cuGraphLaunch &&
           st->cu.cuGraphExecDestroy && st->cu.cuGraphDestroy;
}

/* True iff an nbytes upload can be captured as stream-ordered memset nodes. Larger
 * uploads would need the legacy-stream cuMemcpyHtoD, which invalidates the capture. */
static bool rt_cuda_upload_capturable(size_t nbytes) {
    return nbytes == 0 || ((nbytes % 4) == 0 && nbytes <= 1024) || nbytes <= 256;
}

/* True iff verb synchronizes or reads back the stream (or frees a graph), which CUDA
 * forbids mid-capture; such verbs are refused instead of poisoning the session. */
static bool rt_cgraph_verb_forbidden(const char *verb) {
    return strcmp(verb, "SYNC") == 0 || strcmp(verb, "DOWNLOAD") == 0 ||
           strcmp(verb, "DOWNLOAD_INLINE") == 0 || strcmp(verb, "CGRAPH_FREE") == 0 ||
           strncmp(verb, "DIST_", 5) == 0;
}

/* Hands a freed slot buffer allocated during capture serial to its live, instantiated
 * graph so no later allocation can alias memory the graph writes on replay. Returns
 * false when no such graph exists (the caller recycles the buffer normally). */
static bool rt_cgraph_adopt_dev(RtState *st, uint32_t serial, CUdeviceptr ptr, size_t alloc_bytes) {
    if (serial == 0 || ptr == 0) return false;
    for (int g = 1; g < RT_MAX_CGRAPHS; ++g) {
        RtCudaGraph *cg = &st->cgraphs[g];
        if (cg->in_use && cg->exec && cg->serial == serial) {
            rt_cgraph_pin_dev(st, g, ptr, alloc_bytes);
            return true;
        }
    }
    return false;
}

/* Stream-ordered HtoD helper for small constant uploads during CUDA Graph capture. */
static CUresult rt_cuda_upload_bytes_cap_safe(RtState *st, CUdeviceptr dst,
                                              const void *src, size_t nbytes) {
    if (nbytes == 0) return CUDA_SUCCESS;
    if (!st->cu.is_capturing) {
        return st->cu.cuMemcpyHtoD_v2(dst, src, nbytes);
    }
    if ((nbytes % 4) == 0 && nbytes <= 1024 && st->cu.cuMemsetD32Async) {
        const uint8_t *p = (const uint8_t *)src;
        for (size_t off = 0; off < nbytes; off += 4) {
            uint32_t u32 = 0;
            memcpy(&u32, p + off, 4);
            CUresult r = st->cu.cuMemsetD32Async(dst + (CUdeviceptr)off, u32, 1, st->cu.stream);
            if (r != CUDA_SUCCESS) return r;
        }
        return CUDA_SUCCESS;
    }
    if (nbytes <= 256 && st->cu.cuMemsetD8Async) {
        const uint8_t *p = (const uint8_t *)src;
        for (size_t off = 0; off < nbytes; ++off) {
            CUresult r = st->cu.cuMemsetD8Async(dst + (CUdeviceptr)off, p[off], 1, st->cu.stream);
            if (r != CUDA_SUCCESS) return r;
        }
        return CUDA_SUCCESS;
    }
    return st->cu.cuMemcpyHtoD_v2(dst, src, nbytes);
}

static void rt_cgraph_release_pinned_pool(RtState *st, int gid) {
    if (!st || gid <= 0 || gid >= RT_MAX_CGRAPHS) return;
    RtCudaGraph *cg = &st->cgraphs[gid];
    for (int i = 0; i < cg->n_pinned_pool; ++i) {
        CudaPoolEntry e = cg->pinned_pool[i];
        if (!e.dev_ptr) continue;
        if (st->cu_pool_len < RT_MAX_POOL && st->cu_pool_bytes + e.alloc_bytes <= (size_t)256 * 1024 * 1024) {
            st->cu_pool[st->cu_pool_len++] = e;
            st->cu_pool_bytes += e.alloc_bytes;
        } else if (st->cu.cuMemFree_v2) {
            st->cu.cuMemFree_v2(e.dev_ptr);
        }
    }
    free(cg->pinned_pool);
    cg->pinned_pool = NULL;
    cg->n_pinned_pool = 0;
}

static bool rt_cgraph_begin(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cgraph_supported(st)) {
        if (errcode) strcpy(errcode, "ERR_UNSUPPORTED");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA Graphs require CUDA Driver API support");
        return false;
    }
    if (st->cu.is_capturing) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA Graph capture already in progress");
        return false;
    }
    int gid = -1;
    for (int i = 1; i < RT_MAX_CGRAPHS; ++i) {
        if (!st->cgraphs[i].in_use) { gid = i; break; }
    }
    if (gid < 0) {
        if (errcode) strcpy(errcode, "ERR_OOM");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "too many live CUDA Graphs (max %d)", RT_MAX_CGRAPHS - 1);
        return false;
    }
    if (rt_cuda_sync(st) != CUDA_SUCCESS) {
        if (errcode) strcpy(errcode, "ERR_SESSION_POISONED");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA sync before graph capture failed");
        return false;
    }
    /* RELAXED: capture-time pool misses must be able to cuMemAlloc, which the THREAD_LOCAL
     * and GLOBAL modes prohibit as a potentially unsafe call. */
    CUresult r = st->cu.cuStreamBeginCapture_v2(st->cu.stream, CU_STREAM_CAPTURE_MODE_RELAXED);
    if (r != CUDA_SUCCESS) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuStreamBeginCapture_v2 failed: %d", r);
        return false;
    }
    uint32_t serial = ++st->cu.next_cgraph_serial;
    if (serial == 0) serial = ++st->cu.next_cgraph_serial;
    st->cgraphs[gid].in_use = true;
    st->cgraphs[gid].exec = NULL;
    st->cgraphs[gid].serial = serial;
    st->cgraphs[gid].pinned_pool = NULL;
    st->cgraphs[gid].n_pinned_pool = 0;
    st->cu.is_capturing = true;
    st->cu.capturing_gid = gid;
    st->cu.capturing_serial = serial;
    return true;
}

static int rt_cgraph_end(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cgraph_supported(st) || !st->cu.is_capturing) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "no active CUDA Graph capture");
        return -1;
    }
    int gid = st->cu.capturing_gid;
    CUgraph graph = NULL;
    CUresult r = st->cu.cuStreamEndCapture(st->cu.stream, &graph);
    st->cu.is_capturing = false;
    st->cu.capturing_gid = 0;
    st->cu.capturing_serial = 0;
    if (r != CUDA_SUCCESS || !graph) {
        /* No graph will replay: buffers pinned mid-capture go back to the allocator. */
        rt_cgraph_release_pinned_pool(st, gid);
        st->cgraphs[gid].in_use = false;
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuStreamEndCapture failed: %d", r);
        return -1;
    }
    CUgraphExec exec = NULL;
    r = st->cu.cuGraphInstantiateWithFlags(&exec, graph, 0ULL);
    st->cu.cuGraphDestroy(graph);
    if (r != CUDA_SUCCESS || !exec) {
        rt_cgraph_release_pinned_pool(st, gid);
        st->cgraphs[gid].in_use = false;
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuGraphInstantiateWithFlags failed: %d", r);
        return -1;
    }
    st->cgraphs[gid].exec = exec;
    /* Move current cu_pool scratch entries into this graph's exclusive ownership so no
     * subsequent allocation can alias scratch VRAM referenced by the captured graph
     * (capture-allocated slots freed later are adopted via rt_cgraph_adopt_dev). */
    for (int i = 0; i < st->cu_pool_len; ++i) {
        rt_cgraph_pin_dev(st, gid, st->cu_pool[i].dev_ptr, st->cu_pool[i].alloc_bytes);
    }
    st->cu_pool_len = 0;
    st->cu_pool_bytes = 0;
    return gid;
}

static bool rt_cgraph_run(RtState *st, int gid, bool do_sync, int repeat,
                          char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cgraph_supported(st) || gid <= 0 || gid >= RT_MAX_CGRAPHS || !st->cgraphs[gid].in_use ||
        !st->cgraphs[gid].exec) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "invalid CUDA Graph id: %d", gid);
        return false;
    }
    if (st->cu.is_capturing) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cannot launch CUDA Graph while capturing");
        return false;
    }
    if (repeat < 1) repeat = 1;

    bool use_ev = do_sync && st->cu.has_batch_events && st->cu.cuEventRecord && st->cu.cuEventElapsedTime;
    if (use_ev) {
        if (st->cu.cuEventRecord(st->cu.ev_start, st->cu.stream) != CUDA_SUCCESS) use_ev = false;
    }
    for (int it = 0; it < repeat; ++it) {
        CUresult r = st->cu.cuGraphLaunch(st->cgraphs[gid].exec, st->cu.stream);
        if (r != CUDA_SUCCESS) {
            if (errcode) strcpy(errcode, "ERR_CUDA");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuGraphLaunch failed: %d", r);
            return false;
        }
        st->cuda_launches++;
    }
    if (do_sync) {
        CUresult er = CUDA_SUCCESS;
        if (use_ev) er = st->cu.cuEventRecord(st->cu.ev_stop, st->cu.stream);
        if (rt_cuda_sync(st) != CUDA_SUCCESS) {
            if (errcode) strcpy(errcode, "ERR_SESSION_POISONED");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA sync after graph launch failed");
            return false;
        }
        if (use_ev && er == CUDA_SUCCESS) {
            float ms = 0.0f;
            if (st->cu.cuEventElapsedTime(&ms, st->cu.ev_start, st->cu.ev_stop) == CUDA_SUCCESS) {
                st->last_batch_ms = (double)ms / (double)repeat;
            }
        }
    }
    return true;
}

static bool rt_cgraph_free(RtState *st, int gid, char *errcode, char *errbuf, size_t errsz) {
    if (gid <= 0 || gid >= RT_MAX_CGRAPHS || !st->cgraphs[gid].in_use || !st->cgraphs[gid].exec) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "invalid CUDA Graph id: %d", gid);
        return false;
    }
    if (st->cu.is_capturing) {
        /* Freeing would cuMemFree mid-capture or discard the graph being captured. */
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cannot free a CUDA Graph during capture");
        return false;
    }
    if (st->cu.loaded && st->cu.stream && !st->poisoned) {
        (void)rt_cuda_sync(st);
    }
    if (st->cgraphs[gid].exec && st->cu.cuGraphExecDestroy) {
        st->cu.cuGraphExecDestroy(st->cgraphs[gid].exec);
    }
    st->cgraphs[gid].exec = NULL;
    rt_cgraph_release_pinned_pool(st, gid);
    st->cgraphs[gid].in_use = false;
    return true;
}

/* Stream-ordered in-place D2D copy (100% CUDA-Graph-capturable). */
static bool rt_cuda_copy_into(RtState *st, RtSlot *src, RtSlot *dst,
                              char *errcode, char *errbuf, size_t errsz) {
    if (!st->is_cuda || !st->cu.loaded || !src || !dst || !src->is_cuda || !dst->is_cuda) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "COPY_INTO requires CUDA slots");
        return false;
    }
    if (src->nbytes != dst->nbytes) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "COPY_INTO byte size mismatch");
        return false;
    }
    if (src->nbytes == 0 || src->dev_ptr == dst->dev_ptr) return true;
    CUresult r;
    if (st->cu.cuMemcpyDtoDAsync_v2) {
        r = st->cu.cuMemcpyDtoDAsync_v2(dst->dev_ptr, src->dev_ptr, src->nbytes, st->cu.stream);
    } else if (st->cu.cuMemcpyDtoD_v2) {
        r = st->cu.cuMemcpyDtoD_v2(dst->dev_ptr, src->dev_ptr, src->nbytes);
    } else {
        if (errcode) strcpy(errcode, "ERR_NO_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuMemcpyDtoDAsync_v2 not available");
        return false;
    }
    if (r != CUDA_SUCCESS) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "COPY_INTO failed: %d", r);
        return false;
    }
    return true;
}

#endif /* ALIEN_ML_RT_CUDA_GRAPH_H */
