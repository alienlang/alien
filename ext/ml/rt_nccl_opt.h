#ifndef ALIEN_ML_RT_NCCL_OPT_H
#define ALIEN_ML_RT_NCCL_OPT_H

/* rt_nccl_opt.h -- 4-GPU fused multi-tensor collective fast paths (persist-dist C1/C2/C4).
 *
 *  - DIST_ALLREDUCE_MULTI <pg> <seq> <op> <n> <in_csv> [<out_csv>]: packs n single-dtype tensors
 *    at 16-byte aligned offsets in one flat staging buffer, runs ONE S7 preflight + ONE ncclAllReduce,
 *    and unpacks. Real CUDA uses a single alien_multi_copy kernel launch per pack/unpack over a
 *    device descriptor table (ALIEN_ML_MULTI_PACK_KERNEL=0 forces D2D copies). Inside CUDA Graph
 *    capture (C4) the table and staging buffer live in one fresh graph-owned block (rt_cgraph_pin)
 *    uploaded via a private non-blocking stream.
 *  - Pure slot resolution, validation, O(n) alias checks, descriptor building, pack-state policy,
 *    staging layout planning, and verb checks live in ext/ml/kernels/rt_dist_llm_leaves.aln.
 *  - Session teardown calls rt_nccl_opt_shutdown before rt_cuda_shutdown. */

#ifndef ALIEN_ML_HAVE_DIST_LLM_LEAVES
#error "rt_nccl_opt.h requires -DALIEN_ML_HAVE_DIST_LLM_LEAVES and rt_dist_llm_leaves.o"
#endif

#ifndef RT_NCCL_MULTI_MAX
#define RT_NCCL_MULTI_MAX 512
#endif

typedef struct {
    uint64_t out_ptr, in_dev, out_dev;
    int64_t in_numel, out_numel;
    uint64_t in_nbytes, flags;
} DllmNcclSlotMeta;

typedef struct {
    int64_t red_op, ndt, dtype, es, total_numel, pad_bytes, flat_numel, nd, max_bytes, sizes_hash29, meta3, aux_hash64,
        err_idx, err_idx2;
} DllmNcclMultiPlan;

typedef struct {
    int64_t gx, table_bytes, table_round;
} DllmNcclGridOut;

typedef struct {
    int64_t use_kernel, table_bytes, table_round, block_bytes, unpack_off, nccl_red_op, need_allreduce, need_block;
} DllmNcclExecPlan;

/* Lazily created per-process pack state (one daemon process = one session). The descriptor table
 * lives in one fixed device buffer (2 x RT_NCCL_MULTI_MAX descriptors = 32 KiB) staged from one
 * pinned host buffer. Reuse is guarded by an event recorded after the last kernel reading it; if
 * still pending or completion cannot be proven (unsafe), callers fall back to D2D copies. */
typedef struct {
    bool tried, usable, unsafe, ev_pending, host_pinned;
    CUmodule mod;
    CUfunction fn;
    uint64_t *host_desc;
    CUdeviceptr dev_desc;
    CUevent ev;
    CUstream up_stream; /* C4: private non-blocking stream for graph-owned descriptor tables (capture time) */
    CUresult (*cuMemHostAlloc)(void **, size_t, unsigned int);
    CUresult (*cuMemFreeHost)(void *);
    CUresult (*cuEventQuery)(CUevent);
    const RtState *owner;
    CUcontext owner_ctx;
} RtNcclPackState;

/* alien_multi_copy: 32B {dst, src, nbytes, zero_tail} descriptors; 16B-aligned flat offsets
 * zero-fill padding. Flat buffer is written only by pack and read only by unpack, and
 * destinations are distinct slots, so ld.global.nc loads are safe. */
#define RT_NCCL_PACK_ALIGN 16u
#define RT_NCCL_PACK_THREADS 256u
#define RT_NCCL_PACK_MAX_BLOCKS 4096u
#define RT_NCCL_PACK_DESC_WORDS 4u
#define RT_NCCL_PACK_TABLE_BYTES ((size_t)2 * RT_NCCL_MULTI_MAX * RT_NCCL_PACK_DESC_WORDS * sizeof(uint64_t))

#define NM_O(T, f, o) (offsetof(T, f) == (o))
_Static_assert(sizeof(DllmNcclSlotMeta) == 56 && NM_O(DllmNcclSlotMeta, flags, 48) &&
                   sizeof(DllmNcclGridOut) == 24 && NM_O(DllmNcclGridOut, table_round, 16) &&
                   sizeof(DllmNcclMultiPlan) == 112 && NM_O(DllmNcclMultiPlan, err_idx2, 104) &&
                   sizeof(DllmNcclExecPlan) == 64 && NM_O(DllmNcclExecPlan, need_block, 56) &&
                   sizeof(RtNcclPackState) == 96 && NM_O(RtNcclPackState, host_pinned, 4) &&
                   NM_O(RtNcclPackState, mod, 8) && NM_O(RtNcclPackState, cuEventQuery, 72) &&
                   NM_O(RtNcclPackState, owner, 80) && NM_O(RtNcclPackState, owner_ctx, 88) &&
                   sizeof(RtSlot) == 224 && RT_MAX_SLOTS == 32768 && RT_HANDLE_SLOT_BITS == 15 &&
                   NM_O(RtSlot, in_use, 0) && NM_O(RtSlot, gen, 8) && NM_O(RtSlot, dtype, 20) &&
                   sizeof(((RtSlot *)0)->dtype) == 4 && NM_O(RtSlot, numel, 24) && NM_O(RtSlot, nbytes, 32) &&
                   NM_O(RtSlot, is_cuda, 48) && NM_O(RtSlot, is_optim_state, 56) && NM_O(RtSlot, dev_ptr, 104) &&
                   NM_O(RtSlot, last_use_epoch, 160) && RT_NCCL_MULTI_MAX == 512 && ncclSum == 0 && ncclMax == 2 &&
                   ncclAvg == 4 && RT_MAX_SLOT_BYTES == (64ULL * 1024ULL * 1024ULL * 1024ULL),
               "DllmNccl ABI pin");
#undef NM_O

extern int64_t dllm_as_nccl_build_desc_table(const uint64_t *slots, int64_t slen, int64_t n, int64_t fbase, int64_t nd,
                                             int64_t max_bytes, uint64_t *desc_out, int64_t dlen, uint64_t *out_grid,
                                             int64_t glen);
extern int64_t dllm_as_nccl_dispatch_check(const uint8_t *verb_base, int64_t verb_len, int64_t ntoks);
extern int64_t dllm_as_nccl_pack_policy(const uint8_t *pk_base, int64_t pk_len, int64_t mode, int64_t st_a,
                                        int64_t ctx_a, int64_t st_fl, uint8_t *out_base, int64_t out_len);
extern int64_t dllm_as_nccl_exec_plan(const uint8_t *plan_base, int64_t plan_len, int64_t is_cap, int64_t is_cuda,
                                      int64_t pack_ready, uint8_t *out_base, int64_t out_len);
extern int64_t dllm_as_nccl_prepare_multi(uint64_t *tbl, int64_t tlen, const uint64_t *in_hs, int64_t ilen,
                                          const uint64_t *out_hs, int64_t olen, const uint8_t *op, int64_t oplen,
                                          int64_t n, int64_t ep, uint64_t *meta_out, int64_t mlen, uint64_t *work,
                                          int64_t wlen);

/* Pure-Alien PTX emitted into build-time overlay rt_nccl_opt_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_nccl_opt.aln). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_nccl_opt_ptx.h"
#endif

static RtNcclPackState g_nccl_pack;

/* Evaluates the freestanding pack-state lifecycle policy; returns 0 mask on any leaf error. */
static uint64_t rt_nccl_pack_query(const RtState *st, int64_t mode, uint64_t extra_fl) {
    uint64_t fl = extra_fl | (st ? 1ULL : 0ULL) | ((st && st->is_cuda) ? 2ULL : 0ULL) |
                  ((st && st->cu.loaded) ? 4ULL : 0ULL) | ((st && st->cu.is_mock) ? 8ULL : 0ULL) |
                  ((st && st->poisoned) ? 16ULL : 0ULL) | ((st && st->cu.is_capturing) ? 32ULL : 0ULL) |
                  ((st && st->cu.capture_stuck) ? 64ULL : 0ULL);
    uint64_t mask = 0;
    if (dllm_as_nccl_pack_policy((const uint8_t *)&g_nccl_pack, (int64_t)sizeof(g_nccl_pack), mode,
                                 (int64_t)(uintptr_t)st, st ? (int64_t)(uintptr_t)st->cu.ctx : 0, (int64_t)fl,
                                 (uint8_t *)&mask, 8) < 0)
        return 0;
    return mask;
}

/* Releases pack state. idle == false (a queued kernel may still read the table) or stuck
 * capture skips driver frees on purpose; pageable host memory is still freed cleanly. */
static void rt_nccl_pack_release(RtState *st, bool idle) {
    RtNcclPackState *pk = &g_nccl_pack;
    uint64_t act = rt_nccl_pack_query(st, 0, idle ? 128ULL : 0ULL);
    if ((act & 1u) && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(pk->dev_desc);
    if ((act & 2u) && pk->cuMemFreeHost) (void)pk->cuMemFreeHost(pk->host_desc);
    if (act & 4u) free(pk->host_desc); /* pageable H2D copies are staged before the call returns */
    if (act & 8u) (void)rt_cublas_defer_stuck_handle(pk->host_desc);
    if ((act & 16u) && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(pk->ev);
    if ((act & 32u) && st->cu.cuStreamDestroy_v2) (void)st->cu.cuStreamDestroy_v2(pk->up_stream);
    if ((act & 64u) && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(pk->mod);
    if (act & 128u) (void)rt_cublas_defer_stuck_handle((void *)pk->mod);
    memset(pk, 0, sizeof(*pk));
}

/* One-time init of the pack module, descriptor buffers, and guard event. */
static void rt_nccl_pack_init(RtState *st) {
    RtNcclPackState *pk = &g_nccl_pack;
    const char *env = getenv("ALIEN_ML_MULTI_PACK_KERNEL");
    bool has_syms = st && st->cu.dl_handle && st->cu.cuModuleLoadDataEx && st->cu.cuModuleGetFunction &&
                    st->cu.cuLaunchKernel && st->cu.cuMemcpyHtoDAsync_v2 && st->cu.cuEventCreate &&
                    st->cu.cuEventRecord && st->cu.cuMemAlloc_v2;
    uint64_t act = rt_nccl_pack_query(st, 1, ((env && strcmp(env, "0") == 0) ? 256ULL : 0ULL) |
                                                 (has_syms ? 512ULL : 0ULL));
    if (!(act & 1u)) return;
    pk->tried = true;
    pk->owner = st;
    pk->owner_ctx = st ? st->cu.ctx : NULL;
    if (!(act & 2u)) return;
    void *sym = dlsym(st->cu.dl_handle, "cuEventQuery");
    if (sym) memcpy(&pk->cuEventQuery, &sym, sizeof(sym));
    sym = dlsym(st->cu.dl_handle, "cuMemHostAlloc");
    if (sym) memcpy(&pk->cuMemHostAlloc, &sym, sizeof(sym));
    sym = dlsym(st->cu.dl_handle, "cuMemFreeHost");
    if (sym) memcpy(&pk->cuMemFreeHost, &sym, sizeof(sym));
    if (!pk->cuEventQuery) return;
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
    bool ok = st->cu.cuModuleLoadDataEx(&pk->mod, RT_NCCL_MULTI_COPY_PTX, 0, NULL, NULL) == CUDA_SUCCESS && pk->mod;
    ok = ok && st->cu.cuModuleGetFunction(&pk->fn, pk->mod, "alien_multi_copy") == CUDA_SUCCESS && pk->fn;
    if (ok) {
        void *hp = NULL;
        if (pk->cuMemHostAlloc && pk->cuMemFreeHost &&
            pk->cuMemHostAlloc(&hp, RT_NCCL_PACK_TABLE_BYTES, 0) == CUDA_SUCCESS && hp)
            pk->host_pinned = true;
        else
            hp = malloc(RT_NCCL_PACK_TABLE_BYTES);
        pk->host_desc = (uint64_t *)hp;
        ok = hp != NULL;
    }
    ok = ok && st->cu.cuMemAlloc_v2(&pk->dev_desc, RT_NCCL_PACK_TABLE_BYTES) == CUDA_SUCCESS && pk->dev_desc;
    ok = ok && (st->cu.cuEventCreate(&pk->ev, 0x2u /* CU_EVENT_DISABLE_TIMING */) == CUDA_SUCCESS ||
                st->cu.cuEventCreate(&pk->ev, 0u) == CUDA_SUCCESS) &&
         pk->ev;
    if (!ok) {
        rt_nccl_pack_release(st, true);
        pk->tried = true; /* keep the D2D-copy path for the rest of the session */
        pk->owner = st;
        pk->owner_ctx = st->cu.ctx;
        return;
    }
    pk->usable = true;
#endif
}

static bool rt_nccl_pack_ensure(RtState *st) {
    RtNcclPackState *pk = &g_nccl_pack;
    if (!(rt_nccl_pack_query(st, 2, 0) & 1u)) return false;
    rt_nccl_pack_init(st);
    uint64_t use = rt_nccl_pack_query(st, 3, 0);
    if (use == 0) return false;
    if (use == 2) {
        CUresult q = pk->cuEventQuery(pk->ev);
        if (q != CUDA_SUCCESS) {
            if (q != RT_CUDA_ERROR_NOT_READY) pk->unsafe = true;
            return false;
        }
        pk->ev_pending = false;
    }
    return true;
}

/* C4: true when the pack kernel can be captured (initialized under relaxed capture mode if
 * needed). The shared descriptor table is not used by graphs, so its guard does not apply. */
static bool rt_nccl_pack_capture_ready(RtState *st) {
    uint64_t act = rt_nccl_pack_query(st, 4, 0);
    if (act == 2) {
        CUstreamCaptureMode mode = CU_STREAM_CAPTURE_MODE_RELAXED;
        bool relaxed = st->cu.cuThreadExchangeStreamCaptureMode &&
                       st->cu.cuThreadExchangeStreamCaptureMode(&mode) == CUDA_SUCCESS;
        rt_nccl_pack_init(st);
        if (relaxed) (void)st->cu.cuThreadExchangeStreamCaptureMode(&mode);
        act = rt_nccl_pack_query(st, 4, 0);
    }
    return act == 1;
}

/* C4: uploads host descriptor table at capture time through the private non-blocking stream (bounded 10 s).
 * Returns 1 = written, 0 = never enqueued, -1 = enqueued but completion unproven (caller must leak dst). */
static int rt_nccl_pack_upload_cap(RtState *st, CUdeviceptr dst, const void *host, size_t nbytes) {
    RtNcclPackState *pk = &g_nccl_pack;
    if (!(rt_nccl_pack_query(st, 5, 0) & 1u)) return 0;
    rt_nccl_p2p_resolve(st);
    if (!st->cu.cuStreamCreate || !st->cu.cuMemcpyHtoDAsync_v2 || !g_nccl_p2p.cuStreamQuery) return 0;
    CUstreamCaptureMode mode = CU_STREAM_CAPTURE_MODE_RELAXED;
    bool relaxed = st->cu.cuThreadExchangeStreamCaptureMode &&
                   st->cu.cuThreadExchangeStreamCaptureMode(&mode) == CUDA_SUCCESS;
    int rc = 0;
    if (!pk->up_stream && st->cu.cuStreamCreate(&pk->up_stream, 1u /* CU_STREAM_NON_BLOCKING */) != CUDA_SUCCESS)
        pk->up_stream = NULL;
    if (pk->up_stream && st->cu.cuMemcpyHtoDAsync_v2(dst, host, nbytes, pk->up_stream) == CUDA_SUCCESS) {
        rc = -1;
        int64_t dl = dist_now_ms() + 10000;
        CUresult q = RT_CUDA_ERROR_NOT_READY;
        while ((q = g_nccl_p2p.cuStreamQuery(pk->up_stream)) == RT_CUDA_ERROR_NOT_READY && dist_now_ms() < dl) {
            struct timespec sl = {0, 20000L};
            nanosleep(&sl, NULL);
        }
        if (q == CUDA_SUCCESS) rc = 1;
    }
    if (relaxed) (void)st->cu.cuThreadExchangeStreamCaptureMode(&mode);
    return rc;
}

/* Session teardown hook (alien_ml_rt.c rt_cleanup_all, before rt_cuda_shutdown): bounded wait, then free. */
static void rt_nccl_opt_shutdown(RtState *st) {
    RtNcclPackState *pk = &g_nccl_pack;
    uint64_t act = rt_nccl_pack_query(st, 6, 0);
    if (!(act & 1u)) return;
    bool idle = (act & 2u) != 0;
    if (act & 4u) {
        int64_t dl = dist_now_ms() + 10000;
        CUresult q = RT_CUDA_ERROR_NOT_READY;
        while ((q = pk->cuEventQuery(pk->ev)) == RT_CUDA_ERROR_NOT_READY && dist_now_ms() < dl) {
            struct timespec sl = {0, 100000L};
            nanosleep(&sl, NULL);
        }
        idle = q == CUDA_SUCCESS;
    }
    rt_nccl_pack_release(st, idle);
}

/* Executes one pack (to_flat=true) or unpack phase via alien_multi_copy or precomputed per-tensor copies. */
static bool rt_nccl_multi_phase(RtState *st, bool is_cuda, bool to_flat, bool use_kernel, CUdeviceptr table,
                                unsigned int nd, unsigned int gx, uint8_t *fbase, int n, const uint64_t *idxs,
                                const uint64_t *offs, CUstream s) {
    if (use_kernel) {
        void *params[1] = {&table};
        return st->cu.cuLaunchKernel(g_nccl_pack.fn, gx, nd, 1u, RT_NCCL_PACK_THREADS, 1u, 1u, 0u, s, params, NULL) ==
               CUDA_SUCCESS;
    }
    for (int i = 0; i < n; ++i) {
        RtSlot *sl = &st->slots[to_flat ? (uint32_t)idxs[i] : (uint32_t)(idxs[i] >> 32)];
        if (sl->nbytes == 0) continue;
        void *sp = rt_p2p_slot_ptr(sl), *fp = fbase + (size_t)offs[i];
        void *dst = to_flat ? fp : sp;
        const void *src = to_flat ? (const void *)sp : (const void *)fp;
        if (!is_cuda) {
            memcpy(dst, src, sl->nbytes);
            continue;
        }
        CUdeviceptr d = (CUdeviceptr)(uintptr_t)dst, sr = (CUdeviceptr)(uintptr_t)src;
        bool ok = st->cu.cuMemcpyDtoDAsync_v2
                      ? st->cu.cuMemcpyDtoDAsync_v2(d, sr, sl->nbytes, s) == CUDA_SUCCESS
                      : (st->cu.cuMemcpyDtoD_v2 && rt_cu_dtod(st, d, sr, sl->nbytes) == CUDA_SUCCESS);
        if (!ok) return false;
    }
    return true;
}

/* C4: records a validated DIST_ALLREDUCE_MULTI inside CUDA Graph capture with a fresh graph-owned staging block. */
static bool rt_nccl_multi_capture(RtState *st, RtDistGraph *dg, RtDistGroup *pg, int pg_id, int64_t seq, int n,
                                  const DllmNcclSlotMeta *meta, const DllmNcclMultiPlan *pl, const uint64_t *idxs,
                                  const uint64_t *offs, bool is_cuda, char *errcode, char *errbuf, size_t errsz) {
    DllmNcclExecPlan ep = {0};
    int64_t cap_rdy = (is_cuda && pl->nd > 0 && rt_nccl_pack_capture_ready(st)) ? 1 : 0;
    int64_t erc = dllm_as_nccl_exec_plan((const uint8_t *)pl, (int64_t)sizeof(*pl), 1, is_cuda ? 1 : 0, cap_rdy,
                                         (uint8_t *)&ep, (int64_t)sizeof(ep));
    if (erc == -2)
        return rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                          "graph-captured DIST_ALLREDUCE_MULTI needs CUDA tensors");
    if (erc < 0) return rt_op_errf(errcode, errbuf, errsz, "ERR_INTERNAL", "DIST_ALLREDUCE_MULTI plan failed");
    int gid = st->cu.capturing_gid;
    bool use_kernel = ep.use_kernel != 0;
    size_t block = (size_t)ep.block_bytes, block_alloc = ep.need_block ? rt_cuda_align_alloc(block) : 0;
    /* Fresh allocation, never a cu_pool block (review HIGH-1): the descriptor table is uploaded
     * once at capture time, so a captured writer of a pooled block would clobber it on replay. */
    CUdeviceptr base = 0;
    if (ep.need_block && (rt_cuda_mem_alloc_cap_safe(st, &base, block_alloc) != CUDA_SUCCESS || !base))
        return rt_op_errf(errcode, errbuf, errsz, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM",
                          "graph-owned DIST_ALLREDUCE_MULTI staging (%zu bytes) allocation failed", block);
    CUdeviceptr fbase = base + (CUdeviceptr)ep.table_round;
    unsigned int nd = (unsigned int)pl->nd, gx = 1u;
    if (use_kernel) {
        size_t tb = (size_t)ep.table_bytes;
        uint64_t *tab = (uint64_t *)calloc(tb / sizeof(uint64_t), sizeof(uint64_t));
        DllmNcclGridOut go = {0};
        int up = 0;
        int64_t brc = tab ? dllm_as_nccl_build_desc_table((const uint64_t *)meta, (int64_t)((size_t)n * sizeof(*meta)),
                                                          n, (int64_t)fbase, pl->nd, pl->max_bytes, tab, (int64_t)tb,
                                                          (uint64_t *)&go, (int64_t)sizeof(go))
                          : 0;
        if (tab && brc == 0) {
            gx = (unsigned int)go.gx;
            up = rt_nccl_pack_upload_cap(st, base, tab, tb);
        }
        free(tab);
        if (up != 1) {
            /* up==0 (never enqueued): pin to free on graph discard; up==-1 leaks to avoid aliasing a pending copy. */
            if (up == 0) (void)rt_cgraph_pin(st, gid, base, block_alloc);
            return rt_op_errf(errcode, errbuf, errsz, brc < 0 ? "ERR_INVALID_ARG" : "ERR_CUDA",
                              "uploading the graph-owned DIST_ALLREDUCE_MULTI descriptor table failed");
        }
    }
    /* Graph-owned from here: freed only when the graph is discarded (leaked on pin-list OOM, never aliased). */
    if (ep.need_block) (void)rt_cgraph_pin(st, gid, base, block_alloc);
    CUevent pre = NULL, post = NULL;
    if (!rt_dg_new_marks(st, dg, &pre, &post))
        return rt_op_errf(errcode, errbuf, errsz, "ERR_OOM",
                          "could not create the replay marks of a graph-captured collective");
    CUstream s = st->cu.stream;
    uint8_t *fptr = (uint8_t *)(uintptr_t)fbase;
    bool ok = rt_dg_mark(pre, s) &&
              rt_nccl_multi_phase(st, true, true, use_kernel, base, nd, gx, fptr, n, idxs, offs, s);
    int kind = ok ? 0 : -1;
    if (ok && ep.need_allreduce)
        kind = rt_dg_enqueue_allreduce(st, pg, fptr, fptr, (size_t)pl->flat_numel, (ncclDataType_t)pl->ndt,
                                       (int)pl->dtype, (int)pl->red_op, s);
    ok = kind >= 0 && rt_nccl_multi_phase(st, true, false, use_kernel, base + (CUdeviceptr)ep.unpack_off, nd, gx, fptr,
                                          n, idxs, offs, s) &&
         rt_dg_mark(post, s);
    if (!ok)
        return rt_op_errf(errcode, errbuf, errsz, "ERR_DIST_NCCL",
                          "enqueueing the fused multi all-reduce into the CUDA Graph capture failed");
    RtDgRec rec = {.pg = pg_id, .op = 8, .seq = seq, .numel = pl->flat_numel, .dtype = (int32_t)pl->dtype,
                   .meta = (int32_t)pl->meta3, .kind = rt_dg_rec_kind(dg, pg_id, kind), .n = n,
                   .aux = (uint64_t)pl->aux_hash64};
    rt_dg_capture_commit(dg, pg_id, &rec);
    return true;
}

/* Fused multi-tensor all-reduce (eager or CUDA Graph capture); out_hs == NULL reduces in place. */
static bool rt_nccl_allreduce_multi(RtState *st, int pg_id, int64_t seq, const char *op_str, int n,
                                    const uint64_t *in_hs, const uint64_t *out_hs, char *errcode, char *errbuf,
                                    size_t errsz) {
    bool cap = st && st->is_cuda && st->cu.is_capturing;
    RtDistGraph *dg = NULL;
    RtDistGroup *pg = cap ? rt_dg_capture_prologue(st, pg_id, "DIST_ALLREDUCE_MULTI", &dg, errcode, errbuf, errsz)
                          : rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    if (!pg->is_nccl || !pg->nccl_comm)
        return rt_op_errf(errcode, errbuf, errsz, "ERR_UNSUPPORTED",
                          "DIST_ALLREDUCE_MULTI requires a live nccl process group");
    DllmNcclMultiPlan pre_pl = {0};
    const uint8_t *op_b = (const uint8_t *)(op_str ? op_str : "");
    int64_t op_l = op_str ? (int64_t)strlen(op_str) : 0;
    const char *bad = "ERR_INVALID_ARG";
    /* Validate op and count BEFORE scratch/heap allocation and before touching any slot epoch. */
    int64_t pre = dllm_as_nccl_prepare_multi(NULL, 0, NULL, 0, NULL, 0, op_b, op_l, n, 0, NULL, 0,
                                             (uint64_t *)&pre_pl, (int64_t)sizeof(pre_pl));
    if (pre == -1) return rt_op_errf(errcode, errbuf, errsz, bad, "unsupported allreduce op: %s", op_str ? op_str : "");
    if (pre == -2)
        return rt_op_errf(errcode, errbuf, errsz, bad, "tensor count %d out of range 1..%d", n, RT_NCCL_MULTI_MAX);
    size_t meta_b = (size_t)n * sizeof(DllmNcclSlotMeta), work_b = 4208u + (size_t)n * 16u;
    void *vbuf = malloc(meta_b + work_b);
    if (!vbuf) return rt_op_errf(errcode, errbuf, errsz, "ERR_OOM", "DIST_ALLREDUCE_MULTI scratch allocation failed");
    DllmNcclSlotMeta *meta = (DllmNcclSlotMeta *)vbuf;
    uint8_t *work = (uint8_t *)vbuf + meta_b;
    int64_t vrc = dllm_as_nccl_prepare_multi((uint64_t *)st->slots, (int64_t)sizeof(st->slots), in_hs,
                                             (int64_t)((size_t)n * 8u), out_hs, out_hs ? (int64_t)((size_t)n * 8u) : 0,
                                             op_b, op_l, n, (int64_t)st->comp_epoch, (uint64_t *)meta, (int64_t)meta_b,
                                             (uint64_t *)work, (int64_t)work_b);
    DllmNcclMultiPlan pl = {0};
    memcpy(&pl, work, sizeof(pl));
    if (vrc != 0) {
        free(vbuf);
        if (vrc == -3)
            return rt_op_errf(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "stale handle at multi index %" PRId64,
                              pl.err_idx);
        if (vrc == -4)
            return rt_op_errf(errcode, errbuf, errsz, bad,
                              "multi index %" PRId64
                              ": every input/output must share one dtype, device and numel pairing",
                              pl.err_idx);
        if (vrc == -5) return rt_op_errf(errcode, errbuf, errsz, bad, "total numel overflow");
        if (vrc == -6)
            return rt_op_errf(errcode, errbuf, errsz, bad,
                              "multi destinations %" PRId64 " and %" PRId64 " alias the same tensor", pl.err_idx,
                              pl.err_idx2);
        if (vrc == -7) return rt_op_errf(errcode, errbuf, errsz, bad, "unsupported NCCL dtype");
        if (vrc == -8) return rt_op_errf(errcode, errbuf, errsz, bad, "unsupported element size %zu", (size_t)pl.es);
        if (vrc == -9) return rt_op_errf(errcode, errbuf, errsz, bad, "fused buffer too large");
        return rt_op_errf(errcode, errbuf, errsz, "ERR_INTERNAL", "DIST_ALLREDUCE_MULTI validation failed");
    }
    const uint64_t *offs = (const uint64_t *)(work + 4208u);
    const uint64_t *idxs = (const uint64_t *)(work + 4208u + (size_t)n * 8u);
    bool in_cuda = st->slots[(uint32_t)idxs[0]].is_cuda;
    if (cap) {
        bool cok = rt_nccl_multi_capture(st, dg, pg, pg_id, seq, n, meta, &pl, idxs, offs, in_cuda, errcode, errbuf,
                                         errsz);
        free(vbuf);
        return cok;
    }
    DllmNcclExecPlan ep = {0};
    if (dllm_as_nccl_exec_plan((const uint8_t *)&pl, (int64_t)sizeof(pl), 0, in_cuda ? 1 : 0,
                               (in_cuda && rt_nccl_pack_ensure(st)) ? 1 : 0, (uint8_t *)&ep, (int64_t)sizeof(ep)) < 0) {
        free(vbuf);
        return rt_op_errf(errcode, errbuf, errsz, "ERR_INTERNAL", "DIST_ALLREDUCE_MULTI plan failed");
    }
    /* Allocate flat buffer BEFORE preflight so OOM becomes a local rejection (poisoned preflight),
     * letting every rank fail together with the group healthy instead of aborting the communicator. */
    int fslot = -1;
    if (ep.need_allreduce) {
        uint64_t fh = 0;
        fslot = rt_alloc_slot_ex(st, (RtDtype)pl.dtype, pl.flat_numel, false, &fh, errbuf, errsz);
        if (fslot < 0) {
            free(vbuf);
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
            return false;
        }
    }
    DistPreflight npf = {pg_id, 8, seq, pl.flat_numel, (int32_t)pl.dtype, (int32_t)pl.meta3};
    if (!dist_nccl_preflight(st, pg, &npf, true, NULL, errcode, errbuf, errsz)) {
        free(vbuf);
        if (fslot >= 0) rt_free_slot_idx(st, fslot);
        if (st->poisoned) strcpy(errcode, "ERR_SESSION_POISONED");
        return false;
    }
    if (fslot < 0) {
        free(vbuf);
        return true;
    }
    RtSlot *flat = &st->slots[fslot];
    bool is_cuda = flat->is_cuda, use_kernel = ep.use_kernel != 0 && is_cuda;
    uint8_t *fbase = (uint8_t *)rt_p2p_slot_ptr(flat);
    CUstream stream = (st && st->is_cuda) ? st->cu.stream : NULL;
    bool ok = true;
    int64_t brc = 0;
    unsigned int gx = 1u, nd = (unsigned int)pl.nd;
    CUdeviceptr dev_tbl = 0, unpack_tbl = 0;
    if (use_kernel) {
        RtNcclPackState *pk = &g_nccl_pack;
        DllmNcclGridOut go = {0};
        brc = dllm_as_nccl_build_desc_table((const uint64_t *)meta, (int64_t)meta_b, n, (int64_t)(uintptr_t)fbase,
                                            pl.nd, pl.max_bytes, pk->host_desc, (int64_t)RT_NCCL_PACK_TABLE_BYTES,
                                            (uint64_t *)&go, (int64_t)sizeof(go));
        ok = brc == 0;
        if (ok) {
            gx = (unsigned int)go.gx;
            dev_tbl = pk->dev_desc;
            unpack_tbl = pk->dev_desc + (CUdeviceptr)ep.unpack_off;
            pk->ev_pending = true; /* guard event below is recorded whatever happens next */
            ok = st->cu.cuMemcpyHtoDAsync_v2(pk->dev_desc, pk->host_desc, (size_t)go.table_bytes, stream) ==
                 CUDA_SUCCESS;
        }
    }
    if (ok) ok = rt_nccl_multi_phase(st, is_cuda, true, use_kernel, dev_tbl, nd, gx, fbase, n, idxs, offs, stream);
    if (ok) rt_nccl_mark_launch(st);
    if (ok && g_nccl.ncclAllReduce(fbase, fbase, (size_t)pl.flat_numel, (ncclDataType_t)pl.ndt,
                                   (ncclRedOp_t)ep.nccl_red_op, pg->nccl_comm, stream) != ncclSuccess)
        ok = false;
    if (ok) ok = rt_nccl_multi_phase(st, is_cuda, false, use_kernel, unpack_tbl, nd, gx, fbase, n, idxs, offs, stream);
    if (use_kernel && brc == 0 && st->cu.cuEventRecord(g_nccl_pack.ev, stream) != CUDA_SUCCESS)
        g_nccl_pack.unsafe = true;
    free(vbuf);
    if (!ok) {
        rt_nccl_abort_comm(pg);
        CUresult sr = st->poisoned ? CUDA_SUCCESS : rt_cuda_sync(st);
        if (sr != CUDA_SUCCESS && sr != RT_CUDA_ERR_DIST_TIMEOUT) st->poisoned = true; /* bounded join: drained (R-5) */
        rt_free_slot_idx(st, fslot);
        return rt_op_errf(errcode, errbuf, errsz,
                          st->poisoned ? "ERR_SESSION_POISONED" : (brc < 0 ? bad : "ERR_DIST_NCCL"),
                          "fused multi all-reduce launch failed");
    }
    bool waited = dist_nccl_wait(st, pg, "fused multi all-reduce", errcode, errbuf, errsz);
    rt_free_slot_idx(st, fslot); /* stream-ordered: later users of the block queue behind unpack */
    return waited;
}

/* Verb dispatch for this header; returns 1 handled-OK, -1 handled-error, 0 not ours. */
RT_NOINLINE static int rt_nccl_opt_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload,
                                                size_t payload_sz, char *errcode, char *errbuf, size_t errsz) {
    int64_t dk = dllm_as_nccl_dispatch_check((const uint8_t *)verb, verb ? (int64_t)strlen(verb) : 0, ntoks);
    if (dk == 0) return 0;
    payload[0] = '\0';
    int pg_id = 0, n = 0;
    int64_t seq = 0;
    if (dk < 0 || !rt_parse_int(toks[3], &pg_id) || !rt_parse_i64(toks[4], &seq) || !rt_parse_int(toks[6], &n)) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "DIST_ALLREDUCE_MULTI expects pg seq op n in_csv [out_csv]");
        return -1;
    }
    if (n < 1 || n > RT_NCCL_MULTI_MAX) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "tensor count %d out of range 1..%d", n,
                   RT_NCCL_MULTI_MAX);
        return -1;
    }
    RtDispatchScratch *ds = rt_disp_ensure_scratch(st);
    if (!ds) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_OOM", "DIST_ALLREDUCE_MULTI scratch allocation failed");
        return -1;
    }
    if (!rt_streams_parse_handle_list(toks, ntoks, 7, n, true, ds->nccl_in_hs, errcode, errbuf, errsz)) return -1;
    if (dk == 2 && !rt_streams_parse_handle_list(toks, ntoks, 8, n, true, ds->nccl_out_hs, errcode, errbuf, errsz))
        return -1;
    dist_begin_collective();
    bool ok = rt_nccl_allreduce_multi(st, pg_id, seq, toks[5], n, ds->nccl_in_hs, dk == 2 ? ds->nccl_out_hs : NULL,
                                      errcode, errbuf, errsz);
    if (!dist_end_collective(st, ok, pg_id, seq)) return -1;
    snprintf(payload, payload_sz, "%d", n);
    return 1;
}

#endif
