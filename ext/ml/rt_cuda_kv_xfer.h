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

#define RT_KVX_HDR_MAGIC  0x4B565831u /* "KVX1" */
#define RT_KVX_FTR_MAGIC  0x4B564631u /* "KVF1" */
#define RT_KVX_PIPE_DEPTH 4
#define RT_KVX_MAX_SEGS   (LLAMA3_MAX_LAYERS * 4)

typedef struct {
    uint32_t magic;
    uint32_t layers;
    uint32_t n_blocks;
    uint32_t n_tokens;
    uint32_t first_tok;
    uint32_t wire_kv;
    uint32_t hkv_local;
    uint32_t dh;
} RtKvXferHdr;

typedef struct {
    uint32_t magic;
    uint32_t first_tok;
    uint32_t n_tokens;
    uint32_t flags;
} RtKvXferFtr;

_Static_assert(sizeof(RtKvXferHdr) == 32, "RtKvXferHdr wire size");
_Static_assert(sizeof(RtKvXferFtr) == 16, "RtKvXferFtr wire size");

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

static inline bool rt_kvx_check_owner(const RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (g_kvx.owner && g_kvx.owner != st) {
        strcpy(errcode, "ERR_BUSY");
        snprintf(errbuf, errsz, "KV transfer engine is currently owned by another live session");
        return false;
    }
    return true;
}

static bool rt_kvx_ensure_init(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (g_kvx.ready && (!g_kvx.owner || g_kvx.owner == st) && g_kvx.ctx == st->cu.ctx) return true;
    if (!rt_kvx_check_owner(st, errcode, errbuf, errsz)) return false;
    if (g_kvx.ready) rt_kvx_cleanup(st);
    if (!st || !st->is_cuda || !st->cu.loaded) {
        strcpy(errcode, "ERR_UNSUPPORTED");
        snprintf(errbuf, errsz, "KV transfer requires an active CUDA session");
        return false;
    }
    rt_nccl_p2p_resolve(st);
    if (!g_nccl_p2p.p2p_ok || !g_nccl_p2p.cuStreamQuery || !g_nccl_p2p.cuEventQuery) {
        strcpy(errcode, "ERR_UNSUPPORTED");
        snprintf(errbuf, errsz, "KV transfer requires NCCL P2P and CUDA query symbols");
        return false;
    }
    if (!st->cu.cuModuleLoadDataEx || !st->cu.cuModuleGetFunction ||
        !st->cu.cuEventCreate || !st->cu.cuEventRecord ||
        !st->cu.cuMemcpyHtoDAsync_v2 || !st->cu.cuMemcpyDtoHAsync_v2) {
        strcpy(errcode, "ERR_UNSUPPORTED");
        snprintf(errbuf, errsz, "KV transfer missing required CUDA driver symbols");
        return false;
    }
    if (!st->cu.dl_handle) {
        strcpy(errcode, "ERR_UNSUPPORTED");
        snprintf(errbuf, errsz, "KV transfer requires loaded CUDA driver handle");
        return false;
    }
    void *s_cr = dlsym(st->cu.dl_handle, "cuStreamCreateWithPriority");
    void *s_pr = dlsym(st->cu.dl_handle, "cuCtxGetStreamPriorityRange");
    void *s_we = dlsym(st->cu.dl_handle, "cuStreamWaitEvent");
    if (!s_cr || !s_we) {
        strcpy(errcode, "ERR_UNSUPPORTED");
        snprintf(errbuf, errsz, "KV transfer requires multi-stream CUDA driver symbols");
        return false;
    }
    memcpy(&g_kvx.cuStreamCreateWithPriority, &s_cr, sizeof(s_cr));
    if (s_pr) memcpy(&g_kvx.cuCtxGetStreamPriorityRange, &s_pr, sizeof(s_pr));
    memcpy(&g_kvx.cuStreamWaitEvent, &s_we, sizeof(s_we));
    int prio_lo = 0, prio_hi = 0;
    if (g_kvx.cuCtxGetStreamPriorityRange)
        (void)g_kvx.cuCtxGetStreamPriorityRange(&prio_lo, &prio_hi);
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
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "KV transfer PTX function lookup failed");
        return false;
    }
    if (g_kvx.cuStreamCreateWithPriority(&g_kvx.kv_stream, RT_CU_STREAM_NON_BLOCKING, prio_hi) != CUDA_SUCCESS ||
        !g_kvx.kv_stream) {
        rt_kvx_cleanup(st);
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "KV transfer non-blocking stream creation failed");
        return false;
    }
    for (int i = 0; i < LLAMA3_MAX_LAYERS; ++i) {
        if (st->cu.cuEventCreate(&g_kvx.layer_ev[i], 2u /* CU_EVENT_DISABLE_TIMING */) != CUDA_SUCCESS) {
            rt_kvx_cleanup(st);
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "KV transfer layer event creation failed");
            return false;
        }
    }
    for (int i = 0; i < RT_KVX_PIPE_DEPTH; ++i) {
        if (st->cu.cuEventCreate(&g_kvx.slot_ev[i], 2u) != CUDA_SUCCESS) {
            rt_kvx_cleanup(st);
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "KV transfer slot event creation failed");
            return false;
        }
    }
    if (st->cu.cuEventCreate(&g_kvx.async_done_ev, 2u) != CUDA_SUCCESS) {
        rt_kvx_cleanup(st);
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "KV transfer async event creation failed");
        return false;
    }
    size_t meta_bytes = (size_t)RT_KVX_MAX_SEGS * sizeof(uint64_t);
    if (st->cu.cuMemAlloc_v2(&g_kvx.dev_ptrs, meta_bytes) != CUDA_SUCCESS ||
        st->cu.cuMemAlloc_v2(&g_kvx.dev_offs, meta_bytes) != CUDA_SUCCESS ||
        st->cu.cuMemAlloc_v2(&g_kvx.dev_lens, meta_bytes) != CUDA_SUCCESS ||
        st->cu.cuMemAlloc_v2(&g_kvx.dev_hdr, 64u) != CUDA_SUCCESS) {
        rt_kvx_cleanup(st);
        strcpy(errcode, "ERR_OOM");
        snprintf(errbuf, errsz, "KV transfer metadata allocation failed");
        return false;
    }
    g_kvx.ctx = st->cu.ctx;
    g_kvx.ready = true;
    return true;
}

static bool rt_kvx_ensure_stage(RtState *st, size_t need, char *errcode, char *errbuf, size_t errsz) {
    if (need == 0) return true;
    size_t aligned = (need + 4095u) & ~(size_t)4095u;
    if (aligned < need) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "KV staging buffer size overflow");
        return false;
    }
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
    int64_t timeout = (pg && pg->timeout_ms > 0) ? (int64_t)pg->timeout_ms : 15000;
    const char *ov = getenv("ALIEN_ML_NCCL_TIMEOUT_MS");
    if (ov && ov[0] != '\0') {
        char *end = NULL;
        long long v = strtoll(ov, &end, 10);
        if (end && *end == '\0' && v >= 0) timeout = (int64_t)(v > INT_MAX ? INT_MAX : v);
    }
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
    if (peer < 0 || peer >= pg->world_size || peer == pg->rank) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "KV transfer peer %d invalid for pg %d (rank %d, world %d)",
                 peer, pg_id, pg->rank, pg->world_size);
        return NULL;
    }
    return pg;
}

/* Computes exact per-layer byte sizes and sequence offsets for wire_kv; validates overflow and 16B alignment. */
static bool rt_kvx_geom(const RtLlama3Model *m, int seq, int n_blocks, int wire_kv,
                        uint64_t *seq_kv_off, uint64_t *seq_sc_off,
                        uint64_t *layer_kv_bytes, uint64_t *layer_sc_bytes, uint64_t *layer_total_bytes,
                        char *errcode, char *errbuf, size_t errsz) {
    int seqs = m->spec ? 1 : m->batch;
    if (seq < 0 || seq >= seqs || n_blocks < 1 || n_blocks > m->blocks) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "KV transfer seq=%d or n_blocks=%d out of range (seqs=%d blocks=%d)",
                 seq, n_blocks, seqs, m->blocks);
        return false;
    }
    if (wire_kv != L3T_KV_BF16 && wire_kv != L3T_KV_INT8 && wire_kv != L3T_KV_FP8) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "KV transfer unsupported wire dtype %d", wire_kv);
        return false;
    }
    if (m->world < 1 || m->shape.kv % m->world != 0) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "KV transfer invalid TP world %d", m->world);
        return false;
    }
    uint64_t hkv = (uint64_t)(m->shape.kv / m->world);
    uint64_t dh = (uint64_t)m->shape.dh;
    uint64_t local_elem = (m->kv_dtype == L3T_KV_BF16) ? 2u : 1u;
    uint64_t wire_elem = (wire_kv == L3T_KV_BF16) ? 2u : 1u;
    uint64_t local_blk_kv = hkv * (uint64_t)RT_PA_BLOCK * dh * local_elem;
    uint64_t wire_blk_kv = hkv * (uint64_t)RT_PA_BLOCK * dh * wire_elem;
    uint64_t blk_sc = hkv * (uint64_t)RT_PA_BLOCK * 2u; /* f16 scales */

    uint64_t s_kv = (uint64_t)seq * (uint64_t)m->blocks * local_blk_kv;
    uint64_t s_sc = (uint64_t)seq * (uint64_t)m->blocks * blk_sc;
    uint64_t l_kv = (uint64_t)n_blocks * wire_blk_kv;
    uint64_t l_sc = (wire_kv == L3T_KV_BF16) ? 0u : ((uint64_t)n_blocks * blk_sc);
    uint64_t local_copy_kv = (uint64_t)n_blocks * local_blk_kv;

    if ((s_kv & 15u) || (l_kv & 15u) || (l_sc & 15u) || (m->kv_dtype != L3T_KV_BF16 && (s_sc & 15u))) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "KV transfer slice is not 16-byte aligned");
        return false;
    }
    if (s_kv + local_copy_kv > (uint64_t)m->layer[0].keys.nbytes ||
        s_kv + local_copy_kv > (uint64_t)m->layer[0].values.nbytes) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "KV transfer exceeds layer KV pool bounds");
        return false;
    }
    if (m->kv_dtype != L3T_KV_BF16 &&
        (s_sc + (uint64_t)n_blocks * blk_sc > (uint64_t)m->layer[0].kscale.nbytes ||
         s_sc + (uint64_t)n_blocks * blk_sc > (uint64_t)m->layer[0].vscale.nbytes)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "KV transfer exceeds layer scale pool bounds");
        return false;
    }
    uint64_t l_tot = 2u * l_kv + 2u * l_sc;
    if (l_tot / (uint64_t)n_blocks < 2u * wire_blk_kv) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "KV transfer byte size overflow");
        return false;
    }
    *seq_kv_off = s_kv;
    *seq_sc_off = s_sc;
    *layer_kv_bytes = l_kv;
    *layer_sc_bytes = l_sc;
    *layer_total_bytes = l_tot;
    return true;
}

/* Pre-uploads per-layer segment tables for all m->shape.layers once (zero HtoD in layer loops).
 * For native wire_kv == m->kv_dtype: segs_per_layer = 2 (BF16) or 4 (INT8/FP8); offsets inside
 * each layer are either cumulative (bulk: flat_buf holds all layers) or layer-local (per-layer
 * ring slot holds 1 layer). For BF16<->FP8 wire compression: segs_per_layer = 2 (K, V). */
static bool rt_kvx_upload_tables(RtState *st, const RtLlama3Model *m, int seq, int n_blocks,
                                 int wire_kv, bool per_layer_slot, uint32_t *out_spl,
                                 char *errcode, char *errbuf, size_t errsz) {
    uint64_t s_kv = 0, s_sc = 0, l_kv = 0, l_sc = 0, l_tot = 0;
    if (!rt_kvx_geom(m, seq, n_blocks, wire_kv, &s_kv, &s_sc, &l_kv, &l_sc, &l_tot, errcode, errbuf, errsz))
        return false;
    uint64_t h_ptrs[RT_KVX_MAX_SEGS], h_offs[RT_KVX_MAX_SEGS], h_lens[RT_KVX_MAX_SEGS];
    uint32_t nsegs = 0;
    if (wire_kv == m->kv_dtype) {
        *out_spl = (wire_kv == L3T_KV_BF16) ? 2u : 4u;
        uint64_t cur = 0;
        for (int i = 0; i < m->shape.layers; ++i) {
            if (per_layer_slot) cur = 0;
            const RtLlama3Layer *l = &m->layer[i];
            h_ptrs[nsegs] = l->keys.dev_ptr + s_kv;   h_offs[nsegs] = cur; h_lens[nsegs] = l_kv; cur += l_kv; nsegs++;
            h_ptrs[nsegs] = l->values.dev_ptr + s_kv; h_offs[nsegs] = cur; h_lens[nsegs] = l_kv; cur += l_kv; nsegs++;
            if (wire_kv != L3T_KV_BF16) {
                h_ptrs[nsegs] = l->kscale.dev_ptr + s_sc; h_offs[nsegs] = cur; h_lens[nsegs] = l_sc; cur += l_sc; nsegs++;
                h_ptrs[nsegs] = l->vscale.dev_ptr + s_sc; h_offs[nsegs] = cur; h_lens[nsegs] = l_sc; cur += l_sc; nsegs++;
            }
        }
    } else if (m->kv_dtype == L3T_KV_BF16 && wire_kv == L3T_KV_FP8) {
        *out_spl = 2u;
        uint64_t cur = 0;
        for (int i = 0; i < m->shape.layers; ++i) {
            if (per_layer_slot) cur = 0;
            const RtLlama3Layer *l = &m->layer[i];
            uint64_t k_off = cur; cur += l_kv;
            uint64_t v_off = cur; cur += l_kv;
            uint64_t ks_off = cur; cur += l_sc;
            uint64_t vs_off = cur; cur += l_sc;
            h_ptrs[nsegs] = l->keys.dev_ptr + s_kv;   h_offs[nsegs] = k_off; h_lens[nsegs] = ks_off; nsegs++;
            h_ptrs[nsegs] = l->values.dev_ptr + s_kv; h_offs[nsegs] = v_off; h_lens[nsegs] = vs_off; nsegs++;
        }
    } else {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "KV transfer dtype mismatch: local=%d wire=%d", m->kv_dtype, wire_kv);
        return false;
    }
    size_t mb = (size_t)nsegs * sizeof(uint64_t);
    if (st->cu.cuMemcpyHtoD_v2(g_kvx.dev_ptrs, h_ptrs, mb) != CUDA_SUCCESS ||
        st->cu.cuMemcpyHtoD_v2(g_kvx.dev_offs, h_offs, mb) != CUDA_SUCCESS ||
        st->cu.cuMemcpyHtoD_v2(g_kvx.dev_lens, h_lens, mb) != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "KV transfer metadata table upload failed");
        return false;
    }
    return true;
}

/* Launches pack or unpack for layers [l0, l0 + nlayers) using pre-uploaded tables (zero HtoD). */
static bool rt_kvx_launch_layers(RtState *st, const RtLlama3Model *m, int n_blocks,
                                 int l0, int nlayers, uint32_t spl, int wire_kv, bool is_unpack,
                                 CUdeviceptr flat_buf, CUstream stream,
                                 char *errcode, char *errbuf, size_t errsz) {
    if (l0 < 0 || nlayers < 1 || l0 + nlayers > m->shape.layers) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "KV transfer layer range [%d, %d) out of bounds", l0, l0 + nlayers);
        return false;
    }
    uint32_t nsegs = (uint32_t)nlayers * spl;
    uint64_t meta_off = (uint64_t)(uint32_t)l0 * (uint64_t)spl * sizeof(uint64_t);
    CUdeviceptr p_ptrs = g_kvx.dev_ptrs + meta_off;
    CUdeviceptr p_offs = g_kvx.dev_offs + meta_off;
    CUdeviceptr p_lens = g_kvx.dev_lens + meta_off;

    if (wire_kv == m->kv_dtype) {
        uint64_t hkv = (uint64_t)(m->shape.kv / m->world);
        uint64_t elem = (wire_kv == L3T_KV_BF16) ? 2u : 1u;
        uint64_t l_kv = (uint64_t)n_blocks * hkv * (uint64_t)RT_PA_BLOCK * (uint64_t)m->shape.dh * elem;
        uint32_t mode = is_unpack ? 1u : 0u;
        uint32_t tiles = nsegs >= 64u ? 2u : (nsegs >= 16u ? 8u : 32u);
        uint64_t max_vecs = (l_kv >> 4u);
        uint32_t need_tiles = (uint32_t)((max_vecs + 255u) / 256u);
        if (need_tiles < 1u) need_tiles = 1u;
        if (tiles > need_tiles) tiles = need_tiles;
        void *params[6] = { &p_ptrs, &p_offs, &p_lens, &flat_buf, &nsegs, &mode };
        CUresult cr = st->cu.cuLaunchKernel(g_kvx.fn_copy_segs, nsegs, tiles, 1u, 256u, 1u, 1u, 0, stream, params, NULL);
        if (cr != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "alien_kvx_copy_segs launch failed: %d", (int)cr);
            return false;
        }
        st->cuda_launches++;
        return true;
    }
    uint32_t nrows = (uint32_t)((uint64_t)n_blocks * (uint64_t)(m->shape.kv / m->world) * (uint64_t)RT_PA_BLOCK);
    uint32_t dh = (uint32_t)m->shape.dh;
    uint32_t tiles = (nrows + 3u) / 4u;
    if (tiles > 32u) tiles = 32u;
    if (tiles < 1u) tiles = 1u;
    CUfunction fn = is_unpack ? g_kvx.fn_fp8_to_bf16 : g_kvx.fn_bf16_to_fp8;
    void *params[7] = { &p_ptrs, &p_offs, &p_lens, &flat_buf, &nsegs, &nrows, &dh };
    CUresult cr = st->cu.cuLaunchKernel(fn, nsegs, tiles, 1u, 128u, 1u, 1u, 0, stream, params, NULL);
    if (cr != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "KV wire-FP8 kernel launch failed: %d", (int)cr);
        return false;
    }
    st->cuda_launches++;
    return true;
}

/* Validates a received RtKvXferHdr against the local Decode model. */
static bool rt_kvx_check_hdr(const RtLlama3Model *m, const RtKvXferHdr *h, bool allow_zero_tok,
                             char *errcode, char *errbuf, size_t errsz) {
    uint32_t exp_hkv = (uint32_t)(m->shape.kv / m->world);
    if (h->magic != RT_KVX_HDR_MAGIC || h->layers != (uint32_t)m->shape.layers ||
        h->hkv_local != exp_hkv || h->dh != (uint32_t)m->shape.dh) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "KV header mismatch (magic=%08x layers=%u hkv=%u dh=%u)",
                 h->magic, h->layers, h->hkv_local, h->dh);
        return false;
    }
    if (h->n_tokens < 1u || h->n_tokens > (uint32_t)m->capacity) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "KV header n_tokens=%u outside capacity %d", h->n_tokens, m->capacity);
        return false;
    }
    uint32_t exp_blocks = (h->n_tokens + (uint32_t)RT_PA_BLOCK - 1u) / (uint32_t)RT_PA_BLOCK;
    if (h->n_blocks != exp_blocks || h->n_blocks > (uint32_t)m->blocks) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "KV header n_blocks=%u inconsistent (expected %u, cap %d)",
                 h->n_blocks, exp_blocks, m->blocks);
        return false;
    }
    if (!allow_zero_tok && h->first_tok >= (uint32_t)m->shape.vocab) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "KV header first_tok=%u outside vocab %d", h->first_tok, m->shape.vocab);
        return false;
    }
    if (h->wire_kv != (uint32_t)L3T_KV_BF16 && h->wire_kv != (uint32_t)L3T_KV_INT8 &&
        h->wire_kv != (uint32_t)L3T_KV_FP8) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "KV header unsupported wire_kv=%u", h->wire_kv);
        return false;
    }
    return true;
}

/* Updates Decode model step & pending input token after receiving KV into dst_seq. */
static bool rt_kvx_apply_step(RtState *st, RtLlama3Model *m, int dst_seq, int n_tokens, int first_tok,
                              char *errcode, char *errbuf, size_t errsz) {
    if (dst_seq < 0 || dst_seq >= m->batch || first_tok < 0 || first_tok >= m->shape.vocab ||
        n_tokens < 1 || n_tokens > m->capacity) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "KV apply_step invalid dst_seq=%d n_tokens=%d first_tok=%d",
                 dst_seq, n_tokens, first_tok);
        return false;
    }
    m->input_tokens[dst_seq] = (int32_t)first_tok;
    size_t tbytes = (size_t)m->batch * sizeof(int32_t);
    if (st->cu.cuMemcpyHtoD_v2(m->tokens.dev_ptr, m->input_tokens, tbytes) != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "KV apply_step token upload failed");
        return false;
    }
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
    if (g_kvx.async_pending) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "KV transfer cannot send while an async receive is pending");
        return false;
    }
    int pg_id = -1, peer = -1, src_seq = -1, n_tokens = 0, first_tok = 0;
    if (!rt_xf_int(args[0], 0, RT_MAX_DIST_GROUPS - 1, &pg_id) ||
        !rt_xf_int(args[1], 0, RT_DIST_MAX_WORLD - 1, &peer) ||
        !rt_xf_int(args[2], 0, LLAMA3_MAX_BATCH - 1, &src_seq) ||
        !rt_xf_int(args[3], 1, m->capacity, &n_tokens) ||
        !rt_xf_int(args[4], 0, m->shape.vocab - 1, &first_tok)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "invalid LLAMA3_KV_SEND arguments");
        return false;
    }
    bool is_layer = strcmp(args[5], "layer") == 0;
    bool wire_fp8 = strcmp(args[5], "bulk_fp8") == 0;
    if (!is_layer && !wire_fp8 && strcmp(args[5], "bulk") != 0) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "LLAMA3_KV_SEND mode must be bulk, bulk_fp8, or layer");
        return false;
    }
    int wire_kv = wire_fp8 ? L3T_KV_FP8 : m->kv_dtype;
    if (wire_fp8 && m->kv_dtype == L3T_KV_INT8) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "LLAMA3_KV_SEND bulk_fp8 requires bf16 or fp8 local KV");
        return false;
    }
    RtDistGroup *pg = rt_kvx_group(st, pg_id, peer, errcode, errbuf, errsz);
    if (!pg || !rt_kvx_ensure_init(st, errcode, errbuf, errsz)) return false;

    int n_blocks = (n_tokens + RT_PA_BLOCK - 1) / RT_PA_BLOCK;
    uint64_t s_kv = 0, s_sc = 0, l_kv = 0, l_sc = 0, l_tot = 0;
    if (!rt_kvx_geom(m, src_seq, n_blocks, wire_kv, &s_kv, &s_sc, &l_kv, &l_sc, &l_tot, errcode, errbuf, errsz))
        return false;
    uint64_t payload_bytes = 0, pipe_bytes = 0;
    if (__builtin_mul_overflow(l_tot, (uint64_t)m->shape.layers, &payload_bytes) ||
        __builtin_mul_overflow(l_tot, (uint64_t)RT_KVX_PIPE_DEPTH, &pipe_bytes)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "KV payload byte overflow");
        return false;
    }
    size_t stage_need = is_layer ? (size_t)pipe_bytes : (size_t)payload_bytes;
    if (!rt_kvx_ensure_stage(st, stage_need, errcode, errbuf, errsz)) return false;

    uint32_t spl = 0;
    if (!rt_kvx_upload_tables(st, m, src_seq, n_blocks, wire_kv, is_layer, &spl, errcode, errbuf, errsz))
        return false;

    /* Order kv_stream after all compute queued on st->cu.stream (non-blocking GPU event). */
    if (st->cu.cuEventRecord(g_kvx.layer_ev[0], st->cu.stream) != CUDA_SUCCESS ||
        g_kvx.cuStreamWaitEvent(g_kvx.kv_stream, g_kvx.layer_ev[0], 0) != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "KV send stream fence failed");
        return false;
    }

    uint64_t t0 = rt_llama3_time_us();
    g_kvx.host_hdr = (RtKvXferHdr){
        RT_KVX_HDR_MAGIC, (uint32_t)m->shape.layers, (uint32_t)n_blocks, (uint32_t)n_tokens,
        (uint32_t)first_tok, (uint32_t)wire_kv, (uint32_t)(m->shape.kv / m->world), (uint32_t)m->shape.dh
    };
    if (st->cu.cuMemcpyHtoDAsync_v2(g_kvx.dev_hdr, &g_kvx.host_hdr, sizeof(g_kvx.host_hdr), g_kvx.kv_stream) != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "KV send header HtoD failed");
        return false;
    }
    bool ok = g_nccl_p2p.ncclGroupStart() == ncclSuccess &&
              g_nccl_p2p.ncclSend((const void *)(uintptr_t)g_kvx.dev_hdr, sizeof(g_kvx.host_hdr), ncclUint8,
                                  peer, pg->nccl_comm, g_kvx.kv_stream) == ncclSuccess &&
              g_nccl_p2p.ncclGroupEnd() == ncclSuccess;
    if (!ok) {
        rt_nccl_abort_comm(pg);
        strcpy(errcode, "ERR_DIST_NCCL");
        snprintf(errbuf, errsz, "KV send header ncclSend failed");
        return false;
    }

    if (!is_layer) {
        if (!rt_kvx_launch_layers(st, m, n_blocks, 0, m->shape.layers, spl, wire_kv, false,
                                  g_kvx.stage_buf, g_kvx.kv_stream, errcode, errbuf, errsz))
            return false;
        ok = g_nccl_p2p.ncclGroupStart() == ncclSuccess &&
             g_nccl_p2p.ncclSend((const void *)(uintptr_t)g_kvx.stage_buf, (size_t)payload_bytes, ncclUint8,
                                 peer, pg->nccl_comm, g_kvx.kv_stream) == ncclSuccess &&
             g_nccl_p2p.ncclGroupEnd() == ncclSuccess;
        if (!ok) {
            rt_nccl_abort_comm(pg);
            strcpy(errcode, "ERR_DIST_NCCL");
            snprintf(errbuf, errsz, "KV bulk ncclSend failed");
            return false;
        }
    } else {
        for (int l = 0; l < m->shape.layers; ++l) {
            CUdeviceptr slot_ptr = g_kvx.stage_buf + (uint64_t)(l % RT_KVX_PIPE_DEPTH) * l_tot;
            if (!rt_kvx_launch_layers(st, m, n_blocks, l, 1, spl, wire_kv, false,
                                      slot_ptr, g_kvx.kv_stream, errcode, errbuf, errsz))
                return false;
            ok = g_nccl_p2p.ncclGroupStart() == ncclSuccess &&
                 g_nccl_p2p.ncclSend((const void *)(uintptr_t)slot_ptr, (size_t)l_tot, ncclUint8,
                                     peer, pg->nccl_comm, g_kvx.kv_stream) == ncclSuccess &&
                 g_nccl_p2p.ncclGroupEnd() == ncclSuccess;
            if (!ok) {
                rt_nccl_abort_comm(pg);
                strcpy(errcode, "ERR_DIST_NCCL");
                snprintf(errbuf, errsz, "KV layer %d ncclSend failed", l);
                return false;
            }
        }
    }
    if (!rt_kvx_wait_stream(st, pg, g_kvx.kv_stream, "LLAMA3_KV_SEND", errcode, errbuf, errsz))
        return false;
    uint64_t elapsed = rt_llama3_time_us() - t0;
    uint64_t total_sent = payload_bytes + sizeof(g_kvx.host_hdr);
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
    if (g_kvx.async_pending) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "KV transfer cannot recv while an async receive is pending");
        return false;
    }
    int pg_id = -1, peer = -1, dst_seq = -1, set_step = 0;
    if (!rt_xf_int(args[0], 0, RT_MAX_DIST_GROUPS - 1, &pg_id) ||
        !rt_xf_int(args[1], 0, RT_DIST_MAX_WORLD - 1, &peer) ||
        !rt_xf_int(args[2], 0, LLAMA3_MAX_BATCH - 1, &dst_seq) ||
        !rt_xf_int(args[3], 0, 1, &set_step)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "invalid LLAMA3_KV_RECV arguments");
        return false;
    }
    bool is_layer = strcmp(args[4], "layer") == 0;
    if (!is_layer && strcmp(args[4], "bulk") != 0) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "LLAMA3_KV_RECV mode must be bulk or layer");
        return false;
    }
    RtDistGroup *pg = rt_kvx_group(st, pg_id, peer, errcode, errbuf, errsz);
    if (!pg || !rt_kvx_ensure_init(st, errcode, errbuf, errsz)) return false;

    uint64_t t0 = rt_llama3_time_us();
    bool ok = g_nccl_p2p.ncclGroupStart() == ncclSuccess &&
              g_nccl_p2p.ncclRecv((void *)(uintptr_t)g_kvx.dev_hdr, sizeof(RtKvXferHdr), ncclUint8,
                                  peer, pg->nccl_comm, g_kvx.kv_stream) == ncclSuccess &&
              g_nccl_p2p.ncclGroupEnd() == ncclSuccess;
    if (!ok) {
        rt_nccl_abort_comm(pg);
        strcpy(errcode, "ERR_DIST_NCCL");
        snprintf(errbuf, errsz, "KV recv header ncclRecv failed");
        return false;
    }
    RtKvXferHdr hdr;
    memset(&hdr, 0, sizeof(hdr));
    if (!rt_kvx_wait_stream(st, pg, g_kvx.kv_stream, "LLAMA3_KV_RECV(hdr)", errcode, errbuf, errsz))
        return false;
    if (st->cu.cuMemcpyDtoH_v2(&hdr, g_kvx.dev_hdr, sizeof(hdr)) != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "KV recv header DtoH failed");
        return false;
    }
    if (!rt_kvx_check_hdr(m, &hdr, false, errcode, errbuf, errsz)) return false;

    uint64_t s_kv = 0, s_sc = 0, l_kv = 0, l_sc = 0, l_tot = 0;
    if (!rt_kvx_geom(m, dst_seq, (int)hdr.n_blocks, (int)hdr.wire_kv,
                     &s_kv, &s_sc, &l_kv, &l_sc, &l_tot, errcode, errbuf, errsz))
        return false;
    uint64_t payload_bytes = 0, pipe_bytes = 0;
    if (__builtin_mul_overflow(l_tot, (uint64_t)m->shape.layers, &payload_bytes) ||
        __builtin_mul_overflow(l_tot, (uint64_t)RT_KVX_PIPE_DEPTH, &pipe_bytes)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "KV recv payload byte overflow");
        return false;
    }
    size_t stage_need = is_layer ? (size_t)pipe_bytes : (size_t)payload_bytes;
    uint32_t spl = 0;
    if (!rt_kvx_ensure_stage(st, stage_need, errcode, errbuf, errsz) ||
        !rt_kvx_upload_tables(st, m, dst_seq, (int)hdr.n_blocks, (int)hdr.wire_kv, is_layer, &spl,
                              errcode, errbuf, errsz))
        return false;

    if (!is_layer) {
        ok = g_nccl_p2p.ncclGroupStart() == ncclSuccess &&
             g_nccl_p2p.ncclRecv((void *)(uintptr_t)g_kvx.stage_buf, (size_t)payload_bytes, ncclUint8,
                                 peer, pg->nccl_comm, g_kvx.kv_stream) == ncclSuccess &&
             g_nccl_p2p.ncclGroupEnd() == ncclSuccess;
        if (!ok) {
            rt_nccl_abort_comm(pg);
            strcpy(errcode, "ERR_DIST_NCCL");
            snprintf(errbuf, errsz, "KV bulk ncclRecv failed");
            return false;
        }
        if (!rt_kvx_launch_layers(st, m, (int)hdr.n_blocks, 0, m->shape.layers, spl, (int)hdr.wire_kv,
                                  true, g_kvx.stage_buf, g_kvx.kv_stream, errcode, errbuf, errsz))
            return false;
    } else {
        for (int l = 0; l < m->shape.layers; ++l) {
            CUdeviceptr slot_ptr = g_kvx.stage_buf + (uint64_t)(l % RT_KVX_PIPE_DEPTH) * l_tot;
            ok = g_nccl_p2p.ncclGroupStart() == ncclSuccess &&
                 g_nccl_p2p.ncclRecv((void *)(uintptr_t)slot_ptr, (size_t)l_tot, ncclUint8,
                                     peer, pg->nccl_comm, g_kvx.kv_stream) == ncclSuccess &&
                 g_nccl_p2p.ncclGroupEnd() == ncclSuccess;
            if (!ok) {
                rt_nccl_abort_comm(pg);
                strcpy(errcode, "ERR_DIST_NCCL");
                snprintf(errbuf, errsz, "KV layer %d ncclRecv failed", l);
                return false;
            }
            if (!rt_kvx_launch_layers(st, m, (int)hdr.n_blocks, l, 1, spl, (int)hdr.wire_kv,
                                      true, slot_ptr, g_kvx.kv_stream, errcode, errbuf, errsz))
                return false;
        }
    }
    if (!rt_kvx_wait_stream(st, pg, g_kvx.kv_stream, "LLAMA3_KV_RECV", errcode, errbuf, errsz))
        return false;
    if (set_step && !rt_kvx_apply_step(st, m, dst_seq, (int)hdr.n_tokens, (int)hdr.first_tok, errcode, errbuf, errsz))
        return false;

    uint64_t elapsed = rt_llama3_time_us() - t0;
    uint64_t total_recv = payload_bytes + sizeof(hdr);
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
    if (g_kvx.async_pending) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "an async KV receive is already pending");
        return false;
    }
    int pg_id = -1, peer = -1, n_tokens = 0, wire_kv = 0;
    if (!rt_xf_int(args[0], 0, RT_MAX_DIST_GROUPS - 1, &pg_id) ||
        !rt_xf_int(args[1], 0, RT_DIST_MAX_WORLD - 1, &peer) ||
        !rt_xf_int(args[2], 1, m->capacity, &n_tokens) ||
        !rt_xf_int(args[3], 0, 2, &wire_kv)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "invalid LLAMA3_KV_RECV_ASYNC arguments");
        return false;
    }
    RtDistGroup *pg = rt_kvx_group(st, pg_id, peer, errcode, errbuf, errsz);
    if (!pg || !rt_kvx_ensure_init(st, errcode, errbuf, errsz)) return false;

    int n_blocks = (n_tokens + RT_PA_BLOCK - 1) / RT_PA_BLOCK;
    uint64_t s_kv = 0, s_sc = 0, l_kv = 0, l_sc = 0, l_tot = 0;
    if (!rt_kvx_geom(m, 0, n_blocks, wire_kv, &s_kv, &s_sc, &l_kv, &l_sc, &l_tot, errcode, errbuf, errsz))
        return false;
    uint64_t payload_bytes = 0;
    if (__builtin_mul_overflow(l_tot, (uint64_t)m->shape.layers, &payload_bytes)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "KV async recv payload byte overflow");
        return false;
    }
    if (!rt_kvx_ensure_stage(st, (size_t)payload_bytes, errcode, errbuf, errsz)) return false;

    g_kvx.async_start_us = rt_llama3_time_us();
    bool ok = g_nccl_p2p.ncclGroupStart() == ncclSuccess &&
              g_nccl_p2p.ncclRecv((void *)(uintptr_t)g_kvx.dev_hdr, sizeof(RtKvXferHdr), ncclUint8,
                                  peer, pg->nccl_comm, g_kvx.kv_stream) == ncclSuccess &&
              g_nccl_p2p.ncclGroupEnd() == ncclSuccess &&
              g_nccl_p2p.ncclGroupStart() == ncclSuccess &&
              g_nccl_p2p.ncclRecv((void *)(uintptr_t)g_kvx.stage_buf, (size_t)payload_bytes, ncclUint8,
                                  peer, pg->nccl_comm, g_kvx.kv_stream) == ncclSuccess &&
              g_nccl_p2p.ncclGroupEnd() == ncclSuccess;
    if (!ok || st->cu.cuEventRecord(g_kvx.async_done_ev, g_kvx.kv_stream) != CUDA_SUCCESS) {
        rt_nccl_abort_comm(pg);
        strcpy(errcode, "ERR_DIST_NCCL");
        snprintf(errbuf, errsz, "LLAMA3_KV_RECV_ASYNC enqueue failed");
        return false;
    }
    g_kvx.async_pending = true;
    g_kvx.async_pg = pg_id;
    g_kvx.async_peer = peer;
    g_kvx.async_nblocks = n_blocks;
    g_kvx.async_wire_kv = wire_kv;
    g_kvx.async_bytes = payload_bytes + sizeof(RtKvXferHdr);
    snprintf(reply, rsz, "%" PRIu64 " %d", g_kvx.async_bytes, n_blocks);
    return true;
}

static bool rt_kvx_recv_poll(RtState *st, char *reply, size_t rsz, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_kvx_check_owner(st, errcode, errbuf, errsz)) return false;
    if (!g_kvx.async_pending) {
        snprintf(reply, rsz, "0");
        return true;
    }
    CUresult r = g_nccl_p2p.cuEventQuery(g_kvx.async_done_ev);
    if (r == CUDA_SUCCESS) {
        snprintf(reply, rsz, "1");
        return true;
    }
    if (r == RT_CUDA_ERROR_NOT_READY) {
        snprintf(reply, rsz, "0");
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
    if (!g_kvx.async_pending) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "no pending async KV receive to commit");
        return false;
    }
    int dst_seq = -1, set_step = 0;
    if (!rt_xf_int(args[0], 0, LLAMA3_MAX_BATCH - 1, &dst_seq) ||
        !rt_xf_int(args[1], 0, 1, &set_step)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "invalid LLAMA3_KV_RECV_COMMIT arguments");
        return false;
    }
    RtDistGroup *pg = rt_dist_get_group(g_kvx.async_pg, errcode, errbuf, errsz);
    g_kvx.async_pending = false;
    if (!pg) return false;
    if (!rt_kvx_wait_stream(st, pg, g_kvx.kv_stream, "LLAMA3_KV_RECV_COMMIT", errcode, errbuf, errsz))
        return false;

    RtKvXferHdr hdr;
    memset(&hdr, 0, sizeof(hdr));
    if (st->cu.cuMemcpyDtoH_v2(&hdr, g_kvx.dev_hdr, sizeof(hdr)) != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "KV commit header readback failed");
        return false;
    }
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
    if (rt_cuda_sync(st) != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "KV commit unpack sync failed");
        return false;
    }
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
 *
 * Uses the exact same One-Shot/Two-Shot/NCCL all-reduce kernel choice as the
 * whole-step graph so outputs are 100% bit-identical to monolithic serving.
 * ------------------------------------------------------------------------- */
static bool rt_kvx_ar_exact(RtLlama3Call c, RtDistGroup *pg, CUdeviceptr buf, size_t numel, bool *used_os) {
    size_t bytes = numel * 2u;
    RtOsChan *oc = rt_os_eligible(pg, bytes, (int)DT_BF16, 0, buf, buf);
    if (oc) {
        *used_os = true;
        bool ok = rt_os_twoshot(pg, oc, bytes)
            ? rt_ts_launch(c.st, pg, oc, buf, buf, bytes, (int)DT_BF16, 0, c.st->cu.stream)
            : rt_os_launch(c.st, pg, oc, buf, buf, numel, (int)DT_BF16, 0, c.st->cu.stream);
        if (!ok) return rt_llama3_error(c, "ERR_CUDA", "pipelined one-shot/two-shot launch failed");
        return true;
    }
    return rt_llama3_collective(c, pg, 1, buf, buf, numel);
}

static bool rt_kvx_prefill_pipe(RtState *st, RtLlama3Model *m, char **args, int argc, char *reply, size_t rsz,
                                char *errcode, char *errbuf, size_t errsz) {
    if (g_kvx.async_pending) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "cannot run pipelined prefill while async receive is pending");
        return false;
    }
    int B = m->spec ? m->spec : m->batch;
    if ((!m->spec && m->batch != 1) || argc != 5 + B) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "LLAMA3_KV_PREFILL_PIPE requires B=1 or spec=R and %d args", 5 + B);
        return false;
    }
    int pg_id = -1, peer = -1, src_seq = -1, p = 0, valid_cnt = 0;
    if (!rt_xf_int(args[0], 0, RT_MAX_DIST_GROUPS - 1, &pg_id) ||
        !rt_xf_int(args[1], 0, RT_DIST_MAX_WORLD - 1, &peer) ||
        !rt_xf_int(args[2], 0, 0, &src_seq) ||
        !rt_xf_int(args[3], 0, m->capacity - B, &p) ||
        !rt_xf_int(args[4], 1, B, &valid_cnt)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "invalid LLAMA3_KV_PREFILL_PIPE arguments");
        return false;
    }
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
    RtDistGroup *tp = rt_dist_get_group(m->pg_id, errcode, errbuf, errsz);
    RtDistGroup *xp = rt_kvx_group(st, pg_id, peer, errcode, errbuf, errsz);
    if (!tp || !xp || !rt_kvx_ensure_init(st, errcode, errbuf, errsz)) return false;
    if (!tp->is_nccl || tp->world_size != m->world || tp->rank != m->rank) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "Llama-3 TP group mismatch in LLAMA3_KV_PREFILL_PIPE");
        return false;
    }
    RtSlot *logits = rt_lookup_handle(st, m->logits_handle);
    if (!logits) {
        strcpy(errcode, "ERR_INTERNAL");
        snprintf(errbuf, errsz, "Llama-3 logits handle missing");
        return false;
    }
    int n_tokens = p + valid_cnt;
    int n_blocks = (n_tokens + RT_PA_BLOCK - 1) / RT_PA_BLOCK;
    uint64_t s_kv = 0, s_sc = 0, l_kv = 0, l_sc = 0, l_tot = 0;
    if (!rt_kvx_geom(m, src_seq, n_blocks, m->kv_dtype, &s_kv, &s_sc, &l_kv, &l_sc, &l_tot, errcode, errbuf, errsz))
        return false;
    uint32_t spl = 0;
    if (!rt_kvx_ensure_stage(st, (size_t)(l_tot * RT_KVX_PIPE_DEPTH), errcode, errbuf, errsz) ||
        !rt_kvx_upload_tables(st, m, src_seq, n_blocks, m->kv_dtype, true, &spl, errcode, errbuf, errsz))
        return false;

    /* Preflight across TP=4 prefill ranks so every rank agrees on p, tokens, and model signature. */
    uint64_t fp = m->input_signature ^ ((uint64_t)(uint32_t)p << 16) ^ (uint64_t)(uint32_t)valid_cnt;
    for (int j = 0; j < B; ++j) fp = (fp ^ (uint32_t)toks[j]) * UINT64_C(1099511628211);
    DistPreflight pf = { m->pg_id, 74, (int64_t)m->next_run, (int64_t)(fp & INT64_MAX), B, p };
    if (!dist_nccl_preflight(st, tp, &pf, true, NULL, errcode, errbuf, errsz)) return false;
    m->next_run++;

    RtLlama3Call c = { st, errcode, errbuf, errsz };
    CUstream cs = st->cu.stream;
    CUstream ks = g_kvx.kv_stream;

    /* Stage input tokens / spec record onto compute stream before starting. */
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

    /* Send 32B header on kv_stream immediately so Decode starts posting layer receives concurrently. */
    g_kvx.host_hdr = (RtKvXferHdr){
        RT_KVX_HDR_MAGIC, (uint32_t)m->shape.layers, (uint32_t)n_blocks, (uint32_t)n_tokens,
        0u, (uint32_t)m->kv_dtype, (uint32_t)(m->shape.kv / m->world), (uint32_t)m->shape.dh
    };
    if (st->cu.cuMemcpyHtoDAsync_v2(g_kvx.dev_hdr, &g_kvx.host_hdr, sizeof(g_kvx.host_hdr), ks) != CUDA_SUCCESS ||
        g_nccl_p2p.ncclGroupStart() != ncclSuccess ||
        g_nccl_p2p.ncclSend((const void *)(uintptr_t)g_kvx.dev_hdr, sizeof(g_kvx.host_hdr), ncclUint8,
                            peer, xp->nccl_comm, ks) != ncclSuccess ||
        g_nccl_p2p.ncclGroupEnd() != ncclSuccess) {
        rt_nccl_abort_comm(xp);
        return rt_llama3_error(c, "ERR_DIST_NCCL", "pipelined prefill header send failed");
    }

    /* Compute stream: metadata + embedding + embed all-reduce. */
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

    /* Layer-pipelined loop: after layer L's attention writes KV, immediately launch layer L's
     * pack + ncclSend on kv_stream while compute_stream proceeds to layer L's FFN + layer L+1! */
    for (int l = 0; l < m->shape.layers; ++l) {
        if (!rt_llama3_compute(c, m, l, L3_ATTN)) {
            rt_nccl_abort_comm(xp);
            return false;
        }
        if (st->cu.cuEventRecord(g_kvx.layer_ev[l], cs) != CUDA_SUCCESS ||
            g_kvx.cuStreamWaitEvent(ks, g_kvx.layer_ev[l], 0) != CUDA_SUCCESS) {
            rt_nccl_abort_comm(xp);
            return rt_llama3_error(c, "ERR_CUDA", "pipelined layer event handoff failed");
        }
        CUdeviceptr slot_ptr = g_kvx.stage_buf + (uint64_t)(l % RT_KVX_PIPE_DEPTH) * l_tot;
        if (!rt_kvx_launch_layers(st, m, n_blocks, l, 1, spl, m->kv_dtype, false,
                                  slot_ptr, ks, errcode, errbuf, errsz)) {
            rt_nccl_abort_comm(xp);
            return false;
        }
        if (g_nccl_p2p.ncclGroupStart() != ncclSuccess ||
            g_nccl_p2p.ncclSend((const void *)(uintptr_t)slot_ptr, (size_t)l_tot, ncclUint8,
                                peer, xp->nccl_comm, ks) != ncclSuccess ||
            g_nccl_p2p.ncclGroupEnd() != ncclSuccess) {
            rt_nccl_abort_comm(xp);
            return rt_llama3_error(c, "ERR_DIST_NCCL", "pipelined layer ncclSend failed");
        }
        /* Concurrently on compute stream: Attn AR + FFN + FFN AR while kv_stream sends layer l! */
        if (!rt_kvx_ar_exact(c, tp, m->attn, width, &used_os) ||
            !rt_llama3_compute(c, m, l, L3_FFN) ||
            !rt_kvx_ar_exact(c, tp, m->down, width, &used_os)) {
            rt_nccl_abort_comm(xp);
            return false;
        }
    }

    /* Final norm + LM head + logits AllGather + transpose + argmax + final one-shot barrier. */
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

    /* Bounded wait on compute stream (TP=4 prefill finishes). */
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

    /* Send 16B completion footer with first_tok on kv_stream and wait for tail transfer to land. */
    g_kvx.host_ftr = (RtKvXferFtr){ RT_KVX_FTR_MAGIC, (uint32_t)first_tok, (uint32_t)n_tokens, 0u };
    if (st->cu.cuMemcpyHtoDAsync_v2(g_kvx.dev_hdr + 32u, &g_kvx.host_ftr, sizeof(g_kvx.host_ftr), ks) != CUDA_SUCCESS ||
        g_nccl_p2p.ncclGroupStart() != ncclSuccess ||
        g_nccl_p2p.ncclSend((const void *)(uintptr_t)(g_kvx.dev_hdr + 32u), sizeof(g_kvx.host_ftr), ncclUint8,
                            peer, xp->nccl_comm, ks) != ncclSuccess ||
        g_nccl_p2p.ncclGroupEnd() != ncclSuccess) {
        rt_nccl_abort_comm(xp);
        return rt_llama3_error(c, "ERR_DIST_NCCL", "pipelined footer ncclSend failed");
    }
    if (!rt_kvx_wait_stream(st, xp, ks, "LLAMA3_KV_PREFILL_PIPE(kv)", errcode, errbuf, errsz))
        return false;

    uint64_t t_total_done = rt_llama3_time_us();
    uint64_t total_us = t_total_done - t0;
    uint64_t compute_us = t_compute_done - t0;
    uint64_t exposed_us = t_total_done > t_compute_done ? (t_total_done - t_compute_done) : 0u;
    uint64_t bytes_sent = l_tot * (uint64_t)m->shape.layers + sizeof(g_kvx.host_hdr) + sizeof(g_kvx.host_ftr);
    g_kvx.xfer_count++;
    g_kvx.total_bytes += bytes_sent;
    snprintf(reply, rsz, "%" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %d",
             total_us, compute_us, exposed_us, bytes_sent, (int)first_tok);
    return true;
}

static bool rt_kvx_recv_pipe(RtState *st, RtLlama3Model *m, char **args, char *reply, size_t rsz,
                             char *errcode, char *errbuf, size_t errsz) {
    if (g_kvx.async_pending) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "cannot run pipelined recv while async receive is pending");
        return false;
    }
    int pg_id = -1, peer = -1, dst_seq = -1, set_step = 0;
    if (!rt_xf_int(args[0], 0, RT_MAX_DIST_GROUPS - 1, &pg_id) ||
        !rt_xf_int(args[1], 0, RT_DIST_MAX_WORLD - 1, &peer) ||
        !rt_xf_int(args[2], 0, LLAMA3_MAX_BATCH - 1, &dst_seq) ||
        !rt_xf_int(args[3], 0, 1, &set_step)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "invalid LLAMA3_KV_RECV_PIPE arguments");
        return false;
    }
    RtDistGroup *pg = rt_kvx_group(st, pg_id, peer, errcode, errbuf, errsz);
    if (!pg || !rt_kvx_ensure_init(st, errcode, errbuf, errsz)) return false;

    uint64_t t0 = rt_llama3_time_us();
    CUstream ks = g_kvx.kv_stream;
    bool ok = g_nccl_p2p.ncclGroupStart() == ncclSuccess &&
              g_nccl_p2p.ncclRecv((void *)(uintptr_t)g_kvx.dev_hdr, sizeof(RtKvXferHdr), ncclUint8,
                                  peer, pg->nccl_comm, ks) == ncclSuccess &&
              g_nccl_p2p.ncclGroupEnd() == ncclSuccess;
    if (!ok) {
        rt_nccl_abort_comm(pg);
        strcpy(errcode, "ERR_DIST_NCCL");
        snprintf(errbuf, errsz, "pipelined recv header failed");
        return false;
    }
    RtKvXferHdr hdr;
    memset(&hdr, 0, sizeof(hdr));
    if (!rt_kvx_wait_stream(st, pg, ks, "LLAMA3_KV_RECV_PIPE(hdr)", errcode, errbuf, errsz))
        return false;
    if (st->cu.cuMemcpyDtoH_v2(&hdr, g_kvx.dev_hdr, sizeof(hdr)) != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "pipelined recv header DtoH failed");
        return false;
    }
    if (!rt_kvx_check_hdr(m, &hdr, true, errcode, errbuf, errsz)) return false;

    uint64_t s_kv = 0, s_sc = 0, l_kv = 0, l_sc = 0, l_tot = 0;
    if (!rt_kvx_geom(m, dst_seq, (int)hdr.n_blocks, (int)hdr.wire_kv,
                     &s_kv, &s_sc, &l_kv, &l_sc, &l_tot, errcode, errbuf, errsz))
        return false;
    uint32_t spl = 0;
    if (!rt_kvx_ensure_stage(st, (size_t)(l_tot * RT_KVX_PIPE_DEPTH), errcode, errbuf, errsz) ||
        !rt_kvx_upload_tables(st, m, dst_seq, (int)hdr.n_blocks, (int)hdr.wire_kv, true, &spl,
                              errcode, errbuf, errsz))
        return false;

    for (int l = 0; l < m->shape.layers; ++l) {
        CUdeviceptr slot_ptr = g_kvx.stage_buf + (uint64_t)(l % RT_KVX_PIPE_DEPTH) * l_tot;
        ok = g_nccl_p2p.ncclGroupStart() == ncclSuccess &&
             g_nccl_p2p.ncclRecv((void *)(uintptr_t)slot_ptr, (size_t)l_tot, ncclUint8,
                                 peer, pg->nccl_comm, ks) == ncclSuccess &&
             g_nccl_p2p.ncclGroupEnd() == ncclSuccess;
        if (!ok) {
            rt_nccl_abort_comm(pg);
            strcpy(errcode, "ERR_DIST_NCCL");
            snprintf(errbuf, errsz, "pipelined recv layer %d failed", l);
            return false;
        }
        if (!rt_kvx_launch_layers(st, m, (int)hdr.n_blocks, l, 1, spl, (int)hdr.wire_kv,
                                  true, slot_ptr, ks, errcode, errbuf, errsz))
            return false;
    }

    ok = g_nccl_p2p.ncclGroupStart() == ncclSuccess &&
         g_nccl_p2p.ncclRecv((void *)(uintptr_t)(g_kvx.dev_hdr + 32u), sizeof(RtKvXferFtr), ncclUint8,
                             peer, pg->nccl_comm, ks) == ncclSuccess &&
         g_nccl_p2p.ncclGroupEnd() == ncclSuccess;
    if (!ok) {
        rt_nccl_abort_comm(pg);
        strcpy(errcode, "ERR_DIST_NCCL");
        snprintf(errbuf, errsz, "pipelined recv footer failed");
        return false;
    }
    RtKvXferFtr ftr;
    memset(&ftr, 0, sizeof(ftr));
    if (!rt_kvx_wait_stream(st, pg, ks, "LLAMA3_KV_RECV_PIPE(kv)", errcode, errbuf, errsz))
        return false;
    if (st->cu.cuMemcpyDtoH_v2(&ftr, g_kvx.dev_hdr + 32u, sizeof(ftr)) != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "pipelined recv footer DtoH failed");
        return false;
    }
    if (ftr.magic != RT_KVX_FTR_MAGIC || ftr.n_tokens != hdr.n_tokens || ftr.first_tok >= (uint32_t)m->shape.vocab) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "pipelined KV footer invalid (magic=%08x n_tok=%u first=%u)",
                 ftr.magic, ftr.n_tokens, ftr.first_tok);
        return false;
    }
    if (set_step && !rt_kvx_apply_step(st, m, dst_seq, (int)hdr.n_tokens, (int)ftr.first_tok, errcode, errbuf, errsz))
        return false;

    uint64_t elapsed = rt_llama3_time_us() - t0;
    uint64_t bytes_recv = l_tot * (uint64_t)m->shape.layers + sizeof(hdr) + sizeof(ftr);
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
    /* Free KV transfer staging whenever the model closes so VRAM returns to baseline. */
    if (strcmp(verb, "LLAMA3_CLOSE") == 0 && ntoks == 3 && !st->cu.is_capturing) {
        rt_kvx_release_staging(st);
        return 0; /* fall through to rt_llama3_try_dispatch */
    }
    if (strncmp(verb, "LLAMA3_KV_", 10) != 0) return 0;
    if (st->cu.is_capturing) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "LLAMA3_KV_* verbs are not allowed during CUDA Graph capture");
        return -1;
    }
    char **args = toks + 3;
    int argc = ntoks - 3;
    if (strcmp(verb, "LLAMA3_KV_INFO") == 0 && argc == 0) {
        if (!rt_kvx_check_owner(st, errcode, errbuf, errsz)) return -1;
        snprintf(reply, rsz, "%" PRIu64 " %" PRIu64 " %zu %d",
                 g_kvx.xfer_count, g_kvx.total_bytes, g_kvx.stage_cap, g_kvx.async_pending ? 1 : 0);
        return 1;
    }
    if (strcmp(verb, "LLAMA3_KV_RECV_POLL") == 0 && argc == 0)
        return rt_kvx_recv_poll(st, reply, rsz, errcode, errbuf, errsz) ? 1 : -1;

    RtLlama3Model *m = st->llama3_model;
    if (!m) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "LLAMA3_KV_* requires an active Llama-3 model");
        return -1;
    }
    if (strcmp(verb, "LLAMA3_KV_SEND") == 0 && argc == 6)
        return rt_kvx_send(st, m, args, reply, rsz, errcode, errbuf, errsz) ? 1 : -1;
    if (strcmp(verb, "LLAMA3_KV_RECV") == 0 && argc == 5)
        return rt_kvx_recv(st, m, args, reply, rsz, errcode, errbuf, errsz) ? 1 : -1;
    if (strcmp(verb, "LLAMA3_KV_RECV_ASYNC") == 0 && argc == 4)
        return rt_kvx_recv_async(st, m, args, reply, rsz, errcode, errbuf, errsz) ? 1 : -1;
    if (strcmp(verb, "LLAMA3_KV_RECV_COMMIT") == 0 && argc == 2)
        return rt_kvx_recv_commit(st, m, args, reply, rsz, errcode, errbuf, errsz) ? 1 : -1;
    if (strcmp(verb, "LLAMA3_KV_PREFILL_PIPE") == 0 && argc >= 6)
        return rt_kvx_prefill_pipe(st, m, args, argc, reply, rsz, errcode, errbuf, errsz) ? 1 : -1;
    if (strcmp(verb, "LLAMA3_KV_RECV_PIPE") == 0 && argc == 4)
        return rt_kvx_recv_pipe(st, m, args, reply, rsz, errcode, errbuf, errsz) ? 1 : -1;

    strcpy(errcode, "ERR_INVALID_ARG");
    snprintf(errbuf, errsz, "invalid LLAMA3_KV_* verb or argument count");
    return -1;
}

#endif /* ALIEN_ML_RT_CUDA_KV_XFER_H */
