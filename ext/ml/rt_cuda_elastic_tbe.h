#ifndef ALIEN_ML_RT_CUDA_ELASTIC_TBE_H
#define ALIEN_ML_RT_CUDA_ELASTIC_TBE_H

/* -------------------------------------------------------------------------
 * 8-GPU Elastic Fault-Tolerant Giant-TBE RecSys Training Extensions
 *
 * Provides:
 *   1. Zero-spill Pure-Alien GIR PTX 7.0 kernels (emitted at build time into
 *      rt_cuda_elastic_tbe_ptx.h from ext/ml/kernels/emit_elastic_tbe.aln;
 *      25 .visible .entry kernels, sm_80/89/90, 0 .local, 0 spills, 0 B stack):
 *      - ETBE_INIT_TABLES: fast deterministic stateless GPU table init
 *        (BF16/F32, 64-bit u64 addressing for >25 GiB/GPU tables).
 *      - ETBE_FWD: CR5-style warp-per-bag vectorized 128-bit TBE forward
 *        with shfl.sync index broadcast & 4-deep row unroll (BF16 & F32).
 *      - ETBE_BWD_UPDATE: fused deterministic sort-grouped sparse backward +
 *        in-place Rowwise-AdaGrad or SGD update (zero atomics, zero active_grads
 *        HBM buffer, optional deduplicated dirty-row emission).
 *      - ETBE_SHARD_UNPACK_VAR / ETBE_SHARD_PACK_VAR: single-kernel uneven
 *        shard pack/unpack for elastic world sizes (W=1..16, e.g. 8 -> 7 -> 8).
 *      - ETBE_SCALE_INPLACE: vectorized gradient scaling for uneven B_local.
 *      - ETBE_LN_RES_FWD / ETBE_LN_RES_BWD: fused Residual+LayerNorm for
 *        Wukong-8L (D=1024) dense overarch.
 *      - Dirty-row gather/scatter kernels for <1.5% overhead double-buffered
 *        async delta checkpointing & elastic shard-remapped recovery.
 *   2. Non-blocking variable-length NCCL All-to-All (ETBE_ALLTOALLV) on the
 *      dedicated high-priority comm lane with wait/done event sync & watchdog
 *      abort safety, plus GPU-to-GPU P2P table shard migration
 *      (ETBE_TABLE_MIGRATE_P2P) for zero-disk 7 -> 8 rejoin.
 *   3. Truly non-blocking double-buffered async D2H + background POSIX writer
 *      delta checkpoint engine (ETBE_DELTA_CKPT_*) confined by rt_path_guard.h.
 * ------------------------------------------------------------------------- */

#include "rt_common.h"
#include "rt_path_guard.h"

#define RT_ETBE_MAX_WORLD 16
#define RT_ETBE_MAX_DENSE 128
#define RT_ETBE_DELTA_MAGIC "ETBD0001"
#define RT_ETBE_DELTA_VER 1u
#define RT_ETBE_MAX_PINNED (2ULL * 1024ULL * 1024ULL * 1024ULL)

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_elastic_tbe_ptx.h"
#endif

typedef struct {
    char magic[8];
    uint32_t version;
    uint32_t dtype;
    uint64_t step;
    uint32_t rank;
    uint32_t world_size;
    uint32_t n_dirty;
    uint32_t D;
    uint64_t src_global_base;
    uint32_t n_dense;
    uint32_t reserved;
    uint64_t dense_total_bytes;
    uint64_t payload_hash;
    uint64_t pad0;
} RtEtbeDeltaHeader;

_Static_assert(sizeof(RtEtbeDeltaHeader) == 80, "RtEtbeDeltaHeader must be 80 bytes");

typedef struct {
    RtPathRef pref;
    RtEtbeDeltaHeader hdr;
    uint64_t dense_sizes[RT_ETBE_MAX_DENSE];
    uint32_t max_dirty;
    uint32_t D;
    size_t elem_bytes;
    uint8_t *pinned_buf;
    size_t pinned_cap;
    bool pinned_is_cu;
    CUevent ev_d2h;
    /* ev_d2h was recorded after D2H copies that read the shared GPU gather buffer: the next gather (or a
     * recovery H2D into the same buffer) must be ordered after it. */
    bool ev_pending;
} RtEtbeDeltaSlot;

/* Per-context Elastic Giant-TBE state. It hangs off its RtState (st->etbe_state), never a process global:
 * each in-process FFI context (and the daemon's single session) owns its own module, persistent scratch,
 * GPU gather buffer and background delta writer, so no context can launch another context's functions,
 * touch its device buffers, or tear down its writer when it closes while other contexts stay live. */
typedef struct RtEtbeState {
    RtState *st;
    bool loaded;
    CUmodule mod;
    CUcontext ctx;
    CUfunction fn_init_bf16;
    CUfunction fn_init_f32;
    CUfunction fn_fwd_bf16;
    CUfunction fn_fwd_f32;
    CUfunction fn_emit_pairs;
    CUfunction fn_rs_hist;
    CUfunction fn_rs_scan;
    CUfunction fn_rs_scatter;
    CUfunction fn_find_runs;
    CUfunction fn_upd_bf16;
    CUfunction fn_upd_f32;
    CUfunction fn_unpack_bf16;
    CUfunction fn_unpack_f32;
    CUfunction fn_pack_bf16;
    CUfunction fn_pack_f32;
    CUfunction fn_scale_f32;
    CUfunction fn_scale_bf16;
    CUfunction fn_ln_fwd_bf16;
    CUfunction fn_ln_fwd_f32;
    CUfunction fn_ln_bwd_bf16;
    CUfunction fn_ln_bwd_f32;
    CUfunction fn_gather_bf16;
    CUfunction fn_gather_f32;
    CUfunction fn_scatter_bf16;
    CUfunction fn_scatter_f32;

    /* Persistent CUDA scratch for graph-capturable sort-based backward */
    CUdeviceptr scratch_ptr;
    size_t scratch_cap;
    /* Persistent GPU staging buffer for dirty-row gather (acc | rows | weights) and recovery H2D */
    CUdeviceptr gather_ptr;
    size_t gather_cap;

    /* Double-buffered non-blocking async delta checkpoint engine */
    bool dckpt_init;
    CUstream copy_stream;
    CUevent ev_compute;
    CUresult (*cuMemHostAlloc)(void **, size_t, unsigned int);
    CUresult (*cuMemFreeHost)(void *);
    RtEtbeDeltaSlot dslots[2];
    int next_slot;
    pthread_t writer_tid;
    pthread_mutex_t mu;
    pthread_cond_t cv_work;
    pthread_cond_t cv_done;
    bool mu_init;
    bool thread_started;
    bool thread_stop;
    int q_slots[2];
    int q_head;
    int q_count;
    bool slot_busy[2];
    char last_err[192];
    uint64_t total_snaps;
    double last_snap_ms;
    double last_disk_ms;
} RtEtbeState;

/* Process-wide delta temp-file sequence: in-process contexts may share one checkpoint directory, so temp
 * names (".etbd_<pid>_<seq>.tmp") must be unique across all contexts of the process. */
static _Atomic unsigned long long g_etbe_tmp_seq = 0;

static inline size_t rt_etbe_up16(size_t x) { return (x + 15u) & ~(size_t)15u; }
static inline size_t rt_etbe_up256(size_t x) { return (x + 255u) & ~(size_t)255u; }

/* True when st drives a live (non-mock) CUDA context, the only state in which driver calls are legal. */
static bool rt_etbe_cu_live(const RtState *st) {
    return st != NULL && st->is_cuda && st->cu.loaded && !st->cu.is_mock;
}

/* Overflow-checked a*b*c; false when the product does not fit 64 bits. */
static bool rt_etbe_mul3(uint64_t a, uint64_t b, uint64_t c, uint64_t *out) {
    uint64_t t = 0;
    return !__builtin_mul_overflow(a, b, &t) && !__builtin_mul_overflow(t, c, out);
}

/* Returns st's ETBE state, creating it on first use when create is set (NULL on OOM or when absent). */
static RtEtbeState *rt_etbe_state(RtState *st, bool create) {
    RtEtbeState *E = (RtEtbeState *)st->etbe_state;
    if (E != NULL || !create) return E;
    E = (RtEtbeState *)calloc(1, sizeof(*E));
    if (E == NULL) return NULL;
    E->st = st;
    st->etbe_state = E;
    return E;
}

static double rt_etbe_now_ms(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec * 1000.0 + (double)ts.tv_nsec * 1e-6;
}

static uint64_t rt_etbe_hash64(uint64_t h, const void *buf, size_t n) {
    const uint8_t *p = (const uint8_t *)buf;
    size_t i = 0;
    while (i + 8u <= n) {
        uint64_t w = 0;
        memcpy(&w, p + i, 8u);
        h ^= w;
        h *= 0x9e3779b185ebca87ULL;
        h ^= (h >> 33);
        i += 8u;
    }
    while (i < n) {
        h ^= (uint64_t)p[i++];
        h *= 1099511628211ULL;
    }
    return h;
}

static bool rt_etbe_write_all_fd(int fd, const uint8_t *buf, size_t n) {
    size_t off = 0;
    while (off < n) {
        ssize_t w = write(fd, buf + off, n - off);
        if (w < 0) {
            if (errno == EINTR) continue;
            return false;
        }
        if (w == 0) return false;
        off += (size_t)w;
    }
    return true;
}

static bool rt_etbe_pread_all_fd(int fd, uint8_t *buf, size_t n, off_t off) {
    size_t done = 0;
    while (done < n) {
        ssize_t r = pread(fd, buf + done, n - done, off + (off_t)done);
        if (r < 0) {
            if (errno == EINTR) continue;
            return false;
        }
        if (r == 0) return false;
        done += (size_t)r;
    }
    return true;
}

/* Loads the ETBE module into st's own context (once) and returns st's state, or NULL with an error set. */
static RtEtbeState *rt_etbe_ensure_mod(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_etbe_cu_live(st)) {
        strcpy(errcode, "ERR_UNSUPPORTED");
        snprintf(errbuf, errsz, "ETBE requires live CUDA runtime");
        return NULL;
    }
    RtEtbeState *E = rt_etbe_state(st, true);
    if (E == NULL) {
        strcpy(errcode, "ERR_OOM");
        snprintf(errbuf, errsz, "ETBE state allocation failed");
        return NULL;
    }
    if (E->loaded && E->mod) {
        if (E->ctx == st->cu.ctx) return E;
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "ETBE state is bound to a different CUDA context");
        return NULL;
    }
    if (st->cu.is_capturing) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "ETBE module must be loaded before CUDA Graph capture (call ETBE_PREPARE)");
        return NULL;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    strcpy(errcode, "ERR_NO_CUDA");
    snprintf(errbuf, errsz, "ETBE built without generated PTX overlay");
    return NULL;
#else
    CUmodule mod = NULL;
    CUresult cr = st->cu.cuModuleLoadDataEx(&mod, RT_ETBE_PTX, 0, NULL, NULL);
    if (cr != CUDA_SUCCESS || !mod) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "ETBE cuModuleLoadData failed (%d)", (int)cr);
        return NULL;
    }
    struct { const char *name; CUfunction *dst; } syms[] = {
        { "etbe_init_tables_bf16", &E->fn_init_bf16 },
        { "etbe_init_tables_f32", &E->fn_init_f32 },
        { "etbe_fwd_bf16_warp", &E->fn_fwd_bf16 },
        { "etbe_fwd_f32_warp", &E->fn_fwd_f32 },
        { "etbe_bwd_emit_pairs", &E->fn_emit_pairs },
        { "etbe_rs_hist", &E->fn_rs_hist },
        { "etbe_rs_scan", &E->fn_rs_scan },
        { "etbe_rs_scatter", &E->fn_rs_scatter },
        { "etbe_bwd_find_runs", &E->fn_find_runs },
        { "etbe_bwd_update_bf16_warp", &E->fn_upd_bf16 },
        { "etbe_bwd_update_f32_warp", &E->fn_upd_f32 },
        { "etbe_unpack_var_bf16", &E->fn_unpack_bf16 },
        { "etbe_unpack_var_f32", &E->fn_unpack_f32 },
        { "etbe_pack_var_bf16", &E->fn_pack_bf16 },
        { "etbe_pack_var_f32", &E->fn_pack_f32 },
        { "etbe_scale_inplace_f32", &E->fn_scale_f32 },
        { "etbe_scale_inplace_bf16", &E->fn_scale_bf16 },
        { "etbe_ln_res_fwd_bf16", &E->fn_ln_fwd_bf16 },
        { "etbe_ln_res_fwd_f32", &E->fn_ln_fwd_f32 },
        { "etbe_ln_res_bwd_bf16", &E->fn_ln_bwd_bf16 },
        { "etbe_ln_res_bwd_f32", &E->fn_ln_bwd_f32 },
        { "etbe_gather_dirty_bf16", &E->fn_gather_bf16 },
        { "etbe_gather_dirty_f32", &E->fn_gather_f32 },
        { "etbe_scatter_dirty_bf16", &E->fn_scatter_bf16 },
        { "etbe_scatter_dirty_f32", &E->fn_scatter_f32 },
    };
    for (size_t i = 0; i < sizeof(syms) / sizeof(syms[0]); ++i) {
        cr = st->cu.cuModuleGetFunction(syms[i].dst, mod, syms[i].name);
        if (cr != CUDA_SUCCESS || !*syms[i].dst) {
            st->cu.cuModuleUnload(mod);
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "ETBE missing kernel %s (%d)", syms[i].name, (int)cr);
            return NULL;
        }
    }
    E->mod = mod;
    E->ctx = st->cu.ctx;
    E->loaded = true;
    return E;
#endif
}

static bool rt_etbe_ensure_scratch(RtState *st, RtEtbeState *E, size_t need, char *errcode, char *errbuf,
                                   size_t errsz) {
    if (need <= E->scratch_cap && E->scratch_ptr) return true;
    if (st->cu.is_capturing) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "ETBE scratch too small during capture (need=%zu cap=%zu; pre-size via ETBE_PREPARE)",
                 need, E->scratch_cap);
        return false;
    }
    if (E->scratch_ptr) {
        (void)rt_cuda_sync(st);
        st->cu.cuMemFree_v2(E->scratch_ptr);
        E->scratch_ptr = 0;
        E->scratch_cap = 0;
    }
    size_t alloc_sz = rt_etbe_up256(need);
    if (st->cu.cuMemAlloc_v2(&E->scratch_ptr, alloc_sz) != CUDA_SUCCESS) {
        E->scratch_ptr = 0;
        strcpy(errcode, "ERR_OOM");
        snprintf(errbuf, errsz, "ETBE scratch alloc failed (%zu bytes)", alloc_sz);
        return false;
    }
    E->scratch_cap = alloc_sz;
    return true;
}

/* Drains every reader of the GPU gather buffer: queued background writes (their D2H events), the copy
 * stream, and the compute stream. Required before the buffer is freed or overwritten by a synchronous H2D. */
static void rt_etbe_quiesce(RtState *st, RtEtbeState *E) {
    if (E->mu_init) {
        pthread_mutex_lock(&E->mu);
        while (E->thread_started && (E->slot_busy[0] || E->slot_busy[1] || E->q_count > 0)) {
            pthread_cond_wait(&E->cv_done, &E->mu);
        }
        pthread_mutex_unlock(&E->mu);
    }
    if (E->copy_stream && st->cu.cuStreamSynchronize) (void)st->cu.cuStreamSynchronize(E->copy_stream);
    (void)rt_cuda_sync(st);
    E->dslots[0].ev_pending = false;
    E->dslots[1].ev_pending = false;
}

static bool rt_etbe_ensure_gather(RtState *st, RtEtbeState *E, size_t need, char *errcode, char *errbuf,
                                  size_t errsz) {
    if (need <= E->gather_cap && E->gather_ptr) return true;
    if (st->cu.is_capturing) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "ETBE gather buffer cannot grow during CUDA Graph capture");
        return false;
    }
    if (E->gather_ptr) {
        rt_etbe_quiesce(st, E);
        st->cu.cuMemFree_v2(E->gather_ptr);
        E->gather_ptr = 0;
        E->gather_cap = 0;
    }
    size_t alloc_sz = rt_etbe_up256(need);
    if (st->cu.cuMemAlloc_v2(&E->gather_ptr, alloc_sz) != CUDA_SUCCESS) {
        E->gather_ptr = 0;
        strcpy(errcode, "ERR_OOM");
        snprintf(errbuf, errsz, "ETBE gather alloc failed (%zu bytes)", alloc_sz);
        return false;
    }
    E->gather_cap = alloc_sz;
    return true;
}

static bool rt_etbe_launch(RtState *st, CUfunction fn, unsigned gx, unsigned gy, unsigned gz,
                           unsigned bx, void **params, const char *tag,
                           char *errcode, char *errbuf, size_t errsz) {
    CUresult cr = st->cu.cuLaunchKernel(fn, gx, gy, gz, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (cr != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "ETBE %s launch failed (%d)", tag, (int)cr);
        return false;
    }
    st->cuda_launches++;
    return true;
}

static int rt_etbe_parse_u32_csv(const char *csv, int expect_n, uint32_t *out) {
    char buf[512];
    size_t slen = strlen(csv);
    if (slen == 0 || slen >= sizeof(buf)) return -1;
    memcpy(buf, csv, slen + 1u);
    int n = 0;
    char *p = buf;
    while (p && *p) {
        if (n >= expect_n) return -1;
        char *comma = strchr(p, ',');
        if (comma) *comma = '\0';
        uint64_t v = 0;
        if (!rt_parse_u64(p, &v) || v > UINT32_MAX) return -1;
        out[n++] = (uint32_t)v;
        p = comma ? (comma + 1) : NULL;
    }
    return (n == expect_n) ? n : -1;
}

static int rt_etbe_parse_u64_csv(const char *csv, int expect_n, uint64_t *out) {
    char buf[512];
    size_t slen = strlen(csv);
    if (slen == 0 || slen >= sizeof(buf)) return -1;
    memcpy(buf, csv, slen + 1u);
    int n = 0;
    char *p = buf;
    while (p && *p) {
        if (n >= expect_n) return -1;
        char *comma = strchr(p, ',');
        if (comma) *comma = '\0';
        uint64_t v = 0;
        if (!rt_parse_u64(p, &v)) return -1;
        out[n++] = v;
        p = comma ? (comma + 1) : NULL;
    }
    return (n == expect_n) ? n : -1;
}

/* Writes one completed snapshot slot to disk (temp file + atomic rename inside the guarded directory). */
static bool rt_etbe_write_slot(RtEtbeDeltaSlot *ds, char *err, size_t errsz) {
    uint32_t actual_dirty = 0;
    memcpy(&actual_dirty, ds->pinned_buf, sizeof(uint32_t));
    if (actual_dirty > ds->max_dirty) actual_dirty = ds->max_dirty;
    ds->hdr.n_dirty = actual_dirty;

    size_t off_rows = 16u;
    size_t off_acc = off_rows + rt_etbe_up16((size_t)ds->max_dirty * 4u);
    size_t off_w = off_acc + rt_etbe_up16((size_t)ds->max_dirty * 4u);
    size_t off_dense = off_w + rt_etbe_up16((size_t)ds->max_dirty * (size_t)ds->D * ds->elem_bytes);

    size_t rows_bytes = (size_t)actual_dirty * 4u;
    size_t acc_bytes = (size_t)actual_dirty * 4u;
    size_t w_bytes = (size_t)actual_dirty * (size_t)ds->D * ds->elem_bytes;
    size_t dsz_bytes = (size_t)ds->hdr.n_dense * sizeof(uint64_t);

    uint64_t h = 14695981039346656037ULL;
    h = rt_etbe_hash64(h, ds->dense_sizes, dsz_bytes);
    h = rt_etbe_hash64(h, ds->pinned_buf + off_rows, rows_bytes);
    h = rt_etbe_hash64(h, ds->pinned_buf + off_acc, acc_bytes);
    h = rt_etbe_hash64(h, ds->pinned_buf + off_w, w_bytes);
    h = rt_etbe_hash64(h, ds->pinned_buf + off_dense, (size_t)ds->hdr.dense_total_bytes);
    ds->hdr.payload_hash = h;

    char tmp_name[NAME_MAX + 1];
    unsigned long long tag = atomic_fetch_add_explicit(&g_etbe_tmp_seq, 1ULL, memory_order_relaxed);
    int fd = rt_pg_create_tmp(&ds->pref, tag, tmp_name, sizeof(tmp_name));
    if (fd < 0) {
        snprintf(err, errsz, "openat tmp failed (errno=%d)", errno);
        return false;
    }
    bool ok = true;
    if (!rt_etbe_write_all_fd(fd, (const uint8_t *)&ds->hdr, sizeof(ds->hdr)) ||
        (dsz_bytes > 0 && !rt_etbe_write_all_fd(fd, (const uint8_t *)ds->dense_sizes, dsz_bytes)) ||
        (rows_bytes > 0 && !rt_etbe_write_all_fd(fd, ds->pinned_buf + off_rows, rows_bytes)) ||
        (acc_bytes > 0 && !rt_etbe_write_all_fd(fd, ds->pinned_buf + off_acc, acc_bytes)) ||
        (w_bytes > 0 && !rt_etbe_write_all_fd(fd, ds->pinned_buf + off_w, w_bytes)) ||
        (ds->hdr.dense_total_bytes > 0 &&
         !rt_etbe_write_all_fd(fd, ds->pinned_buf + off_dense, (size_t)ds->hdr.dense_total_bytes))) {
        ok = false;
        snprintf(err, errsz, "write delta payload failed (errno=%d)", errno);
    }
    if (ok && fsync(fd) != 0) {
        ok = false;
        snprintf(err, errsz, "fsync tmp failed (errno=%d)", errno);
    }
    if (close(fd) != 0 && ok) {
        ok = false;
        snprintf(err, errsz, "close tmp failed (errno=%d)", errno);
    }
    if (!ok) {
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

/* Background writer of one context: waits for each queued slot's D2H event, then writes it to disk. */
static void *rt_etbe_delta_writer_main(void *arg) {
    RtEtbeState *E = (RtEtbeState *)arg;
    RtState *st = E->st;
    bool live = rt_etbe_cu_live(st);
    if (live && st->cu.ctx && st->cu.cuCtxSetCurrent) (void)st->cu.cuCtxSetCurrent(st->cu.ctx);
    for (;;) {
        pthread_mutex_lock(&E->mu);
        while (!E->thread_stop && E->q_count == 0) {
            pthread_cond_wait(&E->cv_work, &E->mu);
        }
        if (E->thread_stop && E->q_count == 0) {
            pthread_mutex_unlock(&E->mu);
            break;
        }
        int sidx = E->q_slots[E->q_head];
        E->q_head = (E->q_head + 1) & 1;
        E->q_count--;
        pthread_mutex_unlock(&E->mu);

        RtEtbeDeltaSlot *ds = &E->dslots[sidx];
        double t0 = rt_etbe_now_ms();
        bool ok = true;
        char err[192];
        err[0] = '\0';
        /* Wait for the async D2H event off the main training thread. */
        if (live && ds->ev_d2h && st->cu.cuEventSynchronize) {
            CUresult cr = st->cu.cuEventSynchronize(ds->ev_d2h);
            if (cr != CUDA_SUCCESS) {
                ok = false;
                snprintf(err, sizeof(err), "delta D2H event sync failed (%d)", (int)cr);
            }
        } else {
            ok = false;
            snprintf(err, sizeof(err), "delta D2H completion event unavailable");
        }
        if (ok) ok = rt_etbe_write_slot(ds, err, sizeof(err));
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

/* Destroys the delta engine's CUDA objects (copy stream, events) while st's context is still live. */
static void rt_etbe_dckpt_release_cuda(RtState *st, RtEtbeState *E) {
    bool cu_ok = rt_etbe_cu_live(st) && !st->poisoned && !st->cu.is_capturing && !st->cu.capture_stuck;
    for (int s = 0; s < 2; ++s) {
        if (E->dslots[s].ev_d2h && cu_ok && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(E->dslots[s].ev_d2h);
        E->dslots[s].ev_d2h = NULL;
        E->dslots[s].ev_pending = false;
    }
    if (E->ev_compute && cu_ok && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(E->ev_compute);
    E->ev_compute = NULL;
    if (E->copy_stream && cu_ok && st->cu.cuStreamDestroy_v2) (void)st->cu.cuStreamDestroy_v2(E->copy_stream);
    E->copy_stream = NULL;
}

/* Creates the copy stream and the completion events of a live CUDA context (all or nothing). */
static bool rt_etbe_dckpt_init_cuda(RtState *st, RtEtbeState *E, char *errcode, char *errbuf, size_t errsz) {
    if (!st->cu.dl_handle || !st->cu.cuStreamCreate || !st->cu.cuEventCreate || !st->cu.cuEventRecord ||
        !st->cu.cuStreamWaitEvent || !st->cu.cuEventSynchronize) {
        strcpy(errcode, "ERR_UNSUPPORTED");
        snprintf(errbuf, errsz, "ETBE_DELTA_CKPT_INIT: CUDA stream/event entry points unavailable");
        return false;
    }
    void *sym_a = dlsym(st->cu.dl_handle, "cuMemHostAlloc");
    void *sym_f = dlsym(st->cu.dl_handle, "cuMemFreeHost");
    memcpy(&E->cuMemHostAlloc, &sym_a, sizeof(sym_a));
    memcpy(&E->cuMemFreeHost, &sym_f, sizeof(sym_f));
    if (st->cu.cuStreamCreate(&E->copy_stream, 1u) != CUDA_SUCCESS || /* CU_STREAM_NON_BLOCKING */
        st->cu.cuEventCreate(&E->ev_compute, 2u) != CUDA_SUCCESS ||   /* CU_EVENT_DISABLE_TIMING */
        /* CU_EVENT_BLOCKING_SYNC | CU_EVENT_DISABLE_TIMING: the background writer sleeps in cuEventSynchronize
         * instead of spin-polling the driver next to the training thread's launches. */
        st->cu.cuEventCreate(&E->dslots[0].ev_d2h, 3u) != CUDA_SUCCESS ||
        st->cu.cuEventCreate(&E->dslots[1].ev_d2h, 3u) != CUDA_SUCCESS) {
        rt_etbe_dckpt_release_cuda(st, E);
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "ETBE_DELTA_CKPT_INIT: copy stream/event creation failed");
        return false;
    }
    return true;
}

/* Frees one slot's pinned staging buffer (a CUDA-pinned buffer only while its context is still live). */
static void rt_etbe_free_pinned(RtState *st, RtEtbeState *E, RtEtbeDeltaSlot *ds) {
    if (ds->pinned_buf) {
        bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
        if (!ds->pinned_is_cu) free(ds->pinned_buf);
        else if (rt_etbe_cu_live(st) && !st->poisoned && !cap_blocked && E->cuMemFreeHost)
            (void)E->cuMemFreeHost(ds->pinned_buf);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle(ds->pinned_buf);
    }
    ds->pinned_buf = NULL;
    ds->pinned_cap = 0;
    ds->pinned_is_cu = false;
}

static bool rt_etbe_dckpt_ensure(RtState *st, size_t pinned_bytes, char *errcode, char *errbuf, size_t errsz) {
    if (pinned_bytes == 0 || pinned_bytes > RT_ETBE_MAX_PINNED) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "ETBE_DELTA_CKPT_INIT: invalid pinned_bytes (%zu)", pinned_bytes);
        return false;
    }
    if (st->cu.is_capturing) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "ETBE_DELTA_CKPT_INIT is not allowed during CUDA Graph capture");
        return false;
    }
    RtEtbeState *E = rt_etbe_state(st, true);
    if (E == NULL) {
        strcpy(errcode, "ERR_OOM");
        snprintf(errbuf, errsz, "ETBE state allocation failed");
        return false;
    }
    if (!E->mu_init) {
        pthread_mutex_init(&E->mu, NULL);
        pthread_cond_init(&E->cv_work, NULL);
        pthread_cond_init(&E->cv_done, NULL);
        E->q_head = 0;
        E->q_count = 0;
        E->mu_init = true;
    }
    if (!E->dckpt_init) {
        if (rt_etbe_cu_live(st) && !rt_etbe_dckpt_init_cuda(st, E, errcode, errbuf, errsz)) return false;
        E->dckpt_init = true;
    }
    /* Wait for in-flight writers before resizing pinned buffers */
    pthread_mutex_lock(&E->mu);
    while (E->slot_busy[0] || E->slot_busy[1]) {
        pthread_cond_wait(&E->cv_done, &E->mu);
    }
    pthread_mutex_unlock(&E->mu);

    for (int s = 0; s < 2; ++s) {
        RtEtbeDeltaSlot *ds = &E->dslots[s];
        if (ds->pinned_buf && ds->pinned_cap >= pinned_bytes) continue;
        rt_etbe_free_pinned(st, E, ds);
        void *p = NULL;
        bool is_cu = false;
        if (E->cuMemHostAlloc && rt_etbe_cu_live(st) && E->cuMemHostAlloc(&p, pinned_bytes, 0u) == CUDA_SUCCESS && p) {
            is_cu = true;
        } else {
            p = malloc(pinned_bytes);
        }
        if (!p) {
            strcpy(errcode, "ERR_OOM");
            snprintf(errbuf, errsz, "ETBE_DELTA_CKPT_INIT: failed allocating %zu bytes", pinned_bytes);
            return false;
        }
        ds->pinned_buf = (uint8_t *)p;
        ds->pinned_cap = pinned_bytes;
        ds->pinned_is_cu = is_cu;
    }

    if (!E->thread_started) {
        E->thread_stop = false;
        if (pthread_create(&E->writer_tid, NULL, rt_etbe_delta_writer_main, E) != 0) {
            strcpy(errcode, "ERR_IO");
            snprintf(errbuf, errsz, "ETBE_DELTA_CKPT_INIT: failed spawning writer thread");
            return false;
        }
        E->thread_started = true;
    }
    return true;
}

/* Smallest pinned capacity of the two snapshot slots (a failed resize can leave them uneven). */
static size_t rt_etbe_pinned_cap(const RtEtbeState *E) {
    size_t a = E->dslots[0].pinned_buf ? E->dslots[0].pinned_cap : 0u;
    size_t b = E->dslots[1].pinned_buf ? E->dslots[1].pinned_cap : 0u;
    return a < b ? a : b;
}

/* Tears down only st's own ETBE state: joins its writer after draining queued snapshots, then frees its
 * pinned buffers, events, stream, scratch, gather buffer and module. Other in-process contexts keep theirs. */
static void rt_etbe_shutdown(RtState *st) {
    RtEtbeState *E = st ? (RtEtbeState *)st->etbe_state : NULL;
    if (E == NULL) return;
    if (E->thread_started) {
        pthread_mutex_lock(&E->mu);
        while (E->slot_busy[0] || E->slot_busy[1] || E->q_count > 0) {
            pthread_cond_wait(&E->cv_done, &E->mu);
        }
        E->thread_stop = true;
        pthread_cond_broadcast(&E->cv_work);
        pthread_mutex_unlock(&E->mu);
        pthread_join(E->writer_tid, NULL);
        E->thread_started = false;
    }
    for (int s = 0; s < 2; ++s) rt_etbe_free_pinned(st, E, &E->dslots[s]);
    rt_etbe_dckpt_release_cuda(st, E);
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    if (rt_etbe_cu_live(st) && !st->poisoned && !cap_blocked) {
        if (E->scratch_ptr && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(E->scratch_ptr);
        if (E->gather_ptr && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(E->gather_ptr);
        if (E->mod && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(E->mod);
    } else if (cap_blocked && E->mod) {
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

/* Helper: log2 of power-of-two warp group size (returns -1 if unsupported). */
static int rt_etbe_warp_lg(RtDtype dt, uint32_t D) {
    if (dt == DT_BF16) {
        if (D == 32u) return 2;
        if (D == 64u) return 3;
        if (D == 128u) return 4;
        if (D == 256u) return 5;
        return -1;
    }
    if (dt == DT_F32) {
        if (D == 16u) return 2;
        if (D == 32u) return 3;
        if (D == 64u) return 4;
        if (D == 128u) return 5;
        return -1;
    }
    return -1;
}

/* -------------------------------------------------------------------------
 * RPC handlers: 1 = handled OK, -1 = handled ERROR (errcode/errbuf set)
 * ------------------------------------------------------------------------- */
#define RT_ETBE_FAIL(code, ...)                    \
    do {                                           \
        strcpy(errcode, (code));                   \
        snprintf(errbuf, errsz, __VA_ARGS__);      \
        return -1;                                 \
    } while (0)
#define RT_ETBE_ARGS RtState *st, char **toks, int ntoks, char *payload, size_t payload_sz, \
                     char *errcode, char *errbuf, size_t errsz

/* Parses a finite double token (strtod with full consumption). */
static bool rt_etbe_parse_f64(const char *tok, double *out) {
    char *ep = NULL;
    double v = strtod(tok, &ep);
    if (!ep || ep == tok || *ep != '\0' || !isfinite(v)) return false;
    *out = v;
    return true;
}

/* ETBE_PREPARE [scratch_bytes] */
static int rt_etbe_h_prepare(RT_ETBE_ARGS) {
    uint64_t sb = 0;
    if (ntoks > 4 || (ntoks == 4 && !rt_parse_u64(toks[3], &sb)))
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_PREPARE expects optional [scratch_bytes]");
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    if (!E) return -1;
    if (sb > (uint64_t)SIZE_MAX / 2u) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_PREPARE: scratch_bytes too large");
    if (sb > 0 && !rt_etbe_ensure_scratch(st, E, (size_t)sb, errcode, errbuf, errsz)) return -1;
    snprintf(payload, payload_sz, "%zu", E->scratch_cap);
    return 1;
}

/* ETBE_INIT_TABLES <tables_h> <global_row_off> <n_rows> <D> <seed> <scale> */
static int rt_etbe_h_init_tables(RT_ETBE_ARGS) {
    (void)payload;
    (void)payload_sz;
    uint64_t th = 0, grow_off = 0, n_rows = 0, seed = 0;
    int D = 0;
    double scale_d = 0.0;
    if (ntoks != 9 || !rt_parse_u64(toks[3], &th) || !rt_parse_u64(toks[4], &grow_off) ||
        !rt_parse_u64(toks[5], &n_rows) || !rt_parse_int(toks[6], &D) || D <= 0 ||
        !rt_parse_u64(toks[7], &seed))
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_INIT_TABLES expects <tables_h> <row_off> <n_rows> <D> <seed> <scale>");
    if (!rt_etbe_parse_f64(toks[8], &scale_d)) RT_ETBE_FAIL("ERR_PARSE", "ETBE_INIT_TABLES: bad scale");
    RtSlot *tw = rt_lookup_handle(st, th);
    if (!tw || !tw->is_cuda || (tw->dtype != DT_BF16 && tw->dtype != DT_F32))
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_INIT_TABLES: tables_h must be CUDA BF16 or F32");
    uint64_t need = 0;
    if (__builtin_mul_overflow(n_rows, (uint64_t)D, &need) || need > (uint64_t)tw->numel)
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_INIT_TABLES: n_rows*D exceeds slot");
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    if (!E) return -1;
    if (need == 0) return 1;
    uint32_t Du = (uint32_t)D;
    float scf = (float)scale_d;
    CUdeviceptr pt = tw->dev_ptr;
    void *params[6] = { &pt, &grow_off, &n_rows, &Du, &seed, &scf };
    uint64_t blks = (need + 255ULL) / 256ULL;
    if (blks > 65535ULL) blks = 65535ULL;
    CUfunction fn = (tw->dtype == DT_BF16) ? E->fn_init_bf16 : E->fn_init_f32;
    return rt_etbe_launch(st, fn, (unsigned)blks, 1u, 1u, 256u, params, "INIT_TABLES", errcode, errbuf, errsz) ? 1 : -1;
}

/* Shared TBE bag geometry check (FWD and BWD_UPDATE): every derived size is overflow-checked, the bag count
 * fits the kernels' 32-bit warp index and B*out_F fits the backward's packed 32-bit output-row field. */
static bool rt_etbe_bag_geom(int B, int T, int D, int outF, int outFoff, uint64_t *n_bags, uint64_t *out_need) {
    if (B <= 0 || T <= 0 || D <= 0 || outF <= 0 || outFoff < 0 || (int64_t)outFoff + (int64_t)T > (int64_t)outF)
        return false;
    *n_bags = (uint64_t)B * (uint64_t)T;
    if (*n_bags >= (uint64_t)INT32_MAX || (uint64_t)B * (uint64_t)outF > (uint64_t)UINT32_MAX) return false;
    return rt_etbe_mul3((uint64_t)B, (uint64_t)outF, (uint64_t)D, out_need);
}

/* ETBE_FWD <tables> <row_offs> <indices> <offsets> <psw_or_0> <out> <B> <T> <D> <out_F> <out_f_off> <mean> */
static int rt_etbe_h_fwd(RT_ETBE_ARGS) {
    (void)payload;
    (void)payload_sz;
    uint64_t th = 0, roh = 0, ih = 0, oh = 0, pswh = 0, outh = 0, n_bags = 0, out_need = 0;
    int B = 0, T = 0, D = 0, outF = 0, outFoff = 0, mean = 0;
    if (ntoks != 15 || !rt_parse_u64(toks[3], &th) || !rt_parse_u64(toks[4], &roh) ||
        !rt_parse_u64(toks[5], &ih) || !rt_parse_u64(toks[6], &oh) ||
        !rt_parse_u64(toks[7], &pswh) || !rt_parse_u64(toks[8], &outh) ||
        !rt_parse_int(toks[9], &B) || !rt_parse_int(toks[10], &T) || !rt_parse_int(toks[11], &D) ||
        !rt_parse_int(toks[12], &outF) || !rt_parse_int(toks[13], &outFoff) || !rt_parse_int(toks[14], &mean) ||
        (mean != 0 && mean != 1) || !rt_etbe_bag_geom(B, T, D, outF, outFoff, &n_bags, &out_need))
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_FWD bad args");
    RtSlot *tw = rt_lookup_handle(st, th);
    RtSlot *ro = rt_lookup_handle(st, roh);
    RtSlot *ix = rt_lookup_handle(st, ih);
    RtSlot *bo = rt_lookup_handle(st, oh);
    RtSlot *out = rt_lookup_handle(st, outh);
    RtSlot *psw = (pswh != 0) ? rt_lookup_handle(st, pswh) : NULL;
    if (!tw || !ro || !ix || !bo || !out || (pswh != 0 && !psw) ||
        !tw->is_cuda || !ro->is_cuda || !ix->is_cuda || !bo->is_cuda || !out->is_cuda ||
        (psw && (!psw->is_cuda || psw->dtype != DT_F32 || psw->numel < ix->numel)) ||
        tw->dtype != out->dtype || (tw->dtype != DT_BF16 && tw->dtype != DT_F32) ||
        ro->dtype != DT_I64 || ix->dtype != DT_I32 || bo->dtype != DT_I32)
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_FWD slot/dtype mismatch");
    int lg = rt_etbe_warp_lg(tw->dtype, (uint32_t)D);
    if (lg < 0 || (tw->dev_ptr & 15u) != 0 || (out->dev_ptr & 15u) != 0)
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_FWD requires warp-aligned D (BF16: 32/64/128/256; F32: 16/32/64/128)");
    uint64_t total_rows = (uint64_t)tw->numel / (uint64_t)D;
    if ((uint64_t)ro->numel < (uint64_t)T || (uint64_t)bo->numel < n_bags + 1ULL ||
        (uint64_t)out->numel < out_need || total_rows >= (uint64_t)INT32_MAX ||
        (uint64_t)ix->numel > (uint64_t)INT32_MAX)
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_FWD buffer bounds error");
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    if (!E) return -1;
    CUdeviceptr pt = tw->dev_ptr, pro = ro->dev_ptr, pix = ix->dev_ptr, pbo = bo->dev_ptr,
                ppsw = psw ? psw->dev_ptr : (CUdeviceptr)0, pout = out->dev_ptr;
    uint32_t Bu = (uint32_t)B, Tu = (uint32_t)T, Du = (uint32_t)D, oFu = (uint32_t)outF,
             oFoffu = (uint32_t)outFoff, mu = (uint32_t)mean, nnzu = (uint32_t)ix->numel, lgu = (uint32_t)lg;
    void *params[15] = { &pt, &pro, &pix, &pbo, &ppsw, &pout, &Bu, &Tu, &Du, &oFu, &oFoffu,
                         &mu, &total_rows, &nnzu, &lgu };
    uint64_t gpb = 256ULL >> lg;
    uint64_t gx = (n_bags + gpb - 1ULL) / gpb;
    CUfunction fn = (tw->dtype == DT_BF16) ? E->fn_fwd_bf16 : E->fn_fwd_f32;
    return rt_etbe_launch(st, fn, (unsigned)gx, 1u, 1u, 256u, params, "FWD", errcode, errbuf, errsz) ? 1 : -1;
}

/* Runs the sort-grouped backward pipeline (pair emission, LSD radix sort, run detection, fused update). */
static int rt_etbe_bwd_launch(RtState *st, RtEtbeState *E, RtSlot *tw, RtSlot *acc, RtSlot *ro, RtSlot *ix,
                              RtSlot *bo, RtSlot *psw, RtSlot *dout, RtSlot *drows, RtSlot *dcnt,
                              const uint32_t geo[7], uint64_t total_rows, const float hyp[3],
                              char *errcode, char *errbuf, size_t errsz) {
    uint64_t nnz = (uint64_t)ix->numel;
    uint64_t n_bags = (uint64_t)geo[0] * (uint64_t)geo[1];
    uint32_t bits = 0;
    while (bits < 31u && ((uint64_t)1ULL << bits) <= total_rows) bits++;
    uint32_t passes = (bits + 7u) / 8u;
    if (passes == 0) passes = 1u;
    uint32_t ntiles = (uint32_t)((nnz + 2047ULL) / 2048ULL);
    size_t off_kb = rt_etbe_up256((size_t)nnz * 4u);
    size_t off_va = off_kb + rt_etbe_up256((size_t)nnz * 4u);
    size_t off_vb = off_va + rt_etbe_up256((size_t)nnz * 8u);
    size_t off_rs = off_vb + rt_etbe_up256((size_t)nnz * 8u);
    size_t off_hi = off_rs + rt_etbe_up256((size_t)nnz * 4u);
    size_t off_cn = off_hi + rt_etbe_up256((size_t)ntiles * 256u * 4u);
    if (!rt_etbe_ensure_scratch(st, E, off_cn + 256u, errcode, errbuf, errsz)) return -1;
    CUdeviceptr base = E->scratch_ptr;
    CUdeviceptr kin = base, kout = base + off_kb, vin = base + off_va, vout = base + off_vb;
    CUdeviceptr rstarts = base + off_rs, hist = base + off_hi;
    CUdeviceptr p_nruns = dcnt ? dcnt->dev_ptr : (base + off_cn);
    CUdeviceptr p_drows = drows ? drows->dev_ptr : (CUdeviceptr)0;
    /* Fill kin with the 0xFFFFFFFF skip sentinel (invalid slots sort last), zero vin, and zero n_runs */
    if (st->cu.cuMemsetD32Async(kin, 0xFFFFFFFFu, (size_t)nnz, st->cu.stream) != CUDA_SUCCESS ||
        st->cu.cuMemsetD32Async(vin, 0u, (size_t)nnz * 2u, st->cu.stream) != CUDA_SUCCESS ||
        st->cu.cuMemsetD32Async(p_nruns, 0u, 1u, st->cu.stream) != CUDA_SUCCESS)
        RT_ETBE_FAIL("ERR_CUDA", "ETBE_BWD_UPDATE memset failed");
    CUdeviceptr pro = ro->dev_ptr, pix = ix->dev_ptr, pbo = bo->dev_ptr, ppsw = psw ? psw->dev_ptr : (CUdeviceptr)0;
    uint32_t Bu = geo[0], Tu = geo[1], oFu = geo[3], oFoffu = geo[4], mu = geo[5], nnzu = (uint32_t)nnz;
    void *pe[13] = { &pro, &pix, &pbo, &ppsw, &kin, &vin, &Bu, &Tu, &oFu, &oFoffu, &mu, &total_rows, &nnzu };
    unsigned gb = (unsigned)((n_bags + 7ULL) / 8ULL);
    if (!rt_etbe_launch(st, E->fn_emit_pairs, gb, 1u, 1u, 256u, pe, "emit_pairs", errcode, errbuf, errsz)) return -1;
    for (uint32_t p = 0; p < passes; ++p) {
        uint32_t shift = p * 8u;
        void *ph[4] = { &kin, &hist, &nnzu, &shift };
        void *ps[2] = { &hist, &ntiles };
        void *pc[7] = { &kin, &vin, &kout, &vout, &hist, &nnzu, &shift };
        if (!rt_etbe_launch(st, E->fn_rs_hist, ntiles, 1u, 1u, 256u, ph, "rs_hist", errcode, errbuf, errsz) ||
            !rt_etbe_launch(st, E->fn_rs_scan, 1u, 1u, 1u, 256u, ps, "rs_scan", errcode, errbuf, errsz) ||
            !rt_etbe_launch(st, E->fn_rs_scatter, ntiles, 1u, 1u, 256u, pc, "rs_scatter", errcode, errbuf, errsz))
            return -1;
        CUdeviceptr tk = kin, tv = vin;
        kin = kout; vin = vout; kout = tk; vout = tv;
    }
    uint32_t tr32 = (uint32_t)total_rows;
    void *pf[6] = { &kin, &rstarts, &p_drows, &p_nruns, &nnzu, &tr32 };
    unsigned gfr = (unsigned)((nnz + 255ULL) / 256ULL);
    if (!rt_etbe_launch(st, E->fn_find_runs, gfr, 1u, 1u, 256u, pf, "find_runs", errcode, errbuf, errsz)) return -1;
    CUdeviceptr pt = tw->dev_ptr, pacc = acc->dev_ptr, pdout = dout->dev_ptr;
    uint32_t Du = geo[2], optu = geo[6], lgu = (uint32_t)rt_etbe_warp_lg(tw->dtype, geo[2]);
    float lrf = hyp[0], epsf = hyp[1], wdf = hyp[2];
    void *pu[14] = { &pt, &pacc, &kin, &vin, &rstarts, &p_nruns, &pdout, &nnzu, &Du, &optu, &lrf, &epsf, &wdf, &lgu };
    uint64_t max_runs = (nnz < total_rows) ? nnz : total_rows;
    uint64_t gpb = 128ULL >> lgu;
    uint64_t ctas = (max_runs + gpb - 1ULL) / gpb;
    if (ctas > 8192ULL) ctas = 8192ULL;
    if (ctas == 0) ctas = 1ULL;
    CUfunction fnu = (tw->dtype == DT_BF16) ? E->fn_upd_bf16 : E->fn_upd_f32;
    return rt_etbe_launch(st, fnu, (unsigned)ctas, 1u, 1u, 128u, pu, "bwd_update", errcode, errbuf, errsz) ? 1 : -1;
}

/* ETBE_BWD_UPDATE <tables> <row_acc> <row_offs> <indices> <offsets> <psw_or_0> <dout>
 *                 <dirty_rows_or_0> <dirty_cnt_or_0> <B> <T> <D> <out_F> <out_f_off>
 *                 <mean> <opt_mode> <lr> <eps> <wd> */
static int rt_etbe_h_bwd_update(RT_ETBE_ARGS) {
    (void)payload;
    (void)payload_sz;
    uint64_t th = 0, acch = 0, roh = 0, ih = 0, oh = 0, pswh = 0, dh = 0, drh = 0, dch = 0, n_bags = 0, out_need = 0;
    int B = 0, T = 0, D = 0, outF = 0, outFoff = 0, mean = 0, opt_mode = 0;
    double lr_d = 0.0, eps_d = 0.0, wd_d = 0.0;
    if (ntoks != 22 || !rt_parse_u64(toks[3], &th) || !rt_parse_u64(toks[4], &acch) ||
        !rt_parse_u64(toks[5], &roh) || !rt_parse_u64(toks[6], &ih) || !rt_parse_u64(toks[7], &oh) ||
        !rt_parse_u64(toks[8], &pswh) || !rt_parse_u64(toks[9], &dh) ||
        !rt_parse_u64(toks[10], &drh) || !rt_parse_u64(toks[11], &dch) ||
        !rt_parse_int(toks[12], &B) || !rt_parse_int(toks[13], &T) || !rt_parse_int(toks[14], &D) ||
        !rt_parse_int(toks[15], &outF) || !rt_parse_int(toks[16], &outFoff) ||
        !rt_parse_int(toks[17], &mean) || !rt_parse_int(toks[18], &opt_mode) ||
        (mean != 0 && mean != 1) || (opt_mode != 0 && opt_mode != 1) ||
        !rt_etbe_bag_geom(B, T, D, outF, outFoff, &n_bags, &out_need))
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_BWD_UPDATE bad args");
    if (!rt_etbe_parse_f64(toks[19], &lr_d) || !rt_etbe_parse_f64(toks[20], &eps_d) ||
        !rt_etbe_parse_f64(toks[21], &wd_d) || lr_d < 0.0 || eps_d < 0.0)
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_BWD_UPDATE bad lr/eps/wd");
    RtSlot *tw = rt_lookup_handle(st, th);
    RtSlot *acc = rt_lookup_handle(st, acch);
    RtSlot *ro = rt_lookup_handle(st, roh);
    RtSlot *ix = rt_lookup_handle(st, ih);
    RtSlot *bo = rt_lookup_handle(st, oh);
    RtSlot *dout = rt_lookup_handle(st, dh);
    RtSlot *psw = (pswh != 0) ? rt_lookup_handle(st, pswh) : NULL;
    RtSlot *drows = (drh != 0) ? rt_lookup_handle(st, drh) : NULL;
    RtSlot *dcnt = (dch != 0) ? rt_lookup_handle(st, dch) : NULL;
    if (!tw || !acc || !ro || !ix || !bo || !dout ||
        (pswh != 0 && !psw) || (drh != 0 && !drows) || (dch != 0 && !dcnt) ||
        !tw->is_cuda || !acc->is_cuda || !ro->is_cuda || !ix->is_cuda || !bo->is_cuda || !dout->is_cuda ||
        (psw && (!psw->is_cuda || psw->dtype != DT_F32 || psw->numel < ix->numel)) ||
        (drows && (!drows->is_cuda || drows->dtype != DT_I32)) ||
        (dcnt && (!dcnt->is_cuda || dcnt->dtype != DT_I32 || dcnt->numel < 1)) ||
        tw->dtype != dout->dtype || (tw->dtype != DT_BF16 && tw->dtype != DT_F32) ||
        acc->dtype != DT_F32 || ro->dtype != DT_I64 || ix->dtype != DT_I32 || bo->dtype != DT_I32)
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_BWD_UPDATE slot/dtype mismatch");
    int lg = rt_etbe_warp_lg(tw->dtype, (uint32_t)D);
    if (lg < 0 || (tw->dev_ptr & 15u) != 0 || (dout->dev_ptr & 15u) != 0)
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_BWD_UPDATE requires warp-aligned D");
    uint64_t total_rows = (uint64_t)tw->numel / (uint64_t)D;
    uint64_t nnz = (uint64_t)ix->numel;
    if ((uint64_t)acc->numel < total_rows || (uint64_t)ro->numel < (uint64_t)T ||
        (uint64_t)bo->numel < n_bags + 1ULL || (uint64_t)dout->numel < out_need ||
        total_rows >= (uint64_t)INT32_MAX || nnz > (uint64_t)INT32_MAX ||
        (drows && (uint64_t)drows->numel < nnz))
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_BWD_UPDATE buffer bounds error");
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    if (!E) return -1;
    if (nnz == 0) {
        if (dcnt && st->cu.cuMemsetD32Async(dcnt->dev_ptr, 0u, 1u, st->cu.stream) != CUDA_SUCCESS)
            RT_ETBE_FAIL("ERR_CUDA", "ETBE_BWD_UPDATE memset failed");
        return 1;
    }
    const uint32_t geo[7] = { (uint32_t)B, (uint32_t)T, (uint32_t)D, (uint32_t)outF, (uint32_t)outFoff,
                              (uint32_t)mean, (uint32_t)opt_mode };
    const float hyp[3] = { (float)lr_d, (float)eps_d, (float)wd_d };
    return rt_etbe_bwd_launch(st, E, tw, acc, ro, ix, bo, psw, dout, drows, dcnt, geo, total_rows, hyp,
                              errcode, errbuf, errsz);
}

/* ETBE_ALLTOALLV <pg_id> <send_h> <recv_h> <wait_eid> <done_eid> <W>
 *                <send_cnts_csv> <send_offs_csv> <recv_cnts_csv> <recv_offs_csv> */
static int rt_etbe_h_alltoallv(RT_ETBE_ARGS) {
    (void)payload;
    (void)payload_sz;
    int pg_id = -1, wait_eid = 0, done_eid = 0, W = 0;
    uint64_t send_h = 0, recv_h = 0;
    if (ntoks != 13 || !rt_parse_int(toks[3], &pg_id) ||
        !rt_parse_u64(toks[4], &send_h) || !rt_parse_u64(toks[5], &recv_h) ||
        !rt_parse_int(toks[6], &wait_eid) || !rt_parse_int(toks[7], &done_eid) ||
        !rt_parse_int(toks[8], &W) || W < 1 || W > RT_ETBE_MAX_WORLD)
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_ALLTOALLV bad args");
    if (st->cu.is_capturing) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_ALLTOALLV is not allowed during CUDA Graph capture");
    uint64_t scnt[RT_ETBE_MAX_WORLD], soff[RT_ETBE_MAX_WORLD], rcnt[RT_ETBE_MAX_WORLD], roff[RT_ETBE_MAX_WORLD];
    if (rt_etbe_parse_u64_csv(toks[9], W, scnt) < 0 || rt_etbe_parse_u64_csv(toks[10], W, soff) < 0 ||
        rt_etbe_parse_u64_csv(toks[11], W, rcnt) < 0 || rt_etbe_parse_u64_csv(toks[12], W, roff) < 0)
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_ALLTOALLV bad count/offset CSV");
    if (!rt_etbe_cu_live(st)) RT_ETBE_FAIL("ERR_UNSUPPORTED", "ETBE requires live CUDA runtime");
    RtCudaStreamsState *ss = rt_streams_ensure(st, errcode, errbuf, errsz);
    if (!ss) return -1;
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz); /* owner-checked (g_rt_reg_owner) */
    if (!pg) return -1;
    if (!pg->is_nccl || !pg->nccl_comm || !g_nccl.loaded || pg->world_size != W)
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_ALLTOALLV requires active nccl pg matching W");
    rt_nccl_p2p_resolve(st);
    if (!g_nccl_p2p.ncclGroupStart || !g_nccl_p2p.ncclGroupEnd || !g_nccl_p2p.ncclSend || !g_nccl_p2p.ncclRecv)
        RT_ETBE_FAIL("ERR_UNSUPPORTED", "ETBE_ALLTOALLV requires NCCL P2P symbols");
    if (!rt_streams_check_event_opt(ss, wait_eid, "wait", errcode, errbuf, errsz) ||
        !rt_streams_check_event_opt(ss, done_eid, "done", errcode, errbuf, errsz)) return -1;
    RtSlot *in = rt_lookup_handle(st, send_h);
    RtSlot *out = rt_lookup_handle(st, recv_h);
    if (!in || !out || !in->is_cuda || !out->is_cuda || in == out || in->dtype != out->dtype)
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_ALLTOALLV requires distinct matching CUDA slots");
    ncclDataType_t ndt = ncclFloat32;
    if (!rt_dtype_to_nccl(in->dtype, &ndt)) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_ALLTOALLV unsupported dtype");
    size_t esz = rt_dtype_size(in->dtype);
    for (int p = 0; p < W; ++p) {
        uint64_t se = 0, re = 0;
        if (__builtin_add_overflow(soff[p], scnt[p], &se) || se > (uint64_t)in->numel ||
            __builtin_add_overflow(roff[p], rcnt[p], &re) || re > (uint64_t)out->numel)
            RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_ALLTOALLV slice out of bounds at peer %d", p);
    }
    int r = pg->rank;
    /* Validate the self slice before any lane state changes: a mismatch must not leave the lane marked. */
    if (r < 0 || r >= W || scnt[r] != rcnt[r])
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_ALLTOALLV self send/recv count mismatch");
    if (!rt_fx_audit_prepare(st, pg, errcode, errbuf, errsz)) return -1;
    if (!rt_streams_ensure_lane(st, ss, pg_id, errcode, errbuf, errsz)) return -1;
    RtCommLane *L = &ss->lanes[pg_id];
    if (!rt_streams_wait_event_on(st, ss, L->stream, wait_eid, errcode, errbuf, errsz)) return -1;
    ss->comm_seq++;
    L->seq++;
    rt_streams_lane_mark(st, ss, pg_id);
    CUstream cstream = L->stream;
    if (scnt[r] > 0) {
        CUdeviceptr d = out->dev_ptr + (CUdeviceptr)(roff[r] * (uint64_t)esz);
        CUdeviceptr s = in->dev_ptr + (CUdeviceptr)(soff[r] * (uint64_t)esz);
        if (st->cu.cuMemcpyDtoDAsync_v2(d, s, (size_t)scnt[r] * esz, cstream) != CUDA_SUCCESS)
            RT_ETBE_FAIL("ERR_CUDA", "ETBE_ALLTOALLV self copy failed");
    }
    if (W > 1) {
        const uint8_t *sb = (const uint8_t *)(uintptr_t)in->dev_ptr;
        uint8_t *rb = (uint8_t *)(uintptr_t)out->dev_ptr;
        bool ok = (g_nccl_p2p.ncclGroupStart() == ncclSuccess);
        if (ok) {
            for (int k = 1; k < W; ++k) {
                int to = (r + k) % W;
                int from = (r - k + W) % W;
                if (scnt[to] > 0 && g_nccl_p2p.ncclSend((const void *)(sb + soff[to] * (uint64_t)esz), (size_t)scnt[to],
                                                        ndt, to, pg->nccl_comm, cstream) != ncclSuccess)
                    ok = false;
                if (rcnt[from] > 0 && g_nccl_p2p.ncclRecv((void *)(rb + roff[from] * (uint64_t)esz), (size_t)rcnt[from],
                                                          ndt, from, pg->nccl_comm, cstream) != ncclSuccess)
                    ok = false;
            }
            if (g_nccl_p2p.ncclGroupEnd() != ncclSuccess) ok = false;
        }
        if (!ok) {
            rt_nccl_abort_comm(pg);
            RT_ETBE_FAIL(st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL",
                         "ETBE_ALLTOALLV grouped ncclSend/ncclRecv failed");
        }
    }
    rt_streams_note_group_op(st, ss, pg_id);
    return rt_streams_record_done_on_lane(st, ss, pg_id, done_eid, errcode, errbuf, errsz) ? 1 : -1;
}

/* Host mirror of the device EtbeVarMap kernel parameter (passed by value, so every launch and every
 * captured graph node carries exactly the metadata its bounds were validated against). */
typedef struct {
    uint32_t t_cnts[RT_ETBE_MAX_WORLD];
    uint32_t t_offs[RT_ETBE_MAX_WORLD];
    uint64_t peer_offs[RT_ETBE_MAX_WORLD];
} RtEtbeVarMap;
_Static_assert(sizeof(RtEtbeVarMap) == 256, "RtEtbeVarMap must match the 256-byte device EtbeVarMap");

/* Validates every peer slice of a variable shard map against both buffers (overflow-checked). */
static bool rt_etbe_varmap_ok(const RtEtbeVarMap *vm, int W, uint64_t Bloc, uint64_t D, uint64_t Ftot,
                              uint64_t foff, uint64_t peer_cap, bool vec_bf16, uint32_t *max_tp) {
    *max_tp = 0;
    for (int p = 0; p < W; ++p) {
        uint64_t per = 0, pe = 0;
        if (vm->t_cnts[p] > *max_tp) *max_tp = vm->t_cnts[p];
        if (foff + (uint64_t)vm->t_offs[p] + (uint64_t)vm->t_cnts[p] > Ftot) return false;
        if (!rt_etbe_mul3(Bloc, (uint64_t)vm->t_cnts[p], D, &per) ||
            __builtin_add_overflow(vm->peer_offs[p], per, &pe) || pe > peer_cap)
            return false;
        /* The 128-bit BF16 path loads/stores 8 elements at peer_off + b*n_elem + 8k: keep it 16-byte aligned. */
        if (vec_bf16 && (vm->peer_offs[p] & 7u) != 0) return false;
    }
    return true;
}

/* ETBE_SHARD_UNPACK_VAR <recv_h> <all_f_h> <B_loc> <D> <F_tot> <f_off> <W> <tcnt_csv> <toff_csv> <poff_csv>
 * ETBE_SHARD_PACK_VAR   <all_f_h> <send_h> <B_loc> <D> <F_tot> <f_off> <W> <tcnt_csv> <toff_csv> <poff_csv> <scale> */
static int rt_etbe_h_shard_var(RT_ETBE_ARGS, bool is_pack) {
    (void)payload;
    (void)payload_sz;
    const char *verb = is_pack ? "ETBE_SHARD_PACK_VAR" : "ETBE_SHARD_UNPACK_VAR";
    uint64_t src_h = 0, dst_h = 0, full_need = 0;
    int Bloc = 0, D = 0, Ftot = 0, foff = 0, W = 0;
    if (ntoks != (is_pack ? 14 : 13) || !rt_parse_u64(toks[3], &src_h) || !rt_parse_u64(toks[4], &dst_h) ||
        !rt_parse_int(toks[5], &Bloc) || !rt_parse_int(toks[6], &D) ||
        !rt_parse_int(toks[7], &Ftot) || !rt_parse_int(toks[8], &foff) ||
        !rt_parse_int(toks[9], &W) || Bloc <= 0 || Bloc > 65535 || D <= 0 || Ftot <= 0 || foff < 0 ||
        W < 1 || W > RT_ETBE_MAX_WORLD)
        RT_ETBE_FAIL("ERR_PARSE", "%s bad args", verb);
    double sd = 1.0;
    if (is_pack && !rt_etbe_parse_f64(toks[13], &sd)) RT_ETBE_FAIL("ERR_PARSE", "ETBE_SHARD_PACK_VAR bad scale");
    float scale = (float)sd;
    RtEtbeVarMap vm;
    memset(&vm, 0, sizeof(vm));
    if (rt_etbe_parse_u32_csv(toks[10], W, vm.t_cnts) < 0 || rt_etbe_parse_u32_csv(toks[11], W, vm.t_offs) < 0 ||
        rt_etbe_parse_u64_csv(toks[12], W, vm.peer_offs) < 0)
        RT_ETBE_FAIL("ERR_PARSE", "%s bad CSV metadata", verb);
    RtSlot *src = rt_lookup_handle(st, src_h);
    RtSlot *dst = rt_lookup_handle(st, dst_h);
    if (!src || !dst || !src->is_cuda || !dst->is_cuda || src == dst ||
        src->dtype != dst->dtype || (src->dtype != DT_BF16 && src->dtype != DT_F32))
        RT_ETBE_FAIL("ERR_INVALID_ARG", "%s requires distinct matching CUDA BF16/F32 slots", verb);
    bool is_bf = (src->dtype == DT_BF16);
    bool vec_bf16 = is_bf && (D & 7) == 0;
    if (vec_bf16 && ((src->dev_ptr & 15u) != 0 || (dst->dev_ptr & 15u) != 0))
        RT_ETBE_FAIL("ERR_INVALID_ARG", "%s requires 16-byte aligned buffers for D %% 8 == 0 BF16", verb);
    RtSlot *peer = is_pack ? dst : src;
    RtSlot *full = is_pack ? src : dst;
    uint32_t max_tp = 0;
    if (!rt_etbe_mul3((uint64_t)Bloc, (uint64_t)Ftot, (uint64_t)D, &full_need) || (uint64_t)full->numel < full_need)
        RT_ETBE_FAIL("ERR_INVALID_ARG", "%s full buffer too small", verb);
    if (!rt_etbe_varmap_ok(&vm, W, (uint64_t)Bloc, (uint64_t)D, (uint64_t)Ftot, (uint64_t)foff,
                           (uint64_t)peer->numel, vec_bf16, &max_tp))
        RT_ETBE_FAIL("ERR_INVALID_ARG", "%s peer/feature bounds exceeded or misaligned", verb);
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    if (!E) return -1;
    if (max_tp == 0) return 1;
    uint64_t work = (uint64_t)max_tp * (uint64_t)D;
    if (vec_bf16) work >>= 3;
    uint64_t gx64 = (work + 255ULL) / 256ULL;
    if (gx64 == 0) gx64 = 1;
    if (gx64 > (uint64_t)INT32_MAX) RT_ETBE_FAIL("ERR_INVALID_ARG", "%s grid too large", verb);
    CUdeviceptr psrc = src->dev_ptr, pdst = dst->dev_ptr;
    uint32_t Bu = (uint32_t)Bloc, Du = (uint32_t)D, Fu = (uint32_t)Ftot, fou = (uint32_t)foff;
    void *params[8] = { &psrc, &pdst, &vm, &Bu, &Du, &Fu, &fou, &scale };
    CUfunction fn = is_pack ? (is_bf ? E->fn_pack_bf16 : E->fn_pack_f32) : (is_bf ? E->fn_unpack_bf16 : E->fn_unpack_f32);
    return rt_etbe_launch(st, fn, (unsigned)gx64, (unsigned)Bloc, (unsigned)W, 256u, params,
                          is_pack ? "PACK_VAR" : "UNPACK_VAR", errcode, errbuf, errsz) ? 1 : -1;
}

/* ETBE_SCALE_INPLACE <buf_h> <scale> */
static int rt_etbe_h_scale(RT_ETBE_ARGS) {
    (void)payload;
    (void)payload_sz;
    uint64_t bh = 0;
    double sd = 0.0;
    if (ntoks != 5 || !rt_parse_u64(toks[3], &bh)) RT_ETBE_FAIL("ERR_PARSE", "ETBE_SCALE_INPLACE expects <buf_h> <scale>");
    if (!rt_etbe_parse_f64(toks[4], &sd)) RT_ETBE_FAIL("ERR_PARSE", "ETBE_SCALE_INPLACE bad scale");
    RtSlot *s = rt_lookup_handle(st, bh);
    if (!s || !s->is_cuda || (s->dtype != DT_F32 && s->dtype != DT_BF16))
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_SCALE_INPLACE requires CUDA F32 or BF16 slot");
    if (s->dtype == DT_BF16 && (s->dev_ptr & 15u) != 0)
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_SCALE_INPLACE BF16 requires a 16-byte aligned buffer");
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    if (!E) return -1;
    if (s->numel <= 0) return 1;
    CUdeviceptr pb = s->dev_ptr;
    uint64_t n = (uint64_t)s->numel;
    float scf = (float)sd;
    void *params[3] = { &pb, &n, &scf };
    uint64_t gx = (n + 255ULL) / 256ULL;
    if (gx > 65535ULL) gx = 65535ULL;
    CUfunction fn = (s->dtype == DT_BF16) ? E->fn_scale_bf16 : E->fn_scale_f32;
    return rt_etbe_launch(st, fn, (unsigned)gx, 1u, 1u, 256u, params, "SCALE_INPLACE", errcode, errbuf, errsz) ? 1 : -1;
}

/* ETBE_LN_RES_FWD <x> <res_or_0> <gamma> <beta> <x_sum_or_0> <y_out> <mean> <rstd> <rows> <D> <eps> */
static int rt_etbe_h_ln_fwd(RT_ETBE_ARGS) {
    (void)payload;
    (void)payload_sz;
    uint64_t xh = 0, rh = 0, gh = 0, bh = 0, xsh = 0, yh = 0, mh = 0, rsh = 0;
    int rows = 0, D = 0;
    double eps_d = 0.0;
    if (ntoks != 14 || !rt_parse_u64(toks[3], &xh) || !rt_parse_u64(toks[4], &rh) ||
        !rt_parse_u64(toks[5], &gh) || !rt_parse_u64(toks[6], &bh) ||
        !rt_parse_u64(toks[7], &xsh) || !rt_parse_u64(toks[8], &yh) ||
        !rt_parse_u64(toks[9], &mh) || !rt_parse_u64(toks[10], &rsh) ||
        !rt_parse_int(toks[11], &rows) || !rt_parse_int(toks[12], &D) || rows <= 0 || D <= 0)
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_LN_RES_FWD bad args");
    if (!rt_etbe_parse_f64(toks[13], &eps_d) || eps_d <= 0.0) RT_ETBE_FAIL("ERR_PARSE", "ETBE_LN_RES_FWD bad eps");
    RtSlot *xs = rt_lookup_handle(st, xh);
    RtSlot *rs = rh ? rt_lookup_handle(st, rh) : NULL;
    RtSlot *gs = rt_lookup_handle(st, gh);
    RtSlot *bs = rt_lookup_handle(st, bh);
    RtSlot *xss = xsh ? rt_lookup_handle(st, xsh) : NULL;
    RtSlot *ys = rt_lookup_handle(st, yh);
    RtSlot *ms = rt_lookup_handle(st, mh);
    RtSlot *rss = rt_lookup_handle(st, rsh);
    uint64_t ne = (uint64_t)rows * (uint64_t)D;
    if (!xs || !gs || !bs || !ys || !ms || !rss || (rh && !rs) || (xsh && !xss) ||
        !xs->is_cuda || !gs->is_cuda || !bs->is_cuda || !ys->is_cuda || !ms->is_cuda || !rss->is_cuda ||
        (rs && (!rs->is_cuda || rs->dtype != xs->dtype || (uint64_t)rs->numel < ne)) ||
        (xss && (!xss->is_cuda || xss->dtype != xs->dtype || (uint64_t)xss->numel < ne)) ||
        xs->dtype != ys->dtype || (xs->dtype != DT_BF16 && xs->dtype != DT_F32) ||
        gs->dtype != DT_F32 || bs->dtype != DT_F32 || ms->dtype != DT_F32 || rss->dtype != DT_F32 ||
        (uint64_t)xs->numel < ne || (uint64_t)ys->numel < ne ||
        gs->numel < D || bs->numel < D || ms->numel < rows || rss->numel < rows)
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_LN_RES_FWD slot/bounds mismatch");
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    if (!E) return -1;
    CUdeviceptr px = xs->dev_ptr, pr = rs ? rs->dev_ptr : 0, pg = gs->dev_ptr, pb = bs->dev_ptr,
                pxs = xss ? xss->dev_ptr : 0, py = ys->dev_ptr, pm = ms->dev_ptr, prs = rss->dev_ptr;
    uint32_t ru = (uint32_t)rows, Du = (uint32_t)D;
    float epsf = (float)eps_d;
    void *params[11] = { &px, &pr, &pg, &pb, &pxs, &py, &pm, &prs, &ru, &Du, &epsf };
    CUfunction fn = (xs->dtype == DT_BF16) ? E->fn_ln_fwd_bf16 : E->fn_ln_fwd_f32;
    return rt_etbe_launch(st, fn, (unsigned)rows, 1u, 1u, 256u, params, "LN_RES_FWD", errcode, errbuf, errsz) ? 1 : -1;
}

/* ETBE_LN_RES_BWD <dy> <x_sum> <gamma> <mean> <rstd> <dx_out> <dgamma_or_0> <dbeta_or_0> <rows> <D> */
static int rt_etbe_h_ln_bwd(RT_ETBE_ARGS) {
    (void)payload;
    (void)payload_sz;
    uint64_t dyh = 0, xsh = 0, gh = 0, mh = 0, rsh = 0, dxh = 0, dgh = 0, dbh = 0;
    int rows = 0, D = 0;
    if (ntoks != 13 || !rt_parse_u64(toks[3], &dyh) || !rt_parse_u64(toks[4], &xsh) ||
        !rt_parse_u64(toks[5], &gh) || !rt_parse_u64(toks[6], &mh) || !rt_parse_u64(toks[7], &rsh) ||
        !rt_parse_u64(toks[8], &dxh) || !rt_parse_u64(toks[9], &dgh) || !rt_parse_u64(toks[10], &dbh) ||
        !rt_parse_int(toks[11], &rows) || !rt_parse_int(toks[12], &D) || rows <= 0 || D <= 0)
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_LN_RES_BWD bad args");
    RtSlot *dys = rt_lookup_handle(st, dyh);
    RtSlot *xss = rt_lookup_handle(st, xsh);
    RtSlot *gs = rt_lookup_handle(st, gh);
    RtSlot *ms = rt_lookup_handle(st, mh);
    RtSlot *rss = rt_lookup_handle(st, rsh);
    RtSlot *dxs = rt_lookup_handle(st, dxh);
    RtSlot *dgs = dgh ? rt_lookup_handle(st, dgh) : NULL;
    RtSlot *dbs = dbh ? rt_lookup_handle(st, dbh) : NULL;
    uint64_t ne = (uint64_t)rows * (uint64_t)D;
    if (!dys || !xss || !gs || !ms || !rss || !dxs || (dgh && !dgs) || (dbh && !dbs) ||
        !dys->is_cuda || !xss->is_cuda || !gs->is_cuda || !ms->is_cuda || !rss->is_cuda || !dxs->is_cuda ||
        (dgs && (!dgs->is_cuda || dgs->dtype != DT_F32 || dgs->numel < D)) ||
        (dbs && (!dbs->is_cuda || dbs->dtype != DT_F32 || dbs->numel < D)) ||
        dys->dtype != xss->dtype || dys->dtype != dxs->dtype ||
        (dys->dtype != DT_BF16 && dys->dtype != DT_F32) ||
        gs->dtype != DT_F32 || ms->dtype != DT_F32 || rss->dtype != DT_F32 ||
        (uint64_t)dys->numel < ne || (uint64_t)xss->numel < ne || (uint64_t)dxs->numel < ne ||
        gs->numel < D || ms->numel < rows || rss->numel < rows)
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_LN_RES_BWD slot/bounds mismatch");
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    if (!E) return -1;
    if ((dgs && st->cu.cuMemsetD32Async(dgs->dev_ptr, 0u, (size_t)D, st->cu.stream) != CUDA_SUCCESS) ||
        (dbs && st->cu.cuMemsetD32Async(dbs->dev_ptr, 0u, (size_t)D, st->cu.stream) != CUDA_SUCCESS))
        RT_ETBE_FAIL("ERR_CUDA", "ETBE_LN_RES_BWD memset failed");
    CUdeviceptr pdy = dys->dev_ptr, pxs = xss->dev_ptr, pg = gs->dev_ptr, pm = ms->dev_ptr,
                prs = rss->dev_ptr, pdx = dxs->dev_ptr, pdg = dgs ? dgs->dev_ptr : 0, pdb = dbs ? dbs->dev_ptr : 0;
    uint32_t ru = (uint32_t)rows, Du = (uint32_t)D;
    void *params[10] = { &pdy, &pxs, &pg, &pm, &prs, &pdx, &pdg, &pdb, &ru, &Du };
    CUfunction fn = (dys->dtype == DT_BF16) ? E->fn_ln_bwd_bf16 : E->fn_ln_bwd_f32;
    return rt_etbe_launch(st, fn, (unsigned)rows, 1u, 1u, 256u, params, "LN_RES_BWD", errcode, errbuf, errsz) ? 1 : -1;
}

/* ETBE_DELTA_CKPT_INIT <pinned_bytes> */
static int rt_etbe_h_dckpt_init(RT_ETBE_ARGS) {
    uint64_t pb = 0;
    if (ntoks != 4 || !rt_parse_u64(toks[3], &pb)) RT_ETBE_FAIL("ERR_PARSE", "ETBE_DELTA_CKPT_INIT expects <pinned_bytes>");
    if (pb > RT_ETBE_MAX_PINNED) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_INIT: invalid pinned_bytes (%" PRIu64 ")", pb);
    if (!rt_etbe_dckpt_ensure(st, (size_t)pb, errcode, errbuf, errsz)) return -1;
    RtEtbeState *E = rt_etbe_state(st, false);
    if (rt_etbe_cu_live(st) && !rt_etbe_ensure_gather(st, E, (size_t)pb, errcode, errbuf, errsz)) return -1;
    snprintf(payload, payload_sz, "%zu %d", rt_etbe_pinned_cap(E), E->dslots[0].pinned_is_cu ? 1 : 0);
    return 1;
}

/* Snapshot geometry shared by the gather launch, the D2H copies and the pinned/gather sizing. */
typedef struct {
    size_t esz, off_rows, off_acc, off_w, off_dense, need_pin;
    size_t g_acc_sz, g_rows_sz, g_w_sz, w_bytes;
} RtEtbeSnapGeom;

/* Computes the snapshot layout with every product and sum overflow-checked (false on overflow). */
static bool rt_etbe_snap_geom(int max_dirty, int D, RtDtype dt, uint64_t dense_total, RtEtbeSnapGeom *g) {
    uint64_t wb = 0;
    g->esz = rt_dtype_size(dt);
    if (!rt_etbe_mul3((uint64_t)max_dirty, (uint64_t)D, (uint64_t)g->esz, &wb) || wb > RT_ETBE_MAX_PINNED) return false;
    g->w_bytes = (size_t)wb;
    g->off_rows = 16u;
    g->off_acc = g->off_rows + rt_etbe_up16((size_t)max_dirty * 4u);
    g->off_w = g->off_acc + rt_etbe_up16((size_t)max_dirty * 4u);
    g->off_dense = g->off_w + rt_etbe_up16(g->w_bytes);
    if (dense_total > RT_ETBE_MAX_PINNED) return false;
    g->need_pin = g->off_dense + (size_t)dense_total;
    g->g_acc_sz = rt_etbe_up256((size_t)max_dirty * 4u);
    g->g_rows_sz = rt_etbe_up256((size_t)max_dirty * 4u);
    g->g_w_sz = rt_etbe_up256(g->w_bytes);
    return g->need_pin <= RT_ETBE_MAX_PINNED;
}

/* Enqueues the D2H copies of one snapshot on the copy stream (ordered after compute) and records ev_d2h. */
static bool rt_etbe_snap_d2h(RtState *st, RtEtbeState *E, RtEtbeDeltaSlot *ds, const RtEtbeSnapGeom *g,
                             RtSlot *dcnt, int max_dirty, RtSlot **dense, int n_dense) {
    CUstream cs = E->copy_stream;
    if (st->cu.cuEventRecord(E->ev_compute, st->cu.stream) != CUDA_SUCCESS ||
        st->cu.cuStreamWaitEvent(cs, E->ev_compute, 0u) != CUDA_SUCCESS)
        return false;
    if (st->cu.cuMemcpyDtoHAsync_v2(ds->pinned_buf, dcnt->dev_ptr, 4u, cs) != CUDA_SUCCESS) return false;
    if (max_dirty > 0) {
        CUdeviceptr gb = E->gather_ptr;
        if (st->cu.cuMemcpyDtoHAsync_v2(ds->pinned_buf + g->off_rows, gb + g->g_acc_sz, (size_t)max_dirty * 4u, cs) != CUDA_SUCCESS ||
            st->cu.cuMemcpyDtoHAsync_v2(ds->pinned_buf + g->off_acc, gb, (size_t)max_dirty * 4u, cs) != CUDA_SUCCESS ||
            st->cu.cuMemcpyDtoHAsync_v2(ds->pinned_buf + g->off_w, gb + g->g_acc_sz + g->g_rows_sz, g->w_bytes, cs) != CUDA_SUCCESS)
            return false;
    }
    size_t doff = g->off_dense;
    for (int i = 0; i < n_dense; ++i) {
        if (dense[i]->nbytes == 0) continue;
        if (st->cu.cuMemcpyDtoHAsync_v2(ds->pinned_buf + doff, dense[i]->dev_ptr, dense[i]->nbytes, cs) != CUDA_SUCCESS)
            return false;
        doff += dense[i]->nbytes;
    }
    if (st->cu.cuEventRecord(ds->ev_d2h, cs) != CUDA_SUCCESS) return false;
    ds->ev_pending = max_dirty > 0;
    return true;
}

/* Launches the bounds-checked dirty-row gather into the shared GPU gather buffer, first ordering the compute
 * stream after every earlier snapshot's D2H that still reads that buffer (no write-after-read race). */
static bool rt_etbe_snap_gather(RtState *st, RtEtbeState *E, const RtEtbeSnapGeom *g, RtSlot *tw, RtSlot *acc,
                                RtSlot *drows, RtSlot *dcnt, int max_dirty, int D, char *errcode, char *errbuf,
                                size_t errsz) {
    for (int s = 0; s < 2; ++s) {
        if (!E->dslots[s].ev_pending) continue;
        if (st->cu.cuStreamWaitEvent(st->cu.stream, E->dslots[s].ev_d2h, 0u) != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "ETBE_DELTA_CKPT_SNAP gather ordering failed");
            return false;
        }
        E->dslots[s].ev_pending = false;
    }
    uint64_t rows_bound = (uint64_t)tw->numel / (uint64_t)D;
    if ((uint64_t)acc->numel < rows_bound) rows_bound = (uint64_t)acc->numel;
    CUdeviceptr pt = tw->dev_ptr, pacc = acc->dev_ptr, pdr = drows->dev_ptr, pdc = dcnt->dev_ptr;
    CUdeviceptr pacc_pack = E->gather_ptr, prow_pack = E->gather_ptr + g->g_acc_sz;
    CUdeviceptr pw_pack = E->gather_ptr + g->g_acc_sz + g->g_rows_sz;
    uint32_t mdu = (uint32_t)max_dirty, Du = (uint32_t)D;
    void *args[10] = { &pt, &pacc, &pdr, &pdc, &pw_pack, &pacc_pack, &prow_pack, &mdu, &Du, &rows_bound };
    CUfunction fg = (tw->dtype == DT_BF16) ? E->fn_gather_bf16 : E->fn_gather_f32;
    return rt_etbe_launch(st, fg, (unsigned)max_dirty, 1u, 1u, 256u, args, "gather_dirty", errcode, errbuf, errsz);
}

/* Reserves a snapshot slot, fills its header and enqueues it for the background writer. */
static int rt_etbe_snap_enqueue(RtState *st, RtEtbeState *E, RtPathRef *pref, const RtEtbeSnapGeom *g,
                                const uint64_t hdrv[4], RtSlot *tw, RtSlot *dcnt, int max_dirty, int D,
                                RtSlot **dense, int n_dense, uint64_t dense_total, double t0,
                                char *payload, size_t payload_sz, char *errcode, char *errbuf, size_t errsz) {
    int sidx = E->next_slot & 1;
    E->next_slot = 1 - sidx;
    pthread_mutex_lock(&E->mu);
    while (E->slot_busy[sidx]) pthread_cond_wait(&E->cv_done, &E->mu);
    E->slot_busy[sidx] = true;
    pthread_mutex_unlock(&E->mu);
    RtEtbeDeltaSlot *ds = &E->dslots[sidx];
    ds->pref = *pref;
    memset(&ds->hdr, 0, sizeof(ds->hdr));
    memcpy(ds->hdr.magic, RT_ETBE_DELTA_MAGIC, 8u);
    ds->hdr.version = RT_ETBE_DELTA_VER;
    ds->hdr.dtype = (uint32_t)tw->dtype;
    ds->hdr.step = hdrv[0];
    ds->hdr.rank = (uint32_t)hdrv[1];
    ds->hdr.world_size = (uint32_t)hdrv[2];
    ds->hdr.D = (uint32_t)D;
    ds->hdr.src_global_base = hdrv[3];
    ds->hdr.n_dense = (uint32_t)n_dense;
    ds->hdr.dense_total_bytes = dense_total;
    ds->max_dirty = (uint32_t)max_dirty;
    ds->D = (uint32_t)D;
    ds->elem_bytes = g->esz;
    for (int i = 0; i < n_dense; ++i) ds->dense_sizes[i] = (uint64_t)dense[i]->nbytes;
    if (!rt_etbe_snap_d2h(st, E, ds, g, dcnt, max_dirty, dense, n_dense)) {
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
    E->q_slots[(E->q_head + E->q_count) & 1] = sidx;
    E->q_count++;
    E->total_snaps++;
    E->last_snap_ms = snap_ms;
    pthread_cond_signal(&E->cv_work);
    pthread_mutex_unlock(&E->mu);
    snprintf(payload, payload_sz, "%d %.3f", sidx, snap_ms);
    return 1;
}

/* ETBE_DELTA_CKPT_SNAP <path> <step> <rank> <world> <src_global_base> <tables_h> <row_acc_h> <dirty_rows_h>
 *                      <dirty_cnt_h> <max_dirty> <D> <n_dense> [<dense_h0> ...] */
static int rt_etbe_h_dckpt_snap(RT_ETBE_ARGS) {
    uint64_t step = 0, src_base = 0, th = 0, acch = 0, drh = 0, dch = 0;
    int rank = 0, world = 1, max_dirty = 0, D = 0, n_dense = 0;
    if (ntoks < 15 || !rt_parse_u64(toks[4], &step) || !rt_parse_int(toks[5], &rank) ||
        !rt_parse_int(toks[6], &world) || !rt_parse_u64(toks[7], &src_base) ||
        !rt_parse_u64(toks[8], &th) || !rt_parse_u64(toks[9], &acch) ||
        !rt_parse_u64(toks[10], &drh) || !rt_parse_u64(toks[11], &dch) ||
        !rt_parse_int(toks[12], &max_dirty) || !rt_parse_int(toks[13], &D) || !rt_parse_int(toks[14], &n_dense) ||
        rank < 0 || world < 1 || rank >= world || max_dirty < 0 || D <= 0 || n_dense < 0 ||
        n_dense > RT_ETBE_MAX_DENSE || ntoks != 15 + n_dense)
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_DELTA_CKPT_SNAP bad args");
    if (st->cu.is_capturing) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_SNAP not allowed during capture");
    RtSlot *tw = rt_lookup_handle(st, th);
    RtSlot *acc = rt_lookup_handle(st, acch);
    RtSlot *drows = rt_lookup_handle(st, drh);
    RtSlot *dcnt = rt_lookup_handle(st, dch);
    if (!tw || !acc || !drows || !dcnt || !tw->is_cuda || !acc->is_cuda || !drows->is_cuda || !dcnt->is_cuda ||
        (tw->dtype != DT_BF16 && tw->dtype != DT_F32) || acc->dtype != DT_F32 ||
        drows->dtype != DT_I32 || dcnt->dtype != DT_I32 || drows->numel < max_dirty || dcnt->numel < 1 ||
        tw->numel < D)
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_SNAP invalid tensor handles");
    RtSlot *dense[RT_ETBE_MAX_DENSE];
    uint64_t dense_total = 0;
    for (int i = 0; i < n_dense; ++i) {
        uint64_t dh = 0;
        if (!rt_parse_u64(toks[15 + i], &dh)) RT_ETBE_FAIL("ERR_PARSE", "ETBE_DELTA_CKPT_SNAP bad dense handle %d", i);
        dense[i] = rt_lookup_handle(st, dh);
        if (!dense[i] || !dense[i]->is_cuda) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_SNAP dense handle %d not CUDA", i);
        if (__builtin_add_overflow(dense_total, (uint64_t)dense[i]->nbytes, &dense_total))
            RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_SNAP dense byte overflow");
    }
    RtEtbeSnapGeom g;
    if (!rt_etbe_snap_geom(max_dirty, D, tw->dtype, dense_total, &g))
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_SNAP snapshot exceeds %llu-byte pinned limit",
                     (unsigned long long)RT_ETBE_MAX_PINNED);
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    if (!E) return -1;
    if (!E->dckpt_init || !E->thread_started || !E->copy_stream || rt_etbe_pinned_cap(E) < g.need_pin) {
        size_t want = g.need_pin < (size_t)(4u * 1024u * 1024u) ? (size_t)(4u * 1024u * 1024u) : g.need_pin;
        if (!rt_etbe_dckpt_ensure(st, want, errcode, errbuf, errsz)) return -1;
    }
    if (max_dirty > 0 && !rt_etbe_ensure_gather(st, E, g.g_acc_sz + g.g_rows_sz + g.g_w_sz, errcode, errbuf, errsz))
        return -1;
    RtPathRef pref;
    const char *pcode = NULL, *pmsg = NULL;
    if (!rt_pg_resolve(st, toks[3], true, &pref, &pcode, &pmsg))
        RT_ETBE_FAIL(pcode ? pcode : "ERR_INVALID_ARG", "%s", pmsg ? pmsg : RT_PG_MSG_POLICY);
    double t0 = rt_etbe_now_ms();
    if (max_dirty > 0 && !rt_etbe_snap_gather(st, E, &g, tw, acc, drows, dcnt, max_dirty, D, errcode, errbuf, errsz)) {
        rt_pg_release(&pref);
        return -1;
    }
    const uint64_t hdrv[4] = { step, (uint64_t)rank, (uint64_t)world, src_base };
    return rt_etbe_snap_enqueue(st, E, &pref, &g, hdrv, tw, dcnt, max_dirty, D, dense, n_dense, dense_total, t0,
                                payload, payload_sz, errcode, errbuf, errsz);
}

/* ETBE_DELTA_CKPT_WAIT: blocks until every queued snapshot of this context is on disk. */
static int rt_etbe_h_dckpt_wait(RT_ETBE_ARGS) {
    (void)toks;
    (void)ntoks;
    RtEtbeState *E = rt_etbe_state(st, false);
    if (E == NULL || !E->mu_init) {
        snprintf(payload, payload_sz, "done 0.000 0.000");
        return 1;
    }
    pthread_mutex_lock(&E->mu);
    while (E->thread_started && (E->slot_busy[0] || E->slot_busy[1] || E->q_count > 0)) {
        pthread_cond_wait(&E->cv_done, &E->mu);
    }
    char ecopy[192];
    memcpy(ecopy, E->last_err, sizeof(ecopy));
    E->last_err[0] = '\0';
    double sm = E->last_snap_ms, dm = E->last_disk_ms;
    pthread_mutex_unlock(&E->mu);
    if (ecopy[0] != '\0') RT_ETBE_FAIL("ERR_IO", "ETBE_DELTA_CKPT_WAIT: %s", ecopy);
    snprintf(payload, payload_sz, "done %.3f %.3f", sm, dm);
    return 1;
}

/* Reads and authenticates a delta file: the header must match, the file size must equal header + body
 * exactly (all sizes overflow-checked), the checksum must match and the dense sizes must sum to the header
 * total. On success *bufp holds the body (caller frees). */
static int rt_etbe_apply_read(RtState *st, const char *path, RtDtype dt, int D, RtEtbeDeltaHeader *hdr,
                              uint8_t **bufp, size_t *body_len, char *errcode, char *errbuf, size_t errsz) {
    *bufp = NULL;
    RtPathRef pref;
    const char *pcode = NULL, *pmsg = NULL;
    if (!rt_pg_resolve(st, path, false, &pref, &pcode, &pmsg))
        RT_ETBE_FAIL(pcode ? pcode : "ERR_INVALID_ARG", "%s", pmsg ? pmsg : RT_PG_MSG_POLICY);
    int fd = rt_pg_open_read(&pref);
    rt_pg_release(&pref);
    if (fd < 0) RT_ETBE_FAIL("ERR_IO", "ETBE_DELTA_CKPT_APPLY open failed");
    struct stat sb;
    uint64_t w_bytes = 0, body = 0;
    bool ok = fstat(fd, &sb) == 0 && S_ISREG(sb.st_mode) && sb.st_size >= 0 &&
              (uint64_t)sb.st_size >= sizeof(*hdr) &&
              rt_etbe_pread_all_fd(fd, (uint8_t *)hdr, sizeof(*hdr), 0) &&
              memcmp(hdr->magic, RT_ETBE_DELTA_MAGIC, 8u) == 0 && hdr->version == RT_ETBE_DELTA_VER &&
              hdr->dtype == (uint32_t)dt && hdr->D == (uint32_t)D && hdr->n_dense <= RT_ETBE_MAX_DENSE &&
              hdr->n_dirty <= (uint32_t)INT32_MAX &&
              rt_etbe_mul3((uint64_t)hdr->n_dirty, (uint64_t)D, (uint64_t)rt_dtype_size(dt), &w_bytes) &&
              !__builtin_add_overflow((uint64_t)hdr->n_dense * 8u + (uint64_t)hdr->n_dirty * 8u, w_bytes, &body) &&
              !__builtin_add_overflow(body, hdr->dense_total_bytes, &body) &&
              body == (uint64_t)sb.st_size - sizeof(*hdr) && body <= (uint64_t)SIZE_MAX / 2u;
    if (!ok) {
        close(fd);
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_APPLY header mismatch, size mismatch or corrupt");
    }
    uint8_t *buf = body ? (uint8_t *)malloc((size_t)body) : NULL;
    if (body && !buf) {
        close(fd);
        RT_ETBE_FAIL("ERR_OOM", "ETBE_DELTA_CKPT_APPLY OOM");
    }
    if (body && !rt_etbe_pread_all_fd(fd, buf, (size_t)body, (off_t)sizeof(*hdr))) {
        free(buf);
        close(fd);
        RT_ETBE_FAIL("ERR_IO", "ETBE_DELTA_CKPT_APPLY truncated file");
    }
    close(fd);
    uint64_t dsum = 0;
    bool dsum_ovf = false;
    for (uint32_t i = 0; i < hdr->n_dense; ++i) {
        uint64_t v = 0;
        memcpy(&v, buf + (size_t)i * 8u, 8u);
        if (__builtin_add_overflow(dsum, v, &dsum)) dsum_ovf = true;
    }
    if (dsum_ovf || rt_etbe_hash64(14695981039346656037ULL, buf, (size_t)body) != hdr->payload_hash ||
        dsum != hdr->dense_total_bytes) {
        free(buf);
        RT_ETBE_FAIL("ERR_IO", "ETBE_DELTA_CKPT_APPLY checksum mismatch");
    }
    *bufp = buf;
    *body_len = (size_t)body;
    return 1;
}

/* Uploads the authenticated dirty rows into the gather buffer and launches the range-filtered scatter. */
static int rt_etbe_apply_rows(RtState *st, RtEtbeState *E, const RtEtbeDeltaHeader *hdr, const uint8_t *buf,
                              RtSlot *tw, RtSlot *acc, int D, const uint64_t dst[3], char *errcode, char *errbuf,
                              size_t errsz) {
    size_t dsz_bytes = (size_t)hdr->n_dense * 8u;
    size_t rows_bytes = (size_t)hdr->n_dirty * 4u;
    size_t w_bytes = (size_t)hdr->n_dirty * (size_t)D * rt_dtype_size(tw->dtype);
    size_t r_al = rt_etbe_up256(rows_bytes), a_al = rt_etbe_up256(rows_bytes), w_al = rt_etbe_up256(w_bytes);
    if (!rt_etbe_ensure_gather(st, E, r_al + a_al + w_al, errcode, errbuf, errsz)) return -1;
    rt_etbe_quiesce(st, E); /* no earlier snapshot D2H or scatter may still read the gather buffer */
    CUdeviceptr p_dr = E->gather_ptr, p_ac = p_dr + r_al, p_pw = p_ac + a_al;
    if (st->cu.cuMemcpyHtoD_v2(p_dr, buf + dsz_bytes, rows_bytes) != CUDA_SUCCESS ||
        st->cu.cuMemcpyHtoD_v2(p_ac, buf + dsz_bytes + rows_bytes, rows_bytes) != CUDA_SUCCESS ||
        st->cu.cuMemcpyHtoD_v2(p_pw, buf + dsz_bytes + 2u * rows_bytes, w_bytes) != CUDA_SUCCESS)
        RT_ETBE_FAIL("ERR_CUDA", "ETBE_DELTA_CKPT_APPLY H2D failed");
    CUdeviceptr pt = tw->dev_ptr, pacc = acc->dev_ptr;
    uint32_t ndu = hdr->n_dirty, Du = (uint32_t)D;
    uint64_t sbase = hdr->src_global_base, dbase = dst[0], dcnt = dst[1], dloff = dst[2];
    void *args[11] = { &pt, &pacc, &p_dr, &p_pw, &p_ac, &ndu, &Du, &sbase, &dbase, &dcnt, &dloff };
    CUfunction fs = (tw->dtype == DT_BF16) ? E->fn_scatter_bf16 : E->fn_scatter_f32;
    return rt_etbe_launch(st, fs, hdr->n_dirty, 1u, 1u, 256u, args, "scatter_dirty", errcode, errbuf, errsz) ? 1 : -1;
}

/* ETBE_DELTA_CKPT_APPLY <path> <tables_h> <row_acc_h> <dst_global_base> <dst_row_cnt> <dst_local_off>
 *                       <D> <apply_dense_0_1> <n_dense> [<dense_h0> ...] */
static int rt_etbe_h_dckpt_apply(RT_ETBE_ARGS) {
    uint64_t th = 0, acch = 0, dst_base = 0, dst_cnt = 0, dst_loff = 0, dst_end = 0;
    int D = 0, apply_dense = 0, n_dense = 0;
    if (ntoks < 12 || !rt_parse_u64(toks[4], &th) || !rt_parse_u64(toks[5], &acch) ||
        !rt_parse_u64(toks[6], &dst_base) || !rt_parse_u64(toks[7], &dst_cnt) ||
        !rt_parse_u64(toks[8], &dst_loff) || !rt_parse_int(toks[9], &D) || D <= 0 ||
        !rt_parse_int(toks[10], &apply_dense) || (apply_dense != 0 && apply_dense != 1) ||
        !rt_parse_int(toks[11], &n_dense) || n_dense < 0 || n_dense > RT_ETBE_MAX_DENSE || ntoks != 12 + n_dense)
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_DELTA_CKPT_APPLY bad args");
    if (st->cu.is_capturing) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_APPLY not allowed during capture");
    RtSlot *tw = rt_lookup_handle(st, th);
    RtSlot *acc = rt_lookup_handle(st, acch);
    if (!tw || !acc || !tw->is_cuda || !acc->is_cuda || (tw->dtype != DT_BF16 && tw->dtype != DT_F32) ||
        acc->dtype != DT_F32)
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_APPLY invalid table/acc slots");
    /* The destination row window must lie inside both the table and the accumulator of this shard. */
    uint64_t local_rows = (uint64_t)tw->numel / (uint64_t)D;
    if ((uint64_t)acc->numel < local_rows) local_rows = (uint64_t)acc->numel;
    if (__builtin_add_overflow(dst_base, dst_cnt, &dst_end) || __builtin_add_overflow(dst_loff, dst_cnt, &dst_end) ||
        dst_end > local_rows)
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_APPLY destination rows exceed the local shard");
    RtSlot *dense[RT_ETBE_MAX_DENSE];
    for (int i = 0; i < n_dense; ++i) {
        uint64_t dh = 0;
        if (!rt_parse_u64(toks[12 + i], &dh)) RT_ETBE_FAIL("ERR_PARSE", "ETBE_DELTA_CKPT_APPLY bad dense handle");
        dense[i] = rt_lookup_handle(st, dh);
        if (!dense[i] || !dense[i]->is_cuda) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_APPLY dense handle not CUDA");
    }
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    if (!E) return -1;
    RtEtbeDeltaHeader hdr;
    uint8_t *buf = NULL;
    size_t blen = 0;
    if (rt_etbe_apply_read(st, toks[3], tw->dtype, D, &hdr, &buf, &blen, errcode, errbuf, errsz) < 0) return -1;
    if (apply_dense && n_dense > 0) {
        if ((uint32_t)n_dense != hdr.n_dense) {
            free(buf);
            RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_APPLY dense count mismatch");
        }
        for (int i = 0; i < n_dense; ++i) {
            uint64_t v = 0;
            memcpy(&v, buf + (size_t)i * 8u, 8u);
            if (v != (uint64_t)dense[i]->nbytes) {
                free(buf);
                RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_APPLY dense size mismatch at %d", i);
            }
        }
    }
    if (hdr.n_dirty > 0 && dst_cnt > 0) {
        const uint64_t dst[3] = { dst_base, dst_cnt, dst_loff };
        if (rt_etbe_apply_rows(st, E, &hdr, buf, tw, acc, D, dst, errcode, errbuf, errsz) < 0) {
            free(buf);
            return -1;
        }
    }
    if (apply_dense && n_dense > 0) {
        size_t esz = rt_dtype_size(tw->dtype);
        const uint8_t *dp = buf + (size_t)hdr.n_dense * 8u + (size_t)hdr.n_dirty * 8u + (size_t)hdr.n_dirty * (size_t)D * esz;
        (void)rt_cuda_sync(st); /* dense slots may still be read/written by queued compute work */
        for (int i = 0; i < n_dense; ++i) {
            if (dense[i]->nbytes > 0 && st->cu.cuMemcpyHtoD_v2(dense[i]->dev_ptr, dp, dense[i]->nbytes) != CUDA_SUCCESS) {
                free(buf);
                RT_ETBE_FAIL("ERR_CUDA", "ETBE_DELTA_CKPT_APPLY dense H2D failed");
            }
            dp += dense[i]->nbytes;
        }
    }
    (void)blen;
    (void)rt_cuda_sync(st);
    free(buf);
    snprintf(payload, payload_sz, "%u %" PRIu64, hdr.n_dirty, hdr.step);
    return 1;
}

/* ETBE_TABLE_MIGRATE_P2P <pg_id> <n_ops> (<src_r> <dst_r> <buf_h> <elem_off> <elem_cnt>)...
 * Every op is validated before ncclGroupStart, so a malformed request fails cleanly instead of aborting the
 * communicator mid-group. */
static int rt_etbe_h_migrate(RT_ETBE_ARGS) {
    int pg_id = -1, n_ops = 0;
    if (ntoks < 5 || !rt_parse_int(toks[3], &pg_id) || !rt_parse_int(toks[4], &n_ops) ||
        n_ops < 1 || n_ops > 64 || ntoks != 5 + 5 * n_ops)
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_TABLE_MIGRATE_P2P expects <pg_id> <n_ops> (<src_r> <dst_r> <h> <eoff> <ecnt>)...");
    if (st->cu.is_capturing) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_TABLE_MIGRATE_P2P is not allowed during capture");
    if (!rt_etbe_cu_live(st)) RT_ETBE_FAIL("ERR_UNSUPPORTED", "ETBE requires live CUDA runtime");
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz); /* owner-checked (g_rt_reg_owner) */
    if (!pg) return -1;
    if (!pg->is_nccl || !pg->nccl_comm || !g_nccl.loaded)
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_TABLE_MIGRATE_P2P requires active nccl pg");
    rt_nccl_p2p_resolve(st);
    if (!g_nccl_p2p.ncclGroupStart || !g_nccl_p2p.ncclGroupEnd || !g_nccl_p2p.ncclSend || !g_nccl_p2p.ncclRecv)
        RT_ETBE_FAIL("ERR_UNSUPPORTED", "ETBE_TABLE_MIGRATE_P2P requires NCCL P2P");
    struct { int peer; bool send; uintptr_t ptr; size_t cnt; ncclDataType_t ndt; } ops[64];
    int nmine = 0;
    uint64_t tot_bytes = 0;
    for (int i = 0; i < n_ops; ++i) {
        int sr = -1, dr = -1;
        uint64_t bh = 0, eoff = 0, ecnt = 0, end = 0;
        if (!rt_parse_int(toks[5 + 5 * i], &sr) || !rt_parse_int(toks[6 + 5 * i], &dr) ||
            !rt_parse_u64(toks[7 + 5 * i], &bh) || !rt_parse_u64(toks[8 + 5 * i], &eoff) ||
            !rt_parse_u64(toks[9 + 5 * i], &ecnt) ||
            sr < 0 || sr >= pg->world_size || dr < 0 || dr >= pg->world_size || sr == dr)
            RT_ETBE_FAIL("ERR_PARSE", "ETBE_TABLE_MIGRATE_P2P bad op %d", i);
        if (pg->rank != sr && pg->rank != dr) continue;
        RtSlot *s = rt_lookup_handle(st, bh);
        ncclDataType_t ndt = ncclFloat32;
        if (!s || !s->is_cuda || !rt_dtype_to_nccl(s->dtype, &ndt) ||
            __builtin_add_overflow(eoff, ecnt, &end) || end > (uint64_t)s->numel)
            RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_TABLE_MIGRATE_P2P op %d: invalid buffer or slice", i);
        if (ecnt == 0) continue;
        size_t esz = rt_dtype_size(s->dtype);
        ops[nmine].peer = (pg->rank == sr) ? dr : sr;
        ops[nmine].send = (pg->rank == sr);
        ops[nmine].ptr = (uintptr_t)s->dev_ptr + (uintptr_t)(eoff * (uint64_t)esz);
        ops[nmine].cnt = (size_t)ecnt;
        ops[nmine].ndt = ndt;
        nmine++;
        tot_bytes += ecnt * (uint64_t)esz;
    }
    double t0 = rt_etbe_now_ms();
    rt_nccl_mark_launch(st);
    bool ok = (g_nccl_p2p.ncclGroupStart() == ncclSuccess);
    for (int i = 0; ok && i < nmine; ++i) {
        ncclResult_t nr = ops[i].send
            ? g_nccl_p2p.ncclSend((const void *)ops[i].ptr, ops[i].cnt, ops[i].ndt, ops[i].peer, pg->nccl_comm, st->cu.stream)
            : g_nccl_p2p.ncclRecv((void *)ops[i].ptr, ops[i].cnt, ops[i].ndt, ops[i].peer, pg->nccl_comm, st->cu.stream);
        if (nr != ncclSuccess) ok = false;
    }
    if (g_nccl_p2p.ncclGroupEnd() != ncclSuccess) ok = false;
    if (!ok) {
        rt_nccl_abort_comm(pg);
        RT_ETBE_FAIL("ERR_DIST_NCCL", "ETBE_TABLE_MIGRATE_P2P failed");
    }
    if (!rt_nccl_wait(st, pg, "ETBE_TABLE_MIGRATE_P2P", errcode, errbuf, errsz)) return -1;
    snprintf(payload, payload_sz, "%" PRIu64 " %.3f", tot_bytes, rt_etbe_now_ms() - t0);
    return 1;
}

/* -------------------------------------------------------------------------
 * RPC Dispatcher (wired into rt_try_ext_dispatch, so daemon lines, in-process FFI calls and EXT_MULTI batches
 * share it): 1 = handled OK, -1 = handled ERROR, 0 = pass through
 * ------------------------------------------------------------------------- */
static int rt_cuda_etbe_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                     char *payload, size_t payload_sz,
                                     char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "ETBE_", 5) != 0) return 0;
    payload[0] = '\0';
    static const struct { const char *name; int (*fn)(RT_ETBE_ARGS); } tbl[] = {
        { "ETBE_PREPARE", rt_etbe_h_prepare },
        { "ETBE_INIT_TABLES", rt_etbe_h_init_tables },
        { "ETBE_FWD", rt_etbe_h_fwd },
        { "ETBE_BWD_UPDATE", rt_etbe_h_bwd_update },
        { "ETBE_ALLTOALLV", rt_etbe_h_alltoallv },
        { "ETBE_SCALE_INPLACE", rt_etbe_h_scale },
        { "ETBE_LN_RES_FWD", rt_etbe_h_ln_fwd },
        { "ETBE_LN_RES_BWD", rt_etbe_h_ln_bwd },
        { "ETBE_DELTA_CKPT_INIT", rt_etbe_h_dckpt_init },
        { "ETBE_DELTA_CKPT_SNAP", rt_etbe_h_dckpt_snap },
        { "ETBE_DELTA_CKPT_WAIT", rt_etbe_h_dckpt_wait },
        { "ETBE_DELTA_CKPT_APPLY", rt_etbe_h_dckpt_apply },
        { "ETBE_TABLE_MIGRATE_P2P", rt_etbe_h_migrate },
    };
    for (size_t i = 0; i < sizeof(tbl) / sizeof(tbl[0]); ++i) {
        if (strcmp(verb, tbl[i].name) == 0) {
            /* Pin handle arguments during CUDA graph capture. */
            if (st->cu.is_capturing) {
                uint64_t handles[32]; int nh = 0;
                for (int t = 3; t < ntoks && nh < 32; ++t) {
                    uint64_t h = 0;
                    if (rt_parse_u64(toks[t], &h) && h > 0 && rt_lookup_handle(st, h) != NULL)
                        handles[nh++] = h;
                }
                if (nh > 0 && !rt_cuda_flash_capture_slots(st, handles, nh, errcode, errbuf, errsz))
                    return -1;
            }
            return tbl[i].fn(st, toks, ntoks, payload, payload_sz, errcode, errbuf, errsz);
        }
    }
    if (strcmp(verb, "ETBE_SHARD_PACK_VAR") == 0 || strcmp(verb, "ETBE_SHARD_UNPACK_VAR") == 0) {
        return rt_etbe_h_shard_var(st, toks, ntoks, payload, payload_sz, errcode, errbuf, errsz,
                                   strcmp(verb, "ETBE_SHARD_PACK_VAR") == 0);
    }
    return 0;
}

#undef RT_ETBE_ARGS
#undef RT_ETBE_FAIL

#endif /* ALIEN_ML_RT_CUDA_ELASTIC_TBE_H */
