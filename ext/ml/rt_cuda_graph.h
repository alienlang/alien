#ifndef ALIEN_ML_RT_CUDA_GRAPH_H
#define ALIEN_ML_RT_CUDA_GRAPH_H

#include "rt_dist_graph.h"

#include "rt_common.h"

/* Forward declarations: RtDmaCap CUDA Graph lifecycle & poison hooks (rt_dist_shm_dma.h). */
static void rt_dma_cap_graph_clear_cap(RtState *st);
static void rt_dma_cap_graph_release(RtState *st, int slot);
static bool rt_dma_cap_graph_validate(RtState *st, int slot, char *errcode, char *errbuf, size_t errsz);
static bool rt_dma_cap_graph_wait_ev(RtState *st, int slot, CUstream stream, char *errcode, char *errbuf, size_t errsz);
static bool rt_dma_cap_graph_post_launch(RtState *st, int slot, CUstream stream, char *errcode, char *errbuf, size_t errsz);
static bool rt_dma_cap_check_poison(RtState *st, int pg_id_or_all, char *errcode, char *errbuf, size_t errsz);

/* Unified CUDA Graph lifecycle: combines monotonic non-reusable graph IDs and
 * live-handle validation (#168) with S7 capture-time ownership tracking,
 * deferred external-input frees, relaxed-mode capture allocations, and ordered
 * shutdown before module/stream teardown. */

static bool rt_cgraph_supported(const RtState *st) {
    return st && st->is_cuda && st->cu.loaded && st->cu.stream && st->cu.cuStreamSynchronize &&
           st->cu.cuStreamBeginCapture_v2 && st->cu.cuStreamEndCapture &&
           st->cu.cuGraphInstantiateWithFlags && st->cu.cuGraphLaunch &&
           st->cu.cuGraphExecDestroy && st->cu.cuGraphDestroy;
}

/* Compiled-plan graphs also stage inputs and outputs with cuMemcpyDtoDAsync_v2, an optional
 * driver symbol: without it a plan must stay eager instead of calling a NULL pointer on replay. */
static bool rt_cgraph_plan_supported(const RtState *st) {
    return rt_cgraph_supported(st) && st->cu.cuMemcpyDtoDAsync_v2;
}

static bool rt_cgraph_fail(char *code, char *message, size_t size,
                           const char *name, const char *what) {
    if (code) strcpy(code, name);
    if (message && size > 0) snprintf(message, size, "%s", what);
    return false;
}

/* Mark an incomplete capture so CGRAPH_END never publishes a partial graph. */
static void rt_cgraph_mark_failed(RtState *st) {
    if (st && st->cu.is_capturing && st->cu.capturing_gid > 0 && st->cu.capturing_gid < RT_MAX_CGRAPHS) {
        st->cgraphs[st->cu.capturing_gid].failed_capture = true;
    }
}

/* True iff rt_cuda_upload_bytes_cap_safe below can record an nbytes upload as memset nodes
 * (aligned words up to 1 KiB, or bytes up to 256), so a larger upload is refused up front
 * during capture instead of allocating a slot and then failing. */
static bool rt_cuda_upload_capturable(size_t nbytes) {
    return nbytes == 0 || ((nbytes % 4) == 0 && nbytes <= 1024) || nbytes <= 256;
}

/* Capture refusals shared by the text verbs and the SHM binary frames (code ERR_CAPTURE; the
 * failed request then aborts the capture). A readback synchronizes the stream, which CUDA
 * forbids mid-capture, so it is refused instead of being reported as a poisoned session. */
#define RT_CGRAPH_NO_DOWNLOAD "download is not allowed during CUDA Graph capture"
#define RT_CGRAPH_NO_UPLOAD "upload too large to capture in a CUDA Graph (upload before CGRAPH_BEGIN)"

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

/* Appends one block to a graph's pinned list (never freed or pooled while the graph lives). */
static bool rt_cgraph_pin(RtState *st, int gid, CUdeviceptr p, size_t alloc_bytes) {
    RtCudaGraph *cg = &st->cgraphs[gid];
    if (cg->n_pinned_pool >= cg->cap_pinned_pool) {
        if (cg->cap_pinned_pool < 0 || cg->cap_pinned_pool > INT_MAX / 2) return false;
        int ncap = cg->cap_pinned_pool ? cg->cap_pinned_pool * 2 : 16;
        size_t pbytes = 0;
        if (__builtin_mul_overflow((size_t)ncap, sizeof(CudaPoolEntry), &pbytes)) return false;
        CudaPoolEntry *np = (CudaPoolEntry *)realloc(cg->pinned_pool, pbytes);
        if (!np) return false;
        cg->pinned_pool = np;
        cg->cap_pinned_pool = ncap;
    }
    cg->pinned_pool[cg->n_pinned_pool].dev_ptr = p;
    cg->pinned_pool[cg->n_pinned_pool].alloc_bytes = alloc_bytes;
    cg->n_pinned_pool++;
    return true;
}

/* CR5-W1: grows graph gid's pinned list so that `extra` more rt_cgraph_pin calls cannot fail;
 * false (nothing changed) on host allocation failure. CGRAPH_END reserves before publishing. */
static bool rt_cgraph_reserve_pins(RtState *st, int gid, int extra) {
    RtCudaGraph *cg = &st->cgraphs[gid];
    if (extra <= 0) return true;
    if (cg->n_pinned_pool > INT_MAX - extra) return false;
    int want = cg->n_pinned_pool + extra;
    if (want <= cg->cap_pinned_pool) return true;
    int ncap = cg->cap_pinned_pool > 0 ? cg->cap_pinned_pool : 16;
    while (ncap < want) ncap = ncap > INT_MAX / 2 ? want : ncap * 2;
    CudaPoolEntry *np = (CudaPoolEntry *)realloc(cg->pinned_pool, (size_t)ncap * sizeof(CudaPoolEntry));
    if (!np) return false;
    cg->pinned_pool = np;
    cg->cap_pinned_pool = ncap;
    return true;
}

/* CR5-W1: last resort for a block that could not be pinned to the capturing graph (host OOM):
 * keep it in cu_pool above the soft limit, which CGRAPH_END pins (or which outlives a discarded
 * graph), exactly where an unpinned free of a capture allocation goes. A pre-capture block
 * (fail_capture) also marks the capture failed so that graph is never published. With the
 * table full too the block is quarantined (leaked) rather than ever being handed out again. */
static void rt_cgraph_pin_fallback(RtState *st, CUdeviceptr p, size_t alloc_bytes, bool fail_capture) {
    if (fail_capture) rt_cgraph_mark_failed(st);
    if (st->cu_pool_len < RT_MAX_POOL) {
        st->cu_pool[st->cu_pool_len].dev_ptr = p;
        st->cu_pool[st->cu_pool_len].alloc_bytes = alloc_bytes;
        st->cu_pool_len++;
        st->cu_pool_bytes += alloc_bytes;
    }
}

static _Atomic uint64_t g_rt_cgraph_seq = 0;

/* Records that graph h may reference block p (parked with another graph), growing owned[]. */
static bool rt_cgraph_add_ref(RtState *st, int h, CUdeviceptr p) {
    RtCudaGraph *cg = &st->cgraphs[h];
    if (cg->n_owned >= cg->cap_owned) {
        if (cg->cap_owned < 0 || cg->cap_owned > INT_MAX / 2) return false;
        int ncap = cg->cap_owned ? cg->cap_owned * 2 : 32;
        size_t obytes = 0;
        if (__builtin_mul_overflow((size_t)ncap, sizeof(CUdeviceptr), &obytes)) return false;
        CUdeviceptr *no = (CUdeviceptr *)realloc(cg->owned, obytes);
        if (!no) return false;
        cg->owned = no;
        cg->cap_owned = ncap;
    }
    cg->owned[cg->n_owned++] = p;
    return true;
}

/* Guarantees room to record one more capture-time allocation, so recording cannot fail
 * after a block has been handed out (the allocation fails cleanly instead). */
static bool rt_cgraph_reserve_owned(RtState *st) {
    if (!st->cu.is_capturing) return true;
    int gid = st->cu.capturing_gid;
    if (gid <= 0 || gid >= RT_MAX_CGRAPHS) return true;
    RtCudaGraph *cg = &st->cgraphs[gid];
    if (cg->n_owned < cg->cap_owned) return true;
    if (cg->cap_owned < 0 || cg->cap_owned > INT_MAX / 2) return false;
    int ncap = cg->cap_owned ? cg->cap_owned * 2 : 32;
    size_t obytes = 0;
    if (__builtin_mul_overflow((size_t)ncap, sizeof(CUdeviceptr), &obytes)) return false;
    CUdeviceptr *no = (CUdeviceptr *)realloc(cg->owned, obytes);
    if (!no) return false;
    cg->owned = no;
    cg->cap_owned = ncap;
    return true;
}

static void rt_cgraph_note_alloc(RtState *st, CUdeviceptr p) {
    if (!st->cu.is_capturing) return;
    int gid = st->cu.capturing_gid;
    if (gid <= 0 || gid >= RT_MAX_CGRAPHS) return;
    RtCudaGraph *cg = &st->cgraphs[gid];
    if (cg->n_owned < cg->cap_owned) cg->owned[cg->n_owned++] = p;
}

static bool rt_cgraph_take_owned(RtCudaGraph *cg, CUdeviceptr p) {
    for (int i = 0; i < cg->n_owned; ++i) {
        if (cg->owned[i] == p) {
            cg->owned[i] = cg->owned[--cg->n_owned];
            return true;
        }
    }
    return false;
}

/* Free-path hook: a block allocated during a live graph's capture is parked with that graph
 * (a later allocation must not alias memory the graph replays into); during capture a
 * pool-full free is parked with the capturing graph, since cuMemFree would invalidate the
 * capture and could release memory the captured work references. PLAN_RUN's own capture has
 * no graph slot (capturing_gid stays 0), so its pool-full frees are deferred instead and
 * handle_plan_run drains them once that capture has ended (rev-1 R47 HIGH-1). */
static bool rt_cgraph_park_free(RtState *st, CUdeviceptr p, size_t alloc_bytes) {
    int cap_gid = st->cu.is_capturing ? st->cu.capturing_gid : 0;
    for (int g = 1; g < RT_MAX_CGRAPHS; ++g) {
        RtCudaGraph *cg = &st->cgraphs[g];
        if (!cg->in_use || g == cap_gid || cg->n_owned == 0) continue;
        if (rt_cgraph_take_owned(cg, p)) {
            bool ok = rt_cgraph_pin(st, g, p, alloc_bytes);
            for (int h = 1; ok && h < RT_MAX_CGRAPHS; ++h) {
                if (h != g && st->cgraphs[h].in_use && st->cgraphs[h].cap_seq > cg->cap_seq) {
                    ok = rt_cgraph_add_ref(st, h, p);
                }
            }
            if (!ok && cg->n_pinned_pool > 0 && cg->pinned_pool[cg->n_pinned_pool - 1].dev_ptr == p) {
                cg->pinned_pool[cg->n_pinned_pool - 1].dev_ptr = 0;
            }
            return true;
        }
    }
    if (cap_gid > 0 && cap_gid < RT_MAX_CGRAPHS) {
        if (!rt_cgraph_take_owned(&st->cgraphs[cap_gid], p)) {
            if (st->n_deferred_frees < RT_MAX_DEFERRED_FREES) {
                st->deferred_frees[st->n_deferred_frees].dev_ptr = p;
                st->deferred_frees[st->n_deferred_frees].alloc_bytes = alloc_bytes;
                st->n_deferred_frees++;
            } else if (!rt_cgraph_pin(st, cap_gid, p, alloc_bytes)) {
                rt_cgraph_pin_fallback(st, p, alloc_bytes, true);
            }
            return true;
        }
        if (st->cu_pool_len >= rt_cu_pool_limit(st)) {
            if (!rt_cgraph_pin(st, cap_gid, p, alloc_bytes)) rt_cgraph_pin_fallback(st, p, alloc_bytes, false);
            return true;
        }
    } else if (st->cu.is_capturing && st->cu_pool_len >= rt_cu_pool_limit(st)) {
        /* Only a failing op frees during a plan's own capture, and the plan ends the capture at
         * its first failure, so a handful of entries suffices; the list cannot fill up there. */
        if (st->n_deferred_frees < RT_MAX_DEFERRED_FREES) {
            st->deferred_frees[st->n_deferred_frees].dev_ptr = p;
            st->deferred_frees[st->n_deferred_frees].alloc_bytes = alloc_bytes;
            st->n_deferred_frees++;
        }
        return true;
    }
    return false;
}

static void rt_cuda_free_dev(RtState *st, CUdeviceptr ptr, size_t alloc_bytes);

/* Drains pre-capture blocks FREEd during the capture that just ended. */
static void rt_cgraph_drain_deferred_frees(RtState *st, int gid) {
    if (st->cu.is_capturing || st->cu.capture_stuck) return;
    int n = st->n_deferred_frees;
    st->n_deferred_frees = 0;
    for (int i = 0; i < n; ++i) {
        CUdeviceptr p = st->deferred_frees[i].dev_ptr;
        size_t bytes = st->deferred_frees[i].alloc_bytes;
        st->deferred_frees[i].dev_ptr = 0;
        if (gid > 0 && gid < RT_MAX_CGRAPHS && st->cgraphs[gid].in_use) {
            (void)rt_cgraph_pin(st, gid, p, bytes);
        } else {
            rt_cuda_free_dev(st, p, bytes);
        }
    }
}

#ifndef CUDA_ERROR_OUT_OF_MEMORY
#define CUDA_ERROR_OUT_OF_MEMORY 2
#endif
#ifndef CUDA_ERROR_UNKNOWN
#define CUDA_ERROR_UNKNOWN 999
#endif

/* Strict O(1) zero-allocation splice of an owned private-workspace chunk onto the deferred queue. */
static void rt_cuda_defer_private_ws_chunk(RtState *st, RtDeferredWsChunk *ch) {
    if (!st || !ch) return;
    ch->next = NULL;
    if (st->cu.deferred_private_ws_tail) {
        st->cu.deferred_private_ws_tail->next = ch;
    } else {
        st->cu.deferred_private_ws_head = ch;
    }
    st->cu.deferred_private_ws_tail = ch;
}

/* Releases all deferred graph-private capture workspaces outside capture in strict O(total_ptrs).
 * Detaches the chunk queue first so failed pointers are never retried, frees healthy siblings
 * on error, optionally sets st->poisoned on failure, and frees every chunk header cleanly. */
static bool rt_cuda_drain_deferred_private_ws_ex(RtState *st, bool poison_on_err) {
    if (!st || st->cu.is_capturing || st->cu.capture_stuck) return true;
    RtDeferredWsChunk *ch = st->cu.deferred_private_ws_head;
    st->cu.deferred_private_ws_head = NULL;
    st->cu.deferred_private_ws_tail = NULL;
    bool ok = true;
    while (ch) {
        RtDeferredWsChunk *next = ch->next;
        for (int i = 0; i < ch->count; ++i) {
            CUdeviceptr p = ch->ptrs[i];
            if (!p || !st->cu.cuMemFree_v2) continue;
            if (st->cu.cuMemFree_v2(p) != CUDA_SUCCESS) {
                if (poison_on_err) st->poisoned = true;
                ok = false;
            }
        }
        free(ch);
        ch = next;
    }
    return ok;
}

static bool rt_cuda_drain_deferred_private_ws(RtState *st) {
    return rt_cuda_drain_deferred_private_ws_ex(st, true);
}

/* Teardown helper: releases deferred chunk headers + restore_quarantine_slot, freeing device
 * pointers only when dev_free_ok (never while capture is active or stuck). */
static void rt_cuda_free_deferred_private_ws_chunks(RtState *st, bool dev_free_ok) {
    if (!st) return;
    RtDeferredWsChunk *ch = st->cu.deferred_private_ws_head;
    st->cu.deferred_private_ws_head = NULL;
    st->cu.deferred_private_ws_tail = NULL;
    while (ch) {
        RtDeferredWsChunk *next = ch->next;
        if (dev_free_ok && st->cu.cuMemFree_v2) {
            for (int i = 0; i < ch->count; ++i) {
                if (ch->ptrs[i]) (void)st->cu.cuMemFree_v2(ch->ptrs[i]);
            }
        }
        free(ch);
        ch = next;
    }
    free(st->cu.restore_quarantine_slot);
    st->cu.restore_quarantine_slot = NULL;
}

/* cuMemAlloc is a "potentially unsafe" call that invalidates a THREAD_LOCAL capture;
 * switch this thread to relaxed mode just for the allocation. Pre-reserves a 1-slot
 * quarantine chunk before allocating so a capture-mode restore failure quarantines any
 * newly allocated block in strict O(1) with zero host allocation and zero mid-capture frees. */
static CUresult rt_cuda_mem_alloc_cap_safe(RtState *st, CUdeviceptr *p, size_t bytes) {
    if (!st || st->poisoned || st->cu.capture_stuck) return CUDA_ERROR_UNKNOWN;
    if (!st->cu.is_capturing || !st->cu.cuThreadExchangeStreamCaptureMode) {
        return st->cu.cuMemAlloc_v2(p, bytes);
    }
    if (!st->cu.restore_quarantine_slot) {
        RtDeferredWsChunk *q = (RtDeferredWsChunk *)malloc(sizeof(RtDeferredWsChunk) + sizeof(CUdeviceptr));
        if (!q) return CUDA_ERROR_OUT_OF_MEMORY;
        q->next = NULL;
        q->count = 0;
        q->cap = 1;
        q->ptrs[0] = 0;
        st->cu.restore_quarantine_slot = q;
    }
    CUstreamCaptureMode mode = CU_STREAM_CAPTURE_MODE_RELAXED;
    CUresult r = st->cu.cuThreadExchangeStreamCaptureMode(&mode);
    if (r != CUDA_SUCCESS) return r;
    CUresult ar = st->cu.cuMemAlloc_v2(p, bytes);
    CUresult rr = st->cu.cuThreadExchangeStreamCaptureMode(&mode);
    if (rr != CUDA_SUCCESS) {
        st->poisoned = true;
        if (ar == CUDA_SUCCESS && p && *p) {
            RtDeferredWsChunk *q = st->cu.restore_quarantine_slot;
            st->cu.restore_quarantine_slot = NULL;
            q->next = NULL;
            q->count = 1;
            q->ptrs[0] = *p;
            rt_cuda_defer_private_ws_chunk(st, q);
            *p = 0;
        }
        return (ar != CUDA_SUCCESS) ? ar : rr;
    }
    return ar;
}

/* Overflow-checked append of a graph-private workspace block (never aliased by any other graph). */
static bool rt_cgraph_pin_private(RtCudaGraph *cg, CUdeviceptr p) {
    if (!cg) return false;
    RtDeferredWsChunk *ch = cg->private_ws;
    if (!ch || ch->count >= ch->cap) {
        int cur_cap = ch ? ch->cap : 0;
        if (cur_cap < 0 || cur_cap > INT_MAX / 2) return false;
        int ncap = cur_cap ? cur_cap * 2 : 8;
        if ((size_t)ncap > (SIZE_MAX - sizeof(RtDeferredWsChunk)) / sizeof(CUdeviceptr)) return false;
        size_t pbytes = sizeof(RtDeferredWsChunk) + (size_t)ncap * sizeof(CUdeviceptr);
        bool was_null = (ch == NULL);
        RtDeferredWsChunk *nch = (RtDeferredWsChunk *)realloc(ch, pbytes);
        if (!nch) return false;
        if (was_null) {
            nch->next = NULL;
            nch->count = 0;
        }
        nch->cap = ncap;
        cg->private_ws = nch;
        ch = nch;
    }
    ch->ptrs[ch->count++] = p;
    return true;
}

/* Size classes keep workspace growth logarithmic, including during a capture. */
static size_t rt_cg_ws_capacity(size_t need) {
    size_t alloc = (size_t)1 << 20;
    while (alloc < need && alloc <= SIZE_MAX / 2u) alloc *= 2u;
    return alloc < need ? need : alloc;
}

/* Graph-private capture scratch allocator: records every allocated block in cg->private_ws so it
 * is freed directly in O(count) on CGRAPH_FREE, capture abort, CGRAPH_END failure, or
 * rt_cgraph_shutdown_all without scanning other graphs' pinned_pool/owned tables.
 * When ws != NULL, reuses ws->dev_ptr if need <= ws->alloc_bytes; when ws == NULL (table overflow
 * fallback), allocates a fresh private block directly so parallel branches still never alias. */
static CUdeviceptr rt_cg_capture_ws_entry(RtState *st, int gid, CudaPoolEntry *ws, size_t need) {
    if (!st || gid <= 0 || gid >= RT_MAX_CGRAPHS) return 0;
    if (ws && ws->dev_ptr && need <= ws->alloc_bytes) return ws->dev_ptr;
    RtCudaGraph *cg = &st->cgraphs[gid];
    size_t capacity = rt_cg_ws_capacity(need);
    if (!st->cu.cuThreadExchangeStreamCaptureMode || !rt_cgraph_pin_private(cg, 0)) return 0;
    CUdeviceptr ptr = 0;
    if (rt_cuda_mem_alloc_cap_safe(st, &ptr, capacity) != CUDA_SUCCESS || !ptr) {
        size_t exact = rt_cuda_align_alloc(need);
        if (st->poisoned || exact >= capacity || rt_cuda_mem_alloc_cap_safe(st, &ptr, exact) != CUDA_SUCCESS || !ptr) {
            cg->private_ws->count--;
            return 0;
        }
        capacity = exact;
    }
    cg->private_ws->ptrs[cg->private_ws->count - 1] = ptr;
    if (ws) *ws = (CudaPoolEntry){ .dev_ptr = ptr, .alloc_bytes = capacity };
    st->cuda_allocs++;
    return ptr;
}

/* Per-(graph, capture_stream) scratch lookup/allocation. Sequential captures on the same
 * (gid, stream) reuse/grow one entry (zero unbounded bloat for serial multi-layer graphs);
 * parallel branches captured on distinct streams (e.g. via STREAM_CAP_SET) receive strictly
 * disjoint buffers. If > RT_CG_MAX_CAP_STREAMS distinct streams capture in one graph, falls
 * back to a fresh private block in cg->private_ws so it still never aliases. */
static CUdeviceptr rt_cg_capture_stream_ws(RtState *st, int gid, RtCgStreamWsTable *tbl,
                                           CUstream stream, size_t need) {
    if (!st || !tbl || gid <= 0 || gid >= RT_MAX_CGRAPHS) return 0;
    for (int i = 0; i < tbl->count; ++i) {
        if (tbl->entries[i].stream == stream) {
            return rt_cg_capture_ws_entry(st, gid, &tbl->entries[i].ws, need);
        }
    }
    if (tbl->count < RT_CG_MAX_CAP_STREAMS) {
        RtCgStreamWs *e = &tbl->entries[tbl->count];
        e->stream = stream;
        memset(&e->ws, 0, sizeof(e->ws));
        CUdeviceptr ptr = rt_cg_capture_ws_entry(st, gid, &e->ws, need);
        if (ptr) tbl->count++;
        return ptr;
    }
    return rt_cg_capture_ws_entry(st, gid, NULL, need);
}

static bool rt_cgraph_release_pinned_pool(RtState *st, int gid) {
    if (!st || gid <= 0 || gid >= RT_MAX_CGRAPHS) return true;
    RtCudaGraph *cg = &st->cgraphs[gid];
    bool ok = true;
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    /* Release or O(1)-splice graph-private capture workspaces directly without scanning other
     * graphs. Never invoke cuMemFree_v2 while a capture is active or stuck. */
    if (cg->private_ws) {
        if (cg->private_ws->count > 0) {
            if (cap_blocked) {
                rt_cuda_defer_private_ws_chunk(st, cg->private_ws);
                cg->private_ws = NULL;
            } else {
                for (int i = 0; i < cg->private_ws->count; ++i) {
                    CUdeviceptr p = cg->private_ws->ptrs[i];
                    if (!p || !st->cu.cuMemFree_v2) continue;
                    if (st->cu.cuMemFree_v2(p) != CUDA_SUCCESS) {
                        st->poisoned = true;
                        ok = false;
                    }
                }
                free(cg->private_ws);
                cg->private_ws = NULL;
            }
        } else {
            free(cg->private_ws);
            cg->private_ws = NULL;
        }
    }
    if (!cap_blocked && !rt_cuda_drain_deferred_private_ws(st)) ok = false;
    free(cg->flash_handles);
    cg->flash_handles = NULL;
    cg->n_flash_handles = cg->flash_handle_capacity = 0;
    free(cg->ref_handles);
    cg->ref_handles = NULL;
    cg->n_ref_handles = 0;
    const size_t limit = (size_t)256 * 1024 * 1024;
    for (int i = 0; i < cg->n_pinned_pool; ++i) {
        CudaPoolEntry e = cg->pinned_pool[i];
        if (!e.dev_ptr) continue;
        int holder = 0;
        for (int h = 1; h < RT_MAX_CGRAPHS && !holder; ++h) {
            if (h != gid && st->cgraphs[h].in_use && rt_cgraph_take_owned(&st->cgraphs[h], e.dev_ptr)) holder = h;
        }
        if (holder) {
            /* holder's graph may replay into the block: on a failed pin it is leaked, never pooled. */
            (void)rt_cgraph_pin(st, holder, e.dev_ptr, e.alloc_bytes);
            continue;
        }
        if (st->cu_pool_len < rt_cu_pool_limit(st) &&
            (cap_blocked || (st->cu_pool_bytes <= limit && e.alloc_bytes <= limit - st->cu_pool_bytes))) {
            st->cu_pool[st->cu_pool_len++] = e;
            st->cu_pool_bytes += e.alloc_bytes;
        } else if (cap_blocked && st->cu.capturing_gid != gid &&
                   st->cu.capturing_gid > 0 && st->cu.capturing_gid < RT_MAX_CGRAPHS) {
            if (!rt_cgraph_pin(st, st->cu.capturing_gid, e.dev_ptr, e.alloc_bytes))
                rt_cgraph_pin_fallback(st, e.dev_ptr, e.alloc_bytes, false);
        } else if (!cap_blocked && st->cu.cuMemFree_v2) {
            (void)st->cu.cuMemFree_v2(e.dev_ptr);
        }
    }
    free(cg->pinned_pool);
    cg->pinned_pool = NULL;
    cg->n_pinned_pool = 0;
    cg->cap_pinned_pool = 0;
    return ok;
}

/* Drops every resource of graph slot gid (exec, pinned blocks, ownership list) and frees the slot. */
static bool rt_cgraph_discard(RtState *st, int gid) {
    if (gid <= 0 || gid >= RT_MAX_CGRAPHS) return true;
    RtCudaGraph *cg = &st->cgraphs[gid];
    if (cg->exec && st->cu.cuGraphExecDestroy) {
        CUstreamCaptureMode mode = CU_STREAM_CAPTURE_MODE_RELAXED;
        if (st->cu.is_capturing && (!st->cu.cuThreadExchangeStreamCaptureMode ||
            st->cu.cuThreadExchangeStreamCaptureMode(&mode) != CUDA_SUCCESS)) {
            /* No destroy was attempted. Leave the exec and its storage to shutdown. */
            st->poisoned = true;
            return false;
        }
        CUresult dr = st->cu.cuGraphExecDestroy(cg->exec);
        cg->exec = NULL; /* Don't retry a driver destroy whose outcome is unknown. */
        CUresult restore = st->cu.is_capturing ? st->cu.cuThreadExchangeStreamCaptureMode(&mode) : CUDA_SUCCESS;
        if (dr != CUDA_SUCCESS || restore != CUDA_SUCCESS) {
            st->poisoned = true;
            return false;
        }
    }
    rt_dist_graph_release(st, gid);
    rt_dma_cap_graph_release(st, gid);
    bool pool_ok = rt_cgraph_release_pinned_pool(st, gid);
    memset(&cg->kv_quant_ws, 0, sizeof(cg->kv_quant_ws));
    memset(&cg->paged_attn_ws, 0, sizeof(cg->paged_attn_ws));
    memset(&cg->lora_ws, 0, sizeof(cg->lora_ws));
    free(cg->owned);
    cg->owned = NULL;
    cg->n_owned = 0;
    cg->cap_owned = 0;
    cg->id = 0;
    cg->failed_capture = false;
    cg->engine_owned = false;
    cg->emb_hist_handle = 0;
    cg->emb_tstate_handle = 0;
    cg->emb_hist_cap = 0;
    cg->emb_hist_pushes = 0;
    cg->uses_static_kmajor = false;
    cg->static_kmajor_epoch = 0;
    bool was_in_use = cg->in_use;
    cg->in_use = false;
    if (was_in_use) {
        if (st->live_cgraph_count > 0) st->live_cgraph_count--;
        rt_cublaslt_on_cgraph_free(st, gid);
    }
    if (st->cu.splitk.used_in_cgraph && !st->cu.is_capturing && !rt_lt_graphs_live(st)) {
        st->cu.splitk.used_in_cgraph = false;
    }
    /* Drain newly freed graph workspaces/scratch in O(1) via reclaimable queues; only invoke
     * rt_cublaslt_reap_retired when retired streams or excess spares require it. */
    if (!st->cu.is_capturing && st->cublaslt) {
        rt_cublaslt_drain_reclaimable(st);
        if (st->cublaslt->n_retired > 0 || st->cublaslt->n_spare_graph_ws > RT_LT_GRAPH_RESERVES) {
            rt_cublaslt_reap_retired(st);
        } else {
            st->cublaslt->reap_pending = false;
        }
    }
    return pool_ok && !st->poisoned;
}

static bool rt_sk_cgraph_validate(RtState *st, const RtCudaGraph *cg,
                                  char *errcode, char *errbuf, size_t errsz); /* rt_cuda_skinny_gemm.h */

static bool rt_streams_drain_all(RtState *st, bool teardown);     /* rt_cuda_streams.h */
static int rt_streams_get_active_sid(const RtState *st);          /* rt_cuda_streams.h */
static void rt_streams_cap_reset(RtState *st);                    /* rt_cuda_streams.h */
static bool rt_streams_has_unjoined(const RtState *st);           /* rt_cuda_streams.h */
static void rt_streams_rejoin_captured(RtState *st);              /* rt_cuda_streams.h */
static bool rt_streams_cleanup_unjoined(RtState *st, CUstream s); /* rt_cuda_streams.h */

/* Ensures the reusable auxiliary compute stream and fork/join events exist (outside capture). */
static bool rt_cu_aux_ensure(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_mock) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "aux stream requires physical CUDA");
    }
    if (st->cu.aux_stream && st->cu.aux_ev_fork && st->cu.aux_ev_join) return true;
    if (st->cu.is_capturing) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_CAPTURE", "prepare aux stream before CUDA Graph capture");
    }
    if (!st->cu.cuStreamCreate || !st->cu.cuEventCreate || !st->cu.cuEventRecord || !st->cu.cuStreamWaitEvent) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "CUDA stream/event driver symbols missing");
    }
    if (!st->cu.aux_stream && st->cu.cuStreamCreate(&st->cu.aux_stream, 1u /* CU_STREAM_NON_BLOCKING */) != CUDA_SUCCESS) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_CUDA", "cuStreamCreate(aux) failed");
    }
    if (!st->cu.aux_ev_fork && st->cu.cuEventCreate(&st->cu.aux_ev_fork, 2u /* CU_EVENT_DISABLE_TIMING */) != CUDA_SUCCESS) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_CUDA", "cuEventCreate(aux_fork) failed");
    }
    if (!st->cu.aux_ev_join && st->cu.cuEventCreate(&st->cu.aux_ev_join, 2u /* CU_EVENT_DISABLE_TIMING */) != CUDA_SUCCESS) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_CUDA", "cuEventCreate(aux_join) failed");
    }
    return true;
}

/* Rebinds classic cuBLAS to target stream when loaded so GEMMs follow aux stream switches. */
static bool rt_cu_aux_rebind_cublas(RtState *st, CUstream target) {
    if (st->cublas.loaded && st->cublas.handle && st->cublas.cublasSetStream_v2) {
        return rt_cublas_set_stream(st, target) == CUBLAS_STATUS_SUCCESS;
    }
    return true;
}

/* Best-effort join and stream restoration on capture abort or teardown. */
static void rt_cu_aux_force_join(RtState *st) {
    if (!st || !st->cu.aux_forked) return;
    /* Never inject an event join across a caller-owned external capture on aux or saved stream. */
    if (!st->cu.is_capturing &&
        ((st->cu.aux_stream && rt_cuda_stream_capture_state(st, st->cu.aux_stream) > 0) ||
         (st->cu.aux_saved_stream && rt_cuda_stream_capture_state(st, st->cu.aux_saved_stream) > 0))) {
        return;
    }
    if (st->cu.aux_stream && st->cu.aux_ev_join && st->cu.aux_saved_stream &&
        st->cu.cuEventRecord && st->cu.cuStreamWaitEvent) {
        (void)st->cu.cuEventRecord(st->cu.aux_ev_join, st->cu.aux_stream);
        (void)st->cu.cuStreamWaitEvent(st->cu.aux_saved_stream, st->cu.aux_ev_join, 0u);
    }
    if (st->cu.aux_saved_stream) {
        st->cu.stream = st->cu.aux_saved_stream;
        (void)rt_cu_aux_rebind_cublas(st, st->cu.stream);
    }
    st->cu.aux_saved_stream = NULL;
    st->cu.aux_forked = false;
}

/* Forks aux_stream from st->cu.stream (valid both eagerly and inside CUDA Graph capture). */
static bool rt_cu_aux_fork(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cu_aux_ensure(st, errcode, errbuf, errsz)) return false;
    if (st->cu.aux_forked) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "aux stream is already forked");
    }
    if (rt_streams_get_active_sid(st) != 0) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                              "aux stream fork requires default stream (active_sid == 0)");
    }
    st->cu.aux_saved_stream = st->cu.stream;
    if (st->cu.cuEventRecord(st->cu.aux_ev_fork, st->cu.aux_saved_stream) != CUDA_SUCCESS ||
        st->cu.cuStreamWaitEvent(st->cu.aux_stream, st->cu.aux_ev_fork, 0u) != CUDA_SUCCESS) {
        st->cu.aux_saved_stream = NULL;
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_CUDA", "aux stream fork event failed");
    }
    st->cu.aux_forked = true;
    return true;
}

/* Selects main (which=0) or aux (which=1) stream while forked. */
static bool rt_cu_aux_use(RtState *st, int which, char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->cu.aux_forked || (which != 0 && which != 1)) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "aux stream not forked or invalid stream index");
    }
    CUstream target = (which == 1) ? st->cu.aux_stream : st->cu.aux_saved_stream;
    if (!rt_cu_aux_rebind_cublas(st, target)) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_CUDA", "cublasSetStream_v2 failed during aux stream switch");
    }
    st->cu.stream = target;
    return true;
}

/* Joins aux_stream back onto the origin stream and restores st->cu.stream. */
static bool rt_cu_aux_join(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->cu.aux_forked) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "aux stream is not forked");
    }
    CUresult r1 = st->cu.cuEventRecord(st->cu.aux_ev_join, st->cu.aux_stream);
    CUresult r2 = (r1 == CUDA_SUCCESS)
                      ? st->cu.cuStreamWaitEvent(st->cu.aux_saved_stream, st->cu.aux_ev_join, 0u)
                      : r1;
    st->cu.stream = st->cu.aux_saved_stream;
    bool blas_ok = rt_cu_aux_rebind_cublas(st, st->cu.stream);
    st->cu.aux_saved_stream = NULL;
    st->cu.aux_forked = false;
    if (r2 != CUDA_SUCCESS || !blas_ok) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_CUDA", "aux stream join event or cuBLAS rebind failed");
    }
    return true;
}

#ifndef RT_CUDA_ERROR_STREAM_CAPTURE_UNJOINED
#define RT_CUDA_ERROR_STREAM_CAPTURE_UNJOINED 904
#endif

/* Confirms that driver stream capture has truly ended on end_s (and any side streams on UNJOINED)
 * before clearing st->cu.is_capturing or permitting any cuMemFree_v2 calls. */
static bool rt_cgraph_confirm_capture_ended(RtState *st, CUstream end_s, CUresult end_rc,
                                            bool *unjoined_clean_out) {
    if (unjoined_clean_out) *unjoined_clean_out = false;
    if (end_rc == CUDA_SUCCESS || end_rc == RT_CUDA_ERROR_STREAM_CAPTURE_INVALIDATED) {
        return true;
    }
    if (end_rc == RT_CUDA_ERROR_STREAM_CAPTURE_UNJOINED) {
        bool any_stuck = rt_streams_cleanup_unjoined(st, end_s);
        if (!any_stuck) {
            if (unjoined_clean_out) *unjoined_clean_out = true;
            return true;
        }
        return false;
    }
    if (st && st->cu.cuStreamGetCaptureInfo_v2 && end_s) {
        int cap_st = 0;
        if (st->cu.cuStreamGetCaptureInfo_v2(end_s, &cap_st, NULL, NULL, NULL, NULL) == CUDA_SUCCESS &&
            cap_st == 0) {
            return true;
        }
    }
    return false;
}

/* Ends an in-progress capture without instantiating it (failed RPC mid-capture, client
 * disconnect), so the stream never stays wedged in capture mode. Joins any forked
 * side streams back to cap_origin_stream first so cuStreamEndCapture never fails with
 * CUDA_ERROR_STREAM_CAPTURE_UNJOINED (904) and poisons the session. Never clears
 * is_capturing or invokes cuMemFree_v2 until driver capture exit is confirmed. */
static bool rt_cgraph_abort_capture(RtState *st) {
    if (!st || !st->cu.is_capturing || st->cu.capture_stuck) return false;
    rt_cu_aux_force_join(st);
    int gid = st->cu.capturing_gid;
    rt_streams_rejoin_captured(st);
    CUstream end_s = st->cu.cap_origin_stream ? st->cu.cap_origin_stream : st->cu.stream;
    CUgraph graph = NULL;
    CUresult er = CUDA_ERROR_UNKNOWN;
    if (st->cu.cuStreamEndCapture) er = st->cu.cuStreamEndCapture(end_s, &graph);
    if (graph && st->cu.cuGraphDestroy) (void)st->cu.cuGraphDestroy(graph);
    bool unjoined_clean = false;
    bool ended = rt_cgraph_confirm_capture_ended(st, end_s, er, &unjoined_clean);
    if (!ended) {
        st->poisoned = true;
        st->cu.capture_stuck = true;
        rt_dist_graph_abort_stuck(gid);
        return false;
    }
    rt_dma_cap_graph_clear_cap(st);
    st->cu.is_capturing = false;
    st->cu.capture_stuck = false;
    st->cu.cap_origin_stream = NULL;
    st->cu.cap_origin_sid = 0;
    st->cu.cap_origin_id = 0;
    st->cu.capturing_gid = 0;
    st->cu.ts_cap = 0u;
    if (er != CUDA_SUCCESS && er != RT_CUDA_ERROR_STREAM_CAPTURE_INVALIDATED && !unjoined_clean) {
        st->poisoned = true;
    }
    rt_dist_graph_note_abort(gid);
    (void)rt_cgraph_discard(st, gid);
    rt_cgraph_drain_deferred_frees(st, 0);
    (void)rt_cuda_drain_deferred_private_ws(st);
    return true;
}

static void rt_dma_rmsnorm_prepare_capture(RtState *st);

static bool rt_optim_sync_inexact_steps(RtState *st, char *ec, char *eb, size_t esz);
static bool rt_cgraph_begin_decl(RtState *st, int pg_id, char *errcode, char *errbuf, size_t errsz) {
    if (pg_id >= 0 && !rt_dist_graph_decl_ok(pg_id, errcode, errbuf, errsz)) {
        rt_dist_graph_note_decl_fail();
        return false;
    }
    if (!rt_cgraph_supported(st)) {
        if (pg_id >= 0) rt_dist_graph_note_begin_fail(pg_id);
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "CUDA Graphs require CUDA Driver API support");
    }
    if (st->poisoned || st->cu.is_capturing || st->cu.aux_forked) {
        if (pg_id >= 0) rt_dist_graph_note_begin_fail(pg_id);
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CUDA Graph capture unavailable in this state");
    }
    if (st->cu.aux_stream && st->cu.cuStreamSynchronize &&
        st->cu.cuStreamSynchronize(st->cu.aux_stream) != CUDA_SUCCESS) {
        if (pg_id >= 0) rt_dist_graph_note_begin_fail(pg_id);
        st->poisoned = true;
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_SESSION_POISONED",
                              "CUDA aux stream sync before graph capture failed");
    }
    int slot = 1;
    while (slot < RT_MAX_CGRAPHS && st->cgraphs[slot].in_use) ++slot;
    int serial = st->cu.cgraph_serial;
    if (slot == RT_MAX_CGRAPHS || serial > (INT_MAX - slot) / RT_MAX_CGRAPHS) {
        if (pg_id >= 0) rt_dist_graph_note_begin_fail(pg_id);
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_OOM", "CUDA Graph table or id space exhausted");
    }
    if (!rt_cuda_drain_async_dma(st) || !rt_streams_drain_all(st, false)) {
        if (pg_id >= 0) rt_dist_graph_note_begin_fail(pg_id);
        return rt_cgraph_fail(errcode, errbuf, errsz, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_TIMEOUT",
                              "CUDA sync before graph capture failed");
    }
    rt_dist_graph_release(st, slot);
    rt_dma_cap_graph_release(st, slot);
    rt_dma_cap_graph_clear_cap(st);
    rt_dist_graph_clear_pending();
    /* CR9-W1: a capture cannot load a module. When the CAST kernels are off or missing, preload the half
     * module of the legacy CAST fallback now (non-fatal: a later load inside the capture fails closed). */
    if (!rt_cuda_cast_enabled() || !rt_cuda_cast_ensure(st)) {
        char hec[64] = {0}, heb[160] = {0};
        (void)rt_cuda_ensure_half_mod(st, hec, heb, sizeof(heb));
    }
    /* CR14-W0: pre-tune recently-hit untuned cuBLASLt forward entries before capture begins so a single
     * eager warmup + CGRAPH_BEGIN captures empirically tuned algorithms without touching live user buffers. */
    if (!rt_cublaslt_tune_pending_for_cgraph(st)) {
        if (pg_id >= 0) rt_dist_graph_note_begin_fail(pg_id);
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_SESSION_POISONED",
                              "CUDA synchronization failed while tuning cuBLASLt before graph capture");
    }
    rt_lt_ensure_cgraph_workspace(st);
    rt_dma_rmsnorm_prepare_capture(st);
    /* Pre-allocate the reusable rejoin event outside capture so abort/forced-restore can rejoin
     * forked side streams without invoking cuEventCreate under thread-local capture mode. */
    if (!st->cu.cap_rejoin_ev && st->cu.cuEventCreate) {
        if (st->cu.cuEventCreate(&st->cu.cap_rejoin_ev, 2u /* CU_EVENT_DISABLE_TIMING */) != CUDA_SUCCESS) {
            st->cu.cap_rejoin_ev = NULL;
        }
    }
    if (!rt_optim_sync_inexact_steps(st, errcode, errbuf, errsz)) {
        if (pg_id >= 0) rt_dist_graph_note_begin_fail(pg_id);
        if (!errcode || !errcode[0])
            return rt_cgraph_fail(errcode, errbuf, errsz, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_CUDA",
                                  "CUDA synchronization failed while refreshing optimizer step before graph capture");
        return false;
    }
    CUresult r = st->cu.cuStreamBeginCapture_v2(st->cu.stream, CU_STREAM_CAPTURE_MODE_THREAD_LOCAL);
    if (r != CUDA_SUCCESS) {
        if (pg_id >= 0) rt_dist_graph_note_begin_fail(pg_id);
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuStreamBeginCapture_v2 failed: %d", r);
        return false;
    }
    memset(&st->cgraphs[slot], 0, sizeof(st->cgraphs[slot]));
    st->cgraphs[slot].in_use = true;
    st->live_cgraph_count++;
    st->cgraphs[slot].id = serial * RT_MAX_CGRAPHS + slot;
    st->cgraphs[slot].cap_seq = atomic_fetch_add_explicit(&g_rt_cgraph_seq, 1u, memory_order_relaxed) + 1u;
    st->cu.cgraph_serial = serial + 1;
    st->cu.is_capturing = true;
    st->cu.cap_origin_stream = st->cu.stream;
    st->cu.cap_origin_sid = rt_streams_get_active_sid(st);
    st->cu.cap_origin_id = 0;
    rt_streams_cap_reset(st);
    if (st->cu.cuStreamGetCaptureInfo_v2) {
        int cap_st = 0;
        uint64_t cap_id = 0;
        if (st->cu.cuStreamGetCaptureInfo_v2(st->cu.cap_origin_stream, &cap_st, &cap_id, NULL, NULL, NULL) == CUDA_SUCCESS &&
            cap_st == 1) {
            st->cu.cap_origin_id = cap_id;
        }
    }
    st->cu.capturing_gid = slot;
    if (pg_id >= 0) rt_dist_graph_declare(slot, pg_id);
    return true;
}

static inline bool rt_cgraph_begin(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    return rt_cgraph_begin_decl(st, -1, errcode, errbuf, errsz);
}

static int rt_cgraph_end(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cgraph_supported(st) || !st->cu.is_capturing) {
        if (st && st->is_cuda && !st->cu.is_capturing) rt_dist_graph_join_pending(st, errbuf, errsz);
        rt_cgraph_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "no active CUDA Graph capture");
        return -1;
    }
    if (st->cu.capture_stuck) {
        rt_cgraph_fail(errcode, errbuf, errsz, "ERR_SESSION_POISONED",
                       "CUDA Graph capture is stuck active; session poisoned");
        return -1;
    }
    int slot = st->cu.capturing_gid;
    RtCudaGraph *cg = &st->cgraphs[slot];
    int id = cg->id;
    bool failed = cg->failed_capture;
    if (st->cu.aux_forked) {
        rt_cu_aux_force_join(st);
        failed = true;
    }
    if (st->cu.cap_origin_stream &&
        (failed || st->cu.stream != st->cu.cap_origin_stream ||
         rt_streams_get_active_sid(st) != st->cu.cap_origin_sid ||
         rt_streams_has_unjoined(st))) {
        rt_streams_rejoin_captured(st);
        failed = true;
    }
    char pre_c[64] = {0}, pre_b[256] = {0};
    const bool pre_ok = rt_dist_graph_pre_end(st, slot, pre_c, pre_b, sizeof(pre_b));
    CUstream end_s = st->cu.cap_origin_stream ? st->cu.cap_origin_stream : st->cu.stream;
    CUgraph graph = NULL;
    CUresult r = st->cu.cuStreamEndCapture(end_s, &graph);
    bool unjoined_clean = false;
    bool ended = rt_cgraph_confirm_capture_ended(st, end_s, r, &unjoined_clean);
    if (!ended) {
        if (graph && st->cu.cuGraphDestroy) (void)st->cu.cuGraphDestroy(graph);
        st->poisoned = true;
        st->cu.capture_stuck = true;
        rt_dist_graph_abort_stuck(slot);
        if (errcode) strcpy(errcode, "ERR_SESSION_POISONED");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuStreamEndCapture left capture active: %d", r);
        return -1;
    }
    rt_dma_cap_graph_clear_cap(st);
    st->cu.is_capturing = false;
    st->cu.capture_stuck = false;
    st->cu.cap_origin_stream = NULL;
    st->cu.cap_origin_sid = 0;
    st->cu.cap_origin_id = 0;
    st->cu.capturing_gid = 0;
    st->cu.ts_cap = 0u;
    if (r != CUDA_SUCCESS || !graph) {
        if (graph && st->cu.cuGraphDestroy) (void)st->cu.cuGraphDestroy(graph);
        (void)rt_dist_graph_end_verify(st, slot, false, errcode, errbuf, errsz);
        (void)rt_cgraph_discard(st, slot);
        rt_cgraph_drain_deferred_frees(st, 0);
        (void)rt_cuda_drain_deferred_private_ws(st);
        if (r != RT_CUDA_ERROR_STREAM_CAPTURE_INVALIDATED && !unjoined_clean) st->poisoned = true;
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuStreamEndCapture failed: %d", r);
        return -1;
    }
    if (failed) {
        (void)st->cu.cuGraphDestroy(graph);
        (void)rt_dist_graph_end_verify(st, slot, false, errcode, errbuf, errsz);
        (void)rt_cgraph_discard(st, slot);
        rt_cgraph_drain_deferred_frees(st, 0);
        (void)rt_cuda_drain_deferred_private_ws(st);
        rt_cgraph_fail(errcode, errbuf, errsz, "ERR_CUDA", "discarded incomplete CUDA Graph capture");
        return -1;
    }
    /* CR5-W1: every pool entry and deferred free is pinned to the graph below; reserve that room
     * before publishing anything, so a host OOM discards the graph with the pool still intact
     * instead of dropping a block the published graph replays into. */
    if (st->cu_pool_len > INT_MAX - st->n_deferred_frees ||
        !rt_cgraph_reserve_pins(st, slot, st->cu_pool_len + st->n_deferred_frees)) {
        (void)st->cu.cuGraphDestroy(graph);
        (void)rt_cgraph_discard(st, slot);
        rt_cgraph_drain_deferred_frees(st, 0);
        (void)rt_cuda_drain_deferred_private_ws(st);
        rt_cgraph_fail(errcode, errbuf, errsz, "ERR_OOM", "cannot reserve CUDA Graph pin list");
        return -1;
    }

    uint64_t *refs = NULL;
    int n_refs = 0;
    if (st->active_handles > 0) {
        refs = (uint64_t *)malloc((size_t)st->active_handles * sizeof(uint64_t));
        if (!refs) {
            (void)st->cu.cuGraphDestroy(graph);
            (void)rt_cgraph_discard(st, slot);
            rt_cgraph_drain_deferred_frees(st, 0);
            (void)rt_cuda_drain_deferred_private_ws(st);
            rt_cgraph_fail(errcode, errbuf, errsz, "ERR_OOM", "cannot retain CUDA Graph handle snapshot");
            return -1;
        }
        for (int i = 1; i <= st->last_new_slot && n_refs < st->active_handles; ++i) {
            const RtSlot *s = &st->slots[i];
            if (s->in_use) refs[n_refs++] = rt_make_handle(i, s->gen);
        }
    }

    CUgraphExec exec = NULL;
    r = st->cu.cuGraphInstantiateWithFlags(&exec, graph, 0ULL);
    (void)st->cu.cuGraphDestroy(graph);
    if (r != CUDA_SUCCESS || !exec) {
        free(refs);
        if (exec) (void)st->cu.cuGraphExecDestroy(exec);
        (void)rt_cgraph_discard(st, slot);
        rt_cgraph_drain_deferred_frees(st, 0);
        (void)rt_cuda_drain_deferred_private_ws(st);
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuGraphInstantiateWithFlags failed: %d", r);
        return -1;
    }
    cg->exec = exec;
    cg->ref_handles = refs;
    cg->n_ref_handles = n_refs;
    cg->ref_active_handles = st->active_handles;
    cg->ref_allocations = st->cuda_allocs + st->cuda_reuses;

    for (int i = 0; i < st->cu_pool_len; ++i) {
        (void)rt_cgraph_pin(st, slot, st->cu_pool[i].dev_ptr, st->cu_pool[i].alloc_bytes);
    }
    st->cu_pool_len = 0;
    st->cu_pool_bytes = 0;
    bool drain_ok = rt_cuda_drain_deferred_private_ws_ex(st, false);
    if (!rt_dist_graph_end_verify(st, slot, pre_ok && drain_ok, errcode, errbuf, errsz)) {
        if (!drain_ok) st->poisoned = true;
        (void)rt_cgraph_discard(st, slot);
        rt_cgraph_drain_deferred_frees(st, 0);
        if (!drain_ok) {
            rt_cgraph_fail(errcode, errbuf, errsz, "ERR_SESSION_POISONED",
                           "deferred CUDA Graph workspace release failed");
        } else if (errcode && !errcode[0] && pre_c[0]) {
            strcpy(errcode, pre_c);
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s", pre_b);
        }
        return -1;
    }
    if (!drain_ok) st->poisoned = true;
    rt_cgraph_drain_deferred_frees(st, slot);
    if (st->cublaslt && st->cublaslt->reap_pending) {
        rt_cublaslt_drain_reclaimable(st);
        if (st->cublaslt->n_retired > 0 || st->cublaslt->n_spare_graph_ws > RT_LT_GRAPH_RESERVES) {
            rt_cublaslt_reap_retired(st);
        } else {
            st->cublaslt->reap_pending = false;
        }
    }
    return id;
}

static int rt_cgraph_lookup_slot(RtState *st, int id) {
    if (!st || id <= 0) return 0;
    int slot = id % RT_MAX_CGRAPHS;
    if (slot <= 0 || slot >= RT_MAX_CGRAPHS) return 0;
    RtCudaGraph *cg = &st->cgraphs[slot];
    return (cg->in_use && cg->id == id) ? slot : 0;
}

static int rt_cgraph_lookup(RtState *st, int id) {
    return rt_cgraph_lookup_slot(st, id);
}

static bool rt_cgraph_handles_live(RtState *st, RtCudaGraph *cg) {
    uint64_t allocations = st->cuda_allocs + st->cuda_reuses;
    if (cg->ref_allocations == allocations && cg->ref_active_handles == st->active_handles) return true;
    for (int i = 0; i < cg->n_ref_handles; ++i) {
        if (!rt_lookup_any(st, cg->ref_handles[i])) return false;
    }
    cg->ref_allocations = allocations;
    cg->ref_active_handles = st->active_handles;
    return true;
}

static bool rt_cgraph_run(RtState *st, int id, bool do_sync, int repeat, bool profile,
                          char *errcode, char *errbuf, size_t errsz) {
    int slot = rt_cgraph_lookup_slot(st, id);
    if (!rt_cgraph_supported(st) || slot == 0 || !st->cgraphs[slot].exec ||
        st->poisoned || st->cu.is_capturing) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid CUDA Graph id, repeat, or capture state");
    }
    RtCudaGraph *cg = &st->cgraphs[slot];
    if (rt_dist_graph_run_refused(slot, errcode, errbuf, errsz)) return false;
    bool is_dist = rt_dist_graph_has(slot);
    char local_ec[64] = {0}, local_eb[256] = {0};
    bool local_ok = true;
    if (repeat <= 0) {
        local_ok = rt_cgraph_fail(local_ec, local_eb, sizeof(local_eb),
                                  "ERR_INVALID_ARG", "invalid CUDA Graph id, repeat, or capture state");
    } else if (is_dist && !do_sync) {
        local_ok = rt_cgraph_fail(local_ec, local_eb, sizeof(local_eb),
                                  "ERR_INVALID_ARG", "distributed CUDA Graph replay requires sync=1");
    }
    if (local_ok) {
        local_ok = rt_cuda_flash_validate_graph_slots(st, cg, local_ec, local_eb, sizeof(local_eb));
    }
    if (local_ok) {
        local_ok = rt_sk_cgraph_validate(st, cg, local_ec, local_eb, sizeof(local_eb));
    }
    if (local_ok && !rt_cgraph_handles_live(st, cg)) {
        local_ok = rt_cgraph_fail(local_ec, local_eb, sizeof(local_eb),
                                  "ERR_STALE_HANDLE", "CUDA Graph capture handles must remain live");
    }
    if (local_ok) {
        local_ok = rt_dma_cap_graph_validate(st, slot, local_ec, local_eb, sizeof(local_eb));
    }
    if (local_ok) {
        local_ok = rt_optim_cgraph_check_and_note(st, cg, repeat, false, local_ec, local_eb, sizeof(local_eb));
    }
    if (is_dist) {
        if (local_ok) {
            local_ok = rt_dma_cap_graph_wait_ev(st, slot, st->cu.stream, local_ec, local_eb, sizeof(local_eb));
        }
        bool ok = rt_dist_graph_run(st, slot, repeat, profile,
                                    local_ok ? NULL : local_ec, local_ok ? NULL : local_eb,
                                    errcode, errbuf, errsz);
        if (ok && !rt_dma_cap_graph_post_launch(st, slot, st->cu.stream, errcode, errbuf, errsz)) return false;
        if (ok && !rt_dma_cap_check_poison(st, -1, errcode, errbuf, errsz)) return false;
        return ok;
    }
    if (!local_ok) {
        return rt_cgraph_fail(errcode, errbuf, errsz, local_ec, local_eb);
    }

    RtEmbHistSlot *eh_slot = NULL;
    if (cg->emb_hist_pushes > 0) {
        eh_slot = rt_emb_hist_find(st, cg->emb_hist_handle, true);
        if (!eh_slot) {
            return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_OOM",
                                  "CGRAPH_LAUNCH: lazy embedding history tracker table full");
        }
        int64_t add = (int64_t)cg->emb_hist_pushes * (int64_t)repeat;
        if ((int64_t)eh_slot->rel_steps + add >= (int64_t)cg->emb_hist_cap) {
            return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                                  "CGRAPH_LAUNCH: lazy embedding history full (EMB_HIST_FULL); call PT_EMB_LAZY_FLUSH");
        }
        eh_slot->tstate_handle = cg->emb_tstate_handle;
        eh_slot->max_hist = cg->emb_hist_cap;
    }

    if (do_sync) st->last_batch_ms = 0.0;
    CUgraphExec exec = cg->exec;
    CUstream stream = st->cu.stream;
    if (!rt_dma_cap_graph_wait_ev(st, slot, stream, errcode, errbuf, errsz)) return false;
    bool use_ev = do_sync && profile && st->cu.has_batch_events && st->cu.cuEventRecord && st->cu.cuEventElapsedTime &&
                  st->cu.cuEventRecord(st->cu.ev_start, stream) == CUDA_SUCCESS;
    CUresult (*launch)(CUgraphExec, CUstream) = st->cu.cuGraphLaunch;
    for (int it = 0; it < repeat; ++it) {
        CUresult r = launch(exec, stream);
        if (r != CUDA_SUCCESS) {
            st->cuda_launches += (uint64_t)it;
            if (it > 0) (void)rt_optim_cgraph_check_and_note(st, cg, it, true, NULL, NULL, 0);
            if (eh_slot) eh_slot->rel_steps += cg->emb_hist_pushes * it;
            st->poisoned = true;
            if (errcode) strcpy(errcode, "ERR_SESSION_POISONED");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuGraphLaunch failed: %d", r);
            return false;
        }
    }
    st->cuda_launches += (uint64_t)repeat;
    (void)rt_optim_cgraph_check_and_note(st, cg, repeat, true, NULL, NULL, 0);
    if (eh_slot) eh_slot->rel_steps += cg->emb_hist_pushes * repeat;
    st->comp_any_slot_epoch = st->comp_epoch ? st->comp_epoch : 1u;
    if (!rt_dma_cap_graph_post_launch(st, slot, stream, errcode, errbuf, errsz)) return false;
    if (do_sync) {
        if (use_ev) use_ev = st->cu.cuEventRecord(st->cu.ev_stop, stream) == CUDA_SUCCESS;
        if (rt_cuda_sync(st) != CUDA_SUCCESS) {
            return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "CUDA sync after graph launch failed");
        }
        if (!rt_dma_cap_check_poison(st, -1, errcode, errbuf, errsz)) return false;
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
    int slot = rt_cgraph_lookup_slot(st, id);
    if (slot == 0) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid CUDA Graph id");
    }
    if (st->cu.is_capturing && st->cu.capturing_gid == slot) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CUDA Graph is still being captured");
    }
    if (st->cu.is_capturing && !st->cu.cuThreadExchangeStreamCaptureMode) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_UNSUPPORTED",
                              "CGRAPH_FREE during capture requires cuThreadExchangeStreamCaptureMode");
    }
    if (st->poisoned) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "session poisoned; CUDA Graph storage quarantined");
    }
    /* An async replay may still be running on a stream other than the selected one.
     * During capture all streams were already drained by CGRAPH_BEGIN and replay is forbidden. */
    if (!st->cu.is_capturing && !rt_streams_drain_all(st, false)) {
        return rt_cgraph_fail(errcode, errbuf, errsz, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_TIMEOUT",
                              "CUDA Graph sync failed; storage retained");
    }
    if (!rt_cgraph_discard(st, slot)) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_SESSION_POISONED",
                              "CUDA Graph destroy or workspace release failed; session poisoned");
    }
    return true;
}

/* Stream-ordered in-place D2D copy. Slots carry dtype and element count, not rank. */
static bool rt_cuda_copy_into(RtState *st, RtSlot *src, RtSlot *dst,
                              char *errcode, char *errbuf, size_t errsz) {
    if (!st->is_cuda || !st->cu.loaded || !src || !dst || !src->is_cuda || !dst->is_cuda ||
        rt_slot_is_readonly(dst) || src->dtype != dst->dtype || src->numel != dst->numel || src->nbytes != dst->nbytes) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "COPY_INTO requires matching writable CUDA slots");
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
    if (!st->cu.is_capturing) {
        rt_emb_hist_reset_handle(st, rt_slot_handle(st, dst), false);
    }
    return true;
}

static CUresult rt_cuda_mem_free_stuck_noop(CUdeviceptr p) {
    (void)p;
    return CUDA_SUCCESS;
}

static CUresult rt_cuda_graph_exec_destroy_stuck_noop(CUgraphExec e) {
    (void)e;
    return CUDA_SUCCESS;
}

static CUresult rt_cuda_stream_sync_stuck_noop(CUstream s) {
    (void)s;
    return CUDA_SUCCESS;
}

static CUresult rt_cuda_event_sync_stuck_noop(CUevent e) {
    (void)e;
    return CUDA_SUCCESS;
}

/* Teardown step 0: end any open capture, then drain all streams before freeing graph
 * blocks and modules. */
static void rt_cgraph_shutdown_all_prepare(RtState *st) {
    if (st->cu.is_capturing) (void)rt_cgraph_abort_capture(st);
    if (st->cu.is_capturing || st->cu.capture_stuck) {
        /* Driver never confirmed capture exit: quarantine every device free, graph-exec
         * destroy, and stream/event synchronize across ALL teardown paths (cuBLAS, cuBLASLt,
         * interact_bmm, colred, plans, slots, serving/model engines, streams, PA/KVQ/LoRA)
         * while still allowing every teardown to release its host allocations cleanly with
         * zero leaks. */
        st->cu.cuMemFree_v2 = rt_cuda_mem_free_stuck_noop;
        if (st->cu.cuGraphExecDestroy) {
            st->cu.cuGraphExecDestroy = rt_cuda_graph_exec_destroy_stuck_noop;
        }
        if (st->cu.cuStreamSynchronize) {
            st->cu.cuStreamSynchronize = rt_cuda_stream_sync_stuck_noop;
        }
        if (st->cu.cuEventSynchronize) {
            st->cu.cuEventSynchronize = rt_cuda_event_sync_stuck_noop;
        }
        return;
    }
    (void)rt_streams_drain_all(st, true);
}

/* Teardown: destroys every live CUDA Graph exec and frees its pinned/owned/flash-ref state,
 * then frees any deferred external-input blocks. Must run before any module, library handle or
 * workspace that captured nodes reference is released (rt_cuda_shutdown calls it first).
 * Never invokes cuGraphExecDestroy or cuMemFree_v2 while a capture is active or stuck, while
 * still freeing all host arrays/chunk headers to prevent host leaks. */
static void rt_cgraph_shutdown_all(RtState *st) {
    if (st->cu.is_capturing) (void)rt_cgraph_abort_capture(st);
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    bool dev_free_ok = !cap_blocked && st->cu.cuMemFree_v2 != NULL;
    for (int g = 1; g < RT_MAX_CGRAPHS; ++g) {
        RtCudaGraph *cg = &st->cgraphs[g];
        if (!cg->in_use) continue;
        rt_dist_graph_release(st, g);
        rt_dma_cap_graph_release(st, g);
        /* A live exec skipped under an unconfirmed capture exit stays owned by the process-lifetime
         * deferred list instead of being dropped with the slot. */
        if (cg->exec) {
            if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)cg->exec);
            else if (st->cu.cuGraphExecDestroy) (void)st->cu.cuGraphExecDestroy(cg->exec);
        }
        if (cg->private_ws) {
            if (dev_free_ok) {
                for (int p = 0; p < cg->private_ws->count; ++p) {
                    if (cg->private_ws->ptrs[p]) (void)st->cu.cuMemFree_v2(cg->private_ws->ptrs[p]);
                }
            }
            free(cg->private_ws);
            cg->private_ws = NULL;
        }
        if (dev_free_ok) {
            for (int p = 0; p < cg->n_pinned_pool; ++p) {
                if (cg->pinned_pool[p].dev_ptr) (void)st->cu.cuMemFree_v2(cg->pinned_pool[p].dev_ptr);
            }
        }
        free(cg->pinned_pool);
        free(cg->flash_handles);
        free(cg->ref_handles);
        free(cg->owned);
        memset(cg, 0, sizeof(*cg));
    }
    for (int i = 0; i < st->n_deferred_frees; ++i) {
        if (dev_free_ok && st->deferred_frees[i].dev_ptr) (void)st->cu.cuMemFree_v2(st->deferred_frees[i].dev_ptr);
        st->deferred_frees[i].dev_ptr = 0;
    }
    st->n_deferred_frees = 0;
    rt_cuda_free_deferred_private_ws_chunks(st, dev_free_ok);
    st->live_cgraph_count = 0;
}

#endif /* ALIEN_ML_RT_CUDA_GRAPH_H */
