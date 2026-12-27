#ifndef ALIEN_ML_RT_CUDA_ELASTIC_TBE_H
#define ALIEN_ML_RT_CUDA_ELASTIC_TBE_H

/* 8-GPU elastic fault-tolerant giant-TBE RecSys training: the CUDA, NCCL, thread and file boundary.
 *   1. The 25 kernels come from ext/ml/kernels/emit_elastic_tbe.aln through the build-time overlay
 *      rt_cuda_elastic_tbe_ptx.h (sm_80/89/90, 0 .local, 0 spills, 0 B stack).
 *   2. Wire parsing, validation, geometry, launch and transfer planning and the delta checkpoint file format live in
 *      ext/ml/kernels/rt_w7_etbe_leaves.aln and rt_w11_optim_etbe_leaves.aln. A launch verb fills one RtEtbeFrame,
 *      w7_etbe_run validates it and queues fills and launches, and rt_etbe_h_op submits them in order. */

#include "rt_common.h"
#include "rt_path_guard.h"

#ifndef ALIEN_ML_HAVE_W7_CUDA_OPS_LEAVES
#error "ext/ml/rt_cuda_elastic_tbe.h requires -DALIEN_ML_HAVE_W7_CUDA_OPS_LEAVES + rt_w7_etbe_leaves.o"
#endif
#ifndef ALIEN_ML_HAVE_W11_CUDA_DIST_GRAPH_LEAVES
#error "ext/ml/rt_cuda_elastic_tbe.h requires -DALIEN_ML_HAVE_W11_CUDA_DIST_GRAPH_LEAVES + rt_w11_optim_etbe_leaves.o"
#endif

#define RT_ETBE_MAX_WORLD 16
#define RT_ETBE_MAX_DENSE 128

#define ETBE_NFN 25
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_elastic_tbe_ptx.h"
/* Kernels in the order of the indices that the leaves queue. */
static const char *const k_etbe_kernels[ETBE_NFN] = {
    "etbe_init_tables_bf16", "etbe_init_tables_f32", "etbe_fwd_bf16_warp", "etbe_fwd_f32_warp",
    "etbe_bwd_emit_pairs", "etbe_rs_hist", "etbe_rs_scan", "etbe_rs_scatter",
    "etbe_bwd_find_runs", "etbe_bwd_update_bf16_warp", "etbe_bwd_update_f32_warp",
    "etbe_unpack_var_bf16", "etbe_unpack_var_f32", "etbe_pack_var_bf16", "etbe_pack_var_f32",
    "etbe_scale_inplace_f32", "etbe_scale_inplace_bf16",
    "etbe_ln_res_fwd_bf16", "etbe_ln_res_fwd_f32", "etbe_ln_res_bwd_bf16", "etbe_ln_res_bwd_f32",
    "etbe_gather_dirty_bf16", "etbe_gather_dirty_f32", "etbe_scatter_dirty_bf16", "etbe_scatter_dirty_f32"
};
#endif
/* Kernel names in launch errors. */
static const char *const k_etbe_tags[ETBE_NFN] = {
    "INIT_TABLES", "INIT_TABLES", "FWD", "FWD", "emit_pairs", "rs_hist", "rs_scan", "rs_scatter", "find_runs",
    "bwd_update", "bwd_update", "UNPACK_VAR", "UNPACK_VAR", "PACK_VAR", "PACK_VAR", "SCALE_INPLACE", "SCALE_INPLACE",
    "LN_RES_FWD", "LN_RES_FWD", "LN_RES_BWD", "LN_RES_BWD", "gather_dirty", "gather_dirty", "scatter_dirty", "scatter_dirty"
};

/* Flat descriptors shared with rt_w7_etbe_leaves.aln. */
typedef struct { uint64_t meta; int64_t numel; uint64_t dev_ptr; } RtEtbeSlotDesc; /* meta: 1 present, 2 CUDA, dtype << 8 */
typedef struct { int64_t sr, dr; uint64_t eoff, ecnt, flags, dtype; int64_t numel; uint64_t dev_ptr; } RtEtbeMigIn;
typedef struct { int64_t peer, is_send; uint64_t ptr, cnt, dtype, pad; } RtEtbeMigOut;
typedef struct { uint64_t flags, dev_ptr, nbytes; } RtEtbeDense;
typedef struct { uint32_t ptr_word, val; uint64_t n; } RtEtbeSet;
typedef struct { uint32_t fn, bx, gx, gy; uint64_t gz, lo, hi; } RtEtbeStep;
/* Head of a verb's call frame. The words after the operands depend on the verb: see the layout in the leaf module.
 * A kernel parameter is the 8-byte frame word that a launch step names. */
typedef struct {
    uint64_t queue, dev_need; /* counts and first words of the fills and launches, and the scratch bytes they need */
    uint64_t u[9];            /* u64 arguments, operand handles in planner order */
    int64_t iv[7];
    union { double d; float v; } x[3];
    RtEtbeSlotDesc slot[];
} RtEtbeFrame;
#define RT_ETBE_FRAME(bytes) __builtin_alloca_with_align((bytes), 64)
/* Frame bytes and first derived word of the two checkpoint verbs. */
enum { RT_ETBE_SNAP_FRAME = 392, RT_ETBE_SNAP_W = 0x21, RT_ETBE_APPLY_FRAME = 328, RT_ETBE_APPLY_W = 0x1b, RT_ETBE_BWD_W = 0x30 };

_Static_assert(sizeof(RtEtbeFrame) == 168 && offsetof(RtEtbeFrame, u) == 16 && offsetof(RtEtbeFrame, iv) == 88 &&
               offsetof(RtEtbeFrame, x) == 144 && offsetof(RtEtbeFrame, slot) == 168 && sizeof(RtEtbeSlotDesc) == 24 &&
               offsetof(RtEtbeSlotDesc, numel) == 8 && offsetof(RtEtbeSlotDesc, dev_ptr) == 16 && sizeof(RtEtbeSet) == 16 &&
               offsetof(RtEtbeSet, n) == 8 && sizeof(RtEtbeStep) == 40 && offsetof(RtEtbeStep, bx) == 4 &&
               offsetof(RtEtbeStep, gx) == 8 && offsetof(RtEtbeStep, gz) == 16 && offsetof(RtEtbeStep, lo) == 24,
               "ETBE call frame must match rt_w7_etbe_leaves.aln");
_Static_assert(sizeof(RtEtbeMigIn) == 64 && offsetof(RtEtbeMigIn, eoff) == 16 && offsetof(RtEtbeMigIn, flags) == 32 &&
               sizeof(RtEtbeMigOut) == 48 && offsetof(RtEtbeMigOut, ptr) == 16 && offsetof(RtEtbeMigOut, dtype) == 32 &&
               sizeof(RtEtbeDense) == 24 && offsetof(RtEtbeDense, dev_ptr) == 8, "ETBE transfer ABI");
_Static_assert(DT_F32 == 0 && DT_I32 == 2 && DT_I64 == 4 && DT_BF16 == 8 && sizeof(int) == 4 && RT_ETBE_MAX_WORLD == 16 &&
               RT_ETBE_MAX_DENSE == 128, "RtDtype and limits of the ETBE leaves");

typedef const uint8_t *EtbeRo;
typedef uint8_t *EtbeRw;
extern int64_t w7_etbe_verb_id(EtbeRo, int64_t),
    w7_etbe_parse_csv(EtbeRo, int64_t, int64_t, int64_t, EtbeRw, int64_t),
    w7_etbe_parse_wire(int64_t, int64_t, EtbeRo, int64_t, EtbeRo, int64_t, EtbeRw, int64_t, EtbeRw, int64_t),
    w7_etbe_lifecycle_plan(int64_t, int64_t, int64_t),
    w7_etbe_run(int64_t, EtbeRw, int64_t),
    w7_etbe_plan_a2a(int64_t, int64_t, int64_t, EtbeRo, int64_t, EtbeRo, int64_t, EtbeRw, int64_t, EtbeRw, int64_t),
    w7_etbe_plan_migrate(int64_t, int64_t, int64_t, EtbeRo, int64_t, EtbeRw, int64_t, EtbeRw, int64_t),
    w7_etbe_plan_snap(EtbeRw, int64_t, EtbeRo, int64_t),
    w7_etbe_snap_xfer(EtbeRw, int64_t, int64_t, EtbeRo, int64_t, EtbeRw, int64_t),
    w7_etbe_snap_begin(EtbeRo, int64_t, EtbeRo, int64_t, EtbeRw, int64_t, EtbeRw, int64_t),
    w7_etbe_plan_write(EtbeRw, int64_t, EtbeRo, int64_t, EtbeRo, int64_t, int64_t, EtbeRw, int64_t),
    w7_etbe_apply_check(EtbeRw, int64_t, EtbeRo, int64_t),
    w7_etbe_apply_hdr(EtbeRw, int64_t, EtbeRo, int64_t, int64_t),
    w7_etbe_apply_body(EtbeRw, int64_t, EtbeRo, int64_t, EtbeRo, int64_t, EtbeRo, int64_t),
    w7_etbe_apply_xfer(EtbeRw, int64_t, int64_t, EtbeRo, int64_t, EtbeRw, int64_t),
    w11_oe_etbe_slot_desc(int64_t, int64_t, int64_t, int64_t, int64_t, EtbeRw, int64_t),
    w11_oe_etbe_nccl_pg_check(int64_t, int64_t, int64_t),
    w11_oe_etbe_dckpt_qop(int64_t, EtbeRw, int64_t, int64_t, int64_t, int64_t, EtbeRw, int64_t),
    w11_oe_etbe_pinned_cap(int64_t, int64_t, int64_t, int64_t),
    w11_oe_etbe_snap_args_check(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t),
    w11_oe_etbe_apply_args_check(int64_t, int64_t, int64_t, int64_t, int64_t),
    w11_oe_etbe_shard_args_check(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t),
    w11_oe_etbe_shard_slots_check(int64_t, int64_t, int64_t, int64_t, int64_t),
    w11_oe_etbe_devbuf_plan(int64_t, int64_t, int64_t, int64_t),
    w11_oe_etbe_ln_args_check(int64_t, int64_t, int64_t, int64_t, int64_t);

typedef struct {
    RtPathRef pref;
    uint64_t hdr[10]; /* file header, written and read only by the leaves */
    uint64_t dense_sizes[RT_ETBE_MAX_DENSE];
    uint32_t max_dirty;
    size_t pinned_cap;
    uint8_t *pinned_buf;
    bool pinned_is_cu;
    CUevent ev_d2h;
    /* ev_d2h was recorded after D2H copies reading the shared GPU gather buffer: the next gather
     * (or a recovery H2D into the same buffer) must be ordered after it to prevent WAR races. */
    bool ev_pending;
} RtEtbeDeltaSlot;

/* Per-context Elastic Giant-TBE state hanging off st->etbe_state (never a process global), so each
 * in-process FFI context owns its own module, scratch, GPU gather buffer, and delta writer. */
typedef struct RtEtbeState {
    RtState *st;
    bool loaded, dckpt_init, mu_init, thread_started, thread_stop, slot_busy[2];
    CUmodule mod;
    CUcontext ctx;
    CUfunction fn[ETBE_NFN];
    CUdeviceptr scratch_ptr, gather_ptr;
    size_t scratch_cap, gather_cap;
    CUstream copy_stream;
    CUevent ev_compute;
    CUresult (*cuMemHostAlloc)(void **, size_t, unsigned int);
    CUresult (*cuMemFreeHost)(void *);
    RtEtbeDeltaSlot dslots[2];
    int next_slot, q_slots[2], q_head, q_count;
    pthread_t writer_tid;
    pthread_mutex_t mu;
    pthread_cond_t cv_work, cv_done;
    char last_err[192];
    uint64_t total_snaps;
    double last_snap_ms, last_disk_ms;
} RtEtbeState;

/* Process-wide delta temp-file sequence: unique temp names across concurrent in-process contexts. */
static _Atomic unsigned long long g_etbe_tmp_seq = 0;

/* True when st drives a live (non-mock) CUDA context, the only state in which driver calls are legal. */
static bool rt_etbe_cu_live(const RtState *st) { return st && st->is_cuda && st->cu.loaded && !st->cu.is_mock; }

/* Describes n operands by handle. A missing one gets the empty description. */
static void rt_etbe_lookup(RtState *st, const uint64_t *hs, int n, RtEtbeSlotDesc *d) {
    static const RtSlot none;
    for (int i = 0; i < n; ++i) {
        const RtSlot *p = hs[i] ? rt_lookup_handle(st, hs[i]) : NULL, *s = p ? p : &none;
        (void)w11_oe_etbe_slot_desc(p != NULL, s->is_cuda, (int64_t)s->dtype, s->numel, (int64_t)s->dev_ptr, DIST_OUT(d[i]));
    }
}

/* Returns st's ETBE state, creating it on first use when create is set (NULL on OOM or when absent). */
static RtEtbeState *rt_etbe_state(RtState *st, bool create) {
    RtEtbeState *E = (RtEtbeState *)st->etbe_state;
    if (!E && create && (E = (RtEtbeState *)calloc(1, sizeof(*E)))) {
        E->st = st;
        st->etbe_state = E;
    }
    return E;
}

/* Seconds and nanoseconds are converted apart, so that whole seconds stay exact. */
static double rt_etbe_now_ms(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec * 1000.0 + (double)ts.tv_nsec * 1e-6;
}

/* Exact EINTR-safe full write (is_write=true) or pread (is_write=false at offset off). */
static bool rt_etbe_io_fd(int fd, uint8_t *buf, size_t n, bool is_write, off_t off) {
    for (size_t done = 0; done < n;) {
        ssize_t r = is_write ? write(fd, buf + done, n - done) : pread(fd, buf + done, n - done, off + (off_t)done);
        if (r < 0) {
            if (errno == EINTR) continue;
            return false;
        }
        if (r == 0) return false;
        done += (size_t)r;
    }
    return true;
}

static void rt_etbe_wait_idle(RtEtbeState *E) {
    while (E->thread_started && (E->slot_busy[0] || E->slot_busy[1] || E->q_count > 0))
        pthread_cond_wait(&E->cv_done, &E->mu);
}

static int64_t rt_etbe_teardown_bits(const RtState *st, const RtEtbeState *E, bool pin_cu) {
    int64_t fl = (st ? 1 : 0) | (rt_etbe_cu_live(st) ? 2 : 0) | ((st && st->poisoned) ? 4 : 0) |
                 ((st && st->cu.is_capturing) ? 8 : 0) | ((st && st->cu.capture_stuck) ? 16 : 0) |
                 (pin_cu ? 32 : 0) | ((E && E->cuMemFreeHost) ? 64 : 0);
    return w7_etbe_lifecycle_plan(2, fl, 0);
}

/* Loads the ETBE module into st's own context (once) and returns st's state, or NULL with an error set. */
static RtEtbeState *rt_etbe_ensure_mod(RtState *st, DIST_ERRORS) {
    RtEtbeState *E = st ? rt_etbe_state(st, false) : NULL;
    int64_t fl = (rt_etbe_cu_live(st) ? 1 : 0) | ((E && E->loaded && E->mod) ? 2 : 0) |
                 ((E && st && E->ctx == st->cu.ctx) ? 4 : 0) | ((st && st->cu.is_capturing) ? 8 : 0);
    int64_t act = w7_etbe_lifecycle_plan(0, fl, 0);
    if (act <= 0) {
        if (act == 0) return E;
        static const char *const codes[3] = { "ERR_UNSUPPORTED", "ERR_CUDA", "ERR_INVALID_ARG" };
        static const char *const msgs[3] = {
            "ETBE requires live CUDA runtime", "ETBE state is bound to a different CUDA context",
            "ETBE module must be loaded before CUDA Graph capture (call ETBE_PREPARE)"
        };
        rt_op_errf(DIST_ERR, codes[-act - 1], "%s", msgs[-act - 1]);
        return NULL;
    }
    if (!E && !(E = rt_etbe_state(st, true))) {
        rt_op_errf(DIST_ERR, "ERR_OOM", "ETBE state allocation failed");
        return NULL;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    rt_op_errf(DIST_ERR, "ERR_NO_CUDA", "ETBE built without generated PTX overlay");
    return NULL;
#else
    CUmodule mod = NULL;
    CUresult cr = st->cu.cuModuleLoadDataEx(&mod, RT_ETBE_PTX, 0, NULL, NULL);
    if (cr != CUDA_SUCCESS || !mod) {
        rt_op_errf(DIST_ERR, "ERR_CUDA", "ETBE cuModuleLoadData failed (%d)", (int)cr);
        return NULL;
    }
    for (int i = 0; i < ETBE_NFN; ++i) {
        if ((cr = st->cu.cuModuleGetFunction(&E->fn[i], mod, k_etbe_kernels[i])) != CUDA_SUCCESS || !E->fn[i]) {
            st->cu.cuModuleUnload(mod);
            rt_op_errf(DIST_ERR, "ERR_CUDA", "ETBE missing kernel %s (%d)", k_etbe_kernels[i], (int)cr);
            return NULL;
        }
    }
    E->mod = mod;
    E->ctx = st->cu.ctx;
    E->loaded = true;
    return E;
#endif
}

/* Drains every reader of the GPU gather buffer: queued background writes (their D2H events), the copy
 * stream, and the compute stream. Required before the buffer is freed or overwritten by a synchronous H2D. */
static void rt_etbe_quiesce(RtState *st, RtEtbeState *E) {
    if (E->mu_init) {
        pthread_mutex_lock(&E->mu);
        rt_etbe_wait_idle(E);
        pthread_mutex_unlock(&E->mu);
    }
    if (E->copy_stream && st->cu.cuStreamSynchronize) (void)st->cu.cuStreamSynchronize(E->copy_stream);
    (void)rt_cuda_sync(st);
    E->dslots[0].ev_pending = E->dslots[1].ev_pending = false;
}

static bool rt_etbe_ensure_devbuf(RtState *st, RtEtbeState *E, CUdeviceptr *ptr, size_t *cap, size_t need,
                                  bool quiesce, const char *tag, DIST_ERRORS) {
    int64_t psz = w11_oe_etbe_devbuf_plan((int64_t)need, (int64_t)*cap, *ptr ? 1 : 0, st->cu.is_capturing ? 1 : 0);
    if (psz <= 0) {
        if (psz == 0) return true;
        if (psz == -1)
            return rt_op_errf(DIST_ERR, "ERR_INVALID_ARG",
                              "ETBE %s cannot grow during CUDA Graph capture (need=%zu cap=%zu)", tag, need, *cap);
        return rt_op_errf(DIST_ERR, "ERR_OOM", "ETBE %s alloc failed (%zu bytes)", tag, need);
    }
    if (*ptr) {
        if (quiesce) rt_etbe_quiesce(st, E);
        else (void)rt_cuda_sync(st);
        st->cu.cuMemFree_v2(*ptr);
        *ptr = 0;
        *cap = 0;
    }
    if (st->cu.cuMemAlloc_v2(ptr, (size_t)psz) != CUDA_SUCCESS) {
        *ptr = 0;
        return rt_op_errf(DIST_ERR, "ERR_OOM", "ETBE %s alloc failed (%zu bytes)", tag, (size_t)psz);
    }
    *cap = (size_t)psz;
    return true;
}

static inline void *rt_etbe_word(RtEtbeFrame *fr, uint64_t w) { return (uint8_t *)fr + 8u * w; }

/* Submits one launch. Out of line, so that its parameter array is gone when an error is worded. */
RT_NOINLINE static CUresult rt_etbe_launch(RtState *st, const RtEtbeState *E, RtEtbeFrame *fr, const RtEtbeStep *q) {
    void *p[17];
    int n = 0;
    for (uint64_t x = q->lo; x; x <<= 8) p[n++] = rt_etbe_word(fr, x >> 56);
    for (uint64_t x = q->hi; x; x <<= 8) p[n++] = rt_etbe_word(fr, x >> 56);
    return st->cu.cuLaunchKernel(E->fn[q->fn], q->gx, q->gy, (unsigned)q->gz, q->bx, 1u, 1u, 0u, st->cu.stream, p, NULL);
}

/* Submits the launches queued in a call frame. */
static bool rt_etbe_submit(RtState *st, const RtEtbeState *E, RtEtbeFrame *fr, DIST_ERRORS) {
    const RtEtbeStep *q = rt_etbe_word(fr, fr->queue >> 32);
    for (const RtEtbeStep *end = q + (fr->queue >> 8 & 255); q < end; ++q) {
        const CUresult cr = rt_etbe_launch(st, E, fr, q);
        if (cr != CUDA_SUCCESS)
            return rt_op_errf(DIST_ERR, "ERR_CUDA", "ETBE %s launch failed (%d)", k_etbe_tags[q->fn], (int)cr);
        st->cuda_launches++;
    }
    return true;
}

/* Writes one completed snapshot slot to disk (temp file + atomic rename inside the guarded directory). */
static bool rt_etbe_write_slot(RtEtbeDeltaSlot *ds, char *err, size_t errsz) {
    uint64_t segs[18];
    int64_t ns = w7_etbe_plan_write(DIST_OUT(ds->hdr), DIST_IN(ds->dense_sizes), ds->pinned_buf, (int64_t)ds->pinned_cap,
                                    ds->max_dirty, DIST_OUT(segs));
    if (ns < 1) {
        snprintf(err, errsz, "invalid delta snapshot layout");
        return false;
    }
    char tmp_name[NAME_MAX + 1];
    unsigned long long tag = atomic_fetch_add_explicit(&g_etbe_tmp_seq, 1ULL, memory_order_relaxed);
    int fd = rt_pg_create_tmp(&ds->pref, tag, tmp_name, sizeof(tmp_name));
    if (fd < 0) {
        snprintf(err, errsz, "openat tmp failed (errno=%d)", errno);
        return false;
    }
    uint8_t *bases[3] = { (uint8_t *)ds->hdr, (uint8_t *)ds->dense_sizes, ds->pinned_buf };
    const char *bad = NULL;
    for (int64_t i = 0; !bad && i < ns; ++i)
        if (!rt_etbe_io_fd(fd, bases[segs[3 * i]] + segs[3 * i + 1], (size_t)segs[3 * i + 2], true, 0))
            bad = "write delta payload";
    if (!bad && fsync(fd) != 0) bad = "fsync tmp";
    int en = errno;
    if (close(fd) != 0 && !bad) {
        bad = "close tmp";
        en = errno;
    }
    if (bad) {
        snprintf(err, errsz, "%s failed (errno=%d)", bad, en);
        unlinkat(ds->pref.dirfd, tmp_name, 0);
        return false;
    }
    const char *cmsg = NULL;
    if (!rt_pg_commit_tmp(&ds->pref, tmp_name, &cmsg)) {
        snprintf(err, errsz, "%s", cmsg ? cmsg : RT_PG_MSG_REPLACE);
        return false;
    }
    return true;
}

static inline int rt_etbe_qop(RtEtbeState *E, int md, int sv) {
    int64_t qo[2] = { 0 };
    int r = (int)w11_oe_etbe_dckpt_qop(md, DIST_OUT(E->q_slots), E->q_head, E->q_count, sv, DIST_OUT(qo));
    if (r >= 0) {
        E->q_head = (int)qo[0];
        E->q_count = (int)qo[1];
    }
    return r;
}

static void *rt_etbe_delta_writer_main(void *arg) {
    RtEtbeState *E = (RtEtbeState *)arg;
    RtState *st = E->st;
    bool live = rt_etbe_cu_live(st);
    if (live && st->cu.ctx && st->cu.cuCtxSetCurrent) (void)st->cu.cuCtxSetCurrent(st->cu.ctx);
    for (;;) {
        pthread_mutex_lock(&E->mu);
        while (!E->thread_stop && E->q_count == 0) pthread_cond_wait(&E->cv_work, &E->mu);
        if (E->thread_stop && E->q_count == 0) {
            pthread_mutex_unlock(&E->mu);
            break;
        }
        int sidx = rt_etbe_qop(E, 0, 0);
        pthread_mutex_unlock(&E->mu);

        RtEtbeDeltaSlot *ds = &E->dslots[sidx];
        double t0 = rt_etbe_now_ms();
        bool ok = false;
        char err[192] = { 0 };
        if (live && ds->ev_d2h && st->cu.cuEventSynchronize) {
            /* Wait for the async D2H event off the main training thread. */
            CUresult cr = st->cu.cuEventSynchronize(ds->ev_d2h);
            if (cr == CUDA_SUCCESS) ok = rt_etbe_write_slot(ds, err, sizeof(err));
            else snprintf(err, sizeof(err), "delta D2H event sync failed (%d)", (int)cr);
        } else snprintf(err, sizeof(err), "delta D2H completion event unavailable");
        double disk_ms = rt_etbe_now_ms() - t0;
        rt_pg_release(&ds->pref);

        pthread_mutex_lock(&E->mu);
        E->slot_busy[sidx] = false;
        E->last_disk_ms = disk_ms;
        if (!ok) snprintf(E->last_err, sizeof(E->last_err), "%s", err);
        pthread_cond_broadcast(&E->cv_done);
        pthread_mutex_unlock(&E->mu);
    }
    return NULL;
}

/* Destroys the delta engine's CUDA objects (copy stream, events) while st's context is live and unblocked. */
static void rt_etbe_dckpt_release_cuda(RtState *st, RtEtbeState *E) {
    bool cu_ok = (rt_etbe_teardown_bits(st, E, false) & 1) != 0;
    for (int s = 0; s < 2; ++s) {
        if (E->dslots[s].ev_d2h && cu_ok && st->cu.cuEventDestroy_v2)
            (void)st->cu.cuEventDestroy_v2(E->dslots[s].ev_d2h);
        E->dslots[s].ev_d2h = NULL;
        E->dslots[s].ev_pending = false;
    }
    if (E->ev_compute && cu_ok && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(E->ev_compute);
    E->ev_compute = NULL;
    if (E->copy_stream && cu_ok && st->cu.cuStreamDestroy_v2) (void)st->cu.cuStreamDestroy_v2(E->copy_stream);
    E->copy_stream = NULL;
}

/* Frees one slot's pinned staging buffer; defers CUDA-pinned handles if capture is active or stuck. */
static void rt_etbe_free_pinned(RtState *st, RtEtbeState *E, RtEtbeDeltaSlot *ds) {
    if (ds->pinned_buf) {
        int64_t act = rt_etbe_teardown_bits(st, E, ds->pinned_is_cu);
        if (act & 4) free(ds->pinned_buf);
        else if (act & 8) (void)E->cuMemFreeHost(ds->pinned_buf);
        else if (act & 16) (void)rt_cublas_defer_stuck_handle(ds->pinned_buf);
    }
    ds->pinned_buf = NULL;
    ds->pinned_cap = 0;
    ds->pinned_is_cu = false;
}

static bool rt_etbe_dckpt_ensure(RtState *st, size_t pinned_bytes, DIST_ERRORS) {
    RtEtbeState *E = rt_etbe_state(st, false);
    int64_t fl = (st->cu.is_capturing ? 1 : 0) | (rt_etbe_cu_live(st) ? 2 : 0) | ((E && E->dckpt_init) ? 4 : 0) |
                 ((st->cu.dl_handle && st->cu.cuStreamCreate && st->cu.cuEventCreate && st->cu.cuEventRecord &&
                   st->cu.cuStreamWaitEvent && st->cu.cuEventSynchronize) ? 8 : 0);
    int64_t rc = w7_etbe_lifecycle_plan(1, fl, (int64_t)pinned_bytes);
    if (rc == -1)
        return rt_op_errf(DIST_ERR, "ERR_INVALID_ARG",
                          "ETBE_DELTA_CKPT_INIT: invalid pinned_bytes (%zu) or capturing", pinned_bytes);
    if (rc == -2)
        return rt_op_errf(DIST_ERR, "ERR_UNSUPPORTED",
                          "ETBE_DELTA_CKPT_INIT: CUDA stream/event entry points unavailable");
    if (!E && !(E = rt_etbe_state(st, true)))
        return rt_op_errf(DIST_ERR, "ERR_OOM", "ETBE state allocation failed");
    if (!E->mu_init) {
        pthread_mutex_init(&E->mu, NULL);
        pthread_cond_init(&E->cv_work, NULL);
        pthread_cond_init(&E->cv_done, NULL);
        E->q_head = E->q_count = 0;
        E->mu_init = true;
    }
    if (rc == 1) { /* first use on a live context */
        void *sym_a = dlsym(st->cu.dl_handle, "cuMemHostAlloc");
        void *sym_f = dlsym(st->cu.dl_handle, "cuMemFreeHost");
        memcpy(&E->cuMemHostAlloc, &sym_a, sizeof(sym_a));
        memcpy(&E->cuMemFreeHost, &sym_f, sizeof(sym_f));
        /* CU_STREAM_NON_BLOCKING, CU_EVENT_DISABLE_TIMING, CU_EVENT_BLOCKING_SYNC|DISABLE_TIMING. */
        if (st->cu.cuStreamCreate(&E->copy_stream, 1u) != CUDA_SUCCESS ||
            st->cu.cuEventCreate(&E->ev_compute, 2u) != CUDA_SUCCESS ||
            st->cu.cuEventCreate(&E->dslots[0].ev_d2h, 3u) != CUDA_SUCCESS ||
            st->cu.cuEventCreate(&E->dslots[1].ev_d2h, 3u) != CUDA_SUCCESS) {
            rt_etbe_dckpt_release_cuda(st, E);
            return rt_op_errf(DIST_ERR, "ERR_CUDA", "ETBE_DELTA_CKPT_INIT: copy stream/event creation failed");
        }
    }
    E->dckpt_init = true;
    /* Wait for in-flight writers before resizing pinned buffers. */
    pthread_mutex_lock(&E->mu);
    rt_etbe_wait_idle(E);
    pthread_mutex_unlock(&E->mu);
    for (int s = 0; s < 2; ++s) {
        RtEtbeDeltaSlot *ds = &E->dslots[s];
        if (ds->pinned_buf && ds->pinned_cap >= pinned_bytes) continue;
        rt_etbe_free_pinned(st, E, ds);
        void *p = NULL;
        bool is_cu = E->cuMemHostAlloc && rt_etbe_cu_live(st) &&
                     E->cuMemHostAlloc(&p, pinned_bytes, 0u) == CUDA_SUCCESS && p;
        if (!is_cu) p = malloc(pinned_bytes);
        if (!p)
            return rt_op_errf(DIST_ERR, "ERR_OOM", "ETBE_DELTA_CKPT_INIT: failed allocating %zu bytes", pinned_bytes);
        ds->pinned_buf = (uint8_t *)p;
        ds->pinned_cap = pinned_bytes;
        ds->pinned_is_cu = is_cu;
    }
    if (!E->thread_started) {
        E->thread_stop = false;
        if (pthread_create(&E->writer_tid, NULL, rt_etbe_delta_writer_main, E) != 0)
            return rt_op_errf(DIST_ERR, "ERR_IO", "ETBE_DELTA_CKPT_INIT: failed spawning writer thread");
        E->thread_started = true;
    }
    return true;
}

static size_t rt_etbe_pinned_cap(const RtEtbeState *E) {
    return (size_t)w11_oe_etbe_pinned_cap(E->dslots[0].pinned_buf ? 1 : 0, (int64_t)E->dslots[0].pinned_cap,
                                          E->dslots[1].pinned_buf ? 1 : 0, (int64_t)E->dslots[1].pinned_cap);
}

/* Tears down only st's own ETBE state: joins its writer after draining queued snapshots, then frees its
 * pinned buffers, events, stream, scratch, gather buffer and module. Other in-process contexts keep theirs. */
static void rt_etbe_shutdown(RtState *st) {
    RtEtbeState *E = st ? (RtEtbeState *)st->etbe_state : NULL;
    if (!E) return;
    if (E->thread_started) {
        pthread_mutex_lock(&E->mu);
        rt_etbe_wait_idle(E);
        E->thread_stop = true;
        pthread_cond_broadcast(&E->cv_work);
        pthread_mutex_unlock(&E->mu);
        pthread_join(E->writer_tid, NULL);
        E->thread_started = false;
    }
    for (int s = 0; s < 2; ++s) rt_etbe_free_pinned(st, E, &E->dslots[s]);
    rt_etbe_dckpt_release_cuda(st, E);
    int64_t td = rt_etbe_teardown_bits(st, E, false);
    if (td & 1) {
        if (E->scratch_ptr && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(E->scratch_ptr);
        if (E->gather_ptr && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(E->gather_ptr);
        if (E->mod && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(E->mod);
    } else if ((td & 2) && E->mod) {
        (void)rt_cublas_defer_stuck_handle((void *)E->mod);
    }
    if (E->mu_init) {
        pthread_cond_destroy(&E->cv_work);
        pthread_cond_destroy(&E->cv_done);
        pthread_mutex_destroy(&E->mu);
    }
    st->etbe_state = NULL;
    free(E);
}

/* RPC helpers and handlers: 1 = handled OK, -1 = handled ERROR */
#define RT_ETBE_FAIL(code, ...) do { rt_op_errf(DIST_ERR, (code), __VA_ARGS__); return -1; } while (0)
#define RT_ETBE_ARGS RtState *st, char **toks, int ntoks, char *payload, size_t payload_sz, DIST_ERRORS

/* Reports a fixed text, cut to the buffer as snprintf does. */
static int rt_etbe_text(DIST_ERRORS, const char *code, const char *text) {
    strcpy(errcode, code);
    if (errsz > 0 && !memccpy(errbuf, text, 0, errsz)) errbuf[errsz - 1] = 0;
    return -1;
}

static bool rt_etbe_parse_f64(const char *tok, double *out) {
    char *ep = NULL;
    double v = strtod(tok, &ep);
    if (!ep || ep == tok || *ep != '\0' || !isfinite(v)) return false;
    *out = v;
    return true;
}

/* Parses up to max_n tokens into u and iv, after the path of a snapshot or apply. Out of line, because its token buffer is
 * large. */
RT_NOINLINE static bool rt_etbe_parse_wire_args(int vid, char **toks, int ntoks, int max_n, uint64_t u[9], int64_t iv[7]) {
    const int first = vid == 10 || vid == 12 ? 4 : 3;
    if (!toks || ntoks < first) return false;
    char buf[512], *p = buf;
    size_t len = 0;
    uint32_t sp[32];
    int avail = ntoks - first, np = avail > max_n ? max_n : avail;
    bool ok = rt_w8c_pack_toks(toks + (first - 3), np + 3, buf, sizeof(buf), &p, &len, sp, max_n) &&
              w7_etbe_parse_wire(vid, ntoks, (EtbeRo)p, (int64_t)len, (EtbeRo)sp, (int64_t)(np * 8),
                                 (EtbeRw)u, 72, (EtbeRw)iv, 56) == 0;
    if (p != buf) free(p);
    return ok;
}

/* Describes nd dense tensors from their tokens. Returns the size of the descriptions in bytes. */
static int64_t rt_etbe_collect_dense(RtState *st, char **toks, int64_t nd, RtEtbeDense *out) {
    for (int64_t i = 0; i < nd; ++i) {
        uint64_t dh = 0;
        bool parsed = rt_parse_u64(toks[i], &dh);
        const RtSlot *s = parsed ? rt_lookup_handle(st, dh) : NULL;
        out[i] = (RtEtbeDense){ parsed ? 0u : 4u, 0, 0 };
        if (s) out[i] = (RtEtbeDense){ s->is_cuda ? 3u : 1u, (uint64_t)s->dev_ptr, (uint64_t)s->nbytes };
    }
    return nd * (int64_t)sizeof(*out);
}

static bool rt_etbe_exec_p2p(RtDistGroup *pg, CUstream s, const RtEtbeMigOut *ops, int64_t n) {
    bool started = (g_nccl_p2p.ncclGroupStart() == ncclSuccess), ok = started;
    for (int64_t i = 0; ok && i < n; ++i) {
        ncclDataType_t ndt = ncclFloat32;
        (void)rt_dtype_to_nccl((RtDtype)ops[i].dtype, &ndt);
        ncclResult_t nr = ops[i].is_send
            ? g_nccl_p2p.ncclSend((const void *)(uintptr_t)ops[i].ptr, (size_t)ops[i].cnt, ndt,
                                  (int)ops[i].peer, pg->nccl_comm, s)
            : g_nccl_p2p.ncclRecv((void *)(uintptr_t)ops[i].ptr, (size_t)ops[i].cnt, ndt,
                                  (int)ops[i].peer, pg->nccl_comm, s);
        if (nr != ncclSuccess) ok = false;
    }
    if (started && g_nccl_p2p.ncclGroupEnd() != ncclSuccess) ok = false;
    if (!ok) rt_nccl_abort_comm(pg);
    return ok;
}

static RtDistGroup *rt_etbe_nccl_pg(RtState *st, int pg_id, int ew, const char *verb, DIST_ERRORS) {
    int64_t fl = (st->cu.is_capturing ? 1 : 0) | (rt_etbe_cu_live(st) ? 2 : 0);
    int64_t rc = w11_oe_etbe_nccl_pg_check(fl | 60, ew, ew > 0 ? ew : 1);
    if (rc == -1) { rt_op_errf(DIST_ERR, "ERR_INVALID_ARG", "%s is not allowed during CUDA Graph capture", verb); return NULL; }
    if (rc < 0) { rt_op_errf(DIST_ERR, "ERR_UNSUPPORTED", "ETBE requires live CUDA runtime"); return NULL; }
    RtDistGroup *pg = rt_dist_get_group(pg_id, DIST_ERR);
    if (!pg) return NULL;
    fl |= (pg->is_nccl ? 4 : 0) | (pg->nccl_comm ? 8 : 0) | (g_nccl.loaded ? 16 : 0);
    if (w11_oe_etbe_nccl_pg_check(fl | 32, ew, pg->world_size) < 0) {
        rt_op_errf(DIST_ERR, "ERR_INVALID_ARG", "%s requires active nccl pg", verb);
        return NULL;
    }
    rt_nccl_p2p_resolve(st);
    fl |= (g_nccl_p2p.ncclGroupStart && g_nccl_p2p.ncclGroupEnd &&
           g_nccl_p2p.ncclSend && g_nccl_p2p.ncclRecv) ? 32 : 0;
    if (w11_oe_etbe_nccl_pg_check(fl, ew, pg->world_size) < 0) {
        rt_op_errf(DIST_ERR, "ERR_UNSUPPORTED", "%s requires NCCL P2P symbols", verb);
        return NULL;
    }
    return pg;
}

static bool rt_etbe_resolve_path(RtState *st, const char *raw, bool for_write, RtPathRef *pref, DIST_ERRORS) {
    const char *pcode = NULL, *pmsg = NULL;
    if (rt_pg_resolve(st, raw, for_write, pref, &pcode, &pmsg)) return true;
    return rt_op_errf(DIST_ERR, pcode ? pcode : "ERR_INVALID_ARG", "%s", pmsg ? pmsg : RT_PG_MSG_POLICY);
}

static bool rt_etbe_h2d_list(RtState *st, const uint8_t *buf, const uint64_t *cp, int64_t n) {
    for (int64_t i = 0; i < n; ++i)
        if (st->cu.cuMemcpyHtoD_v2((CUdeviceptr)cp[3 * i + 1], buf + cp[3 * i], (size_t)cp[3 * i + 2]) != CUDA_SUCCESS)
            return false;
    return true;
}

/* ETBE_PREPARE [scratch_bytes] */
static int rt_etbe_h_prepare(RT_ETBE_ARGS) {
    uint64_t u[9];
    int64_t iv[7];
    if (!rt_etbe_parse_wire_args(1, toks, ntoks, 1, u, iv))
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_PREPARE expects optional [scratch_bytes]");
    RtEtbeState *E = rt_etbe_ensure_mod(st, DIST_ERR);
    if (!E) return -1;
    if (u[0] > INT64_MAX) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_PREPARE: scratch_bytes too large");
    if (u[0] > 0 && !rt_etbe_ensure_devbuf(st, E, &E->scratch_ptr, &E->scratch_cap, (size_t)u[0], false, "scratch", DIST_ERR))
        return -1;
    snprintf(payload, payload_sz, "%zu", E->scratch_cap);
    return 1;
}

/* Launch verbs by verb id: call frame bytes, packed token count, first float token and float count, operand count, lowest
 * planner code that is still a parse error (1 for none, 0 if the text also leaves out the code), then the text for bad
 * arguments and for a planner code. */
typedef struct { uint16_t size; int8_t max_n, ftok, nf, ns, parse_rc; const char *args, *plan; } RtEtbeOp;
static const RtEtbeOp k_etbe_ops[16] = {
    [2] = { 192, 5, 8, 1, 1, 0, "ETBE_INIT_TABLES bad args", "ETBE_INIT_TABLES invalid slot/bounds" },
    [3] = { 368, 12, 0, 0, 6, -1, "ETBE_FWD bad args", "ETBE_FWD invalid args/slots/bounds (%d)" },
    [4] = { 1152, 16, 19, 3, 9, -2, "ETBE_BWD_UPDATE bad args", "ETBE_BWD_UPDATE invalid args/slots (%d)" },
    [6] = { 192, 1, 4, 1, 1, 0, "ETBE_SCALE_INPLACE expects <buf_h> <scale>",
            "ETBE_SCALE_INPLACE invalid/unaligned CUDA slot" },
    [7] = { 400, 10, 13, 1, 8, 0, "ETBE_LN_RES_FWD bad args", "ETBE_LN_RES_FWD slot/bounds mismatch" },
    [8] = { 432, 10, 0, 0, 8, 0, "ETBE_LN_RES_BWD bad args", "ETBE_LN_RES_BWD slot/bounds mismatch" },
    [14] = { 472, 7, 13, 1, 2, 1, "ETBE_SHARD_PACK_VAR bad args", "ETBE_SHARD_PACK_VAR alignment/bounds/grid error (%d)" },
    [15] = { 472, 7, 0, 0, 2, 1, "ETBE_SHARD_UNPACK_VAR bad args", "ETBE_SHARD_UNPACK_VAR alignment/bounds/grid error (%d)" },
};
/* Narrows the float arguments. This may raise FP exceptions, so only a validated request gets here. */
static inline void rt_etbe_narrow(RtEtbeFrame *fr, int n) {
    for (int i = 0; i < n; ++i) fr->x[i].v = (float)fr->x[i].d;
}

/* Submits the fills and launches of a planned call frame. */
static int rt_etbe_run(RtState *st, const RtEtbeOp *op, RtEtbeFrame *fr, const char *verb, DIST_ERRORS) {
    RtEtbeState *E = rt_etbe_ensure_mod(st, DIST_ERR);
    if (op->ns == 1) rt_etbe_narrow(fr, op->nf);
    if (!E || (fr->dev_need && !rt_etbe_ensure_devbuf(st, E, &E->scratch_ptr, &E->scratch_cap, (size_t)fr->dev_need, false,
                                                      "scratch", DIST_ERR)))
        return -1;
    for (uint64_t i = 0; i < (fr->queue >> 16 & 255); ++i) /* only the BWD_UPDATE frame reaches these words */
        *(uint64_t *)rt_etbe_word(fr, RT_ETBE_BWD_W + i) += E->scratch_ptr;
    const RtEtbeSet *q = rt_etbe_word(fr, fr->queue >> 24 & 255);
    for (const RtEtbeSet *end = q + (fr->queue & 255); q < end; ++q) {
        CUdeviceptr dst;
        memcpy(&dst, rt_etbe_word(fr, q->ptr_word), sizeof(dst));
        if (st->cu.cuMemsetD32Async(dst, q->val, (size_t)q->n, st->cu.stream) != CUDA_SUCCESS)
            RT_ETBE_FAIL("ERR_CUDA", "%s memset failed", verb);
    }
    if (op->ns > 1 && (fr->queue >> 8 & 255)) rt_etbe_narrow(fr, op->nf);
    return rt_etbe_submit(st, E, fr, DIST_ERR) ? 1 : -1;
}

/* Runs one launch verb: parse, look up the operands, plan, then submit. Out of line and with a call frame of the verb's own
 * size, so that no request pays for the stack of another. */
RT_NOINLINE static int rt_etbe_h_op(RtState *st, int vid, char **toks, int ntoks, DIST_ERRORS) {
    const RtEtbeOp *op = &k_etbe_ops[vid];
    const bool shard = vid >= 14;
    RtEtbeFrame *fr = RT_ETBE_FRAME(op->size);
    const int64_t *iv = fr->iv;
    bool ok = rt_etbe_parse_wire_args(vid, toks, ntoks, op->max_n, fr->u, fr->iv);
    for (int i = 0; ok && i < op->nf; ++i) ok = rt_etbe_parse_f64(toks[op->ftok + i], &fr->x[i].d);
    if (ok && vid >= 7)
        ok = (shard ? w11_oe_etbe_shard_args_check(vid == 14, ntoks, iv[0], iv[1], iv[2], iv[3], iv[4])
                    : w11_oe_etbe_ln_args_check(vid == 8, ntoks, iv[0], iv[1], vid == 8 || fr->x[0].d > 0.0)) != 0;
    if (!ok) return rt_etbe_text(DIST_ERR, "ERR_PARSE", op->args);
    if (shard) {
        EtbeRw vm = (EtbeRw)&fr->slot[2]; /* counts, offsets and peer offsets: the whole map is one kernel parameter */
        memset(vm, 0, 256);
        for (int i = 0; i < 3; ++i)
            if (w7_etbe_parse_csv((EtbeRo)toks[10 + i], (int64_t)strlen(toks[10 + i]), iv[4], i < 2, vm + 64 * i,
                                  i < 2 ? 64 : 128) < 0)
                RT_ETBE_FAIL("ERR_PARSE", "%s bad CSV metadata", toks[2]);
    }
    rt_etbe_lookup(st, fr->u, op->ns, fr->slot);
    if (shard && !w11_oe_etbe_shard_slots_check((int64_t)(fr->slot[0].meta & 255), (int64_t)(fr->slot[0].meta >> 8),
                                                (int64_t)(fr->slot[1].meta & 255), (int64_t)(fr->slot[1].meta >> 8),
                                                fr->u[0] == fr->u[1]))
        RT_ETBE_FAIL("ERR_INVALID_ARG", "%s requires distinct matching CUDA BF16/F32 slots", toks[2]);
    const int rc = (int)w7_etbe_run(vid, (EtbeRw)fr, op->size);
    if (rc < 0 && op->parse_rc == 0) return rt_etbe_text(DIST_ERR, "ERR_INVALID_ARG", op->plan);
    if (rc < 0) RT_ETBE_FAIL(rc >= op->parse_rc ? "ERR_PARSE" : "ERR_INVALID_ARG", op->plan, rc);
    return rt_etbe_run(st, op, fr, toks[2], DIST_ERR);
}

/* ETBE_ALLTOALLV <pg_id> <send_h> <recv_h> <wait_eid> <done_eid> <W> <scnt> <soff> <rcnt> <roff> */
static int rt_etbe_h_alltoallv(RT_ETBE_ARGS) {
    (void)payload; (void)payload_sz;
    uint64_t csv[4][RT_ETBE_MAX_WORLD], self[4]; /* self: has_work, dst, src, bytes */
    uint64_t u[9];
    int64_t iv[7];
    RtEtbeSlotDesc slot[2];
    if (!rt_etbe_parse_wire_args(5, toks, ntoks, 6, u, iv)) RT_ETBE_FAIL("ERR_PARSE", "ETBE_ALLTOALLV bad args");
    if (st->cu.is_capturing) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_ALLTOALLV is not allowed during CUDA Graph capture");
    const int lane = (int)iv[0], wait_eid = (int)iv[1], done_eid = (int)iv[2], W = (int)iv[3];
    for (int i = 0; i < 4; ++i)
        if (w7_etbe_parse_csv((EtbeRo)toks[9 + i], (int64_t)strlen(toks[9 + i]), W, 0, DIST_OUT(csv[i])) < 0)
            RT_ETBE_FAIL("ERR_PARSE", "ETBE_ALLTOALLV bad count/offset CSV");
    RtDistGroup *pg = rt_etbe_nccl_pg(st, lane, W, "ETBE_ALLTOALLV", DIST_ERR);
    RtCudaStreamsState *ss = pg ? rt_streams_ensure(st, DIST_ERR) : NULL;
    if (!ss || !rt_streams_check_event_opt(ss, wait_eid, "wait", DIST_ERR) ||
        !rt_streams_check_event_opt(ss, done_eid, "done", DIST_ERR))
        return -1;
    rt_etbe_lookup(st, u, 2, slot);
    ncclDataType_t ndt = ncclFloat32;
    RtEtbeMigOut ops[32];
    bool ok = u[0] != u[1] && rt_dtype_to_nccl((RtDtype)(slot[0].meta >> 8), &ndt);
    int64_t nops = w7_etbe_plan_a2a(W, pg->rank, ok, DIST_IN(slot), DIST_IN(csv), DIST_OUT(self), DIST_OUT(ops));
    if (nops == -1000) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_ALLTOALLV requires distinct matching CUDA slots");
    if (nops < 0) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_ALLTOALLV slice/self bounds error (%d)", (int)nops);
    if (!rt_fx_audit_prepare(st, pg, DIST_ERR) || !rt_streams_ensure_lane(st, ss, lane, DIST_ERR) ||
        !rt_streams_wait_event_on(st, ss, ss->lanes[lane].stream, wait_eid, DIST_ERR))
        return -1;
    RtCommLane *L = &ss->lanes[lane];
    ss->comm_seq++;
    L->seq++;
    if (self[0]) rt_streams_lane_mark(st, ss, lane);
    if (self[3] && st->cu.cuMemcpyDtoDAsync_v2((CUdeviceptr)self[1], (CUdeviceptr)self[2], (size_t)self[3], L->stream) != CUDA_SUCCESS)
        RT_ETBE_FAIL("ERR_CUDA", "ETBE_ALLTOALLV self copy failed");
    if (W > 1 && !rt_etbe_exec_p2p(pg, L->stream, ops, nops))
        RT_ETBE_FAIL(st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL", "ETBE_ALLTOALLV NCCL failed");
    rt_streams_note_group_op(st, ss, lane);
    return rt_streams_record_done_on_lane(st, ss, lane, done_eid, DIST_ERR) ? 1 : -1;
}

/* ETBE_DELTA_CKPT_INIT <pinned_bytes> */
static int rt_etbe_h_dckpt_init(RT_ETBE_ARGS) {
    uint64_t u[9];
    int64_t iv[7];
    if (!rt_etbe_parse_wire_args(9, toks, ntoks, 1, u, iv))
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_DELTA_CKPT_INIT expects <pinned_bytes>");
    if (!rt_etbe_dckpt_ensure(st, (size_t)u[0], DIST_ERR)) return -1;
    RtEtbeState *E = rt_etbe_state(st, false);
    if (rt_etbe_cu_live(st) &&
        !rt_etbe_ensure_devbuf(st, E, &E->gather_ptr, &E->gather_cap, (size_t)u[0], true, "gather", DIST_ERR))
        return -1;
    snprintf(payload, payload_sz, "%zu %d", rt_etbe_pinned_cap(E), E->dslots[0].pinned_is_cu ? 1 : 0);
    return 1;
}

/* Enqueues the D2H copies of one snapshot on the copy stream (ordered after compute) and records ev_d2h. */
static bool rt_etbe_snap_d2h(RtState *st, RtEtbeState *E, RtEtbeDeltaSlot *ds, const uint64_t *cp,
                             int64_t nc, bool ev_pend) {
    CUstream cs = E->copy_stream;
    if (st->cu.cuEventRecord(E->ev_compute, st->cu.stream) != CUDA_SUCCESS ||
        st->cu.cuStreamWaitEvent(cs, E->ev_compute, 0u) != CUDA_SUCCESS)
        return false;
    for (int64_t i = 0; i < nc; ++i)
        if (st->cu.cuMemcpyDtoHAsync_v2(ds->pinned_buf + cp[3 * i], (CUdeviceptr)cp[3 * i + 1],
                                        (size_t)cp[3 * i + 2], cs) != CUDA_SUCCESS)
            return false;
    if (st->cu.cuEventRecord(ds->ev_d2h, cs) != CUDA_SUCCESS) return false;
    ds->ev_pending = ev_pend;
    return true;
}

/* ETBE_DELTA_CKPT_SNAP <path> <step> <rank> <world> <src_global_base> <tables_h> <row_acc_h>
 *                      <dirty_rows_h> <dirty_cnt_h> <max_dirty> <D> <n_dense> [<dense_h0> ...] */
static int rt_etbe_h_dckpt_snap(RT_ETBE_ARGS) {
    uint64_t cp[(4 + RT_ETBE_MAX_DENSE) * 3];
    RtEtbeDense dn[RT_ETBE_MAX_DENSE];
    RtEtbeFrame *fr = RT_ETBE_FRAME(RT_ETBE_SNAP_FRAME);
    int64_t sc = rt_etbe_parse_wire_args(10, toks, ntoks, 11, fr->u, fr->iv)
        ? w11_oe_etbe_snap_args_check(ntoks, fr->iv[0], fr->iv[1], fr->iv[2], fr->iv[3], fr->iv[4], st->cu.is_capturing) : -1;
    if (sc == -1) RT_ETBE_FAIL("ERR_PARSE", "ETBE_DELTA_CKPT_SNAP bad args");
    if (sc < 0) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_SNAP not allowed during capture");
    rt_etbe_lookup(st, fr->u + 2, 4, fr->slot);
    const int64_t dn_sz = rt_etbe_collect_dense(st, toks + 15, fr->iv[4], dn), max_dirty = fr->iv[2];
    int prc = (int)w7_etbe_plan_snap((EtbeRw)fr, RT_ETBE_SNAP_FRAME, (EtbeRo)dn, dn_sz);
    if (prc < 0)
        RT_ETBE_FAIL((prc == -1 || prc == -5) ? "ERR_PARSE" : "ERR_INVALID_ARG",
                     "ETBE_DELTA_CKPT_SNAP invalid args/slots (%d)", prc);
    const uint64_t *w = rt_etbe_word(fr, RT_ETBE_SNAP_W), need_pin = w[4], want_pin = w[5];
    RtEtbeState *E = rt_etbe_ensure_mod(st, DIST_ERR);
    if (!E) return -1;
    if ((!E->dckpt_init || !E->thread_started || !E->copy_stream || rt_etbe_pinned_cap(E) < need_pin) &&
        !rt_etbe_dckpt_ensure(st, (size_t)want_pin, DIST_ERR))
        return -1;
    if (max_dirty > 0 &&
        !rt_etbe_ensure_devbuf(st, E, &E->gather_ptr, &E->gather_cap, (size_t)fr->dev_need, true, "gather", DIST_ERR))
        return -1;
    int64_t ncp = w7_etbe_snap_xfer((EtbeRw)fr, RT_ETBE_SNAP_FRAME, (int64_t)E->gather_ptr, (EtbeRo)dn, dn_sz, DIST_OUT(cp));
    RtPathRef pref;
    if (!rt_etbe_resolve_path(st, toks[3], true, &pref, DIST_ERR)) return -1;
    double t0 = rt_etbe_now_ms();
    if (max_dirty > 0) {
        /* Order compute stream after every earlier snapshot's D2H reading the shared gather buffer (no WAR race). */
        for (int s = 0; s < 2; ++s) {
            if (!E->dslots[s].ev_pending) continue;
            if (st->cu.cuStreamWaitEvent(st->cu.stream, E->dslots[s].ev_d2h, 0u) != CUDA_SUCCESS) {
                rt_pg_release(&pref);
                RT_ETBE_FAIL("ERR_CUDA", "ETBE_DELTA_CKPT_SNAP gather ordering failed");
            }
            E->dslots[s].ev_pending = false;
        }
        if (!rt_etbe_submit(st, E, fr, DIST_ERR)) {
            rt_pg_release(&pref);
            return -1;
        }
    }
    int sidx = E->next_slot & 1;
    E->next_slot = 1 - sidx;
    pthread_mutex_lock(&E->mu);
    while (E->slot_busy[sidx]) pthread_cond_wait(&E->cv_done, &E->mu);
    E->slot_busy[sidx] = true;
    pthread_mutex_unlock(&E->mu);
    RtEtbeDeltaSlot *ds = &E->dslots[sidx];
    ds->pref = pref;
    ds->max_dirty = (uint32_t)max_dirty;
    (void)w7_etbe_snap_begin((EtbeRo)fr, RT_ETBE_SNAP_FRAME, (EtbeRo)dn, dn_sz, DIST_OUT(ds->hdr), DIST_OUT(ds->dense_sizes));
    if (!rt_etbe_snap_d2h(st, E, ds, cp, ncp, max_dirty > 0)) {
        rt_pg_release(&ds->pref);
        ds->ev_pending = false;
        pthread_mutex_lock(&E->mu);
        E->slot_busy[sidx] = false;
        pthread_cond_broadcast(&E->cv_done);
        pthread_mutex_unlock(&E->mu);
        RT_ETBE_FAIL("ERR_CUDA", "ETBE_DELTA_CKPT_SNAP async D2H enqueue failed");
    }
    double snap_ms = rt_etbe_now_ms() - t0;
    pthread_mutex_lock(&E->mu);
    (void)rt_etbe_qop(E, 1, sidx);
    E->total_snaps++;
    E->last_snap_ms = snap_ms;
    pthread_cond_signal(&E->cv_work);
    pthread_mutex_unlock(&E->mu);
    snprintf(payload, payload_sz, "%d %.3f", sidx, snap_ms);
    return 1;
}

/* ETBE_DELTA_CKPT_WAIT: blocks until every queued snapshot of this context is on disk. */
static int rt_etbe_h_dckpt_wait(RT_ETBE_ARGS) {
    (void)toks; (void)ntoks;
    RtEtbeState *E = rt_etbe_state(st, false);
    if (!E || !E->mu_init) {
        snprintf(payload, payload_sz, "done 0.000 0.000");
        return 1;
    }
    pthread_mutex_lock(&E->mu);
    rt_etbe_wait_idle(E);
    const bool bad = E->last_err[0] != '\0';
    if (bad) rt_op_errf(DIST_ERR, "ERR_IO", "ETBE_DELTA_CKPT_WAIT: %s", E->last_err);
    E->last_err[0] = '\0';
    double sm = E->last_snap_ms, dm = E->last_disk_ms;
    pthread_mutex_unlock(&E->mu);
    if (bad) return -1;
    snprintf(payload, payload_sz, "done %.3f %.3f", sm, dm);
    return 1;
}

/* Verifies a delta file body, then copies and scatters its rows and copies its dense tensors. */
static int rt_etbe_apply_body(RtState *st, RtEtbeState *E, RtEtbeFrame *fr, const uint64_t hdr[10], const uint8_t *buf,
                              size_t body, const RtEtbeDense *dn, int64_t dn_sz, DIST_ERRORS) {
    uint64_t cp[(3 + RT_ETBE_MAX_DENSE) * 3];
    int vrc = (int)w7_etbe_apply_body((EtbeRw)fr, RT_ETBE_APPLY_FRAME, (EtbeRo)hdr, 80, buf, (int64_t)body, (EtbeRo)dn, dn_sz);
    if (vrc == -1) RT_ETBE_FAIL("ERR_IO", "ETBE_DELTA_CKPT_APPLY checksum mismatch");
    if (vrc < 0) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_APPLY dense mismatch (%d)", vrc);
    if (fr->dev_need &&
        !rt_etbe_ensure_devbuf(st, E, &E->gather_ptr, &E->gather_cap, (size_t)fr->dev_need, true, "gather", DIST_ERR))
        return -1;
    int64_t counts = w7_etbe_apply_xfer((EtbeRw)fr, RT_ETBE_APPLY_FRAME, (int64_t)E->gather_ptr, (EtbeRo)dn, dn_sz, DIST_OUT(cp));
    int64_t nsc = counts & 0xFFFF, ndn = counts >> 16;
    if (nsc > 0) {
        /* No earlier snapshot D2H or scatter may still read the shared gather buffer before H2D overwrites it. */
        rt_etbe_quiesce(st, E);
        if (!rt_etbe_h2d_list(st, buf, cp, nsc)) RT_ETBE_FAIL("ERR_CUDA", "ETBE_DELTA_CKPT_APPLY H2D failed");
        if (!rt_etbe_submit(st, E, fr, DIST_ERR)) return -1;
    }
    if (ndn > 0) {
        /* Dense slots may still be read/written by queued compute work. */
        (void)rt_cuda_sync(st);
        if (!rt_etbe_h2d_list(st, buf, cp + nsc * 3, ndn))
            RT_ETBE_FAIL("ERR_CUDA", "ETBE_DELTA_CKPT_APPLY dense H2D failed");
    }
    (void)rt_cuda_sync(st);
    return 1;
}

/* ETBE_DELTA_CKPT_APPLY <path> <tables_h> <row_acc_h> <dst_global_base> <dst_row_cnt> <dst_local_off>
 *                       <D> <apply_dense_0_1> <n_dense> [<dense_h0> ...] */
static int rt_etbe_h_dckpt_apply(RT_ETBE_ARGS) {
    static const char *const dmsgs[3] = {
        "ETBE_DELTA_CKPT_APPLY bad dense handle",
        "ETBE_DELTA_CKPT_APPLY invalid slots or destination rows exceed local shard",
        "ETBE_DELTA_CKPT_APPLY dense handle not CUDA"
    };
    RtEtbeDense dn[RT_ETBE_MAX_DENSE];
    RtEtbeFrame *fr = RT_ETBE_FRAME(RT_ETBE_APPLY_FRAME);
    const uint64_t *w = rt_etbe_word(fr, RT_ETBE_APPLY_W); /* 0 dirty rows, 2 step, 3 body bytes */
    int64_t ac = rt_etbe_parse_wire_args(12, toks, ntoks, 8, fr->u, fr->iv)
        ? w11_oe_etbe_apply_args_check(ntoks, fr->iv[0], fr->iv[1], fr->iv[2], st->cu.is_capturing) : -1;
    if (ac == -1) RT_ETBE_FAIL("ERR_PARSE", "ETBE_DELTA_CKPT_APPLY bad args");
    if (ac < 0) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_APPLY not allowed during capture");
    rt_etbe_lookup(st, fr->u, 2, fr->slot);
    const int64_t dn_sz = rt_etbe_collect_dense(st, toks + 12, fr->iv[2], dn);
    int64_t drc = w7_etbe_apply_check((EtbeRw)fr, RT_ETBE_APPLY_FRAME, (EtbeRo)dn, dn_sz);
    if (drc < 0) RT_ETBE_FAIL(drc == -1 ? "ERR_PARSE" : "ERR_INVALID_ARG", "%s", dmsgs[-drc - 1]);
    RtEtbeState *E = rt_etbe_ensure_mod(st, DIST_ERR);
    RtPathRef pref;
    if (!E || !rt_etbe_resolve_path(st, toks[3], false, &pref, DIST_ERR)) return -1;
    int fd = rt_pg_open_read(&pref);
    rt_pg_release(&pref);
    if (fd < 0) RT_ETBE_FAIL("ERR_IO", "ETBE_DELTA_CKPT_APPLY open failed");
    struct stat sb;
    uint64_t hdr[10];
    bool hdr_ok = fstat(fd, &sb) == 0 && S_ISREG(sb.st_mode) && sb.st_size >= (off_t)sizeof(hdr) &&
                  rt_etbe_io_fd(fd, (uint8_t *)hdr, sizeof(hdr), false, 0) &&
                  w7_etbe_apply_hdr((EtbeRw)fr, RT_ETBE_APPLY_FRAME, DIST_IN(hdr), (int64_t)sb.st_size) == 1;
    const size_t body = hdr_ok ? (size_t)w[3] : 0;
    uint8_t *buf = body ? (uint8_t *)malloc(body) : NULL;
    bool io_ok = hdr_ok && (!body || (buf && rt_etbe_io_fd(fd, buf, body, false, (off_t)sizeof(hdr))));
    close(fd);
    if (!hdr_ok) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_APPLY header mismatch, size mismatch or corrupt");
    if (body && !buf) RT_ETBE_FAIL("ERR_OOM", "ETBE_DELTA_CKPT_APPLY OOM");
    if (!io_ok) { free(buf); RT_ETBE_FAIL("ERR_IO", "ETBE_DELTA_CKPT_APPLY truncated file"); }
    int rc = rt_etbe_apply_body(st, E, fr, hdr, buf, body, dn, dn_sz, DIST_ERR);
    free(buf);
    if (rc > 0) snprintf(payload, payload_sz, "%" PRIu64 " %" PRIu64, w[0], w[2]);
    return rc;
}

/* ETBE_TABLE_MIGRATE_P2P <pg_id> <n_ops> (<src_r> <dst_r> <buf_h> <elem_off> <elem_cnt>)...
 * Every op is validated before ncclGroupStart so malformed requests never abort the communicator mid-group. */
static int rt_etbe_h_migrate(RT_ETBE_ARGS) {
    uint64_t u[9], tot_bytes = 0;
    int64_t iv[7];
    RtEtbeMigIn min[64];
    RtEtbeMigOut mout[64];
    if (!rt_etbe_parse_wire_args(13, toks, ntoks, 2, u, iv))
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_TABLE_MIGRATE_P2P bad args");
    const int n_ops = (int)iv[1];
    RtDistGroup *pg = rt_etbe_nccl_pg(st, (int)iv[0], 0, "ETBE_TABLE_MIGRATE_P2P", DIST_ERR);
    if (!pg) return -1;
    for (int i = 0; i < n_ops; ++i) {
        int sr = -1, dr = -1;
        uint64_t bh = 0, eoff = 0, ecnt = 0;
        if (!rt_parse_int(toks[5 + 5 * i], &sr) || !rt_parse_int(toks[6 + 5 * i], &dr) ||
            !rt_parse_u64(toks[7 + 5 * i], &bh) || !rt_parse_u64(toks[8 + 5 * i], &eoff) ||
            !rt_parse_u64(toks[9 + 5 * i], &ecnt)) {
            min[i] = (RtEtbeMigIn){ .flags = 8u };
            continue;
        }
        RtSlot *s = (pg->rank == sr || pg->rank == dr) ? rt_lookup_handle(st, bh) : NULL;
        ncclDataType_t ndt = ncclFloat32;
        uint64_t fl = s ? (1u | (s->is_cuda ? 2u : 0u) | (rt_dtype_to_nccl(s->dtype, &ndt) ? 4u : 0u)) : 0u;
        min[i] = (RtEtbeMigIn){ sr, dr, eoff, ecnt, fl, s ? (uint64_t)s->dtype : 0u, s ? s->numel : 0,
                                s ? (uint64_t)s->dev_ptr : 0u };
    }
    int64_t nmine = w7_etbe_plan_migrate(pg->world_size, pg->rank, n_ops, DIST_IN(min), DIST_OUT(mout), DIST_OUT(tot_bytes));
    if (nmine < 0)
        RT_ETBE_FAIL(nmine <= -1000 ? "ERR_INVALID_ARG" : "ERR_PARSE", "ETBE_TABLE_MIGRATE_P2P bad op (%d)", (int)nmine);
    double t0 = rt_etbe_now_ms();
    rt_nccl_mark_launch(st);
    if (!rt_etbe_exec_p2p(pg, st->cu.stream, mout, nmine))
        RT_ETBE_FAIL("ERR_DIST_NCCL", "ETBE_TABLE_MIGRATE_P2P failed");
    if (!rt_nccl_wait(st, pg, "ETBE_TABLE_MIGRATE_P2P", DIST_ERR)) return -1;
    snprintf(payload, payload_sz, "%" PRIu64 " %.3f", tot_bytes, rt_etbe_now_ms() - t0);
    return 1;
}

/* Pins the handle arguments of a verb that runs during CUDA Graph capture. */
RT_NOINLINE static bool rt_etbe_pin_args(RtState *st, char **toks, int ntoks, DIST_ERRORS) {
    uint64_t handles[32];
    int nh = 0;
    for (int t = 3; t < ntoks && nh < 32; ++t) {
        uint64_t h = 0;
        if (rt_parse_u64(toks[t], &h) && h > 0 && rt_lookup_handle(st, h)) handles[nh++] = h;
    }
    return nh == 0 || rt_cuda_flash_capture_slots(st, handles, nh, DIST_ERR);
}

/* Runs the ETBE verb vid, which is toks[2]. */
RT_NOINLINE static int rt_etbe_dispatch(RtState *st, int vid, char **toks, int ntoks, char *payload, size_t payload_sz,
                                        DIST_ERRORS) {
    static int (*const k_handlers[14])(RT_ETBE_ARGS) = {
        [1] = rt_etbe_h_prepare, [5] = rt_etbe_h_alltoallv, [9] = rt_etbe_h_dckpt_init, [10] = rt_etbe_h_dckpt_snap,
        [11] = rt_etbe_h_dckpt_wait, [12] = rt_etbe_h_dckpt_apply, [13] = rt_etbe_h_migrate
    };
    payload[0] = '\0';
    /* The shard copies are not pinned. */
    if (vid < 14 && st->cu.is_capturing && !rt_etbe_pin_args(st, toks, ntoks, DIST_ERR)) return -1;
    if (vid < 14 && k_handlers[vid]) return k_handlers[vid](st, toks, ntoks, payload, payload_sz, DIST_ERR);
    return rt_etbe_h_op(st, vid, toks, ntoks, DIST_ERR);
}

/* RPC Dispatcher (wired into rt_try_ext_dispatch): 1 = OK, -1 = ERROR, 0 = pass through. It only classifies the verb, so that
 * the verbs of other families pay for no ETBE frame. */
static int rt_cuda_etbe_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload,
                                     size_t payload_sz, DIST_ERRORS) {
    int vid = verb && verb[0] == 'E' ? (int)w7_etbe_verb_id((EtbeRo)verb, (int64_t)strlen(verb)) : 0;
    return vid <= 0 ? 0 : rt_etbe_dispatch(st, vid, toks, ntoks, payload, payload_sz, DIST_ERR);
}

#undef RT_ETBE_ARGS
#undef RT_ETBE_FAIL

#endif /* ALIEN_ML_RT_CUDA_ELASTIC_TBE_H */
