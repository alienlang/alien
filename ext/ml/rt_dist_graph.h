#ifndef ALIEN_ML_RT_DIST_GRAPH_H
#define ALIEN_ML_RT_DIST_GRAPH_H

/* Verified NCCL graph capture: one schedule per verification group V. Unspecified V is
 * the first captured group; an explicit V permits subgroups contained in V. The hash
 * covers group, order, shape, operation and partition, plus transport on V. Capture
 * never exchanges. Even failed local captures join END poisoned when V is known.
 * RUN verifies the hash and repeat count before launch. Close generations invalidate
 * stale graphs. A failed replay aborts all participants, not just the stalled lane.
 * Driver queries and aborts stay here; the leaves own capture and replay policy. */
static void rt_dg_streams_ensure(RtState *st);
static void rt_dg_abort_mask(RtState *st, uint32_t mask);
/* Async abort gates later device work on the drain. A missing helper uses bounded sync teardown. */
static bool rt_dg_abort_async(RtState *st, uint32_t mask, int gid);
static int rt_dg_drain_wait(RtState *st, int64_t wait_ms);
static inline bool rt_dg_drain_active(void);

#define RT_DIST_OP_GRAPH_RUN 20
#define RT_DIST_OP_GRAPH_CAPTURE 21
#define RT_DIST_OP_GRAPH_COMMIT 22 /* C4: post-replay commit of a multi-group graph (rt_dist_graph_run) */
#define RT_DGRAPH_MAX_COLLS (1u << 20)
#define RT_DGRAPH_MAX_REPEAT 4096
#define RT_DG_MAX_MARK_STRIDE 65536u
#define RT_CU_EVENT_RECORD_EXTERNAL 1u
#define RT_DG_COLL_PG_MASK 0x7fu
#define RT_DG_COLL_SPARSE  0x80u /* coll_pg[i] flag: collective i is an unmarked sparse NCCL collective */

#ifndef ALIEN_ML_HAVE_W2H_LEAVES
#error "rt_dist_graph.h requires -DALIEN_ML_HAVE_W2H_LEAVES and rt_dist_graph_leaves.o"
#endif
#ifndef ALIEN_ML_HAVE_W8C_DIST_LEAVES
#error "ext/ml/rt_dist_graph.h requires -DALIEN_ML_HAVE_W8C_DIST_LEAVES and rt_w8c_dist_leaves_{a,b,c}.o"
#endif
#include "rt_dist_oneshot.h" /* persist-dist C4: one-shot small-message all-reduce inside graphs */

typedef struct {
    int pg;                         /* verification group (-1 before first capture) */
    uint64_t gen;
    bool declared;
    uint32_t n;
    uint64_t hash;
    CUevent *marks;                 /* pre/post pairs, NULL for unmarked collectives */
    uint8_t *coll_pg;               /* pg in low seven bits, sparse flag in bit seven */
    uint32_t n_marks, cap_marks, used;
    uint64_t used_gen[RT_MAX_DIST_GROUPS];
    int try_pg;                     /* pending before the first successful enqueue */
    uint64_t try_gen;
    void **tail;                    /* dependencies immediately after the last collective */
    uint32_t tail_n, tail_cap;
    bool tail_ok, one_sided, fin_barrier, fin_commit;
    bool sparse_tail, sparse_any, has_replay_marks;
    int sparse_tail_pg;
    uint32_t sparse_tail_mask;
    int64_t sparse_lw;              /* disabling launch wait cannot disarm a captured sparse span */
    CUevent tail_mark;
} RtDistGraph;

static inline int rt_dg_coll_pg(const RtDistGraph *dg, uint32_t i) {
    return (int)(dg->coll_pg[i] & RT_DG_COLL_PG_MASK);
}

static RtDistGraph g_dgraph[RT_MAX_CGRAPHS];

/* A failed local capture still owes peers a poisoned CGRAPH_END on this generation. */
static struct RtDistGraphPending { bool on; int pg; uint64_t gen; } g_dg_pending;

typedef struct {
    bool tried;
    bool env;         /* ALIEN_ML_DIST_GRAPH=1: opt every group in */
    CUresult (*cuEventRecordWithFlags)(CUevent, CUstream, unsigned int);
    /* INFO telemetry */
    uint64_t n_captured, n_replays, n_replay_colls, replay_ns;
    /* C4: capture-dependency editing for the anchored final barrier (CUDA >= 11.3; absent = barrier at the end) */
    CUresult (*cuStreamGetCaptureInfo_v2)(CUstream, int *, uint64_t *, void **, void *const **, size_t *);
    CUresult (*cuStreamUpdateCaptureDependencies)(CUstream, void **, size_t, unsigned int);
} RtDistGraphState;

static RtDistGraphState g_dg;

static void rt_dg_resolve(RtState *st) {
    if (g_dg.tried || !st || !st->is_cuda || !st->cu.loaded) return;
    g_dg.tried = true;
    const char *e = getenv("ALIEN_ML_DIST_GRAPH");
    g_dg.env = e && strcmp(e, "1") == 0;
    if (st->cu.dl_handle && !st->cu.is_mock) {
        const RtDistDlSym syms[3] = {
            { &g_dg.cuEventRecordWithFlags, "cuEventRecordWithFlags", NULL },
            { &g_dg.cuStreamGetCaptureInfo_v2, "cuStreamGetCaptureInfo_v2", NULL },
            { &g_dg.cuStreamUpdateCaptureDependencies, "cuStreamUpdateCaptureDependencies", NULL }
        };
        uint64_t m = rt_dist_dl_load(st->cu.dl_handle, syms, 3);
        if ((m & 6ull) != 6ull) {
            g_dg.cuStreamGetCaptureInfo_v2 = NULL;
            g_dg.cuStreamUpdateCaptureDependencies = NULL;
        }
    }
}

/* Pinned flat layout matching DgWaitState in ext/ml/kernels/rt_dist_graph_leaves.aln. */
typedef struct {
    int64_t ci_pg, span_mask, span_start, pre_done;
    int64_t sparse_any, sparse_tail, sparse_tail_pg, sparse_tail_mask;
    int64_t tail_live, oe, oe_pg, os_exp;
    int64_t now, clk, nowatch, nowatch_ms;
    int64_t ci_mark_nonnull;
    int64_t out_watch_mask, out_watch_tmo, out_watch_pg;
    int64_t out_cpg, out_timeout, out_expired, out_err_mask;
} DgWaitState;
_Static_assert(sizeof(DgWaitState) == 192 && offsetof(DgWaitState, out_watch_mask) == 136 &&
               offsetof(DgWaitState, out_err_mask) == 184, "DgWaitState layout must match .aln");

extern int64_t dg_as_rec_kind(int64_t, int64_t, int64_t);
extern int64_t dg_as_fold_rec(const uint8_t *, int64_t, int64_t);
extern int64_t dg_as_final_step(uint8_t *, int64_t, int64_t);
extern int64_t dg_as_preflight(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t dg_as_tail_bytes(int64_t, int64_t, int64_t), dg_as_patch_tip(uint8_t *, int64_t, int64_t, int64_t);
extern int64_t dg_as_extent(int64_t, int64_t), dg_as_slot_meta(int64_t, const uint8_t *, int64_t, int64_t, int64_t);
extern int64_t dg_as_slot_shape(int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t dg_as_slot_matches(int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t dg_as_batch_plan(const uint8_t *, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t dg_as_watch_clock(uint8_t *, int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t dg_as_pending_refuses(const uint8_t *verb, int64_t n);
extern int64_t dg_as_req_optin(int64_t is_nccl, int64_t has_ev_fn, int64_t graph_req, int64_t env_on);
extern int64_t dg_as_mark_stride(int64_t pg_id, int64_t lw_ms, int64_t os_marks, int64_t stored_gen, const uint8_t *env, int64_t en);
extern int64_t dg_as_timeout_ms(int64_t pg_tmo, const uint8_t *env, int64_t en);
extern int64_t dg_as_next_marks_cap(int64_t n_marks, int64_t cap_marks);
extern int64_t dg_as_needs_commit(int64_t pg, int64_t used_mask);
extern int64_t dg_as_abort_set(int64_t pg, int64_t used_mask);
extern int64_t dg_as_can_batch_os(int64_t n, int64_t os_gcolls, int64_t flags, const uint8_t *marks, int64_t mn);
extern int64_t dg_as_prologue_check(int64_t flags, int64_t dg_pg, int64_t pg_id, int64_t dg_n);
extern int64_t dg_as_os_chan_tick(uint8_t *prog, int64_t pn, int64_t en, int64_t dn, int64_t now, int64_t lim_ms);
extern int64_t dg_as_capture_mode(int64_t numel, int64_t os_nomark, int64_t mstride, int64_t cur_n);
extern int64_t dg_as_wait_select_watch(uint8_t *st, int64_t stn, const uint8_t *tmo, int64_t tn);

#ifndef ALIEN_ML_HAVE_W11_CUDA_DIST_GRAPH_LEAVES
#error "ext/ml/rt_dist_graph.h requires -DALIEN_ML_HAVE_W11_CUDA_DIST_GRAPH_LEAVES + rt_w11_dist_graph_leaves.o"
#endif

/* The two W8C inputs are flat arrays of twelve i64 words, with no native padding. */
typedef struct { int64_t ecode_id, why_id, where_id, after_ms, multi; } W8cDgDiagOut;

_Static_assert(sizeof(RtDistGraph) == 256 && offsetof(RtDistGraph, pg) == 0 && offsetof(RtDistGraph, gen) == 8 &&
               offsetof(RtDistGraph, declared) == 16 && offsetof(RtDistGraph, n) == 20 &&
               offsetof(RtDistGraph, hash) == 24 && offsetof(RtDistGraph, used) == 56 &&
               offsetof(RtDistGraph, used_gen) == 64 && offsetof(RtDistGraph, try_pg) == 192 &&
               offsetof(RtDistGraph, try_gen) == 200 && offsetof(RtDistGraph, one_sided) == 225 &&
               offsetof(RtDistGraph, sparse_tail) == 228 && offsetof(RtDistGraph, sparse_any) == 229 &&
               offsetof(RtDistGraph, has_replay_marks) == 230 && offsetof(RtDistGraph, sparse_tail_pg) == 232 &&
               offsetof(RtDistGraph, sparse_tail_mask) == 236 && offsetof(RtDistGraph, sparse_lw) == 240 &&
               sizeof(int64_t[12]) == 96 &&
               sizeof(W8cDgDiagOut) == 40 && offsetof(W8cDgDiagOut, ecode_id) == 0 &&
               offsetof(W8cDgDiagOut, why_id) == 8 && offsetof(W8cDgDiagOut, where_id) == 16 &&
               offsetof(W8cDgDiagOut, after_ms) == 24 && offsetof(W8cDgDiagOut, multi) == 32 &&
               RT_DGRAPH_MAX_REPEAT == 4096 && RT_DG_MAX_MARK_STRIDE == 65536u && RT_DG_COLL_SPARSE == 0x80u &&
               RT_DIST_OP_GRAPH_RUN == 20 && RT_DIST_OP_GRAPH_CAPTURE == 21 && RT_DIST_OP_GRAPH_COMMIT == 22,
               "W8C dist_graph ABI layouts and constants must match rt_w8c_dist_leaves_c.aln");

extern int64_t w8c_dg_parse_verb(const uint8_t *v, int64_t vn, const uint8_t *b, int64_t bn, const uint8_t *sp, int64_t spn, int64_t nt, uint8_t *out, int64_t on);
extern int64_t w8c_dg_commit_state(uint8_t *dg, int64_t dgn, uint8_t *rec, int64_t rn, const uint8_t *in, int64_t inn);
extern int64_t w8c_dg_check_used_live(const uint8_t *dg, int64_t dgn, const uint8_t *cg, int64_t cgn, int64_t masks);
extern int64_t w8c_dg_wait_init(uint8_t *es, int64_t esn, uint8_t *op, int64_t opn, int64_t osm, const uint8_t *ot, int64_t otn, int64_t nw);
extern int64_t w8c_dg_wait_async_step(uint8_t *es, int64_t esn, int64_t masks, int64_t now);
extern int64_t w8c_dg_wait_diag_plan(const uint8_t *in, int64_t inn, int64_t amask, uint8_t *out, int64_t on);
extern int64_t w8c_dg_abort_stuck_collect(uint8_t *dg, int64_t dgn, uint8_t *out, int64_t on);
_Static_assert(RT_MAX_CGRAPHS == 258 && RT_MAX_DIST_GROUPS == 16 && sizeof(void *) == 8 &&
               offsetof(RtDistGraph, fin_barrier) == 226 && offsetof(RtDistGraph, fin_commit) == 227, "graph ABI");
extern int64_t w11_dg_graph_flags(int64_t, const uint8_t *, int64_t, int64_t);
extern int64_t w11_dg_group_check(const uint8_t *, int64_t, int64_t, int64_t);
extern int64_t w11_dg_note_abort_pick(int64_t, const uint8_t *, int64_t, uint8_t *, int64_t);
extern int64_t w11_dg_os_mask(int64_t, const uint8_t *, int64_t, int64_t, int64_t);
extern int64_t w11_dg_capture_ptr_check(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t w11_dg_wait_step_cur(int64_t, int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t w11_dg_replay_chunk(int64_t, int64_t, int64_t, int64_t);
extern int64_t w11_dg_anchor_ok(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t w11_dg_anchor_end_ok(int64_t, int64_t, int64_t);

/* Advertise graph opt-in only with driver support for replay marks. */
static uint32_t rt_dist_graph_req(RtState *st, const RtDistGroup *pg) {
    rt_dg_resolve(st);
    return (uint32_t)dg_as_req_optin((pg && pg->is_nccl) ? 1 : 0, g_dg.cuEventRecordWithFlags ? 1 : 0,
                                     pg ? (int64_t)pg->graph_req : 0, g_dg.env ? 1 : 0);
}

/* Engines may opt in unless the user explicitly opted out. */
static bool rt_dist_graph_req_capable(RtState *st, const RtDistGroup *pg) {
    rt_dg_resolve(st);
    return pg && pg->is_nccl && pg->nccl_comm && g_dg.cuEventRecordWithFlags && pg->graph_req >= 0;
}

static inline int64_t rt_dg_flags(int gid) {
    return (gid > 0 && gid < RT_MAX_CGRAPHS)
        ? w11_dg_graph_flags(gid, (const uint8_t *)&g_dgraph[gid], (int64_t)sizeof(RtDistGraph), g_dg_pending.on ? 1 : 0) : 0;
}
static bool rt_dist_graph_has(int gid) { return (rt_dg_flags(gid) & 1) != 0; }
static bool rt_dg_needs_verify(int gid) { return (rt_dg_flags(gid) & 2) != 0; }

static void rt_dist_graph_reset(int gid) {
    if (gid <= 0 || gid >= RT_MAX_CGRAPHS) return;
    free(g_dgraph[gid].tail);
    memset(&g_dgraph[gid], 0, sizeof(g_dgraph[gid]));
    g_dgraph[gid].pg = -1;
    g_dgraph[gid].try_pg = -1;
    rt_os_graph_reset(gid);
}

static void rt_dist_graph_clear_pending(void) { g_dg_pending.on = false; }

static void rt_dg_set_pending(int pg, uint64_t gen) {
    if (pg < 0 || pg >= RT_MAX_DIST_GROUPS) return;
    const RtDistGroup *g = &g_dist_groups[pg];
    if (!g->active || g->aborted || !g->is_nccl || g_dist_close_gen[pg] != gen) return;
    g_dg_pending = (struct RtDistGraphPending){true, pg, gen};
}

static void rt_dist_graph_note_abort(int gid) {
    int64_t p[2] = { -1, 0 };
    if (gid > 0 && gid < RT_MAX_CGRAPHS &&
        w11_dg_note_abort_pick(gid, (const uint8_t *)&g_dgraph[gid], (int64_t)sizeof(RtDistGraph), (uint8_t *)p, 16))
        rt_dg_set_pending((int)p[0], (uint64_t)p[1]);
}

/* A stuck capture cannot join END. Abort without stream work or blocking communicator destruction. */
static void rt_dist_graph_abort_pg_stuck(int pg_id, uint64_t gen) {
    if (pg_id < 0 || pg_id >= RT_MAX_DIST_GROUPS) return;
    if (g_dg_pending.on && g_dg_pending.pg == pg_id) g_dg_pending.on = false;
    RtDistGroup *pg = &g_dist_groups[pg_id];
    if (!pg->active || g_dist_close_gen[pg_id] != gen) return;
    rt_dist_abort_group(pg);
    if (pg->is_nccl && pg->nccl_comm) {
        ncclResult_t (*fn_abort)(ncclComm_t) =
            g_nccl.ncclCommAbort ? g_nccl.ncclCommAbort : g_nccl_p2p.ncclCommAbort;
        if (!fn_abort) {
            rt_nccl_p2p_resolve(NULL);
            fn_abort = g_nccl_p2p.ncclCommAbort;
        }
        if (fn_abort) {
            (void)fn_abort(pg->nccl_comm);
            pg->nccl_comm = NULL;
        }
    }
}

static void rt_dist_graph_abort_stuck(int gid) {
    if (gid <= 0 || gid >= RT_MAX_CGRAPHS) return;
    int64_t pairs[18 * 2];
    int64_t cnt = w8c_dg_abort_stuck_collect((uint8_t *)&g_dgraph[gid], (int64_t)sizeof(RtDistGraph),
                                             DG_OUT(pairs));
    for (int64_t i = 0; i < cnt; ++i) {
        rt_dist_graph_abort_pg_stuck((int)pairs[2 * i], (uint64_t)pairs[2 * i + 1]);
    }
}

/* Refuse collective work until an aborted capture has joined its peers. */
static inline bool rt_dist_graph_pending_refuses(const RtState *st, const char *verb) {
    if (!g_dg_pending.on || !st || !st->is_cuda || st->cu.is_capturing || !verb) return false;
    return dg_as_pending_refuses((const uint8_t *)verb, (int64_t)strlen(verb)) != 0;
}

/* CGRAPH_BEGIN <pg> (C4 B1): validates the declared verification group before the capture starts. */
static bool rt_dist_graph_decl_ok(int pg_id, char *errcode, char *errbuf, size_t errsz) {
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    if (!pg->is_nccl || !pg->nccl_comm) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CGRAPH_BEGIN %d: a graph's declared group must be a live NCCL process group", pg_id);
    return true;
}

/* CGRAPH_BEGIN <pg> succeeded: gid's verification group is pg from now on. */
static void rt_dist_graph_declare(int gid, int pg_id) {
    if (gid <= 0 || gid >= RT_MAX_CGRAPHS || pg_id < 0 || pg_id >= RT_MAX_DIST_GROUPS) return;
    RtDistGraph *dg = &g_dgraph[gid];
    dg->pg = pg_id;
    dg->gen = g_dist_close_gen[pg_id];
    dg->declared = true;
}

/* A failed declared begin also owes a rejected verification. */
static void rt_dist_graph_note_begin_fail(int pg_id) {
    if (pg_id >= 0 && pg_id < RT_MAX_DIST_GROUPS) rt_dg_set_pending(pg_id, g_dist_close_gen[pg_id]);
}

static void rt_dg_sleep_ns(long ns) {
    struct timespec sl = { 0, ns };
    nanosleep(&sl, NULL);
}

/* Destroys the graph's marks (after its exec is gone) and clears its record. */
static void rt_dist_graph_release(RtState *st, int gid) {
    if (gid <= 0 || gid >= RT_MAX_CGRAPHS) return;
    RtDistGraph *dg = &g_dgraph[gid];
    if (dg->marks || dg->tail_mark) {
        if (st && st->is_cuda && st->cu.loaded && st->cu.cuEventDestroy_v2 && !st->poisoned) {
            /* Destroying events mid-capture (another graph's CGRAPH_FREE) must not invalidate a
             * THREAD_LOCAL capture: relax this thread's mode around it, like rt_cgraph_discard. */
            CUstreamCaptureMode mode = CU_STREAM_CAPTURE_MODE_RELAXED;
            bool relaxed = st->cu.is_capturing && st->cu.cuThreadExchangeStreamCaptureMode &&
                           st->cu.cuThreadExchangeStreamCaptureMode(&mode) == CUDA_SUCCESS;
            for (uint32_t i = 0; dg->marks && i < dg->n_marks; ++i) {
                if (dg->marks[i]) (void)st->cu.cuEventDestroy_v2(dg->marks[i]);
            }
            if (dg->tail_mark) (void)st->cu.cuEventDestroy_v2(dg->tail_mark);
            if (relaxed) (void)st->cu.cuThreadExchangeStreamCaptureMode(&mode);
        }
        free(dg->marks);
    }
    free(dg->coll_pg);
    rt_dist_graph_reset(gid);
}

/* Reserves space for two more replay marks (one collective) without uint32_t wrap or realloc(..., 0). */
static bool rt_dg_reserve_marks(RtDistGraph *dg) {
    if (!dg) return false;
    int64_t nc64 = dg_as_next_marks_cap((int64_t)dg->n_marks, (int64_t)dg->cap_marks);
    if (nc64 <= 0) return false;
    if ((uint32_t)nc64 <= dg->cap_marks) return true;
    uint32_t nc = (uint32_t)nc64;
    CUevent *nm = (CUevent *)realloc(dg->marks, (size_t)nc * sizeof(CUevent));
    if (!nm) return false;
    dg->marks = nm;
    uint8_t *np = (uint8_t *)realloc(dg->coll_pg, (size_t)(nc / 2u));
    if (!np) return false; /* marks keeps its larger block; cap_marks stays, so the next call retries */
    dg->coll_pg = np;
    dg->cap_marks = nc;
    return true;
}

/* Creates n DISABLE_TIMING events in relaxed capture mode (safe mid-capture). */
static bool rt_dg_create_events_relaxed(RtState *st, CUevent *evs, int n) {
    if (!st->cu.cuEventCreate) return false;
    CUstreamCaptureMode mode = CU_STREAM_CAPTURE_MODE_RELAXED;
    bool relaxed = st->cu.cuThreadExchangeStreamCaptureMode &&
                   st->cu.cuThreadExchangeStreamCaptureMode(&mode) == CUDA_SUCCESS;
    bool ok = true;
    for (int i = 0; i < n; ++i) {
        evs[i] = NULL;
        if (ok && (st->cu.cuEventCreate(&evs[i], 2u /* DISABLE_TIMING */) != CUDA_SUCCESS || !evs[i])) ok = false;
    }
    if (relaxed) (void)st->cu.cuThreadExchangeStreamCaptureMode(&mode);
    if (!ok) {
        for (int i = 0; i < n; ++i) {
            if (evs[i] && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(evs[i]);
            evs[i] = NULL;
        }
    }
    return ok;
}

/* Creates the two marks of the next collective (relaxed capture mode: event creation mid-capture). */
static bool rt_dg_new_marks(RtState *st, RtDistGraph *dg, CUevent *pre, CUevent *post) {
    CUevent evs[2] = { NULL, NULL };
    if (!rt_dg_reserve_marks(dg) || !rt_dg_create_events_relaxed(st, evs, 2)) return false;
    dg->marks[dg->n_marks++] = evs[0];
    dg->marks[dg->n_marks++] = evs[1];
    dg->has_replay_marks = true;
    *pre = evs[0];
    *post = evs[1];
    dg->sparse_tail = false; /* every marked collective (all-reduce, gather / scatter / broadcast, multi) ends a sparse tail */
    dg->sparse_tail_mask = 0u;
    return true;
}

/* Stride N keeps every Nth pair. A sparse span uses launch wait plus the tightest
 * participating timeout, including an anchored tail event if no marked pair follows. */
static uint32_t g_dg_mark_stride[RT_MAX_DIST_GROUPS]; /* 0 = follow the env (default 1) */
static uint64_t g_dg_mark_gen[RT_MAX_DIST_GROUPS];    /* g_dist_close_gen[pg] when the verb set it */

/* Effective mark stride of pg: the DIST_GRAPH_MARKS value set on the live instance of pg, else the env, else 1. */
static uint32_t rt_dg_mark_stride(int pg_id) {
    int64_t sg = (pg_id >= 0 && pg_id < RT_MAX_DIST_GROUPS)
        ? ((int64_t)g_dg_mark_stride[pg_id] | ((int64_t)(g_dg_mark_gen[pg_id] == g_dist_close_gen[pg_id] ? 1 : 0) << 32))
        : 0;
    const char *e = getenv("ALIEN_ML_DIST_GRAPH_MARK_STRIDE");
    const char *es = e ? e : "";
    return (uint32_t)dg_as_mark_stride((int64_t)pg_id, rt_nccl_launch_wait_ms(), rt_os_marks_env() ? 1 : 0, sg,
                                       (const uint8_t *)es, (int64_t)strlen(es));
}

/* Unmarked pairs reserve the same indices as real events. */
static bool rt_dg_null_marks(RtDistGraph *dg) {
    if (!rt_dg_reserve_marks(dg)) return false;
    dg->marks[dg->n_marks++] = NULL;
    dg->marks[dg->n_marks++] = NULL;
    return true;
}

/* Records one replay mark on the capturing stream. */
static bool rt_dg_mark(CUevent ev, CUstream s) {
    return g_dg.cuEventRecordWithFlags(ev, s, RT_CU_EVENT_RECORD_EXTERNAL) == CUDA_SUCCESS;
}

static ncclRedOp_t rt_dg_redop(int op) { return op == 0 ? ncclSum : (op == 1 ? ncclAvg : ncclMax); }

/* Use the channel selected before mark creation. The hash records the actual kernel kind. */
static int rt_dg_reduce(RtState *st, RtDistGroup *pg, RtOsChan *c, const void *in, void *out, size_t n,
                        size_t bytes, ncclDataType_t ndt, int dt, int op, CUstream s) {
    if (!n) return 0;
    if (!c) return g_nccl.ncclAllReduce(in, out, n, ndt, rt_dg_redop(op), pg->nccl_comm, s) == ncclSuccess ? 0 : -1;
    bool two = rt_os_twoshot(pg, c, bytes);
    if (!rt_os_submit(st, pg, c, (uintptr_t)in, (uintptr_t)out, two ? bytes : n, dt, op, s, two)) return -1;
    int gid = st->cu.capturing_gid;
    if (gid > 0 && gid < RT_MAX_CGRAPHS) g_os_gcolls[gid]++;
    g_osg.n_captured++;
    return two ? 2 : 1;
}

/* Packed multi-tensor reductions own their surrounding marks. */
static int rt_dg_enqueue_allreduce(RtState *st, RtDistGroup *pg, const void *in, void *out, size_t n,
                                   ncclDataType_t ndt, int dt, int op, CUstream s) {
    int64_t bytes = dg_as_extent(n, rt_dtype_size((RtDtype)dt));
    if (bytes < 0) return -1;
    RtOsChan *c = rt_os_eligible(pg, bytes, dt, op, (uintptr_t)in, (uintptr_t)out);
    return rt_dg_reduce(st, pg, c, in, out, n, bytes, ndt, dt, op, s);
}

/* One captured collective's schedule record (folded into the graph hash; 48 bytes, no padding). */
typedef struct {
    int32_t pg, op;     /* op: 1 allreduce, 2 allgather, 3 reducescatter, 4 broadcast, 8 allreduce_multi */
    int64_t seq, numel; /* numel: input elements (multi: padded flat elements) */
    int32_t dtype, meta;/* meta: red_op, broadcast root, or multi meta3 (sizes hash << 2 | red_op) */
    int32_t kind, n;    /* kind: rt_dg_enqueue_allreduce transport (0 = NCCL); n: multi tensor count */
    uint64_t aux;       /* multi: 64-bit FNV of the per-tensor sizes */
} RtDgRec;
_Static_assert(sizeof(RtDgRec) == 48 && offsetof(RtDgRec, pg) == 0 && offsetof(RtDgRec, op) == 4 &&
               offsetof(RtDgRec, seq) == 8 && offsetof(RtDgRec, numel) == 16 && offsetof(RtDgRec, dtype) == 24 &&
               offsetof(RtDgRec, meta) == 28 && offsetof(RtDgRec, kind) == 32 && offsetof(RtDgRec, n) == 36 &&
               offsetof(RtDgRec, aux) == 40, "RtDgRec layout must match DgRec");

static int32_t rt_dg_rec_kind(const RtDistGraph *dg, int pg_id, int kind) {
    return (int32_t)dg_as_rec_kind((int64_t)dg->pg, (int64_t)pg_id, (int64_t)kind);
}

/* Stream being captured by the collective in flight (set by rt_dg_capture_prologue). */
static CUstream g_dg_cap_s;

/* Queries current capture dependencies on stream s (returns NULL on absence/failure). */
static void *const *rt_dg_get_cap_deps(CUstream s, size_t *nd_out) {
    *nd_out = 0;
    if (!g_dg.cuStreamGetCaptureInfo_v2 || !s) return NULL;
    int status = 0;
    uint64_t id = 0;
    void *graph = NULL, *const *deps = NULL;
    if (g_dg.cuStreamGetCaptureInfo_v2(s, &status, &id, &graph, &deps, nd_out) != CUDA_SUCCESS || !deps) {
        *nd_out = 0;
        return NULL;
    }
    return deps;
}

/* If a dependency query fails, append the barrier at the graph end instead. */
static void rt_dg_save_tail(RtDistGraph *dg) {
    dg->tail_ok = false;
    size_t nd = 0;
    void *const *deps = rt_dg_get_cap_deps(g_dg_cap_s, &nd);
    if (!deps) return;
    int64_t bytes = dg_as_tail_bytes(nd, dg->tail_cap, dg->tail != NULL);
    if (!bytes) return;
    if (bytes < 0) {
        bytes = -bytes;
        void **nt = realloc(dg->tail, (size_t)bytes);
        if (!nt) return;
        dg->tail = nt;
        dg->tail_cap = (uint32_t)nd;
    }
    memcpy(dg->tail, deps, (size_t)bytes);
    dg->tail_n = (uint32_t)nd;
    dg->tail_ok = true;
}

static void rt_dg_capture_commit_ex(RtDistGraph *dg, int pg_id, const RtDgRec *rec, bool sparse_unmarked, int64_t lw_ms) {
    rt_dg_save_tail(dg);
    uint32_t idx = dg->n;
    RtDgRec out_rec;
    const int64_t cin[12] = {
        pg_id, rec->op, rec->seq, rec->numel, rec->dtype, rec->meta, rec->kind, rec->n, (int64_t)rec->aux,
        (int64_t)g_dist_close_gen[pg_id], sparse_unmarked ? 1 : 0, lw_ms
    };
    int64_t cpg = w8c_dg_commit_state(DG_OUT(*dg), DG_OUT(out_rec), DG_IN(cin));
    if (cpg >= 0) dg->coll_pg[idx] = (uint8_t)cpg;
    dg->hash = (uint64_t)dg_as_fold_rec(DG_IN(out_rec), (int64_t)dg->hash);
    g_dg.n_captured++;
}

static void rt_dg_capture_commit(RtDistGraph *dg, int pg_id, const RtDgRec *rec) {
    rt_dg_capture_commit_ex(dg, pg_id, rec, false, 0);
}

#define RT_DG_FAIL(code, ...) do { strcpy(errcode, code); snprintf(errbuf, errsz, __VA_ARGS__); return false; } while (0)
#define RT_DG_FAILN(code, ...) do { strcpy(errcode, code); snprintf(errbuf, errsz, __VA_ARGS__); return NULL; } while (0)

/* Check negotiation and group containment before allocating or recording anything. */
static RtDistGroup *rt_dg_capture_prologue(RtState *st, int pg_id, const char *what, RtDistGraph **dgp,
                                           char *errcode, char *errbuf, size_t errsz) {
    g_fx.t0_ns = 0; /* not an executed collective: keep it out of dist_colls / dist_coll_ns */
    g_dg_cap_s = st->cu.stream;
    int gid = st->cu.capturing_gid;
    if (gid <= 0 || gid >= RT_MAX_CGRAPHS) RT_DG_FAILN("ERR_INVALID_ARG", "no CUDA Graph capture in progress");
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return NULL;
    RtDistGraph *dg = &g_dgraph[gid];
    bool negotiated = pg->world_size <= 1 ? rt_dist_graph_req(st, pg) != 0 : pg->fx_graph_ok != 0;
    int64_t pflags = ((pg->is_nccl && pg->nccl_comm) ? 1 : 0) | (pg->world_size > 1 ? 2 : 0) |
                     (rt_fx_enabled(st) ? 4 : 0) | (negotiated ? 8 : 0) |
                     (g_dg.cuEventRecordWithFlags ? 16 : 0) | (dg->declared ? 32 : 0) |
                     ((dg->pg >= 0 && rt_dist_group_within(pg_id, dg->pg)) ? 64 : 0);
    int64_t prc = dg_as_prologue_check(pflags, (int64_t)dg->pg, (int64_t)pg_id, (int64_t)dg->n);
    if (prc >= -5 && prc <= -1) {
        static const char *const perrs[5] = {
            "dist operations cannot run during CUDA Graph capture (needs an NCCL process group)",
            "dist operations cannot run during CUDA Graph capture (ALIEN_ML_DIST_FAST_EXCHANGE=0)",
            "dist operations cannot run during CUDA Graph capture unless graph collectives are negotiated on pg",
            "a CUDA Graph may capture collectives of one process group only; declare a containing group with CGRAPH_BEGIN <pg>",
            "graph-captured collective refused: pg is not contained in the group declared by CGRAPH_BEGIN"
        };
        RT_DG_FAILN("ERR_INVALID_ARG", "%s (%s on pg %d, graph %d)", perrs[-prc - 1], what, pg_id, gid);
    }
    if (dg->pg < 0) {
        dg->try_pg = pg_id;
        dg->try_gen = g_dist_close_gen[pg_id];
    }
    if (prc == -6) RT_DG_FAILN("ERR_INVALID_ARG", "too many collectives in one CUDA Graph");
    *dgp = dg;
    return pg;
}

/* Raw pointers and slots share one enqueue and commit path. The caller retains the
 * buffers until graph release. Only channel work and stride-selected reductions omit marks. */
static bool rt_dg_capture_buffers(RtState *st, RtDistGraph *dg, RtDistGroup *pg, RtDgRec rec, int64_t count,
                                  CUdeviceptr src, CUdeviceptr dst, ncclDataType_t ndt, const char *what,
                                  char *errcode, char *errbuf, size_t errsz) {
    int64_t bytes = dg_as_extent(count, rt_dtype_size((RtDtype)rec.dtype));
    if (bytes < 0) RT_DG_FAIL("ERR_INVALID_ARG", "graph-captured %s byte extent overflow", what);
    RtOsChan *c = rec.op == 1 ? rt_os_eligible(pg, bytes, rec.dtype, rec.meta, src, dst) : NULL;
    bool nomark = c && !rt_os_marks_env();
    int mode = rec.op == 1 ? (int)dg_as_capture_mode(count, nomark, nomark ? 1 : rt_dg_mark_stride(rec.pg), dg->n) : 2;
    CUevent pre = NULL, post = NULL;
    if (mode == 2 ? !rt_dg_new_marks(st, dg, &pre, &post) : !rt_dg_null_marks(dg)) {
        if (rec.op != 1) RT_DG_FAIL("ERR_DIST_NCCL", "enqueueing the NCCL %s into the CUDA Graph capture failed", what);
        RT_DG_FAIL("ERR_OOM", "could not %s of a graph-captured collective", mode == 2 ? "create the replay marks" : "grow the replay mark table");
    }
    CUstream s = st->cu.stream;
    const void *in = (const void *)(uintptr_t)src;
    void *out = (void *)(uintptr_t)dst;
    int kind = 0;
    bool ok = !pre || rt_dg_mark(pre, s);
    if (ok && count) {
        if (rec.op == 1) {
            kind = rt_dg_reduce(st, pg, c, in, out, count, bytes, ndt, rec.dtype, rec.meta, s);
            ok = kind >= 0 && (mode != 0 || kind != 0);
        } else if (rec.op == 2) ok = g_nccl.ncclAllGather(in, out, count, ndt, pg->nccl_comm, s) == ncclSuccess;
        else if (rec.op == 3) ok = g_nccl.ncclReduceScatter(in, out, count, ndt, rt_dg_redop(rec.meta), pg->nccl_comm, s) == ncclSuccess;
        else ok = g_nccl.ncclBroadcast(in, out, count, ndt, rec.meta, pg->nccl_comm, s) == ncclSuccess;
    }
    if (!ok || (post && !rt_dg_mark(post, s))) {
        if (rec.op == 1) RT_DG_FAIL("ERR_DIST_NCCL", "enqueueing the all-reduce (%s) into the CUDA Graph capture failed", nomark ? "one-shot" : "NCCL");
        RT_DG_FAIL("ERR_DIST_NCCL", "enqueueing the NCCL %s into the CUDA Graph capture failed", what);
    }
    rec.kind = kind ? rt_dg_rec_kind(dg, rec.pg, kind) : 0;
    rec.aux = kind == 2 ? st->cu.ts_cap : 0;
    bool sparse = mode == 1 && kind == 0;
    rt_dg_capture_commit_ex(dg, rec.pg, &rec, sparse, sparse ? rt_nccl_launch_wait_ms() : 0);
    return true;
}

static bool rt_dg_capture_slot_op(RtState *st, int op, int id, int64_t seq, const char *name, int root,
                                  uint64_t input, uint64_t into, uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    static const char *const names[] = { "DIST_ALLREDUCE", "DIST_ALLGATHER", "DIST_REDUCESCATTER", "DIST_BROADCAST" };
    const char *what = names[op - 1];
    RtDistGraph *dg = NULL;
    RtDistGroup *pg = rt_dg_capture_prologue(st, id, what, &dg, errcode, errbuf, errsz);
    if (!pg) return false;
    int meta = (int)dg_as_slot_meta(op, (const uint8_t *)name, name ? strlen(name) : 0, root, pg->world_size);
    if (meta == -2) RT_DG_FAIL("ERR_INVALID_ARG", "invalid src_rank %d", root);
    if (meta < 0) RT_DG_FAIL("ERR_INVALID_ARG", "unsupported %s op: %s", what, name ? name : "");
    RtSlot *in = rt_lookup_handle(st, input), *out;
    ncclDataType_t ndt = ncclFloat32;
    if (!in) RT_DG_FAIL("ERR_STALE_HANDLE", "stale input handle");
    if (!in->is_cuda || !rt_dtype_to_nccl(in->dtype, &ndt))
        RT_DG_FAIL("ERR_INVALID_ARG", "graph-captured %s needs a CUDA tensor of an NCCL dtype", what);
    struct { int64_t want, count; } plan;
    if (!dg_as_slot_shape(op, in->numel, pg->world_size, DG_OUT(plan))) {
        if (op == 2) RT_DG_FAIL("ERR_INVALID_ARG", "allgather output size overflow");
        RT_DG_FAIL("ERR_INVALID_ARG", "an uneven DIST_REDUCESCATTER (numel %" PRId64 " %% world_size %d != 0: floor shards "
                   "via grouped ncclReduce) cannot be captured into a CUDA Graph; pad the input", in->numel, pg->world_size);
    }
    int slot = -1;
    if (into) {
        out = rt_lookup_handle(st, into);
        if (!out) RT_DG_FAIL("ERR_STALE_HANDLE", "stale output handle");
        if (!dg_as_slot_matches(in->dtype, plan.want, out->is_cuda, out->dtype, out->numel))
            RT_DG_FAIL("ERR_INVALID_ARG", "graph-captured %s output must be a CUDA tensor of the input dtype with %" PRId64 " elements", what, plan.want);
        *out_h = into;
    } else {
        slot = rt_alloc_slot(st, in->dtype, plan.want, out_h, errbuf, errsz);
        if (slot < 0) { strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM"); return false; }
        in = rt_lookup_handle(st, input); /* allocation may relocate the slot table */
        if (!in) { rt_free_slot_idx(st, slot); RT_DG_FAIL("ERR_STALE_HANDLE", "stale input handle"); }
        out = &st->slots[slot];
    }
    RtDgRec rec = { id, op, seq, in->numel, in->dtype, meta, 0, 0, 0 };
    bool ok = rt_dg_capture_buffers(st, dg, pg, rec, plan.count, in->dev_ptr, out->dev_ptr, ndt, what, errcode, errbuf, errsz);
    if (!ok && slot >= 0) rt_free_slot_idx(st, slot);
    return ok;
}

static bool rt_dist_graph_capture_allreduce(RtState *st, int pg_id, int64_t seq_num, const char *op_str,
                                            uint64_t in_h, uint64_t into_h, uint64_t *out_h,
                                            char *errcode, char *errbuf, size_t errsz) {
    return rt_dg_capture_slot_op(st, 1, pg_id, seq_num, op_str, 0, in_h, into_h, out_h, errcode, errbuf, errsz);
}

static bool rt_dg_capture_ptr(RtState *st, int op, int id, int64_t seq, int red, CUdeviceptr in, CUdeviceptr out,
                              int64_t n, RtDtype dt, char *errcode, char *errbuf, size_t errsz) {
    RtDistGraph *dg = NULL;
    ncclDataType_t ndt = ncclFloat32;
    RtDistGroup *pg = rt_dg_capture_prologue(st, id, op == 1 ? "DIST_ALLREDUCE" : "DIST_ALLGATHER", &dg, errcode, errbuf, errsz);
    if (!pg) return false;
    if (!w11_dg_capture_ptr_check(op, red, n, in, out, rt_dtype_to_nccl(dt, &ndt)))
        RT_DG_FAIL("ERR_INVALID_ARG", "%s", op == 1 ? "graph-captured all-reduce needs device buffers, an NCCL dtype and sum / mean / max"
                                                    : "graph-captured all-gather needs device buffers and an NCCL dtype");
    RtDgRec rec = { id, op, seq, n, dt, red, 0, 0, 0 };
    return rt_dg_capture_buffers(st, dg, pg, rec, n, in, out, ndt, op == 1 ? "all-reduce" : "all-gather", errcode, errbuf, errsz);
}
static bool rt_dist_graph_capture_allreduce_ptr(RtState *st, int id, int64_t seq, int red, CUdeviceptr in, CUdeviceptr out,
                                                int64_t n, RtDtype dt, char *ec, char *eb, size_t sz) {
    return rt_dg_capture_ptr(st, 1, id, seq, red, in, out, n, dt, ec, eb, sz);
}
static bool rt_dist_graph_capture_allgather_ptr(RtState *st, int id, int64_t seq, CUdeviceptr in, CUdeviceptr out,
                                                int64_t n, RtDtype dt, char *ec, char *eb, size_t sz) {
    return rt_dg_capture_ptr(st, 2, id, seq, 0, in, out, n, dt, ec, eb, sz);
}

static bool rt_dist_graph_capture_allgather(RtState *st, int pg_id, int64_t seq_num, uint64_t in_h, uint64_t into_h,
                                            uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    return rt_dg_capture_slot_op(st, 2, pg_id, seq_num, NULL, 0, in_h, into_h, out_h, errcode, errbuf, errsz);
}

static bool rt_dist_graph_capture_broadcast(RtState *st, int pg_id, int64_t seq_num, int src_rank, uint64_t in_h,
                                            uint64_t into_h, uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    return rt_dg_capture_slot_op(st, 4, pg_id, seq_num, NULL, src_rank, in_h, into_h, out_h, errcode, errbuf, errsz);
}

static bool rt_dist_graph_capture_reducescatter(RtState *st, int pg_id, int64_t seq_num, const char *op_str, uint64_t in_h,
                                                uint64_t into_h, uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    return rt_dg_capture_slot_op(st, 3, pg_id, seq_num, op_str, 0, in_h, into_h, out_h, errcode, errbuf, errsz);
}

static RtDistGroup *rt_dg_group(int gid, char *errcode, char *errbuf, size_t errsz) {
    RtDistGraph *dg = &g_dgraph[gid];
    RtDistGroup *pg = (dg->pg >= 0 && dg->pg < RT_MAX_DIST_GROUPS) ? &g_dist_groups[dg->pg] : NULL;
    int64_t fl = pg ? ((pg->active ? 1 : 0) | (pg->aborted ? 2 : 0) | (pg->nccl_comm ? 4 : 0)) : 0;
    int64_t rc = w11_dg_group_check(DG_IN(*dg), fl, pg ? (int64_t)g_dist_close_gen[dg->pg] : 0);
    if (rc == 0) return pg;
    if (rc == -2)
        rt_op_errf(errcode, errbuf, errsz, "ERR_DIST_GROUP_ABORTED",
                   "CUDA Graph %d captured collectives of process group %d, which was destroyed since; "
                   "CGRAPH_FREE it and re-capture", gid, dg->pg);
    else if (rc == -3)
        rt_op_errf(errcode, errbuf, errsz, "ERR_DIST_GROUP_ABORTED",
                   "CUDA Graph %d: process group %d is aborted", gid, dg->pg);
    return NULL;
}

static bool rt_dg_preflight_exchange(RtState *st, RtDistGroup *pg, int op, uint64_t hash, int64_t extra,
                                     uint32_t n_colls, bool local_ok, char *ec, char *eb, size_t ebsz) {
    DistPreflight rec;
    if (!dg_as_preflight(pg->pg_id, op, pg->graph_seq, hash, extra, n_colls, local_ok, DG_OUT(rec)))
        return rt_dist_errf(ec, eb, ebsz, "ERR_INTERNAL", "invalid graph preflight");
    return dist_nccl_preflight(st, pg, &rec, true, NULL, ec, eb, ebsz);
}

/* C4: every OTHER group with captured collectives is still the live group the graph captured. */
static bool rt_dg_used_live(int gid, char *errcode, char *errbuf, size_t errsz) {
    const RtDistGraph *dg = &g_dgraph[gid];
    int64_t act_m = 0, ab_m = 0, cm_m = 0;
    for (int g = 0; g < RT_MAX_DIST_GROUPS; ++g) {
        if (g_dist_groups[g].active) act_m |= (INT64_C(1) << g);
        if (g_dist_groups[g].aborted) ab_m |= (INT64_C(1) << g);
        if (g_dist_groups[g].nccl_comm) cm_m |= (INT64_C(1) << g);
    }
    int64_t rc = w8c_dg_check_used_live(DG_IN(*dg), DG_IN(g_dist_close_gen), act_m | (ab_m << 16) | (cm_m << 32));
    if (rc < 0) return true;
    int g = (int)(rc & 0xff);
    return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_GROUP_ABORTED",
                        "CUDA Graph %d captured collectives of process group %d, which is %s since; "
                        "CGRAPH_FREE it and re-capture", gid, g, (rc >> 8) ? "destroyed" : "aborted");
}

/* A failed local capture joins poisoned. Do not overwrite its original error. */
static bool rt_dist_graph_end_verify(RtState *st, int gid, bool local_ok, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_dg_needs_verify(gid)) return local_ok;
    RtDistGraph *dg = &g_dgraph[gid];
    char gc[64] = {0}, gb[256] = {0};
    RtDistGroup *pg = rt_dg_group(gid, gc, gb, sizeof(gb));
    if (!pg) {
        if (local_ok) rt_op_errf(errcode, errbuf, errsz, gc, "%s", gb);
        return false;
    }
    if (local_ok && !rt_dg_used_live(gid, errcode, errbuf, errsz)) local_ok = false; /* joins poisoned below */
    char ec[64] = {0}, eb[256] = {0};
    bool ok = rt_dg_preflight_exchange(st, pg, RT_DIST_OP_GRAPH_CAPTURE, dg->hash, 0, dg->n, local_ok, ec, eb, sizeof(eb));
    if (!local_ok) return false;
    if (!ok) {
        const char *code = ec[0] ? ec : "ERR_INTERNAL";
        return rt_dist_errf(errcode, errbuf, errsz, code,
                            "CGRAPH_END capture verification (%u collectives, verified on pg %d): %s%s", dg->n, dg->pg, eb,
                            strcmp(code, "ERR_DIST_SCHEDULE_MISMATCH") == 0
                                ? " (ranks captured different collectives: count, order, group, root, op, dtype or size)" : "");
    }
    pg->graph_seq++;
    return true;
}

/* Consume a pending rejection exactly once. Failed exchanges do not advance graph_seq. */
static void rt_dist_graph_join_pending(RtState *st, char *errbuf, size_t errsz) {
    if (!g_dg_pending.on) return;
    struct RtDistGraphPending pd = g_dg_pending;
    g_dg_pending.on = false;
    const char *rt_env = getenv("ALIEN_ML_DIST_REJECT_TOGETHER");
    if (!st || st->poisoned || (rt_env && strcmp(rt_env, "0") == 0) || pd.pg < 0 || pd.pg >= RT_MAX_DIST_GROUPS) return;
    RtDistGroup *pg = &g_dist_groups[pd.pg];
    if (!pg->active || pg->aborted || !pg->nccl_comm || g_dist_close_gen[pd.pg] != pd.gen) return;
    char ec[64] = {0}, eb[256] = {0};
    (void)rt_dg_preflight_exchange(st, pg, -1, 0, 0, 0, false, ec, eb, sizeof(eb));
    if (errbuf && errsz > 0) {
        size_t used = strlen(errbuf);
        if (used < errsz) {
            snprintf(errbuf + used, errsz - used,
                     " (capture aborted by earlier failure; joined pg %d CGRAPH_END verification rejected: %s)",
                     pd.pg, ec[0] ? ec : "ok");
        }
    }
}

/* Per-collective NCCL timeout of pg (the group timeout, ALIEN_ML_NCCL_TIMEOUT_MS overrides; 0 = none). */
static int64_t rt_dg_timeout_ms(const RtDistGroup *pg) {
    const char *ov = getenv("ALIEN_ML_NCCL_TIMEOUT_MS");
    const char *es = ov ? ov : "";
    return dg_as_timeout_ms(pg ? (int64_t)pg->timeout_ms : 0, (const uint8_t *)es, (int64_t)strlen(es));
}

static bool rt_dg_needs_commit(const RtDistGraph *dg) {
    return dg_as_needs_commit((int64_t)dg->pg, (int64_t)dg->used) != 0;
}

/* Groups a failed replay aborts: every group with captured collectives, plus V when the graph commits on V. */
static uint32_t rt_dg_abort_set(const RtDistGraph *dg) {
    return (uint32_t)dg_as_abort_set((int64_t)dg->pg, (int64_t)dg->used);
}

static void rt_dg_abort_replay(RtState *st, const RtDistGraph *dg, RtDistGroup *stuck) {
    rt_dg_streams_ensure(st);
    uint32_t all = rt_dg_abort_set(dg);
    uint32_t others = all & ~(1u << (int)(stuck - g_dist_groups));
    if (others == 0) {
        rt_nccl_abort_comm(stuck); /* bounded helper-thread abort; on expiry it poisons the session */
        return;
    }
    rt_dg_abort_mask(st, all);
    if (stuck->nccl_comm) rt_nccl_abort_comm(stuck); /* not live NCCL in the mask walk: still mark it aborted */
}

/* Marks every group with captured collectives aborted (stream fault: no NCCL teardown can be trusted). */
static void rt_dg_abort_state(const RtDistGraph *dg) {
    for (int g = 0; g < RT_MAX_DIST_GROUPS; ++g) {
        if (dg->used & (1u << g)) rt_dist_abort_group(&g_dist_groups[g]);
    }
}

static uint32_t rt_dg_os_mask(const RtDistGraph *dg, int gid) {
    if (!dg || gid <= 0 || gid >= RT_MAX_CGRAPHS) return 0u;
    int64_t og = (int64_t)g_os_gcolls[gid];
    if (og == 0 && !dg->fin_barrier) return 0u;
    int64_t cm = 0;
    for (int g = 0; g < RT_MAX_DIST_GROUPS; ++g)
        if ((dg->used & (1u << g)) && rt_os_chan(&g_dist_groups[g])) cm |= (INT64_C(1) << g);
    return (uint32_t)w11_dg_os_mask(gid, DG_IN(*dg), og, cm);
}

/* First non-zero one-shot error word over mask (0 = none); *gp = its group. */
static uint32_t rt_dg_os_error(uint32_t mask, int *gp) {
    for (int g = 0; mask != 0 && g < RT_MAX_DIST_GROUPS; ++g) {
        if (!(mask & (1u << g))) continue;
        uint32_t e = rt_os_error(&g_dist_groups[g]);
        if (e != 0) {
            if (gp) *gp = g;
            return e;
        }
    }
    return 0;
}

/* Raise all device abort words before communicator aborts. Only measure one-shot drains. */
static double rt_dg_os_abort(RtState *st, uint32_t mask, bool measure) {
    if (mask == 0) return -1.0;
    int64_t ta = rt_fx_now_ns();
    for (int g = 0; g < RT_MAX_DIST_GROUPS; ++g) {
        if (mask & (1u << g)) rt_os_raise_abort(&g_dist_groups[g]);
    }
    if (!measure) return -1.0; /* review D L-4: only the final barrier is one-shot; NCCL kernels never drain in 50 ms */
    while (g_nccl_p2p.cuStreamQuery(st->cu.stream) == RT_CUDA_ERROR_NOT_READY && rt_fx_now_ns() - ta < 50000000LL) {
        rt_dg_sleep_ns(20000L); /* review A LOW-5: no 50 ms busy spin */
    }
    double us = g_nccl_p2p.cuStreamQuery(st->cu.stream) == CUDA_SUCCESS ? (double)(rt_fx_now_ns() - ta) / 1e3 : -1.0;
    g_osg.n_errors++;
    g_osg.last_drain_us = us >= 0 ? (uint64_t)us : UINT64_MAX;
    return us;
}

/* Checks NCCL async error across err_mask; returns true if a group faulted (setting *cpg_io). */
static bool rt_dg_wait_poll_async(uint32_t err_mask, int64_t now, bool expired,
                                  int64_t err_since[RT_MAX_DIST_GROUPS], int *cpg_io) {
    int64_t g_err_mask = 0;
    for (int g = 0; g < RT_MAX_DIST_GROUPS; ++g) {
        if (!(err_mask & (1u << g))) continue;
        RtDistGroup *eg = &g_dist_groups[g];
        ncclResult_t ae = ncclSuccess;
        if (eg->nccl_comm && g_nccl_p2p.ncclCommGetAsyncError &&
            g_nccl_p2p.ncclCommGetAsyncError(eg->nccl_comm, &ae) == ncclSuccess && ae != ncclSuccess) {
            g_err_mask |= (INT64_C(1) << g);
        }
    }
    int64_t hit = w8c_dg_wait_async_step((uint8_t *)err_since, (int64_t)(RT_MAX_DIST_GROUPS * sizeof(int64_t)),
                                         (int64_t)err_mask | (g_err_mask << 16) | (expired ? (INT64_C(1) << 32) : 0),
                                         now);
    if (hit >= 0) {
        *cpg_io = (int)hit;
        return true;
    }
    return false;
}

/* Aborts and formats failure diagnostics when a replay wait expires or detects an error. */
static bool rt_dg_wait_report_fail(RtState *st, RtDistGraph *dg, int gid, int rep, uint32_t osm,
                                   const DgWaitState *ws, uint32_t ci, int cpg, int64_t group_ms, bool async_err,
                                   char *errcode, char *errbuf, size_t errsz) {
    const bool os = osm != 0;
    const uint32_t n = dg->n, span_start = (uint32_t)ws->span_start;
    RtDistGroup *pg = &g_dist_groups[cpg];
    double drain_us = rt_dg_os_abort(st, osm, g_os_gcolls[gid] > 0);
    uint32_t oe = ws->oe ? (uint32_t)ws->oe : rt_dg_os_error(osm, NULL);
    const int64_t din[12] = { oe, ws->os_exp, ws->tail_live, ws->pre_done, span_start, ci, ws->ci_pg,
                              cpg, async_err, ws->out_timeout, group_ms, (int64_t)(rt_os_tmo_ns(pg) / 1000000ull) };
    W8cDgDiagOut dout;
    (void)w8c_dg_wait_diag_plan(DG_IN(din), rt_dg_abort_set(dg), DG_OUT(dout));
    static const char *const ecodes[2] = { "ERR_DIST_TIMEOUT", "ERR_DIST_NCCL" };
    static const char *const whys[3] = {
        "hit the one-shot device deadline", "hit an NCCL async error", "timed out (peer never matched)"
    };
    const char *ecode = ecodes[dout.ecode_id & 1], *why = whys[dout.why_id % 3];
    char osb[128] = "", where[48];
    if (os) {
        char dr_s[24];
        if (drain_us >= 0) snprintf(dr_s, sizeof(dr_s), "%.0f us", drain_us > 1e9 ? 1e9 : drain_us);
        else snprintf(dr_s, sizeof(dr_s), "> 50 ms");
        snprintf(osb, sizeof(osb), " (one-shot channel: %s; one-shot drain %s)",
                 oe != 0 ? rt_os_errname(oe) : "host abort raised", dr_s);
    }
    if (dout.where_id == 0) snprintf(where, sizeof(where), "a one-shot collective or the final barrier");
    else if (dout.where_id == 1) snprintf(where, sizeof(where), "an unmarked tail collective (of %u)", n);
    else if (dout.where_id == 2) snprintf(where, sizeof(where), "an unmarked collective after %u/%u", span_start - 1u, n);
    else if (dout.where_id == 3) snprintf(where, sizeof(where), "an unmarked collective before %u/%u", ci, n);
    else snprintf(where, sizeof(where), "collective %u/%u", ci, n);
    const bool multi = dout.multi != 0;
    const char *ae_env = getenv("ALIEN_ML_DIST_GRAPH_DRAIN_ASYNC");
    const char *tail_msg = "";
    bool poisoned = st->poisoned;
    if (!(ae_env && strcmp(ae_env, "0") == 0) && rt_dg_abort_async(st, multi ? rt_dg_abort_set(dg) : (1u << cpg), gid)) {
        int dw = rt_dg_drain_wait(st, 0);
        poisoned = (dw < 0);
        tail_msg = (dw > 0) ? "" : "; draining in the background (later RPCs wait or get ERR_DIST_DRAINING)";
    } else {
        rt_dg_abort_replay(st, dg, pg);
        int64_t drain_dl = dist_now_ms() + 10000;
        CUresult dr = RT_CUDA_ERROR_NOT_READY;
        while (!st->poisoned && (dr = g_nccl_p2p.cuStreamQuery(st->cu.stream)) == RT_CUDA_ERROR_NOT_READY &&
               dist_now_ms() < drain_dl) {
            rt_dg_sleep_ns(100000L);
        }
        if (dr != CUDA_SUCCESS) st->poisoned = true;
        poisoned = st->poisoned;
        if (poisoned) tail_msg = " (stream did not drain: session poisoned)";
    }
    return rt_dist_errf(errcode, errbuf, errsz, poisoned ? "ERR_SESSION_POISONED" : ecode,
                        "CUDA Graph %d replay %d: %s on pg %d %s after %" PRId64 " ms%s; %s aborted%s",
                        gid, rep, where, cpg, why, dout.after_ms, osb,
                        multi ? "every captured group" : "communicator", tail_msg);
}

static inline bool rt_dg_mark_done(CUevent ev) {
    return ev == NULL || g_nccl_p2p.cuEventQuery(ev) == CUDA_SUCCESS;
}

/* Wait for marked spans and channel progress. After peer death, queued NCCL kernels can
 * exit one at a time; gate later device work on the bounded drain, not just the RPC result. */
static bool rt_dist_graph_wait(RtState *st, int gid, int rep, char *errcode, char *errbuf, size_t errsz) {
    RtDistGraph *dg = &g_dgraph[gid];
    rt_nccl_p2p_resolve(st);
    const uint32_t osm = rt_dg_os_mask(dg, gid);
    if (!g_nccl_p2p.cuStreamQuery || !g_nccl_p2p.cuEventQuery) {
        if (rt_cuda_sync(st) != CUDA_SUCCESS) {
            rt_dg_abort_state(dg);
            RT_DG_FAIL("ERR_SESSION_POISONED", "cuStreamSynchronize failed after CUDA Graph %d replay", gid);
        }
        int eg = -1;
        uint32_t e0 = rt_dg_os_error(osm, &eg);
        if (e0 != 0 && eg >= 0) {
            rt_dg_abort_replay(st, dg, &g_dist_groups[eg]);
            RT_DG_FAIL("ERR_DIST_TIMEOUT", "CUDA Graph %d replay: one-shot channel of pg %d %s; communicator aborted",
                       gid, eg, rt_os_errname(e0));
        }
        return true;
    }
    const int64_t lw_env = rt_nccl_launch_wait_ms();
    const int64_t lw = (dg->sparse_any && lw_env <= 0) ? dg->sparse_lw : lw_env;
    const uint32_t n = dg->n;
    const bool os = osm != 0;
    const RtDistGroup *vpg = (dg->pg >= 0 && dg->pg < RT_MAX_DIST_GROUPS) ? &g_dist_groups[dg->pg] : NULL;
    const bool nowatch = os && vpg && rt_dist_fault_take(RT_DIST_FAULT_ONESHOT_NOWATCH, vpg->rank);
    if (os && vpg && rt_dist_fault_take(RT_DIST_FAULT_ONESHOT_DIE, vpg->rank)) {
        rt_dg_sleep_ns(30000000L);
        kill(getpid(), SIGKILL);
    }
    int64_t tmo_of[RT_MAX_DIST_GROUPS];
    uint64_t os_tmos[RT_MAX_DIST_GROUPS];
    for (int g = 0; g < RT_MAX_DIST_GROUPS; ++g) {
        tmo_of[g] = (dg->used & (1u << g)) ? rt_dg_timeout_ms(&g_dist_groups[g]) : 0;
        os_tmos[g] = (nowatch && (osm & (1u << g))) ? rt_os_tmo_ns(&g_dist_groups[g]) : 0ull;
    }
    uint32_t oe = 0, cur = 0, span_start = 0, span_mask = 0;
    int oe_pg = -1;
    bool pre_done = false;
    int64_t now = dist_now_ms(), clk = -1, phase0 = now;
    int64_t err_since[RT_MAX_DIST_GROUPS], os_prog[RT_MAX_DIST_GROUPS][3];
    int64_t nowatch_ms = w8c_dg_wait_init(DG_OUT(err_since), DG_OUT(os_prog), osm, DG_IN(os_tmos), nowatch);
    for (uint64_t it = 0;; ++it) {
        CUresult r = g_nccl_p2p.cuStreamQuery(st->cu.stream);
        if (r == CUDA_SUCCESS && os && (oe = rt_dg_os_error(osm, &oe_pg)) != 0) {
            r = (CUresult)RT_CUDA_ERROR_NOT_READY;
            it |= 31;
        }
        if (r == CUDA_SUCCESS) { st->cuda_syncs++; return true; }
        if (r != RT_CUDA_ERROR_NOT_READY) {
            st->poisoned = true;
            rt_dg_abort_state(dg);
            RT_DG_FAIL("ERR_SESSION_POISONED", "CUDA stream fault (%d) during CUDA Graph %d replay", (int)r, gid);
        }
        if ((it & 31) != 31) {
            if (it > 4096) rt_dg_sleep_ns(20000L);
            continue;
        }
        now = dist_now_ms();
        while (cur < n && rt_dg_mark_done(dg->marks[2u * cur + 1u])) {
            int64_t so[2] = { 0 };
            cur = (uint32_t)w11_dg_wait_step_cur(cur, dg->marks[2u * cur + 1u] != NULL ? 1 : 0,
                                                 (int64_t)dg->coll_pg[cur], span_start, span_mask, (uint8_t *)so, 16);
            span_start = (uint32_t)so[0]; span_mask = (uint32_t)so[1];
            clk = -1; pre_done = false; phase0 = now;
        }
        int os_exp = -1;
        for (int g = 0; os && g < RT_MAX_DIST_GROUPS; ++g) {
            uint64_t en = 0, dn = 0;
            if (!(osm & (1u << g)) || !rt_os_progress(&g_dist_groups[g], &en, &dn)) continue;
            int64_t lim = tmo_of[g] > 0 ? (nowatch ? nowatch_ms : tmo_of[g]) : 0;
            int64_t tk = dg_as_os_chan_tick((uint8_t *)os_prog[g], 24, (int64_t)en, (int64_t)dn, now, lim);
            if (tk & 1) phase0 = now;
            if ((tk & 2) && os_exp < 0) os_exp = g;
        }
        if (os && oe == 0) oe = rt_dg_os_error(osm, &oe_pg);
        const uint32_t ci = n && cur >= n ? n - 1u : cur;
        bool done = false;
        if (!oe && os_exp < 0) {
            if (cur >= n) done = dg->sparse_tail && lw > 0 && dg->tail_mark && rt_dg_mark_done(dg->tail_mark);
            else if (!pre_done) done = rt_dg_mark_done(dg->marks[2u * ci]);
        }
        DgWaitState ws = { .ci_pg = n ? rt_dg_coll_pg(dg, ci) : 0, .span_mask = span_mask, .span_start = span_start,
            .pre_done = pre_done, .sparse_any = dg->sparse_any, .sparse_tail = dg->sparse_tail,
            .sparse_tail_pg = dg->sparse_tail_pg, .sparse_tail_mask = dg->sparse_tail_mask, .oe = oe, .oe_pg = oe_pg,
            .os_exp = os_exp, .now = now, .clk = clk, .nowatch = nowatch, .nowatch_ms = nowatch_ms,
            .ci_mark_nonnull = n && dg->marks[2u * ci] != NULL };
        if (!dg_as_watch_clock(DG_OUT(ws), cur >= n, phase0, lw, done)) continue;
        pre_done = ws.pre_done != 0;
        clk = ws.clk;
        (void)dg_as_wait_select_watch(DG_OUT(ws), DG_IN(tmo_of));
        int cpg = (int)ws.out_cpg;
        bool expired = ws.out_expired != 0;
        bool async_err = rt_dg_wait_poll_async((uint32_t)ws.out_err_mask, now, expired, err_since, &cpg);
        if (!expired && !async_err && oe == 0) continue;
        return rt_dg_wait_report_fail(st, dg, gid, rep, osm, &ws, ci, cpg, tmo_of[cpg], async_err, errcode, errbuf, errsz);
    }
}

/* Only fully self-clocked single-group graphs can share a bounded wait. */
#define RT_DG_OS_BATCH_CHUNK 32
static bool rt_dg_can_batch_os(const RtDistGraph *dg, int gid, int repeat) {
    if (!dg || gid <= 0 || gid >= RT_MAX_CGRAPHS || repeat <= 1) return false;
    const char *env = getenv("ALIEN_ML_DIST_ONESHOT_BATCH_WAIT");
    return dg_as_batch_plan(DG_IN(*dg), repeat, g_os_gcolls[gid], rt_os_marks_env(), env && !strcmp(env, "0"), rt_dg_os_mask(dg, gid));
}

static bool rt_optim_cgraph_check_and_note(RtState *st, const RtCudaGraph *cg, int repeat, bool commit, char *ec, char *eb, size_t esz);
/* CGRAPH_RUN hook for graphs with collectives: one verified exchange on the verification group, then launch(es) +
 * bounded waits. `local_code` non-empty = this rank already failed a local pre-check: it joins poisoned. */
static bool rt_dist_graph_run(RtState *st, int gid, int repeat, bool profile, const char *local_code,
                              const char *local_msg, char *errcode, char *errbuf, size_t errsz) {
    RtDistGraph *dg = &g_dgraph[gid];
    RtDistGroup *pg = rt_dg_group(gid, errcode, errbuf, errsz);
    if (!pg) return false;
    char lc[64] = {0}, lb[256] = {0};
    if (local_code && local_code[0]) {
        rt_op_errf(lc, lb, sizeof(lb), local_code, "%s", local_msg ? local_msg : "");
    } else if (repeat > RT_DGRAPH_MAX_REPEAT) {
        rt_op_errf(lc, lb, sizeof(lb), "ERR_INVALID_ARG", "CUDA Graph %d has collectives: repeat %d > %d",
                   gid, repeat, RT_DGRAPH_MAX_REPEAT);
    } else if (!rt_dg_used_live(gid, lc, lb, sizeof(lb))) {
        /* C4: a captured group other than the verification group is gone: reject together on V. */
    } else if ((dg->used & (dg->used - 1u)) != 0 && (rt_dg_streams_ensure(st), st->streams_state == NULL)) {
        /* C4 (review MEDIUM-1): without the streams state a multi-group abort would be inline and sequential. */
        rt_op_errf(lc, lb, sizeof(lb), "ERR_UNSUPPORTED",
                   "CUDA Graph %d captured several groups but no streams state could be created for bounded concurrent aborts", gid);
    } else if (rt_dist_fault_take(RT_DIST_FAULT_GRAPH_REJECT, pg->rank)) {
        rt_op_errf(lc, lb, sizeof(lb), "ERR_DIST_FAULT_INJECTED",
                   "injected local rejection of CUDA Graph %d replay (DIST_FAULT graph_reject)", gid);
    } else if (!rt_optim_cgraph_check_and_note(st, &st->cgraphs[gid], repeat, false, lc, lb, sizeof(lb))) {
        /* optimizer step ceiling check failed locally: join collective preflight poisoned */
    }
    if (repeat < 1) repeat = 1;
    bool local_ok = lc[0] == '\0';
    int64_t t0 = rt_fx_now_ns();
    char ec[64] = {0}, eb[256] = {0};
    bool ok = rt_dg_preflight_exchange(st, pg, RT_DIST_OP_GRAPH_RUN, dg->hash, repeat, dg->n, local_ok, ec, eb, sizeof(eb));
    if (!local_ok) return rt_dist_errf(errcode, errbuf, errsz, lc, "%s", lb);
    if (!ok) {
        return rt_dist_errf(errcode, errbuf, errsz, ec[0] ? ec : "ERR_INTERNAL",
                            "CUDA Graph %d replay header (%u collectives, verified on pg %d): %s", gid, dg->n, dg->pg, eb);
    }
    pg->graph_seq++;
    rt_dg_streams_ensure(st); /* any abort below must be the bounded helper-thread one (review H1) */
    RtDistGroup *first = &g_dist_groups[rt_dg_coll_pg(dg, 0)];
    if (rt_dist_fault_take(RT_DIST_FAULT_GRAPH_SKIP, pg->rank)) {
        /* Test only: models a rank that dies right after the verified header (its peers launch): its own
         * communicators go away too (the stream is idle, so this abort is quick). */
        rt_dg_abort_replay(st, dg, first);
        RT_DG_FAIL("ERR_DIST_FAULT_INJECTED", "injected: CUDA Graph %d launch skipped after the verified replay header "
                   "(DIST_FAULT graph_skip)", gid);
    }
    bool use_ev = profile && st->cu.has_batch_events && st->cu.cuEventRecord && st->cu.cuEventElapsedTime &&
                  st->cu.cuEventRecord(st->cu.ev_start, st->cu.stream) == CUDA_SUCCESS;
    CUresult er = (CUresult)RT_CUDA_ERROR_NOT_READY;
    const bool batch_os = rt_dg_can_batch_os(dg, gid, repeat);
    for (int it = 0; it < repeat; ) {
        int chunk_end = (int)w11_dg_replay_chunk(it, repeat, batch_os ? 1 : 0, RT_DG_OS_BATCH_CHUNK);
        for (int j = it; j < chunk_end; ++j) {
            CUresult r = st->cu.cuGraphLaunch(st->cgraphs[gid].exec, st->cu.stream);
            if (r != CUDA_SUCCESS) {
                /* The peers launched after the verified header and will wait for this rank: abort. */
                if (batch_os && j > it) (void)rt_dg_os_abort(st, rt_dg_os_mask(dg, gid), true);
                rt_dg_abort_replay(st, dg, first);
                if (!st->poisoned && rt_cuda_sync(st) != CUDA_SUCCESS) st->poisoned = true;
                RT_DG_FAIL(st->poisoned ? "ERR_SESSION_POISONED" : "ERR_CUDA",
                           "cuGraphLaunch failed (%d) after the verified replay header; communicator aborted", r);
            }
            st->cuda_launches++;
            (void)rt_optim_cgraph_check_and_note(st, &st->cgraphs[gid], 1, true, NULL, NULL, 0);
            if (use_ev && j == repeat - 1) er = st->cu.cuEventRecord(st->cu.ev_stop, st->cu.stream);
        }
        if (!rt_dist_graph_wait(st, gid, it, errcode, errbuf, errsz)) return false;
        it = chunk_end;
    }
    bool multi = rt_dg_needs_commit(dg);
    if (multi || dg->fin_commit) {
        char cc[64] = {0}, cb[256] = {0};
        if (!rt_dg_preflight_exchange(st, pg, RT_DIST_OP_GRAPH_COMMIT, dg->hash, repeat, dg->n, true, cc, cb, sizeof(cb))) {
            rt_dg_abort_mask(st, rt_dg_abort_set(dg));
            const char *code = st->poisoned ? "ERR_SESSION_POISONED" : (cc[0] ? cc : "ERR_INTERNAL");
            return rt_dist_errf(errcode, errbuf, errsz, code,
                                "CUDA Graph %d replay commit on pg %d failed (peer replay failed; %s aborted): %s",
                                gid, dg->pg, multi ? "every captured group and pg" : "pg", cb);
        }
        pg->graph_seq++;
    }
    if (use_ev && er == CUDA_SUCCESS) {
        float ms = 0.0f;
        if (st->cu.cuEventElapsedTime(&ms, st->cu.ev_start, st->cu.ev_stop) == CUDA_SUCCESS) {
            st->last_batch_ms = (double)ms / (double)repeat;
        }
    }
    g_dg.n_replays += (uint64_t)repeat;
    g_dg.n_replay_colls += (uint64_t)repeat * dg->n;
    g_osg.n_replay_colls += (uint64_t)repeat * g_os_gcolls[gid];
    g_dg.replay_ns += (uint64_t)(rt_fx_now_ns() - t0);
    return true;
}

/* Changes apply to the current generation and negotiate at the next exchange. */
static int rt_dist_graph_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                      char *payload, size_t payload_sz,
                                      char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "DIST_GRAPH_", 11) != 0) return 0;
    W8cVerbCmd cmd;
    int vid = rt_dg_parse(w8c_dg_parse_verb, verb, toks, ntoks, &cmd);
    if (vid == 0) return 0;
    if (vid < 0) {
        static const char *const errs[3] = {
            "DIST_GRAPH_DRAIN expects [wait_ms]",
            "DIST_GRAPH_MARKS expects pg stride (1..65536)",
            "DIST_GRAPH_ENABLE expects pg 0|1"
        };
        rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "%s", errs[-vid - 1]);
        return -1;
    }
    if (vid == 1) {
        /* DIST_GRAPH_DRAIN [wait_ms] (C4 B3): waits up to wait_ms (default 0, max 25000) for an aborted replay's
         * background drain. Payload "draining=<0|1>". Host-only, so it is never gated. */
        int dw = rt_dg_drain_wait(st, (int)cmd.a0);
        if (dw < 0 || st->poisoned) {
            rt_op_errf(errcode, errbuf, errsz, "ERR_SESSION_POISONED",
                       "an aborted CUDA Graph replay did not drain within its bound: session poisoned");
            return -1;
        }
        snprintf(payload, payload_sz, "draining=%d", dw > 0 ? 0 : 1);
        return 1;
    }
    int pg_id = (int)cmd.pg_id;
    if (!rt_dist_group_live(pg_id)) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid or inactive pg_id %d", pg_id);
        return -1;
    }
    if (vid == 2) {
        g_dg_mark_stride[pg_id] = (uint32_t)cmd.a0;
        g_dg_mark_gen[pg_id] = g_dist_close_gen[pg_id];
        snprintf(payload, payload_sz, "mark_stride=%u", rt_dg_mark_stride(pg_id));
        return 1;
    }
    RtDistGroup *pg = &g_dist_groups[pg_id];
    pg->graph_req = cmd.a0 ? (int8_t)1 : (int8_t)-1; /* explicit: overrides ALIEN_ML_DIST_GRAPH either way */
    uint32_t req = rt_dist_graph_req(st, pg);
    snprintf(payload, payload_sz, "graph_req=%u graph_ok=%u", req, pg->world_size <= 1 ? req : pg->fx_graph_ok);
    return 1;
}

#undef RT_DG_FAIL

/* A missing snapshot permits appending. Once detached, both the branch and the rejoin must succeed. */
static bool rt_dg_capture_anchored(RtState *st, RtDistGraph *dg, const RtDistGroup *pg, RtOsChan *c, CUevent ev) {
    CUstream s = st->cu.stream;
    void *tip[66];
    const size_t cap = sizeof(tip) / sizeof(*tip);
    size_t n = 0, nb = 0;
    bool can = w11_dg_anchor_ok(0, dg->tail_ok, dg->tail_n, cap, g_dg.cuStreamUpdateCaptureDependencies != NULL, 0);
    void *const *deps = can ? rt_dg_get_cap_deps(s, &n) : NULL;
    bool anchored = deps && w11_dg_anchor_ok(1, 0, 0, cap, 0, n);
    if (anchored) {
        memcpy(tip, deps, n * sizeof(*tip));
        if (g_dg.cuStreamUpdateCaptureDependencies(s, dg->tail, dg->tail_n, 1u) != CUDA_SUCCESS) return false;
    }
    if (!(ev ? rt_dg_mark(ev, s) : rt_os_launch(st, pg, c, 0, 0, 0, DT_F32, 0, s))) return false;
    if (!anchored) return true;
    deps = rt_dg_get_cap_deps(s, &nb);
    if (!w11_dg_anchor_end_ok(0, deps != NULL, nb)) return false;
    int64_t count = dg_as_patch_tip(DG_OUT(tip), n, (uintptr_t)deps[0]);
    return count && g_dg.cuStreamUpdateCaptureDependencies(s, tip, (size_t)count, 1u) == CUDA_SUCCESS;
}

static bool rt_dg_close_sparse_tail(RtState *st, RtDistGraph *dg) {
    if (!w11_dg_anchor_end_ok(1, dg->sparse_tail ? 1 : 0, dg->tail_mark ? 1 : 0)) return true;
    CUevent ev = NULL;
    if (!rt_dg_create_events_relaxed(st, &ev, 1)) return false;
    dg->tail_mark = ev; /* owned by the graph from here on (rt_dist_graph_release) */
    return rt_dg_capture_anchored(st, dg, NULL, NULL, ev);
}

/* A late rank can consume data already posted by a failed rank, even for NCCL Tree.
 * Require a final step the failed rank cannot join. Anchor it before trailing compute. */
static bool rt_dist_graph_pre_end(RtState *st, int gid, char *errcode, char *errbuf, size_t errsz) {
    if (gid <= 0 || gid >= RT_MAX_CGRAPHS || !rt_dist_graph_has(gid)) return true;
    RtDistGraph *dg = &g_dgraph[gid];
    if (!rt_dg_close_sparse_tail(st, dg)) return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_NCCL", "CUDA Graph %d: recording the sparse-marks tail event into the capture failed", gid);
    RtDistGroup *pg = (unsigned)dg->pg < RT_MAX_DIST_GROUPS ? &g_dist_groups[dg->pg] : NULL;
    RtOsChan *c = rt_os_chan(pg);
    int64_t step = dg_as_final_step(DG_OUT(*dg), c != NULL);
    if (step < 0) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INTERNAL", "invalid final graph step");
    if (!step) return true;
    if (!rt_dg_capture_anchored(st, dg, pg, c, NULL)) {
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_NCCL",
                            "CUDA Graph %d: enqueueing the final one-shot barrier into the capture failed", gid);
    }
    dg->fin_barrier = true;
    return true;
}

static bool rt_dist_graph_run_refused(int gid, char *errcode, char *errbuf, size_t errsz) {
    if (!(rt_dg_flags(gid) & 4)) return false;
    rt_op_errf(errcode, errbuf, errsz, "ERR_CAPTURE_ABORTED",
               "this rank's CUDA Graph capture was aborted while peers are still capturing: "
               "call CGRAPH_END before replaying graph %d", gid);
    return true;
}

/* No valid verification group: refuse collective work until the next begin. */
static void rt_dist_graph_note_decl_fail(void) {
    g_dg_pending = (struct RtDistGraphPending){true, -1, 0};
}
#undef RT_DG_FAILN
#undef DG_IN
#undef DG_OUT

#endif /* ALIEN_ML_RT_DIST_GRAPH_H */
