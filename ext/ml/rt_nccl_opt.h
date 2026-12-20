#ifndef ALIEN_ML_RT_NCCL_OPT_H
#define ALIEN_ML_RT_NCCL_OPT_H

/* rt_nccl_opt.h -- 4-GPU collective fast paths and leak accounting (persist-dist C1).
 *
 *  - DIST_ALLREDUCE_MULTI <pg> <seq> <op> <n> <in_csv> [<out_csv>]: fused multi-tensor synchronous
 *    all-reduce. The n tensors (one dtype) are packed into one pooled flat buffer, reduced by ONE
 *    S7 schedule preflight plus ONE ncclAllReduce, and unpacked in place (or into the given
 *    pre-allocated outputs). A DDP / TP step with k small gradients therefore pays one preflight
 *    and one NCCL launch instead of k of each, which dominates small-message latency on PCIe PHB.
 *    The preflight record carries the padded flat numel and a hash of the per-tensor sizes, so
 *    ranks that partition the same total differently fail with ERR_DIST_SCHEDULE_MISMATCH.
 *    Pack and unpack are ONE kernel launch each on real CUDA (persist-dist C2): alien_multi_copy
 *    walks a device descriptor table (dst, src, nbytes, zero_tail per tensor) uploaded with one
 *    cuMemcpyHtoDAsync. Each tensor starts at a 16-byte aligned offset of the flat buffer (the
 *    padding is zero-filled, reduced and discarded); the layout depends only on the per-tensor
 *    sizes, so every rank agrees whichever copy path it takes. Mock CUDA keeps per-tensor D2D
 *    copies, host sessions memcpy; ALIEN_ML_MULTI_PACK_KERNEL=0 forces the D2D copies.
 *    persist-dist C4 (c4-gcoll): inside CUDA Graph capture (rt_dist_graph.h model) the pack kernel, the single
 *    all-reduce over the packed buffer (rt_dg_enqueue_allreduce) and the unpack kernel are captured on the
 *    session stream between two replay marks. The descriptor table and the flat staging buffer live in ONE
 *    graph-owned device block (rt_cgraph_pin: released only with the graph, never aliased while its exec
 *    exists); the table is written once at capture time through a private non-blocking upload stream (a
 *    local host-to-device copy, bounded; the legacy stream would implicitly sync with the capturing one).
 *    The record carries the padded flat numel, dtype, meta3 and the partition (tensor count + 64-bit hash of
 *    the sizes), so a different partition fails CGRAPH_END on every rank.
 *  - rt_count_open_fds: open fd count of this process, reported by INFO as open_fds= so soak
 *    tests can assert zero leaked fds (TCP ring / listen sockets, fast-IPC memfds, NCCL proxy
 *    sockets) across DIST_INIT / DIST_SPLIT / DIST_DESTROY cycles.
 *
 * Included by alien_ml_rt.c after rt_cuda_streams.h (reuses its handle-list parser); the session
 * teardown calls rt_nccl_opt_shutdown before rt_cuda_shutdown. */

#include <dirent.h>

#ifndef RT_NCCL_MULTI_MAX
#define RT_NCCL_MULTI_MAX 512
#endif

/* Returns the number of open fds of this process (excluding the directory stream used to count
 * them), or -1 when /proc is unavailable. */
static inline int rt_count_open_fds(void) {
    DIR *d = opendir("/proc/self/fd");
    if (!d) return -1;
    int n = 0;
    struct dirent *e;
    while ((e = readdir(d)) != NULL) {
        if (e->d_name[0] == '.') continue;
        n++;
    }
    closedir(d);
    return n > 0 ? n - 1 : 0;
}

/* 29-bit FNV-1a hash of the per-tensor element counts (part of the multi preflight record). */
static int32_t rt_nccl_multi_sizes_hash(RtSlot *const *ins, int n) {
    uint64_t h = 1469598103934665603ULL;
    for (int i = 0; i < n; ++i) {
        uint64_t v = (uint64_t)ins[i]->numel;
        for (int b = 0; b < 8; ++b) {
            h ^= (v >> (8 * b)) & 0xffu;
            h *= 1099511628211ULL;
        }
    }
    return (int32_t)((h ^ (h >> 29)) & 0x1fffffffu);
}

/* Stream-ordered copy of nbytes between slot memory (device or host session). */
static bool rt_nccl_multi_copy(RtState *st, bool is_cuda, void *dst, const void *src, size_t nbytes, CUstream stream) {
    if (nbytes == 0) return true;
    if (!is_cuda) {
        memcpy(dst, src, nbytes);
        return true;
    }
    CUdeviceptr d = (CUdeviceptr)(uintptr_t)dst, s = (CUdeviceptr)(uintptr_t)src;
    if (st->cu.cuMemcpyDtoDAsync_v2) return st->cu.cuMemcpyDtoDAsync_v2(d, s, nbytes, stream) == CUDA_SUCCESS;
    return st->cu.cuMemcpyDtoD_v2 && rt_cu_dtod(st, d, s, nbytes) == CUDA_SUCCESS;
}

/* -------------------------------------------------------------------------
 * Single-launch multi-tensor pack / unpack (persist-dist C2)
 *
 * alien_multi_copy(desc): grid (gx, n_desc) x 256 threads. blockIdx.y selects a 32-byte
 * descriptor {dst, src, nbytes, zero_tail}; the gx blocks of that row grid-stride over it:
 *   - dst and src both 16-byte aligned: ld.global.nc.v4.u32 / st.global.v4.u32 over nbytes/16
 *     vectors, then a byte tail;
 *   - both 4-byte aligned: u32 words, then a byte tail;
 *   - otherwise: bytes only.
 * The byte tail also stores zero_tail zero bytes after the copied range (the flat buffer's
 * alignment padding, so it never carries stale bytes into the reduction). One launch packs every
 * tensor; a second launch over the mirrored table unpacks. The flat buffer is written only by pack
 * and read only by unpack, and destinations are distinct slots, so .nc loads are safe.
 * 0 spills on sm_80 and sm_90 (ptxas -v).
 * ------------------------------------------------------------------------- */

#define RT_NCCL_PACK_ALIGN 16u
#define RT_NCCL_PACK_THREADS 256u
#define RT_NCCL_PACK_MAX_BLOCKS 4096u
#define RT_NCCL_PACK_DESC_WORDS 4u /* u64 words per descriptor */
#define RT_NCCL_PACK_TABLE_BYTES ((size_t)2 * RT_NCCL_MULTI_MAX * RT_NCCL_PACK_DESC_WORDS * sizeof(uint64_t))

static const char RT_NCCL_MULTI_COPY_PTX[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n\n"
    ".visible .entry alien_multi_copy(\n"
    "  .param .u64 p_desc\n"
    ") {\n"
    "  .reg .pred %p<3>;\n"
    "  .reg .u32 %r<9>;\n"
    "  .reg .u64 %rd<17>;\n"
    "  .reg .u16 %h0;\n"
    "  ld.param.u64 %rd0, [p_desc];\n"
    "  mov.u32 %r0, %ctaid.y;\n"
    "  mul.wide.u32 %rd1, %r0, 32;\n"
    "  add.u64 %rd1, %rd0, %rd1;\n"
    "  ld.global.nc.v2.u64 {%rd2, %rd3}, [%rd1];\n"      /* dst, src */
    "  ld.global.nc.v2.u64 {%rd4, %rd5}, [%rd1+16];\n"   /* nbytes, zero_tail */
    "  mov.u32 %r1, %ctaid.x; mov.u32 %r2, %ntid.x; mov.u32 %r3, %tid.x; mov.u32 %r4, %nctaid.x;\n"
    "  mul.wide.u32 %rd6, %r1, %r2;\n"
    "  cvt.u64.u32 %rd7, %r3;\n"
    "  add.u64 %rd6, %rd6, %rd7;\n"                      /* gid within the descriptor row */
    "  mul.wide.u32 %rd7, %r4, %r2;\n"                   /* row stride in threads */
    "  or.b64 %rd8, %rd2, %rd3;\n"
    "  and.b64 %rd9, %rd8, 15;\n"
    "  setp.ne.u64 %p0, %rd9, 0;\n"
    "  @%p0 bra L_WORD;\n"
    "  shr.u64 %rd10, %rd4, 4;\n"
    "  mov.u64 %rd11, %rd6;\n"
    "L_VEC:\n"
    "  setp.ge.u64 %p1, %rd11, %rd10;\n"
    "  @%p1 bra L_VEC_END;\n"
    "  shl.b64 %rd12, %rd11, 4;\n"
    "  add.u64 %rd13, %rd3, %rd12;\n"
    "  add.u64 %rd14, %rd2, %rd12;\n"
    "  ld.global.nc.v4.u32 {%r5, %r6, %r7, %r8}, [%rd13];\n"
    "  st.global.v4.u32 [%rd14], {%r5, %r6, %r7, %r8};\n"
    "  add.u64 %rd11, %rd11, %rd7;\n"
    "  bra.uni L_VEC;\n"
    "L_VEC_END:\n"
    "  shl.b64 %rd15, %rd10, 4;\n"
    "  bra.uni L_TAIL;\n"
    "L_WORD:\n"
    "  mov.u64 %rd15, 0;\n"
    "  and.b64 %rd9, %rd8, 3;\n"
    "  setp.ne.u64 %p0, %rd9, 0;\n"
    "  @%p0 bra L_TAIL;\n"
    "  shr.u64 %rd10, %rd4, 2;\n"
    "  mov.u64 %rd11, %rd6;\n"
    "L_W:\n"
    "  setp.ge.u64 %p1, %rd11, %rd10;\n"
    "  @%p1 bra L_W_END;\n"
    "  shl.b64 %rd12, %rd11, 2;\n"
    "  add.u64 %rd13, %rd3, %rd12;\n"
    "  add.u64 %rd14, %rd2, %rd12;\n"
    "  ld.global.nc.u32 %r5, [%rd13];\n"
    "  st.global.u32 [%rd14], %r5;\n"
    "  add.u64 %rd11, %rd11, %rd7;\n"
    "  bra.uni L_W;\n"
    "L_W_END:\n"
    "  shl.b64 %rd15, %rd10, 2;\n"
    "L_TAIL:\n"                                          /* bytes [rd15, nbytes): copy; [nbytes, +zero_tail): 0 */
    "  add.u64 %rd16, %rd4, %rd5;\n"
    "  add.u64 %rd11, %rd15, %rd6;\n"
    "L_T:\n"
    "  setp.ge.u64 %p1, %rd11, %rd16;\n"
    "  @%p1 bra L_END;\n"
    "  setp.lt.u64 %p2, %rd11, %rd4;\n"
    "  mov.u16 %h0, 0;\n"
    "  add.u64 %rd13, %rd3, %rd11;\n"
    "  @%p2 ld.global.nc.u8 %h0, [%rd13];\n"
    "  add.u64 %rd14, %rd2, %rd11;\n"
    "  st.global.u8 [%rd14], %h0;\n"
    "  add.u64 %rd11, %rd11, %rd7;\n"
    "  bra.uni L_T;\n"
    "L_END:\n"
    "  ret;\n"
    "}\n";

/* Lazily created per-process pack state (one daemon process = one session). The descriptor table
 * lives in one fixed device buffer (2 x RT_NCCL_MULTI_MAX descriptors = 32 KiB) staged from one
 * pinned host buffer, so nothing grows or leaks across calls. Reuse is guarded by an event recorded
 * on the session stream after the last kernel that reads the table: a call that finds it still
 * pending (an earlier call's wait failed while its kernels were queued) takes the D2D-copy path
 * instead of overwriting a table a queued kernel may still read. */
typedef struct {
    bool tried;       /* lazy init attempted */
    bool usable;      /* module, function, buffers and event ready */
    bool unsafe;      /* completion of the last table use cannot be proven: never reuse it */
    bool ev_pending;  /* ev recorded after the last table use, not yet observed complete */
    bool host_pinned;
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

static RtNcclPackState g_nccl_pack;

static inline size_t rt_nccl_pack_round(size_t nbytes) {
    return (nbytes + (RT_NCCL_PACK_ALIGN - 1u)) & ~(size_t)(RT_NCCL_PACK_ALIGN - 1u);
}

/* Releases the pack state. idle == false (a queued kernel may still read the table) or stuck
 * capture skips driver frees on purpose; pageable host memory is still freed cleanly. */
static void rt_nccl_pack_release(RtState *st, bool idle) {
    RtNcclPackState *pk = &g_nccl_pack;
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    bool can_cu = idle && st && st->is_cuda && st->cu.loaded && !st->poisoned && !cap_blocked;
    if (can_cu) {
        if (pk->dev_desc && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(pk->dev_desc);
        if (pk->host_desc) {
            if (pk->host_pinned && pk->cuMemFreeHost) (void)pk->cuMemFreeHost(pk->host_desc);
            else if (!pk->host_pinned) free(pk->host_desc);
        }
        if (pk->ev && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(pk->ev);
        if (pk->up_stream && st->cu.cuStreamDestroy_v2) (void)st->cu.cuStreamDestroy_v2(pk->up_stream);
        if (pk->mod && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(pk->mod);
    } else {
        if (pk->host_desc) {
            if (!pk->host_pinned) free(pk->host_desc); /* pageable H2D copies are staged before the call returns */
            else if (cap_blocked) (void)rt_cublas_defer_stuck_handle(pk->host_desc);
        }
        if (pk->mod && cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)pk->mod);
    }
    memset(pk, 0, sizeof(*pk));
}

/* One-time init of the pack module, descriptor buffers and guard event. Returns true when the
 * single-launch path may be used for this call (initialized and the table is idle). */
static void rt_nccl_pack_init(RtState *st) {
    RtNcclPackState *pk = &g_nccl_pack;
    if (pk->tried) return;
    {
        pk->tried = true;
        pk->owner = st;
        pk->owner_ctx = st->cu.ctx;
        const char *env = getenv("ALIEN_ML_MULTI_PACK_KERNEL");
        if (env && strcmp(env, "0") == 0) return;
        if (!st->cu.dl_handle || !st->cu.cuModuleLoadDataEx || !st->cu.cuModuleGetFunction ||
            !st->cu.cuLaunchKernel || !st->cu.cuMemcpyHtoDAsync_v2 || !st->cu.cuEventCreate ||
            !st->cu.cuEventRecord || !st->cu.cuMemAlloc_v2)
            return;
        void *sym = dlsym(st->cu.dl_handle, "cuEventQuery");
        if (sym) memcpy(&pk->cuEventQuery, &sym, sizeof(sym));
        sym = dlsym(st->cu.dl_handle, "cuMemHostAlloc");
        if (sym) memcpy(&pk->cuMemHostAlloc, &sym, sizeof(sym));
        sym = dlsym(st->cu.dl_handle, "cuMemFreeHost");
        if (sym) memcpy(&pk->cuMemFreeHost, &sym, sizeof(sym));
        if (!pk->cuEventQuery) return;
        bool ok = st->cu.cuModuleLoadDataEx(&pk->mod, RT_NCCL_MULTI_COPY_PTX, 0, NULL, NULL) == CUDA_SUCCESS && pk->mod;
        ok = ok && st->cu.cuModuleGetFunction(&pk->fn, pk->mod, "alien_multi_copy") == CUDA_SUCCESS && pk->fn;
        if (ok) {
            void *hp = NULL;
            if (pk->cuMemHostAlloc && pk->cuMemFreeHost &&
                pk->cuMemHostAlloc(&hp, RT_NCCL_PACK_TABLE_BYTES, 0) == CUDA_SUCCESS && hp) {
                pk->host_pinned = true;
            } else {
                hp = malloc(RT_NCCL_PACK_TABLE_BYTES);
            }
            pk->host_desc = (uint64_t *)hp;
            ok = hp != NULL;
        }
        ok = ok && st->cu.cuMemAlloc_v2(&pk->dev_desc, RT_NCCL_PACK_TABLE_BYTES) == CUDA_SUCCESS && pk->dev_desc;
        ok = ok && (st->cu.cuEventCreate(&pk->ev, 0x2u /* CU_EVENT_DISABLE_TIMING */) == CUDA_SUCCESS ||
                    st->cu.cuEventCreate(&pk->ev, 0u) == CUDA_SUCCESS) && pk->ev;
        if (!ok) {
            rt_nccl_pack_release(st, true);
            pk->tried = true; /* keep the D2D-copy path for the rest of the session */
            pk->owner = st;
            pk->owner_ctx = st->cu.ctx;
            return;
        }
        pk->usable = true;
    }
}

static bool rt_nccl_pack_ensure(RtState *st) {
    RtNcclPackState *pk = &g_nccl_pack;
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_mock || st->cu.is_capturing) return false;
    rt_nccl_pack_init(st);
    if (!pk->usable || pk->unsafe) return false;
    if ((pk->owner && pk->owner != st) || (pk->owner_ctx && pk->owner_ctx != st->cu.ctx)) return false;
    if (pk->ev_pending) {
        CUresult q = pk->cuEventQuery(pk->ev);
        if (q != CUDA_SUCCESS) {
            if (q != RT_CUDA_ERROR_NOT_READY) pk->unsafe = true;
            return false;
        }
        pk->ev_pending = false;
    }
    return true;
}

/* Launches alien_multi_copy over nd descriptors at device address table. */
static bool rt_nccl_pack_launch(RtState *st, CUdeviceptr table, unsigned int nd, unsigned int gx, CUstream stream) {
    void *params[1] = { &table };
    return st->cu.cuLaunchKernel(g_nccl_pack.fn, gx, nd, 1u, RT_NCCL_PACK_THREADS, 1u, 1u, 0u, stream, params, NULL) ==
           CUDA_SUCCESS;
}

/* C4: true when the pack kernel can be captured (module loaded; initialized here under relaxed capture mode if
 * no eager multi ran yet). The shared descriptor table is not used by graphs, so its guard does not apply. */
static bool rt_nccl_pack_capture_ready(RtState *st) {
    RtNcclPackState *pk = &g_nccl_pack;
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_mock) return false;
    if (!pk->tried) {
        CUstreamCaptureMode mode = CU_STREAM_CAPTURE_MODE_RELAXED;
        bool relaxed = st->cu.cuThreadExchangeStreamCaptureMode &&
                       st->cu.cuThreadExchangeStreamCaptureMode(&mode) == CUDA_SUCCESS;
        rt_nccl_pack_init(st);
        if (relaxed) (void)st->cu.cuThreadExchangeStreamCaptureMode(&mode);
    }
    return pk->usable && pk->fn &&
           (!pk->owner || pk->owner == st) && (!pk->owner_ctx || pk->owner_ctx == st->cu.ctx);
}

/* C4 CGRAPH_BEGIN pre-hook (alien_ml_rt.c, before the capture starts): loads the pack module outside capture, so a
 * captured DIST_ALLREDUCE_MULTI normally needs no module load under relaxed capture mode (review LOW-2). */
static inline void rt_nccl_pack_prepare_capture(RtState *st) {
    if (st && st->is_cuda && st->cu.loaded && !st->cu.is_mock && !st->cu.is_capturing) rt_nccl_pack_init(st);
}

/* C4: writes nbytes of host table to device dst at capture time through the private non-blocking upload stream
 * (relaxed capture mode; bounded 10 s poll: a local copy that depends on no peer). Returns 1 = written, 0 = the
 * copy was never enqueued, -1 = enqueued but not proven complete (dst must then be leaked, never reused). */
static int rt_nccl_pack_upload_cap(RtState *st, CUdeviceptr dst, const void *host, size_t nbytes) {
    RtNcclPackState *pk = &g_nccl_pack;
    if ((pk->owner && pk->owner != st) || (pk->owner_ctx && pk->owner_ctx != st->cu.ctx)) return 0;
    rt_nccl_p2p_resolve(st);
    if (!st->cu.cuStreamCreate || !st->cu.cuMemcpyHtoDAsync_v2 || !g_nccl_p2p.cuStreamQuery) return 0;
    CUstreamCaptureMode mode = CU_STREAM_CAPTURE_MODE_RELAXED;
    bool relaxed = st->cu.cuThreadExchangeStreamCaptureMode &&
                   st->cu.cuThreadExchangeStreamCaptureMode(&mode) == CUDA_SUCCESS;
    int rc = 0;
    if (!pk->up_stream && st->cu.cuStreamCreate(&pk->up_stream, 1u /* CU_STREAM_NON_BLOCKING */) != CUDA_SUCCESS) {
        pk->up_stream = NULL;
    }
    if (pk->up_stream && st->cu.cuMemcpyHtoDAsync_v2(dst, host, nbytes, pk->up_stream) == CUDA_SUCCESS) {
        rc = -1;
        int64_t dl = dist_now_ms() + 10000;
        CUresult q = RT_CUDA_ERROR_NOT_READY;
        while ((q = g_nccl_p2p.cuStreamQuery(pk->up_stream)) == RT_CUDA_ERROR_NOT_READY && dist_now_ms() < dl) {
            struct timespec sl = { 0, 20000L };
            nanosleep(&sl, NULL);
        }
        if (q == CUDA_SUCCESS) rc = 1;
    }
    if (relaxed) (void)st->cu.cuThreadExchangeStreamCaptureMode(&mode);
    return rc;
}

/* C4: DIST_ALLREDUCE_MULTI inside CUDA Graph capture (see the header comment). ins / outs / layout were validated by
 * rt_nccl_allreduce_multi exactly as for the eager call; dg / pg come from rt_dg_capture_prologue. */
static bool rt_nccl_multi_capture(RtState *st, RtDistGraph *dg, RtDistGroup *pg, int pg_id, int64_t seq, int red_op,
                                  int n, RtSlot *const *ins, RtSlot *const *outs, RtDtype dt, ncclDataType_t ndt,
                                  int64_t flat_numel, size_t pad_bytes, int32_t meta3,
                                  char *errcode, char *errbuf, size_t errsz) {
    if (!ins[0]->is_cuda) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "graph-captured DIST_ALLREDUCE_MULTI needs CUDA tensors");
        return false;
    }
    int gid = st->cu.capturing_gid;
    unsigned int nd = 0;
    size_t max_bytes = 0;
    for (int i = 0; i < n; ++i) {
        nd += ins[i]->nbytes > 0 ? 1u : 0u;
        if (ins[i]->nbytes > max_bytes) max_bytes = ins[i]->nbytes;
    }
    bool use_kernel = nd > 0 && rt_nccl_pack_capture_ready(st);
    size_t table_bytes = use_kernel ? (size_t)2 * nd * RT_NCCL_PACK_DESC_WORDS * sizeof(uint64_t) : 0;
    size_t table_round = (table_bytes + 255u) & ~(size_t)255u;
    size_t block = table_round + pad_bytes;
    /* A FRESH allocation, never a cu_pool block: a block freed earlier in this capture is reusable within it only
     * for data written in stream order by graph nodes, and the descriptor table is written once at capture time (a
     * captured writer of a pooled block would clobber it on every replay; review HIGH-1). The size is rounded to a
     * pool size class so the block can be pooled once the graph is gone. */
    CUdeviceptr base = 0;
    size_t block_alloc = block > 0 ? rt_cuda_align_alloc(block) : 0;
    if (block > 0 && (rt_cuda_mem_alloc_cap_safe(st, &base, block_alloc) != CUDA_SUCCESS || !base)) {
        strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
        snprintf(errbuf, errsz, "graph-owned DIST_ALLREDUCE_MULTI staging (%zu bytes) allocation failed", block);
        return false;
    }
    CUdeviceptr fbase = base + (CUdeviceptr)table_round;
    unsigned int gx = 1u;
    if (use_kernel) {
        uint64_t *tab = (uint64_t *)calloc(table_bytes / sizeof(uint64_t), sizeof(uint64_t));
        int up = 0;
        if (tab) {
            uint64_t *pack_d = tab, *unpack_d = tab + (size_t)nd * RT_NCCL_PACK_DESC_WORDS;
            size_t off = 0;
            unsigned int k = 0;
            for (int i = 0; i < n; ++i) {
                size_t nb = ins[i]->nbytes, pb = rt_nccl_pack_round(nb);
                if (nb == 0) continue;
                uint64_t fptr = (uint64_t)(fbase + (CUdeviceptr)off);
                uint64_t *pd = pack_d + (size_t)k * RT_NCCL_PACK_DESC_WORDS;
                uint64_t *ud = unpack_d + (size_t)k * RT_NCCL_PACK_DESC_WORDS;
                pd[0] = fptr; pd[1] = (uint64_t)ins[i]->dev_ptr; pd[2] = (uint64_t)nb; pd[3] = (uint64_t)(pb - nb);
                ud[0] = (uint64_t)outs[i]->dev_ptr; ud[1] = fptr; ud[2] = (uint64_t)nb; ud[3] = 0;
                off += pb;
                k++;
            }
            up = rt_nccl_pack_upload_cap(st, base, tab, table_bytes);
            free(tab);
        }
        if (up != 1) {
            /* Enqueued but unproven: leak the block (a later allocation must never alias a pending copy). */
            if (up == 0) {
                (void)rt_cgraph_pin(st, gid, base, block_alloc);
            }
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "uploading the graph-owned DIST_ALLREDUCE_MULTI descriptor table failed");
            return false;
        }
        size_t per_block = (size_t)RT_NCCL_PACK_THREADS * RT_NCCL_PACK_ALIGN;
        size_t g = (max_bytes + per_block - 1u) / per_block;
        size_t g_cap = RT_NCCL_PACK_MAX_BLOCKS / nd;
        if (g > g_cap) g = g_cap;
        if (g < 1u) g = 1u;
        gx = (unsigned int)g;
    }
    /* Owned by the graph from here on: released (cu_pool / cuMemFree) only when the graph is discarded, i.e. never
     * while its exec exists; on OOM of the pin list the block stays leaked, never aliased. */
    if (block > 0) {
        (void)rt_cgraph_pin(st, gid, base, block_alloc);
    }
    CUevent pre = NULL, post = NULL;
    if (!rt_dg_new_marks(st, dg, &pre, &post)) {
        strcpy(errcode, "ERR_OOM");
        snprintf(errbuf, errsz, "could not create the replay marks of a graph-captured collective");
        return false;
    }
    CUstream s = st->cu.stream;
    uint8_t *fptr = (uint8_t *)(uintptr_t)fbase;
    bool ok = rt_dg_mark(pre, s);
    if (ok && use_kernel) {
        ok = rt_nccl_pack_launch(st, base, nd, gx, s);
    } else if (ok) {
        size_t off = 0;
        for (int i = 0; i < n && ok; ++i) {
            ok = rt_nccl_multi_copy(st, true, fptr + off, rt_p2p_slot_ptr(ins[i]), ins[i]->nbytes, s);
            off += rt_nccl_pack_round(ins[i]->nbytes);
        }
    }
    int kind = ok ? 0 : -1;
    if (ok && flat_numel > 0) kind = rt_dg_enqueue_allreduce(st, pg, fptr, fptr, (size_t)flat_numel, ndt, (int)dt, red_op, s);
    ok = kind >= 0;
    if (ok && use_kernel) {
        ok = rt_nccl_pack_launch(st, base + (CUdeviceptr)(table_bytes / 2u), nd, gx, s);
    } else if (ok) {
        size_t off = 0;
        for (int i = 0; i < n && ok; ++i) {
            ok = rt_nccl_multi_copy(st, true, rt_p2p_slot_ptr(outs[i]), fptr + off, ins[i]->nbytes, s);
            off += rt_nccl_pack_round(ins[i]->nbytes);
        }
    }
    ok = ok && rt_dg_mark(post, s);
    if (!ok) {
        /* Nothing ran (capture only): the group stays healthy; the block goes with the discarded graph. */
        strcpy(errcode, "ERR_DIST_NCCL");
        snprintf(errbuf, errsz, "enqueueing the fused multi all-reduce into the CUDA Graph capture failed");
        return false;
    }
    uint64_t sh = 1469598103934665603ULL;
    for (int i = 0; i < n; ++i) {
        int64_t v = ins[i]->numel;
        sh = rt_fx_fnv(&v, sizeof(v), sh);
    }
    RtDgRec rec;
    memset(&rec, 0, sizeof(rec));
    rec.pg = pg_id; rec.op = 8; rec.seq = seq; rec.numel = flat_numel; rec.dtype = (int32_t)dt;
    rec.meta = meta3; rec.kind = rt_dg_rec_kind(dg, pg_id, kind); rec.n = n; rec.aux = sh;
    rt_dg_capture_commit(dg, pg_id, &rec);
    return true;
}

/* Session teardown hook (alien_ml_rt.c rt_cleanup_all, before rt_cuda_shutdown): waits (bounded)
 * for the last table use, then frees the module, buffers and event. */
static void rt_nccl_opt_shutdown(RtState *st) {
    RtNcclPackState *pk = &g_nccl_pack;
    if (pk->owner && pk->owner != st) return;
    bool idle = !pk->unsafe && st && st->is_cuda && st->cu.loaded && !st->poisoned &&
                !st->cu.is_capturing && !st->cu.capture_stuck;
    if (idle && pk->ev_pending && pk->cuEventQuery) {
        int64_t dl = dist_now_ms() + 10000;
        CUresult q = RT_CUDA_ERROR_NOT_READY;
        while ((q = pk->cuEventQuery(pk->ev)) == RT_CUDA_ERROR_NOT_READY && dist_now_ms() < dl) {
            struct timespec sl = { 0, 100000L };
            nanosleep(&sl, NULL);
        }
        idle = q == CUDA_SUCCESS;
    }
    rt_nccl_pack_release(st, idle);
}

/* Fused multi-tensor all-reduce (see the header comment). out_hs == NULL reduces in place. */
static bool rt_nccl_allreduce_multi(RtState *st, int pg_id, int64_t seq, const char *op_str, int n,
                                    const uint64_t *in_hs, const uint64_t *out_hs,
                                    char *errcode, char *errbuf, size_t errsz) {
    /* C4: inside CUDA Graph capture the same validation runs, then rt_nccl_multi_capture records it. */
    bool cap = st && st->is_cuda && st->cu.is_capturing;
    RtDistGraph *dg = NULL;
    RtDistGroup *pg = cap ? rt_dg_capture_prologue(st, pg_id, "DIST_ALLREDUCE_MULTI", &dg, errcode, errbuf, errsz)
                          : rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    if (!pg->is_nccl || !pg->nccl_comm) {
        strcpy(errcode, "ERR_UNSUPPORTED");
        snprintf(errbuf, errsz, "DIST_ALLREDUCE_MULTI requires a live nccl process group");
        return false;
    }
    int red_op = -1;
    ncclRedOp_t nop = ncclSum;
    if (strcmp(op_str, "sum") == 0) { red_op = 0; nop = ncclSum; }
    else if (strcmp(op_str, "mean") == 0) { red_op = 1; nop = ncclAvg; }
    else if (strcmp(op_str, "max") == 0) { red_op = 2; nop = ncclMax; }
    else {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "unsupported allreduce op: %s", op_str);
        return false;
    }
    if (n < 1 || n > RT_NCCL_MULTI_MAX) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "tensor count %d out of range 1..%d", n, RT_NCCL_MULTI_MAX);
        return false;
    }
    RtDispatchScratch *ds = rt_disp_ensure_scratch(st);
    if (!ds) {
        strcpy(errcode, "ERR_OOM");
        snprintf(errbuf, errsz, "DIST_ALLREDUCE_MULTI scratch allocation failed");
        return false;
    }
    RtSlot **ins = ds->nccl_ins;
    RtSlot **outs = ds->nccl_outs;
    int64_t total = 0;
    for (int i = 0; i < n; ++i) {
        ins[i] = rt_lookup_handle(st, in_hs[i]);
        outs[i] = out_hs ? rt_lookup_handle(st, out_hs[i]) : ins[i];
        if (!ins[i] || !outs[i]) {
            strcpy(errcode, "ERR_STALE_HANDLE");
            snprintf(errbuf, errsz, "stale handle at multi index %d", i);
            return false;
        }
        if (ins[i]->dtype != ins[0]->dtype || outs[i]->dtype != ins[0]->dtype || outs[i]->numel != ins[i]->numel ||
            ins[i]->is_cuda != ins[0]->is_cuda || outs[i]->is_cuda != ins[0]->is_cuda) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "multi index %d: every input/output must share one dtype, device and numel pairing", i);
            return false;
        }
        if (__builtin_add_overflow(total, ins[i]->numel, &total)) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "total numel overflow");
            return false;
        }
    }
    /* Distinct destinations: two results written to one tensor would race on unpack. */
    for (int i = 0; i < n; ++i) {
        for (int j = i + 1; j < n; ++j) {
            if (outs[i] == outs[j]) {
                strcpy(errcode, "ERR_INVALID_ARG");
                snprintf(errbuf, errsz, "multi destinations %d and %d alias the same tensor", i, j);
                return false;
            }
        }
    }
    RtDtype dt = ins[0]->dtype;
    ncclDataType_t ndt;
    if (!rt_dtype_to_nccl(dt, &ndt)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "unsupported NCCL dtype");
        return false;
    }
    size_t es = rt_dtype_size(dt);
    if (es == 0 || RT_NCCL_PACK_ALIGN % es != 0) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "unsupported element size %zu", es);
        return false;
    }
    /* Flat layout: tensor i at a 16-byte aligned offset (a pure function of the sizes, so every rank
     * agrees). total is the user numel; flat_numel includes the padding. */
    size_t pad_bytes = 0;
    for (int i = 0; i < n; ++i) {
        if (__builtin_add_overflow(pad_bytes, rt_nccl_pack_round(ins[i]->nbytes), &pad_bytes) ||
            pad_bytes > RT_MAX_SLOT_BYTES) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "fused buffer too large");
            return false;
        }
    }
    int64_t flat_numel = (int64_t)(pad_bytes / es);
    if (cap) {
        int32_t cmeta3 = (int32_t)(((uint32_t)rt_nccl_multi_sizes_hash(ins, n) << 2) | (uint32_t)red_op);
        return rt_nccl_multi_capture(st, dg, pg, pg_id, seq, red_op, n, ins, outs, dt, ndt, flat_numel, pad_bytes, cmeta3,
                                     errcode, errbuf, errsz);
    }
    bool use_kernel = ins[0]->is_cuda && rt_nccl_pack_ensure(st);
    /* The flat buffer is allocated BEFORE the preflight: an OOM here is a local rejection, which
     * dist_end_collective turns into a poisoned preflight record (every rank fails together and the
     * group stays healthy) instead of a communicator abort after peers already launched. */
    int fslot = -1;
    if (flat_numel > 0) {
        uint64_t fh = 0;
        fslot = rt_alloc_slot_ex(st, dt, flat_numel, false, &fh, errbuf, errsz);
        if (fslot < 0) {
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
            return false;
        }
    }
    int32_t meta3 = (int32_t)(((uint32_t)rt_nccl_multi_sizes_hash(ins, n) << 2) | (uint32_t)red_op);
    DistPreflight npf = { pg_id, 8, seq, flat_numel, (int32_t)dt, meta3 };
    if (!dist_nccl_preflight(st, pg, &npf, true, NULL, errcode, errbuf, errsz)) {
        if (fslot >= 0) rt_free_slot_idx(st, fslot);
        if (st->poisoned) strcpy(errcode, "ERR_SESSION_POISONED");
        return false;
    }
    if (fslot < 0) return true; /* every tensor is empty */
    RtSlot *flat = &st->slots[fslot];
    bool is_cuda = flat->is_cuda;
    uint8_t *fbase = (uint8_t *)rt_p2p_slot_ptr(flat);
    CUstream stream = (st && st->is_cuda) ? st->cu.stream : NULL;
    bool ok = true;
    if (use_kernel && is_cuda) {
        /* One H2D upload of the pack table [0, nd) and the mirrored unpack table [nd, 2 nd) (empty tensors
         * skipped), then one launch for pack and one for unpack around the single ncclAllReduce. */
        RtNcclPackState *pk = &g_nccl_pack;
        unsigned int nd = 0;
        for (int i = 0; i < n; ++i) nd += ins[i]->nbytes > 0 ? 1u : 0u;
        uint64_t *pack_d = pk->host_desc;
        uint64_t *unpack_d = pk->host_desc + (size_t)nd * RT_NCCL_PACK_DESC_WORDS;
        size_t off = 0, max_bytes = 0;
        unsigned int k = 0;
        for (int i = 0; i < n; ++i) {
            size_t nb = ins[i]->nbytes, pb = rt_nccl_pack_round(nb);
            if (nb == 0) continue;
            uint64_t fptr = (uint64_t)(uintptr_t)(fbase + off);
            uint64_t *pd = pack_d + (size_t)k * RT_NCCL_PACK_DESC_WORDS;
            uint64_t *ud = unpack_d + (size_t)k * RT_NCCL_PACK_DESC_WORDS;
            pd[0] = fptr;
            pd[1] = (uint64_t)ins[i]->dev_ptr;
            pd[2] = (uint64_t)nb;
            pd[3] = (uint64_t)(pb - nb);
            ud[0] = (uint64_t)outs[i]->dev_ptr;
            ud[1] = fptr;
            ud[2] = (uint64_t)nb;
            ud[3] = 0;
            if (nb > max_bytes) max_bytes = nb;
            off += pb;
            k++;
        }
        size_t per_block = (size_t)RT_NCCL_PACK_THREADS * RT_NCCL_PACK_ALIGN;
        size_t gx = (max_bytes + per_block - 1u) / per_block;
        size_t gx_cap = RT_NCCL_PACK_MAX_BLOCKS / nd;
        if (gx > gx_cap) gx = gx_cap;
        if (gx < 1u) gx = 1u;
        size_t table_bytes = (size_t)2 * nd * RT_NCCL_PACK_DESC_WORDS * sizeof(uint64_t);
        pk->ev_pending = true; /* the guard event below is recorded whatever happens next */
        ok = st->cu.cuMemcpyHtoDAsync_v2(pk->dev_desc, pk->host_desc, table_bytes, stream) == CUDA_SUCCESS &&
             rt_nccl_pack_launch(st, pk->dev_desc, nd, (unsigned int)gx, stream);
        if (ok) rt_nccl_mark_launch(st);
        if (ok && g_nccl.ncclAllReduce(fbase, fbase, (size_t)flat_numel, ndt, nop, pg->nccl_comm, stream) != ncclSuccess)
            ok = false;
        ok = ok && rt_nccl_pack_launch(st, pk->dev_desc + (CUdeviceptr)(table_bytes / 2u), nd, (unsigned int)gx, stream);
        if (st->cu.cuEventRecord(pk->ev, stream) != CUDA_SUCCESS) pk->unsafe = true;
    } else {
        size_t off = 0;
        for (int i = 0; i < n && ok; ++i) {
            ok = rt_nccl_multi_copy(st, is_cuda, fbase + off, rt_p2p_slot_ptr(ins[i]), ins[i]->nbytes, stream);
            off += rt_nccl_pack_round(ins[i]->nbytes);
        }
        if (ok) rt_nccl_mark_launch(st);
        if (ok && g_nccl.ncclAllReduce(fbase, fbase, (size_t)flat_numel, ndt, nop, pg->nccl_comm, stream) != ncclSuccess)
            ok = false;
        off = 0;
        for (int i = 0; i < n && ok; ++i) {
            ok = rt_nccl_multi_copy(st, is_cuda, rt_p2p_slot_ptr(outs[i]), fbase + off, ins[i]->nbytes, stream);
            off += rt_nccl_pack_round(ins[i]->nbytes);
        }
    }
    if (!ok) {
        rt_nccl_abort_comm(pg);
        CUresult sr = st->poisoned ? CUDA_SUCCESS : rt_cuda_sync(st);
        if (sr != CUDA_SUCCESS && sr != RT_CUDA_ERR_DIST_TIMEOUT) st->poisoned = true; /* bounded join: drained (R-5) */
        rt_free_slot_idx(st, fslot);
        strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL");
        snprintf(errbuf, errsz, "fused multi all-reduce launch failed");
        return false;
    }
    bool waited = dist_nccl_wait(st, pg, "fused multi all-reduce", errcode, errbuf, errsz);
    rt_free_slot_idx(st, fslot); /* stream-ordered: later users of the block queue behind the unpack */
    return waited;
}

/* Called by rt_cuda_hardening.h before cuMemFree (persist-asan C4 M-3): cuMemFree synchronizes the context, so a
 * comm-lane collective whose peer never posts would block it forever. Drains every busy comm lane with the bounded
 * per-lane wait (rt_streams_drain_comm, persist-dist C3: only groups whose ops outlived their timeout are aborted, and
 * the abort is latched for the next comm sync, C4 R1). The latch (g_rt_comm_abort_owner) and g_rt_join_expired live
 * in rt_cuda_streams.h. Returns false when the session is poisoned or the comm streams are wedged. */
static int rt_nccl_opt_report_drain_abort(RtState *st, const char *verb, char **toks, int ntoks,
                                          char *errcode, char *errbuf, size_t errsz) {
    (void)st; (void)verb; (void)toks; (void)ntoks; (void)errcode; (void)errbuf; (void)errsz;
    return 0;
}

/* Verb dispatch for this header; returns 1 handled-OK, -1 handled-error, 0 not ours. */
RT_NOINLINE static int rt_nccl_opt_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                    char *payload, size_t payload_sz,
                                    char *errcode, char *errbuf, size_t errsz) {
    int ar = rt_nccl_opt_report_drain_abort(st, verb, toks, ntoks, errcode, errbuf, errsz);
    if (ar) return ar;
    if (strcmp(verb, "DIST_ALLREDUCE_MULTI") != 0) return 0;
    payload[0] = '\0';
    int pg_id = 0, n = 0;
    int64_t seq = 0;
    if ((ntoks != 8 && ntoks != 9) || !rt_parse_int(toks[3], &pg_id) || !rt_parse_i64(toks[4], &seq) ||
        !rt_parse_int(toks[6], &n)) {
        strcpy(errcode, "ERR_PARSE");
        snprintf(errbuf, errsz, "DIST_ALLREDUCE_MULTI expects pg seq op n in_csv [out_csv]");
        return -1;
    }
    if (n < 1 || n > RT_NCCL_MULTI_MAX) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "tensor count %d out of range 1..%d", n, RT_NCCL_MULTI_MAX);
        return -1;
    }
    RtDispatchScratch *ds = rt_disp_ensure_scratch(st);
    if (!ds) {
        strcpy(errcode, "ERR_OOM");
        snprintf(errbuf, errsz, "DIST_ALLREDUCE_MULTI scratch allocation failed");
        return -1;
    }
    uint64_t *in_hs = ds->nccl_in_hs;
    uint64_t *out_hs = ds->nccl_out_hs;
    if (!rt_streams_parse_handle_list(toks, ntoks, 7, n, true, in_hs, errcode, errbuf, errsz)) return -1;
    if (ntoks == 9 && !rt_streams_parse_handle_list(toks, ntoks, 8, n, true, out_hs, errcode, errbuf, errsz)) return -1;
    dist_begin_collective();
    bool ok = rt_nccl_allreduce_multi(st, pg_id, seq, toks[5], n, in_hs, ntoks == 9 ? out_hs : NULL,
                                      errcode, errbuf, errsz);
    if (!dist_end_collective(st, ok, pg_id, seq)) return -1;
    snprintf(payload, payload_sz, "%d", n);
    return 1;
}

#endif
