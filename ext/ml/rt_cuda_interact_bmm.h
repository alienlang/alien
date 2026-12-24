#ifndef ALIEN_ML_RT_CUDA_INTERACT_BMM_H
#define ALIEN_ML_RT_CUDA_INTERACT_BMM_H

#ifndef ALIEN_ML_HAVE_W10C_CUDA_ATTN_OPT_LEAVES
#error "ext/ml/rt_cuda_interact_bmm.h requires -DALIEN_ML_HAVE_W10C_CUDA_ATTN_OPT_LEAVES and rt_w10c_cuda_attn_opt_leaves_{a,b,c}.o"
#endif

#include "rt_common.h"

/* -------------------------------------------------------------------------
 * BMM-Backed High-F DLRM Interaction (f32 & bf16), Fused Sharded Pack/Unpack,
 * Scaled 2D Slice Copy, and Async Multi-Stream NCCL AllToAll.
 *
 * Targets: sm_80 (Ampere A100) & sm_90 (Hopper H100), 0 register spills.
 *
 *   - Auto-selects cublasGemmStridedBatchedEx + coalesced PTX triu_pack /
 *     triu_unpack_sym + add_dense_skip whenever F > RT_INTERACT_BMM_MIN_F (48)
 *     for DLRM_INTERACT_FWD/BWD and DLRM_INTERACT_FWD_BF16/BWD_BF16.
 *   - Explicit INTERACT_BMM_{FWD,BWD}{,_BF16} verbs allow testing the BMM
 *     path at any F >= 2.
 *   - Persistent eager scratch buffer (prepared via INTERACT_BMM_PREPARE or
 *     rt_cuda_interact_bmm_prepare_capture before CGRAPH_BEGIN). Captured BMM ops
 *     use a separate graph scratch owned by their capture stream, so a graph replay
 *     never shares scratch with eager BMM work or with graphs captured on other
 *     streams. A capture promotes the prepared (idle) eager scratch to its graph
 *     scratch, so a prepared capture still allocates nothing; only a missing or
 *     too-small scratch is allocated in relaxed capture mode.
 *   - NCCL_ALLTOALL_ASYNC launches grouped ncclSend/ncclRecv + local self-copy
 *     on S11's dedicated high-priority comm_stream with wait_eid / done_eid
 *     event dependencies for full compute/communication overlap.
 * ------------------------------------------------------------------------- */

#define RT_INTERACT_BMM_MIN_F 48
#define RT_INTERACT_BMM_DEFAULT_SCRATCH_BYTES (24ULL * 1024ULL * 1024ULL)
#define RT_INTERACT_BMM_MAX_RETIRED 32
#define RT_INTERACT_BMM_MAX_GRAPH_WS 32 /* > 15 user + default + comm streams */

typedef struct {
    uint64_t ptr, nbytes;
    int64_t numel;
    uint64_t meta;
} W10cIbmmSlot;

typedef struct {
    uint64_t stream, ptr, bytes;
} W10cIbmmGwsEnt;

typedef struct {
    int64_t action, slot_idx, alloc_bytes, fallback_bytes, retire_old;
} W10cIbmmWsPlan;

typedef struct {
    int64_t verb_id, dt;
    uint64_t h[4];
    int64_t a[8], flags;
} W10cIbmmCmd;

typedef struct {
    int64_t elem_bytes, need_bytes, stride_x, stride_c;
    int64_t pack_gx, unpack_bx, skip_bx, skip_gx, err_code;
} W10cIbmmBmmPlan;

typedef struct {
    int64_t nb, dots_off, allf_off, out_off;
} W10cIbmmChunk;

typedef struct {
    int64_t gx, elem_bytes, use_direct, we, full_stride, cbytes, chunk_or_ndt;
} W10cIbmmXferPlan;

_Static_assert(sizeof(W10cIbmmSlot) == 32 && offsetof(W10cIbmmSlot, ptr) == 0 && offsetof(W10cIbmmSlot, nbytes) == 8 &&
               offsetof(W10cIbmmSlot, numel) == 16 && offsetof(W10cIbmmSlot, meta) == 24 &&
               sizeof(W10cIbmmGwsEnt) == 24 && offsetof(W10cIbmmGwsEnt, stream) == 0 &&
               offsetof(W10cIbmmGwsEnt, ptr) == 8 && offsetof(W10cIbmmGwsEnt, bytes) == 16 &&
               sizeof(W10cIbmmWsPlan) == 40 && offsetof(W10cIbmmWsPlan, action) == 0 &&
               offsetof(W10cIbmmWsPlan, slot_idx) == 8 && offsetof(W10cIbmmWsPlan, alloc_bytes) == 16 &&
               offsetof(W10cIbmmWsPlan, fallback_bytes) == 24 && offsetof(W10cIbmmWsPlan, retire_old) == 32 &&
               sizeof(W10cIbmmCmd) == 120 && offsetof(W10cIbmmCmd, verb_id) == 0 && offsetof(W10cIbmmCmd, dt) == 8 &&
               offsetof(W10cIbmmCmd, h) == 16 && offsetof(W10cIbmmCmd, a) == 48 && offsetof(W10cIbmmCmd, flags) == 112 &&
               sizeof(W10cIbmmBmmPlan) == 72 && offsetof(W10cIbmmBmmPlan, elem_bytes) == 0 &&
               offsetof(W10cIbmmBmmPlan, need_bytes) == 8 && offsetof(W10cIbmmBmmPlan, stride_x) == 16 &&
               offsetof(W10cIbmmBmmPlan, stride_c) == 24 && offsetof(W10cIbmmBmmPlan, pack_gx) == 32 &&
               offsetof(W10cIbmmBmmPlan, unpack_bx) == 40 && offsetof(W10cIbmmBmmPlan, skip_bx) == 48 &&
               offsetof(W10cIbmmBmmPlan, skip_gx) == 56 && offsetof(W10cIbmmBmmPlan, err_code) == 64 &&
               sizeof(W10cIbmmChunk) == 32 && offsetof(W10cIbmmChunk, nb) == 0 && offsetof(W10cIbmmChunk, dots_off) == 8 &&
               offsetof(W10cIbmmChunk, allf_off) == 16 && offsetof(W10cIbmmChunk, out_off) == 24 &&
               sizeof(W10cIbmmXferPlan) == 56 && offsetof(W10cIbmmXferPlan, gx) == 0 &&
               offsetof(W10cIbmmXferPlan, elem_bytes) == 8 && offsetof(W10cIbmmXferPlan, use_direct) == 16 &&
               offsetof(W10cIbmmXferPlan, we) == 24 && offsetof(W10cIbmmXferPlan, full_stride) == 32 &&
               offsetof(W10cIbmmXferPlan, cbytes) == 40 && offsetof(W10cIbmmXferPlan, chunk_or_ndt) == 48 &&
               RT_INTERACT_BMM_MIN_F == 48 && RT_INTERACT_BMM_MAX_RETIRED == 32 && RT_INTERACT_BMM_MAX_GRAPH_WS == 32 &&
               DT_F32 == 0 && DT_F64 == 1 && DT_I32 == 2 && DT_U32 == 3 && DT_I64 == 4 &&
               DT_U64 == 5 && DT_BOOL == 6 && DT_F16 == 7 && DT_BF16 == 8 && DT_U8 == 9 &&
               ncclUint8 == 1 && ncclInt32 == 2 && ncclUint32 == 3 && ncclInt64 == 4 &&
               ncclUint64 == 5 && ncclFloat16 == 6 && ncclFloat32 == 7 && ncclFloat64 == 8 &&
               ncclBfloat16 == 9,
               "W10C interact_bmm ABI layouts and constants must match rt_w10c_cuda_attn_opt_leaves_b.aln");

extern int64_t w10c_ibmm_parse_verb(const uint8_t *v, int64_t vn, const uint8_t *b, int64_t bn, const uint8_t *sp,
                                    int64_t spn, int64_t ntoks, int64_t ctx_flags, int64_t cap_room,
                                    uint8_t *out, int64_t on);
extern int64_t w10c_ibmm_capture_room(int64_t stream, int64_t scratch_ptr, int64_t scratch_bytes, int64_t n_gws,
                                      const uint8_t *gws, int64_t gn);
extern int64_t w10c_ibmm_graph_ws_plan(int64_t stream, int64_t need_bytes, int64_t scratch_ptr, int64_t scratch_bytes,
                                       int64_t n_gws, int64_t n_gretired, const uint8_t *gws, int64_t gn,
                                       uint8_t *out, int64_t on);
extern int64_t w10c_ibmm_eager_ws_plan(int64_t need_bytes, int64_t cur_ptr, int64_t cur_bytes, int64_t is_capturing,
                                       int64_t has_live_graphs, int64_t n_retired, uint8_t *out, int64_t on);
extern int64_t w10c_ibmm_bmm_plan(int64_t is_bwd, int64_t dt, int64_t B, int64_t F, int64_t D, int64_t P,
                                  const uint8_t *slots, int64_t sn, uint8_t *out, int64_t on);
extern int64_t w10c_ibmm_chunk_step(int64_t b0, int64_t B, int64_t F, int64_t D, int64_t P, int64_t eb,
                                    uint8_t *out, int64_t on);
extern int64_t w10c_ibmm_copy2d_plan(int64_t dt, int64_t B, int64_t ss, int64_t so, int64_t ds, int64_t doff, int64_t w,
                                     int64_t scale_bits, int64_t check_alias, const uint8_t *slots, int64_t sn,
                                     uint8_t *out, int64_t on);
extern int64_t w10c_ibmm_sharded_plan(int64_t is_pack, int64_t W, int64_t B, int64_t Tloc, int64_t D, int64_t Ftot,
                                      int64_t foff, int64_t scale_bits, const uint8_t *slots, int64_t sn,
                                      uint8_t *out, int64_t on);
extern int64_t w10c_ibmm_a2a_plan(int64_t W, int64_t rank, const uint8_t *slots, int64_t sn,
                                  uint8_t *out, int64_t on);

typedef struct {
    CUmodule mod;
    CUfunction fn[12];
    CUdeviceptr scratch_ptr;
    size_t scratch_bytes;
    CUdeviceptr retired_ptrs[RT_INTERACT_BMM_MAX_RETIRED];
    int n_retired;
    /* Shared eager scratch ordering across streams (persist-asan C3). */
    CUevent scratch_ev;
    CUstream scratch_stream;
    bool scratch_ev_live;
    /* Graph scratch per capture stream (persist-asan C4 X-4): avoids racing eager BMM or other-stream replays. */
    W10cIbmmGwsEnt gws[RT_INTERACT_BMM_MAX_GRAPH_WS];
    RtGraphUses gws_uses[RT_INTERACT_BMM_MAX_GRAPH_WS];
    int n_gws;
    CUdeviceptr gretired[RT_INTERACT_BMM_MAX_RETIRED];
    RtGraphUses gretired_uses[RT_INTERACT_BMM_MAX_RETIRED];
    int n_gretired;
} RtInteractBmmState;

enum {
    RT_IBMM_TRIU_PACK_F32 = 0, RT_IBMM_TRIU_PACK_BF16,
    RT_IBMM_TRIU_UNPACK_F32, RT_IBMM_TRIU_UNPACK_BF16,
    RT_IBMM_ADD_SKIP_F32, RT_IBMM_ADD_SKIP_BF16,
    RT_IBMM_COPY2D_F32, RT_IBMM_COPY2D_BF16,
    RT_IBMM_UNPACK_F32, RT_IBMM_UNPACK_BF16,
    RT_IBMM_PACK_F32, RT_IBMM_PACK_BF16
};

/* Pure-Alien PTX overlay (rt_cuda_interact_bmm_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_interact_bmm.aln
 * (PTX 7.0, sm_80; all 12 DLRM BMM interaction / slice / sharded-AllToAll kernels; zero .local). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_interact_bmm_ptx.h"
#else
static const char RT_CUDA_INTERACT_BMM_PTX[] = "";
#endif

static bool rt_ibmm_err(char *ec, char *eb, size_t es, const char *code, const char *msg) {
    if (ec) strcpy(ec, code);
    if (eb && es > 0) snprintf(eb, es, "%s", msg);
    return false;
}
#define IBMM_E(c, m) rt_ibmm_err(errcode, errbuf, errsz, (c), (m))

static W10cIbmmSlot rt_ibmm_pack_slot(const RtSlot *s) {
    W10cIbmmSlot o;
    memset(&o, 0, sizeof(o));
    if (!s) return o;
    o.ptr = (uint64_t)s->dev_ptr;
    o.nbytes = (uint64_t)s->nbytes;
    o.numel = s->numel;
    o.meta = ((uint64_t)s->dtype & 0xffu) | ((uint64_t)(s->is_cuda ? 1u : 0u) << 8) | (UINT64_C(1) << 9) |
             (((uint64_t)(uintptr_t)s & UINT64_C(0xFFFFFFFFFFFF)) << 16);
    return o;
}

static bool rt_ibmm_pack_toks(char **t, int n, char *sbuf, size_t scap, char **pbuf, size_t *out_len,
                              uint32_t *spans, int max_n) {
    *pbuf = sbuf;
    *out_len = 0;
    if (n < 0 || n > max_n) return false;
    size_t tot = 0, off = 0;
    for (int i = 0; i < n; ++i) {
        size_t l = t[i] ? strlen(t[i]) : 0;
        if (l > 65536u || tot > 65536u - l) return false;
        spans[2 * i] = (uint32_t)tot;
        spans[2 * i + 1] = (uint32_t)l;
        tot += l;
    }
    char *dst = tot > scap ? (char *)malloc(tot ? tot : 1u) : sbuf;
    if (!dst) return false;
    *pbuf = dst;
    for (int i = 0; i < n; ++i) {
        size_t l = spans[2 * i + 1];
        if (l) memcpy(dst + off, t[i], l);
        off += l;
    }
    *out_len = tot;
    return true;
}

/* -------------------------------------------------------------------------
 * Lazy State Init, Scratch Buffer Management & Teardown
 * ------------------------------------------------------------------------- */

static void rt_cuda_interact_bmm_teardown(void *vst) {
    RtState *st = (RtState *)vst;
    if (!st || !st->cu.interact_bmm) return;
    RtInteractBmmState *bs = (RtInteractBmmState *)st->cu.interact_bmm;
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    bool dev_free_ok = st->cu.loaded && st->cu.cuMemFree_v2 && !cap_blocked;
    if (bs->scratch_ptr && dev_free_ok) (void)st->cu.cuMemFree_v2(bs->scratch_ptr);
    for (int i = 0; i < bs->n_retired; ++i)
        if (bs->retired_ptrs[i] && dev_free_ok) (void)st->cu.cuMemFree_v2(bs->retired_ptrs[i]);
    for (int i = 0; i < bs->n_gws; ++i)
        if (bs->gws[i].ptr && dev_free_ok) (void)st->cu.cuMemFree_v2((CUdeviceptr)bs->gws[i].ptr);
    for (int i = 0; i < bs->n_gretired; ++i)
        if (bs->gretired[i] && dev_free_ok) (void)st->cu.cuMemFree_v2(bs->gretired[i]);
    if (bs->scratch_ev) {
        if (st->cu.loaded && !cap_blocked && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(bs->scratch_ev);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)bs->scratch_ev);
    }
    if (bs->mod) {
        if (st->cu.loaded && !cap_blocked && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(bs->mod);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)bs->mod);
    }
    free(bs);
    st->cu.interact_bmm = NULL;
    st->cu.interact_bmm_teardown = NULL;
}

static RtInteractBmmState *rt_cuda_interact_bmm_ensure(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded) {
        IBMM_E("ERR_NO_CUDA", "CUDA not initialized");
        return NULL;
    }
    if (st->cu.interact_bmm) return (RtInteractBmmState *)st->cu.interact_bmm;
    if (st->cu.is_capturing) {
        IBMM_E("ERR_CUDA", "cannot load interact_bmm PTX during CUDA Graph capture");
        return NULL;
    }
    RtInteractBmmState *bs = (RtInteractBmmState *)calloc(1, sizeof(RtInteractBmmState));
    if (!bs) {
        IBMM_E("ERR_OOM", "OOM allocating interact_bmm state");
        return NULL;
    }
    CUresult r = st->cu.cuModuleLoadDataEx(&bs->mod, RT_CUDA_INTERACT_BMM_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        free(bs);
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "interact_bmm cuModuleLoadData failed: %d", r);
        return NULL;
    }
    static const char *const k_names[12] = {
        "alien_bmm_triu_pack_f32", "alien_bmm_triu_pack_bf16",
        "alien_bmm_triu_unpack_sym_f32", "alien_bmm_triu_unpack_sym_bf16",
        "alien_bmm_add_dense_skip_f32", "alien_bmm_add_dense_skip_bf16",
        "alien_copy_2d_slice_scaled_f32", "alien_copy_2d_slice_scaled_bf16",
        "alien_sharded_unpack_f32", "alien_sharded_unpack_bf16",
        "alien_sharded_pack_scaled_f32", "alien_sharded_pack_scaled_bf16"
    };
    bool ok = true;
    for (int i = 0; ok && i < 12; ++i)
        ok = (st->cu.cuModuleGetFunction(&bs->fn[i], bs->mod, k_names[i]) == CUDA_SUCCESS);
    if (!ok) {
        (void)st->cu.cuModuleUnload(bs->mod);
        free(bs);
        IBMM_E("ERR_CUDA", "interact_bmm cuModuleGetFunction failed");
        return NULL;
    }
    st->cu.interact_bmm = bs;
    st->cu.interact_bmm_teardown = rt_cuda_interact_bmm_teardown;
    return bs;
}

static bool rt_cuda_interact_bmm_has_live_graphs(const RtState *st) {
    for (int i = 0; i < RT_MAX_CGRAPHS; ++i)
        if (st->cgraphs[i].in_use) return true;
    return false;
}

/* Frees retired eager & graph scratch once no live CUDA Graph can still replay into them. */
static void rt_cuda_interact_bmm_reclaim_all(RtState *st, RtInteractBmmState *bs) {
    if (st->cu.is_capturing) return;
    if (bs->n_retired > 0 && !rt_cuda_interact_bmm_has_live_graphs(st)) {
        for (int i = 0; i < bs->n_retired; ++i) {
            if (bs->retired_ptrs[i]) (void)rt_cuda_free_quiesced(st, bs->retired_ptrs[i]);
            bs->retired_ptrs[i] = 0;
        }
        bs->n_retired = 0;
    }
    for (int i = 0; i < bs->n_gretired;) {
        if (bs->gretired[i] && rt_cgraph_uses_live(st, bs->gretired_uses[i])) {
            ++i;
            continue;
        }
        if (bs->gretired[i]) (void)rt_cuda_free_quiesced(st, bs->gretired[i]);
        bs->gretired[i] = bs->gretired[bs->n_gretired - 1];
        bs->gretired_uses[i] = bs->gretired_uses[bs->n_gretired - 1];
        bs->gretired[--bs->n_gretired] = 0;
    }
    for (int i = 0; i < bs->n_gws; ++i) {
        if (!bs->gws[i].ptr || rt_cgraph_uses_live(st, bs->gws_uses[i])) continue;
        (void)rt_cuda_free_quiesced(st, (CUdeviceptr)bs->gws[i].ptr);
        memset(&bs->gws[i], 0, sizeof(bs->gws[i]));
        bs->gws_uses[i] = (RtGraphUses){0, 0};
    }
}

/* Scratch for one captured BMM op: planned by w10c_ibmm_graph_ws_plan. */
static bool rt_cuda_interact_bmm_graph_scratch(RtState *st, RtInteractBmmState *bs, size_t need_bytes,
                                               CUdeviceptr *out, char *errcode, char *errbuf, size_t errsz) {
    W10cIbmmWsPlan wp;
    int64_t act = w10c_ibmm_graph_ws_plan((int64_t)(uintptr_t)st->cu.stream, (int64_t)need_bytes,
                                          (int64_t)bs->scratch_ptr, (int64_t)bs->scratch_bytes,
                                          bs->n_gws, bs->n_gretired, (const uint8_t *)bs->gws,
                                          (int64_t)sizeof(bs->gws), (uint8_t *)&wp, (int64_t)sizeof(wp));
    if (act == -1) return IBMM_E("ERR_OOM", "interact_bmm graph scratch retire list full while CUDA graphs are live");
    if (act < 0) return IBMM_E("ERR_OOM", "interact_bmm captured on too many streams with live graphs");
    int e = (int)wp.slot_idx;
    if (act == 0) {
        rt_cgraph_note_use(st, &bs->gws_uses[e]);
        *out = (CUdeviceptr)bs->gws[e].ptr;
        return true;
    }
    size_t alloc = (size_t)wp.alloc_bytes;
    CUdeviceptr ptr = 0;
    if (act == 1) {
        /* Promote prepared idle eager scratch so prepared captures allocate nothing (C4 review R2). */
        ptr = bs->scratch_ptr;
        bs->scratch_ptr = 0;
        bs->scratch_bytes = 0;
        bs->scratch_ev_live = false;
    } else {
        CUresult r = rt_cuda_mem_alloc_cap_safe(st, &ptr, alloc);
        if (!st->poisoned && (r != CUDA_SUCCESS || !ptr) && alloc != (size_t)wp.fallback_bytes) {
            alloc = (size_t)wp.fallback_bytes;
            ptr = 0;
            r = rt_cuda_mem_alloc_cap_safe(st, &ptr, alloc);
        }
        if (r != CUDA_SUCCESS || !ptr) {
            char msg[128];
            snprintf(msg, sizeof(msg), "interact_bmm graph scratch alloc (%zu bytes) failed: %d", alloc, r);
            return IBMM_E(st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM", msg);
        }
    }
    if (e == bs->n_gws) bs->n_gws++;
    if (wp.retire_old && bs->gws[e].ptr) {
        bs->gretired_uses[bs->n_gretired] = bs->gws_uses[e];
        bs->gretired[bs->n_gretired++] = (CUdeviceptr)bs->gws[e].ptr;
    }
    bs->gws[e].stream = (uint64_t)(uintptr_t)st->cu.stream;
    bs->gws[e].ptr = (uint64_t)ptr;
    bs->gws[e].bytes = (uint64_t)alloc;
    bs->gws_uses[e] = (RtGraphUses){0, 0};
    rt_cgraph_note_use(st, &bs->gws_uses[e]);
    *out = ptr;
    return true;
}

static bool rt_cuda_interact_bmm_ensure_scratch(RtState *st, RtInteractBmmState *bs, size_t need_bytes,
                                                char *errcode, char *errbuf, size_t errsz) {
    rt_cuda_interact_bmm_reclaim_all(st, bs);
    W10cIbmmWsPlan wp;
    int64_t act = w10c_ibmm_eager_ws_plan((int64_t)need_bytes, (int64_t)bs->scratch_ptr, (int64_t)bs->scratch_bytes,
                                          st->cu.is_capturing ? 1 : 0,
                                          rt_cuda_interact_bmm_has_live_graphs(st) ? 1 : 0,
                                          bs->n_retired, (uint8_t *)&wp, (int64_t)sizeof(wp));
    if (act == 0) return true;
    if (act == -1) return IBMM_E("ERR_CUDA", "interact_bmm scratch too small during capture");
    if (act == -2) return IBMM_E("ERR_OOM", "interact_bmm scratch size overflow");
    if (act < 0) return IBMM_E("ERR_OOM", "interact_bmm scratch retire list full while CUDA graphs are live");
    CUdeviceptr ptr = 0;
    CUresult r = st->cu.cuMemAlloc_v2(&ptr, (size_t)wp.alloc_bytes);
    if (r != CUDA_SUCCESS || ptr == 0) {
        char msg[128];
        snprintf(msg, sizeof(msg), "interact_bmm scratch alloc (%zu bytes) failed: %d", (size_t)wp.alloc_bytes, r);
        return IBMM_E("ERR_OOM", msg);
    }
    if (wp.retire_old == 1) {
        bs->retired_ptrs[bs->n_retired++] = bs->scratch_ptr;
    } else if (wp.retire_old == 2) {
        if (rt_cuda_sync_quiesced(st) != CUDA_SUCCESS) {
            (void)rt_cuda_free_quiesced(st, ptr);
            return IBMM_E("ERR_CUDA", "stream sync failed before resizing interact_bmm scratch");
        }
        (void)rt_cuda_free_quiesced(st, bs->scratch_ptr);
    }
    bs->scratch_ptr = ptr;
    bs->scratch_bytes = (size_t)wp.alloc_bytes;
    return true;
}

/* Bytes a captured BMM op can use without allocating inside the capture: the capture stream's graph scratch, or
 * the prepared eager scratch it would be promoted from (C4 review R2). DLRM_INTERACT_* routes on this. */
static size_t rt_cuda_interact_bmm_capture_room(const RtState *st, const RtInteractBmmState *bs) {
    if (!bs) return 0;
    return (size_t)w10c_ibmm_capture_room((int64_t)(uintptr_t)st->cu.stream, (int64_t)bs->scratch_ptr,
                                          (int64_t)bs->scratch_bytes, bs->n_gws,
                                          (const uint8_t *)bs->gws, (int64_t)sizeof(bs->gws));
}

/* Scratch of one BMM op: the capture stream's graph scratch while capturing (C4 X-4), else the eager scratch. */
static bool rt_cuda_interact_bmm_op_scratch(RtState *st, RtInteractBmmState *bs, size_t need_bytes, CUdeviceptr *out,
                                            char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) return rt_cuda_interact_bmm_graph_scratch(st, bs, need_bytes, out, errcode, errbuf, errsz);
    if (!rt_cuda_interact_bmm_ensure_scratch(st, bs, need_bytes, errcode, errbuf, errsz)) return false;
    *out = bs->scratch_ptr;
    return true;
}

/* Pre-stage PTX module and a default scratch buffer before CGRAPH_BEGIN so BMM
 * interaction can run inside CUDA Graph capture with zero capture-time allocs. */
static inline void rt_cuda_interact_bmm_prepare_capture(RtState *st) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_capturing || st->cu.is_mock) return;
    char ec[64] = {0}, eb[256] = {0};
    RtInteractBmmState *bs = rt_cuda_interact_bmm_ensure(st, ec, eb, sizeof(eb));
    if (!bs) return;
    rt_cuda_interact_bmm_reclaim_all(st, bs);
    if (bs->scratch_bytes == 0 && st->cublas.loaded)
        (void)rt_cuda_interact_bmm_ensure_scratch(st, bs, RT_INTERACT_BMM_DEFAULT_SCRATCH_BYTES, ec, eb, sizeof(eb));
}

/* Orders this stream's use of the shared scratch after the last eager use on another stream. Captured
 * uses are ordered by their graph's replay stream (replaying a BMM graph concurrently with eager BMM work
 * on another stream is unsupported, like every engine-owned workspace). */
static bool rt_cuda_interact_bmm_scratch_acquire(RtState *st, RtInteractBmmState *bs,
                                                 char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing || !bs->scratch_ev_live || bs->scratch_stream == st->cu.stream) return true;
    CUresult r = st->cu.cuStreamWaitEvent ? st->cu.cuStreamWaitEvent(st->cu.stream, bs->scratch_ev, 0) : (CUresult)801;
    if (r != CUDA_SUCCESS) return IBMM_E("ERR_CUDA", "interact_bmm scratch cross-stream wait failed");
    return true;
}

/* Records the end of an eager scratch use on the current stream. Without a usable event the use is
 * completed on the host instead, so no other stream can overlap it. */
static void rt_cuda_interact_bmm_scratch_release(RtState *st, RtInteractBmmState *bs) {
    if (st->cu.is_capturing) return;
    if (!bs->scratch_ev && (!st->cu.cuEventCreate || st->cu.cuEventCreate(&bs->scratch_ev, 2u) != CUDA_SUCCESS))
        bs->scratch_ev = NULL;
    if (bs->scratch_ev && st->cu.cuEventRecord && st->cu.cuEventRecord(bs->scratch_ev, st->cu.stream) == CUDA_SUCCESS) {
        bs->scratch_stream = st->cu.stream;
        bs->scratch_ev_live = true;
        return;
    }
    bs->scratch_ev_live = false;
    (void)rt_cuda_sync(st);
}

/* -------------------------------------------------------------------------
 * BMM-Backed DLRM Interaction Forward & Backward (f32 and bf16)
 * ------------------------------------------------------------------------- */

static cublasStatus_t rt_ibmm_gemm(RtState *st, RtDtype dt, cublasOperation_t opA, cublasOperation_t opB,
                                   int m, int n, int k, CUdeviceptr A, int lda, long long int stA,
                                   CUdeviceptr B, int ldb, long long int stB, CUdeviceptr C, int ldc,
                                   long long int stC, int batch) {
    float alpha = 1.0f, beta = 0.0f;
    int cdt = (dt == DT_F32) ? CUDA_R_32F : CUDA_R_16BF;
    int ctype = (dt == DT_F32) ? CUBLAS_COMPUTE_32F_PEDANTIC : CUBLAS_COMPUTE_32F;
    int algo = (dt == DT_F32) ? CUBLAS_GEMM_DEFAULT : CUBLAS_GEMM_DEFAULT_TENSOR_OP;
    if (dt == DT_BF16 && st->cublas.cublasSetMathMode)
        (void)st->cublas.cublasSetMathMode(st->cublas.handle, CUBLAS_DEFAULT_MATH);
    cublasStatus_t s = st->cublas.cublasGemmStridedBatchedEx(
        st->cublas.handle, opA, opB, m, n, k, &alpha, (const void *)(uintptr_t)A, cdt, lda, stA,
        (const void *)(uintptr_t)B, cdt, ldb, stB, &beta, (void *)(uintptr_t)C, cdt, ldc, stC, batch, ctype, algo);
    if (dt == DT_BF16 && st->cublas.cublasSetMathMode)
        (void)st->cublas.cublasSetMathMode(st->cublas.handle, CUBLAS_PEDANTIC_MATH);
    return s;
}

static bool rt_ibmm_launch(RtState *st, CUfunction fn, unsigned gx, unsigned gy, unsigned gz, unsigned bx,
                           void **params, const char *msg, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.cuLaunchKernel(fn, gx, gy, gz, bx, 1u, 1u, 0, st->cu.stream, params, NULL) != CUDA_SUCCESS)
        return IBMM_E("ERR_CUDA", msg);
    st->cuda_launches++;
    return true;
}

static bool rt_ibmm_bmm_setup(RtState *st, int is_bwd, RtDtype dt, int32_t B, int32_t F, int32_t D, int32_t P,
                              const W10cIbmmSlot *sl, int nsl, W10cIbmmBmmPlan *pl, RtInteractBmmState **bs_out,
                              CUdeviceptr *scratch_out, char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded || !st->cublas.loaded || !st->cublas.cublasGemmStridedBatchedEx)
        return IBMM_E("ERR_NO_CUDA", "cublasGemmStridedBatchedEx not available");
    int64_t pr = w10c_ibmm_bmm_plan(is_bwd, (int64_t)dt, B, F, D, P, (const uint8_t *)sl, (int64_t)(nsl * 32),
                                    (uint8_t *)pl, (int64_t)sizeof(*pl));
    if (pr == -4) return IBMM_E("ERR_OOM", "interact_bmm scratch size overflow");
    if (pr != 0)
        return IBMM_E("ERR_INVALID_ARG", is_bwd ? "bad INTERACT_BMM_BWD args or slots" : "bad INTERACT_BMM_FWD args or slots");
    RtInteractBmmState *bs = rt_cuda_interact_bmm_ensure(st, errcode, errbuf, errsz);
    if (!bs) return false;
    if (!rt_cuda_interact_bmm_op_scratch(st, bs, (size_t)pl->need_bytes, scratch_out, errcode, errbuf, errsz) ||
        !rt_cuda_interact_bmm_scratch_acquire(st, bs, errcode, errbuf, errsz))
        return false;
    *bs_out = bs;
    return true;
}

static bool rt_interact_bmm_fwd(RtState *st, RtDtype dt,
                                RtSlot *all_f, RtSlot *pair_i, RtSlot *pair_j, RtSlot *out,
                                int32_t B, int32_t F, int32_t D, int32_t P,
                                char *errcode, char *errbuf, size_t errsz) {
    W10cIbmmSlot sl[4] = {rt_ibmm_pack_slot(all_f), rt_ibmm_pack_slot(pair_i),
                          rt_ibmm_pack_slot(pair_j), rt_ibmm_pack_slot(out)};
    W10cIbmmBmmPlan pl;
    RtInteractBmmState *bs = NULL;
    CUdeviceptr scratch = 0;
    if (!rt_ibmm_bmm_setup(st, 0, dt, B, F, D, P, sl, 4, &pl, &bs, &scratch, errcode, errbuf, errsz)) return false;
    bool ok = false;
    if (rt_ibmm_gemm(st, dt, CUBLAS_OP_T, CUBLAS_OP_N, F, F, D, all_f->dev_ptr, D, pl.stride_x,
                     all_f->dev_ptr, D, pl.stride_x, scratch, F, pl.stride_c, B) != CUBLAS_STATUS_SUCCESS) {
        IBMM_E("ERR_CUDA", "interact_bmm fwd cublasGemmStridedBatchedEx failed");
        goto fwd_done;
    }
    st->cublas_calls++;
    CUfunction fn_pack = bs->fn[dt == DT_F32 ? RT_IBMM_TRIU_PACK_F32 : RT_IBMM_TRIU_PACK_BF16];
    for (int64_t b0 = 0; b0 < (int64_t)B; b0 += 65535) {
        W10cIbmmChunk ch = {0};
        if (w10c_ibmm_chunk_step(b0, B, F, D, P, pl.elem_bytes, (uint8_t *)&ch, (int64_t)sizeof(ch)) <= 0) {
            IBMM_E("ERR_INVALID_ARG", "interact_bmm fwd chunk step overflow");
            goto fwd_done;
        }
        int32_t nb = (int32_t)ch.nb;
        CUdeviceptr pd = scratch + (CUdeviceptr)ch.dots_off, pa = all_f->dev_ptr + (CUdeviceptr)ch.allf_off;
        CUdeviceptr ppi = pair_i->dev_ptr, ppj = pair_j->dev_ptr, po = out->dev_ptr + (CUdeviceptr)ch.out_off;
        void *params[9] = {&pd, &pa, &ppi, &ppj, &po, &nb, &F, &D, &P};
        if (!rt_ibmm_launch(st, fn_pack, (unsigned)pl.pack_gx, (unsigned)nb, 1u, 256u, params,
                            "interact_bmm triu_pack failed", errcode, errbuf, errsz))
            goto fwd_done;
    }
    ok = true;
fwd_done:
    rt_cuda_interact_bmm_scratch_release(st, bs);
    return ok;
}

static bool rt_interact_bmm_bwd(RtState *st, RtDtype dt,
                                RtSlot *all_f, RtSlot *dout, RtSlot *d_all_f,
                                int32_t B, int32_t F, int32_t D, int32_t P,
                                char *errcode, char *errbuf, size_t errsz) {
    W10cIbmmSlot sl[3] = {rt_ibmm_pack_slot(all_f), rt_ibmm_pack_slot(dout), rt_ibmm_pack_slot(d_all_f)};
    W10cIbmmBmmPlan pl;
    RtInteractBmmState *bs = NULL;
    CUdeviceptr scratch = 0;
    if (!rt_ibmm_bmm_setup(st, 1, dt, B, F, D, P, sl, 3, &pl, &bs, &scratch, errcode, errbuf, errsz)) return false;
    CUfunction fn_unpack = bs->fn[dt == DT_F32 ? RT_IBMM_TRIU_UNPACK_F32 : RT_IBMM_TRIU_UNPACK_BF16];
    for (int64_t b0 = 0; b0 < (int64_t)B; b0 += 65535) {
        W10cIbmmChunk ch = {0};
        if (w10c_ibmm_chunk_step(b0, B, F, D, P, pl.elem_bytes, (uint8_t *)&ch, (int64_t)sizeof(ch)) <= 0) {
            IBMM_E("ERR_INVALID_ARG", "interact_bmm bwd unpack chunk step overflow");
            goto bwd_fail;
        }
        int32_t nb = (int32_t)ch.nb;
        CUdeviceptr pdo = dout->dev_ptr + (CUdeviceptr)ch.out_off, ps = scratch + (CUdeviceptr)ch.dots_off;
        void *params[6] = {&pdo, &ps, &nb, &F, &D, &P};
        if (!rt_ibmm_launch(st, fn_unpack, (unsigned)F, (unsigned)nb, 1u, (unsigned)pl.unpack_bx, params,
                            "interact_bmm triu_unpack_sym failed", errcode, errbuf, errsz))
            goto bwd_fail;
    }
    if (rt_ibmm_gemm(st, dt, CUBLAS_OP_N, CUBLAS_OP_N, D, F, F, all_f->dev_ptr, D, pl.stride_x,
                     scratch, F, pl.stride_c, d_all_f->dev_ptr, D, pl.stride_x, B) != CUBLAS_STATUS_SUCCESS) {
        IBMM_E("ERR_CUDA", "interact_bmm bwd cublasGemmStridedBatchedEx failed");
        goto bwd_fail;
    }
    st->cublas_calls++;
    /* Dense-skip reads no scratch: release scratch right after the GEMM. */
    rt_cuda_interact_bmm_scratch_release(st, bs);
    CUfunction fn_skip = bs->fn[dt == DT_F32 ? RT_IBMM_ADD_SKIP_F32 : RT_IBMM_ADD_SKIP_BF16];
    for (int64_t b0 = 0; b0 < (int64_t)B; b0 += 65535) {
        W10cIbmmChunk ch = {0};
        if (w10c_ibmm_chunk_step(b0, B, F, D, P, pl.elem_bytes, (uint8_t *)&ch, (int64_t)sizeof(ch)) <= 0)
            return IBMM_E("ERR_INVALID_ARG", "interact_bmm bwd skip chunk step overflow");
        int32_t nb = (int32_t)ch.nb;
        CUdeviceptr pdo = dout->dev_ptr + (CUdeviceptr)ch.out_off, pdaf = d_all_f->dev_ptr + (CUdeviceptr)ch.allf_off;
        void *params[6] = {&pdo, &pdaf, &nb, &F, &D, &P};
        if (!rt_ibmm_launch(st, fn_skip, (unsigned)pl.skip_gx, (unsigned)nb, 1u, (unsigned)pl.skip_bx, params,
                            "interact_bmm add_dense_skip failed", errcode, errbuf, errsz))
            return false;
    }
    return true;
bwd_fail:
    rt_cuda_interact_bmm_scratch_release(st, bs);
    return false;
}

/* -------------------------------------------------------------------------
 * Async Non-Blocking Grouped NCCL AllToAll on Dedicated High-Priority Comm Stream
 * ------------------------------------------------------------------------- */

static bool rt_nccl_alltoall_async(RtState *st, int pg_id, uint64_t in_h, uint64_t out_h,
                                   int wait_eid, int done_eid,
                                   char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) return IBMM_E("ERR_INVALID_ARG", "NCCL_ALLTOALL_ASYNC is not allowed during CUDA Graph capture");
    RtCudaStreamsState *ss = rt_streams_ensure(st, errcode, errbuf, errsz);
    if (!ss) return false;
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    if (!pg->is_nccl || !pg->nccl_comm || !g_nccl.loaded)
        return IBMM_E("ERR_INVALID_ARG", "NCCL_ALLTOALL_ASYNC requires an active nccl process group");
    rt_nccl_p2p_resolve(st);
    if (!g_nccl_p2p.ncclGroupStart || !g_nccl_p2p.ncclGroupEnd || !g_nccl_p2p.ncclSend || !g_nccl_p2p.ncclRecv)
        return IBMM_E("ERR_UNSUPPORTED", "NCCL P2P symbols unavailable for NCCL_ALLTOALL_ASYNC");
    if (!rt_streams_check_event_opt(ss, wait_eid, "wait", errcode, errbuf, errsz) ||
        !rt_streams_check_event_opt(ss, done_eid, "done", errcode, errbuf, errsz))
        return false;
    RtSlot *in = rt_lookup_handle(st, in_h), *out = rt_lookup_handle(st, out_h);
    if (!in || !out) return IBMM_E("ERR_STALE_HANDLE", "stale handle in NCCL_ALLTOALL_ASYNC");
    W10cIbmmSlot sl[2] = {rt_ibmm_pack_slot(in), rt_ibmm_pack_slot(out)};
    W10cIbmmXferPlan pl;
    if (w10c_ibmm_a2a_plan(pg->world_size, pg->rank, (const uint8_t *)sl, (int64_t)sizeof(sl),
                           (uint8_t *)&pl, (int64_t)sizeof(pl)) != 0)
        return IBMM_E("ERR_INVALID_ARG", "NCCL_ALLTOALL_ASYNC invalid slots, dtype, or numel % world_size");
    /* persist-dist C5: schedule audit + lane mark + tracked submission on group comm lane. */
    if (!rt_fx_audit_prepare(st, pg, errcode, errbuf, errsz) ||
        !rt_streams_ensure_lane(st, ss, pg_id, errcode, errbuf, errsz))
        return false;
    RtCommLane *L = &ss->lanes[pg_id];
    if (!rt_streams_wait_event_on(st, ss, L->stream, wait_eid, errcode, errbuf, errsz)) return false;
    ss->comm_seq++;
    L->seq++;
    RtFxAuditRec ar = {pg_id, RT_FX_AUDIT_ASYNC + 5, in->numel, (int32_t)in->dtype, 0, 0};
    if (!rt_streams_lane_audit(st, ss, pg, &ar, errcode, errbuf, errsz)) return false;
    CUstream cstream = L->stream;
    size_t cbytes = (size_t)pl.cbytes;
    if (cbytes > 0 || pl.use_direct) rt_streams_lane_mark(st, ss, pg_id);
    if (cbytes > 0) {
        CUresult cr = st->cu.cuMemcpyDtoDAsync_v2
            ? st->cu.cuMemcpyDtoDAsync_v2(out->dev_ptr + (size_t)pl.full_stride,
                                          in->dev_ptr + (size_t)pl.full_stride, cbytes, cstream)
            : (CUresult)1;
        if (cr != CUDA_SUCCESS) return IBMM_E("ERR_CUDA", "NCCL_ALLTOALL_ASYNC self-copy failed");
    }
    if (pl.use_direct) {
        const uint8_t *sb = (const uint8_t *)(uintptr_t)in->dev_ptr;
        uint8_t *rb = (uint8_t *)(uintptr_t)out->dev_ptr;
        int W = pg->world_size, r = pg->rank;
        ncclDataType_t ndt = (ncclDataType_t)pl.chunk_or_ndt;
        bool ok = (g_nccl_p2p.ncclGroupStart() == ncclSuccess);
        if (ok) {
            for (int k = 1; k < W; ++k) {
                int to = (r + k) % W, from = (r - k + W) % W;
                if (g_nccl_p2p.ncclSend((const void *)(sb + cbytes * (size_t)to), (size_t)pl.we, ndt, to,
                                        pg->nccl_comm, cstream) != ncclSuccess) ok = false;
                if (g_nccl_p2p.ncclRecv((void *)(rb + cbytes * (size_t)from), (size_t)pl.we, ndt, from,
                                        pg->nccl_comm, cstream) != ncclSuccess) ok = false;
            }
            if (g_nccl_p2p.ncclGroupEnd() != ncclSuccess) ok = false;
        }
        if (!ok) {
            rt_nccl_abort_comm(pg);
            return IBMM_E(st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL",
                          "NCCL_ALLTOALL_ASYNC grouped ncclSend/ncclRecv failed");
        }
    }
    rt_streams_note_group_op(st, ss, pg_id);
    return rt_streams_record_done_on_lane(st, ss, pg_id, done_eid, errcode, errbuf, errsz);
}

/* -------------------------------------------------------------------------
 * Coalesced Scaled 2D Slice Copy & Fused AllToAll Sharded Pack/Unpack
 * ------------------------------------------------------------------------- */

static bool rt_interact_bmm_copy_2d_slice_scaled(RtState *st, RtDtype expect_dt,
                                                 RtSlot *src, RtSlot *dst,
                                                 int32_t B, int64_t ss, int64_t so,
                                                 int64_t ds, int64_t doff, int32_t w, float scale,
                                                 bool check_scale_alias,
                                                 char *errcode, char *errbuf, size_t errsz) {
    uint32_t sb = 0;
    memcpy(&sb, &scale, 4);
    W10cIbmmSlot sl[2] = {rt_ibmm_pack_slot(src), rt_ibmm_pack_slot(dst)};
    W10cIbmmXferPlan pl;
    if (w10c_ibmm_copy2d_plan((int64_t)expect_dt, B, ss, so, ds, doff, w, (int64_t)sb,
                              check_scale_alias ? 1 : 0, (const uint8_t *)sl, (int64_t)sizeof(sl),
                              (uint8_t *)&pl, (int64_t)sizeof(pl)) != 0)
        return IBMM_E("ERR_INVALID_ARG", "bad COPY_2D_SLICE args, bounds, or aliasing");
    RtInteractBmmState *bs = rt_cuda_interact_bmm_ensure(st, errcode, errbuf, errsz);
    if (!bs) return false;
    CUfunction fn = bs->fn[expect_dt == DT_F32 ? RT_IBMM_COPY2D_F32 : RT_IBMM_COPY2D_BF16];
    uint64_t uss = (uint64_t)ss, uds = (uint64_t)ds;
    for (int64_t b0 = 0; b0 < (int64_t)B; b0 += 65535) {
        int32_t nb = ((int64_t)B - b0 < 65535) ? (int32_t)((int64_t)B - b0) : 65535;
        uint64_t uso = (uint64_t)so + (uint64_t)b0 * uss, udo = (uint64_t)doff + (uint64_t)b0 * uds;
        CUdeviceptr p0 = src->dev_ptr, p1 = dst->dev_ptr;
        void *params[9] = {&p0, &p1, &nb, &uss, &uso, &uds, &udo, &w, &scale};
        if (!rt_ibmm_launch(st, fn, (unsigned)pl.gx, (unsigned)nb, 1u, 256u, params,
                            "COPY_2D_SLICE_SCALED failed", errcode, errbuf, errsz))
            return false;
    }
    return true;
}

static bool rt_interact_bmm_sharded_xfer(RtState *st, bool is_pack,
                                         RtSlot *src, RtSlot *dst,
                                         int32_t W, int32_t B, int32_t Tloc, int32_t D,
                                         int32_t Ftot, int32_t foff, float scale,
                                         char *errcode, char *errbuf, size_t errsz) {
    uint32_t sb = 0;
    memcpy(&sb, &scale, 4);
    W10cIbmmSlot sl[2] = {rt_ibmm_pack_slot(src), rt_ibmm_pack_slot(dst)};
    W10cIbmmXferPlan pl;
    if (w10c_ibmm_sharded_plan(is_pack ? 1 : 0, W, B, Tloc, D, Ftot, foff, (int64_t)sb,
                               (const uint8_t *)sl, (int64_t)sizeof(sl), (uint8_t *)&pl, (int64_t)sizeof(pl)) != 0)
        return IBMM_E("ERR_INVALID_ARG", "bad SHARDED_PACK_SCALED / SHARDED_UNPACK args or buffer size");
    RtInteractBmmState *bs = rt_cuda_interact_bmm_ensure(st, errcode, errbuf, errsz);
    if (!bs) return false;
    bool is_f32 = (src->dtype == DT_F32);
    CUfunction fn = bs->fn[is_pack ? (is_f32 ? RT_IBMM_PACK_F32 : RT_IBMM_PACK_BF16)
                                   : (is_f32 ? RT_IBMM_UNPACK_F32 : RT_IBMM_UNPACK_BF16)];
    if (pl.use_direct) {
        CUdeviceptr p0 = src->dev_ptr, p1 = dst->dev_ptr;
        void *params_pack[9] = {&p0, &p1, &W, &B, &Tloc, &D, &Ftot, &foff, &scale};
        void *params_unpack[8] = {&p0, &p1, &W, &B, &Tloc, &D, &Ftot, &foff};
        return rt_ibmm_launch(st, fn, (unsigned)pl.gx, (unsigned)B, (unsigned)W, 256u,
                              is_pack ? params_pack : params_unpack,
                              "SHARDED xfer launch failed", errcode, errbuf, errsz);
    }
    /* Fallback for B > 65535: chunk over W ranks using copy_2d_slice_scaled. */
    int32_t we = (int32_t)pl.we;
    for (int32_t k = 0; k < W; ++k) {
        int64_t sh_off = (int64_t)k * (int64_t)B * (int64_t)we;
        int64_t fl_off = ((int64_t)foff + (int64_t)k * (int64_t)Tloc) * (int64_t)D;
        bool ok = is_pack
            ? rt_interact_bmm_copy_2d_slice_scaled(st, src->dtype, src, dst, B, pl.full_stride, fl_off, we, sh_off, we, scale, false, errcode, errbuf, errsz)
            : rt_interact_bmm_copy_2d_slice_scaled(st, src->dtype, src, dst, B, we, sh_off, pl.full_stride, fl_off, we, 1.0f, false, errcode, errbuf, errsz);
        if (!ok) return false;
    }
    return true;
}

/* -------------------------------------------------------------------------
 * RPC Dispatcher: 1 = handled OK, -1 = handled ERROR, 0 = pass through
 * ------------------------------------------------------------------------- */

static int rt_cuda_interact_bmm_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                             char *payload, size_t payload_sz,
                                             char *errcode, char *errbuf, size_t errsz) {
    (void)payload_sz;
    char c0 = verb[0];
    if (c0 != 'I' && c0 != 'D' && c0 != 'N' && c0 != 'C' && c0 != 'S') return 0;
    char tbuf[512], *pbuf = tbuf;
    size_t tlen = 0;
    uint32_t spans[24] = {0};
    int n = ntoks > 3 ? ntoks - 3 : 0;
    bool packed = rt_ibmm_pack_toks(toks + 3, n, tbuf, sizeof(tbuf), &pbuf, &tlen, spans, 12);
    int64_t cfl = ((st->cublas.loaded && st->cublas.cublasGemmStridedBatchedEx) ? 1 : 0) |
                  (st->cu.is_mock ? 2 : 0) | (st->cu.is_capturing ? 4 : 0);
    size_t croom = rt_cuda_interact_bmm_capture_room(st, (const RtInteractBmmState *)st->cu.interact_bmm);
    W10cIbmmCmd cmd;
    int64_t vid = w10c_ibmm_parse_verb((const uint8_t *)verb, (int64_t)strlen(verb),
                                       (const uint8_t *)pbuf, (int64_t)tlen,
                                       (const uint8_t *)spans, (int64_t)sizeof(spans),
                                       packed ? ntoks : -1, cfl, (int64_t)croom,
                                       (uint8_t *)&cmd, (int64_t)sizeof(cmd));
    if (pbuf != tbuf) free(pbuf);
    if (vid == 0) return 0;
    payload[0] = '\0';
    if (vid < 0) {
        IBMM_E("ERR_PARSE", "interact_bmm bad arguments");
        return -1;
    }
    if (vid == 1) {
        RtInteractBmmState *bs = rt_cuda_interact_bmm_ensure(st, errcode, errbuf, errsz);
        return (bs && rt_cuda_interact_bmm_ensure_scratch(st, bs, (size_t)cmd.a[0], errcode, errbuf, errsz)) ? 1 : -1;
    }
    if (vid == 2 || vid == 3 || vid == 6 || vid == 7)
        return rt_interact_bmm_fwd(st, (RtDtype)cmd.dt, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                   rt_ext_slot(st, toks[5]), rt_ext_slot(st, toks[6]),
                                   (int32_t)cmd.a[0], (int32_t)cmd.a[1], (int32_t)cmd.a[2], (int32_t)cmd.a[3],
                                   errcode, errbuf, errsz) ? 1 : -1;
    if (vid == 4 || vid == 5 || vid == 8 || vid == 9)
        return rt_interact_bmm_bwd(st, (RtDtype)cmd.dt, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                   rt_ext_slot(st, toks[5]),
                                   (int32_t)cmd.a[0], (int32_t)cmd.a[1], (int32_t)cmd.a[2], (int32_t)cmd.a[3],
                                   errcode, errbuf, errsz) ? 1 : -1;
    if (vid == 10)
        return rt_nccl_alltoall_async(st, (int)cmd.a[0], cmd.h[0], cmd.h[1], (int)cmd.a[1], (int)cmd.a[2],
                                      errcode, errbuf, errsz) ? 1 : -1;
    float scale = 1.0f;
    if (cmd.flags && !rt_ext_parse_f32(toks[11], &scale)) {
        IBMM_E("ERR_PARSE", vid <= 12 ? "bad COPY_2D_SLICE scale" : "bad SHARDED_PACK_SCALED scale");
        return -1;
    }
    if (vid == 11 || vid == 12)
        return rt_interact_bmm_copy_2d_slice_scaled(st, (RtDtype)cmd.dt, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                                    (int32_t)cmd.a[0], cmd.a[1], cmd.a[2], cmd.a[3], cmd.a[4],
                                                    (int32_t)cmd.a[5], scale, cmd.flags != 0,
                                                    errcode, errbuf, errsz) ? 1 : -1;
    return rt_interact_bmm_sharded_xfer(st, cmd.flags != 0, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                        (int32_t)cmd.a[0], (int32_t)cmd.a[1], (int32_t)cmd.a[2], (int32_t)cmd.a[3],
                                        (int32_t)cmd.a[4], (int32_t)cmd.a[5], scale, errcode, errbuf, errsz) ? 1 : -1;
}

#undef IBMM_E
#endif /* ALIEN_ML_RT_CUDA_INTERACT_BMM_H */
