#ifndef ALIEN_ML_RT_CUDA_ELASTIC_TBE_H
#define ALIEN_ML_RT_CUDA_ELASTIC_TBE_H

/* -------------------------------------------------------------------------
 * 8-GPU Elastic Fault-Tolerant Giant-TBE RecSys Training Extensions
 *
 * Thin C11 CUDA/NCCL/POSIX driver shell:
 *   1. Zero-spill Pure-Alien GIR PTX 7.0 kernels emitted into build-time
 *      overlay rt_cuda_elastic_tbe_ptx.h from ext/ml/kernels/emit_elastic_tbe.aln
 *      (25 .visible .entry kernels, sm_80/89/90, 0 .local, 0 spills, 0 B stack).
 *   2. All host-side validation, warp/bag geometry, LSD radix-sort scratch
 *      planning, variable-world shard-map validation, LayerNorm/scale/alltoallv/
 *      P2P-migration planning, strict CSV parsing, 64-bit payload checksums,
 *      delta checkpoint header init/validation/body verification, snapshot
 *      geometry, and verb dispatch live in freestanding Typed Alien-S
 *      (ext/ml/kernels/rt_w7_etbe_leaves.aln).
 * ------------------------------------------------------------------------- */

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
#define RT_ETBE_DELTA_MAGIC "ETBD0001"
#define RT_ETBE_DELTA_VER 1u
#define RT_ETBE_MAX_PINNED (2ULL * 1024ULL * 1024ULL * 1024ULL)

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_elastic_tbe_ptx.h"
#endif

enum {
    ETBE_FN_INIT_BF16 = 0, ETBE_FN_INIT_F32, ETBE_FN_FWD_BF16, ETBE_FN_FWD_F32,
    ETBE_FN_EMIT_PAIRS, ETBE_FN_RS_HIST, ETBE_FN_RS_SCAN, ETBE_FN_RS_SCATTER,
    ETBE_FN_FIND_RUNS, ETBE_FN_UPD_BF16, ETBE_FN_UPD_F32,
    ETBE_FN_UNPACK_BF16, ETBE_FN_UNPACK_F32, ETBE_FN_PACK_BF16, ETBE_FN_PACK_F32,
    ETBE_FN_SCALE_F32, ETBE_FN_SCALE_BF16,
    ETBE_FN_LN_FWD_BF16, ETBE_FN_LN_FWD_F32, ETBE_FN_LN_BWD_BF16, ETBE_FN_LN_BWD_F32,
    ETBE_FN_GATHER_BF16, ETBE_FN_GATHER_F32, ETBE_FN_SCATTER_BF16, ETBE_FN_SCATTER_F32,
    ETBE_NFN
};

typedef struct {
    char magic[8];
    uint32_t version, dtype;
    uint64_t step;
    uint32_t rank, world_size, n_dirty, D;
    uint64_t src_global_base;
    uint32_t n_dense, reserved;
    uint64_t dense_total_bytes, payload_hash, pad0;
} RtEtbeDeltaHeader;

/* Snapshot geometry shared by the gather launch, D2H copies and pinned/gather sizing. */
typedef struct {
    uint64_t esz, off_rows, off_acc, off_w, off_dense, need_pin;
    uint64_t g_acc_sz, g_rows_sz, g_w_sz, w_bytes;
} RtEtbeSnapGeom;

/* Host mirror of the device EtbeVarMap kernel parameter (passed by value, so every launch and
 * captured graph node carries exactly the metadata its bounds were validated against). */
typedef struct {
    uint32_t t_cnts[RT_ETBE_MAX_WORLD], t_offs[RT_ETBE_MAX_WORLD];
    uint64_t peer_offs[RT_ETBE_MAX_WORLD];
} RtEtbeVarMap;

/* Flat IPC descriptors pinned to struct-layout definitions in rt_w7_etbe_leaves.aln. */
typedef struct {
    uint64_t flags, dtype;
    int64_t numel;
    uint64_t dev_ptr;
} RtEtbeSlotDesc;
typedef struct {
    int64_t sr, dr;
    uint64_t eoff, ecnt, flags, dtype;
    int64_t numel;
    uint64_t dev_ptr;
} RtEtbeMigIn;
typedef struct {
    int64_t peer, is_send;
    uint64_t ptr, cnt, dtype, pad;
} RtEtbeMigOut;

_Static_assert(RT_ETBE_MAX_WORLD == 16 && RT_ETBE_MAX_DENSE == 128 &&
               RT_ETBE_MAX_PINNED == 2147483648ULL && RT_ETBE_DELTA_VER == 1u &&
               sizeof(RT_ETBE_DELTA_MAGIC) == 9 &&
               (((uint64_t)(uint8_t)'E') | ((uint64_t)(uint8_t)'T' << 8) |
                ((uint64_t)(uint8_t)'B' << 16) | ((uint64_t)(uint8_t)'D' << 24) |
                ((uint64_t)(uint8_t)'0' << 32) | ((uint64_t)(uint8_t)'0' << 40) |
                ((uint64_t)(uint8_t)'0' << 48) | ((uint64_t)(uint8_t)'1' << 56)) == 0x3130303044425445ULL,
               "RT_ETBE constant/magic ABI pin");
_Static_assert(sizeof(RtEtbeDeltaHeader) == 80 &&
               offsetof(RtEtbeDeltaHeader, magic) == 0 && offsetof(RtEtbeDeltaHeader, version) == 8 &&
               offsetof(RtEtbeDeltaHeader, dtype) == 12 && offsetof(RtEtbeDeltaHeader, step) == 16 &&
               offsetof(RtEtbeDeltaHeader, rank) == 24 && offsetof(RtEtbeDeltaHeader, world_size) == 28 &&
               offsetof(RtEtbeDeltaHeader, n_dirty) == 32 && offsetof(RtEtbeDeltaHeader, D) == 36 &&
               offsetof(RtEtbeDeltaHeader, src_global_base) == 40 &&
               offsetof(RtEtbeDeltaHeader, n_dense) == 48 && offsetof(RtEtbeDeltaHeader, reserved) == 52 &&
               offsetof(RtEtbeDeltaHeader, dense_total_bytes) == 56 &&
               offsetof(RtEtbeDeltaHeader, payload_hash) == 64 && offsetof(RtEtbeDeltaHeader, pad0) == 72,
               "RtEtbeDeltaHeader ABI");
_Static_assert(sizeof(RtEtbeSnapGeom) == 80 &&
               offsetof(RtEtbeSnapGeom, esz) == 0 && offsetof(RtEtbeSnapGeom, off_rows) == 8 &&
               offsetof(RtEtbeSnapGeom, off_acc) == 16 && offsetof(RtEtbeSnapGeom, off_w) == 24 &&
               offsetof(RtEtbeSnapGeom, off_dense) == 32 && offsetof(RtEtbeSnapGeom, need_pin) == 40 &&
               offsetof(RtEtbeSnapGeom, g_acc_sz) == 48 && offsetof(RtEtbeSnapGeom, g_rows_sz) == 56 &&
               offsetof(RtEtbeSnapGeom, g_w_sz) == 64 && offsetof(RtEtbeSnapGeom, w_bytes) == 72,
               "RtEtbeSnapGeom ABI");
_Static_assert(sizeof(RtEtbeVarMap) == 256 && offsetof(RtEtbeVarMap, t_cnts) == 0 &&
               offsetof(RtEtbeVarMap, t_offs) == 64 && offsetof(RtEtbeVarMap, peer_offs) == 128,
               "RtEtbeVarMap ABI");
_Static_assert(sizeof(RtEtbeSlotDesc) == 32 && offsetof(RtEtbeSlotDesc, flags) == 0 &&
               offsetof(RtEtbeSlotDesc, dtype) == 8 && offsetof(RtEtbeSlotDesc, numel) == 16 &&
               offsetof(RtEtbeSlotDesc, dev_ptr) == 24, "RtEtbeSlotDesc ABI");
_Static_assert(sizeof(RtEtbeMigIn) == 64 && offsetof(RtEtbeMigIn, sr) == 0 &&
               offsetof(RtEtbeMigIn, dr) == 8 && offsetof(RtEtbeMigIn, eoff) == 16 &&
               offsetof(RtEtbeMigIn, ecnt) == 24 && offsetof(RtEtbeMigIn, flags) == 32 &&
               offsetof(RtEtbeMigIn, dtype) == 40 && offsetof(RtEtbeMigIn, numel) == 48 &&
               offsetof(RtEtbeMigIn, dev_ptr) == 56, "RtEtbeMigIn ABI");
_Static_assert(sizeof(RtEtbeMigOut) == 48 && offsetof(RtEtbeMigOut, peer) == 0 &&
               offsetof(RtEtbeMigOut, is_send) == 8 && offsetof(RtEtbeMigOut, ptr) == 16 &&
               offsetof(RtEtbeMigOut, cnt) == 24 && offsetof(RtEtbeMigOut, dtype) == 32 &&
               offsetof(RtEtbeMigOut, pad) == 40, "RtEtbeMigOut ABI");
_Static_assert(DT_F32 == 0 && DT_F64 == 1 && DT_I32 == 2 && DT_U32 == 3 && DT_I64 == 4 &&
               DT_U64 == 5 && DT_BOOL == 6 && DT_F16 == 7 && DT_BF16 == 8 && DT_U8 == 9, "RtDtype pin");

extern int64_t w7_etbe_verb_id(const uint8_t *v, int64_t vlen);
extern int64_t w7_etbe_parse_u32_csv(const uint8_t *csv, int64_t clen, int64_t n, uint8_t *out, int64_t olen);
extern int64_t w7_etbe_parse_u64_csv(const uint8_t *csv, int64_t clen, int64_t n, uint8_t *out, int64_t olen);
extern int64_t w7_etbe_plan_init_tables(int64_t n_rows, int64_t D, int64_t fl, int64_t dt, int64_t numel);
extern int64_t w7_etbe_plan_fwd(int64_t B, int64_t T, int64_t D, int64_t oF, int64_t oFo, int64_t m,
                                int64_t hp, const uint8_t *sl, int64_t slen, uint8_t *out, int64_t olen);
extern int64_t w7_etbe_plan_bwd(const uint8_t *req, int64_t rlen, const uint8_t *sl, int64_t slen,
                                uint8_t *out, int64_t olen);
extern int64_t w7_etbe_plan_scale(int64_t fl, int64_t dt, int64_t ptr, int64_t numel);
extern int64_t w7_etbe_plan_ln(int64_t bwd, int64_t rows, int64_t D, int64_t eps_b, int64_t om,
                               const uint8_t *sl, int64_t slen);
extern int64_t w7_etbe_plan_alltoallv(int64_t W, int64_t r, int64_t in_n, int64_t out_n,
                                      const uint8_t *sc, int64_t scl, const uint8_t *so, int64_t sol,
                                      const uint8_t *rc, int64_t rcl, const uint8_t *ro, int64_t rol);
extern int64_t w7_etbe_plan_shard_var(const uint8_t *vm, int64_t vl, int64_t bf, int64_t sp, int64_t dp,
                                      int64_t fn, int64_t pn, int64_t Bl, int64_t D, int64_t Ft, int64_t fo, int64_t W);
extern int64_t w7_etbe_plan_migrate(int64_t W, int64_t r, int64_t n, const uint8_t *in, int64_t il,
                                    uint8_t *out, int64_t ol, uint8_t *tot, int64_t tl);
extern int64_t w7_etbe_init_delta_hdr(uint8_t *h, int64_t hl, int64_t dt, int64_t stp, int64_t r,
                                      int64_t W, int64_t D, int64_t sb, int64_t nd, int64_t dtot);
extern int64_t w7_etbe_finalize_write_slot(uint8_t *h, int64_t hl, const uint8_t *dsz, int64_t dl,
                                           const uint8_t *pin, int64_t pl, int64_t md, int64_t D,
                                           int64_t esz, uint8_t *out, int64_t ol);
extern int64_t w7_etbe_plan_snap(int64_t r, int64_t W, int64_t md, int64_t D, int64_t nd,
                                 const uint8_t *core, int64_t cl, const uint8_t *dn, int64_t dl,
                                 uint8_t *og, int64_t ogl, uint8_t *odt, int64_t odtl);
extern int64_t w7_etbe_validate_delta_hdr(const uint8_t *h, int64_t hl, int64_t fsz, int64_t dt,
                                          int64_t D, uint8_t *ob, int64_t obl);
extern int64_t w7_etbe_verify_delta_body(const uint8_t *h, int64_t hl, const uint8_t *b, int64_t bl,
                                         int64_t ad, const uint8_t *dnb, int64_t dnl, int64_t ndr);
extern int64_t w7_etbe_plan_apply(int64_t nd, int64_t ndn, int64_t D, int64_t dt, int64_t twn,
                                  int64_t acn, int64_t db, int64_t dc, int64_t dlo, uint8_t *out, int64_t ol);
_Static_assert(RT_ETBE_MAX_DENSE == 128 && RT_ETBE_MAX_WORLD == 16 && sizeof(int) == 4 && DT_F32 == 0 && DT_BF16 == 8, "W11 ETBE ABI");
extern int64_t w11_oe_etbe_slot_desc(int64_t, int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t),
    w11_oe_etbe_nccl_pg_check(int64_t, int64_t, int64_t),
    w11_oe_etbe_dckpt_qop(int64_t, uint8_t *, int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t),
    w11_oe_etbe_pinned_cap(int64_t, int64_t, int64_t, int64_t),
    w11_oe_etbe_snap_args_check(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t),
    w11_oe_etbe_apply_args_check(int64_t, int64_t, int64_t, int64_t, int64_t),
    w11_oe_etbe_shard_args_check(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t),
    w11_oe_etbe_shard_slots_check(int64_t, int64_t, int64_t, int64_t, int64_t),
    w11_oe_etbe_devbuf_plan(int64_t, int64_t, int64_t, int64_t),
    w11_oe_etbe_ln_args_check(int64_t, int64_t, int64_t, int64_t, int64_t);

typedef struct {
    RtPathRef pref;
    RtEtbeDeltaHeader hdr;
    uint64_t dense_sizes[RT_ETBE_MAX_DENSE];
    uint32_t max_dirty, D;
    size_t elem_bytes;
    uint8_t *pinned_buf;
    size_t pinned_cap;
    bool pinned_is_cu;
    CUevent ev_d2h;
    /* ev_d2h was recorded after D2H copies reading the shared GPU gather buffer: the next gather
     * (or a recovery H2D into the same buffer) must be ordered after it. */
    bool ev_pending;
} RtEtbeDeltaSlot;

/* Per-context Elastic Giant-TBE state hanging off st->etbe_state (never a process global), so each
 * in-process FFI context owns its own module, scratch, GPU gather buffer, and delta writer. */
typedef struct RtEtbeState {
    RtState *st;
    bool loaded;
    CUmodule mod;
    CUcontext ctx;
    CUfunction fn[ETBE_NFN];
    CUdeviceptr scratch_ptr, gather_ptr;
    size_t scratch_cap, gather_cap;
    bool dckpt_init;
    CUstream copy_stream;
    CUevent ev_compute;
    CUresult (*cuMemHostAlloc)(void **, size_t, unsigned int);
    CUresult (*cuMemFreeHost)(void *);
    RtEtbeDeltaSlot dslots[2];
    int next_slot;
    pthread_t writer_tid;
    pthread_mutex_t mu;
    pthread_cond_t cv_work, cv_done;
    bool mu_init, thread_started, thread_stop;
    int q_slots[2], q_head, q_count;
    bool slot_busy[2];
    char last_err[192];
    uint64_t total_snaps;
    double last_snap_ms, last_disk_ms;
} RtEtbeState;

/* Process-wide delta temp-file sequence: unique temp names across concurrent in-process contexts. */
static _Atomic unsigned long long g_etbe_tmp_seq = 0;

/* True when st drives a live (non-mock) CUDA context, the only state in which driver calls are legal. */
static bool rt_etbe_cu_live(const RtState *st) {
    return st != NULL && st->is_cuda && st->cu.loaded && !st->cu.is_mock;
}

static inline RtEtbeSlotDesc rt_etbe_slot_desc(const RtSlot *s) {
    RtEtbeSlotDesc d;
    (void)w11_oe_etbe_slot_desc(s ? 1 : 0, (s && s->is_cuda) ? 1 : 0, s ? (int64_t)s->dtype : 0,
                                s ? s->numel : 0, s ? (int64_t)s->dev_ptr : 0, (uint8_t *)&d, (int64_t)sizeof(d));
    return d;
}

static inline int64_t rt_etbe_f64_bits(double v) {
    int64_t b = 0;
    memcpy(&b, &v, sizeof(b));
    return b;
}

/* Returns st's ETBE state, creating it on first use when create is set (NULL on OOM or when absent). */
static RtEtbeState *rt_etbe_state(RtState *st, bool create) {
    RtEtbeState *E = (RtEtbeState *)st->etbe_state;
    if (E != NULL || !create) return E;
    E = (RtEtbeState *)calloc(1, sizeof(*E));
    if (!E) return NULL;
    E->st = st;
    st->etbe_state = E;
    return E;
}

static double rt_etbe_now_ms(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec * 1000.0 + (double)ts.tv_nsec * 1e-6;
}

/* Exact EINTR-safe full write (is_write=true) or pread (is_write=false at offset off). */
static bool rt_etbe_io_fd(int fd, uint8_t *buf, size_t n, bool is_write, off_t off) {
    size_t done = 0;
    while (done < n) {
        ssize_t r = is_write ? write(fd, buf + done, n - done)
                             : pread(fd, buf + done, n - done, off + (off_t)done);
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
    if (!rt_etbe_cu_live(st)) { rt_op_errf(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "ETBE requires live CUDA runtime"); return NULL; }
    RtEtbeState *E = rt_etbe_state(st, true);
    if (!E) { rt_op_errf(errcode, errbuf, errsz, "ERR_OOM", "ETBE state allocation failed"); return NULL; }
    if (E->loaded && E->mod) {
        if (E->ctx == st->cu.ctx) return E;
        rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "ETBE state is bound to a different CUDA context"); return NULL;
    }
    if (st->cu.is_capturing) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "ETBE module must be loaded before CUDA Graph capture (call ETBE_PREPARE)");
        return NULL;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    rt_op_errf(errcode, errbuf, errsz, "ERR_NO_CUDA", "ETBE built without generated PTX overlay"); return NULL;
#else
    static const char *const k_syms[ETBE_NFN] = {
        "etbe_init_tables_bf16", "etbe_init_tables_f32", "etbe_fwd_bf16_warp", "etbe_fwd_f32_warp",
        "etbe_bwd_emit_pairs", "etbe_rs_hist", "etbe_rs_scan", "etbe_rs_scatter",
        "etbe_bwd_find_runs", "etbe_bwd_update_bf16_warp", "etbe_bwd_update_f32_warp",
        "etbe_unpack_var_bf16", "etbe_unpack_var_f32", "etbe_pack_var_bf16", "etbe_pack_var_f32",
        "etbe_scale_inplace_f32", "etbe_scale_inplace_bf16",
        "etbe_ln_res_fwd_bf16", "etbe_ln_res_fwd_f32", "etbe_ln_res_bwd_bf16", "etbe_ln_res_bwd_f32",
        "etbe_gather_dirty_bf16", "etbe_gather_dirty_f32", "etbe_scatter_dirty_bf16", "etbe_scatter_dirty_f32"
    };
    CUmodule mod = NULL;
    CUresult cr = st->cu.cuModuleLoadDataEx(&mod, RT_ETBE_PTX, 0, NULL, NULL);
    if (cr != CUDA_SUCCESS || !mod) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "ETBE cuModuleLoadData failed (%d)", (int)cr); return NULL;
    }
    for (int i = 0; i < ETBE_NFN; ++i) {
        cr = st->cu.cuModuleGetFunction(&E->fn[i], mod, k_syms[i]);
        if (cr != CUDA_SUCCESS || !E->fn[i]) {
            st->cu.cuModuleUnload(mod);
            rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "ETBE missing kernel %s (%d)", k_syms[i], (int)cr); return NULL;
        }
    }
    E->mod = mod; E->ctx = st->cu.ctx; E->loaded = true;
    return E;
#endif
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

static bool rt_etbe_ensure_devbuf(RtState *st, RtEtbeState *E, CUdeviceptr *ptr, size_t *cap, size_t need, bool quiesce,
                                  const char *tag, char *errcode, char *errbuf, size_t errsz) {
    int64_t psz = w11_oe_etbe_devbuf_plan((int64_t)need, (int64_t)*cap, *ptr ? 1 : 0, st->cu.is_capturing ? 1 : 0);
    if (psz <= 0) {
        if (psz == 0) return true;
        if (psz == -1) return rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                                         "ETBE %s cannot grow during CUDA Graph capture (need=%zu cap=%zu)", tag, need, *cap);
        return rt_op_errf(errcode, errbuf, errsz, "ERR_OOM", "ETBE %s alloc failed (%zu bytes)", tag, need);
    }
    if (*ptr) { if (quiesce) rt_etbe_quiesce(st, E); else (void)rt_cuda_sync(st); st->cu.cuMemFree_v2(*ptr); *ptr = 0; *cap = 0; }
    if (st->cu.cuMemAlloc_v2(ptr, (size_t)psz) != CUDA_SUCCESS) {
        *ptr = 0;
        return rt_op_errf(errcode, errbuf, errsz, "ERR_OOM", "ETBE %s alloc failed (%zu bytes)", tag, (size_t)psz);
    }
    *cap = (size_t)psz; return true;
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

/* Writes one completed snapshot slot to disk (temp file + atomic rename inside the guarded directory). */
static bool rt_etbe_write_slot(RtEtbeDeltaSlot *ds, char *err, size_t errsz) {
    uint64_t wp[9];
    if (w7_etbe_finalize_write_slot((uint8_t *)&ds->hdr, (int64_t)sizeof(ds->hdr),
                                    (const uint8_t *)ds->dense_sizes, (int64_t)sizeof(ds->dense_sizes),
                                    ds->pinned_buf, (int64_t)ds->pinned_cap,
                                    (int64_t)ds->max_dirty, (int64_t)ds->D, (int64_t)ds->elem_bytes,
                                    (uint8_t *)wp, (int64_t)sizeof(wp)) != 0) {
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
    bool ok = rt_etbe_io_fd(fd, (uint8_t *)&ds->hdr, sizeof(ds->hdr), true, 0) &&
              (wp[5] == 0 || rt_etbe_io_fd(fd, (uint8_t *)ds->dense_sizes, (size_t)wp[5], true, 0)) &&
              (wp[6] == 0 || rt_etbe_io_fd(fd, ds->pinned_buf + wp[1], (size_t)wp[6], true, 0)) &&
              (wp[7] == 0 || rt_etbe_io_fd(fd, ds->pinned_buf + wp[2], (size_t)wp[7], true, 0)) &&
              (wp[8] == 0 || rt_etbe_io_fd(fd, ds->pinned_buf + wp[3], (size_t)wp[8], true, 0)) &&
              (ds->hdr.dense_total_bytes == 0 ||
               rt_etbe_io_fd(fd, ds->pinned_buf + wp[4], (size_t)ds->hdr.dense_total_bytes, true, 0));
    if (!ok) snprintf(err, errsz, "write delta payload failed (errno=%d)", errno);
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

static inline int rt_etbe_qop(RtEtbeState *E, int md, int sv) {
    int64_t qo[2] = { 0 };
    int r = (int)w11_oe_etbe_dckpt_qop(md, (uint8_t *)E->q_slots, (int64_t)sizeof(E->q_slots),
                                       E->q_head, E->q_count, sv, (uint8_t *)qo, 16);
    if (r >= 0) { E->q_head = (int)qo[0]; E->q_count = (int)qo[1]; }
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
        if (E->thread_stop && E->q_count == 0) { pthread_mutex_unlock(&E->mu); break; }
        int sidx = rt_etbe_qop(E, 0, 0);
        pthread_mutex_unlock(&E->mu);

        RtEtbeDeltaSlot *ds = &E->dslots[sidx];
        double t0 = rt_etbe_now_ms();
        bool ok = true;
        char err[192] = { 0 };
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
    if (pinned_bytes == 0 || pinned_bytes > RT_ETBE_MAX_PINNED || st->cu.is_capturing)
        return rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                          "ETBE_DELTA_CKPT_INIT: invalid pinned_bytes (%zu) or capturing", pinned_bytes);
    RtEtbeState *E = rt_etbe_state(st, true);
    if (!E) return rt_op_errf(errcode, errbuf, errsz, "ERR_OOM", "ETBE state allocation failed");
    if (!E->mu_init) {
        pthread_mutex_init(&E->mu, NULL); pthread_cond_init(&E->cv_work, NULL); pthread_cond_init(&E->cv_done, NULL);
        E->q_head = 0; E->q_count = 0; E->mu_init = true;
    }
    if (!E->dckpt_init) {
        if (rt_etbe_cu_live(st)) {
            if (!st->cu.dl_handle || !st->cu.cuStreamCreate || !st->cu.cuEventCreate || !st->cu.cuEventRecord ||
                !st->cu.cuStreamWaitEvent || !st->cu.cuEventSynchronize)
                return rt_op_errf(errcode, errbuf, errsz, "ERR_UNSUPPORTED",
                                  "ETBE_DELTA_CKPT_INIT: CUDA stream/event entry points unavailable");
            void *sym_a = dlsym(st->cu.dl_handle, "cuMemHostAlloc"), *sym_f = dlsym(st->cu.dl_handle, "cuMemFreeHost");
            memcpy(&E->cuMemHostAlloc, &sym_a, sizeof(sym_a)); memcpy(&E->cuMemFreeHost, &sym_f, sizeof(sym_f));
            /* CU_STREAM_NON_BLOCKING, CU_EVENT_DISABLE_TIMING, CU_EVENT_BLOCKING_SYNC|DISABLE_TIMING. */
            if (st->cu.cuStreamCreate(&E->copy_stream, 1u) != CUDA_SUCCESS ||
                st->cu.cuEventCreate(&E->ev_compute, 2u) != CUDA_SUCCESS ||
                st->cu.cuEventCreate(&E->dslots[0].ev_d2h, 3u) != CUDA_SUCCESS ||
                st->cu.cuEventCreate(&E->dslots[1].ev_d2h, 3u) != CUDA_SUCCESS) {
                rt_etbe_dckpt_release_cuda(st, E);
                return rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA",
                                  "ETBE_DELTA_CKPT_INIT: copy stream/event creation failed");
            }
        }
        E->dckpt_init = true;
    }
    /* Wait for in-flight writers before resizing pinned buffers. */
    pthread_mutex_lock(&E->mu);
    while (E->slot_busy[0] || E->slot_busy[1]) pthread_cond_wait(&E->cv_done, &E->mu);
    pthread_mutex_unlock(&E->mu);
    for (int s = 0; s < 2; ++s) {
        RtEtbeDeltaSlot *ds = &E->dslots[s];
        if (ds->pinned_buf && ds->pinned_cap >= pinned_bytes) continue;
        rt_etbe_free_pinned(st, E, ds);
        void *p = NULL;
        bool is_cu = E->cuMemHostAlloc && rt_etbe_cu_live(st) &&
                     E->cuMemHostAlloc(&p, pinned_bytes, 0u) == CUDA_SUCCESS && p != NULL;
        if (!is_cu) p = malloc(pinned_bytes);
        if (!p) return rt_op_errf(errcode, errbuf, errsz, "ERR_OOM",
                                  "ETBE_DELTA_CKPT_INIT: failed allocating %zu bytes", pinned_bytes);
        ds->pinned_buf = (uint8_t *)p; ds->pinned_cap = pinned_bytes; ds->pinned_is_cu = is_cu;
    }
    if (!E->thread_started) {
        E->thread_stop = false;
        if (pthread_create(&E->writer_tid, NULL, rt_etbe_delta_writer_main, E) != 0)
            return rt_op_errf(errcode, errbuf, errsz, "ERR_IO", "ETBE_DELTA_CKPT_INIT: failed spawning writer thread");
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
        while (E->slot_busy[0] || E->slot_busy[1] || E->q_count > 0) pthread_cond_wait(&E->cv_done, &E->mu);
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

/* -------------------------------------------------------------------------
 * RPC helpers & handlers: 1 = handled OK, -1 = handled ERROR
 * ------------------------------------------------------------------------- */
#define RT_ETBE_FAIL(code, ...)                    \
    do {                                           \
        strcpy(errcode, (code));                   \
        snprintf(errbuf, errsz, __VA_ARGS__);      \
        return -1;                                 \
    } while (0)
#define RT_ETBE_ARGS RtState *st, char **toks, int ntoks, char *payload, size_t payload_sz, \
                     char *errcode, char *errbuf, size_t errsz

static bool rt_etbe_parse_f64(const char *tok, double *out) {
    char *ep = NULL; double v = strtod(tok, &ep);
    if (!ep || ep == tok || *ep != '\0' || !isfinite(v)) return false;
    *out = v; return true;
}
static bool rt_etbe_parse_u64s(char **toks, int off, int n, uint64_t *out) {
    for (int i = 0; i < n; ++i) if (!rt_parse_u64(toks[off + i], &out[i])) return false;
    return true;
}
static bool rt_etbe_parse_ints(char **toks, int off, int n, int *out) {
    for (int i = 0; i < n; ++i) if (!rt_parse_int(toks[off + i], &out[i])) return false;
    return true;
}
static void rt_etbe_lookup_descs(RtState *st, const uint64_t *hs, int n, RtSlot **slots, RtEtbeSlotDesc *descs) {
    for (int i = 0; i < n; ++i) { slots[i] = hs[i] ? rt_lookup_handle(st, hs[i]) : NULL; descs[i] = rt_etbe_slot_desc(slots[i]); }
}

static RtDistGroup *rt_etbe_nccl_pg(RtState *st, int pg_id, int ew, const char *verb,
                                    char *ec, char *eb, size_t ez) {
    int64_t fl = (st->cu.is_capturing ? 1 : 0) | (rt_etbe_cu_live(st) ? 2 : 0);
    int64_t rc = w11_oe_etbe_nccl_pg_check(fl | 60, ew, ew > 0 ? ew : 1);
    if (rc < 0) {
        strcpy(ec, rc == -1 ? "ERR_INVALID_ARG" : "ERR_UNSUPPORTED");
        snprintf(eb, ez, rc == -1 ? "%s is not allowed during CUDA Graph capture"
                                  : "ETBE requires live CUDA runtime", verb);
        return NULL;
    }
    RtDistGroup *pg = rt_dist_get_group(pg_id, ec, eb, ez);
    if (!pg) return NULL;
    fl |= (pg->is_nccl ? 4 : 0) | (pg->nccl_comm ? 8 : 0) | (g_nccl.loaded ? 16 : 0);
    if (w11_oe_etbe_nccl_pg_check(fl | 32, ew, pg->world_size) < 0) {
        strcpy(ec, "ERR_INVALID_ARG"); snprintf(eb, ez, "%s requires active nccl pg", verb);
        return NULL;
    }
    rt_nccl_p2p_resolve(st);
    fl |= (g_nccl_p2p.ncclGroupStart && g_nccl_p2p.ncclGroupEnd &&
           g_nccl_p2p.ncclSend && g_nccl_p2p.ncclRecv) ? 32 : 0;
    if (w11_oe_etbe_nccl_pg_check(fl, ew, pg->world_size) < 0) {
        strcpy(ec, "ERR_UNSUPPORTED"); snprintf(eb, ez, "%s requires NCCL P2P symbols", verb);
        return NULL;
    }
    return pg;
}

/* ETBE_PREPARE [scratch_bytes] */
static int rt_etbe_h_prepare(RT_ETBE_ARGS) {
    uint64_t sb = 0;
    if (ntoks > 4 || (ntoks == 4 && !rt_parse_u64(toks[3], &sb)))
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_PREPARE expects optional [scratch_bytes]");
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    if (!E) return -1;
    if (sb > (uint64_t)SIZE_MAX / 2u) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_PREPARE: scratch_bytes too large");
    if (sb > 0 && !rt_etbe_ensure_devbuf(st, E, &E->scratch_ptr, &E->scratch_cap, (size_t)sb, false, "scratch",
                                         errcode, errbuf, errsz))
        return -1;
    snprintf(payload, payload_sz, "%zu", E->scratch_cap);
    return 1;
}

static int rt_etbe_h_init_tables(RT_ETBE_ARGS) {
    (void)payload; (void)payload_sz;
    uint64_t th = 0, grow_off = 0, n_rows = 0, seed = 0;
    int D = 0;
    double scale_d = 0.0;
    if (ntoks != 9 || !rt_parse_u64(toks[3], &th) || !rt_parse_u64(toks[4], &grow_off) ||
        !rt_parse_u64(toks[5], &n_rows) || !rt_parse_int(toks[6], &D) || D <= 0 ||
        !rt_parse_u64(toks[7], &seed) || !rt_etbe_parse_f64(toks[8], &scale_d))
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_INIT_TABLES bad args");
    RtSlot *tw = rt_lookup_handle(st, th);
    RtEtbeSlotDesc sd = rt_etbe_slot_desc(tw);
    int64_t blks = w7_etbe_plan_init_tables((int64_t)n_rows, D, (int64_t)sd.flags, (int64_t)sd.dtype, sd.numel);
    if (blks < 0) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_INIT_TABLES invalid slot/bounds");
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    if (!E) return -1;
    if (blks == 0) return 1;
    uint32_t Du = (uint32_t)D;
    float scf = (float)scale_d;
    CUdeviceptr pt = tw->dev_ptr;
    void *params[6] = { &pt, &grow_off, &n_rows, &Du, &seed, &scf };
    CUfunction fn = E->fn[tw->dtype == DT_BF16 ? ETBE_FN_INIT_BF16 : ETBE_FN_INIT_F32];
    return rt_etbe_launch(st, fn, (unsigned)blks, 1u, 1u, 256u, params, "INIT_TABLES", errcode, errbuf, errsz) ? 1 : -1;
}

static int rt_etbe_h_fwd(RT_ETBE_ARGS) {
    (void)payload; (void)payload_sz;
    uint64_t hs[6], pl[3];
    int iv[6];
    if (ntoks != 15 || !rt_etbe_parse_u64s(toks, 3, 6, hs) || !rt_etbe_parse_ints(toks, 9, 6, iv))
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_FWD bad args");
    RtSlot *sl[6];
    RtEtbeSlotDesc sd[6];
    uint64_t ord[6] = { hs[0], hs[1], hs[2], hs[3], hs[5], hs[4] };
    rt_etbe_lookup_descs(st, ord, 6, sl, sd);
    int64_t rc = w7_etbe_plan_fwd(iv[0], iv[1], iv[2], iv[3], iv[4], iv[5], hs[4] != 0,
                                  (const uint8_t *)sd, (int64_t)sizeof(sd), (uint8_t *)pl, (int64_t)sizeof(pl));
    if (rc < 0) RT_ETBE_FAIL(rc == -1 ? "ERR_PARSE" : "ERR_INVALID_ARG", "ETBE_FWD invalid args/slots/bounds (%d)", (int)rc);
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    if (!E) return -1;
    CUdeviceptr pt = sl[0]->dev_ptr, pro = sl[1]->dev_ptr, pix = sl[2]->dev_ptr, pbo = sl[3]->dev_ptr,
                pout = sl[4]->dev_ptr, ppsw = sl[5] ? sl[5]->dev_ptr : (CUdeviceptr)0;
    uint32_t Bu = (uint32_t)iv[0], Tu = (uint32_t)iv[1], Du = (uint32_t)iv[2], oFu = (uint32_t)iv[3],
             oFoffu = (uint32_t)iv[4], mu = (uint32_t)iv[5], nnzu = (uint32_t)sl[2]->numel, lgu = (uint32_t)pl[1];
    uint64_t total_rows = pl[0];
    void *params[15] = { &pt, &pro, &pix, &pbo, &ppsw, &pout, &Bu, &Tu, &Du, &oFu, &oFoffu,
                         &mu, &total_rows, &nnzu, &lgu };
    CUfunction fn = E->fn[sl[0]->dtype == DT_BF16 ? ETBE_FN_FWD_BF16 : ETBE_FN_FWD_F32];
    return rt_etbe_launch(st, fn, (unsigned)pl[2], 1u, 1u, 256u, params, "FWD", errcode, errbuf, errsz) ? 1 : -1;
}

static int rt_etbe_h_bwd_update(RT_ETBE_ARGS) {
    (void)payload; (void)payload_sz;
    uint64_t hs[9], pl[16];
    int iv[7];
    double lr_d = 0.0, eps_d = 0.0, wd_d = 0.0;
    if (ntoks != 22 || !rt_etbe_parse_u64s(toks, 3, 9, hs) || !rt_etbe_parse_ints(toks, 12, 7, iv) ||
        !rt_etbe_parse_f64(toks[19], &lr_d) || !rt_etbe_parse_f64(toks[20], &eps_d) ||
        !rt_etbe_parse_f64(toks[21], &wd_d))
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_BWD_UPDATE bad args");
    RtSlot *sl[9];
    RtEtbeSlotDesc sd[9];
    uint64_t ord[9] = { hs[0], hs[1], hs[2], hs[3], hs[4], hs[6], hs[5], hs[7], hs[8] };
    rt_etbe_lookup_descs(st, ord, 9, sl, sd);
    int64_t req[11] = {
        iv[0], iv[1], iv[2], iv[3], iv[4], iv[5], iv[6],
        rt_etbe_f64_bits(lr_d), rt_etbe_f64_bits(eps_d), rt_etbe_f64_bits(wd_d),
        (int64_t)((hs[5] ? 1ULL : 0ULL) | (hs[7] ? 2ULL : 0ULL) | (hs[8] ? 4ULL : 0ULL))
    };
    int64_t rc = w7_etbe_plan_bwd((const uint8_t *)req, (int64_t)sizeof(req), (const uint8_t *)sd,
                                  (int64_t)sizeof(sd), (uint8_t *)pl, (int64_t)sizeof(pl));
    if (rc < 0) RT_ETBE_FAIL(rc >= -2 ? "ERR_PARSE" : "ERR_INVALID_ARG", "ETBE_BWD_UPDATE invalid args/slots (%d)", (int)rc);
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    if (!E) return -1;
    if (pl[1] == 0) {
        if (sl[8] && st->cu.cuMemsetD32Async(sl[8]->dev_ptr, 0u, 1u, st->cu.stream) != CUDA_SUCCESS)
            RT_ETBE_FAIL("ERR_CUDA", "ETBE_BWD_UPDATE memset failed");
        return 1;
    }
    if (!rt_etbe_ensure_devbuf(st, E, &E->scratch_ptr, &E->scratch_cap, (size_t)pl[11], false, "scratch",
                               errcode, errbuf, errsz))
        return -1;
    CUdeviceptr base = E->scratch_ptr, kin = base, kout = base + pl[5], vin = base + pl[6], vout = base + pl[7];
    CUdeviceptr rstarts = base + pl[8], hist = base + pl[9], p_nruns = sl[8] ? sl[8]->dev_ptr : (base + pl[10]);
    CUdeviceptr p_drows = sl[7] ? sl[7]->dev_ptr : (CUdeviceptr)0;
    /* Fill kin with the 0xFFFFFFFF skip sentinel (invalid slots sort last), zero vin, and zero n_runs. */
    if (st->cu.cuMemsetD32Async(kin, 0xFFFFFFFFu, (size_t)pl[1], st->cu.stream) != CUDA_SUCCESS ||
        st->cu.cuMemsetD32Async(vin, 0u, (size_t)pl[1] * 2u, st->cu.stream) != CUDA_SUCCESS ||
        st->cu.cuMemsetD32Async(p_nruns, 0u, 1u, st->cu.stream) != CUDA_SUCCESS)
        RT_ETBE_FAIL("ERR_CUDA", "ETBE_BWD_UPDATE memset failed");
    CUdeviceptr pro = sl[2]->dev_ptr, pix = sl[3]->dev_ptr, pbo = sl[4]->dev_ptr,
                ppsw = sl[6] ? sl[6]->dev_ptr : (CUdeviceptr)0;
    uint32_t Bu = (uint32_t)iv[0], Tu = (uint32_t)iv[1], Du = (uint32_t)iv[2], oFu = (uint32_t)iv[3],
             oFoffu = (uint32_t)iv[4], mu = (uint32_t)iv[5], optu = (uint32_t)iv[6],
             nnzu = (uint32_t)pl[1], ntiles = (uint32_t)pl[4], tr32 = (uint32_t)pl[0], lgu = (uint32_t)pl[15];
    uint64_t total_rows = pl[0];
    void *pe[13] = { &pro, &pix, &pbo, &ppsw, &kin, &vin, &Bu, &Tu, &oFu, &oFoffu, &mu, &total_rows, &nnzu };
    if (!rt_etbe_launch(st, E->fn[ETBE_FN_EMIT_PAIRS], (unsigned)pl[12], 1u, 1u, 256u, pe, "emit_pairs",
                        errcode, errbuf, errsz))
        return -1;
    for (uint32_t p = 0; p < (uint32_t)pl[3]; ++p) {
        uint32_t shift = p * 8u;
        void *ph[4] = { &kin, &hist, &nnzu, &shift };
        void *ps[2] = { &hist, &ntiles };
        void *pc[7] = { &kin, &vin, &kout, &vout, &hist, &nnzu, &shift };
        if (!rt_etbe_launch(st, E->fn[ETBE_FN_RS_HIST], ntiles, 1u, 1u, 256u, ph, "rs_hist", errcode, errbuf, errsz) ||
            !rt_etbe_launch(st, E->fn[ETBE_FN_RS_SCAN], 1u, 1u, 1u, 256u, ps, "rs_scan", errcode, errbuf, errsz) ||
            !rt_etbe_launch(st, E->fn[ETBE_FN_RS_SCATTER], ntiles, 1u, 1u, 256u, pc, "rs_scatter", errcode, errbuf, errsz))
            return -1;
        CUdeviceptr tk = kin, tv = vin;
        kin = kout;
        vin = vout;
        kout = tk;
        vout = tv;
    }
    void *pf[6] = { &kin, &rstarts, &p_drows, &p_nruns, &nnzu, &tr32 };
    if (!rt_etbe_launch(st, E->fn[ETBE_FN_FIND_RUNS], (unsigned)pl[13], 1u, 1u, 256u, pf, "find_runs",
                        errcode, errbuf, errsz))
        return -1;
    CUdeviceptr pt = sl[0]->dev_ptr, pacc = sl[1]->dev_ptr, pdout = sl[5]->dev_ptr;
    float lrf = (float)lr_d, epsf = (float)eps_d, wdf = (float)wd_d;
    void *pu[14] = { &pt, &pacc, &kin, &vin, &rstarts, &p_nruns, &pdout, &nnzu, &Du, &optu, &lrf, &epsf, &wdf, &lgu };
    CUfunction fnu = E->fn[sl[0]->dtype == DT_BF16 ? ETBE_FN_UPD_BF16 : ETBE_FN_UPD_F32];
    return rt_etbe_launch(st, fnu, (unsigned)pl[14], 1u, 1u, 128u, pu, "bwd_update", errcode, errbuf, errsz) ? 1 : -1;
}

/* ETBE_ALLTOALLV <pg_id> <send_h> <recv_h> <wait_eid> <done_eid> <W> <scnt> <soff> <rcnt> <roff> */
static int rt_etbe_h_alltoallv(RT_ETBE_ARGS) {
    (void)payload;
    (void)payload_sz;
    int pg_id = -1, wait_eid = 0, done_eid = 0, W = 0;
    uint64_t send_h = 0, recv_h = 0;
    if (ntoks != 13 || !rt_parse_int(toks[3], &pg_id) || !rt_parse_u64(toks[4], &send_h) ||
        !rt_parse_u64(toks[5], &recv_h) || !rt_parse_int(toks[6], &wait_eid) ||
        !rt_parse_int(toks[7], &done_eid) || !rt_parse_int(toks[8], &W) || W < 1 || W > RT_ETBE_MAX_WORLD)
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_ALLTOALLV bad args");
    if (st->cu.is_capturing) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_ALLTOALLV is not allowed during CUDA Graph capture");
    uint64_t scnt[RT_ETBE_MAX_WORLD], soff[RT_ETBE_MAX_WORLD], rcnt[RT_ETBE_MAX_WORLD], roff[RT_ETBE_MAX_WORLD];
    if (w7_etbe_parse_u64_csv((const uint8_t *)toks[9], (int64_t)strlen(toks[9]), W, (uint8_t *)scnt, sizeof(scnt)) < 0 ||
        w7_etbe_parse_u64_csv((const uint8_t *)toks[10], (int64_t)strlen(toks[10]), W, (uint8_t *)soff, sizeof(soff)) < 0 ||
        w7_etbe_parse_u64_csv((const uint8_t *)toks[11], (int64_t)strlen(toks[11]), W, (uint8_t *)rcnt, sizeof(rcnt)) < 0 ||
        w7_etbe_parse_u64_csv((const uint8_t *)toks[12], (int64_t)strlen(toks[12]), W, (uint8_t *)roff, sizeof(roff)) < 0)
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_ALLTOALLV bad count/offset CSV");
    RtDistGroup *pg = rt_etbe_nccl_pg(st, pg_id, W, "ETBE_ALLTOALLV", errcode, errbuf, errsz);
    if (!pg) return -1;
    RtCudaStreamsState *ss = rt_streams_ensure(st, errcode, errbuf, errsz);
    if (!ss || !rt_streams_check_event_opt(ss, wait_eid, "wait", errcode, errbuf, errsz) ||
        !rt_streams_check_event_opt(ss, done_eid, "done", errcode, errbuf, errsz))
        return -1;
    RtSlot *in = rt_lookup_handle(st, send_h), *out = rt_lookup_handle(st, recv_h);
    ncclDataType_t ndt = ncclFloat32;
    if (!in || !out || !in->is_cuda || !out->is_cuda || in == out || in->dtype != out->dtype || !rt_dtype_to_nccl(in->dtype, &ndt))
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_ALLTOALLV requires distinct matching CUDA slots");
    int r = pg->rank;
    int64_t prc = w7_etbe_plan_alltoallv(W, r, in->numel, out->numel, (const uint8_t *)scnt, sizeof(scnt),
                                         (const uint8_t *)soff, sizeof(soff), (const uint8_t *)rcnt, sizeof(rcnt),
                                         (const uint8_t *)roff, sizeof(roff));
    if (prc < 0) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_ALLTOALLV slice/self bounds error (%d)", (int)prc);
    if (!rt_fx_audit_prepare(st, pg, errcode, errbuf, errsz) ||
        !rt_streams_ensure_lane(st, ss, pg_id, errcode, errbuf, errsz))
        return -1;
    RtCommLane *L = &ss->lanes[pg_id];
    if (!rt_streams_wait_event_on(st, ss, L->stream, wait_eid, errcode, errbuf, errsz)) return -1;
    ss->comm_seq++;
    L->seq++;
    bool has_work = scnt[r] > 0;
    for (int k = 1; !has_work && k < W; ++k)
        has_work = scnt[(r + k) % W] > 0 || rcnt[(r - k + W) % W] > 0;
    if (has_work) rt_streams_lane_mark(st, ss, pg_id);
    CUstream cstream = L->stream;
    size_t esz = rt_dtype_size(in->dtype);
    if (scnt[r] > 0 && st->cu.cuMemcpyDtoDAsync_v2(out->dev_ptr + (CUdeviceptr)(roff[r] * esz),
                                                   in->dev_ptr + (CUdeviceptr)(soff[r] * esz),
                                                   (size_t)scnt[r] * esz, cstream) != CUDA_SUCCESS)
        RT_ETBE_FAIL("ERR_CUDA", "ETBE_ALLTOALLV self copy failed");
    if (W > 1) {
        const uint8_t *sb = (const uint8_t *)(uintptr_t)in->dev_ptr;
        uint8_t *rb = (uint8_t *)(uintptr_t)out->dev_ptr;
        bool started = (g_nccl_p2p.ncclGroupStart() == ncclSuccess);
        bool ok = started;
        for (int k = 1; ok && k < W; ++k) {
            int to = (r + k) % W, from = (r - k + W) % W;
            if (scnt[to] > 0 && g_nccl_p2p.ncclSend(sb + soff[to] * esz, (size_t)scnt[to], ndt, to, pg->nccl_comm, cstream) != ncclSuccess)
                ok = false;
            if (ok && rcnt[from] > 0 && g_nccl_p2p.ncclRecv(rb + roff[from] * esz, (size_t)rcnt[from], ndt, from, pg->nccl_comm, cstream) != ncclSuccess)
                ok = false;
        }
        if (started && g_nccl_p2p.ncclGroupEnd() != ncclSuccess) ok = false;
        if (!ok) {
            rt_nccl_abort_comm(pg);
            RT_ETBE_FAIL(st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL", "ETBE_ALLTOALLV NCCL failed");
        }
    }
    rt_streams_note_group_op(st, ss, pg_id);
    return rt_streams_record_done_on_lane(st, ss, pg_id, done_eid, errcode, errbuf, errsz) ? 1 : -1;
}

/* ETBE_SHARD_UNPACK_VAR / ETBE_SHARD_PACK_VAR */
static int rt_etbe_h_shard_var(RT_ETBE_ARGS, bool is_pack) {
    (void)payload; (void)payload_sz;
    const char *verb = is_pack ? "ETBE_SHARD_PACK_VAR" : "ETBE_SHARD_UNPACK_VAR";
    uint64_t hs[2];
    int iv[5];
    double sd = 1.0;
    if (ntoks != (is_pack ? 14 : 13) || !rt_etbe_parse_u64s(toks, 3, 2, hs) || !rt_etbe_parse_ints(toks, 5, 5, iv) ||
        (is_pack && !rt_etbe_parse_f64(toks[13], &sd)) ||
        !w11_oe_etbe_shard_args_check(is_pack ? 1 : 0, ntoks, iv[0], iv[1], iv[2], iv[3], iv[4]))
        RT_ETBE_FAIL("ERR_PARSE", "%s bad args", verb);
    RtEtbeVarMap vm = { 0 };
    if (w7_etbe_parse_u32_csv((const uint8_t *)toks[10], (int64_t)strlen(toks[10]), iv[4], (uint8_t *)vm.t_cnts, sizeof(vm.t_cnts)) < 0 ||
        w7_etbe_parse_u32_csv((const uint8_t *)toks[11], (int64_t)strlen(toks[11]), iv[4], (uint8_t *)vm.t_offs, sizeof(vm.t_offs)) < 0 ||
        w7_etbe_parse_u64_csv((const uint8_t *)toks[12], (int64_t)strlen(toks[12]), iv[4], (uint8_t *)vm.peer_offs, sizeof(vm.peer_offs)) < 0)
        RT_ETBE_FAIL("ERR_PARSE", "%s bad CSV metadata", verb);
    RtSlot *src = rt_lookup_handle(st, hs[0]), *dst = rt_lookup_handle(st, hs[1]);
    RtEtbeSlotDesc d0 = rt_etbe_slot_desc(src), d1 = rt_etbe_slot_desc(dst);
    if (!w11_oe_etbe_shard_slots_check((int64_t)d0.flags, (int64_t)d0.dtype, (int64_t)d1.flags, (int64_t)d1.dtype, src == dst ? 1 : 0))
        RT_ETBE_FAIL("ERR_INVALID_ARG", "%s requires distinct matching CUDA BF16/F32 slots", verb);
    bool is_bf = (src->dtype == DT_BF16);
    RtSlot *peer = is_pack ? dst : src, *full = is_pack ? src : dst;
    int64_t gx = w7_etbe_plan_shard_var((const uint8_t *)&vm, (int64_t)sizeof(vm), is_bf ? 1 : 0,
                                        (int64_t)src->dev_ptr, (int64_t)dst->dev_ptr, full->numel, peer->numel,
                                        iv[0], iv[1], iv[2], iv[3], iv[4]);
    if (gx < 0) RT_ETBE_FAIL("ERR_INVALID_ARG", "%s alignment/bounds/grid error (%d)", verb, (int)gx);
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    if (!E) return -1;
    if (gx == 0) return 1;
    CUdeviceptr psrc = src->dev_ptr, pdst = dst->dev_ptr;
    uint32_t Bu = (uint32_t)iv[0], Du = (uint32_t)iv[1], Fu = (uint32_t)iv[2], fou = (uint32_t)iv[3];
    float scale = (float)sd;
    void *params[8] = { &psrc, &pdst, &vm, &Bu, &Du, &Fu, &fou, &scale };
    int fidx = is_pack ? (is_bf ? ETBE_FN_PACK_BF16 : ETBE_FN_PACK_F32)
                       : (is_bf ? ETBE_FN_UNPACK_BF16 : ETBE_FN_UNPACK_F32);
    return rt_etbe_launch(st, E->fn[fidx], (unsigned)gx, (unsigned)iv[0], (unsigned)iv[4], 256u, params,
                          is_pack ? "PACK_VAR" : "UNPACK_VAR", errcode, errbuf, errsz) ? 1 : -1;
}

static int rt_etbe_h_scale(RT_ETBE_ARGS) {
    (void)payload; (void)payload_sz;
    uint64_t bh = 0;
    double sd = 0.0;
    if (ntoks != 5 || !rt_parse_u64(toks[3], &bh) || !rt_etbe_parse_f64(toks[4], &sd))
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_SCALE_INPLACE expects <buf_h> <scale>");
    RtSlot *s = rt_lookup_handle(st, bh);
    RtEtbeSlotDesc desc = rt_etbe_slot_desc(s);
    int64_t gx = w7_etbe_plan_scale((int64_t)desc.flags, (int64_t)desc.dtype, (int64_t)desc.dev_ptr, desc.numel);
    if (gx < 0) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_SCALE_INPLACE invalid/unaligned CUDA slot");
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    if (!E) return -1;
    if (gx == 0) return 1;
    CUdeviceptr pb = s->dev_ptr;
    uint64_t n = (uint64_t)s->numel;
    float scf = (float)sd;
    void *params[3] = { &pb, &n, &scf };
    CUfunction fn = E->fn[s->dtype == DT_BF16 ? ETBE_FN_SCALE_BF16 : ETBE_FN_SCALE_F32];
    return rt_etbe_launch(st, fn, (unsigned)gx, 1u, 1u, 256u, params, "SCALE_INPLACE", errcode, errbuf, errsz) ? 1 : -1;
}

static int rt_etbe_h_ln(RT_ETBE_ARGS, bool is_bwd) {
    (void)payload; (void)payload_sz;
    uint64_t hs[8];
    int iv[2];
    double eps_d = 0.0;
    if (!w11_oe_etbe_ln_args_check(is_bwd ? 1 : 0, ntoks, 1, 1, 1) || !rt_etbe_parse_u64s(toks, 3, 8, hs) ||
        !rt_etbe_parse_ints(toks, 11, 2, iv) ||
        !w11_oe_etbe_ln_args_check(is_bwd ? 1 : 0, ntoks, iv[0], iv[1],
                                   (is_bwd || (rt_etbe_parse_f64(toks[13], &eps_d) && eps_d > 0.0)) ? 1 : 0))
        RT_ETBE_FAIL("ERR_PARSE", is_bwd ? "ETBE_LN_RES_BWD bad args" : "ETBE_LN_RES_FWD bad args");
    RtSlot *sl[8];
    RtEtbeSlotDesc sd[8];
    rt_etbe_lookup_descs(st, hs, 8, sl, sd);
    int64_t om = is_bwd ? ((hs[6] ? 1 : 0) | (hs[7] ? 2 : 0)) : ((hs[1] ? 1 : 0) | (hs[4] ? 2 : 0));
    if (w7_etbe_plan_ln(is_bwd ? 1 : 0, iv[0], iv[1], is_bwd ? 0 : rt_etbe_f64_bits(eps_d), om,
                        (const uint8_t *)sd, (int64_t)sizeof(sd)) != 0)
        RT_ETBE_FAIL("ERR_INVALID_ARG", is_bwd ? "ETBE_LN_RES_BWD slot/bounds mismatch" : "ETBE_LN_RES_FWD slot/bounds mismatch");
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    if (!E) return -1;
    if (is_bwd && ((sl[6] && st->cu.cuMemsetD32Async(sl[6]->dev_ptr, 0u, (size_t)iv[1], st->cu.stream) != CUDA_SUCCESS) ||
                   (sl[7] && st->cu.cuMemsetD32Async(sl[7]->dev_ptr, 0u, (size_t)iv[1], st->cu.stream) != CUDA_SUCCESS)))
        RT_ETBE_FAIL("ERR_CUDA", "ETBE_LN_RES_BWD memset failed");
    CUdeviceptr p[8];
    for (int i = 0; i < 8; ++i) p[i] = sl[i] ? sl[i]->dev_ptr : 0;
    uint32_t ru = (uint32_t)iv[0], Du = (uint32_t)iv[1];
    float epsf = (float)eps_d;
    void *params[11] = { &p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &ru, &Du, &epsf };
    int fidx = is_bwd ? (sl[0]->dtype == DT_BF16 ? ETBE_FN_LN_BWD_BF16 : ETBE_FN_LN_BWD_F32)
                      : (sl[0]->dtype == DT_BF16 ? ETBE_FN_LN_FWD_BF16 : ETBE_FN_LN_FWD_F32);
    return rt_etbe_launch(st, E->fn[fidx], (unsigned)iv[0], 1u, 1u, 256u, params,
                          is_bwd ? "LN_RES_BWD" : "LN_RES_FWD", errcode, errbuf, errsz) ? 1 : -1;
}

/* ETBE_DELTA_CKPT_INIT <pinned_bytes> */
static int rt_etbe_h_dckpt_init(RT_ETBE_ARGS) {
    uint64_t pb = 0;
    if (ntoks != 4 || !rt_parse_u64(toks[3], &pb)) RT_ETBE_FAIL("ERR_PARSE", "ETBE_DELTA_CKPT_INIT expects <pinned_bytes>");
    if (pb > RT_ETBE_MAX_PINNED) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_INIT: invalid pinned_bytes");
    if (!rt_etbe_dckpt_ensure(st, (size_t)pb, errcode, errbuf, errsz)) return -1;
    RtEtbeState *E = rt_etbe_state(st, false);
    if (rt_etbe_cu_live(st) && !rt_etbe_ensure_devbuf(st, E, &E->gather_ptr, &E->gather_cap, (size_t)pb,
                                                      true, "gather", errcode, errbuf, errsz))
        return -1;
    snprintf(payload, payload_sz, "%zu %d", rt_etbe_pinned_cap(E), E->dslots[0].pinned_is_cu ? 1 : 0);
    return 1;
}

/* Enqueues the D2H copies of one snapshot on the copy stream (ordered after compute) and records ev_d2h. */
static bool rt_etbe_snap_d2h(RtState *st, RtEtbeState *E, RtEtbeDeltaSlot *ds, const RtEtbeSnapGeom *g,
                             RtSlot *dcnt, int max_dirty, RtSlot **dense, int n_dense) {
    CUstream cs = E->copy_stream;
    if (st->cu.cuEventRecord(E->ev_compute, st->cu.stream) != CUDA_SUCCESS ||
        st->cu.cuStreamWaitEvent(cs, E->ev_compute, 0u) != CUDA_SUCCESS ||
        st->cu.cuMemcpyDtoHAsync_v2(ds->pinned_buf, dcnt->dev_ptr, 4u, cs) != CUDA_SUCCESS)
        return false;
    if (max_dirty > 0) {
        CUdeviceptr gb = E->gather_ptr;
        if (st->cu.cuMemcpyDtoHAsync_v2(ds->pinned_buf + g->off_rows, gb + g->g_acc_sz, (size_t)max_dirty * 4u, cs) != CUDA_SUCCESS ||
            st->cu.cuMemcpyDtoHAsync_v2(ds->pinned_buf + g->off_acc, gb, (size_t)max_dirty * 4u, cs) != CUDA_SUCCESS ||
            st->cu.cuMemcpyDtoHAsync_v2(ds->pinned_buf + g->off_w, gb + g->g_acc_sz + g->g_rows_sz, (size_t)g->w_bytes, cs) != CUDA_SUCCESS)
            return false;
    }
    size_t doff = (size_t)g->off_dense;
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

/* ETBE_DELTA_CKPT_SNAP <path> <step> <rank> <world> <src_global_base> <tables_h> <row_acc_h> <dirty_rows_h>
 *                      <dirty_cnt_h> <max_dirty> <D> <n_dense> [<dense_h0> ...] */
static int rt_etbe_h_dckpt_snap(RT_ETBE_ARGS) {
    uint64_t step = 0, src_base = 0, hs[4], dense_total = 0;
    int rank = 0, world = 1, max_dirty = 0, D = 0, n_dense = 0;
    int64_t sc = (ntoks >= 15 && rt_parse_u64(toks[4], &step) && rt_parse_int(toks[5], &rank) &&
                  rt_parse_int(toks[6], &world) && rt_parse_u64(toks[7], &src_base) && rt_etbe_parse_u64s(toks, 8, 4, hs) &&
                  rt_parse_int(toks[12], &max_dirty) && rt_parse_int(toks[13], &D) && rt_parse_int(toks[14], &n_dense))
        ? w11_oe_etbe_snap_args_check(ntoks, rank, world, max_dirty, D, n_dense, st->cu.is_capturing ? 1 : 0) : -1;
    if (sc < 0) RT_ETBE_FAIL(sc == -1 ? "ERR_PARSE" : "ERR_INVALID_ARG",
                             sc == -1 ? "ETBE_DELTA_CKPT_SNAP bad args" : "ETBE_DELTA_CKPT_SNAP not allowed during capture");
    RtSlot *core_sl[4], *dense[RT_ETBE_MAX_DENSE];
    RtEtbeSlotDesc core_sd[4];
    rt_etbe_lookup_descs(st, hs, 4, core_sl, core_sd);
    uint64_t dmeta[RT_ETBE_MAX_DENSE * 2];
    for (int i = 0; i < n_dense; ++i) {
        uint64_t dh = 0;
        if (!rt_parse_u64(toks[15 + i], &dh)) {
            dense[i] = NULL;
            dmeta[2 * i] = 4u;
            dmeta[2 * i + 1] = 0u;
            continue;
        }
        dense[i] = rt_lookup_handle(st, dh);
        dmeta[2 * i] = dense[i] ? (1u | (dense[i]->is_cuda ? 2u : 0u)) : 0u;
        dmeta[2 * i + 1] = dense[i] ? (uint64_t)dense[i]->nbytes : 0u;
    }
    RtEtbeSnapGeom g;
    int64_t prc = w7_etbe_plan_snap(rank, world, max_dirty, D, n_dense, (const uint8_t *)core_sd,
                                    (int64_t)sizeof(core_sd), (const uint8_t *)dmeta, (int64_t)(n_dense * 16),
                                    (uint8_t *)&g, (int64_t)sizeof(g), (uint8_t *)&dense_total, 8);
    if (prc < 0) RT_ETBE_FAIL((prc == -1 || prc == -5) ? "ERR_PARSE" : "ERR_INVALID_ARG",
                              "ETBE_DELTA_CKPT_SNAP invalid args/slots (%d)", (int)prc);
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    if (!E) return -1;
    if (!E->dckpt_init || !E->thread_started || !E->copy_stream || rt_etbe_pinned_cap(E) < (size_t)g.need_pin) {
        size_t want = g.need_pin < (4u * 1024u * 1024u) ? (4u * 1024u * 1024u) : (size_t)g.need_pin;
        if (!rt_etbe_dckpt_ensure(st, want, errcode, errbuf, errsz)) return -1;
    }
    if (max_dirty > 0 && !rt_etbe_ensure_devbuf(st, E, &E->gather_ptr, &E->gather_cap,
                                                (size_t)(g.g_acc_sz + g.g_rows_sz + g.g_w_sz), true, "gather",
                                                errcode, errbuf, errsz))
        return -1;
    RtPathRef pref;
    const char *pcode = NULL, *pmsg = NULL;
    if (!rt_pg_resolve(st, toks[3], true, &pref, &pcode, &pmsg))
        RT_ETBE_FAIL(pcode ? pcode : "ERR_INVALID_ARG", "%s", pmsg ? pmsg : RT_PG_MSG_POLICY);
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
        uint64_t rb = (uint64_t)core_sl[0]->numel / (uint64_t)D;
        if ((uint64_t)core_sl[1]->numel < rb) rb = (uint64_t)core_sl[1]->numel;
        CUdeviceptr pt = core_sl[0]->dev_ptr, pacc = core_sl[1]->dev_ptr, pdr = core_sl[2]->dev_ptr,
                    pdc = core_sl[3]->dev_ptr, pacc_p = E->gather_ptr, prow_p = E->gather_ptr + g.g_acc_sz,
                    pw_p = E->gather_ptr + g.g_acc_sz + g.g_rows_sz;
        uint32_t mdu = (uint32_t)max_dirty, Du = (uint32_t)D;
        void *args[10] = { &pt, &pacc, &pdr, &pdc, &pw_p, &pacc_p, &prow_p, &mdu, &Du, &rb };
        CUfunction fg = E->fn[core_sl[0]->dtype == DT_BF16 ? ETBE_FN_GATHER_BF16 : ETBE_FN_GATHER_F32];
        if (!rt_etbe_launch(st, fg, (unsigned)max_dirty, 1u, 1u, 256u, args, "gather_dirty", errcode, errbuf, errsz)) {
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
    (void)w7_etbe_init_delta_hdr((uint8_t *)&ds->hdr, (int64_t)sizeof(ds->hdr), (int64_t)core_sl[0]->dtype,
                                 (int64_t)step, rank, world, D, (int64_t)src_base, n_dense, (int64_t)dense_total);
    ds->max_dirty = (uint32_t)max_dirty;
    ds->D = (uint32_t)D;
    ds->elem_bytes = (size_t)g.esz;
    for (int i = 0; i < n_dense; ++i) ds->dense_sizes[i] = (uint64_t)dense[i]->nbytes;
    if (!rt_etbe_snap_d2h(st, E, ds, &g, core_sl[3], max_dirty, dense, n_dense)) {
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
    E->total_snaps++; E->last_snap_ms = snap_ms;
    pthread_cond_signal(&E->cv_work);
    pthread_mutex_unlock(&E->mu);
    snprintf(payload, payload_sz, "%d %.3f", sidx, snap_ms);
    return 1;
}

/* ETBE_DELTA_CKPT_WAIT: blocks until every queued snapshot of this context is on disk. */
static int rt_etbe_h_dckpt_wait(RT_ETBE_ARGS) {
    (void)toks;
    (void)ntoks;
    RtEtbeState *E = rt_etbe_state(st, false);
    if (!E || !E->mu_init) {
        snprintf(payload, payload_sz, "done 0.000 0.000");
        return 1;
    }
    pthread_mutex_lock(&E->mu);
    while (E->thread_started && (E->slot_busy[0] || E->slot_busy[1] || E->q_count > 0))
        pthread_cond_wait(&E->cv_done, &E->mu);
    char ecopy[192];
    memcpy(ecopy, E->last_err, sizeof(ecopy));
    E->last_err[0] = '\0';
    double sm = E->last_snap_ms, dm = E->last_disk_ms;
    pthread_mutex_unlock(&E->mu);
    if (ecopy[0] != '\0') RT_ETBE_FAIL("ERR_IO", "ETBE_DELTA_CKPT_WAIT: %s", ecopy);
    snprintf(payload, payload_sz, "done %.3f %.3f", sm, dm);
    return 1;
}

/* ETBE_DELTA_CKPT_APPLY <path> <tables_h> <row_acc_h> <dst_global_base> <dst_row_cnt> <dst_local_off>
 *                       <D> <apply_dense_0_1> <n_dense> [<dense_h0> ...] */
static int rt_etbe_h_dckpt_apply(RT_ETBE_ARGS) {
    uint64_t uv[5], ap[9], body = 0;
    int iv[3];
    int64_t ac = (ntoks >= 12 && rt_etbe_parse_u64s(toks, 4, 5, uv) && rt_etbe_parse_ints(toks, 9, 3, iv))
        ? w11_oe_etbe_apply_args_check(ntoks, iv[0], iv[1], iv[2], st->cu.is_capturing ? 1 : 0) : -1;
    if (ac < 0) RT_ETBE_FAIL(ac == -1 ? "ERR_PARSE" : "ERR_INVALID_ARG",
                             ac == -1 ? "ETBE_DELTA_CKPT_APPLY bad args" : "ETBE_DELTA_CKPT_APPLY not allowed during capture");
    RtSlot *tw = rt_lookup_handle(st, uv[0]), *acc = rt_lookup_handle(st, uv[1]);
    if (!tw || !acc || !tw->is_cuda || !acc->is_cuda || (tw->dtype != DT_BF16 && tw->dtype != DT_F32) ||
        acc->dtype != DT_F32 ||
        w7_etbe_plan_apply(0, 0, iv[0], (int64_t)tw->dtype, tw->numel, acc->numel,
                           (int64_t)uv[2], (int64_t)uv[3], (int64_t)uv[4], (uint8_t *)ap, (int64_t)sizeof(ap)) != 0)
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_APPLY invalid slots or destination rows exceed local shard");
    RtSlot *dense[RT_ETBE_MAX_DENSE];
    uint64_t dense_nb[RT_ETBE_MAX_DENSE];
    for (int i = 0; i < iv[2]; ++i) {
        uint64_t dh = 0;
        if (!rt_parse_u64(toks[12 + i], &dh)) RT_ETBE_FAIL("ERR_PARSE", "ETBE_DELTA_CKPT_APPLY bad dense handle");
        dense[i] = rt_lookup_handle(st, dh);
        if (!dense[i] || !dense[i]->is_cuda) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_APPLY dense handle not CUDA");
        dense_nb[i] = (uint64_t)dense[i]->nbytes;
    }
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    if (!E) return -1;
    RtPathRef pref;
    const char *pcode = NULL, *pmsg = NULL;
    if (!rt_pg_resolve(st, toks[3], false, &pref, &pcode, &pmsg))
        RT_ETBE_FAIL(pcode ? pcode : "ERR_INVALID_ARG", "%s", pmsg ? pmsg : RT_PG_MSG_POLICY);
    int fd = rt_pg_open_read(&pref);
    rt_pg_release(&pref);
    if (fd < 0) RT_ETBE_FAIL("ERR_IO", "ETBE_DELTA_CKPT_APPLY open failed");
    struct stat sb;
    RtEtbeDeltaHeader hdr;
    bool ok = fstat(fd, &sb) == 0 && S_ISREG(sb.st_mode) && sb.st_size >= (off_t)sizeof(hdr) &&
              rt_etbe_io_fd(fd, (uint8_t *)&hdr, sizeof(hdr), false, 0) &&
              w7_etbe_validate_delta_hdr((const uint8_t *)&hdr, (int64_t)sizeof(hdr), (int64_t)sb.st_size,
                                         (int64_t)tw->dtype, iv[0], (uint8_t *)&body, 8) == 1;
    if (!ok) {
        close(fd);
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_APPLY header mismatch, size mismatch or corrupt");
    }
    uint8_t *buf = body ? (uint8_t *)malloc((size_t)body) : NULL;
    if (body && !buf) {
        close(fd);
        RT_ETBE_FAIL("ERR_OOM", "ETBE_DELTA_CKPT_APPLY OOM");
    }
    if (body && !rt_etbe_io_fd(fd, buf, (size_t)body, false, (off_t)sizeof(hdr))) {
        free(buf);
        close(fd);
        RT_ETBE_FAIL("ERR_IO", "ETBE_DELTA_CKPT_APPLY truncated file");
    }
    close(fd);
    int64_t vrc = w7_etbe_verify_delta_body((const uint8_t *)&hdr, (int64_t)sizeof(hdr), buf, (int64_t)body,
                                            iv[1], (const uint8_t *)dense_nb, (int64_t)sizeof(dense_nb), iv[2]);
    if (vrc == -1) {
        free(buf);
        RT_ETBE_FAIL("ERR_IO", "ETBE_DELTA_CKPT_APPLY checksum mismatch");
    }
    if (vrc < 0) {
        free(buf);
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_APPLY dense mismatch (%d)", (int)vrc);
    }
    if (w7_etbe_plan_apply((int64_t)hdr.n_dirty, (int64_t)hdr.n_dense, iv[0], (int64_t)tw->dtype, tw->numel,
                           acc->numel, (int64_t)uv[2], (int64_t)uv[3], (int64_t)uv[4], (uint8_t *)ap, (int64_t)sizeof(ap)) != 0) {
        free(buf);
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_APPLY layout overflow");
    }
    if (hdr.n_dirty > 0 && uv[3] > 0) {
        if (!rt_etbe_ensure_devbuf(st, E, &E->gather_ptr, &E->gather_cap, (size_t)ap[5], true, "gather",
                                   errcode, errbuf, errsz)) {
            free(buf);
            return -1;
        }
        rt_etbe_quiesce(st, E); /* no earlier snapshot D2H or scatter may still read the gather buffer */
        CUdeviceptr p_dr = E->gather_ptr, p_ac = p_dr + ap[2], p_pw = p_ac + ap[3];
        if (st->cu.cuMemcpyHtoD_v2(p_dr, buf + ap[6], (size_t)ap[0]) != CUDA_SUCCESS ||
            st->cu.cuMemcpyHtoD_v2(p_ac, buf + ap[6] + ap[0], (size_t)ap[0]) != CUDA_SUCCESS ||
            st->cu.cuMemcpyHtoD_v2(p_pw, buf + ap[6] + 2u * ap[0], (size_t)ap[1]) != CUDA_SUCCESS) {
            free(buf);
            RT_ETBE_FAIL("ERR_CUDA", "ETBE_DELTA_CKPT_APPLY H2D failed");
        }
        CUdeviceptr pt = tw->dev_ptr, pacc = acc->dev_ptr;
        uint32_t ndu = hdr.n_dirty, Du = (uint32_t)iv[0];
        uint64_t sbase = hdr.src_global_base, dbase = uv[2], dcnt = uv[3], dloff = uv[4];
        void *args[11] = { &pt, &pacc, &p_dr, &p_pw, &p_ac, &ndu, &Du, &sbase, &dbase, &dcnt, &dloff };
        CUfunction fs = E->fn[tw->dtype == DT_BF16 ? ETBE_FN_SCATTER_BF16 : ETBE_FN_SCATTER_F32];
        if (!rt_etbe_launch(st, fs, hdr.n_dirty, 1u, 1u, 256u, args, "scatter_dirty", errcode, errbuf, errsz)) {
            free(buf);
            return -1;
        }
    }
    if (iv[1] && iv[2] > 0) {
        const uint8_t *dp = buf + ap[7];
        (void)rt_cuda_sync(st); /* dense slots may still be read/written by queued compute work */
        for (int i = 0; i < iv[2]; ++i) {
            if (dense[i]->nbytes > 0 && st->cu.cuMemcpyHtoD_v2(dense[i]->dev_ptr, dp, dense[i]->nbytes) != CUDA_SUCCESS) {
                free(buf);
                RT_ETBE_FAIL("ERR_CUDA", "ETBE_DELTA_CKPT_APPLY dense H2D failed");
            }
            dp += dense[i]->nbytes;
        }
    }
    (void)rt_cuda_sync(st);
    free(buf);
    snprintf(payload, payload_sz, "%u %" PRIu64, hdr.n_dirty, hdr.step);
    return 1;
}

/* ETBE_TABLE_MIGRATE_P2P <pg_id> <n_ops> (<src_r> <dst_r> <buf_h> <elem_off> <elem_cnt>)...
 * Every op is validated before ncclGroupStart so malformed requests never abort the communicator mid-group. */
static int rt_etbe_h_migrate(RT_ETBE_ARGS) {
    int pg_id = -1, n_ops = 0;
    if (ntoks < 5 || !rt_parse_int(toks[3], &pg_id) || !rt_parse_int(toks[4], &n_ops) || n_ops < 1 || n_ops > 64 || ntoks != 5 + 5 * n_ops)
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_TABLE_MIGRATE_P2P bad args");
    RtDistGroup *pg = rt_etbe_nccl_pg(st, pg_id, 0, "ETBE_TABLE_MIGRATE_P2P", errcode, errbuf, errsz);
    if (!pg) return -1;
    RtEtbeMigIn min[64]; RtEtbeMigOut mout[64];
    for (int i = 0; i < n_ops; ++i) {
        int sr = -1, dr = -1; uint64_t bh = 0, eoff = 0, ecnt = 0;
        if (!rt_parse_int(toks[5 + 5 * i], &sr) || !rt_parse_int(toks[6 + 5 * i], &dr) ||
            !rt_parse_u64(toks[7 + 5 * i], &bh) || !rt_parse_u64(toks[8 + 5 * i], &eoff) || !rt_parse_u64(toks[9 + 5 * i], &ecnt)) {
            min[i] = (RtEtbeMigIn){ 0, 0, 0, 0, 8u, 0, 0, 0 }; continue;
        }
        RtSlot *s = (pg->rank == sr || pg->rank == dr) ? rt_lookup_handle(st, bh) : NULL;
        ncclDataType_t ndt = ncclFloat32;
        uint64_t fl = s ? (1u | (s->is_cuda ? 2u : 0u) | (rt_dtype_to_nccl(s->dtype, &ndt) ? 4u : 0u)) : 0u;
        min[i] = (RtEtbeMigIn){ sr, dr, eoff, ecnt, fl, s ? (uint64_t)s->dtype : 0u, s ? s->numel : 0, s ? (uint64_t)s->dev_ptr : 0u };
    }
    uint64_t tot_bytes = 0;
    int64_t nmine = w7_etbe_plan_migrate(pg->world_size, pg->rank, n_ops, (const uint8_t *)min, sizeof(min),
                                         (uint8_t *)mout, sizeof(mout), (uint8_t *)&tot_bytes, 8);
    if (nmine < 0) RT_ETBE_FAIL(nmine <= -1000 ? "ERR_INVALID_ARG" : "ERR_PARSE", "ETBE_TABLE_MIGRATE_P2P bad op (%d)", (int)nmine);
    double t0 = rt_etbe_now_ms();
    rt_nccl_mark_launch(st);
    bool started = (g_nccl_p2p.ncclGroupStart() == ncclSuccess);
    bool ok = started;
    for (int i = 0; ok && i < (int)nmine; ++i) {
        ncclDataType_t ndt = ncclFloat32;
        (void)rt_dtype_to_nccl((RtDtype)mout[i].dtype, &ndt);
        ncclResult_t nr = mout[i].is_send
            ? g_nccl_p2p.ncclSend((const void *)(uintptr_t)mout[i].ptr, (size_t)mout[i].cnt, ndt,
                                  (int)mout[i].peer, pg->nccl_comm, st->cu.stream)
            : g_nccl_p2p.ncclRecv((void *)(uintptr_t)mout[i].ptr, (size_t)mout[i].cnt, ndt,
                                  (int)mout[i].peer, pg->nccl_comm, st->cu.stream);
        if (nr != ncclSuccess) ok = false;
    }
    if (started && g_nccl_p2p.ncclGroupEnd() != ncclSuccess) ok = false;
    if (!ok) {
        rt_nccl_abort_comm(pg);
        RT_ETBE_FAIL("ERR_DIST_NCCL", "ETBE_TABLE_MIGRATE_P2P failed");
    }
    if (!rt_nccl_wait(st, pg, "ETBE_TABLE_MIGRATE_P2P", errcode, errbuf, errsz)) return -1;
    snprintf(payload, payload_sz, "%" PRIu64 " %.3f", tot_bytes, rt_etbe_now_ms() - t0);
    return 1;
}

static int rt_etbe_h_ln_fwd(RT_ETBE_ARGS) { return rt_etbe_h_ln(st, toks, ntoks, payload, payload_sz, errcode, errbuf, errsz, false); }
static int rt_etbe_h_ln_bwd(RT_ETBE_ARGS) { return rt_etbe_h_ln(st, toks, ntoks, payload, payload_sz, errcode, errbuf, errsz, true); }

/* RPC Dispatcher (wired into rt_try_ext_dispatch): 1 = OK, -1 = ERROR, 0 = pass through. */
static int rt_cuda_etbe_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                     char *payload, size_t payload_sz,
                                     char *errcode, char *errbuf, size_t errsz) {
    int64_t vid = verb ? w7_etbe_verb_id((const uint8_t *)verb, (int64_t)strlen(verb)) : 0;
    if (vid <= 0) return 0;
    payload[0] = '\0';
    if (vid == 14 || vid == 15) {
        return rt_etbe_h_shard_var(st, toks, ntoks, payload, payload_sz, errcode, errbuf, errsz, vid == 14);
    }
    /* Pin handle arguments during CUDA graph capture. */
    if (st->cu.is_capturing) {
        uint64_t handles[32];
        int nh = 0;
        for (int t = 3; t < ntoks && nh < 32; ++t) {
            uint64_t h = 0;
            if (rt_parse_u64(toks[t], &h) && h > 0 && rt_lookup_handle(st, h) != NULL) handles[nh++] = h;
        }
        if (nh > 0 && !rt_cuda_flash_capture_slots(st, handles, nh, errcode, errbuf, errsz)) return -1;
    }
    static int (*const k_handlers[13])(RT_ETBE_ARGS) = {
        rt_etbe_h_prepare, rt_etbe_h_init_tables, rt_etbe_h_fwd, rt_etbe_h_bwd_update,
        rt_etbe_h_alltoallv, rt_etbe_h_scale, rt_etbe_h_ln_fwd, rt_etbe_h_ln_bwd,
        rt_etbe_h_dckpt_init, rt_etbe_h_dckpt_snap, rt_etbe_h_dckpt_wait, rt_etbe_h_dckpt_apply,
        rt_etbe_h_migrate
    };
    return k_handlers[vid - 1](st, toks, ntoks, payload, payload_sz, errcode, errbuf, errsz);
}

#undef RT_ETBE_ARGS
#undef RT_ETBE_FAIL

#endif /* ALIEN_ML_RT_CUDA_ELASTIC_TBE_H */
