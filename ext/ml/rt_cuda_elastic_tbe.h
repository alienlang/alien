#ifndef ALIEN_ML_RT_CUDA_ELASTIC_TBE_H
#define ALIEN_ML_RT_CUDA_ELASTIC_TBE_H

/* -------------------------------------------------------------------------
 * 8-GPU Elastic Fault-Tolerant Giant-TBE RecSys Training Extensions
 *
 * Thin C11 CUDA/NCCL/POSIX driver boundary:
 *   1. Zero-spill Pure-Alien GIR PTX 7.0 kernels emitted into build-time
 *      overlay rt_cuda_elastic_tbe_ptx.h from ext/ml/kernels/emit_elastic_tbe.aln
 *      (25 .visible .entry kernels, sm_80/89/90, 0 .local, 0 spills, 0 B stack).
 *   2. Pure wire parsing, validation, warp/bag geometry, LSD radix-sort scratch
 *      and multi-stage launch planning, shard-map validation, alltoallv/P2P
 *      scheduling, checksums, snapshot/apply transfer planning, kernel param
 *      packing, lifecycle gates, and verb routing live in freestanding Typed
 *      Alien-S (ext/ml/kernels/rt_w7_etbe_leaves.aln and W11).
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

/* Host mirror of the device EtbeVarMap kernel parameter (passed by value so every launch and
 * captured graph node carries exactly the metadata its bounds were validated against). */
typedef struct {
    uint32_t t_cnts[RT_ETBE_MAX_WORLD], t_offs[RT_ETBE_MAX_WORLD];
    uint64_t peer_offs[RT_ETBE_MAX_WORLD];
} RtEtbeVarMap;

/* Flat IPC descriptors pinned to struct-layout definitions in rt_w7_etbe_leaves.aln. */
typedef struct { uint64_t flags, dtype; int64_t numel; uint64_t dev_ptr; } RtEtbeSlotDesc;
typedef struct { int64_t sr, dr; uint64_t eoff, ecnt, flags, dtype; int64_t numel; uint64_t dev_ptr; } RtEtbeMigIn;
typedef struct { int64_t peer, is_send; uint64_t ptr, cnt, dtype, pad; } RtEtbeMigOut;

_Static_assert(RT_ETBE_MAX_WORLD == 16 && RT_ETBE_MAX_DENSE == 128 &&
               RT_ETBE_MAX_PINNED == 2147483648ULL && RT_ETBE_DELTA_VER == 1u &&
               sizeof(RT_ETBE_DELTA_MAGIC) == 9 &&
               (((uint64_t)(uint8_t)'E') | ((uint64_t)(uint8_t)'T' << 8) |
                ((uint64_t)(uint8_t)'B' << 16) | ((uint64_t)(uint8_t)'D' << 24) |
                ((uint64_t)(uint8_t)'0' << 32) | ((uint64_t)(uint8_t)'0' << 40) |
                ((uint64_t)(uint8_t)'0' << 48) | ((uint64_t)(uint8_t)'1' << 56)) == 0x3130303044425445ULL,
               "RT_ETBE constant/magic ABI pin");
_Static_assert(ETBE_FN_INIT_BF16 == 0 && ETBE_FN_INIT_F32 == 1 &&
               ETBE_FN_FWD_BF16 == 2 && ETBE_FN_FWD_F32 == 3 &&
               ETBE_FN_EMIT_PAIRS == 4 && ETBE_FN_RS_HIST == 5 &&
               ETBE_FN_RS_SCAN == 6 && ETBE_FN_RS_SCATTER == 7 &&
               ETBE_FN_FIND_RUNS == 8 && ETBE_FN_UPD_BF16 == 9 && ETBE_FN_UPD_F32 == 10 &&
               ETBE_FN_UNPACK_BF16 == 11 && ETBE_FN_UNPACK_F32 == 12 &&
               ETBE_FN_PACK_BF16 == 13 && ETBE_FN_PACK_F32 == 14 &&
               ETBE_FN_SCALE_F32 == 15 && ETBE_FN_SCALE_BF16 == 16 &&
               ETBE_FN_LN_FWD_BF16 == 17 && ETBE_FN_LN_FWD_F32 == 18 &&
               ETBE_FN_LN_BWD_BF16 == 19 && ETBE_FN_LN_BWD_F32 == 20 &&
               ETBE_FN_GATHER_BF16 == 21 && ETBE_FN_GATHER_F32 == 22 &&
               ETBE_FN_SCATTER_BF16 == 23 && ETBE_FN_SCATTER_F32 == 24 && ETBE_NFN == 25,
               "ETBE_FN_* enum ABI pin");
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
               DT_U64 == 5 && DT_BOOL == 6 && DT_F16 == 7 && DT_BF16 == 8 && DT_U8 == 9 &&
               sizeof(int) == 4, "RtDtype/W11 ETBE ABI");

typedef const uint8_t *EtbeRo;
typedef uint8_t *EtbeRw;
extern int64_t w7_etbe_verb_id(EtbeRo, int64_t),
    w7_etbe_parse_u32_csv(EtbeRo, int64_t, int64_t, EtbeRw, int64_t),
    w7_etbe_parse_u64_csv(EtbeRo, int64_t, int64_t, EtbeRw, int64_t),
    w7_etbe_plan_init_tables(int64_t, int64_t, int64_t, int64_t, int64_t),
    w7_etbe_plan_fwd(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, EtbeRo, int64_t, EtbeRw, int64_t),
    w7_etbe_plan_bwd(EtbeRo, int64_t, EtbeRo, int64_t, EtbeRw, int64_t),
    w7_etbe_plan_scale(int64_t, int64_t, int64_t, int64_t),
    w7_etbe_plan_ln(int64_t, int64_t, int64_t, int64_t, int64_t, EtbeRo, int64_t),
    w7_etbe_plan_alltoallv(int64_t, int64_t, int64_t, int64_t, EtbeRo, int64_t, EtbeRo, int64_t,
                           EtbeRo, int64_t, EtbeRo, int64_t),
    w7_etbe_plan_shard_var(EtbeRo, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t,
                           int64_t, int64_t, int64_t, int64_t, int64_t),
    w7_etbe_plan_migrate(int64_t, int64_t, int64_t, EtbeRo, int64_t, EtbeRw, int64_t, EtbeRw, int64_t),
    w7_etbe_init_delta_hdr(EtbeRw, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t),
    w7_etbe_finalize_write_slot(EtbeRw, int64_t, EtbeRo, int64_t, EtbeRo, int64_t,
                                int64_t, int64_t, int64_t, EtbeRw, int64_t),
    w7_etbe_plan_snap(int64_t, int64_t, int64_t, int64_t, int64_t, EtbeRo, int64_t, EtbeRo, int64_t,
                      EtbeRw, int64_t, EtbeRw, int64_t),
    w7_etbe_validate_delta_hdr(EtbeRo, int64_t, int64_t, int64_t, int64_t, EtbeRw, int64_t),
    w7_etbe_verify_delta_body(EtbeRo, int64_t, EtbeRo, int64_t, int64_t, EtbeRo, int64_t, int64_t),
    w7_etbe_plan_apply(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t,
                       int64_t, EtbeRw, int64_t),
    w7_etbe_parse_wire(int64_t, int64_t, EtbeRo, int64_t, EtbeRo, int64_t, EtbeRw, int64_t, EtbeRw, int64_t),
    w7_etbe_lifecycle_plan(int64_t, int64_t, int64_t, int64_t),
    w7_etbe_fn_select(int64_t, int64_t),
    w7_etbe_bwd_addrs(int64_t, EtbeRo, int64_t, int64_t, int64_t, EtbeRw, int64_t),
    w7_etbe_plan_a2a_schedule(EtbeRo, int64_t, EtbeRo, int64_t, EtbeRo, int64_t, EtbeRw, int64_t, EtbeRw, int64_t),
    w7_etbe_plan_write_segs(EtbeRo, int64_t, int64_t, EtbeRw, int64_t),
    w7_etbe_plan_snap_xfr(EtbeRo, int64_t, EtbeRo, int64_t, EtbeRo, int64_t, EtbeRw, int64_t, EtbeRw, int64_t),
    w7_etbe_plan_apply_xfr(int64_t, EtbeRo, int64_t, EtbeRo, int64_t, EtbeRo, int64_t,
                           EtbeRo, int64_t, EtbeRw, int64_t),
    w7_etbe_pack_launch(int64_t, EtbeRo, int64_t, EtbeRo, int64_t, EtbeRo, int64_t, EtbeRo, int64_t,
                        EtbeRw, int64_t, EtbeRw, int64_t),
    w7_etbe_pack_bwd_stages(EtbeRo, int64_t, EtbeRo, int64_t, EtbeRo, int64_t, EtbeRo, int64_t, EtbeRw, int64_t),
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
    RtEtbeDeltaHeader hdr;
    uint64_t dense_sizes[RT_ETBE_MAX_DENSE];
    uint32_t max_dirty, D;
    size_t elem_bytes, pinned_cap;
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
static inline int64_t rt_etbe_f64_bits(double v) { int64_t b = 0; memcpy(&b, &v, sizeof(b)); return b; }
static inline uint64_t rt_etbe_f32_bits(double v) { float f = (float)v; uint32_t b = 0; memcpy(&b, &f, 4); return b; }

static inline RtEtbeSlotDesc rt_etbe_slot_desc(const RtSlot *s) {
    RtEtbeSlotDesc d;
    (void)w11_oe_etbe_slot_desc(s ? 1 : 0, (s && s->is_cuda) ? 1 : 0, s ? (int64_t)s->dtype : 0,
                                s ? s->numel : 0, s ? (int64_t)s->dev_ptr : 0, (uint8_t *)&d, sizeof(d));
    return d;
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
    return w7_etbe_lifecycle_plan(2, fl, 0, 0);
}

/* Loads the ETBE module into st's own context (once) and returns st's state, or NULL with an error set. */
static RtEtbeState *rt_etbe_ensure_mod(RtState *st, char *ec, char *eb, size_t ez) {
    RtEtbeState *E = st ? rt_etbe_state(st, false) : NULL;
    int64_t fl = (rt_etbe_cu_live(st) ? 1 : 0) | ((E && E->loaded && E->mod) ? 2 : 0) |
                 ((E && st && E->ctx == st->cu.ctx) ? 4 : 0) | ((st && st->cu.is_capturing) ? 8 : 0);
    int64_t act = w7_etbe_lifecycle_plan(0, fl, 0, 0);
    if (act <= 0) {
        if (act == 0) return E;
        static const char *const codes[3] = { "ERR_UNSUPPORTED", "ERR_CUDA", "ERR_INVALID_ARG" };
        static const char *const msgs[3] = {
            "ETBE requires live CUDA runtime", "ETBE state is bound to a different CUDA context",
            "ETBE module must be loaded before CUDA Graph capture (call ETBE_PREPARE)"
        };
        rt_op_errf(ec, eb, ez, codes[-act - 1], "%s", msgs[-act - 1]);
        return NULL;
    }
    if (!E && !(E = rt_etbe_state(st, true))) {
        rt_op_errf(ec, eb, ez, "ERR_OOM", "ETBE state allocation failed");
        return NULL;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    rt_op_errf(ec, eb, ez, "ERR_NO_CUDA", "ETBE built without generated PTX overlay");
    return NULL;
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
        rt_op_errf(ec, eb, ez, "ERR_CUDA", "ETBE cuModuleLoadData failed (%d)", (int)cr);
        return NULL;
    }
    for (int i = 0; i < ETBE_NFN; ++i) {
        if ((cr = st->cu.cuModuleGetFunction(&E->fn[i], mod, k_syms[i])) != CUDA_SUCCESS || !E->fn[i]) {
            st->cu.cuModuleUnload(mod);
            rt_op_errf(ec, eb, ez, "ERR_CUDA", "ETBE missing kernel %s (%d)", k_syms[i], (int)cr);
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
                                  bool quiesce, const char *tag, char *ec, char *eb, size_t ez) {
    int64_t psz = w11_oe_etbe_devbuf_plan((int64_t)need, (int64_t)*cap, *ptr ? 1 : 0, st->cu.is_capturing ? 1 : 0);
    if (psz <= 0) {
        if (psz == 0) return true;
        if (psz == -1)
            return rt_op_errf(ec, eb, ez, "ERR_INVALID_ARG",
                              "ETBE %s cannot grow during CUDA Graph capture (need=%zu cap=%zu)", tag, need, *cap);
        return rt_op_errf(ec, eb, ez, "ERR_OOM", "ETBE %s alloc failed (%zu bytes)", tag, need);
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
        return rt_op_errf(ec, eb, ez, "ERR_OOM", "ETBE %s alloc failed (%zu bytes)", tag, (size_t)psz);
    }
    *cap = (size_t)psz;
    return true;
}

static bool rt_etbe_launch(RtState *st, CUfunction fn, unsigned gx, unsigned gy, unsigned gz, unsigned bx,
                           void **params, const char *tag, char *ec, char *eb, size_t ez) {
    CUresult cr = st->cu.cuLaunchKernel(fn, gx, gy, gz, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (cr != CUDA_SUCCESS) return rt_op_errf(ec, eb, ez, "ERR_CUDA", "ETBE %s launch failed (%d)", tag, (int)cr);
    st->cuda_launches++;
    return true;
}

static bool rt_etbe_launch_w(RtState *st, CUfunction fn, unsigned gx, unsigned gy, unsigned gz, unsigned bx,
                             uint64_t *w, int np, const char *tag, char *ec, char *eb, size_t ez) {
    void *p[16];
    for (int i = 0; i < np; ++i) p[i] = &w[i];
    return rt_etbe_launch(st, fn, gx, gy, gz, bx, p, tag, ec, eb, ez);
}

static bool rt_etbe_run_op(RtState *st, RtEtbeState *E, int op, const RtEtbeSlotDesc *sd, int nsd,
                           const uint64_t *u, int nu, const int64_t *iv, int niv, const uint64_t *aux, int naux,
                           const char *tag, char *ec, char *eb, size_t ez) {
    uint64_t hdr[6], w[16];
    int64_t np = w7_etbe_pack_launch(op, (EtbeRo)sd, nsd * 32, (EtbeRo)u, nu * 8,
                                     (EtbeRo)iv, niv * 8, (EtbeRo)aux, naux * 8,
                                     (EtbeRw)hdr, sizeof(hdr), (EtbeRw)w, sizeof(w));
    if (np == 0) return true;
    if (np < 0) return rt_op_errf(ec, eb, ez, "ERR_INTERNAL", "ETBE %s launch pack failed (%d)", tag, (int)np);
    return rt_etbe_launch_w(st, E->fn[hdr[0]], (unsigned)hdr[1], (unsigned)hdr[2], (unsigned)hdr[3],
                            (unsigned)hdr[4], w, (int)np, tag, ec, eb, ez);
}

/* Writes one completed snapshot slot to disk (temp file + atomic rename inside the guarded directory). */
static bool rt_etbe_write_slot(RtEtbeDeltaSlot *ds, char *err, size_t errsz) {
    uint64_t wp[9], segs[18];
    int64_t ns = -1;
    if (w7_etbe_finalize_write_slot((EtbeRw)&ds->hdr, sizeof(ds->hdr), (EtbeRo)ds->dense_sizes,
            sizeof(ds->dense_sizes), ds->pinned_buf, (int64_t)ds->pinned_cap, ds->max_dirty, ds->D,
            (int64_t)ds->elem_bytes, (EtbeRw)wp, sizeof(wp)) != 0 ||
        (ns = w7_etbe_plan_write_segs((EtbeRo)wp, sizeof(wp), (int64_t)ds->hdr.dense_total_bytes,
                                      (EtbeRw)segs, sizeof(segs))) < 1) {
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
    uint8_t *bases[3] = { (uint8_t *)&ds->hdr, (uint8_t *)ds->dense_sizes, ds->pinned_buf };
    bool ok = true;
    for (int64_t i = 0; ok && i < ns; ++i)
        ok = rt_etbe_io_fd(fd, bases[segs[3 * i]] + segs[3 * i + 1], (size_t)segs[3 * i + 2], true, 0);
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
    int r = (int)w11_oe_etbe_dckpt_qop(md, (EtbeRw)E->q_slots, sizeof(E->q_slots),
                                       E->q_head, E->q_count, sv, (EtbeRw)qo, 16);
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

static bool rt_etbe_dckpt_ensure(RtState *st, size_t pinned_bytes, char *ec, char *eb, size_t ez) {
    RtEtbeState *E = rt_etbe_state(st, false);
    int64_t fl = (st->cu.is_capturing ? 1 : 0) | (rt_etbe_cu_live(st) ? 2 : 0) | ((E && E->dckpt_init) ? 4 : 0) |
                 ((st->cu.dl_handle && st->cu.cuStreamCreate && st->cu.cuEventCreate && st->cu.cuEventRecord &&
                   st->cu.cuStreamWaitEvent && st->cu.cuEventSynchronize) ? 8 : 0);
    int64_t rc = w7_etbe_lifecycle_plan(1, fl, (int64_t)pinned_bytes, 0);
    if (rc == -1)
        return rt_op_errf(ec, eb, ez, "ERR_INVALID_ARG",
                          "ETBE_DELTA_CKPT_INIT: invalid pinned_bytes (%zu) or capturing", pinned_bytes);
    if (rc == -2)
        return rt_op_errf(ec, eb, ez, "ERR_UNSUPPORTED",
                          "ETBE_DELTA_CKPT_INIT: CUDA stream/event entry points unavailable");
    if (!E && !(E = rt_etbe_state(st, true)))
        return rt_op_errf(ec, eb, ez, "ERR_OOM", "ETBE state allocation failed");
    if (!E->mu_init) {
        pthread_mutex_init(&E->mu, NULL);
        pthread_cond_init(&E->cv_work, NULL);
        pthread_cond_init(&E->cv_done, NULL);
        E->q_head = E->q_count = 0;
        E->mu_init = true;
    }
    if (!E->dckpt_init) {
        if (rc == 1) {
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
                return rt_op_errf(ec, eb, ez, "ERR_CUDA", "ETBE_DELTA_CKPT_INIT: copy stream/event creation failed");
            }
        }
        E->dckpt_init = true;
    }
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
            return rt_op_errf(ec, eb, ez, "ERR_OOM", "ETBE_DELTA_CKPT_INIT: failed allocating %zu bytes", pinned_bytes);
        ds->pinned_buf = (uint8_t *)p;
        ds->pinned_cap = pinned_bytes;
        ds->pinned_is_cu = is_cu;
    }
    if (!E->thread_started) {
        E->thread_stop = false;
        if (pthread_create(&E->writer_tid, NULL, rt_etbe_delta_writer_main, E) != 0)
            return rt_op_errf(ec, eb, ez, "ERR_IO", "ETBE_DELTA_CKPT_INIT: failed spawning writer thread");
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

/* -------------------------------------------------------------------------
 * RPC helpers & handlers: 1 = handled OK, -1 = handled ERROR
 * ------------------------------------------------------------------------- */
#define RT_ETBE_FAIL(code, ...) do { rt_op_errf(errcode, errbuf, errsz, (code), __VA_ARGS__); return -1; } while (0)
#define RT_ETBE_ARGS RtState *st, char **toks, int ntoks, char *payload, size_t payload_sz, \
                     char *errcode, char *errbuf, size_t errsz

static bool rt_etbe_parse_f64(const char *tok, double *out) {
    char *ep = NULL;
    double v = strtod(tok, &ep);
    if (!ep || ep == tok || *ep != '\0' || !isfinite(v)) return false;
    *out = v;
    return true;
}

static bool rt_etbe_parse_wire_args(int vid, char **toks, int ntoks, int first, int max_n, uint64_t *u, int64_t *iv) {
    if (!toks || first < 3 || ntoks < first) return false;
    char buf[512], *p = buf;
    size_t len = 0;
    uint32_t sp[32] = { 0 };
    int avail = ntoks - first, np = avail > max_n ? max_n : avail;
    bool ok = rt_w8c_pack_toks(toks + (first - 3), np + 3, buf, sizeof(buf), &p, &len, sp, max_n);
    int64_t rc = ok ? w7_etbe_parse_wire(vid, ntoks, (EtbeRo)p, (int64_t)len, (EtbeRo)sp,
                                         (int64_t)(max_n * 8), (EtbeRw)u, 160, (EtbeRw)iv, 64) : -1;
    if (p != buf) free(p);
    return rc == 0;
}

static void rt_etbe_lookup_descs(RtState *st, const uint64_t *hs, int n, RtSlot **slots, RtEtbeSlotDesc *descs) {
    for (int i = 0; i < n; ++i) {
        slots[i] = hs[i] ? rt_lookup_handle(st, hs[i]) : NULL;
        descs[i] = rt_etbe_slot_desc(slots[i]);
    }
}

static void rt_etbe_collect_dense(RtState *st, char **toks, int off, int nd,
                                  uint64_t *dmeta, uint64_t *dptr, uint64_t *dnb) {
    for (int i = 0; i < nd; ++i) {
        uint64_t dh = 0;
        bool parsed = rt_parse_u64(toks[off + i], &dh);
        RtSlot *s = parsed ? rt_lookup_handle(st, dh) : NULL;
        uint64_t nb = s ? (uint64_t)s->nbytes : 0u;
        dmeta[2 * i] = parsed ? (s ? (1u | (s->is_cuda ? 2u : 0u)) : 0u) : 4u;
        dmeta[2 * i + 1] = dptr[2 * i + 1] = nb;
        dptr[2 * i] = s ? (uint64_t)s->dev_ptr : 0u;
        if (dnb) dnb[i] = nb;
    }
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

static RtDistGroup *rt_etbe_nccl_pg(RtState *st, int pg_id, int ew, const char *verb, char *ec, char *eb, size_t ez) {
    int64_t fl = (st->cu.is_capturing ? 1 : 0) | (rt_etbe_cu_live(st) ? 2 : 0);
    int64_t rc = w11_oe_etbe_nccl_pg_check(fl | 60, ew, ew > 0 ? ew : 1);
    if (rc == -1) { rt_op_errf(ec, eb, ez, "ERR_INVALID_ARG", "%s is not allowed during CUDA Graph capture", verb); return NULL; }
    if (rc < 0) { rt_op_errf(ec, eb, ez, "ERR_UNSUPPORTED", "ETBE requires live CUDA runtime"); return NULL; }
    RtDistGroup *pg = rt_dist_get_group(pg_id, ec, eb, ez);
    if (!pg) return NULL;
    fl |= (pg->is_nccl ? 4 : 0) | (pg->nccl_comm ? 8 : 0) | (g_nccl.loaded ? 16 : 0);
    if (w11_oe_etbe_nccl_pg_check(fl | 32, ew, pg->world_size) < 0) {
        rt_op_errf(ec, eb, ez, "ERR_INVALID_ARG", "%s requires active nccl pg", verb);
        return NULL;
    }
    rt_nccl_p2p_resolve(st);
    fl |= (g_nccl_p2p.ncclGroupStart && g_nccl_p2p.ncclGroupEnd &&
           g_nccl_p2p.ncclSend && g_nccl_p2p.ncclRecv) ? 32 : 0;
    if (w11_oe_etbe_nccl_pg_check(fl, ew, pg->world_size) < 0) {
        rt_op_errf(ec, eb, ez, "ERR_UNSUPPORTED", "%s requires NCCL P2P symbols", verb);
        return NULL;
    }
    return pg;
}

static bool rt_etbe_resolve_path(RtState *st, const char *raw, bool for_write, RtPathRef *pref,
                                 char *ec, char *eb, size_t ez) {
    const char *pcode = NULL, *pmsg = NULL;
    if (rt_pg_resolve(st, raw, for_write, pref, &pcode, &pmsg)) return true;
    return rt_op_errf(ec, eb, ez, pcode ? pcode : "ERR_INVALID_ARG", "%s", pmsg ? pmsg : RT_PG_MSG_POLICY);
}

static bool rt_etbe_h2d_list(RtState *st, const uint8_t *buf, const uint64_t *cp, int64_t n) {
    for (int64_t i = 0; i < n; ++i)
        if (st->cu.cuMemcpyHtoD_v2((CUdeviceptr)cp[3 * i + 1], buf + cp[3 * i], (size_t)cp[3 * i + 2]) != CUDA_SUCCESS)
            return false;
    return true;
}

/* ETBE_PREPARE [scratch_bytes] */
static int rt_etbe_h_prepare(RT_ETBE_ARGS) {
    uint64_t u[20] = { 0 };
    int64_t iv[8] = { 0 };
    if (!rt_etbe_parse_wire_args(1, toks, ntoks, 3, 1, u, iv))
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_PREPARE expects optional [scratch_bytes]");
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    if (!E) return -1;
    if (!w7_etbe_lifecycle_plan(3, 0, 0, (int64_t)u[0]))
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_PREPARE: scratch_bytes too large");
    if (u[0] > 0 && !rt_etbe_ensure_devbuf(st, E, &E->scratch_ptr, &E->scratch_cap, (size_t)u[0], false, "scratch",
                                           errcode, errbuf, errsz))
        return -1;
    snprintf(payload, payload_sz, "%zu", E->scratch_cap);
    return 1;
}

static int rt_etbe_h_init_tables(RT_ETBE_ARGS) {
    (void)payload; (void)payload_sz;
    uint64_t u[20];
    int64_t iv[8];
    double scale_d = 0.0;
    if (!rt_etbe_parse_wire_args(2, toks, ntoks, 3, 5, u, iv) || !rt_etbe_parse_f64(toks[8], &scale_d))
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_INIT_TABLES bad args");
    RtEtbeSlotDesc sd = rt_etbe_slot_desc(rt_lookup_handle(st, u[0]));
    int64_t blks = w7_etbe_plan_init_tables((int64_t)u[2], iv[0], (int64_t)sd.flags, (int64_t)sd.dtype, sd.numel);
    if (blks < 0) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_INIT_TABLES invalid slot/bounds");
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    uint64_t aux[2] = { (uint64_t)blks, rt_etbe_f32_bits(scale_d) };
    return (E && rt_etbe_run_op(st, E, 0, &sd, 1, u, 4, iv, 1, aux, 2, "INIT_TABLES", errcode, errbuf, errsz)) ? 1 : -1;
}

static int rt_etbe_h_fwd(RT_ETBE_ARGS) {
    (void)payload; (void)payload_sz;
    uint64_t u[20], pl[3];
    int64_t iv[8];
    RtSlot *sl[6];
    RtEtbeSlotDesc sd[6];
    if (!rt_etbe_parse_wire_args(3, toks, ntoks, 3, 12, u, iv)) RT_ETBE_FAIL("ERR_PARSE", "ETBE_FWD bad args");
    rt_etbe_lookup_descs(st, u + 6, 6, sl, sd);
    int64_t rc = w7_etbe_plan_fwd(iv[0], iv[1], iv[2], iv[3], iv[4], iv[5], u[4] != 0,
                                  (EtbeRo)sd, sizeof(sd), (EtbeRw)pl, sizeof(pl));
    if (rc < 0)
        RT_ETBE_FAIL(rc == -1 ? "ERR_PARSE" : "ERR_INVALID_ARG", "ETBE_FWD invalid args/slots/bounds (%d)", (int)rc);
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    return (E && rt_etbe_run_op(st, E, 1, sd, 6, u, 6, iv, 6, pl, 3, "FWD", errcode, errbuf, errsz)) ? 1 : -1;
}

static int rt_etbe_h_bwd_update(RT_ETBE_ARGS) {
    (void)payload; (void)payload_sz;
    uint64_t u[20], pl[16], ad[8], stg[15 * 18];
    int64_t iv[10] = { 0 };
    double lr_d = 0, eps_d = 0, wd_d = 0;
    RtSlot *sl[9];
    RtEtbeSlotDesc sd[9];
    if (!rt_etbe_parse_wire_args(4, toks, ntoks, 3, 16, u, iv) || !rt_etbe_parse_f64(toks[19], &lr_d) ||
        !rt_etbe_parse_f64(toks[20], &eps_d) || !rt_etbe_parse_f64(toks[21], &wd_d))
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_BWD_UPDATE bad args");
    rt_etbe_lookup_descs(st, u + 9, 9, sl, sd);
    int64_t req[11] = { iv[0], iv[1], iv[2], iv[3], iv[4], iv[5], iv[6],
                        rt_etbe_f64_bits(lr_d), rt_etbe_f64_bits(eps_d), rt_etbe_f64_bits(wd_d), (int64_t)u[18] };
    int64_t rc = w7_etbe_plan_bwd((EtbeRo)req, sizeof(req), (EtbeRo)sd, sizeof(sd), (EtbeRw)pl, sizeof(pl));
    if (rc < 0)
        RT_ETBE_FAIL(rc >= -2 ? "ERR_PARSE" : "ERR_INVALID_ARG", "ETBE_BWD_UPDATE invalid args/slots (%d)", (int)rc);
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
    (void)w7_etbe_bwd_addrs((int64_t)E->scratch_ptr, (EtbeRo)pl, sizeof(pl),
                            sl[7] ? (int64_t)sl[7]->dev_ptr : 0, sl[8] ? (int64_t)sl[8]->dev_ptr : 0,
                            (EtbeRw)ad, sizeof(ad));
    /* Fill kin with the 0xFFFFFFFF skip sentinel (invalid slots sort last), zero vin, and zero n_runs. */
    if (st->cu.cuMemsetD32Async((CUdeviceptr)ad[0], 0xFFFFFFFFu, (size_t)pl[1], st->cu.stream) != CUDA_SUCCESS ||
        st->cu.cuMemsetD32Async((CUdeviceptr)ad[2], 0u, (size_t)pl[1] * 2u, st->cu.stream) != CUDA_SUCCESS ||
        st->cu.cuMemsetD32Async((CUdeviceptr)ad[6], 0u, 1u, st->cu.stream) != CUDA_SUCCESS)
        RT_ETBE_FAIL("ERR_CUDA", "ETBE_BWD_UPDATE memset failed");
    iv[7] = (int64_t)rt_etbe_f32_bits(lr_d);
    iv[8] = (int64_t)rt_etbe_f32_bits(eps_d);
    iv[9] = (int64_t)rt_etbe_f32_bits(wd_d);
    int64_t nst = w7_etbe_pack_bwd_stages((EtbeRo)pl, sizeof(pl), (EtbeRo)ad, sizeof(ad),
                                          (EtbeRo)sd, sizeof(sd), (EtbeRo)iv, sizeof(iv), (EtbeRw)stg, sizeof(stg));
    if (nst < 1) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_BWD_UPDATE stage plan failed");
    static const char *const k_bwd_tags[7] = {
        "emit_pairs", "rs_hist", "rs_scan", "rs_scatter", "find_runs", "bwd_update", "bwd_update"
    };
    for (int64_t i = 0; i < nst; ++i) {
        uint64_t fi = stg[i * 18];
        const char *tag = (fi >= ETBE_FN_EMIT_PAIRS && fi <= ETBE_FN_UPD_F32)
            ? k_bwd_tags[fi - ETBE_FN_EMIT_PAIRS] : "bwd_stage";
        if (!rt_etbe_launch_w(st, E->fn[fi], (unsigned)stg[i * 18 + 1], 1u, 1u, (unsigned)stg[i * 18 + 2],
                              stg + i * 18 + 4, (int)stg[i * 18 + 3], tag, errcode, errbuf, errsz))
            return -1;
    }
    return 1;
}

/* ETBE_ALLTOALLV <pg_id> <send_h> <recv_h> <wait_eid> <done_eid> <W> <scnt> <soff> <rcnt> <roff> */
static int rt_etbe_h_alltoallv(RT_ETBE_ARGS) {
    (void)payload; (void)payload_sz;
    uint64_t u[20], csv[4][RT_ETBE_MAX_WORLD], ahdr[4];
    int64_t iv[8];
    if (!rt_etbe_parse_wire_args(5, toks, ntoks, 3, 6, u, iv)) RT_ETBE_FAIL("ERR_PARSE", "ETBE_ALLTOALLV bad args");
    if (st->cu.is_capturing) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_ALLTOALLV is not allowed during CUDA Graph capture");
    int W = (int)iv[3];
    for (int i = 0; i < 4; ++i)
        if (w7_etbe_parse_u64_csv((EtbeRo)toks[9 + i], (int64_t)strlen(toks[9 + i]), W, (EtbeRw)csv[i], sizeof(csv[i])) < 0)
            RT_ETBE_FAIL("ERR_PARSE", "ETBE_ALLTOALLV bad count/offset CSV");
    RtDistGroup *pg = rt_etbe_nccl_pg(st, (int)iv[0], W, "ETBE_ALLTOALLV", errcode, errbuf, errsz);
    RtCudaStreamsState *ss = pg ? rt_streams_ensure(st, errcode, errbuf, errsz) : NULL;
    if (!ss || !rt_streams_check_event_opt(ss, (int)iv[1], "wait", errcode, errbuf, errsz) ||
        !rt_streams_check_event_opt(ss, (int)iv[2], "done", errcode, errbuf, errsz))
        return -1;
    RtSlot *sl[2];
    RtEtbeSlotDesc sd[2];
    ncclDataType_t ndt = ncclFloat32;
    rt_etbe_lookup_descs(st, u, 2, sl, sd);
    int64_t info[4] = { W, pg->rank, sl[0] == sl[1] ? 1 : 0, (sl[0] && rt_dtype_to_nccl(sl[0]->dtype, &ndt)) ? 1 : 0 };
    RtEtbeMigOut ops[32];
    int64_t nops = w7_etbe_plan_a2a_schedule((EtbeRo)info, sizeof(info), (EtbeRo)sd, sizeof(sd),
                                             (EtbeRo)csv, sizeof(csv), (EtbeRw)ahdr, sizeof(ahdr), (EtbeRw)ops, sizeof(ops));
    if (nops == -1) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_ALLTOALLV requires distinct matching CUDA slots");
    int64_t prc = w7_etbe_plan_alltoallv(W, pg->rank, sl[0]->numel, sl[1]->numel,
                                         (EtbeRo)csv[0], sizeof(csv[0]), (EtbeRo)csv[1], sizeof(csv[1]),
                                         (EtbeRo)csv[2], sizeof(csv[2]), (EtbeRo)csv[3], sizeof(csv[3]));
    if (prc < 0) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_ALLTOALLV slice/self bounds error (%d)", (int)prc);
    if (nops < 0) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_ALLTOALLV slice/self bounds error (%d)", (int)nops);
    if (!rt_fx_audit_prepare(st, pg, errcode, errbuf, errsz) ||
        !rt_streams_ensure_lane(st, ss, (int)iv[0], errcode, errbuf, errsz) ||
        !rt_streams_wait_event_on(st, ss, ss->lanes[iv[0]].stream, (int)iv[1], errcode, errbuf, errsz))
        return -1;
    RtCommLane *L = &ss->lanes[iv[0]];
    ss->comm_seq++;
    L->seq++;
    if (ahdr[0]) rt_streams_lane_mark(st, ss, (int)iv[0]);
    if (ahdr[3] && st->cu.cuMemcpyDtoDAsync_v2((CUdeviceptr)ahdr[1], (CUdeviceptr)ahdr[2],
                                               (size_t)ahdr[3], L->stream) != CUDA_SUCCESS)
        RT_ETBE_FAIL("ERR_CUDA", "ETBE_ALLTOALLV self copy failed");
    if (W > 1 && !rt_etbe_exec_p2p(pg, L->stream, ops, nops))
        RT_ETBE_FAIL(st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL", "ETBE_ALLTOALLV NCCL failed");
    rt_streams_note_group_op(st, ss, (int)iv[0]);
    return rt_streams_record_done_on_lane(st, ss, (int)iv[0], (int)iv[2], errcode, errbuf, errsz) ? 1 : -1;
}

/* ETBE_SHARD_UNPACK_VAR / ETBE_SHARD_PACK_VAR */
static int rt_etbe_h_shard_var(RT_ETBE_ARGS, bool is_pack) {
    (void)payload; (void)payload_sz;
    const char *verb = is_pack ? "ETBE_SHARD_PACK_VAR" : "ETBE_SHARD_UNPACK_VAR";
    uint64_t u[20];
    int64_t iv[8];
    double sd_f = 1.0;
    RtEtbeVarMap vm = { 0 };
    RtSlot *sl[2];
    RtEtbeSlotDesc d[2];
    if (!rt_etbe_parse_wire_args(is_pack ? 14 : 15, toks, ntoks, 3, 7, u, iv) ||
        (is_pack && !rt_etbe_parse_f64(toks[13], &sd_f)) ||
        !w11_oe_etbe_shard_args_check(is_pack ? 1 : 0, ntoks, iv[0], iv[1], iv[2], iv[3], iv[4]))
        RT_ETBE_FAIL("ERR_PARSE", "%s bad args", verb);
    if (w7_etbe_parse_u32_csv((EtbeRo)toks[10], (int64_t)strlen(toks[10]), iv[4], (EtbeRw)vm.t_cnts, sizeof(vm.t_cnts)) < 0 ||
        w7_etbe_parse_u32_csv((EtbeRo)toks[11], (int64_t)strlen(toks[11]), iv[4], (EtbeRw)vm.t_offs, sizeof(vm.t_offs)) < 0 ||
        w7_etbe_parse_u64_csv((EtbeRo)toks[12], (int64_t)strlen(toks[12]), iv[4], (EtbeRw)vm.peer_offs, sizeof(vm.peer_offs)) < 0)
        RT_ETBE_FAIL("ERR_PARSE", "%s bad CSV metadata", verb);
    rt_etbe_lookup_descs(st, u, 2, sl, d);
    if (!w11_oe_etbe_shard_slots_check((int64_t)d[0].flags, (int64_t)d[0].dtype,
                                       (int64_t)d[1].flags, (int64_t)d[1].dtype, sl[0] == sl[1] ? 1 : 0))
        RT_ETBE_FAIL("ERR_INVALID_ARG", "%s requires distinct matching CUDA BF16/F32 slots", verb);
    bool is_bf = (sl[0]->dtype == DT_BF16);
    int64_t gx = w7_etbe_plan_shard_var((EtbeRo)&vm, sizeof(vm), is_bf, (int64_t)sl[0]->dev_ptr, (int64_t)sl[1]->dev_ptr,
                                        (is_pack ? sl[0] : sl[1])->numel, (is_pack ? sl[1] : sl[0])->numel,
                                        iv[0], iv[1], iv[2], iv[3], iv[4]);
    if (gx < 0) RT_ETBE_FAIL("ERR_INVALID_ARG", "%s alignment/bounds/grid error (%d)", verb, (int)gx);
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    if (!E) return -1;
    if (gx == 0) return 1;
    CUdeviceptr psrc = sl[0]->dev_ptr, pdst = sl[1]->dev_ptr;
    uint32_t Bu = (uint32_t)iv[0], Du = (uint32_t)iv[1], Fu = (uint32_t)iv[2], fou = (uint32_t)iv[3];
    float scale = (float)sd_f;
    void *params[8] = { &psrc, &pdst, &vm, &Bu, &Du, &Fu, &fou, &scale };
    return rt_etbe_launch(st, E->fn[w7_etbe_fn_select(is_pack ? 4 : 3, is_bf)], (unsigned)gx, (unsigned)iv[0],
                          (unsigned)iv[4], 256u, params, is_pack ? "PACK_VAR" : "UNPACK_VAR", errcode, errbuf, errsz) ? 1 : -1;
}

static int rt_etbe_h_scale(RT_ETBE_ARGS) {
    (void)payload; (void)payload_sz;
    uint64_t u[20];
    int64_t iv[8];
    double sd_f = 0.0;
    if (!rt_etbe_parse_wire_args(6, toks, ntoks, 3, 1, u, iv) || !rt_etbe_parse_f64(toks[4], &sd_f))
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_SCALE_INPLACE expects <buf_h> <scale>");
    RtEtbeSlotDesc desc = rt_etbe_slot_desc(rt_lookup_handle(st, u[0]));
    int64_t gx = w7_etbe_plan_scale((int64_t)desc.flags, (int64_t)desc.dtype, (int64_t)desc.dev_ptr, desc.numel);
    if (gx < 0) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_SCALE_INPLACE invalid/unaligned CUDA slot");
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    uint64_t aux[2] = { (uint64_t)gx, rt_etbe_f32_bits(sd_f) };
    return (E && rt_etbe_run_op(st, E, 5, &desc, 1, NULL, 0, NULL, 0, aux, 2, "SCALE_INPLACE", errcode, errbuf, errsz)) ? 1 : -1;
}

static int rt_etbe_h_ln(RT_ETBE_ARGS, bool is_bwd) {
    (void)payload; (void)payload_sz;
    uint64_t u[20];
    int64_t iv[8];
    double eps_d = 0.0;
    RtSlot *sl[8];
    RtEtbeSlotDesc sd[8];
    if (!rt_etbe_parse_wire_args(is_bwd ? 8 : 7, toks, ntoks, 3, 10, u, iv) ||
        !w11_oe_etbe_ln_args_check(is_bwd, ntoks, iv[0], iv[1],
                                   (is_bwd || (rt_etbe_parse_f64(toks[13], &eps_d) && eps_d > 0.0)) ? 1 : 0))
        RT_ETBE_FAIL("ERR_PARSE", is_bwd ? "ETBE_LN_RES_BWD bad args" : "ETBE_LN_RES_FWD bad args");
    rt_etbe_lookup_descs(st, u, 8, sl, sd);
    if (w7_etbe_plan_ln(is_bwd, iv[0], iv[1], is_bwd ? 0 : rt_etbe_f64_bits(eps_d), (int64_t)u[8], (EtbeRo)sd, sizeof(sd)) != 0)
        RT_ETBE_FAIL("ERR_INVALID_ARG", is_bwd ? "ETBE_LN_RES_BWD slot/bounds mismatch" : "ETBE_LN_RES_FWD slot/bounds mismatch");
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    if (!E) return -1;
    if (is_bwd && ((sl[6] && st->cu.cuMemsetD32Async(sl[6]->dev_ptr, 0u, (size_t)iv[1], st->cu.stream) != CUDA_SUCCESS) ||
                   (sl[7] && st->cu.cuMemsetD32Async(sl[7]->dev_ptr, 0u, (size_t)iv[1], st->cu.stream) != CUDA_SUCCESS)))
        RT_ETBE_FAIL("ERR_CUDA", "ETBE_LN_RES_BWD memset failed");
    uint64_t aux[1] = { rt_etbe_f32_bits(eps_d) };
    return rt_etbe_run_op(st, E, is_bwd ? 7 : 6, sd, 8, NULL, 0, iv, 2, aux, 1,
                          is_bwd ? "LN_RES_BWD" : "LN_RES_FWD", errcode, errbuf, errsz) ? 1 : -1;
}

/* ETBE_DELTA_CKPT_INIT <pinned_bytes> */
static int rt_etbe_h_dckpt_init(RT_ETBE_ARGS) {
    uint64_t u[20];
    int64_t iv[8];
    if (!rt_etbe_parse_wire_args(9, toks, ntoks, 3, 1, u, iv))
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_DELTA_CKPT_INIT expects <pinned_bytes>");
    if (!rt_etbe_dckpt_ensure(st, (size_t)u[0], errcode, errbuf, errsz)) return -1;
    RtEtbeState *E = rt_etbe_state(st, false);
    if (rt_etbe_cu_live(st) && !rt_etbe_ensure_devbuf(st, E, &E->gather_ptr, &E->gather_cap, (size_t)u[0], true,
                                                      "gather", errcode, errbuf, errsz))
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
    uint64_t u[20], dense_total = 0, dmeta[RT_ETBE_MAX_DENSE * 2], dptr[RT_ETBE_MAX_DENSE * 2];
    uint64_t dnb[RT_ETBE_MAX_DENSE], xhdr[6], cp[(4 + RT_ETBE_MAX_DENSE) * 3];
    int64_t iv[8];
    RtSlot *core_sl[4];
    RtEtbeSlotDesc core_sd[4];
    RtEtbeSnapGeom g;
    int64_t sc = rt_etbe_parse_wire_args(10, toks, ntoks, 4, 11, u, iv)
        ? w11_oe_etbe_snap_args_check(ntoks, iv[0], iv[1], iv[2], iv[3], iv[4], st->cu.is_capturing ? 1 : 0) : -1;
    if (sc < 0)
        RT_ETBE_FAIL(sc == -1 ? "ERR_PARSE" : "ERR_INVALID_ARG",
                     sc == -1 ? "ETBE_DELTA_CKPT_SNAP bad args" : "ETBE_DELTA_CKPT_SNAP not allowed during capture");
    rt_etbe_lookup_descs(st, u + 2, 4, core_sl, core_sd);
    int max_dirty = (int)iv[2], D = (int)iv[3], n_dense = (int)iv[4];
    rt_etbe_collect_dense(st, toks, 15, n_dense, dmeta, dptr, dnb);
    int64_t prc = w7_etbe_plan_snap(iv[0], iv[1], max_dirty, D, n_dense, (EtbeRo)core_sd, sizeof(core_sd),
                                    (EtbeRo)dmeta, (int64_t)(n_dense * 16), (EtbeRw)&g, sizeof(g),
                                    (EtbeRw)&dense_total, 8);
    if (prc < 0)
        RT_ETBE_FAIL((prc == -1 || prc == -5) ? "ERR_PARSE" : "ERR_INVALID_ARG",
                     "ETBE_DELTA_CKPT_SNAP invalid args/slots (%d)", (int)prc);
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    if (!E) return -1;
    if ((!E->dckpt_init || !E->thread_started || !E->copy_stream || rt_etbe_pinned_cap(E) < (size_t)g.need_pin) &&
        !rt_etbe_dckpt_ensure(st, (size_t)w7_etbe_lifecycle_plan(3, 0, 1, (int64_t)g.need_pin), errcode, errbuf, errsz))
        return -1;
    if (max_dirty > 0 && !rt_etbe_ensure_devbuf(st, E, &E->gather_ptr, &E->gather_cap,
                                                (size_t)(g.g_acc_sz + g.g_rows_sz + g.g_w_sz), true, "gather",
                                                errcode, errbuf, errsz))
        return -1;
    int64_t xmeta[7] = { max_dirty, D, n_dense, core_sl[0]->numel, core_sl[1]->numel,
                         (int64_t)E->gather_ptr, (int64_t)core_sl[3]->dev_ptr };
    int64_t ncp = w7_etbe_plan_snap_xfr((EtbeRo)xmeta, sizeof(xmeta), (EtbeRo)&g, sizeof(g),
                                        (EtbeRo)dptr, (int64_t)(n_dense * 16),
                                        (EtbeRw)xhdr, sizeof(xhdr), (EtbeRw)cp, sizeof(cp));
    if (ncp < 1) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_SNAP transfer plan failed");
    RtPathRef pref;
    if (!rt_etbe_resolve_path(st, toks[3], true, &pref, errcode, errbuf, errsz)) return -1;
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
        if (!rt_etbe_run_op(st, E, 8, core_sd, 4, NULL, 0, iv, 4, xhdr, 4, "gather_dirty", errcode, errbuf, errsz)) {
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
    (void)w7_etbe_init_delta_hdr((EtbeRw)&ds->hdr, sizeof(ds->hdr), (int64_t)core_sl[0]->dtype,
                                 (int64_t)u[0], iv[0], iv[1], D, (int64_t)u[1], n_dense, (int64_t)dense_total);
    ds->max_dirty = (uint32_t)max_dirty;
    ds->D = (uint32_t)D;
    ds->elem_bytes = (size_t)g.esz;
    if (n_dense > 0) memcpy(ds->dense_sizes, dnb, (size_t)n_dense * sizeof(uint64_t));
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
    char ecopy[192];
    memcpy(ecopy, E->last_err, sizeof(ecopy));
    E->last_err[0] = '\0';
    double sm = E->last_snap_ms, dm = E->last_disk_ms;
    pthread_mutex_unlock(&E->mu);
    if (ecopy[0] != '\0') RT_ETBE_FAIL("ERR_IO", "ETBE_DELTA_CKPT_WAIT: %s", ecopy);
    snprintf(payload, payload_sz, "done %.3f %.3f", sm, dm);
    return 1;
}

static int rt_etbe_apply_body(RtState *st, RtEtbeState *E, const RtEtbeDeltaHeader *hdr, const uint8_t *buf,
                              uint64_t body, const RtEtbeSlotDesc *csd, const uint64_t *u, const int64_t *iv,
                              const uint64_t *dense_nb, const uint64_t *dptr,
                              char *errcode, char *errbuf, size_t errsz) {
    uint64_t ap[9], cp[(3 + RT_ETBE_MAX_DENSE) * 3];
    int64_t vrc = w7_etbe_verify_delta_body((EtbeRo)hdr, sizeof(*hdr), buf, (int64_t)body, iv[1],
                                            (EtbeRo)dense_nb, RT_ETBE_MAX_DENSE * 8, iv[2]);
    if (vrc == -1) RT_ETBE_FAIL("ERR_IO", "ETBE_DELTA_CKPT_APPLY checksum mismatch");
    if (vrc < 0) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_APPLY dense mismatch (%d)", (int)vrc);
    if (w7_etbe_plan_apply((int64_t)hdr->n_dirty, (int64_t)hdr->n_dense, iv[0], (int64_t)csd[0].dtype, csd[0].numel,
                           csd[1].numel, (int64_t)u[2], (int64_t)u[3], (int64_t)u[4], (EtbeRw)ap, sizeof(ap)) != 0)
        RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_APPLY layout overflow");
    if (hdr->n_dirty > 0 && u[3] > 0 &&
        !rt_etbe_ensure_devbuf(st, E, &E->gather_ptr, &E->gather_cap, (size_t)ap[5], true, "gather",
                               errcode, errbuf, errsz))
        return -1;
    int64_t ameta[5] = { hdr->n_dirty, (int64_t)u[3], iv[1], iv[2], (int64_t)E->gather_ptr };
    int64_t counts = w7_etbe_plan_apply_xfr(1, (EtbeRo)ameta, sizeof(ameta), NULL, 0,
                                            (EtbeRo)dptr, (int64_t)(iv[2] * 16), (EtbeRo)ap, sizeof(ap),
                                            (EtbeRw)cp, sizeof(cp));
    if (counts < 0) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_APPLY transfer plan failed");
    int64_t nsc = counts & 0xFFFF, ndn = counts >> 16;
    if (nsc > 0) {
        /* No earlier snapshot D2H or scatter may still read the shared gather buffer before H2D overwrites it. */
        rt_etbe_quiesce(st, E);
        if (!rt_etbe_h2d_list(st, buf, cp, nsc)) RT_ETBE_FAIL("ERR_CUDA", "ETBE_DELTA_CKPT_APPLY H2D failed");
        uint64_t saux[5] = { cp[1], cp[4], cp[7], hdr->n_dirty, hdr->src_global_base };
        if (!rt_etbe_run_op(st, E, 9, csd, 2, u, 5, iv, 1, saux, 5, "scatter_dirty", errcode, errbuf, errsz))
            return -1;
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
    uint64_t u[20], ap[9], body = 0, dmeta[RT_ETBE_MAX_DENSE * 2], dptr[RT_ETBE_MAX_DENSE * 2];
    uint64_t dense_nb[RT_ETBE_MAX_DENSE];
    int64_t iv[8];
    RtSlot *csl[2];
    RtEtbeSlotDesc csd[2];
    int64_t ac = rt_etbe_parse_wire_args(12, toks, ntoks, 4, 8, u, iv)
        ? w11_oe_etbe_apply_args_check(ntoks, iv[0], iv[1], iv[2], st->cu.is_capturing ? 1 : 0) : -1;
    if (ac < 0)
        RT_ETBE_FAIL(ac == -1 ? "ERR_PARSE" : "ERR_INVALID_ARG",
                     ac == -1 ? "ETBE_DELTA_CKPT_APPLY bad args" : "ETBE_DELTA_CKPT_APPLY not allowed during capture");
    rt_etbe_lookup_descs(st, u, 2, csl, csd);
    rt_etbe_collect_dense(st, toks, 12, (int)iv[2], dmeta, dptr, dense_nb);
    int64_t pre_m[5] = { iv[0], iv[2], (int64_t)u[2], (int64_t)u[3], (int64_t)u[4] };
    int64_t drc = w7_etbe_plan_apply_xfr(0, (EtbeRo)pre_m, sizeof(pre_m), (EtbeRo)csd, sizeof(csd),
                                         (EtbeRo)dmeta, (int64_t)(iv[2] * 16), NULL, 0, (EtbeRw)ap, sizeof(ap));
    if (drc < 0) {
        static const char *const dmsgs[3] = {
            "ETBE_DELTA_CKPT_APPLY bad dense handle",
            "ETBE_DELTA_CKPT_APPLY invalid slots or destination rows exceed local shard",
            "ETBE_DELTA_CKPT_APPLY dense handle not CUDA"
        };
        RT_ETBE_FAIL(drc == -1 ? "ERR_PARSE" : "ERR_INVALID_ARG", "%s", dmsgs[(-drc - 1) % 3]);
    }
    RtEtbeState *E = rt_etbe_ensure_mod(st, errcode, errbuf, errsz);
    RtPathRef pref;
    if (!E || !rt_etbe_resolve_path(st, toks[3], false, &pref, errcode, errbuf, errsz)) return -1;
    int fd = rt_pg_open_read(&pref);
    rt_pg_release(&pref);
    if (fd < 0) RT_ETBE_FAIL("ERR_IO", "ETBE_DELTA_CKPT_APPLY open failed");
    struct stat sb;
    RtEtbeDeltaHeader hdr;
    bool hdr_ok = fstat(fd, &sb) == 0 && S_ISREG(sb.st_mode) && sb.st_size >= (off_t)sizeof(hdr) &&
                  rt_etbe_io_fd(fd, (uint8_t *)&hdr, sizeof(hdr), false, 0) &&
                  w7_etbe_validate_delta_hdr((EtbeRo)&hdr, sizeof(hdr), (int64_t)sb.st_size,
                                             (int64_t)csl[0]->dtype, iv[0], (EtbeRw)&body, 8) == 1;
    uint8_t *buf = (hdr_ok && body) ? (uint8_t *)malloc((size_t)body) : NULL;
    bool io_ok = hdr_ok && (!body || (buf && rt_etbe_io_fd(fd, buf, (size_t)body, false, (off_t)sizeof(hdr))));
    close(fd);
    if (!hdr_ok) RT_ETBE_FAIL("ERR_INVALID_ARG", "ETBE_DELTA_CKPT_APPLY header mismatch, size mismatch or corrupt");
    if (body && !buf) RT_ETBE_FAIL("ERR_OOM", "ETBE_DELTA_CKPT_APPLY OOM");
    if (!io_ok) { free(buf); RT_ETBE_FAIL("ERR_IO", "ETBE_DELTA_CKPT_APPLY truncated file"); }
    int rc = rt_etbe_apply_body(st, E, &hdr, buf, body, csd, u, iv, dense_nb, dptr, errcode, errbuf, errsz);
    free(buf);
    if (rc > 0) snprintf(payload, payload_sz, "%u %" PRIu64, hdr.n_dirty, hdr.step);
    return rc;
}

/* ETBE_TABLE_MIGRATE_P2P <pg_id> <n_ops> (<src_r> <dst_r> <buf_h> <elem_off> <elem_cnt>)...
 * Every op is validated before ncclGroupStart so malformed requests never abort the communicator mid-group. */
static int rt_etbe_h_migrate(RT_ETBE_ARGS) {
    uint64_t u[20], tot_bytes = 0;
    int64_t iv[8];
    RtEtbeMigIn min[64];
    RtEtbeMigOut mout[64];
    if (!rt_etbe_parse_wire_args(13, toks, ntoks, 3, 2, u, iv))
        RT_ETBE_FAIL("ERR_PARSE", "ETBE_TABLE_MIGRATE_P2P bad args");
    RtDistGroup *pg = rt_etbe_nccl_pg(st, (int)iv[0], 0, "ETBE_TABLE_MIGRATE_P2P", errcode, errbuf, errsz);
    if (!pg) return -1;
    for (int i = 0; i < (int)iv[1]; ++i) {
        int sr = -1, dr = -1;
        uint64_t bh = 0, eoff = 0, ecnt = 0;
        if (!rt_parse_int(toks[5 + 5 * i], &sr) || !rt_parse_int(toks[6 + 5 * i], &dr) ||
            !rt_parse_u64(toks[7 + 5 * i], &bh) || !rt_parse_u64(toks[8 + 5 * i], &eoff) ||
            !rt_parse_u64(toks[9 + 5 * i], &ecnt)) {
            min[i] = (RtEtbeMigIn){ 0, 0, 0, 0, 8u, 0, 0, 0 };
            continue;
        }
        RtSlot *s = (pg->rank == sr || pg->rank == dr) ? rt_lookup_handle(st, bh) : NULL;
        ncclDataType_t ndt = ncclFloat32;
        uint64_t fl = s ? (1u | (s->is_cuda ? 2u : 0u) | (rt_dtype_to_nccl(s->dtype, &ndt) ? 4u : 0u)) : 0u;
        min[i] = (RtEtbeMigIn){ sr, dr, eoff, ecnt, fl, s ? (uint64_t)s->dtype : 0u,
                                s ? s->numel : 0, s ? (uint64_t)s->dev_ptr : 0u };
    }
    int64_t nmine = w7_etbe_plan_migrate(pg->world_size, pg->rank, iv[1], (EtbeRo)min, sizeof(min),
                                         (EtbeRw)mout, sizeof(mout), (EtbeRw)&tot_bytes, 8);
    if (nmine < 0)
        RT_ETBE_FAIL(nmine <= -1000 ? "ERR_INVALID_ARG" : "ERR_PARSE", "ETBE_TABLE_MIGRATE_P2P bad op (%d)", (int)nmine);
    double t0 = rt_etbe_now_ms();
    rt_nccl_mark_launch(st);
    if (!rt_etbe_exec_p2p(pg, st->cu.stream, mout, nmine))
        RT_ETBE_FAIL("ERR_DIST_NCCL", "ETBE_TABLE_MIGRATE_P2P failed");
    if (!rt_nccl_wait(st, pg, "ETBE_TABLE_MIGRATE_P2P", errcode, errbuf, errsz)) return -1;
    snprintf(payload, payload_sz, "%" PRIu64 " %.3f", tot_bytes, rt_etbe_now_ms() - t0);
    return 1;
}

static int rt_etbe_h_ln_fwd(RT_ETBE_ARGS) {
    return rt_etbe_h_ln(st, toks, ntoks, payload, payload_sz, errcode, errbuf, errsz, false);
}
static int rt_etbe_h_ln_bwd(RT_ETBE_ARGS) {
    return rt_etbe_h_ln(st, toks, ntoks, payload, payload_sz, errcode, errbuf, errsz, true);
}

/* RPC Dispatcher (wired into rt_try_ext_dispatch): 1 = OK, -1 = ERROR, 0 = pass through. */
static int rt_cuda_etbe_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload,
                                     size_t payload_sz, char *errcode, char *errbuf, size_t errsz) {
    int64_t vid = verb ? w7_etbe_verb_id((EtbeRo)verb, (int64_t)strlen(verb)) : 0;
    if (vid <= 0) return 0;
    payload[0] = '\0';
    if (vid == 14 || vid == 15)
        return rt_etbe_h_shard_var(st, toks, ntoks, payload, payload_sz, errcode, errbuf, errsz, vid == 14);
    /* Pin handle arguments during CUDA graph capture. */
    if (st->cu.is_capturing) {
        uint64_t handles[32];
        int nh = 0;
        for (int t = 3; t < ntoks && nh < 32; ++t) {
            uint64_t h = 0;
            if (rt_parse_u64(toks[t], &h) && h > 0 && rt_lookup_handle(st, h)) handles[nh++] = h;
        }
        if (nh > 0 && !rt_cuda_flash_capture_slots(st, handles, nh, errcode, errbuf, errsz)) return -1;
    }
    static int (*const k_handlers[13])(RT_ETBE_ARGS) = {
        rt_etbe_h_prepare, rt_etbe_h_init_tables, rt_etbe_h_fwd, rt_etbe_h_bwd_update,
        rt_etbe_h_alltoallv, rt_etbe_h_scale, rt_etbe_h_ln_fwd, rt_etbe_h_ln_bwd,
        rt_etbe_h_dckpt_init, rt_etbe_h_dckpt_snap, rt_etbe_h_dckpt_wait, rt_etbe_h_dckpt_apply, rt_etbe_h_migrate
    };
    return k_handlers[vid - 1](st, toks, ntoks, payload, payload_sz, errcode, errbuf, errsz);
}

#undef RT_ETBE_ARGS
#undef RT_ETBE_FAIL

#endif /* ALIEN_ML_RT_CUDA_ELASTIC_TBE_H */
