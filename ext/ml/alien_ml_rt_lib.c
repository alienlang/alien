/* In-process shared-library build of the Alien-ML runtime: libalien_ml_rt.so.
 * Compiles alien_ml_rt.c (ALIEN_ML_RT_LIBRARY) plus rt_ffi_api.h C ABI on the same RtState/dispatch path.
 * Build: make ml-runtime (with Vulkan), or standalone CPU/CUDA:
 *   ./build/alien-run --lib-dir lib ext/ml/build_rt_lib_leaves.aln --out-dir ext/ml/build
 *   W2=$(./build/alien-run --lib-dir lib ext/ml/kernels/build_fs_leaf_obj.aln --batch-w2 all --out-dir ext/ml/build --cache)
 *   cc -std=c11 -O3 -march=native -ffp-contract=off -fno-fast-math -Wall -Wextra -Werror -fPIC -shared \
 *      -fvisibility=hidden ext/ml/alien_ml_rt_lib.c $W2 ext/ml/build/rt_dlpack_leaves.o \
 *      ext/ml/build/rt_dw_stream_leaves.o -o ext/ml/build/libalien_ml_rt.so -pthread -ldl -lm
 */

#define ALIEN_ML_RT_LIBRARY 1

/* Daemon-only helpers (signal handler, accept loop support) are unused without main(). */
#if defined(__GNUC__) || defined(__clang__)
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wunused-function"
#endif
#include "alien_ml_rt.c"
#if defined(__GNUC__) || defined(__clang__)
#pragma GCC diagnostic pop
#endif

#include <stdarg.h>

#include "rt_ffi_api.h"

#ifndef ALIEN_ML_HAVE_C7A_RT_LIB_LEAVES
#error "ext/ml/alien_ml_rt_lib.c requires Wave C7A leaves (rt_lib_ffi_leaves.o + -DALIEN_ML_HAVE_C7A_RT_LIB_LEAVES)"
#endif

typedef struct {
    int64_t trimmed_len;
    int64_t payload_off;
} C7aRespInfo;

typedef struct {
    RtDLTensor dl_tensor;
    int64_t dims[8];
    int64_t prod;
} C7aDlpackOut;

extern int64_t c7a_ffi_code_status(const uint8_t *, int64_t, int64_t);
extern int64_t c7a_ffi_backend_kind(const uint8_t *, int64_t);
extern int64_t c7a_ffi_shm_verb_kind(const uint8_t *, int64_t, uint8_t *, int64_t);
extern int64_t c7a_ffi_parse_internal_resp(const uint8_t *, int64_t, uint8_t *, int64_t);
extern int64_t c7a_ffi_parse_handles(const uint8_t *, int64_t, uint8_t *, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t c7a_ffi_fmt_paged_attn(uint8_t *, int64_t, const uint8_t *, int64_t, int64_t, int64_t, int64_t, int64_t,
                                      int64_t, int64_t, int64_t, int64_t);
extern int64_t c7a_ffi_fmt_qgemm(uint8_t *, int64_t, const uint8_t *, int64_t, int64_t, int64_t, int64_t, int64_t,
                                 int64_t, int64_t);
extern int64_t c7a_ffi_fill_view(uint8_t *, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t,
                                 int64_t, int64_t, int64_t);
extern int64_t c7a_ffi_dlpack_export_plan(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t,
                                          const uint8_t *, int64_t, uint8_t *, int64_t);
extern int64_t c7a_ffi_async_dma_plan(int64_t, int64_t, int64_t);
extern int64_t c7a_ffi_validate_args(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t c7a_ffi_plan_check_cg_out(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t c7a_ffi_ctx_find_slot(const uint8_t *, int64_t, int64_t, int64_t, int64_t);
extern int64_t c7a_ffi_create_check(const uint8_t *, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, uint8_t *,
                                    int64_t);
extern int64_t c7a_ffi_pinned_prep_cleanup(uint8_t *, int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t c7a_ffi_pinned_find(const uint8_t *, int64_t, int64_t, int64_t, int64_t);

/* The shared DLPack include pins the rest of the RtSlot layout. */
_Static_assert(RT_HANDLE_SLOT_BITS == 15 && offsetof(RtSlot, is_kv_pool) == 49 &&
               offsetof(RtSlot, is_mmap) == 52 && offsetof(RtSlot, mmap_writable) == 53 &&
               offsetof(RtSlot, is_readonly) == 54 && offsetof(RtSlot, reuse_seen) == 220,
               "FFI batch lookup ABI");
extern int64_t c7a_ffi_plan_slots(void *, int64_t, int64_t, int64_t, const void *, int64_t, void *, int64_t,
                                  int64_t, int64_t, int64_t, int64_t);
extern int64_t c7a_ffi_download_slots(void *, int64_t, int64_t, int64_t, const void *, int64_t, void *, int64_t,
                                      int64_t, const void *, int64_t, const void *, int64_t, void *, int64_t);
#define FFI_SLOT_TABLE(st) (st)->slots, sizeof((st)->slots), (int64_t)(uintptr_t)(st)->slots, (int64_t)(st)->comp_epoch

static void ffi_shampoo_cleanup_session(RtState *st, uint64_t sid, bool cuda_abandoned);
static void ffi_shampoo_fork_reset(void);
static void ffi_swish_ln_cleanup_session(RtState *st, uint64_t sid, bool cuda_abandoned);
static void ffi_swish_ln_fork_reset(void);
static void ffi_wgmma_cleanup_session(RtState *st, uint64_t sid, bool cuda_abandoned);
static void ffi_wgmma_fork_reset(void);
static void ffi_fp8_lt_abandon_session(RtState *st);

#define C7A_OFF(T, f, o) (offsetof(T, f) == (o))
_Static_assert(RT_FFI_F32 == DT_F32 && RT_FFI_F64 == DT_F64 && RT_FFI_I32 == DT_I32 && RT_FFI_U32 == DT_U32 &&
                   RT_FFI_I64 == DT_I64 && RT_FFI_U64 == DT_U64 && RT_FFI_BOOL == DT_BOOL &&
                   RT_FFI_F16 == DT_F16 && RT_FFI_BF16 == DT_BF16 && RT_FFI_U8 == DT_U8 &&
                   DT_F32 == 0 && DT_F64 == 1 && DT_I32 == 2 && DT_U32 == 3 && DT_I64 == 4 &&
                   DT_U64 == 5 && DT_BOOL == 6 && DT_F16 == 7 && DT_BF16 == 8 && DT_U8 == 9,
               "RT_FFI dtype codes must match RtDtype 0..9");
_Static_assert(sizeof(RtDLDataType) == 4 && C7A_OFF(RtDLDataType, code, 0) && C7A_OFF(RtDLDataType, bits, 1) &&
                   C7A_OFF(RtDLDataType, lanes, 2) && sizeof(RtDLDevice) == 8 && C7A_OFF(RtDLDevice, device_type, 0) &&
                   C7A_OFF(RtDLDevice, device_id, 4) && sizeof(RtDLTensor) == 48 && C7A_OFF(RtDLTensor, data, 0) &&
                   C7A_OFF(RtDLTensor, device, 8) && C7A_OFF(RtDLTensor, ndim, 16) && C7A_OFF(RtDLTensor, dtype, 20) &&
                   C7A_OFF(RtDLTensor, shape, 24) && C7A_OFF(RtDLTensor, strides, 32) &&
                   C7A_OFF(RtDLTensor, byte_offset, 40) && sizeof(RtDLManagedTensor) == 64 &&
                   sizeof(C7aDlpackOut) == 120 && C7A_OFF(C7aDlpackOut, dl_tensor, 0) &&
                   C7A_OFF(C7aDlpackOut, dims, 48) && C7A_OFF(C7aDlpackOut, prod, 112),
               "DLPack and C7aDlpackOut ABI pins");
_Static_assert(sizeof(RtFfiTensorView) == 64 && C7A_OFF(RtFfiTensorView, data, 0) &&
                   C7A_OFF(RtFfiTensorView, dev_ptr, 8) && C7A_OFF(RtFfiTensorView, handle, 16) &&
                   C7A_OFF(RtFfiTensorView, numel, 24) && C7A_OFF(RtFfiTensorView, nbytes, 32) &&
                   C7A_OFF(RtFfiTensorView, dtype, 40) && C7A_OFF(RtFfiTensorView, elem_bytes, 44) &&
                   C7A_OFF(RtFfiTensorView, device_type, 48) && C7A_OFF(RtFfiTensorView, device_id, 52) &&
                   C7A_OFF(RtFfiTensorView, read_only, 56) && C7A_OFF(RtFfiTensorView, reserved, 60) &&
                   sizeof(C7aRespInfo) == 16 && C7A_OFF(C7aRespInfo, trimmed_len, 0) &&
                   C7A_OFF(C7aRespInfo, payload_off, 8),
               "RtFfiTensorView and C7aRespInfo ABI pins");
_Static_assert(RT_FFI_OK == 0 && RT_FFI_E_INVAL == -1 && RT_FFI_E_OVERFLOW == -4 && RT_FFI_E_RPC == -5 &&
                   RT_FFI_E_OOM == -6 && RT_FFI_E_STALE == -7 && RT_FFI_E_DTYPE == -8 &&
                   RT_FFI_E_UNSUPPORTED == -9 && RT_FFI_E_POISONED == -10 && RT_FFI_E_CUDA == -11 &&
                   RT_FFI_DEVICE_CPU == 1 && RT_FFI_DEVICE_CUDA == 2 && RT_FFI_PLAN_FLAGS_MASK == 7u &&
                   RT_FFI_MULTI_MAX == RT_PLAN_MAX_IO && RT_PLAN_MAX_IO == 4096 &&
                   RT_FFI_PA_Q == 0 && RT_FFI_PA_K_POOL == 1 && RT_FFI_PA_V_POOL == 2 &&
                   RT_FFI_PA_BLOCK_TABLE == 3 && RT_FFI_PA_Q_LENS == 4 && RT_FFI_PA_SEQ_LENS == 5 &&
                   RT_FFI_PA_K_NEW == 6 && RT_FFI_PA_V_NEW == 7 && RT_FFI_PA_SLOT_MAP == 8 &&
                   RT_FFI_PA_NHANDLES == 9,
               "C7A RT_FFI constant ABI pins");

/* Request/response scratch for the typed helpers: PLAN_RUN carries at most 2 * RT_PLAN_MAX_IO handles. */
#define RT_FFI_SCRATCH_BYTES ((size_t)(2 * RT_PLAN_MAX_IO + 16) * 24u)

/* Per-context in-process runtime slot: each context owns its own RtState, opaque salted handle,
 * session id, closed flag, and private command/scratch buffers. */
typedef struct {
    bool in_use;
    bool is_singleton;
    bool closed;
    uint64_t session_id;
    RtFfiState *handle;
    RtState *st;
    char *line;
    size_t line_cap;
    char *req;
    char *resp;
    struct FfiDwStream *dw;
} FfiCtxSlot;
_Static_assert(sizeof(FfiCtxSlot) == 72 && C7A_OFF(FfiCtxSlot, in_use, 0) && C7A_OFF(FfiCtxSlot, is_singleton, 1) &&
                   C7A_OFF(FfiCtxSlot, closed, 2) && C7A_OFF(FfiCtxSlot, session_id, 8) &&
                   C7A_OFF(FfiCtxSlot, handle, 16) && C7A_OFF(FfiCtxSlot, st, 24) && C7A_OFF(FfiCtxSlot, line, 32) &&
                   C7A_OFF(FfiCtxSlot, line_cap, 40) && C7A_OFF(FfiCtxSlot, req, 48) && C7A_OFF(FfiCtxSlot, resp, 56) &&
                   C7A_OFF(FfiCtxSlot, dw, 64),
               "FfiCtxSlot ABI pin");

/* Per-session non-aliasing scratch for multi-tensor and plan FFI entry points
 * (owned by RtState.ffi_scratch; freed in rt_cleanup_all_ex and ffi_fork_drop_abandoned_ctxs). */
typedef struct {
    RtSlot *write_slots[RT_FFI_MULTI_MAX];
    RtSlot *dl_slots[RT_FFI_MULTI_MAX];
    CUdeviceptr cg_patch_dst[RT_PLAN_MAX_IO];
    CUdeviceptr cg_copy_dst[RT_PLAN_MAX_IO];
    uint64_t cg_alloc_hs[RT_PLAN_MAX_IO];
    RtSlot *one_in_slots[RT_PLAN_MAX_IO];
    RtSlot *one_reuse_slots[RT_PLAN_MAX_IO];
    RtSlot *d2h_slots[RT_PLAN_MAX_IO];
    RtSlot *sync_in_slots[RT_PLAN_MAX_IO];
    RtSlot *sync_reuse_slots[RT_PLAN_MAX_IO];
} RtFfiScratch;

static inline RtFfiScratch *ffi_ensure_scratch(RtState *st) {
    if (!st) return NULL;
    if (st->ffi_scratch) return (RtFfiScratch *)st->ffi_scratch;
    if (RT_SCRATCH_OOM_HIT(2)) return NULL;
    RtFfiScratch *fs = (RtFfiScratch *)malloc(sizeof(*fs));
    if (!fs) return NULL;
    st->ffi_scratch = fs;
    return fs;
}

/* Serializes entry points into the runtime registries and per-context dispatcher. */
static pthread_mutex_t g_ffi_mu = PTHREAD_MUTEX_INITIALIZER;
/* Live in-process contexts (slot 0 is checked first on the fast path). */
static FfiCtxSlot g_ffi_ctxs[RT_FFI_MAX_CONTEXTS];
static int g_ffi_live_count = 0;
static bool g_ffi_singleton_live = false;
/* Mirrors the active singleton RtState* (legacy white-box harnesses inspect g_ffi_live;
 * the pointer is set here and read by test harnesses that link the .so, so the accessor
 * below keeps it visible to the compiler). */
static RtState *g_ffi_live = NULL;

/* Returns the singleton live RtState* for white-box test harnesses. */
RT_FFI_API void *alien_ml_ffi_live_state(void) {
    pthread_mutex_lock(&g_ffi_mu);
    void *p = g_ffi_live;
    pthread_mutex_unlock(&g_ffi_mu);
    return p;
}
/* Currently entered slot (non-NULL only while g_ffi_mu is held inside an entry point). */
static FfiCtxSlot *g_ffi_active_slot = NULL;
/* Monotonic session id generator (0 is never used; ids are never reused). */
static uint64_t g_ffi_next_session_id = 0;
/* Random odd mask mixed into every handle (chosen at the first create), so handles are never NULL, never
 * aligned like a real object pointer, and not guessable from the session id. */
static uint64_t g_ffi_handle_salt = 0;
/* The calling thread's own CUDA binding as the current call found it (g_ffi_prev_known: the driver could
 * report it), and whether ffi_bind_cuda replaced it with the session context (ffi_leave then restores it;
 * alien_ml_ffi_destroy restores it either way). */
static CUcontext g_ffi_prev_ctx = NULL;
static bool g_ffi_prev_known = false;
static bool g_ffi_ctx_swapped = false;
/* Set when the current call could not bind the session context (only destroy and stats continue then). */
static bool g_ffi_bind_failed = false;
/* Session ids stop at 2^59 - 1, so an id and its handle token (a salt below 2^47 XOR id << 1) both stay below
 * 2^60 and fit an Alien fixnum (lib/ml/runtime_ffi.aln holds them as i64), and ids never wrap to 0. */
#define FFI_SESSION_ID_MAX ((UINT64_C(1) << 59) - 1)
/* Process-wide count of DLPack descriptors whose deleter has not run yet. */
static _Atomic int64_t g_ffi_dl_live = 0;
/* Per-thread last error message and lock/atfork state (one TLS block avoids multiple __tls_get_addr calls). */
typedef struct {
    char err[512];
    bool in_call; /* This thread holds g_ffi_mu, including during a runtime compiler fork. */
    bool fork_held;
} FfiTls;
static _Thread_local FfiTls g_ffi_tls;

/* Tracked pinned host allocations (protected by g_ffi_mu; freed on pinned_free or session destroy). */
typedef struct {
    void *ptr;
    uint64_t sid;
    bool is_cu_host;
    bool orphaned;
} FfiPinnedEntry;
_Static_assert(sizeof(FfiPinnedEntry) == 24 && C7A_OFF(FfiPinnedEntry, ptr, 0) && C7A_OFF(FfiPinnedEntry, sid, 8) &&
                   C7A_OFF(FfiPinnedEntry, is_cu_host, 16) && C7A_OFF(FfiPinnedEntry, orphaned, 17) &&
                   FFI_SESSION_ID_MAX == UINT64_C(576460752303423487),
               "FfiPinnedEntry ABI pin");
#undef C7A_OFF
static FfiPinnedEntry *g_ffi_pinned = NULL;
static size_t g_ffi_pinned_len = 0;
static size_t g_ffi_pinned_cap = 0;

/* Clear a stale hint without confusing a lost replay with a joinable live plan. */
static bool ffi_pending_plans(RtState *st) {
    for (int i = 0; i < RT_MAX_PLANS; ++i)
        if (st->plans[i] && st->plans[i]->cg_async_pending) return true;
    st->plan_async_maybe = false;
    return false;
}

static bool ffi_join_async_slow(RtState *st) {
    if (!st->is_cuda || !st->cu.loaded || st->cu.is_capturing || !ffi_pending_plans(st)) return true;
    if (!rt_plan_join_async_all(st)) return false;
    if (rt_cuda_sync(st) != CUDA_SUCCESS) {
        st->poisoned = true;
        return false;
    }
    st->plan_async_maybe = false;
    return true;
}

/* Joins any unjoined in-process async plan replays on CUDA before memory release or host readback. */
static inline bool ffi_join_async_if_pending(RtState *st) {
    if (__builtin_expect(!st || !st->plan_async_maybe, 1)) return true;
    return ffi_join_async_slow(st);
}

/* CUDA-free liveness check for whether session st still has any unjoined async plan replay
 * (or dropped an unconfirmed replay via rt_plan_cg_destroy). Clears a stale plan_async_maybe
 * hint when no plan is actually pending so an idle poisoned session does not block healthy
 * peers' pinned_free or orphan their pinned buffers on destroy. */
static bool ffi_session_has_pending_async_plan(RtState *st) {
    return st && (st->plan_async_lost || (st->plan_async_maybe && ffi_pending_plans(st)));
}

/* Drains pending async DMA and async plan replays across all other live CUDA sessions in g_ffi_ctxs
 * before freeing a process-wide CUDA pinned host buffer (caller holds g_ffi_mu).
 * Temporarily binds each peer session's CUDA context when needed and restores the active binding. */
static bool ffi_drain_peer_sessions_for_pinned(RtState *cur_st, uint64_t cur_sid,
                                               int32_t *err_rc_out, const char **err_msg_out) {
    for (int j = 0; j < RT_FFI_MAX_CONTEXTS; ++j) {
        if (!g_ffi_ctxs[j].in_use || g_ffi_ctxs[j].st == NULL) continue;
        if (g_ffi_ctxs[j].session_id == cur_sid || g_ffi_ctxs[j].st == cur_st) continue;
        RtState *ost = g_ffi_ctxs[j].st;
        if (!ost->is_cuda || !ost->cu.loaded) continue;
        bool has_async_plan = ffi_session_has_pending_async_plan(ost);
        bool need_drain = ost->cu.async_dma_pending || has_async_plan;
        if (!need_drain) continue;
        if (ost->poisoned) {
            if (err_rc_out) *err_rc_out = RT_FFI_E_POISONED;
            if (err_msg_out) *err_msg_out = "ERR_SESSION_POISONED live peer CUDA session is poisoned";
            return false;
        }
        if (ost->cu.is_capturing || ost->cu.capture_stuck) {
            if (err_rc_out) *err_rc_out = RT_FFI_E_UNSUPPORTED;
            if (err_msg_out) *err_msg_out = "ERR_CAPTURE peer session capturing with pending async DMA";
            return false;
        }
        CUcontext saved_ctx = NULL;
        bool had_saved = (ost->cu.cuCtxGetCurrent != NULL && ost->cu.cuCtxGetCurrent(&saved_ctx) == CUDA_SUCCESS);
        bool switched = false;
        if (ost->cu.ctx != NULL && ost->cu.cuCtxSetCurrent != NULL && (!had_saved || saved_ctx != ost->cu.ctx)) {
            if (ost->cu.cuCtxSetCurrent(ost->cu.ctx) != CUDA_SUCCESS) {
                if (err_rc_out) *err_rc_out = RT_FFI_E_POISONED;
                if (err_msg_out) *err_msg_out = "ERR_SESSION_POISONED failed to bind peer CUDA context";
                return false;
            }
            switched = true;
        }
        bool ok = true;
        int32_t fail_rc = RT_FFI_E_POISONED;
        const char *fail_msg = "ERR_SESSION_POISONED failed to drain peer async DMA";
        if (ost->cu.async_dma_pending && !rt_cuda_drain_async_dma(ost)) {
            ok = false;
            fail_rc = ost->poisoned ? RT_FFI_E_POISONED : RT_FFI_E_UNSUPPORTED;
            fail_msg = ost->poisoned ? "ERR_SESSION_POISONED failed to drain peer async DMA"
                                     : "ERR_CAPTURE peer async DMA stream capturing";
        }
        if (ok && has_async_plan) {
            int peer_cap = ost->plan_async_lost ? -1 : rt_cuda_capture_state(ost);
            if (peer_cap > 0) {
                ok = false;
                fail_rc = RT_FFI_E_UNSUPPORTED;
                fail_msg = "ERR_CAPTURE peer session capturing with pending async plan";
            } else if (peer_cap < 0 || !rt_plan_join_async_all(ost) || rt_cuda_sync(ost) != CUDA_SUCCESS) {
                ost->poisoned = true;
                ok = false;
                fail_rc = RT_FFI_E_POISONED;
                fail_msg = "ERR_SESSION_POISONED failed to drain peer async plan";
            } else {
                ost->plan_async_maybe = false;
            }
        }
        if (switched) {
            CUcontext restore_ctx = had_saved
                                        ? saved_ctx
                                        : ((cur_st && cur_st->is_cuda && cur_st->cu.loaded && !g_ffi_bind_failed)
                                               ? cur_st->cu.ctx
                                               : NULL);
            if (ost->cu.cuCtxSetCurrent(restore_ctx) != CUDA_SUCCESS && ok) {
                ok = false;
                fail_rc = RT_FFI_E_POISONED;
                fail_msg = "ERR_SESSION_POISONED failed to restore CUDA context after peer drain";
            }
        }
        if (!ok) {
            if (err_rc_out) *err_rc_out = fail_rc;
            if (err_msg_out) *err_msg_out = fail_msg;
            return false;
        }
    }
    return true;
}

/* Releases all pinned host buffers owned by sid (caller holds g_ffi_mu, st still live). */
static void ffi_pinned_cleanup_session(RtState *st, uint64_t sid) {
    if (g_ffi_pinned_len == 0) {
        if (g_ffi_pinned != NULL) {
            free(g_ffi_pinned);
            g_ffi_pinned = NULL;
            g_ffi_pinned_cap = 0;
        }
        return;
    }
    /* If this CUDA session is torn down while async DMA or async plan replays remain unconfirmed,
     * queued work on its streams may still access any live CUDA pinned host buffer after
     * cuStreamDestroy returns. Mark every live CUDA pinned entry orphaned so later pinned_free
     * and session cleanup quarantine it instead of calling cuMemFreeHost. */
    uint64_t keep_u64 = 0;
    bool mark_orphan = st != NULL && st->is_cuda && (st->cu.async_dma_pending || ffi_session_has_pending_async_plan(st));
    int64_t live_cu = c7a_ffi_pinned_prep_cleanup((uint8_t *)g_ffi_pinned,
                                                  (int64_t)(g_ffi_pinned_len * sizeof(FfiPinnedEntry)),
                                                  (int64_t)g_ffi_pinned_len, (int64_t)sid, mark_orphan ? 1 : 0,
                                                  (uint8_t *)&keep_u64, 8);
    bool has_cu_host = live_cu > 0;
    size_t keep = live_cu >= 0 ? (size_t)keep_u64 : g_ffi_pinned_len;
    int cap_st = (has_cu_host && st != NULL && st->is_cuda && st->cu.loaded && !g_ffi_bind_failed)
                     ? rt_cuda_capture_state(st)
                     : 0;
    bool cap_blocked = has_cu_host && st != NULL && (st->cu.is_capturing || st->cu.capture_stuck || cap_st > 0);
    bool dma_unconfirmed =
        has_cu_host && st != NULL && st->is_cuda && st->cu.async_dma_pending && !rt_cuda_drain_async_dma(st);
    bool peer_unconfirmed =
        has_cu_host && !cap_blocked && !dma_unconfirmed && !g_ffi_bind_failed &&
        (st == NULL || !st->poisoned) && cap_st >= 0 &&
        !ffi_drain_peer_sessions_for_pinned(st, sid, NULL, NULL);
    bool sync_unconfirmed =
        has_cu_host && ((st != NULL && (st->poisoned || cap_st < 0)) || peer_unconfirmed);
    CUresult (*fn_free_host)(void *) = NULL;
    if (has_cu_host && st != NULL && st->is_cuda && st->cu.loaded && st->cu.dl_handle != NULL &&
        !g_ffi_bind_failed && !cap_blocked && !dma_unconfirmed && !sync_unconfirmed) {
        rt_cuda_load_opt_sym(st->cu.dl_handle, "cuMemFreeHost", &fn_free_host);
    }
    for (size_t i = keep; i < g_ffi_pinned_len; ++i) {
        if (g_ffi_pinned[i].is_cu_host) {
            if (g_ffi_pinned[i].orphaned || (fn_free_host == NULL && (cap_blocked || dma_unconfirmed || sync_unconfirmed))) {
                (void)rt_cublas_defer_stuck_handle(g_ffi_pinned[i].ptr);
            } else if (fn_free_host != NULL) {
                (void)fn_free_host(g_ffi_pinned[i].ptr);
            }
        } else {
            free(g_ffi_pinned[i].ptr);
        }
    }
    g_ffi_pinned_len = keep;
    if (g_ffi_pinned_len == 0) {
        free(g_ffi_pinned);
        g_ffi_pinned = NULL;
        g_ffi_pinned_cap = 0;
    }
}

/* fork() safety. A child inherits the runtime's memory but none of its worker threads, so its first pooled
 * kernel would wait for them forever. The child therefore abandons the inherited runtime: every call with
 * its handle fails with RT_FFI_E_CLOSED, and nothing of it is freed or unlinked (its session directory,
 * blobs and locks still belong to the parent). The prepare handler only try-locks g_ffi_mu: blocking there
 * could deadlock against a call that forks the C11 compiler while glibc holds its atfork lock.
 * g_ffi_tls.fork_held records whether this thread's prepare took g_ffi_mu. It is thread-local because glibc may
 * run the atfork handlers of fork() calls in different threads concurrently (el9's glibc 2.34 does): with one
 * shared flag, a thread whose try-lock failed cleared the flag of the thread that held the mutex, so the
 * parent never unlocked it (every later call deadlocked) or unlocked it under another thread. A fork() child
 * runs on a copy of the forking thread, so it reads its own prepare's result. A child whose prepare found
 * g_ffi_mu taken cannot tell a call in flight from another thread's overlapping fork(), so both are treated
 * as a call in flight (FFI_FORK_UNUSABLE below). */
/* Child state: FFI_FORK_ABANDONED once an inherited live runtime was dropped (its process-wide registry
 * entries are released by the next alien_ml_ffi_create), FFI_FORK_UNUSABLE when another thread held g_ffi_mu
 * at fork() time, inside a call or across its own concurrent fork() (the registries may be half-updated, so
 * no runtime can be created in this child). */
enum { FFI_FORK_NONE = 0, FFI_FORK_ABANDONED = 1, FFI_FORK_UNUSABLE = 2, FFI_FORK_VULKAN = 3 };
_Static_assert(FFI_FORK_NONE == 0 && FFI_FORK_ABANDONED == 1 && FFI_FORK_UNUSABLE == 2 && FFI_FORK_VULKAN == 3,
               "FFI_FORK_* ABI pin");
static int g_ffi_fork_state = FFI_FORK_NONE;
static pthread_once_t g_ffi_atfork_once = PTHREAD_ONCE_INIT;

/* Inherited parent context allocations stashed by ffi_atfork_child (async-signal-safe)
 * and reclaimed on normal post-fork entry or library unload without calling GPU APIs. */
typedef struct {
    RtState *st;
    char *line;
    char *req;
    char *resp;
} FfiAbandonedCtx;
static FfiAbandonedCtx g_ffi_abandoned[RT_FFI_MAX_CONTEXTS];
static int g_ffi_abandoned_n = 0;
static FfiPinnedEntry *g_ffi_abandoned_pinned = NULL;
static size_t g_ffi_abandoned_pinned_len = 0;

/* Takes the entry-point mutex and marks this thread as inside a call. */
static void ffi_lock(void) {
    pthread_mutex_lock(&g_ffi_mu);
    g_ffi_tls.in_call = true;
}

/* Clears the in-call mark and releases the entry-point mutex. */
static void ffi_unlock(void) {
    g_ffi_tls.in_call = false;
    pthread_mutex_unlock(&g_ffi_mu);
}

static void ffi_dw_atfork_prepare(void);
static void ffi_dw_atfork_parent(void);
static void ffi_dw_atfork_child(void);

/* pthread_atfork prepare: holds g_ffi_mu across fork() when no call is in flight, so the child's copy is
 * consistent; never blocks (see above), and is a no-op for the runtime's own compiler fork. */
static void ffi_atfork_prepare(void) {
    g_ffi_tls.fork_held = !g_ffi_tls.in_call && pthread_mutex_trylock(&g_ffi_mu) == 0;
    if (g_ffi_tls.fork_held) ffi_dw_atfork_prepare();
}

/* pthread_atfork parent: releases what prepare took. */
static void ffi_atfork_parent(void) {
    if (g_ffi_tls.fork_held) {
        ffi_dw_atfork_parent();
        pthread_mutex_unlock(&g_ffi_mu);
    }
    g_ffi_tls.fork_held = false;
}

/* pthread_atfork child: abandons the inherited runtime (see above). The runtime's own compiler child,
 * forked from inside a call, only execs or _exits and is left untouched. */
static void ffi_atfork_child(void) {
    static const pthread_mutex_t fresh = PTHREAD_MUTEX_INITIALIZER;
    if (g_ffi_tls.in_call) return;
    if (g_ffi_tls.fork_held) {
        ffi_dw_atfork_child();
        g_ffi_tls.fork_held = false;
        pthread_mutex_unlock(&g_ffi_mu);
    } else {
        /* Another thread held the mutex when this thread's prepare ran (inside a call, or across its own
         * concurrent fork()) and does not exist here: reset it, and refuse every later create because a call
         * may have left the state half-updated. */
        memcpy(&g_ffi_mu, &fresh, sizeof(fresh));
        g_ffi_fork_state = FFI_FORK_UNUSABLE;
    }
    /* g_rt_sigbus_mu (rt_common.h) is taken by guarded-access setup inside calls and by destroy and unload.
     * A holder that does not exist here would deadlock the child's exit-time ffi_library_fini, so reset it
     * and treat the possibly half-updated SIGBUS state like an interrupted call. */
    if (pthread_mutex_trylock(&g_rt_sigbus_mu) == 0) {
        pthread_mutex_unlock(&g_rt_sigbus_mu);
    } else {
        memcpy(&g_rt_sigbus_mu, &fresh, sizeof(fresh));
        g_ffi_fork_state = FFI_FORK_UNUSABLE;
    }
    /* No other threads survive fork() in the child: reset in-flight handler counts so
     * exit-time rt_sigbus_fini() never spins on a dead parent thread's handler frame. */
    atomic_store_explicit(&g_rt_sigbus_in_flight, 0, memory_order_relaxed);
    g_rt_sigbus_tls_depth = 0;
    if (pthread_mutex_trylock(&g_rt_pg_sess_mu) == 0) {
        pthread_mutex_unlock(&g_rt_pg_sess_mu);
    } else {
        memcpy(&g_rt_pg_sess_mu, &fresh, sizeof(fresh));
        g_ffi_fork_state = FFI_FORK_UNUSABLE;
    }
    for (int i = 0; i < RT_FFI_MAX_CONTEXTS; ++i) {
        if (g_ffi_ctxs[i].in_use && g_ffi_ctxs[i].st != NULL &&
            rt_async_ckpt_fork_check_busy(g_ffi_ctxs[i].st, &fresh)) {
            g_ffi_fork_state = FFI_FORK_UNUSABLE;
        }
    }
#ifndef RT_STATE_HAS_SAFETENSORS
    if (pthread_mutex_trylock(&g_rt_st_mu) == 0) {
        pthread_mutex_unlock(&g_rt_st_mu);
    } else {
        memcpy(&g_rt_st_mu, &fresh, sizeof(fresh));
        g_ffi_fork_state = FFI_FORK_UNUSABLE;
    }
#endif
    g_ffi_ctx_swapped = false; /* the forking call's CUDA binding state does not carry into the child */
    g_ffi_prev_known = false;
    g_ffi_prev_ctx = NULL;
    g_ffi_bind_failed = false;
    g_ffi_active_slot = NULL;
    g_wire_st = NULL;
    g_rt_reg_owner = NULL;
    if (g_ffi_live_count > 0) {
        for (int i = 0; i < RT_FFI_MAX_CONTEXTS; ++i) {
            if (!g_ffi_ctxs[i].in_use) continue;
#ifdef ALIEN_ML_WITH_VULKAN
            /* The inherited Vulkan loader/ICD can own locks and worker threads.
             * Never reopen it in this child without exec, even after a quiet fork. */
            if (g_ffi_ctxs[i].st != NULL && g_ffi_ctxs[i].st->vulkan && g_ffi_fork_state == FFI_FORK_NONE) {
                g_ffi_fork_state = FFI_FORK_VULKAN;
            }
#endif
            if (g_ffi_abandoned_n < RT_FFI_MAX_CONTEXTS) {
                FfiAbandonedCtx *a = &g_ffi_abandoned[g_ffi_abandoned_n++];
                a->st = g_ffi_ctxs[i].st;
                a->line = g_ffi_ctxs[i].line;
                a->req = g_ffi_ctxs[i].req;
                a->resp = g_ffi_ctxs[i].resp;
            }
            memset(&g_ffi_ctxs[i], 0, sizeof(g_ffi_ctxs[i]));
        }
        if (g_ffi_fork_state == FFI_FORK_NONE) g_ffi_fork_state = FFI_FORK_ABANDONED;
        g_ffi_live_count = 0;
        g_ffi_singleton_live = false;
        g_ffi_live = NULL;
    }
    if (g_ffi_pinned != NULL && g_ffi_abandoned_pinned == NULL) {
        g_ffi_abandoned_pinned = g_ffi_pinned;
        g_ffi_abandoned_pinned_len = g_ffi_pinned_len;
    }
    g_ffi_pinned = NULL;
    g_ffi_pinned_len = 0;
    g_ffi_pinned_cap = 0;
    ffi_shampoo_fork_reset();
    ffi_swish_ln_fork_reset();
    ffi_wgmma_fork_reset();
}

/* Registers the fork handlers once per process (glibc drops them again if the library is unloaded). */
static void ffi_atfork_register(void) {
    (void)pthread_atfork(ffi_atfork_prepare, ffi_atfork_parent, ffi_atfork_child);
}

/* Library unload restores the SIGBUS disposition the mmap-table guard replaced: alien_ml_ffi_destroy calls
 * rt_sigbus_uninstall, and so does ffi_library_fini (below) when no runtime is live. */

/* Records a formatted message for alien_ml_ffi_last_error() and returns code. */
static int32_t ffi_fail(int32_t code, const char *fmt, ...) __attribute__((format(printf, 2, 3)));
static int32_t ffi_fail(int32_t code, const char *fmt, ...) {
    va_list ap;
    va_start(ap, fmt);
    vsnprintf(g_ffi_tls.err, sizeof(g_ffi_tls.err), fmt, ap);
    va_end(ap);
    if (code == RT_FFI_E_POISONED) rt_cublas_pin_dso_if_stuck();
    return code;
}

/* The opaque handle of session sid: a bijection of the never-reused id, odd and never dereferenced. */
static RtFfiState *ffi_handle_for(uint64_t sid) {
    return (RtFfiState *)(uintptr_t)(g_ffi_handle_salt ^ (sid << 1));
}

/* Makes this library permanent (RTLD_NODELETE): called once a DLPack deleter pointer has escaped to a
 * consumer, or when another SIGBUS handler may chain into ours, since either may run after every other
 * reference to the library was dlclose'd. A no-op when the runtime is linked into an executable. */
static _Atomic bool g_ffi_dso_pinned = false;

static void ffi_pin_library(void) {
    if (atomic_exchange_explicit(&g_ffi_dso_pinned, true, memory_order_acq_rel)) return;
    void (*fn)(void) = ffi_pin_library;
    void *addr = NULL;
    memcpy(&addr, &fn, sizeof(addr));
    Dl_info info;
    if (dladdr(addr, &info) != 0 && info.dli_fname != NULL && info.dli_fname[0] != '\0') {
        (void)dlopen(info.dli_fname, RTLD_NOW | RTLD_NOLOAD | RTLD_NODELETE); /* never closed */
    }
}

/* Binds the session's CUDA context on the calling thread for the duration of one call (the runtime made
 * it current only on the thread that created the session), remembering the thread's own binding. */
static int32_t ffi_bind_cuda(RtState *st) {
    g_ffi_prev_known = false;
    g_ffi_prev_ctx = NULL;
    g_ffi_ctx_swapped = false;
    if (!st->is_cuda || !st->cu.loaded || !st->cu.ctx || !st->cu.cuCtxSetCurrent) return RT_FFI_OK;
    CUcontext cur = NULL;
    bool known = st->cu.cuCtxGetCurrent && st->cu.cuCtxGetCurrent(&cur) == CUDA_SUCCESS;
    g_ffi_prev_known = known;
    g_ffi_prev_ctx = known ? cur : NULL;
    if (known && cur == st->cu.ctx) return RT_FFI_OK;
    if (st->cu.cuCtxSetCurrent(st->cu.ctx) != CUDA_SUCCESS) {
        return ffi_fail(RT_FFI_E_CUDA, "ERR_CUDA cuCtxSetCurrent failed for the session context");
    }
    g_ffi_ctx_swapped = known;
    return RT_FFI_OK;
}

/* Rebinds the context the calling thread had before ffi_bind_cuda (st may be NULL once destroyed). */
static void ffi_unbind_cuda(RtState *st) {
    if (g_ffi_ctx_swapped && st != NULL && st->cu.loaded && st->cu.cuCtxSetCurrent) {
        (void)st->cu.cuCtxSetCurrent(g_ffi_prev_ctx);
    }
    g_ffi_ctx_swapped = false;
    g_ffi_prev_known = false;
    g_ffi_prev_ctx = NULL;
    g_ffi_bind_failed = false;
}

/* Looks up the live context slot matching opaque handle (caller holds g_ffi_mu). */
static inline FfiCtxSlot *ffi_find_slot(RtFfiState *handle) {
    if (__builtin_expect(handle != NULL && g_ffi_ctxs[0].in_use && g_ffi_ctxs[0].handle == handle, 1)) {
        return &g_ffi_ctxs[0];
    }
    int64_t idx = c7a_ffi_ctx_find_slot((const uint8_t *)g_ffi_ctxs, (int64_t)sizeof(g_ffi_ctxs),
                                        RT_FFI_MAX_CONTEXTS, g_ffi_live_count, (int64_t)(uintptr_t)handle);
    return idx >= 0 ? &g_ffi_ctxs[idx] : NULL;
}

/* Locks the runtime and checks that handle names a live, open context; returns RT_FFI_OK with the lock
 * held, g_ffi_active_slot/g_wire_st bound, and the session in *out. With cuda, the session's CUDA context
 * is bound on this thread and finished DLPack device buffers go back to the pool; without it the call
 * touches no driver state at all. */
static int32_t ffi_enter_ex(RtFfiState *handle, bool allow_closed, bool cuda, RtState **out) {
    ffi_lock();
    FfiCtxSlot *slot = ffi_find_slot(handle);
    if (slot == NULL || slot->st == NULL) {
        ffi_unlock();
        return ffi_fail(RT_FFI_E_CLOSED, "ERR_CLOSED not a live in-process runtime");
    }
    if (slot->closed && !allow_closed) {
        ffi_unlock();
        return ffi_fail(RT_FFI_E_CLOSED, "ERR_CLOSED session was shut down");
    }
    RtState *st = slot->st;
    int32_t rc = __builtin_expect(cuda, 1) ? ffi_bind_cuda(st) : RT_FFI_OK;
    if (rc != RT_FFI_OK && !allow_closed) {
        ffi_unlock();
        return rc;
    }
    g_ffi_bind_failed = rc != RT_FFI_OK;
    g_ffi_active_slot = slot;
    g_wire_st = st;
    g_rt_reg_owner = st;
    g_ffi_tls.err[0] = '\0';
    if (cuda && rc == RT_FFI_OK && st->dl_zombies != NULL) rt_dl_zombies_reap(st);
    *out = st;
    return RT_FFI_OK;
}

/* ffi_enter_ex for an entry point that runs runtime work (the session context bound). */
static int32_t ffi_enter(RtFfiState *handle, bool allow_closed, RtState **out) {
    return ffi_enter_ex(handle, allow_closed, true, out);
}

/* Detaches any deferred external deleters from st so they run after g_ffi_mu is released. */
static void ffi_take_ext_defers(RtState *st, RtExtDefer **out_arr, int *out_n) {
    *out_arr = NULL;
    *out_n = 0;
    if (st == NULL || st->n_ext_defers <= 0) return;
    *out_arr = st->ext_defers;
    *out_n = st->n_ext_defers;
    st->ext_defers = NULL;
    st->n_ext_defers = 0;
    st->cap_ext_defers = 0;
}

static void ffi_run_ext_defers(RtExtDefer *arr, int n) {
    if (arr == NULL) return;
    for (int i = 0; i < n; ++i) {
        if (arr[i].fn) arr[i].fn(arr[i].ctx);
    }
    free(arr);
}

/* Unlocks and returns rc, so call sites read `return ffi_leave(rc);`. A failed call ends an open CUDA
 * Graph capture, as send_err and the SHM binary frames do (the graph would silently lack its work). */
static int32_t ffi_leave(int32_t rc) {
    RtState *st = g_ffi_active_slot != NULL ? g_ffi_active_slot->st : NULL;
    if (rc < 0 && st != NULL) {
        (void)rt_cgraph_abort_capture(st);
        rt_cu_aux_force_join(st);
    }
    RtExtDefer *defers = NULL;
    int n_defers = 0;
    ffi_take_ext_defers(st, &defers, &n_defers);
    ffi_unbind_cuda(st);
    g_wire_st = NULL;
    g_rt_reg_owner = NULL;
    g_ffi_active_slot = NULL;
    ffi_unlock();
    ffi_run_ext_defers(defers, n_defers);
    return rc;
}

/* Maps direct GPU/CUDA-Graph/EXT_MULTI error codes to specific RT_FFI_E_* statuses. */
static int32_t ffi_gpu_code_status(const char *code) {
    return (int32_t)c7a_ffi_code_status((const uint8_t *)code, code ? (int64_t)strlen(code) : 0, 1);
}

/* Maps direct GPU/CUDA-Graph/EXT_MULTI error codes and leaves the active FFI call. */
static int32_t ffi_gpu_err(const RtState *st, const char *errcode, const char *fallback, const char *errbuf) {
    const char *code = st->poisoned ? "ERR_SESSION_POISONED" : (errcode[0] ? errcode : fallback);
    return ffi_leave(ffi_fail(ffi_gpu_code_status(code), "%s %s", code, errbuf));
}

/* Points the daemon's response capture (send_all) at buf[0..cap). */
static void ffi_capture_begin(RtState *st, char *buf, uint64_t cap) {
    st->shm_base = buf;
    st->shm_resp_off = 0;
    st->shm_resp_cap = cap > UINT32_MAX ? UINT32_MAX : (uint32_t)cap;
    st->shm_resp_capture = true;
    st->shm_resp_overflow = false;
    st->shm_resp_pos = 0;
}

/* Restores the no-SHM state; the mapping fields never keep a caller pointer between calls. */
static void ffi_capture_end(RtState *st) {
    st->shm_resp_capture = false;
    st->shm_base = NULL;
    st->shm_resp_cap = 0;
}

/* Writes a pre-dispatch error line (framing, size, OOM) as the SHM ring does, setting *out_len, and returns
 * RT_FFI_E_OVERFLOW instead of RT_FFI_OK when out_cap truncated the line (no final LF). */
static int32_t ffi_text_reply(RtState *st, char *out, uint32_t cap32, const char *msg, uint64_t *out_len) {
    uint32_t n = rt_shm_text_err(st, (uint8_t *)out, cap32, msg);
    *out_len = n;
    if (n == 0 || out[n - 1] != '\n') {
        return ffi_fail(RT_FFI_E_OVERFLOW, "ERR_INTERNAL error reply exceeds out_cap");
    }
    return RT_FFI_OK;
}

/* Ends the response capture and returns the reply's status, recording any error; *ri locates an OK payload in resp. */
static int32_t ffi_capture_status(RtState *st, C7aRespInfo *ri) {
    char *resp = g_ffi_active_slot->resp;
    bool overflow = st->shm_resp_overflow;
    size_t n = st->shm_resp_pos;
    ffi_capture_end(st);
    if (overflow) return ffi_fail(RT_FFI_E_OVERFLOW, "ERR_INTERNAL internal response exceeds scratch");
    *ri = (C7aRespInfo){0, -1};
    int32_t rc = (int32_t)c7a_ffi_parse_internal_resp((const uint8_t *)resp, (int64_t)n, (uint8_t *)ri, 16);
    resp[ri->trimmed_len] = '\0';
    if (rc == RT_FFI_OK) return RT_FFI_OK;
    if (ri->payload_off >= 0) return ffi_fail(rc, "%s", resp + ri->payload_off);
    return ffi_fail(RT_FFI_E_RPC, "ERR_INTERNAL unexpected response: %.200s", resp);
}

/* Dispatches one internally formatted request; unless out_h is NULL, parses exactly one handle from its OK reply. */
static int32_t ffi_dispatch_one(RtState *st, char *line, uint64_t *out_h) {
    char *resp = g_ffi_active_slot->resp;
    C7aRespInfo ri;
    ffi_capture_begin(st, resp, RT_FFI_SCRATCH_BYTES - 1u);
    (void)handle_line(st, -1, line);
    int32_t rc = ffi_capture_status(st, &ri);
    if (rc != RT_FFI_OK || out_h == NULL) return rc;
    uint64_t h = 0, cnt = 0;
    rc = (int32_t)c7a_ffi_parse_handles((const uint8_t *)(resp + ri.payload_off), ri.trimmed_len - ri.payload_off,
                                        (uint8_t *)&h, 8, 1, (uint8_t *)&cnt, 8);
    if (rc == RT_FFI_E_OVERFLOW) return ffi_fail(RT_FFI_E_OVERFLOW, "ERR_TOO_LARGE output handle buffer too small");
    if (rc != RT_FFI_OK) return ffi_fail(RT_FFI_E_RPC, "ERR_INTERNAL malformed handle list");
    if (cnt != 1) return ffi_fail(RT_FFI_E_RPC, "ERR_INTERNAL expected one handle");
    *out_h = h;
    return RT_FFI_OK;
}

/* Rejects work on a poisoned session, as handle_line does for every verb but SHUTDOWN. */
static int32_t ffi_check_poison(RtState *st) {
    if (st->poisoned) return ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED session is poisoned");
    return RT_FFI_OK;
}

#include "rt_ffi_dw.h"

RT_FFI_API uint32_t alien_ml_ffi_abi_version(void) {
    return RT_FFI_ABI_VERSION;
}

RT_FFI_API const char *alien_ml_ffi_last_error(void) {
    return g_ffi_tls.err;
}

RT_FFI_API uint64_t alien_ml_ffi_session_id(RtFfiState *handle) {
    ffi_lock();
    FfiCtxSlot *slot = ffi_find_slot(handle);
    uint64_t id = slot != NULL ? slot->session_id : 0u;
    ffi_unlock();
    return id;
}

/* Reclaims pure-CPU heap allocations of inherited parent FFI contexts in a fork() child without
 * calling CUDA/Vulkan/Metal driver APIs, joining dead parent threads, or unlinking parent files. */
static void ffi_fork_drop_abandoned_ctxs(void) {
    for (int k = 0; k < g_ffi_abandoned_n; ++k) {
        FfiAbandonedCtx *a = &g_ffi_abandoned[k];
        free(a->line);
        free(a->req);
        free(a->resp);
        RtState *st = a->st;
        if (st != NULL) {
            for (int i = 1; i < RT_MAX_SLOTS; ++i) {
                RtSlot *s = &st->slots[i];
                if (!s->in_use) continue;
                if (s->dl_pin && !s->is_cuda) rt_dl_detach(st, s);
                if (s->is_mmap) {
                    if (s->host_ptr && s->alloc_bytes > 0) munmap(s->host_ptr, s->alloc_bytes);
                } else if (!s->is_external && !s->arena_owned && !s->is_metal && s->host_ptr) {
                    free(s->host_ptr);
                }
                /* Never invoke foreign ext_free_fn (e.g. DLPack deleters) inside a forked child. */
                s->ext_free_fn = NULL;
                s->ext_free_ctx = NULL;
                s->host_ptr = NULL;
                s->in_use = false;
            }
            rt_plans_fork_drop_all(st);
            rt_hybrid_tbe_fork_drop(st);
            rt_tbe_scratch_free(st);
            rt_qgemm_scratch_free(st);
            rt_qd_scratch_free(st);
            rt_hstu_scratch_free(st);
            rt_bf16_ws_free(st);
            rt_host_pool_drain(st);
            rt_batch_scratch_free(st);
            rt_session_scratch_free(st);
            rt_async_ckpt_fork_drop(st);
            rt_session_ext_states_free_host(st);
            rt_hopper_soc_rms_clear_host(st);
            free(st->cu.sm90a_wgmma);
            st->cu.sm90a_wgmma = NULL;
            st->cu.sm90a_wgmma_free = NULL;
            st->cu.sm90a_tried = false;
            free(st->ext_defers);
            free(st->pool.core);
            if (st->dir_fd >= 0) close(st->dir_fd);
            if (st->lock_fd >= 0) close(st->lock_fd);
            free(st);
        }
        memset(a, 0, sizeof(*a));
    }
    g_ffi_abandoned_n = 0;
    if (g_ffi_abandoned_pinned != NULL) {
        for (size_t i = 0; i < g_ffi_abandoned_pinned_len; ++i) {
            if (!g_ffi_abandoned_pinned[i].is_cu_host) free(g_ffi_abandoned_pinned[i].ptr);
        }
        free(g_ffi_abandoned_pinned);
        g_ffi_abandoned_pinned = NULL;
        g_ffi_abandoned_pinned_len = 0;
    }
}

/* Releases the process-wide registry entries and CPU-only inherited context allocations a fork() child
 * inherited from its abandoned runtime (columnar readers, ANN indexes, dynamic embedding tables,
 * CPU_WPACK weight packs, batch scratch, safetensors side-tables, PathGuard session entries, async
 * checkpoint state, and process groups), without invoking GPU APIs or unlinking parent files. */
static void ffi_fork_drop_inherited(void) {
    pq_cleanup();
    rt_ann_release_all();
    rt_wpack_release_state(NULL);
    rt_dyn_emb_release_all();
    rt_safetensors_fork_drop_all();
    rt_pg_fork_drop_all();
    ffi_fork_drop_abandoned_ctxs();
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
        RtDistGroup *pg = &g_dist_groups[i];
        if (!pg->active) continue;
        if (pg->send_fd >= 0) close(pg->send_fd);
        if (pg->recv_fd >= 0) close(pg->recv_fd);
        pg->send_fd = -1;
        pg->recv_fd = -1;
        pg->nccl_comm = NULL;
        pg->active = false;
        pg->aborted = false;
    }
}

/* The CUDA driver kept mapped across rt_cuda_shutdown (which unbinds the session context and closes the
 * session's driver handle), so a thread's own binding can be given back afterwards. */
typedef struct {
    void *dl;                                            /* our own reference to the driver library */
    CUresult (*set)(CUcontext);                          /* cuCtxSetCurrent */
    CUresult (*state)(CUdevice, unsigned int *, int *); /* optional cuDevicePrimaryCtxGetState */
    CUcontext session_ctx;                               /* the session's primary context */
    CUdevice dev;
} FfiCudaKeep;

/* Takes the driver reference for st's CUDA backend (an empty keep for a CPU session or when the driver
 * library cannot be named). */
static FfiCudaKeep ffi_cuda_keep(const RtState *st) {
    FfiCudaKeep k;
    memset(&k, 0, sizeof(k));
    if (!st->is_cuda || !st->cu.loaded || st->cu.cuCtxSetCurrent == NULL) return k;
    void *sym = NULL;
    Dl_info info;
    memcpy(&sym, &st->cu.cuCtxSetCurrent, sizeof(sym));
    if (dladdr(sym, &info) != 0 && info.dli_fname != NULL) k.dl = dlopen(info.dli_fname, RTLD_NOW | RTLD_NOLOAD);
    if (k.dl == NULL) return k;
    k.set = st->cu.cuCtxSetCurrent;
    void *gs = dlsym(k.dl, "cuDevicePrimaryCtxGetState");
    memcpy(&k.state, &gs, sizeof(gs));
    k.session_ctx = st->cu.ctx;
    k.dev = st->cu.dev;
    return k;
}

/* After the session's CUDA teardown, binds ctx (the calling thread's own binding, when known) again and
 * drops the driver reference. The session's primary context is bound again only while the driver reports
 * that something else still keeps it active (the host retains it); otherwise, or when binding fails, NULL is
 * left bound. */
static void ffi_cuda_rebind(FfiCudaKeep *k, bool known, CUcontext ctx) {
    if (k->dl == NULL) return;
    if (known && k->set != NULL) {
        CUcontext target = ctx;
        if (target != NULL && target == k->session_ctx) {
            /* A failed or unavailable query counts as inactive: never bind a context that may be released. */
            unsigned int flags = 0;
            int active = 0;
            if (k->state == NULL || k->state(k->dev, &flags, &active) != CUDA_SUCCESS || !active) target = NULL;
        }
        if (k->set(target) != CUDA_SUCCESS && target != NULL) (void)k->set(NULL);
    }
    dlclose(k->dl);
    k->dl = NULL;
}

/* For a destroy whose call could not bind the session context (driver deinitialized at exit, lost device):
 * device teardown would then run in the caller's own context, so the session's device state is left to the
 * driver. Unbinds the calling thread (nothing below may act in its context; ffi_cuda_rebind restores it),
 * drops our primary-context retain and marks the driver unloaded, so rt_cleanup_all frees the host state
 * and only closes the driver handle. */
static void ffi_cuda_abandon(RtState *st) {
    if (!st->is_cuda || !st->cu.loaded) {
        rt_hopper_soc_rms_clear_host(st);
        return;
    }
    if (st->cu.cuCtxSetCurrent != NULL) (void)st->cu.cuCtxSetCurrent(NULL);
    if (st->cu.ctx != NULL && st->cu.cuDevicePrimaryCtxRelease != NULL) (void)st->cu.cuDevicePrimaryCtxRelease(st->cu.dev);
    st->cu.ctx = NULL;
    st->cu.loaded = false;
    rt_hopper_soc_rms_clear_host(st);
}

/* Undoes a CUDA init whose create failed later, handing the creating thread its own binding back. */
static void ffi_cuda_abort_init(RtState *st) {
    FfiCudaKeep k = ffi_cuda_keep(st);
    bool known = st->cu.caller_ctx_known;
    CUcontext ctx = st->cu.caller_ctx;
    rt_cuda_shutdown(st);
    ffi_cuda_rebind(&k, known, ctx);
}

/* Shared runtime creation core for both singleton alien_ml_ffi_create and multi-context alien_ml_ffi_gpu_create. */
static RtFfiState *ffi_create_impl(const char *backend, int32_t explicit_device_id, int32_t threads, bool singleton) {
    g_ffi_tls.err[0] = '\0';
    const char *be = backend ? backend : "auto";
    int64_t bk = c7a_ffi_backend_kind((const uint8_t *)be, (int64_t)strnlen(be, 7));
    if (bk < 0) {
        ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG invalid backend: %.64s", be);
        return NULL;
    }
    bool cpu = (bk == 1), cuda = (bk == 2), vulkan = (bk == 3);
    (void)pthread_once(&g_ffi_atfork_once, ffi_atfork_register);
    ffi_lock();
    int64_t slot_idx_64 = -1;
    int64_t cchk = c7a_ffi_create_check((const uint8_t *)g_ffi_ctxs, (int64_t)sizeof(g_ffi_ctxs), RT_FFI_MAX_CONTEXTS,
                                        singleton ? 1 : 0, g_ffi_singleton_live ? 1 : 0, (int64_t)g_ffi_next_session_id,
                                        g_ffi_fork_state, (uint8_t *)&slot_idx_64, 8);
    if (cchk < 0) {
        static const char *const c_msg[7] = {
            NULL,
            "ERR_INIT invalid in-process context registry",
            "ERR_BUSY an in-process runtime is already live in this process",
            NULL,
            "ERR_INIT in-process session ids are exhausted in this process",
            "ERR_INIT this process was forked while another thread was inside an alien_ml_ffi_* call or a concurrent fork(); create the runtime in a freshly started process",
            "ERR_INIT Vulkan runtime inherited across fork; exec before creating a session",
        };
        ffi_unlock();
        if (cchk == -3) ffi_fail(RT_FFI_E_BUSY, "ERR_BUSY maximum in-process contexts (%d) already live", RT_FFI_MAX_CONTEXTS);
        else ffi_fail(cchk == -2 ? RT_FFI_E_BUSY : RT_FFI_E_INIT, "%s", c_msg[-cchk]);
        return NULL;
    }
    int slot_idx = (int)slot_idx_64;
    if (cchk == 1) {
        ffi_fork_drop_inherited();
        g_ffi_fork_state = FFI_FORK_NONE;
    }
    if (g_ffi_handle_salt == 0) {
        uint64_t salt = 0;
        if (getentropy(&salt, sizeof(salt)) != 0) salt = (uint64_t)(uintptr_t)&g_ffi_mu ^ (uint64_t)time(NULL);
        g_ffi_handle_salt = (salt & UINT64_C(0x00007ffffffffffe)) | UINT64_C(0x0000100000000001);
    }
    /* Explicit device_id >= 0 overrides ALIEN_ML_DEVICE_ID; otherwise ALIEN_ML_DEVICE_ID selects CUDA ordinal. */
    int device_id = 0;
    bool device_set = false;
    if (!cpu && !vulkan) {
        if (explicit_device_id >= 0) {
            device_id = (int)explicit_device_id;
            device_set = true;
        } else {
            const char *env_dev = getenv("ALIEN_ML_DEVICE_ID");
            if (env_dev && env_dev[0] != '\0') {
                uint64_t dev_v = 0;
                if (!rt_parse_u64(env_dev, &dev_v) || dev_v > INT_MAX) {
                    ffi_unlock();
                    ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG invalid ALIEN_ML_DEVICE_ID");
                    return NULL;
                }
                device_id = (int)dev_v;
                device_set = true;
            }
        }
    }
    RtState *st = (RtState *)calloc(1, sizeof(RtState));
    char *req = (char *)malloc(RT_FFI_SCRATCH_BYTES);
    char *resp = (char *)malloc(RT_FFI_SCRATCH_BYTES);
    if (!st || !req || !resp) {
        free(st);
        free(req);
        free(resp);
        ffi_unlock();
        ffi_fail(RT_FFI_E_OOM, "ERR_OOM runtime state allocation failed");
        return NULL;
    }
    st->dir_fd = -1;
    st->lock_fd = -1;
    st->is_inproc = true;
    char errbuf[256] = {0};
    int32_t rc = RT_FFI_OK;
    if (getentropy(&st->handle_seed, sizeof(st->handle_seed)) != 0) {
        rc = ffi_fail(RT_FFI_E_INIT, "ERR_INIT handle namespace: %s", strerror(errno));
    } else {
        st->handle_seed &= RT_HANDLE_GEN_MASK;
        const char *env_det = getenv("ALIEN_ML_DETERMINISTIC");
        st->deterministic = env_det && strcmp(env_det, "1") == 0;
        const char *env_tf32 = getenv("ALIEN_ML_TF32");
        st->tf32 = env_tf32 && strcmp(env_tf32, "1") == 0;
        if (vulkan) {
            RtVulkanStatus vk = rt_open_vulkan(st, false, errbuf, sizeof(errbuf));
            if (vk == RT_VULKAN_ERR_UNAVAILABLE)
                rc = ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_NO_VULKAN UNAVAILABLE: %s", errbuf);
            else if (vk != RT_VULKAN_OK)
                rc = ffi_fail(RT_FFI_E_INIT, "ERR_VULKAN: %s", errbuf);
        } else if (!cpu) {
            RtCudaInitStatus cu_rc = rt_cuda_init_ex(st, cuda || device_set, device_id, errbuf, sizeof(errbuf));
            if (cu_rc == RT_CUDA_INIT_UNAVAILABLE)
                rc = ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_NO_CUDA UNAVAILABLE: %s", errbuf);
            else if (cu_rc != RT_CUDA_INIT_OK)
                rc = ffi_fail(RT_FFI_E_INIT, "ERR_CUDA_INIT_FAIL: %s", errbuf);
        }
#if defined(ALIEN_ML_WITH_VULKAN) && !defined(__APPLE__)
        if (rc == RT_FFI_OK && !cpu && !cuda && !vulkan && !device_set && !st->is_cuda && !st->deterministic)
            (void)rt_open_vulkan(st, true, errbuf, sizeof(errbuf));
#endif
        if (rc == RT_FFI_OK && !rt_setup_cache_dir(st, errbuf, sizeof(errbuf))) {
            ffi_cuda_abort_init(st);
            rc = ffi_fail(RT_FFI_E_INIT, "ERR_INIT cache dir failed: %s", errbuf);
        } else if (rc == RT_FFI_OK && !rt_create_session_dir(st, errbuf, sizeof(errbuf))) {
            ffi_cuda_abort_init(st);
            rc = ffi_fail(RT_FFI_E_INIT, "ERR_INIT session dir failed: %s", errbuf);
        }
    }
    if (rc != RT_FFI_OK) {
        rt_close_vulkan(st);
        free(st);
        free(req);
        free(resp);
        ffi_unlock();
        return NULL;
    }
    if (threads > 0) {
        /* The pool sizes itself as min(ALIEN_ML_THREADS or 8, cpu_budget) on first use; lowering the
         * cached budget caps it without touching the process environment. */
        int budget = rt_pool_cpu_budget(&st->pool);
        st->pool.cpu_budget = threads < budget ? threads : budget;
    }
    /* rt_cuda_init bound the session context on this thread; every call binds it again, so the creating
     * thread gets its own binding back. */
    if (st->is_cuda && st->cu.loaded && st->cu.caller_ctx_known && st->cu.caller_ctx != st->cu.ctx) {
        (void)st->cu.cuCtxSetCurrent(st->cu.caller_ctx);
    }
    uint64_t sid = ++g_ffi_next_session_id;
    RtFfiState *handle = ffi_handle_for(sid);
    g_ffi_ctxs[slot_idx] = (FfiCtxSlot){.in_use = true, .is_singleton = singleton, .session_id = sid,
                                       .handle = handle, .st = st, .req = req, .resp = resp};
    g_ffi_live_count++;
    if (singleton) {
        g_ffi_singleton_live = true;
        g_ffi_live = st;
    }
    ffi_unlock();
    return handle;
}

RT_FFI_API RtFfiState *alien_ml_ffi_create(const char *backend, int32_t threads) {
    return ffi_create_impl(backend, -1, threads, true);
}

RT_FFI_API RtFfiState *alien_ml_ffi_gpu_create(const char *backend, int32_t device_id, int32_t threads) {
    return ffi_create_impl(backend, device_id, threads, false);
}

RT_FFI_API int32_t alien_ml_ffi_gpu_is_cuda(RtFfiState *handle) {
    RtState *st = NULL;
    int32_t rc = ffi_enter_ex(handle, true, false, &st);
    if (rc != RT_FFI_OK) return rc;
    int32_t is_cu = (st->is_cuda && st->cu.loaded) ? 1 : 0;
    return ffi_leave(is_cu);
}

RT_FFI_API int32_t alien_ml_ffi_destroy(RtFfiState *handle) {
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, true, &st);
    if (rc != RT_FFI_OK) return rc;
    FfiCtxSlot *slot = g_ffi_active_slot;
    (void)rt_cgraph_abort_capture(st); /* a departed client cannot finish its capture, as in main() */
    if (!st->cu.is_capturing && !st->cu.capture_stuck) {
        rt_cu_aux_force_join(st);
    }
    ffi_dw_destroy_session_locked(st, slot);
    /* rt_cleanup_all_ex unbinds the session context (leaving NULL) and closes the session's driver handle. The
     * calling thread gets the binding it had on entry back, also when that was the session's own primary
     * context and the host still holds it (PyTorch on the same GPU). */
    bool prev_known = g_ffi_prev_known;
    CUcontext prev_ctx = g_ffi_prev_ctx;
    FfiCudaKeep keep;
    memset(&keep, 0, sizeof(keep));
    if (prev_known) keep = ffi_cuda_keep(st);
    bool cu_live = !g_ffi_bind_failed && st->is_cuda && st->cu.loaded;
    if (g_ffi_bind_failed) ffi_cuda_abandon(st);
    /* Drain or seal while an adopted caller stream is still selected, then restore ours. The drain also joins
     * async copies and plan replays, so no wait precedes it and escapes its deadline. Destroy live CUDA
     * Graphs before unloading FFI PTX modules or freeing captured scratch (rt_cgraph_shutdown_all is
     * idempotent and rt_cuda_shutdown will observe 0 live graphs). */
    if (cu_live) rt_cgraph_shutdown_all_prepare(st);
    if (st->is_cuda && st->dlpack_stream_active) {
        st->cu.stream = st->dlpack_saved_stream;
        st->dlpack_stream_active = false;
    }
    if (cu_live) rt_cgraph_shutdown_all(st);
    bool cuda_abandon = g_ffi_bind_failed || st->cu.is_capturing || st->cu.capture_stuck;
    ffi_pinned_cleanup_session(st, slot->session_id);
    ffi_shampoo_cleanup_session(st, slot->session_id, cuda_abandon || st->poisoned);
    ffi_swish_ln_cleanup_session(st, slot->session_id, cuda_abandon);
    ffi_wgmma_cleanup_session(st, slot->session_id, cuda_abandon);
    if (g_ffi_bind_failed) ffi_fp8_lt_abandon_session(st);
    bool was_singleton = slot->is_singleton;
    bool is_last = (g_ffi_live_count <= 1);
    rt_cleanup_all_ex(st, -1, -1, is_last);
    RtExtDefer *defers = NULL;
    int n_defers = 0;
    ffi_take_ext_defers(st, &defers, &n_defers);
    free(st->ext_defers);
    st->ext_defers = NULL;
    ffi_cuda_rebind(&keep, prev_known, prev_ctx);
    g_ffi_ctx_swapped = false;
    g_ffi_prev_known = false;
    g_ffi_prev_ctx = NULL;
    g_ffi_bind_failed = false;
    g_wire_st = NULL;
    g_rt_reg_owner = NULL;
    g_ffi_active_slot = NULL;
    free(st);
    free(slot->line);
    free(slot->req);
    free(slot->resp);
    memset(slot, 0, sizeof(*slot));
    if (g_ffi_live_count > 0) g_ffi_live_count--;
    if (was_singleton) {
        g_ffi_singleton_live = false;
        g_ffi_live = NULL;
    }
    /* Uninstall SIGBUS guard once the last live session closes and all pool threads are joined. */
    if (g_ffi_live_count == 0) {
        if (!rt_sigbus_uninstall_and_drain(atomic_load_explicit(&g_ffi_dso_pinned, memory_order_acquire))) {
            ffi_pin_library();
        }
    }
    ffi_unlock();
    ffi_run_ext_defers(defers, n_defers);
    return RT_FFI_OK;
}

/* Ensures slot->line has at least need bytes of capacity (caller holds g_ffi_mu). */
static char *ffi_ensure_line(FfiCtxSlot *slot, size_t need) {
    if (need <= slot->line_cap) return slot->line;
    size_t ncap = slot->line_cap ? slot->line_cap : 4096u;
    while (ncap < need) ncap *= 2u;
    char *nb = (char *)realloc(slot->line, ncap);
    if (!nb) return NULL;
    slot->line = nb;
    slot->line_cap = ncap;
    return nb;
}

/* Shared RPC dispatch core for alien_ml_ffi_rpc and alien_ml_ffi_exec_cmd (caller holds g_ffi_mu). */
static int32_t ffi_rpc_locked(FfiCtxSlot *slot, RtState *st, const char *cmd, uint64_t cmd_len, bool auto_v1,
                              char *out, uint64_t out_cap, uint64_t *out_len) {
    *out_len = 0; /* caller memory is touched only once the session is known live */
    uint32_t cap32 = out_cap > UINT32_MAX ? UINT32_MAX : (uint32_t)out_cap;
    bool prepend_v1 = auto_v1 && cmd_len > 0 &&
                      !(cmd_len >= 2 && cmd[0] == 'V' && cmd[1] == '1' &&
                        (cmd_len == 2 || cmd[2] == ' ' || cmd[2] == '\t'));
    uint64_t prefix_len = prepend_v1 ? 5u : 0u; /* "V1 1 " */
    if (cmd_len > (uint64_t)RT_MAX_LINE_BYTES - prefix_len) {
        return ffi_text_reply(st, out, cap32, "ERR 0 0 ERR_PARSE line exceeds max bytes\n", out_len);
    }
    size_t len = (size_t)(cmd_len + prefix_len);
    char *line = ffi_ensure_line(slot, len + 1u);
    if (!line) {
        return ffi_text_reply(st, out, cap32, "ERR 0 0 ERR_OOM failed to allocate line buffer\n", out_len);
    }
    if (prepend_v1) memcpy(line, "V1 1 ", 5);
    if (cmd_len > 0) memcpy(line + prefix_len, cmd, (size_t)cmd_len);
    if (len > 0 && line[len - 1] == '\n') len--;
    line[len] = '\0';
    /* Same framing rules and texts as the SHM ring (rt_shm_serve_loop). */
    const char *bad = NULL;
    if (memchr(line, '\0', len) != NULL) {
        bad = "ERR 0 0 ERR_PARSE NUL byte not allowed\n";
    } else if (memchr(line, '\r', len) != NULL) {
        bad = "ERR 0 0 ERR_PARSE CR not allowed\n";
    } else if (memchr(line, '\n', len) != NULL) {
        bad = "ERR 0 0 ERR_PARSE embedded LF not allowed\n";
    }
    if (bad != NULL) {
        return ffi_text_reply(st, out, cap32, bad, out_len);
    }
    if (!rt_qm_stream_is_capturing(st) && !ffi_join_async_if_pending(st)) {
        return ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED async plan join failed before rpc");
    }
    uint64_t shm_req_id = 0;
    int64_t shm_kind = c7a_ffi_shm_verb_kind((const uint8_t *)line, (int64_t)len, (uint8_t *)&shm_req_id, 8);
    ffi_capture_begin(st, out, out_cap);
    bool cont = true;
    if (shm_kind == 1) {
        send_err(-1, shm_req_id, 0, "ERR_UNSUPPORTED", "SHM transport verbs are not available in-process");
    } else if (shm_kind == 2) {
        send_err(-1, 0, 0, "ERR_PARSE", "invalid req_id"); /* handle_line's exact reply, without dispatching */
    } else {
        cont = handle_line(st, -1, line);
    }
    bool overflow = st->shm_resp_overflow;
    size_t n = st->shm_resp_pos;
    ffi_capture_end(st);
    int32_t rc = RT_FFI_OK;
    if (overflow) {
        /* The caller sees a failure, so a capture must not keep the request's work (as the SHM ring). */
        *out_len = rt_shm_text_err(st, (uint8_t *)out, cap32, "ERR 0 0 ERR_INTERNAL response exceeds out_cap\n");
        rc = ffi_fail(RT_FFI_E_OVERFLOW, "ERR_INTERNAL response exceeds out_cap");
    } else {
        *out_len = n;
    }
    if (!cont) {
        slot->closed = true;
        if (rc == RT_FFI_OK) rc = RT_FFI_SHUTDOWN;
    }
    return rc;
}

RT_FFI_API int32_t alien_ml_ffi_rpc(RtFfiState *handle, const char *cmd, uint64_t cmd_len, char *out, uint64_t out_cap,
                              uint64_t *out_len) {
    if ((cmd == NULL && cmd_len > 0) || out == NULL || out_cap == 0 || out_len == NULL) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG NULL buffer or zero out_cap");
    }
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    return ffi_leave(ffi_rpc_locked(g_ffi_active_slot, st, cmd, cmd_len, false, out, out_cap, out_len));
}

RT_FFI_API int64_t alien_ml_ffi_exec_cmd(RtFfiState *handle, const char *cmd, uint64_t cmd_len, char *resp_buf,
                                         uint64_t resp_cap) {
    if ((cmd == NULL && cmd_len > 0) || resp_buf == NULL || resp_cap == 0) {
        return (int64_t)ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG NULL buffer or zero resp_cap");
    }
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return (int64_t)rc;
    uint64_t out_len = 0;
    rc = ffi_rpc_locked(g_ffi_active_slot, st, cmd, cmd_len, true, resp_buf, resp_cap, &out_len);
    if (rc == RT_FFI_OK || rc == RT_FFI_SHUTDOWN) {
        if (out_len < resp_cap) resp_buf[out_len] = '\0';
        (void)ffi_leave(RT_FFI_OK);
        return (int64_t)out_len;
    }
    return (int64_t)ffi_leave(rc);
}

/* Shared upload body: allocates a slot of dt and fills it from src, narrowing doubles when from_f64. */
static int32_t ffi_upload_locked(RtState *st, int32_t dtype, const void *src, int64_t numel, bool from_f64,
                                 uint64_t *out_h) {
    int32_t rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return rc;
    if (out_h == NULL || numel < 0 || (src == NULL && numel > 0)) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG NULL src/out_h or negative numel");
    }
    if (dtype < (int32_t)DT_F32 || dtype > (int32_t)DT_U8) {
        return ffi_fail(RT_FFI_E_DTYPE, "ERR_INVALID_ARG unknown dtype code %d", (int)dtype);
    }
    RtDtype dt = (RtDtype)dtype;
    size_t es = rt_dtype_size(dt);
    size_t nbytes = 0;
    if (__builtin_mul_overflow((size_t)numel, es, &nbytes)) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG upload byte size overflow");
    }
    /* Mirrors the UPLOAD_INLINE / binary upload capture check before anything is allocated. */
    if (st->is_cuda && st->cu.is_capturing && !rt_cuda_upload_capturable(nbytes)) {
        return ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_CAPTURE %s", RT_CGRAPH_NO_UPLOAD);
    }
    uint64_t h = 0;
    char errbuf[256] = {0};
    int slot = rt_alloc_slot_ex(st, dt, numel, false, &h, errbuf, sizeof(errbuf));
    if (slot < 0) {
        if (st->poisoned) return ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED %s", errbuf);
        return ffi_fail(RT_FFI_E_OOM, "ERR_OOM %s", errbuf[0] ? errbuf : "allocation failed");
    }
    RtSlot *s = &st->slots[slot];
    if (nbytes > 0) {
        const void *bytes = src;
        float *tmp = NULL;
        if (from_f64) {
            float *dst = s->is_cuda ? (tmp = (float *)malloc(nbytes)) : (float *)s->host_ptr;
            if (!dst) {
                rt_free_slot_idx(st, slot);
                return ffi_fail(RT_FFI_E_OOM, "ERR_OOM conversion buffer allocation failed");
            }
            const double *d = (const double *)src;
            for (int64_t i = 0; i < numel; ++i) dst[i] = (float)d[i];
            bytes = dst;
        }
        if (s->is_cuda) {
            CUresult r = rt_cuda_upload_bytes_cap_safe(st, s->dev_ptr, bytes, nbytes);
            free(tmp);
            if (r != CUDA_SUCCESS) {
                rt_free_slot_idx(st, slot);
                if (st->poisoned) return ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED cuMemcpyHtoD_v2 failed");
                return ffi_fail(RT_FFI_E_CUDA, "ERR_CUDA cuMemcpyHtoD_v2 failed");
            }
        } else if (!from_f64 && src != NULL) { /* src is non-NULL whenever nbytes > 0 (checked above) */
            memmove(s->host_ptr, src, nbytes); /* src may alias runtime memory (a tensor_ptr view) */
        }
    }
    *out_h = h;
    return RT_FFI_OK;
}

RT_FFI_API int32_t alien_ml_ffi_upload(RtFfiState *handle, int32_t dtype, const void *src, int64_t numel, uint64_t *out_h) {
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    return ffi_leave(ffi_upload_locked(st, dtype, src, numel, false, out_h));
}

RT_FFI_API int32_t alien_ml_ffi_upload_f32(RtFfiState *handle, const float *src, int64_t numel, uint64_t *out_h) {
    return alien_ml_ffi_upload(handle, RT_FFI_F32, src, numel, out_h);
}

RT_FFI_API int32_t alien_ml_ffi_upload_f32_from_f64(RtFfiState *handle, const double *src, int64_t numel,
                                              uint64_t *out_h) {
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    return ffi_leave(ffi_upload_locked(st, RT_FFI_F32, src, numel, true, out_h));
}

/* One synchronization per readback, after the whole batch has been validated. */
static int32_t ffi_sync_read(RtState *st) {
    if (st->cu.is_capturing) return ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_CAPTURE %s", RT_CGRAPH_NO_DOWNLOAD);
    if (!rt_plan_join_async_all(st) || rt_cuda_sync(st) != CUDA_SUCCESS)
        return ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED cuStreamSynchronize before download failed");
    return RT_FFI_OK;
}

static int32_t ffi_lookup_for_read(RtState *st, uint64_t h, RtSlot **out) {
    int32_t rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return rc;
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s) return ffi_fail(RT_FFI_E_STALE, "ERR_STALE_HANDLE stale handle");
    if (s->is_cuda && (rc = ffi_sync_read(st)) != RT_FFI_OK) return rc;
    *out = s;
    return RT_FFI_OK;
}

/* Host copies made by the typed download and write helpers. */
typedef enum { FFI_COPY_BYTES = 0, FFI_MOVE_BYTES, FFI_WIDEN_F32 } FfiHostCopy;

/* Copies nbytes source bytes: memcpy, memmove (the ranges may overlap), or nbytes / 4 floats widened to
 * doubles. Kept out of line so the guarded caller below holds no loop state across sigsetjmp. */
__attribute__((noinline)) static void ffi_host_copy(FfiHostCopy kind, void *dst, const void *src, size_t nbytes) {
    if (kind == FFI_COPY_BYTES) {
        memcpy(dst, src, nbytes);
    } else if (kind == FFI_MOVE_BYTES) {
        memmove(dst, src, nbytes);
    } else {
        const float *f = (const float *)src;
        double *d = (double *)dst;
        for (size_t i = 0; i < nbytes / sizeof(float); ++i) d[i] = (double)f[i];
    }
}

/* Runs a host copy that touches the pages of an mmap-backed tensor under the SIGBUS guard, as DOWNLOAD,
 * DOWNLOAD_INLINE and the SHM binary download do: when the backing file was truncated (or a write into a
 * shared mapping finds no disk space) it returns false, with dst possibly partly written, instead of letting
 * SIGBUS kill the host process. */
static bool ffi_host_copy_guarded(FfiHostCopy kind, void *dst, const void *src, size_t nbytes) {
    if (nbytes == 0) return true;
    if (!rt_sigbus_init()) return false;
    volatile bool ok = false;
    RT_SIGBUS_TRY_BEGIN()
        ffi_host_copy(kind, dst, src, nbytes);
        ok = true;
    RT_SIGBUS_CATCH()
        ok = false;
    RT_SIGBUS_TRY_END()
    return ok;
}

/* Reports a SIGBUS caught on an mmap-backed tensor, worded like the daemon's ERR_IO replies. */
static int32_t ffi_mmap_fault(bool writing) {
    return ffi_fail(RT_FFI_E_RPC, "%s",
                    writing ? "ERR_IO write mmap I/O error (SIGBUS: backing file truncated or ENOSPC)"
                            : "ERR_IO download mmap I/O error (SIGBUS: backing file truncated)");
}

/* Copies nbytes of slot s into host memory dst (DtoH on CUDA, under the SIGBUS guard for an mmap table). */
static int32_t ffi_copy_out(RtState *st, RtSlot *s, void *dst, size_t nbytes) {
    if (nbytes == 0) return RT_FFI_OK;
    if (s->is_cuda) {
        if (st->cu.cuMemcpyDtoH_v2(dst, s->dev_ptr, nbytes) != CUDA_SUCCESS) {
            return ffi_fail(RT_FFI_E_CUDA, "ERR_CUDA cuMemcpyDtoH_v2 failed");
        }
    } else if (s->is_mmap) {
        if (!ffi_host_copy_guarded(FFI_MOVE_BYTES, dst, s->host_ptr, nbytes)) return ffi_mmap_fault(false);
    } else {
        memmove(dst, s->host_ptr, nbytes);
    }
    return RT_FFI_OK;
}

/* Shared in-place overwrite body used by alien_ml_ffi_write, alien_ml_ffi_upload_direct, and upload_multi_into.
 * Like the daemon's in-place bulk uploads (rt_bulk_invalidate) and SAFETENSORS_LOAD_INTO, an overwrite retires
 * every CPU_WPACK snapshot built from (or stored in) this slot, so a later GEMM never reads stale packed weights,
 * and drops the hybrid TBE dense-prefix fence, which only holds while no RPC mutates a tensor. */
static int32_t ffi_write_slot_locked(RtState *st, RtSlot *s, const void *src, uint64_t nbytes) {
    if (nbytes == 0) return RT_FFI_OK;
    ht_dense_invalidate(st);
    if (!s->is_cuda) rt_wpack_invalidate_slot(st, rt_make_handle((int)(s - st->slots), s->gen), s->host_ptr);
    if (s->is_cuda) {
        if (st->cu.is_capturing && !rt_cuda_upload_capturable((size_t)nbytes)) {
            return ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_CAPTURE %s", RT_CGRAPH_NO_UPLOAD);
        }
        if (rt_cuda_upload_bytes_cap_safe(st, s->dev_ptr, src, (size_t)nbytes) != CUDA_SUCCESS) {
            if (st->poisoned) {
                return ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED cuMemcpyHtoD_v2 failed");
            }
            return ffi_fail(RT_FFI_E_CUDA, "ERR_CUDA cuMemcpyHtoD_v2 failed");
        }
    } else if (s->is_mmap) {
        /* A shared file mapping faults once its backing file was truncated or the disk is full. */
        if (!ffi_host_copy_guarded(FFI_MOVE_BYTES, s->host_ptr, src, (size_t)nbytes)) {
            return ffi_mmap_fault(true);
        }
    } else {
        memmove(s->host_ptr, src, (size_t)nbytes); /* src may be a view of this very tensor */
    }
    return RT_FFI_OK;
}

/* Validates handle, byte length, src pointer, mmap writability, and capture rules for an in-place write. */
static int32_t ffi_write_validate_locked(RtState *st, uint64_t h, const void *src, uint64_t nbytes, RtSlot **out_slot) {
    int32_t rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return rc;
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s) return ffi_fail(RT_FFI_E_STALE, "ERR_STALE_HANDLE stale handle");
    if (nbytes != (uint64_t)s->nbytes) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG write of %" PRIu64 " bytes into a %zu-byte tensor",
                        nbytes, s->nbytes);
    }
    if (src == NULL && nbytes > 0) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG NULL src");
    if (rt_slot_is_readonly(s)) {
        return ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_INVALID_ARG tensor is a read-only mapping");
    }
    if (s->is_cuda && nbytes > 0 && st->cu.is_capturing && !rt_cuda_upload_capturable((size_t)nbytes)) {
        return ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_CAPTURE %s", RT_CGRAPH_NO_UPLOAD);
    }
    *out_slot = s;
    return RT_FFI_OK;
}

RT_FFI_API int32_t alien_ml_ffi_write(RtFfiState *handle, uint64_t h, const void *src, uint64_t nbytes) {
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    RtSlot *s = NULL;
    rc = ffi_write_validate_locked(st, h, src, nbytes, &s);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    if (s->is_cuda && !ffi_join_async_if_pending(st)) {
        return ffi_leave(ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED async plan join failed before write"));
    }
    return ffi_leave(ffi_write_slot_locked(st, s, src, nbytes));
}

RT_FFI_API int32_t alien_ml_ffi_upload_direct(RtFfiState *handle, uint64_t h, const void *host_ptr, uint64_t nbytes) {
    return alien_ml_ffi_write(handle, h, host_ptr, nbytes);
}

/* Orders st->cu.stream after any pending async plan replay using zero-host-stall cuStreamWaitEvent when
 * the plan ran on st->cu.stream, falling back to host join on cross-stream or unavailable event wait. */
static bool ffi_order_async_plans_on_stream(RtState *st) {
    if (!st || !st->plan_async_maybe) return true;
    for (int i = 0; i < RT_MAX_PLANS; ++i) {
        RtCompiledPlan *pl = st->plans[i];
        if (pl && pl->cg_async_pending) {
            if (!rt_plan_async_wait_stream(st, pl, st->cu.stream)) return false;
        }
    }
    return true;
}

/* Plans CUDA vs CPU path for upload_async / download_async via c7a_ffi_async_dma_plan:
 * returns >=0 action (0=CPU/noop, 1=CUDA async DMA, 2=CUDA sync fallback) or negative RT_FFI_E_* error. */
static int32_t ffi_async_dma_gate(RtState *st, bool is_cuda, uint64_t nbytes, bool has_async_fn,
                                  const char *cap_msg, const char *op_name) {
    int cap_st = is_cuda ? rt_cuda_capture_state(st) : 0;
    const RtCudaStreamsState *ss = (const RtCudaStreamsState *)st->streams_state;
    int64_t sf = (is_cuda ? 1 : 0) | (st->dlpack_stream_active ? 2 : 0) | (st->has_user_streams ? 4 : 0) |
                 (st->cu.aux_forked ? 8 : 0) | (ss != NULL ? 16 : 0) |
                 ((ss && st->cu.stream == ss->default_stream) ? 32 : 0) | (has_async_fn ? 64 : 0);
    int64_t plan = c7a_ffi_async_dma_plan((int64_t)nbytes, cap_st, sf);
    if (plan == -1) return ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_CAPTURE %s", cap_msg);
    if (plan == -2) {
        st->poisoned = true;
        return ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED cuStreamIsCapturing failed");
    }
    if (plan == -3) {
        return ffi_fail(RT_FFI_E_UNSUPPORTED,
                        "ERR_UNSUPPORTED %s requires the default single compute stream (no user, aux, or adopted DLPack stream)",
                        op_name);
    }
    return (int32_t)plan;
}

RT_FFI_API int32_t alien_ml_ffi_upload_async(RtFfiState *handle, uint64_t h, const void *host_ptr, uint64_t nbytes) {
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    RtSlot *s = NULL;
    rc = ffi_write_validate_locked(st, h, host_ptr, nbytes, &s);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    int32_t plan = ffi_async_dma_gate(st, s->is_cuda, nbytes, st->cu.cuMemcpyHtoDAsync_v2 != NULL,
                                      RT_CGRAPH_NO_UPLOAD, "upload_async");
    if (plan < 0) return ffi_leave(plan);
    if (plan == 1) {
        if (!ffi_order_async_plans_on_stream(st)) {
            return ffi_leave(ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED async plan ordering failed before upload_async"));
        }
        ht_dense_invalidate(st);
        if (st->cu.cuMemcpyHtoDAsync_v2(s->dev_ptr, host_ptr, (size_t)nbytes, st->cu.stream) != CUDA_SUCCESS) {
            return ffi_leave(ffi_fail(RT_FFI_E_CUDA, "ERR_CUDA cuMemcpyHtoDAsync_v2 failed"));
        }
        st->cu.async_dma_pending = true;
        st->cu.async_dma_stream = st->cu.stream;
        return ffi_leave(RT_FFI_OK);
    }
    if (plan == 2) {
        /* Sync fallback (cuMemcpyHtoD_v2 uses the legacy default stream): join plans + drain active stream first,
         * then synchronize legacy stream 0 after copy so pageable H2D has completed before nonblocking compute reads it. */
        if (!ffi_join_async_if_pending(st) || rt_cuda_sync(st) != CUDA_SUCCESS) {
            st->poisoned = true;
            return ffi_leave(ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED sync failed before upload fallback"));
        }
        rc = ffi_write_slot_locked(st, s, host_ptr, nbytes);
        if (rc == RT_FFI_OK && st->cu.cuStreamSynchronize != NULL &&
            st->cu.cuStreamSynchronize(NULL) != CUDA_SUCCESS) {
            st->poisoned = true;
            return ffi_leave(ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED legacy stream sync failed after upload fallback"));
        }
        return ffi_leave(rc);
    }
    if (nbytes == 0) return ffi_leave(RT_FFI_OK);
    return ffi_leave(ffi_write_slot_locked(st, s, host_ptr, nbytes));
}

RT_FFI_API int32_t alien_ml_ffi_download_async(RtFfiState *handle, uint64_t h, void *dst, uint64_t dst_cap,
                                               uint64_t *out_nbytes) {
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    if (out_nbytes) *out_nbytes = 0;
    rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s) return ffi_leave(ffi_fail(RT_FFI_E_STALE, "ERR_STALE_HANDLE stale handle"));
    if (out_nbytes) *out_nbytes = (uint64_t)s->nbytes;
    if ((uint64_t)s->nbytes > dst_cap) {
        return ffi_leave(ffi_fail(RT_FFI_E_OVERFLOW, "ERR_TOO_LARGE tensor of %zu bytes exceeds dst_cap", s->nbytes));
    }
    if (dst == NULL && s->nbytes > 0) return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG NULL dst"));
    int32_t plan = ffi_async_dma_gate(st, s->is_cuda, (uint64_t)s->nbytes, st->cu.cuMemcpyDtoHAsync_v2 != NULL,
                                      RT_CGRAPH_NO_DOWNLOAD, "download_async");
    if (plan < 0) return ffi_leave(plan);
    if (plan == 1) {
        if (!ffi_order_async_plans_on_stream(st)) {
            return ffi_leave(ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED async plan ordering failed before download_async"));
        }
        /* Stream-ordered non-blocking D2H on st->cu.stream (zero host cuStreamSynchronize stall). */
        if (st->cu.cuMemcpyDtoHAsync_v2(dst, s->dev_ptr, s->nbytes, st->cu.stream) != CUDA_SUCCESS) {
            return ffi_leave(ffi_fail(RT_FFI_E_CUDA, "ERR_CUDA cuMemcpyDtoHAsync_v2 failed"));
        }
        st->cu.async_dma_pending = true;
        st->cu.async_dma_stream = st->cu.stream;
        return ffi_leave(RT_FFI_OK);
    }
    if (plan == 2) {
        if (!ffi_join_async_if_pending(st) || rt_cuda_sync(st) != CUDA_SUCCESS) {
            st->poisoned = true;
            return ffi_leave(ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED sync before download fallback failed"));
        }
    }
    if (s->nbytes == 0) return ffi_leave(RT_FFI_OK);
    return ffi_leave(ffi_copy_out(st, s, dst, s->nbytes));
}

RT_FFI_API int32_t alien_ml_ffi_download(RtFfiState *handle, uint64_t h, void *dst, uint64_t dst_cap, uint64_t *out_nbytes) {
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    if (out_nbytes) *out_nbytes = 0;
    RtSlot *s = NULL;
    rc = ffi_lookup_for_read(st, h, &s);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    if (out_nbytes) *out_nbytes = (uint64_t)s->nbytes;
    if ((uint64_t)s->nbytes > dst_cap) {
        return ffi_leave(ffi_fail(RT_FFI_E_OVERFLOW, "ERR_TOO_LARGE tensor of %zu bytes exceeds dst_cap", s->nbytes));
    }
    if (dst == NULL && s->nbytes > 0) return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG NULL dst"));
    return ffi_leave(ffi_copy_out(st, s, dst, s->nbytes));
}

/* Shared typed f32 readback: copies floats, or widens them to doubles when as_f64. */
static int32_t ffi_download_f32_impl(RtFfiState *handle, uint64_t h, void *dst, int64_t dst_numel, bool as_f64,
                                     int64_t *out_numel) {
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    if (out_numel) *out_numel = 0;
    RtSlot *s = NULL;
    rc = ffi_lookup_for_read(st, h, &s);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    if (s->dtype != DT_F32) return ffi_leave(ffi_fail(RT_FFI_E_DTYPE, "ERR_BAD_DTYPE tensor is not f32"));
    if (out_numel) *out_numel = s->numel;
    if (dst_numel < s->numel) {
        return ffi_leave(ffi_fail(RT_FFI_E_OVERFLOW, "ERR_TOO_LARGE tensor of %" PRId64 " floats exceeds dst",
                                  s->numel));
    }
    if (dst == NULL && s->numel > 0) return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG NULL dst"));
    if (!as_f64) return ffi_leave(ffi_copy_out(st, s, dst, s->nbytes));
    const float *srcf = (const float *)s->host_ptr;
    float *tmp = NULL;
    if (s->is_cuda && s->nbytes > 0) {
        tmp = (float *)malloc(s->nbytes);
        if (!tmp) return ffi_leave(ffi_fail(RT_FFI_E_OOM, "ERR_OOM conversion buffer allocation failed"));
        rc = ffi_copy_out(st, s, tmp, s->nbytes);
        if (rc != RT_FFI_OK) {
            free(tmp);
            return ffi_leave(rc);
        }
        srcf = tmp;
    }
    double *d = (double *)dst;
    bool ok = true;
    if (s->is_mmap) {
        ok = ffi_host_copy_guarded(FFI_WIDEN_F32, d, srcf, s->nbytes);
    } else {
        for (int64_t i = 0; i < s->numel; ++i) d[i] = (double)srcf[i];
    }
    free(tmp);
    return ffi_leave(ok ? RT_FFI_OK : ffi_mmap_fault(false));
}

RT_FFI_API int32_t alien_ml_ffi_download_f32(RtFfiState *handle, uint64_t h, float *dst, int64_t dst_numel,
                                       int64_t *out_numel) {
    return ffi_download_f32_impl(handle, h, dst, dst_numel, false, out_numel);
}

RT_FFI_API int32_t alien_ml_ffi_download_f32_as_f64(RtFfiState *handle, uint64_t h, double *dst, int64_t dst_numel,
                                              int64_t *out_numel) {
    return ffi_download_f32_impl(handle, h, dst, dst_numel, true, out_numel);
}

/* Fills a validated view of slot s (shared by tensor_view and tensor_ptr). */
static void ffi_fill_view(RtState *st, RtSlot *s, uint64_t h, RtFfiTensorView *v) {
    (void)c7a_ffi_fill_view((uint8_t *)v, 64, (int64_t)(uintptr_t)s->host_ptr, (int64_t)(uint64_t)s->dev_ptr,
                            (int64_t)h, s->numel, (int64_t)s->nbytes, s->dtype, (int64_t)rt_dtype_size(s->dtype),
                            s->is_cuda ? 1 : 0, st->device_id, rt_slot_is_readonly(s) ? 1 : 0);
}

RT_FFI_API int32_t alien_ml_ffi_tensor_view(RtFfiState *handle, uint64_t h, RtFfiTensorView *out) {
    if (out == NULL) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG NULL view");
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    RtSlot *s = NULL;
    rc = ffi_lookup_for_read(st, h, &s);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    ffi_fill_view(st, s, h, out);
    return ffi_leave(RT_FFI_OK);
}

RT_FFI_API const void *alien_ml_ffi_tensor_ptr(RtFfiState *handle, uint64_t h, int32_t *out_dtype, int64_t *out_numel) {
    RtFfiTensorView v;
    memset(&v, 0, sizeof(v));
    if (alien_ml_ffi_tensor_view(handle, h, &v) != RT_FFI_OK) return NULL;
    if (v.device_type != RT_FFI_DEVICE_CPU) {
        ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_UNSUPPORTED_BACKEND tensor lives on a CUDA device; use alien_ml_ffi_tensor_view");
        return NULL;
    }
    if (out_dtype) *out_dtype = v.dtype;
    if (out_numel) *out_numel = v.numel;
    return v.data;
}

/* DLPack descriptor plus its shape storage in one allocation, and the pin it holds one reference of. */
typedef struct {
    RtDLManagedTensor mt;
    int64_t shape[8];
    RtDlPin *pin;
} RtFfiDLBlock;

/* Frees one exported descriptor and drops its pin reference; when that was the last reference of a
 * buffer whose slot is already gone, the buffer is released here. Never touches RtState, so it is safe
 * on any thread and after alien_ml_ffi_destroy. */
static void ffi_dl_deleter(RtDLManagedTensor *self) {
    if (self == NULL) return;
    RtFfiDLBlock *b = (RtFfiDLBlock *)self->manager_ctx;
    RtDlPin *pin = b->pin;
    free(b);
    atomic_fetch_sub(&g_ffi_dl_live, 1);
    if (pin != NULL) rt_dl_pin_unref(pin);
}

RT_FFI_API int32_t alien_ml_ffi_dlpack_export(RtFfiState *handle, uint64_t h, int32_t ndim, const int64_t *shape,
                                        RtDLManagedTensor **out) {
    if (out == NULL) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG NULL out");
    if (ndim < 0 || ndim > 8 || (shape == NULL && ndim > 1)) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG ndim must be 0..8 (NULL shape needs ndim 0 or 1)");
    }
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    *out = NULL;
    RtSlot *s = NULL;
    rc = ffi_lookup_for_read(st, h, &s);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    int64_t sflags = (rt_slot_is_readonly(s) ? 1 : 0) | (s->arena_owned ? 2 : 0) | (s->is_metal ? 4 : 0) |
                     (s->is_external ? 8 : 0) |
                     ((s->dl_pin != NULL && atomic_load(&s->dl_pin->refs) >= UINT32_MAX - 1u) ? 16 : 0) |
                     (s->is_cuda ? 32 : 0);
    int64_t es = ((int32_t)s->dtype >= 0 && (int32_t)s->dtype <= (int32_t)DT_U8) ? (int64_t)rt_dtype_size(s->dtype) : 0;
    C7aDlpackOut dlo;
    memset(&dlo, 0, sizeof(dlo));
    int64_t dv = c7a_ffi_dlpack_export_plan(s->dtype, es, s->numel, sflags, st->device_id,
                                            s->is_cuda ? (int64_t)(uint64_t)s->dev_ptr : (int64_t)(uintptr_t)s->host_ptr,
                                            ndim, (const uint8_t *)shape, shape ? (int64_t)((size_t)ndim * 8u) : 0,
                                            (uint8_t *)&dlo, (int64_t)sizeof(dlo));
    if (dv != 0) {
        static const int32_t dl_rc[11] = {0, RT_FFI_E_INVAL, RT_FFI_E_DTYPE, RT_FFI_E_UNSUPPORTED,
                                          RT_FFI_E_UNSUPPORTED, RT_FFI_E_UNSUPPORTED, RT_FFI_E_UNSUPPORTED,
                                          RT_FFI_E_INVAL, RT_FFI_E_INVAL, RT_FFI_E_OVERFLOW, RT_FFI_E_INVAL};
        static const char *const dl_msg[11] = {
            NULL,
            "ERR_INVALID_ARG invalid DLPack export shape",
            "ERR_BAD_DTYPE unknown dtype",
            "ERR_INVALID_ARG read-only mappings cannot be exported as DLPack",
            "ERR_INVALID_ARG plan scratch-arena tensors cannot be exported",
            "ERR_INVALID_ARG Metal tensors cannot be exported as DLPack",
            "ERR_INVALID_ARG external tensors cannot be re-exported as DLPack",
            "ERR_INVALID_ARG negative or overflowing shape",
            NULL,
            "ERR_TOO_LARGE too many live DLPack exports of one tensor",
            "ERR_INVALID_ARG compact strides of the shape overflow int64",
        };
        if (dv == -8) {
            return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG shape product %" PRId64 " != numel %" PRId64,
                                      dlo.prod, s->numel));
        }
        int64_t k = (dv <= -1 && dv >= -10) ? -dv : 1;
        return ffi_leave(ffi_fail(dl_rc[k], "%s", dl_msg[k]));
    }
    RtFfiDLBlock *b = (RtFfiDLBlock *)calloc(1, sizeof(RtFfiDLBlock));
    if (!b) return ffi_leave(ffi_fail(RT_FFI_E_OOM, "ERR_OOM DLPack descriptor allocation failed"));
    if (s->dl_pin == NULL) {
        RtDlPin *pin = (RtDlPin *)calloc(1, sizeof(RtDlPin));
        if (!pin) {
            free(b);
            return ffi_leave(ffi_fail(RT_FFI_E_OOM, "ERR_OOM DLPack pin allocation failed"));
        }
        atomic_init(&pin->refs, 1); /* the slot's owner reference */
        s->dl_pin = pin;
    }
    atomic_fetch_add_explicit(&s->dl_pin->refs, 1, memory_order_relaxed);
    b->pin = s->dl_pin;
    memcpy(b->shape, dlo.dims, sizeof(b->shape));
    b->mt.dl_tensor = dlo.dl_tensor;
    b->mt.dl_tensor.shape = ndim > 0 ? b->shape : NULL;
    b->mt.manager_ctx = b;
    b->mt.deleter = ffi_dl_deleter;
    atomic_fetch_add(&g_ffi_dl_live, 1);
    ffi_pin_library();
    *out = &b->mt;
    return ffi_leave(RT_FFI_OK);
}

RT_FFI_API int32_t alien_ml_ffi_dlpack_stats(int64_t *live_exports, int64_t *detached_buffers, int64_t *detached_bytes) {
    if (live_exports) *live_exports = atomic_load(&g_ffi_dl_live);
    if (detached_buffers) *detached_buffers = atomic_load(&g_rt_dl_detached);
    if (detached_bytes) *detached_bytes = atomic_load(&g_rt_dl_detached_bytes);
    return RT_FFI_OK;
}

RT_FFI_API uint32_t alien_ml_ffi_scratch_cas(uint32_t *word, uint32_t expected, uint32_t desired) {
    if (word == NULL) return UINT32_MAX;
    uint32_t seen = expected;
    (void)__atomic_compare_exchange_n(word, &seen, desired, false, __ATOMIC_SEQ_CST, __ATOMIC_SEQ_CST);
    return seen;
}

RT_FFI_API int32_t alien_ml_ffi_free(RtFfiState *handle, uint64_t h) {
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    /* Same order as the FREE verb in handle_line. */
    if (rt_dyn_emb_try_free(st, h)) return ffi_leave(RT_FFI_OK);
    RtSlot *fs = rt_lookup_any(st, h);
    if (!fs) return ffi_leave(ffi_fail(RT_FFI_E_STALE, "ERR_STALE_HANDLE stale handle"));
    if (fs->is_cuda && st->cu.async_dma_pending && rt_cuda_async_dma_capture_state(st) > 0) {
        return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED,
                                  "ERR_CAPTURE free cannot drain pending async DMA while stream capture is active"));
    }
    if (!ffi_join_async_if_pending(st)) {
        return ffi_leave(ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED async plan join failed before free"));
    }
    rt_free_slot_idx(st, rt_handle_slot(h));
    if (st->poisoned) {
        return ffi_leave(ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED cuStreamSynchronize failed during free"));
    }
    return ffi_leave(RT_FFI_OK);
}

RT_FFI_API int32_t alien_ml_ffi_stats(RtFfiState *handle, int64_t *active_handles, int64_t *active_bytes,
                                int64_t *active_blobs) {
    RtState *st = NULL;
    int32_t rc = ffi_enter_ex(handle, true, false, &st); /* reads three counters: no CUDA binding or frees */
    if (rc != RT_FFI_OK) return rc;
    if (active_handles) *active_handles = st->active_handles;
    if (active_bytes) *active_bytes = (int64_t)st->active_bytes;
    if (active_blobs) *active_blobs = st->active_blobs;
    return ffi_leave(RT_FFI_OK);
}

#ifdef ALIEN_ML_RT_TEST_HOOKS
RT_FFI_API size_t alien_ml_test_qd_scratch_cap(RtFfiState *handle) {
    RtState *st = NULL;
    if (ffi_enter_ex(handle, true, false, &st) != RT_FFI_OK) return (size_t)-1;
    size_t cap = st->qd_scratch_cap;
    (void)ffi_leave(RT_FFI_OK);
    return cap;
}
#endif

/* Direct handle-based mmap-ro restriction check matching rt_plan_check_mmap_allowed. */
static bool ffi_plan_check_mmap_handles(RtState *st, RtCompiledPlan *pl, const int64_t *in_handles, int32_t n_in) {
    if (st->active_mmap_handles <= 0) return true;
    RtPlanMmapCache *mc = &st->plan_mmap[pl->id & (RT_MAX_PLANS - 1)];
    if (mc->plan_id != pl->id) rt_plan_mmap_cache_build(mc, pl);
    if (mc->n_ext_handles < 0 && rt_plan_ext_handles_have_mmap_slow(st, pl)) return false;
    for (int i = 0; i < mc->n_ext_handles; ++i) {
        if (rt_handle_is_mmap(st, mc->ext_handles[i])) return false;
    }
    for (int32_t i = 0; mc->has_non_tbe_in && i < n_in; ++i) {
        bool non_tbe = (mc->non_tbe_in_mask[i >> 6] >> (i & 63u)) & 1u;
        if (non_tbe && rt_handle_is_mmap(st, (uint64_t)in_handles[i])) return false;
    }
    return true;
}

/* handle_line's PLAN_RUN steps on binary handles, for the direct entry points; pl may be NULL (unknown plan). Errors
 * still pass through send_err into the response capture, for its capture abort, poison override and wording.
 * The *out_n output handles stay in the plan scratch's run_out_hs and, unless out is NULL, are copied to out. */
static int32_t ffi_plan_dispatch(RtState *st, RtCompiledPlan *pl, const void *inputs, int32_t n_in, const void *donate,
                                 int32_t n_donate, void *out, int32_t cap, int32_t *out_n) {
    /* Snapshot the caller's arrays, so the handles that are checked are the handles that run. */
    uint64_t *hs = (uint64_t *)(void *)g_ffi_active_slot->req;
    if (n_in > 0) memcpy(hs, inputs, (size_t)n_in * 8u);
    if (n_donate > 0) memcpy(hs + n_in, donate, (size_t)n_donate * 8u);
    RtPlanScratch *ps = pl ? rt_plan_ensure_scratch(st) : NULL;
    C7aRespInfo ri;
    int n = -1;
    ffi_capture_begin(st, g_ffi_active_slot->resp, RT_FFI_SCRATCH_BYTES - 1u);
    rt_cu_pool_enforce_cap(st);
    ht_dense_invalidate(st);
    rt_bulk_stage_guard(st, "PLAN_RUN");
    if (st->poisoned)
        send_err(-1, 1, 0, "ERR_SESSION_POISONED", "session is poisoned");
    else if (pl && n_in == pl->n_inputs && !ffi_plan_check_mmap_handles(st, pl, (const int64_t *)hs, n_in))
        send_err(-1, 1, 0, "ERR_INVALID_ARG", RT_MMAP_OP_ERR);
    else
        n = rt_plan_run_core(st, ps, -1, 1, pl, hs, (uint64_t)n_in, (uint64_t)n_donate, false);
    for (int j = 0; j < n; ++j) { /* the epoch stamp of rt_plan_send_outputs */
        RtSlot *s = rt_lookup_handle_peek(st, ps->run_out_hs[j]);
        if (s && !s->is_optim_state) s->epoch = st->epoch_depth;
    }
    if (n >= 0) send_ok(-1, 1, NULL); /* an error if the run poisoned the session */
    int32_t rc = ffi_capture_status(st, &ri);
    if (rc != RT_FFI_OK) return rc;
    if (n > cap) return ffi_fail(RT_FFI_E_OVERFLOW, "ERR_TOO_LARGE output handle buffer too small");
    if (n > 0 && out != NULL) memcpy(out, ps->run_out_hs, (size_t)n * 8u);
    *out_n = n;
    return RT_FFI_OK;
}

RT_FFI_API int32_t alien_ml_ffi_plan_run(RtFfiState *handle, int64_t plan_id, const uint64_t *inputs, int32_t n_in,
                                   const uint64_t *donate, int32_t n_donate, uint64_t *outputs, int32_t out_cap,
                                   int32_t *n_out) {
    int64_t pm = (inputs != NULL) | ((donate != NULL) << 1) | ((outputs != NULL) << 2) | ((n_out != NULL) << 3);
    if (c7a_ffi_validate_args(0, plan_id, n_donate, n_in, out_cap, 0, 0, pm) != 0) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG bad PLAN_RUN buffers or counts");
    }
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    *n_out = 0;
    /* Refuse a too-small output buffer before running: the run would allocate outputs the caller could
     * never learn (or free) and would consume donated inputs. */
    RtCompiledPlan *pl = (plan_id >= INT_MIN && plan_id <= INT_MAX) ? rt_plan_lookup(st, (int)plan_id) : NULL;
    if (pl != NULL && pl->n_outputs > out_cap) {
        *n_out = pl->n_outputs;
        return ffi_leave(ffi_fail(RT_FFI_E_OVERFLOW, "ERR_TOO_LARGE plan has %d outputs, out_cap is %d",
                                  pl->n_outputs, (int)out_cap));
    }
    return ffi_leave(ffi_plan_dispatch(st, pl, inputs, n_in, donate, n_donate, outputs, out_cap, n_out));
}

RT_FFI_API int32_t alien_ml_ffi_paged_attn_step(RtFfiState *handle, const uint64_t *hs, int64_t num_new_tokens,
                                          int64_t batch, int64_t n_heads, int64_t n_kv_heads, int64_t max_blocks,
                                          int32_t causal, double scale, uint64_t *out_h) {
    if (hs == NULL || out_h == NULL || num_new_tokens < 0) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG NULL hs/out_h or negative num_new_tokens");
    }
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    char *req = g_ffi_active_slot->req;
    if (num_new_tokens > 0) {
        if (c7a_ffi_fmt_paged_attn((uint8_t *)req, (int64_t)RT_FFI_SCRATCH_BYTES, (const uint8_t *)hs, 72, 0,
                                   num_new_tokens, 0, 0, 0, 0, 0, 0) < 0) {
            return ffi_leave(ffi_fail(RT_FFI_E_OVERFLOW, "ERR_INTERNAL KV_POOL_APPLY request exceeds scratch"));
        }
        rc = ffi_dispatch_one(st, req, NULL);
        if (rc != RT_FFI_OK) return ffi_leave(rc);
    }
    float scale_f = (float)scale;
    uint32_t bits = 0;
    memcpy(&bits, &scale_f, sizeof(bits));
    if (c7a_ffi_fmt_paged_attn((uint8_t *)req, (int64_t)RT_FFI_SCRATCH_BYTES, (const uint8_t *)hs, 72, 1, 0, batch,
                               n_heads, n_kv_heads, max_blocks, causal ? 1 : 0, (int64_t)bits) < 0) {
        return ffi_leave(ffi_fail(RT_FFI_E_OVERFLOW, "ERR_INTERNAL PAGED_ATTN request exceeds scratch"));
    }
    return ffi_leave(ffi_dispatch_one(st, req, out_h));
}

RT_FFI_API int32_t alien_ml_ffi_qgemm_step(RtFfiState *handle, const char *mode, uint64_t a, uint64_t qw, uint64_t s,
                                     int64_t m, int64_t n, int64_t k, uint64_t *out_h) {
    if (mode == NULL || out_h == NULL) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG NULL mode/out_h");
    char req_tmp[256];
    int64_t fq = c7a_ffi_fmt_qgemm((uint8_t *)req_tmp, 256, (const uint8_t *)mode, (int64_t)strnlen(mode, 33),
                                   (int64_t)a, (int64_t)qw, (int64_t)s, m, n, k);
    if (fq == -3) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG QGEMM mode has a control byte");
    if (fq < 0) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG QGEMM mode must be 1..32 bytes");
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    char *req = g_ffi_active_slot->req;
    memcpy(req, req_tmp, (size_t)fq + 1u);
    return ffi_leave(ffi_dispatch_one(st, req, out_h));
}

/* -------------------------------------------------------------------------
 * Direct Zero-IPC GPU / CUDA Graph / Multi-IO / EXT_MULTI Fast Paths
 * ------------------------------------------------------------------------- */

RT_FFI_API int32_t alien_ml_ffi_cuda_sync(RtFfiState *handle) {
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    if (st->is_cuda) {
        int cap_st = rt_cuda_capture_state(st);
        int dma_cap = rt_cuda_async_dma_capture_state(st);
        if (cap_st > 0 || dma_cap > 0) {
            return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_CAPTURE sync is not allowed during CUDA Graph capture"));
        }
        if (cap_st < 0 || dma_cap < 0) {
            st->poisoned = true;
            return ffi_leave(ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED cuStreamIsCapturing failed"));
        }
        if (!rt_plan_join_async_all(st) || !rt_cuda_drain_async_dma(st) || !rt_streams_drain_all(st, false)) {
            return ffi_leave(ffi_fail(st->poisoned ? RT_FFI_E_POISONED : RT_FFI_E_CUDA,
                                      "%s CUDA stream synchronization failed",
                                      st->poisoned ? "ERR_SESSION_POISONED" : "ERR_CUDA"));
        }
    }
    return ffi_leave(RT_FFI_OK);
}

/* Shared enter + poison check for direct CUDA Graph and multi-I/O entry points. */
static int32_t ffi_enter_live(RtFfiState *handle, RtState **out) {
    int32_t rc = ffi_enter(handle, false, out);
    if (rc != RT_FFI_OK) return rc;
    rc = ffi_check_poison(*out);
    return rc == RT_FFI_OK ? RT_FFI_OK : ffi_leave(rc);
}

static int32_t ffi_multi_enter(RtFfiState *handle, int64_t op_kind, int32_t count, int64_t pm, const char *name,
                               RtState **out) {
    int64_t vrc = c7a_ffi_validate_args(op_kind, 0, 0, count, 0, 0, 0, pm);
    if (vrc == -1) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG %s count out of range (0..%d)", name, RT_FFI_MULTI_MAX);
    if (vrc != 0) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG NULL %s array", name);
    return ffi_enter_live(handle, out);
}

RT_FFI_API int32_t alien_ml_ffi_cgraph_begin(RtFfiState *handle) {
    RtState *st = NULL;
    int32_t rc = ffi_enter_live(handle, &st);
    if (rc != RT_FFI_OK) return rc;
    if (!ffi_join_async_if_pending(st)) {
        return ffi_leave(ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED async plan join failed before capture"));
    }
    rt_cgraph_prepare_all(st);
    char errcode[64] = {0}, errbuf[256] = {0};
    if (!rt_cgraph_begin(st, errcode, errbuf, sizeof(errbuf))) return ffi_gpu_err(st, errcode, "ERR_CUDA", errbuf);
    return ffi_leave(RT_FFI_OK);
}

RT_FFI_API int32_t alien_ml_ffi_cgraph_end(RtFfiState *handle, int32_t *out_graph_id) {
    if (out_graph_id == NULL) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG NULL out_graph_id");
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    *out_graph_id = 0;
    rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    char errcode[64] = {0}, errbuf[256] = {0};
    int gid = rt_cgraph_end(st, errcode, errbuf, sizeof(errbuf));
    if (gid <= 0) return ffi_gpu_err(st, errcode, "ERR_CUDA", errbuf);
    *out_graph_id = (int32_t)gid;
    return ffi_leave(RT_FFI_OK);
}

/* Both graph entry points order and check the same DMA and peer streams. */
static int32_t ffi_graph_launch(RtFfiState *handle, int32_t graph_id, int32_t do_sync, int32_t repeat) {
    RtState *st = NULL;
    int32_t rc = ffi_enter_live(handle, &st);
    if (rc != RT_FFI_OK) return rc;
    char errcode[64] = {0}, errbuf[256] = {0};
    if (!rt_p2p_ar_check_poison(st, errcode, errbuf, sizeof(errbuf)) ||
        !rt_dma_cap_check_poison(st, -1, errcode, errbuf, sizeof(errbuf)) ||
        !rt_p2p_ar_order_before_graph(st, st->cu.stream, errcode, errbuf, sizeof(errbuf)) ||
        !rt_cgraph_run(st, (int)graph_id, do_sync != 0, (int)repeat, false, errcode, errbuf, sizeof(errbuf))) {
        return ffi_gpu_err(st, errcode, "ERR_CUDA", errbuf);
    }
    if (do_sync != 0) rt_p2p_ar_on_stream_sync(st->cu.stream);
    if (!rt_dma_cap_check_poison(st, -1, errcode, errbuf, sizeof(errbuf)) ||
        !rt_p2p_ar_check_poison(st, errcode, errbuf, sizeof(errbuf))) {
        return ffi_gpu_err(st, errcode, "ERR_CUDA", errbuf);
    }
    return ffi_leave(RT_FFI_OK);
}

RT_FFI_API int32_t alien_ml_ffi_cgraph_launch_fast(RtFfiState *handle, int32_t graph_id) {
    if (graph_id <= 0) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG invalid CUDA Graph id");
    return ffi_graph_launch(handle, graph_id, 0, 1);
}

RT_FFI_API int32_t alien_ml_ffi_cgraph_launch_ex(RtFfiState *handle, int32_t graph_id, int32_t do_sync, int32_t repeat) {
    if (graph_id <= 0 || repeat <= 0 || (do_sync != 0 && do_sync != 1))
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG invalid graph_id, do_sync, or repeat");
    return ffi_graph_launch(handle, graph_id, do_sync, repeat);
}

RT_FFI_API int32_t alien_ml_ffi_cgraph_free(RtFfiState *handle, int32_t graph_id) {
    if (graph_id <= 0) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG invalid CUDA Graph id");
    RtState *st = NULL;
    int32_t rc = ffi_enter_live(handle, &st);
    if (rc != RT_FFI_OK) return rc;
    char errcode[64] = {0}, errbuf[256] = {0};
    if (!rt_cgraph_free(st, (int)graph_id, errcode, errbuf, sizeof(errbuf))) {
        return ffi_gpu_err(st, errcode, "ERR_CUDA", errbuf);
    }
    return ffi_leave(RT_FFI_OK);
}

RT_FFI_API int32_t alien_ml_ffi_upload_multi(RtFfiState *handle, int32_t count, const int32_t *dtypes,
                                             const void *const *ptrs, const int64_t *numels, uint64_t *out_handles) {
    RtState *st = NULL;
    int64_t pm = (dtypes != NULL) | ((ptrs != NULL) << 1) | ((numels != NULL) << 2) | ((out_handles != NULL) << 3);
    int32_t rc = ffi_multi_enter(handle, 4, count, pm, "upload_multi", &st);
    if (rc != RT_FFI_OK) return rc;
    for (int32_t i = 0; i < count; ++i) out_handles[i] = 0;
    for (int32_t i = 0; i < count; ++i) {
        uint64_t h = 0;
        rc = ffi_upload_locked(st, dtypes[i], ptrs[i], numels[i], false, &h);
        if (rc != RT_FFI_OK) {
            for (int32_t j = 0; j < i; ++j) {
                if (out_handles[j] != 0 && rt_lookup_handle(st, out_handles[j])) {
                    rt_free_slot_idx(st, rt_handle_slot(out_handles[j]));
                }
                out_handles[j] = 0;
            }
            return ffi_leave(rc);
        }
        out_handles[i] = h;
    }
    return ffi_leave(RT_FFI_OK);
}

RT_FFI_API int32_t alien_ml_ffi_upload_multi_into(RtFfiState *handle, int32_t count, const uint64_t *handles,
                                                  const void *const *ptrs, const uint64_t *nbytes) {
    RtState *st = NULL;
    int64_t pm = (handles != NULL) | ((ptrs != NULL) << 1) | ((nbytes != NULL) << 2);
    int32_t rc = ffi_multi_enter(handle, 5, count, pm, "upload_multi_into", &st);
    if (rc != RT_FFI_OK) return rc;
    if (count == 0) return ffi_leave(RT_FFI_OK);
    RtFfiScratch *fs = ffi_ensure_scratch(st);
    if (!fs) return ffi_leave(ffi_fail(RT_FFI_E_OOM, "ERR_OOM failed to allocate FFI scratch"));
    RtSlot **slots = fs->write_slots;
    bool any_cuda = false;
    for (int32_t i = 0; i < count; ++i) {
        rc = ffi_write_validate_locked(st, handles[i], ptrs[i], nbytes[i], &slots[i]);
        if (rc != RT_FFI_OK) return ffi_leave(rc);
        if (slots[i]->is_cuda) any_cuda = true;
    }
    if (any_cuda && !ffi_join_async_if_pending(st)) {
        return ffi_leave(ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED async plan join failed before write"));
    }
    for (int32_t i = 0; i < count; ++i) {
        rc = ffi_write_slot_locked(st, slots[i], ptrs[i], nbytes[i]);
        if (rc != RT_FFI_OK) return ffi_leave(rc);
    }
    return ffi_leave(RT_FFI_OK);
}

RT_FFI_API int32_t alien_ml_ffi_download_multi(RtFfiState *handle, int32_t count, const uint64_t *handles,
                                               void *const *dsts, const uint64_t *caps, uint64_t *out_nbytes) {
    RtState *st = NULL;
    int64_t pm = (handles != NULL) | ((dsts != NULL) << 1) | ((caps != NULL) << 2);
    int32_t rc = ffi_multi_enter(handle, 6, count, pm, "download_multi", &st);
    if (rc != RT_FFI_OK) return rc;
    if (count == 0) return ffi_leave(RT_FFI_OK);
    /* Avoid an out-of-line memset for a scalar read. Zero before lookup even on scratch OOM. */
    if (out_nbytes) {
        if (count == 1) *out_nbytes = 0;
        else memset(out_nbytes, 0, (size_t)count * sizeof(*out_nbytes));
    }
    RtFfiScratch *fs = ffi_ensure_scratch(st);
    if (!fs) return ffi_leave(ffi_fail(RT_FFI_E_OOM, "ERR_OOM failed to allocate FFI scratch"));
    RtSlot **slots = fs->dl_slots;
    int64_t bytes = count * 8LL;
    int64_t batch = c7a_ffi_download_slots(FFI_SLOT_TABLE(st), handles, bytes, slots, bytes, count,
                                           dsts, bytes, caps, bytes, out_nbytes, out_nbytes ? bytes : 0);
    if (batch < 0) {
        int i = (int)(-batch / 4);
        switch (-batch % 4) {
        case 1: return ffi_leave(ffi_fail(RT_FFI_E_STALE, "ERR_STALE_HANDLE stale handle at index %d", i));
        case 2: return ffi_leave(ffi_fail(RT_FFI_E_OVERFLOW, "ERR_TOO_LARGE tensor %d of %zu bytes exceeds cap",
                                          i, slots[i]->nbytes));
        default: return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG NULL dst at index %d", i));
        }
    }
    if (batch && (rc = ffi_sync_read(st)) != RT_FFI_OK) return ffi_leave(rc);
    for (int32_t i = 0; i < count; ++i) {
        rc = ffi_copy_out(st, slots[i], dsts[i], slots[i]->nbytes);
        if (rc != RT_FFI_OK) return ffi_leave(rc);
    }
    return ffi_leave(RT_FFI_OK);
}

RT_FFI_API int32_t alien_ml_ffi_ext_multi(RtFfiState *handle, const char *cmds, uint64_t cmds_len, int32_t *out_count) {
    if (cmds == NULL && cmds_len > 0) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG NULL cmds with nonzero length");
    }
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    if (out_count != NULL) *out_count = 0;
    rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    if (cmds_len > (uint64_t)RT_MAX_LINE_BYTES) {
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_PARSE EXT_MULTI exceeds max line bytes"));
    }
    size_t len = (size_t)cmds_len;
    char *line = ffi_ensure_line(g_ffi_active_slot, len + 1u);
    if (!line) {
        return ffi_leave(ffi_fail(RT_FFI_E_OOM, "ERR_OOM failed to allocate EXT_MULTI line buffer"));
    }
    if (len > 0) memcpy(line, cmds, len);
    if (len > 0 && line[len - 1] == '\n') len--;
    line[len] = '\0';
    if (memchr(line, '\0', len) != NULL || memchr(line, '\r', len) != NULL || memchr(line, '\n', len) != NULL) {
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_PARSE control byte not allowed in EXT_MULTI"));
    }
    if (!ffi_join_async_if_pending(st)) {
        return ffi_leave(ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED async plan join failed before ext_multi"));
    }
    char t0[3] = "V1";
    char t1[2] = "1";
    char errcode[64] = {0}, errbuf[256] = {0};
    int cnt = 0;
    if (!rt_ext_multi_exec(st, t0, t1, line, &cnt, errcode, errbuf, sizeof(errbuf))) {
        return ffi_gpu_err(st, errcode, "ERR_INTERNAL", errbuf);
    }
    if (out_count != NULL) *out_count = (int32_t)cnt;
    return ffi_leave(RT_FFI_OK);
}

/* -------------------------------------------------------------------------
 * Zero-RPC In-Process Compiled Plan, Repeat Replay & Pinned Sync I/O
 * ------------------------------------------------------------------------- */

/* Forward declaration for unified DLPack reuse-slot patch helper defined in alien_ml_dlpack.c. */
static void dlp_cg_patch_reuse_slots(RtState *st, const RtCompiledPlan *pl, RtSlot *const *in_slots, int32_t n_in,
                                     RtSlot *const *reuse_slots, CUdeviceptr *patch_dst, CUdeviceptr *copy_dst);

/* Builds safe CG_PATCH output targets (patch_dst[j] = 0 falls back to staged copy) and final copy
 * destinations (copy_dst[j]) for REUSE_OUTS, sharing dlp_cg_patch_dsts safety & complexity rules. */
static void ffi_plan_cg_build_reuse_dsts(RtState *st, const RtCompiledPlan *pl, RtSlot *const *in_slots, int32_t n_in,
                                         RtSlot *const *reuse_slots, CUdeviceptr *patch_dst, CUdeviceptr *copy_dst) {
    dlp_cg_patch_reuse_slots(st, pl, in_slots, n_in, reuse_slots, patch_dst, copy_dst);
}

/* In-process async CUDA Graph replay invariant (M5):
 * Unlike the daemon's rt_plan_async_allowed() (which disables async for is_inproc), in-process
 * plan_run_handles / plan_run_repeat / plan_sync_io intentionally allow unjoined async replay on
 * the session default stream when no user streams exist (!st->has_user_streams && default stream).
 * Soundness is preserved because every memory-releasing or host-reading FFI boundary (ffi_free,
 * ffi_download*, ffi_download_multi, ffi_dlpack_export, ffi_cuda_sync, ffi_pinned_free, ffi_destroy,
 * and ffi_plan_sync_io sync/error paths) calls rt_plan_join_async_all(st) + rt_cuda_sync(st). */
static bool ffi_plan_async_allowed(const RtState *st) {
    const RtCudaStreamsState *ss = (const RtCudaStreamsState *)st->streams_state;
    return st->is_cuda && st->cu.loaded && !st->cu.is_capturing && !st->has_user_streams &&
           (!ss || st->cu.stream == ss->default_stream);
}

/* Resolve a whole batch while the slot table is stable. Stamps wrap under the runtime lock. */
enum { FFI_INPUT, FFI_FRESH, FFI_REUSE };
static int32_t ffi_plan_slots(RtState *st, int mode, int n, const int64_t *hs, RtSlot **out) {
    if (!n) return RT_FFI_OK;
    uint32_t seen = mode == FFI_REUSE && n > 1 ? rt_state_next_reuse_gen(st) : 0;
    int64_t tag = c7a_ffi_plan_slots(FFI_SLOT_TABLE(st), hs, n * 8LL, out, n * 8LL, n, mode, st->is_cuda, seen);
    if (!tag) return RT_FFI_OK;
    int j = (int)(tag / 8);
    if (mode == FFI_INPUT) return ffi_fail(RT_FFI_E_STALE, "ERR_STALE_HANDLE invalid PLAN_RUN input handle at index %d", j);
    if (mode == FFI_FRESH) return ffi_fail(RT_FFI_E_STALE, "ERR_STALE_HANDLE missing output slot %d", j);
    switch (tag % 8) {
    case 1: return ffi_fail(RT_FFI_E_STALE, "ERR_STALE_HANDLE invalid reuse output handle at index %d", j);
    case 2: return ffi_fail(RT_FFI_E_STALE, "ERR_STALE_HANDLE stale reuse output handle at index %d", j);
    case 3: return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG reuse output handle %d is not writable", j);
    case 4: return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG reuse output handle %d backend mismatch", j);
    default: return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG duplicate reuse output handle at index %d", j);
    }
}

static int32_t ffi_plan_validate_reuse_outs(RtState *st, int n, const int64_t *hs, RtSlot **out) {
    return ffi_plan_slots(st, FFI_REUSE, n, hs, out);
}

/* Validates reuse_slots[0..n_out-1] dtype/numel/nbytes against pl->cg_out_* metadata. */
static int32_t ffi_plan_check_cg_reuse_slots(const RtCompiledPlan *pl, RtSlot *const *reuse_slots, int32_t n_out) {
    for (int32_t j = 0; j < n_out; ++j) {
        int64_t rc = c7a_ffi_plan_check_cg_out(reuse_slots[j]->dtype, reuse_slots[j]->numel,
                                               (int64_t)reuse_slots[j]->nbytes, pl->cg_out_dtype[j],
                                               pl->cg_out_numel[j], (int64_t)pl->cg_out_nbytes[j]);
        if (rc == -1) return ffi_fail(RT_FFI_E_DTYPE, "ERR_INVALID_ARG reuse output %d dtype mismatch", (int)j);
        if (rc != 0) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG reuse output %d size mismatch", (int)j);
    }
    return RT_FFI_OK;
}

/* Enters runtime, checks poison, resolves plan_id, and validates n_in and max_out. */
static inline int32_t ffi_plan_enter_checked(RtFfiState *handle, int32_t plan_id, int32_t n_in, int32_t max_out,
                                             int32_t *out_n, RtState **out_st, RtCompiledPlan **out_pl) {
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    *out_n = 0;
    rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    RtCompiledPlan *pl = rt_plan_lookup(st, (int)plan_id);
    if (!pl) return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG unknown plan_id"));
    if (n_in != pl->n_inputs) {
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG plan expects %d inputs, got %d",
                                  pl->n_inputs, (int)n_in));
    }
    if (pl->n_outputs > max_out) {
        *out_n = pl->n_outputs;
        return ffi_leave(ffi_fail(RT_FFI_E_OVERFLOW, "ERR_TOO_LARGE plan has %d outputs, max_out is %d",
                                  pl->n_outputs, (int)max_out));
    }
    *out_st = st;
    *out_pl = pl;
    return RT_FFI_OK;
}

/* Zero-ASCII CUDA Graph replay fast path. Returns 1 on handled (with *rc_out set), 0 to fall back to cold path. */
static int ffi_plan_try_cg_replay(RtState *st, RtCompiledPlan *pl, RtSlot **in_slots, int32_t n_in,
                                  int64_t *out_handles, RtSlot **reuse_slots, int32_t *out_n, uint32_t flags,
                                  bool skip_async_mark, int32_t *rc_out) {
    ht_dense_invalidate(st);
    bool cg_alias = st->is_cuda && st->cu.loaded && !st->cu.is_capturing && pl->cgraph_enable &&
                    rt_plan_input_aliases_update(st, pl, in_slots, (int)n_in);
    if (cg_alias && !rt_plan_cg_destroy(st, pl)) {
        *rc_out = ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED join before aliased plan teardown failed");
        return 1;
    }
    bool cg_dirty_zo = rt_plan_has_dirty_zero_once(pl);
    if (cg_dirty_zo && !st->cu.is_capturing && pl->cg_captured && !rt_plan_cg_destroy(st, pl)) {
        *rc_out = ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED join before dirty ZERO_ONCE reset failed");
        return 1;
    }
    bool cg_elig = st->is_cuda && st->cu.loaded && !st->cu.is_capturing && pl->cgraph_enable &&
                   st->plan_cgraph_mode >= 0 && !cg_alias && !cg_dirty_zo;
    bool cg_sig = cg_elig && rt_plan_cg_sig_match(st, pl, in_slots, (int)n_in);
    bool cg_bind_cap = cg_elig && rt_plan_cg_bind_moves(st, pl, in_slots, (int)n_in) && cg_sig;
    if (!(cg_elig && !pl->cg_disabled && cg_sig && pl->cg_captured &&
          rt_plan_ref_handles_live(st, pl) &&
          rt_plan_cg_bind_gate(st, pl, in_slots, (int)n_in, &cg_bind_cap))) return 0;
    RtPlanOptimTxn optim_txn = {0};
    { char oec[64] = {0}, oeb[256] = {0}; int orc = rt_plan_optim_rounds_prepare(st, pl, &optim_txn, oec, oeb, sizeof(oeb));
      if (orc == 0) { *rc_out = ffi_fail(RT_FFI_E_INVAL, "%s %s", oec[0] ? oec : "ERR_INVALID_ARG", oeb); return 1; }
      if (orc < 0) return 0; }
    bool reuse = (flags & RT_FFI_PLAN_REUSE_OUTS) != 0u;
    bool do_async = (flags & RT_FFI_PLAN_ASYNC) != 0u && ffi_plan_async_allowed(st);
    RtFfiScratch *fs = ffi_ensure_scratch(st);
    if (!fs) {
        *rc_out = ffi_fail(RT_FFI_E_OOM, "ERR_OOM failed to allocate FFI scratch");
        return 1;
    }
    CUdeviceptr *patch_dst = fs->cg_patch_dst;
    CUdeviceptr *copy_dst = fs->cg_copy_dst;
    uint64_t *alloc_hs = fs->cg_alloc_hs;
    int n_alloced = 0;
    char errbuf[256] = {0};
    if (reuse) {
        int32_t crc = ffi_plan_check_cg_reuse_slots(pl, reuse_slots, (int32_t)pl->cg_n_out);
        if (crc != RT_FFI_OK) {
            *rc_out = crc;
            return 1;
        }
        ffi_plan_cg_build_reuse_dsts(st, pl, in_slots, n_in, reuse_slots, patch_dst, copy_dst);
    } else {
        for (int j = 0; j < pl->cg_n_out; ++j) {
            if (rt_alloc_slot(st, pl->cg_out_dtype[j], pl->cg_out_numel[j], &alloc_hs[j], errbuf, sizeof(errbuf)) < 0) {
                for (int k = 0; k < n_alloced; ++k) rt_free_slot_idx(st, rt_handle_slot(alloc_hs[k]));
                *rc_out = ffi_fail(RT_FFI_E_OOM, "ERR_OOM %s", errbuf[0] ? errbuf : "plan output allocation failed");
                return 1;
            }
            n_alloced = j + 1;
            copy_dst[j] = st->slots[rt_handle_slot(alloc_hs[j])].dev_ptr;
            patch_dst[j] = copy_dst[j];
        }
    }
    bool launched = false;
    if (!rt_plan_cg_stage_io(st, pl, in_slots, patch_dst)) goto cg_fail;
    launched = true;
    if (st->cu.cuGraphLaunch(pl->cg_exec, st->cu.stream) != CUDA_SUCCESS) goto cg_fail;
    rt_plan_optim_rounds_apply(&optim_txn);
    if (!rt_plan_cg_copy_outputs_to(st, pl, copy_dst)) goto cg_fail;
    if (do_async) {
        if (!skip_async_mark) rt_plan_async_mark(st, pl);
    } else if (rt_cuda_sync(st) != CUDA_SUCCESS) {
        goto cg_fail;
    } else if (pl->cg_async_pending && pl->cg_async_stream == st->cu.stream) {
        pl->cg_async_pending = false;
        pl->cg_async_stream = NULL;
        pl->cg_async_ev_recorded = false;
        pl->cg_async_epoch = 0;
    }
    pl->cg_replays++;
    rt_plan_cg_track_ptrs(pl, in_slots, (int)n_in);
    *out_n = pl->cg_n_out;
    if (!reuse) {
        for (int j = 0; j < pl->cg_n_out; ++j) out_handles[j] = (int64_t)alloc_hs[j];
    }
    *rc_out = RT_FFI_OK;
    return 1;
cg_fail:
    {
        bool sync_ok = (rt_cuda_sync(st) == CUDA_SUCCESS) && !st->poisoned;
        if (sync_ok) {
            for (int k = 0; k < n_alloced; ++k) rt_free_slot_idx(st, rt_handle_slot(alloc_hs[k]));
        } else {
            st->poisoned = true;
        }
    }
    rt_plan_cg_destroy(st, pl);
    pl->cg_disabled = true;
    rt_plan_scratch_mark_dirty(pl);
    if (st->poisoned || (launched && pl->cg_mutates_ext)) {
        st->poisoned = true;
        *rc_out = ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED CUDA Graph replay failed");
        return 1;
    }
    return 0;
}

/* Cold / first-capture / CPU eager plan run; copies into reuse_slots and frees temporaries if REUSE_OUTS. */
static int32_t ffi_plan_run_cold_locked(RtState *st, RtCompiledPlan *pl, const int64_t *in_handles, int32_t n_in,
                                        int64_t *out_handles, RtSlot **reuse_slots, int32_t max_out, int32_t *out_n,
                                        uint32_t flags) {
    if (!(flags & RT_FFI_PLAN_REUSE_OUTS)) {
        return ffi_plan_dispatch(st, pl, in_handles, n_in, NULL, 0, out_handles, max_out, out_n);
    }
    int32_t nout = 0;
    int32_t rc = ffi_plan_dispatch(st, pl, in_handles, n_in, NULL, 0, NULL, max_out, &nout);
    if (rc != RT_FFI_OK) return rc;
    const uint64_t *tmp_hs = ((const RtPlanScratch *)st->plan_scratch)->run_out_hs;
    int32_t copy_rc = RT_FFI_OK;
    for (int32_t j = 0; j < nout; ++j) {
        RtSlot *src = rt_lookup_handle(st, tmp_hs[j]);
        if (!src || src->dtype != reuse_slots[j]->dtype) {
            copy_rc = ffi_fail(RT_FFI_E_DTYPE, "ERR_INVALID_ARG reuse output %d dtype mismatch", (int)j);
            break;
        }
        if (src->numel != reuse_slots[j]->numel || src->nbytes != reuse_slots[j]->nbytes) {
            copy_rc = ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG reuse output %d size mismatch", (int)j);
            break;
        }
    }
    if (copy_rc == RT_FFI_OK) ht_dense_invalidate(st);
    bool queued_async_dtod = false;
    for (int32_t j = 0; copy_rc == RT_FFI_OK && j < nout; ++j) {
        RtSlot *src = rt_lookup_handle(st, tmp_hs[j]);
        if (src->nbytes == 0) continue;
        if (st->is_cuda) {
            CUresult cu_rc = st->cu.cuMemcpyDtoDAsync_v2
                                 ? st->cu.cuMemcpyDtoDAsync_v2(reuse_slots[j]->dev_ptr, src->dev_ptr, src->nbytes,
                                                               st->cu.stream)
                                 : st->cu.cuMemcpyDtoD_v2(reuse_slots[j]->dev_ptr, src->dev_ptr, src->nbytes);
            if (cu_rc != CUDA_SUCCESS) {
                copy_rc = ffi_fail(RT_FFI_E_CUDA, "ERR_CUDA DtoD copy into reuse output failed");
            } else if (st->cu.cuMemcpyDtoDAsync_v2) {
                queued_async_dtod = true;
            }
        } else {
            copy_rc = ffi_write_slot_locked(st, reuse_slots[j], src->host_ptr, src->nbytes);
        }
    }
    /* After a failure, still drain any earlier async DtoD before releasing tmp_hs back to the device pool. */
    if (st->is_cuda && !st->cu.is_capturing && (copy_rc == RT_FFI_OK || queued_async_dtod)) {
        bool synced = rt_cuda_sync(st) == CUDA_SUCCESS;
        if (!synced && copy_rc == RT_FFI_OK) {
            copy_rc = ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED sync after reuse output copy failed");
        }
    }
    for (int32_t j = 0; j < nout; ++j) {
        if (rt_lookup_handle(st, tmp_hs[j])) rt_free_slot_idx(st, rt_handle_slot(tmp_hs[j]));
    }
    if (copy_rc == RT_FFI_OK) *out_n = nout;
    return copy_rc;
}

/* Executes one step of compiled plan pl with pre-validated in_slots / reuse_slots under g_ffi_mu. */
static int32_t ffi_plan_run_resolved_locked(RtState *st, RtCompiledPlan *pl, const int64_t *in_handles,
                                            RtSlot **in_slots, int32_t n_in, int64_t *out_handles,
                                            RtSlot **reuse_slots, int32_t max_out, int32_t *out_n, uint32_t flags,
                                            bool skip_async_mark) {
    if ((flags & RT_FFI_PLAN_CG_PATCH) != 0u && (!pl->cgraph_enable || !pl->cg_patch_enable) &&
        st->plan_cgraph_mode >= 0 && st->is_cuda && st->cu.loaded && !st->cu.is_capturing) {
        const char *cg_env = getenv("ALIEN_ML_PLAN_CGRAPH");
        bool cg_env_off = (st->plan_cgraph_mode == 0 && cg_env != NULL && strcmp(cg_env, "0") == 0);
        if (!cg_env_off && rt_cgraph_plan_supported(st) && rt_plan_is_cgraph_safe(pl)) {
            if (!pl->cgraph_enable) {
                pl->cgraph_enable = true;
                pl->cg_bind_enable = true;
                pl->cg_bcopy_enable = true;
            }
            if (!pl->cg_patch_enable && !pl->has_adamw_multi_in_ref) {
                const char *ren = getenv("ALIEN_ML_PLAN_CG_PATCH_RELEASE");
                pl->cg_patch_enable = true;
                pl->cg_patch_release = !(ren != NULL && strcmp(ren, "0") == 0);
                if (pl->cg_captured && !pl->cg_patch && !rt_plan_cg_destroy(st, pl)) {
                    return ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED destroy prior graph for CG_PATCH failed");
                }
            }
        }
    }
    if (pl->cg_async_pending && pl->cg_async_stream != st->cu.stream && !rt_plan_async_join(st, pl)) {
        return ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED join of plan async replay failed");
    }
    if (st->is_cuda || pl->cg_captured) {
        int32_t cg_rc = RT_FFI_OK;
        if (ffi_plan_try_cg_replay(st, pl, in_slots, n_in, out_handles, reuse_slots, out_n, flags,
                                   skip_async_mark, &cg_rc)) {
            return cg_rc;
        }
    } else {
        ht_dense_invalidate(st);
    }
    return ffi_plan_run_cold_locked(st, pl, in_handles, n_in, out_handles, reuse_slots, max_out, out_n, flags);
}

/* Validates and resolves all inputs, mmap constraints, REUSE_OUTS handles/shapes, and output buffer caps
 * once before enqueueing any async H2D uploads or executing any plan ops (M3). Host pointer tables may be NULL. */
static int32_t ffi_plan_sync_io_prevalidate_locked(RtState *st, RtCompiledPlan *pl, const int64_t *in_handles,
                                                   const void *const *in_host_ptrs, const uint64_t *in_nbytes,
                                                   int32_t n_in, const int64_t *out_handles,
                                                   void *const *out_host_ptrs, const uint64_t *out_caps,
                                                   uint32_t flags, RtSlot **in_slots, RtSlot **reuse_slots) {
    if (!in_host_ptrs) {
        int32_t rc = ffi_plan_slots(st, FFI_INPUT, n_in, in_handles, in_slots);
        if (rc != RT_FFI_OK) return rc;
    } else for (int32_t i = 0; i < n_in; ++i) {
        bool upload = in_host_ptrs[i] != NULL;
        if (in_handles[i] <= 0 || (!upload && !(in_slots[i] = rt_lookup_handle(st, (uint64_t)in_handles[i])))) {
            return ffi_fail(RT_FFI_E_STALE, "ERR_STALE_HANDLE invalid PLAN_RUN input handle at index %d", (int)i);
        }
        if (upload) {
            int32_t vrc = ffi_write_validate_locked(st, (uint64_t)in_handles[i], in_host_ptrs[i], in_nbytes[i],
                                                    &in_slots[i]);
            if (vrc != RT_FFI_OK) return vrc;
        }
    }
    if (!ffi_plan_check_mmap_handles(st, pl, in_handles, n_in)) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG %s", RT_MMAP_OP_ERR);
    }
    bool reuse = (flags & RT_FFI_PLAN_REUSE_OUTS) != 0u;
    bool cg_sized = pl->cg_captured && pl->cg_n_out == pl->n_outputs;
    if (reuse) {
        int32_t vrc = ffi_plan_validate_reuse_outs(st, pl->n_outputs, out_handles, reuse_slots);
        if (vrc == RT_FFI_OK && cg_sized) vrc = ffi_plan_check_cg_reuse_slots(pl, reuse_slots, pl->n_outputs);
        if (vrc != RT_FFI_OK) return vrc;
    }
    if (out_host_ptrs != NULL) {
        for (int32_t j = 0; j < pl->n_outputs; ++j) {
            if (out_host_ptrs[j] == NULL) continue;
            if (st->is_cuda && st->cu.is_capturing) {
                return ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_CAPTURE %s", RT_CGRAPH_NO_DOWNLOAD);
            }
            size_t nbytes = 0; /* stays 0 while the output size is unknown: the download checks it after the run */
            if (reuse) nbytes = reuse_slots[j]->nbytes;
            else if (cg_sized) nbytes = pl->cg_out_nbytes[j];
            if ((uint64_t)nbytes > out_caps[j]) {
                return ffi_fail(RT_FFI_E_OVERFLOW, "ERR_TOO_LARGE output %d of %zu bytes exceeds cap", (int)j, nbytes);
            }
        }
    }
    return RT_FFI_OK;
}

/* Executes one step of compiled plan pl under g_ffi_mu. */
static int32_t ffi_plan_run_one_locked(RtState *st, RtCompiledPlan *pl, const int64_t *in_handles, int32_t n_in,
                                       int64_t *out_handles, int32_t max_out, int32_t *out_n, uint32_t flags) {
    RtFfiScratch *fs = ffi_ensure_scratch(st);
    if (!fs) return ffi_fail(RT_FFI_E_OOM, "ERR_OOM failed to allocate FFI scratch");
    RtSlot **in_slots = fs->one_in_slots;
    RtSlot **reuse_slots = fs->one_reuse_slots;
    int32_t rc = ffi_plan_sync_io_prevalidate_locked(st, pl, in_handles, NULL, NULL, n_in, out_handles, NULL, NULL,
                                                     flags, in_slots, reuse_slots);
    if (rc != RT_FFI_OK) return rc;
    return ffi_plan_run_resolved_locked(st, pl, in_handles, in_slots, n_in, out_handles, reuse_slots,
                                        max_out, out_n, flags, false);
}

RT_FFI_API int32_t alien_ml_ffi_plan_run_handles(RtFfiState *handle, int32_t plan_id, const int64_t *in_handles,
                                                 int32_t n_in, int64_t *out_handles, int32_t max_out, int32_t *out_n,
                                                 uint32_t flags) {
    int64_t pm = (in_handles != NULL) | ((out_handles != NULL) << 2) | ((out_n != NULL) << 3);
    if (c7a_ffi_validate_args(1, plan_id, 0, n_in, max_out, 0, flags, pm) != 0) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG bad plan_run_handles arguments");
    }
    RtState *st = NULL;
    RtCompiledPlan *pl = NULL;
    int32_t rc = ffi_plan_enter_checked(handle, plan_id, n_in, max_out, out_n, &st, &pl);
    if (rc != RT_FFI_OK) return rc;
    return ffi_leave(ffi_plan_run_one_locked(st, pl, in_handles, n_in, out_handles, max_out, out_n, flags));
}

/* Drains async CUDA work (in caller-specific join/sync order), frees owned outputs on error, and leaves. */
static int32_t ffi_plan_err_leave(RtState *st, bool caller_reuse, bool sync_first, int64_t *out_handles,
                                  int32_t owned_n, int32_t *out_n, int32_t rc, const char *sync_msg) {
    bool sync_ok = true;
    if (st->is_cuda && st->cu.loaded && !st->cu.is_capturing) {
        sync_ok = (sync_first ? ((rt_cuda_sync(st) == CUDA_SUCCESS) && rt_plan_join_async_all(st))
                              : (rt_plan_join_async_all(st) && (rt_cuda_sync(st) == CUDA_SUCCESS))) &&
                  !st->poisoned;
        if (!sync_ok) st->poisoned = true;
    }
    if (!caller_reuse && owned_n > 0) {
        for (int32_t j = 0; j < owned_n; ++j) {
            if (sync_ok && !st->poisoned && out_handles[j] > 0 && rt_lookup_handle(st, (uint64_t)out_handles[j])) {
                rt_free_slot_idx(st, rt_handle_slot((uint64_t)out_handles[j]));
            }
            out_handles[j] = 0;
        }
    }
    if (st->poisoned && rc != RT_FFI_E_POISONED) rc = ffi_fail(RT_FFI_E_POISONED, "%s", sync_msg);
    *out_n = 0;
    return ffi_leave(rc);
}

RT_FFI_API int32_t alien_ml_ffi_plan_run_repeat(RtFfiState *handle, int32_t plan_id, int32_t n_steps,
                                                const int64_t *in_handles_table, int32_t n_in, int32_t per_step_inputs,
                                                int64_t *out_handles, int32_t max_out, int32_t *out_n, uint32_t flags) {
    int64_t pm = (in_handles_table != NULL) | ((out_handles != NULL) << 2) | ((out_n != NULL) << 3);
    if (c7a_ffi_validate_args(2, plan_id, n_steps, n_in, max_out, per_step_inputs, flags, pm) != 0) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG bad plan_run_repeat arguments");
    }
    RtState *st = NULL;
    RtCompiledPlan *pl = NULL;
    int32_t rc = ffi_plan_enter_checked(handle, plan_id, n_in, max_out, out_n, &st, &pl);
    if (rc != RT_FFI_OK) return rc;
    bool caller_reuse = (flags & RT_FFI_PLAN_REUSE_OUTS) != 0u;
    int32_t owned_n = 0;
    uint32_t step_flags = flags | RT_FFI_PLAN_ASYNC;
    for (int32_t step = 0; step < n_steps; ++step) {
        const int64_t *step_ins =
            (n_in > 0) ? (per_step_inputs ? &in_handles_table[(size_t)step * (size_t)n_in] : in_handles_table) : NULL;
        uint32_t cur_flags = (step == 0) ? step_flags : (step_flags | RT_FFI_PLAN_REUSE_OUTS);
        rc = ffi_plan_run_one_locked(st, pl, step_ins, n_in, out_handles, max_out, out_n, cur_flags);
        if (rc != RT_FFI_OK) {
            return ffi_plan_err_leave(st, caller_reuse, false, out_handles, owned_n, out_n, rc,
                                      "ERR_SESSION_POISONED sync in plan_run_repeat failed");
        }
        if (step == 0 && !caller_reuse) owned_n = *out_n;
    }
    if (st->is_cuda && st->cu.loaded && !st->cu.is_capturing &&
        ((flags & RT_FFI_PLAN_ASYNC) == 0u || !ffi_plan_async_allowed(st))) {
        if (!rt_plan_join_async_all(st) || rt_cuda_sync(st) != CUDA_SUCCESS) {
            st->poisoned = true;
            if (!caller_reuse && owned_n > 0) {
                for (int32_t j = 0; j < owned_n; ++j) out_handles[j] = 0;
            }
            *out_n = 0;
            return ffi_leave(ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED final sync in plan_run_repeat failed"));
        }
    }
    return ffi_leave(RT_FFI_OK);
}

RT_FFI_API int32_t alien_ml_ffi_pinned_alloc(RtFfiState *handle, uint64_t nbytes, void **out_ptr) {
    if (out_ptr == NULL || nbytes == 0 || nbytes > (UINT64_C(1) << 40)) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG bad pinned_alloc size or out_ptr");
    }
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    *out_ptr = NULL;
    rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    if (g_ffi_pinned_len >= ((size_t)1u << 30)) {
        return ffi_leave(ffi_fail(RT_FFI_E_OOM, "ERR_OOM pinned table entry limit reached"));
    }
    if (g_ffi_pinned_len == g_ffi_pinned_cap) {
        size_t ncap = g_ffi_pinned_cap ? g_ffi_pinned_cap * 2u : 16u;
        if (ncap > ((size_t)1u << 30)) ncap = ((size_t)1u << 30);
        FfiPinnedEntry *nb = (FfiPinnedEntry *)realloc(g_ffi_pinned, ncap * sizeof(*nb));
        if (!nb) return ffi_leave(ffi_fail(RT_FFI_E_OOM, "ERR_OOM pinned table allocation failed"));
        g_ffi_pinned = nb;
        g_ffi_pinned_cap = ncap;
    }
    void *ptr = NULL;
    bool is_cu_host = false;
    if (st->is_cuda) {
        int cap_st = rt_cuda_capture_state(st);
        if (cap_st > 0) {
            return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_CAPTURE pinned_alloc not allowed during capture"));
        }
        if (cap_st < 0) {
            st->poisoned = true;
            return ffi_leave(ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED cuStreamIsCapturing failed"));
        }
        if (!st->cu.loaded || st->cu.dl_handle == NULL) {
            return ffi_leave(ffi_fail(RT_FFI_E_CUDA, "ERR_CUDA driver unavailable for cuMemHostAlloc"));
        }
        CUresult (*fn_alloc)(void **, size_t, unsigned int) = NULL;
        rt_cuda_load_opt_sym(st->cu.dl_handle, "cuMemHostAlloc", &fn_alloc);
        if (fn_alloc == NULL) {
            return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_UNSUPPORTED cuMemHostAlloc unavailable"));
        }
        if (fn_alloc(&ptr, (size_t)nbytes, 1u) != CUDA_SUCCESS || ptr == NULL) {
            return ffi_leave(ffi_fail(RT_FFI_E_OOM, "ERR_OOM cuMemHostAlloc failed"));
        }
        is_cu_host = true;
    } else {
        if (posix_memalign(&ptr, 64u, (size_t)nbytes) != 0 || ptr == NULL) {
            return ffi_leave(ffi_fail(RT_FFI_E_OOM, "ERR_OOM pinned host buffer allocation failed"));
        }
    }
    g_ffi_pinned[g_ffi_pinned_len++] = (FfiPinnedEntry){ptr, g_ffi_active_slot->session_id, is_cu_host, false};
    *out_ptr = ptr;
    return ffi_leave(RT_FFI_OK);
}

RT_FFI_API int32_t alien_ml_ffi_pinned_free(RtFfiState *handle, void *ptr) {
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    if (ptr == NULL) return ffi_leave(RT_FFI_OK);
    uint64_t sid = g_ffi_active_slot->session_id;
    int64_t idx = c7a_ffi_pinned_find((const uint8_t *)g_ffi_pinned,
                                      (int64_t)(g_ffi_pinned_len * sizeof(FfiPinnedEntry)), (int64_t)g_ffi_pinned_len,
                                      (int64_t)(uintptr_t)ptr, (int64_t)sid);
    if (idx < 0) return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG unknown or already-freed pinned pointer"));
    bool is_cu_host = g_ffi_pinned[idx].is_cu_host;
    bool orphaned = g_ffi_pinned[idx].orphaned;
    if (is_cu_host) {
        if (st->poisoned) {
            return ffi_leave(ffi_fail(RT_FFI_E_POISONED,
                                      "ERR_SESSION_POISONED pinned_free refused on poisoned session"));
        }
        if (st->is_cuda && st->cu.loaded) {
            int cap_st = rt_cuda_capture_state(st);
            if (cap_st > 0) {
                return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_CAPTURE pinned_free not allowed during capture"));
            }
            if (cap_st < 0) {
                st->poisoned = true;
                return ffi_leave(ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED cuStreamIsCapturing failed"));
            }
            if (!rt_cuda_drain_async_dma(st)) {
                return ffi_leave(ffi_fail(st->poisoned ? RT_FFI_E_POISONED : RT_FFI_E_UNSUPPORTED,
                                          "%s failed to drain pending async DMA before pinned_free",
                                          st->poisoned ? "ERR_SESSION_POISONED" : "ERR_CAPTURE"));
            }
            if (!rt_plan_join_async_all(st) || rt_cuda_sync(st) != CUDA_SUCCESS) {
                st->poisoned = true;
                return ffi_leave(ffi_fail(RT_FFI_E_POISONED,
                                          "ERR_SESSION_POISONED CUDA sync failed before pinned_free"));
            }
            int32_t peer_rc = RT_FFI_E_POISONED;
            const char *peer_msg = "ERR_SESSION_POISONED peer async DMA drain failed before pinned_free";
            if (!ffi_drain_peer_sessions_for_pinned(st, sid, &peer_rc, &peer_msg)) {
                return ffi_leave(ffi_fail(peer_rc, "%s", peer_msg));
            }
        }
        if (orphaned) {
            (void)rt_cublas_defer_stuck_handle(ptr);
        } else {
            CUresult (*fn_free)(void *) = NULL;
            if (st->is_cuda && st->cu.loaded && st->cu.dl_handle != NULL) {
                rt_cuda_load_opt_sym(st->cu.dl_handle, "cuMemFreeHost", &fn_free);
            }
            if (fn_free == NULL || fn_free(ptr) != CUDA_SUCCESS) {
                return ffi_leave(ffi_fail(RT_FFI_E_CUDA, "ERR_CUDA cuMemFreeHost failed"));
            }
        }
    } else {
        free(ptr);
    }
    g_ffi_pinned[idx] = g_ffi_pinned[--g_ffi_pinned_len];
    if (g_ffi_pinned_len == 0) {
        free(g_ffi_pinned);
        g_ffi_pinned = NULL;
        g_ffi_pinned_cap = 0;
    }
    return ffi_leave(RT_FFI_OK);
}

/* Async H2D / CPU upload of pre-validated inputs for alien_ml_ffi_plan_sync_io (caller holds g_ffi_mu). */
static int32_t ffi_sync_io_h2d_locked(RtState *st, RtSlot *const *in_slots, const void *const *in_host_ptrs,
                                      const uint64_t *in_nbytes, int32_t n_in) {
    if (in_host_ptrs == NULL || n_in == 0) return RT_FFI_OK;
    bool cuda_async = st->is_cuda && !st->cu.is_capturing && st->cu.cuMemcpyHtoDAsync_v2 != NULL;
    if (cuda_async) ht_dense_invalidate(st);
    for (int32_t i = 0; i < n_in; ++i) {
        if (in_host_ptrs[i] == NULL || in_nbytes[i] == 0) continue;
        if (cuda_async && in_slots[i]->is_cuda) {
            if (st->cu.cuMemcpyHtoDAsync_v2(in_slots[i]->dev_ptr, in_host_ptrs[i], (size_t)in_nbytes[i],
                                            st->cu.stream) != CUDA_SUCCESS) {
                return ffi_fail(RT_FFI_E_CUDA, "ERR_CUDA cuMemcpyHtoDAsync_v2 failed at input %d", (int)i);
            }
            st->cu.async_dma_pending = true;
            st->cu.async_dma_stream = st->cu.stream;
        } else {
            int32_t wrc = ffi_write_slot_locked(st, in_slots[i], in_host_ptrs[i], in_nbytes[i]);
            if (wrc != RT_FFI_OK) return wrc;
        }
    }
    return RT_FFI_OK;
}

/* Async D2H / CPU download of outputs for alien_ml_ffi_plan_sync_io (caller holds g_ffi_mu). */
static int32_t ffi_sync_io_d2h_locked(RtState *st, const int64_t *out_handles, RtSlot *const *reuse_slots,
                                      void *const *out_host_ptrs, const uint64_t *out_caps, uint64_t *out_nbytes,
                                      int32_t n_out, bool *queued_async_out) {
    if (queued_async_out) *queued_async_out = false;
    RtSlot *const *slots = reuse_slots;
    if (!slots) {
        RtFfiScratch *fs = ffi_ensure_scratch(st);
        if (!fs) return ffi_fail(RT_FFI_E_OOM, "ERR_OOM failed to allocate FFI scratch");
        int32_t rc = ffi_plan_slots(st, FFI_FRESH, n_out, out_handles, fs->d2h_slots);
        if (rc != RT_FFI_OK) return rc;
        slots = fs->d2h_slots;
    }
    for (int32_t j = 0; j < n_out; ++j) {
        if (out_nbytes != NULL) out_nbytes[j] = (uint64_t)slots[j]->nbytes;
        if (out_host_ptrs != NULL && out_host_ptrs[j] != NULL && (uint64_t)slots[j]->nbytes > out_caps[j]) {
            return ffi_fail(RT_FFI_E_OVERFLOW, "ERR_TOO_LARGE output %d of %zu bytes exceeds cap", (int)j,
                            slots[j]->nbytes);
        }
    }
    if (out_host_ptrs == NULL) return RT_FFI_OK;
    for (int32_t j = 0; j < n_out; ++j) {
        if (out_host_ptrs[j] == NULL || slots[j]->nbytes == 0) continue;
        if (slots[j]->is_cuda) {
            if (st->cu.is_capturing) {
                return ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_CAPTURE %s", RT_CGRAPH_NO_DOWNLOAD);
            }
            CUresult cu_rc =
                st->cu.cuMemcpyDtoHAsync_v2 != NULL
                    ? st->cu.cuMemcpyDtoHAsync_v2(out_host_ptrs[j], slots[j]->dev_ptr, slots[j]->nbytes, st->cu.stream)
                    : st->cu.cuMemcpyDtoH_v2(out_host_ptrs[j], slots[j]->dev_ptr, slots[j]->nbytes);
            if (cu_rc != CUDA_SUCCESS) {
                return ffi_fail(RT_FFI_E_CUDA, "ERR_CUDA cuMemcpyDtoHAsync_v2 failed at output %d", (int)j);
            }
            if (st->cu.cuMemcpyDtoHAsync_v2 != NULL) {
                st->cu.async_dma_pending = true;
                st->cu.async_dma_stream = st->cu.stream;
                if (queued_async_out) *queued_async_out = true;
            }
        } else {
            int32_t crc = ffi_copy_out(st, slots[j], out_host_ptrs[j], slots[j]->nbytes);
            if (crc != RT_FFI_OK) return crc;
        }
    }
    return RT_FFI_OK;
}

RT_FFI_API int32_t alien_ml_ffi_plan_sync_io(RtFfiState *handle, int32_t plan_id, const int64_t *in_handles,
                                             const void *const *in_host_ptrs, const uint64_t *in_nbytes, int32_t n_in,
                                             int64_t *out_handles, void *const *out_host_ptrs, const uint64_t *out_caps,
                                             uint64_t *out_nbytes, int32_t max_out, int32_t *out_n, uint32_t flags) {
    int64_t pm = (in_handles != NULL) | ((in_host_ptrs != NULL) << 1) | ((out_handles != NULL) << 2) |
                 ((out_n != NULL) << 3) | ((in_nbytes != NULL) << 4) | ((out_host_ptrs != NULL) << 5) |
                 ((out_caps != NULL) << 6);
    if (c7a_ffi_validate_args(3, plan_id, 0, n_in, max_out, 0, flags, pm) != 0) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG bad plan_sync_io arguments");
    }
    RtState *st = NULL;
    RtCompiledPlan *pl = NULL;
    int32_t rc = ffi_plan_enter_checked(handle, plan_id, n_in, max_out, out_n, &st, &pl);
    if (rc != RT_FFI_OK) return rc;
    RtFfiScratch *fs = ffi_ensure_scratch(st);
    if (!fs) return ffi_leave(ffi_fail(RT_FFI_E_OOM, "ERR_OOM failed to allocate FFI scratch"));
    RtSlot **in_slots = fs->sync_in_slots;
    RtSlot **reuse_slots = fs->sync_reuse_slots;
    rc = ffi_plan_sync_io_prevalidate_locked(st, pl, in_handles, in_host_ptrs, in_nbytes, n_in, out_handles,
                                             out_host_ptrs, out_caps, flags, in_slots, reuse_slots);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    bool caller_reuse = (flags & RT_FFI_PLAN_REUSE_OUTS) != 0u;
    bool sync_after = (flags & RT_FFI_PLAN_ASYNC) == 0u;
    bool has_cuda_h2d = false;
    if (in_host_ptrs != NULL && st->is_cuda) {
        for (int32_t i = 0; i < n_in; ++i) {
            if (in_host_ptrs[i] != NULL && in_nbytes[i] > 0 && in_slots[i]->is_cuda) {
                has_cuda_h2d = true;
                break;
            }
        }
    }
    if (has_cuda_h2d && !ffi_join_async_if_pending(st)) {
        return ffi_leave(ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED async plan join failed before sync_io h2d"));
    }
    rc = ffi_sync_io_h2d_locked(st, in_slots, in_host_ptrs, in_nbytes, n_in);
    if (rc != RT_FFI_OK) goto sync_err;
    rc = ffi_plan_run_resolved_locked(st, pl, in_handles, in_slots, n_in, out_handles, reuse_slots, max_out, out_n,
                                      flags | RT_FFI_PLAN_ASYNC, sync_after);
    if (rc != RT_FFI_OK) goto sync_err;
    bool queued_async_d2h = false;
    rc = ffi_sync_io_d2h_locked(st, out_handles, caller_reuse ? reuse_slots : NULL, out_host_ptrs, out_caps,
                                out_nbytes, *out_n, &queued_async_d2h);
    if (rc != RT_FFI_OK) goto sync_err;
    if (st->is_cuda && st->cu.loaded && !st->cu.is_capturing) {
        if (!sync_after && ffi_plan_async_allowed(st)) {
            /* Track queued async D2H under pl's async marker so ffi_free / pinned_free / rpc join it. */
            if (queued_async_d2h) rt_plan_async_mark(st, pl);
        } else if (rt_cuda_sync(st) != CUDA_SUCCESS || !rt_plan_join_async_all(st)) {
            rc = ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED sync in plan_sync_io failed");
            goto sync_err;
        }
    }
    return ffi_leave(RT_FFI_OK);
sync_err:
    return ffi_plan_err_leave(st, caller_reuse, true, out_handles, *out_n, out_n, rc,
                              "ERR_SESSION_POISONED sync in plan_sync_io failed");
}

/* dlclose (or exit): hand SIGBUS back to the handler we replaced, so no handler points into unmapped code,
 * also when a session was left live (a contract violation; its next guarded access would install the guard
 * again). Holding the entry mutex keeps every guarded access out meanwhile. A call still running on another
 * thread, or a fork() child whose SIGBUS state may be half-updated, leaves the handler installed. */
__attribute__((destructor)) static void ffi_library_fini(void) {
    if (g_ffi_fork_state == FFI_FORK_UNUSABLE || g_ffi_fork_state == FFI_FORK_VULKAN) return;
    if (pthread_mutex_trylock(&g_ffi_mu) != 0) return;
    if (g_ffi_fork_state == FFI_FORK_ABANDONED) {
        ffi_fork_drop_inherited();
        g_ffi_fork_state = FFI_FORK_NONE;
    }
    (void)rt_sigbus_fini();
    pthread_mutex_unlock(&g_ffi_mu);
}

#include "alien_ml_dlpack.c"
#include "rt_ffi_shampoo.h"
#include "rt_ffi_quant.h"
#include "rt_ffi_dist.h"
#include "rt_ffi_swish_ln.h"
#include "rt_ffi_sm90a_wgmma.h"
#include "rt_ffi_fp8_lt.h"
