#ifndef ALIEN_ML_RT_CUDA_KV_XFER_H
#define ALIEN_ML_RT_CUDA_KV_XFER_H

/* rt_cuda_kv_xfer.h -- Disaggregated Prefill/Decode (PD) GPU-to-GPU KV-Cache Transfer
 * and Layer-Pipelined Async Prefill Migration for the TP=4 Llama-3 engine.
 *
 * Features:
 *   - 4-lane parallel shard-local GPU-to-GPU KV transfer over NCCL P2P sub-communicators
 *     (rank r -> rank r+4, zero cross-shard shuffle).
 *   - Zero-spill PTX 7.1 (sm_80 & sm_90, 0 stack, 64-bit addressing, 128-bit vectorized)
 *     multi-segment pack/unpack plus on-the-fly BF16 <-> OCP FP8-E4M3FN wire compression.
 *   - Dedicated non-blocking high-priority CUDA stream (kv_stream) with bounded waits and
 *     per-communicator abort isolation so a lane fault never corrupts prefill/decode groups.
 *   - Transfer modes:
 *       1. Bulk packed (LLAMA3_KV_SEND / LLAMA3_KV_RECV, mode=bulk | bulk_fp8)
 *       2. Layer-by-layer quad-buffered (mode=layer)
 *       3. Non-blocking async background receive (LLAMA3_KV_RECV_ASYNC / POLL / COMMIT)
 *       4. Layer-pipelined async prefill+transfer (LLAMA3_KV_PREFILL_PIPE / LLAMA3_KV_RECV_PIPE):
 *          overlaps layer L's KV migration on kv_stream with layer L's FFN + layer L+1's
 *          Attention on the compute stream, using the exact same One-Shot/Two-Shot/NCCL
 *          reductions as the whole-step graph for 100% bit-exact token parity.
 */

#include "rt_cuda_llama3_tp4.h"
#ifndef ALIEN_ML_HAVE_CUDA_KV_LEAVES
#error "ext/ml/rt_cuda_kv_xfer.h requires -DALIEN_ML_HAVE_CUDA_KV_LEAVES + rt_cuda_kv_leaves.o"
#endif

#define RT_KVX_HDR_MAGIC  0x4B565831u /* "KVX1" */
#define RT_KVX_FTR_MAGIC  0x4B564631u /* "KVF1" */
#define RT_KVX_PIPE_DEPTH 4
#define RT_KVX_MAX_SEGS   (LLAMA3_MAX_LAYERS * 4)

typedef struct {
    uint32_t magic, layers, n_blocks, n_tokens, first_tok, wire_kv, hkv_local, dh;
} RtKvXferHdr;

typedef struct {
    uint32_t magic, first_tok, n_tokens, flags;
} RtKvXferFtr;

typedef struct {
    uint64_t seq_kv_off, seq_sc_off, layer_kv_bytes, layer_sc_bytes, layer_total_bytes, payload_bytes, pipe_bytes;
} RtKvxGeomOut;

typedef struct {
    uint64_t keys, values, kscale, vscale;
} RtKvxLayerPtrs;

typedef struct {
    int64_t nsegs;
    uint64_t meta_off;
    int64_t tiles, nrows, threads;
} RtKvxLaunchOut;

typedef struct {
    int64_t b_rows, n_tokens, n_blocks, fp;
} RtKvxPipeOut;

#define KVX_F(T, f, o) (offsetof(T, f) == (o))
_Static_assert(RT_KVX_HDR_MAGIC == 1263949873u && RT_KVX_FTR_MAGIC == 1263945265u && RT_KVX_PIPE_DEPTH == 4 &&
                   RT_KVX_MAX_SEGS == 320 && LLAMA3_MAX_LAYERS == 80 && LLAMA3_MAX_BATCH == 64 && L3T_MAX_SPEC == 64 &&
                   RT_PA_BLOCK == 16 && L3T_KV_BF16 == 0 && L3T_KV_INT8 == 1 && L3T_KV_FP8 == 2 &&
                   RT_MAX_DIST_GROUPS == 16 && RT_DIST_MAX_WORLD == 256,
               "W9B KVX constants pin");
_Static_assert(sizeof(RtKvXferHdr) == 32 && KVX_F(RtKvXferHdr, magic, 0) && KVX_F(RtKvXferHdr, layers, 4) &&
                   KVX_F(RtKvXferHdr, n_blocks, 8) && KVX_F(RtKvXferHdr, n_tokens, 12) &&
                   KVX_F(RtKvXferHdr, first_tok, 16) && KVX_F(RtKvXferHdr, wire_kv, 20) &&
                   KVX_F(RtKvXferHdr, hkv_local, 24) && KVX_F(RtKvXferHdr, dh, 28) && sizeof(RtKvXferFtr) == 16 &&
                   KVX_F(RtKvXferFtr, magic, 0) && KVX_F(RtKvXferFtr, first_tok, 4) &&
                   KVX_F(RtKvXferFtr, n_tokens, 8) && KVX_F(RtKvXferFtr, flags, 12),
               "W9B KVX wire ABI pin");
_Static_assert(sizeof(RtKvxGeomOut) == 56 && KVX_F(RtKvxGeomOut, seq_kv_off, 0) && KVX_F(RtKvxGeomOut, seq_sc_off, 8) &&
                   KVX_F(RtKvxGeomOut, layer_kv_bytes, 16) && KVX_F(RtKvxGeomOut, layer_sc_bytes, 24) &&
                   KVX_F(RtKvxGeomOut, layer_total_bytes, 32) && KVX_F(RtKvxGeomOut, payload_bytes, 40) &&
                   KVX_F(RtKvxGeomOut, pipe_bytes, 48) && sizeof(RtKvxLayerPtrs) == 32 &&
                   KVX_F(RtKvxLayerPtrs, keys, 0) && KVX_F(RtKvxLayerPtrs, values, 8) &&
                   KVX_F(RtKvxLayerPtrs, kscale, 16) && KVX_F(RtKvxLayerPtrs, vscale, 24),
               "W9B KVX Geom/LayerPtrs ABI pin");
_Static_assert(sizeof(RtKvxLaunchOut) == 40 && KVX_F(RtKvxLaunchOut, nsegs, 0) && KVX_F(RtKvxLaunchOut, meta_off, 8) &&
                   KVX_F(RtKvxLaunchOut, tiles, 16) && KVX_F(RtKvxLaunchOut, nrows, 24) &&
                   KVX_F(RtKvxLaunchOut, threads, 32) && sizeof(RtKvxPipeOut) == 32 && KVX_F(RtKvxPipeOut, b_rows, 0) &&
                   KVX_F(RtKvxPipeOut, n_tokens, 8) && KVX_F(RtKvxPipeOut, n_blocks, 16) && KVX_F(RtKvxPipeOut, fp, 24),
               "W9B KVX Launch/Pipe ABI pin");
#undef KVX_F

extern int64_t kv_as_kvx_stage_align(int64_t);
extern int64_t kv_as_kvx_parse_timeout(int64_t, const uint8_t *, int64_t);
extern int64_t kv_as_kvx_check_peer(int64_t, int64_t, int64_t);
extern int64_t kv_as_kvx_geom(const uint8_t *, int64_t, const uint8_t *, int64_t, uint8_t *, int64_t);
extern int64_t kv_as_kvx_build_tables(const uint8_t *, int64_t, const uint8_t *, int64_t, uint8_t *, int64_t,
                                      uint8_t *, int64_t, uint8_t *, int64_t);
extern int64_t kv_as_kvx_launch_plan(const uint8_t *, int64_t, uint8_t *, int64_t);
extern int64_t kv_as_kvx_check_hdr(const uint8_t *, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t,
                                   int64_t, int64_t);
extern int64_t kv_as_kvx_check_ftr(const uint8_t *, int64_t, int64_t, int64_t);
extern int64_t kv_as_kvx_make_hdr(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t kv_as_kvx_make_ftr(int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t kv_as_kvx_apply_step_plan(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t kv_as_kvx_mode_plan(const uint8_t *, int64_t, int64_t, int64_t);
extern int64_t kv_as_kvx_pipe_plan(const uint8_t *, int64_t, const uint8_t *, int64_t, uint8_t *, int64_t);
extern int64_t kv_as_kvx_classify_verb(const uint8_t *, int64_t, int64_t);

/* -------------------------------------------------------------------------
 * Pure-Alien PTX 7.1 overlay (rt_cuda_kv_xfer_ptx.h) emitted at build time
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_kv_xfer.aln;
 * 3 entry kernels, PTX 7.1 sm_80, 0 .local).
 * ------------------------------------------------------------------------- */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_kv_xfer_ptx.h"
#endif

/* -------------------------------------------------------------------------
 * Persistent KV Transfer Runtime State
 * ------------------------------------------------------------------------- */

typedef struct {
    bool ready;
    CUcontext ctx;
    CUmodule mod;
    CUfunction fn_copy_segs;
    CUfunction fn_bf16_to_fp8;
    CUfunction fn_fp8_to_bf16;
    CUresult (*cuStreamCreateWithPriority)(CUstream *, unsigned int, int);
    CUresult (*cuCtxGetStreamPriorityRange)(int *, int *);
    CUresult (*cuStreamWaitEvent)(CUstream, CUevent, unsigned int);
    CUstream kv_stream;
    CUevent layer_ev[LLAMA3_MAX_LAYERS];
    CUevent slot_ev[RT_KVX_PIPE_DEPTH];
    CUevent async_done_ev;
    CUdeviceptr stage_buf;
    size_t stage_cap;
    CUdeviceptr dev_ptrs;
    CUdeviceptr dev_offs;
    CUdeviceptr dev_lens;
    CUdeviceptr dev_hdr;
    RtKvXferHdr host_hdr;
    RtKvXferFtr host_ftr;
    /* Async background bulk receive state */
    bool async_pending;
    int async_pg;
    int async_peer;
    int async_nblocks;
    int async_wire_kv;
    uint64_t async_bytes;
    uint64_t async_start_us;
    /* Telemetry counters */
    uint64_t xfer_count;
    uint64_t total_bytes;
    const RtState *owner;
} RtKvXferState;

static RtKvXferState g_kvx;

static void rt_kvx_release_staging(RtState *st) {
    if (!st || !st->is_cuda || !st->cu.loaded) return;
    if (g_kvx.owner && g_kvx.owner != st) return;
    if (g_kvx.kv_stream && g_kvx.async_pending) {
        if (!st->poisoned) (void)st->cu.cuStreamSynchronize(g_kvx.kv_stream);
        g_kvx.async_pending = false;
    }
    if (g_kvx.stage_buf && !st->poisoned) {
        (void)st->cu.cuMemFree_v2(g_kvx.stage_buf);
        g_kvx.stage_buf = 0;
        g_kvx.stage_cap = 0;
    }
}

static void rt_kvx_cleanup(RtState *st) {
    if (!g_kvx.ready && !g_kvx.mod && !g_kvx.stage_buf && !g_kvx.kv_stream) return;
    if (g_kvx.owner && g_kvx.owner != st) return;
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    if (st && st->is_cuda && st->cu.loaded && !st->poisoned && !cap_blocked) {
        if (g_kvx.kv_stream) (void)st->cu.cuStreamSynchronize(g_kvx.kv_stream);
        rt_kvx_release_staging(st);
        if (g_kvx.dev_ptrs) (void)st->cu.cuMemFree_v2(g_kvx.dev_ptrs);
        if (g_kvx.dev_offs) (void)st->cu.cuMemFree_v2(g_kvx.dev_offs);
        if (g_kvx.dev_lens) (void)st->cu.cuMemFree_v2(g_kvx.dev_lens);
        if (g_kvx.dev_hdr)  (void)st->cu.cuMemFree_v2(g_kvx.dev_hdr);
        for (int i = 0; i < LLAMA3_MAX_LAYERS; ++i)
            if (g_kvx.layer_ev[i]) (void)st->cu.cuEventDestroy_v2(g_kvx.layer_ev[i]);
        for (int i = 0; i < RT_KVX_PIPE_DEPTH; ++i)
            if (g_kvx.slot_ev[i]) (void)st->cu.cuEventDestroy_v2(g_kvx.slot_ev[i]);
        if (g_kvx.async_done_ev) (void)st->cu.cuEventDestroy_v2(g_kvx.async_done_ev);
        if (g_kvx.kv_stream && st->cu.cuStreamDestroy_v2) (void)st->cu.cuStreamDestroy_v2(g_kvx.kv_stream);
        if (g_kvx.mod && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(g_kvx.mod);
    } else if (cap_blocked && g_kvx.mod) {
        (void)rt_cublas_defer_stuck_handle((void *)g_kvx.mod);
    }
    memset(&g_kvx, 0, sizeof(g_kvx));
}

static bool rt_kvx_fail(char *errcode, const char *code, char *errbuf, size_t errsz, const char *msg) {
    strcpy(errcode, code);
    snprintf(errbuf, errsz, "%s", msg);
    return false;
}

static bool rt_kvx_p2p(RtDistGroup *pg, CUdeviceptr ptr, size_t nbytes, int peer, CUstream stream, bool is_recv,
                       int layer, char *errcode, char *errbuf, size_t errsz, const char *msg) {
    bool ok = g_nccl_p2p.ncclGroupStart() == ncclSuccess &&
              (is_recv ? g_nccl_p2p.ncclRecv((void *)(uintptr_t)ptr, nbytes, ncclUint8, peer, pg->nccl_comm, stream)
                       : g_nccl_p2p.ncclSend((const void *)(uintptr_t)ptr, nbytes, ncclUint8, peer, pg->nccl_comm, stream)) ==
                  ncclSuccess &&
              g_nccl_p2p.ncclGroupEnd() == ncclSuccess;
    if (!ok) {
        rt_nccl_abort_comm(pg);
        strcpy(errcode, "ERR_DIST_NCCL");
        if (layer >= 0) snprintf(errbuf, errsz, "%s (layer %d)", msg, layer);
        else snprintf(errbuf, errsz, "%s", msg);
        return false;
    }
    return true;
}

static inline bool rt_kvx_check_owner(const RtState *st, char *errcode, char *errbuf, size_t errsz) {
    return (!g_kvx.owner || g_kvx.owner == st)
        ? true
        : rt_kvx_fail(errcode, "ERR_BUSY", errbuf, errsz,
                      "KV transfer engine is currently owned by another live session");
}

static bool rt_kvx_ensure_init(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (g_kvx.ready && (!g_kvx.owner || g_kvx.owner == st) && g_kvx.ctx == st->cu.ctx) return true;
    if (!rt_kvx_check_owner(st, errcode, errbuf, errsz)) return false;
    if (g_kvx.ready) rt_kvx_cleanup(st);
    if (!st || !st->is_cuda || !st->cu.loaded)
        return rt_kvx_fail(errcode, "ERR_UNSUPPORTED", errbuf, errsz, "KV transfer requires an active CUDA session");
    rt_nccl_p2p_resolve(st);
    if (!g_nccl_p2p.p2p_ok || !g_nccl_p2p.cuStreamQuery || !g_nccl_p2p.cuEventQuery)
        return rt_kvx_fail(errcode, "ERR_UNSUPPORTED", errbuf, errsz,
                           "KV transfer requires NCCL P2P and CUDA query symbols");
    if (!st->cu.cuModuleLoadDataEx || !st->cu.cuModuleGetFunction || !st->cu.cuEventCreate || !st->cu.cuEventRecord ||
        !st->cu.cuMemcpyHtoDAsync_v2 || !st->cu.cuMemcpyDtoHAsync_v2 || !st->cu.dl_handle)
        return rt_kvx_fail(errcode, "ERR_UNSUPPORTED", errbuf, errsz,
                           "KV transfer missing required CUDA driver symbols");
    void *s_cr = dlsym(st->cu.dl_handle, "cuStreamCreateWithPriority");
    void *s_pr = dlsym(st->cu.dl_handle, "cuCtxGetStreamPriorityRange");
    void *s_we = dlsym(st->cu.dl_handle, "cuStreamWaitEvent");
    if (!s_cr || !s_we)
        return rt_kvx_fail(errcode, "ERR_UNSUPPORTED", errbuf, errsz,
                           "KV transfer requires multi-stream CUDA driver symbols");
    memcpy(&g_kvx.cuStreamCreateWithPriority, &s_cr, sizeof(s_cr));
    if (s_pr) memcpy(&g_kvx.cuCtxGetStreamPriorityRange, &s_pr, sizeof(s_pr));
    memcpy(&g_kvx.cuStreamWaitEvent, &s_we, sizeof(s_we));
    int prio_lo = 0, prio_hi = 0;
    if (g_kvx.cuCtxGetStreamPriorityRange) (void)g_kvx.cuCtxGetStreamPriorityRange(&prio_lo, &prio_hi);
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    (void)prio_lo;
    (void)prio_hi;
    strcpy(errcode, "ERR_NO_CUDA");
    snprintf(errbuf, errsz, "KV transfer built without generated PTX overlay");
    return false;
#else
    CUresult cr = st->cu.cuModuleLoadDataEx(&g_kvx.mod, RT_KVX_PTX, 0, NULL, NULL);
    if (cr != CUDA_SUCCESS || !g_kvx.mod) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "KV transfer PTX module load failed: %d", (int)cr);
        return false;
    }
#endif
    g_kvx.owner = st;
    if (st->cu.cuModuleGetFunction(&g_kvx.fn_copy_segs, g_kvx.mod, "alien_kvx_copy_segs") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&g_kvx.fn_bf16_to_fp8, g_kvx.mod, "alien_kvx_bf16_to_fp8") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&g_kvx.fn_fp8_to_bf16, g_kvx.mod, "alien_kvx_fp8_to_bf16") != CUDA_SUCCESS) {
        rt_kvx_cleanup(st);
        return rt_kvx_fail(errcode, "ERR_CUDA", errbuf, errsz, "KV transfer PTX function lookup failed");
    }
    if (g_kvx.cuStreamCreateWithPriority(&g_kvx.kv_stream, RT_CU_STREAM_NON_BLOCKING, prio_hi) != CUDA_SUCCESS ||
        !g_kvx.kv_stream) {
        rt_kvx_cleanup(st);
        return rt_kvx_fail(errcode, "ERR_CUDA", errbuf, errsz, "KV transfer non-blocking stream creation failed");
    }
    for (int i = 0; i < LLAMA3_MAX_LAYERS; ++i)
        if (st->cu.cuEventCreate(&g_kvx.layer_ev[i], 2u /* CU_EVENT_DISABLE_TIMING */) != CUDA_SUCCESS) {
            rt_kvx_cleanup(st);
            return rt_kvx_fail(errcode, "ERR_CUDA", errbuf, errsz, "KV transfer layer event creation failed");
        }
    for (int i = 0; i < RT_KVX_PIPE_DEPTH; ++i)
        if (st->cu.cuEventCreate(&g_kvx.slot_ev[i], 2u) != CUDA_SUCCESS) {
            rt_kvx_cleanup(st);
            return rt_kvx_fail(errcode, "ERR_CUDA", errbuf, errsz, "KV transfer slot event creation failed");
        }
    if (st->cu.cuEventCreate(&g_kvx.async_done_ev, 2u) != CUDA_SUCCESS) {
        rt_kvx_cleanup(st);
        return rt_kvx_fail(errcode, "ERR_CUDA", errbuf, errsz, "KV transfer async event creation failed");
    }
    size_t meta_bytes = (size_t)RT_KVX_MAX_SEGS * sizeof(uint64_t);
    if (st->cu.cuMemAlloc_v2(&g_kvx.dev_ptrs, meta_bytes) != CUDA_SUCCESS ||
        st->cu.cuMemAlloc_v2(&g_kvx.dev_offs, meta_bytes) != CUDA_SUCCESS ||
        st->cu.cuMemAlloc_v2(&g_kvx.dev_lens, meta_bytes) != CUDA_SUCCESS ||
        st->cu.cuMemAlloc_v2(&g_kvx.dev_hdr, 64u) != CUDA_SUCCESS) {
        rt_kvx_cleanup(st);
        return rt_kvx_fail(errcode, "ERR_OOM", errbuf, errsz, "KV transfer metadata allocation failed");
    }
    g_kvx.ctx = st->cu.ctx;
    g_kvx.ready = true;
    return true;
}

static bool rt_kvx_ensure_stage(RtState *st, size_t need, char *errcode, char *errbuf, size_t errsz) {
    if (need == 0) return true;
    int64_t al = (need > (size_t)INT64_MAX) ? -1 : kv_as_kvx_stage_align((int64_t)need);
    if (al < 0) return rt_kvx_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "KV staging buffer size overflow");
    size_t aligned = (size_t)al;
    if (g_kvx.stage_buf && g_kvx.stage_cap >= aligned) return true;
    if (g_kvx.stage_buf) {
        if (!st->poisoned) {
            if (g_kvx.kv_stream && st->cu.cuStreamSynchronize) (void)st->cu.cuStreamSynchronize(g_kvx.kv_stream);
            if (st->cu.stream && st->cu.cuStreamSynchronize) (void)st->cu.cuStreamSynchronize(st->cu.stream);
        }
        (void)st->cu.cuMemFree_v2(g_kvx.stage_buf);
        g_kvx.stage_buf = 0;
        g_kvx.stage_cap = 0;
    }
    if (st->cu.cuMemAlloc_v2(&g_kvx.stage_buf, aligned) != CUDA_SUCCESS || !g_kvx.stage_buf) {
        g_kvx.stage_buf = 0;
        g_kvx.stage_cap = 0;
        strcpy(errcode, "ERR_OOM");
        snprintf(errbuf, errsz, "KV staging allocation failed (%zu bytes)", aligned);
        return false;
    }
    g_kvx.stage_cap = aligned;
    return true;
}

/* Bounded wait on kv_stream with NCCL async-error detection and isolated communicator abort. */
static bool rt_kvx_wait_stream(RtState *st, RtDistGroup *pg, CUstream stream, const char *what,
                               char *errcode, char *errbuf, size_t errsz) {
    const char *ov = getenv("ALIEN_ML_NCCL_TIMEOUT_MS");
    int64_t timeout = kv_as_kvx_parse_timeout(pg ? (int64_t)pg->timeout_ms : 0,
                                              (const uint8_t *)ov, ov ? (int64_t)strlen(ov) : 0);
    int64_t deadline = dist_now_ms() + timeout;
    int64_t err_since = -1;
    for (uint64_t it = 0;; ++it) {
        CUresult r = g_nccl_p2p.cuStreamQuery(stream);
        if (r == CUDA_SUCCESS) return true;
        if (r != RT_CUDA_ERROR_NOT_READY) {
            st->poisoned = true;
            rt_nccl_abort_comm(pg);
            strcpy(errcode, "ERR_SESSION_POISONED");
            snprintf(errbuf, errsz, "CUDA fault (%d) during %s", (int)r, what);
            return false;
        }
        if ((it & 63u) != 63u) {
            if (it > 2048u) {
                struct timespec sl = { 0, 20000L };
                nanosleep(&sl, NULL);
            }
            continue;
        }
        ncclResult_t ae = ncclSuccess;
        bool async_err = pg && pg->nccl_comm && g_nccl_p2p.ncclCommGetAsyncError &&
                         g_nccl_p2p.ncclCommGetAsyncError(pg->nccl_comm, &ae) == ncclSuccess &&
                         ae != ncclSuccess;
        int64_t now = dist_now_ms();
        bool expired = timeout > 0 && now >= deadline;
        if (async_err && err_since < 0) err_since = now;
        if (async_err && now - err_since < 1000 && !expired) async_err = false;
        if (!async_err && !expired) continue;
        rt_nccl_abort_comm(pg);
        int64_t drain_dl = dist_now_ms() + 10000;
        CUresult dr = RT_CUDA_ERROR_NOT_READY;
        while ((dr = g_nccl_p2p.cuStreamQuery(stream)) == RT_CUDA_ERROR_NOT_READY && dist_now_ms() < drain_dl) {
            struct timespec sl = { 0, 100000L };
            nanosleep(&sl, NULL);
        }
        if (dr != CUDA_SUCCESS) st->poisoned = true;
        strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED"
                                     : (async_err ? "ERR_DIST_NCCL" : "ERR_DIST_TIMEOUT"));
        snprintf(errbuf, errsz, "%s %s after %" PRId64 " ms; transfer lane aborted",
                 what, async_err ? "hit NCCL async error" : "timed out (peer unreachable)", timeout);
        return false;
    }
}

/* Validates a KV transfer communicator and peer rank (never same rank, never aborted). */
static RtDistGroup *rt_kvx_group(RtState *st, int pg_id, int peer, char *errcode, char *errbuf, size_t errsz) {
    RtDistGroup *pg = rt_p2p_group(st, pg_id, errcode, errbuf, errsz);
    if (!pg) return NULL;
    if (kv_as_kvx_check_peer(peer, pg->rank, pg->world_size) != 0) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "KV transfer peer %d invalid for pg %d (rank %d, world %d)",
                 peer, pg_id, pg->rank, pg->world_size);
        return NULL;
    }
    return pg;
}

/* Computes exact per-layer byte sizes, offsets, payload, and pipe bytes via Typed Alien-S leaf. */
static bool rt_kvx_geom(const RtLlama3Model *m, int seq, int n_blocks, int wire_kv, RtKvxGeomOut *out,
                        char *errcode, char *errbuf, size_t errsz) {
    int64_t cfg[11] = { m->spec, m->batch, m->blocks, m->shape.layers, m->world, m->shape.kv,
                        m->shape.dh, m->kv_dtype, seq, n_blocks, wire_kv };
    uint64_t pools[4] = { (uint64_t)m->layer[0].keys.nbytes, (uint64_t)m->layer[0].values.nbytes,
                          (uint64_t)m->layer[0].kscale.nbytes, (uint64_t)m->layer[0].vscale.nbytes };
    int64_t rc = kv_as_kvx_geom((const uint8_t *)cfg, (int64_t)sizeof(cfg),
                                (const uint8_t *)pools, (int64_t)sizeof(pools), (uint8_t *)out, (int64_t)sizeof(*out));
    if (rc == 0) return true;
    strcpy(errcode, "ERR_INVALID_ARG");
    if (rc == -1) snprintf(errbuf, errsz, "KV transfer seq=%d or n_blocks=%d out of range (seqs=%d blocks=%d)",
                           seq, n_blocks, m->spec ? 1 : m->batch, m->blocks);
    else if (rc == -2) snprintf(errbuf, errsz, "KV transfer unsupported wire dtype %d", wire_kv);
    else if (rc == -3) snprintf(errbuf, errsz, "KV transfer invalid TP world %d", m->world);
    else if (rc == -4) snprintf(errbuf, errsz, "KV transfer slice is not 16-byte aligned");
    else if (rc == -5) snprintf(errbuf, errsz, "KV transfer exceeds layer KV pool bounds");
    else if (rc == -6) snprintf(errbuf, errsz, "KV transfer exceeds layer scale pool bounds");
    else snprintf(errbuf, errsz, "KV transfer byte size overflow");
    return false;
}

/* Pre-uploads per-layer segment tables for all m->shape.layers once (zero HtoD in layer loops).
 * Native (wire_kv == m->kv_dtype): spl = 2 (BF16) or 4 (INT8/FP8), cumulative (bulk) or layer-local offsets.
 * BF16<->FP8 wire compression: spl = 2 (K, V) and dev_lens holds per-layer slot byte offsets (ks_off/vs_off). */
static bool rt_kvx_upload_tables(RtState *st, const RtLlama3Model *m, int seq, int n_blocks,
                                 int wire_kv, bool per_layer_slot, uint32_t *out_spl,
                                 char *errcode, char *errbuf, size_t errsz) {
    RtKvxGeomOut g;
    if (!rt_kvx_geom(m, seq, n_blocks, wire_kv, &g, errcode, errbuf, errsz)) return false;
    RtKvxLayerPtrs lptrs[LLAMA3_MAX_LAYERS];
    for (int i = 0; i < m->shape.layers; ++i)
        lptrs[i] = (RtKvxLayerPtrs){ m->layer[i].keys.dev_ptr, m->layer[i].values.dev_ptr,
                                     m->layer[i].kscale.dev_ptr, m->layer[i].vscale.dev_ptr };
    uint64_t h_ptrs[RT_KVX_MAX_SEGS], h_offs[RT_KVX_MAX_SEGS], h_lens[RT_KVX_MAX_SEGS];
    int64_t cfg[8] = { m->shape.layers, m->kv_dtype, wire_kv, per_layer_slot ? 1 : 0,
                       (int64_t)g.seq_kv_off, (int64_t)g.seq_sc_off,
                       (int64_t)g.layer_kv_bytes, (int64_t)g.layer_sc_bytes };
    int64_t spl = kv_as_kvx_build_tables((const uint8_t *)cfg, (int64_t)sizeof(cfg),
                                         (const uint8_t *)lptrs, (int64_t)((size_t)m->shape.layers * sizeof(lptrs[0])),
                                         (uint8_t *)h_ptrs, (int64_t)sizeof(h_ptrs),
                                         (uint8_t *)h_offs, (int64_t)sizeof(h_offs),
                                         (uint8_t *)h_lens, (int64_t)sizeof(h_lens));
    if (spl <= 0) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "KV transfer dtype mismatch: local=%d wire=%d", m->kv_dtype, wire_kv);
        return false;
    }
    *out_spl = (uint32_t)spl;
    size_t mb = (size_t)m->shape.layers * (size_t)spl * sizeof(uint64_t);
    if (st->cu.cuMemcpyHtoD_v2(g_kvx.dev_ptrs, h_ptrs, mb) != CUDA_SUCCESS ||
        st->cu.cuMemcpyHtoD_v2(g_kvx.dev_offs, h_offs, mb) != CUDA_SUCCESS ||
        st->cu.cuMemcpyHtoD_v2(g_kvx.dev_lens, h_lens, mb) != CUDA_SUCCESS)
        return rt_kvx_fail(errcode, "ERR_CUDA", errbuf, errsz, "KV transfer metadata table upload failed");
    return true;
}

/* Launches pack or unpack for layers [l0, l0 + nlayers) using pre-uploaded tables (zero HtoD). */
static bool rt_kvx_launch_layers(RtState *st, const RtLlama3Model *m, int n_blocks,
                                 int l0, int nlayers, uint32_t spl, int wire_kv, bool is_unpack,
                                 CUdeviceptr flat_buf, CUstream stream,
                                 char *errcode, char *errbuf, size_t errsz) {
    int64_t cfg[10] = { m->shape.layers, l0, nlayers, (int64_t)spl, n_blocks,
                        m->world, m->shape.kv, m->shape.dh, m->kv_dtype, wire_kv };
    RtKvxLaunchOut lp;
    if (kv_as_kvx_launch_plan((const uint8_t *)cfg, (int64_t)sizeof(cfg), (uint8_t *)&lp, (int64_t)sizeof(lp)) != 0) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "KV transfer layer range [%d, %d) out of bounds", l0, l0 + nlayers);
        return false;
    }
    CUdeviceptr p_ptrs = g_kvx.dev_ptrs + lp.meta_off;
    CUdeviceptr p_offs = g_kvx.dev_offs + lp.meta_off;
    CUdeviceptr p_lens = g_kvx.dev_lens + lp.meta_off;
    uint32_t nsegs = (uint32_t)lp.nsegs;
    CUresult cr;
    if (wire_kv == m->kv_dtype) {
        uint32_t mode = is_unpack ? 1u : 0u;
        void *params[6] = { &p_ptrs, &p_offs, &p_lens, &flat_buf, &nsegs, &mode };
        cr = st->cu.cuLaunchKernel(g_kvx.fn_copy_segs, nsegs, (uint32_t)lp.tiles, 1u, (uint32_t)lp.threads, 1u, 1u, 0,
                                   stream, params, NULL);
    } else {
        uint32_t nrows = (uint32_t)lp.nrows, dh = (uint32_t)m->shape.dh;
        void *params[7] = { &p_ptrs, &p_offs, &p_lens, &flat_buf, &nsegs, &nrows, &dh };
        cr = st->cu.cuLaunchKernel(is_unpack ? g_kvx.fn_fp8_to_bf16 : g_kvx.fn_bf16_to_fp8, nsegs, (uint32_t)lp.tiles,
                                   1u, (uint32_t)lp.threads, 1u, 1u, 0, stream, params, NULL);
    }
    if (cr != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "%s launch failed: %d",
                 wire_kv == m->kv_dtype ? "alien_kvx_copy_segs" : "KV wire-FP8 kernel", (int)cr);
        return false;
    }
    st->cuda_launches++;
    return true;
}

/* Validates a received RtKvXferHdr against the local Decode model. */
static bool rt_kvx_check_hdr(const RtLlama3Model *m, const RtKvXferHdr *h, bool allow_zero_tok,
                             char *errcode, char *errbuf, size_t errsz) {
    int64_t rc = kv_as_kvx_check_hdr((const uint8_t *)h, (int64_t)sizeof(*h), m->shape.layers, m->world,
                                     m->shape.kv, m->shape.dh, m->capacity, m->blocks, m->shape.vocab,
                                     allow_zero_tok ? 1 : 0);
    if (rc == 0) return true;
    strcpy(errcode, "ERR_INVALID_ARG");
    if (rc == -1) snprintf(errbuf, errsz, "KV header mismatch (magic=%08x layers=%u hkv=%u dh=%u)",
                           h->magic, h->layers, h->hkv_local, h->dh);
    else if (rc == -2) snprintf(errbuf, errsz, "KV header n_tokens=%u outside capacity %d", h->n_tokens, m->capacity);
    else if (rc == -3) snprintf(errbuf, errsz, "KV header n_blocks=%u inconsistent (expected %u, cap %d)",
                                h->n_blocks, (h->n_tokens + (uint32_t)RT_PA_BLOCK - 1u) / (uint32_t)RT_PA_BLOCK, m->blocks);
    else if (rc == -4) snprintf(errbuf, errsz, "KV header first_tok=%u outside vocab %d", h->first_tok, m->shape.vocab);
    else if (rc == -5) snprintf(errbuf, errsz, "KV header unsupported wire_kv=%u", h->wire_kv);
    else snprintf(errbuf, errsz, "KV header invalid");
    return false;
}

static inline int64_t rt_kvx_bounded_len(const char *s, int64_t cap) {
    int64_t n = 0;
    while (n < cap && s[n]) ++n;
    return n;
}

/* Updates Decode model step & pending input token after receiving KV into dst_seq. */
static bool rt_kvx_apply_step(RtState *st, RtLlama3Model *m, int dst_seq, int n_tokens, int first_tok,
                              char *errcode, char *errbuf, size_t errsz) {
    int64_t tbytes = kv_as_kvx_apply_step_plan(dst_seq, n_tokens, first_tok, m->batch, m->shape.vocab, m->capacity);
    if (tbytes < 0) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "KV apply_step invalid dst_seq=%d n_tokens=%d first_tok=%d",
                 dst_seq, n_tokens, first_tok);
        return false;
    }
    m->input_tokens[dst_seq] = (int32_t)first_tok;
    if (st->cu.cuMemcpyHtoD_v2(m->tokens.dev_ptr, m->input_tokens, (size_t)tbytes) != CUDA_SUCCESS)
        return rt_kvx_fail(errcode, "ERR_CUDA", errbuf, errsz, "KV apply_step token upload failed");
    m->step = n_tokens;
    m->ready = true;
    m->have_logits = false;
    /* Do not trigger a profiling control-graph replay on the critical post-handoff decode step. */
    m->control_due = false;
    return true;
}

/* -------------------------------------------------------------------------
 * RPC 1: LLAMA3_KV_SEND <xfer_pg> <peer> <src_seq> <n_tokens> <first_tok> <mode>
 * ------------------------------------------------------------------------- */
static bool rt_kvx_send(RtState *st, RtLlama3Model *m, char **args, char *reply, size_t rsz,
                        char *errcode, char *errbuf, size_t errsz) {
    if (g_kvx.async_pending)
        return rt_kvx_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                           "KV transfer cannot send while an async receive is pending");
    int pg_id = -1, peer = -1, src_seq = -1, n_tokens = 0, first_tok = 0;
    if (!rt_xf_int(args[0], 0, RT_MAX_DIST_GROUPS - 1, &pg_id) ||
        !rt_xf_int(args[1], 0, RT_DIST_MAX_WORLD - 1, &peer) ||
        !rt_xf_int(args[2], 0, LLAMA3_MAX_BATCH - 1, &src_seq) ||
        !rt_xf_int(args[3], 1, m->capacity, &n_tokens) ||
        !rt_xf_int(args[4], 0, m->shape.vocab - 1, &first_tok))
        return rt_kvx_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "invalid LLAMA3_KV_SEND arguments");
    int64_t mp = kv_as_kvx_mode_plan((const uint8_t *)args[5], rt_kvx_bounded_len(args[5], 9), m->kv_dtype, 1);
    if (mp < 0)
        return rt_kvx_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                           mp == -2 ? "LLAMA3_KV_SEND bulk_fp8 requires bf16 or fp8 local KV"
                                    : "LLAMA3_KV_SEND mode must be bulk, bulk_fp8, or layer");
    bool is_layer = (mp >> 4) != 0;
    int wire_kv = (int)(mp & 15);
    RtDistGroup *pg = rt_kvx_group(st, pg_id, peer, errcode, errbuf, errsz);
    if (!pg || !rt_kvx_ensure_init(st, errcode, errbuf, errsz)) return false;

    int n_blocks = (n_tokens + RT_PA_BLOCK - 1) / RT_PA_BLOCK;
    RtKvxGeomOut g;
    uint32_t spl = 0;
    if (!rt_kvx_geom(m, src_seq, n_blocks, wire_kv, &g, errcode, errbuf, errsz) ||
        !rt_kvx_ensure_stage(st, (size_t)(is_layer ? g.pipe_bytes : g.payload_bytes), errcode, errbuf, errsz) ||
        !rt_kvx_upload_tables(st, m, src_seq, n_blocks, wire_kv, is_layer, &spl, errcode, errbuf, errsz))
        return false;

    /* Order kv_stream after all compute queued on st->cu.stream (non-blocking GPU event). */
    if (st->cu.cuEventRecord(g_kvx.layer_ev[0], st->cu.stream) != CUDA_SUCCESS ||
        g_kvx.cuStreamWaitEvent(g_kvx.kv_stream, g_kvx.layer_ev[0], 0) != CUDA_SUCCESS)
        return rt_kvx_fail(errcode, "ERR_CUDA", errbuf, errsz, "KV send stream fence failed");

    uint64_t t0 = rt_llama3_time_us();
    if (kv_as_kvx_make_hdr(m->shape.layers, n_blocks, n_tokens, first_tok, wire_kv, m->shape.kv / m->world, m->shape.dh,
                           (uint8_t *)&g_kvx.host_hdr, (int64_t)sizeof(g_kvx.host_hdr)) != 0)
        return rt_kvx_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "KV send header build failed");
    if (st->cu.cuMemcpyHtoDAsync_v2(g_kvx.dev_hdr, &g_kvx.host_hdr, sizeof(g_kvx.host_hdr), g_kvx.kv_stream) != CUDA_SUCCESS)
        return rt_kvx_fail(errcode, "ERR_CUDA", errbuf, errsz, "KV send header HtoD failed");
    if (!rt_kvx_p2p(pg, g_kvx.dev_hdr, sizeof(g_kvx.host_hdr), peer, g_kvx.kv_stream, false, -1,
                    errcode, errbuf, errsz, "KV send header ncclSend failed"))
        return false;

    if (!is_layer) {
        if (!rt_kvx_launch_layers(st, m, n_blocks, 0, m->shape.layers, spl, wire_kv, false,
                                  g_kvx.stage_buf, g_kvx.kv_stream, errcode, errbuf, errsz) ||
            !rt_kvx_p2p(pg, g_kvx.stage_buf, (size_t)g.payload_bytes, peer, g_kvx.kv_stream, false, -1,
                        errcode, errbuf, errsz, "KV bulk ncclSend failed"))
            return false;
    } else {
        for (int l = 0; l < m->shape.layers; ++l) {
            CUdeviceptr slot_ptr = g_kvx.stage_buf + (uint64_t)(l % RT_KVX_PIPE_DEPTH) * g.layer_total_bytes;
            if (!rt_kvx_launch_layers(st, m, n_blocks, l, 1, spl, wire_kv, false,
                                      slot_ptr, g_kvx.kv_stream, errcode, errbuf, errsz) ||
                !rt_kvx_p2p(pg, slot_ptr, (size_t)g.layer_total_bytes, peer, g_kvx.kv_stream, false, l,
                            errcode, errbuf, errsz, "KV layer ncclSend failed"))
                return false;
        }
    }
    if (!rt_kvx_wait_stream(st, pg, g_kvx.kv_stream, "LLAMA3_KV_SEND", errcode, errbuf, errsz)) return false;
    uint64_t elapsed = rt_llama3_time_us() - t0;
    uint64_t total_sent = g.payload_bytes + sizeof(g_kvx.host_hdr);
    g_kvx.xfer_count++;
    g_kvx.total_bytes += total_sent;
    snprintf(reply, rsz, "%" PRIu64 " %" PRIu64 " %d %d", elapsed, total_sent, n_blocks, wire_kv);
    return true;
}

/* -------------------------------------------------------------------------
 * RPC 2: LLAMA3_KV_RECV <xfer_pg> <peer> <dst_seq> <set_step> <mode>
 * ------------------------------------------------------------------------- */
static bool rt_kvx_recv(RtState *st, RtLlama3Model *m, char **args, char *reply, size_t rsz,
                        char *errcode, char *errbuf, size_t errsz) {
    if (g_kvx.async_pending)
        return rt_kvx_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                           "KV transfer cannot recv while an async receive is pending");
    int pg_id = -1, peer = -1, dst_seq = -1, set_step = 0;
    if (!rt_xf_int(args[0], 0, RT_MAX_DIST_GROUPS - 1, &pg_id) ||
        !rt_xf_int(args[1], 0, RT_DIST_MAX_WORLD - 1, &peer) ||
        !rt_xf_int(args[2], 0, LLAMA3_MAX_BATCH - 1, &dst_seq) ||
        !rt_xf_int(args[3], 0, 1, &set_step))
        return rt_kvx_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "invalid LLAMA3_KV_RECV arguments");
    int64_t mp = kv_as_kvx_mode_plan((const uint8_t *)args[4], rt_kvx_bounded_len(args[4], 9), m->kv_dtype, 0);
    if (mp < 0) return rt_kvx_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "LLAMA3_KV_RECV mode must be bulk or layer");
    bool is_layer = (mp >> 4) != 0;
    RtDistGroup *pg = rt_kvx_group(st, pg_id, peer, errcode, errbuf, errsz);
    if (!pg || !rt_kvx_ensure_init(st, errcode, errbuf, errsz)) return false;

    uint64_t t0 = rt_llama3_time_us();
    RtKvXferHdr hdr;
    memset(&hdr, 0, sizeof(hdr));
    if (!rt_kvx_p2p(pg, g_kvx.dev_hdr, sizeof(hdr), peer, g_kvx.kv_stream, true, -1,
                    errcode, errbuf, errsz, "KV recv header ncclRecv failed") ||
        !rt_kvx_wait_stream(st, pg, g_kvx.kv_stream, "LLAMA3_KV_RECV(hdr)", errcode, errbuf, errsz))
        return false;
    if (st->cu.cuMemcpyDtoH_v2(&hdr, g_kvx.dev_hdr, sizeof(hdr)) != CUDA_SUCCESS)
        return rt_kvx_fail(errcode, "ERR_CUDA", errbuf, errsz, "KV recv header DtoH failed");
    RtKvxGeomOut g;
    uint32_t spl = 0;
    if (!rt_kvx_check_hdr(m, &hdr, false, errcode, errbuf, errsz) ||
        !rt_kvx_geom(m, dst_seq, (int)hdr.n_blocks, (int)hdr.wire_kv, &g, errcode, errbuf, errsz) ||
        !rt_kvx_ensure_stage(st, (size_t)(is_layer ? g.pipe_bytes : g.payload_bytes), errcode, errbuf, errsz) ||
        !rt_kvx_upload_tables(st, m, dst_seq, (int)hdr.n_blocks, (int)hdr.wire_kv, is_layer, &spl,
                              errcode, errbuf, errsz))
        return false;

    if (!is_layer) {
        if (!rt_kvx_p2p(pg, g_kvx.stage_buf, (size_t)g.payload_bytes, peer, g_kvx.kv_stream, true, -1,
                        errcode, errbuf, errsz, "KV bulk ncclRecv failed") ||
            !rt_kvx_launch_layers(st, m, (int)hdr.n_blocks, 0, m->shape.layers, spl, (int)hdr.wire_kv,
                                  true, g_kvx.stage_buf, g_kvx.kv_stream, errcode, errbuf, errsz))
            return false;
    } else {
        for (int l = 0; l < m->shape.layers; ++l) {
            CUdeviceptr slot_ptr = g_kvx.stage_buf + (uint64_t)(l % RT_KVX_PIPE_DEPTH) * g.layer_total_bytes;
            if (!rt_kvx_p2p(pg, slot_ptr, (size_t)g.layer_total_bytes, peer, g_kvx.kv_stream, true, l,
                            errcode, errbuf, errsz, "KV layer ncclRecv failed") ||
                !rt_kvx_launch_layers(st, m, (int)hdr.n_blocks, l, 1, spl, (int)hdr.wire_kv,
                                      true, slot_ptr, g_kvx.kv_stream, errcode, errbuf, errsz))
                return false;
        }
    }
    if (!rt_kvx_wait_stream(st, pg, g_kvx.kv_stream, "LLAMA3_KV_RECV", errcode, errbuf, errsz)) return false;
    if (set_step && !rt_kvx_apply_step(st, m, dst_seq, (int)hdr.n_tokens, (int)hdr.first_tok, errcode, errbuf, errsz))
        return false;

    uint64_t elapsed = rt_llama3_time_us() - t0;
    uint64_t total_recv = g.payload_bytes + sizeof(hdr);
    g_kvx.xfer_count++;
    g_kvx.total_bytes += total_recv;
    snprintf(reply, rsz, "%" PRIu64 " %" PRIu64 " %u %u %u", elapsed, total_recv, hdr.n_tokens, hdr.first_tok, hdr.wire_kv);
    return true;
}

/* -------------------------------------------------------------------------
 * RPC 3: Non-blocking Async Bulk Receive (for zero-interference Decode overlap)
 *   LLAMA3_KV_RECV_ASYNC <xfer_pg> <peer> <n_tokens> <wire_kv>
 *   LLAMA3_KV_RECV_POLL
 *   LLAMA3_KV_RECV_COMMIT <dst_seq> <set_step>
 * ------------------------------------------------------------------------- */
static bool rt_kvx_recv_async(RtState *st, RtLlama3Model *m, char **args, char *reply, size_t rsz,
                              char *errcode, char *errbuf, size_t errsz) {
    if (g_kvx.async_pending)
        return rt_kvx_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "an async KV receive is already pending");
    int pg_id = -1, peer = -1, n_tokens = 0, wire_kv = 0;
    if (!rt_xf_int(args[0], 0, RT_MAX_DIST_GROUPS - 1, &pg_id) ||
        !rt_xf_int(args[1], 0, RT_DIST_MAX_WORLD - 1, &peer) ||
        !rt_xf_int(args[2], 1, m->capacity, &n_tokens) ||
        !rt_xf_int(args[3], 0, 2, &wire_kv))
        return rt_kvx_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "invalid LLAMA3_KV_RECV_ASYNC arguments");
    RtDistGroup *pg = rt_kvx_group(st, pg_id, peer, errcode, errbuf, errsz);
    if (!pg || !rt_kvx_ensure_init(st, errcode, errbuf, errsz)) return false;

    int n_blocks = (n_tokens + RT_PA_BLOCK - 1) / RT_PA_BLOCK;
    RtKvxGeomOut g;
    if (!rt_kvx_geom(m, 0, n_blocks, wire_kv, &g, errcode, errbuf, errsz) ||
        !rt_kvx_ensure_stage(st, (size_t)g.payload_bytes, errcode, errbuf, errsz))
        return false;

    g_kvx.async_start_us = rt_llama3_time_us();
    if (!rt_kvx_p2p(pg, g_kvx.dev_hdr, sizeof(RtKvXferHdr), peer, g_kvx.kv_stream, true, -1,
                    errcode, errbuf, errsz, "LLAMA3_KV_RECV_ASYNC enqueue failed") ||
        !rt_kvx_p2p(pg, g_kvx.stage_buf, (size_t)g.payload_bytes, peer, g_kvx.kv_stream, true, -1,
                    errcode, errbuf, errsz, "LLAMA3_KV_RECV_ASYNC enqueue failed"))
        return false;
    if (st->cu.cuEventRecord(g_kvx.async_done_ev, g_kvx.kv_stream) != CUDA_SUCCESS) {
        rt_nccl_abort_comm(pg);
        return rt_kvx_fail(errcode, "ERR_DIST_NCCL", errbuf, errsz, "LLAMA3_KV_RECV_ASYNC enqueue failed");
    }
    g_kvx.async_pending = true;
    g_kvx.async_pg = pg_id;
    g_kvx.async_peer = peer;
    g_kvx.async_nblocks = n_blocks;
    g_kvx.async_wire_kv = wire_kv;
    g_kvx.async_bytes = g.payload_bytes + sizeof(RtKvXferHdr);
    snprintf(reply, rsz, "%" PRIu64 " %d", g_kvx.async_bytes, n_blocks);
    return true;
}

static bool rt_kvx_recv_poll(RtState *st, char *reply, size_t rsz, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_kvx_check_owner(st, errcode, errbuf, errsz)) return false;
    if (!g_kvx.async_pending) { snprintf(reply, rsz, "0"); return true; }
    CUresult r = g_nccl_p2p.cuEventQuery(g_kvx.async_done_ev);
    if (r == CUDA_SUCCESS || r == RT_CUDA_ERROR_NOT_READY) {
        snprintf(reply, rsz, r == CUDA_SUCCESS ? "1" : "0");
        return true;
    }
    st->poisoned = true;
    g_kvx.async_pending = false;
    strcpy(errcode, "ERR_SESSION_POISONED");
    snprintf(errbuf, errsz, "CUDA fault (%d) polling async KV receive", (int)r);
    return false;
}

static bool rt_kvx_recv_commit(RtState *st, RtLlama3Model *m, char **args, char *reply, size_t rsz,
                               char *errcode, char *errbuf, size_t errsz) {
    if (!rt_kvx_check_owner(st, errcode, errbuf, errsz)) return false;
    if (!g_kvx.async_pending)
        return rt_kvx_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "no pending async KV receive to commit");
    int dst_seq = -1, set_step = 0;
    if (!rt_xf_int(args[0], 0, LLAMA3_MAX_BATCH - 1, &dst_seq) || !rt_xf_int(args[1], 0, 1, &set_step))
        return rt_kvx_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "invalid LLAMA3_KV_RECV_COMMIT arguments");
    RtDistGroup *pg = rt_dist_get_group(g_kvx.async_pg, errcode, errbuf, errsz);
    g_kvx.async_pending = false;
    if (!pg || !rt_kvx_wait_stream(st, pg, g_kvx.kv_stream, "LLAMA3_KV_RECV_COMMIT", errcode, errbuf, errsz))
        return false;

    RtKvXferHdr hdr;
    memset(&hdr, 0, sizeof(hdr));
    if (st->cu.cuMemcpyDtoH_v2(&hdr, g_kvx.dev_hdr, sizeof(hdr)) != CUDA_SUCCESS)
        return rt_kvx_fail(errcode, "ERR_CUDA", errbuf, errsz, "KV commit header readback failed");
    if (!rt_kvx_check_hdr(m, &hdr, false, errcode, errbuf, errsz)) return false;
    if ((int)hdr.n_blocks != g_kvx.async_nblocks || (int)hdr.wire_kv != g_kvx.async_wire_kv) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "KV async commit header (%u blocks, kv=%u) differs from posted (%d, %d)",
                 hdr.n_blocks, hdr.wire_kv, g_kvx.async_nblocks, g_kvx.async_wire_kv);
        return false;
    }
    uint64_t u0 = rt_llama3_time_us();
    uint32_t spl = 0;
    if (!rt_kvx_upload_tables(st, m, dst_seq, (int)hdr.n_blocks, (int)hdr.wire_kv, false, &spl,
                              errcode, errbuf, errsz) ||
        !rt_kvx_launch_layers(st, m, (int)hdr.n_blocks, 0, m->shape.layers, spl, (int)hdr.wire_kv,
                              true, g_kvx.stage_buf, st->cu.stream, errcode, errbuf, errsz))
        return false;
    if (rt_cuda_sync(st) != CUDA_SUCCESS)
        return rt_kvx_fail(errcode, "ERR_CUDA", errbuf, errsz, "KV commit unpack sync failed");
    uint64_t unpack_us = rt_llama3_time_us() - u0;
    if (set_step && !rt_kvx_apply_step(st, m, dst_seq, (int)hdr.n_tokens, (int)hdr.first_tok, errcode, errbuf, errsz))
        return false;

    uint64_t total_us = rt_llama3_time_us() - g_kvx.async_start_us;
    g_kvx.xfer_count++;
    g_kvx.total_bytes += g_kvx.async_bytes;
    snprintf(reply, rsz, "%" PRIu64 " %" PRIu64 " %" PRIu64 " %u %u %u",
             total_us, unpack_us, g_kvx.async_bytes, hdr.n_tokens, hdr.first_tok, hdr.wire_kv);
    return true;
}

/* -------------------------------------------------------------------------
 * RPC 4: Layer-Pipelined Async Prefill + KV Transfer (Compute/Comm Overlap)
 *   LLAMA3_KV_PREFILL_PIPE <xfer_pg> <peer> <src_seq> <p> <valid_cnt> <t_0> [<t_1> ...]
 *   LLAMA3_KV_RECV_PIPE    <xfer_pg> <peer> <dst_seq> <set_step>
 * Uses the exact same One-Shot/Two-Shot/NCCL collective selection as the whole-step graph for bit-exact parity.
 * ------------------------------------------------------------------------- */
static bool rt_kvx_ar_exact(RtLlama3Call c, RtDistGroup *pg, CUdeviceptr buf, size_t numel, bool *used_os) {
    size_t bytes = numel * 2u;
    RtOsChan *oc = rt_os_eligible(pg, bytes, (int)DT_BF16, 0, buf, buf);
    if (oc) {
        *used_os = true;
        bool ok = rt_os_twoshot(pg, oc, bytes)
            ? rt_ts_launch(c.st, pg, oc, buf, buf, bytes, (int)DT_BF16, 0, c.st->cu.stream)
            : rt_os_launch(c.st, pg, oc, buf, buf, numel, (int)DT_BF16, 0, c.st->cu.stream);
        return ok ? true : rt_llama3_error(c, "ERR_CUDA", "pipelined one-shot/two-shot launch failed");
    }
    return rt_llama3_collective(c, pg, 1, buf, buf, numel);
}

static bool rt_kvx_prefill_pipe(RtState *st, RtLlama3Model *m, char **args, int argc, char *reply, size_t rsz,
                                char *errcode, char *errbuf, size_t errsz) {
    if (g_kvx.async_pending)
        return rt_kvx_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                           "cannot run pipelined prefill while async receive is pending");
    int B = m->spec ? m->spec : m->batch;
    if ((!m->spec && m->batch != 1) || B <= 0 || B > L3T_MAX_SPEC || argc != 5 + B) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "LLAMA3_KV_PREFILL_PIPE requires B=1 or spec=R and %d args", 5 + B);
        return false;
    }
    int pg_id = -1, peer = -1, src_seq = -1, p = 0, valid_cnt = 0;
    if (!rt_xf_int(args[0], 0, RT_MAX_DIST_GROUPS - 1, &pg_id) ||
        !rt_xf_int(args[1], 0, RT_DIST_MAX_WORLD - 1, &peer) ||
        !rt_xf_int(args[2], 0, 0, &src_seq) ||
        !rt_xf_int(args[3], 0, m->capacity - B, &p) ||
        !rt_xf_int(args[4], 1, B, &valid_cnt))
        return rt_kvx_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "invalid LLAMA3_KV_PREFILL_PIPE arguments");
    int32_t toks[L3T_MAX_SPEC];
    for (int j = 0; j < B; ++j) {
        int tv = 0;
        if (!rt_xf_int(args[5 + j], 0, m->shape.vocab - 1, &tv)) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "LLAMA3_KV_PREFILL_PIPE token %d outside vocabulary", j);
            return false;
        }
        toks[j] = (int32_t)tv;
    }
    int64_t pcfg[11] = { m->spec, m->batch, m->capacity, m->shape.vocab, (int64_t)m->input_signature,
                         argc, pg_id, peer, src_seq, p, valid_cnt };
    RtKvxPipeOut po;
    int64_t prc = kv_as_kvx_pipe_plan((const uint8_t *)pcfg, (int64_t)sizeof(pcfg),
                                      (const uint8_t *)toks, (int64_t)((size_t)B * sizeof(int32_t)),
                                      (uint8_t *)&po, (int64_t)sizeof(po));
    if (prc != 0) {
        if (prc <= -1000) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "LLAMA3_KV_PREFILL_PIPE token %d outside vocabulary", (int)(-1000 - prc));
            return false;
        }
        return rt_kvx_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "invalid LLAMA3_KV_PREFILL_PIPE arguments");
    }
    RtDistGroup *tp = rt_dist_get_group(m->pg_id, errcode, errbuf, errsz);
    RtDistGroup *xp = rt_kvx_group(st, pg_id, peer, errcode, errbuf, errsz);
    if (!tp || !xp || !rt_kvx_ensure_init(st, errcode, errbuf, errsz)) return false;
    if (!tp->is_nccl || tp->world_size != m->world || tp->rank != m->rank)
        return rt_kvx_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "Llama-3 TP group mismatch in LLAMA3_KV_PREFILL_PIPE");
    RtSlot *logits = rt_lookup_handle(st, m->logits_handle);
    if (!logits) return rt_kvx_fail(errcode, "ERR_INTERNAL", errbuf, errsz, "Llama-3 logits handle missing");

    int n_tokens = (int)po.n_tokens, n_blocks = (int)po.n_blocks;
    RtKvxGeomOut g;
    uint32_t spl = 0;
    if (!rt_kvx_geom(m, src_seq, n_blocks, m->kv_dtype, &g, errcode, errbuf, errsz) ||
        !rt_kvx_ensure_stage(st, (size_t)g.pipe_bytes, errcode, errbuf, errsz) ||
        !rt_kvx_upload_tables(st, m, src_seq, n_blocks, m->kv_dtype, true, &spl, errcode, errbuf, errsz))
        return false;

    /* Preflight across TP=4 prefill ranks so every rank agrees on p, tokens, and model signature. */
    DistPreflight pf = { m->pg_id, 74, (int64_t)m->next_run, po.fp, B, p };
    if (!dist_nccl_preflight(st, tp, &pf, true, NULL, errcode, errbuf, errsz)) return false;
    m->next_run++;

    RtLlama3Call c = { st, errcode, errbuf, errsz };
    CUstream cs = st->cu.stream, ks = g_kvx.kv_stream;
    if (m->spec) {
        float rec[L3T_MAX_SPEC + 1];
        rec[0] = (float)p;
        for (int j = 0; j < B; ++j) rec[1 + j] = (float)toks[j];
        if (!rt_llama3_cuda(c, st->cu.cuMemcpyHtoD_v2(m->spec_bc, rec, (size_t)(B + 1) * 4u), "pipe spec rec"))
            return false;
    } else {
        if (!rt_llama3_cuda(c, st->cu.cuMemcpyHtoD_v2(m->tokens.dev_ptr, toks, sizeof(int32_t)), "pipe token"))
            return false;
        m->input_tokens[0] = toks[0];
    }

    uint64_t t0 = rt_llama3_time_us();
    /* Send 32B header on kv_stream before layer loop so Decode posts layer receives concurrently. */
    if (kv_as_kvx_make_hdr(m->shape.layers, n_blocks, n_tokens, 0, m->kv_dtype, m->shape.kv / m->world, m->shape.dh,
                           (uint8_t *)&g_kvx.host_hdr, (int64_t)sizeof(g_kvx.host_hdr)) != 0 ||
        st->cu.cuMemcpyHtoDAsync_v2(g_kvx.dev_hdr, &g_kvx.host_hdr, sizeof(g_kvx.host_hdr), ks) != CUDA_SUCCESS) {
        rt_nccl_abort_comm(xp);
        return rt_llama3_error(c, "ERR_DIST_NCCL", "pipelined prefill header send failed");
    }
    if (!rt_kvx_p2p(xp, g_kvx.dev_hdr, sizeof(g_kvx.host_hdr), peer, ks, false, -1,
                    errcode, errbuf, errsz, "pipelined prefill header send failed"))
        return false;

    bool used_os = false;
    unsigned local_vocab = (unsigned)(m->shape.vocab / m->world);
    size_t width = (size_t)B * (size_t)m->shape.dim;
    if (!rt_llama3_metadata_step(c, m, (unsigned)p) ||
        !rt_llama3_embed(st, &m->kernels, m->x, m->embed.words, m->embed.scales, m->tokens.dev_ptr,
                         (unsigned)B, (unsigned)m->shape.dim, local_vocab,
                         (unsigned)m->rank * local_vocab, errcode, errbuf, errsz) ||
        !rt_kvx_ar_exact(c, tp, m->x, width, &used_os)) {
        rt_nccl_abort_comm(xp);
        return false;
    }

    /* Layer-pipelined loop: overlap layer L's pack+ncclSend on kv_stream with FFN + layer L+1. */
    for (int l = 0; l < m->shape.layers; ++l) {
        if (!rt_llama3_compute(c, m, l, L3_ATTN)) { rt_nccl_abort_comm(xp); return false; }
        if (st->cu.cuEventRecord(g_kvx.layer_ev[l], cs) != CUDA_SUCCESS ||
            g_kvx.cuStreamWaitEvent(ks, g_kvx.layer_ev[l], 0) != CUDA_SUCCESS) {
            rt_nccl_abort_comm(xp);
            return rt_llama3_error(c, "ERR_CUDA", "pipelined layer event handoff failed");
        }
        CUdeviceptr slot_ptr = g_kvx.stage_buf + (uint64_t)(l % RT_KVX_PIPE_DEPTH) * g.layer_total_bytes;
        if (!rt_kvx_launch_layers(st, m, n_blocks, l, 1, spl, m->kv_dtype, false, slot_ptr, ks, errcode, errbuf, errsz)) {
            rt_nccl_abort_comm(xp);
            return false;
        }
        if (!rt_kvx_p2p(xp, slot_ptr, (size_t)g.layer_total_bytes, peer, ks, false, l,
                        errcode, errbuf, errsz, "pipelined layer ncclSend failed"))
            return false;
        if (!rt_kvx_ar_exact(c, tp, m->attn, width, &used_os) ||
            !rt_llama3_compute(c, m, l, L3_FFN) ||
            !rt_kvx_ar_exact(c, tp, m->down, width, &used_os)) {
            rt_nccl_abort_comm(xp);
            return false;
        }
    }

    RtSlot *out_slot = m->spec ? &m->spec_out : &m->tokens;
    if (!rt_llama3_norm(c, m, m->resid, m->down, m->final_norm, 0) ||
        !rt_llama3_linear(c, m, &m->head, m->normed, m->local_logits) ||
        !rt_llama3_collective(c, tp, 2, m->local_logits, m->gathered, (size_t)B * local_vocab) ||
        !rt_llama3_transpose_logits(st, &m->kernels, logits->dev_ptr, m->gathered, (unsigned)m->world,
                                    (unsigned)B, local_vocab, errcode, errbuf, errsz) ||
        !rt_sampling_argmax(st, logits, out_slot, B, m->shape.vocab, errcode, errbuf, errsz)) {
        rt_nccl_abort_comm(xp);
        return false;
    }
    if (used_os) {
        RtOsChan *oc = rt_os_chan(tp);
        if (oc && !rt_os_launch(st, tp, oc, 0, 0, 0, (int)DT_F32, 0, cs)) {
            rt_nccl_abort_comm(xp);
            return rt_llama3_error(c, "ERR_CUDA", "pipelined final one-shot barrier failed");
        }
    }

    if (!rt_kvx_wait_stream(st, tp, cs, "LLAMA3_KV_PREFILL_PIPE(compute)", errcode, errbuf, errsz)) {
        rt_nccl_abort_comm(xp);
        return false;
    }
    if (used_os && rt_os_error(tp) != 0u) {
        rt_nccl_abort_comm(xp);
        return rt_llama3_error(c, "ERR_DIST_TIMEOUT", "pipelined one-shot collective reported device error");
    }
    int32_t out_ids[L3T_MAX_SPEC];
    if (!rt_llama3_cuda(c, st->cu.cuMemcpyDtoH_v2(out_ids, out_slot->dev_ptr, (size_t)B * sizeof(int32_t)),
                        "pipelined argmax download")) {
        rt_nccl_abort_comm(xp);
        return false;
    }
    uint64_t t_compute_done = rt_llama3_time_us();
    int32_t first_tok = out_ids[valid_cnt - 1];
    m->step = n_tokens;
    if (!m->spec) m->input_tokens[0] = first_tok;
    m->have_logits = true;

    /* Send 16B completion footer carrying first_tok on kv_stream to commit the pipelined transfer. */
    if (kv_as_kvx_make_ftr(first_tok, n_tokens, 0, (uint8_t *)&g_kvx.host_ftr, (int64_t)sizeof(g_kvx.host_ftr)) != 0 ||
        st->cu.cuMemcpyHtoDAsync_v2(g_kvx.dev_hdr + 32u, &g_kvx.host_ftr, sizeof(g_kvx.host_ftr), ks) != CUDA_SUCCESS) {
        rt_nccl_abort_comm(xp);
        return rt_llama3_error(c, "ERR_DIST_NCCL", "pipelined footer ncclSend failed");
    }
    if (!rt_kvx_p2p(xp, g_kvx.dev_hdr + 32u, sizeof(g_kvx.host_ftr), peer, ks, false, -1,
                    errcode, errbuf, errsz, "pipelined footer ncclSend failed"))
        return false;
    if (!rt_kvx_wait_stream(st, xp, ks, "LLAMA3_KV_PREFILL_PIPE(kv)", errcode, errbuf, errsz)) return false;

    uint64_t t_total_done = rt_llama3_time_us();
    uint64_t total_us = t_total_done - t0, compute_us = t_compute_done - t0;
    uint64_t exposed_us = t_total_done > t_compute_done ? (t_total_done - t_compute_done) : 0u;
    uint64_t bytes_sent = g.payload_bytes + sizeof(g_kvx.host_hdr) + sizeof(g_kvx.host_ftr);
    g_kvx.xfer_count++;
    g_kvx.total_bytes += bytes_sent;
    snprintf(reply, rsz, "%" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %d",
             total_us, compute_us, exposed_us, bytes_sent, (int)first_tok);
    return true;
}

static bool rt_kvx_recv_pipe(RtState *st, RtLlama3Model *m, char **args, char *reply, size_t rsz,
                             char *errcode, char *errbuf, size_t errsz) {
    if (g_kvx.async_pending)
        return rt_kvx_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                           "cannot run pipelined recv while async receive is pending");
    int pg_id = -1, peer = -1, dst_seq = -1, set_step = 0;
    if (!rt_xf_int(args[0], 0, RT_MAX_DIST_GROUPS - 1, &pg_id) ||
        !rt_xf_int(args[1], 0, RT_DIST_MAX_WORLD - 1, &peer) ||
        !rt_xf_int(args[2], 0, LLAMA3_MAX_BATCH - 1, &dst_seq) ||
        !rt_xf_int(args[3], 0, 1, &set_step))
        return rt_kvx_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "invalid LLAMA3_KV_RECV_PIPE arguments");
    RtDistGroup *pg = rt_kvx_group(st, pg_id, peer, errcode, errbuf, errsz);
    if (!pg || !rt_kvx_ensure_init(st, errcode, errbuf, errsz)) return false;

    uint64_t t0 = rt_llama3_time_us();
    CUstream ks = g_kvx.kv_stream;
    RtKvXferHdr hdr;
    memset(&hdr, 0, sizeof(hdr));
    if (!rt_kvx_p2p(pg, g_kvx.dev_hdr, sizeof(hdr), peer, ks, true, -1, errcode, errbuf, errsz, "pipelined recv header failed") ||
        !rt_kvx_wait_stream(st, pg, ks, "LLAMA3_KV_RECV_PIPE(hdr)", errcode, errbuf, errsz))
        return false;
    if (st->cu.cuMemcpyDtoH_v2(&hdr, g_kvx.dev_hdr, sizeof(hdr)) != CUDA_SUCCESS)
        return rt_kvx_fail(errcode, "ERR_CUDA", errbuf, errsz, "pipelined recv header DtoH failed");
    RtKvxGeomOut g;
    uint32_t spl = 0;
    if (!rt_kvx_check_hdr(m, &hdr, true, errcode, errbuf, errsz) ||
        !rt_kvx_geom(m, dst_seq, (int)hdr.n_blocks, (int)hdr.wire_kv, &g, errcode, errbuf, errsz) ||
        !rt_kvx_ensure_stage(st, (size_t)g.pipe_bytes, errcode, errbuf, errsz) ||
        !rt_kvx_upload_tables(st, m, dst_seq, (int)hdr.n_blocks, (int)hdr.wire_kv, true, &spl, errcode, errbuf, errsz))
        return false;

    for (int l = 0; l < m->shape.layers; ++l) {
        CUdeviceptr slot_ptr = g_kvx.stage_buf + (uint64_t)(l % RT_KVX_PIPE_DEPTH) * g.layer_total_bytes;
        if (!rt_kvx_p2p(pg, slot_ptr, (size_t)g.layer_total_bytes, peer, ks, true, l,
                        errcode, errbuf, errsz, "pipelined recv layer failed") ||
            !rt_kvx_launch_layers(st, m, (int)hdr.n_blocks, l, 1, spl, (int)hdr.wire_kv,
                                  true, slot_ptr, ks, errcode, errbuf, errsz))
            return false;
    }

    RtKvXferFtr ftr;
    memset(&ftr, 0, sizeof(ftr));
    if (!rt_kvx_p2p(pg, g_kvx.dev_hdr + 32u, sizeof(ftr), peer, ks, true, -1,
                    errcode, errbuf, errsz, "pipelined recv footer failed") ||
        !rt_kvx_wait_stream(st, pg, ks, "LLAMA3_KV_RECV_PIPE(kv)", errcode, errbuf, errsz))
        return false;
    if (st->cu.cuMemcpyDtoH_v2(&ftr, g_kvx.dev_hdr + 32u, sizeof(ftr)) != CUDA_SUCCESS)
        return rt_kvx_fail(errcode, "ERR_CUDA", errbuf, errsz, "pipelined recv footer DtoH failed");
    if (kv_as_kvx_check_ftr((const uint8_t *)&ftr, (int64_t)sizeof(ftr), hdr.n_tokens, m->shape.vocab) != 0) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "pipelined KV footer invalid (magic=%08x n_tok=%u first=%u)",
                 ftr.magic, ftr.n_tokens, ftr.first_tok);
        return false;
    }
    if (set_step && !rt_kvx_apply_step(st, m, dst_seq, (int)hdr.n_tokens, (int)ftr.first_tok, errcode, errbuf, errsz))
        return false;

    uint64_t elapsed = rt_llama3_time_us() - t0;
    uint64_t bytes_recv = g.payload_bytes + sizeof(hdr) + sizeof(ftr);
    g_kvx.xfer_count++;
    g_kvx.total_bytes += bytes_recv;
    snprintf(reply, rsz, "%" PRIu64 " %" PRIu64 " %u %u %u", elapsed, bytes_recv, hdr.n_tokens, ftr.first_tok, hdr.wire_kv);
    return true;
}

/* -------------------------------------------------------------------------
 * Dispatcher (hooked right before rt_llama3_try_dispatch in alien_ml_rt.c)
 * ------------------------------------------------------------------------- */
static int rt_kvx_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                               char *reply, size_t rsz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "LLAMA3_KV_", 10) != 0 && strcmp(verb, "LLAMA3_CLOSE") != 0) return 0;
    int argc = ntoks - 3;
    int64_t vid = kv_as_kvx_classify_verb((const uint8_t *)verb, rt_kvx_bounded_len(verb, 32), argc);
    if (vid == 0) return 0;
    /* Free KV transfer staging whenever the model closes so VRAM returns to baseline. */
    if (vid == 1) {
        if (!st->cu.is_capturing) rt_kvx_release_staging(st);
        return 0; /* fall through to rt_llama3_try_dispatch */
    }
    if (st->cu.is_capturing) {
        rt_kvx_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "LLAMA3_KV_* verbs are not allowed during CUDA Graph capture");
        return -1;
    }
    char **args = toks + 3;
    if (vid == 2) {
        if (!rt_kvx_check_owner(st, errcode, errbuf, errsz)) return -1;
        snprintf(reply, rsz, "%" PRIu64 " %" PRIu64 " %zu %d",
                 g_kvx.xfer_count, g_kvx.total_bytes, g_kvx.stage_cap, g_kvx.async_pending ? 1 : 0);
        return 1;
    }
    if (vid == 3) return rt_kvx_recv_poll(st, reply, rsz, errcode, errbuf, errsz) ? 1 : -1;

    RtLlama3Model *m = st->llama3_model;
    if (!m) { rt_kvx_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "LLAMA3_KV_* requires an active Llama-3 model"); return -1; }
    switch (vid) {
        case 4: return rt_kvx_send(st, m, args, reply, rsz, errcode, errbuf, errsz) ? 1 : -1;
        case 5: return rt_kvx_recv(st, m, args, reply, rsz, errcode, errbuf, errsz) ? 1 : -1;
        case 6: return rt_kvx_recv_async(st, m, args, reply, rsz, errcode, errbuf, errsz) ? 1 : -1;
        case 7: return rt_kvx_recv_commit(st, m, args, reply, rsz, errcode, errbuf, errsz) ? 1 : -1;
        case 8: return rt_kvx_prefill_pipe(st, m, args, argc, reply, rsz, errcode, errbuf, errsz) ? 1 : -1;
        case 9: return rt_kvx_recv_pipe(st, m, args, reply, rsz, errcode, errbuf, errsz) ? 1 : -1;
        default:
            rt_kvx_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "invalid LLAMA3_KV_* verb or argument count");
            return -1;
    }
}

#endif /* ALIEN_ML_RT_CUDA_KV_XFER_H */
