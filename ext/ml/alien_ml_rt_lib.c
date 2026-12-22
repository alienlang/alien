/* In-process shared-library build of the Alien-ML runtime: libalien_ml_rt.so.
 *
 * This file compiles the daemon translation unit itself (alien_ml_rt.c with ALIEN_ML_RT_LIBRARY, which
 * only removes main()), then adds the C ABI declared in rt_ffi_api.h on top of the daemon's own RtState,
 * handle_line dispatcher, BATCH/PLAN executors, rt_op_* kernels and worker pool. No kernel, parser or
 * executor code is duplicated: alien_ml_ffi_rpc answers through the same send_all capture path the SHM ring
 * uses (shm_resp_capture), pointed at the caller's buffer instead of a shared mapping.
 *
 * Build with Vulkan support: make ml-runtime. For a standalone CPU/CUDA build:
 *   ./build/alien-run --lib-dir lib ext/ml/build_rt_lib_leaves.aln --out-dir ext/ml/build
 *   cc -std=c11 -O3 -march=native -ffp-contract=off -fno-fast-math -Wall -Wextra -Werror \
 *      -fPIC -shared -fvisibility=hidden ext/ml/alien_ml_rt_lib.c \
 *      ext/ml/build/rt_dlpack_leaves.o ext/ml/build/rt_dw_stream_leaves.o \
 *      -o ext/ml/build/libalien_ml_rt.so -pthread -ldl -lm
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
#if defined(ALIEN_ML_RT_FFI_SELFTEST) && defined(__GLIBC__) && \
    (__GLIBC__ > 2 || (__GLIBC__ == 2 && __GLIBC_MINOR__ >= 33))
#include <malloc.h>
#define ST_HAS_MALLINFO2 1
#else
#define ST_HAS_MALLINFO2 0
#endif

#include "rt_ffi_api.h"

static void ffi_shampoo_cleanup_session(RtState *st, uint64_t sid, bool cuda_abandoned);
static void ffi_shampoo_fork_reset(void);
static void ffi_swish_ln_cleanup_session(RtState *st, uint64_t sid, bool cuda_abandoned);
static void ffi_swish_ln_fork_reset(void);
static void ffi_wgmma_cleanup_session(RtState *st, uint64_t sid, bool cuda_abandoned);
static void ffi_wgmma_fork_reset(void);
static void ffi_fp8_lt_abandon_session(RtState *st);

_Static_assert(RT_FFI_F32 == DT_F32 && RT_FFI_F64 == DT_F64 && RT_FFI_I32 == DT_I32 && RT_FFI_U32 == DT_U32 &&
                   RT_FFI_I64 == DT_I64 && RT_FFI_U64 == DT_U64 && RT_FFI_BOOL == DT_BOOL &&
                   RT_FFI_F16 == DT_F16 && RT_FFI_BF16 == DT_BF16 && RT_FFI_U8 == DT_U8,
               "RT_FFI dtype codes must match RtDtype");
_Static_assert(sizeof(RtDLTensor) == 48 && sizeof(RtDLManagedTensor) == 64, "legacy DLPack layout");
_Static_assert(sizeof(RtFfiTensorView) == 64, "RtFfiTensorView fits the 64-byte out-parameter cell");
_Static_assert(RT_FFI_MULTI_MAX == RT_PLAN_MAX_IO, "FFI batch and plan handle limits must agree");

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

/* Per-session non-aliasing scratch for multi-tensor and plan FFI entry points
 * (owned by RtState.ffi_scratch; freed in rt_cleanup_all_ex and ffi_fork_drop_abandoned_ctxs). */
typedef struct {
    RtSlot *write_slots[RT_FFI_MULTI_MAX];
    RtSlot *dl_slots[RT_FFI_MULTI_MAX];
    CUdeviceptr cg_patch_dst[RT_PLAN_MAX_IO];
    CUdeviceptr cg_copy_dst[RT_PLAN_MAX_IO];
    uint64_t cg_alloc_hs[RT_PLAN_MAX_IO];
    uint64_t cold_tmp_hs[RT_PLAN_MAX_IO];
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
/* Per-thread last error message. */
static _Thread_local char g_ffi_err[512];
/* True while this thread holds g_ffi_mu: the runtime forks its C11 kernel compiler from inside a call. */
static _Thread_local bool g_ffi_in_call = false;

/* Tracked pinned host allocations (protected by g_ffi_mu; freed on pinned_free or session destroy). */
typedef struct {
    void *ptr;
    uint64_t sid;
    bool is_cu_host;
    bool orphaned;
} FfiPinnedEntry;
static FfiPinnedEntry *g_ffi_pinned = NULL;
static size_t g_ffi_pinned_len = 0;
static size_t g_ffi_pinned_cap = 0;

/* Slow path of ffi_join_async_if_pending: scans plans and joins any pending async CUDA replays. */
static bool ffi_join_async_slow(RtState *st) {
    if (!st->is_cuda || !st->cu.loaded || st->cu.is_capturing) return true;
    bool any_pending = false;
    for (int i = 0; i < RT_MAX_PLANS; ++i) {
        if (st->plans[i] && st->plans[i]->cg_async_pending) {
            any_pending = true;
            break;
        }
    }
    if (!any_pending) {
        st->plan_async_maybe = false;
        return true;
    }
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
    if (!st) return false;
    if (st->plan_async_lost) return true;
    if (!st->plan_async_maybe) return false;
    for (int i = 0; i < RT_MAX_PLANS; ++i) {
        if (st->plans[i] && st->plans[i]->cg_async_pending) return true;
    }
    st->plan_async_maybe = false;
    return false;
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
    if (st != NULL && st->is_cuda && (st->cu.async_dma_pending || ffi_session_has_pending_async_plan(st))) {
        for (size_t i = 0; i < g_ffi_pinned_len; ++i) {
            if (g_ffi_pinned[i].is_cu_host) g_ffi_pinned[i].orphaned = true;
        }
    }
    bool has_cu_host = false;
    for (size_t i = 0; i < g_ffi_pinned_len; ++i) {
        if (g_ffi_pinned[i].sid == sid && g_ffi_pinned[i].is_cu_host && !g_ffi_pinned[i].orphaned) {
            has_cu_host = true;
            break;
        }
    }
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
    size_t keep = 0;
    for (size_t i = 0; i < g_ffi_pinned_len; ++i) {
        if (g_ffi_pinned[i].sid != sid) {
            g_ffi_pinned[keep++] = g_ffi_pinned[i];
            continue;
        }
        if (g_ffi_pinned[i].is_cu_host) {
            if (g_ffi_pinned[i].orphaned) {
                (void)rt_cublas_defer_stuck_handle(g_ffi_pinned[i].ptr);
            } else if (fn_free_host != NULL) {
                (void)fn_free_host(g_ffi_pinned[i].ptr);
            } else if (cap_blocked || dma_unconfirmed || sync_unconfirmed) {
                (void)rt_cublas_defer_stuck_handle(g_ffi_pinned[i].ptr);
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
 * g_ffi_fork_held records whether this thread's prepare took g_ffi_mu. It is thread-local because glibc may
 * run the atfork handlers of fork() calls in different threads concurrently (el9's glibc 2.34 does): with one
 * shared flag, a thread whose try-lock failed cleared the flag of the thread that held the mutex, so the
 * parent never unlocked it (every later call deadlocked) or unlocked it under another thread. A fork() child
 * runs on a copy of the forking thread, so it reads its own prepare's result. A child whose prepare found
 * g_ffi_mu taken cannot tell a call in flight from another thread's overlapping fork(), so both are treated
 * as a call in flight (FFI_FORK_UNUSABLE below). */
static _Thread_local bool g_ffi_fork_held = false;
/* Child state: FFI_FORK_ABANDONED once an inherited live runtime was dropped (its process-wide registry
 * entries are released by the next alien_ml_ffi_create), FFI_FORK_UNUSABLE when another thread held g_ffi_mu
 * at fork() time, inside a call or across its own concurrent fork() (the registries may be half-updated, so
 * no runtime can be created in this child). */
enum { FFI_FORK_NONE = 0, FFI_FORK_ABANDONED = 1, FFI_FORK_UNUSABLE = 2, FFI_FORK_VULKAN = 3 };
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
    g_ffi_in_call = true;
}

/* Clears the in-call mark and releases the entry-point mutex. */
static void ffi_unlock(void) {
    g_ffi_in_call = false;
    pthread_mutex_unlock(&g_ffi_mu);
}

static void ffi_dw_atfork_prepare(void);
static void ffi_dw_atfork_parent(void);
static void ffi_dw_atfork_child(void);

/* pthread_atfork prepare: holds g_ffi_mu across fork() when no call is in flight, so the child's copy is
 * consistent; never blocks (see above), and is a no-op for the runtime's own compiler fork. */
static void ffi_atfork_prepare(void) {
    g_ffi_fork_held = !g_ffi_in_call && pthread_mutex_trylock(&g_ffi_mu) == 0;
    if (g_ffi_fork_held) ffi_dw_atfork_prepare();
}

/* pthread_atfork parent: releases what prepare took. */
static void ffi_atfork_parent(void) {
    if (g_ffi_fork_held) {
        ffi_dw_atfork_parent();
        pthread_mutex_unlock(&g_ffi_mu);
    }
    g_ffi_fork_held = false;
}

/* pthread_atfork child: abandons the inherited runtime (see above). The runtime's own compiler child,
 * forked from inside a call, only execs or _exits and is left untouched. */
static void ffi_atfork_child(void) {
    static const pthread_mutex_t fresh = PTHREAD_MUTEX_INITIALIZER;
    if (g_ffi_in_call) return;
    if (g_ffi_fork_held) {
        ffi_dw_atfork_child();
        g_ffi_fork_held = false;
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
    vsnprintf(g_ffi_err, sizeof(g_ffi_err), fmt, ap);
    va_end(ap);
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
static FfiCtxSlot *ffi_find_slot(RtFfiState *handle) {
    if (handle == NULL || g_ffi_live_count <= 0) return NULL;
    if (g_ffi_ctxs[0].in_use && g_ffi_ctxs[0].handle == handle) return &g_ffi_ctxs[0];
    for (int i = 1; i < RT_FFI_MAX_CONTEXTS; ++i) {
        if (g_ffi_ctxs[i].in_use && g_ffi_ctxs[i].handle == handle) return &g_ffi_ctxs[i];
    }
    return NULL;
}

/* Locks the runtime and checks that handle names a live, open context; returns RT_FFI_OK with the lock
 * held, g_ffi_active_slot/g_wire_st bound, and the session in *out. With cuda, the session's CUDA context
 * is bound on this thread and finished DLPack device buffers go back to the pool; without it the call
 * touches no driver state at all. */
static int32_t ffi_enter_ex(RtFfiState *handle, bool allow_closed, bool cuda, RtState **out) {
    g_ffi_err[0] = '\0';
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
    int32_t rc = cuda ? ffi_bind_cuda(st) : RT_FFI_OK;
    if (rc != RT_FFI_OK && !allow_closed) {
        ffi_unlock();
        return rc;
    }
    g_ffi_bind_failed = rc != RT_FFI_OK;
    g_ffi_active_slot = slot;
    g_wire_st = st;
    g_rt_reg_owner = st;
    g_ffi_err[0] = '\0';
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

/* Maps a daemon error code string to the closest RT_FFI_E_* status (preserving legacy RPC mapping). */
static int32_t ffi_code_status(const char *code) {
    if (strcmp(code, "ERR_SESSION_POISONED") == 0) return RT_FFI_E_POISONED;
    if (strcmp(code, "ERR_STALE_HANDLE") == 0) return RT_FFI_E_STALE;
    if (strcmp(code, "ERR_OOM") == 0) return RT_FFI_E_OOM;
    return RT_FFI_E_RPC;
}

/* Maps direct GPU/CUDA-Graph/EXT_MULTI error codes to specific RT_FFI_E_* statuses. */
static int32_t ffi_gpu_code_status(const char *code) {
    if (strcmp(code, "ERR_SESSION_POISONED") == 0) return RT_FFI_E_POISONED;
    if (strcmp(code, "ERR_STALE_HANDLE") == 0) return RT_FFI_E_STALE;
    if (strcmp(code, "ERR_OOM") == 0) return RT_FFI_E_OOM;
    if (strcmp(code, "ERR_INVALID_ARG") == 0) return RT_FFI_E_INVAL;
    if (strcmp(code, "ERR_UNSUPPORTED") == 0 || strcmp(code, "ERR_CAPTURE") == 0) return RT_FFI_E_UNSUPPORTED;
    if (strcmp(code, "ERR_CUDA") == 0) return RT_FFI_E_CUDA;
    return RT_FFI_E_RPC;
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

/* Parses exactly n bytes of s as a decimal u64 under rt_parse_u64's rules (digits only, any number of
 * leading zeros, no overflow), so a token is accepted here iff handle_line would accept it. */
static bool ffi_parse_u64_n(const char *s, size_t n, uint64_t *out) {
    if (n == 0) return false;
    uint64_t v = 0;
    for (size_t i = 0; i < n; ++i) {
        unsigned int d = (unsigned char)s[i] - (unsigned int)'0';
        if (d > 9 || v > UINT64_MAX / 10u || (v == UINT64_MAX / 10u && d > UINT64_MAX % 10u)) return false;
        v = v * 10u + d;
    }
    *out = v;
    return true;
}

/* Classification of a request line for the SHM transport verbs. */
typedef enum { FFI_NOT_SHM = 0, FFI_SHM_VERB, FFI_SHM_BAD_ID } FfiShmKind;

/* Classifies "V1 <id> SHM_*" (SHM_INIT, SHM_ENTER, SHM_DETACH or any other SHM_* name: transport verbs
 * with no meaning in-process). During a call st->shm_base holds the caller's response buffer, so SHM_ENTER
 * would serve a ring out of it. Tokens split exactly as rt_parse_header3 splits them and the verb is
 * matched before the req_id, so no req_id spelling (for example one zero-padded past 31 digits) gets one
 * through; FFI_SHM_BAD_ID is a req_id handle_line would reject as well. handle_line also refuses every
 * SHM_* verb of an in-process session (RtState.is_inproc), so this early answer is defense in depth. */
static FfiShmKind ffi_shm_verb_kind(const char *line, uint64_t *req_id) {
    const char *p = line;
    const char *tok[3];
    size_t tlen[3];
    for (int i = 0; i < 3; ++i) {
        while (*p == ' ' || *p == '\t') p++;
        if (!*p) return FFI_NOT_SHM;
        tok[i] = p;
        while (*p && *p != ' ' && *p != '\t') p++;
        tlen[i] = (size_t)(p - tok[i]);
    }
    if (tlen[0] != 2 || tok[0][0] != 'V' || tok[0][1] != '1') return FFI_NOT_SHM;
    if (tlen[2] < 4 || memcmp(tok[2], "SHM_", 4) != 0) return FFI_NOT_SHM;
    return ffi_parse_u64_n(tok[1], tlen[1], req_id) ? FFI_SHM_VERB : FFI_SHM_BAD_ID;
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

/* Dispatches one internally formatted request and returns RT_FFI_OK with *payload pointing at the
 * NUL-terminated text after "OK <id>", or the mapped error status with "<code> <msg>" recorded. */
static int32_t ffi_dispatch_internal(RtState *st, char *line, const char **payload) {
    char *resp = g_ffi_active_slot->resp;
    ffi_capture_begin(st, resp, RT_FFI_SCRATCH_BYTES - 1u);
    (void)handle_line(st, -1, line);
    bool overflow = st->shm_resp_overflow;
    size_t n = st->shm_resp_pos;
    ffi_capture_end(st);
    if (overflow) {
        return ffi_fail(RT_FFI_E_OVERFLOW, "ERR_INTERNAL internal response exceeds scratch");
    }
    if (n > 0 && resp[n - 1] == '\n') n--;
    resp[n] = '\0';
    char *r = resp;
    if (strncmp(r, "OK ", 3) == 0) {
        char *p = r + 3;
        while (*p >= '0' && *p <= '9') p++;
        while (*p == ' ') p++;
        *payload = p;
        return RT_FFI_OK;
    }
    if (strncmp(r, "ERR ", 4) == 0) {
        /* ERR <req_id> <op_idx> <code> <msg> */
        char *p = r + 4;
        for (int skip = 0; skip < 2; ++skip) {
            while (*p && *p != ' ') p++;
            while (*p == ' ') p++;
        }
        char code[64] = {0};
        size_t cl = 0;
        while (p[cl] && p[cl] != ' ' && cl + 1 < sizeof(code)) {
            code[cl] = p[cl];
            cl++;
        }
        code[cl] = '\0';
        return ffi_fail(ffi_code_status(code), "%s", p);
    }
    return ffi_fail(RT_FFI_E_RPC, "ERR_INTERNAL unexpected response: %.200s", r);
}

/* Parses up to cap space-separated decimal handles from payload into out, setting *n. */
static int32_t ffi_parse_handles(const char *payload, uint64_t *out, int32_t cap, int32_t *n) {
    int32_t cnt = 0;
    const char *p = payload;
    while (*p) {
        while (*p == ' ') p++;
        if (!*p) break;
        uint64_t v = 0;
        bool any = false;
        while (*p >= '0' && *p <= '9') {
            v = v * 10u + (uint64_t)(*p - '0');
            p++;
            any = true;
        }
        if (!any || (*p && *p != ' ')) return ffi_fail(RT_FFI_E_RPC, "ERR_INTERNAL malformed handle list");
        if (cnt >= cap) return ffi_fail(RT_FFI_E_OVERFLOW, "ERR_TOO_LARGE output handle buffer too small");
        out[cnt++] = v;
    }
    *n = cnt;
    return RT_FFI_OK;
}

/* Parses exactly one handle from an internal response payload. */
static int32_t ffi_parse_one(const char *payload, uint64_t *out_h) {
    int32_t n = 0;
    uint64_t h = 0;
    int32_t rc = ffi_parse_handles(payload, &h, 1, &n);
    if (rc != RT_FFI_OK) return rc;
    if (n != 1) return ffi_fail(RT_FFI_E_RPC, "ERR_INTERNAL expected one handle");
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
    return g_ffi_err;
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
    g_ffi_err[0] = '\0';
    const char *be = backend ? backend : "auto";
    bool cpu = strcmp(be, "cpu") == 0;
    bool cuda = strcmp(be, "cuda") == 0;
    bool vulkan = strcmp(be, "vulkan") == 0;
    if (!cpu && !cuda && !vulkan && strcmp(be, "auto") != 0) {
        ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG invalid backend: %.64s", be);
        return NULL;
    }
    (void)pthread_once(&g_ffi_atfork_once, ffi_atfork_register);
    ffi_lock();
    if (singleton && g_ffi_singleton_live) {
        ffi_unlock();
        ffi_fail(RT_FFI_E_BUSY, "ERR_BUSY an in-process runtime is already live in this process");
        return NULL;
    }
    int slot_idx = -1;
    for (int i = 0; i < RT_FFI_MAX_CONTEXTS; ++i) {
        if (!g_ffi_ctxs[i].in_use) {
            slot_idx = i;
            break;
        }
    }
    if (slot_idx < 0) {
        ffi_unlock();
        ffi_fail(RT_FFI_E_BUSY, "ERR_BUSY maximum in-process contexts (%d) already live", RT_FFI_MAX_CONTEXTS);
        return NULL;
    }
    if (g_ffi_next_session_id >= FFI_SESSION_ID_MAX) {
        ffi_unlock();
        ffi_fail(RT_FFI_E_INIT, "ERR_INIT in-process session ids are exhausted in this process");
        return NULL;
    }
    if (g_ffi_fork_state == FFI_FORK_UNUSABLE) {
        ffi_unlock();
        ffi_fail(RT_FFI_E_INIT, "ERR_INIT this process was forked while another thread was inside an "
                                "alien_ml_ffi_* call or a concurrent fork(); create the runtime in a freshly "
                                "started process");
        return NULL;
    }
    if (g_ffi_fork_state == FFI_FORK_VULKAN) {
        ffi_unlock();
        ffi_fail(RT_FFI_E_INIT, "ERR_INIT Vulkan runtime inherited across fork; exec before creating a session");
        return NULL;
    }
    if (g_ffi_fork_state == FFI_FORK_ABANDONED) {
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
    FfiCtxSlot *slot = &g_ffi_ctxs[slot_idx];
    memset(slot, 0, sizeof(*slot));
    slot->in_use = true;
    slot->is_singleton = singleton;
    slot->closed = false;
    slot->session_id = sid;
    slot->handle = handle;
    slot->st = st;
    slot->req = req;
    slot->resp = resp;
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
    if (st->is_cuda && st->dlpack_stream_active) {
        if (st->cu.loaded && st->cu.cuStreamSynchronize &&
            !st->poisoned && !st->cu.is_capturing && !st->cu.capture_stuck) {
            (void)st->cu.cuStreamSynchronize(st->cu.stream);
        }
        st->cu.stream = st->dlpack_saved_stream;
        st->dlpack_stream_active = false;
    }
    /* rt_cleanup_all_ex unbinds the session context (leaving NULL) and closes the session's driver handle. The
     * calling thread gets the binding it had on entry back, also when that was the session's own primary
     * context and the host still holds it (PyTorch on the same GPU). */
    bool prev_known = g_ffi_prev_known;
    CUcontext prev_ctx = g_ffi_prev_ctx;
    FfiCudaKeep keep;
    memset(&keep, 0, sizeof(keep));
    if (prev_known) keep = ffi_cuda_keep(st);
    if (g_ffi_bind_failed) {
        ffi_cuda_abandon(st);
    } else if (st->is_cuda && st->cu.loaded && !st->poisoned && !st->cu.is_capturing && !st->cu.capture_stuck) {
        (void)rt_cuda_drain_async_dma(st);
        (void)rt_plan_join_async_all(st);
        (void)rt_cuda_sync(st);
    }
    /* Destroy live CUDA Graphs before unloading FFI PTX modules or freeing captured scratch
     * (rt_cgraph_shutdown_all is idempotent and rt_cuda_shutdown will observe 0 live graphs). */
    if (!g_ffi_bind_failed && st->is_cuda && st->cu.loaded) {
        rt_cgraph_shutdown_all_prepare(st);
        rt_cgraph_shutdown_all(st);
    }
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
    FfiShmKind shm_kind = ffi_shm_verb_kind(line, &shm_req_id);
    ffi_capture_begin(st, out, out_cap);
    bool cont = true;
    if (shm_kind == FFI_SHM_VERB) {
        send_err(-1, shm_req_id, 0, "ERR_UNSUPPORTED", "SHM transport verbs are not available in-process");
    } else if (shm_kind == FFI_SHM_BAD_ID) {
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

/* Looks up a live tensor for a readback, synchronizing CUDA work first (as the binary download does). */
static int32_t ffi_lookup_for_read(RtState *st, uint64_t h, RtSlot **out) {
    int32_t rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return rc;
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s) return ffi_fail(RT_FFI_E_STALE, "ERR_STALE_HANDLE stale handle");
    if (s->is_cuda) {
        if (st->cu.is_capturing) {
            return ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_CAPTURE %s", RT_CGRAPH_NO_DOWNLOAD);
        }
        if (!rt_plan_join_async_all(st) || rt_cuda_sync(st) != CUDA_SUCCESS) {
            return ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED cuStreamSynchronize before download failed");
        }
    }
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

/* Async FFI DMA requires single-stream ownership on the session's primary compute stream so
 * alien_ml_ffi_cuda_sync() and tensor/pinned teardown always account for in-flight transfers. */
static bool ffi_async_dma_stream_ok(const RtState *st) {
    const RtCudaStreamsState *ss = (const RtCudaStreamsState *)st->streams_state;
    return !st->dlpack_stream_active && !st->has_user_streams && !st->cu.aux_forked &&
           (!ss || st->cu.stream == ss->default_stream);
}

RT_FFI_API int32_t alien_ml_ffi_upload_async(RtFfiState *handle, uint64_t h, const void *host_ptr, uint64_t nbytes) {
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    RtSlot *s = NULL;
    rc = ffi_write_validate_locked(st, h, host_ptr, nbytes, &s);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    if (s->is_cuda) {
        int cap_st = rt_cuda_capture_state(st);
        if (cap_st > 0) {
            return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_CAPTURE %s", RT_CGRAPH_NO_UPLOAD));
        }
        if (cap_st < 0) {
            st->poisoned = true;
            return ffi_leave(ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED cuStreamIsCapturing failed"));
        }
        if (!ffi_async_dma_stream_ok(st)) {
            return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED,
                                      "ERR_UNSUPPORTED upload_async requires the default single compute stream (no user, aux, or adopted DLPack stream)"));
        }
        if (nbytes == 0) return ffi_leave(RT_FFI_OK);
        if (st->cu.cuMemcpyHtoDAsync_v2 != NULL) {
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
    if (s->is_cuda) {
        int cap_st = rt_cuda_capture_state(st);
        if (cap_st > 0) {
            return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_CAPTURE %s", RT_CGRAPH_NO_DOWNLOAD));
        }
        if (cap_st < 0) {
            st->poisoned = true;
            return ffi_leave(ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED cuStreamIsCapturing failed"));
        }
        if (!ffi_async_dma_stream_ok(st)) {
            return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED,
                                      "ERR_UNSUPPORTED download_async requires the default single compute stream (no user, aux, or adopted DLPack stream)"));
        }
        if (s->nbytes == 0) return ffi_leave(RT_FFI_OK);
        if (st->cu.cuMemcpyDtoHAsync_v2 != NULL) {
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
    memset(v, 0, sizeof(*v));
    v->data = s->is_cuda ? NULL : s->host_ptr;
    v->dev_ptr = s->is_cuda ? (uint64_t)s->dev_ptr : 0u;
    v->handle = h;
    v->numel = s->numel;
    v->nbytes = (uint64_t)s->nbytes;
    v->dtype = (int32_t)s->dtype;
    v->elem_bytes = (int32_t)rt_dtype_size(s->dtype);
    v->device_type = s->is_cuda ? RT_FFI_DEVICE_CUDA : RT_FFI_DEVICE_CPU;
    v->device_id = s->is_cuda ? st->device_id : 0;
    v->read_only = rt_slot_is_readonly(s) ? 1 : 0;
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
    static const RtDLDataType dl_types[] = {
        {2, 32, 1}, {2, 64, 1}, {0, 32, 1}, {1, 32, 1}, {0, 64, 1},
        {1, 64, 1}, {6, 8, 1},  {2, 16, 1}, {4, 16, 1}, {1, 8, 1},
    };
    _Static_assert(sizeof(dl_types) / sizeof(dl_types[0]) == (size_t)DT_U8 + 1u, "one DLPack type per RtDtype");
    if ((int32_t)s->dtype < 0 || (int32_t)s->dtype > (int32_t)DT_U8) {
        return ffi_leave(ffi_fail(RT_FFI_E_DTYPE, "ERR_BAD_DTYPE unknown dtype"));
    }
    /* Legacy DLManagedTensor has no read-only flag, so a consumer could write through a PROT_READ mapping. */
    if (rt_slot_is_readonly(s)) {
        return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_INVALID_ARG read-only mappings cannot be exported as DLPack"));
    }
    /* Plan scratch-arena memory belongs to its plan; such slots only exist inside one PLAN_RUN anyway. */
    if (s->arena_owned) {
        return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_INVALID_ARG plan scratch-arena tensors cannot be exported"));
    }
    /* A Metal slot's host_ptr is the CPU view of an MTLBuffer: rt_dl_detach would hand it to free(). */
    if (s->is_metal) {
        return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_INVALID_ARG Metal tensors cannot be exported as DLPack"));
    }
    if (s->is_external) {
        return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_INVALID_ARG external tensors cannot be re-exported as DLPack"));
    }
    int64_t prod = 1;
    int64_t dims[8];
    for (int32_t i = 0; i < ndim; ++i) {
        dims[i] = shape ? shape[i] : s->numel;
        if (dims[i] < 0 || __builtin_mul_overflow(prod, dims[i], &prod)) {
            return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG negative or overflowing shape"));
        }
    }
    if (prod != s->numel) {
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG shape product %" PRId64 " != numel %" PRId64, prod,
                                  s->numel));
    }
    if (s->dl_pin != NULL && atomic_load(&s->dl_pin->refs) >= UINT32_MAX - 1u) {
        return ffi_leave(ffi_fail(RT_FFI_E_OVERFLOW, "ERR_TOO_LARGE too many live DLPack exports of one tensor"));
    }
    /* strides == NULL tells the consumer to derive compact row-major strides from the shape, which PyTorch
     * and NumPy do with max(dim, 1). A zero dimension lets the product be 0 while such a stride overflows
     * (shape [0, 2^62, 2^62]): no consumer can represent that tensor (PyTorch raises after taking the
     * capsule), so refuse every shape whose compact byte strides do not fit in int64. */
    int64_t stride = (int64_t)rt_dtype_size(s->dtype);
    for (int32_t i = ndim - 1; i > 0; --i) {
        if (__builtin_mul_overflow(stride, dims[i] > 1 ? dims[i] : 1, &stride)) {
            return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG compact strides of the shape overflow int64"));
        }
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
    for (int32_t i = 0; i < ndim; ++i) b->shape[i] = dims[i];
    b->mt.dl_tensor.data = s->is_cuda ? (void *)(uintptr_t)s->dev_ptr : s->host_ptr;
    b->mt.dl_tensor.device.device_type = s->is_cuda ? RT_FFI_DEVICE_CUDA : RT_FFI_DEVICE_CPU;
    b->mt.dl_tensor.device.device_id = s->is_cuda ? st->device_id : 0;
    b->mt.dl_tensor.ndim = ndim;
    b->mt.dl_tensor.dtype = dl_types[s->dtype];
    b->mt.dl_tensor.shape = ndim > 0 ? b->shape : NULL;
    b->mt.dl_tensor.strides = NULL;
    b->mt.dl_tensor.byte_offset = 0;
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

/* Appends " <v>" to buf at *pos (buf has RT_FFI_SCRATCH_BYTES capacity, sized for the largest request). */
static void ffi_put_u64(char *buf, size_t *pos, uint64_t v) {
    buf[(*pos)++] = ' ';
    *pos += rt_fmt_u64(buf + *pos, v);
}

/* Appends " <v>" for a signed value. */
static void ffi_put_i64(char *buf, size_t *pos, int64_t v) {
    if (v < 0) {
        buf[(*pos)++] = ' ';
        buf[(*pos)++] = '-';
        *pos += rt_fmt_u64(buf + *pos, (uint64_t)0 - (uint64_t)v);
    } else {
        ffi_put_u64(buf, pos, (uint64_t)v);
    }
}

/* Appends a literal string. */
static void ffi_put_str(char *buf, size_t *pos, const char *s) {
    size_t n = strlen(s);
    memcpy(buf + *pos, s, n);
    *pos += n;
}

RT_FFI_API int32_t alien_ml_ffi_plan_run(RtFfiState *handle, int64_t plan_id, const uint64_t *inputs, int32_t n_in,
                                   const uint64_t *donate, int32_t n_donate, uint64_t *outputs, int32_t out_cap,
                                   int32_t *n_out) {
    if (n_in < 0 || n_in > RT_PLAN_MAX_IO || n_donate < 0 || n_donate > RT_PLAN_MAX_IO || out_cap < 0 ||
        (n_in > 0 && inputs == NULL) || (n_donate > 0 && donate == NULL) || (out_cap > 0 && outputs == NULL) ||
        n_out == NULL) {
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
    char *req = g_ffi_active_slot->req;
    size_t pos = 0;
    ffi_put_str(req, &pos, "V1 1 PLAN_RUN");
    ffi_put_i64(req, &pos, plan_id);
    ffi_put_u64(req, &pos, (uint64_t)n_in);
    for (int32_t i = 0; i < n_in; ++i) ffi_put_u64(req, &pos, inputs[i]);
    ffi_put_u64(req, &pos, (uint64_t)n_donate);
    for (int32_t i = 0; i < n_donate; ++i) ffi_put_u64(req, &pos, donate[i]);
    req[pos] = '\0';
    const char *payload = NULL;
    rc = ffi_dispatch_internal(st, req, &payload);
    if (rc == RT_FFI_OK) rc = ffi_parse_handles(payload, outputs, out_cap, n_out);
    return ffi_leave(rc);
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
    const char *payload = NULL;
    size_t pos = 0;
    if (num_new_tokens > 0) {
        ffi_put_str(req, &pos, "V1 1 KV_POOL_APPLY");
        ffi_put_u64(req, &pos, hs[RT_FFI_PA_K_POOL]);
        ffi_put_u64(req, &pos, hs[RT_FFI_PA_V_POOL]);
        ffi_put_str(req, &pos, " 0 0");
        ffi_put_u64(req, &pos, hs[RT_FFI_PA_K_NEW]);
        ffi_put_u64(req, &pos, hs[RT_FFI_PA_V_NEW]);
        ffi_put_u64(req, &pos, hs[RT_FFI_PA_SLOT_MAP]);
        ffi_put_i64(req, &pos, num_new_tokens);
        req[pos] = '\0';
        rc = ffi_dispatch_internal(st, req, &payload);
        if (rc != RT_FFI_OK) return ffi_leave(rc);
        pos = 0;
    }
    float scale_f = (float)scale;
    uint32_t bits = 0;
    memcpy(&bits, &scale_f, sizeof(bits));
    ffi_put_str(req, &pos, "V1 2 PAGED_ATTN");
    for (int i = RT_FFI_PA_Q; i <= RT_FFI_PA_SEQ_LENS; ++i) ffi_put_u64(req, &pos, hs[i]);
    ffi_put_i64(req, &pos, batch);
    ffi_put_i64(req, &pos, n_heads);
    ffi_put_i64(req, &pos, n_kv_heads);
    ffi_put_i64(req, &pos, max_blocks);
    ffi_put_str(req, &pos, causal ? " 1" : " 0");
    pos += (size_t)snprintf(req + pos, 16, " 0x%08" PRIx32, bits);
    req[pos] = '\0';
    rc = ffi_dispatch_internal(st, req, &payload);
    if (rc == RT_FFI_OK) rc = ffi_parse_one(payload, out_h);
    return ffi_leave(rc);
}

RT_FFI_API int32_t alien_ml_ffi_qgemm_step(RtFfiState *handle, const char *mode, uint64_t a, uint64_t qw, uint64_t s,
                                     int64_t m, int64_t n, int64_t k, uint64_t *out_h) {
    if (mode == NULL || out_h == NULL) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG NULL mode/out_h");
    size_t ml = strnlen(mode, 33);
    if (ml == 0 || ml > 32) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG QGEMM mode must be 1..32 bytes");
    for (size_t i = 0; i < ml; ++i) {
        unsigned char c = (unsigned char)mode[i];
        if (c <= 32 || c == 127) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG QGEMM mode has a control byte");
    }
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    char *req = g_ffi_active_slot->req;
    size_t pos = 0;
    ffi_put_str(req, &pos, "V1 1 QGEMM ");
    ffi_put_str(req, &pos, mode);
    ffi_put_u64(req, &pos, a);
    ffi_put_u64(req, &pos, qw);
    ffi_put_u64(req, &pos, s);
    ffi_put_i64(req, &pos, m);
    ffi_put_i64(req, &pos, n);
    ffi_put_i64(req, &pos, k);
    req[pos] = '\0';
    const char *payload = NULL;
    rc = ffi_dispatch_internal(st, req, &payload);
    if (rc == RT_FFI_OK) rc = ffi_parse_one(payload, out_h);
    return ffi_leave(rc);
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

RT_FFI_API int32_t alien_ml_ffi_cgraph_begin(RtFfiState *handle) {
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    if (!ffi_join_async_if_pending(st)) {
        return ffi_leave(ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED async plan join failed before capture"));
    }
    rt_cgraph_prepare_all(st);
    char errcode[64] = {0}, errbuf[256] = {0};
    if (!rt_cgraph_begin(st, errcode, errbuf, sizeof(errbuf))) {
        const char *code = st->poisoned ? "ERR_SESSION_POISONED" : (errcode[0] ? errcode : "ERR_CUDA");
        return ffi_leave(ffi_fail(ffi_gpu_code_status(code), "%s %s", code, errbuf));
    }
    return ffi_leave(RT_FFI_OK);
}

RT_FFI_API int32_t alien_ml_ffi_cgraph_end(RtFfiState *handle, int32_t *out_graph_id) {
    if (out_graph_id == NULL) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG NULL out_graph_id");
    }
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    *out_graph_id = 0;
    rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    char errcode[64] = {0}, errbuf[256] = {0};
    int gid = rt_cgraph_end(st, errcode, errbuf, sizeof(errbuf));
    if (gid <= 0) {
        const char *code = st->poisoned ? "ERR_SESSION_POISONED" : (errcode[0] ? errcode : "ERR_CUDA");
        return ffi_leave(ffi_fail(ffi_gpu_code_status(code), "%s %s", code, errbuf));
    }
    *out_graph_id = (int32_t)gid;
    return ffi_leave(RT_FFI_OK);
}

RT_FFI_API int32_t alien_ml_ffi_cgraph_launch_fast(RtFfiState *handle, int32_t graph_id) {
    if (graph_id <= 0) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG invalid CUDA Graph id");
    }
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    char errcode[64] = {0}, errbuf[256] = {0};
    if (!rt_p2p_ar_check_poison(st, errcode, errbuf, sizeof(errbuf)) ||
        !rt_dma_cap_check_poison(st, -1, errcode, errbuf, sizeof(errbuf)) ||
        !rt_p2p_ar_order_before_graph(st, st->cu.stream, errcode, errbuf, sizeof(errbuf)) ||
        !rt_cgraph_run(st, (int)graph_id, false, 1, false, errcode, errbuf, sizeof(errbuf)) ||
        !rt_dma_cap_check_poison(st, -1, errcode, errbuf, sizeof(errbuf)) ||
        !rt_p2p_ar_check_poison(st, errcode, errbuf, sizeof(errbuf))) {
        const char *code = st->poisoned ? "ERR_SESSION_POISONED" : (errcode[0] ? errcode : "ERR_CUDA");
        return ffi_leave(ffi_fail(ffi_gpu_code_status(code), "%s %s", code, errbuf));
    }
    return ffi_leave(RT_FFI_OK);
}

RT_FFI_API int32_t alien_ml_ffi_cgraph_launch_ex(RtFfiState *handle, int32_t graph_id, int32_t do_sync, int32_t repeat) {
    if (graph_id <= 0 || repeat <= 0 || (do_sync != 0 && do_sync != 1)) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG invalid graph_id, do_sync, or repeat");
    }
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    char errcode[64] = {0}, errbuf[256] = {0};
    if (!rt_p2p_ar_check_poison(st, errcode, errbuf, sizeof(errbuf)) ||
        !rt_dma_cap_check_poison(st, -1, errcode, errbuf, sizeof(errbuf)) ||
        !rt_p2p_ar_order_before_graph(st, st->cu.stream, errcode, errbuf, sizeof(errbuf)) ||
        !rt_cgraph_run(st, (int)graph_id, do_sync != 0, (int)repeat, false, errcode, errbuf, sizeof(errbuf))) {
        const char *code = st->poisoned ? "ERR_SESSION_POISONED" : (errcode[0] ? errcode : "ERR_CUDA");
        return ffi_leave(ffi_fail(ffi_gpu_code_status(code), "%s %s", code, errbuf));
    }
    if (do_sync != 0) rt_p2p_ar_on_stream_sync(st->cu.stream);
    if (!rt_dma_cap_check_poison(st, -1, errcode, errbuf, sizeof(errbuf)) ||
        !rt_p2p_ar_check_poison(st, errcode, errbuf, sizeof(errbuf))) {
        const char *code = st->poisoned ? "ERR_SESSION_POISONED" : (errcode[0] ? errcode : "ERR_CUDA");
        return ffi_leave(ffi_fail(ffi_gpu_code_status(code), "%s %s", code, errbuf));
    }
    return ffi_leave(RT_FFI_OK);
}

RT_FFI_API int32_t alien_ml_ffi_cgraph_free(RtFfiState *handle, int32_t graph_id) {
    if (graph_id <= 0) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG invalid CUDA Graph id");
    }
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    char errcode[64] = {0}, errbuf[256] = {0};
    if (!rt_cgraph_free(st, (int)graph_id, errcode, errbuf, sizeof(errbuf))) {
        const char *code = st->poisoned ? "ERR_SESSION_POISONED" : (errcode[0] ? errcode : "ERR_CUDA");
        return ffi_leave(ffi_fail(ffi_gpu_code_status(code), "%s %s", code, errbuf));
    }
    return ffi_leave(RT_FFI_OK);
}

RT_FFI_API int32_t alien_ml_ffi_upload_multi(RtFfiState *handle, int32_t count, const int32_t *dtypes,
                                             const void *const *ptrs, const int64_t *numels, uint64_t *out_handles) {
    if (count < 0 || count > RT_FFI_MULTI_MAX) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG upload_multi count out of range (0..%d)", RT_FFI_MULTI_MAX);
    }
    if (count > 0 && (dtypes == NULL || ptrs == NULL || numels == NULL || out_handles == NULL)) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG NULL upload_multi array");
    }
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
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
    if (count < 0 || count > RT_FFI_MULTI_MAX) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG upload_multi_into count out of range (0..%d)",
                        RT_FFI_MULTI_MAX);
    }
    if (count > 0 && (handles == NULL || ptrs == NULL || nbytes == NULL)) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG NULL upload_multi_into array");
    }
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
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
    if (count < 0 || count > RT_FFI_MULTI_MAX) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG download_multi count out of range (0..%d)", RT_FFI_MULTI_MAX);
    }
    if (count > 0 && (handles == NULL || dsts == NULL || caps == NULL)) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG NULL download_multi array");
    }
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    if (out_nbytes != NULL) {
        for (int32_t i = 0; i < count; ++i) out_nbytes[i] = 0;
    }
    if (count == 0) return ffi_leave(RT_FFI_OK);
    RtFfiScratch *fs = ffi_ensure_scratch(st);
    if (!fs) return ffi_leave(ffi_fail(RT_FFI_E_OOM, "ERR_OOM failed to allocate FFI scratch"));
    RtSlot **slots = fs->dl_slots;
    bool any_cuda = false;
    for (int32_t i = 0; i < count; ++i) {
        RtSlot *s = rt_lookup_handle(st, handles[i]);
        if (!s) return ffi_leave(ffi_fail(RT_FFI_E_STALE, "ERR_STALE_HANDLE stale handle at index %d", (int)i));
        if (out_nbytes != NULL) out_nbytes[i] = (uint64_t)s->nbytes;
        if ((uint64_t)s->nbytes > caps[i]) {
            return ffi_leave(ffi_fail(RT_FFI_E_OVERFLOW, "ERR_TOO_LARGE tensor %d of %zu bytes exceeds cap",
                                      (int)i, s->nbytes));
        }
        if (dsts[i] == NULL && s->nbytes > 0) {
            return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG NULL dst at index %d", (int)i));
        }
        if (s->is_cuda) any_cuda = true;
        slots[i] = s;
    }
    if (any_cuda) {
        if (st->cu.is_capturing) {
            return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_CAPTURE %s", RT_CGRAPH_NO_DOWNLOAD));
        }
        if (!rt_plan_join_async_all(st) || rt_cuda_sync(st) != CUDA_SUCCESS) {
            return ffi_leave(ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED cuStreamSynchronize before download failed"));
        }
    }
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
        const char *code = st->poisoned ? "ERR_SESSION_POISONED" : (errcode[0] ? errcode : "ERR_INTERNAL");
        return ffi_leave(ffi_fail(ffi_gpu_code_status(code), "%s %s", code, errbuf));
    }
    if (out_count != NULL) *out_count = (int32_t)cnt;
    return ffi_leave(RT_FFI_OK);
}

/* -------------------------------------------------------------------------
 * Zero-RPC In-Process Compiled Plan, Repeat Replay & Pinned Sync I/O
 * ------------------------------------------------------------------------- */

/* Direct handle-based mmap-ro restriction check matching rt_plan_check_mmap_allowed. */
static bool ffi_plan_check_mmap_handles(RtState *st, RtCompiledPlan *pl, const int64_t *in_handles, int32_t n_in) {
    if (st->active_mmap_handles <= 0) return true;
    RtPlanMmapCache *mc = &st->plan_mmap[pl->id & (RT_MAX_PLANS - 1)];
    if (mc->plan_id != pl->id) rt_plan_mmap_cache_build(mc, pl);
    if (mc->n_ext_handles < 0) {
        if (rt_plan_ext_handles_have_mmap_slow(st, pl)) return false;
    } else {
        for (int i = 0; i < mc->n_ext_handles; ++i) {
            if (rt_handle_is_mmap(st, mc->ext_handles[i])) return false;
        }
    }
    if (mc->has_non_tbe_in) {
        for (int32_t i = 0; i < n_in; ++i) {
            if (mc->non_tbe_in_mask[i >> 6] & (UINT64_C(1) << (i & 63u))) {
                if (rt_handle_is_mmap(st, (uint64_t)in_handles[i])) return false;
            }
        }
    }
    return true;
}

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

/* Validates caller-provided output handles for RT_FFI_PLAN_REUSE_OUTS in O(n_out) time. */
static int32_t ffi_plan_validate_reuse_outs(RtState *st, int32_t n_out, const int64_t *out_handles,
                                            RtSlot **out_slots) {
    uint32_t seen_gen = (n_out > 1) ? rt_state_next_reuse_gen(st) : 0u;
    for (int32_t j = 0; j < n_out; ++j) {
        if (out_handles[j] <= 0) {
            return ffi_fail(RT_FFI_E_STALE, "ERR_STALE_HANDLE invalid reuse output handle at index %d", (int)j);
        }
        RtSlot *os = rt_lookup_handle(st, (uint64_t)out_handles[j]);
        if (!os) {
            return ffi_fail(RT_FFI_E_STALE, "ERR_STALE_HANDLE stale reuse output handle at index %d", (int)j);
        }
        if (rt_slot_is_readonly(os) || os->is_kv_pool) {
            return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG reuse output handle %d is not writable", (int)j);
        }
        if (os->is_cuda != st->is_cuda) {
            return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG reuse output handle %d backend mismatch", (int)j);
        }
        if (seen_gen != 0u) {
            if (os->reuse_seen == seen_gen) {
                return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG duplicate reuse output handle at index %d", (int)j);
            }
            os->reuse_seen = seen_gen;
        }
        out_slots[j] = os;
    }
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
    { char oec[64] = {0}, oeb[256] = {0}; int orc = rt_plan_optim_rounds_step(st, pl, false, oec, oeb, sizeof(oeb));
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
        for (int j = 0; j < pl->cg_n_out; ++j) {
            if (reuse_slots[j]->dtype != pl->cg_out_dtype[j]) {
                *rc_out = ffi_fail(RT_FFI_E_DTYPE, "ERR_INVALID_ARG reuse output %d dtype mismatch", j);
                return 1;
            }
            if (reuse_slots[j]->numel != pl->cg_out_numel[j] || reuse_slots[j]->nbytes != pl->cg_out_nbytes[j]) {
                *rc_out = ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG reuse output %d size mismatch", j);
                return 1;
            }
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
    { char oec[64] = {0}, oeb[256] = {0}; (void)rt_plan_optim_rounds_step(st, pl, true, oec, oeb, sizeof(oeb)); }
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
    char *req = g_ffi_active_slot->req;
    size_t pos = 0;
    ffi_put_str(req, &pos, "V1 1 PLAN_RUN");
    ffi_put_i64(req, &pos, (int64_t)pl->id);
    ffi_put_u64(req, &pos, (uint64_t)n_in);
    for (int32_t i = 0; i < n_in; ++i) ffi_put_u64(req, &pos, (uint64_t)in_handles[i]);
    ffi_put_str(req, &pos, " 0");
    req[pos] = '\0';
    RtFfiScratch *fs = ffi_ensure_scratch(st);
    if (!fs) return ffi_fail(RT_FFI_E_OOM, "ERR_OOM failed to allocate FFI scratch");
    const char *payload = NULL;
    int32_t rc = ffi_dispatch_internal(st, req, &payload);
    if (rc != RT_FFI_OK) return rc;
    uint64_t *tmp_hs = fs->cold_tmp_hs;
    int32_t nout = 0;
    rc = ffi_parse_handles(payload, tmp_hs, max_out, &nout);
    if (rc != RT_FFI_OK) return rc;
    if (!(flags & RT_FFI_PLAN_REUSE_OUTS)) {
        for (int32_t j = 0; j < nout; ++j) out_handles[j] = (int64_t)tmp_hs[j];
        *out_n = nout;
        return RT_FFI_OK;
    }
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
    if (copy_rc == RT_FFI_OK) {
        ht_dense_invalidate(st);
        bool queued_async_dtod = false;
        for (int32_t j = 0; j < nout; ++j) {
            RtSlot *src = rt_lookup_handle(st, tmp_hs[j]);
            if (src->nbytes == 0) continue;
            if (st->is_cuda) {
                CUresult cu_rc = st->cu.cuMemcpyDtoDAsync_v2
                                     ? st->cu.cuMemcpyDtoDAsync_v2(reuse_slots[j]->dev_ptr, src->dev_ptr, src->nbytes,
                                                                   st->cu.stream)
                                     : st->cu.cuMemcpyDtoD_v2(reuse_slots[j]->dev_ptr, src->dev_ptr, src->nbytes);
                if (cu_rc != CUDA_SUCCESS) {
                    copy_rc = ffi_fail(RT_FFI_E_CUDA, "ERR_CUDA DtoD copy into reuse output failed");
                    break;
                }
                if (st->cu.cuMemcpyDtoDAsync_v2) queued_async_dtod = true;
            } else {
                rt_wpack_invalidate_slot(st, (uint64_t)out_handles[j], reuse_slots[j]->host_ptr);
                if (reuse_slots[j]->is_mmap) {
                    if (!ffi_host_copy_guarded(FFI_MOVE_BYTES, reuse_slots[j]->host_ptr, src->host_ptr, src->nbytes)) {
                        copy_rc = ffi_mmap_fault(true);
                        break;
                    }
                } else {
                    memmove(reuse_slots[j]->host_ptr, src->host_ptr, src->nbytes);
                }
            }
        }
        if (st->is_cuda && !st->cu.is_capturing) {
            if (copy_rc == RT_FFI_OK) {
                if (rt_cuda_sync(st) != CUDA_SUCCESS) {
                    copy_rc = ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED sync after reuse output copy failed");
                }
            } else if (queued_async_dtod) {
                /* Drain any earlier async DtoD before releasing tmp_hs back to the device pool. */
                (void)rt_cuda_sync(st);
            }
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
    int32_t cg_rc = RT_FFI_OK;
    if (ffi_plan_try_cg_replay(st, pl, in_slots, n_in, out_handles, reuse_slots, out_n, flags,
                               skip_async_mark, &cg_rc)) {
        return cg_rc;
    }
    return ffi_plan_run_cold_locked(st, pl, in_handles, n_in, out_handles, reuse_slots, max_out, out_n, flags);
}

/* Executes one step of compiled plan pl under g_ffi_mu. */
static int32_t ffi_plan_run_one_locked(RtState *st, RtCompiledPlan *pl, const int64_t *in_handles, int32_t n_in,
                                       int64_t *out_handles, int32_t max_out, int32_t *out_n, uint32_t flags) {
    RtFfiScratch *fs = ffi_ensure_scratch(st);
    if (!fs) return ffi_fail(RT_FFI_E_OOM, "ERR_OOM failed to allocate FFI scratch");
    RtSlot **in_slots = fs->one_in_slots;
    for (int32_t i = 0; i < n_in; ++i) {
        if (in_handles[i] <= 0 || !(in_slots[i] = rt_lookup_handle(st, (uint64_t)in_handles[i]))) {
            return ffi_fail(RT_FFI_E_STALE, "ERR_STALE_HANDLE invalid PLAN_RUN input handle at index %d", (int)i);
        }
    }
    if (!ffi_plan_check_mmap_handles(st, pl, in_handles, n_in)) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG %s", RT_MMAP_OP_ERR);
    }
    RtSlot **reuse_slots = fs->one_reuse_slots;
    if ((flags & RT_FFI_PLAN_REUSE_OUTS) != 0u) {
        int32_t vrc = ffi_plan_validate_reuse_outs(st, pl->n_outputs, out_handles, reuse_slots);
        if (vrc != RT_FFI_OK) return vrc;
        if (pl->cg_captured && pl->cg_n_out == pl->n_outputs) {
            for (int32_t j = 0; j < pl->n_outputs; ++j) {
                if (reuse_slots[j]->dtype != pl->cg_out_dtype[j]) {
                    return ffi_fail(RT_FFI_E_DTYPE, "ERR_INVALID_ARG reuse output %d dtype mismatch", (int)j);
                }
                if (reuse_slots[j]->numel != pl->cg_out_numel[j] || reuse_slots[j]->nbytes != pl->cg_out_nbytes[j]) {
                    return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG reuse output %d size mismatch", (int)j);
                }
            }
        }
    }
    return ffi_plan_run_resolved_locked(st, pl, in_handles, in_slots, n_in, out_handles, reuse_slots,
                                        max_out, out_n, flags, false);
}

RT_FFI_API int32_t alien_ml_ffi_plan_run_handles(RtFfiState *handle, int32_t plan_id, const int64_t *in_handles,
                                                 int32_t n_in, int64_t *out_handles, int32_t max_out, int32_t *out_n,
                                                 uint32_t flags) {
    if (plan_id <= 0 || n_in < 0 || n_in > RT_PLAN_MAX_IO || max_out < 0 || max_out > RT_PLAN_MAX_IO ||
        (n_in > 0 && in_handles == NULL) || (max_out > 0 && out_handles == NULL) || out_n == NULL ||
        (flags & ~RT_FFI_PLAN_FLAGS_MASK) != 0u) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG bad plan_run_handles arguments");
    }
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
    rc = ffi_plan_run_one_locked(st, pl, in_handles, n_in, out_handles, max_out, out_n, flags);
    return ffi_leave(rc);
}

/* Releases output handles allocated by step 0 of plan_run_repeat / plan_sync_io on error. */
static void ffi_plan_free_owned_outs(RtState *st, int64_t *out_handles, int32_t owned_n) {
    for (int32_t j = 0; j < owned_n; ++j) {
        if (out_handles[j] > 0 && rt_lookup_handle(st, (uint64_t)out_handles[j])) {
            rt_free_slot_idx(st, rt_handle_slot((uint64_t)out_handles[j]));
        }
        out_handles[j] = 0;
    }
}

RT_FFI_API int32_t alien_ml_ffi_plan_run_repeat(RtFfiState *handle, int32_t plan_id, int32_t n_steps,
                                                const int64_t *in_handles_table, int32_t n_in, int32_t per_step_inputs,
                                                int64_t *out_handles, int32_t max_out, int32_t *out_n, uint32_t flags) {
    if (plan_id <= 0 || n_steps <= 0 || n_steps > 1000000 || n_in < 0 || n_in > RT_PLAN_MAX_IO ||
        (n_in > 0 && in_handles_table == NULL) || (per_step_inputs != 0 && per_step_inputs != 1) ||
        max_out < 0 || max_out > RT_PLAN_MAX_IO || (max_out > 0 && out_handles == NULL) || out_n == NULL ||
        (flags & ~RT_FFI_PLAN_FLAGS_MASK) != 0u) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG bad plan_run_repeat arguments");
    }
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
    bool caller_reuse = (flags & RT_FFI_PLAN_REUSE_OUTS) != 0u;
    int32_t owned_n = 0;
    uint32_t step_flags = flags | RT_FFI_PLAN_ASYNC;
    for (int32_t step = 0; step < n_steps; ++step) {
        const int64_t *step_ins =
            (n_in > 0) ? (per_step_inputs ? &in_handles_table[(size_t)step * (size_t)n_in] : in_handles_table) : NULL;
        uint32_t cur_flags = (step == 0) ? step_flags : (step_flags | RT_FFI_PLAN_REUSE_OUTS);
        rc = ffi_plan_run_one_locked(st, pl, step_ins, n_in, out_handles, max_out, out_n, cur_flags);
        if (rc != RT_FFI_OK) {
            bool sync_ok = true;
            if (st->is_cuda && st->cu.loaded && !st->cu.is_capturing) {
                sync_ok = rt_plan_join_async_all(st) && (rt_cuda_sync(st) == CUDA_SUCCESS) && !st->poisoned;
                if (!sync_ok) st->poisoned = true;
            }
            if (!caller_reuse && owned_n > 0) {
                if (sync_ok && !st->poisoned) {
                    ffi_plan_free_owned_outs(st, out_handles, owned_n);
                } else {
                    for (int32_t j = 0; j < owned_n; ++j) out_handles[j] = 0;
                }
            }
            if (st->poisoned && rc != RT_FFI_E_POISONED) {
                rc = ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED sync in plan_run_repeat failed");
            }
            *out_n = 0;
            return ffi_leave(rc);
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
    if (g_ffi_pinned_len == g_ffi_pinned_cap) {
        size_t ncap = g_ffi_pinned_cap ? g_ffi_pinned_cap * 2u : 16u;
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
    g_ffi_pinned[g_ffi_pinned_len].ptr = ptr;
    g_ffi_pinned[g_ffi_pinned_len].sid = g_ffi_active_slot->session_id;
    g_ffi_pinned[g_ffi_pinned_len].is_cu_host = is_cu_host;
    g_ffi_pinned[g_ffi_pinned_len].orphaned = false;
    g_ffi_pinned_len++;
    *out_ptr = ptr;
    return ffi_leave(RT_FFI_OK);
}

RT_FFI_API int32_t alien_ml_ffi_pinned_free(RtFfiState *handle, void *ptr) {
    RtState *st = NULL;
    int32_t rc = ffi_enter(handle, false, &st);
    if (rc != RT_FFI_OK) return rc;
    if (ptr == NULL) return ffi_leave(RT_FFI_OK);
    uint64_t sid = g_ffi_active_slot->session_id;
    for (size_t i = 0; i < g_ffi_pinned_len; ++i) {
        if (g_ffi_pinned[i].ptr == ptr && g_ffi_pinned[i].sid == sid) {
            bool is_cu_host = g_ffi_pinned[i].is_cu_host;
            bool orphaned = g_ffi_pinned[i].orphaned;
            if (is_cu_host) {
                if (st->poisoned) {
                    return ffi_leave(ffi_fail(RT_FFI_E_POISONED,
                                              "ERR_SESSION_POISONED pinned_free refused on poisoned session"));
                }
                if (st->is_cuda && st->cu.loaded) {
                    int cap_st = rt_cuda_capture_state(st);
                    if (cap_st > 0) {
                        return ffi_leave(
                            ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_CAPTURE pinned_free not allowed during capture"));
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
            g_ffi_pinned[i] = g_ffi_pinned[g_ffi_pinned_len - 1u];
            g_ffi_pinned_len--;
            if (g_ffi_pinned_len == 0) {
                free(g_ffi_pinned);
                g_ffi_pinned = NULL;
                g_ffi_pinned_cap = 0;
            }
            return ffi_leave(RT_FFI_OK);
        }
    }
    return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG unknown or already-freed pinned pointer"));
}

/* Validates and resolves all inputs, mmap constraints, REUSE_OUTS handles/shapes, and output buffer caps
 * once before enqueueing any async H2D uploads or executing any plan ops (M3). */
static int32_t ffi_plan_sync_io_prevalidate_locked(RtState *st, RtCompiledPlan *pl, const int64_t *in_handles,
                                                   const void *const *in_host_ptrs, const uint64_t *in_nbytes,
                                                   int32_t n_in, const int64_t *out_handles,
                                                   void *const *out_host_ptrs, const uint64_t *out_caps,
                                                   uint32_t flags, RtSlot **in_slots, RtSlot **reuse_slots) {
    for (int32_t i = 0; i < n_in; ++i) {
        if (in_handles[i] <= 0) {
            return ffi_fail(RT_FFI_E_STALE, "ERR_STALE_HANDLE invalid PLAN_RUN input handle at index %d", (int)i);
        }
        if (in_host_ptrs != NULL && in_host_ptrs[i] != NULL) {
            int32_t vrc = ffi_write_validate_locked(st, (uint64_t)in_handles[i], in_host_ptrs[i], in_nbytes[i],
                                                    &in_slots[i]);
            if (vrc != RT_FFI_OK) return vrc;
        } else {
            in_slots[i] = rt_lookup_handle(st, (uint64_t)in_handles[i]);
            if (!in_slots[i]) {
                return ffi_fail(RT_FFI_E_STALE, "ERR_STALE_HANDLE invalid PLAN_RUN input handle at index %d", (int)i);
            }
        }
    }
    if (!ffi_plan_check_mmap_handles(st, pl, in_handles, n_in)) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG %s", RT_MMAP_OP_ERR);
    }
    bool reuse = (flags & RT_FFI_PLAN_REUSE_OUTS) != 0u;
    if (reuse) {
        int32_t vrc = ffi_plan_validate_reuse_outs(st, pl->n_outputs, out_handles, reuse_slots);
        if (vrc != RT_FFI_OK) return vrc;
        if (pl->cg_captured && pl->cg_n_out == pl->n_outputs) {
            for (int32_t j = 0; j < pl->n_outputs; ++j) {
                if (reuse_slots[j]->dtype != pl->cg_out_dtype[j]) {
                    return ffi_fail(RT_FFI_E_DTYPE, "ERR_INVALID_ARG reuse output %d dtype mismatch", (int)j);
                }
                if (reuse_slots[j]->numel != pl->cg_out_numel[j] || reuse_slots[j]->nbytes != pl->cg_out_nbytes[j]) {
                    return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG reuse output %d size mismatch", (int)j);
                }
            }
        }
    }
    if (out_host_ptrs != NULL) {
        for (int32_t j = 0; j < pl->n_outputs; ++j) {
            if (out_host_ptrs[j] == NULL) continue;
            if (st->is_cuda && st->cu.is_capturing) {
                return ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_CAPTURE %s", RT_CGRAPH_NO_DOWNLOAD);
            }
            if (reuse && (uint64_t)reuse_slots[j]->nbytes > out_caps[j]) {
                return ffi_fail(RT_FFI_E_OVERFLOW, "ERR_TOO_LARGE output %d of %zu bytes exceeds cap", (int)j,
                                reuse_slots[j]->nbytes);
            }
            if (!reuse && pl->cg_captured && pl->cg_n_out == pl->n_outputs &&
                (uint64_t)pl->cg_out_nbytes[j] > out_caps[j]) {
                return ffi_fail(RT_FFI_E_OVERFLOW, "ERR_TOO_LARGE output %d of %zu bytes exceeds cap", (int)j,
                                pl->cg_out_nbytes[j]);
            }
        }
    }
    return RT_FFI_OK;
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
        RtSlot **slots_buf = fs->d2h_slots;
        for (int32_t j = 0; j < n_out; ++j) {
            slots_buf[j] = rt_lookup_handle(st, (uint64_t)out_handles[j]);
            if (!slots_buf[j]) return ffi_fail(RT_FFI_E_STALE, "ERR_STALE_HANDLE missing output slot %d", (int)j);
        }
        slots = slots_buf;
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
    if (plan_id <= 0 || n_in < 0 || n_in > RT_PLAN_MAX_IO || max_out < 0 || max_out > RT_PLAN_MAX_IO ||
        (n_in > 0 && in_handles == NULL) || (n_in > 0 && in_host_ptrs != NULL && in_nbytes == NULL) ||
        (max_out > 0 && out_handles == NULL) || (max_out > 0 && out_host_ptrs != NULL && out_caps == NULL) ||
        out_n == NULL || (flags & ~RT_FFI_PLAN_FLAGS_MASK) != 0u) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG bad plan_sync_io arguments");
    }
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
    {
        bool sync_ok = true;
        if (st->is_cuda && st->cu.loaded && !st->cu.is_capturing) {
            sync_ok = (rt_cuda_sync(st) == CUDA_SUCCESS) && rt_plan_join_async_all(st) && !st->poisoned;
            if (!sync_ok) st->poisoned = true;
        }
        if (!caller_reuse && *out_n > 0) {
            if (sync_ok && !st->poisoned) {
                ffi_plan_free_owned_outs(st, out_handles, *out_n);
            } else {
                for (int32_t j = 0; j < *out_n; ++j) out_handles[j] = 0;
            }
        }
        if (st->poisoned && rc != RT_FFI_E_POISONED) {
            rc = ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED sync in plan_sync_io failed");
        }
    }
    *out_n = 0;
    return ffi_leave(rc);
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

#if defined(ALIEN_ML_RT_FFI_SELFTEST) && !defined(ALIEN_ML_RT_FFI_WHITEBOX_ONLY)

/* Standalone C self-test of the in-process ABI (built as an executable, not part of the library):
 *   cc ... -DALIEN_ML_RT_FFI_SELFTEST ext/ml/alien_ml_rt_lib.c ext/ml/build/rt_dlpack_leaves.o ext/ml/build/rt_dw_stream_leaves.o -o rt_ffi_selftest -pthread -ldl -lm
 * tests/ml/m13_ffi_inproc_rt_test.aln builds it with -O3, ASan+UBSan and TSan. It checks the lifecycle,
 * every typed helper, protocol and error paths, concurrent callers, active_handles == 0, and the
 * hardening regressions: DLPack exports outliving FREE / EPOCH_POP / donation / destroy (H1), SHM_*
 * refusal however the request id is spelled (M1), destroyed handles never driving a later session (M2),
 * SA_SIGINFO SIGBUS chaining and uninstall (M3: also racing a re-install, one-shot host handlers, and fork()
 * children leaving through exit() while another thread held the guard lock), and, against a CUDA driver
 * mock that tracks the current context per thread, context binding for calls from any thread and around
 * create and destroy (M5) and device-buffer pins.
 *   rt_ffi_selftest                    run every in-process check
 *   rt_ffi_selftest --dlopen <lib.so>  run the SIGBUS chaining / dlclose check against a built library
 * With ALIEN_ML_FFI_SELFTEST_CUDA=1 (plus ALIEN_ML_ALLOW_MOCK=1 and ALIEN_ML_CUDA_LIB pointing at the
 * context-tracking mock built by m13) the CUDA checks run too. */

static int g_st_fail = 0;

/* Tracks cuModuleUnload invocations during load-failure rollback assertions. */
static CUresult (*g_st_orig_mod_unload)(CUmodule) = NULL;
static int g_st_mod_unload_calls = 0;
static CUresult st_track_cuModuleUnload(CUmodule m) {
    g_st_mod_unload_calls++;
    return g_st_orig_mod_unload ? g_st_orig_mod_unload(m) : CUDA_SUCCESS;
}

/* Writes 4 poison floats into device scratch under the session CUDA context and reads them back to verify. */
static bool st_zo_poison_scratch(RtState *rt_st, CUdeviceptr zo_ptr, const float vals[4]) {
    if (!rt_st || !zo_ptr || !rt_st->cu.cuMemcpyHtoD_v2 || !rt_st->cu.cuMemcpyDtoH_v2) return false;
    if (ffi_bind_cuda(rt_st) != RT_FFI_OK) return false;
    CUresult r1 = rt_st->cu.cuMemcpyHtoD_v2(zo_ptr, vals, 4u * sizeof(float));
    float rb[4] = {0};
    CUresult r2 = (r1 == CUDA_SUCCESS) ? rt_st->cu.cuMemcpyDtoH_v2(rb, zo_ptr, 4u * sizeof(float)) : r1;
    ffi_unbind_cuda(rt_st);
    return r1 == CUDA_SUCCESS && r2 == CUDA_SUCCESS &&
           rb[0] == vals[0] && rb[1] == vals[1] && rb[2] == vals[2] && rb[3] == vals[3];
}

/* Records one failed expectation without stopping, so a run reports every broken check. */
static void st_check(bool ok, const char *what) {
    if (!ok) {
        fprintf(stderr, "[FAIL] %s (last_error=%s)\n", what, alien_ml_ffi_last_error());
        g_st_fail++;
    }
}

/* Sends one V1 line and returns the response length; the response is NUL-terminated in out. */
static int32_t st_rpc(RtFfiState *st, const char *line, char *out, size_t cap, uint64_t *n) {
    *n = 0;
    int32_t rc = alien_ml_ffi_rpc(st, line, strlen(line), out, cap - 1, n);
    out[*n < cap ? *n : cap - 1] = '\0';
    return rc;
}

/* Runs an op line and parses the single handle of "OK <id> <h>". */
static uint64_t st_op(RtFfiState *st, const char *line) {
    char out[256];
    uint64_t n = 0;
    if (st_rpc(st, line, out, sizeof(out), &n) != RT_FFI_OK || strncmp(out, "OK ", 3) != 0) {
        fprintf(stderr, "[FAIL] op %s -> %s\n", line, out);
        g_st_fail++;
        return 0;
    }
    const char *p = strchr(out + 3, ' ');
    return p ? strtoull(p + 1, NULL, 10) : 0;
}

/* Process-wide DLPack counters as one struct for compact checks. */
typedef struct {
    int64_t live, detached, detached_bytes;
} StDl;

static StDl st_dl(void) {
    StDl d = {-1, -1, -1};
    alien_ml_ffi_dlpack_stats(&d.live, &d.detached, &d.detached_bytes);
    return d;
}

/* Writes a scratch file path under TMPDIR (or /tmp) into buf. */
static void st_tmp_path(char *buf, size_t cap, const char *tag) {
    const char *tmpdir = getenv("TMPDIR");
    snprintf(buf, cap, "%s/rt_ffi_selftest_%s_%d_XXXXXX", (tmpdir && tmpdir[0] == '/') ? tmpdir : "/tmp", tag,
             (int)getpid());
}

typedef struct {
    RtFfiState *st;
    int tid;
    int iters;
    int errors;
} StWorker;

/* Concurrent caller: every iteration uploads, runs EW_BINARY via alien_ml_ffi_rpc, downloads, and frees. */
static void *st_worker(void *arg) {
    StWorker *w = (StWorker *)arg;
    float a[64], b[64], c[64];
    char line[160], out[256];
    for (int it = 0; it < w->iters; ++it) {
        for (int i = 0; i < 64; ++i) {
            a[i] = (float)(w->tid * 1000 + it + i);
            b[i] = 0.5f * (float)i;
        }
        uint64_t ha = 0, hb = 0, hc = 0, n = 0;
        int64_t got = 0;
        if (alien_ml_ffi_upload_f32(w->st, a, 64, &ha) != RT_FFI_OK || alien_ml_ffi_upload_f32(w->st, b, 64, &hb) != RT_FFI_OK) {
            w->errors++;
            continue;
        }
        snprintf(line, sizeof(line), "V1 %d EW_BINARY add %" PRIu64 " %" PRIu64, it + 1, ha, hb);
        if (st_rpc(w->st, line, out, sizeof(out), &n) == RT_FFI_OK && strncmp(out, "OK ", 3) == 0) {
            hc = strtoull(strchr(out + 3, ' ') + 1, NULL, 10);
            if (alien_ml_ffi_download_f32(w->st, hc, c, 64, &got) != RT_FFI_OK || got != 64) w->errors++;
            for (int i = 0; i < 64; ++i) {
                if (c[i] != a[i] + b[i]) {
                    w->errors++;
                    break;
                }
            }
            if (alien_ml_ffi_free(w->st, hc) != RT_FFI_OK) w->errors++;
        } else {
            w->errors++;
        }
        if (alien_ml_ffi_free(w->st, ha) != RT_FFI_OK || alien_ml_ffi_free(w->st, hb) != RT_FFI_OK) w->errors++;
    }
    return NULL;
}

_Static_assert(RT_MAX_KERNELS == 4096 && RT_PLAN_MAX_IO == 4096 && RT_PLAN_MAX_OPS == 16384,
               "large-plan runtime capacities");

/* Concurrent callers on one session (TSan checks mutex discipline; sequential public-API checks
 * st_session, st_mmap_truncated, st_large_plan, st_large_batch, st_dlpack_mode, st_dlpack_edges,
 * and st_bmm_ex live in tests/ml/m17_ffi_rt_public_{cabi,ffi}_test.aln). */
static void st_concurrent_session(void) {
    RtFfiState *st = alien_ml_ffi_create("cpu", 2);
    st_check(st != NULL, "concurrent session create");
    if (!st) return;
    pthread_t th[4];
    StWorker ws[4];
    for (int t = 0; t < 4; ++t) {
        ws[t] = (StWorker){st, t, 150, 0};
        pthread_create(&th[t], NULL, st_worker, &ws[t]);
    }
    int werr = 0;
    for (int t = 0; t < 4; ++t) {
        pthread_join(th[t], NULL);
        werr += ws[t].errors;
    }
    st_check(werr == 0, "concurrent callers see consistent results");
    int64_t ah = -1, ab = -1, abl = -1;
    st_check(alien_ml_ffi_stats(st, &ah, &ab, &abl) == RT_FFI_OK && ah == 0 && ab == 0 && abl == 0,
             "concurrent session zero leaks");
    st_check(alien_ml_ffi_destroy(st) == RT_FFI_OK, "concurrent session destroy");
}

/* Deleter thread of st_dlpack_race: drops exports handed over by the main thread. */
typedef struct {
    pthread_mutex_t mu;
    pthread_cond_t cv;
    RtDLManagedTensor *q[64];
    int head, tail;
    bool done;
} StDlQueue;

static void *st_dl_deleter_thread(void *arg) {
    StDlQueue *dq = (StDlQueue *)arg;
    for (;;) {
        pthread_mutex_lock(&dq->mu);
        while (dq->head == dq->tail && !dq->done) pthread_cond_wait(&dq->cv, &dq->mu);
        if (dq->head == dq->tail && dq->done) {
            pthread_mutex_unlock(&dq->mu);
            return NULL;
        }
        RtDLManagedTensor *mt = dq->q[dq->head % 64];
        dq->head++;
        pthread_cond_broadcast(&dq->cv);
        pthread_mutex_unlock(&dq->mu);
        const float *p = (const float *)mt->dl_tensor.data;
        volatile float sink = p[0] + p[63];
        (void)sink;
        mt->deleter(mt);
    }
}

/* Races deleters on another thread against FREE / EPOCH_POP on the dispatch side (TSan checks the
 * reference protocol, ASan the frees): both orders of "last export" and "slot gone" occur. */
static void st_dlpack_race(void) {
    RtFfiState *st = alien_ml_ffi_create("cpu", 2);
    st_check(st != NULL, "H1 race: create");
    if (!st) return;
    StDlQueue dq;
    memset(&dq, 0, sizeof(dq));
    pthread_mutex_init(&dq.mu, NULL);
    pthread_cond_init(&dq.cv, NULL);
    pthread_t th;
    pthread_create(&th, NULL, st_dl_deleter_thread, &dq);
#if defined(RT_HAS_ASAN) || defined(RT_HAS_TSAN)
    const int iters = 2000;
#else
    const int iters = 20000;
#endif
    float x[64];
    for (int i = 0; i < 64; ++i) x[i] = (float)i;
    int64_t shp[1] = {64};
    int errors = 0;
    for (int it = 0; it < iters; ++it) {
        uint64_t h = 0;
        RtDLManagedTensor *mt = NULL;
        if (alien_ml_ffi_upload_f32(st, x, 64, &h) != RT_FFI_OK || alien_ml_ffi_dlpack_export(st, h, 1, shp, &mt) != RT_FFI_OK) {
            errors++;
            continue;
        }
        pthread_mutex_lock(&dq.mu);
        while (dq.tail - dq.head >= 64) pthread_cond_wait(&dq.cv, &dq.mu);
        dq.q[dq.tail % 64] = mt;
        dq.tail++;
        pthread_cond_broadcast(&dq.cv);
        pthread_mutex_unlock(&dq.mu);
        if (alien_ml_ffi_free(st, h) != RT_FFI_OK) errors++;
    }
    pthread_mutex_lock(&dq.mu);
    dq.done = true;
    pthread_cond_broadcast(&dq.cv);
    pthread_mutex_unlock(&dq.mu);
    pthread_join(th, NULL);
    StDl d = st_dl();
    st_check(errors == 0 && d.live == 0 && d.detached == 0, "H1 deleters racing FREE on another thread leave nothing behind");
    st_check(alien_ml_ffi_destroy(st) == RT_FFI_OK, "H1 race: destroy");
    pthread_cond_destroy(&dq.cv);
    pthread_mutex_destroy(&dq.mu);
}

/* ---------------------------------------------------------------------------
 * M1: SHM_* verbs are refused in-process whatever the request id looks like
 * --------------------------------------------------------------------------- */

/* Runs line through handle_line directly (bypassing alien_ml_ffi_rpc's pre-check) into a malloc'd buffer of
 * exactly cap bytes, the shape of the reported heap overflow; returns the captured length. */
static size_t st_handle_line_direct(RtFfiState *handle, const char *line, char *buf, uint32_t cap, bool *overflow) {
    RtState *st = NULL;
    if (ffi_enter(handle, false, &st) != RT_FFI_OK) return 0;
    char tmp[256];
    snprintf(tmp, sizeof(tmp), "%s", line);
    ffi_capture_begin(st, buf, cap);
    (void)handle_line(st, -1, tmp);
    *overflow = st->shm_resp_overflow;
    size_t n = st->shm_resp_pos;
    ffi_capture_end(st);
    (void)ffi_leave(RT_FFI_OK);
    return n;
}

/* White-box M1 bypass check (public SHM_* refusal & M2 ABA retired to m18_ffi_rt_cpu_selftest_cabi_test.aln):
 * verifies handle_line itself refuses SHM_* in-process even when alien_ml_ffi_rpc's pre-check is bypassed. */
static void st_shm_verbs_direct_bypass(void) {
    RtFfiState *st = alien_ml_ffi_create("cpu", 2);
    st_check(st != NULL, "M1 bypass create");
    if (!st) return;
    const char *zero_id = "V1 00000000000000000000000000000007 SHM_ENTER";
    char *buf40 = (char *)malloc(40);
    bool ovf = false;
    size_t dn = st_handle_line_direct(st, zero_id, buf40, 40, &ovf);
    st_check(dn <= 40 && ovf, "M1 handle_line refuses SHM_ENTER of an in-process session without touching out+48");
    free(buf40);
    char big[512];
    ovf = true;
    dn = st_handle_line_direct(st, "V1 3 SHM_INIT 65536", big, sizeof(big), &ovf);
    st_check(!ovf && dn > 0 && strncmp(big, "ERR 3 0 ERR_UNSUPPORTED ", 24) == 0,
             "M1 handle_line refuses SHM_INIT of an in-process session");
    st_check(alien_ml_ffi_destroy(st) == RT_FFI_OK, "M1 bypass destroy");
}

/* ---------------------------------------------------------------------------
 * M3: SA_SIGINFO SIGBUS chaining, recovery after chaining, uninstall on destroy
 * --------------------------------------------------------------------------- */

static sigjmp_buf g_st_bus_jb;
static volatile sig_atomic_t g_st_bus_code = 0;
static void *volatile g_st_bus_addr = NULL;

/* The host's own SIGBUS handler: records the kernel's siginfo and jumps back to the probe. */
static void st_host_bus_handler(int sig, siginfo_t *si, void *uc) {
    (void)sig;
    (void)uc;
    g_st_bus_code = si ? si->si_code : -999;
    g_st_bus_addr = si ? si->si_addr : NULL;
    siglongjmp(g_st_bus_jb, 1);
}

/* Touches a page past the end of a truncated file mapping; true when the host handler saw that exact
 * fault (BUS_ADRERR at the touched address) rather than a re-raised copy. */
static bool st_host_fault(void) {
    char path[PATH_MAX];
    st_tmp_path(path, sizeof(path), "bus");
    int fd = mkstemp(path);
    if (fd < 0 || ftruncate(fd, 8192) != 0) return false;
    volatile unsigned char *p = (volatile unsigned char *)mmap(NULL, 8192, PROT_READ, MAP_SHARED, fd, 0);
    bool ok = false;
    if (p != MAP_FAILED && ftruncate(fd, 0) == 0) {
        g_st_bus_code = 0;
        g_st_bus_addr = NULL;
        volatile bool faulted = false;
        if (sigsetjmp(g_st_bus_jb, 1) == 0) {
            (void)p[4096];
        } else {
            faulted = true;
        }
        ok = faulted && g_st_bus_code == BUS_ADRERR && g_st_bus_addr == (void *)(p + 4096);
    }
    if (p != MAP_FAILED) munmap((void *)p, 8192);
    close(fd);
    unlink(path);
    return ok;
}

/* Opens a 64-float mapping, truncates its file, and checks that both the V1 DOWNLOAD_INLINE verb and the
 * typed C download report ERR_IO instead of dying on SIGBUS. */
static bool st_runtime_fault(RtFfiState *st) {
    char path[PATH_MAX];
    st_tmp_path(path, sizeof(path), "rtbus");
    int fd = mkstemp(path);
    if (fd < 0 || ftruncate(fd, 256) != 0) return false;
    char line[PATH_MAX + 64], out[512];
    uint64_t n = 0;
    snprintf(line, sizeof(line), "V1 1 TBE_MMAP_OPEN %s f32 64", path);
    uint64_t h = st_op(st, line);
    bool ok = h != 0 && ftruncate(fd, 0) == 0;
    close(fd);
    snprintf(line, sizeof(line), "V1 2 DOWNLOAD_INLINE %" PRIu64, h);
    ok = ok && st_rpc(st, line, out, sizeof(out), &n) == RT_FFI_OK && strstr(out, "ERR_IO") != NULL;
    float buf[64];
    uint64_t nb = 0;
    ok = ok && alien_ml_ffi_download(st, h, buf, sizeof(buf), &nb) == RT_FFI_E_RPC &&
         strncmp(alien_ml_ffi_last_error(), "ERR_IO ", 7) == 0;
    if (h != 0) alien_ml_ffi_free(st, h);
    unlink(path);
    return ok;
}

static volatile sig_atomic_t g_st_mask_hits = 0;
static volatile sig_atomic_t g_st_mask_usr1_blocked = 0;

/* Returning host SIGBUS handler that checks whether host sa_mask blocked SIGUSR1 on entry. */
static void st_host_bus_mask_handler(int sig, siginfo_t *si, void *uc) {
    (void)sig;
    (void)si;
    (void)uc;
    sigset_t m;
    sigemptyset(&m);
    if (sigprocmask(SIG_SETMASK, NULL, &m) == 0 && sigismember(&m, SIGUSR1) == 1)
        g_st_mask_usr1_blocked = 1;
    g_st_mask_hits++;
}

static volatile sig_atomic_t g_st_repl_bus_hits = 0;

static void st_replacement_host_bus(int sig, siginfo_t *si, void *uc) {
    (void)sig;
    (void)si;
    (void)uc;
    g_st_repl_bus_hits = g_st_repl_bus_hits + 1;
}

/* Verifies in-process FFI SAFETENSORS_OPEN/LOAD/CLOSE, per-owner RtState & PathGuard cleanup,
 * rt_st_guarded_copy[_rows] SIGBUS recovery, host sa_mask chaining, rt_lt_tune_scratch_cap(),
 * and fork() child drop of inherited safetensors FDs / side-table capacity (all 64 contexts). */
static void st_safetensors_sigbus(void) {
    struct sigaction host, saved, cur;
    memset(&host, 0, sizeof(host));
    host.sa_sigaction = st_host_bus_handler;
    host.sa_flags = SA_SIGINFO;
    sigemptyset(&host.sa_mask);
    sigaction(SIGBUS, &host, &saved);

    char path[PATH_MAX];
    st_tmp_path(path, sizeof(path), "stffi");
    int fd = mkstemp(path);
    st_check(fd >= 0, "ST-FFI create temp safetensors file");
    if (fd >= 0) {
        const char *hdr = "{\"w\":{\"dtype\":\"F32\",\"shape\":[2,3],\"data_offsets\":[0,24]}}";
        uint64_t hlen = (uint64_t)strlen(hdr);
        const float vals[6] = {1.25f, -2.5f, 3.75f, 4.0f, 5.5f, -6.25f};
        bool w_ok = write(fd, &hlen, 8) == 8 && write(fd, hdr, hlen) == (ssize_t)hlen &&
                    write(fd, vals, sizeof(vals)) == (ssize_t)sizeof(vals);
        close(fd);
        st_check(w_ok, "ST-FFI write minimal safetensors");

        RtFfiState *s1 = alien_ml_ffi_gpu_create("cpu", 0, 2);
        RtFfiState *s2 = alien_ml_ffi_gpu_create("cpu", 0, 2);
        st_check(s1 != NULL && s2 != NULL, "ST-FFI create two contexts");
        if (s1 && s2) {
            char line[PATH_MAX + 64], out[512];
            uint64_t n = 0;
            snprintf(line, sizeof(line), "V1 2 SAFETENSORS_OPEN %s", path);
            uint64_t fid1 = st_op(s1, line);
            uint64_t fid2 = st_op(s2, line);
            st_check(fid1 != 0 && fid2 != 0, "ST-FFI open in two contexts");
            snprintf(line, sizeof(line), "V1 3 SAFETENSORS_LOAD %" PRIu64 " w f32", fid1);
            uint64_t h1 = st_op(s1, line);
            st_check(h1 != 0, "ST-FFI load in s1");
            sigaction(SIGBUS, NULL, &cur);
            st_check((cur.sa_flags & SA_SIGINFO) && cur.sa_sigaction == rt_sigbus_handler,
                     "ST-FFI SAFETENSORS_LOAD uses chaining rt_sigbus_handler");
            st_check(st_host_fault(), "ST-FFI unarmed host SIGBUS chains after SAFETENSORS_LOAD");

            /* Direct SIGBUS fault probe on rt_st_guarded_copy & rt_st_guarded_copy_rows (fail-closed). */
            char bpath[PATH_MAX];
            st_tmp_path(bpath, sizeof(bpath), "stbus");
            int bfd = mkstemp(bpath);
            st_check(bfd >= 0, "ST-FFI create temp SIGBUS fault file");
            bool bok = bfd >= 0 && ftruncate(bfd, 8192) == 0;
            uint8_t *mp = bok ? (uint8_t *)mmap(NULL, 8192, PROT_READ, MAP_SHARED, bfd, 0) : MAP_FAILED;
            st_check(mp != MAP_FAILED, "ST-FFI mmap temp SIGBUS fault file");
            if (mp != MAP_FAILED) {
                bok = ftruncate(bfd, 0) == 0;
                uint8_t tmp[64];
                st_check(bok && !rt_st_guarded_copy(tmp, mp + 4096, sizeof(tmp)),
                         "ST-FFI rt_st_guarded_copy catches SIGBUS cleanly");
                st_check(bok && !rt_st_guarded_copy_rows(tmp, 16, mp + 4096, 16, 16, 4),
                         "ST-FFI rt_st_guarded_copy_rows catches SIGBUS cleanly");
                munmap(mp, 8192);
            }
            if (bfd >= 0) {
                close(bfd);
                unlink(bpath);
            }
            st_check(st_host_fault(), "ST-FFI host SIGBUS still chains after guarded_copy faults");

            /* Per-owner PathGuard session-file isolation (same relative leaf across two owners: 2 -> 1 -> 0). */
            char d1[PATH_MAX], d2[PATH_MAX], f1[PATH_MAX + 32], f2[PATH_MAX + 32];
            st_tmp_path(d1, sizeof(d1), "pgd1");
            st_tmp_path(d2, sizeof(d2), "pgd2");
            bool dok = mkdtemp(d1) != NULL && mkdtemp(d2) != NULL;
            st_check(dok, "ST-FFI create two temp session dirs for PathGuard isolation");
            if (dok) {
                int dfd1 = open(d1, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
                int dfd2 = open(d2, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
                st_check(dfd1 >= 0 && dfd2 >= 0, "ST-FFI open session dir fds");
                if (dfd1 >= 0 && dfd2 >= 0) {
                    ffi_lock();
                    FfiCtxSlot *sl1 = ffi_find_slot(s1);
                    FfiCtxSlot *sl2 = ffi_find_slot(s2);
                    if (sl1 && sl2) {
                        if (sl1->st->dir_fd >= 0) close(sl1->st->dir_fd);
                        if (sl1->st->session_dir[0] != '\0') (void)rmdir(sl1->st->session_dir);
                        sl1->st->dir_fd = dfd1;
                        snprintf(sl1->st->session_dir, sizeof(sl1->st->session_dir), "%s", d1);
                        if (sl2->st->dir_fd >= 0) close(sl2->st->dir_fd);
                        if (sl2->st->session_dir[0] != '\0') (void)rmdir(sl2->st->session_dir);
                        sl2->st->dir_fd = dfd2;
                        snprintf(sl2->st->session_dir, sizeof(sl2->st->session_dir), "%s", d2);
                    }
                    ffi_unlock();
                    uint64_t ha1 = 0, ha2 = 0;
                    st_check(alien_ml_ffi_upload(s1, 0, vals, 6, &ha1) == RT_FFI_OK &&
                             alien_ml_ffi_upload(s2, 0, vals, 6, &ha2) == RT_FFI_OK,
                             "ST-FFI upload save tensors");
                    uint64_t w1 = st_op(s1, "V1 10 SAFETENSORS_SAVE_BEGIN same.safetensors");
                    uint64_t w2 = st_op(s2, "V1 10 SAFETENSORS_SAVE_BEGIN same.safetensors");
                    st_check(w1 != 0 && w2 != 0, "ST-FFI SAVE_BEGIN same relative leaf in both owners");
                    snprintf(line, sizeof(line), "V1 11 SAFETENSORS_SAVE_ADD %" PRIu64 " w:2x3 %" PRIu64, w1, ha1);
                    st_check(st_rpc(s1, line, out, sizeof(out), &n) == RT_FFI_OK && strncmp(out, "OK ", 3) == 0,
                             "ST-FFI SAVE_ADD s1");
                    snprintf(line, sizeof(line), "V1 11 SAFETENSORS_SAVE_ADD %" PRIu64 " w:2x3 %" PRIu64, w2, ha2);
                    st_check(st_rpc(s2, line, out, sizeof(out), &n) == RT_FFI_OK && strncmp(out, "OK ", 3) == 0,
                             "ST-FFI SAVE_ADD s2");
                    snprintf(line, sizeof(line), "V1 12 SAFETENSORS_SAVE_COMMIT %" PRIu64, w1);
                    st_check(st_rpc(s1, line, out, sizeof(out), &n) == RT_FFI_OK && strncmp(out, "OK ", 3) == 0,
                             "ST-FFI SAVE_COMMIT s1");
                    snprintf(line, sizeof(line), "V1 12 SAFETENSORS_SAVE_COMMIT %" PRIu64, w2);
                    st_check(st_rpc(s2, line, out, sizeof(out), &n) == RT_FFI_OK && strncmp(out, "OK ", 3) == 0,
                             "ST-FFI SAVE_COMMIT s2");
                    snprintf(f1, sizeof(f1), "%s/same.safetensors", d1);
                    snprintf(f2, sizeof(f2), "%s/same.safetensors", d2);
                    struct stat sb;
                    st_check(g_rt_pg_nsess == 2 && stat(f1, &sb) == 0 && stat(f2, &sb) == 0,
                             "ST-FFI PathGuard tracks 2 owners for same relative leaf");

                    /* Destroy s1: 2 -> 1, d1/same.safetensors unlinked, d2/same.safetensors intact. */
                    st_check(alien_ml_ffi_destroy(s1) == RT_FFI_OK, "ST-FFI destroy s1");
                    s1 = NULL;
                    st_check(g_rt_pg_nsess == 1 && stat(f1, &sb) != 0 && stat(f2, &sb) == 0,
                             "ST-FFI s1 destroy sweeps only s1 leaf (2 -> 1)");
                    uint64_t r2 = st_op(s2, "V1 13 SAFETENSORS_OPEN same.safetensors");
                    st_check(r2 != 0, "ST-FFI s2 still opens its own relative same.safetensors");
                    snprintf(line, sizeof(line), "V1 14 SAFETENSORS_LOAD %" PRIu64 " w f32", r2);
                    uint64_t rh2 = st_op(s2, line);
                    float rgot[6] = {0};
                    uint64_t rnb = 0;
                    st_check(rh2 != 0 && alien_ml_ffi_download(s2, rh2, rgot, sizeof(rgot), &rnb) == RT_FFI_OK &&
                             rnb == sizeof(rgot) && memcmp(rgot, vals, sizeof(vals)) == 0,
                             "ST-FFI s2 loads exact values from its relative same.safetensors");
                    snprintf(line, sizeof(line), "V1 15 SAFETENSORS_CLOSE %" PRIu64, r2);
                    (void)st_rpc(s2, line, out, sizeof(out), &n);

                    /* Check s2's original fid2 still works after s1 destroy too. */
                    snprintf(line, sizeof(line), "V1 16 SAFETENSORS_LOAD %" PRIu64 " w f32", fid2);
                    uint64_t h2 = st_op(s2, line);
                    float got[6] = {0};
                    uint64_t nb = 0;
                    st_check(h2 != 0 && alien_ml_ffi_download(s2, h2, got, sizeof(got), &nb) == RT_FFI_OK &&
                             nb == sizeof(got) && memcmp(got, vals, sizeof(vals)) == 0,
                             "ST-FFI s2 keeps loading exact values after s1 destroy");
                    snprintf(line, sizeof(line), "V1 17 SAFETENSORS_CLOSE %" PRIu64, fid2);
                    st_check(st_rpc(s2, line, out, sizeof(out), &n) == RT_FFI_OK && strncmp(out, "OK ", 3) == 0,
                             "ST-FFI close fid2");

                    /* Destroy s2: 1 -> 0, d2/same.safetensors unlinked. */
                    st_check(alien_ml_ffi_destroy(s2) == RT_FFI_OK, "ST-FFI destroy s2");
                    s2 = NULL;
                    st_check(g_rt_pg_nsess == 0 && stat(f2, &sb) != 0,
                             "ST-FFI s2 destroy sweeps s2 leaf (1 -> 0)");
                } else {
                    if (dfd1 >= 0) close(dfd1);
                    if (dfd2 >= 0) close(dfd2);
                }
                rmdir(d1);
                rmdir(d2);
            }
        }
        if (s1) alien_ml_ffi_destroy(s1);
        if (s2) alien_ml_ffi_destroy(s2);
        sigaction(SIGBUS, NULL, &cur);
        st_check((cur.sa_flags & SA_SIGINFO) && cur.sa_sigaction == st_host_bus_handler,
                 "ST-FFI destroy last context restores host SIGBUS handler");

        /* Host sa_mask preservation probe: host handler specifies SIGUSR1 in sa_mask. */
        {
            sigset_t orig_mask, after_mask, unblk;
            sigemptyset(&unblk);
            sigaddset(&unblk, SIGUSR1);
            sigprocmask(SIG_UNBLOCK, &unblk, &orig_mask);
            struct sigaction mhost, msaved;
            memset(&mhost, 0, sizeof(mhost));
            mhost.sa_sigaction = st_host_bus_mask_handler;
            mhost.sa_flags = SA_SIGINFO;
            sigemptyset(&mhost.sa_mask);
            sigaddset(&mhost.sa_mask, SIGUSR1);
            sigaction(SIGBUS, &mhost, &msaved);

            RtFfiState *sm = alien_ml_ffi_gpu_create("cpu", 0, 2);
            st_check(sm != NULL, "ST-FFI sa_mask create context");
            if (sm) {
                char line[PATH_MAX + 64];
                snprintf(line, sizeof(line), "V1 1 SAFETENSORS_OPEN %s", path);
                uint64_t fm = st_op(sm, line);
                snprintf(line, sizeof(line), "V1 2 SAFETENSORS_LOAD %" PRIu64 " w f32", fm);
                uint64_t hm = st_op(sm, line);
                st_check(fm != 0 && hm != 0, "ST-FFI sa_mask load installs rt_sigbus_handler");
                g_st_mask_hits = 0;
                g_st_mask_usr1_blocked = 0;
                raise(SIGBUS);
                sigemptyset(&after_mask);
                sigprocmask(SIG_SETMASK, NULL, &after_mask);
                st_check(g_st_mask_hits == 1 && g_st_mask_usr1_blocked == 1,
                         "ST-FFI chained host handler sees SIGUSR1 blocked per host sa_mask");
                st_check(sigismember(&after_mask, SIGUSR1) == 0,
                         "ST-FFI thread signal mask restored after chained host handler returns");
                st_check(alien_ml_ffi_destroy(sm) == RT_FFI_OK, "ST-FFI sa_mask destroy context");
            }
            sigaction(SIGBUS, &msaved, NULL);
            sigprocmask(SIG_SETMASK, &orig_mask, NULL);
        }

        /* Fork child drops inherited safetensors FDs & side-table slots (opens all 64 contexts cleanly). */
        {
            RtFfiState *p1 = alien_ml_ffi_gpu_create("cpu", 0, 2);
            RtFfiState *p2 = alien_ml_ffi_gpu_create("cpu", 0, 2);
            st_check(p1 != NULL && p2 != NULL, "ST-FFI fork parent create two contexts");
            char line[PATH_MAX + 64];
            snprintf(line, sizeof(line), "V1 1 SAFETENSORS_OPEN %s", path);
            uint64_t pf1 = p1 ? st_op(p1, line) : 0;
            uint64_t pf2 = p2 ? st_op(p2, line) : 0;
            st_check(pf1 != 0 && pf2 != 0, "ST-FFI fork parent open safetensors in both contexts");
            pid_t pid = fork();
            st_check(pid >= 0, "ST-FFI fork() succeeds");
            if (pid == 0) {
                RtFfiState *cs[RT_FFI_MAX_CONTEXTS];
                memset(cs, 0, sizeof(cs));
                bool ok = true;
                for (int i = 0; i < RT_FFI_MAX_CONTEXTS; ++i) {
                    cs[i] = alien_ml_ffi_gpu_create("cpu", 0, 2);
                    if (!cs[i]) { ok = false; break; }
                    uint64_t cf = st_op(cs[i], line);
                    if (cf == 0) { ok = false; break; }
                }
                for (int i = 0; i < RT_FFI_MAX_CONTEXTS; ++i) {
                    if (cs[i] && alien_ml_ffi_destroy(cs[i]) != RT_FFI_OK) ok = false;
                }
                _exit(ok ? 0 : 1);
            } else if (pid > 0) {
                int wstatus = 0;
                st_check(waitpid(pid, &wstatus, 0) == pid && WIFEXITED(wstatus) && WEXITSTATUS(wstatus) == 0,
                         "ST-FFI fork child drops inherited safetensors & opens all 64 contexts");
            }
            /* Parent's inherited handles must remain completely untouched and readable. */
            if (p1 && pf1) {
                snprintf(line, sizeof(line), "V1 2 SAFETENSORS_LOAD %" PRIu64 " w f32", pf1);
                uint64_t ph = st_op(p1, line);
                float pgot[6] = {0};
                uint64_t pnb = 0;
                st_check(ph != 0 && alien_ml_ffi_download(p1, ph, pgot, sizeof(pgot), &pnb) == RT_FFI_OK &&
                         pnb == sizeof(pgot) && memcmp(pgot, vals, sizeof(vals)) == 0,
                         "ST-FFI fork parent handle still loads exact values");
            }
            if (p1) alien_ml_ffi_destroy(p1);
            if (p2) alien_ml_ffi_destroy(p2);
        }

        /* Unit check for rt_lt_tune_scratch_cap() strict ASCII digit parsing & saturation clamp. */
        {
            const char *prev_env = getenv("ALIEN_ML_LT_TUNE_SCRATCH_MB");
            char saved_env[64] = {0};
            bool had_env = prev_env != NULL;
            if (had_env) snprintf(saved_env, sizeof(saved_env), "%s", prev_env);
            unsetenv("ALIEN_ML_LT_TUNE_SCRATCH_MB");
            st_check(rt_lt_tune_scratch_cap() == (size_t)128u * 1048576u, "LT-CAP unset -> 128 MiB");
            setenv("ALIEN_ML_LT_TUNE_SCRATCH_MB", "0", 1);
            st_check(rt_lt_tune_scratch_cap() == 0u, "LT-CAP 0 -> 0");
            setenv("ALIEN_ML_LT_TUNE_SCRATCH_MB", "256", 1);
            st_check(rt_lt_tune_scratch_cap() == (size_t)256u * 1048576u, "LT-CAP 256 -> 256 MiB");
            setenv("ALIEN_ML_LT_TUNE_SCRATCH_MB", "2048", 1);
            st_check(rt_lt_tune_scratch_cap() == (size_t)2048u * 1048576u, "LT-CAP 2048 -> 2048 MiB");
            setenv("ALIEN_ML_LT_TUNE_SCRATCH_MB", "4096", 1);
            st_check(rt_lt_tune_scratch_cap() == (size_t)2048u * 1048576u, "LT-CAP 4096 saturates to 2048 MiB");
            setenv("ALIEN_ML_LT_TUNE_SCRATCH_MB", "999999999999999999999999", 1);
            st_check(rt_lt_tune_scratch_cap() == (size_t)2048u * 1048576u, "LT-CAP huge saturates to 2048 MiB");
            setenv("ALIEN_ML_LT_TUNE_SCRATCH_MB", " 256", 1);
            st_check(rt_lt_tune_scratch_cap() == (size_t)128u * 1048576u, "LT-CAP leading space rejected -> 128 MiB");
            setenv("ALIEN_ML_LT_TUNE_SCRATCH_MB", "+256", 1);
            st_check(rt_lt_tune_scratch_cap() == (size_t)128u * 1048576u, "LT-CAP leading plus rejected -> 128 MiB");
            setenv("ALIEN_ML_LT_TUNE_SCRATCH_MB", "-1", 1);
            st_check(rt_lt_tune_scratch_cap() == (size_t)128u * 1048576u, "LT-CAP negative rejected -> 128 MiB");
            if (had_env) setenv("ALIEN_ML_LT_TUNE_SCRATCH_MB", saved_env, 1);
            else unsetenv("ALIEN_ML_LT_TUNE_SCRATCH_MB");
        }

        /* Fail-closed guard install check: if rt_sigbus_init() fails, guarded copies fail without touching src. */
        {
            uint8_t tmp[64] = {0};
            atomic_store_explicit(&g_rt_sigbus_fail_init, true, memory_order_release);
            st_check(!rt_sigbus_init(), "ST-FFI rt_sigbus_init returns false on install failure");
            st_check(!rt_st_guarded_copy(tmp, NULL, 16),
                     "ST-FFI rt_st_guarded_copy fails closed without dereferencing src when guard install fails");
            st_check(!rt_st_guarded_copy_rows(tmp, 16, NULL, 16, 16, 2),
                     "ST-FFI rt_st_guarded_copy_rows fails closed without dereferencing src when guard install fails");
            st_check(!ffi_host_copy_guarded(FFI_COPY_BYTES, tmp, NULL, 16),
                     "ST-FFI ffi_host_copy_guarded fails closed without dereferencing src when guard install fails");
            atomic_store_explicit(&g_rt_sigbus_fail_init, false, memory_order_release);
        }

        /* Chain deduplication across 50 install/uninstall cycles with stirred stack bytes. */
        {
            struct sigaction dhost, dsaved;
            memset(&dhost, 0, sizeof(dhost));
            dhost.sa_sigaction = st_host_bus_mask_handler;
            dhost.sa_flags = SA_SIGINFO | SA_NODEFER;
            sigemptyset(&dhost.sa_mask);
            sigaddset(&dhost.sa_mask, SIGUSR1);
            sigaction(SIGBUS, &dhost, &dsaved);

            size_t before = 0, after = 0;
            pthread_mutex_lock(&g_rt_sigbus_mu);
            for (RtSigbusChain *c = g_rt_sigbus_chains; c != NULL; c = c->next) before++;
            pthread_mutex_unlock(&g_rt_sigbus_mu);

            bool all_ok = true;
            for (int iter = 0; iter < 50; ++iter) {
                volatile uint8_t stir[512];
                for (size_t k = 0; k < sizeof(stir); ++k) stir[k] = (uint8_t)((iter * 37 + (int)k) & 0xff);
                (void)stir[0];
                if (!rt_sigbus_init()) all_ok = false;
                if (!rt_sigbus_uninstall()) all_ok = false;
            }

            pthread_mutex_lock(&g_rt_sigbus_mu);
            for (RtSigbusChain *c = g_rt_sigbus_chains; c != NULL; c = c->next) after++;
            pthread_mutex_unlock(&g_rt_sigbus_mu);

            sigaction(SIGBUS, &dsaved, NULL);
            st_check(all_ok && (after == before + 1),
                     "ST-FFI 50 rt_sigbus_init/uninstall cycles deduplicate normalized sa_mask into 1 chain node");
        }

        /* Displaced SIGBUS handler detection: host replaces SIGBUS without chaining -> fail closed,
         * never clobber host handler, resume cleanly once our guard is restored. */
        {
            st_check(rt_sigbus_init(), "ST-FFI displaced probe: initial rt_sigbus_init succeeds");
            struct sigaction repl, prev_guard, live;
            memset(&repl, 0, sizeof(repl));
            repl.sa_sigaction = st_replacement_host_bus;
            repl.sa_flags = SA_SIGINFO;
            sigemptyset(&repl.sa_mask);
            g_st_repl_bus_hits = 0;
            st_check(sigaction(SIGBUS, &repl, &prev_guard) == 0,
                     "ST-FFI displaced probe: host replaces SIGBUS without chaining");
            st_check(!rt_sigbus_init(),
                     "ST-FFI displaced probe: rt_sigbus_init returns false when displaced");
            memset(&live, 0, sizeof(live));
            sigaction(SIGBUS, NULL, &live);
            st_check((live.sa_flags & SA_SIGINFO) && live.sa_sigaction == st_replacement_host_bus,
                     "ST-FFI displaced probe: rt_sigbus_init does not clobber replacement host handler");
            uint8_t tmp[64] = {0};
            st_check(!rt_st_guarded_copy(tmp, NULL, 16),
                     "ST-FFI displaced probe: rt_st_guarded_copy fails closed without touching src");
            st_check(!rt_st_guarded_copy_rows(tmp, 16, NULL, 16, 16, 2),
                     "ST-FFI displaced probe: rt_st_guarded_copy_rows fails closed without touching src");
            st_check(!ffi_host_copy_guarded(FFI_COPY_BYTES, tmp, NULL, 16),
                     "ST-FFI displaced probe: ffi_host_copy_guarded fails closed without touching src");
            st_check(g_st_repl_bus_hits == 0,
                     "ST-FFI displaced probe: replacement host handler was never invoked");
            st_check(!rt_sigbus_uninstall(),
                     "ST-FFI displaced probe: rt_sigbus_uninstall refuses to clobber replacement handler");
            memset(&live, 0, sizeof(live));
            sigaction(SIGBUS, NULL, &live);
            st_check((live.sa_flags & SA_SIGINFO) && live.sa_sigaction == st_replacement_host_bus,
                     "ST-FFI displaced probe: replacement host handler still intact after uninstall");
            st_check(sigaction(SIGBUS, &prev_guard, NULL) == 0,
                     "ST-FFI displaced probe: restore guard handler");
            st_check(rt_sigbus_init(),
                     "ST-FFI displaced probe: rt_sigbus_init resumes returning true after restore");
            st_check(rt_sigbus_uninstall(),
                     "ST-FFI displaced probe: clean uninstall succeeds after restore");
        }

        /* Multi-owner PathGuard session-file quota isolation: context A hitting 64 files must not starve context B. */
        {
            char qa_dir[PATH_MAX], qb_dir[PATH_MAX];
            st_tmp_path(qa_dir, sizeof(qa_dir), "pgqa");
            st_tmp_path(qb_dir, sizeof(qb_dir), "pgqb");
            bool qok = mkdtemp(qa_dir) != NULL && mkdtemp(qb_dir) != NULL;
            st_check(qok, "ST-FFI quota probe: create two temp session dirs");
            if (qok) {
                int da = open(qa_dir, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
                int db = open(qb_dir, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
                st_check(da >= 0 && db >= 0, "ST-FFI quota probe: open two session dir fds");
                if (da >= 0 && db >= 0) {
                    RtState *oa = (RtState *)calloc(1, sizeof(RtState));
                    RtState *ob = (RtState *)calloc(1, sizeof(RtState));
                    st_check(oa != NULL && ob != NULL, "ST-FFI quota probe: alloc owner states");
                    if (oa && ob) {
                        oa->dir_fd = da;
                        ob->dir_fd = db;
                        snprintf(oa->session_dir, sizeof(oa->session_dir), "%s", qa_dir);
                        snprintf(ob->session_dir, sizeof(ob->session_dir), "%s", qb_dir);
                        bool a64_ok = true;
                        for (int i = 0; i < RT_PG_MAX_SESSION_FILES; ++i) {
                            char leaf[32], tmpn[NAME_MAX + 1];
                            snprintf(leaf, sizeof(leaf), "f%d.safetensors", i);
                            RtPathRef ref;
                            const char *code = NULL, *msg = NULL;
                            if (!rt_pg_resolve(oa, leaf, true, &ref, &code, &msg)) { a64_ok = false; break; }
                            int tfd = rt_pg_create_tmp(&ref, (unsigned long long)(i + 1), tmpn, sizeof(tmpn));
                            if (tfd < 0) { rt_pg_release(&ref); a64_ok = false; break; }
                            close(tfd);
                            if (!rt_pg_commit_tmp(&ref, tmpn, &msg)) { rt_pg_release(&ref); a64_ok = false; break; }
                            rt_pg_release(&ref);
                        }
                        st_check(a64_ok, "ST-FFI quota probe: owner A commits 64 session files");
                        /* 65th file on owner A must fail with quota error. */
                        RtPathRef ref65;
                        const char *c65 = NULL, *m65 = NULL;
                        char tmp65[NAME_MAX + 1];
                        bool a65_rejected = false;
                        if (rt_pg_resolve(oa, "f64.safetensors", true, &ref65, &c65, &m65)) {
                            int tfd = rt_pg_create_tmp(&ref65, 65ull, tmp65, sizeof(tmp65));
                            if (tfd >= 0) {
                                close(tfd);
                                a65_rejected = !rt_pg_commit_tmp(&ref65, tmp65, &m65) &&
                                               m65 != NULL && strstr(m65, "too many files") != NULL;
                            }
                            rt_pg_release(&ref65);
                        }
                        st_check(a65_rejected, "ST-FFI quota probe: owner A 65th session file rejected by quota");
                        /* Owner B must still be able to commit its own session files cleanly. */
                        RtPathRef refb;
                        const char *cb = NULL, *mb = NULL;
                        char tmpb[NAME_MAX + 1];
                        bool b_ok = false;
                        if (rt_pg_resolve(ob, "b0.safetensors", true, &refb, &cb, &mb)) {
                            int tfd = rt_pg_create_tmp(&refb, 100ull, tmpb, sizeof(tmpb));
                            if (tfd >= 0) {
                                close(tfd);
                                b_ok = rt_pg_commit_tmp(&refb, tmpb, &mb);
                            }
                            rt_pg_release(&refb);
                        }
                        st_check(b_ok && g_rt_pg_nsess == (size_t)(RT_PG_MAX_SESSION_FILES + 1),
                                 "ST-FFI quota probe: owner B not starved when owner A is at 64");
                        rt_pg_cleanup_session(oa);
                        st_check(g_rt_pg_nsess == 1,
                                 "ST-FFI quota probe: cleanup A removes A's 64 entries and keeps B's 1");
                        rt_pg_cleanup_session(ob);
                        st_check(g_rt_pg_nsess == 0 && rt_pg_buckets_empty_locked(),
                                 "ST-FFI quota probe: cleanup B frees backing array with 0 leaks");

                        /* Fresh-context CKPT_ASYNC_* into session dir when g_rt_pg_sess_files == NULL
                         * (both sync_mode=1 and sync_mode=0) + multi-owner isolation with owner A at 64 files. */
                        uint64_t hb = 0;
                        int slot_b = rt_alloc_slot_ex(ob, DT_F32, 4, true, &hb, NULL, 0);
                        st_check(slot_b >= 0 && hb != 0, "ST-FFI CKPT_ASYNC probe: alloc tensor slot on owner B");
                        if (slot_b >= 0 && hb != 0) {
                            char payload[512], ecode[64], ebuf[256], hstr[32], fchk[PATH_MAX + 64];
                            snprintf(hstr, sizeof(hstr), "%" PRIu64, hb);
                            for (int sm = 1; sm >= 0; --sm) {
                                st_check(rt_pg_buckets_empty_locked() && g_rt_pg_nsess == 0,
                                         "ST-FFI CKPT_ASYNC fresh probe starts with g_rt_pg_sess_files == NULL");
                                char leaf[32], sflag[4], v1[4] = "V1", r1s[4] = "1", r2s[4] = "2", r3s[4] = "3", r4s[4] = "4";
                                char vb[24] = "CKPT_ASYNC_BEGIN", va[24] = "CKPT_ASYNC_ADD", vc[24] = "CKPT_ASYNC_COMMIT", vw[24] = "CKPT_ASYNC_WAIT";
                                char one[4] = "1", zero[4] = "0", wname[4] = "w";
                                snprintf(leaf, sizeof(leaf), "%s", sm ? "ckpt_sync.bin" : "ckpt_async.bin");
                                snprintf(sflag, sizeof(sflag), "%d", sm);
                                char *tb[9] = {v1, r1s, vb, leaf, one, zero, one, sflag, zero};
                                int r1 = rt_cuda_async_ckpt_try_dispatch(ob, vb, tb, 9, payload, sizeof(payload), ecode, ebuf, sizeof(ebuf));
                                uint64_t jid = (r1 == 1) ? strtoull(payload, NULL, 10) : 0;
                                char jstr[32] = {0};
                                snprintf(jstr, sizeof(jstr), "%" PRIu64, jid);
                                char *ta[6] = {v1, r2s, va, jstr, wname, hstr};
                                char *tc[4] = {v1, r3s, vc, jstr};
                                int r2 = (r1 == 1 && jid > 0) ? rt_cuda_async_ckpt_try_dispatch(ob, va, ta, 6, payload, sizeof(payload), ecode, ebuf, sizeof(ebuf)) : -1;
                                int r3 = (r2 == 1) ? rt_cuda_async_ckpt_try_dispatch(ob, vc, tc, 4, payload, sizeof(payload), ecode, ebuf, sizeof(ebuf)) : -1;
                                if (r3 == 1 && sm == 0 && jid > 0) {
                                    char *tw[4] = {v1, r4s, vw, jstr};
                                    r3 = rt_cuda_async_ckpt_try_dispatch(ob, vw, tw, 4, payload, sizeof(payload), ecode, ebuf, sizeof(ebuf));
                                }
                                snprintf(fchk, sizeof(fchk), "%s/%s", qb_dir, leaf);
                                struct stat csb;
                                st_check(r1 == 1 && r2 == 1 && r3 == 1 && g_rt_pg_nsess == 1 && stat(fchk, &csb) == 0,
                                         sm ? "ST-FFI CKPT_ASYNC sync_mode=1 on NULL backing array commits & registers"
                                            : "ST-FFI CKPT_ASYNC sync_mode=0 on NULL backing array commits & registers");
                                rt_pg_cleanup_session(ob);
                                st_check(g_rt_pg_nsess == 0 && rt_pg_buckets_empty_locked() && stat(fchk, &csb) != 0,
                                         "ST-FFI CKPT_ASYNC teardown removes session file & frees backing array");
                            }
                            /* Multi-owner CKPT_ASYNC: Owner A fills 64 files -> Owner B CKPT_ASYNC succeeds & cleans up. */
                            bool a_refill = true;
                            for (int i = 0; i < RT_PG_MAX_SESSION_FILES; ++i) {
                                char leaf[32], tmpn[NAME_MAX + 1];
                                snprintf(leaf, sizeof(leaf), "a%d.st", i);
                                RtPathRef ref;
                                const char *code = NULL, *msg = NULL;
                                if (!rt_pg_resolve(oa, leaf, true, &ref, &code, &msg)) { a_refill = false; break; }
                                int tfd = rt_pg_create_tmp(&ref, (unsigned long long)(i + 200), tmpn, sizeof(tmpn));
                                if (tfd < 0) { rt_pg_release(&ref); a_refill = false; break; }
                                close(tfd);
                                if (!rt_pg_commit_tmp(&ref, tmpn, &msg)) { rt_pg_release(&ref); a_refill = false; break; }
                                rt_pg_release(&ref);
                            }
                            char v1b[4] = "V1", r10[4] = "10", r11[4] = "11", r12[4] = "12", b_leaf[24] = "ckpt_owner_b.bin";
                            char vb2[24] = "CKPT_ASYNC_BEGIN", va2[24] = "CKPT_ASYNC_ADD", vc2[24] = "CKPT_ASYNC_COMMIT";
                            char two[4] = "2", one2[4] = "1", zero2[4] = "0", wname2[4] = "w";
                            char *tb2[9] = {v1b, r10, vb2, b_leaf, two, zero2, one2, one2, zero2};
                            int rb1 = rt_cuda_async_ckpt_try_dispatch(ob, vb2, tb2, 9, payload, sizeof(payload), ecode, ebuf, sizeof(ebuf));
                            uint64_t jid2 = (rb1 == 1) ? strtoull(payload, NULL, 10) : 0;
                            char jstr2[32] = {0};
                            snprintf(jstr2, sizeof(jstr2), "%" PRIu64, jid2);
                            char *ta2[6] = {v1b, r11, va2, jstr2, wname2, hstr};
                            char *tc2[4] = {v1b, r12, vc2, jstr2};
                            int rb2 = (rb1 == 1 && jid2 > 0) ? rt_cuda_async_ckpt_try_dispatch(ob, va2, ta2, 6, payload, sizeof(payload), ecode, ebuf, sizeof(ebuf)) : -1;
                            int rb3 = (rb2 == 1) ? rt_cuda_async_ckpt_try_dispatch(ob, vc2, tc2, 4, payload, sizeof(payload), ecode, ebuf, sizeof(ebuf)) : -1;
                            snprintf(fchk, sizeof(fchk), "%s/ckpt_owner_b.bin", qb_dir);
                            struct stat csb;
                            st_check(a_refill && rb1 == 1 && rb2 == 1 && rb3 == 1 &&
                                     g_rt_pg_nsess == (size_t)(RT_PG_MAX_SESSION_FILES + 1) && stat(fchk, &csb) == 0,
                                     "ST-FFI CKPT_ASYNC owner B succeeds & tracks while owner A holds 64 files");
                            rt_pg_cleanup_session(ob);
                            st_check(g_rt_pg_nsess == (size_t)RT_PG_MAX_SESSION_FILES && stat(fchk, &csb) != 0,
                                     "ST-FFI CKPT_ASYNC cleanup owner B removes B's checkpoint without touching A's 64");
                            rt_pg_cleanup_session(oa);
                            st_check(rt_pg_session_count() == 0 && rt_pg_buckets_empty_locked(),
                                     "ST-FFI CKPT_ASYNC cleanup owner A leaves 0 entries & NULL backing array");

                            /* Atomic quota reservation tests:
                             * Case 1: pending CKPT_ASYNC reserves slot #1 -> 63 safetensors commit, 64th fails,
                             *         then pending CKPT_ASYNC commits into its reserved slot (total 64, 0 leaked). */
                            char p_leaf[24] = "pending.ackpt", vab[24] = "CKPT_ASYNC_ABORT";
                            char *tbp[9] = {v1b, r10, vb2, p_leaf, two, zero2, one2, one2, zero2};
                            int rp1 = rt_cuda_async_ckpt_try_dispatch(ob, vb2, tbp, 9, payload, sizeof(payload), ecode, ebuf, sizeof(ebuf));
                            uint64_t jidp = (rp1 == 1) ? strtoull(payload, NULL, 10) : 0;
                            bool b63_ok = true;
                            for (int i = 0; i < RT_PG_MAX_SESSION_FILES - 1; ++i) {
                                char leaf[32], tmpn[NAME_MAX + 1];
                                snprintf(leaf, sizeof(leaf), "p%d.st", i);
                                RtPathRef ref;
                                const char *code = NULL, *msg = NULL;
                                if (!rt_pg_resolve(ob, leaf, true, &ref, &code, &msg)) { b63_ok = false; break; }
                                int tfd = rt_pg_create_tmp(&ref, (unsigned long long)(i + 400), tmpn, sizeof(tmpn));
                                if (tfd < 0) { rt_pg_release(&ref); b63_ok = false; break; }
                                close(tfd);
                                if (!rt_pg_commit_tmp(&ref, tmpn, &msg)) { rt_pg_release(&ref); b63_ok = false; break; }
                                rt_pg_release(&ref);
                            }
                            bool b64_rejected = false;
                            {
                                RtPathRef ref;
                                const char *code = NULL, *msg = NULL;
                                char tmpn[NAME_MAX + 1];
                                if (rt_pg_resolve(ob, "p63.st", true, &ref, &code, &msg)) {
                                    int tfd = rt_pg_create_tmp(&ref, 499ull, tmpn, sizeof(tmpn));
                                    if (tfd >= 0) {
                                        close(tfd);
                                        b64_rejected = !rt_pg_commit_tmp(&ref, tmpn, &msg) &&
                                                       msg != NULL && strstr(msg, "too many files") != NULL;
                                    }
                                    rt_pg_release(&ref);
                                }
                            }
                            char jstrp[32] = {0};
                            snprintf(jstrp, sizeof(jstrp), "%" PRIu64, jidp);
                            char *tap[6] = {v1b, r11, va2, jstrp, wname2, hstr};
                            char *tcp[4] = {v1b, r12, vc2, jstrp};
                            int rp2 = (rp1 == 1 && jidp > 0) ? rt_cuda_async_ckpt_try_dispatch(ob, va2, tap, 6, payload, sizeof(payload), ecode, ebuf, sizeof(ebuf)) : -1;
                            int rp3 = (rp2 == 1) ? rt_cuda_async_ckpt_try_dispatch(ob, vc2, tcp, 4, payload, sizeof(payload), ecode, ebuf, sizeof(ebuf)) : -1;
                            snprintf(fchk, sizeof(fchk), "%s/pending.ackpt", qb_dir);
                            st_check(rp1 == 1 && b63_ok && b64_rejected && rp2 == 1 && rp3 == 1 &&
                                     rt_pg_session_count() == (size_t)RT_PG_MAX_SESSION_FILES && stat(fchk, &csb) == 0,
                                     "ST-FFI quota reservation: pending CKPT_ASYNC reserves slot against 64th safetensors & commits cleanly");
                            rt_pg_cleanup_session(ob);
                            st_check(rt_pg_session_count() == 0 && stat(fchk, &csb) != 0,
                                     "ST-FFI quota reservation: cleanup removes all 64 files including pending.ackpt");

                            /* Case 2: 63 committed -> async X (sync_mode=0) begins & commits -> sync Y rejected ->
                             *         0 untracked files survive cleanup; plus ABORT releases reservation slot. */
                            bool c63_ok = true;
                            for (int i = 0; i < RT_PG_MAX_SESSION_FILES - 1; ++i) {
                                char leaf[32], tmpn[NAME_MAX + 1];
                                snprintf(leaf, sizeof(leaf), "c%d.st", i);
                                RtPathRef ref;
                                const char *code = NULL, *msg = NULL;
                                if (!rt_pg_resolve(ob, leaf, true, &ref, &code, &msg)) { c63_ok = false; break; }
                                int tfd = rt_pg_create_tmp(&ref, (unsigned long long)(i + 600), tmpn, sizeof(tmpn));
                                if (tfd < 0) { rt_pg_release(&ref); c63_ok = false; break; }
                                close(tfd);
                                if (!rt_pg_commit_tmp(&ref, tmpn, &msg)) { rt_pg_release(&ref); c63_ok = false; break; }
                                rt_pg_release(&ref);
                            }
                            /* Abort test: reserve slot #64 then ABORT -> slot #64 freed for async X. */
                            char ab_leaf[24] = "aborted.ackpt";
                            char *tba[9] = {v1b, r10, vb2, ab_leaf, two, zero2, one2, zero2, zero2};
                            int rab1 = rt_cuda_async_ckpt_try_dispatch(ob, vb2, tba, 9, payload, sizeof(payload), ecode, ebuf, sizeof(ebuf));
                            uint64_t jidab = (rab1 == 1) ? strtoull(payload, NULL, 10) : 0;
                            char jstrab[32] = {0};
                            snprintf(jstrab, sizeof(jstrab), "%" PRIu64, jidab);
                            char *tabort[4] = {v1b, r11, vab, jstrab};
                            int rab2 = (rab1 == 1 && jidab > 0) ? rt_cuda_async_ckpt_try_dispatch(ob, vab, tabort, 4, payload, sizeof(payload), ecode, ebuf, sizeof(ebuf)) : -1;
                            st_check(c63_ok && rab1 == 1 && rab2 == 1 && rt_pg_session_count() == (size_t)(RT_PG_MAX_SESSION_FILES - 1),
                                     "ST-FFI quota reservation: CKPT_ASYNC_ABORT releases reserved slot");
                            char x_leaf[24] = "async_x.ackpt", vw2[24] = "CKPT_ASYNC_WAIT";
                            char *tbx[9] = {v1b, r10, vb2, x_leaf, two, zero2, one2, zero2, zero2};
                            int rx1 = rt_cuda_async_ckpt_try_dispatch(ob, vb2, tbx, 9, payload, sizeof(payload), ecode, ebuf, sizeof(ebuf));
                            uint64_t jidx = (rx1 == 1) ? strtoull(payload, NULL, 10) : 0;
                            char jstrx[32] = {0};
                            snprintf(jstrx, sizeof(jstrx), "%" PRIu64, jidx);
                            char *tax[6] = {v1b, r11, va2, jstrx, wname2, hstr};
                            char *tcx[4] = {v1b, r12, vc2, jstrx};
                            char *twx[4] = {v1b, r12, vw2, jstrx};
                            int rx2 = (rx1 == 1 && jidx > 0) ? rt_cuda_async_ckpt_try_dispatch(ob, va2, tax, 6, payload, sizeof(payload), ecode, ebuf, sizeof(ebuf)) : -1;
                            int rx3 = (rx2 == 1) ? rt_cuda_async_ckpt_try_dispatch(ob, vc2, tcx, 4, payload, sizeof(payload), ecode, ebuf, sizeof(ebuf)) : -1;
                            /* While async X is writing (or just finished), sync Y must be rejected! */
                            bool y_rejected = false;
                            {
                                RtPathRef ref;
                                const char *code = NULL, *msg = NULL;
                                char tmpn[NAME_MAX + 1];
                                if (rt_pg_resolve(ob, "sync_y.st", true, &ref, &code, &msg)) {
                                    int tfd = rt_pg_create_tmp(&ref, 700ull, tmpn, sizeof(tmpn));
                                    if (tfd >= 0) {
                                        close(tfd);
                                        y_rejected = !rt_pg_commit_tmp(&ref, tmpn, &msg) &&
                                                     msg != NULL && strstr(msg, "too many files") != NULL;
                                    }
                                    rt_pg_release(&ref);
                                }
                            }
                            int rx4 = (rx3 == 1) ? rt_cuda_async_ckpt_try_dispatch(ob, vw2, twx, 4, payload, sizeof(payload), ecode, ebuf, sizeof(ebuf)) : -1;
                            snprintf(fchk, sizeof(fchk), "%s/async_x.ackpt", qb_dir);
                            st_check(rx1 == 1 && rx2 == 1 && rx3 == 1 && y_rejected && rx4 == 1 &&
                                     rt_pg_session_count() == (size_t)RT_PG_MAX_SESSION_FILES && stat(fchk, &csb) == 0,
                                     "ST-FFI quota reservation: 63 + in-flight async X rejects sync Y & tracks async X");
                            rt_pg_cleanup_session(ob);
                            st_check(rt_pg_session_count() == 0 && rt_pg_buckets_empty_locked() && stat(fchk, &csb) != 0,
                                     "ST-FFI quota reservation: teardown removes async X + all 63 files with 0 survivors");

                            rt_free_slot_idx(ob, slot_b);
                            rt_async_ckpt_shutdown(ob);
                        }
                    }
                    rt_host_pool_drain(oa);
                    rt_host_pool_drain(ob);
                    free(oa);
                    free(ob);
                }
                if (da >= 0) close(da);
                if (db >= 0) close(db);
                rmdir(qa_dir);
                rmdir(qb_dir);
            }
        }

        unlink(path);
    }
    sigaction(SIGBUS, &saved, NULL);
}

static uint64_t g_st_ws_next_ptr = 0x10000000u;
static int g_st_ws_allocs = 0;
static int g_st_ws_frees = 0;
static int g_st_ws_live = 0;

static bool g_st_ws_fail_alloc = false;

static CUresult st_fake_cu_alloc(CUdeviceptr *dptr, size_t bytes) {
    if (g_st_ws_fail_alloc) return (CUresult)2; /* CUDA_ERROR_OUT_OF_MEMORY */
    if (!dptr || bytes == 0) return (CUresult)1;
    uint64_t step = (uint64_t)(bytes < 4096u ? 4096u : bytes);
    g_st_ws_next_ptr += step;
    *dptr = (CUdeviceptr)g_st_ws_next_ptr;
    g_st_ws_allocs++;
    g_st_ws_live++;
    return CUDA_SUCCESS;
}

static cublasStatus_t st_fake_lt_op_set(RtLtOp op, RtLtOpAttr attr, const void *buf, size_t sz) {
    (void)op; (void)attr; (void)buf; (void)sz;
    return CUBLAS_STATUS_SUCCESS;
}
static cublasStatus_t st_fake_lt_transform(RtLtHandle h, RtLtTransform tr, const void *a, const void *A, RtLtLayout Ad,
                                           const void *b, const void *B, RtLtLayout Bd, void *C, RtLtLayout Cd, CUstream s) {
    (void)h; (void)tr; (void)a; (void)A; (void)Ad; (void)b; (void)B; (void)Bd; (void)C; (void)Cd; (void)s;
    return CUBLAS_STATUS_SUCCESS;
}
static cublasStatus_t st_fake_lt_matmul(RtLtHandle h, RtLtOp op, const void *a, const void *A, RtLtLayout Ad,
                                        const void *B, RtLtLayout Bd, const void *b, const void *C, RtLtLayout Cd,
                                        void *D, RtLtLayout Dd, const RtLtAlgo *al, void *ws, size_t wsz, CUstream s) {
    (void)h; (void)op; (void)a; (void)A; (void)Ad; (void)B; (void)Bd; (void)b; (void)C; (void)Cd;
    (void)D; (void)Dd; (void)al; (void)ws; (void)wsz; (void)s;
    return CUBLAS_STATUS_SUCCESS;
}

static CUresult st_fake_cg_sync(CUstream s) { (void)s; return CUDA_SUCCESS; }
static CUresult st_fake_cg_begin(CUstream s, CUstreamCaptureMode m) { (void)s; (void)m; return CUDA_SUCCESS; }
static CUresult st_fake_cg_end(CUstream s, CUgraph *g) { (void)s; *g = (CUgraph)(uintptr_t)0x6001u; return CUDA_SUCCESS; }
static CUresult st_fake_cg_inst(CUgraphExec *e, CUgraph g, unsigned long long f) { (void)g; (void)f; *e = (CUgraphExec)(uintptr_t)0x7001u; return CUDA_SUCCESS; }
static CUresult st_fake_cg_destroy(CUgraph g) { (void)g; return CUDA_SUCCESS; }
static CUresult st_fake_cg_exec_destroy(CUgraphExec e) { (void)e; return CUDA_SUCCESS; }
static CUresult st_fake_cg_launch(CUgraphExec e, CUstream s) { (void)e; (void)s; return CUDA_SUCCESS; }
static CUresult st_fake_cg_xchg_mode(CUstreamCaptureMode *m) { (void)m; return CUDA_SUCCESS; }

static CUresult st_fake_cu_free(CUdeviceptr dptr) {
    if (dptr == 0) return (CUresult)1;
    g_st_ws_frees++;
    g_st_ws_live--;
    return CUDA_SUCCESS;
}

static cublasStatus_t st_fake_set_ws(cublasHandle_t h, void *ws, size_t bytes) {
    (void)h;
    (void)ws;
    (void)bytes;
    return CUBLAS_STATUS_SUCCESS;
}

/* Direct C unit test: proves eager warmup keeps 4 reserves (128 MiB), lazy
 * rt_lt_ensure_cgraph_workspace leases 24 pairwise-distinct private workspaces (>16),
 * and rt_cublaslt_reap_retired frees all 20 excess workspaces back down to 4 reserves. */
static void st_lt_graph_workspace_lease_reclaim(void) {
    enum { N_GRAPHS = 24 };
    g_st_ws_next_ptr = 0x10000000u;
    g_st_ws_allocs = 0;
    g_st_ws_frees = 0;
    g_st_ws_live = 0;

    RtState *st = (RtState *)calloc(1, sizeof(RtState));
    struct RtCublasLt *lt = (struct RtCublasLt *)calloc(1, sizeof(struct RtCublasLt));
    st_check(st != NULL && lt != NULL, "WS-LEASE allocate mock RtState + RtCublasLt");
    if (!st || !lt) {
        free(lt);
        free(st);
        return;
    }
    st->is_cuda = true;
    st->cu.cuMemAlloc_v2 = st_fake_cu_alloc;
    st->cu.cuMemFree_v2 = st_fake_cu_free;
    st->cublas.cublasSetWorkspace_v2 = st_fake_set_ws;
    st->cublaslt = lt;

    /* 1. Eager warmup banks exactly RT_LT_GRAPH_RESERVES (4) workspaces (zero eager VRAM regression). */
    rt_lt_warm_graph_workspace(st);
    st_check(g_st_ws_allocs == RT_LT_GRAPH_RESERVES && g_st_ws_live == RT_LT_GRAPH_RESERVES &&
             lt->n_spare_graph_ws == RT_LT_GRAPH_RESERVES,
             "WS-LEASE eager warmup banks exactly 4 reserves");

    /* 2. Capture 24 simultaneously live graphs; every graph must lease a unique private workspace
     * with ZERO O(RT_MAX_CGRAPHS) scans while all captured graphs remain live (reclaimable_graph_ws == 0). */
    CUdeviceptr leased[N_GRAPHS];
    memset(leased, 0, sizeof(leased));
    bool all_unique = true;
    int cold_scans_before = g_st_ws_graph_scans;
    for (int g = 1; g <= N_GRAPHS; ++g) {
        if (g == RT_LT_GRAPH_RESERVES + 1) {
            st->cu.is_capturing = true;
            st->cu.capturing_gid = g;
            st->cgraphs[g].in_use = true;
            st_check(rt_lt_claim_graph_workspace(st) == 0,
                     "WS-LEASE negative control: graph #5 fails to claim without rt_lt_ensure_cgraph_workspace");
            st->cgraphs[g].in_use = false;
            st->cu.is_capturing = false;
            st->cu.capturing_gid = 0;
        }
        rt_lt_ensure_cgraph_workspace(st);
        st->cu.is_capturing = true;
        st->cu.capturing_gid = g;
        st->cgraphs[g].in_use = true;
        leased[g - 1] = rt_lt_claim_graph_workspace(st);
        st->cu.is_capturing = false;
        st->cu.capturing_gid = 0;
        if (leased[g - 1] == 0) all_unique = false;
        for (int j = 0; j < g - 1; ++j) {
            if (leased[j] == leased[g - 1]) all_unique = false;
        }
    }
    st_check(g_st_ws_graph_scans == cold_scans_before && lt->reclaimable_graph_ws == 0,
             "WS-LEASE cold multi-graph capture (24 live graphs) performs 0 O(RT_MAX_CGRAPHS) scans");
    st_check(all_unique, "WS-LEASE all 24 live graphs received non-zero pairwise-distinct workspaces");
    st_check(g_st_ws_allocs == N_GRAPHS && g_st_ws_live == N_GRAPHS && lt->n_spare_graph_ws == 0,
             "WS-LEASE 24 live graphs leased exactly 24 workspaces (4 eager + 20 lazy)");

    /* 2b. Direct rt_cgraph_discard -> O(1) indexed reclaimable_gids hook check during capture (deferred reap),
     * idempotent duplicate-discard was_in_use guard, O(1) zero-scan rt_lt_recycle_workspace, and
     * O(1) zero-scan steady-state rt_cgraph_discard outside capture. */
    {
        st->cu.cuGraphExecDestroy = st_fake_cg_exec_destroy;
        st->cu.cuThreadExchangeStreamCaptureMode = st_fake_cg_xchg_mode;
        int scans_pre = g_st_ws_graph_scans;
        st->cu.is_capturing = true;
        st_check(rt_cgraph_discard(st, 1), "WS-LEASE rt_cgraph_discard frees live graph 1 mid-capture");
        st_check(rt_cgraph_discard(st, 2), "WS-LEASE rt_cgraph_discard frees live graph 2 mid-capture");
        st_check(lt->reclaimable_graph_ws == 2 && lt->n_reclaimable_gids == 2 && g_st_ws_graph_scans == scans_pre,
                 "WS-LEASE rt_cgraph_discard enqueues reclaimable_gids in O(1) with 0 graph scans");
        /* Isolate was_in_use guard from reclaimable_queued: clear reclaimable_queued[1] and retry discard. */
        lt->reclaimable_queued[1] = 0;
        st_check(rt_cgraph_discard(st, 1) && lt->reclaimable_graph_ws == 2 && lt->n_reclaimable_gids == 2,
                 "WS-LEASE was_in_use guard alone prevents duplicate discard even when reclaimable_queued is cleared");
        lt->reclaimable_queued[1] = 1;
        /* Verify reclaimable_graph_ws does not drift if a queued gid is skipped because in_use became true. */
        st->cgraphs[2].in_use = true;
        CUdeviceptr rec_skip = rt_lt_recycle_workspace(st);
        st_check(rec_skip != 0 && lt->reclaimable_graph_ws == 0 && lt->n_reclaimable_gids == 0 &&
                 g_st_ws_graph_scans == scans_pre,
                 "WS-LEASE recycle skipping in_use queued gid decrements reclaimable_graph_ws without drift");
        lt->spare_graph_ws[lt->n_spare_graph_ws++] = rec_skip;
        st->cgraphs[2].in_use = false;
        rt_cublaslt_on_cgraph_free(st, 2);
        st->cu.is_capturing = false;
        /* Realistic post-capture reap_pending flow WITHOUT manually clearing reap_pending:
         * steady-state rt_cgraph_discard(st, 3) drains both queued graph 2 and graph 3 in O(1)
         * with ZERO full-table scans and clears reap_pending. */
        int scans_pre_steady = g_st_ws_graph_scans;
        st_check(lt->reap_pending && rt_cgraph_discard(st, 3),
                 "WS-LEASE rt_cgraph_discard frees live graph 3 outside capture with reap_pending still true");
        st_check(g_st_ws_graph_scans == scans_pre_steady && !lt->reap_pending &&
                 lt->n_graph_ws[2] == 0 && lt->n_graph_ws[3] == 0 &&
                 lt->reclaimable_graph_ws == 0 && lt->n_reclaimable_gids == 0,
                 "WS-LEASE post-capture discard drains queued dead graphs in O(1) with 0 graph scans and clears reap_pending");
    }

    /* 3. Free all remaining live graphs and reap: all excess workspaces freed via cuMemFree_v2, 4 reserves kept. */
    for (int g = 1; g <= N_GRAPHS; ++g) {
        st->cgraphs[g].in_use = false;
        rt_cublaslt_on_cgraph_free(st, g);
    }
    rt_cublaslt_reap_retired(st);
    st_check(g_st_ws_frees == N_GRAPHS - RT_LT_GRAPH_RESERVES && g_st_ws_live == RT_LT_GRAPH_RESERVES &&
             lt->n_spare_graph_ws == RT_LT_GRAPH_RESERVES && lt->reclaimable_graph_ws == 0,
             "WS-LEASE reap frees all 20 excess workspaces back down to 4 reserves");

    /* 3b. No-pool single-stream + aux_stream count, REAL rt_cublaslt_exec_ex eager BGRADB
     * (0 spare_transpose[] pre-allocs + O(1) !reap_pending fast-path), full spare pool reuse
     * under OOM, mid-capture CGRAPH_FREE + CGRAPH_END + 20 slot-reuse cycles, cross-graph
     * pairwise disjointness (3 graphs x 2 streams), and adversarial lifecycle stress tests. */
    {
        /* No stream pool yet: non-NULL default st->cu.stream must count as 1, NOT 2! */
        st->streams_state = NULL;
        st->has_user_streams = false;
        st->cu.stream = (CUstream)(uintptr_t)0xD000u;
        st->cu.aux_stream = NULL;
        st_check(rt_streams_capture_count(st) == 1,
                 "WS-LEASE no-pool session with non-NULL default cu.stream reports capture_count == 1");
        /* Distinct aux_stream must be accounted for in rt_streams_capture_count(). */
        st->cu.aux_stream = (CUstream)(uintptr_t)0xA099u;
        st_check(rt_streams_capture_count(st) == 2,
                 "WS-LEASE distinct aux_stream counted in rt_streams_capture_count()");
        st->cu.aux_stream = NULL;

        /* Execute a REAL eager BGRADB through rt_cublaslt_exec_ex(): must allocate bufs->scratch,
         * record max_transpose_bytes, keep !reap_pending (O(1) fast-path), and pre-allocate 0 spare_transpose[]. */
        lt->handle = (RtLtHandle)(uintptr_t)0x1u;
        lt->transpose = (RtLtTransform)(uintptr_t)0x1u;
        lt->op_set = st_fake_lt_op_set;
        lt->transform = st_fake_lt_transform;
        lt->matmul = st_fake_lt_matmul;
        RtLtKey bkey;
        memset(&bkey, 0, sizeof(bkey));
        bkey.ep = RT_LT_BGRADB;
        bkey.dtype = DT_F32;
        bkey.m = 32; bkey.n = 32; bkey.k = 32;
        bkey.lda = 32; bkey.ldb = 32; bkey.ldc = 32;
        bkey.ta = 0; bkey.tb = 1; bkey.acc = 0;
        lt->entries[0].used = 1;
        lt->entries[0].key = bkey;
        lt->entries[0].tune_done = true;
        lt->entries[0].workspace_size = 0;
        lt->entries[0].has_no_workspace_algo = true;
        RtSlot sa = {0}, sb = {0}, sd = {0}, sbias = {0};
        sa.in_use = sb.in_use = sd.in_use = sbias.in_use = true;
        sa.is_cuda = sb.is_cuda = sd.is_cuda = sbias.is_cuda = true;
        sa.dtype = sb.dtype = sd.dtype = sbias.dtype = DT_F32;
        sa.numel = sb.numel = sd.numel = 1024;
        sbias.numel = 32;
        sa.dev_ptr = 0x20000000u; sb.dev_ptr = 0x20010000u; sd.dev_ptr = 0x20020000u; sbias.dev_ptr = 0x20030000u;
        bool launched = false;
        char ecode[64] = {0}, ebuf[256] = {0};
        st_check(!lt->reap_pending, "WS-LEASE steady-state eager !reap_pending O(1) fast-path active");
        st->cu.loaded = true;
        int scans_before_eager = g_st_ws_graph_scans;
        int brc = rt_cublaslt_exec_ex(st, bkey, false, &sa, &sb, NULL, &sd, &sbias, NULL, true, false,
                                      &launched, ecode, ebuf, sizeof(ebuf));
        bool eager_zero_spares = true;
        for (int s = 0; s < RT_LT_MAX_GRAPH_STREAMS; ++s) {
            if (lt->spare_transpose[s].scratch != NULL) eager_zero_spares = false;
        }
        st_check(brc == 1 && launched && lt->max_transpose_bytes == 4096u && eager_zero_spares &&
                 !lt->reap_pending && g_st_ws_graph_scans == scans_before_eager,
                 "WS-LEASE real eager rt_cublaslt_exec_ex(BGRADB) records max_transpose_bytes with 0 spare_transpose[], !reap_pending & 0 graph scans");
        for (int bi = 0; bi < lt->n_bufs; ++bi) rt_lt_free_bufs(st, &lt->bufs[bi]);
        lt->n_bufs = 0;
        lt->entries[0].used = 0;
        lt->handle = NULL;
        lt->op_set = NULL;
        lt->transform = NULL;
        lt->matmul = NULL;
        st->cu.loaded = false;
        st->cu.stream = NULL;

        /* Sol M3: {4 KiB, 8 KiB} spare pool satisfies 1-stream 8 KiB prepare with 0 new allocs (even under OOM). */
        {
            char teb_oom[128] = {0};
            RtLtScratch *s4 = (RtLtScratch *)calloc(1, sizeof(RtLtScratch));
            RtLtScratch *s8 = (RtLtScratch *)calloc(1, sizeof(RtLtScratch));
            st_check(s4 != NULL && s8 != NULL, "WS-LEASE alloc {4KiB, 8KiB} spare nodes");
            if (s4 && s8) {
                (void)st_fake_cu_alloc(&s4->ptr, 4096u);
                s4->bytes = 4096u;
                (void)st_fake_cu_alloc(&s8->ptr, 8192u);
                s8->bytes = 8192u;
                lt->spare_transpose[0].scratch = s4;
                lt->spare_transpose[1].scratch = s8;
                int allocs_before = g_st_ws_allocs;
                g_st_ws_fail_alloc = true;
                bool ok_oom = rt_lt_prepare_graph_transposes(st, 8192u, teb_oom, sizeof(teb_oom));
                g_st_ws_fail_alloc = false;
                st_check(ok_oom && g_st_ws_allocs == allocs_before,
                         "WS-LEASE {4KiB, 8KiB} spare pool satisfies 1-stream 8KiB prepare under mock OOM with 0 allocs");
                rt_lt_free_scratch(st, lt->spare_transpose[0].scratch);
                rt_lt_free_scratch(st, lt->spare_transpose[1].scratch);
                lt->spare_transpose[0].scratch = NULL;
                lt->spare_transpose[1].scratch = NULL;
                lt->max_transpose_bytes = 4096u;
            } else {
                free(s4);
                free(s8);
            }
        }

        /* Opus L1 + Neon M1: call REAL rt_cgraph_end() after mid-capture CGRAPH_FREE(G7),
         * plus mutation-killing checks for excess-spare trim, ensure_cgraph reap_pending drain,
         * and O(1) rt_lt_warm_graph_workspace() short-circuit! */
        {
            st->cu.loaded = true;
            st->cu.stream = (CUstream)(uintptr_t)0xD000u;
            st->cu.cuStreamSynchronize = st_fake_cg_sync;
            st->cu.cuStreamBeginCapture_v2 = st_fake_cg_begin;
            st->cu.cuStreamEndCapture = st_fake_cg_end;
            st->cu.cuGraphInstantiateWithFlags = st_fake_cg_inst;
            st->cu.cuGraphDestroy = st_fake_cg_destroy;
            st->cu.cuGraphExecDestroy = st_fake_cg_exec_destroy;
            st->cu.cuGraphLaunch = st_fake_cg_launch;
            st->cu.cuThreadExchangeStreamCaptureMode = st_fake_cg_xchg_mode;
            bool mid_ok = true;
            char gec[64] = {0}, geb[256] = {0};
            for (int cyc = 0; cyc < 20 && mid_ok; ++cyc) {
                int g_old = 7, g_cap = 8;
                rt_lt_ensure_cgraph_workspace(st);
                st->cu.is_capturing = true;
                st->cu.capturing_gid = g_old;
                st->cgraphs[g_old].in_use = true;
                st->cgraphs[g_old].id = g_old;
                /* First spare capture lease & normal rt_cgraph_end (!reap_pending) must perform 0 graph scans! */
                int scans_cap0 = g_st_ws_graph_scans;
                CUdeviceptr w_old = rt_lt_claim_graph_workspace(st);
                RtLtScratch *t_old = rt_lt_claim_graph_transpose(st, 4096u);
                int end_old = rt_cgraph_end(st, gec, geb, sizeof(geb));
                if (!w_old || !t_old || end_old != g_old || g_st_ws_graph_scans != scans_cap0) { mid_ok = false; break; }
                /* Begin capture on g_cap, then discard g_old mid-capture! */
                rt_lt_ensure_cgraph_workspace(st);
                st->cu.is_capturing = true;
                st->cu.capturing_gid = g_cap;
                st->cgraphs[g_cap].in_use = true;
                st->cgraphs[g_cap].id = g_cap;
                CUdeviceptr w_cap = rt_lt_claim_graph_workspace(st);
                if (!w_cap || !rt_cgraph_discard(st, g_old) || !lt->reap_pending || lt->n_graph_ws[g_old] == 0) {
                    mid_ok = false;
                    break;
                }
                /* REAL rt_cgraph_end() must reap g_old immediately and clear reap_pending! */
                if (rt_cgraph_end(st, gec, geb, sizeof(geb)) != g_cap ||
                    lt->n_graph_ws[g_old] != 0 || lt->reap_pending) {
                    mid_ok = false;
                    break;
                }
                /* O(1) warm fast-path check while g_cap is live (1 live + 3 spares == 4 reserves):
                 * must perform ZERO graph scans AND zero allocations! */
                int allocs_before_warm = g_st_ws_allocs;
                int scans_before_warm = g_st_ws_graph_scans;
                rt_lt_warm_graph_workspace(st);
                if (g_st_ws_allocs != allocs_before_warm || g_st_ws_graph_scans != scans_before_warm ||
                    lt->live_graph_ws_total != 1) {
                    mid_ok = false;
                    break;
                }
                if (!rt_cgraph_discard(st, g_cap) || lt->n_graph_ws[g_cap] != 0) { mid_ok = false; break; }
            }
            st_check(mid_ok && lt->total_graph_slots == 0 && lt->live_graph_ws_total == 0 && !lt->reap_pending &&
                     lt->n_spare_graph_ws <= RT_LT_GRAPH_RESERVES,
                     "WS-LEASE mid-capture CGRAPH_FREE(G7) + REAL rt_cgraph_end() reaps cleanly across 20 cycles & 0-scan O(1) warm/lease/end");

            /* Opus L2a: eager free of superseded spare_transpose[s].scratch->previous even WITH a live graph! */
            {
                char teb_live[128] = {0};
                st->cgraphs[9].in_use = true;
                st->cgraphs[9].id = 9;
                int live_before = g_st_ws_live;
                bool p1 = rt_lt_prepare_graph_transposes(st, 8192u, teb_live, sizeof(teb_live));
                bool p2 = rt_lt_prepare_graph_transposes(st, 32768u, teb_live, sizeof(teb_live));
                bool no_prev = true;
                for (int s = 0; s < RT_LT_MAX_GRAPH_STREAMS; ++s) {
                    if (lt->spare_transpose[s].scratch && lt->spare_transpose[s].scratch->previous != NULL) no_prev = false;
                }
                st_check(p1 && p2 && no_prev && g_st_ws_live <= live_before + 1,
                         "WS-LEASE prepare_graph_transposes frees superseded spare_transpose->previous immediately even with live graph");
                st->cgraphs[9].in_use = false;
                st->cgraphs[9].id = 0;
                for (int s = 0; s < RT_LT_MAX_GRAPH_STREAMS; ++s) {
                    rt_lt_free_scratch(st, lt->spare_transpose[s].scratch);
                    lt->spare_transpose[s].scratch = NULL;
                }
                lt->max_transpose_bytes = 4096u;
            }

            /* Opus L2b: direct coverage of live_graph_ws_total across recycle + existing-slot workspace claim! */
            {
                int saved_spares = lt->n_spare_graph_ws;
                CUdeviceptr parked[RT_LT_GRAPH_RESERVES];
                for (int i = 0; i < saved_spares; ++i) parked[i] = lt->spare_graph_ws[i];
                lt->n_spare_graph_ws = 0;
                /* Seed dead graph 5 with 1 workspace, live graph 6 with existing transpose-only slot (ws=0). */
                lt->graph_ws[5][0].stream = st->cu.stream;
                lt->graph_ws[5][0].ws = parked[0];
                lt->n_graph_ws[5] = 1;
                lt->total_graph_slots++;
                lt->live_graph_ws_total++;
                st->cgraphs[5].in_use = false;
                rt_cublaslt_on_cgraph_free(st, 5);
                st->cgraphs[6].in_use = true;
                st->cu.is_capturing = true;
                st->cu.capturing_gid = 6;
                lt->graph_ws[6][0].stream = st->cu.stream;
                lt->graph_ws[6][0].ws = 0;
                lt->n_graph_ws[6] = 1;
                lt->total_graph_slots++;
                CUdeviceptr claimed_re = rt_lt_claim_graph_workspace(st);
                st->cu.is_capturing = false;
                st->cu.capturing_gid = 0;
                st_check(claimed_re == parked[0] && lt->n_graph_ws[5] == 0 && lt->live_graph_ws_total == 1 &&
                         lt->reclaimable_graph_ws == 0,
                         "WS-LEASE existing-slot claim recycles dead graph ws keeping live_graph_ws_total exact (1 -> 0 -> 1)");
                st->cgraphs[6].in_use = false;
                rt_cublaslt_on_cgraph_free(st, 6);
                CUdeviceptr rec_back = rt_lt_recycle_workspace(st);
                st_check(rec_back == parked[0] && lt->n_graph_ws[6] == 0 && lt->live_graph_ws_total == 0 &&
                         lt->reclaimable_graph_ws == 0 && lt->total_graph_slots == 0,
                         "WS-LEASE direct recycle clears slot & decrements live_graph_ws_total to 0");
                for (int i = 0; i < saved_spares; ++i) lt->spare_graph_ws[i] = parked[i];
                lt->n_spare_graph_ws = saved_spares;
            }

            /* Mutation-killer (b): excess spare_graph_ws[] above RT_LT_GRAPH_RESERVES (6 -> 4) trimmed on reap! */
            CUdeviceptr ex1 = 0, ex2 = 0;
            (void)st_fake_cu_alloc(&ex1, RT_LT_WORKSPACE_BYTES);
            (void)st_fake_cu_alloc(&ex2, RT_LT_WORKSPACE_BYTES);
            lt->spare_graph_ws[lt->n_spare_graph_ws++] = ex1;
            lt->spare_graph_ws[lt->n_spare_graph_ws++] = ex2;
            lt->reap_pending = true;
            rt_cublaslt_reap_retired(st);
            st_check(lt->n_spare_graph_ws == RT_LT_GRAPH_RESERVES && !lt->reap_pending,
                     "WS-LEASE excess spare_graph_ws[] (6 -> 4) trimmed back to RT_LT_GRAPH_RESERVES when 0 graphs live");

            /* Mutation-killer (c): rt_lt_ensure_cgraph_workspace() drains reap_pending even when spares >= want! */
            rt_lt_ensure_cgraph_workspace(st);
            st->cu.is_capturing = true;
            st->cu.capturing_gid = 1;
            st->cgraphs[1].in_use = true;
            CUdeviceptr w1_drain = rt_lt_claim_graph_workspace(st);
            st->cu.is_capturing = false;
            st->cu.capturing_gid = 0;
            st->cgraphs[1].in_use = false;
            rt_cublaslt_on_cgraph_free(st, 1);
            /* Refill spare_graph_ws back to 4 so the while(n_spare < want) loop would NOT execute without reap_pending! */
            CUdeviceptr pad_ws = 0;
            (void)st_fake_cu_alloc(&pad_ws, RT_LT_WORKSPACE_BYTES);
            lt->spare_graph_ws[lt->n_spare_graph_ws++] = pad_ws;
            lt->reap_pending = true;
            rt_lt_ensure_cgraph_workspace(st);
            st_check(w1_drain != 0 && lt->n_graph_ws[1] == 0 && lt->live_graph_ws_total == 0 &&
                     !lt->reap_pending && lt->n_spare_graph_ws == RT_LT_GRAPH_RESERVES,
                     "WS-LEASE rt_lt_ensure_cgraph_workspace() drains reap_pending even when spares >= want");

            /* Seal 1a: rt_plan_cg_set_exec maintains live_plan_cgraph_count across PLAN_RUN & DLPack paths
             * plus destroy/quarantine transitions, and rt_cgraph_shutdown_all resets live_cgraph_count. */
            {
                RtCompiledPlan p1, p2;
                memset(&p1, 0, sizeof(p1));
                memset(&p2, 0, sizeof(p2));
                st->live_plan_cgraph_count = 0;
                st->live_cgraph_count = 0;
                st_check(!rt_lt_graphs_live(st), "WS-LEASE rt_lt_graphs_live false when counts == 0");
                rt_plan_cg_set_exec(st, &p1, (CUgraphExec)(uintptr_t)0x5101u);
                st_check(st->live_plan_cgraph_count == 1 && rt_lt_graphs_live(st),
                         "WS-LEASE rt_plan_cg_set_exec increments live_plan_cgraph_count (0 -> 1)");
                rt_plan_cg_set_exec(st, &p1, (CUgraphExec)(uintptr_t)0x5102u);
                rt_plan_cg_set_exec(st, &p2, (CUgraphExec)(uintptr_t)0x5201u);
                st_check(st->live_plan_cgraph_count == 2 && rt_lt_graphs_live(st),
                         "WS-LEASE rt_plan_cg_set_exec idempotent on overwrite and tracks 2 live plans");
                rt_plan_cg_quarantine(st, &p1);
                st_check(st->live_plan_cgraph_count == 1 && p1.cg_exec == NULL && rt_lt_graphs_live(st),
                         "WS-LEASE rt_plan_cg_quarantine decrements live_plan_cgraph_count (2 -> 1)");
                (void)rt_plan_cg_destroy(st, &p2);
                st_check(st->live_plan_cgraph_count == 0 && p2.cg_exec == NULL && !rt_lt_graphs_live(st),
                         "WS-LEASE rt_plan_cg_destroy decrements live_plan_cgraph_count (1 -> 0)");
                char eb_sd[128] = {0}, ec_sd[64] = {0};
                st->cu.half_mod = (CUmodule)(uintptr_t)0x1u;
                bool ok_sd = rt_cgraph_begin(st, ec_sd, eb_sd, sizeof(eb_sd)) &&
                             rt_cgraph_end(st, ec_sd, eb_sd, sizeof(eb_sd)) > 0;
                st->cu.half_mod = NULL;
                st_check(ok_sd && st->live_cgraph_count == 1 && rt_lt_graphs_live(st),
                         "WS-LEASE real rt_cgraph_begin/end increments live_cgraph_count to 1");
                rt_cgraph_shutdown_all(st);
                st_check(st->live_cgraph_count == 0 && !rt_lt_graphs_live(st),
                         "WS-LEASE rt_cgraph_shutdown_all resets live_cgraph_count to 0");
            }

            /* Seal 1b: drain_reclaimable skips a queued gid that became in_use again (ws+scratch preserved, 0 drift). */
            {
                CUdeviceptr qws = 0, qsc_ptr = 0;
                (void)st_fake_cu_alloc(&qws, RT_LT_WORKSPACE_BYTES);
                (void)st_fake_cu_alloc(&qsc_ptr, 8192u);
                RtLtScratch *qsc = (RtLtScratch *)calloc(1, sizeof(RtLtScratch));
                qsc->ptr = qsc_ptr;
                qsc->bytes = 8192u;
                lt->graph_ws[4][0].stream = st->cu.stream;
                lt->graph_ws[4][0].ws = qws;
                lt->graph_ws[4][0].scratch = qsc;
                lt->n_graph_ws[4] = 1;
                lt->total_graph_slots++;
                lt->live_graph_ws_total++;
                st->cgraphs[4].in_use = false;
                rt_cublaslt_on_cgraph_free(st, 4);
                st->cgraphs[4].in_use = true;
                rt_cublaslt_drain_reclaimable(st);
                st_check(lt->n_graph_ws[4] == 1 && lt->graph_ws[4][0].ws == qws &&
                         lt->graph_ws[4][0].scratch == qsc &&
                         lt->reclaimable_graph_ws == 0 && lt->reclaimable_graph_scratch == 0 &&
                         lt->tbkt_mask == 0,
                         "WS-LEASE drain_reclaimable never reaps queued gid that became in_use again (0 drift)");
                st->cgraphs[4].in_use = false;
                rt_cublaslt_on_cgraph_free(st, 4);
                rt_cublaslt_drain_reclaimable(st);
                st_check(lt->n_graph_ws[4] == 0 && lt->live_graph_ws_total == 0 && lt->total_graph_slots == 0,
                         "WS-LEASE subsequent free + drain reaps gid=4 cleanly");
            }

            /* Seal 1c: O(1) size-bucketed transpose miss & hit across 20 small (4 KiB) + 1 large (32 KiB) dead graphs. */
            {
                int scans_bkt = g_st_ws_graph_scans;
                for (int g = 10; g <= 30; ++g) {
                    size_t bsz = (g == 30) ? 32768u : 4096u;
                    CUdeviceptr p = 0;
                    (void)st_fake_cu_alloc(&p, bsz);
                    RtLtScratch *sc = (RtLtScratch *)calloc(1, sizeof(RtLtScratch));
                    sc->ptr = p;
                    sc->bytes = bsz;
                    lt->graph_ws[g][0].stream = st->cu.stream;
                    lt->graph_ws[g][0].scratch = sc;
                    lt->n_graph_ws[g] = 1;
                    lt->total_graph_slots++;
                    st->cgraphs[g].in_use = false;
                    rt_cublaslt_on_cgraph_free(st, g);
                }
                RtLtScratch *miss64 = rt_lt_pop_reclaimable_transpose(st, 65536u);
                RtLtScratch *hit16 = rt_lt_pop_reclaimable_transpose(st, 16384u);
                RtLtScratch *miss5k = rt_lt_pop_reclaimable_transpose(st, 5000u);
                st_check(miss64 == NULL && hit16 != NULL && hit16->bytes == 32768u && miss5k == NULL &&
                         lt->n_graph_ws[30] == 0 && lt->n_graph_ws[10] == 1 &&
                         g_st_ws_graph_scans == scans_bkt,
                         "WS-LEASE O(1) size-bucketed transpose reclaim handles miss (64K, 5K) and hit (16K->32K) with 0 scans");
                if (hit16) rt_lt_free_scratch(st, hit16);
                rt_cublaslt_drain_reclaimable(st);
                st_check(lt->total_graph_slots == 0 && lt->tbkt_mask == 0 && lt->reclaimable_graph_scratch == 0,
                         "WS-LEASE size-bucketed drain clears all 20 remaining dead-graph scratch slots");
                for (int s = 0; s < RT_LT_MAX_GRAPH_STREAMS; ++s) {
                    rt_lt_free_scratch(st, lt->spare_transpose[s].scratch);
                    lt->spare_transpose[s].scratch = NULL;
                }
            }

            st->cu.loaded = false;
            st->cu.stream = NULL;
            st->cu.cuStreamSynchronize = NULL;
            st->cu.cuStreamBeginCapture_v2 = NULL;
            st->cu.cuStreamEndCapture = NULL;
            st->cu.cuGraphInstantiateWithFlags = NULL;
            st->cu.cuGraphDestroy = NULL;
            st->cu.cuGraphExecDestroy = NULL;
            st->cu.cuGraphLaunch = NULL;
            st->cu.cuThreadExchangeStreamCaptureMode = NULL;
        }

        RtCudaStreamsState *ss = (RtCudaStreamsState *)calloc(1, sizeof(RtCudaStreamsState));
        st_check(ss != NULL, "WS-LEASE allocate mock streams state");
        if (ss) {
            CUstream s_def = (CUstream)(uintptr_t)0xD000u;
            CUstream s_comm = (CUstream)(uintptr_t)0xC001u;
            CUstream s_u1 = (CUstream)(uintptr_t)0xA001u;
            CUstream s_u2 = (CUstream)(uintptr_t)0xB002u;
            /* Phase 1: comm_stream present with has_user_streams == false across 3 live graphs! */
            ss->default_stream = s_def;
            ss->has_comm_stream = true;
            ss->comm_stream = s_comm;
            st->has_user_streams = false;
            st->streams_state = ss;
            st->cu.stream = s_def;
            st_check(rt_streams_capture_count(st) == 2,
                     "WS-LEASE comm_stream counted even when has_user_streams == false");
            lt->transpose = (RtLtTransform)(uintptr_t)0x1u;
            CUdeviceptr ws6[6] = {0};
            RtLtScratch *sc6[6] = {0};
            bool all_ok = true;
            for (int g = 1; g <= 3; ++g) {
                rt_lt_ensure_cgraph_workspace(st);
                st->cu.is_capturing = true;
                st->cu.capturing_gid = g;
                st->cgraphs[g].in_use = true;
                st->cu.stream = s_def;
                CUdeviceptr ws0a = rt_lt_claim_graph_workspace(st);
                CUdeviceptr ws0b = rt_lt_claim_graph_workspace(st);
                RtLtScratch *sc0a = rt_lt_claim_graph_transpose(st, 4096);
                RtLtScratch *sc0b = rt_lt_claim_graph_transpose(st, 4096);
                st->cu.stream = s_comm;
                CUdeviceptr ws1 = rt_lt_claim_graph_workspace(st);
                RtLtScratch *sc1 = rt_lt_claim_graph_transpose(st, 4096);
                st->cu.is_capturing = false;
                st->cu.capturing_gid = 0;
                st->cu.stream = s_def;
                ws6[(g - 1) * 2] = ws0a;
                ws6[(g - 1) * 2 + 1] = ws1;
                sc6[(g - 1) * 2] = sc0a;
                sc6[(g - 1) * 2 + 1] = sc1;
                if (ws0a == 0 || ws1 == 0 || ws0a != ws0b || !sc0a || !sc1 || sc0a != sc0b) {
                    all_ok = false;
                }
            }
            for (int a = 0; a < 6 && all_ok; ++a) {
                for (int b = a + 1; b < 6; ++b) {
                    if (ws6[a] == ws6[b] || sc6[a] == sc6[b] || sc6[a]->ptr == sc6[b]->ptr) {
                        all_ok = false;
                        break;
                    }
                }
            }
            st_check(all_ok,
                     "WS-LEASE all 6 (3 live graphs x 2 streams) workspaces AND transpose scratch are pairwise disjoint");
            for (int g = 1; g <= 3; ++g) { st->cgraphs[g].in_use = false; rt_cublaslt_on_cgraph_free(st, g); }
            rt_cublaslt_reap_retired(st);
            st_check(lt->n_graph_ws[1] == 0 && lt->n_graph_ws[2] == 0 && lt->n_graph_ws[3] == 0,
                     "WS-LEASE reap drains all dead-graph .scratch slots and resets n_graph_ws to 0");

            /* Phase 2: 2 user streams + default + comm (concurrent branches in 1 graph). */
            ss->stream_used[1] = true;
            ss->streams[1] = s_u1;
            ss->stream_used[2] = true;
            ss->streams[2] = s_u2;
            st->has_user_streams = true;
            rt_lt_ensure_cgraph_workspace(st);
            st->cu.is_capturing = true;
            st->cu.capturing_gid = 1;
            st->cgraphs[1].in_use = true;
            st->cu.stream = s_u1;
            CUdeviceptr wu1 = rt_lt_claim_graph_workspace(st);
            RtLtScratch *su1 = rt_lt_claim_graph_transpose(st, 4096);
            st->cu.stream = s_u2;
            CUdeviceptr wu2 = rt_lt_claim_graph_workspace(st);
            RtLtScratch *su2 = rt_lt_claim_graph_transpose(st, 4096);
            st->cu.is_capturing = false;
            st->cu.capturing_gid = 0;
            st->cu.stream = s_def;
            st_check(wu1 != 0 && wu2 != 0 && wu1 != wu2 && su1 && su2 && su1 != su2 && su1->ptr != su2->ptr,
                     "WS-LEASE same-graph user streams receive disjoint ws and disjoint transpose scratch");
            st->cgraphs[1].in_use = false;
            rt_cublaslt_on_cgraph_free(st, 1);
            rt_cublaslt_reap_retired(st);

            /* Phase 3a: 20 create/capture/free cycles on gid=1 with stream churn (S_1..S_20)
             * AND growing transpose sizes (512 B .. 64 MiB), plus capture #21. */
            ss->stream_used[1] = false;
            ss->stream_used[2] = false;
            ss->has_comm_stream = false;
            st->has_user_streams = false;
            bool churn_ok = true;
            char teb[128] = {0};
            for (int cyc = 0; cyc < 20; ++cyc) {
                CUstream sc_cur = (CUstream)(uintptr_t)(0xE100u + (uintptr_t)cyc * 16u);
                size_t sz = (size_t)512u << (cyc < 17 ? cyc : 17); /* 512 B .. 64 MiB */
                ss->default_stream = sc_cur;
                st->cu.stream = sc_cur;
                if (!rt_lt_prepare_graph_transposes(st, sz, teb, sizeof(teb))) { churn_ok = false; break; }
                rt_lt_ensure_cgraph_workspace(st);
                st->cu.is_capturing = true;
                st->cu.capturing_gid = 1;
                st->cgraphs[1].in_use = true;
                RtLtScratch *got = rt_lt_claim_graph_transpose(st, sz);
                st->cu.is_capturing = false;
                st->cu.capturing_gid = 0;
                if (!got || got->bytes < sz) { churn_ok = false; break; }
                st->cgraphs[1].in_use = false;
                rt_cublaslt_on_cgraph_free(st, 1);
                rt_cublaslt_reap_retired(st);
                if (lt->n_graph_ws[1] != 0) { churn_ok = false; break; }
            }
            /* Capture #21 after 20 churn cycles must still succeed cleanly! */
            ss->default_stream = s_def;
            st->cu.stream = s_def;
            rt_lt_ensure_cgraph_workspace(st);
            st->cu.is_capturing = true;
            st->cu.capturing_gid = 1;
            st->cgraphs[1].in_use = true;
            RtLtScratch *got21 = rt_lt_claim_graph_transpose(st, 64u * 1024u * 1024u);
            st->cu.is_capturing = false;
            st->cu.capturing_gid = 0;
            st->cgraphs[1].in_use = false;
            rt_cublaslt_on_cgraph_free(st, 1);
            rt_cublaslt_reap_retired(st);
            st_check(churn_ok && got21 != NULL && lt->n_graph_ws[1] == 0 &&
                     g_st_ws_live <= RT_LT_GRAPH_RESERVES + RT_LT_MAX_GRAPH_STREAMS,
                     "WS-LEASE 20 stream-churn + growing-size (512B..64MiB) cycles + capture #21 bounded & 0 zombie slots");

            /* Phase 3b: 20 fixed-size dead-graph transpose-steal cycles WITHOUT reaping in between,
             * plus failed oversized claim leaving no empty slot. Reset to exactly 1 spare so every
             * g_dst MUST steal directly from dead g_src (exercising dead-graph compaction). */
            for (int k = 0; k < RT_LT_MAX_GRAPH_STREAMS; ++k) {
                rt_lt_free_scratch(st, lt->spare_transpose[k].scratch);
                lt->spare_transpose[k].scratch = NULL;
            }
            bool steal_ok = rt_lt_prepare_graph_transposes(st, 4096, teb, sizeof(teb));
            /* Seed gid=1 with the lone spare scratch, then mark gid=1 dead without reaping (O(1) reclaimable_tgids). */
            ss->default_stream = s_def;
            st->cu.stream = s_def;
            st->cu.is_capturing = true;
            st->cu.capturing_gid = 1;
            st->cgraphs[1].in_use = true;
            st->live_cgraph_count = 1;
            if (!rt_lt_claim_graph_transpose(st, 4096)) steal_ok = false;
            st->cu.is_capturing = false;
            st->cu.capturing_gid = 0;
            st->cgraphs[1].in_use = false;
            st->live_cgraph_count = 0;
            rt_cublaslt_on_cgraph_free(st, 1);
            int scans_before_steal = g_st_ws_graph_scans;
            for (int cyc = 0; cyc < 20 && steal_ok; ++cyc) {
                int g_src = (cyc & 1) ? 2 : 1;
                int g_dst = (cyc & 1) ? 1 : 2;
                CUstream s_cur = (CUstream)(uintptr_t)(0xF100u + (uintptr_t)cyc * 16u);
                ss->default_stream = s_cur;
                st->cu.stream = s_cur;
                st->cu.is_capturing = true;
                st->cu.capturing_gid = g_dst;
                st->cgraphs[g_dst].in_use = true;
                st->live_cgraph_count = 1;
                RtLtScratch *sc_stolen = rt_lt_claim_graph_transpose(st, 4096);
                /* Oversized failed claim on a fresh stream must NOT leave an empty {stream, 0, NULL} slot. */
                st->cu.stream = (CUstream)(uintptr_t)0xDEAD0001u;
                int before_n = lt->n_graph_ws[g_dst];
                RtLtScratch *fail_sc = rt_lt_claim_graph_transpose(st, (size_t)512u * 1024u * 1024u);
                st->cu.is_capturing = false;
                st->cu.capturing_gid = 0;
                st->cgraphs[g_dst].in_use = false; /* dead, no reap! */
                st->live_cgraph_count = 0;
                rt_cublaslt_on_cgraph_free(st, g_dst);
                if (!sc_stolen || fail_sc != NULL || lt->n_graph_ws[g_dst] != before_n ||
                    lt->n_graph_ws[g_src] != 0) {
                    steal_ok = false;
                    break;
                }
            }
            st_check(g_st_ws_graph_scans == scans_before_steal,
                     "WS-LEASE 20 transpose-scratch spare-miss steal cycles run in O(1) with 0 full-table graph scans");
            rt_cublaslt_reap_retired(st);
            st_check(steal_ok && lt->n_graph_ws[1] == 0 && lt->n_graph_ws[2] == 0,
                     "WS-LEASE 20 dead-graph steal cycles compact zombie slots & failed claims leave 0 empty slots");

            /* Phase 3c: 15 same-stream growing-size prepare cycles with no live graphs -> 0 ->previous leak. */
            bool grow_ok = true;
            ss->default_stream = s_def;
            st->cu.stream = s_def;
            for (int k = 0; k < RT_LT_MAX_GRAPH_STREAMS; ++k) {
                rt_lt_free_scratch(st, lt->spare_transpose[k].scratch);
                lt->spare_transpose[k].scratch = NULL;
            }
            lt->max_transpose_bytes = 0;
            for (int cyc = 0; cyc < 15; ++cyc) {
                size_t sz = (size_t)512u << cyc; /* 512 B .. 8 MiB */
                if (!rt_lt_prepare_graph_transposes(st, sz, teb, sizeof(teb))) { grow_ok = false; break; }
                if (!lt->spare_transpose[0].scratch || lt->spare_transpose[0].scratch->previous != NULL) {
                    grow_ok = false;
                    break;
                }
            }
            st_check(grow_ok && g_st_ws_live == RT_LT_GRAPH_RESERVES + 1 + (lt->n_bufs > 0 ? 1 : 0),
                     "WS-LEASE 15 same-stream growing-size cycles keep 0 superseded ->previous generations");

            st->streams_state = NULL;
            st->has_user_streams = false;
            st->cu.stream = NULL;
            lt->transpose = NULL;
            free(ss);
        }
    }

    /* 4. Shutdown releases remaining 4 reserves (zero leaks). */
    rt_cublaslt_shutdown(st);
    st_check(g_st_ws_live == 0 && st->cublaslt == NULL,
             "WS-LEASE shutdown frees remaining 4 reserves (0 leaked)");
    free(st);
}

static void st_sigbus(void) {
    struct sigaction host, saved;
    memset(&host, 0, sizeof(host));
    host.sa_sigaction = st_host_bus_handler;
    host.sa_flags = SA_SIGINFO;
    sigemptyset(&host.sa_mask);
    sigaction(SIGBUS, &host, &saved);
    st_check(st_host_fault(), "M3 host fault before any session reaches the host handler");
    RtFfiState *st = alien_ml_ffi_create("cpu", 2);
    st_check(st != NULL, "M3 create");
    if (st) {
        st_check(st_runtime_fault(st), "M3 the runtime turns a truncated mapping into ERR_IO (verb and typed download)");
        struct sigaction cur;
        sigaction(SIGBUS, NULL, &cur);
        st_check((cur.sa_flags & SA_SIGINFO) && cur.sa_sigaction == rt_sigbus_handler && (cur.sa_flags & SA_ONSTACK),
                 "M3 the runtime handler is installed with SA_SIGINFO | SA_ONSTACK");
        st_check(st_host_fault(), "M3 an unarmed fault is chained to the host handler with the kernel's siginfo");
        st_check(st_runtime_fault(st), "M3 the runtime still recovers its own faults after chaining");
        st_check(st_host_fault(), "M3 a second unarmed fault is chained again");
        st_check(alien_ml_ffi_destroy(st) == RT_FFI_OK, "M3 destroy");
        sigaction(SIGBUS, NULL, &cur);
        st_check((cur.sa_flags & SA_SIGINFO) && cur.sa_sigaction == st_host_bus_handler,
                 "M3 destroy restores the host handler");
        st_check(st_host_fault(), "M3 host fault after destroy reaches the host handler");
        /* A later session installs again on its first guarded access. */
        st = alien_ml_ffi_create("cpu", 2);
        st_check(st != NULL && st_runtime_fault(st), "M3 a new session reinstalls and recovers");
        if (st) alien_ml_ffi_destroy(st);
        sigaction(SIGBUS, NULL, &cur);
        st_check(cur.sa_sigaction == st_host_bus_handler, "M3 and gives SIGBUS back again");
    }
    sigaction(SIGBUS, &saved, NULL);
}

/* ---------------------------------------------------------------------------
 * M3 follow-ups: install/uninstall racing chained faults, one-shot host handlers, fork() children
 * --------------------------------------------------------------------------- */

static volatile sig_atomic_t g_st_race_hits = 0;

/* Host SA_SIGINFO handler of the race probe: counts deliveries (raise() runs it on the raising thread). */
static void st_race_host_handler(int sig, siginfo_t *si, void *uc) {
    (void)sig;
    (void)si;
    (void)uc;
    g_st_race_hits = g_st_race_hits + 1;
}

typedef struct {
    _Atomic bool stop;
    _Atomic long cycles;
} StRaceCtl;

/* Installs and uninstalls the runtime guard in a tight loop while the main thread raises SIGBUS. */
static void *st_race_toggler(void *arg) {
    StRaceCtl *c = (StRaceCtl *)arg;
    while (!atomic_load(&c->stop)) {
        if (rt_sigbus_init()) (void)rt_sigbus_uninstall();
        atomic_fetch_add(&c->cycles, 1);
    }
    return NULL;
}

/* An unarmed SIGBUS chained while another thread re-installs the guard reads one consistent record of the
 * host handler (TSan reports any unsynchronized access) and reaches the host handler exactly once. */
static void st_sigbus_race(void) {
    struct sigaction host, saved, cur;
    memset(&host, 0, sizeof(host));
    host.sa_sigaction = st_race_host_handler;
    host.sa_flags = SA_SIGINFO;
    sigemptyset(&host.sa_mask);
    sigaction(SIGBUS, &host, &saved);
#if defined(RT_HAS_TSAN) || defined(RT_HAS_ASAN)
    const int raises = 4000;
#else
    const int raises = 40000;
#endif
    StRaceCtl ctl;
    atomic_init(&ctl.stop, false);
    atomic_init(&ctl.cycles, 0);
    g_st_race_hits = 0;
    pthread_t t;
    pthread_create(&t, NULL, st_race_toggler, &ctl);
    for (int spin = 0; spin < 1000000 && atomic_load(&ctl.cycles) == 0; ++spin) sched_yield();
    for (int i = 0; i < raises; ++i) raise(SIGBUS);
    atomic_store(&ctl.stop, true);
    pthread_join(t, NULL);
    st_check(g_st_race_hits == raises && atomic_load(&ctl.cycles) > 0,
             "M3 every SIGBUS raised while another thread installs and uninstalls the guard reaches the host once");
    sigaction(SIGBUS, NULL, &cur);
    st_check((cur.sa_flags & SA_SIGINFO) && cur.sa_sigaction == st_race_host_handler,
             "M3 the host handler is current again after the install/uninstall race");
    sigaction(SIGBUS, &saved, NULL);
}

static volatile sig_atomic_t g_st_oneshot_hits = 0;

/* One-shot (SA_RESETHAND) host handler. */
static void st_oneshot_handler(int sig, siginfo_t *si, void *uc) {
    (void)sig;
    (void)si;
    (void)uc;
    g_st_oneshot_hits = g_st_oneshot_hits + 1;
}

/* In a fork() child: installs the one-shot host handler, the runtime guard over it, and raises once;
 * returns 0 when the host handler ran exactly once. */
static int st_oneshot_child_setup(void) {
    alarm(20);
    (void)rt_sigbus_uninstall();
    struct sigaction host;
    memset(&host, 0, sizeof(host));
    host.sa_sigaction = st_oneshot_handler;
    host.sa_flags = SA_SIGINFO | SA_RESETHAND;
    sigemptyset(&host.sa_mask);
    if (sigaction(SIGBUS, &host, NULL) != 0) return 2;
    if (!rt_sigbus_init()) return 4;
    raise(SIGBUS);
    return g_st_oneshot_hits == 1 ? 0 : 3;
}

/* Waits for a child, retrying on EINTR; returns its wait status (0 for a failed fork). */
static int st_wait_child(pid_t pid) {
    int status = 0;
    if (pid <= 0) return 0x7f00;
    while (waitpid(pid, &status, 0) < 0) {
        if (errno != EINTR) return 0x7f00;
    }
    return status;
}

/* Chaining honors SA_RESETHAND: the host's one-shot handler runs once, the next unarmed SIGBUS takes the
 * default action, and uninstall then restores SIG_DFL instead of the spent handler. */
static void st_sigbus_resethand(void) {
    fflush(stdout);
    pid_t pid = fork();
    if (pid == 0) {
        int rc = st_oneshot_child_setup();
        if (rc != 0) _exit(rc);
        raise(SIGBUS); /* default action: the child dies with SIGBUS here */
        _exit(4);
    }
    int status = st_wait_child(pid);
    bool died = WIFSIGNALED(status) && WTERMSIG(status) == SIGBUS;
#if defined(RT_HAS_ASAN) || defined(RT_HAS_TSAN)
    /* A sanitizer may report the default-action SIGBUS itself and exit non-zero instead. */
    died = died || (WIFEXITED(status) && WEXITSTATUS(status) != 0 && WEXITSTATUS(status) != 2 &&
                    WEXITSTATUS(status) != 3 && WEXITSTATUS(status) != 4 && WEXITSTATUS(status) != 0x7f);
#endif
    st_check(died, "M3 a one-shot (SA_RESETHAND) host handler runs once, then an unarmed SIGBUS takes the default action");
    fflush(stdout);
    pid = fork();
    if (pid == 0) {
        int rc = st_oneshot_child_setup();
        if (rc != 0) _exit(rc);
        if (!rt_sigbus_uninstall()) _exit(5);
        struct sigaction cur;
        if (sigaction(SIGBUS, NULL, &cur) != 0) _exit(6);
        _exit(cur.sa_handler == SIG_DFL ? 0 : 7);
    }
    status = st_wait_child(pid);
    st_check(WIFEXITED(status) && WEXITSTATUS(status) == 0,
             "M3 uninstall after the one-shot handler ran restores SIG_DFL, not the spent handler");
}

/* Queues SIGBUS with si_code code to the calling thread, as the kernel's asynchronous memory-error report
 * (BUS_MCEERR_AO) arrives; returns 0 on success. */
static int st_queue_sigbus(int code) {
    siginfo_t si;
    memset(&si, 0, sizeof(si));
    si.si_signo = SIGBUS;
    si.si_code = code;
    return (int)syscall(SYS_rt_tgsigqueueinfo, (pid_t)getpid(), (pid_t)syscall(SYS_gettid), SIGBUS, &si);
}

/* True when a guarded copy from past the end of a truncated mapping is caught (returns false). */
static bool st_guard_catches(void) {
    char path[PATH_MAX];
    st_tmp_path(path, sizeof(path), "abus");
    int fd = mkstemp(path);
    if (fd < 0 || ftruncate(fd, 8192) != 0) return false;
    unsigned char *p = (unsigned char *)mmap(NULL, 8192, PROT_READ, MAP_SHARED, fd, 0);
    bool caught = false;
    if (p != MAP_FAILED && ftruncate(fd, 0) == 0) {
        unsigned char buf[16];
        caught = !rt_memcpy_sigbus_guarded(buf, p + 4096, sizeof(buf));
    }
    if (p != MAP_FAILED) munmap(p, 8192);
    close(fd);
    unlink(path);
    return caught;
}

/* In a fork() child: installs the guard over disposition dfl and queues an asynchronous BUS_MCEERR_AO to itself.
 * Returns 3 when the signal left it alive (then 0 when the guard still catches a fault, 4 when not). */
static int st_async_child(void (*dfl)(int)) {
    alarm(20);
    (void)rt_sigbus_uninstall();
    signal(SIGBUS, dfl);
    if (!rt_sigbus_init()) return 5;
    if (st_queue_sigbus(BUS_MCEERR_AO) != 0) return 2;
    if (dfl == SIG_DFL) return 3;
    return st_guard_catches() ? 0 : 4;
}

/* A queued or asynchronous SIGBUS never re-executes a fault, so it must not be treated as one: over SIG_DFL it
 * takes the default action, over SIG_IGN it is ignored, and in both cases the guard is never left disabled
 * behind a SIG_DFL disposition. */
static void st_sigbus_async(void) {
    fflush(stdout);
    pid_t pid = fork();
    if (pid == 0) _exit(st_async_child(SIG_DFL));
    int status = st_wait_child(pid);
    bool died = WIFSIGNALED(status) && WTERMSIG(status) == SIGBUS;
#if defined(RT_HAS_ASAN) || defined(RT_HAS_TSAN)
    /* A sanitizer may report the default-action SIGBUS itself and exit non-zero instead. */
    died = died || (WIFEXITED(status) && WEXITSTATUS(status) != 0 && WEXITSTATUS(status) != 2 &&
                    WEXITSTATUS(status) != 3 && WEXITSTATUS(status) != 0x7f);
#endif
    st_check(died, "M3 a queued BUS_MCEERR_AO over SIG_DFL takes the default action instead of disabling the guard");
    fflush(stdout);
    pid = fork();
    if (pid == 0) _exit(st_async_child(SIG_IGN));
    status = st_wait_child(pid);
    char what[160];
    snprintf(what, sizeof(what), "M3 a queued BUS_MCEERR_AO over SIG_IGN is ignored and the guard keeps catching faults (status 0x%x)",
             (unsigned)status);
    st_check(WIFEXITED(status) && WEXITSTATUS(status) == 0, what);
}

typedef struct {
    pthread_mutex_t mu;
    pthread_cond_t cv;
    int state; /* 0 starting, 1 holding the locks, 2 told to release them */
    bool in_call;
} StHold;

/* Holds g_rt_sigbus_mu (and with in_call the entry mutex too, as a running call does) until told to stop. */
static void *st_hold_locks(void *arg) {
    StHold *h = (StHold *)arg;
    if (h->in_call) ffi_lock();
    pthread_mutex_lock(&g_rt_sigbus_mu);
    pthread_mutex_lock(&h->mu);
    h->state = 1;
    pthread_cond_broadcast(&h->cv);
    while (h->state != 2) pthread_cond_wait(&h->cv, &h->mu);
    pthread_mutex_unlock(&h->mu);
    pthread_mutex_unlock(&g_rt_sigbus_mu);
    if (h->in_call) ffi_unlock();
    return NULL;
}

/* A fork() child taken while another thread held the SIGBUS guard lock (optionally inside a call) leaves
 * through exit(), which runs ffi_library_fini, without deadlocking on the inherited locks. */
static void st_fork_exit(bool in_call) {
    (void)pthread_once(&g_ffi_atfork_once, ffi_atfork_register);
    StHold h;
    pthread_mutex_init(&h.mu, NULL);
    pthread_cond_init(&h.cv, NULL);
    h.state = 0;
    h.in_call = in_call;
    pthread_t t;
    pthread_create(&t, NULL, st_hold_locks, &h);
    pthread_mutex_lock(&h.mu);
    while (h.state != 1) pthread_cond_wait(&h.cv, &h.mu);
    pthread_mutex_unlock(&h.mu);
    fflush(stdout);
    fflush(stderr);
    pid_t pid = fork();
    if (pid == 0) {
        alarm(10);
        exit(0); /* destructors run here */
    }
    int status = st_wait_child(pid);
    pthread_mutex_lock(&h.mu);
    h.state = 2;
    pthread_cond_broadcast(&h.cv);
    pthread_mutex_unlock(&h.mu);
    pthread_join(t, NULL);
    pthread_mutex_destroy(&h.mu);
    pthread_cond_destroy(&h.cv);
    char what[200];
    snprintf(what, sizeof(what), "M3 a fork() child exits via exit() while another thread%s holds the SIGBUS guard lock (status 0x%x)",
             in_call ? ", inside a call," : "", (unsigned)status);
    st_check(WIFEXITED(status) && WEXITSTATUS(status) == 0, what);
}

/* Fork with live CPU context holding safetensors + CKPT_ASYNC state: child reclaims CPU-only
 * inherited allocations, resets g_ackpt without hanging, and runs fresh safetensors + CKPT_ASYNC. */
static void st_fork_child_safetensors_ckpt(void) {
    RtFfiState *parent = alien_ml_ffi_gpu_create("cpu", 0, 1);
    st_check(parent != NULL, "fork-st: parent create");
    if (!parent) return;
    float vals[4] = {1.0f, 2.0f, 3.0f, 4.0f};
    uint64_t hp = 0;
    st_check(alien_ml_ffi_upload_f32(parent, vals, 4, &hp) == RT_FFI_OK, "fork-st: parent upload");
    char out[512], cmd[256];
    uint64_t n = 0;
    unsigned long long sid = 0, fid = 0, jid = 0;
    bool pok = st_rpc(parent, "V1 1 SAFETENSORS_SAVE_BEGIN p.safetensors", out, sizeof(out), &n) == RT_FFI_OK &&
               sscanf(out, "OK 1 %llu", &sid) == 1;
    if (pok) {
        snprintf(cmd, sizeof(cmd), "V1 2 SAFETENSORS_SAVE_ADD %llu w %llu", sid, (unsigned long long)hp);
        pok = st_rpc(parent, cmd, out, sizeof(out), &n) == RT_FFI_OK && strncmp(out, "OK 2", 4) == 0;
    }
    if (pok) {
        snprintf(cmd, sizeof(cmd), "V1 3 SAFETENSORS_SAVE_COMMIT %llu", sid);
        pok = st_rpc(parent, cmd, out, sizeof(out), &n) == RT_FFI_OK && strncmp(out, "OK 3", 4) == 0;
    }
    if (pok) {
        pok = st_rpc(parent, "V1 4 SAFETENSORS_OPEN p.safetensors", out, sizeof(out), &n) == RT_FFI_OK &&
              sscanf(out, "OK 4 %llu", &fid) == 1;
    }
    if (pok) {
        pok = st_rpc(parent, "V1 5 CKPT_ASYNC_BEGIN p.ackpt 1 0 1 0 0", out, sizeof(out), &n) == RT_FFI_OK &&
              sscanf(out, "OK 5 %llu", &jid) == 1;
    }
    if (pok) {
        snprintf(cmd, sizeof(cmd), "V1 6 CKPT_ASYNC_ADD %llu w %llu", jid, (unsigned long long)hp);
        pok = st_rpc(parent, cmd, out, sizeof(out), &n) == RT_FFI_OK && strncmp(out, "OK 6", 4) == 0;
    }
    if (pok) {
        snprintf(cmd, sizeof(cmd), "V1 7 CKPT_ASYNC_COMMIT %llu", jid);
        pok = st_rpc(parent, cmd, out, sizeof(out), &n) == RT_FFI_OK && strncmp(out, "OK 7", 4) == 0;
    }
    if (pok) {
        snprintf(cmd, sizeof(cmd), "V1 8 CKPT_ASYNC_WAIT %llu", jid);
        pok = st_rpc(parent, cmd, out, sizeof(out), &n) == RT_FFI_OK && strncmp(out, "OK 8", 4) == 0;
    }
    st_check(pok, "fork-st: parent safetensors + CKPT_ASYNC setup");
    fflush(stdout);
    fflush(stderr);
    pid_t pid = fork();
    if (pid == 0) {
        alarm(15);
        RtFfiState *ch = alien_ml_ffi_gpu_create("cpu", 0, 1);
        if (!ch) _exit(10);
        uint64_t hc = 0;
        if (alien_ml_ffi_upload_f32(ch, vals, 4, &hc) != RT_FFI_OK) _exit(11);
        unsigned long long csid = 0, cfid = 0, cjid = 0;
        if (st_rpc(ch, "V1 1 SAFETENSORS_SAVE_BEGIN c.safetensors", out, sizeof(out), &n) != RT_FFI_OK ||
            sscanf(out, "OK 1 %llu", &csid) != 1) _exit(12);
        snprintf(cmd, sizeof(cmd), "V1 2 SAFETENSORS_SAVE_ADD %llu w %llu", csid, (unsigned long long)hc);
        if (st_rpc(ch, cmd, out, sizeof(out), &n) != RT_FFI_OK || strncmp(out, "OK 2", 4) != 0) _exit(13);
        snprintf(cmd, sizeof(cmd), "V1 3 SAFETENSORS_SAVE_COMMIT %llu", csid);
        if (st_rpc(ch, cmd, out, sizeof(out), &n) != RT_FFI_OK || strncmp(out, "OK 3", 4) != 0) _exit(14);
        if (st_rpc(ch, "V1 4 SAFETENSORS_OPEN c.safetensors", out, sizeof(out), &n) != RT_FFI_OK ||
            sscanf(out, "OK 4 %llu", &cfid) != 1) _exit(15);
        snprintf(cmd, sizeof(cmd), "V1 5 SAFETENSORS_CLOSE %llu", cfid);
        if (st_rpc(ch, cmd, out, sizeof(out), &n) != RT_FFI_OK || strncmp(out, "OK 5", 4) != 0) _exit(16);
        if (st_rpc(ch, "V1 6 CKPT_ASYNC_BEGIN c.ackpt 2 0 1 0 0", out, sizeof(out), &n) != RT_FFI_OK ||
            sscanf(out, "OK 6 %llu", &cjid) != 1) _exit(17);
        snprintf(cmd, sizeof(cmd), "V1 7 CKPT_ASYNC_ADD %llu w %llu", cjid, (unsigned long long)hc);
        if (st_rpc(ch, cmd, out, sizeof(out), &n) != RT_FFI_OK || strncmp(out, "OK 7", 4) != 0) _exit(18);
        snprintf(cmd, sizeof(cmd), "V1 8 CKPT_ASYNC_COMMIT %llu", cjid);
        if (st_rpc(ch, cmd, out, sizeof(out), &n) != RT_FFI_OK || strncmp(out, "OK 8", 4) != 0) _exit(19);
        snprintf(cmd, sizeof(cmd), "V1 9 CKPT_ASYNC_WAIT %llu", cjid);
        if (st_rpc(ch, cmd, out, sizeof(out), &n) != RT_FFI_OK || strncmp(out, "OK 9", 4) != 0) _exit(20);
        if (alien_ml_ffi_destroy(ch) != RT_FFI_OK) _exit(21);
        exit(0);
    }
    int status = st_wait_child(pid);
    st_check(WIFEXITED(status) && WEXITSTATUS(status) == 0,
             "fork-st: child creates fresh context with safetensors + CKPT_ASYNC and exits cleanly");
    if (fid) {
        snprintf(cmd, sizeof(cmd), "V1 9 SAFETENSORS_CLOSE %llu", fid);
        (void)st_rpc(parent, cmd, out, sizeof(out), &n);
    }
    st_check(alien_ml_ffi_destroy(parent) == RT_FFI_OK, "fork-st: parent destroy intact after child fork");
}

/* Stress test: concurrent CKPT_ASYNC_COMMIT (sync_mode=0, 16 MiB tensor) + rapid fork() + exit(0).
 * Verifies atomic ownership transfer in rt_ackpt_writer_main and FFI_FORK_UNUSABLE handling prevent
 * any double-free or crash across 200+ concurrent forks. */
static void st_fork_concurrent_ackpt_commit(void) {
    RtFfiState *parent = alien_ml_ffi_gpu_create("cpu", 0, 1);
    st_check(parent != NULL, "fork-ackpt: parent create");
    if (!parent) return;
    char out[512], cmd[256];
    uint64_t n = 0;
    unsigned long long h = 0;
    /* 16 MiB tensor = 4,194,304 f32 elements */
    bool ok = st_rpc(parent, "V1 1 FILL f32 4194304 1.25", out, sizeof(out), &n) == RT_FFI_OK &&
              sscanf(out, "OK 1 %llu", &h) == 1;
    st_check(ok, "fork-ackpt: allocate 16 MiB f32 tensor");
    if (!ok) {
        (void)alien_ml_ffi_destroy(parent);
        return;
    }
    int bad_children = 0;
    int total_forks = 0;
    for (int round = 0; round < 10 && bad_children == 0; ++round) {
        unsigned long long jid = 0;
        snprintf(cmd, sizeof(cmd), "V1 2 CKPT_ASYNC_BEGIN stress_%d.ackpt %d 0 1 0 0", round, round + 1);
        if (st_rpc(parent, cmd, out, sizeof(out), &n) != RT_FFI_OK || sscanf(out, "OK 2 %llu", &jid) != 1) {
            bad_children++;
            break;
        }
        snprintf(cmd, sizeof(cmd), "V1 3 CKPT_ASYNC_ADD %llu w %llu", jid, h);
        if (st_rpc(parent, cmd, out, sizeof(out), &n) != RT_FFI_OK || strncmp(out, "OK 3", 4) != 0) {
            bad_children++;
            break;
        }
        snprintf(cmd, sizeof(cmd), "V1 4 CKPT_ASYNC_COMMIT %llu", jid);
        if (st_rpc(parent, cmd, out, sizeof(out), &n) != RT_FFI_OK || strncmp(out, "OK 4", 4) != 0) {
            bad_children++;
            break;
        }
        /* Rapidly fork + exit(0) 20 times per 16 MiB background write (200 total forks). */
        for (int f = 0; f < 20; ++f) {
            fflush(stdout);
            fflush(stderr);
            pid_t pid = fork();
            if (pid == 0) {
                alarm(10);
                exit(0);
            }
            if (pid < 0) {
                bad_children++;
                break;
            }
            int st = st_wait_child(pid);
            total_forks++;
            if (!WIFEXITED(st) || WEXITSTATUS(st) != 0) {
                bad_children++;
                break;
            }
        }
        snprintf(cmd, sizeof(cmd), "V1 5 CKPT_ASYNC_WAIT %llu", jid);
        if (st_rpc(parent, cmd, out, sizeof(out), &n) != RT_FFI_OK || strncmp(out, "OK 5", 4) != 0) {
            bad_children++;
            break;
        }
    }
    st_check(bad_children == 0 && total_forks == 200,
             "fork-ackpt: 200 concurrent fork()+exit(0) children during 16 MiB CKPT_ASYNC_COMMIT exit 0 cleanly");
    st_check(alien_ml_ffi_destroy(parent) == RT_FFI_OK, "fork-ackpt: parent destroy clean");
}

static _Atomic bool g_st_sb_stop = false;
static _Atomic int g_st_sb_hits = 0;
static void st_sb_ret_handler(int sig, siginfo_t *info, void *uctx) {
    (void)sig;
    (void)info;
    (void)uctx;
    atomic_fetch_add_explicit(&g_st_sb_hits, 1, memory_order_relaxed);
}
static void *st_sb_raiser_thread(void *arg) {
    (void)arg;
    while (!atomic_load_explicit(&g_st_sb_stop, memory_order_relaxed)) {
        (void)raise(SIGBUS);
    }
    return NULL;
}

/* Stress test: 2 threads continuously firing raise(SIGBUS) through rt_sigbus_handler while parent
 * forks 400 children that exit(0) (invoking rt_sigbus_fini): verifies g_rt_sigbus_in_flight reset
 * in ffi_atfork_child prevents any child hang (0/400 hangs). */
static void st_fork_sigbus_quiescence(void) {
    struct sigaction prev, ret;
    memset(&ret, 0, sizeof(ret));
    ret.sa_sigaction = st_sb_ret_handler;
    ret.sa_flags = SA_SIGINFO;
    sigemptyset(&ret.sa_mask);
    sigaction(SIGBUS, &ret, &prev);
    RtFfiState *st = alien_ml_ffi_create("cpu", 1);
    st_check(st != NULL && rt_sigbus_init(), "fork-sigbus: install rt_sigbus_handler over returning host handler");
    atomic_store(&g_st_sb_stop, false);
    atomic_store(&g_st_sb_hits, 0);
    pthread_t th[2];
    pthread_create(&th[0], NULL, st_sb_raiser_thread, NULL);
    pthread_create(&th[1], NULL, st_sb_raiser_thread, NULL);
    int bad = 0;
    for (int i = 0; i < 400 && bad == 0; ++i) {
        fflush(stdout);
        fflush(stderr);
        pid_t pid = fork();
        if (pid == 0) {
            alarm(5);
            exit(0);
        }
        if (pid < 0) {
            bad++;
            break;
        }
        int status = st_wait_child(pid);
        if (!WIFEXITED(status) || WEXITSTATUS(status) != 0) bad++;
    }
    atomic_store(&g_st_sb_stop, true);
    pthread_join(th[0], NULL);
    pthread_join(th[1], NULL);
    if (st) (void)alien_ml_ffi_destroy(st);
    sigaction(SIGBUS, &prev, NULL);
    st_check(bad == 0 && atomic_load(&g_st_sb_hits) > 0,
             "fork-sigbus: 400 fork()+exit(0) children during active SIGBUS handler traffic exit cleanly (0 hangs)");
}

/* Session ids stop at 2^59 - 1, so an id never wraps to 0 and both it and its handle stay below 2^60. */
static void st_session_id_limit(void) {
    uint64_t saved = g_ffi_next_session_id;
    g_ffi_next_session_id = FFI_SESSION_ID_MAX - 1;
    RtFfiState *st = alien_ml_ffi_create("cpu", 1);
    st_check(st != NULL && alien_ml_ffi_session_id(st) == FFI_SESSION_ID_MAX && (uint64_t)(uintptr_t)st < (UINT64_C(1) << 60),
             "the last session id 2^59 - 1 is usable, and it and its handle fit an Alien fixnum (below 2^60)");
    if (st) alien_ml_ffi_destroy(st);
    st = alien_ml_ffi_create("cpu", 1);
    st_check(st == NULL && strstr(alien_ml_ffi_last_error(), "exhausted") != NULL,
             "create refuses once session ids are exhausted (ids never wrap to 0)");
    if (st) alien_ml_ffi_destroy(st);
    g_ffi_next_session_id = saved;
}

typedef RtFfiState *(*StCreateFn)(const char *, int32_t);
typedef int32_t (*StDestroyFn)(RtFfiState *);
typedef int32_t (*StRpcFn)(RtFfiState *, const char *, uint64_t, char *, uint64_t, uint64_t *);
typedef int32_t (*StDownloadFn)(RtFfiState *, uint64_t, void *, uint64_t, uint64_t *);
typedef int32_t (*StPinnedAllocFn)(RtFfiState *, uint64_t, void **);
typedef int32_t (*StUploadF32Fn)(RtFfiState *, const float *, int64_t, uint64_t *);
typedef int32_t (*StDownloadF32Fn)(RtFfiState *, uint64_t, float *, int64_t, int64_t *);
typedef int32_t (*StFreeFn)(RtFfiState *, uint64_t);
typedef int32_t (*StPlanStatsFn)(RtFfiState *, int64_t, RtDlPlanStats *);

/* Through a dlopen'ed library: maps a 64-float file, truncates it, and checks that a typed download reports
 * the caught SIGBUS (RT_FFI_E_RPC "ERR_IO ...") instead of dying. */
static bool st_dl_fault(StRpcFn rpc, StDownloadFn download, RtFfiState *st) {
    char path[PATH_MAX];
    st_tmp_path(path, sizeof(path), "dlbus");
    int fd = mkstemp(path);
    char line[PATH_MAX + 64], out[512];
    uint64_t n = 0;
    snprintf(line, sizeof(line), "V1 1 TBE_MMAP_OPEN %s f32 64", path);
    bool ok = fd >= 0 && ftruncate(fd, 256) == 0 && rpc(st, line, strlen(line), out, sizeof(out) - 1, &n) == 0;
    out[n] = '\0';
    unsigned long long h = 0;
    ok = ok && sscanf(out, "OK 1 %llu", &h) == 1 && ftruncate(fd, 0) == 0;
    float buf[64];
    uint64_t nb = 0;
    ok = ok && download(st, (uint64_t)h, buf, sizeof(buf), &nb) == RT_FFI_E_RPC;
    snprintf(line, sizeof(line), "V1 2 FREE %llu", h);
    (void)rpc(st, line, strlen(line), out, sizeof(out) - 1, &n);
    if (fd >= 0) close(fd);
    unlink(path);
    return ok;
}

/* dlclose without destroy (a contract violation) after the guard was installed: unloading must still hand
 * SIGBUS back to the host, so a host fault in a fork() child reaches the host handler instead of jumping
 * into unmapped code (SIGSEGV). Returns the number of failed checks. */
static int st_dlclose_live(const char *lib_path) {
    void *lib = dlopen(lib_path, RTLD_NOW | RTLD_LOCAL);
    StCreateFn create = lib ? (StCreateFn)dlsym(lib, "alien_ml_ffi_create") : NULL;
    StRpcFn rpc = lib ? (StRpcFn)dlsym(lib, "alien_ml_ffi_rpc") : NULL;
    StDownloadFn download = lib ? (StDownloadFn)dlsym(lib, "alien_ml_ffi_download") : NULL;
    RtFfiState *st = (create && rpc && download) ? create("cpu", 1) : NULL;
    bool installed = st != NULL && st_dl_fault(rpc, download, st);
    printf("%s dlopen host: a fresh copy installs the guard and catches a fault\n", installed ? "[PASS]" : "[FAIL]");
    if (lib) dlclose(lib); /* the session is left live on purpose */
    struct sigaction cur;
    sigaction(SIGBUS, NULL, &cur);
    bool restored = (cur.sa_flags & SA_SIGINFO) && cur.sa_sigaction == st_host_bus_handler;
    printf("%s dlopen host: dlclose without destroy restores the host handler\n", restored ? "[PASS]" : "[FAIL]");
    fflush(stdout);
    pid_t pid = fork();
    if (pid == 0) _exit(st_host_fault() ? 0 : 1);
    int status = st_wait_child(pid);
    bool child_ok = WIFEXITED(status) && WEXITSTATUS(status) == 0;
    printf("%s dlopen host: a host fault in a fork() child after that dlclose reaches the host handler (status 0x%x)\n",
           child_ok ? "[PASS]" : "[FAIL]", (unsigned)status);
    return !installed + !restored + !child_ok;
}

/* Isolated child checks for DSO dlclose unload vs stuck-capture RTLD_NODELETE pin. */
static int st_dlclose_clean_unload(const char *lib_path) {
    signal(SIGBUS, SIG_DFL);
    void *lib = dlopen(lib_path, RTLD_NOW | RTLD_LOCAL);
    StCreateFn create = lib ? (StCreateFn)dlsym(lib, "alien_ml_ffi_create") : NULL;
    StDestroyFn destroy = lib ? (StDestroyFn)dlsym(lib, "alien_ml_ffi_destroy") : NULL;
    RtFfiState *st = (create && destroy) ? create("cpu", 1) : NULL;
    bool ok = (st != NULL && destroy(st) == RT_FFI_OK);
    if (lib) dlclose(lib);
    void *still = dlopen(lib_path, RTLD_LAZY | RTLD_NOLOAD);
    if (still) dlclose(still);
    ok = ok && (still == NULL);
    printf("%s dlopen host: clean 0-stuck dlclose unloads DSO (RTLD_NOLOAD == NULL)\n", ok ? "[PASS]" : "[FAIL]");
    return ok ? 0 : 1;
}

/* Clean mock-CUDA PLAN_RUN (CUDA Graph capture + replay -> exercises st->plan_capture_scratch,
 * st->plan_scratch, st->disp_scratch) followed by destroy + dlclose across 5 cycles: must unload
 * DSO on every cycle, leak 0 B under Valgrind, and stay bounded (< 64 KiB) in mallinfo2().uordblks. */
static int st_dlclose_plan_clean(const char *lib_path) {
    signal(SIGBUS, SIG_DFL);
    const char *prev_pcg = getenv("ALIEN_ML_PLAN_CGRAPH");
    char prev_pcg_buf[64] = {0};
    bool had_pcg = prev_pcg != NULL;
    if (had_pcg) snprintf(prev_pcg_buf, sizeof(prev_pcg_buf), "%s", prev_pcg);
    setenv("ALIEN_ML_PLAN_CGRAPH", "1", 1);
    bool ok = true;
    size_t uord_base = 0;
    size_t uord_after = 0;
    for (int cyc = 0; ok && cyc < 5; ++cyc) {
        void *lib = dlopen(lib_path, RTLD_NOW | RTLD_LOCAL);
        StCreateFn create = lib ? (StCreateFn)dlsym(lib, "alien_ml_ffi_create") : NULL;
        StDestroyFn destroy = lib ? (StDestroyFn)dlsym(lib, "alien_ml_ffi_destroy") : NULL;
        StRpcFn rpc = lib ? (StRpcFn)dlsym(lib, "alien_ml_ffi_rpc") : NULL;
        StUploadF32Fn upload_f32 = lib ? (StUploadF32Fn)dlsym(lib, "alien_ml_ffi_upload_f32") : NULL;
        StDownloadF32Fn download_f32 = lib ? (StDownloadF32Fn)dlsym(lib, "alien_ml_ffi_download_f32") : NULL;
        StFreeFn free_h = lib ? (StFreeFn)dlsym(lib, "alien_ml_ffi_free") : NULL;
        StPlanStatsFn plan_stats = lib ? (StPlanStatsFn)dlsym(lib, "alien_ml_dlpack_plan_stats") : NULL;
        RtFfiState *st = (create && destroy && rpc && upload_f32 && download_f32 && free_h && plan_stats)
                             ? create("cuda", 0)
                             : NULL;
        ok = (st != NULL);
        float in[16], out[16];
        for (int i = 0; i < 16; ++i) in[i] = (float)(i + 1 + cyc);
        uint64_t in_h = 0;
        if (ok) ok = (upload_f32(st, in, 16, &in_h) == RT_FFI_OK && in_h != 0);
        char resp[512], cmd[256];
        uint64_t rn = 0;
        unsigned long long pid = 0;
        if (ok) {
            const char *plan = "V1 1 PLAN_CREATE_INLINE INPUTS 1;OUTPUTS 1 2;NOPS 3;"
                               "FILL f32 16 3.0;EW_BINARY add p:0 r:0;EW_BINARY mul r:1 r:0";
            ok = rpc(st, plan, strlen(plan), resp, sizeof(resp) - 1, &rn) == RT_FFI_OK &&
                 (resp[rn] = '\0', sscanf(resp, "OK 1 %llu", &pid) == 1 && pid > 0);
        }
        for (int run = 0; ok && run < 2; ++run) {
            snprintf(cmd, sizeof(cmd), "V1 %d PLAN_RUN %llu 1 %" PRIu64 " 0", 2 + run, pid, in_h);
            unsigned long long oh = 0;
            ok = rpc(st, cmd, strlen(cmd), resp, sizeof(resp) - 1, &rn) == RT_FFI_OK &&
                 (resp[rn] = '\0', sscanf(resp, "OK %*d %llu", &oh) == 1 && oh > 0);
            int64_t got = 0;
            if (ok) {
                memset(out, 0, sizeof(out));
                ok = download_f32(st, (uint64_t)oh, out, 16, &got) == RT_FFI_OK && got == 16;
                for (int i = 0; ok && i < 16; ++i) {
                    float exp = (in[i] + 3.0f) * 3.0f;
                    if (out[i] != exp) ok = false;
                }
                if (free_h(st, (uint64_t)oh) != RT_FFI_OK) ok = false;
            }
        }
        if (ok) {
            RtDlPlanStats ps;
            memset(&ps, 0, sizeof(ps));
            ok = plan_stats(st, (int64_t)pid, &ps) == RT_FFI_OK &&
                 ps.cg_captured == 1 && ps.cg_captures == 1 && ps.cg_replays == 1;
        }
        if (st && pid > 0) {
            snprintf(cmd, sizeof(cmd), "V1 9 PLAN_FREE %llu", pid);
            (void)rpc(st, cmd, strlen(cmd), resp, sizeof(resp) - 1, &rn);
        }
        if (st && in_h != 0) (void)free_h(st, in_h);
        if (st) ok = (destroy(st) == RT_FFI_OK) && ok;
        if (lib) dlclose(lib);
        void *still = dlopen(lib_path, RTLD_LAZY | RTLD_NOLOAD);
        if (still) dlclose(still);
        ok = ok && (still == NULL);
#if ST_HAS_MALLINFO2
        struct mallinfo2 mi = mallinfo2();
        if (cyc == 0) uord_base = mi.uordblks;
        if (cyc == 4) uord_after = mi.uordblks;
#endif
    }
    if (had_pcg) setenv("ALIEN_ML_PLAN_CGRAPH", prev_pcg_buf, 1);
    else unsetenv("ALIEN_ML_PLAN_CGRAPH");
    size_t leak_delta = (uord_after > uord_base) ? (uord_after - uord_base) : 0u;
    ok = ok && (leak_delta < 65536u);
    printf("%s dlopen host: 5x clean mock-CUDA PLAN_RUN capture+replay destroy+dlclose unloads cleanly (uordblks delta=%zu B)\n",
           ok ? "[PASS]" : "[FAIL]", leak_delta);
    return ok ? 0 : 1;
}

static int st_dlclose_stuck_pin(const char *lib_path) {
    signal(SIGBUS, SIG_DFL);
    void *lib = dlopen(lib_path, RTLD_NOW | RTLD_LOCAL);
    StCreateFn create = lib ? (StCreateFn)dlsym(lib, "alien_ml_ffi_create") : NULL;
    StDestroyFn destroy = lib ? (StDestroyFn)dlsym(lib, "alien_ml_ffi_destroy") : NULL;
    StRpcFn rpc = lib ? (StRpcFn)dlsym(lib, "alien_ml_ffi_rpc") : NULL;
    StPinnedAllocFn palloc = lib ? (StPinnedAllocFn)dlsym(lib, "alien_ml_ffi_pinned_alloc") : NULL;
    RtFfiState *st = (create && destroy && rpc && palloc) ? create("cuda", 0) : NULL;
    void *pinned = NULL;
    char out[512];
    uint64_t n = 0;
    bool ok = (st != NULL && palloc(st, 4096u, &pinned) == RT_FFI_OK && pinned != NULL);
    if (ok) {
        /* Graph A stays live (its exec must stay owned through the stuck shutdown), then capture B. */
        const char *a1 = "V1 11 CGRAPH_BEGIN";
        const char *a2 = "V1 12 CGRAPH_END";
        ok = rpc(st, a1, strlen(a1), out, sizeof(out) - 1, &n) == RT_FFI_OK &&
             (out[n] = '\0', strncmp(out, "OK 11", 5) == 0) &&
             rpc(st, a2, strlen(a2), out, sizeof(out) - 1, &n) == RT_FFI_OK &&
             (out[n] = '\0', strncmp(out, "OK 12", 5) == 0);
    }
    if (ok) {
        const char *c1 = "V1 1 CGRAPH_BEGIN";
        ok = rpc(st, c1, strlen(c1), out, sizeof(out) - 1, &n) == RT_FFI_OK &&
             (out[n] = '\0', strncmp(out, "OK 1", 4) == 0);
    }
    if (ok) {
        setenv("ALIEN_ML_MOCK_CUDA_STUCK_END_RC", "908", 1);
        const char *c2 = "V1 2 CGRAPH_END";
        ok = rpc(st, c2, strlen(c2), out, sizeof(out) - 1, &n) == RT_FFI_OK &&
             (out[n] = '\0', strstr(out, "ERR_SESSION_POISONED") != NULL);
    }
    if (st) ok = (destroy(st) == RT_FFI_OK) && ok;
    unsetenv("ALIEN_ML_MOCK_CUDA_STUCK_END_RC");
    if (lib) dlclose(lib);
    void *still = dlopen(lib_path, RTLD_LAZY | RTLD_NOLOAD);
    bool pinned_dso = (still != NULL);
    if (still) dlclose(still);
    ok = ok && pinned_dso;
    printf("%s dlopen host: live Graph A + stuck-capture CGRAPH_END 908 dlclose keeps DSO pinned (RTLD_NOLOAD != NULL)\n",
           ok ? "[PASS]" : "[FAIL]");
    return ok ? 0 : 1;
}

/* --dlopen mode: the same SIGBUS sequence against a built libalien_ml_rt.so, then dlclose, then a host
 * fault (a dangling runtime handler would turn it into SIGSEGV). Uses only the library's C ABI. */
static int st_dlopen_host(const char *lib_path) {
    setvbuf(stdout, NULL, _IONBF, 0);
    int fails = 0;
    /* Run clean-unload and stuck-pin DSO checks in isolated children before SIGBUS chaining. */
    {
        fflush(stdout);
        pid_t cpid = fork();
        if (cpid == 0) _exit(st_dlclose_clean_unload(lib_path));
        int cstatus = st_wait_child(cpid);
        if (!(WIFEXITED(cstatus) && WEXITSTATUS(cstatus) == 0)) fails++;
    }
    {
        const char *cl = getenv("ALIEN_ML_CUDA_LIB");
        if (cl && cl[0] != '\0') {
            fflush(stdout);
            pid_t ppid = fork();
            if (ppid == 0) _exit(st_dlclose_plan_clean(lib_path));
            int pstatus = st_wait_child(ppid);
            if (!(WIFEXITED(pstatus) && WEXITSTATUS(pstatus) == 0)) fails++;
            fflush(stdout);
            pid_t spid = fork();
            if (spid == 0) _exit(st_dlclose_stuck_pin(lib_path));
            int sstatus = st_wait_child(spid);
            if (!(WIFEXITED(sstatus) && WEXITSTATUS(sstatus) == 0)) fails++;
        } else {
            printf("[SKIP] dlopen host: mock-CUDA clean plan & stuck-capture checks (ALIEN_ML_CUDA_LIB not set)\n");
        }
    }
    struct sigaction host;
    memset(&host, 0, sizeof(host));
    host.sa_sigaction = st_host_bus_handler;
    host.sa_flags = SA_SIGINFO;
    sigemptyset(&host.sa_mask);
    sigaction(SIGBUS, &host, NULL);
    /* Run st_dlclose_live in an isolated fresh subprocess BEFORE this process pins the DSO on
     * chained-host-handler destroy, so dlclose-without-destroy exercises an unpinned fresh copy. */
    {
        fflush(stdout);
        pid_t lpid = fork();
        if (lpid == 0) _exit(st_dlclose_live(lib_path) ? 1 : 0);
        int lstatus = st_wait_child(lpid);
        if (!(WIFEXITED(lstatus) && WEXITSTATUS(lstatus) == 0)) fails++;
    }
    void *lib = dlopen(lib_path, RTLD_NOW | RTLD_LOCAL);
    if (!lib) {
        printf("[FAIL] dlopen %s: %s\n", lib_path, dlerror());
        return 1;
    }
    StCreateFn create = (StCreateFn)dlsym(lib, "alien_ml_ffi_create");
    StDestroyFn destroy = (StDestroyFn)dlsym(lib, "alien_ml_ffi_destroy");
    StRpcFn rpc = (StRpcFn)dlsym(lib, "alien_ml_ffi_rpc");
    StDownloadFn download = (StDownloadFn)dlsym(lib, "alien_ml_ffi_download");
    RtFfiState *st = (create && destroy && rpc && download) ? create("cpu", 1) : NULL;
    if (!st) {
        printf("[FAIL] dlopen host: create\n");
        return 1;
    }
    for (int round = 0; round < 2; ++round) {
        bool ok = st_dl_fault(rpc, download, st);
        printf("%s dlopen host: runtime fault %d is ERR_IO\n", ok ? "[PASS]" : "[FAIL]", round);
        fails += !ok;
        bool hf = st_host_fault();
        printf("%s dlopen host: unarmed host fault %d chained with the kernel's siginfo\n", hf ? "[PASS]" : "[FAIL]", round);
        fails += !hf;
    }
    destroy(st);
    struct sigaction cur;
    sigaction(SIGBUS, NULL, &cur);
    bool restored = (cur.sa_flags & SA_SIGINFO) && cur.sa_sigaction == st_host_bus_handler;
    printf("%s dlopen host: destroy restores the host handler\n", restored ? "[PASS]" : "[FAIL]");
    fails += !restored;
    dlclose(lib);
    bool after = st_host_fault();
    printf("%s dlopen host: host fault after dlclose reaches the host handler\n", after ? "[PASS]" : "[FAIL]");
    fails += !after;
    /* 5 cycles of dlopen -> create -> SAFETENSORS_SAVE/OPEN -> destroy -> dlclose:
     * verifies rt_sigbus_fini() frees chain records with 0 bytes lost across repeated unloads. */
    {
        bool cyc_ok = true;
        for (int cyc = 0; cyc < 5 && cyc_ok; ++cyc) {
            void *lh = dlopen(lib_path, RTLD_NOW | RTLD_LOCAL);
            if (!lh) { cyc_ok = false; break; }
            StCreateFn cr = (StCreateFn)dlsym(lh, "alien_ml_ffi_create");
            StDestroyFn ds = (StDestroyFn)dlsym(lh, "alien_ml_ffi_destroy");
            StRpcFn rp = (StRpcFn)dlsym(lh, "alien_ml_ffi_rpc");
            RtFfiState *cs = (cr && ds && rp) ? cr("cpu", 1) : NULL;
            if (!cs) { dlclose(lh); cyc_ok = false; break; }
            char out[512], cmd[256];
            uint64_t n = 0;
            unsigned long long h = 0, sid = 0, fid = 0;
            const char *c1 = "V1 1 FILL f32 4 1.0";
            cyc_ok = rp(cs, c1, strlen(c1), out, sizeof(out) - 1, &n) == 0 &&
                     (out[n] = '\0', sscanf(out, "OK 1 %llu", &h) == 1);
            if (cyc_ok) {
                const char *c2 = "V1 2 SAFETENSORS_SAVE_BEGIN cyc.safetensors";
                cyc_ok = rp(cs, c2, strlen(c2), out, sizeof(out) - 1, &n) == 0 &&
                         (out[n] = '\0', sscanf(out, "OK 2 %llu", &sid) == 1);
            }
            if (cyc_ok) {
                snprintf(cmd, sizeof(cmd), "V1 3 SAFETENSORS_SAVE_ADD %llu w %llu", sid, h);
                cyc_ok = rp(cs, cmd, strlen(cmd), out, sizeof(out) - 1, &n) == 0 && strncmp(out, "OK 3", 4) == 0;
            }
            if (cyc_ok) {
                snprintf(cmd, sizeof(cmd), "V1 4 SAFETENSORS_SAVE_COMMIT %llu", sid);
                cyc_ok = rp(cs, cmd, strlen(cmd), out, sizeof(out) - 1, &n) == 0 && strncmp(out, "OK 4", 4) == 0;
            }
            if (cyc_ok) {
                const char *c5 = "V1 5 SAFETENSORS_OPEN cyc.safetensors";
                cyc_ok = rp(cs, c5, strlen(c5), out, sizeof(out) - 1, &n) == 0 &&
                         (out[n] = '\0', sscanf(out, "OK 5 %llu", &fid) == 1);
            }
            if (cyc_ok) {
                snprintf(cmd, sizeof(cmd), "V1 6 SAFETENSORS_CLOSE %llu", fid);
                cyc_ok = rp(cs, cmd, strlen(cmd), out, sizeof(out) - 1, &n) == 0 && strncmp(out, "OK 6", 4) == 0;
            }
            ds(cs);
            dlclose(lh);
        }
        printf("%s dlopen host: 5x dlopen -> SAFETENSORS_OPEN -> destroy -> dlclose cycles clean\n",
               cyc_ok ? "[PASS]" : "[FAIL]");
        fails += !cyc_ok;
    }
    if (fails) {
        printf("[FAIL] rt_ffi dlopen host: %d failed checks\n", fails);
        return 1;
    }
    printf("[PASS] rt_ffi dlopen host\n");
    return 0;
}

/* ---------------------------------------------------------------------------
 * M5 + CUDA pins, against the context-tracking driver mock (ALIEN_ML_FFI_SELFTEST_CUDA=1)
 * --------------------------------------------------------------------------- */

typedef CUresult (*StCtxSetFn)(CUcontext);
typedef CUresult (*StCtxGetFn)(CUcontext *);
typedef long (*StShimCountFn)(void);

typedef struct {
    RtFfiState *st;
    StCtxSetFn ctx_set;
    StCtxGetFn ctx_get;
    int tid;
    int errors;
    int ctx_leaks;
} StCudaWorker;

/* A non-creating thread that has its own (foreign) context bound uploads, downloads and frees: every
 * call must bind the session context and give the thread its own binding back. */
static void *st_cuda_worker(void *arg) {
    StCudaWorker *w = (StCudaWorker *)arg;
    CUcontext foreign = (CUcontext)(uintptr_t)(0x5000u + (unsigned)w->tid * 16u);
    if (w->ctx_set) w->ctx_set(foreign);
    float a[32], b[32];
    for (int it = 0; it < 64; ++it) {
        for (int i = 0; i < 32; ++i) a[i] = (float)(w->tid * 100 + it + i);
        uint64_t h = 0;
        int64_t got = 0;
        if (alien_ml_ffi_upload_f32(w->st, a, 32, &h) != RT_FFI_OK ||
            alien_ml_ffi_download_f32(w->st, h, b, 32, &got) != RT_FFI_OK || got != 32 || memcmp(a, b, sizeof(a)) != 0 ||
            alien_ml_ffi_free(w->st, h) != RT_FFI_OK) {
            w->errors++;
        }
        CUcontext now = NULL;
        if (w->ctx_get && (w->ctx_get(&now) != CUDA_SUCCESS || now != foreign)) w->ctx_leaks++;
    }
    return NULL;
}

typedef void (*StFailSetFn)(int);

/* In a fork() child (leaked mock device memory never reaches LeakSanitizer): a destroy whose bind of the
 * session context fails runs no driver call in the caller's foreign context, succeeds, and hands that
 * context back. Returns the child's exit code. */
static int st_destroy_unbound_child(StCtxSetFn ctx_set, StCtxGetFn ctx_get, StFailSetFn fail_set, StShimCountFn foreign_calls) {
    alarm(30);
    CUcontext foreign = (CUcontext)(uintptr_t)0x9100u;
    ctx_set(foreign);
    RtFfiState *st = alien_ml_ffi_create("cuda", 1);
    if (st == NULL) return 2;
    float v[256];
    memset(v, 0, sizeof(v));
    uint64_t h = 0;
    if (alien_ml_ffi_upload_f32(st, v, 256, &h) != RT_FFI_OK) return 3;
    long before = foreign_calls();
    fail_set(1); /* the destroy's bind of the session context fails */
    if (alien_ml_ffi_destroy(st) != RT_FFI_OK) return 4;
    CUcontext now = NULL;
    ctx_get(&now);
    if (now != foreign) return 5;
    return foreign_calls() == before ? 0 : 6;
}

/* M5: when destroy cannot bind the session context, it leaves the device state to the driver instead of
 * tearing it down in the caller's context. */
static void st_cuda_destroy_unbound(void *drv, StCtxSetFn ctx_set, StCtxGetFn ctx_get) {
    StFailSetFn fail_set = NULL;
    StShimCountFn foreign_calls = NULL;
    void *sym = dlsym(drv, "alien_mock_fail_ctx_set");
    memcpy(&fail_set, &sym, sizeof(sym));
    sym = dlsym(drv, "alien_mock_foreign_calls");
    memcpy(&foreign_calls, &sym, sizeof(sym));
    st_check(fail_set != NULL && foreign_calls != NULL, "M5 the mock can fail a context bind and count foreign-context calls");
    if (fail_set == NULL || foreign_calls == NULL) return;
    fflush(stdout);
    fflush(stderr);
    pid_t pid = fork();
    if (pid == 0) _exit(st_destroy_unbound_child(ctx_set, ctx_get, fail_set, foreign_calls));
    int status = st_wait_child(pid);
    char what[200];
    snprintf(what, sizeof(what),
             "M5 a destroy whose session-context bind fails runs no driver call in the caller's context and hands it back (status 0x%x)",
             (unsigned)status);
    st_check(WIFEXITED(status) && WEXITSTATUS(status) == 0, what);
}

typedef CUresult (*StRetainFn)(CUcontext *, CUdevice);
typedef CUresult (*StReleaseFn)(CUdevice);
typedef CUresult (*StStateFn)(CUdevice, unsigned int *, int *);

/* M5 around the session's own lifetime: create and destroy give the calling thread its own binding back
 * (also a failed create, and a shared primary context the host still retains), and alien_ml_ffi_stats
 * never touches the driver. */
static void st_cuda_ctx_lifecycle(void *drv, StCtxSetFn ctx_set, StCtxGetFn ctx_get, StShimCountFn unbound) {
    CUcontext now = NULL;
    CUcontext foreign = (CUcontext)(uintptr_t)0x9000u;
    ctx_set(foreign);
    RtFfiState *st = alien_ml_ffi_create("cuda", 2);
    ctx_get(&now);
    st_check(st != NULL && now == foreign, "M5 create(cuda) gives the creating thread its own context back");
    if (st) {
        enum { N = 1024 };
        float src[N];
        for (int i = 0; i < N; ++i) src[i] = 2.0f;
        uint64_t h = 0;
        RtDLManagedTensor *mt = NULL;
        int64_t shp[1] = {N};
        bool ok = alien_ml_ffi_upload_f32(st, src, N, &h) == RT_FFI_OK &&
                  alien_ml_ffi_dlpack_export(st, h, 1, shp, &mt) == RT_FFI_OK && alien_ml_ffi_free(st, h) == RT_FFI_OK;
        if (mt) mt->deleter(mt);
        long base = unbound();
        int64_t ah = -1;
        ok = ok && alien_ml_ffi_stats(st, &ah, NULL, NULL) == RT_FFI_OK;
        ctx_get(&now);
        st_check(ok && st_dl().detached == 1 && unbound() == base && now == foreign,
                 "M5 alien_ml_ffi_stats touches no driver state (a finished device block waits for the next call)");
        char out[64];
        uint64_t on = 0;
        ok = alien_ml_ffi_rpc(st, "V1 1 PING", 9, out, sizeof(out), &on) == RT_FFI_OK;
        ctx_get(&now);
        st_check(ok && st_dl().detached == 0 && unbound() == base && now == foreign,
                 "M5 the next call frees that block with the session context bound");
        st_check(alien_ml_ffi_destroy(st) == RT_FFI_OK, "M5 destroy");
        ctx_get(&now);
        st_check(now == foreign, "M5 destroy gives the calling thread its own context back");
    }
    const char *xdg = getenv("XDG_CACHE_HOME");
    char *xdg_saved = xdg ? strdup(xdg) : NULL;
    setenv("XDG_CACHE_HOME", "/dev/null/impossible", 1);
    ctx_set(foreign);
    st = alien_ml_ffi_create("cuda", 2);
    ctx_get(&now);
    st_check(st == NULL && now == foreign, "M5 a create(cuda) failing after CUDA init gives the thread its own context back");
    if (st) alien_ml_ffi_destroy(st);
    if (xdg_saved) {
        setenv("XDG_CACHE_HOME", xdg_saved, 1);
        free(xdg_saved);
    } else {
        unsetenv("XDG_CACHE_HOME");
    }
    StRetainFn retain = NULL;
    StReleaseFn release = NULL;
    StStateFn state = NULL;
    void *sym = dlsym(drv, "cuDevicePrimaryCtxRetain");
    memcpy(&retain, &sym, sizeof(sym));
    sym = dlsym(drv, "cuDevicePrimaryCtxRelease_v2");
    memcpy(&release, &sym, sizeof(sym));
    sym = dlsym(drv, "cuDevicePrimaryCtxGetState");
    memcpy(&state, &sym, sizeof(sym));
    CUcontext p0 = NULL;
    st_check(retain && release && state && retain(&p0, 0) == CUDA_SUCCESS && p0 != NULL,
             "M5 the mock tracks primary context retains");
    if (p0 != NULL) {
        ctx_set(p0);
        st = alien_ml_ffi_create("cuda", 2);
        uint64_t h = 0;
        float four[4] = {1.0f, 2.0f, 3.0f, 4.0f};
        bool ok = st != NULL && alien_ml_ffi_upload_f32(st, four, 4, &h) == RT_FFI_OK && alien_ml_ffi_free(st, h) == RT_FFI_OK;
        ok = ok && alien_ml_ffi_destroy(st) == RT_FFI_OK;
        ctx_get(&now);
        st_check(ok && now == p0, "M5 destroy keeps a host-retained shared primary context bound on the calling thread");
        release(0);
        ctx_set(p0);
        st = alien_ml_ffi_create("cuda", 2);
        ok = st != NULL && alien_ml_ffi_destroy(st) == RT_FFI_OK;
        ctx_get(&now);
        st_check(ok && now == NULL, "M5 destroy does not rebind a primary context that nothing keeps active");
    }
    st_cuda_destroy_unbound(drv, ctx_set, ctx_get);
    ctx_set(NULL);
}

static CUresult (*g_st_wu_orig_launch)(CUfunction, unsigned int, unsigned int, unsigned int,
                                       unsigned int, unsigned int, unsigned int,
                                       unsigned int, CUstream, void **, void **) = NULL;
static CUresult (*g_st_wu_orig_sync)(CUstream) = NULL;
static RtState *g_st_wu_rt = NULL;
static RtCompiledPlan *g_st_wu_pl = NULL;
static int g_st_wu_syncs_before_eager = 0;
static int g_st_wu_active_at_sync = -1;
static int g_st_wu_active_at_eager = -1;
static bool g_st_wu_failed = false;
static bool g_st_wu_eager_launched = false;
static bool g_st_wu_fail_drain_sync = false;

static CUresult st_wu_hook_launch(CUfunction f, unsigned int gx, unsigned int gy, unsigned int gz,
                                  unsigned int bx, unsigned int by, unsigned int bz,
                                  unsigned int smem, CUstream s, void **params, void **extra) {
    if (!g_st_wu_failed && g_st_wu_rt && g_st_wu_rt->plan_warmup_dry &&
        g_st_wu_pl && g_st_wu_pl->n_ops >= 2 &&
        g_st_wu_pl->ops[1].dscratch && g_st_wu_pl->ops[1].dscratch->ptr != 0) {
        g_st_wu_failed = true;
        return (CUresult)999;
    }
    if (g_st_wu_failed) {
        if (!g_st_wu_eager_launched && g_st_wu_rt) g_st_wu_active_at_eager = g_st_wu_rt->active_handles;
        g_st_wu_eager_launched = true;
    }
    return g_st_wu_orig_launch(f, gx, gy, gz, bx, by, bz, smem, s, params, extra);
}

static CUresult st_wu_hook_sync(CUstream s) {
    if (g_st_wu_failed && !g_st_wu_eager_launched) {
        if (g_st_wu_syncs_before_eager == 0 && g_st_wu_rt) g_st_wu_active_at_sync = g_st_wu_rt->active_handles;
        g_st_wu_syncs_before_eager++;
        if (g_st_wu_fail_drain_sync) return (CUresult)999;
    }
    return g_st_wu_orig_sync(s);
}

static bool st_wu_fail_dist_sync(RtState *st, bool wait_all, bool sync_all,
                                 char *errcode, char *errbuf, size_t errsz) {
    (void)st; (void)wait_all; (void)sync_all; (void)errcode; (void)errbuf; (void)errsz;
    return !g_st_wu_failed;
}

static CUresult (*g_st_mod_orig_load)(CUmodule *, const void *, unsigned int, CUjit_option *, void **) = NULL;
static int g_st_mod_load_calls = 0;

static CUresult st_hook_mod_load(CUmodule *m, const void *img, unsigned int nopt,
                                 CUjit_option *opts, void **vals) {
    g_st_mod_load_calls++;
    return g_st_mod_orig_load(m, img, nopt, opts, vals);
}

static CUresult (*g_st_memset_orig)(CUdeviceptr, unsigned char, size_t, CUstream) = NULL;
static bool g_st_memset_fail = false;

static CUresult st_hook_memset(CUdeviceptr dst, unsigned char v, size_t n, CUstream s) {
    if (g_st_memset_fail) return (CUresult)999;
    return g_st_memset_orig(dst, v, n, s);
}

static CUresult (*g_st_psn_orig_ev_sync)(CUevent) = NULL;
static CUresult (*g_st_psn_orig_alloc)(CUdeviceptr *, size_t) = NULL;
static CUresult (*g_st_psn_orig_memset)(CUdeviceptr, unsigned char, size_t, CUstream) = NULL;
static CUresult (*g_st_psn_orig_memset32)(CUdeviceptr, unsigned int, size_t, CUstream) = NULL;
static CUresult (*g_st_psn_orig_launch)(CUfunction, unsigned int, unsigned int, unsigned int,
                                        unsigned int, unsigned int, unsigned int,
                                        unsigned int, CUstream, void **, void **) = NULL;
static bool g_st_psn_armed = false;
static int g_st_psn_drv_calls = 0;

static CUresult st_psn_hook_ev_sync(CUevent ev) {
    (void)ev;
    g_st_psn_armed = true;
    return (CUresult)999;
}

static CUresult st_psn_hook_alloc(CUdeviceptr *p, size_t n) {
    if (g_st_psn_armed) g_st_psn_drv_calls++;
    return g_st_psn_orig_alloc(p, n);
}

static CUresult st_psn_hook_memset(CUdeviceptr dst, unsigned char v, size_t n, CUstream s) {
    if (g_st_psn_armed) g_st_psn_drv_calls++;
    return g_st_psn_orig_memset(dst, v, n, s);
}

static CUresult st_psn_hook_memset32(CUdeviceptr dst, unsigned int v, size_t n, CUstream s) {
    if (g_st_psn_armed) g_st_psn_drv_calls++;
    return g_st_psn_orig_memset32(dst, v, n, s);
}

static CUresult st_psn_hook_launch(CUfunction f, unsigned int gx, unsigned int gy, unsigned int gz,
                                   unsigned int bx, unsigned int by, unsigned int bz,
                                   unsigned int smem, CUstream s, void **params, void **extra) {
    if (g_st_psn_armed) g_st_psn_drv_calls++;
    return g_st_psn_orig_launch(f, gx, gy, gz, bx, by, bz, smem, s, params, extra);
}

static CUevent st_psn_arm_plan_join_fail(RtState *rt, RtCompiledPlan *pl) {
    CUevent ev = NULL;
    if (ffi_bind_cuda(rt) == RT_FFI_OK) {
        if (rt->cu.cuEventCreate) (void)rt->cu.cuEventCreate(&ev, 0u);
        ffi_unbind_cuda(rt);
    }
    pl->cg_async_pending = true;
    pl->cg_async_stream = rt->cu.stream;
    pl->cg_async_ev = ev;
    pl->cg_async_ev_recorded = true;
    pl->cg_async_epoch = 1u;
    g_st_psn_orig_ev_sync = rt->cu.cuEventSynchronize;
    g_st_psn_orig_alloc = rt->cu.cuMemAlloc_v2;
    g_st_psn_orig_memset = rt->cu.cuMemsetD8Async;
    g_st_psn_orig_memset32 = rt->cu.cuMemsetD32Async;
    g_st_psn_orig_launch = rt->cu.cuLaunchKernel;
    g_st_psn_armed = false;
    g_st_psn_drv_calls = 0;
    rt->cu.cuEventSynchronize = st_psn_hook_ev_sync;
    rt->cu.cuMemAlloc_v2 = st_psn_hook_alloc;
    rt->cu.cuMemsetD8Async = st_psn_hook_memset;
    rt->cu.cuMemsetD32Async = st_psn_hook_memset32;
    rt->cu.cuLaunchKernel = st_psn_hook_launch;
    return ev;
}

static void st_psn_disarm(RtState *rt, CUevent ev) {
    rt->cu.cuEventSynchronize = g_st_psn_orig_ev_sync;
    rt->cu.cuMemAlloc_v2 = g_st_psn_orig_alloc;
    rt->cu.cuMemsetD8Async = g_st_psn_orig_memset;
    rt->cu.cuMemsetD32Async = g_st_psn_orig_memset32;
    rt->cu.cuLaunchKernel = g_st_psn_orig_launch;
    if (ev && rt->cu.cuEventDestroy_v2 && ffi_bind_cuda(rt) == RT_FFI_OK) {
        (void)rt->cu.cuEventDestroy_v2(ev);
        ffi_unbind_cuda(rt);
    }
}

#define ST_Q_MAX 256
static CUresult (*g_st_q_orig_alloc)(CUdeviceptr *, size_t) = NULL;
static CUresult (*g_st_q_orig_free)(CUdeviceptr) = NULL;
static CUresult (*g_st_q_orig_ginst)(CUgraphExec *, CUgraph, unsigned long long) = NULL;
static CUresult (*g_st_q_orig_gexec_free)(CUgraphExec) = NULL;
static CUresult (*g_st_q_orig_mod_load)(CUmodule *, const void *, unsigned int, CUjit_option *, void **) = NULL;
static CUresult (*g_st_q_orig_mod_unload)(CUmodule) = NULL;
static CUdeviceptr g_st_q_dev[ST_Q_MAX];
static int g_st_q_dev_n = 0;
static CUgraphExec g_st_q_exec[ST_Q_MAX];
static int g_st_q_exec_n = 0;
static CUmodule g_st_q_mod[ST_Q_MAX];
static int g_st_q_mod_n = 0;
static bool g_st_q_overflow = false;

static CUresult st_q_hook_alloc(CUdeviceptr *p, size_t n) {
    CUresult r = g_st_q_orig_alloc(p, n);
    if (r == CUDA_SUCCESS && p && *p != 0) {
        if (g_st_q_dev_n < ST_Q_MAX) g_st_q_dev[g_st_q_dev_n++] = *p;
        else g_st_q_overflow = true;
    }
    return r;
}

static CUresult st_q_hook_free(CUdeviceptr p) {
    if (p != 0) {
        for (int i = 0; i < g_st_q_dev_n; ++i) {
            if (g_st_q_dev[i] == p) {
                g_st_q_dev[i] = g_st_q_dev[--g_st_q_dev_n];
                break;
            }
        }
    }
    return g_st_q_orig_free(p);
}

static CUresult st_q_hook_ginst(CUgraphExec *e, CUgraph g, unsigned long long flags) {
    CUresult r = g_st_q_orig_ginst(e, g, flags);
    if (r == CUDA_SUCCESS && e && *e != NULL) {
        if (g_st_q_exec_n < ST_Q_MAX) g_st_q_exec[g_st_q_exec_n++] = *e;
        else g_st_q_overflow = true;
    }
    return r;
}

static CUresult st_q_hook_gexec_free(CUgraphExec e) {
    if (e != NULL) {
        for (int i = 0; i < g_st_q_exec_n; ++i) {
            if (g_st_q_exec[i] == e) {
                g_st_q_exec[i] = g_st_q_exec[--g_st_q_exec_n];
                break;
            }
        }
    }
    return g_st_q_orig_gexec_free(e);
}

static CUresult st_q_hook_mod_load(CUmodule *m, const void *img, unsigned int nopt,
                                   CUjit_option *opts, void **vals) {
    CUresult r = g_st_q_orig_mod_load(m, img, nopt, opts, vals);
    if (r == CUDA_SUCCESS && m && *m != NULL) {
        if (g_st_q_mod_n < ST_Q_MAX) g_st_q_mod[g_st_q_mod_n++] = *m;
        else g_st_q_overflow = true;
    }
    return r;
}

static CUresult st_q_hook_mod_unload(CUmodule m) {
    if (m != NULL) {
        for (int i = 0; i < g_st_q_mod_n; ++i) {
            if (g_st_q_mod[i] == m) {
                g_st_q_mod[i] = g_st_q_mod[--g_st_q_mod_n];
                break;
            }
        }
    }
    return g_st_q_orig_mod_unload(m);
}

static void st_psn_track_install(RtFfiState *st) {
    g_st_q_dev_n = 0;
    g_st_q_exec_n = 0;
    g_st_q_mod_n = 0;
    g_st_q_overflow = false;
    ffi_lock();
    RtState *rt = ffi_find_slot(st) ? ffi_find_slot(st)->st : NULL;
    if (rt) {
        g_st_q_orig_alloc = rt->cu.cuMemAlloc_v2;
        g_st_q_orig_free = rt->cu.cuMemFree_v2;
        g_st_q_orig_ginst = rt->cu.cuGraphInstantiateWithFlags;
        g_st_q_orig_gexec_free = rt->cu.cuGraphExecDestroy;
        g_st_q_orig_mod_load = rt->cu.cuModuleLoadDataEx;
        g_st_q_orig_mod_unload = rt->cu.cuModuleUnload;
        if (g_st_q_orig_alloc) rt->cu.cuMemAlloc_v2 = st_q_hook_alloc;
        if (g_st_q_orig_free) rt->cu.cuMemFree_v2 = st_q_hook_free;
        if (g_st_q_orig_ginst) rt->cu.cuGraphInstantiateWithFlags = st_q_hook_ginst;
        if (g_st_q_orig_gexec_free) rt->cu.cuGraphExecDestroy = st_q_hook_gexec_free;
        if (g_st_q_orig_mod_load) rt->cu.cuModuleLoadDataEx = st_q_hook_mod_load;
        if (g_st_q_orig_mod_unload) rt->cu.cuModuleUnload = st_q_hook_mod_unload;
    }
    ffi_unlock();
}

/* Verifies that a destroyed poisoned session quarantined its mock device allocations/graph execs/modules
 * without freeing them, then reclaims those mock-owned allocations through the driver library so
 * both LeakSanitizer and Valgrind report zero leaks. */
static void st_psn_track_reclaim(void *drv, bool expect_exec, const char *label) {
    st_check(!g_st_q_overflow && g_st_q_dev_n > 0 && (!expect_exec || g_st_q_exec_n > 0), label);
    if (drv) {
        CUresult (*retain_fn)(CUcontext *, CUdevice) = NULL;
        CUresult (*release_fn)(CUdevice) = NULL;
        CUresult (*set_ctx)(CUcontext) = NULL;
        CUresult (*mem_free)(CUdeviceptr) = NULL;
        CUresult (*gexec_free)(CUgraphExec) = NULL;
        CUresult (*mod_unload)(CUmodule) = NULL;
        void *sym = NULL;
        sym = dlsym(drv, "cuDevicePrimaryCtxRetain");
        if (sym) memcpy(&retain_fn, &sym, sizeof(retain_fn));
        sym = dlsym(drv, "cuDevicePrimaryCtxRelease_v2");
        if (!sym) sym = dlsym(drv, "cuDevicePrimaryCtxRelease");
        if (sym) memcpy(&release_fn, &sym, sizeof(release_fn));
        sym = dlsym(drv, "cuCtxSetCurrent");
        if (sym) memcpy(&set_ctx, &sym, sizeof(set_ctx));
        sym = dlsym(drv, "cuMemFree_v2");
        if (sym) memcpy(&mem_free, &sym, sizeof(mem_free));
        sym = dlsym(drv, "cuGraphExecDestroy");
        if (sym) memcpy(&gexec_free, &sym, sizeof(gexec_free));
        sym = dlsym(drv, "cuModuleUnload");
        if (sym) memcpy(&mod_unload, &sym, sizeof(mod_unload));
        CUcontext ctx = NULL;
        bool retained = retain_fn && release_fn && retain_fn(&ctx, 0) == CUDA_SUCCESS;
        bool bound = retained && set_ctx && set_ctx(ctx) == CUDA_SUCCESS;
        if (gexec_free) {
            for (int i = 0; i < g_st_q_exec_n; ++i) (void)gexec_free(g_st_q_exec[i]);
        }
        if (bound && mem_free) {
            for (int i = 0; i < g_st_q_dev_n; ++i) (void)mem_free(g_st_q_dev[i]);
        }
        if (mod_unload) {
            for (int i = 0; i < g_st_q_mod_n; ++i) (void)mod_unload(g_st_q_mod[i]);
        }
        if (bound) (void)set_ctx(NULL);
        if (retained) (void)release_fn(0);
    }
    g_st_q_dev_n = 0;
    g_st_q_exec_n = 0;
    g_st_q_mod_n = 0;
}

/* White-box C11 allocation tracker for Seal 1 & Seal 2 CUDA-mock selftests (PA + KVQ). */
typedef struct {
    CUdeviceptr ptr;
    bool live;
    int free_calls;
} StW31dAllocRec;

static CUresult (*g_st_w31d_orig_alloc)(CUdeviceptr *, size_t) = NULL;
static CUresult (*g_st_w31d_orig_free)(CUdeviceptr) = NULL;
static CUresult (*g_st_w31d_orig_exch_mode)(CUstreamCaptureMode *) = NULL;
static CUresult (*g_st_w31d_orig_end_cap)(CUstream, CUgraph *) = NULL;
static CUresult (*g_st_w31d_orig_get_cap)(CUstream, int *, uint64_t *, void **, void *const **, size_t *) = NULL;
static RtState *g_st_w31d_active_rt = NULL;
static StW31dAllocRec g_st_w31d_recs[512];
static int g_st_w31d_nrecs = 0;
static int g_st_w31d_live_allocs = 0;
static int g_st_w31d_double_frees = 0;
static int g_st_w31d_midcap_frees = 0;
static int g_st_w31d_alloc_calls = 0;
static int g_st_w31d_fail_allocs = 0;
static CUdeviceptr g_st_w31d_fail_free_ptr = 0;
static bool g_st_w31d_withhold_free = false;
static CUdeviceptr g_st_w31d_withheld[128];
static int g_st_w31d_n_withheld = 0;
static int g_st_w31d_exch_calls = 0;
static int g_st_w31d_exch_fail_on = 0;
static int g_st_w31d_stream_sync_calls = 0;
static int g_st_w31d_event_sync_calls = 0;
static int g_st_w31d_post_endcap_frees = 0;
static int g_st_w31d_post_endcap_syncs = 0;
static int g_st_w31d_fail_launch_in_cap = 0;
static CUresult (*g_st_w31d_orig_stream_sync)(CUstream) = NULL;
static CUresult (*g_st_w31d_orig_event_sync)(CUevent) = NULL;
static CUresult (*g_st_w31d_orig_launch)(CUfunction, unsigned int, unsigned int, unsigned int,
                                         unsigned int, unsigned int, unsigned int,
                                         unsigned int, CUstream, void **, void **) = NULL;
/* Synthetic non-malloc allocator & stuck-capture mock hooks for M1 selftests (0 Valgrind noise). */
static uint64_t g_st_w31d_synth_next = 0;
static int g_st_w31d_synth_free_calls = 0;
static int g_st_w31d_exec_destroy_calls = 0;
static int g_st_w31d_end_cap_mode = 0; /* 1=WRONG_THREAD stuck, 2=UNJOINED stuck, 3=UNJOINED clean */
static int g_st_w31d_end_cap_calls = 0;
static int g_st_w31d_cap_info_status = 1;
static CUstream g_st_w31d_cap_stuck_stream = NULL;
static CUresult g_st_w31d_cap_info_rc = CUDA_SUCCESS;
static CUstream g_st_w31d_rejoined_streams[32];
static int g_st_w31d_n_rejoined = 0;
static CUresult (*g_st_w31d_orig_ev_record)(CUevent, CUstream) = NULL;
static int g_st_w31d_nccl_ag_calls = 0;
static int g_st_w31d_nccl_abort_calls = 0;
static int g_st_w31d_nccl_destroy_calls = 0;
static int32_t g_st_w31d_nccl_ag_op = 0;
/* Production rt_lora_qlora TC/SIMT capture mock state for capture-scratch pins. */
static CUdeviceptr g_st_w31d_lora_dequant_scratch = 0;
static CUdeviceptr g_st_w31d_lora_gemm_scratch = 0;
static CUdeviceptr g_st_w31d_lora_last_ws = 0;
static int g_st_w31d_lora_gemm_calls = 0;
static int g_st_w31d_lora_simt_launches = 0;
static int g_st_w31d_lora_tc_launches = 0;
static CUfunction g_st_w31d_lora_fn_dequant = NULL;
static CUfunction g_st_w31d_lora_fn_project = NULL;
static CUfunction g_st_w31d_lora_fn_linear = NULL;
static CUresult (*g_st_w31d_orig_stream_destroy)(CUstream) = NULL;
static RtPagedAttnState *g_st_w31d_destroy_check_pa = NULL;
static RtKvQuantState *g_st_w31d_destroy_check_kv = NULL;
static int g_st_w31d_destroy_calls = 0;
static int g_st_w31d_destroy_pa_nsws = -1;
static int g_st_w31d_destroy_kv_nsws = -1;

static CUresult st_w31d_check_stream_destroy(CUstream s) {
    g_st_w31d_destroy_calls++;
    g_st_w31d_destroy_pa_nsws = g_st_w31d_destroy_check_pa ? g_st_w31d_destroy_check_pa->n_sws : -1;
    g_st_w31d_destroy_kv_nsws = g_st_w31d_destroy_check_kv ? g_st_w31d_destroy_check_kv->n_sws : -1;
    return g_st_w31d_orig_stream_destroy ? g_st_w31d_orig_stream_destroy(s) : CUDA_SUCCESS;
}

static int g_st_w31d_staging_calls = 0;
static CUresult st_w31d_count_htod_async(CUdeviceptr dst, const void *src, size_t n, CUstream s) {
    (void)dst; (void)src; (void)n; (void)s;
    g_st_w31d_staging_calls++;
    return CUDA_SUCCESS;
}
static CUresult st_w31d_count_htod(CUdeviceptr dst, const void *src, size_t n) {
    (void)dst; (void)src; (void)n;
    g_st_w31d_staging_calls++;
    return CUDA_SUCCESS;
}
static int g_st_w31d_cublas_destroy_calls = 0;
static cublasStatus_t st_w31d_mock_cublas_destroy(cublasHandle_t h) {
    (void)h;
    g_st_w31d_cublas_destroy_calls++;
    return CUBLAS_STATUS_SUCCESS;
}
static int g_st_w31d_cublaslt_destroy_calls = 0;
static cublasStatus_t st_w31d_mock_cublaslt_destroy(RtLtHandle h) {
    (void)h;
    g_st_w31d_cublaslt_destroy_calls++;
    return CUBLAS_STATUS_SUCCESS;
}

static void st_w31d_track_reset(RtState *rt) {
    memset(g_st_w31d_recs, 0, sizeof(g_st_w31d_recs));
    g_st_w31d_active_rt = rt;
    g_st_w31d_nrecs = 0;
    g_st_w31d_live_allocs = 0;
    g_st_w31d_double_frees = 0;
    g_st_w31d_midcap_frees = 0;
    g_st_w31d_alloc_calls = 0;
    g_st_w31d_fail_allocs = 0;
    g_st_w31d_fail_free_ptr = 0;
    g_st_w31d_withhold_free = false;
    g_st_w31d_exch_calls = 0;
    g_st_w31d_exch_fail_on = 0;
    g_st_w31d_stream_sync_calls = 0;
    g_st_w31d_event_sync_calls = 0;
    g_st_w31d_post_endcap_frees = 0;
    g_st_w31d_post_endcap_syncs = 0;
    g_st_w31d_fail_launch_in_cap = 0;
}

static CUresult st_w31d_fail_launch_cap(CUfunction f, unsigned int gx, unsigned int gy, unsigned int gz,
                                        unsigned int bx, unsigned int by, unsigned int bz,
                                        unsigned int smem, CUstream s, void **args, void **extra) {
    if (g_st_w31d_fail_launch_in_cap > 0 && g_st_w31d_active_rt && g_st_w31d_active_rt->cu.is_capturing) {
        g_st_w31d_fail_launch_in_cap--;
        return CUDA_ERROR_UNKNOWN;
    }
    return g_st_w31d_orig_launch ? g_st_w31d_orig_launch(f, gx, gy, gz, bx, by, bz, smem, s, args, extra)
                                 : CUDA_SUCCESS;
}

static void st_w31d_withhold_remaining_live(void) {
    for (int i = 0; i < g_st_w31d_nrecs; ++i) {
        if (g_st_w31d_recs[i].live && g_st_w31d_recs[i].ptr) {
            if (g_st_w31d_n_withheld < (int)(sizeof(g_st_w31d_withheld) / sizeof(g_st_w31d_withheld[0]))) {
                g_st_w31d_withheld[g_st_w31d_n_withheld++] = g_st_w31d_recs[i].ptr;
            }
            g_st_w31d_recs[i].live = false;
            if (g_st_w31d_live_allocs > 0) g_st_w31d_live_allocs--;
        }
    }
}

static CUresult st_w31d_count_stream_sync(CUstream s) {
    g_st_w31d_stream_sync_calls++;
    if (g_st_w31d_end_cap_calls > 0) g_st_w31d_post_endcap_syncs++;
    return g_st_w31d_orig_stream_sync ? g_st_w31d_orig_stream_sync(s) : CUDA_SUCCESS;
}

static CUresult st_w31d_count_event_sync(CUevent e) {
    g_st_w31d_event_sync_calls++;
    return g_st_w31d_orig_event_sync ? g_st_w31d_orig_event_sync(e) : CUDA_SUCCESS;
}

static CUresult st_w31d_synth_alloc(CUdeviceptr *p, size_t bytes) {
    (void)bytes;
    g_st_w31d_synth_next += 0x100u;
    if (p) *p = (CUdeviceptr)(0x570C0000ULL + g_st_w31d_synth_next);
    return CUDA_SUCCESS;
}

static CUresult st_w31d_synth_free(CUdeviceptr p) {
    (void)p;
    g_st_w31d_synth_free_calls++;
    return CUDA_SUCCESS;
}

static CUresult st_w31d_synth_exec_destroy(CUgraphExec e) {
    (void)e;
    g_st_w31d_exec_destroy_calls++;
    return CUDA_SUCCESS;
}

static CUresult st_w31d_mock_event_record_rejoin(CUevent ev, CUstream s) {
    if (g_st_w31d_n_rejoined < (int)(sizeof(g_st_w31d_rejoined_streams) / sizeof(g_st_w31d_rejoined_streams[0]))) {
        g_st_w31d_rejoined_streams[g_st_w31d_n_rejoined++] = s;
    }
    return g_st_w31d_orig_ev_record ? g_st_w31d_orig_ev_record(ev, s) : CUDA_SUCCESS;
}

static ncclResult_t st_w31d_mock_nccl_allgather(const void *sb, void *rb, size_t count,
                                                ncclDataType_t dt, ncclComm_t comm, CUstream s) {
    (void)dt; (void)comm; (void)s;
    g_st_w31d_nccl_ag_calls++;
    if (sb && count >= sizeof(DistPreflight)) {
        DistPreflight pf;
        memcpy(&pf, sb, sizeof(pf));
        g_st_w31d_nccl_ag_op = pf.op_code;
    }
    if (sb && rb && count > 0) {
        memcpy(rb, sb, count);
        memcpy((uint8_t *)rb + count, sb, count);
    }
    return ncclSuccess;
}

static ncclResult_t st_w31d_mock_nccl_abort(ncclComm_t comm) {
    (void)comm;
    g_st_w31d_nccl_abort_calls++;
    return ncclSuccess;
}

static ncclResult_t st_w31d_mock_nccl_destroy(ncclComm_t comm) {
    (void)comm;
    g_st_w31d_nccl_destroy_calls++;
    return ncclSuccess;
}

static int g_st_w31d_host_unreg_calls = 0;
static int g_st_w31d_host_free_calls = 0;
static int g_st_w31d_mod_unload_calls = 0;
static int g_st_w31d_ev_destroy_calls = 0;
static int g_st_w31d_stream_destroy_calls = 0;

static CUresult st_w31d_mock_host_unreg(void *p) {
    (void)p;
    g_st_w31d_host_unreg_calls++;
    return CUDA_SUCCESS;
}

static CUresult st_w31d_mock_host_free(void *p) {
    (void)p;
    g_st_w31d_host_free_calls++;
    return CUDA_SUCCESS;
}

static CUresult st_w31d_mock_mod_unload(CUmodule m) {
    (void)m;
    g_st_w31d_mod_unload_calls++;
    return CUDA_SUCCESS;
}

static CUresult st_w31d_mock_ev_destroy(CUevent e) {
    (void)e;
    g_st_w31d_ev_destroy_calls++;
    return CUDA_SUCCESS;
}

static CUresult st_w31d_mock_stream_destroy(CUstream s) {
    (void)s;
    g_st_w31d_stream_destroy_calls++;
    return CUDA_SUCCESS;
}

static CUresult st_w31d_mock_end_cap(CUstream s, CUgraph *phGraph) {
    g_st_w31d_end_cap_calls++;
    if (phGraph) *phGraph = NULL;
    if (g_st_w31d_end_cap_mode == 1) {
        return (CUresult)908; /* CUDA_ERROR_STREAM_CAPTURE_WRONG_THREAD */
    }
    if (g_st_w31d_end_cap_mode == 2) {
        return (CUresult)904; /* CUDA_ERROR_STREAM_CAPTURE_UNJOINED (stays stuck) */
    }
    if (g_st_w31d_end_cap_mode == 3) {
        if (g_st_w31d_end_cap_calls == 1) {
            return (CUresult)904; /* trigger rt_streams_cleanup_unjoined */
        }
        g_st_w31d_cap_info_status = 0;
        if (g_st_w31d_orig_end_cap) return g_st_w31d_orig_end_cap(s, phGraph);
        return CUDA_SUCCESS;
    }
    return g_st_w31d_orig_end_cap ? g_st_w31d_orig_end_cap(s, phGraph) : CUDA_SUCCESS;
}

static CUresult st_w31d_mock_get_cap_info(CUstream s, int *status, uint64_t *id,
                                          void **graph, void *const **deps, size_t *ndeps) {
    (void)graph; (void)deps; (void)ndeps;
    if (g_st_w31d_cap_info_rc != CUDA_SUCCESS) return g_st_w31d_cap_info_rc;
    if (status) {
        if (g_st_w31d_cap_stuck_stream != NULL) {
            *status = (s == g_st_w31d_cap_stuck_stream) ? 1 : 0;
        } else {
            *status = g_st_w31d_cap_info_status;
        }
    }
    if (id) *id = 1u;
    return CUDA_SUCCESS;
}

static cublasStatus_t st_w31d_mock_set_math(cublasHandle_t h, cublasMath_t mode) {
    (void)h; (void)mode;
    return CUBLAS_STATUS_SUCCESS;
}

static cublasStatus_t st_w31d_mock_set_ws(cublasHandle_t h, void *ws, size_t bytes) {
    (void)h; (void)bytes;
    g_st_w31d_lora_last_ws = (CUdeviceptr)(uintptr_t)ws;
    return CUBLAS_STATUS_SUCCESS;
}

static cublasStatus_t st_w31d_mock_gemm_ex(cublasHandle_t h, cublasOperation_t ta, cublasOperation_t tb,
                                           int m, int n, int k, const void *alpha,
                                           const void *A, cudaDataType_t Atype, int lda,
                                           const void *B, cudaDataType_t Btype, int ldb,
                                           const void *beta, void *C, cudaDataType_t Ctype, int ldc,
                                           cublasComputeType_t computeType, cublasGemmAlgo_t algo) {
    (void)h; (void)ta; (void)tb; (void)m; (void)n; (void)k; (void)alpha;
    (void)Atype; (void)lda; (void)B; (void)Btype; (void)ldb;
    (void)beta; (void)C; (void)Ctype; (void)ldc; (void)computeType; (void)algo;
    if (g_st_w31d_lora_gemm_calls == 0) {
        g_st_w31d_lora_gemm_scratch = (CUdeviceptr)(uintptr_t)A;
    }
    g_st_w31d_lora_gemm_calls++;
    return CUBLAS_STATUS_SUCCESS;
}

static CUresult st_w31d_mock_lora_launch(CUfunction f, unsigned int gx, unsigned int gy, unsigned int gz,
                                         unsigned int bx, unsigned int by, unsigned int bz,
                                         unsigned int smem, CUstream s, void **args, void **extra) {
    (void)gx; (void)gy; (void)gz; (void)bx; (void)by; (void)bz; (void)smem; (void)s; (void)extra;
    if (f == g_st_w31d_lora_fn_dequant && args && args[3]) {
        g_st_w31d_lora_dequant_scratch = *(CUdeviceptr *)args[3];
        g_st_w31d_lora_tc_launches++;
    } else if (f == g_st_w31d_lora_fn_project || f == g_st_w31d_lora_fn_linear) {
        g_st_w31d_lora_simt_launches++;
    } else {
        g_st_w31d_lora_tc_launches++;
    }
    return CUDA_SUCCESS;
}

static int st_w31d_free_calls(CUdeviceptr p) {
    for (int i = 0; i < g_st_w31d_nrecs; ++i) {
        if (g_st_w31d_recs[i].ptr == p) return g_st_w31d_recs[i].free_calls;
    }
    return -1;
}

static bool st_w31d_is_live(CUdeviceptr p) {
    for (int i = 0; i < g_st_w31d_nrecs; ++i) {
        if (g_st_w31d_recs[i].ptr == p) return g_st_w31d_recs[i].live;
    }
    return false;
}

static CUresult st_w31d_exch_mode(CUstreamCaptureMode *mode) {
    g_st_w31d_exch_calls++;
    if (g_st_w31d_exch_fail_on > 0 && g_st_w31d_exch_calls == g_st_w31d_exch_fail_on) {
        return 999;
    }
    return g_st_w31d_orig_exch_mode ? g_st_w31d_orig_exch_mode(mode) : CUDA_SUCCESS;
}

static CUresult st_w31d_mem_alloc(CUdeviceptr *p, size_t bytes) {
    g_st_w31d_alloc_calls++;
    if (g_st_w31d_fail_allocs > 0) {
        g_st_w31d_fail_allocs--;
        if (p) *p = 0;
        return 2; /* CUDA_ERROR_OUT_OF_MEMORY */
    }
    CUresult r = g_st_w31d_orig_alloc ? g_st_w31d_orig_alloc(p, bytes) : 999;
    if (r == CUDA_SUCCESS && p && *p) {
        int slot = -1;
        for (int i = 0; i < g_st_w31d_nrecs; ++i) {
            if (g_st_w31d_recs[i].ptr == *p) {
                slot = i;
                break;
            }
        }
        if (slot < 0 && g_st_w31d_nrecs < (int)(sizeof(g_st_w31d_recs) / sizeof(g_st_w31d_recs[0]))) {
            slot = g_st_w31d_nrecs++;
            g_st_w31d_recs[slot].ptr = *p;
        }
        if (slot >= 0) {
            g_st_w31d_recs[slot].live = true;
            g_st_w31d_recs[slot].free_calls = 0;
            g_st_w31d_live_allocs++;
        }
    }
    return r;
}

static CUresult st_w31d_mem_free(CUdeviceptr p) {
    if (g_st_w31d_end_cap_calls > 0) g_st_w31d_post_endcap_frees++;
    if (g_st_w31d_active_rt && g_st_w31d_active_rt->cu.is_capturing) {
        g_st_w31d_midcap_frees++;
    }
    bool inject_err = (p != 0 && g_st_w31d_fail_free_ptr != 0 && p == g_st_w31d_fail_free_ptr);
    if (p) {
        for (int i = 0; i < g_st_w31d_nrecs; ++i) {
            if (g_st_w31d_recs[i].ptr == p) {
                g_st_w31d_recs[i].free_calls++;
                if (inject_err && g_st_w31d_withhold_free) {
                    /* Withhold underlying free to prove failed pointers are never retried; release at end. */
                    if (g_st_w31d_recs[i].free_calls == 1 &&
                        g_st_w31d_n_withheld < (int)(sizeof(g_st_w31d_withheld) / sizeof(g_st_w31d_withheld[0]))) {
                        g_st_w31d_withheld[g_st_w31d_n_withheld++] = p;
                    }
                    return 999;
                }
                if (g_st_w31d_recs[i].live) {
                    g_st_w31d_recs[i].live = false;
                    g_st_w31d_live_allocs--;
                } else {
                    g_st_w31d_double_frees++;
                }
                break;
            }
        }
    }
    CUresult r = g_st_w31d_orig_free ? g_st_w31d_orig_free(p) : CUDA_SUCCESS;
    return inject_err ? 999 : r;
}

static RtState *st_w31d_find_rt(RtFfiState *st) {
    for (int ci = 0; ci < RT_FFI_MAX_CONTEXTS; ++ci) {
        if (g_ffi_ctxs[ci].in_use && g_ffi_ctxs[ci].handle == st) return g_ffi_ctxs[ci].st;
    }
    return NULL;
}

/* Seal 1 & Seal 2 deterministic CUDA-mock invariants for PA, KVQ & LoRA:
 *   1. Same-graph parallel STREAM_CAP_SET branches receive strictly disjoint capture scratch (PA, KVQ, LoRA).
 *   2. Sequential captures on the same (gid, stream) reuse or grow cleanly; >RT_CG_MAX_CAP_STREAMS
 *      distinct capture streams fall back to fresh private blocks without aliasing.
 *   3. CGRAPH_FREE A during active capture of Graph B defers private_ws with 0 mid-capture cuMemFree_v2
 *      calls and drains cleanly after CGRAPH_END; outside-capture private_ws free failure returns non-zero
 *      error, poisons session, frees healthy siblings, and never retries the failed pointer.
 *   4. rt_cuda_mem_alloc_cap_safe restore-mode failure poisons session, defers any allocated block (0
 *      mid-capture frees), and drains cleanly on shutdown.
 *   5. STREAM_FREE deterministically reclaims eager PA & KVQ workspaces and propagates both PA and KVQ
 *      cuMemFree_v2 failures without retrying failed pointers or leaking healthy siblings.
 *   6. aux_stream, aux_saved_stream, cap_origin_stream, and dlpack_saved_stream are treated as live. */
static void st_w31d_cuda_ws_invariants(void) {
    g_st_w31d_n_withheld = 0;
    RtFfiState *st = alien_ml_ffi_create("cuda", 0);
    st_check(st != NULL, "W31D ws invariants create cuda session");
    if (!st) return;

    RtState *rt_st = NULL;
    ffi_lock();
    rt_st = st_w31d_find_rt(st);
    st_w31d_track_reset(rt_st);
    if (rt_st) {
        g_st_w31d_orig_alloc = rt_st->cu.cuMemAlloc_v2;
        g_st_w31d_orig_free = rt_st->cu.cuMemFree_v2;
        rt_st->cu.cuMemAlloc_v2 = st_w31d_mem_alloc;
        rt_st->cu.cuMemFree_v2 = st_w31d_mem_free;
    }
    ffi_unlock();
    st_check(rt_st != NULL && g_st_w31d_orig_alloc != NULL && g_st_w31d_orig_free != NULL,
             "W31D ws invariants installed tracked cuMemAlloc/cuMemFree hooks");
    if (!rt_st) {
        alien_ml_ffi_destroy(st);
        return;
    }

    char resp[256], cmd[128], ec[64] = {0}, eb[256] = {0};
    size_t rlen = 0;

    /* Pre-initialize PA and KVQ outside capture (matching production usage). */
    RtPagedAttnState *pa = NULL;
    RtKvQuantState *kv = NULL;
    ffi_lock();
    if (ffi_bind_cuda(rt_st) == RT_FFI_OK) {
        pa = rt_pa_ensure(rt_st, ec, eb, sizeof(eb));
        kv = rt_kvq_ensure(rt_st, ec, eb, sizeof(eb));
        ffi_unbind_cuda(rt_st);
    }
    ffi_unlock();
    st_check(pa != NULL && kv != NULL, "W31D pre-initialized PA and KVQ states outside capture");
    if (!pa || !kv) {
        alien_ml_ffi_destroy(st);
        return;
    }

    /* Create two user streams and two events for real STREAM_CAP_SET fork/join capture. */
    int sid1 = 0, sid2 = 0, ev_fork = 0, ev_join = 0;
    st_check(st_rpc(st, "V1 1 STREAM_CREATE 0", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                 sscanf(resp, "OK %*s %d", &sid1) == 1 && sid1 > 0,
             "W31D STREAM_CREATE sid1");
    st_check(st_rpc(st, "V1 1 STREAM_CREATE 0", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                 sscanf(resp, "OK %*s %d", &sid2) == 1 && sid2 > 0 && sid2 != sid1,
             "W31D STREAM_CREATE sid2");
    st_check(st_rpc(st, "V1 1 EVENT_CREATE 0", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                 sscanf(resp, "OK %*s %d", &ev_fork) == 1 && ev_fork > 0,
             "W31D EVENT_CREATE ev_fork");
    st_check(st_rpc(st, "V1 1 EVENT_CREATE 0", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                 sscanf(resp, "OK %*s %d", &ev_join) == 1 && ev_join > 0,
             "W31D EVENT_CREATE ev_join");

    /* --- Part A: Same-graph parallel-branch capture isolation (PA, KVQ & LoRA) --- */
    snprintf(cmd, sizeof(cmd), "V1 1 STREAM_SET %d", sid1);
    st_check(st_rpc(st, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK && strncmp(resp, "OK ", 3) == 0,
             "W31D STREAM_SET sid1");
    st_check(st_rpc(st, "V1 1 CGRAPH_BEGIN", resp, sizeof(resp), &rlen) == RT_FFI_OK && strncmp(resp, "OK ", 3) == 0,
             "W31D CGRAPH_BEGIN gid1");

    CUdeviceptr pa_s0 = 0, pa_s0_reuse = 0, pa_s0_grow = 0, pa_s1 = 0, pa_s1_reuse = 0;
    CUdeviceptr kv_s0 = 0, kv_s0_reuse = 0, kv_s0_grow = 0, kv_s1 = 0, kv_s1_reuse = 0;
    CUdeviceptr lr_s0 = 0, lr_s0_reuse = 0, lr_s0_grow = 0, lr_s1 = 0, lr_s1_reuse = 0;
    CUstream cap_s0 = NULL, cap_s1 = NULL;
    ffi_lock();
    if (ffi_bind_cuda(rt_st) == RT_FFI_OK) {
        int cg_slot = rt_st->cu.capturing_gid;
        cap_s0 = rt_st->cu.stream;
        pa_s0 = rt_pa_ensure_ws(rt_st, pa, 65536u, ec, eb, sizeof(eb));
        pa_s0_reuse = rt_pa_ensure_ws(rt_st, pa, 65536u, ec, eb, sizeof(eb));
        pa_s0_grow = rt_pa_ensure_ws(rt_st, pa, (size_t)2u << 20, ec, eb, sizeof(eb));
        kv_s0 = rt_kvq_ensure_ws(rt_st, kv, 65536u, ec, eb, sizeof(eb));
        kv_s0_reuse = rt_kvq_ensure_ws(rt_st, kv, 65536u, ec, eb, sizeof(eb));
        kv_s0_grow = rt_kvq_ensure_ws(rt_st, kv, (size_t)2u << 20, ec, eb, sizeof(eb));
        lr_s0 = rt_cg_capture_stream_ws(rt_st, cg_slot, &rt_st->cgraphs[cg_slot].lora_ws, rt_st->cu.stream, 65536u);
        lr_s0_reuse = rt_cg_capture_stream_ws(rt_st, cg_slot, &rt_st->cgraphs[cg_slot].lora_ws, rt_st->cu.stream, 65536u);
        lr_s0_grow = rt_cg_capture_stream_ws(rt_st, cg_slot, &rt_st->cgraphs[cg_slot].lora_ws, rt_st->cu.stream, (size_t)2u << 20);
        ffi_unbind_cuda(rt_st);
    }
    ffi_unlock();
    st_check(pa_s0 != 0 && pa_s0_reuse == pa_s0 && pa_s0_grow != 0 && pa_s0_grow != pa_s0,
             "W31D PA same-(gid,stream) sequential reuse and clean growth");
    st_check(kv_s0 != 0 && kv_s0_reuse == kv_s0 && kv_s0_grow != 0 && kv_s0_grow != kv_s0,
             "W31D KVQ same-(gid,stream) sequential reuse and clean growth");
    st_check(lr_s0 != 0 && lr_s0_reuse == lr_s0 && lr_s0_grow != 0 && lr_s0_grow != lr_s0,
             "W31D LoRA same-(gid,stream) sequential reuse and clean growth");

    /* Fork to sid2 inside the SAME graph via EVENT_RECORD + STREAM_WAIT_EVENT + STREAM_CAP_SET. */
    snprintf(cmd, sizeof(cmd), "V1 1 EVENT_RECORD %d %d", ev_fork, sid1);
    st_check(st_rpc(st, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK && strncmp(resp, "OK ", 3) == 0,
             "W31D EVENT_RECORD ev_fork on sid1");
    snprintf(cmd, sizeof(cmd), "V1 1 STREAM_WAIT_EVENT %d %d", sid2, ev_fork);
    st_check(st_rpc(st, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK && strncmp(resp, "OK ", 3) == 0,
             "W31D STREAM_WAIT_EVENT sid2 ev_fork");
    snprintf(cmd, sizeof(cmd), "V1 1 STREAM_CAP_SET %d", sid2);
    st_check(st_rpc(st, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK && strncmp(resp, "OK ", 3) == 0,
             "W31D STREAM_CAP_SET sid2 inside gid1");

    /* Capture on sid2 + exercise >RT_CG_MAX_CAP_STREAMS overflow fallback (22 distinct streams) for PA, KVQ & LoRA. */
    bool ovf_pa_disjoint = true, ovf_kv_disjoint = true, ovf_lr_disjoint = true;
    CUdeviceptr ovf_pa[RT_CG_MAX_CAP_STREAMS + 2];
    CUdeviceptr ovf_kv[RT_CG_MAX_CAP_STREAMS + 2];
    CUdeviceptr ovf_lr[RT_CG_MAX_CAP_STREAMS + 2];
    memset(ovf_pa, 0, sizeof(ovf_pa));
    memset(ovf_kv, 0, sizeof(ovf_kv));
    memset(ovf_lr, 0, sizeof(ovf_lr));
    ffi_lock();
    if (ffi_bind_cuda(rt_st) == RT_FFI_OK) {
        int cg_slot = rt_st->cu.capturing_gid;
        cap_s1 = rt_st->cu.stream;
        pa_s1 = rt_pa_ensure_ws(rt_st, pa, 65536u, ec, eb, sizeof(eb));
        pa_s1_reuse = rt_pa_ensure_ws(rt_st, pa, 65536u, ec, eb, sizeof(eb));
        kv_s1 = rt_kvq_ensure_ws(rt_st, kv, 65536u, ec, eb, sizeof(eb));
        kv_s1_reuse = rt_kvq_ensure_ws(rt_st, kv, 65536u, ec, eb, sizeof(eb));
        lr_s1 = rt_cg_capture_stream_ws(rt_st, cg_slot, &rt_st->cgraphs[cg_slot].lora_ws, rt_st->cu.stream, 65536u);
        lr_s1_reuse = rt_cg_capture_stream_ws(rt_st, cg_slot, &rt_st->cgraphs[cg_slot].lora_ws, rt_st->cu.stream, 65536u);
        /* Verify >RT_CG_MAX_CAP_STREAMS distinct capture streams allocate fresh private non-aliasing blocks. */
        CUstream saved_s = rt_st->cu.stream;
        for (int k = 0; k < RT_CG_MAX_CAP_STREAMS + 2; ++k) {
            rt_st->cu.stream = (CUstream)(uintptr_t)(0x70000u + (uintptr_t)(k + 1) * 16u);
            ovf_pa[k] = rt_pa_ensure_ws(rt_st, pa, 65536u, ec, eb, sizeof(eb));
            ovf_kv[k] = rt_kvq_ensure_ws(rt_st, kv, 65536u, ec, eb, sizeof(eb));
            ovf_lr[k] = rt_cg_capture_stream_ws(rt_st, cg_slot, &rt_st->cgraphs[cg_slot].lora_ws, rt_st->cu.stream, 65536u);
            if (!ovf_pa[k] || ovf_pa[k] == pa_s0 || ovf_pa[k] == pa_s0_grow || ovf_pa[k] == pa_s1)
                ovf_pa_disjoint = false;
            if (!ovf_kv[k] || ovf_kv[k] == kv_s0 || ovf_kv[k] == kv_s0_grow || ovf_kv[k] == kv_s1)
                ovf_kv_disjoint = false;
            if (!ovf_lr[k] || ovf_lr[k] == lr_s0 || ovf_lr[k] == lr_s0_grow || ovf_lr[k] == lr_s1)
                ovf_lr_disjoint = false;
            for (int j = 0; j < k; ++j) {
                if (ovf_pa[k] == ovf_pa[j]) ovf_pa_disjoint = false;
                if (ovf_kv[k] == ovf_kv[j]) ovf_kv_disjoint = false;
                if (ovf_lr[k] == ovf_lr[j]) ovf_lr_disjoint = false;
            }
        }
        rt_st->cu.stream = saved_s;
        ffi_unbind_cuda(rt_st);
    }
    ffi_unlock();
    st_check(cap_s0 != cap_s1 && pa_s1 != 0 && pa_s1_reuse == pa_s1 &&
                 pa_s1 != pa_s0 && pa_s1 != pa_s0_grow,
             "W31D PA same-graph STREAM_CAP_SET parallel branch gets strictly disjoint scratch");
    st_check(kv_s1 != 0 && kv_s1_reuse == kv_s1 && kv_s1 != kv_s0 && kv_s1 != kv_s0_grow,
             "W31D KVQ same-graph STREAM_CAP_SET parallel branch gets strictly disjoint scratch");
    st_check(lr_s1 != 0 && lr_s1_reuse == lr_s1 && lr_s1 != lr_s0 && lr_s1 != lr_s0_grow,
             "W31D LoRA same-graph STREAM_CAP_SET parallel branch gets strictly disjoint scratch");
    st_check(ovf_pa_disjoint && ovf_kv_disjoint && ovf_lr_disjoint,
             "W31D PA, KVQ & LoRA >RT_CG_MAX_CAP_STREAMS fallback allocates strictly disjoint private scratch");

    /* Join sid2 back onto sid1 and finish gid1. */
    snprintf(cmd, sizeof(cmd), "V1 1 EVENT_RECORD %d %d", ev_join, sid2);
    st_check(st_rpc(st, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK && strncmp(resp, "OK ", 3) == 0,
             "W31D EVENT_RECORD ev_join on sid2");
    snprintf(cmd, sizeof(cmd), "V1 1 STREAM_CAP_SET %d", sid1);
    st_check(st_rpc(st, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK && strncmp(resp, "OK ", 3) == 0,
             "W31D STREAM_CAP_SET back to sid1");
    snprintf(cmd, sizeof(cmd), "V1 1 STREAM_WAIT_EVENT %d %d", sid1, ev_join);
    st_check(st_rpc(st, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK && strncmp(resp, "OK ", 3) == 0,
             "W31D STREAM_WAIT_EVENT sid1 ev_join");
    int gid1 = 0;
    st_check(st_rpc(st, "V1 1 CGRAPH_END", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                 sscanf(resp, "OK %*s %d", &gid1) == 1 && gid1 > 0,
             "W31D CGRAPH_END gid1");

    /* Capture distinct graph gid2 on sid1: must get disjoint pointers from gid1,
     * store them in cg->private_ws (not cg->pinned_pool), and roll back cleanly on OOM. */
    st_check(st_rpc(st, "V1 1 CGRAPH_BEGIN", resp, sizeof(resp), &rlen) == RT_FFI_OK && strncmp(resp, "OK ", 3) == 0,
             "W31D CGRAPH_BEGIN gid2");
    CUdeviceptr pa_g2 = 0, kv_g2 = 0, pa_oom = 1;
    bool oom_rollback_ok = false, private_only_ok = false;
    ffi_lock();
    if (ffi_bind_cuda(rt_st) == RT_FFI_OK) {
        pa_g2 = rt_pa_ensure_ws(rt_st, pa, 65536u, ec, eb, sizeof(eb));
        kv_g2 = rt_kvq_ensure_ws(rt_st, kv, 65536u, ec, eb, sizeof(eb));
        int cap_slot = rt_st->cu.capturing_gid;
        RtCudaGraph *cg2 = (cap_slot > 0 && cap_slot < RT_MAX_CGRAPHS) ? &rt_st->cgraphs[cap_slot] : NULL;
        int n_priv_before = (cg2 && cg2->private_ws) ? cg2->private_ws->count : -1;
        int tbl_cnt_before = cg2 ? cg2->paged_attn_ws.count : -1;
        private_only_ok = (cg2 != NULL && cg2->n_pinned_pool == 0 &&
                           cg2->private_ws != NULL && cg2->private_ws->count == 2);
        /* Inject OOM across both capacity and exact fallback allocations inside rt_cg_capture_ws_entry. */
        CUstream saved_s2 = rt_st->cu.stream;
        rt_st->cu.stream = (CUstream)(uintptr_t)0x81000u;
        g_st_w31d_fail_allocs = 2;
        pa_oom = rt_pa_ensure_ws(rt_st, pa, 65536u, ec, eb, sizeof(eb));
        rt_st->cu.stream = saved_s2;
        bool no_zero_priv = true;
        for (int pi = 0; cg2 && cg2->private_ws && pi < cg2->private_ws->count; ++pi) {
            if (cg2->private_ws->ptrs[pi] == 0) no_zero_priv = false;
        }
        oom_rollback_ok = (pa_oom == 0 && g_st_w31d_fail_allocs == 0 && cg2 != NULL &&
                           cg2->private_ws != NULL && cg2->private_ws->count == n_priv_before &&
                           cg2->paged_attn_ws.count == tbl_cnt_before && no_zero_priv);
        ffi_unbind_cuda(rt_st);
    }
    ffi_unlock();
    st_check(private_only_ok && oom_rollback_ok,
             "W31D private_ws bypasses pinned_pool and rolls back n_private_ws cleanly on cuMemAlloc OOM");
    int gid2 = 0;
    st_check(st_rpc(st, "V1 1 CGRAPH_END", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                 sscanf(resp, "OK %*s %d", &gid2) == 1 && gid2 > 0 && gid2 != gid1,
             "W31D CGRAPH_END gid2");
    st_check(pa_g2 != 0 && pa_g2 != pa_s0 && pa_g2 != pa_s0_grow && pa_g2 != pa_s1 &&
                 kv_g2 != 0 && kv_g2 != kv_s0 && kv_g2 != kv_s0_grow && kv_g2 != kv_s1,
             "W31D distinct graphs gid1 != gid2 receive strictly disjoint PA & KVQ scratch");

    /* Capture abort / CGRAPH_END failure path must release all private capture scratch cleanly. */
    st_check(st_rpc(st, "V1 1 CGRAPH_BEGIN", resp, sizeof(resp), &rlen) == RT_FFI_OK && strncmp(resp, "OK ", 3) == 0,
             "W31D CGRAPH_BEGIN gid3 (abort test)");
    CUdeviceptr pa_g3 = 0, kv_g3 = 0;
    ffi_lock();
    if (ffi_bind_cuda(rt_st) == RT_FFI_OK) {
        pa_g3 = rt_pa_ensure_ws(rt_st, pa, 65536u, ec, eb, sizeof(eb));
        kv_g3 = rt_kvq_ensure_ws(rt_st, kv, 65536u, ec, eb, sizeof(eb));
        rt_cgraph_mark_failed(rt_st);
        ffi_unbind_cuda(rt_st);
    }
    ffi_unlock();
    st_check(pa_g3 != 0 && kv_g3 != 0, "W31D gid3 allocated PA & KVQ capture scratch before abort");
    st_check(st_rpc(st, "V1 1 CGRAPH_END", resp, sizeof(resp), &rlen) == RT_FFI_OK && strncmp(resp, "ERR ", 4) == 0,
             "W31D CGRAPH_END on failed gid3 cleanly aborts and releases private scratch");

    /* Free gid1 and gid2: private_ws frees directly in O(n_private_ws) with 0 live allocations immediately. */
    snprintf(cmd, sizeof(cmd), "V1 1 CGRAPH_FREE %d", gid1);
    st_check(st_rpc(st, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK && strncmp(resp, "OK ", 3) == 0,
             "W31D CGRAPH_FREE gid1");
    snprintf(cmd, sizeof(cmd), "V1 1 CGRAPH_FREE %d", gid2);
    st_check(st_rpc(st, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK && strncmp(resp, "OK ", 3) == 0,
             "W31D CGRAPH_FREE gid2");
    ffi_lock();
    int live_after_cg = g_st_w31d_live_allocs;
    int df_after_cg = g_st_w31d_double_frees;
    ffi_unlock();
    st_check(live_after_cg == 0 && df_after_cg == 0,
             "W31D CGRAPH_FREE + failed-capture abort free private_ws immediately (live_allocs == 0, double_frees == 0)");

    /* --- Part A2 (M4): CGRAPH_FREE A1/A2/A3 during active capture of Graph B splices owned
     * RtDeferredWsChunk pointers in strict O(1) (0 realloc, 0 copy, 0 mid-capture cuMemFree_v2) --- */
    int gid_a[3] = {0, 0, 0};
    CUdeviceptr a_ptrs[3][3];
    RtDeferredWsChunk *ch_a[3] = {NULL, NULL, NULL};
    memset(a_ptrs, 0, sizeof(a_ptrs));
    for (int gi = 0; gi < 3; ++gi) {
        st_check(st_rpc(st, "V1 1 CGRAPH_BEGIN", resp, sizeof(resp), &rlen) == RT_FFI_OK && strncmp(resp, "OK ", 3) == 0,
                 "W31D M4 chunk-splice: CGRAPH_BEGIN Graph Ai");
        ffi_lock();
        if (ffi_bind_cuda(rt_st) == RT_FFI_OK) {
            int s_a = rt_st->cu.capturing_gid;
            a_ptrs[gi][0] = rt_pa_ensure_ws(rt_st, pa, 65536u, ec, eb, sizeof(eb));
            a_ptrs[gi][1] = rt_kvq_ensure_ws(rt_st, kv, 65536u, ec, eb, sizeof(eb));
            a_ptrs[gi][2] = rt_cg_capture_stream_ws(rt_st, s_a, &rt_st->cgraphs[s_a].lora_ws, rt_st->cu.stream, 65536u);
            ch_a[gi] = rt_st->cgraphs[s_a].private_ws;
            ffi_unbind_cuda(rt_st);
        }
        ffi_unlock();
        st_check(a_ptrs[gi][0] != 0 && a_ptrs[gi][1] != 0 && a_ptrs[gi][2] != 0 && ch_a[gi] != NULL &&
                     st_rpc(st, "V1 1 CGRAPH_END", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                     sscanf(resp, "OK %*s %d", &gid_a[gi]) == 1 && gid_a[gi] > 0,
                 "W31D M4 chunk-splice: CGRAPH_END Graph Ai (3 private_ws blocks)");
    }

    st_check(st_rpc(st, "V1 1 CGRAPH_BEGIN", resp, sizeof(resp), &rlen) == RT_FFI_OK && strncmp(resp, "OK ", 3) == 0,
             "W31D M4 chunk-splice: CGRAPH_BEGIN Graph B");
    CUdeviceptr b_pa = 0, b_kv = 0, b_lr = 0;
    ffi_lock();
    g_st_w31d_midcap_frees = 0;
    if (ffi_bind_cuda(rt_st) == RT_FFI_OK) {
        int s_b = rt_st->cu.capturing_gid;
        b_pa = rt_pa_ensure_ws(rt_st, pa, 65536u, ec, eb, sizeof(eb));
        b_kv = rt_kvq_ensure_ws(rt_st, kv, 65536u, ec, eb, sizeof(eb));
        b_lr = rt_cg_capture_stream_ws(rt_st, s_b, &rt_st->cgraphs[s_b].lora_ws, rt_st->cu.stream, 65536u);
        ffi_unbind_cuda(rt_st);
    }
    ffi_unlock();
    bool free_all_ok = true;
    for (int gi = 0; gi < 3; ++gi) {
        if (alien_ml_ffi_cgraph_free(st, (int32_t)gid_a[gi]) != RT_FFI_OK) free_all_ok = false;
    }
    ffi_lock();
    int midcap_f = g_st_w31d_midcap_frees;
    bool poison_mid = rt_st->poisoned;
    bool splice_chain_ok = (rt_st->cu.deferred_private_ws_head == ch_a[0] &&
                            ch_a[0]->next == ch_a[1] &&
                            ch_a[1]->next == ch_a[2] &&
                            ch_a[2]->next == NULL &&
                            rt_st->cu.deferred_private_ws_tail == ch_a[2]);
    ffi_unlock();
    st_check(b_pa != 0 && b_kv != 0 && b_lr != 0 && free_all_ok &&
                 midcap_f == 0 && !poison_mid && splice_chain_ok,
             "W31D M4 CGRAPH_FREE A1..A3 during Graph B capture splices exact RtDeferredWsChunk pointers in O(1) with 0 mid-cap frees");

    int gid_b = 0;
    st_check(st_rpc(st, "V1 1 CGRAPH_END", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                 sscanf(resp, "OK %*s %d", &gid_b) == 1 && gid_b > 0,
             "W31D Graph B CGRAPH_END succeeds after mid-capture CGRAPH_FREE A1..A3");
    ffi_lock();
    bool queue_empty = (rt_st->cu.deferred_private_ws_head == NULL && rt_st->cu.deferred_private_ws_tail == NULL);
    bool a_freed_once = true;
    for (int gi = 0; gi < 3; ++gi) {
        for (int pi = 0; pi < 3; ++pi) {
            if (st_w31d_free_calls(a_ptrs[gi][pi]) != 1 || st_w31d_is_live(a_ptrs[gi][pi])) a_freed_once = false;
        }
    }
    bool b_still_live = (st_w31d_is_live(b_pa) && st_w31d_is_live(b_kv) && st_w31d_is_live(b_lr));
    ffi_unlock();
    st_check(queue_empty && a_freed_once && b_still_live,
             "W31D Graph A1..A3 deferred private_ws chunks drained cleanly right after Graph B CGRAPH_END");
    st_check(alien_ml_ffi_cgraph_free(st, (int32_t)gid_b) == RT_FFI_OK &&
                 g_st_w31d_live_allocs == 0 && g_st_w31d_double_frees == 0,
             "W31D Graph B CGRAPH_FREE leaves live_allocs == 0, double_frees == 0");

    /* --- Part B: Deterministic STREAM_FREE eager reclaim + aux_stream / saved-origin liveness --- */
    CUdeviceptr e_pa_s1 = 0, e_kv_s1 = 0, e_pa_aux = 0, e_kv_aux = 0, e_pa_s2 = 0, e_kv_s2 = 0;
    bool aux_live_ok = false, saved_origin_live_ok = false, cap_origin_live_ok = false;
    int live_after_s1 = -1, live_after_aux = -1, live_after_s2 = -1;
    ffi_lock();
    if (ffi_bind_cuda(rt_st) == RT_FFI_OK) {
        /* 1. Eager PA & KVQ scratch on sid1. */
        e_pa_s1 = rt_pa_ensure_ws(rt_st, pa, 65536u, ec, eb, sizeof(eb));
        e_kv_s1 = rt_kvq_ensure_ws(rt_st, kv, 65536u, ec, eb, sizeof(eb));
        live_after_s1 = g_st_w31d_live_allocs;
        /* 2. Create aux_stream, simulate aux fork (aux_stream + aux_saved_stream live), allocate eager PA & KVQ. */
        bool aux_ok = (rt_st->cu.cuStreamCreate &&
                       rt_st->cu.cuStreamCreate(&rt_st->cu.aux_stream, 1u) == CUDA_SUCCESS &&
                       rt_st->cu.aux_stream != NULL);
        if (aux_ok) {
            CUstream prev_s = rt_st->cu.stream;
            rt_st->cu.aux_saved_stream = prev_s;
            rt_st->cu.aux_forked = true;
            rt_st->cu.stream = rt_st->cu.aux_stream;
            e_pa_aux = rt_pa_ensure_ws(rt_st, pa, 65536u, ec, eb, sizeof(eb));
            e_kv_aux = rt_kvq_ensure_ws(rt_st, kv, 65536u, ec, eb, sizeof(eb));
            aux_live_ok = rt_stream_is_live(rt_st, rt_st->cu.aux_stream);
            saved_origin_live_ok = rt_stream_is_live(rt_st, rt_st->cu.aux_saved_stream);
            rt_st->cu.stream = prev_s;
            rt_st->cu.aux_saved_stream = NULL;
            rt_st->cu.aux_forked = false;
        }
        live_after_aux = g_st_w31d_live_allocs;
        /* 3. Verify cap_origin_stream and dlpack_saved_stream liveness (even with streams_state == NULL). */
        CUstream fake_origin = (CUstream)(uintptr_t)0x90001u;
        rt_st->cu.cap_origin_stream = fake_origin;
        cap_origin_live_ok = rt_stream_is_live(rt_st, fake_origin);
        rt_st->cu.cap_origin_stream = NULL;
        void *saved_ss = rt_st->streams_state;
        CUstream fake_dl_s = (CUstream)(uintptr_t)0x90002u;
        rt_st->streams_state = NULL;
        rt_st->dlpack_saved_stream = fake_dl_s;
        rt_st->dlpack_stream_active = true;
        bool dl_active_live = rt_stream_is_live(rt_st, fake_dl_s);
        rt_st->dlpack_stream_active = false;
        bool dl_inactive_dead = !rt_stream_is_live(rt_st, fake_dl_s);
        rt_st->dlpack_saved_stream = NULL;
        rt_st->streams_state = saved_ss;
        cap_origin_live_ok = cap_origin_live_ok && dl_active_live && dl_inactive_dead;
        ffi_unbind_cuda(rt_st);
    }
    ffi_unlock();
    st_check(e_pa_s1 != 0 && e_kv_s1 != 0 && live_after_s1 == 2 &&
                 e_pa_aux != 0 && e_kv_aux != 0 && e_pa_aux != e_pa_s1 && e_kv_aux != e_kv_s1 &&
                 live_after_aux == 4 && aux_live_ok && saved_origin_live_ok && cap_origin_live_ok,
             "W31D eager PA & KVQ on sid1 + aux_stream allocated cleanly and aux/saved-origin/cap_origin report live");

    /* Switch to sid2 and trigger cache-miss path: aux_stream's workspaces MUST NOT be prematurely reclaimed! */
    snprintf(cmd, sizeof(cmd), "V1 1 STREAM_SET %d", sid2);
    st_check(st_rpc(st, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK && strncmp(resp, "OK ", 3) == 0,
             "W31D STREAM_SET sid2");
    ffi_lock();
    if (ffi_bind_cuda(rt_st) == RT_FFI_OK) {
        e_pa_s2 = rt_pa_ensure_ws(rt_st, pa, 65536u, ec, eb, sizeof(eb));
        e_kv_s2 = rt_kvq_ensure_ws(rt_st, kv, 65536u, ec, eb, sizeof(eb));
        live_after_s2 = g_st_w31d_live_allocs;
        ffi_unbind_cuda(rt_st);
    }
    int pa_n_before_free = pa->n_sws, kv_n_before_free = kv->n_sws;
    ffi_unlock();
    st_check(e_pa_s2 != 0 && e_kv_s2 != 0 && live_after_s2 == 6 && pa_n_before_free == 3 && kv_n_before_free == 3,
             "W31D cache miss on sid2 preserves live aux_stream PA & KVQ workspaces (live_allocs == 6)");

    /* Deterministic STREAM_FREE(sid1) MUST immediately release sid1's PA & KVQ workspaces (6 -> 4). */
    snprintf(cmd, sizeof(cmd), "V1 1 STREAM_FREE %d", sid1);
    st_check(st_rpc(st, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK && strncmp(resp, "OK ", 3) == 0,
             "W31D STREAM_FREE sid1");
    ffi_lock();
    int live_after_free_s1 = g_st_w31d_live_allocs;
    int df_after_free_s1 = g_st_w31d_double_frees;
    int pa_n_after_s1 = pa->n_sws, kv_n_after_s1 = kv->n_sws;
    ffi_unlock();
    st_check(live_after_free_s1 == 4 && df_after_free_s1 == 0 && pa_n_after_s1 == 2 && kv_n_after_s1 == 2,
             "W31D STREAM_FREE(sid1) immediately reclaims sid1 PA & KVQ eager scratch (live_allocs 6->4, double_frees == 0)");

    /* Deterministic STREAM_FREE(sid2) MUST immediately release sid2's PA & KVQ workspaces (4 -> 2). */
    snprintf(cmd, sizeof(cmd), "V1 1 STREAM_FREE %d", sid2);
    st_check(st_rpc(st, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK && strncmp(resp, "OK ", 3) == 0,
             "W31D STREAM_FREE sid2");
    ffi_lock();
    int live_after_free_s2 = g_st_w31d_live_allocs;
    int df_after_free_s2 = g_st_w31d_double_frees;
    int pa_n_after_s2 = pa->n_sws, kv_n_after_s2 = kv->n_sws;
    ffi_unlock();
    st_check(live_after_free_s2 == 2 && df_after_free_s2 == 0 && pa_n_after_s2 == 1 && kv_n_after_s2 == 1,
             "W31D STREAM_FREE(sid2) immediately reclaims sid2 PA & KVQ eager scratch (live_allocs 4->2, aux_stream intact)");

    /* Capture a live graph with PA & KVQ private_ws and destroy session WITHOUT CGRAPH_FREE
     * to verify rt_cgraph_shutdown_all frees cg->private_ws cleanly (live_allocs == 0, double_frees == 0). */
    st_check(st_rpc(st, "V1 1 CGRAPH_BEGIN", resp, sizeof(resp), &rlen) == RT_FFI_OK && strncmp(resp, "OK ", 3) == 0,
             "W31D CGRAPH_BEGIN live graph before shutdown");
    CUdeviceptr pa_live = 0, kv_live = 0;
    ffi_lock();
    if (ffi_bind_cuda(rt_st) == RT_FFI_OK) {
        pa_live = rt_pa_ensure_ws(rt_st, pa, 65536u, ec, eb, sizeof(eb));
        kv_live = rt_kvq_ensure_ws(rt_st, kv, 65536u, ec, eb, sizeof(eb));
        ffi_unbind_cuda(rt_st);
    }
    ffi_unlock();
    int gid_live = 0;
    st_check(pa_live != 0 && kv_live != 0 &&
                 st_rpc(st, "V1 1 CGRAPH_END", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                 sscanf(resp, "OK %*s %d", &gid_live) == 1 && gid_live > 0 && g_st_w31d_live_allocs == 4,
             "W31D live captured graph populated cg->private_ws before destroy (live_allocs == 4)");

    /* Session teardown must release aux_stream's 2 eager workspaces + gid_live's 2 private_ws allocations. */
    st_check(alien_ml_ffi_destroy(st) == RT_FFI_OK, "W31D destroy cuda session with live captured graph");
    st_check(g_st_w31d_live_allocs == 0 && g_st_w31d_double_frees == 0,
             "W31D teardown releases live graph private_ws + eager workspaces (live_allocs == 0, double_frees == 0)");

    /* --- Part C: STREAM_FREE cuMemFree_v2 error propagation for BOTH PA and KVQ (withheld free, 0 retries) --- */
    for (int which = 0; which < 2; ++which) {
        RtFfiState *st2 = alien_ml_ffi_create("cuda", 0);
        st_check(st2 != NULL, which == 0 ? "W31D STREAM_FREE PA-fail create session" : "W31D STREAM_FREE KVQ-fail create session");
        if (!st2) continue;
        RtState *rt_st2 = NULL;
        RtPagedAttnState *pa2 = NULL;
        RtKvQuantState *kv2 = NULL;
        ffi_lock();
        rt_st2 = st_w31d_find_rt(st2);
        st_w31d_track_reset(rt_st2);
        if (rt_st2) {
            g_st_w31d_orig_alloc = rt_st2->cu.cuMemAlloc_v2;
            g_st_w31d_orig_free = rt_st2->cu.cuMemFree_v2;
            rt_st2->cu.cuMemAlloc_v2 = st_w31d_mem_alloc;
            rt_st2->cu.cuMemFree_v2 = st_w31d_mem_free;
            if (ffi_bind_cuda(rt_st2) == RT_FFI_OK) {
                pa2 = rt_pa_ensure(rt_st2, ec, eb, sizeof(eb));
                kv2 = rt_kvq_ensure(rt_st2, ec, eb, sizeof(eb));
                ffi_unbind_cuda(rt_st2);
            }
        }
        ffi_unlock();
        int sid_err = 0;
        st_check(rt_st2 != NULL && pa2 != NULL && kv2 != NULL &&
                     st_rpc(st2, "V1 1 STREAM_CREATE 0", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                     sscanf(resp, "OK %*s %d", &sid_err) == 1 && sid_err > 0,
                 which == 0 ? "W31D STREAM_FREE PA-fail created stream" : "W31D STREAM_FREE KVQ-fail created stream");
        snprintf(cmd, sizeof(cmd), "V1 1 STREAM_SET %d", sid_err);
        st_check(st_rpc(st2, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK && strncmp(resp, "OK ", 3) == 0,
                 which == 0 ? "W31D STREAM_FREE PA-fail selected stream" : "W31D STREAM_FREE KVQ-fail selected stream");
        CUdeviceptr p_pa2 = 0, p_kv2 = 0;
        ffi_lock();
        if (rt_st2 && pa2 && kv2 && ffi_bind_cuda(rt_st2) == RT_FFI_OK) {
            p_pa2 = rt_pa_ensure_ws(rt_st2, pa2, 65536u, ec, eb, sizeof(eb));
            p_kv2 = rt_kvq_ensure_ws(rt_st2, kv2, 65536u, ec, eb, sizeof(eb));
            g_st_w31d_fail_free_ptr = (which == 0) ? p_pa2 : p_kv2;
            g_st_w31d_withhold_free = true;
            ffi_unbind_cuda(rt_st2);
        }
        ffi_unlock();
        snprintf(cmd, sizeof(cmd), "V1 1 STREAM_FREE %d", sid_err);
        st_check(p_pa2 != 0 && p_kv2 != 0 &&
                     st_rpc(st2, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                     strncmp(resp, "ERR ", 4) == 0 &&
                     strstr(resp, "ERR_SESSION_POISONED") != NULL &&
                     strstr(resp, "stream workspace cuMemFree_v2 failed") != NULL,
                 which == 0 ? "W31D STREAM_FREE propagates PA cuMemFree_v2 failure as ERR (not OK)"
                            : "W31D STREAM_FREE propagates KVQ cuMemFree_v2 failure as ERR (not OK)");
        CUdeviceptr failed_p = (which == 0) ? p_pa2 : p_kv2;
        CUdeviceptr sibling_p = (which == 0) ? p_kv2 : p_pa2;
        ffi_lock();
        bool poisoned2 = rt_st2 && rt_st2->poisoned;
        bool both_detached = pa2 && kv2 && pa2->n_sws == 0 && kv2->n_sws == 0;
        bool sib_freed = (st_w31d_free_calls(sibling_p) == 1 && !st_w31d_is_live(sibling_p));
        int fail_calls_pre = st_w31d_free_calls(failed_p);
        ffi_unlock();
        st_check(poisoned2 && both_detached && sib_freed && fail_calls_pre == 1,
                 which == 0 ? "W31D PA STREAM_FREE failure poisons session, frees healthy KVQ sibling, detaches PA"
                            : "W31D KVQ STREAM_FREE failure poisons session, frees healthy PA sibling, detaches KVQ");
        st_check(alien_ml_ffi_destroy(st2) == RT_FFI_OK && st_w31d_free_calls(failed_p) == 1 &&
                     g_st_w31d_double_frees == 0,
                 which == 0 ? "W31D PA STREAM_FREE failed pointer never retried through session teardown"
                            : "W31D KVQ STREAM_FREE failed pointer never retried through session teardown");
    }

    /* --- Part D: Outside-capture CGRAPH_FREE private_ws cuMemFree_v2 failure returns error (not 0),
     * poisons session, frees healthy sibling private_ws blocks, and never retries failed pointer --- */
    {
        RtFfiState *st3 = alien_ml_ffi_create("cuda", 0);
        st_check(st3 != NULL, "W31D CGRAPH_FREE private_ws fail create session");
        if (st3) {
            RtState *rt_st3 = NULL;
            RtPagedAttnState *pa3 = NULL;
            RtKvQuantState *kv3 = NULL;
            ffi_lock();
            rt_st3 = st_w31d_find_rt(st3);
            st_w31d_track_reset(rt_st3);
            if (rt_st3) {
                g_st_w31d_orig_alloc = rt_st3->cu.cuMemAlloc_v2;
                g_st_w31d_orig_free = rt_st3->cu.cuMemFree_v2;
                rt_st3->cu.cuMemAlloc_v2 = st_w31d_mem_alloc;
                rt_st3->cu.cuMemFree_v2 = st_w31d_mem_free;
                if (ffi_bind_cuda(rt_st3) == RT_FFI_OK) {
                    pa3 = rt_pa_ensure(rt_st3, ec, eb, sizeof(eb));
                    kv3 = rt_kvq_ensure(rt_st3, ec, eb, sizeof(eb));
                    ffi_unbind_cuda(rt_st3);
                }
            }
            ffi_unlock();
            st_check(rt_st3 != NULL && pa3 != NULL && kv3 != NULL &&
                         st_rpc(st3, "V1 1 CGRAPH_BEGIN", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                         strncmp(resp, "OK ", 3) == 0,
                     "W31D CGRAPH_FREE private_ws fail CGRAPH_BEGIN");
            CUdeviceptr f_pa = 0, f_kv = 0, f_lr = 0;
            ffi_lock();
            if (rt_st3 && pa3 && kv3 && ffi_bind_cuda(rt_st3) == RT_FFI_OK) {
                int s3 = rt_st3->cu.capturing_gid;
                f_pa = rt_pa_ensure_ws(rt_st3, pa3, 65536u, ec, eb, sizeof(eb));
                f_kv = rt_kvq_ensure_ws(rt_st3, kv3, 65536u, ec, eb, sizeof(eb));
                f_lr = rt_cg_capture_stream_ws(rt_st3, s3, &rt_st3->cgraphs[s3].lora_ws, rt_st3->cu.stream, 65536u);
                ffi_unbind_cuda(rt_st3);
            }
            ffi_unlock();
            int gid_f = 0;
            st_check(f_pa != 0 && f_kv != 0 && f_lr != 0 &&
                         st_rpc(st3, "V1 1 CGRAPH_END", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                         sscanf(resp, "OK %*s %d", &gid_f) == 1 && gid_f > 0,
                     "W31D CGRAPH_FREE private_ws fail CGRAPH_END");
            ffi_lock();
            g_st_w31d_fail_free_ptr = f_kv;
            g_st_w31d_withhold_free = true;
            ffi_unlock();
            int32_t rc_f = alien_ml_ffi_cgraph_free(st3, (int32_t)gid_f);
            ffi_lock();
            bool poisoned3 = rt_st3 && rt_st3->poisoned;
            bool sibs_ok = (st_w31d_free_calls(f_pa) == 1 && !st_w31d_is_live(f_pa) &&
                            st_w31d_free_calls(f_lr) == 1 && !st_w31d_is_live(f_lr));
            int kv_calls_pre = st_w31d_free_calls(f_kv);
            ffi_unlock();
            st_check(rc_f != RT_FFI_OK && poisoned3 && sibs_ok && kv_calls_pre == 1,
                     "W31D CGRAPH_FREE private_ws cuMemFree_v2 failure returns non-zero error, poisons session, frees healthy siblings");
            st_check(alien_ml_ffi_destroy(st3) == RT_FFI_OK && st_w31d_free_calls(f_kv) == 1 &&
                         g_st_w31d_double_frees == 0,
                     "W31D CGRAPH_FREE failed private_ws pointer never retried through session teardown");
        }
    }

    /* --- Part E (M2): rt_cuda_mem_alloc_cap_safe allocation-free restore-mode failure quarantine
     * + poisoned short-circuit (0 cuMemAlloc_v2 calls) --- */
    {
        RtFfiState *st4 = alien_ml_ffi_create("cuda", 0);
        st_check(st4 != NULL, "W31D M2 restore-mode failure create session");
        if (st4) {
            RtState *rt_st4 = NULL;
            RtPagedAttnState *pa4 = NULL;
            ffi_lock();
            rt_st4 = st_w31d_find_rt(st4);
            st_w31d_track_reset(rt_st4);
            if (rt_st4) {
                g_st_w31d_orig_alloc = rt_st4->cu.cuMemAlloc_v2;
                g_st_w31d_orig_free = rt_st4->cu.cuMemFree_v2;
                g_st_w31d_orig_exch_mode = rt_st4->cu.cuThreadExchangeStreamCaptureMode;
                rt_st4->cu.cuMemAlloc_v2 = st_w31d_mem_alloc;
                rt_st4->cu.cuMemFree_v2 = st_w31d_mem_free;
                if (ffi_bind_cuda(rt_st4) == RT_FFI_OK) {
                    pa4 = rt_pa_ensure(rt_st4, ec, eb, sizeof(eb));
                    ffi_unbind_cuda(rt_st4);
                }
            }
            ffi_unlock();
            st_check(rt_st4 != NULL && pa4 != NULL &&
                         st_rpc(st4, "V1 1 CGRAPH_BEGIN", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                         strncmp(resp, "OK ", 3) == 0,
                     "W31D M2 restore-mode failure CGRAPH_BEGIN");
            CUdeviceptr pa_warm = 0, p_q = (CUdeviceptr)0x1234u, p_short = 0;
            CUresult r_fail = CUDA_SUCCESS, r_short = CUDA_SUCCESS;
            RtDeferredWsChunk *pre_q = NULL;
            bool slot_consumed_ok = false, poisoned_r = false, short_circuit_ok = false;
            int mid_f_r = -1;
            ffi_lock();
            if (rt_st4 && pa4 && ffi_bind_cuda(rt_st4) == RT_FFI_OK) {
                /* First healthy alloc populates restore_quarantine_slot. */
                pa_warm = rt_pa_ensure_ws(rt_st4, pa4, 65536u, ec, eb, sizeof(eb));
                pre_q = rt_st4->cu.restore_quarantine_slot;
                rt_st4->cu.cuThreadExchangeStreamCaptureMode = st_w31d_exch_mode;
                g_st_w31d_exch_calls = 0;
                g_st_w31d_exch_fail_on = 2; /* call 1 enters RELAXED, call 2 fails restore */
                g_st_w31d_midcap_frees = 0;
                r_fail = rt_cuda_mem_alloc_cap_safe(rt_st4, &p_q, 65536u);
                rt_st4->cu.cuThreadExchangeStreamCaptureMode = g_st_w31d_orig_exch_mode;
                mid_f_r = g_st_w31d_midcap_frees;
                poisoned_r = rt_st4->poisoned;
                slot_consumed_ok = (pre_q != NULL &&
                                    rt_st4->cu.restore_quarantine_slot == NULL &&
                                    rt_st4->cu.deferred_private_ws_head == pre_q &&
                                    rt_st4->cu.deferred_private_ws_tail == pre_q &&
                                    pre_q->count == 1 && pre_q->ptrs[0] != 0);
                /* Poisoned rt_cuda_mem_alloc_cap_safe must short-circuit with 0 cuMemAlloc_v2 calls. */
                int allocs_before = g_st_w31d_alloc_calls;
                r_short = rt_cuda_mem_alloc_cap_safe(rt_st4, &p_short, 65536u);
                short_circuit_ok = (r_short != CUDA_SUCCESS && p_short == 0 &&
                                    g_st_w31d_alloc_calls == allocs_before);
                ffi_unbind_cuda(rt_st4);
            }
            ffi_unlock();
            st_check(pa_warm != 0 && r_fail != CUDA_SUCCESS && p_q == 0 && poisoned_r &&
                         mid_f_r == 0 && slot_consumed_ok && short_circuit_ok && g_st_w31d_live_allocs == 2,
                     "W31D M2 restore failure consumes pre-reserved quarantine slot (0 alloc, 0 mid-cap free) & poisoned short-circuits");
            st_check(alien_ml_ffi_destroy(st4) == RT_FFI_OK && g_st_w31d_live_allocs == 0 && g_st_w31d_double_frees == 0,
                     "W31D M2 restore-mode failure deferred block freed cleanly on shutdown (0 leaks, 0 double-frees)");
        }
    }

    /* --- Part F (M1): Stuck capture exit (WRONG_THREAD 908 + stuck UNJOINED 904 + clean UNJOINED 904) --- */
    {
        /* F1: WRONG_THREAD (908) with capture still active (cap_st=1): 0 cuMemFree_v2 across
         * rt_cgraph_end, rt_cgraph_abort_capture, rt_cgraph_shutdown_all, AND alien_ml_ffi_destroy! */
        RtFfiState *st5 = alien_ml_ffi_create("cuda", 0);
        st_check(st5 != NULL, "W31D M1 WRONG_THREAD create session");
        if (st5) {
            RtState *rt_st5 = NULL;
            RtPagedAttnState *pa5 = NULL;
            RtKvQuantState *kv5 = NULL;
            ffi_lock();
            rt_st5 = st_w31d_find_rt(st5);
            g_st_w31d_synth_next = 0;
            g_st_w31d_synth_free_calls = 0;
            if (rt_st5) {
                rt_st5->cu.cuMemAlloc_v2 = st_w31d_synth_alloc;
                rt_st5->cu.cuMemFree_v2 = st_w31d_synth_free;
                if (ffi_bind_cuda(rt_st5) == RT_FFI_OK) {
                    pa5 = rt_pa_ensure(rt_st5, ec, eb, sizeof(eb));
                    kv5 = rt_kvq_ensure(rt_st5, ec, eb, sizeof(eb));
                    if (pa5) (void)rt_pa_ensure_ws(rt_st5, pa5, 65536u, ec, eb, sizeof(eb));
                    if (kv5) (void)rt_kvq_ensure_ws(rt_st5, kv5, 65536u, ec, eb, sizeof(eb));
                    ffi_unbind_cuda(rt_st5);
                }
            }
            ffi_unlock();
            /* Graph A with synthetic private_ws, then freed mid-capture of Graph B to populate deferred queue. */
            st_check(rt_st5 != NULL && pa5 != NULL && kv5 != NULL &&
                         st_rpc(st5, "V1 1 CGRAPH_BEGIN", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                         strncmp(resp, "OK ", 3) == 0,
                     "W31D M1 WRONG_THREAD CGRAPH_BEGIN A");
            ffi_lock();
            if (rt_st5 && pa5 && kv5 && ffi_bind_cuda(rt_st5) == RT_FFI_OK) {
                (void)rt_pa_ensure_ws(rt_st5, pa5, 65536u, ec, eb, sizeof(eb));
                (void)rt_kvq_ensure_ws(rt_st5, kv5, 65536u, ec, eb, sizeof(eb));
                ffi_unbind_cuda(rt_st5);
            }
            ffi_unlock();
            int gid_5a = 0;
            st_check(st_rpc(st5, "V1 1 CGRAPH_END", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                         sscanf(resp, "OK %*s %d", &gid_5a) == 1 && gid_5a > 0,
                     "W31D M1 WRONG_THREAD CGRAPH_END A");
            st_check(st_rpc(st5, "V1 1 CGRAPH_BEGIN", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                         strncmp(resp, "OK ", 3) == 0,
                     "W31D M1 WRONG_THREAD CGRAPH_BEGIN B");
            ffi_lock();
            if (rt_st5 && pa5 && kv5 && ffi_bind_cuda(rt_st5) == RT_FFI_OK) {
                (void)rt_pa_ensure_ws(rt_st5, pa5, 65536u, ec, eb, sizeof(eb));
                (void)rt_kvq_ensure_ws(rt_st5, kv5, 65536u, ec, eb, sizeof(eb));
                ffi_unbind_cuda(rt_st5);
            }
            ffi_unlock();
            st_check(alien_ml_ffi_cgraph_free(st5, (int32_t)gid_5a) == RT_FFI_OK,
                     "W31D M1 WRONG_THREAD mid-capture CGRAPH_FREE A defers chunk");
            int end_rc = 0;
            bool abort_rc = true, stuck_after_end = false, still_cap = false, pois5 = false;
            int frees_after_end = -1, frees_after_abort = -1;
            ec[0] = '\0'; eb[0] = '\0';
            ffi_lock();
            if (rt_st5 && ffi_bind_cuda(rt_st5) == RT_FFI_OK) {
                g_st_w31d_orig_end_cap = rt_st5->cu.cuStreamEndCapture;
                g_st_w31d_orig_get_cap = rt_st5->cu.cuStreamGetCaptureInfo_v2;
                g_st_w31d_end_cap_mode = 1;
                g_st_w31d_end_cap_calls = 0;
                g_st_w31d_cap_info_status = 1;
                rt_st5->cu.cuStreamEndCapture = st_w31d_mock_end_cap;
                rt_st5->cu.cuStreamGetCaptureInfo_v2 = st_w31d_mock_get_cap_info;
                g_st_w31d_synth_free_calls = 0;
                end_rc = rt_cgraph_end(rt_st5, ec, eb, sizeof(eb));
                stuck_after_end = rt_st5->cu.capture_stuck;
                still_cap = rt_st5->cu.is_capturing;
                pois5 = rt_st5->poisoned;
                frees_after_end = g_st_w31d_synth_free_calls;
                abort_rc = rt_cgraph_abort_capture(rt_st5);
                frees_after_abort = g_st_w31d_synth_free_calls;
                /* End underlying mock capture cleanly so mock_libcuda frees its internal CUgraph
                 * host struct while rt_st5 stays capture_stuck=true/is_capturing=true through destroy. */
                if (g_st_w31d_orig_end_cap) {
                    CUgraph mg = NULL;
                    (void)g_st_w31d_orig_end_cap(rt_st5->cu.stream, &mg);
                    if (mg && rt_st5->cu.cuGraphDestroy) (void)rt_st5->cu.cuGraphDestroy(mg);
                }
                ffi_unbind_cuda(rt_st5);
            }
            ffi_unlock();
            st_check(end_rc == -1 && strcmp(ec, "ERR_SESSION_POISONED") == 0 &&
                         stuck_after_end && still_cap && pois5 && !abort_rc &&
                         frees_after_end == 0 && frees_after_abort == 0,
                     "W31D M1 WRONG_THREAD(908) keeps is_capturing=true, sets capture_stuck/poisoned, 0 cuMemFree_v2");
            st_check(alien_ml_ffi_destroy(st5) == RT_FFI_OK && g_st_w31d_synth_free_calls == 0,
                     "W31D M1 WRONG_THREAD(908) teardown skips all cuMemFree_v2 while freeing host chunks cleanly");
        }

        /* F2: Stuck UNJOINED (904) (cap_st stays 1): capture_stuck=true, poisoned=true, 0 cuMemFree_v2. */
        RtFfiState *st6 = alien_ml_ffi_create("cuda", 0);
        st_check(st6 != NULL, "W31D M1 stuck UNJOINED create session");
        if (st6) {
            RtState *rt_st6 = NULL;
            RtPagedAttnState *pa6 = NULL;
            ffi_lock();
            rt_st6 = st_w31d_find_rt(st6);
            g_st_w31d_synth_next = 0;
            g_st_w31d_synth_free_calls = 0;
            if (rt_st6) {
                rt_st6->cu.cuMemAlloc_v2 = st_w31d_synth_alloc;
                rt_st6->cu.cuMemFree_v2 = st_w31d_synth_free;
                if (ffi_bind_cuda(rt_st6) == RT_FFI_OK) {
                    pa6 = rt_pa_ensure(rt_st6, ec, eb, sizeof(eb));
                    ffi_unbind_cuda(rt_st6);
                }
            }
            ffi_unlock();
            st_check(rt_st6 != NULL && pa6 != NULL &&
                         st_rpc(st6, "V1 1 CGRAPH_BEGIN", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                         strncmp(resp, "OK ", 3) == 0,
                     "W31D M1 stuck UNJOINED CGRAPH_BEGIN");
            int end_rc6 = 0;
            bool stuck6 = false, cap6 = false, pois6 = false;
            int frees6 = -1;
            ec[0] = '\0'; eb[0] = '\0';
            ffi_lock();
            if (rt_st6 && pa6 && ffi_bind_cuda(rt_st6) == RT_FFI_OK) {
                (void)rt_pa_ensure_ws(rt_st6, pa6, 65536u, ec, eb, sizeof(eb));
                g_st_w31d_orig_end_cap = rt_st6->cu.cuStreamEndCapture;
                g_st_w31d_orig_get_cap = rt_st6->cu.cuStreamGetCaptureInfo_v2;
                g_st_w31d_end_cap_mode = 2;
                g_st_w31d_end_cap_calls = 0;
                g_st_w31d_cap_info_status = 1;
                rt_st6->cu.cuStreamEndCapture = st_w31d_mock_end_cap;
                rt_st6->cu.cuStreamGetCaptureInfo_v2 = st_w31d_mock_get_cap_info;
                g_st_w31d_synth_free_calls = 0;
                end_rc6 = rt_cgraph_end(rt_st6, ec, eb, sizeof(eb));
                stuck6 = rt_st6->cu.capture_stuck;
                cap6 = rt_st6->cu.is_capturing;
                pois6 = rt_st6->poisoned;
                frees6 = g_st_w31d_synth_free_calls;
                if (g_st_w31d_orig_end_cap) {
                    CUgraph mg = NULL;
                    (void)g_st_w31d_orig_end_cap(rt_st6->cu.stream, &mg);
                    if (mg && rt_st6->cu.cuGraphDestroy) (void)rt_st6->cu.cuGraphDestroy(mg);
                }
                ffi_unbind_cuda(rt_st6);
            }
            ffi_unlock();
            st_check(end_rc6 == -1 && strcmp(ec, "ERR_SESSION_POISONED") == 0 &&
                         stuck6 && cap6 && pois6 && frees6 == 0,
                     "W31D M1 stuck UNJOINED(904) sets capture_stuck/poisoned with 0 cuMemFree_v2");
            st_check(alien_ml_ffi_destroy(st6) == RT_FFI_OK && g_st_w31d_synth_free_calls == 0,
                     "W31D M1 stuck UNJOINED(904) teardown skips all cuMemFree_v2 with 0 host leaks");
        }

        /* F3: Clean UNJOINED (904) (cleanup clears side stream to cap_after=0): !capture_stuck,
         * !is_capturing, !poisoned, and all private_ws blocks freed cleanly. */
        RtFfiState *st7 = alien_ml_ffi_create("cuda", 0);
        st_check(st7 != NULL, "W31D M1 clean UNJOINED create session");
        if (st7) {
            RtState *rt_st7 = NULL;
            RtPagedAttnState *pa7 = NULL;
            RtKvQuantState *kv7 = NULL;
            ffi_lock();
            rt_st7 = st_w31d_find_rt(st7);
            st_w31d_track_reset(rt_st7);
            if (rt_st7) {
                g_st_w31d_orig_alloc = rt_st7->cu.cuMemAlloc_v2;
                g_st_w31d_orig_free = rt_st7->cu.cuMemFree_v2;
                rt_st7->cu.cuMemAlloc_v2 = st_w31d_mem_alloc;
                rt_st7->cu.cuMemFree_v2 = st_w31d_mem_free;
                if (ffi_bind_cuda(rt_st7) == RT_FFI_OK) {
                    pa7 = rt_pa_ensure(rt_st7, ec, eb, sizeof(eb));
                    kv7 = rt_kvq_ensure(rt_st7, ec, eb, sizeof(eb));
                    ffi_unbind_cuda(rt_st7);
                }
            }
            ffi_unlock();
            st_check(rt_st7 != NULL && pa7 != NULL && kv7 != NULL &&
                         st_rpc(st7, "V1 1 CGRAPH_BEGIN", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                         strncmp(resp, "OK ", 3) == 0,
                     "W31D M1 clean UNJOINED CGRAPH_BEGIN");
            int end_rc7 = 0;
            bool stuck7 = true, cap7 = true, pois7 = true;
            CUdeviceptr p7_pa = 0, p7_kv = 0;
            ec[0] = '\0'; eb[0] = '\0';
            ffi_lock();
            if (rt_st7 && pa7 && kv7 && ffi_bind_cuda(rt_st7) == RT_FFI_OK) {
                p7_pa = rt_pa_ensure_ws(rt_st7, pa7, 65536u, ec, eb, sizeof(eb));
                p7_kv = rt_kvq_ensure_ws(rt_st7, kv7, 65536u, ec, eb, sizeof(eb));
                g_st_w31d_orig_end_cap = rt_st7->cu.cuStreamEndCapture;
                g_st_w31d_orig_get_cap = rt_st7->cu.cuStreamGetCaptureInfo_v2;
                g_st_w31d_end_cap_mode = 3;
                g_st_w31d_end_cap_calls = 0;
                g_st_w31d_cap_info_status = 1;
                rt_st7->cu.cuStreamEndCapture = st_w31d_mock_end_cap;
                rt_st7->cu.cuStreamGetCaptureInfo_v2 = st_w31d_mock_get_cap_info;
                end_rc7 = rt_cgraph_end(rt_st7, ec, eb, sizeof(eb));
                rt_st7->cu.cuStreamEndCapture = g_st_w31d_orig_end_cap;
                rt_st7->cu.cuStreamGetCaptureInfo_v2 = g_st_w31d_orig_get_cap;
                stuck7 = rt_st7->cu.capture_stuck;
                cap7 = rt_st7->cu.is_capturing;
                pois7 = rt_st7->poisoned;
                ffi_unbind_cuda(rt_st7);
            }
            ffi_unlock();
            st_check(p7_pa != 0 && p7_kv != 0 && end_rc7 == -1 && strcmp(ec, "ERR_CUDA") == 0 &&
                         !stuck7 && !cap7 && !pois7 && g_st_w31d_live_allocs == 0 && g_st_w31d_double_frees == 0,
                     "W31D M1 clean UNJOINED(904) clears is_capturing/capture_stuck, stays !poisoned, frees blocks");
            st_check(alien_ml_ffi_destroy(st7) == RT_FFI_OK && g_st_w31d_live_allocs == 0 && g_st_w31d_double_frees == 0,
                     "W31D M1 clean UNJOINED(904) session destroy clean");
        }
    }

    /* --- Part G (deferred-free agreement): Distributed CGRAPH_END agreement on deferred-free failure --- */
    {
        RtFfiState *st8 = alien_ml_ffi_create("cuda", 0);
        st_check(st8 != NULL, "W31D M3 distributed CGRAPH_END drain-fail create session");
        if (st8) {
            RtState *rt_st8 = NULL;
            RtPagedAttnState *pa8 = NULL;
            RtKvQuantState *kv8 = NULL;
            ffi_lock();
            rt_st8 = st_w31d_find_rt(st8);
            st_w31d_track_reset(rt_st8);
            if (rt_st8) {
                g_st_w31d_orig_alloc = rt_st8->cu.cuMemAlloc_v2;
                g_st_w31d_orig_free = rt_st8->cu.cuMemFree_v2;
                rt_st8->cu.cuMemAlloc_v2 = st_w31d_mem_alloc;
                rt_st8->cu.cuMemFree_v2 = st_w31d_mem_free;
                if (ffi_bind_cuda(rt_st8) == RT_FFI_OK) {
                    pa8 = rt_pa_ensure(rt_st8, ec, eb, sizeof(eb));
                    kv8 = rt_kvq_ensure(rt_st8, ec, eb, sizeof(eb));
                    ffi_unbind_cuda(rt_st8);
                }
            }
            ffi_unlock();
            /* Graph A with 2 private_ws blocks. */
            st_check(rt_st8 != NULL && pa8 != NULL && kv8 != NULL &&
                         st_rpc(st8, "V1 1 CGRAPH_BEGIN", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                         strncmp(resp, "OK ", 3) == 0,
                     "W31D M3 CGRAPH_BEGIN A");
            CUdeviceptr da_pa = 0, da_kv = 0, db_pa = 0;
            ffi_lock();
            if (rt_st8 && pa8 && kv8 && ffi_bind_cuda(rt_st8) == RT_FFI_OK) {
                da_pa = rt_pa_ensure_ws(rt_st8, pa8, 65536u, ec, eb, sizeof(eb));
                da_kv = rt_kvq_ensure_ws(rt_st8, kv8, 65536u, ec, eb, sizeof(eb));
                ffi_unbind_cuda(rt_st8);
            }
            ffi_unlock();
            int gid_8a = 0;
            st_check(da_pa != 0 && da_kv != 0 &&
                         st_rpc(st8, "V1 1 CGRAPH_END", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                         sscanf(resp, "OK %*s %d", &gid_8a) == 1 && gid_8a > 0,
                     "W31D M3 CGRAPH_END A");

            /* Capture Graph B, defer Graph A mid-capture, declare distributed group 0 (graph_seq=42),
             * inject withholding cuMemFree_v2 failure on da_kv, and call rt_cgraph_end directly. */
            st_check(st_rpc(st8, "V1 1 CGRAPH_BEGIN", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                         strncmp(resp, "OK ", 3) == 0,
                     "W31D M3 CGRAPH_BEGIN B");
            ffi_lock();
            if (rt_st8 && pa8 && ffi_bind_cuda(rt_st8) == RT_FFI_OK) {
                db_pa = rt_pa_ensure_ws(rt_st8, pa8, 65536u, ec, eb, sizeof(eb));
                ffi_unbind_cuda(rt_st8);
            }
            ffi_unlock();
            st_check(db_pa != 0 && alien_ml_ffi_cgraph_free(st8, (int32_t)gid_8a) == RT_FFI_OK,
                     "W31D M3 deferred Graph A mid-capture of Graph B");

            int end_rc8 = 0, b_slot = 0;
            int64_t seq_after = -1;
            bool pois8 = false, b_discarded = false, healthy_freed = false;
            int kv_calls_after_end = -1;
            ec[0] = '\0'; eb[0] = '\0';
            ffi_lock();
            if (rt_st8 && ffi_bind_cuda(rt_st8) == RT_FFI_OK) {
                const void *saved_owner = g_rt_reg_owner;
                RtDistGroup saved_pg = g_dist_groups[0];
                RtDistGraphPending saved_pend = g_dg_pending;
                b_slot = rt_st8->cu.capturing_gid;
                RtDistGraph saved_dg = g_dgraph[b_slot];

                g_rt_reg_owner = rt_st8;
                memset(&g_dist_groups[0], 0, sizeof(g_dist_groups[0]));
                g_dist_groups[0].active = true;
                g_dist_groups[0].is_nccl = true;
                g_dist_groups[0].owner = rt_st8;
                g_dist_groups[0].world_size = 1;
                g_dist_groups[0].rank = 0;
                g_dist_groups[0].nccl_comm = (ncclComm_t)(uintptr_t)0x1;
                g_dist_groups[0].graph_seq = 42;
                rt_dist_graph_declare(b_slot, 0);

                g_st_w31d_fail_free_ptr = da_kv;
                g_st_w31d_withhold_free = true;
                end_rc8 = rt_cgraph_end(rt_st8, ec, eb, sizeof(eb));
                seq_after = g_dist_groups[0].graph_seq;
                pois8 = rt_st8->poisoned;
                b_discarded = !rt_st8->cgraphs[b_slot].in_use;
                healthy_freed = (st_w31d_free_calls(da_pa) == 1 && !st_w31d_is_live(da_pa) &&
                                 st_w31d_free_calls(db_pa) == 1 && !st_w31d_is_live(db_pa));
                kv_calls_after_end = st_w31d_free_calls(da_kv);

                g_dgraph[b_slot] = saved_dg;
                g_dg_pending = saved_pend;
                g_dist_groups[0] = saved_pg;
                g_rt_reg_owner = saved_owner;
                ffi_unbind_cuda(rt_st8);
            }
            ffi_unlock();
            st_check(end_rc8 == -1 && strcmp(ec, "ERR_SESSION_POISONED") == 0 &&
                         pois8 && seq_after == 42 && b_discarded && healthy_freed && kv_calls_after_end == 1,
                     "W31D M3+L2b deferred drain fail aborts distributed CGRAPH_END (graph_seq==42), poisons session, discards B, frees healthy siblings");
            st_check(alien_ml_ffi_destroy(st8) == RT_FFI_OK && st_w31d_free_calls(da_kv) == 1 &&
                         g_st_w31d_double_frees == 0,
                     "W31D M3 failed deferred pointer never retried through session teardown");
        }
    }

    /* --- Part H (capture-scratch isolation): Production rt_lora_qlora dispatch on two streams
     * + restore-mode poison aborts without falling through to SIMT --- */
    {
        RtFfiState *st9 = alien_ml_ffi_create("cuda", 0);
        st_check(st9 != NULL, "W31D L1+L6 production rt_lora_qlora create session");
        if (st9) {
            RtState *rt_st9 = NULL;
            ffi_lock();
            rt_st9 = st_w31d_find_rt(st9);
            st_w31d_track_reset(rt_st9);
            if (rt_st9) {
                g_st_w31d_orig_alloc = rt_st9->cu.cuMemAlloc_v2;
                g_st_w31d_orig_free = rt_st9->cu.cuMemFree_v2;
                g_st_w31d_orig_exch_mode = rt_st9->cu.cuThreadExchangeStreamCaptureMode;
                rt_st9->cu.cuMemAlloc_v2 = st_w31d_mem_alloc;
                rt_st9->cu.cuMemFree_v2 = st_w31d_mem_free;
            }
            ffi_unlock();
            int sid_l1 = 0, sid_l2 = 0, ev_lf = 0, ev_lj = 0;
            st_check(rt_st9 != NULL &&
                         st_rpc(st9, "V1 1 STREAM_CREATE 0", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                         sscanf(resp, "OK %*s %d", &sid_l1) == 1 && sid_l1 > 0 &&
                         st_rpc(st9, "V1 1 STREAM_CREATE 0", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                         sscanf(resp, "OK %*s %d", &sid_l2) == 1 && sid_l2 > 0 && sid_l2 != sid_l1 &&
                         st_rpc(st9, "V1 1 EVENT_CREATE 0", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                         sscanf(resp, "OK %*s %d", &ev_lf) == 1 && ev_lf > 0 &&
                         st_rpc(st9, "V1 1 EVENT_CREATE 0", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                         sscanf(resp, "OK %*s %d", &ev_lj) == 1 && ev_lj > 0,
                     "W31D L1+L6 created streams & events for production rt_lora_qlora test");

            /* Allocate 8 distinct CUDA slots matching M=16, N=32, K=32, group=32, rank=8, BF16. */
            uint64_t hl[8] = {0};
            const char *l_alloc_cmds[8] = {
                "V1 1 ALLOC bf16 512", /* x: M*K */
                "V1 1 ALLOC u32 128",  /* w: N*K/8 */
                "V1 1 ALLOC f32 32",   /* s: N*groups */
                "V1 1 ALLOC f32 32",   /* z: N*groups */
                "V1 1 ALLOC bf16 256", /* a: r*K */
                "V1 1 ALLOC bf16 256", /* b: N*r */
                "V1 1 ALLOC f32 128",  /* h: M*r */
                "V1 1 ALLOC bf16 512"  /* y: M*N */
            };
            bool allocs_ok = true;
            for (int li = 0; li < 8; ++li) {
                if (st_rpc(st9, l_alloc_cmds[li], resp, sizeof(resp), &rlen) != RT_FFI_OK ||
                    sscanf(resp, "OK %*s %" SCNu64, &hl[li]) != 1 || hl[li] == 0) {
                    allocs_ok = false;
                }
            }
            st_check(allocs_ok, "W31D L1+L6 allocated 8 QLoRA device tensor slots");

            char hbuf[8][32];
            for (int li = 0; li < 8; ++li) snprintf(hbuf[li], sizeof(hbuf[li]), "%" PRIu64, hl[li]);
            char *qlora_args[14] = {
                hbuf[0], hbuf[1], hbuf[2], hbuf[3], hbuf[4], hbuf[5], hbuf[6], hbuf[7],
                "16", "32", "32", "32", "8", "1.0"
            };

            snprintf(cmd, sizeof(cmd), "V1 1 STREAM_SET %d", sid_l1);
            st_check(st_rpc(st9, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK && strncmp(resp, "OK ", 3) == 0,
                     "W31D L1+L6 STREAM_SET sid_l1");
            st_check(st_rpc(st9, "V1 1 CGRAPH_BEGIN", resp, sizeof(resp), &rlen) == RT_FFI_OK && strncmp(resp, "OK ", 3) == 0,
                     "W31D L1+L6 CGRAPH_BEGIN");

            CUstream ls1 = NULL, ls2 = NULL;
            CUdeviceptr sc_s1 = 0, gm_s1 = 0, sc_s2 = 0, gm_s2 = 0, sc_s1_again = 0;
            int rc_s1 = 0, rc_s2 = 0, rc_s1_again = 0, rc_pois = 0;
            int simt_after_pois = -1, lora_tbl_cnt = -1;
            CUstream tbl_s0 = NULL, tbl_s1 = NULL;
            bool pois9 = false;
            char ec_p[64] = {0}, eb_p[256] = {0};

            /* Capture stream handles for sid_l1 and sid_l2 and invoke production rt_lora_qlora. */
            ffi_lock();
            if (rt_st9 && ffi_bind_cuda(rt_st9) == RT_FFI_OK) {
                RtCudaStreamsState *ss9 = (RtCudaStreamsState *)rt_st9->streams_state;
                ls1 = rt_st9->cu.stream;
                ls2 = (ss9 && sid_l2 > 0 && sid_l2 < RT_MAX_STREAMS) ? ss9->streams[sid_l2] : NULL;

                CublasApi saved_cb = rt_st9->cublas;
                struct RtCublasLt *saved_lt = rt_st9->cublaslt;
                CUmodule saved_lmod0 = rt_st9->cu.lora_mod[0];
                CUfunction saved_lfn[RT_LORA_FN_COUNT];
                memcpy(saved_lfn, rt_st9->cu.lora_fn, sizeof(saved_lfn));
                CUresult (*saved_launch)(CUfunction, unsigned int, unsigned int, unsigned int,
                                         unsigned int, unsigned int, unsigned int,
                                         unsigned int, CUstream, void **, void **) = rt_st9->cu.cuLaunchKernel;

                struct RtCublasLt mock_lt;
                memset(&mock_lt, 0, sizeof(mock_lt));
                mock_lt.spare_graph_ws[0] = (CUdeviceptr)0xA10000ULL;
                mock_lt.spare_graph_ws[1] = (CUdeviceptr)0xA20000ULL;
                mock_lt.spare_graph_ws[2] = (CUdeviceptr)0xA30000ULL;
                mock_lt.n_spare_graph_ws = 3;

                memset(&rt_st9->cublas, 0, sizeof(rt_st9->cublas));
                rt_st9->cublas.loaded = true;
                rt_st9->cublas.handle = (cublasHandle_t)(uintptr_t)0xC0B1A5ULL;
                rt_st9->cublas.cublasSetMathMode = st_w31d_mock_set_math;
                rt_st9->cublas.cublasSetWorkspace_v2 = st_w31d_mock_set_ws;
                rt_st9->cublas.cublasGemmEx = st_w31d_mock_gemm_ex;
                rt_st9->cublas.ws[0].stream = ls1;
                rt_st9->cublas.ws[0].ptr = (CUdeviceptr)0xB10000ULL;
                rt_st9->cublas.ws[1].stream = ls2;
                rt_st9->cublas.ws[1].ptr = (CUdeviceptr)0xB20000ULL;
                CUstream ls3 = (CUstream)(uintptr_t)0x993300ULL;
                rt_st9->cublas.ws[2].stream = ls3;
                rt_st9->cublas.ws[2].ptr = (CUdeviceptr)0xB30000ULL;
                rt_st9->cublas.n_ws = 3;
                rt_st9->cublaslt = &mock_lt;

                rt_st9->cu.lora_mod[0] = (CUmodule)(uintptr_t)0x1;
                for (int fi = 0; fi < RT_LORA_FN_COUNT; ++fi) {
                    rt_st9->cu.lora_fn[fi] = (CUfunction)(uintptr_t)(0x500 + fi);
                }
                g_st_w31d_lora_fn_dequant = rt_st9->cu.lora_fn[RT_LORA_DEQUANT_FN];
                g_st_w31d_lora_fn_project = rt_st9->cu.lora_fn[RT_LORA_PROJECT_FN];
                g_st_w31d_lora_fn_linear = rt_st9->cu.lora_fn[RT_LORA_LINEAR_FN];
                rt_st9->cu.cuLaunchKernel = st_w31d_mock_lora_launch;

                /* Call 1 on ls1 */
                g_st_w31d_lora_dequant_scratch = 0;
                g_st_w31d_lora_gemm_scratch = 0;
                g_st_w31d_lora_gemm_calls = 0;
                g_st_w31d_lora_simt_launches = 0;
                g_st_w31d_lora_tc_launches = 0;
                rc_s1 = rt_lora_qlora(rt_st9, qlora_args, 14, false, ec, eb, sizeof(eb));
                sc_s1 = g_st_w31d_lora_dequant_scratch;
                gm_s1 = g_st_w31d_lora_gemm_scratch;

                /* Call 2 on ls2 */
                rt_st9->cu.stream = ls2;
                g_st_w31d_lora_dequant_scratch = 0;
                g_st_w31d_lora_gemm_scratch = 0;
                g_st_w31d_lora_gemm_calls = 0;
                rc_s2 = rt_lora_qlora(rt_st9, qlora_args, 14, false, ec, eb, sizeof(eb));
                sc_s2 = g_st_w31d_lora_dequant_scratch;
                gm_s2 = g_st_w31d_lora_gemm_scratch;

                /* Call 3 back on ls1: must reuse sc_s1! */
                rt_st9->cu.stream = ls1;
                g_st_w31d_lora_dequant_scratch = 0;
                g_st_w31d_lora_gemm_calls = 0;
                rc_s1_again = rt_lora_qlora(rt_st9, qlora_args, 14, false, ec, eb, sizeof(eb));
                sc_s1_again = g_st_w31d_lora_dequant_scratch;

                int cg9 = rt_st9->cu.capturing_gid;
                lora_tbl_cnt = rt_st9->cgraphs[cg9].lora_ws.count;
                tbl_s0 = rt_st9->cgraphs[cg9].lora_ws.entries[0].stream;
                tbl_s1 = rt_st9->cgraphs[cg9].lora_ws.entries[1].stream;

                /* Call 4 on ls3 with injected restore-mode failure: must return -1, ERR_SESSION_POISONED,
                 * st->poisoned == true, and 0 SIMT fallback kernel launches! */
                rt_st9->cu.stream = ls3;
                rt_st9->cu.cuThreadExchangeStreamCaptureMode = st_w31d_exch_mode;
                g_st_w31d_exch_calls = 0;
                g_st_w31d_exch_fail_on = 2;
                g_st_w31d_lora_simt_launches = 0;
                rc_pois = rt_lora_qlora(rt_st9, qlora_args, 14, false, ec_p, eb_p, sizeof(eb_p));
                rt_st9->cu.cuThreadExchangeStreamCaptureMode = g_st_w31d_orig_exch_mode;
                simt_after_pois = g_st_w31d_lora_simt_launches;
                pois9 = rt_st9->poisoned;

                /* Restore stream & mocked state before teardown. */
                rt_st9->cu.stream = ls1;
                rt_st9->cublas = saved_cb;
                rt_st9->cublaslt = saved_lt;
                rt_st9->cu.lora_mod[0] = saved_lmod0;
                memcpy(rt_st9->cu.lora_fn, saved_lfn, sizeof(saved_lfn));
                rt_st9->cu.cuLaunchKernel = saved_launch;
                ffi_unbind_cuda(rt_st9);
            }
            ffi_unlock();
            st_check(ls1 != NULL && ls2 != NULL && ls1 != ls2 &&
                         rc_s1 > 0 && rc_s2 > 0 && rc_s1_again > 0 &&
                         lora_tbl_cnt == 2 && tbl_s0 == ls1 && tbl_s1 == ls2 &&
                         sc_s1 != 0 && sc_s2 != 0 && sc_s1 != sc_s2 &&
                         gm_s1 == sc_s1 && gm_s2 == sc_s2 && sc_s1_again == sc_s1 &&
                         g_st_w31d_lora_tc_launches > 0 && g_st_w31d_lora_last_ws == (CUdeviceptr)0xB10000ULL,
                     "W31D L1+L6 production rt_lora_qlora keys lora_ws by real stream (s1!=s2), launches TC on disjoint scratch, reuses s1");
            st_check(rc_pois == -1 && strcmp(ec_p, "ERR_SESSION_POISONED") == 0 &&
                         pois9 && simt_after_pois == 0,
                     "W31D Part-H production rt_lora_qlora aborts with ERR_SESSION_POISONED and 0 SIMT launches on restore-mode poison");
            st_check(alien_ml_ffi_destroy(st9) == RT_FFI_OK && g_st_w31d_live_allocs == 0 && g_st_w31d_double_frees == 0,
                     "W31D L1+L6 production rt_lora_qlora session destroy clean (0 leaks, 0 double-frees)");
        }
    }

    /* --- Part I (R5 seals & mutant killers: M09, M13, M14, M15, M19, M20, M21, M26, M27) --- */
    {
        /* I1 (unjoined default stream): 904 with unjoined ss->default_stream (sid=0) +
         * rt_streams_rejoin_captured default_stream pin + n==0 fail-closed pin. */
        RtFfiState *st10 = alien_ml_ffi_create("cuda", 0);
        st_check(st10 != NULL, "W31D R5-I1 default_stream 904 create session");
        if (st10) {
            RtState *rt10 = NULL;
            RtPagedAttnState *pa10 = NULL;
            ffi_lock();
            rt10 = st_w31d_find_rt(st10);
            g_st_w31d_synth_next = 0;
            g_st_w31d_synth_free_calls = 0;
            if (rt10) {
                rt10->cu.cuMemAlloc_v2 = st_w31d_synth_alloc;
                rt10->cu.cuMemFree_v2 = st_w31d_synth_free;
                if (ffi_bind_cuda(rt10) == RT_FFI_OK) {
                    pa10 = rt_pa_ensure(rt10, ec, eb, sizeof(eb));
                    ffi_unbind_cuda(rt10);
                }
            }
            ffi_unlock();
            int sid10 = 0, ev10 = 0;
            st_check(rt10 != NULL && pa10 != NULL &&
                         st_rpc(st10, "V1 1 STREAM_CREATE 0", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                         sscanf(resp, "OK %*s %d", &sid10) == 1 && sid10 > 0 &&
                         st_rpc(st10, "V1 1 EVENT_CREATE 0", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                         sscanf(resp, "OK %*s %d", &ev10) == 1 && ev10 > 0,
                     "W31D R5-I1 created sid10 and ev10");
            snprintf(cmd, sizeof(cmd), "V1 1 STREAM_SET %d", sid10);
            st_check(st_rpc(st10, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK && strncmp(resp, "OK ", 3) == 0,
                     "W31D R5-I1 STREAM_SET sid10");
            st_check(st_rpc(st10, "V1 1 CGRAPH_BEGIN", resp, sizeof(resp), &rlen) == RT_FFI_OK && strncmp(resp, "OK ", 3) == 0,
                     "W31D R5-I1 CGRAPH_BEGIN on sid10");
            snprintf(cmd, sizeof(cmd), "V1 1 EVENT_RECORD %d %d", ev10, sid10);
            st_check(st_rpc(st10, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK && strncmp(resp, "OK ", 3) == 0,
                     "W31D R5-I1 EVENT_RECORD ev10 on sid10");
            snprintf(cmd, sizeof(cmd), "V1 1 STREAM_WAIT_EVENT 0 %d", ev10);
            st_check(st_rpc(st10, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK && strncmp(resp, "OK ", 3) == 0,
                     "W31D R5-I1 STREAM_WAIT_EVENT default_stream(0) on ev10");
            st_check(st_rpc(st10, "V1 1 STREAM_CAP_SET 0", resp, sizeof(resp), &rlen) == RT_FFI_OK && strncmp(resp, "OK ", 3) == 0,
                     "W31D R5-I1 STREAM_CAP_SET 0");
            snprintf(cmd, sizeof(cmd), "V1 1 STREAM_CAP_SET %d", sid10);
            st_check(st_rpc(st10, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK && strncmp(resp, "OK ", 3) == 0,
                     "W31D R5-I1 STREAM_CAP_SET back to sid10");

            bool rejoin_saw_default = false, n0_fail_closed = false;
            int end_rc10 = 0, cap_st10 = 0, frees10 = -1;
            bool stuck10 = false, is_cap10 = false, pois10 = false;
            ec[0] = '\0'; eb[0] = '\0';
            ffi_lock();
            if (rt10 && pa10 && ffi_bind_cuda(rt10) == RT_FFI_OK) {
                (void)rt_pa_ensure_ws(rt10, pa10, 65536u, ec, eb, sizeof(eb));
                RtCudaStreamsState *ss10 = (RtCudaStreamsState *)rt10->streams_state;
                /* Pin 1a: rt_streams_rejoin_captured MUST rejoin ss->default_stream when origin == sid10. */
                g_st_w31d_n_rejoined = 0;
                g_st_w31d_orig_ev_record = rt10->cu.cuEventRecord;
                rt10->cu.cuEventRecord = st_w31d_mock_event_record_rejoin;
                rt_streams_rejoin_captured(rt10);
                rt10->cu.cuEventRecord = g_st_w31d_orig_ev_record;
                for (int ri = 0; ss10 && ri < g_st_w31d_n_rejoined; ++ri) {
                    if (g_st_w31d_rejoined_streams[ri] == ss10->default_stream) rejoin_saw_default = true;
                }
                /* Pin 2 (I2): rt_streams_cleanup_unjoined(st, NULL) with 0 inspectable streams fails closed. */
                {
                    CUresult (*sv_get_cap)(CUstream, int *, uint64_t *, void **, void *const **, size_t *) =
                        rt10->cu.cuStreamGetCaptureInfo_v2;
                    void *sv_ss = rt10->streams_state;
                    CUstream sv_s = rt10->cu.stream;
                    CUstream sv_aux = rt10->cu.aux_stream;
                    CUstream sv_nv = rt10->cu.nvfp4_aux_stream;
                    g_st_w31d_cap_info_rc = CUDA_SUCCESS;
                    g_st_w31d_cap_stuck_stream = NULL;
                    g_st_w31d_cap_info_status = 0;
                    rt10->cu.cuStreamGetCaptureInfo_v2 = st_w31d_mock_get_cap_info;
                    rt10->streams_state = NULL;
                    rt10->cu.stream = NULL;
                    rt10->cu.aux_stream = NULL;
                    rt10->cu.nvfp4_aux_stream = NULL;
                    n0_fail_closed = rt_streams_cleanup_unjoined(rt10, NULL);
                    rt10->cu.cuStreamGetCaptureInfo_v2 = sv_get_cap;
                    rt10->streams_state = sv_ss;
                    rt10->cu.stream = sv_s;
                    rt10->cu.aux_stream = sv_aux;
                    rt10->cu.nvfp4_aux_stream = sv_nv;
                }
                /* Pin 1b: 904 with cap_st(default_stream)==1 and cap_st(origin)==0 MUST fail closed. */
                g_st_w31d_orig_end_cap = rt10->cu.cuStreamEndCapture;
                g_st_w31d_orig_get_cap = rt10->cu.cuStreamGetCaptureInfo_v2;
                g_st_w31d_end_cap_mode = 2;
                g_st_w31d_end_cap_calls = 0;
                g_st_w31d_cap_info_rc = CUDA_SUCCESS;
                g_st_w31d_cap_stuck_stream = ss10 ? ss10->default_stream : NULL;
                rt10->cu.cuStreamEndCapture = st_w31d_mock_end_cap;
                rt10->cu.cuStreamGetCaptureInfo_v2 = st_w31d_mock_get_cap_info;
                g_st_w31d_synth_free_calls = 0;
                end_rc10 = rt_cgraph_end(rt10, ec, eb, sizeof(eb));
                stuck10 = rt10->cu.capture_stuck;
                is_cap10 = rt10->cu.is_capturing;
                pois10 = rt10->poisoned;
                cap_st10 = rt_cuda_capture_state(rt10);
                frees10 = g_st_w31d_synth_free_calls;
                g_st_w31d_cap_stuck_stream = NULL;
                if (g_st_w31d_orig_end_cap) {
                    CUgraph mg = NULL;
                    (void)g_st_w31d_orig_end_cap(rt10->cu.stream, &mg);
                    if (mg && rt10->cu.cuGraphDestroy) (void)rt10->cu.cuGraphDestroy(mg);
                }
                ffi_unbind_cuda(rt10);
            }
            ffi_unlock();
            st_check(rejoin_saw_default && n0_fail_closed,
                     "W31D R5-I1/I2 rt_streams_rejoin_captured rejoins default_stream and cleanup_unjoined(n==0) fails closed");
            st_check(end_rc10 == -1 && is_cap10 && stuck10 && pois10 && cap_st10 == 1 && frees10 == 0,
                     "W31D R5-I1 904 with unjoined default_stream(sid=0) sets capture_stuck/is_capturing/poisoned, 0 frees");
            st_check(alien_ml_ffi_destroy(st10) == RT_FFI_OK && g_st_w31d_synth_free_calls == 0,
                     "W31D R5-I1 default_stream stuck teardown invokes 0 cuMemFree_v2");
        }

        /* I3 (M13, M14, M15): UNJOINED(904) with aux_stream capturing, cuStreamGetCaptureInfo_v2
         * error, and cuStreamGetCaptureInfo_v2 == NULL all fail closed with 0 frees. */
        for (int m_case = 0; m_case < 3; ++m_case) {
            RtFfiState *st11 = alien_ml_ffi_create("cuda", 0);
            st_check(st11 != NULL, "W31D R5-I3 M13/M14/M15 create session");
            if (!st11) continue;
            RtState *rt11 = NULL;
            RtPagedAttnState *pa11 = NULL;
            ffi_lock();
            rt11 = st_w31d_find_rt(st11);
            g_st_w31d_synth_next = 0;
            g_st_w31d_synth_free_calls = 0;
            if (rt11) {
                rt11->cu.cuMemAlloc_v2 = st_w31d_synth_alloc;
                rt11->cu.cuMemFree_v2 = st_w31d_synth_free;
                if (ffi_bind_cuda(rt11) == RT_FFI_OK) {
                    pa11 = rt_pa_ensure(rt11, ec, eb, sizeof(eb));
                    if (m_case == 0 && rt11->cu.cuStreamCreate) {
                        (void)rt11->cu.cuStreamCreate(&rt11->cu.aux_stream, 1u);
                    }
                    ffi_unbind_cuda(rt11);
                }
            }
            ffi_unlock();
            st_check(rt11 != NULL && pa11 != NULL &&
                         st_rpc(st11, "V1 1 CGRAPH_BEGIN", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                         strncmp(resp, "OK ", 3) == 0,
                     "W31D R5-I3 CGRAPH_BEGIN");
            int end_rc11 = 0, frees11 = -1;
            bool stuck11 = false, is_cap11 = false, pois11 = false;
            ec[0] = '\0'; eb[0] = '\0';
            ffi_lock();
            if (rt11 && pa11 && ffi_bind_cuda(rt11) == RT_FFI_OK) {
                (void)rt_pa_ensure_ws(rt11, pa11, 65536u, ec, eb, sizeof(eb));
                g_st_w31d_orig_end_cap = rt11->cu.cuStreamEndCapture;
                g_st_w31d_orig_get_cap = rt11->cu.cuStreamGetCaptureInfo_v2;
                g_st_w31d_end_cap_mode = 2;
                g_st_w31d_end_cap_calls = 0;
                g_st_w31d_cap_stuck_stream = (m_case == 0) ? rt11->cu.aux_stream : NULL;
                g_st_w31d_cap_info_rc = (m_case == 1) ? (CUresult)999 : CUDA_SUCCESS;
                g_st_w31d_cap_info_status = 0;
                rt11->cu.cuStreamEndCapture = st_w31d_mock_end_cap;
                rt11->cu.cuStreamGetCaptureInfo_v2 = (m_case == 2) ? NULL : st_w31d_mock_get_cap_info;
                g_st_w31d_synth_free_calls = 0;
                end_rc11 = rt_cgraph_end(rt11, ec, eb, sizeof(eb));
                stuck11 = rt11->cu.capture_stuck;
                is_cap11 = rt11->cu.is_capturing;
                pois11 = rt11->poisoned;
                frees11 = g_st_w31d_synth_free_calls;
                g_st_w31d_cap_stuck_stream = NULL;
                g_st_w31d_cap_info_rc = CUDA_SUCCESS;
                if (g_st_w31d_orig_end_cap) {
                    CUgraph mg = NULL;
                    (void)g_st_w31d_orig_end_cap(rt11->cu.stream, &mg);
                    if (mg && rt11->cu.cuGraphDestroy) (void)rt11->cu.cuGraphDestroy(mg);
                }
                ffi_unbind_cuda(rt11);
            }
            ffi_unlock();
            st_check(end_rc11 == -1 && stuck11 && is_cap11 && pois11 && frees11 == 0,
                     m_case == 0 ? "W31D R5-I3 M13 UNJOINED with aux_stream still capturing fails closed (0 frees)"
                                 : (m_case == 1 ? "W31D R5-I3 M14 UNJOINED with cuStreamGetCaptureInfo_v2 error fails closed (0 frees)"
                                                : "W31D R5-I3 M15 UNJOINED with cuStreamGetCaptureInfo_v2==NULL fails closed (0 frees)"));
            st_check(alien_ml_ffi_destroy(st11) == RT_FFI_OK && g_st_w31d_synth_free_calls == 0,
                     "W31D R5-I3 M13/M14/M15 stuck teardown invokes 0 cuMemFree_v2");
        }

        /* I4 (M27): Direct rt_cgraph_abort_capture on WRONG_THREAD (908) fails closed with 0 frees. */
        {
            RtFfiState *st12 = alien_ml_ffi_create("cuda", 0);
            st_check(st12 != NULL, "W31D R5-I4 M27 abort WRONG_THREAD create session");
            if (st12) {
                RtState *rt12 = NULL;
                RtPagedAttnState *pa12 = NULL;
                ffi_lock();
                rt12 = st_w31d_find_rt(st12);
                g_st_w31d_synth_next = 0;
                g_st_w31d_synth_free_calls = 0;
                if (rt12) {
                    rt12->cu.cuMemAlloc_v2 = st_w31d_synth_alloc;
                    rt12->cu.cuMemFree_v2 = st_w31d_synth_free;
                    if (ffi_bind_cuda(rt12) == RT_FFI_OK) {
                        pa12 = rt_pa_ensure(rt12, ec, eb, sizeof(eb));
                        ffi_unbind_cuda(rt12);
                    }
                }
                ffi_unlock();
                st_check(rt12 != NULL && pa12 != NULL &&
                             st_rpc(st12, "V1 1 CGRAPH_BEGIN", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                             strncmp(resp, "OK ", 3) == 0,
                         "W31D R5-I4 CGRAPH_BEGIN");
                bool ab12 = true, stuck12 = false, is_cap12 = false, pois12 = false;
                int frees12 = -1;
                ffi_lock();
                if (rt12 && pa12 && ffi_bind_cuda(rt12) == RT_FFI_OK) {
                    (void)rt_pa_ensure_ws(rt12, pa12, 65536u, ec, eb, sizeof(eb));
                    g_st_w31d_orig_end_cap = rt12->cu.cuStreamEndCapture;
                    g_st_w31d_orig_get_cap = rt12->cu.cuStreamGetCaptureInfo_v2;
                    g_st_w31d_end_cap_mode = 1;
                    g_st_w31d_end_cap_calls = 0;
                    g_st_w31d_cap_stuck_stream = NULL;
                    g_st_w31d_cap_info_rc = CUDA_SUCCESS;
                    g_st_w31d_cap_info_status = 1;
                    rt12->cu.cuStreamEndCapture = st_w31d_mock_end_cap;
                    rt12->cu.cuStreamGetCaptureInfo_v2 = st_w31d_mock_get_cap_info;
                    g_st_w31d_synth_free_calls = 0;
                    ab12 = rt_cgraph_abort_capture(rt12);
                    stuck12 = rt12->cu.capture_stuck;
                    is_cap12 = rt12->cu.is_capturing;
                    pois12 = rt12->poisoned;
                    frees12 = g_st_w31d_synth_free_calls;
                    if (g_st_w31d_orig_end_cap) {
                        CUgraph mg = NULL;
                        (void)g_st_w31d_orig_end_cap(rt12->cu.stream, &mg);
                        if (mg && rt12->cu.cuGraphDestroy) (void)rt12->cu.cuGraphDestroy(mg);
                    }
                    ffi_unbind_cuda(rt12);
                }
                ffi_unlock();
                st_check(!ab12 && stuck12 && is_cap12 && pois12 && frees12 == 0,
                         "W31D R5-I4 M27 direct rt_cgraph_abort_capture(WRONG_THREAD 908) returns false, sets stuck/poison, 0 frees");
                st_check(alien_ml_ffi_destroy(st12) == RT_FFI_OK && g_st_w31d_synth_free_calls == 0,
                         "W31D R5-I4 M27 teardown invokes 0 cuMemFree_v2");
            }
        }

        /* I5 (stuck-capture teardown): Full capture_stuck teardown across cublas, cublaslt,
         * interact_bmm, colred, streams, lora, cgraphs, and plans invokes 0 cuMemFree_v2 and 0 cuGraphExecDestroy. */
        {
            RtFfiState *st13 = alien_ml_ffi_create("cuda", 0);
            st_check(st13 != NULL, "W31D R5-I5 full capture_stuck teardown create session");
            if (st13) {
                int sid13 = 0;
                st_check(st_rpc(st13, "V1 1 STREAM_CREATE 0", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                             sscanf(resp, "OK %*s %d", &sid13) == 1 && sid13 > 0,
                         "W31D R5-I5 STREAM_CREATE for streams_state");
                ffi_lock();
                RtState *rt13 = st_w31d_find_rt(st13);
                g_st_w31d_synth_free_calls = 0;
                g_st_w31d_exec_destroy_calls = 0;
                if (rt13 && ffi_bind_cuda(rt13) == RT_FFI_OK) {
                    (void)rt_kvq_ensure(rt13, ec, eb, sizeof(eb));
                    rt13->cu.cuMemFree_v2 = st_w31d_synth_free;
                    rt13->cu.cuGraphExecDestroy = st_w31d_synth_exec_destroy;
                    /* Populate live device handles across all teardown subsystems with non-malloc synthetic addrs. */
                    rt13->cublas.ws[0].ptr = (CUdeviceptr)0x570C2001ULL;
                    rt13->cublas.n_ws = 1;
                    struct RtCublasLt *lt13 = (struct RtCublasLt *)calloc(1, sizeof(*lt13));
                    if (lt13) {
                        lt13->spare_graph_ws[0] = (CUdeviceptr)0x570C2002ULL;
                        lt13->n_spare_graph_ws = 1;
                        lt13->plan_ws = (CUdeviceptr)0x570C2003ULL;
                        rt13->cublaslt = lt13;
                    }
                    RtInteractBmmState *bs13 = (RtInteractBmmState *)calloc(1, sizeof(*bs13));
                    if (bs13) {
                        bs13->scratch_ptr = (CUdeviceptr)0x570C2004ULL;
                        bs13->scratch_bytes = 4096u;
                        rt13->cu.interact_bmm = bs13;
                        rt13->cu.interact_bmm_teardown = rt_cuda_interact_bmm_teardown;
                    }
                    rt13->colred_eager_ws = (CUdeviceptr)0x570C2005ULL;
                    RtCudaStreamsState *ss13 = (RtCudaStreamsState *)rt13->streams_state;
                    if (ss13) {
                        ss13->dev_meta[0] = (CUdeviceptr)0x570C2006ULL;
                        ss13->flat_buf = (CUdeviceptr)0x570C2007ULL;
                    }
                    rt13->cu.lora_scratch = (CUdeviceptr)0x570C2008ULL;
                    rt13->cgraphs[1].in_use = true;
                    rt13->cgraphs[1].id = 1;
                    rt13->cgraphs[1].exec = (CUgraphExec)(uintptr_t)0x570C2009ULL;
                    rt13->live_cgraph_count = 1;
                    RtCompiledPlan *pl13 = (RtCompiledPlan *)calloc(1, sizeof(*pl13));
                    if (pl13) {
                        pl13->id = 1;
                        pl13->cg_exec = (CUgraphExec)(uintptr_t)0x570C200AULL;
                        rt13->plans[1] = pl13;
                    }
                    RtLlama3Model *m13 = (RtLlama3Model *)calloc(1, sizeof(*m13));
                    if (m13) {
                        m13->control = (CUgraphExec)(uintptr_t)0x570C200BULL;
                        rt13->llama3_model = m13;
                    }
                    rt13->cu.is_capturing = true;
                    rt13->cu.capture_stuck = true;
                    rt13->poisoned = true;
                    ffi_unbind_cuda(rt13);
                }
                ffi_unlock();
                st_check(alien_ml_ffi_destroy(st13) == RT_FFI_OK &&
                             g_st_w31d_synth_free_calls == 0 && g_st_w31d_exec_destroy_calls == 0,
                         "W31D R5-I5 full capture_stuck teardown invokes 0 cuMemFree_v2 and 0 cuGraphExecDestroy across all subsystems");
            }
        }

        /* I6 (M19, M20, M26): Direct teardown-guard checks while capture_stuck==1 (before shutdown_all_prepare). */
        {
            RtFfiState *st14 = alien_ml_ffi_create("cuda", 0);
            st_check(st14 != NULL, "W31D R5-I6 direct teardown guards create session");
            if (st14) {
                int sid14 = 0;
                st_check(st_rpc(st14, "V1 1 STREAM_CREATE 0", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                             sscanf(resp, "OK %*s %d", &sid14) == 1 && sid14 > 0,
                         "W31D R5-I6 STREAM_CREATE");
                int f_lora = -1, f_bmm = -1, f_ss = -1, f_dev = -1;
                ffi_lock();
                RtState *rt14 = st_w31d_find_rt(st14);
                if (rt14 && ffi_bind_cuda(rt14) == RT_FFI_OK) {
                    rt14->cu.cuMemFree_v2 = st_w31d_synth_free;
                    rt14->cu.is_capturing = false;
                    rt14->cu.capture_stuck = true;
                    rt14->poisoned = true;
                    /* Direct rt_cuda_lora_teardown (M19) */
                    g_st_w31d_synth_free_calls = 0;
                    rt14->cu.lora_scratch = (CUdeviceptr)0x570C3001ULL;
                    rt_cuda_lora_teardown(rt14);
                    f_lora = g_st_w31d_synth_free_calls;
                    /* Direct rt_cuda_interact_bmm_teardown */
                    g_st_w31d_synth_free_calls = 0;
                    RtInteractBmmState *bs14 = (RtInteractBmmState *)calloc(1, sizeof(*bs14));
                    if (bs14) {
                        bs14->scratch_ptr = (CUdeviceptr)0x570C3002ULL;
                        rt14->cu.interact_bmm = bs14;
                        rt14->cu.interact_bmm_teardown = rt_cuda_interact_bmm_teardown;
                        rt_cuda_interact_bmm_teardown(rt14);
                    }
                    f_bmm = g_st_w31d_synth_free_calls;
                    /* Direct rt_cuda_streams_shutdown (M20) */
                    g_st_w31d_synth_free_calls = 0;
                    RtCudaStreamsState *ss14 = (RtCudaStreamsState *)rt14->streams_state;
                    if (ss14) {
                        ss14->dev_meta[0] = (CUdeviceptr)0x570C3003ULL;
                        ss14->flat_buf = (CUdeviceptr)0x570C3004ULL;
                        rt_cuda_streams_shutdown(rt14);
                    }
                    f_ss = g_st_w31d_synth_free_calls;
                    /* Direct rt_cuda_free_dev with full pool (M26) */
                    g_st_w31d_synth_free_calls = 0;
                    int sv_plen = rt14->cu_pool_len;
                    rt14->cu_pool_len = RT_MAX_POOL;
                    rt14->poisoned = false; /* isolate capture_stuck guard from poisoned guard */
                    rt_cuda_free_dev(rt14, (CUdeviceptr)0x570C3005ULL, 4096u);
                    rt14->cu_pool_len = sv_plen;
                    rt14->poisoned = true;
                    f_dev = g_st_w31d_synth_free_calls;
                    ffi_unbind_cuda(rt14);
                }
                ffi_unlock();
                st_check(f_lora == 0 && f_bmm == 0 && f_ss == 0 && f_dev == 0,
                         "W31D R5-I6 direct lora/interact_bmm/streams/free_dev guards invoke 0 cuMemFree_v2 under capture_stuck");
                st_check(alien_ml_ffi_destroy(st14) == RT_FFI_OK && g_st_w31d_synth_free_calls == 0,
                         "W31D R5-I6 session destroy clean");
            }
        }

        /* I7 (non-FX distributed CGRAPH_END): 2-rank non-FX distributed CGRAPH_END with deferred drain
         * failure allocates preflight slot cleanly, broadcasts rec.op=-1 over ncclAllGather with
         * 0 ncclCommAbort calls, preserves graph_seq==42, and poisons session immediately after. */
        {
            RtFfiState *st15 = alien_ml_ffi_create("cuda", 0);
            st_check(st15 != NULL, "W31D R5-I7 2-rank non-FX CGRAPH_END drain-fail create session");
            if (st15) {
                RtState *rt15 = NULL;
                RtPagedAttnState *pa15 = NULL;
                RtKvQuantState *kv15 = NULL;
                ffi_lock();
                rt15 = st_w31d_find_rt(st15);
                st_w31d_track_reset(rt15);
                if (rt15) {
                    g_st_w31d_orig_alloc = rt15->cu.cuMemAlloc_v2;
                    g_st_w31d_orig_free = rt15->cu.cuMemFree_v2;
                    rt15->cu.cuMemAlloc_v2 = st_w31d_mem_alloc;
                    rt15->cu.cuMemFree_v2 = st_w31d_mem_free;
                    if (ffi_bind_cuda(rt15) == RT_FFI_OK) {
                        pa15 = rt_pa_ensure(rt15, ec, eb, sizeof(eb));
                        kv15 = rt_kvq_ensure(rt15, ec, eb, sizeof(eb));
                        ffi_unbind_cuda(rt15);
                    }
                }
                ffi_unlock();
                st_check(rt15 != NULL && pa15 != NULL && kv15 != NULL &&
                             st_rpc(st15, "V1 1 CGRAPH_BEGIN", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                             strncmp(resp, "OK ", 3) == 0,
                         "W31D R5-I7 CGRAPH_BEGIN A");
                CUdeviceptr d2_pa = 0, d2_kv = 0, d2_b = 0;
                ffi_lock();
                if (rt15 && pa15 && kv15 && ffi_bind_cuda(rt15) == RT_FFI_OK) {
                    d2_pa = rt_pa_ensure_ws(rt15, pa15, 65536u, ec, eb, sizeof(eb));
                    d2_kv = rt_kvq_ensure_ws(rt15, kv15, 65536u, ec, eb, sizeof(eb));
                    ffi_unbind_cuda(rt15);
                }
                ffi_unlock();
                int gid15a = 0;
                st_check(d2_pa != 0 && d2_kv != 0 &&
                             st_rpc(st15, "V1 1 CGRAPH_END", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                             sscanf(resp, "OK %*s %d", &gid15a) == 1 && gid15a > 0,
                         "W31D R5-I7 CGRAPH_END A");
                st_check(st_rpc(st15, "V1 1 CGRAPH_BEGIN", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                             strncmp(resp, "OK ", 3) == 0,
                         "W31D R5-I7 CGRAPH_BEGIN B");
                ffi_lock();
                if (rt15 && pa15 && ffi_bind_cuda(rt15) == RT_FFI_OK) {
                    d2_b = rt_pa_ensure_ws(rt15, pa15, 65536u, ec, eb, sizeof(eb));
                    ffi_unbind_cuda(rt15);
                }
                ffi_unlock();
                st_check(d2_b != 0 && alien_ml_ffi_cgraph_free(st15, (int32_t)gid15a) == RT_FFI_OK,
                         "W31D R5-I7 deferred Graph A mid-capture of Graph B");

                const char *prev_fx = getenv("ALIEN_ML_DIST_FAST_EXCHANGE");
                char prev_fx_buf[64] = {0};
                bool had_prev_fx = (prev_fx != NULL);
                if (had_prev_fx) snprintf(prev_fx_buf, sizeof(prev_fx_buf), "%s", prev_fx);
                setenv("ALIEN_ML_DIST_FAST_EXCHANGE", "0", 1);

                int end_rc15 = 0, b_slot15 = 0;
                int64_t seq15 = -1;
                bool pois15 = false, b_disc15 = false;
                ec[0] = '\0'; eb[0] = '\0';
                ffi_lock();
                if (rt15 && ffi_bind_cuda(rt15) == RT_FFI_OK) {
                    const void *sv_owner = g_rt_reg_owner;
                    RtDistGroup sv_pg = g_dist_groups[0];
                    RtDistGraphPending sv_pend = g_dg_pending;
                    b_slot15 = rt15->cu.capturing_gid;
                    RtDistGraph sv_dg = g_dgraph[b_slot15];
                    RtNcclApi sv_nccl = g_nccl;
                    RtNcclP2pApi sv_p2p = g_nccl_p2p;

                    g_rt_reg_owner = rt15;
                    memset(&g_dist_groups[0], 0, sizeof(g_dist_groups[0]));
                    g_dist_groups[0].active = true;
                    g_dist_groups[0].is_nccl = true;
                    g_dist_groups[0].owner = rt15;
                    g_dist_groups[0].world_size = 2;
                    g_dist_groups[0].rank = 0;
                    g_dist_groups[0].nccl_comm = (ncclComm_t)(uintptr_t)0x1;
                    g_dist_groups[0].graph_seq = 42;
                    g_nccl.loaded = true;
                    g_nccl.ncclAllGather = st_w31d_mock_nccl_allgather;
                    g_nccl.ncclCommAbort = st_w31d_mock_nccl_abort;
                    g_nccl_p2p.tried = true;
                    g_nccl_p2p.cu_tried = true;
                    g_nccl_p2p.cu_dl_handle = rt15->cu.dl_handle;
                    g_nccl_p2p.ncclCommAbort = st_w31d_mock_nccl_abort;
                    g_nccl_p2p.cuStreamQuery = NULL;
                    rt_dist_graph_declare(b_slot15, 0);

                    g_st_w31d_nccl_ag_calls = 0;
                    g_st_w31d_nccl_abort_calls = 0;
                    g_st_w31d_nccl_ag_op = 0;
                    g_st_w31d_fail_free_ptr = d2_kv;
                    g_st_w31d_withhold_free = true;
                    end_rc15 = rt_cgraph_end(rt15, ec, eb, sizeof(eb));
                    seq15 = g_dist_groups[0].graph_seq;
                    pois15 = rt15->poisoned;
                    b_disc15 = !rt15->cgraphs[b_slot15].in_use;

                    g_nccl_p2p = sv_p2p;
                    g_nccl = sv_nccl;
                    g_dgraph[b_slot15] = sv_dg;
                    g_dg_pending = sv_pend;
                    g_dist_groups[0] = sv_pg;
                    g_rt_reg_owner = sv_owner;
                    ffi_unbind_cuda(rt15);
                }
                ffi_unlock();
                if (had_prev_fx) setenv("ALIEN_ML_DIST_FAST_EXCHANGE", prev_fx_buf, 1);
                else unsetenv("ALIEN_ML_DIST_FAST_EXCHANGE");

                st_check(end_rc15 < 0 && strcmp(ec, "ERR_SESSION_POISONED") == 0 &&
                             seq15 == 42 && g_st_w31d_nccl_ag_calls == 1 && g_st_w31d_nccl_ag_op == -1 &&
                             g_st_w31d_nccl_abort_calls == 0 && pois15 && b_disc15,
                         "W31D R5-I7 2-rank non-FX CGRAPH_END broadcasts op=-1 (ag==1, abort==0, graph_seq==42, poisoned==1)");
                st_check(alien_ml_ffi_destroy(st15) == RT_FFI_OK && st_w31d_free_calls(d2_kv) == 1 &&
                             g_st_w31d_double_frees == 0,
                         "W31D R5-I7 2-rank non-FX destroy clean with 0 retries on failed deferred pointer");
            }
        }

        /* I8 (M21): rt_cuda_interact_bmm_graph_scratch poisoned no-retry check (0 retry allocs,
         * ERR_SESSION_POISONED, and errbuf keeps initial 1 MiB size rather than retrying 65536). */
        {
            RtFfiState *st16 = alien_ml_ffi_create("cuda", 0);
            st_check(st16 != NULL, "W31D R5-I8 M21 interact_bmm poisoned no-retry create session");
            if (st16) {
                RtState *rt16 = NULL;
                ffi_lock();
                rt16 = st_w31d_find_rt(st16);
                st_w31d_track_reset(rt16);
                if (rt16) {
                    g_st_w31d_orig_alloc = rt16->cu.cuMemAlloc_v2;
                    g_st_w31d_orig_free = rt16->cu.cuMemFree_v2;
                    g_st_w31d_orig_exch_mode = rt16->cu.cuThreadExchangeStreamCaptureMode;
                    rt16->cu.cuMemAlloc_v2 = st_w31d_mem_alloc;
                    rt16->cu.cuMemFree_v2 = st_w31d_mem_free;
                }
                ffi_unlock();
                st_check(rt16 != NULL &&
                             st_rpc(st16, "V1 1 CGRAPH_BEGIN", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                             strncmp(resp, "OK ", 3) == 0,
                         "W31D R5-I8 M21 CGRAPH_BEGIN");
                bool ok16 = true, pois16 = false;
                int allocs16 = -1;
                CUdeviceptr out16 = 0;
                ec[0] = '\0'; eb[0] = '\0';
                ffi_lock();
                if (rt16 && ffi_bind_cuda(rt16) == RT_FFI_OK) {
                    RtInteractBmmState bs16;
                    memset(&bs16, 0, sizeof(bs16));
                    rt16->cu.cuThreadExchangeStreamCaptureMode = st_w31d_exch_mode;
                    g_st_w31d_exch_calls = 0;
                    g_st_w31d_exch_fail_on = 2; /* call 1 enters RELAXED, alloc succeeds, call 2 fails restore -> poisons */
                    g_st_w31d_alloc_calls = 0;
                    ok16 = rt_cuda_interact_bmm_graph_scratch(rt16, &bs16, 65536u, &out16, ec, eb, sizeof(eb));
                    rt16->cu.cuThreadExchangeStreamCaptureMode = g_st_w31d_orig_exch_mode;
                    allocs16 = g_st_w31d_alloc_calls;
                    pois16 = rt16->poisoned;
                    ffi_unbind_cuda(rt16);
                }
                ffi_unlock();
                st_check(!ok16 && out16 == 0 && pois16 && strcmp(ec, "ERR_SESSION_POISONED") == 0 &&
                             allocs16 == 1 && strstr(eb, "1048576 bytes") != NULL,
                         "W31D R5-I8 M21 interact_bmm_graph_scratch skips retry when poisoned (allocs==1, ERR_SESSION_POISONED)");
                st_check(alien_ml_ffi_destroy(st16) == RT_FFI_OK && g_st_w31d_live_allocs == 0 && g_st_w31d_double_frees == 0,
                         "W31D R5-I8 M21 destroy frees quarantined block cleanly (0 leaks, 0 double-frees)");
            }
        }
    }

    /* --- Part J (W31D R6 seals & mutant killers: plan capture, adopted stream, PA/KVQ, aux streams) --- */
    {
        /* J1 (handle-plan capture): Handle-plan PLAN_RUN normal capture end (904) AND mid-capture plan_failed (908). */
        for (int j1_case = 0; j1_case < 2; ++j1_case) {
            RtFfiState *st_j1 = alien_ml_ffi_create("cuda", 0);
            st_check(st_j1 != NULL, j1_case == 0 ? "W31D R6-J1a handle-plan 904 create session"
                                                 : "W31D R6-J1b handle-plan plan_failed 908 create session");
            if (!st_j1) continue;
            RtState *rt_j1 = NULL;
            ffi_lock();
            rt_j1 = st_w31d_find_rt(st_j1);
            st_w31d_track_reset(rt_j1);
            if (rt_j1) {
                g_st_w31d_orig_alloc = rt_j1->cu.cuMemAlloc_v2;
                g_st_w31d_orig_free = rt_j1->cu.cuMemFree_v2;
                g_st_w31d_orig_end_cap = rt_j1->cu.cuStreamEndCapture;
                g_st_w31d_orig_get_cap = rt_j1->cu.cuStreamGetCaptureInfo_v2;
                g_st_w31d_orig_stream_sync = rt_j1->cu.cuStreamSynchronize;
                g_st_w31d_orig_launch = rt_j1->cu.cuLaunchKernel;
                rt_j1->cu.cuMemAlloc_v2 = st_w31d_mem_alloc;
                rt_j1->cu.cuMemFree_v2 = st_w31d_mem_free;
            }
            ffi_unlock();
            const float j1_in[4] = {1.0f, 2.0f, 3.0f, 4.0f};
            uint64_t hj1 = 0;
            st_check(alien_ml_ffi_upload(st_j1, RT_FFI_F32, j1_in, 4, &hj1) == RT_FFI_OK && hj1 > 0,
                     "W31D R6-J1 upload input");
            const char *prev_pcg = getenv("ALIEN_ML_PLAN_CGRAPH");
            char prev_pcg_buf[32] = {0};
            bool had_pcg = (prev_pcg != NULL);
            if (had_pcg) snprintf(prev_pcg_buf, sizeof(prev_pcg_buf), "%s", prev_pcg);
            setenv("ALIEN_ML_PLAN_CGRAPH", "1", 1);
            uint64_t pid_j1 = st_op(
                st_j1,
                "V1 1 PLAN_CREATE_INLINE INPUTS 1;OUTPUTS 1 1;NOPS 2;ALLOC f32 4 ZERO_ONCE;EW_BINARY add p:0 r:0");
            st_check(pid_j1 > 0, "W31D R6-J1 PLAN_CREATE_INLINE 2-op ZERO_ONCE+EW_BINARY");
            ffi_lock();
            if (rt_j1) {
                g_st_w31d_end_cap_mode = (j1_case == 0) ? 2 : 1; /* 904 stuck vs 908 stuck */
                g_st_w31d_end_cap_calls = 0;
                g_st_w31d_cap_info_status = 1;
                g_st_w31d_cap_stuck_stream = NULL;
                g_st_w31d_cap_info_rc = CUDA_SUCCESS;
                g_st_w31d_post_endcap_frees = 0;
                g_st_w31d_post_endcap_syncs = 0;
                g_st_w31d_fail_launch_in_cap = (j1_case == 1) ? 1 : 0;
                rt_j1->cu.cuStreamEndCapture = st_w31d_mock_end_cap;
                rt_j1->cu.cuStreamGetCaptureInfo_v2 = st_w31d_mock_get_cap_info;
                rt_j1->cu.cuStreamSynchronize = st_w31d_count_stream_sync;
                rt_j1->cu.cuLaunchKernel = st_w31d_fail_launch_cap;
            }
            ffi_unlock();
            snprintf(cmd, sizeof(cmd), "V1 1 PLAN_RUN %" PRIu64 " 1 %" PRIu64 " 0", pid_j1, hj1);
            int32_t j1_rc = st_rpc(st_j1, cmd, resp, sizeof(resp), &rlen);
            if (had_pcg) setenv("ALIEN_ML_PLAN_CGRAPH", prev_pcg_buf, 1);
            else unsetenv("ALIEN_ML_PLAN_CGRAPH");
            bool j1_cap = false, j1_stuck = false, j1_pois = false, j1_dis = false;
            uint64_t j1_caps = 99u;
            int j1_frees = -1, j1_syncs = -1, j1_ecalls = 0;
            ffi_lock();
            if (rt_j1) {
                RtCompiledPlan *pl_j1 = rt_plan_lookup(rt_j1, (int)pid_j1);
                j1_cap = rt_j1->cu.is_capturing;
                j1_stuck = rt_j1->cu.capture_stuck;
                j1_pois = rt_j1->poisoned;
                j1_dis = pl_j1 ? pl_j1->cg_disabled : false;
                j1_caps = pl_j1 ? pl_j1->cg_captures : 99u;
                j1_frees = g_st_w31d_post_endcap_frees;
                j1_syncs = g_st_w31d_post_endcap_syncs;
                j1_ecalls = g_st_w31d_end_cap_calls;
                /* Cleanly release underlying mock driver CUgraph host struct while keeping stuck flags. */
                if (ffi_bind_cuda(rt_j1) == RT_FFI_OK) {
                    if (g_st_w31d_orig_end_cap) {
                        CUgraph mg = NULL;
                        (void)g_st_w31d_orig_end_cap(rt_j1->cu.stream, &mg);
                        if (mg && rt_j1->cu.cuGraphDestroy) (void)rt_j1->cu.cuGraphDestroy(mg);
                    }
                    ffi_unbind_cuda(rt_j1);
                }
            }
            ffi_unlock();
            st_check(j1_rc == RT_FFI_OK && strstr(resp, "ERR_SESSION_POISONED") != NULL &&
                         j1_ecalls >= 1 && j1_cap && j1_stuck && j1_pois && j1_dis && j1_caps == 0u &&
                         j1_frees == 0 && j1_syncs == 0,
                     j1_case == 0 ? "W31D R6-J1a PLAN_RUN 904 poisons, sets is_capturing/capture_stuck, 0 frees, 0 syncs, 0 eager fallback"
                                  : "W31D R6-J1b PLAN_RUN plan_failed 908 poisons, sets is_capturing/capture_stuck, 0 frees, 0 syncs, 0 eager fallback");
            st_check(alien_ml_ffi_destroy(st_j1) == RT_FFI_OK &&
                         g_st_w31d_post_endcap_frees == 0 && g_st_w31d_post_endcap_syncs == 0,
                     "W31D R6-J1 stuck handle-plan destroy invokes 0 cuMemFree_v2 and 0 cuStreamSynchronize");
            st_w31d_withhold_remaining_live();
        }

        /* J2 (DLPack plan capture): DLPack pointer-plan capture exit confirmation on 904 & 908. */
        for (int j2_case = 0; j2_case < 2; ++j2_case) {
            RtFfiState *st_j2 = alien_ml_ffi_create("cuda", 0);
            st_check(st_j2 != NULL, "W31D R6-J2 DLPack pointer-plan stuck exit create session");
            if (!st_j2) continue;
            RtState *rt_j2 = NULL;
            ffi_lock();
            rt_j2 = st_w31d_find_rt(st_j2);
            st_w31d_track_reset(rt_j2);
            if (rt_j2) {
                g_st_w31d_orig_alloc = rt_j2->cu.cuMemAlloc_v2;
                g_st_w31d_orig_free = rt_j2->cu.cuMemFree_v2;
                g_st_w31d_orig_end_cap = rt_j2->cu.cuStreamEndCapture;
                g_st_w31d_orig_get_cap = rt_j2->cu.cuStreamGetCaptureInfo_v2;
                g_st_w31d_orig_stream_sync = rt_j2->cu.cuStreamSynchronize;
                rt_j2->cu.cuMemAlloc_v2 = st_w31d_mem_alloc;
                rt_j2->cu.cuMemFree_v2 = st_w31d_mem_free;
            }
            ffi_unlock();
            uint64_t ha2 = st_op(st_j2, "V1 1 ALLOC f32 4");
            uint64_t hb2 = st_op(st_j2, "V1 1 ALLOC f32 4");
            uint64_t ho2 = st_op(st_j2, "V1 1 ALLOC f32 4");
            uint64_t pid_j2 = st_op(st_j2, "V1 1 PLAN_CREATE_INLINE INPUTS 2;OUTPUTS 1 0;NOPS 1;EW_BINARY add p:0 p:1");
            int sid_j2 = 0;
            if (j2_case == 1) {
                st_check(st_rpc(st_j2, "V1 1 STREAM_CREATE 0", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                             sscanf(resp, "OK %*s %d", &sid_j2) == 1 && sid_j2 > 0,
                         "W31D R6-J2b STREAM_CREATE distinct caller stream");
            }
            CUdeviceptr pa2 = 0, pb2 = 0, po2 = 0;
            CUstream j2_saved_stream = NULL;
            CUstream j2_cap_stream = NULL;
            ffi_lock();
            if (rt_j2) {
                RtSlot *sa2 = rt_lookup_handle(rt_j2, ha2);
                RtSlot *sb2 = rt_lookup_handle(rt_j2, hb2);
                RtSlot *so2 = rt_lookup_handle(rt_j2, ho2);
                if (sa2) pa2 = sa2->dev_ptr;
                if (sb2) pb2 = sb2->dev_ptr;
                if (so2) po2 = so2->dev_ptr;
                j2_saved_stream = rt_j2->cu.stream;
                j2_cap_stream = j2_saved_stream;
                if (j2_case == 1 && sid_j2 > 0 && rt_j2->streams_state) {
                    RtCudaStreamsState *ss_j2 = (RtCudaStreamsState *)rt_j2->streams_state;
                    j2_cap_stream = ss_j2->streams[sid_j2];
                }
                g_st_w31d_end_cap_mode = (j2_case == 0) ? 2 : 1; /* 904 stuck vs 908 stuck */
                g_st_w31d_end_cap_calls = 0;
                g_st_w31d_cap_info_status = 1;
                g_st_w31d_cap_stuck_stream = NULL;
                g_st_w31d_cap_info_rc = CUDA_SUCCESS;
                g_st_w31d_post_endcap_frees = 0;
                g_st_w31d_post_endcap_syncs = 0;
                rt_j2->cu.cuStreamEndCapture = st_w31d_mock_end_cap;
                rt_j2->cu.cuStreamGetCaptureInfo_v2 = st_w31d_mock_get_cap_info;
                rt_j2->cu.cuStreamSynchronize = st_w31d_count_stream_sync;
            }
            ffi_unlock();
            RtDlPtrArg d_in[2] = {
                {(uint64_t)pa2, 4, RT_FFI_F32, 0u},
                {(uint64_t)pb2, 4, RT_FFI_F32, 0u},
            };
            RtDlPtrArg d_out[1] = {{(uint64_t)po2, 4, RT_FFI_F32, 0u}};
            const char *prev_pcg = getenv("ALIEN_ML_PLAN_CGRAPH");
            char prev_pcg_buf[32] = {0};
            bool had_pcg = (prev_pcg != NULL);
            if (had_pcg) snprintf(prev_pcg_buf, sizeof(prev_pcg_buf), "%s", prev_pcg);
            setenv("ALIEN_ML_PLAN_CGRAPH", "1", 1);
            int32_t drc = alien_ml_dlpack_plan_run_ptrs(
                st_j2, (int64_t)pid_j2, (uint64_t)(uintptr_t)j2_cap_stream, 2, d_in, 1, d_out, 0u);
            if (had_pcg) setenv("ALIEN_ML_PLAN_CGRAPH", prev_pcg_buf, 1);
            else unsetenv("ALIEN_ML_PLAN_CGRAPH");
            bool j2_cap = false, j2_stuck = false, j2_pois = false, j2_dis = false, j2_srest = false;
            int j2_frees = -1, j2_syncs = -1, j2_ecalls = 0;
            ffi_lock();
            if (rt_j2) {
                RtCompiledPlan *pl_j2 = rt_plan_lookup(rt_j2, (int)pid_j2);
                j2_cap = rt_j2->cu.is_capturing;
                j2_stuck = rt_j2->cu.capture_stuck;
                j2_pois = rt_j2->poisoned;
                j2_dis = pl_j2 ? pl_j2->cg_disabled : false;
                j2_srest = (rt_j2->cu.stream == j2_saved_stream) &&
                           (j2_case == 0 || (j2_cap_stream != NULL && j2_cap_stream != j2_saved_stream));
                j2_frees = g_st_w31d_post_endcap_frees;
                j2_syncs = g_st_w31d_post_endcap_syncs;
                j2_ecalls = g_st_w31d_end_cap_calls;
                if (ffi_bind_cuda(rt_j2) == RT_FFI_OK) {
                    if (g_st_w31d_orig_end_cap) {
                        CUgraph mg = NULL;
                        (void)g_st_w31d_orig_end_cap(j2_saved_stream, &mg);
                        if (!mg && j2_cap_stream != j2_saved_stream) {
                            (void)g_st_w31d_orig_end_cap(j2_cap_stream, &mg);
                        }
                        if (mg && rt_j2->cu.cuGraphDestroy) (void)rt_j2->cu.cuGraphDestroy(mg);
                    }
                    ffi_unbind_cuda(rt_j2);
                }
            }
            ffi_unlock();
            st_check(pid_j2 > 0 && drc == RT_FFI_E_POISONED && j2_ecalls >= 1 &&
                         j2_cap && j2_stuck && j2_pois && j2_dis && j2_srest &&
                         j2_frees == 0 && j2_syncs == 0,
                     j2_case == 0 ? "W31D R6-J2a DLPack plan_run_ptrs 904 returns RT_FFI_E_POISONED, stuck/cap/poisoned, 0 frees, 0 syncs"
                                  : "W31D R6-J2b DLPack plan_run_ptrs 908 on distinct caller stream restores saved_stream, 0 frees, 0 syncs");
            st_check(alien_ml_ffi_destroy(st_j2) == RT_FFI_OK &&
                         g_st_w31d_post_endcap_frees == 0 && g_st_w31d_post_endcap_syncs == 0,
                     "W31D R6-J2 stuck DLPack plan destroy invokes 0 cuMemFree_v2 and 0 cuStreamSynchronize");
            st_w31d_withhold_remaining_live();
        }

        /* J3 (adopted stream 908): Adopted caller stream + 908 + colred_ev_pending + dlpack_pool_ev_pending ->
         * alien_ml_ffi_destroy invokes 0 cuMemFree_v2, 0 cuGraphExecDestroy, 0 cuStreamSynchronize, 0 cuEventSynchronize;
         * plus direct rt_cuda_colred_teardown under capture_stuck invokes 0 cuEventSynchronize and 0 cuMemFree_v2. */
        {
            RtFfiState *st_j3 = alien_ml_ffi_create("cuda", 0);
            st_check(st_j3 != NULL, "W31D R6-J3a adopted-stream 908 destroy create session");
            if (st_j3) {
                int sid_j3 = 0;
                st_check(st_rpc(st_j3, "V1 1 STREAM_CREATE 0", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                             sscanf(resp, "OK %*s %d", &sid_j3) == 1 && sid_j3 > 0,
                         "W31D R6-J3a STREAM_CREATE for adoptable stream");
                CUstream adopt_s = NULL;
                ffi_lock();
                RtState *rt_j3 = st_w31d_find_rt(st_j3);
                if (rt_j3 && rt_j3->streams_state) {
                    RtCudaStreamsState *ss_j3 = (RtCudaStreamsState *)rt_j3->streams_state;
                    adopt_s = ss_j3->streams[sid_j3];
                }
                ffi_unlock();
                st_check(adopt_s != NULL &&
                             alien_ml_dlpack_set_stream(st_j3, (uint64_t)(uintptr_t)adopt_s) == RT_FFI_OK,
                         "W31D R6-J3a adopted live caller stream via alien_ml_dlpack_set_stream");
                st_check(st_rpc(st_j3, "V1 1 CGRAPH_BEGIN", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                             strncmp(resp, "OK ", 3) == 0,
                         "W31D R6-J3a CGRAPH_BEGIN on adopted stream");
                ffi_lock();
                if (rt_j3 && ffi_bind_cuda(rt_j3) == RT_FFI_OK) {
                    /* Release mock driver's internal capture graph struct now so teardown leaks 0 host bytes. */
                    if (rt_j3->cu.cuStreamEndCapture) {
                        CUgraph mg = NULL;
                        (void)rt_j3->cu.cuStreamEndCapture(adopt_s, &mg);
                        if (mg && rt_j3->cu.cuGraphDestroy) (void)rt_j3->cu.cuGraphDestroy(mg);
                    }
                    if (!rt_j3->colred_ev && rt_j3->cu.cuEventCreate) {
                        (void)rt_j3->cu.cuEventCreate(&rt_j3->colred_ev, 2u);
                    }
                    rt_j3->colred_ev_pending = true;
                    rt_j3->colred_eager_ws = (CUdeviceptr)0x570C4001ULL;
                    if (!rt_j3->dlpack_pool_ev && rt_j3->cu.cuEventCreate) {
                        (void)rt_j3->cu.cuEventCreate(&rt_j3->dlpack_pool_ev, 2u);
                    }
                    rt_j3->dlpack_pool_ev_pending = true;
                    rt_j3->cgraphs[1].exec = (CUgraphExec)(uintptr_t)0x570C4002ULL;

                    g_st_w31d_synth_free_calls = 0;
                    g_st_w31d_exec_destroy_calls = 0;
                    g_st_w31d_stream_sync_calls = 0;
                    g_st_w31d_event_sync_calls = 0;
                    g_st_w31d_orig_stream_sync = NULL;
                    g_st_w31d_orig_event_sync = NULL;
                    g_st_w31d_end_cap_mode = 1; /* 908 WRONG_THREAD stuck */
                    g_st_w31d_end_cap_calls = 0;
                    g_st_w31d_cap_info_status = 1;
                    g_st_w31d_cap_stuck_stream = NULL;
                    g_st_w31d_cap_info_rc = CUDA_SUCCESS;

                    rt_j3->cu.cuMemFree_v2 = st_w31d_synth_free;
                    rt_j3->cu.cuGraphExecDestroy = st_w31d_synth_exec_destroy;
                    rt_j3->cu.cuStreamSynchronize = st_w31d_count_stream_sync;
                    rt_j3->cu.cuEventSynchronize = st_w31d_count_event_sync;
                    rt_j3->cu.cuStreamEndCapture = st_w31d_mock_end_cap;
                    rt_j3->cu.cuStreamGetCaptureInfo_v2 = st_w31d_mock_get_cap_info;
                    ffi_unbind_cuda(rt_j3);
                }
                ffi_unlock();
                st_check(alien_ml_ffi_destroy(st_j3) == RT_FFI_OK &&
                             g_st_w31d_synth_free_calls == 0 && g_st_w31d_exec_destroy_calls == 0 &&
                             g_st_w31d_stream_sync_calls == 0 && g_st_w31d_event_sync_calls == 0,
                         "W31D R6-J3a adopted-stream 908 destroy invokes 0 free, 0 exec_destroy, 0 stream_sync, 0 event_sync");
            }

            /* J3b: Direct rt_cuda_colred_teardown under capture_stuck (before shutdown_all_prepare). */
            RtFfiState *st_j3b = alien_ml_ffi_create("cuda", 0);
            st_check(st_j3b != NULL, "W31D R6-J3b direct colred_teardown create session");
            if (st_j3b) {
                int ev_syncs_cr = -1, frees_cr = -1;
                ffi_lock();
                RtState *rt_j3b = st_w31d_find_rt(st_j3b);
                if (rt_j3b && ffi_bind_cuda(rt_j3b) == RT_FFI_OK) {
                    if (!rt_j3b->colred_ev && rt_j3b->cu.cuEventCreate) {
                        (void)rt_j3b->cu.cuEventCreate(&rt_j3b->colred_ev, 2u);
                    }
                    rt_j3b->colred_ev_pending = true;
                    rt_j3b->colred_eager_ws = (CUdeviceptr)0x570C4003ULL;
                    rt_j3b->cu.is_capturing = false;
                    rt_j3b->cu.capture_stuck = true;
                    g_st_w31d_synth_free_calls = 0;
                    g_st_w31d_event_sync_calls = 0;
                    g_st_w31d_orig_event_sync = NULL;
                    rt_j3b->cu.cuMemFree_v2 = st_w31d_synth_free;
                    rt_j3b->cu.cuEventSynchronize = st_w31d_count_event_sync;
                    rt_cuda_colred_teardown(rt_j3b);
                    ev_syncs_cr = g_st_w31d_event_sync_calls;
                    frees_cr = g_st_w31d_synth_free_calls;
                    ffi_unbind_cuda(rt_j3b);
                }
                ffi_unlock();
                st_check(ev_syncs_cr == 0 && frees_cr == 0,
                         "W31D R6-J3b direct rt_cuda_colred_teardown under capture_stuck invokes 0 cuEventSynchronize and 0 cuMemFree_v2");
                st_check(alien_ml_ffi_destroy(st_j3b) == RT_FFI_OK, "W31D R6-J3b destroy clean");
            }
        }

        /* J4 (dead-stream reclaim): PA/KVQ reclaim_dead_streams detach-before-free on cuMemFree_v2 error
         * AND PA/KVQ ensure_ws exact ERR_SESSION_POISONED when poisoned during capture. */
        {
            RtFfiState *st_j4 = alien_ml_ffi_create("cuda", 0);
            st_check(st_j4 != NULL, "W31D R6-J4a PA/KVQ reclaim_dead_streams create session");
            if (st_j4) {
                RtState *rt_j4 = NULL;
                RtPagedAttnState *pa_j4 = NULL;
                RtKvQuantState *kv_j4 = NULL;
                CUdeviceptr p_pa_dead = 0, p_kv_dead = 0;
                bool pa_rec_rc = true, kv_rec_rc = true;
                int pa_n_before = -1, pa_n_after = -1, kv_n_before = -1, kv_n_after = -1;
                ffi_lock();
                rt_j4 = st_w31d_find_rt(st_j4);
                st_w31d_track_reset(rt_j4);
                if (rt_j4 && ffi_bind_cuda(rt_j4) == RT_FFI_OK) {
                    g_st_w31d_orig_alloc = rt_j4->cu.cuMemAlloc_v2;
                    g_st_w31d_orig_free = rt_j4->cu.cuMemFree_v2;
                    rt_j4->cu.cuMemAlloc_v2 = st_w31d_mem_alloc;
                    rt_j4->cu.cuMemFree_v2 = st_w31d_mem_free;
                    pa_j4 = rt_pa_ensure(rt_j4, ec, eb, sizeof(eb));
                    kv_j4 = rt_kvq_ensure(rt_j4, ec, eb, sizeof(eb));
                    CUstream dead_s = (CUstream)(uintptr_t)0xDEAD1000ULL;
                    if (pa_j4 && kv_j4 &&
                        rt_j4->cu.cuMemAlloc_v2(&p_pa_dead, 65536u) == CUDA_SUCCESS &&
                        rt_j4->cu.cuMemAlloc_v2(&p_kv_dead, 65536u) == CUDA_SUCCESS) {
                        pa_j4->sws[pa_j4->n_sws++] = (RtPaStreamWs){ .stream = dead_s, .ws = p_pa_dead, .ws_bytes = 65536u };
                        kv_j4->sws[kv_j4->n_sws++] = (RtKvqStreamWs){ .stream = dead_s, .ws = p_kv_dead, .ws_bytes = 65536u };
                        pa_n_before = pa_j4->n_sws;
                        kv_n_before = kv_j4->n_sws;

                        g_st_w31d_fail_free_ptr = p_pa_dead;
                        g_st_w31d_withhold_free = true;
                        pa_rec_rc = rt_pa_reclaim_dead_streams(rt_j4, pa_j4);
                        pa_n_after = pa_j4->n_sws;

                        g_st_w31d_fail_free_ptr = p_kv_dead;
                        g_st_w31d_withhold_free = true;
                        kv_rec_rc = rt_kvq_reclaim_dead_streams(rt_j4, kv_j4);
                        kv_n_after = kv_j4->n_sws;

                        g_st_w31d_fail_free_ptr = 0;
                        g_st_w31d_withhold_free = false;
                    }
                    ffi_unbind_cuda(rt_j4);
                }
                ffi_unlock();
                st_check(!pa_rec_rc && pa_n_after == pa_n_before - 1 && st_w31d_free_calls(p_pa_dead) == 1 &&
                             !kv_rec_rc && kv_n_after == kv_n_before - 1 && st_w31d_free_calls(p_kv_dead) == 1,
                         "W31D R6-J4a PA & KVQ reclaim_dead_streams detach entry BEFORE failed cuMemFree_v2");
                st_check(alien_ml_ffi_destroy(st_j4) == RT_FFI_OK &&
                             st_w31d_free_calls(p_pa_dead) == 1 && st_w31d_free_calls(p_kv_dead) == 1 &&
                             g_st_w31d_double_frees == 0,
                         "W31D R6-J4a teardown sees 0 retries on failed PA/KVQ dead-stream pointers");
            }

            /* J4b (poisoned workspace): rt_pa_ensure_ws & rt_kvq_ensure_ws exact ERR_SESSION_POISONED when poisoned. */
            RtFfiState *st_j4b = alien_ml_ffi_create("cuda", 0);
            st_check(st_j4b != NULL, "W31D R6-J4b PA/KVQ poisoned ERR_SESSION_POISONED create session");
            if (st_j4b) {
                RtState *rt_j4b = NULL;
                RtPagedAttnState *pa_j4b = NULL;
                RtKvQuantState *kv_j4b = NULL;
                ffi_lock();
                rt_j4b = st_w31d_find_rt(st_j4b);
                if (rt_j4b && ffi_bind_cuda(rt_j4b) == RT_FFI_OK) {
                    pa_j4b = rt_pa_ensure(rt_j4b, ec, eb, sizeof(eb));
                    kv_j4b = rt_kvq_ensure(rt_j4b, ec, eb, sizeof(eb));
                    ffi_unbind_cuda(rt_j4b);
                }
                ffi_unlock();
                st_check(rt_j4b != NULL && pa_j4b != NULL && kv_j4b != NULL &&
                             st_rpc(st_j4b, "V1 1 CGRAPH_BEGIN", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                             strncmp(resp, "OK ", 3) == 0,
                         "W31D R6-J4b CGRAPH_BEGIN");
                CUdeviceptr p_pa_p = 1, p_kv_p = 1;
                char ec_pa[64] = {0}, ec_kv[64] = {0};
                ffi_lock();
                if (rt_j4b && pa_j4b && kv_j4b && ffi_bind_cuda(rt_j4b) == RT_FFI_OK) {
                    rt_j4b->poisoned = true;
                    p_pa_p = rt_pa_ensure_ws(rt_j4b, pa_j4b, 65536u, ec_pa, eb, sizeof(eb));
                    p_kv_p = rt_kvq_ensure_ws(rt_j4b, kv_j4b, 65536u, ec_kv, eb, sizeof(eb));
                    rt_j4b->poisoned = false;
                    ffi_unbind_cuda(rt_j4b);
                }
                ffi_unlock();
                st_check(p_pa_p == 0 && strcmp(ec_pa, "ERR_SESSION_POISONED") == 0 &&
                             p_kv_p == 0 && strcmp(ec_kv, "ERR_SESSION_POISONED") == 0,
                         "W31D R6-J4b rt_pa_ensure_ws & rt_kvq_ensure_ws return exact ERR_SESSION_POISONED when poisoned");
                st_check(alien_ml_ffi_destroy(st_j4b) == RT_FFI_OK, "W31D R6-J4b destroy clean");
            }
        }

        /* J5 (unjoined streams & aux sync): Wider rt_streams_cleanup_unjoined (5 stream slots), multi-stream
         * rt_streams_rejoin_captured (2+ side streams + active_sid restore), and rt_cuda_shutdown stuck-sync gate. */
        {
            RtFfiState *st_j5 = alien_ml_ffi_create("cuda", 0);
            st_check(st_j5 != NULL, "W31D R6-J5a/b streams cleanup & multi-stream rejoin create session");
            if (st_j5) {
                int sid_a = 0, sid_b = 0, sid_c = 0, ev_f1 = 0, ev_f2 = 0;
                st_check(st_rpc(st_j5, "V1 1 STREAM_CREATE 0", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                             sscanf(resp, "OK %*s %d", &sid_a) == 1 && sid_a > 0 &&
                             st_rpc(st_j5, "V1 1 STREAM_CREATE 0", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                             sscanf(resp, "OK %*s %d", &sid_b) == 1 && sid_b > 0 &&
                             st_rpc(st_j5, "V1 1 STREAM_CREATE 0", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                             sscanf(resp, "OK %*s %d", &sid_c) == 1 && sid_c > 0 &&
                             st_rpc(st_j5, "V1 1 EVENT_CREATE 0", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                             sscanf(resp, "OK %*s %d", &ev_f1) == 1 && ev_f1 > 0 &&
                             st_rpc(st_j5, "V1 1 EVENT_CREATE 0", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                             sscanf(resp, "OK %*s %d", &ev_f2) == 1 && ev_f2 > 0,
                         "W31D R6-J5 created 3 streams and 2 events");
                /* J5a: Wider rt_streams_cleanup_unjoined across st->cu.stream, nvfp4_aux_stream, h2d, d2h, lanes[0]. */
                bool all5_caught = true, clean_ok = false;
                ffi_lock();
                RtState *rt_j5 = st_w31d_find_rt(st_j5);
                if (rt_j5 && rt_j5->streams_state && ffi_bind_cuda(rt_j5) == RT_FFI_OK) {
                    RtCudaStreamsState *ss5 = (RtCudaStreamsState *)rt_j5->streams_state;
                    CUresult (*sv_get)(CUstream, int *, uint64_t *, void **, void *const **, size_t *) =
                        rt_j5->cu.cuStreamGetCaptureInfo_v2;
                    CUresult (*sv_end)(CUstream, CUgraph *) = rt_j5->cu.cuStreamEndCapture;
                    CUstream sv_cur = rt_j5->cu.stream;
                    CUstream sv_nv = rt_j5->cu.nvfp4_aux_stream;
                    CUstream sv_h2d = ss5->h2d_stream;
                    CUstream sv_d2h = ss5->d2h_stream;
                    CUstream sv_l0 = ss5->lanes[0].stream;

                    CUstream s_cur = (CUstream)(uintptr_t)0xA0100ULL;
                    CUstream s_nv = (CUstream)(uintptr_t)0xA0200ULL;
                    CUstream s_h2d = (CUstream)(uintptr_t)0xA0300ULL;
                    CUstream s_d2h = (CUstream)(uintptr_t)0xA0400ULL;
                    CUstream s_l0 = (CUstream)(uintptr_t)0xA0500ULL;
                    CUstream targets[5] = {s_cur, s_nv, s_h2d, s_d2h, s_l0};

                    rt_j5->cu.nvfp4_aux_stream = s_nv;
                    ss5->h2d_stream = s_h2d;
                    ss5->d2h_stream = s_d2h;
                    ss5->lanes[0].stream = s_l0;
                    rt_j5->cu.cuStreamGetCaptureInfo_v2 = st_w31d_mock_get_cap_info;
                    rt_j5->cu.cuStreamEndCapture = st_w31d_mock_end_cap;
                    g_st_w31d_end_cap_mode = 2;
                    g_st_w31d_cap_info_rc = CUDA_SUCCESS;

                    for (int ti = 0; ti < 5; ++ti) {
                        rt_j5->cu.stream = s_cur;
                        g_st_w31d_cap_stuck_stream = targets[ti];
                        if (!rt_streams_cleanup_unjoined(rt_j5, sv_cur)) all5_caught = false;
                    }
                    rt_j5->cu.stream = s_cur;
                    g_st_w31d_cap_stuck_stream = NULL;
                    g_st_w31d_cap_info_status = 0;
                    clean_ok = !rt_streams_cleanup_unjoined(rt_j5, sv_cur);

                    rt_j5->cu.stream = sv_cur;
                    rt_j5->cu.nvfp4_aux_stream = sv_nv;
                    ss5->h2d_stream = sv_h2d;
                    ss5->d2h_stream = sv_d2h;
                    ss5->lanes[0].stream = sv_l0;
                    rt_j5->cu.cuStreamGetCaptureInfo_v2 = sv_get;
                    rt_j5->cu.cuStreamEndCapture = sv_end;
                    ffi_unbind_cuda(rt_j5);
                }
                ffi_unlock();
                st_check(all5_caught && clean_ok,
                         "W31D R6-J5a rt_streams_cleanup_unjoined inspects st->cu.stream, nvfp4_aux_stream, h2d, d2h, lanes[0]");

                /* J5b: Multi-stream rt_streams_rejoin_captured (sid_b + sid_c) restores active_sid == sid_a. */
                snprintf(cmd, sizeof(cmd), "V1 1 STREAM_SET %d", sid_a);
                st_check(st_rpc(st_j5, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK && strncmp(resp, "OK ", 3) == 0,
                         "W31D R6-J5b STREAM_SET sid_a");
                st_check(st_rpc(st_j5, "V1 1 CGRAPH_BEGIN", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                             strncmp(resp, "OK ", 3) == 0,
                         "W31D R6-J5b CGRAPH_BEGIN on sid_a");
                snprintf(cmd, sizeof(cmd), "V1 1 EVENT_RECORD %d %d", ev_f1, sid_a);
                st_check(st_rpc(st_j5, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK, "W31D R6-J5b fork ev_f1");
                snprintf(cmd, sizeof(cmd), "V1 1 STREAM_WAIT_EVENT %d %d", sid_b, ev_f1);
                st_check(st_rpc(st_j5, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK, "W31D R6-J5b wait sid_b");
                snprintf(cmd, sizeof(cmd), "V1 1 STREAM_CAP_SET %d", sid_b);
                st_check(st_rpc(st_j5, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK, "W31D R6-J5b CAP_SET sid_b");
                snprintf(cmd, sizeof(cmd), "V1 1 EVENT_RECORD %d %d", ev_f2, sid_a);
                st_check(st_rpc(st_j5, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK, "W31D R6-J5b fork ev_f2");
                snprintf(cmd, sizeof(cmd), "V1 1 STREAM_WAIT_EVENT %d %d", sid_c, ev_f2);
                st_check(st_rpc(st_j5, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK, "W31D R6-J5b wait sid_c");
                snprintf(cmd, sizeof(cmd), "V1 1 STREAM_CAP_SET %d", sid_c);
                st_check(st_rpc(st_j5, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK, "W31D R6-J5b CAP_SET sid_c");

                bool saw_b = false, saw_c = false, sid_restored = false, stream_restored = false;
                ffi_lock();
                if (rt_j5 && rt_j5->streams_state && ffi_bind_cuda(rt_j5) == RT_FFI_OK) {
                    RtCudaStreamsState *ss5 = (RtCudaStreamsState *)rt_j5->streams_state;
                    g_st_w31d_n_rejoined = 0;
                    g_st_w31d_orig_ev_record = rt_j5->cu.cuEventRecord;
                    rt_j5->cu.cuEventRecord = st_w31d_mock_event_record_rejoin;
                    rt_streams_rejoin_captured(rt_j5);
                    rt_j5->cu.cuEventRecord = g_st_w31d_orig_ev_record;
                    for (int ri = 0; ri < g_st_w31d_n_rejoined; ++ri) {
                        if (g_st_w31d_rejoined_streams[ri] == ss5->streams[sid_b]) saw_b = true;
                        if (g_st_w31d_rejoined_streams[ri] == ss5->streams[sid_c]) saw_c = true;
                    }
                    sid_restored = (ss5->active_sid == sid_a);
                    stream_restored = (rt_j5->cu.stream == ss5->streams[sid_a]);
                    ffi_unbind_cuda(rt_j5);
                }
                ffi_unlock();
                st_check(saw_b && saw_c && sid_restored && stream_restored,
                         "W31D R6-J5b rt_streams_rejoin_captured rejoins 2+ side streams and restores active_sid==cap_origin_sid");
                st_check(alien_ml_ffi_destroy(st_j5) == RT_FFI_OK, "W31D R6-J5a/b destroy clean");
            }

            /* J5c (aux sync guard): rt_cuda_shutdown invokes 0 syncs on aux_stream, nvfp4_aux_stream, and dlpack_pool_ev under capture_stuck. */
            RtFfiState *st_j5c = alien_ml_ffi_create("cuda", 0);
            st_check(st_j5c != NULL, "W31D R6-J5c rt_cuda_shutdown stuck-sync create session");
            if (st_j5c) {
                ffi_lock();
                RtState *rt_j5c = st_w31d_find_rt(st_j5c);
                if (rt_j5c && ffi_bind_cuda(rt_j5c) == RT_FFI_OK) {
                    if (!rt_j5c->cu.aux_stream && rt_j5c->cu.cuStreamCreate) {
                        (void)rt_j5c->cu.cuStreamCreate(&rt_j5c->cu.aux_stream, 1u);
                    }
                    if (!rt_j5c->cu.nvfp4_aux_stream && rt_j5c->cu.cuStreamCreate) {
                        (void)rt_j5c->cu.cuStreamCreate(&rt_j5c->cu.nvfp4_aux_stream, 1u);
                    }
                    if (!rt_j5c->dlpack_pool_ev && rt_j5c->cu.cuEventCreate) {
                        (void)rt_j5c->cu.cuEventCreate(&rt_j5c->dlpack_pool_ev, 2u);
                    }
                    rt_j5c->dlpack_pool_ev_pending = true;
                    rt_j5c->poisoned = false;
                    rt_j5c->cu.is_capturing = false;
                    rt_j5c->cu.capture_stuck = true;
                    g_st_w31d_stream_sync_calls = 0;
                    g_st_w31d_event_sync_calls = 0;
                    g_st_w31d_orig_stream_sync = NULL;
                    g_st_w31d_orig_event_sync = NULL;
                    rt_j5c->cu.cuStreamSynchronize = st_w31d_count_stream_sync;
                    rt_j5c->cu.cuEventSynchronize = st_w31d_count_event_sync;
                    ffi_unbind_cuda(rt_j5c);
                }
                ffi_unlock();
                st_check(alien_ml_ffi_destroy(st_j5c) == RT_FFI_OK &&
                             g_st_w31d_stream_sync_calls == 0 && g_st_w31d_event_sync_calls == 0,
                         "W31D R6-J5c rt_cuda_shutdown invokes 0 syncs on aux_stream, nvfp4_aux_stream, and dlpack_pool_ev under capture_stuck");
            }
        }
    }

    /* --- Part K (R7 seals & mutant killers: clean904, daemon908, AUD_PINNED) --- */
    {
        /* K1a: PLAN_RUN clean 904 on non-default user stream preserves ss->active_sid & clears cap_origin. */
        {
            RtFfiState *st_k1a = alien_ml_ffi_create("cuda", 0);
            st_check(st_k1a != NULL, "W31D R7-K1a PLAN_RUN clean-904 create session");
            if (st_k1a) {
                int sid_k1a = 0;
                st_check(st_rpc(st_k1a, "V1 1 STREAM_CREATE 0", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                             sscanf(resp, "OK %*s %d", &sid_k1a) == 1 && sid_k1a == 1,
                         "W31D R7-K1a STREAM_CREATE 0 -> sid 1");
                snprintf(cmd, sizeof(cmd), "V1 1 STREAM_SET %d", sid_k1a);
                st_check(st_rpc(st_k1a, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                             strncmp(resp, "OK ", 3) == 0,
                         "W31D R7-K1a STREAM_SET 1");
                const float k1a_in[4] = {1.0f, 2.0f, 3.0f, 4.0f};
                uint64_t hk1a = 0;
                st_check(alien_ml_ffi_upload(st_k1a, RT_FFI_F32, k1a_in, 4, &hk1a) == RT_FFI_OK && hk1a > 0,
                         "W31D R7-K1a upload input");
                const char *prev_pcg = getenv("ALIEN_ML_PLAN_CGRAPH");
                char prev_pcg_buf[32] = {0};
                bool had_pcg = (prev_pcg != NULL);
                if (had_pcg) snprintf(prev_pcg_buf, sizeof(prev_pcg_buf), "%s", prev_pcg);
                setenv("ALIEN_ML_PLAN_CGRAPH", "1", 1);
                uint64_t pid_k1a = st_op(
                    st_k1a,
                    "V1 1 PLAN_CREATE_INLINE INPUTS 1;OUTPUTS 1 1;NOPS 2;ALLOC f32 4 ZERO_ONCE;EW_BINARY add p:0 r:0");
                st_check(pid_k1a > 0, "W31D R7-K1a PLAN_CREATE_INLINE");
                RtState *rt_k1a = NULL;
                ffi_lock();
                rt_k1a = st_w31d_find_rt(st_k1a);
                if (rt_k1a) {
                    g_st_w31d_orig_end_cap = rt_k1a->cu.cuStreamEndCapture;
                    g_st_w31d_orig_get_cap = rt_k1a->cu.cuStreamGetCaptureInfo_v2;
                    g_st_w31d_end_cap_mode = 3; /* clean 904: 904 on call 1, real end on retry */
                    g_st_w31d_end_cap_calls = 0;
                    g_st_w31d_cap_info_status = 1;
                    g_st_w31d_cap_stuck_stream = NULL;
                    g_st_w31d_cap_info_rc = CUDA_SUCCESS;
                    rt_k1a->cu.cuStreamEndCapture = st_w31d_mock_end_cap;
                    rt_k1a->cu.cuStreamGetCaptureInfo_v2 = st_w31d_mock_get_cap_info;
                }
                ffi_unlock();
                snprintf(cmd, sizeof(cmd), "V1 1 PLAN_RUN %" PRIu64 " 1 %" PRIu64 " 0", pid_k1a, hk1a);
                int32_t k1a_rc = st_rpc(st_k1a, cmd, resp, sizeof(resp), &rlen);
                if (had_pcg) setenv("ALIEN_ML_PLAN_CGRAPH", prev_pcg_buf, 1);
                else unsetenv("ALIEN_ML_PLAN_CGRAPH");
                bool k1a_state_ok = false;
                ffi_lock();
                if (rt_k1a && rt_k1a->streams_state) {
                    RtCudaStreamsState *ss1a = (RtCudaStreamsState *)rt_k1a->streams_state;
                    rt_k1a->cu.cuStreamEndCapture = g_st_w31d_orig_end_cap;
                    rt_k1a->cu.cuStreamGetCaptureInfo_v2 = g_st_w31d_orig_get_cap;
                    k1a_state_ok = (g_st_w31d_end_cap_calls >= 2) &&
                                   !rt_k1a->poisoned && !rt_k1a->cu.is_capturing && !rt_k1a->cu.capture_stuck &&
                                   (ss1a->active_sid == sid_k1a) &&
                                   (rt_k1a->cu.stream == ss1a->streams[sid_k1a]) &&
                                   (rt_k1a->cu.cap_origin_stream == NULL) &&
                                   (rt_k1a->cu.cap_origin_sid == 0);
                }
                ffi_unlock();
                int got_sid_1a = -1;
                int32_t sg_rc_1a = st_rpc(st_k1a, "V1 1 STREAM_GET", resp, sizeof(resp), &rlen);
                if (sg_rc_1a == RT_FFI_OK) (void)sscanf(resp, "OK %*s %d", &got_sid_1a);
                st_check(k1a_rc == RT_FFI_OK && got_sid_1a == sid_k1a && k1a_state_ok,
                         "W31D R7-K1a PLAN_RUN clean 904 preserves active_sid==1, cu.stream==streams[1], clears cap_origin");
                snprintf(cmd, sizeof(cmd), "V1 1 STREAM_FREE %d", sid_k1a);
                int32_t sf_rc_1a = st_rpc(st_k1a, cmd, resp, sizeof(resp), &rlen);
                bool sf_ok_1a = (sf_rc_1a == RT_FFI_OK && strncmp(resp, "OK ", 3) == 0);
                bool reset_def_1a = false;
                ffi_lock();
                if (rt_k1a && rt_k1a->streams_state) {
                    RtCudaStreamsState *ss1a = (RtCudaStreamsState *)rt_k1a->streams_state;
                    reset_def_1a = (ss1a->active_sid == 0) && (rt_k1a->cu.stream == ss1a->default_stream);
                }
                ffi_unlock();
                int32_t sync_rc_1a = st_rpc(st_k1a, "V1 1 SYNC", resp, sizeof(resp), &rlen);
                st_check(sf_ok_1a && reset_def_1a && sync_rc_1a == RT_FFI_OK && strncmp(resp, "OK ", 3) == 0,
                         "W31D R7-K1a STREAM_FREE 1 resets stream to default_stream and SYNC succeeds with OK");
                st_check(alien_ml_ffi_destroy(st_k1a) == RT_FFI_OK, "W31D R7-K1a destroy clean");
            }
        }

        /* K1b: DLPack alien_ml_dlpack_plan_run_ptrs clean 904 on non-default user stream preserves ss->active_sid. */
        {
            RtFfiState *st_k1b = alien_ml_ffi_create("cuda", 0);
            st_check(st_k1b != NULL, "W31D R7-K1b DLPack clean-904 create session");
            if (st_k1b) {
                int sid_k1b = 0;
                st_check(st_rpc(st_k1b, "V1 1 STREAM_CREATE 0", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                             sscanf(resp, "OK %*s %d", &sid_k1b) == 1 && sid_k1b == 1,
                         "W31D R7-K1b STREAM_CREATE 0 -> sid 1");
                snprintf(cmd, sizeof(cmd), "V1 1 STREAM_SET %d", sid_k1b);
                st_check(st_rpc(st_k1b, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                             strncmp(resp, "OK ", 3) == 0,
                         "W31D R7-K1b STREAM_SET 1");
                uint64_t ha1b = st_op(st_k1b, "V1 1 ALLOC f32 4");
                uint64_t hb1b = st_op(st_k1b, "V1 1 ALLOC f32 4");
                uint64_t ho1b = st_op(st_k1b, "V1 1 ALLOC f32 4");
                uint64_t pid_k1b = st_op(st_k1b, "V1 1 PLAN_CREATE_INLINE INPUTS 2;OUTPUTS 1 0;NOPS 1;EW_BINARY add p:0 p:1");
                CUdeviceptr pa1b = 0, pb1b = 0, po1b = 0;
                CUstream k1b_stream = NULL;
                RtState *rt_k1b = NULL;
                ffi_lock();
                rt_k1b = st_w31d_find_rt(st_k1b);
                if (rt_k1b) {
                    RtSlot *sa = rt_lookup_handle(rt_k1b, ha1b);
                    RtSlot *sb = rt_lookup_handle(rt_k1b, hb1b);
                    RtSlot *so = rt_lookup_handle(rt_k1b, ho1b);
                    if (sa) pa1b = sa->dev_ptr;
                    if (sb) pb1b = sb->dev_ptr;
                    if (so) po1b = so->dev_ptr;
                    k1b_stream = rt_k1b->cu.stream;
                    g_st_w31d_orig_end_cap = rt_k1b->cu.cuStreamEndCapture;
                    g_st_w31d_orig_get_cap = rt_k1b->cu.cuStreamGetCaptureInfo_v2;
                    g_st_w31d_end_cap_mode = 3;
                    g_st_w31d_end_cap_calls = 0;
                    g_st_w31d_cap_info_status = 1;
                    g_st_w31d_cap_stuck_stream = NULL;
                    g_st_w31d_cap_info_rc = CUDA_SUCCESS;
                    rt_k1b->cu.cuStreamEndCapture = st_w31d_mock_end_cap;
                    rt_k1b->cu.cuStreamGetCaptureInfo_v2 = st_w31d_mock_get_cap_info;
                }
                ffi_unlock();
                RtDlPtrArg d_in[2] = {
                    {(uint64_t)pa1b, 4, RT_FFI_F32, 0u},
                    {(uint64_t)pb1b, 4, RT_FFI_F32, 0u},
                };
                RtDlPtrArg d_out[1] = {{(uint64_t)po1b, 4, RT_FFI_F32, 0u}};
                const char *prev_pcg = getenv("ALIEN_ML_PLAN_CGRAPH");
                char prev_pcg_buf[32] = {0};
                bool had_pcg = (prev_pcg != NULL);
                if (had_pcg) snprintf(prev_pcg_buf, sizeof(prev_pcg_buf), "%s", prev_pcg);
                setenv("ALIEN_ML_PLAN_CGRAPH", "1", 1);
                int32_t drc_1b = alien_ml_dlpack_plan_run_ptrs(
                    st_k1b, (int64_t)pid_k1b, (uint64_t)(uintptr_t)k1b_stream, 2, d_in, 1, d_out, 0u);
                if (had_pcg) setenv("ALIEN_ML_PLAN_CGRAPH", prev_pcg_buf, 1);
                else unsetenv("ALIEN_ML_PLAN_CGRAPH");
                bool k1b_state_ok = false;
                ffi_lock();
                if (rt_k1b && rt_k1b->streams_state) {
                    RtCudaStreamsState *ss1b = (RtCudaStreamsState *)rt_k1b->streams_state;
                    rt_k1b->cu.cuStreamEndCapture = g_st_w31d_orig_end_cap;
                    rt_k1b->cu.cuStreamGetCaptureInfo_v2 = g_st_w31d_orig_get_cap;
                    k1b_state_ok = (g_st_w31d_end_cap_calls >= 2) &&
                                   !rt_k1b->poisoned && !rt_k1b->cu.is_capturing && !rt_k1b->cu.capture_stuck &&
                                   (ss1b->active_sid == sid_k1b) &&
                                   (rt_k1b->cu.stream == ss1b->streams[sid_k1b]) &&
                                   (rt_k1b->cu.cap_origin_stream == NULL) &&
                                   (rt_k1b->cu.cap_origin_sid == 0);
                }
                ffi_unlock();
                int got_sid_1b = -1;
                int32_t sg_rc_1b = st_rpc(st_k1b, "V1 1 STREAM_GET", resp, sizeof(resp), &rlen);
                if (sg_rc_1b == RT_FFI_OK) (void)sscanf(resp, "OK %*s %d", &got_sid_1b);
                st_check(pid_k1b > 0 && drc_1b == RT_FFI_OK && got_sid_1b == sid_k1b && k1b_state_ok,
                         "W31D R7-K1b DLPack plan_run_ptrs clean 904 falls back eagerly, preserves active_sid==1 & cu.stream==streams[1]");
                snprintf(cmd, sizeof(cmd), "V1 1 STREAM_FREE %d", sid_k1b);
                int32_t sf_rc_1b = st_rpc(st_k1b, cmd, resp, sizeof(resp), &rlen);
                bool sf_ok_1b = (sf_rc_1b == RT_FFI_OK && strncmp(resp, "OK ", 3) == 0);
                bool reset_def_1b = false;
                ffi_lock();
                if (rt_k1b && rt_k1b->streams_state) {
                    RtCudaStreamsState *ss1b = (RtCudaStreamsState *)rt_k1b->streams_state;
                    reset_def_1b = (ss1b->active_sid == 0) && (rt_k1b->cu.stream == ss1b->default_stream);
                }
                ffi_unlock();
                int32_t sync_rc_1b = st_rpc(st_k1b, "V1 1 SYNC", resp, sizeof(resp), &rlen);
                st_check(sf_ok_1b && reset_def_1b && sync_rc_1b == RT_FFI_OK && strncmp(resp, "OK ", 3) == 0,
                         "W31D R7-K1b STREAM_FREE 1 resets stream to default_stream and SYNC succeeds with OK");
                st_check(alien_ml_ffi_destroy(st_k1b) == RT_FFI_OK, "W31D R7-K1b destroy clean");
            }
        }

        /* K2: Direct rt_cuda_streams_sync_comm AND daemon teardown rt_cleanup_all_ex after stuck 908
         * with h2d_stream/d2h_stream initialized invoke 0 syncs, 0 event syncs, 0 frees, 0 exec destroys. */
        {
            RtState *dst = (RtState *)calloc(1, sizeof(*dst));
            st_check(dst != NULL, "W31D R7-K2 alloc standalone daemon RtState");
            if (dst) {
                dst->dir_fd = -1;
                dst->lock_fd = -1;
                eb[0] = '\0';
                RtCudaInitStatus cu_rc = rt_cuda_init_ex(dst, true, 0, eb, sizeof(eb));
                CUstream h2d_s = NULL, d2h_s = NULL;
                bool copy_ok = (cu_rc == RT_CUDA_INIT_OK) &&
                               rt_streams_ensure_copy(dst, &h2d_s, &d2h_s, NULL, NULL, NULL, NULL) &&
                               h2d_s != NULL && d2h_s != NULL;
                ec[0] = '\0'; eb[0] = '\0';
                bool beg_ok = copy_ok && rt_cgraph_begin(dst, ec, eb, sizeof(eb));
                if (beg_ok && dst->cu.cuStreamEndCapture) {
                    /* Release underlying mock driver CUgraph so teardown leaks 0 host bytes. */
                    CUgraph mg = NULL;
                    (void)dst->cu.cuStreamEndCapture(dst->cu.stream, &mg);
                    if (mg && dst->cu.cuGraphDestroy) (void)dst->cu.cuGraphDestroy(mg);
                }
                int end_rc = 0;
                bool k2_stuck = false;
                int direct_comm_syncs = -1;
                if (beg_ok) {
                    g_st_w31d_orig_end_cap = NULL;
                    g_st_w31d_end_cap_mode = 1; /* 908 WRONG_THREAD stuck */
                    g_st_w31d_end_cap_calls = 0;
                    g_st_w31d_cap_info_status = 1;
                    g_st_w31d_cap_stuck_stream = NULL;
                    g_st_w31d_cap_info_rc = CUDA_SUCCESS;
                    dst->cu.cuStreamEndCapture = st_w31d_mock_end_cap;
                    dst->cu.cuStreamGetCaptureInfo_v2 = st_w31d_mock_get_cap_info;
                    end_rc = rt_cgraph_end(dst, ec, eb, sizeof(eb));
                    k2_stuck = dst->cu.capture_stuck && dst->cu.is_capturing && dst->poisoned;
                    if (!dst->colred_ev && dst->cu.cuEventCreate) {
                        (void)dst->cu.cuEventCreate(&dst->colred_ev, 2u);
                    }
                    dst->colred_ev_pending = true;
                    dst->colred_eager_ws = (CUdeviceptr)0x570C7001ULL;
                    dst->cgraphs[1].exec = (CUgraphExec)(uintptr_t)0x570C7002ULL;
                    g_st_w31d_stream_sync_calls = 0;
                    g_st_w31d_event_sync_calls = 0;
                    g_st_w31d_synth_free_calls = 0;
                    g_st_w31d_exec_destroy_calls = 0;
                    g_st_w31d_orig_stream_sync = NULL;
                    g_st_w31d_orig_event_sync = NULL;
                    dst->cu.cuStreamSynchronize = st_w31d_count_stream_sync;
                    dst->cu.cuEventSynchronize = st_w31d_count_event_sync;
                    dst->cu.cuMemFree_v2 = st_w31d_synth_free;
                    dst->cu.cuGraphExecDestroy = st_w31d_synth_exec_destroy;
                    rt_cuda_streams_sync_comm(dst);
                    direct_comm_syncs = g_st_w31d_stream_sync_calls;
                    g_st_w31d_stream_sync_calls = 0;
                }
                rt_cleanup_all_ex(dst, -1, -1, false);
                free(dst);
                st_check(cu_rc == RT_CUDA_INIT_OK && copy_ok && beg_ok && end_rc == -1 &&
                             k2_stuck && direct_comm_syncs == 0,
                         "W31D R7-K2a direct rt_cuda_streams_sync_comm under stuck 908 invokes 0 cuStreamSynchronize");
                st_check(g_st_w31d_stream_sync_calls == 0 && g_st_w31d_event_sync_calls == 0 &&
                             g_st_w31d_synth_free_calls == 0 && g_st_w31d_exec_destroy_calls == 0,
                         "W31D R7-K2b daemon rt_cleanup_all_ex after stuck 908 invokes 0 stream_sync, 0 event_sync, 0 free, 0 exec_destroy");
            }
        }

        /* K3: ffi_pinned_cleanup_session under stuck 908 invokes 0 cuMemFreeHost and leaves 0 table leaks. */
        {
            RtFfiState *st_k3 = alien_ml_ffi_create("cuda", 0);
            st_check(st_k3 != NULL, "W31D R7-K3 pinned stuck-908 create session");
            if (st_k3) {
                void *pinned = NULL;
                int32_t pa_rc = alien_ml_ffi_pinned_alloc(st_k3, 4096u, &pinned);
                st_check(pa_rc == RT_FFI_OK && pinned != NULL, "W31D R7-K3 alien_ml_ffi_pinned_alloc(4096)");
                st_check(st_rpc(st_k3, "V1 1 CGRAPH_BEGIN", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                             strncmp(resp, "OK ", 3) == 0,
                         "W31D R7-K3 CGRAPH_BEGIN");
                RtState *rt_k3 = NULL;
                ffi_lock();
                rt_k3 = st_w31d_find_rt(st_k3);
                if (rt_k3 && ffi_bind_cuda(rt_k3) == RT_FFI_OK) {
                    if (rt_k3->cu.cuStreamEndCapture) {
                        CUgraph mg = NULL;
                        (void)rt_k3->cu.cuStreamEndCapture(rt_k3->cu.stream, &mg);
                        if (mg && rt_k3->cu.cuGraphDestroy) (void)rt_k3->cu.cuGraphDestroy(mg);
                    }
                    g_st_w31d_orig_end_cap = NULL;
                    g_st_w31d_end_cap_mode = 1; /* 908 WRONG_THREAD stuck */
                    g_st_w31d_end_cap_calls = 0;
                    g_st_w31d_cap_info_status = 1;
                    g_st_w31d_cap_stuck_stream = NULL;
                    g_st_w31d_cap_info_rc = CUDA_SUCCESS;
                    rt_k3->cu.cuStreamEndCapture = st_w31d_mock_end_cap;
                    rt_k3->cu.cuStreamGetCaptureInfo_v2 = st_w31d_mock_get_cap_info;
                    ffi_unbind_cuda(rt_k3);
                }
                ffi_unlock();
                int32_t ce_rc = st_rpc(st_k3, "V1 1 CGRAPH_END", resp, sizeof(resp), &rlen);
                st_check(ce_rc == RT_FFI_OK && strstr(resp, "ERR_SESSION_POISONED") != NULL,
                         "W31D R7-K3 CGRAPH_END stuck 908 poisons session");
                char log_path[] = "/tmp/alien_ml_w31d_k3_XXXXXX";
                int log_fd = mkstemp(log_path);
                st_check(log_fd >= 0, "W31D R7-K3 mkstemp mock log");
                if (log_fd >= 0) close(log_fd);
                const char *prev_log = getenv("ALIEN_ML_MOCK_CUDA_LOG");
                char prev_log_buf[256] = {0};
                bool had_log = (prev_log != NULL);
                if (had_log) snprintf(prev_log_buf, sizeof(prev_log_buf), "%s", prev_log);
                if (log_fd >= 0) setenv("ALIEN_ML_MOCK_CUDA_LOG", log_path, 1);
                size_t before_k3 = rt_cublas_stuck_handle_count();
                int32_t d_rc = alien_ml_ffi_destroy(st_k3);
                size_t after_k3 = rt_cublas_stuck_handle_count();
                if (had_log) setenv("ALIEN_ML_MOCK_CUDA_LOG", prev_log_buf, 1);
                else unsetenv("ALIEN_ML_MOCK_CUDA_LOG");
                int free_host_lines = 0;
                if (log_fd >= 0) {
                    FILE *lf = fopen(log_path, "r");
                    if (lf) {
                        char lbuf[256];
                        while (fgets(lbuf, sizeof(lbuf), lf)) {
                            if (strstr(lbuf, "cuMemFreeHost") != NULL) free_host_lines++;
                        }
                        fclose(lf);
                    }
                    unlink(log_path);
                }
                bool pinned_table_clean = false;
                ffi_lock();
                pinned_table_clean = (g_ffi_pinned_len == 0 && g_ffi_pinned == NULL);
                ffi_unlock();
                bool found_k3 = false;
                for (size_t idx = before_k3; idx < after_k3; ++idx) {
                    if (rt_cublas_stuck_handle_at(idx) == pinned) {
                        found_k3 = true;
                        break;
                    }
                }
                st_check(d_rc == RT_FFI_OK && free_host_lines == 0 && pinned_table_clean &&
                             after_k3 > before_k3 && found_k3,
                         "W31D R7-K3 alien_ml_ffi_destroy under stuck 908 invokes 0 cuMemFreeHost, clears pinned table, and defers pinned buffer");
            }
        }

        /* K4 (shutdown sync no-op): Direct rt_cgraph_shutdown_all_prepare sync no-op installation pin
         * AND alien_ml_ffi_destroy aux_forked guard under capture_stuck (0 rt_cu_aux_force_join calls). */
        {
            RtFfiState *st_k4 = alien_ml_ffi_create("cuda", 0);
            st_check(st_k4 != NULL, "W31D R7-K4 shutdown_all_prepare sync no-op & aux_forked guard create session");
            if (st_k4) {
                CUresult sr_k4 = (CUresult)1, er_k4 = (CUresult)1;
                int s_syncs_k4 = -1, e_syncs_k4 = -1;
                ffi_lock();
                RtState *rt_k4 = st_w31d_find_rt(st_k4);
                if (rt_k4 && ffi_bind_cuda(rt_k4) == RT_FFI_OK) {
                    CUevent ev_k4 = NULL;
                    if (rt_k4->cu.cuEventCreate) (void)rt_k4->cu.cuEventCreate(&ev_k4, 2u);
                    if (!rt_k4->cu.aux_stream && rt_k4->cu.cuStreamCreate) {
                        (void)rt_k4->cu.cuStreamCreate(&rt_k4->cu.aux_stream, 1u);
                    }
                    if (!rt_k4->cu.aux_ev_join && rt_k4->cu.cuEventCreate) {
                        (void)rt_k4->cu.cuEventCreate(&rt_k4->cu.aux_ev_join, 2u);
                    }
                    rt_k4->cu.aux_saved_stream = rt_k4->cu.stream;
                    rt_k4->cu.aux_forked = true;
                    rt_k4->cu.is_capturing = false;
                    rt_k4->cu.capture_stuck = true;
                    g_st_w31d_stream_sync_calls = 0;
                    g_st_w31d_event_sync_calls = 0;
                    g_st_w31d_orig_stream_sync = NULL;
                    g_st_w31d_orig_event_sync = NULL;
                    g_st_w31d_n_rejoined = 0;
                    g_st_w31d_orig_ev_record = NULL;
                    rt_k4->cu.cuStreamSynchronize = st_w31d_count_stream_sync;
                    rt_k4->cu.cuEventSynchronize = st_w31d_count_event_sync;
                    rt_k4->cu.cuEventRecord = st_w31d_mock_event_record_rejoin;

                    rt_cgraph_shutdown_all_prepare(rt_k4);
                    sr_k4 = rt_k4->cu.cuStreamSynchronize(rt_k4->cu.stream);
                    er_k4 = rt_k4->cu.cuEventSynchronize(ev_k4);
                    s_syncs_k4 = g_st_w31d_stream_sync_calls;
                    e_syncs_k4 = g_st_w31d_event_sync_calls;
                    if (ev_k4 && rt_k4->cu.cuEventDestroy_v2) (void)rt_k4->cu.cuEventDestroy_v2(ev_k4);
                    ffi_unbind_cuda(rt_k4);
                }
                ffi_unlock();
                st_check(sr_k4 == CUDA_SUCCESS && er_k4 == CUDA_SUCCESS &&
                             s_syncs_k4 == 0 && e_syncs_k4 == 0,
                         "W31D R7-K4a rt_cgraph_shutdown_all_prepare installs cuStreamSynchronize & cuEventSynchronize no-ops");
                st_check(alien_ml_ffi_destroy(st_k4) == RT_FFI_OK && g_st_w31d_n_rejoined == 0,
                         "W31D R7-K4b alien_ml_ffi_destroy skips rt_cu_aux_force_join when aux_forked && capture_stuck");
            }
        }

        /* --- Part L (W31D R8: stuck-capture rollback, peer abort & STREAM_FREE hook pins) --- */

        /* L1a (layer capture rollback): rt_llama3_capture stuck 908 + immediate rt_llama3_close rollback BEFORE
         * rt_cgraph_shutdown_all_prepare must perform 0 cuStreamSynchronize, 0 cuMemFree_v2,
         * and 0 cuGraphExecDestroy calls while freeing host state cleanly. */
        {
            RtFfiState *st_l1a = alien_ml_ffi_create("cuda", 0);
            st_check(st_l1a != NULL, "W31D R8-L1a rt_llama3_capture stuck rollback create session");
            if (st_l1a) {
                bool cap_ok = true, pois = false, is_cap = false, stuck = false, model_cleared = false;
                int syncs = -1, frees = -1, exec_destroys = -1;
                ec[0] = '\0'; eb[0] = '\0';
                ffi_lock();
                RtState *rt_l1a = st_w31d_find_rt(st_l1a);
                if (rt_l1a && ffi_bind_cuda(rt_l1a) == RT_FFI_OK) {
                    RtLlama3Model *m = (RtLlama3Model *)calloc(1, sizeof(*m));
                    CUstream ov_s = NULL;
                    if (m && rt_l1a->cu.cuStreamCreate &&
                        rt_l1a->cu.cuStreamCreate(&ov_s, 1u) == CUDA_SUCCESS && ov_s) {
                        m->world = 1;
                        m->batch = 1;
                        m->shape.layers = 1;
                        m->shape.heads = 1;
                        m->shape.kv = 1;
                        m->shape.dh = 1;
                        m->shape.dim = 9000; /* > 8192: rt_llama3_norm fails cleanly before any kernel launch */
                        m->shape.vocab = 1;
                        m->layer[0].norm[0] = (CUdeviceptr)0x570C1000ULL;
                        m->x = (CUdeviceptr)0x570C2000ULL;
                        m->layer[0].compute[0] = (CUgraphExec)(uintptr_t)0x570C3000ULL;
                        m->control = (CUgraphExec)(uintptr_t)0x570C4000ULL;
                        m->ov_stream = ov_s;
                        rt_l1a->llama3_model = m;

                        g_st_w31d_orig_end_cap = rt_l1a->cu.cuStreamEndCapture;
                        g_st_w31d_end_cap_mode = 1; /* 908 WRONG_THREAD stuck */
                        g_st_w31d_end_cap_calls = 0;
                        g_st_w31d_cap_info_rc = CUDA_SUCCESS;
                        g_st_w31d_cap_info_status = 1;
                        g_st_w31d_cap_stuck_stream = NULL;
                        g_st_w31d_orig_stream_sync = NULL;
                        g_st_w31d_stream_sync_calls = 0;
                        g_st_w31d_synth_free_calls = 0;
                        g_st_w31d_exec_destroy_calls = 0;
                        rt_l1a->cu.cuStreamEndCapture = st_w31d_mock_end_cap;
                        rt_l1a->cu.cuStreamGetCaptureInfo_v2 = st_w31d_mock_get_cap_info;
                        rt_l1a->cu.cuStreamSynchronize = st_w31d_count_stream_sync;
                        rt_l1a->cu.cuMemFree_v2 = st_w31d_synth_free;
                        rt_l1a->cu.cuGraphExecDestroy = st_w31d_synth_exec_destroy;

                        RtLlama3Call l3c = { rt_l1a, ec, eb, sizeof(eb) };
                        cap_ok = rt_llama3_capture(l3c, m, 0, L3_ATTN);
                        pois = rt_l1a->poisoned;
                        is_cap = rt_l1a->cu.is_capturing;
                        stuck = rt_l1a->cu.capture_stuck;

                        /* Immediate LLAMA3_INIT-style rollback BEFORE rt_cgraph_shutdown_all_prepare. */
                        rt_llama3_close(rt_l1a);
                        model_cleared = (rt_l1a->llama3_model == NULL);
                        syncs = g_st_w31d_stream_sync_calls;
                        frees = g_st_w31d_synth_free_calls;
                        exec_destroys = g_st_w31d_exec_destroy_calls;
                        if (g_st_w31d_orig_end_cap) {
                            CUgraph mg = NULL;
                            (void)g_st_w31d_orig_end_cap(rt_l1a->cu.stream, &mg);
                            if (mg && rt_l1a->cu.cuGraphDestroy) (void)rt_l1a->cu.cuGraphDestroy(mg);
                        }
                    } else {
                        if (ov_s && rt_l1a->cu.cuStreamDestroy_v2) (void)rt_l1a->cu.cuStreamDestroy_v2(ov_s);
                        free(m);
                    }
                    ffi_unbind_cuda(rt_l1a);
                }
                ffi_unlock();
                st_check(!cap_ok && strcmp(ec, "ERR_SESSION_POISONED") == 0 &&
                             pois && is_cap && stuck && model_cleared &&
                             syncs == 0 && frees == 0 && exec_destroys == 0,
                         "W31D R8-L1a rt_llama3_capture stuck 908 + immediate rt_llama3_close: 0 syncs, 0 frees, 0 exec destroys");
                st_check(alien_ml_ffi_destroy(st_l1a) == RT_FFI_OK,
                         "W31D R8-L1a destroy clean");
            }
        }

        /* L1b (control capture rollback): rt_llama3_capture_control stuck 908 + immediate rt_llama3_close rollback
         * (including live logits_handle slot cleanup) performs 0 syncs, 0 frees, 0 exec destroys. */
        {
            RtFfiState *st_l1b = alien_ml_ffi_create("cuda", 0);
            st_check(st_l1b != NULL, "W31D R8-L1b rt_llama3_capture_control stuck rollback create session");
            if (st_l1b) {
                float one_f = 1.0f;
                uint64_t logits_h = 0;
                st_check(alien_ml_ffi_upload_f32(st_l1b, &one_f, 1, &logits_h) == RT_FFI_OK && logits_h != 0,
                         "W31D R8-L1b upload logits slot");
                bool cap_ok = true, pois = false, is_cap = false, stuck = false, model_cleared = false;
                int syncs = -1, frees = -1, exec_destroys = -1;
                ec[0] = '\0'; eb[0] = '\0';
                ffi_lock();
                RtState *rt_l1b = st_w31d_find_rt(st_l1b);
                if (rt_l1b && ffi_bind_cuda(rt_l1b) == RT_FFI_OK) {
                    RtSlot *lslot = rt_lookup_handle(rt_l1b, logits_h);
                    if (lslot && lslot->dev_ptr &&
                        g_st_w31d_n_withheld < (int)(sizeof(g_st_w31d_withheld) / sizeof(g_st_w31d_withheld[0]))) {
                        g_st_w31d_withheld[g_st_w31d_n_withheld++] = lslot->dev_ptr;
                    }
                    RtLlama3Model *m = (RtLlama3Model *)calloc(1, sizeof(*m));
                    CUstream ov_s = NULL;
                    if (m && lslot && rt_l1b->cu.cuStreamCreate &&
                        rt_l1b->cu.cuStreamCreate(&ov_s, 1u) == CUDA_SUCCESS && ov_s) {
                        m->world = 1;
                        m->batch = 0; /* rt_llama3_embed rejects grid=0 cleanly before any kernel launch */
                        m->shape.layers = 1;
                        m->shape.heads = 1;
                        m->shape.kv = 1;
                        m->shape.dh = 1;
                        m->shape.dim = 0;
                        m->shape.vocab = 1;
                        m->logits_handle = logits_h;
                        m->layer[0].norm[0] = (CUdeviceptr)0x570C5000ULL;
                        m->x = (CUdeviceptr)0x570C6000ULL;
                        m->layer[0].compute[0] = (CUgraphExec)(uintptr_t)0x570C7000ULL;
                        m->control = (CUgraphExec)(uintptr_t)0x570C8000ULL;
                        m->ov_stream = ov_s;
                        rt_l1b->llama3_model = m;

                        g_st_w31d_orig_end_cap = rt_l1b->cu.cuStreamEndCapture;
                        g_st_w31d_end_cap_mode = 1; /* 908 WRONG_THREAD stuck */
                        g_st_w31d_end_cap_calls = 0;
                        g_st_w31d_cap_info_rc = CUDA_SUCCESS;
                        g_st_w31d_cap_info_status = 1;
                        g_st_w31d_cap_stuck_stream = NULL;
                        g_st_w31d_orig_stream_sync = NULL;
                        g_st_w31d_stream_sync_calls = 0;
                        g_st_w31d_synth_free_calls = 0;
                        g_st_w31d_exec_destroy_calls = 0;
                        rt_l1b->cu.cuStreamEndCapture = st_w31d_mock_end_cap;
                        rt_l1b->cu.cuStreamGetCaptureInfo_v2 = st_w31d_mock_get_cap_info;
                        rt_l1b->cu.cuStreamSynchronize = st_w31d_count_stream_sync;
                        rt_l1b->cu.cuMemFree_v2 = st_w31d_synth_free;
                        rt_l1b->cu.cuGraphExecDestroy = st_w31d_synth_exec_destroy;

                        RtLlama3Call l3c = { rt_l1b, ec, eb, sizeof(eb) };
                        cap_ok = rt_llama3_capture_control(l3c, m);
                        pois = rt_l1b->poisoned;
                        is_cap = rt_l1b->cu.is_capturing;
                        stuck = rt_l1b->cu.capture_stuck;

                        /* Immediate LLAMA3_INIT-style rollback BEFORE rt_cgraph_shutdown_all_prepare. */
                        rt_llama3_close(rt_l1b);
                        model_cleared = (rt_l1b->llama3_model == NULL);
                        syncs = g_st_w31d_stream_sync_calls;
                        frees = g_st_w31d_synth_free_calls;
                        exec_destroys = g_st_w31d_exec_destroy_calls;
                        if (g_st_w31d_orig_end_cap) {
                            CUgraph mg = NULL;
                            (void)g_st_w31d_orig_end_cap(rt_l1b->cu.stream, &mg);
                            if (mg && rt_l1b->cu.cuGraphDestroy) (void)rt_l1b->cu.cuGraphDestroy(mg);
                        }
                    } else {
                        if (ov_s && rt_l1b->cu.cuStreamDestroy_v2) (void)rt_l1b->cu.cuStreamDestroy_v2(ov_s);
                        free(m);
                    }
                    ffi_unbind_cuda(rt_l1b);
                }
                ffi_unlock();
                st_check(!cap_ok && strcmp(ec, "ERR_SESSION_POISONED") == 0 &&
                             pois && is_cap && stuck && model_cleared &&
                             syncs == 0 && frees == 0 && exec_destroys == 0,
                         "W31D R8-L1b rt_llama3_capture_control stuck 908 + immediate rt_llama3_close: 0 syncs, 0 frees, 0 exec destroys");
                st_check(alien_ml_ffi_destroy(st_l1b) == RT_FFI_OK,
                         "W31D R8-L1b destroy clean");
            }
        }

        /* L2 (distributed peer abort): Stuck 2-rank declared distributed CGRAPH_END and rt_cgraph_abort_capture
         * immediately abort the NCCL communicator via host-only ncclCommAbort (0 allgather, 0 syncs,
         * 0 frees, g_dg_pending.on == false, pg->aborted == true, pg->nccl_comm == NULL). */
        for (int l2_mode = 0; l2_mode < 2; ++l2_mode) {
            RtFfiState *st_l2 = alien_ml_ffi_create("cuda", 0);
            st_check(st_l2 != NULL, l2_mode == 0 ? "W31D R8-L2a stuck dist CGRAPH_END create session"
                                                 : "W31D R8-L2b stuck dist rt_cgraph_abort_capture create session");
            if (st_l2) {
                bool beg_ok = false, failed_ok = false, pois = false, stuck = false;
                bool pend_on = true, pg_aborted = false, comm_null = false;
                int ag_calls = -1, abort_calls = -1, syncs = -1, frees = -1;
                ec[0] = '\0'; eb[0] = '\0';
                ffi_lock();
                RtState *rt_l2 = st_w31d_find_rt(st_l2);
                if (rt_l2 && ffi_bind_cuda(rt_l2) == RT_FFI_OK) {
                    const void *sv_owner = g_rt_reg_owner;
                    RtDistGroup sv_pg = g_dist_groups[0];
                    RtDistGraphPending sv_pend = g_dg_pending;
                    RtNcclApi sv_nccl = g_nccl;
                    RtNcclP2pApi sv_p2p = g_nccl_p2p;

                    g_rt_reg_owner = rt_l2;
                    memset(&g_dist_groups[0], 0, sizeof(g_dist_groups[0]));
                    g_dist_groups[0].active = true;
                    g_dist_groups[0].is_nccl = true;
                    g_dist_groups[0].owner = rt_l2;
                    g_dist_groups[0].world_size = 2;
                    g_dist_groups[0].rank = 0;
                    g_dist_groups[0].send_fd = -1;
                    g_dist_groups[0].recv_fd = -1;
                    g_dist_groups[0].nccl_comm = (ncclComm_t)(uintptr_t)0x1;
                    g_dist_groups[0].graph_seq = 77;
                    g_nccl.loaded = true;
                    g_nccl.ncclAllGather = st_w31d_mock_nccl_allgather;
                    g_nccl.ncclCommAbort = st_w31d_mock_nccl_abort;
                    g_nccl_p2p.tried = true;
                    g_nccl_p2p.cu_tried = true;
                    g_nccl_p2p.cu_dl_handle = rt_l2->cu.dl_handle;
                    g_nccl_p2p.ncclCommAbort = st_w31d_mock_nccl_abort;
                    g_nccl_p2p.cuStreamQuery = NULL;

                    beg_ok = rt_cgraph_begin_decl(rt_l2, 0, ec, eb, sizeof(eb));
                    if (beg_ok) {
                        g_st_w31d_orig_end_cap = rt_l2->cu.cuStreamEndCapture;
                        g_st_w31d_end_cap_mode = 1; /* 908 WRONG_THREAD stuck */
                        g_st_w31d_end_cap_calls = 0;
                        g_st_w31d_cap_info_rc = CUDA_SUCCESS;
                        g_st_w31d_cap_info_status = 1;
                        g_st_w31d_cap_stuck_stream = NULL;
                        g_st_w31d_orig_stream_sync = NULL;
                        g_st_w31d_stream_sync_calls = 0;
                        g_st_w31d_synth_free_calls = 0;
                        g_st_w31d_nccl_ag_calls = 0;
                        g_st_w31d_nccl_abort_calls = 0;
                        rt_l2->cu.cuStreamEndCapture = st_w31d_mock_end_cap;
                        rt_l2->cu.cuStreamGetCaptureInfo_v2 = st_w31d_mock_get_cap_info;
                        rt_l2->cu.cuStreamSynchronize = st_w31d_count_stream_sync;
                        rt_l2->cu.cuMemFree_v2 = st_w31d_synth_free;

                        if (l2_mode == 0) {
                            int end_rc = rt_cgraph_end(rt_l2, ec, eb, sizeof(eb));
                            failed_ok = (end_rc < 0 && strcmp(ec, "ERR_SESSION_POISONED") == 0);
                        } else {
                            bool ab_rc = rt_cgraph_abort_capture(rt_l2);
                            failed_ok = (!ab_rc);
                        }
                        pois = rt_l2->poisoned;
                        stuck = rt_l2->cu.capture_stuck;
                        pend_on = g_dg_pending.on;
                        pg_aborted = g_dist_groups[0].aborted;
                        comm_null = (g_dist_groups[0].nccl_comm == NULL);
                        ag_calls = g_st_w31d_nccl_ag_calls;
                        abort_calls = g_st_w31d_nccl_abort_calls;
                        syncs = g_st_w31d_stream_sync_calls;
                        frees = g_st_w31d_synth_free_calls;
                        if (g_st_w31d_orig_end_cap) {
                            CUgraph mg = NULL;
                            (void)g_st_w31d_orig_end_cap(rt_l2->cu.stream, &mg);
                            if (mg && rt_l2->cu.cuGraphDestroy) (void)rt_l2->cu.cuGraphDestroy(mg);
                        }
                    }

                    g_nccl_p2p = sv_p2p;
                    g_nccl = sv_nccl;
                    g_dg_pending = sv_pend;
                    g_dist_groups[0] = sv_pg;
                    g_rt_reg_owner = sv_owner;
                    ffi_unbind_cuda(rt_l2);
                }
                ffi_unlock();
                st_check(beg_ok && failed_ok && pois && stuck && !pend_on &&
                             ag_calls == 0 && abort_calls == 1 && pg_aborted && comm_null &&
                             syncs == 0 && frees == 0,
                         l2_mode == 0
                             ? "W31D R8-L2a stuck 2-rank declared CGRAPH_END aborts comm (ag==0, abort==1, pending==0, syncs==0, frees==0)"
                             : "W31D R8-L2b stuck 2-rank declared rt_cgraph_abort_capture aborts comm (ag==0, abort==1, pending==0, syncs==0, frees==0)");
                st_check(alien_ml_ffi_destroy(st_l2) == RT_FFI_OK,
                         l2_mode == 0 ? "W31D R8-L2a destroy clean" : "W31D R8-L2b destroy clean");
            }
        }

        /* L3 (STREAM_FREE ordering): STREAM_FREE runs PA and KVQ on_stream_free hooks BEFORE cuStreamDestroy_v2
         * frees the CUstream object (verified directly inside cuStreamDestroy_v2 hook: n_sws == 0). */
        {
            RtFfiState *st_l3 = alien_ml_ffi_create("cuda", 0);
            st_check(st_l3 != NULL, "W31D R8-L3 STREAM_FREE ordering create session");
            if (st_l3) {
                int sid_l3 = 0;
                st_check(st_rpc(st_l3, "V1 1 STREAM_CREATE 0", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                             sscanf(resp, "OK %*s %d", &sid_l3) == 1 && sid_l3 > 0,
                         "W31D R8-L3 STREAM_CREATE");
                snprintf(cmd, sizeof(cmd), "V1 1 STREAM_SET %d", sid_l3);
                st_check(st_rpc(st_l3, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                             strncmp(resp, "OK ", 3) == 0,
                         "W31D R8-L3 STREAM_SET");
                bool ws_ok = false;
                ffi_lock();
                RtState *rt_l3 = st_w31d_find_rt(st_l3);
                if (rt_l3 && ffi_bind_cuda(rt_l3) == RT_FFI_OK) {
                    RtPagedAttnState *pa_l3 = rt_pa_ensure(rt_l3, ec, eb, sizeof(eb));
                    RtKvQuantState *kv_l3 = rt_kvq_ensure(rt_l3, ec, eb, sizeof(eb));
                    CUdeviceptr p_pa = pa_l3 ? rt_pa_ensure_ws(rt_l3, pa_l3, 65536u, ec, eb, sizeof(eb)) : 0;
                    CUdeviceptr p_kv = kv_l3 ? rt_kvq_ensure_ws(rt_l3, kv_l3, 65536u, ec, eb, sizeof(eb)) : 0;
                    ws_ok = (pa_l3 && kv_l3 && p_pa != 0 && p_kv != 0 &&
                             pa_l3->n_sws == 1 && kv_l3->n_sws == 1);
                    if (ws_ok) {
                        g_st_w31d_orig_stream_destroy = rt_l3->cu.cuStreamDestroy_v2;
                        g_st_w31d_destroy_check_pa = pa_l3;
                        g_st_w31d_destroy_check_kv = kv_l3;
                        g_st_w31d_destroy_calls = 0;
                        g_st_w31d_destroy_pa_nsws = -1;
                        g_st_w31d_destroy_kv_nsws = -1;
                        rt_l3->cu.cuStreamDestroy_v2 = st_w31d_check_stream_destroy;
                    }
                    ffi_unbind_cuda(rt_l3);
                }
                ffi_unlock();
                snprintf(cmd, sizeof(cmd), "V1 1 STREAM_FREE %d", sid_l3);
                bool sf_ok = (ws_ok &&
                              st_rpc(st_l3, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                              strncmp(resp, "OK ", 3) == 0);
                ffi_lock();
                if (rt_l3 && g_st_w31d_orig_stream_destroy) {
                    rt_l3->cu.cuStreamDestroy_v2 = g_st_w31d_orig_stream_destroy;
                }
                g_st_w31d_destroy_check_pa = NULL;
                g_st_w31d_destroy_check_kv = NULL;
                ffi_unlock();
                st_check(sf_ok && g_st_w31d_destroy_calls == 1 &&
                             g_st_w31d_destroy_pa_nsws == 0 && g_st_w31d_destroy_kv_nsws == 0,
                         "W31D R8-L3 STREAM_FREE cleans PA & KVQ workspaces BEFORE cuStreamDestroy_v2");
                st_check(alien_ml_ffi_destroy(st_l3) == RT_FFI_OK,
                         "W31D R8-L3 destroy clean");
            }
        }

        /* --- Part M (W31D R9: LLAMA3_INIT short-circuit, deferred cuBLAS owner, O(1) kernel HT, dist-graph pins) --- */

        /* M1a (control capture agree): LLAMA3_INIT control-capture stuck 908 -> rt_llama3_agree short-circuit
         * submits 0 CUDA staging ops, 0 NCCL all-gathers, aborts comm (ncclCommAbort == 1,
         * pg->aborted == true, pg->nccl_comm == NULL, g_dg_pending.on == false), and rolls back
         * via rt_llama3_close with 0 syncs, 0 device frees, 0 graph-exec destroys. */
        {
            RtFfiState *st_m1a = alien_ml_ffi_create("cuda", 0);
            st_check(st_m1a != NULL, "W31D R9-M1a control-capture stuck agree create session");
            if (st_m1a) {
                float one_f = 1.0f;
                uint64_t logits_h = 0;
                st_check(alien_ml_ffi_upload_f32(st_m1a, &one_f, 1, &logits_h) == RT_FFI_OK && logits_h != 0,
                         "W31D R9-M1a upload logits slot");
                bool fx_on = false, cap_ok = true, agree_ok = true, step = true;
                bool pois = false, is_cap = false, stuck = false, model_cleared = false;
                bool pend_on = true, pg_aborted = false, comm_null = false;
                int staging = -1, ag_calls = -1, abort_calls = -1;
                int syncs = -1, frees = -1, exec_destroys = -1;
                ec[0] = '\0'; eb[0] = '\0';
                ffi_lock();
                RtState *rt_m1a = st_w31d_find_rt(st_m1a);
                if (rt_m1a && ffi_bind_cuda(rt_m1a) == RT_FFI_OK) {
                    const void *sv_owner = g_rt_reg_owner;
                    RtDistGroup sv_pg = g_dist_groups[0];
                    RtDistGraphPending sv_pend = g_dg_pending;
                    RtNcclApi sv_nccl = g_nccl;
                    RtNcclP2pApi sv_p2p = g_nccl_p2p;
                    RtFxState sv_fx = g_fx;
                    bool sv_is_mock = rt_m1a->cu.is_mock;

                    RtSlot *lslot = rt_lookup_handle(rt_m1a, logits_h);
                    if (lslot && lslot->dev_ptr &&
                        g_st_w31d_n_withheld < (int)(sizeof(g_st_w31d_withheld) / sizeof(g_st_w31d_withheld[0]))) {
                        g_st_w31d_withheld[g_st_w31d_n_withheld++] = lslot->dev_ptr;
                    }
                    RtLlama3Model *m = (RtLlama3Model *)calloc(1, sizeof(*m));
                    CUstream ov_s = NULL;
                    if (m && lslot && rt_m1a->cu.cuStreamCreate &&
                        rt_m1a->cu.cuStreamCreate(&ov_s, 1u) == CUDA_SUCCESS && ov_s) {
                        g_rt_reg_owner = rt_m1a;
                        memset(&g_dist_groups[0], 0, sizeof(g_dist_groups[0]));
                        g_dist_groups[0].active = true;
                        g_dist_groups[0].is_nccl = true;
                        g_dist_groups[0].pg_id = 0;
                        g_dist_groups[0].owner = rt_m1a;
                        g_dist_groups[0].world_size = 2;
                        g_dist_groups[0].rank = 0;
                        g_dist_groups[0].send_fd = -1;
                        g_dist_groups[0].recv_fd = -1;
                        g_dist_groups[0].nccl_comm = (ncclComm_t)(uintptr_t)0x1;
                        g_dg_pending.on = true;
                        g_dg_pending.pg = 0;
                        g_dg_pending.gen = g_dist_close_gen[0];
                        g_nccl.loaded = true;
                        g_nccl.ncclAllGather = st_w31d_mock_nccl_allgather;
                        g_nccl.ncclCommAbort = st_w31d_mock_nccl_abort;
                        g_nccl_p2p.tried = true;
                        g_nccl_p2p.cu_tried = true;
                        g_nccl_p2p.cu_dl_handle = rt_m1a->cu.dl_handle;
                        g_nccl_p2p.ncclCommAbort = st_w31d_mock_nccl_abort;
                        g_nccl_p2p.cuStreamQuery = NULL;
                        rt_m1a->cu.is_mock = false;
                        g_fx.enabled = 1;
                        fx_on = rt_fx_enabled(rt_m1a);

                        m->pg_id = 0;
                        m->world = 2;
                        m->batch = 0;
                        m->shape.layers = 1;
                        m->shape.heads = 1;
                        m->shape.kv = 1;
                        m->shape.dh = 1;
                        m->shape.dim = 0;
                        m->shape.vocab = 2;
                        m->logits_handle = logits_h;
                        m->layer[0].norm[0] = (CUdeviceptr)0x570CB000ULL;
                        m->x = (CUdeviceptr)0x570CB100ULL;
                        m->layer[0].compute[0] = (CUgraphExec)(uintptr_t)0x570CB200ULL;
                        m->control = (CUgraphExec)(uintptr_t)0x570CB300ULL;
                        m->ov_stream = ov_s;
                        rt_m1a->llama3_model = m;

                        g_st_w31d_orig_end_cap = rt_m1a->cu.cuStreamEndCapture;
                        g_st_w31d_end_cap_mode = 1; /* 908 WRONG_THREAD stuck */
                        g_st_w31d_end_cap_calls = 0;
                        g_st_w31d_cap_info_rc = CUDA_SUCCESS;
                        g_st_w31d_cap_info_status = 1;
                        g_st_w31d_cap_stuck_stream = NULL;
                        g_st_w31d_orig_stream_sync = NULL;
                        g_st_w31d_stream_sync_calls = 0;
                        g_st_w31d_synth_free_calls = 0;
                        g_st_w31d_exec_destroy_calls = 0;
                        g_st_w31d_staging_calls = 0;
                        g_st_w31d_nccl_ag_calls = 0;
                        g_st_w31d_nccl_abort_calls = 0;
                        rt_m1a->cu.cuStreamEndCapture = st_w31d_mock_end_cap;
                        rt_m1a->cu.cuStreamGetCaptureInfo_v2 = st_w31d_mock_get_cap_info;
                        rt_m1a->cu.cuMemcpyHtoDAsync_v2 = st_w31d_count_htod_async;
                        rt_m1a->cu.cuMemcpyHtoD_v2 = st_w31d_count_htod;
                        rt_m1a->cu.cuStreamSynchronize = st_w31d_count_stream_sync;
                        rt_m1a->cu.cuMemFree_v2 = st_w31d_synth_free;
                        rt_m1a->cu.cuGraphExecDestroy = st_w31d_synth_exec_destroy;

                        RtLlama3Call l3c = { rt_m1a, ec, eb, sizeof(eb) };
                        cap_ok = rt_llama3_capture_control(l3c, m);
                        pois = rt_m1a->poisoned;
                        is_cap = rt_m1a->cu.is_capturing;
                        stuck = rt_m1a->cu.capture_stuck;

                        /* Direct rt_llama3_agree guard: must abort comm before any staging/allgather. */
                        agree_ok = rt_llama3_agree(l3c, m, &g_dist_groups[0], 1, cap_ok, true, &step);
                        pend_on = g_dg_pending.on;
                        pg_aborted = g_dist_groups[0].aborted;
                        comm_null = (g_dist_groups[0].nccl_comm == NULL);
                        staging = g_st_w31d_staging_calls;
                        ag_calls = g_st_w31d_nccl_ag_calls;
                        abort_calls = g_st_w31d_nccl_abort_calls;
                        rt_dist_graph_abort_pg_stuck(0, g_dist_close_gen[0]); /* idempotency check */
                        if (g_st_w31d_nccl_abort_calls != abort_calls) abort_calls = -1;

                        rt_llama3_close(rt_m1a);
                        model_cleared = (rt_m1a->llama3_model == NULL);
                        syncs = g_st_w31d_stream_sync_calls;
                        frees = g_st_w31d_synth_free_calls;
                        exec_destroys = g_st_w31d_exec_destroy_calls;
                        if (g_st_w31d_orig_end_cap) {
                            CUgraph mg = NULL;
                            (void)g_st_w31d_orig_end_cap(rt_m1a->cu.stream, &mg);
                            if (mg && rt_m1a->cu.cuGraphDestroy) (void)rt_m1a->cu.cuGraphDestroy(mg);
                        }
                    } else {
                        if (ov_s && rt_m1a->cu.cuStreamDestroy_v2) (void)rt_m1a->cu.cuStreamDestroy_v2(ov_s);
                        free(m);
                    }

                    rt_m1a->cu.is_mock = sv_is_mock;
                    g_fx = sv_fx;
                    g_nccl_p2p = sv_p2p;
                    g_nccl = sv_nccl;
                    g_dg_pending = sv_pend;
                    g_dist_groups[0] = sv_pg;
                    g_rt_reg_owner = sv_owner;
                    ffi_unbind_cuda(rt_m1a);
                }
                ffi_unlock();
                st_check(fx_on && !cap_ok && !agree_ok && !step && pois && is_cap && stuck &&
                             !pend_on && pg_aborted && comm_null &&
                             staging == 0 && ag_calls == 0 && abort_calls == 1 &&
                             model_cleared && syncs == 0 && frees == 0 && exec_destroys == 0,
                         "W31D R9-M1a stuck control capture -> rt_llama3_agree aborts comm (0 staging, 0 ag, 1 abort, 0 sync/free/exec)");
                st_check(alien_ml_ffi_destroy(st_m1a) == RT_FFI_OK,
                         "W31D R9-M1a destroy clean");
            }
        }

        /* M1b (layer capture commit): LLAMA3_INIT layer-capture stuck 908 -> rt_llama3_commit short-circuit
         * submits 0 CUDA staging ops, 0 NCCL all-gathers, aborts comm (ncclCommAbort == 1,
         * pg->aborted == true, pg->nccl_comm == NULL, g_dg_pending.on == false), and rolls back
         * via rt_llama3_close with 0 syncs, 0 device frees, 0 graph-exec destroys. */
        {
            RtFfiState *st_m1b = alien_ml_ffi_create("cuda", 0);
            st_check(st_m1b != NULL, "W31D R9-M1b layer-capture stuck commit create session");
            if (st_m1b) {
                bool fx_on = false, cap_ok = true, commit_ok = true;
                bool pois = false, is_cap = false, stuck = false, model_cleared = false;
                bool pend_on = true, pg_aborted = false, comm_null = false;
                int staging = -1, ag_calls = -1, abort_calls = -1;
                int syncs = -1, frees = -1, exec_destroys = -1;
                ec[0] = '\0'; eb[0] = '\0';
                ffi_lock();
                RtState *rt_m1b = st_w31d_find_rt(st_m1b);
                if (rt_m1b && ffi_bind_cuda(rt_m1b) == RT_FFI_OK) {
                    const void *sv_owner = g_rt_reg_owner;
                    RtDistGroup sv_pg = g_dist_groups[0];
                    RtDistGraphPending sv_pend = g_dg_pending;
                    RtNcclApi sv_nccl = g_nccl;
                    RtNcclP2pApi sv_p2p = g_nccl_p2p;
                    RtFxState sv_fx = g_fx;
                    bool sv_is_mock = rt_m1b->cu.is_mock;

                    RtLlama3Model *m = (RtLlama3Model *)calloc(1, sizeof(*m));
                    CUstream ov_s = NULL;
                    if (m && rt_m1b->cu.cuStreamCreate &&
                        rt_m1b->cu.cuStreamCreate(&ov_s, 1u) == CUDA_SUCCESS && ov_s) {
                        g_rt_reg_owner = rt_m1b;
                        memset(&g_dist_groups[0], 0, sizeof(g_dist_groups[0]));
                        g_dist_groups[0].active = true;
                        g_dist_groups[0].is_nccl = true;
                        g_dist_groups[0].pg_id = 0;
                        g_dist_groups[0].owner = rt_m1b;
                        g_dist_groups[0].world_size = 2;
                        g_dist_groups[0].rank = 0;
                        g_dist_groups[0].send_fd = -1;
                        g_dist_groups[0].recv_fd = -1;
                        g_dist_groups[0].nccl_comm = (ncclComm_t)(uintptr_t)0x1;
                        g_dg_pending.on = true;
                        g_dg_pending.pg = 0;
                        g_dg_pending.gen = g_dist_close_gen[0];
                        g_nccl.loaded = true;
                        g_nccl.ncclAllGather = st_w31d_mock_nccl_allgather;
                        g_nccl.ncclCommAbort = st_w31d_mock_nccl_abort;
                        g_nccl_p2p.tried = true;
                        g_nccl_p2p.cu_tried = true;
                        g_nccl_p2p.cu_dl_handle = rt_m1b->cu.dl_handle;
                        g_nccl_p2p.ncclCommAbort = st_w31d_mock_nccl_abort;
                        g_nccl_p2p.cuStreamQuery = NULL;
                        rt_m1b->cu.is_mock = false;
                        g_fx.enabled = 1;
                        fx_on = rt_fx_enabled(rt_m1b);

                        m->pg_id = 0;
                        m->world = 2;
                        m->batch = 1;
                        m->shape.layers = 1;
                        m->shape.heads = 1;
                        m->shape.kv = 1;
                        m->shape.dh = 1;
                        m->shape.dim = 9000; /* > 8192: rt_llama3_norm fails before any launch */
                        m->shape.vocab = 2;
                        m->layer[0].norm[0] = (CUdeviceptr)0x570CC000ULL;
                        m->x = (CUdeviceptr)0x570CC100ULL;
                        m->layer[0].compute[0] = (CUgraphExec)(uintptr_t)0x570CC200ULL;
                        m->control = (CUgraphExec)(uintptr_t)0x570CC300ULL;
                        m->ov_stream = ov_s;
                        rt_m1b->llama3_model = m;

                        g_st_w31d_orig_end_cap = rt_m1b->cu.cuStreamEndCapture;
                        g_st_w31d_end_cap_mode = 1; /* 908 WRONG_THREAD stuck */
                        g_st_w31d_end_cap_calls = 0;
                        g_st_w31d_cap_info_rc = CUDA_SUCCESS;
                        g_st_w31d_cap_info_status = 1;
                        g_st_w31d_cap_stuck_stream = NULL;
                        g_st_w31d_orig_stream_sync = NULL;
                        g_st_w31d_stream_sync_calls = 0;
                        g_st_w31d_synth_free_calls = 0;
                        g_st_w31d_exec_destroy_calls = 0;
                        g_st_w31d_staging_calls = 0;
                        g_st_w31d_nccl_ag_calls = 0;
                        g_st_w31d_nccl_abort_calls = 0;
                        rt_m1b->cu.cuStreamEndCapture = st_w31d_mock_end_cap;
                        rt_m1b->cu.cuStreamGetCaptureInfo_v2 = st_w31d_mock_get_cap_info;
                        rt_m1b->cu.cuMemcpyHtoDAsync_v2 = st_w31d_count_htod_async;
                        rt_m1b->cu.cuMemcpyHtoD_v2 = st_w31d_count_htod;
                        rt_m1b->cu.cuStreamSynchronize = st_w31d_count_stream_sync;
                        rt_m1b->cu.cuMemFree_v2 = st_w31d_synth_free;
                        rt_m1b->cu.cuGraphExecDestroy = st_w31d_synth_exec_destroy;

                        RtLlama3Call l3c = { rt_m1b, ec, eb, sizeof(eb) };
                        cap_ok = rt_llama3_capture(l3c, m, 0, L3_ATTN);
                        pois = rt_m1b->poisoned;
                        is_cap = rt_m1b->cu.is_capturing;
                        stuck = rt_m1b->cu.capture_stuck;

                        /* Direct rt_llama3_commit guard + rollback close. */
                        commit_ok = rt_llama3_commit(l3c, &g_dist_groups[0], cap_ok);
                        pend_on = g_dg_pending.on;
                        pg_aborted = g_dist_groups[0].aborted;
                        comm_null = (g_dist_groups[0].nccl_comm == NULL);
                        staging = g_st_w31d_staging_calls;
                        ag_calls = g_st_w31d_nccl_ag_calls;
                        abort_calls = g_st_w31d_nccl_abort_calls;

                        rt_llama3_close(rt_m1b);
                        model_cleared = (rt_m1b->llama3_model == NULL);
                        syncs = g_st_w31d_stream_sync_calls;
                        frees = g_st_w31d_synth_free_calls;
                        exec_destroys = g_st_w31d_exec_destroy_calls;
                        if (g_st_w31d_orig_end_cap) {
                            CUgraph mg = NULL;
                            (void)g_st_w31d_orig_end_cap(rt_m1b->cu.stream, &mg);
                            if (mg && rt_m1b->cu.cuGraphDestroy) (void)rt_m1b->cu.cuGraphDestroy(mg);
                        }
                    } else {
                        if (ov_s && rt_m1b->cu.cuStreamDestroy_v2) (void)rt_m1b->cu.cuStreamDestroy_v2(ov_s);
                        free(m);
                    }

                    rt_m1b->cu.is_mock = sv_is_mock;
                    g_fx = sv_fx;
                    g_nccl_p2p = sv_p2p;
                    g_nccl = sv_nccl;
                    g_dg_pending = sv_pend;
                    g_dist_groups[0] = sv_pg;
                    g_rt_reg_owner = sv_owner;
                    ffi_unbind_cuda(rt_m1b);
                }
                ffi_unlock();
                st_check(fx_on && !cap_ok && !commit_ok && pois && is_cap && stuck &&
                             !pend_on && pg_aborted && comm_null &&
                             staging == 0 && ag_calls == 0 && abort_calls == 1 &&
                             model_cleared && syncs == 0 && frees == 0 && exec_destroys == 0,
                         "W31D R9-M1b stuck layer capture -> rt_llama3_commit aborts comm (0 staging, 0 ag, 1 abort, 0 sync/free/exec)");
                st_check(alien_ml_ffi_destroy(st_m1b) == RT_FFI_OK,
                         "W31D R9-M1b destroy clean");
            }
        }

        /* M2 (deferred cuBLAS/cuBLASLt owner): alien_ml_ffi_destroy under stuck capture skips cublasDestroy_v2 and
         * cublasLtDestroy (0 calls each), defers both handles into the process-lifetime owner
         * (rooted for 0 Valgrind/LSan lost bytes), and still destroys normally when not stuck. */
        {
            RtFfiState *st_m2 = alien_ml_ffi_create("cuda", 0);
            st_check(st_m2 != NULL, "W31D R9-M2 stuck cuBLAS/cuBLASLt deferral create session");
            if (st_m2) {
                void *fake_cb = calloc(1, 32u);
                void *fake_lt = calloc(1, 32u);
                size_t before_cnt = rt_cublas_stuck_handle_count();
                bool armed = false;
                ffi_lock();
                RtState *rt_m2 = st_w31d_find_rt(st_m2);
                if (rt_m2 && fake_cb && fake_lt && ffi_bind_cuda(rt_m2) == RT_FFI_OK) {
                    struct RtCublasLt *lt_m2 = (struct RtCublasLt *)calloc(1, sizeof(*lt_m2));
                    if (lt_m2) {
                        if (rt_m2->cublas.loaded && rt_m2->cublas.handle && rt_m2->cublas.cublasDestroy_v2) {
                            (void)rt_m2->cublas.cublasDestroy_v2(rt_m2->cublas.handle);
                        }
                        rt_m2->cublas.loaded = true;
                        rt_m2->cublas.handle = (cublasHandle_t)fake_cb;
                        rt_m2->cublas.cublasDestroy_v2 = st_w31d_mock_cublas_destroy;
                        rt_m2->cublas.ws[0].ptr = (CUdeviceptr)0x570CD001ULL;
                        rt_m2->cublas.n_ws = 1;
                        lt_m2->handle = (RtLtHandle)fake_lt;
                        lt_m2->destroy = st_w31d_mock_cublaslt_destroy;
                        lt_m2->plan_ws = (CUdeviceptr)0x570CD002ULL;
                        rt_m2->cublaslt = lt_m2;
                        g_st_w31d_cublas_destroy_calls = 0;
                        g_st_w31d_cublaslt_destroy_calls = 0;
                        g_st_w31d_synth_free_calls = 0;
                        rt_m2->cu.cuMemFree_v2 = st_w31d_synth_free;
                        rt_m2->cu.is_capturing = true;
                        rt_m2->cu.capture_stuck = true;
                        rt_m2->poisoned = true;
                        armed = true;
                    }
                    ffi_unbind_cuda(rt_m2);
                }
                ffi_unlock();
                int32_t d_rc = alien_ml_ffi_destroy(st_m2);
                if (!armed) {
                    free(fake_cb);
                    free(fake_lt);
                }
                size_t after_cnt = rt_cublas_stuck_handle_count();
                bool found_cb = false, found_lt = false;
                for (size_t idx = before_cnt; idx < after_cnt; ++idx) {
                    void *h = rt_cublas_stuck_handle_at(idx);
                    if (h == fake_cb) found_cb = true;
                    if (h == fake_lt) found_lt = true;
                }
                st_check(armed && d_rc == RT_FFI_OK &&
                             g_st_w31d_cublas_destroy_calls == 0 &&
                             g_st_w31d_cublaslt_destroy_calls == 0 &&
                             g_st_w31d_synth_free_calls == 0 &&
                             after_cnt >= before_cnt + 2u &&
                             found_cb && found_lt,
                         "W31D R9-M2a stuck alien_ml_ffi_destroy skips cublasDestroy_v2 & cublasLtDestroy and defers both handles");
            }
            /* M2b: non-stuck sanity check still invokes both destroy callbacks with 0 deferrals. */
            RtFfiState *st_m2b = alien_ml_ffi_create("cuda", 0);
            st_check(st_m2b != NULL, "W31D R9-M2b non-stuck cuBLAS/cuBLASLt destroy create session");
            if (st_m2b) {
                int dummy_cb = 1, dummy_lt = 2;
                size_t before_cnt = rt_cublas_stuck_handle_count();
                bool armed = false;
                ffi_lock();
                RtState *rt_m2b = st_w31d_find_rt(st_m2b);
                if (rt_m2b && ffi_bind_cuda(rt_m2b) == RT_FFI_OK) {
                    struct RtCublasLt *lt_m2b = (struct RtCublasLt *)calloc(1, sizeof(*lt_m2b));
                    if (lt_m2b) {
                        if (rt_m2b->cublas.loaded && rt_m2b->cublas.handle && rt_m2b->cublas.cublasDestroy_v2) {
                            (void)rt_m2b->cublas.cublasDestroy_v2(rt_m2b->cublas.handle);
                        }
                        rt_m2b->cublas.loaded = true;
                        rt_m2b->cublas.handle = (cublasHandle_t)&dummy_cb;
                        rt_m2b->cublas.cublasDestroy_v2 = st_w31d_mock_cublas_destroy;
                        lt_m2b->handle = (RtLtHandle)&dummy_lt;
                        lt_m2b->destroy = st_w31d_mock_cublaslt_destroy;
                        rt_m2b->cublaslt = lt_m2b;
                        g_st_w31d_cublas_destroy_calls = 0;
                        g_st_w31d_cublaslt_destroy_calls = 0;
                        armed = true;
                    }
                    ffi_unbind_cuda(rt_m2b);
                }
                ffi_unlock();
                int32_t d_rc = alien_ml_ffi_destroy(st_m2b);
                st_check(armed && d_rc == RT_FFI_OK &&
                             g_st_w31d_cublas_destroy_calls == 1 &&
                             g_st_w31d_cublaslt_destroy_calls == 1 &&
                             rt_cublas_stuck_handle_count() == before_cnt,
                         "W31D R9-M2b non-stuck alien_ml_ffi_destroy invokes cublasDestroy_v2 & cublasLtDestroy cleanly");
            }
        }

        /* M3 (O(1) kernel HT removal): Strict O(1) kernel hash removal via ht_pos_plus1 + O(N) CPU-only bulk cleanup
         * under 256 same-bucket hash collisions (0 probes on remove, 0 tombstones after CPU-only clear). */
        {
            RtFfiState *st_m3 = alien_ml_ffi_create("cpu", 0);
            st_check(st_m3 != NULL, "W31D R9-M3 kernel hash O(1) remove create session");
            if (st_m3) {
                bool all_collided = true, pos_exact = true, o1_direct_ok = false;
                bool bulk_ok = false;
                ffi_lock();
                RtState *rt_m3 = st_w31d_find_rt(st_m3);
                if (rt_m3) {
                    const uint32_t target_bkt = 17u;
                    for (int i = 1; i <= 256; ++i) {
                        RtKernel *k = &rt_m3->kernels[i];
                        memset(k, 0, sizeof(*k));
                        k->in_use = true;
                        k->id = i;
                        k->is_ptx = false;
                        snprintf(k->name, sizeof(k->name), "m3");
                        k->bx = (uint32_t)i;
                        k->by = 1u;
                        k->bz = 1u;
                        memset(k->code_sha, '0', 64u);
                        k->code_sha[64] = '\0';
                        /* Pre-hash prefix through code_sha[0..61], then solve 2-byte suffix in O(1) expected steps. */
                        uint64_t hp = 14695981039346656037ULL;
                        uint8_t ptx_b = 0u;
                        hp = rt_fnv1a_bytes(hp, &ptx_b, sizeof(ptx_b));
                        hp = rt_fnv1a_bytes(hp, k->name, strlen(k->name) + 1u);
                        hp = rt_fnv1a_bytes(hp, &k->bx, sizeof(k->bx));
                        hp = rt_fnv1a_bytes(hp, &k->by, sizeof(k->by));
                        hp = rt_fnv1a_bytes(hp, &k->bz, sizeof(k->bz));
                        hp = rt_fnv1a_bytes(hp, &k->smem_bytes, sizeof(k->smem_bytes));
                        hp = rt_fnv1a_bytes(hp, &k->naliases, sizeof(k->naliases));
                        hp = rt_fnv1a_bytes(hp, k->code_sha, 62u);
                        bool found_suf = false;
                        for (uint32_t s = 0; s < 65536u; ++s) {
                            uint8_t b0 = (uint8_t)(s & 0xffu), b1 = (uint8_t)((s >> 8) & 0xffu);
                            if (b0 == 0u || b1 == 0u) continue;
                            uint64_t h = (hp ^ b0) * 1099511628211ULL;
                            h = (h ^ b1) * 1099511628211ULL;
                            if (((uint32_t)h & RT_KERNEL_HASH_MASK) == target_bkt) {
                                k->code_sha[62] = (char)b0;
                                k->code_sha[63] = (char)b1;
                                found_suf = true;
                                break;
                            }
                        }
                        if (!found_suf) {
                            all_collided = false;
                            break;
                        }
                        uint64_t full_h = rt_kernel_identity_hash(false, k->name, k->bx, k->by, k->bz,
                                                                  k->smem_bytes, 0, NULL, k->code_sha);
                        if (((uint32_t)full_h & RT_KERNEL_HASH_MASK) != target_bkt) {
                            all_collided = false;
                            break;
                        }
                        rt_kernel_ht_insert(rt_m3, i);
                        uint32_t exp_pos = (target_bkt + (uint32_t)(i - 1)) & RT_KERNEL_HASH_MASK;
                        if (k->ht_pos_plus1 != (uint16_t)(exp_pos + 1u) ||
                            rt_m3->kernel_ht[exp_pos] != (int16_t)i) {
                            pos_exact = false;
                        }
                    }
                    if (all_collided && pos_exact) {
                        /* Break head bucket with RT_KERNEL_HT_EMPTY: only O(1) ht_pos_plus1 removal
                         * can tombstone slot 256 at the tail of the 256-entry collision chain. */
                        uint32_t tail_pos = (target_bkt + 255u) & RT_KERNEL_HASH_MASK;
                        rt_m3->kernel_ht[target_bkt] = RT_KERNEL_HT_EMPTY;
                        rt_kernel_ht_remove(rt_m3, 256);
                        o1_direct_ok = (rt_m3->kernel_ht[tail_pos] == RT_KERNEL_HT_TOMB &&
                                        rt_m3->kernels[256].ht_pos_plus1 == 0u);
                        rt_m3->kernel_ht[target_bkt] = 1;
                        rt_m3->kernels[256].in_use = false;

                        /* CPU-only bulk cleanup via rt_kernels_cleanup (0 PTX survivors): O(table_size) direct clear, 0 tombstones. */
                        for (int i = 2; i <= 128; ++i) {
                            rt_kernel_ht_remove(rt_m3, i);
                            rt_m3->kernels[i].in_use = false;
                        }
                        bool dl_ok = true;
                        for (int i = 1; i <= 255; ++i) {
                            if (!rt_m3->kernels[i].in_use) continue;
                            rt_m3->kernels[i].dl_handle = dlopen(NULL, RTLD_LAZY);
                            if (!rt_m3->kernels[i].dl_handle) dl_ok = false;
                        }

                        rt_kernels_cleanup(rt_m3);

                        int tombs = 0, live_cpu = 0;
                        for (uint32_t b = 0; b < RT_KERNEL_HASH_SIZE; ++b) {
                            if (rt_m3->kernel_ht[b] == RT_KERNEL_HT_TOMB) tombs++;
                        }
                        for (int i = 1; i <= 255; ++i) {
                            if (rt_m3->kernels[i].in_use || rt_m3->kernels[i].ht_pos_plus1 != 0u) live_cpu++;
                        }
                        bulk_ok = dl_ok && tombs == 0 && live_cpu == 0 &&
                                  rt_m3->kernel_count == 0 && rt_m3->kernel_ht_used == 0;
                    }
                }
                ffi_unlock();
                st_check(all_collided && pos_exact && o1_direct_ok && bulk_ok,
                         "W31D R9-M3 O(1) ht_pos_plus1 removal under 256 same-bucket collisions + O(N) CPU-only bulk cleanup (0 tombstones)");
                st_check(alien_ml_ffi_destroy(st_m3) == RT_FFI_OK,
                         "W31D R9-M3 destroy clean");
            }
        }

        /* M4 (step_graph & dist-graph pins): T3 (step_graph cap_blocked), D5 (stale gen), D6 (used multi-group),
         * and D7 (undeclared try_pg) regression & mutation-kill pins. */
        {
            /* T3: rt_llama3_close with live m->step_graph while cap_blocked invokes 0 exch_mode & 0 exec_destroy. */
            RtFfiState *st_t3 = alien_ml_ffi_create("cuda", 0);
            st_check(st_t3 != NULL, "W31D R9-M4-T3 create session");
            if (st_t3) {
                bool t3_ok = false;
                ffi_lock();
                RtState *rt_t3 = st_w31d_find_rt(st_t3);
                if (rt_t3 && ffi_bind_cuda(rt_t3) == RT_FFI_OK) {
                    RtLlama3Model *m = (RtLlama3Model *)calloc(1, sizeof(*m));
                    if (m) {
                        rt_t3->cgraphs[1].in_use = true;
                        rt_t3->cgraphs[1].id = 1;
                        rt_t3->cgraphs[1].engine_owned = true;
                        rt_t3->cgraphs[1].exec = (CUgraphExec)(uintptr_t)0x570CE001ULL;
                        rt_t3->live_cgraph_count = 1;
                        m->step_graph = 1;
                        rt_t3->llama3_model = m;
                        g_st_w31d_orig_exch_mode = rt_t3->cu.cuThreadExchangeStreamCaptureMode;
                        g_st_w31d_exch_calls = 0;
                        g_st_w31d_exch_fail_on = 0;
                        g_st_w31d_exec_destroy_calls = 0;
                        rt_t3->cu.cuThreadExchangeStreamCaptureMode = st_w31d_exch_mode;
                        rt_t3->cu.cuGraphExecDestroy = st_w31d_synth_exec_destroy;
                        rt_t3->cu.is_capturing = true;
                        rt_t3->cu.capture_stuck = true;
                        rt_t3->poisoned = true;

                        rt_llama3_close(rt_t3);
                        t3_ok = (rt_t3->llama3_model == NULL &&
                                 g_st_w31d_exch_calls == 0 &&
                                 g_st_w31d_exec_destroy_calls == 0);
                    }
                    ffi_unbind_cuda(rt_t3);
                }
                ffi_unlock();
                st_check(t3_ok && alien_ml_ffi_destroy(st_t3) == RT_FFI_OK &&
                             g_st_w31d_exec_destroy_calls == 0,
                         "W31D R9-M4-T3 rt_llama3_close with live step_graph under cap_blocked: 0 exch_mode, 0 exec_destroy");
            }

            /* D5, D6, D7: rt_dist_graph_abort_stuck stale-gen, multi-group used mask, and undeclared try_pg. */
            {
                RtDistGroup sv_pg0 = g_dist_groups[0], sv_pg1 = g_dist_groups[1];
                uint64_t sv_gen0 = g_dist_close_gen[0], sv_gen1 = g_dist_close_gen[1];
                RtDistGraph sv_dg = g_dgraph[1];
                RtDistGraphPending sv_pend = g_dg_pending;
                RtNcclApi sv_nccl = g_nccl;
                RtNcclP2pApi sv_p2p = g_nccl_p2p;

                g_nccl.loaded = true;
                g_nccl.ncclCommAbort = st_w31d_mock_nccl_abort;
                g_nccl_p2p.tried = true;
                g_nccl_p2p.ncclCommAbort = st_w31d_mock_nccl_abort;

                /* D5: stale gen must NOT abort recycled group 0. */
                memset(&g_dist_groups[0], 0, sizeof(g_dist_groups[0]));
                g_dist_groups[0].active = true;
                g_dist_groups[0].is_nccl = true;
                g_dist_groups[0].pg_id = 0;
                g_dist_groups[0].send_fd = -1;
                g_dist_groups[0].recv_fd = -1;
                g_dist_groups[0].nccl_comm = (ncclComm_t)(uintptr_t)0x11;
                g_dist_close_gen[0] = sv_gen0 + 5u;
                memset(&g_dgraph[1], 0, sizeof(g_dgraph[1]));
                g_dgraph[1].pg = 0;
                g_dgraph[1].gen = sv_gen0 + 4u; /* stale */
                g_dgraph[1].declared = true;
                g_dgraph[1].n = 1;
                g_dgraph[1].try_pg = -1;
                g_st_w31d_nccl_abort_calls = 0;
                rt_dist_graph_abort_stuck(1);
                bool d5_ok = (!g_dist_groups[0].aborted &&
                              g_dist_groups[0].nccl_comm == (ncclComm_t)(uintptr_t)0x11 &&
                              g_st_w31d_nccl_abort_calls == 0);

                /* D6: dg->used multi-group bitmask aborts BOTH distinct live groups. */
                memset(&g_dist_groups[0], 0, sizeof(g_dist_groups[0]));
                memset(&g_dist_groups[1], 0, sizeof(g_dist_groups[1]));
                g_dist_groups[0].active = true;
                g_dist_groups[0].is_nccl = true;
                g_dist_groups[0].pg_id = 0;
                g_dist_groups[0].send_fd = -1;
                g_dist_groups[0].recv_fd = -1;
                g_dist_groups[0].nccl_comm = (ncclComm_t)(uintptr_t)0x21;
                g_dist_groups[1].active = true;
                g_dist_groups[1].is_nccl = true;
                g_dist_groups[1].pg_id = 1;
                g_dist_groups[1].send_fd = -1;
                g_dist_groups[1].recv_fd = -1;
                g_dist_groups[1].nccl_comm = (ncclComm_t)(uintptr_t)0x22;
                g_dist_close_gen[0] = sv_gen0 + 7u;
                g_dist_close_gen[1] = sv_gen1 + 9u;
                memset(&g_dgraph[1], 0, sizeof(g_dgraph[1]));
                g_dgraph[1].pg = -1;
                g_dgraph[1].try_pg = -1;
                g_dgraph[1].used = (1u << 0) | (1u << 1);
                g_dgraph[1].used_gen[0] = g_dist_close_gen[0];
                g_dgraph[1].used_gen[1] = g_dist_close_gen[1];
                g_st_w31d_nccl_abort_calls = 0;
                rt_dist_graph_abort_stuck(1);
                bool d6_ok = (g_dist_groups[0].aborted && g_dist_groups[0].nccl_comm == NULL &&
                              g_dist_groups[1].aborted && g_dist_groups[1].nccl_comm == NULL &&
                              g_st_w31d_nccl_abort_calls == 2);

                /* D7: undeclared dg->try_pg (pg == -1, declared == false) aborts try_pg. */
                memset(&g_dist_groups[0], 0, sizeof(g_dist_groups[0]));
                g_dist_groups[0].active = true;
                g_dist_groups[0].is_nccl = true;
                g_dist_groups[0].pg_id = 0;
                g_dist_groups[0].send_fd = -1;
                g_dist_groups[0].recv_fd = -1;
                g_dist_groups[0].nccl_comm = (ncclComm_t)(uintptr_t)0x31;
                g_dist_close_gen[0] = sv_gen0 + 11u;
                memset(&g_dgraph[1], 0, sizeof(g_dgraph[1]));
                g_dgraph[1].pg = -1;
                g_dgraph[1].declared = false;
                g_dgraph[1].n = 0;
                g_dgraph[1].used = 0;
                g_dgraph[1].try_pg = 0;
                g_dgraph[1].try_gen = g_dist_close_gen[0];
                g_st_w31d_nccl_abort_calls = 0;
                rt_dist_graph_abort_stuck(1);
                bool d7_ok = (g_dist_groups[0].aborted && g_dist_groups[0].nccl_comm == NULL &&
                              g_st_w31d_nccl_abort_calls == 1);

                g_nccl_p2p = sv_p2p;
                g_nccl = sv_nccl;
                g_dg_pending = sv_pend;
                g_dgraph[1] = sv_dg;
                g_dist_close_gen[1] = sv_gen1;
                g_dist_close_gen[0] = sv_gen0;
                g_dist_groups[1] = sv_pg1;
                g_dist_groups[0] = sv_pg0;

                st_check(d5_ok, "W31D R9-M4-D5 rt_dist_graph_abort_stuck ignores stale dg->gen");
                st_check(d6_ok, "W31D R9-M4-D6 rt_dist_graph_abort_stuck aborts all groups in dg->used bitmask");
                st_check(d7_ok, "W31D R9-M4-D7 rt_dist_graph_abort_stuck aborts undeclared dg->try_pg");
            }
        }

        /* --- Part N (W31D R10: stuck-capture NCCL teardown, O(N) mixed kernel cleanup,
         * growable deferred handle owner, and tombstone-reuse ht_pos_plus1 pins) --- */
        {
            /* N1a: Unrelated live NCCL group during stuck-capture alien_ml_ffi_destroy (is_last=true ->
             * rt_dist_cleanup_all) must NEVER call blocking ncclCommDestroy; uses ncclCommAbort instead. */
            RtFfiState *st_n1a = alien_ml_ffi_create("cuda", 0);
            st_check(st_n1a != NULL, "W31D R10-N1a create session");
            if (st_n1a) {
                RtDistGroup sv_pg0 = g_dist_groups[0];
                uint64_t sv_gen0 = g_dist_close_gen[0];
                RtNcclApi sv_nccl = g_nccl;
                RtNcclP2pApi sv_p2p = g_nccl_p2p;
                bool armed = false;
                ffi_lock();
                RtState *rt_n1a = st_w31d_find_rt(st_n1a);
                if (rt_n1a && ffi_bind_cuda(rt_n1a) == RT_FFI_OK) {
                    memset(&g_dist_groups[0], 0, sizeof(g_dist_groups[0]));
                    g_dist_groups[0].active = true;
                    g_dist_groups[0].owner = rt_n1a;
                    g_dist_groups[0].pg_id = 0;
                    g_dist_groups[0].is_nccl = true;
                    g_dist_groups[0].aborted = false;
                    g_dist_groups[0].send_fd = -1;
                    g_dist_groups[0].recv_fd = -1;
                    g_dist_groups[0].nccl_comm = (ncclComm_t)(uintptr_t)0x570CE101ULL;
                    g_nccl.loaded = true;
                    g_nccl.ncclCommDestroy = st_w31d_mock_nccl_destroy;
                    g_nccl.ncclCommAbort = st_w31d_mock_nccl_abort;
                    g_nccl_p2p.tried = true;
                    g_nccl_p2p.ncclCommAbort = st_w31d_mock_nccl_abort;
                    g_st_w31d_nccl_destroy_calls = 0;
                    g_st_w31d_nccl_abort_calls = 0;
                    rt_n1a->cu.is_capturing = true;
                    rt_n1a->cu.capture_stuck = true;
                    rt_n1a->poisoned = true;
                    armed = true;
                    ffi_unbind_cuda(rt_n1a);
                }
                ffi_unlock();
                int32_t d_rc = alien_ml_ffi_destroy(st_n1a);
                bool n1a_ok = armed && d_rc == RT_FFI_OK &&
                              g_st_w31d_nccl_destroy_calls == 0 &&
                              g_st_w31d_nccl_abort_calls == 1 &&
                              !g_dist_groups[0].active &&
                              g_dist_groups[0].nccl_comm == NULL;
                g_nccl_p2p = sv_p2p;
                g_nccl = sv_nccl;
                g_dist_close_gen[0] = sv_gen0;
                g_dist_groups[0] = sv_pg0;
                st_check(n1a_ok,
                         "W31D R10-N1a stuck-capture alien_ml_ffi_destroy aborts unrelated live NCCL group (0 ncclCommDestroy, 1 ncclCommAbort)");
            }

            /* N1b: Fallback when ncclCommAbort == NULL under stuck-capture alien_ml_ffi_destroy
             * (with live sibling -> rt_dist_cleanup_owner): 0 ncclCommDestroy, communicator quarantined
             * into process-lifetime deferred owner (0 Valgrind lost bytes). */
            RtFfiState *st_sib = alien_ml_ffi_gpu_create("cpu", 0, 0);
            RtFfiState *st_n1b = alien_ml_ffi_gpu_create("cuda", 0, 0);
            st_check(st_sib != NULL && st_n1b != NULL, "W31D R10-N1b create sibling + cuda sessions");
            if (st_sib && st_n1b) {
                RtDistGroup sv_pg0 = g_dist_groups[0];
                uint64_t sv_gen0 = g_dist_close_gen[0];
                RtNcclApi sv_nccl = g_nccl;
                RtNcclP2pApi sv_p2p = g_nccl_p2p;
                void *mock_comm = calloc(1, 32u);
                size_t before_cnt = rt_cublas_stuck_handle_count();
                bool armed = false;
                ffi_lock();
                RtState *rt_n1b = st_w31d_find_rt(st_n1b);
                if (rt_n1b && mock_comm && ffi_bind_cuda(rt_n1b) == RT_FFI_OK) {
                    memset(&g_dist_groups[0], 0, sizeof(g_dist_groups[0]));
                    g_dist_groups[0].active = true;
                    g_dist_groups[0].owner = rt_n1b;
                    g_dist_groups[0].pg_id = 0;
                    g_dist_groups[0].is_nccl = true;
                    g_dist_groups[0].aborted = false;
                    g_dist_groups[0].send_fd = -1;
                    g_dist_groups[0].recv_fd = -1;
                    g_dist_groups[0].nccl_comm = (ncclComm_t)mock_comm;
                    g_nccl.loaded = true;
                    g_nccl.ncclCommDestroy = st_w31d_mock_nccl_destroy;
                    g_nccl.ncclCommAbort = NULL;
                    g_nccl_p2p.tried = true;
                    g_nccl_p2p.ncclCommAbort = NULL;
                    g_st_w31d_nccl_destroy_calls = 0;
                    g_st_w31d_nccl_abort_calls = 0;
                    rt_n1b->cu.is_capturing = true;
                    rt_n1b->cu.capture_stuck = true;
                    rt_n1b->poisoned = true;
                    armed = true;
                    ffi_unbind_cuda(rt_n1b);
                }
                ffi_unlock();
                int32_t d_rc = alien_ml_ffi_destroy(st_n1b);
                if (!armed) free(mock_comm);
                size_t after_cnt = rt_cublas_stuck_handle_count();
                bool found_comm = false;
                for (size_t idx = before_cnt; idx < after_cnt; ++idx) {
                    if (rt_cublas_stuck_handle_at(idx) == mock_comm) {
                        found_comm = true;
                        break;
                    }
                }
                bool n1b_ok = armed && d_rc == RT_FFI_OK &&
                              g_st_w31d_nccl_destroy_calls == 0 &&
                              g_st_w31d_nccl_abort_calls == 0 &&
                              !g_dist_groups[0].active &&
                              g_dist_groups[0].nccl_comm == NULL &&
                              after_cnt >= before_cnt + 1u &&
                              found_comm;
                g_nccl_p2p = sv_p2p;
                g_nccl = sv_nccl;
                g_dist_close_gen[0] = sv_gen0;
                g_dist_groups[0] = sv_pg0;
                st_check(n1b_ok,
                         "W31D R10-N1b stuck-capture alien_ml_ffi_destroy with ncclCommAbort==NULL skips ncclCommDestroy and quarantines comm");
                st_check(alien_ml_ffi_destroy(st_sib) == RT_FFI_OK,
                         "W31D R10-N1b sibling destroy clean");
            } else {
                if (st_n1b) (void)alien_ml_ffi_destroy(st_n1b);
                if (st_sib) (void)alien_ml_ffi_destroy(st_sib);
            }

            /* N2: Mixed 256 same-bucket colliding PTX survivors + 4 CPU slots in rt_kernels_cleanup:
             * 0 rehashes (CPU buckets remain RT_KERNEL_HT_TOMB, all 256 PTX slots keep exact ht_pos_plus1). */
            RtFfiState *st_n2 = alien_ml_ffi_create("cpu", 0);
            st_check(st_n2 != NULL, "W31D R10-N2 mixed PTX+CPU cleanup create session");
            if (st_n2) {
                bool setup_ok = true, tomb_ok = true, ptx_ok = true;
                ffi_lock();
                RtState *rt_n2 = st_w31d_find_rt(st_n2);
                if (rt_n2) {
                    const uint32_t target_bkt = 23u;
                    uint16_t orig_p1[261];
                    memset(orig_p1, 0, sizeof(orig_p1));
                    for (int i = 1; i <= 260; ++i) {
                        bool is_ptx = (i >= 5);
                        RtKernel *k = &rt_n2->kernels[i];
                        memset(k, 0, sizeof(*k));
                        k->in_use = true;
                        k->id = i;
                        k->is_ptx = is_ptx;
                        snprintf(k->name, sizeof(k->name), "n2");
                        k->bx = (uint32_t)i;
                        k->by = 1u;
                        k->bz = 1u;
                        memset(k->code_sha, '1', 64u);
                        k->code_sha[64] = '\0';
                        uint64_t hp = 14695981039346656037ULL;
                        uint8_t ptx_b = is_ptx ? 1u : 0u;
                        hp = rt_fnv1a_bytes(hp, &ptx_b, sizeof(ptx_b));
                        hp = rt_fnv1a_bytes(hp, k->name, strlen(k->name) + 1u);
                        hp = rt_fnv1a_bytes(hp, &k->bx, sizeof(k->bx));
                        hp = rt_fnv1a_bytes(hp, &k->by, sizeof(k->by));
                        hp = rt_fnv1a_bytes(hp, &k->bz, sizeof(k->bz));
                        hp = rt_fnv1a_bytes(hp, &k->smem_bytes, sizeof(k->smem_bytes));
                        hp = rt_fnv1a_bytes(hp, &k->naliases, sizeof(k->naliases));
                        hp = rt_fnv1a_bytes(hp, k->code_sha, 62u);
                        bool found_suf = false;
                        for (uint32_t s = 0; s < 65536u; ++s) {
                            uint8_t b0 = (uint8_t)(s & 0xffu), b1 = (uint8_t)((s >> 8) & 0xffu);
                            if (b0 == 0u || b1 == 0u) continue;
                            uint64_t h = (hp ^ b0) * 1099511628211ULL;
                            h = (h ^ b1) * 1099511628211ULL;
                            if (((uint32_t)h & RT_KERNEL_HASH_MASK) == target_bkt) {
                                k->code_sha[62] = (char)b0;
                                k->code_sha[63] = (char)b1;
                                found_suf = true;
                                break;
                            }
                        }
                        if (!found_suf) { setup_ok = false; break; }
                        if (!is_ptx) {
                            k->dl_handle = dlopen(NULL, RTLD_LAZY);
                            if (!k->dl_handle) { setup_ok = false; break; }
                        }
                        rt_kernel_ht_insert(rt_n2, i);
                        orig_p1[i] = k->ht_pos_plus1;
                        uint32_t exp_pos = (target_bkt + (uint32_t)(i - 1)) & RT_KERNEL_HASH_MASK;
                        if (k->ht_pos_plus1 != (uint16_t)(exp_pos + 1u) ||
                            rt_n2->kernel_ht[exp_pos] != (int16_t)i) {
                            setup_ok = false;
                            break;
                        }
                    }
                    if (setup_ok) {
                        rt_kernels_cleanup(rt_n2);
                        for (int i = 1; i <= 4; ++i) {
                            uint32_t pos = (target_bkt + (uint32_t)(i - 1)) & RT_KERNEL_HASH_MASK;
                            if (rt_n2->kernels[i].in_use || rt_n2->kernels[i].dl_handle != NULL ||
                                rt_n2->kernels[i].ht_pos_plus1 != 0u ||
                                rt_n2->kernel_ht[pos] != RT_KERNEL_HT_TOMB) {
                                tomb_ok = false;
                            }
                        }
                        for (int i = 5; i <= 260; ++i) {
                            RtKernel *k = &rt_n2->kernels[i];
                            uint64_t kh = rt_kernel_identity_hash(true, k->name, k->bx, k->by, k->bz,
                                                                  0u, 0, NULL, k->code_sha);
                            int hit = rt_kernel_ht_find(rt_n2, kh, true, k->name, k->bx, k->by, k->bz,
                                                        0u, 0, NULL, k->code_sha);
                            if (!k->in_use || k->ht_pos_plus1 != orig_p1[i] ||
                                rt_n2->kernel_ht[orig_p1[i] - 1u] != (int16_t)i || hit != i) {
                                ptx_ok = false;
                            }
                        }
                        if (rt_n2->kernel_count != 256) ptx_ok = false;
                    }
                    for (int i = 1; i <= 260; ++i) {
                        if (!rt_n2->kernels[i].is_ptx && rt_n2->kernels[i].dl_handle) {
                            dlclose(rt_n2->kernels[i].dl_handle);
                        }
                        memset(&rt_n2->kernels[i], 0, sizeof(rt_n2->kernels[i]));
                    }
                    rt_kernel_ht_rehash(rt_n2);
                    rt_kernel_free_rebuild(rt_n2);
                } else {
                    setup_ok = false;
                }
                ffi_unlock();
                st_check(setup_ok && tomb_ok && ptx_ok,
                         "W31D R10-N2 mixed 256 colliding PTX survivors + 4 CPU slots in rt_kernels_cleanup: 0 rehashes, exact ht_pos_plus1 preserved");
                st_check(alien_ml_ffi_destroy(st_n2) == RT_FFI_OK,
                         "W31D R10-N2 destroy clean");
            }

            /* N3: Unbounded growable deferred stuck-handle owner (> 256 handles, 0 silent drops). */
            {
                size_t before = rt_cublas_stuck_handle_count();
                size_t drop_before = rt_cublas_stuck_handle_dropped();
                bool all_ok = true;
                for (size_t i = 0; i < 260u; ++i) {
                    void *sentinel = (void *)(uintptr_t)(0x10000u + i * 8u);
                    if (!rt_cublas_defer_stuck_handle(sentinel)) all_ok = false;
                }
                size_t after = rt_cublas_stuck_handle_count();
                bool n3_ok = all_ok &&
                             after == before + 260u &&
                             rt_cublas_stuck_handle_dropped() == drop_before &&
                             rt_cublas_stuck_handle_at(before) == (void *)(uintptr_t)0x10000u &&
                             rt_cublas_stuck_handle_at(before + 255u) == (void *)(uintptr_t)(0x10000u + 255u * 8u) &&
                             rt_cublas_stuck_handle_at(before + 259u) == (void *)(uintptr_t)(0x10000u + 259u * 8u) &&
                             rt_cublas_stuck_handle_at(before + 260u) == NULL;
                st_check(n3_ok,
                         "W31D R10-N3 growable deferred stuck-handle owner retains 260+ handles with 0 silent drops");
            }

            /* N4: Tombstone-reuse ht_pos_plus1 recording in rt_kernel_ht_insert + subsequent O(1) remove. */
            RtFfiState *st_n4 = alien_ml_ffi_create("cpu", 0);
            st_check(st_n4 != NULL, "W31D R10-N4 tombstone-reuse create session");
            if (st_n4) {
                bool n4_ok = false;
                ffi_lock();
                RtState *rt_n4 = st_w31d_find_rt(st_n4);
                if (rt_n4) {
                    const uint32_t bkt = 31u;
                    bool prep_ok = true;
                    for (int i = 1; i <= 2; ++i) {
                        RtKernel *k = &rt_n4->kernels[i];
                        memset(k, 0, sizeof(*k));
                        k->in_use = true;
                        k->id = i;
                        k->is_ptx = false;
                        snprintf(k->name, sizeof(k->name), "n4");
                        k->bx = (uint32_t)i;
                        k->by = 1u;
                        k->bz = 1u;
                        memset(k->code_sha, '2', 64u);
                        k->code_sha[64] = '\0';
                        uint64_t hp = 14695981039346656037ULL;
                        uint8_t ptx_b = 0u;
                        hp = rt_fnv1a_bytes(hp, &ptx_b, sizeof(ptx_b));
                        hp = rt_fnv1a_bytes(hp, k->name, strlen(k->name) + 1u);
                        hp = rt_fnv1a_bytes(hp, &k->bx, sizeof(k->bx));
                        hp = rt_fnv1a_bytes(hp, &k->by, sizeof(k->by));
                        hp = rt_fnv1a_bytes(hp, &k->bz, sizeof(k->bz));
                        hp = rt_fnv1a_bytes(hp, &k->smem_bytes, sizeof(k->smem_bytes));
                        hp = rt_fnv1a_bytes(hp, &k->naliases, sizeof(k->naliases));
                        hp = rt_fnv1a_bytes(hp, k->code_sha, 62u);
                        bool found = false;
                        for (uint32_t s = 0; s < 65536u; ++s) {
                            uint8_t b0 = (uint8_t)(s & 0xffu), b1 = (uint8_t)((s >> 8) & 0xffu);
                            if (b0 == 0u || b1 == 0u) continue;
                            uint64_t h = (hp ^ b0) * 1099511628211ULL;
                            h = (h ^ b1) * 1099511628211ULL;
                            if (((uint32_t)h & RT_KERNEL_HASH_MASK) == bkt) {
                                k->code_sha[62] = (char)b0;
                                k->code_sha[63] = (char)b1;
                                found = true;
                                break;
                            }
                        }
                        if (!found) { prep_ok = false; break; }
                    }
                    if (prep_ok) {
                        rt_kernel_ht_insert(rt_n4, 1);
                        bool step1 = (rt_n4->kernels[1].ht_pos_plus1 == (uint16_t)(bkt + 1u) &&
                                      rt_n4->kernel_ht[bkt] == 1);
                        rt_kernel_ht_remove(rt_n4, 1);
                        bool step2 = (rt_n4->kernel_ht[bkt] == RT_KERNEL_HT_TOMB &&
                                      rt_n4->kernels[1].ht_pos_plus1 == 0u);
                        rt_n4->kernels[1].in_use = false;
                        rt_kernel_ht_insert(rt_n4, 2);
                        bool step3 = (rt_n4->kernels[2].ht_pos_plus1 == (uint16_t)(bkt + 1u) &&
                                      rt_n4->kernel_ht[bkt] == 2);
                        rt_kernel_ht_remove(rt_n4, 2);
                        bool step4 = (rt_n4->kernel_ht[bkt] == RT_KERNEL_HT_TOMB &&
                                      rt_n4->kernels[2].ht_pos_plus1 == 0u);
                        rt_n4->kernels[2].in_use = false;
                        n4_ok = step1 && step2 && step3 && step4;
                    }
                    memset(&rt_n4->kernels[1], 0, sizeof(rt_n4->kernels[1]));
                    memset(&rt_n4->kernels[2], 0, sizeof(rt_n4->kernels[2]));
                    rt_kernel_ht_rehash(rt_n4);
                    rt_kernel_free_rebuild(rt_n4);
                }
                ffi_unlock();
                st_check(n4_ok,
                         "W31D R10-N4 tombstone-reuse records exact ht_pos_plus1 and supports subsequent O(1) remove");
                st_check(alien_ml_ffi_destroy(st_n4) == RT_FFI_OK,
                         "W31D R10-N4 destroy clean");
            }
        }

        /* --- Part O (W31D R11: exhaustive stuck-capture shutdown guards, aborted-group fallback,
         * and multi-handle deferral scanning) --- */
        {
            /* O1: rt_hr_free, rt_dma_cp_free, rt_dma_free, rt_dma_cap_free via alien_ml_ffi_destroy ->
             * rt_dist_cleanup_owner -> rt_dist_close_group_ex(pg, true) with poisoned==false:
             * 0 cuMemHostUnregister, 0 cuMemFreeHost, 0 cuModuleUnload, 0 ncclCommDestroy, 1 ncclCommAbort. */
            RtFfiState *st_o1_sib = alien_ml_ffi_gpu_create("cpu", 0, 0);
            RtFfiState *st_o1 = alien_ml_ffi_gpu_create("cuda", 0, 0);
            st_check(st_o1_sib != NULL && st_o1 != NULL, "W31D R11-O1 create sibling + cuda sessions");
            if (st_o1_sib && st_o1) {
                RtDistGroup sv_pg0 = g_dist_groups[0];
                uint64_t sv_gen0 = g_dist_close_gen[0];
                RtNcclApi sv_nccl = g_nccl;
                RtNcclP2pApi sv_p2p = g_nccl_p2p;
                RtOsState sv_osg = g_osg;
                RtHrChan sv_hr0 = g_hr[0];
                RtDmaChan sv_dma0 = g_dma[0];
                RtDmaCap sv_dcap0 = g_dma_cap[0];

                void *hr_map = mmap(NULL, 4096u, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
                void *dma_map = mmap(NULL, RT_DMA_CTL_BYTES, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
                void *dma_cp_map = mmap(NULL, 4096u, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
                void *dcap_map = mmap(NULL, RT_DMA_CAP_CTL_BYTES, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
                bool maps_ok = (hr_map != MAP_FAILED && dma_map != MAP_FAILED &&
                                dma_cp_map != MAP_FAILED && dcap_map != MAP_FAILED);
                bool armed = false;
                if (maps_ok) {
                    ffi_lock();
                    RtState *rt_o1 = st_w31d_find_rt(st_o1);
                    if (rt_o1 && ffi_bind_cuda(rt_o1) == RT_FFI_OK) {
                        memset(&g_dist_groups[0], 0, sizeof(g_dist_groups[0]));
                        g_dist_groups[0].active = true;
                        g_dist_groups[0].owner = rt_o1;
                        g_dist_groups[0].pg_id = 0;
                        g_dist_groups[0].is_nccl = true;
                        g_dist_groups[0].aborted = false;
                        g_dist_groups[0].send_fd = -1;
                        g_dist_groups[0].recv_fd = -1;
                        g_dist_groups[0].nccl_comm = (ncclComm_t)(uintptr_t)0x570CF010ULL;

                        memset(&g_hr[0], 0, sizeof(g_hr[0]));
                        g_hr[0].st = rt_o1;
                        g_hr[0].state = RT_HR_READY;
                        g_hr[0].map = (uint8_t *)hr_map;
                        g_hr[0].bytes = 4096u;
                        g_hr[0].reg = true;
                        g_hr[0].stage = (void *)(uintptr_t)0x570CF011ULL;

                        memset(&g_dma[0], 0, sizeof(g_dma[0]));
                        g_dma[0].st = rt_o1;
                        g_dma[0].state = RT_DMA_READY;
                        g_dma[0].rank = 0;
                        g_dma[0].map = (uint8_t *)dma_map;
                        g_dma[0].bytes = RT_DMA_CTL_BYTES;
                        g_dma[0].reg = true;
                        g_dma[0].stage = (void *)(uintptr_t)0x570CF012ULL;
                        g_dma[0].cp_state = RT_DMA_READY;
                        g_dma[0].cp_map = (uint8_t *)dma_cp_map;
                        g_dma[0].cp_bytes = 4096u;
                        g_dma[0].cp_reg = true;

                        memset(&g_dma_cap[0], 0, sizeof(g_dma_cap[0]));
                        g_dma_cap[0].st = rt_o1;
                        g_dma_cap[0].state = RT_DMA_READY;
                        g_dma_cap[0].map = (uint8_t *)dcap_map;
                        g_dma_cap[0].bytes = RT_DMA_CAP_CTL_BYTES;
                        g_dma_cap[0].reg = true;
                        g_dma_cap[0].mod = (CUmodule)(uintptr_t)0x570CF013ULL;

                        g_osg.cuMemHostUnregister = st_w31d_mock_host_unreg;
                        g_osg.cuMemFreeHost = st_w31d_mock_host_free;
                        g_nccl.loaded = true;
                        g_nccl.ncclCommDestroy = st_w31d_mock_nccl_destroy;
                        g_nccl.ncclCommAbort = st_w31d_mock_nccl_abort;
                        g_nccl_p2p.tried = true;
                        g_nccl_p2p.ncclCommAbort = st_w31d_mock_nccl_abort;

                        g_st_w31d_host_unreg_calls = 0;
                        g_st_w31d_host_free_calls = 0;
                        g_st_w31d_mod_unload_calls = 0;
                        g_st_w31d_nccl_destroy_calls = 0;
                        g_st_w31d_nccl_abort_calls = 0;

                        rt_o1->cu.cuModuleUnload = st_w31d_mock_mod_unload;
                        rt_o1->cu.is_capturing = true;
                        rt_o1->cu.capture_stuck = true;
                        rt_o1->poisoned = false; /* isolate capture_stuck from poisoned */
                        armed = true;
                        ffi_unbind_cuda(rt_o1);
                    }
                    ffi_unlock();
                }
                int32_t d_rc = alien_ml_ffi_destroy(st_o1);
                /* Verify still-CUDA-registered host mappings stayed mapped under cap_blocked, then release test VMAs. */
                bool maps_kept = false;
                if (armed) {
                    uint8_t touch = ((volatile uint8_t *)hr_map)[0] ^ ((volatile uint8_t *)dma_map)[0] ^
                                    ((volatile uint8_t *)dma_cp_map)[0] ^ ((volatile uint8_t *)dcap_map)[0];
                    (void)touch;
                    maps_kept = true;
                }
                if (hr_map != MAP_FAILED) munmap(hr_map, 4096u);
                if (dma_map != MAP_FAILED) munmap(dma_map, RT_DMA_CTL_BYTES);
                if (dma_cp_map != MAP_FAILED) munmap(dma_cp_map, 4096u);
                if (dcap_map != MAP_FAILED) munmap(dcap_map, RT_DMA_CAP_CTL_BYTES);
                bool o1_ok = armed && maps_kept && d_rc == RT_FFI_OK &&
                             g_st_w31d_host_unreg_calls == 0 &&
                             g_st_w31d_host_free_calls == 0 &&
                             g_st_w31d_mod_unload_calls == 0 &&
                             g_st_w31d_nccl_destroy_calls == 0 &&
                             g_st_w31d_nccl_abort_calls == 1 &&
                             g_hr[0].map == NULL &&
                             g_dma[0].map == NULL &&
                             g_dma[0].cp_map == NULL &&
                             g_dma_cap[0].map == NULL;
                g_dma_cap[0] = sv_dcap0;
                g_dma[0] = sv_dma0;
                g_hr[0] = sv_hr0;
                g_osg = sv_osg;
                g_nccl_p2p = sv_p2p;
                g_nccl = sv_nccl;
                g_dist_close_gen[0] = sv_gen0;
                g_dist_groups[0] = sv_pg0;
                st_check(o1_ok,
                         "W31D R11-O1 stuck-capture rt_hr_free/rt_dma_cp_free/rt_dma_free/rt_dma_cap_free invoke 0 cuMemHostUnregister/cuMemFreeHost/cuModuleUnload/ncclCommDestroy and 1 ncclCommAbort");
                st_check(alien_ml_ffi_destroy(st_o1_sib) == RT_FFI_OK,
                         "W31D R11-O1 sibling destroy clean");
            } else {
                if (st_o1) (void)alien_ml_ffi_destroy(st_o1);
                if (st_o1_sib) (void)alien_ml_ffi_destroy(st_o1_sib);
            }

            /* O2: rt_nccl_opt_shutdown / g_nccl_pack under capture_stuck (poisoned==false):
             * 0 cuMemFreeHost, 0 cuModuleUnload, 0 cuMemFree_v2, state cleanly cleared. */
            RtFfiState *st_o2 = alien_ml_ffi_create("cuda", 0);
            st_check(st_o2 != NULL, "W31D R11-O2 create session");
            if (st_o2) {
                RtNcclPackState sv_pk = g_nccl_pack;
                bool armed = false;
                ffi_lock();
                RtState *rt_o2 = st_w31d_find_rt(st_o2);
                if (rt_o2 && ffi_bind_cuda(rt_o2) == RT_FFI_OK) {
                    memset(&g_nccl_pack, 0, sizeof(g_nccl_pack));
                    g_nccl_pack.tried = true;
                    g_nccl_pack.unsafe = false;
                    g_nccl_pack.dev_desc = (CUdeviceptr)0x570CF101ULL;
                    g_nccl_pack.host_desc = (void *)(uintptr_t)0x570CF102ULL;
                    g_nccl_pack.host_pinned = true;
                    g_nccl_pack.mod = (CUmodule)(uintptr_t)0x570CF103ULL;
                    g_nccl_pack.cuMemFreeHost = st_w31d_mock_host_free;
                    g_st_w31d_host_free_calls = 0;
                    g_st_w31d_mod_unload_calls = 0;
                    g_st_w31d_synth_free_calls = 0;
                    rt_o2->cu.cuModuleUnload = st_w31d_mock_mod_unload;
                    rt_o2->cu.cuMemFree_v2 = st_w31d_synth_free;
                    rt_o2->cu.is_capturing = true;
                    rt_o2->cu.capture_stuck = true;
                    rt_o2->poisoned = false;
                    armed = true;
                    ffi_unbind_cuda(rt_o2);
                }
                ffi_unlock();
                int32_t d_rc = alien_ml_ffi_destroy(st_o2);
                bool o2_ok = armed && d_rc == RT_FFI_OK &&
                             g_st_w31d_host_free_calls == 0 &&
                             g_st_w31d_mod_unload_calls == 0 &&
                             g_st_w31d_synth_free_calls == 0 &&
                             g_nccl_pack.host_desc == NULL &&
                             g_nccl_pack.mod == NULL &&
                             g_nccl_pack.dev_desc == 0;
                g_nccl_pack = sv_pk;
                st_check(o2_ok,
                         "W31D R11-O2 stuck-capture rt_nccl_opt_shutdown invokes 0 cuMemFreeHost, 0 cuModuleUnload, 0 cuMemFree_v2");
            }

            /* O3: rt_fx_shutdown + rt_cuda_cast_unbind under capture_stuck (poisoned==false):
             * 0 cuMemFreeHost, 0 cuModuleUnload, 0 cuMemFree_v2, entries cleanly cleared. */
            RtFfiState *st_o3 = alien_ml_ffi_create("cuda", 0);
            st_check(st_o3 != NULL, "W31D R11-O3 create session");
            if (st_o3) {
                RtFxState sv_fx = g_fx;
                bool armed = false;
                RtState *rt_o3_ptr = NULL;
                int cast_slot = -1;
                ffi_lock();
                RtState *rt_o3 = st_w31d_find_rt(st_o3);
                if (rt_o3 && ffi_bind_cuda(rt_o3) == RT_FFI_OK) {
                    rt_o3_ptr = rt_o3;
                    memset(&g_fx, 0, sizeof(g_fx));
                    g_fx.dbuf = (CUdeviceptr)0x570CF201ULL;
                    g_fx.vd_host = (void *)(uintptr_t)0x570CF202ULL;
                    g_fx.hbuf = (void *)(uintptr_t)0x570CF203ULL;
                    g_fx.hbuf_pinned = true;
                    g_fx.mod = (CUmodule)(uintptr_t)0x570CF204ULL;
                    g_fx.cuMemFreeHost = st_w31d_mock_host_free;
                    pthread_mutex_lock(&g_rt_cuda_cast_mu);
                    for (int ci = 0; ci < RT_CUDA_CAST_ENTS; ++ci) {
                        if (g_rt_cuda_cast[ci].st == rt_o3 && g_rt_cuda_cast[ci].mod != NULL) {
                            cast_slot = ci;
                            break;
                        }
                    }
                    if (cast_slot < 0) {
                        for (int ci = 0; ci < RT_CUDA_CAST_ENTS; ++ci) {
                            if (g_rt_cuda_cast[ci].st == NULL) {
                                g_rt_cuda_cast[ci].st = rt_o3;
                                g_rt_cuda_cast[ci].ctx = rt_o3->cu.ctx;
                                g_rt_cuda_cast[ci].mod = (CUmodule)(uintptr_t)0x570CF205ULL;
                                cast_slot = ci;
                                break;
                            }
                        }
                    }
                    pthread_mutex_unlock(&g_rt_cuda_cast_mu);
                    g_st_w31d_host_free_calls = 0;
                    g_st_w31d_mod_unload_calls = 0;
                    g_st_w31d_synth_free_calls = 0;
                    rt_o3->cu.cuModuleUnload = st_w31d_mock_mod_unload;
                    rt_o3->cu.cuMemFree_v2 = st_w31d_synth_free;
                    rt_o3->cu.is_capturing = true;
                    rt_o3->cu.capture_stuck = true;
                    rt_o3->poisoned = false;
                    armed = (cast_slot >= 0);
                    ffi_unbind_cuda(rt_o3);
                }
                ffi_unlock();
                int32_t d_rc = alien_ml_ffi_destroy(st_o3);
                bool cast_cleared = false;
                if (cast_slot >= 0) {
                    pthread_mutex_lock(&g_rt_cuda_cast_mu);
                    cast_cleared = (g_rt_cuda_cast[cast_slot].st != rt_o3_ptr &&
                                    g_rt_cuda_cast[cast_slot].mod == NULL);
                    pthread_mutex_unlock(&g_rt_cuda_cast_mu);
                }
                bool o3_ok = armed && d_rc == RT_FFI_OK &&
                             g_st_w31d_host_free_calls == 0 &&
                             g_st_w31d_mod_unload_calls == 0 &&
                             g_st_w31d_synth_free_calls == 0 &&
                             g_fx.vd_host == NULL &&
                             g_fx.hbuf == NULL &&
                             g_fx.mod == NULL &&
                             cast_cleared;
                g_fx = sv_fx;
                st_check(o3_ok,
                         "W31D R11-O3 stuck-capture rt_fx_shutdown + rt_cuda_cast_unbind invoke 0 cuMemFreeHost, 0 cuModuleUnload, 0 cuMemFree_v2");
            }

            /* O4: rt_dist_close_group_ex(pg, false) with pg->aborted==true and g_nccl.ncclCommAbort==NULL:
             * (a) fallback abort unavailable -> 0 ncclCommDestroy, quarantines comm into deferred owner;
             * (b) fallback abort available -> 1 ncclCommAbort, 0 ncclCommDestroy. */
            {
                RtDistGroup sv_pg0 = g_dist_groups[0];
                uint64_t sv_gen0 = g_dist_close_gen[0];
                RtNcclApi sv_nccl = g_nccl;
                RtNcclP2pApi sv_p2p = g_nccl_p2p;

                void *comm_a = calloc(1, 32u);
                size_t before_a = rt_cublas_stuck_handle_count();
                memset(&g_dist_groups[0], 0, sizeof(g_dist_groups[0]));
                g_dist_groups[0].active = true;
                g_dist_groups[0].is_nccl = true;
                g_dist_groups[0].aborted = true;
                g_dist_groups[0].send_fd = -1;
                g_dist_groups[0].recv_fd = -1;
                g_dist_groups[0].nccl_comm = (ncclComm_t)comm_a;
                g_nccl.loaded = true;
                g_nccl.ncclCommDestroy = st_w31d_mock_nccl_destroy;
                g_nccl.ncclCommAbort = NULL;
                g_nccl_p2p.tried = true;
                g_nccl_p2p.ncclCommAbort = NULL;
                g_st_w31d_nccl_destroy_calls = 0;
                g_st_w31d_nccl_abort_calls = 0;
                if (comm_a) rt_dist_close_group_ex(&g_dist_groups[0], false);
                size_t after_a = rt_cublas_stuck_handle_count();
                bool found_a = false;
                for (size_t idx = before_a; idx < after_a; ++idx) {
                    if (rt_cublas_stuck_handle_at(idx) == comm_a) {
                        found_a = true;
                        break;
                    }
                }
                bool o4a_ok = comm_a != NULL &&
                              g_st_w31d_nccl_destroy_calls == 0 &&
                              g_st_w31d_nccl_abort_calls == 0 &&
                              !g_dist_groups[0].active &&
                              g_dist_groups[0].nccl_comm == NULL &&
                              found_a;

                memset(&g_dist_groups[0], 0, sizeof(g_dist_groups[0]));
                g_dist_groups[0].active = true;
                g_dist_groups[0].is_nccl = true;
                g_dist_groups[0].aborted = true;
                g_dist_groups[0].send_fd = -1;
                g_dist_groups[0].recv_fd = -1;
                g_dist_groups[0].nccl_comm = (ncclComm_t)(uintptr_t)0x570CF302ULL;
                g_nccl.loaded = true;
                g_nccl.ncclCommDestroy = st_w31d_mock_nccl_destroy;
                g_nccl.ncclCommAbort = NULL;
                g_nccl_p2p.tried = true;
                g_nccl_p2p.ncclCommAbort = st_w31d_mock_nccl_abort;
                g_st_w31d_nccl_destroy_calls = 0;
                g_st_w31d_nccl_abort_calls = 0;
                rt_dist_close_group_ex(&g_dist_groups[0], false);
                bool o4b_ok = g_st_w31d_nccl_destroy_calls == 0 &&
                              g_st_w31d_nccl_abort_calls == 1 &&
                              !g_dist_groups[0].active &&
                              g_dist_groups[0].nccl_comm == NULL;

                /* O4c: lazy rt_nccl_p2p_abort_fn lookup with tried==false invokes rt_nccl_p2p_resolve(NULL). */
                void *self_dl = dlopen(NULL, RTLD_LAZY);
                void *comm_c = calloc(1, 32u);
                size_t before_c = rt_cublas_stuck_handle_count();
                memset(&g_dist_groups[0], 0, sizeof(g_dist_groups[0]));
                g_dist_groups[0].active = true;
                g_dist_groups[0].is_nccl = true;
                g_dist_groups[0].aborted = true;
                g_dist_groups[0].send_fd = -1;
                g_dist_groups[0].recv_fd = -1;
                g_dist_groups[0].nccl_comm = (ncclComm_t)comm_c;
                g_nccl.loaded = true;
                g_nccl.dl_handle = self_dl;
                g_nccl.ncclCommDestroy = st_w31d_mock_nccl_destroy;
                g_nccl.ncclCommAbort = NULL;
                memset(&g_nccl_p2p, 0, sizeof(g_nccl_p2p));
                g_nccl_p2p.tried = false;
                g_st_w31d_nccl_destroy_calls = 0;
                g_st_w31d_nccl_abort_calls = 0;
                if (comm_c && self_dl) rt_dist_close_group_ex(&g_dist_groups[0], false);
                size_t after_c = rt_cublas_stuck_handle_count();
                bool found_c = false;
                for (size_t idx = before_c; idx < after_c; ++idx) {
                    if (rt_cublas_stuck_handle_at(idx) == comm_c) {
                        found_c = true;
                        break;
                    }
                }
                bool o4c_ok = comm_c != NULL && self_dl != NULL &&
                              g_nccl_p2p.tried == true &&
                              g_st_w31d_nccl_destroy_calls == 0 &&
                              !g_dist_groups[0].active &&
                              g_dist_groups[0].nccl_comm == NULL &&
                              found_c;
                if (self_dl) dlclose(self_dl);

                g_nccl_p2p = sv_p2p;
                g_nccl = sv_nccl;
                g_dist_close_gen[0] = sv_gen0;
                g_dist_groups[0] = sv_pg0;
                st_check(o4a_ok && o4b_ok && o4c_ok,
                         "W31D R11-O4 rt_dist_close_group_ex(pg,false) with pg->aborted==true never calls ncclCommDestroy (lazy resolve + fallback abort or quarantine)");
            }

            /* O5: rt_p2p_ar_unload_mod with bf16_cast_mod!=NULL + simultaneous cuBLAS handle & NCCL comm
             * under capture_stuck (poisoned==false): 0 cuModuleUnload, 0 cublasDestroy_v2, 0 ncclCommDestroy,
             * and both comm + cuBLAS handle present in [before, after). */
            RtFfiState *st_o5 = alien_ml_ffi_create("cuda", 0);
            st_check(st_o5 != NULL, "W31D R11-O5 create session");
            if (st_o5) {
                RtDistGroup sv_pg0 = g_dist_groups[0];
                uint64_t sv_gen0 = g_dist_close_gen[0];
                RtNcclApi sv_nccl = g_nccl;
                RtNcclP2pApi sv_p2p = g_nccl_p2p;
                void *comm_o5 = calloc(1, 32u);
                void *cb_o5 = calloc(1, 32u);
                size_t before_o5 = rt_cublas_stuck_handle_count();
                bool armed = false;
                ffi_lock();
                RtState *rt_o5 = st_w31d_find_rt(st_o5);
                if (rt_o5 && comm_o5 && cb_o5 && ffi_bind_cuda(rt_o5) == RT_FFI_OK) {
                    memset(&g_dist_groups[0], 0, sizeof(g_dist_groups[0]));
                    g_dist_groups[0].active = true;
                    g_dist_groups[0].owner = rt_o5;
                    g_dist_groups[0].pg_id = 0;
                    g_dist_groups[0].is_nccl = true;
                    g_dist_groups[0].aborted = false;
                    g_dist_groups[0].send_fd = -1;
                    g_dist_groups[0].recv_fd = -1;
                    g_dist_groups[0].nccl_comm = (ncclComm_t)comm_o5;
                    g_nccl.loaded = true;
                    g_nccl.ncclCommDestroy = st_w31d_mock_nccl_destroy;
                    g_nccl.ncclCommAbort = NULL;
                    g_nccl_p2p.tried = true;
                    g_nccl_p2p.ncclCommAbort = NULL;
                    g_nccl_p2p.p2p_mod = (CUmodule)(uintptr_t)0x570CF401ULL;
                    g_nccl_p2p.bf16_cast_mod = (CUmodule)(uintptr_t)0x570CF402ULL;
                    if (rt_o5->cublas.loaded && rt_o5->cublas.handle && rt_o5->cublas.cublasDestroy_v2) {
                        (void)rt_o5->cublas.cublasDestroy_v2(rt_o5->cublas.handle);
                    }
                    rt_o5->cublas.loaded = true;
                    rt_o5->cublas.handle = (cublasHandle_t)cb_o5;
                    rt_o5->cublas.cublasDestroy_v2 = st_w31d_mock_cublas_destroy;
                    rt_o5->cu.cuModuleUnload = st_w31d_mock_mod_unload;
                    g_st_w31d_mod_unload_calls = 0;
                    g_st_w31d_nccl_destroy_calls = 0;
                    g_st_w31d_cublas_destroy_calls = 0;
                    rt_o5->cu.is_capturing = true;
                    rt_o5->cu.capture_stuck = true;
                    rt_o5->poisoned = false;
                    armed = true;
                    ffi_unbind_cuda(rt_o5);
                }
                ffi_unlock();
                int32_t d_rc = alien_ml_ffi_destroy(st_o5);
                if (!armed) {
                    free(comm_o5);
                    free(cb_o5);
                }
                size_t after_o5 = rt_cublas_stuck_handle_count();
                bool found_comm5 = false, found_cb5 = false;
                for (size_t idx = before_o5; idx < after_o5; ++idx) {
                    void *h = rt_cublas_stuck_handle_at(idx);
                    if (h == comm_o5) found_comm5 = true;
                    if (h == cb_o5) found_cb5 = true;
                }
                bool o5_ok = armed && d_rc == RT_FFI_OK &&
                             g_st_w31d_mod_unload_calls == 0 &&
                             g_st_w31d_nccl_destroy_calls == 0 &&
                             g_st_w31d_cublas_destroy_calls == 0 &&
                             g_nccl_p2p.p2p_mod == NULL &&
                             g_nccl_p2p.bf16_cast_mod == NULL &&
                             found_comm5 && found_cb5;
                g_nccl_p2p = sv_p2p;
                g_nccl = sv_nccl;
                g_dist_close_gen[0] = sv_gen0;
                g_dist_groups[0] = sv_pg0;
                st_check(o5_ok,
                         "W31D R11-O5 rt_p2p_ar_unload_mod bf16_cast_mod + simultaneous cuBLAS/NCCL deferral under capture_stuck");
            }

            /* O6: rt_llama3_kernels_destroy + rt_l3pp_close + rt_llama3_close (direct rollback AND
             * alien_ml_ffi_destroy paths) under stuck capture: 0 cuModuleUnload, 0 cuMemFree_v2,
             * 0 cuEventDestroy_v2, 0 cuStreamDestroy_v2, and modules deferred. */
            {
                for (int pass = 0; pass < 2; ++pass) {
                    RtFfiState *st_o6 = alien_ml_ffi_create("cuda", 0);
                    st_check(st_o6 != NULL, pass == 0 ? "W31D R12-O6a create session (rollback)"
                                                      : "W31D R12-O6b create session (destroy)");
                    if (!st_o6) continue;
                    void *kmod = calloc(1, 32u);
                    void *pmod = calloc(1, 32u);
                    void *pev0 = calloc(1, 32u);
                    void *tev0 = calloc(1, 32u);
                    void *cev0 = calloc(1, 32u);
                    void *ovs = calloc(1, 32u);
                    void *ove0 = calloc(1, 32u);
                    void *ctl0 = calloc(1, 32u);
                    void *cmp0 = calloc(1, 32u);
                    RtLlama3Model *lm = (RtLlama3Model *)calloc(1, sizeof(*lm));
                    RtL3pp *pp = (RtL3pp *)calloc(1, sizeof(*pp));
                    size_t before_o6 = rt_cublas_stuck_handle_count();
                    bool armed = false;
                    int mu_calls = -1, mf_calls = -1, ev_calls = -1, st_calls = -1, ed_calls = -1;
                    ffi_lock();
                    RtState *rt_o6 = st_w31d_find_rt(st_o6);
                    if (rt_o6 && kmod && pmod && pev0 && tev0 && cev0 && ovs && ove0 && ctl0 && cmp0 && lm && pp &&
                        ffi_bind_cuda(rt_o6) == RT_FFI_OK) {
                        lm->shape.layers = 1;
                        lm->control = (CUgraphExec)ctl0;
                        lm->layer[0].compute[0] = (CUgraphExec)cmp0;
                        lm->kernels.mod = (CUmodule)kmod;
                        lm->final_norm = (CUdeviceptr)0x570CF601ULL;
                        lm->timing[0][0] = (CUevent)tev0;
                        lm->control_ev[0] = (CUevent)cev0;
                        lm->ov_stream = (CUstream)ovs;
                        lm->ov_ev[0] = (CUevent)ove0;
                        pp->W = 1;
                        pp->per = 0;
                        pp->part = (CUdeviceptr)0x570CF602ULL;
                        pp->ev[0] = (CUevent)pev0;
                        pp->mod = (CUmodule)pmod;
                        lm->pp = pp;
                        rt_o6->llama3_model = lm;
                        rt_o6->cu.cuModuleUnload = st_w31d_mock_mod_unload;
                        rt_o6->cu.cuMemFree_v2 = st_w31d_synth_free;
                        rt_o6->cu.cuEventDestroy_v2 = st_w31d_mock_ev_destroy;
                        rt_o6->cu.cuStreamDestroy_v2 = st_w31d_mock_stream_destroy;
                        rt_o6->cu.cuGraphExecDestroy = st_w31d_synth_exec_destroy;
                        rt_o6->poisoned = true;
                        rt_o6->cu.is_capturing = true;
                        rt_o6->cu.capture_stuck = true;
                        g_st_w31d_mod_unload_calls = 0;
                        g_st_w31d_synth_free_calls = 0;
                        g_st_w31d_ev_destroy_calls = 0;
                        g_st_w31d_stream_destroy_calls = 0;
                        g_st_w31d_exec_destroy_calls = 0;
                        armed = true;
                        if (pass == 0) {
                            rt_llama3_close(rt_o6);
                            mu_calls = g_st_w31d_mod_unload_calls;
                            mf_calls = g_st_w31d_synth_free_calls;
                            ev_calls = g_st_w31d_ev_destroy_calls;
                            st_calls = g_st_w31d_stream_destroy_calls;
                            ed_calls = g_st_w31d_exec_destroy_calls;
                        }
                        ffi_unbind_cuda(rt_o6);
                    }
                    ffi_unlock();
                    int32_t d_rc = alien_ml_ffi_destroy(st_o6);
                    if (pass == 1 && armed) {
                        mu_calls = g_st_w31d_mod_unload_calls;
                        mf_calls = g_st_w31d_synth_free_calls;
                        ev_calls = g_st_w31d_ev_destroy_calls;
                        st_calls = g_st_w31d_stream_destroy_calls;
                        ed_calls = g_st_w31d_exec_destroy_calls;
                    }
                    if (!armed) {
                        free(pp); free(lm); free(kmod); free(pmod);
                        free(pev0); free(tev0); free(cev0); free(ovs); free(ove0); free(ctl0); free(cmp0);
                    }
                    size_t after_o6 = rt_cublas_stuck_handle_count();
                    bool fk = false, fp = false, fpe = false, fte = false, fce = false, fos = false, foe = false;
                    bool fctl = false, fcmp = false;
                    for (size_t idx = before_o6; idx < after_o6; ++idx) {
                        void *h = rt_cublas_stuck_handle_at(idx);
                        if (h == ctl0) fctl = true;
                        if (h == cmp0) fcmp = true;
                        if (h == kmod) fk = true;
                        if (h == pmod) fp = true;
                        if (h == pev0) fpe = true;
                        if (h == tev0) fte = true;
                        if (h == cev0) fce = true;
                        if (h == ovs) fos = true;
                        if (h == ove0) foe = true;
                    }
                    st_check(armed && d_rc == RT_FFI_OK &&
                                 mu_calls == 0 && mf_calls == 0 && ev_calls == 0 && st_calls == 0 && ed_calls == 0 &&
                                 fk && fp && fpe && fte && fce && fos && foe && fctl && fcmp,
                             pass == 0 ? "W31D R12-O6a direct rt_llama3_close rollback under stuck capture invokes 0 unload/free/destroy and defers modules+events+stream+graph execs"
                                       : "W31D R12-O6b alien_ml_ffi_destroy llama3 under stuck capture invokes 0 unload/free/destroy and defers modules+events+stream+graph execs");
                }
            }

            /* O7: PLAN_FREE + rt_plan_free_with_cg under poisoned==false, capture_stuck==true:
             * PLAN_FREE rejects with ERR_CAPTURE; rt_plan_free_with_cg returns false with
             * 0 cuGraphExecDestroy, 0 cuMemFree_v2, 0 cuStreamSynchronize, 0 cuEventDestroy_v2. */
            {
                RtFfiState *st_o7 = alien_ml_ffi_create("cuda", 0);
                st_check(st_o7 != NULL, "W31D R12-O7 create session");
                if (st_o7) {
                    uint64_t pid7 = st_op(st_o7, "V1 1 PLAN_CREATE_INLINE INPUTS 2;OUTPUTS 1 0;NOPS 1;EW_BINARY add p:0 p:1");
                    void *exec7 = calloc(1, 32u);
                    void *aev7 = calloc(1, 32u);
                    RtCudaScratch *dsc7 = (RtCudaScratch *)calloc(1, sizeof(*dsc7));
                    size_t before_o7 = rt_cublas_stuck_handle_count();
                    bool armed = false, rpc_rejected = false, free_clean = true;
                    int ed_calls = -1, mf_calls = -1, ss_calls = -1, ev_calls = -1;
                    ffi_lock();
                    RtState *rt_o7 = st_w31d_find_rt(st_o7);
                    RtCompiledPlan *pl7 = (rt_o7 && pid7 > 0) ? rt_plan_lookup(rt_o7, (int)pid7) : NULL;
                    if (rt_o7 && pl7 && exec7 && aev7 && dsc7 && ffi_bind_cuda(rt_o7) == RT_FFI_OK) {
                        rt_plan_cg_set_exec(rt_o7, pl7, (CUgraphExec)exec7);
                        pl7->cg_async_ev = (CUevent)aev7;
                        pl7->cg_async_pending = true;
                        pl7->cg_async_stream = rt_o7->cu.stream;
                        pl7->cg_n_in = 1;
                        pl7->cg_in_bufs[0].dev_ptr = (CUdeviceptr)0x570CF701ULL;
                        dsc7->ptr = (CUdeviceptr)0x570CF702ULL;
                        dsc7->bytes = 256u;
                        pl7->ops[0].dscratch = dsc7;
                        rt_o7->poisoned = false;
                        rt_o7->cu.is_capturing = false;
                        rt_o7->cu.capture_stuck = true;
                        armed = true;
                        ffi_unbind_cuda(rt_o7);
                    }
                    ffi_unlock();
                    if (armed) {
                        char pf_cmd[64];
                        snprintf(pf_cmd, sizeof(pf_cmd), "V1 2 PLAN_FREE %llu", (unsigned long long)pid7);
                        rpc_rejected = (st_rpc(st_o7, pf_cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                                        strstr(resp, "ERR_CAPTURE") != NULL);
                        ffi_lock();
                        rt_o7 = st_w31d_find_rt(st_o7);
                        pl7 = rt_o7 ? rt_plan_lookup(rt_o7, (int)pid7) : NULL;
                        if (rt_o7 && pl7 && ffi_bind_cuda(rt_o7) == RT_FFI_OK) {
                            rt_o7->plans[(int)pid7 & (RT_MAX_PLANS - 1)] = NULL;
                            rt_o7->cu.cuGraphExecDestroy = st_w31d_synth_exec_destroy;
                            rt_o7->cu.cuMemFree_v2 = st_w31d_synth_free;
                            rt_o7->cu.cuStreamSynchronize = st_w31d_count_stream_sync;
                            rt_o7->cu.cuEventDestroy_v2 = st_w31d_mock_ev_destroy;
                            g_st_w31d_orig_stream_sync = NULL;
                            g_st_w31d_exec_destroy_calls = 0;
                            g_st_w31d_synth_free_calls = 0;
                            g_st_w31d_stream_sync_calls = 0;
                            g_st_w31d_ev_destroy_calls = 0;
                            rt_o7->poisoned = false;
                            rt_o7->cu.is_capturing = true;
                            rt_o7->cu.capture_stuck = true;
                            free_clean = rt_plan_free_with_cg(rt_o7, pl7);
                            ed_calls = g_st_w31d_exec_destroy_calls;
                            mf_calls = g_st_w31d_synth_free_calls;
                            ss_calls = g_st_w31d_stream_sync_calls;
                            ev_calls = g_st_w31d_ev_destroy_calls;
                            ffi_unbind_cuda(rt_o7);
                        }
                        ffi_unlock();
                    }
                    int32_t d_rc = alien_ml_ffi_destroy(st_o7);
                    if (!armed) {
                        free(exec7); free(aev7); free(dsc7);
                    }
                    size_t after_o7 = rt_cublas_stuck_handle_count();
                    bool fex = false, fev = false;
                    for (size_t idx = before_o7; idx < after_o7; ++idx) {
                        void *h = rt_cublas_stuck_handle_at(idx);
                        if (h == exec7) fex = true;
                        if (h == aev7) fev = true;
                    }
                    st_check(armed && rpc_rejected && !free_clean && d_rc == RT_FFI_OK &&
                                 ed_calls == 0 && mf_calls == 0 && ss_calls == 0 && ev_calls == 0 &&
                                 fex && fev,
                             "W31D R12-O7 PLAN_FREE + rt_plan_free_with_cg under poisoned=false capture_stuck=true invokes 0 exec_destroy/memfree/sync/ev_destroy");
                }
            }

            /* O8: direct rt_cuda_unload_mod_safe under capture_stuck + rt_cuda_shutdown ev/stream guards. */
            {
                RtFfiState *st_o8 = alien_ml_ffi_create("cuda", 0);
                st_check(st_o8 != NULL, "W31D R12-O8 create session");
                if (st_o8) {
                    void *mod8 = calloc(1, 32u);
                    void *evs8 = calloc(1, 32u);
                    void *evp8 = calloc(1, 32u);
                    void *evr8 = calloc(1, 32u);
                    void *nv_ev8 = calloc(1, 32u);
                    void *nv_st8 = calloc(1, 32u);
                    size_t before_o8 = rt_cublas_stuck_handle_count();
                    bool armed = false, mod_cleared = false;
                    int direct_mu = -1, shut_mu = -1, shut_ev = -1, shut_st = -1, shut_mf = -1;
                    CUstream orig_st8 = NULL;
                    void *dlh8 = NULL;
                    ffi_lock();
                    RtState *rt_o8 = st_w31d_find_rt(st_o8);
                    if (rt_o8 && mod8 && evs8 && evp8 && evr8 && nv_ev8 && nv_st8 &&
                        ffi_bind_cuda(rt_o8) == RT_FFI_OK) {
                        if (rt_o8->cu.ev_start && rt_o8->cu.cuEventDestroy_v2) {
                            (void)rt_o8->cu.cuEventDestroy_v2(rt_o8->cu.ev_start);
                            rt_o8->cu.ev_start = NULL;
                        }
                        if (rt_o8->cu.ev_stop && rt_o8->cu.cuEventDestroy_v2) {
                            (void)rt_o8->cu.cuEventDestroy_v2(rt_o8->cu.ev_stop);
                            rt_o8->cu.ev_stop = NULL;
                        }
                        rt_o8->cu.ev_start = (CUevent)evs8;
                        rt_o8->cu.ev_stop = (CUevent)evp8;
                        rt_o8->cu.cap_rejoin_ev = (CUevent)evr8;
                        rt_o8->cu.nvfp4_deq_done[0] = (CUevent)nv_ev8;
                        rt_o8->cu.nvfp4_aux_stream = (CUstream)nv_st8;
                        orig_st8 = rt_o8->cu.stream;
                        dlh8 = rt_o8->cu.dl_handle;
                        rt_o8->cu.cuModuleUnload = st_w31d_mock_mod_unload;
                        rt_o8->cu.cuEventDestroy_v2 = st_w31d_mock_ev_destroy;
                        rt_o8->cu.cuStreamDestroy_v2 = st_w31d_mock_stream_destroy;
                        rt_o8->cu.cuMemFree_v2 = st_w31d_synth_free;
                        rt_o8->cu.is_capturing = true;
                        rt_o8->cu.capture_stuck = true;
                        rt_o8->poisoned = false;
                        g_st_w31d_mod_unload_calls = 0;
                        CUmodule mtmp = (CUmodule)mod8;
                        rt_cuda_unload_mod_safe(rt_o8, &mtmp);
                        mod_cleared = (mtmp == NULL);
                        direct_mu = g_st_w31d_mod_unload_calls;
                        g_st_w31d_mod_unload_calls = 0;
                        g_st_w31d_ev_destroy_calls = 0;
                        g_st_w31d_stream_destroy_calls = 0;
                        g_st_w31d_synth_free_calls = 0;
                        armed = true;
                        ffi_unbind_cuda(rt_o8);
                    }
                    ffi_unlock();
                    int32_t d_rc = alien_ml_ffi_destroy(st_o8);
                    if (armed) {
                        shut_mu = g_st_w31d_mod_unload_calls;
                        shut_ev = g_st_w31d_ev_destroy_calls;
                        shut_st = g_st_w31d_stream_destroy_calls;
                        shut_mf = g_st_w31d_synth_free_calls;
                    } else {
                        free(mod8); free(evs8); free(evp8); free(evr8); free(nv_ev8); free(nv_st8);
                    }
                    size_t after_o8 = rt_cublas_stuck_handle_count();
                    bool fm = false, fs = false, fp = false, fr = false, fnve = false, fnvs = false, fmain = false;
                    bool fdl = false;
                    for (size_t idx = before_o8; idx < after_o8; ++idx) {
                        void *h = rt_cublas_stuck_handle_at(idx);
                        if (dlh8 && h == dlh8) fdl = true;
                        if (h == mod8) fm = true;
                        if (h == evs8) fs = true;
                        if (h == evp8) fp = true;
                        if (h == evr8) fr = true;
                        if (h == nv_ev8) fnve = true;
                        if (h == nv_st8) fnvs = true;
                        if (h == (void *)orig_st8) fmain = true;
                    }
                    st_check(armed && mod_cleared && d_rc == RT_FFI_OK &&
                                 direct_mu == 0 && shut_mu == 0 && shut_ev == 0 && shut_st == 0 && shut_mf == 0 &&
                                 fm && fs && fp && fr && fnve && fnvs && fmain && dlh8 != NULL && fdl,
                             "W31D R12-O8 rt_cuda_unload_mod_safe + rt_cuda_shutdown ev/stream guards under capture_stuck invoke 0 unload/destroy/free and defer handles + the libcuda dl_handle");
                }
            }
        }

        /* --- Part P (W31D R13: resource-free PLAN_FREE mid-capture, live graph exec ownership at stuck
         * shutdown, Llama-3 graph exec deferral, P2P order event + registered SHM under stuck capture) --- */
        {
            /* P1: a plan holding no CUDA resource is released mid-capture (healthy and stuck) without
             * poisoning the session or aborting the capture; a plan holding CUDA resources still guards. */
            RtFfiState *st_p1 = alien_ml_ffi_create("cuda", 0);
            st_check(st_p1 != NULL, "W31D R13-P1 create session");
            if (st_p1) {
                const char *pc = "V1 1 PLAN_CREATE_INLINE INPUTS 2;OUTPUTS 1 0;NOPS 1;EW_BINARY add p:0 p:1";
                uint64_t pid_h = st_op(st_p1, pc);
                uint64_t pid_s = st_op(st_p1, pc);
                uint64_t pid_c = st_op(st_p1, pc);
                uint64_t pid_d = st_op(st_p1, pc);
                void *exec_c = calloc(1, 32u), *aev_c = calloc(1, 32u);
                void *exec_d = calloc(1, 32u), *aev_d = calloc(1, 32u);
                RtCudaScratch *dsc_d = (RtCudaScratch *)calloc(1, sizeof(*dsc_d));
                bool host_only = false, armed = false;
                ffi_lock();
                RtState *rt_p1 = st_w31d_find_rt(st_p1);
                RtCompiledPlan *pl_h = (rt_p1 && pid_h) ? rt_plan_lookup(rt_p1, (int)pid_h) : NULL;
                RtCompiledPlan *pl_s = (rt_p1 && pid_s) ? rt_plan_lookup(rt_p1, (int)pid_s) : NULL;
                RtCompiledPlan *pl_c = (rt_p1 && pid_c) ? rt_plan_lookup(rt_p1, (int)pid_c) : NULL;
                RtCompiledPlan *pl_d = (rt_p1 && pid_d) ? rt_plan_lookup(rt_p1, (int)pid_d) : NULL;
                if (pl_h && pl_s && pl_c && pl_d && exec_c && aev_c && exec_d && aev_d && dsc_d &&
                    ffi_bind_cuda(rt_p1) == RT_FFI_OK) {
                    host_only = !rt_plan_holds_cuda(pl_h) && !rt_plan_holds_cuda(pl_s) &&
                                !rt_plan_holds_cuda(pl_c) && !rt_plan_holds_cuda(pl_d);
                    rt_plan_cg_set_exec(rt_p1, pl_c, (CUgraphExec)exec_c);
                    pl_c->cg_async_ev = (CUevent)aev_c;
                    rt_plan_cg_set_exec(rt_p1, pl_d, (CUgraphExec)exec_d);
                    pl_d->cg_async_ev = (CUevent)aev_d;
                    pl_d->cg_n_in = 1;
                    pl_d->cg_in_bufs[0].dev_ptr = (CUdeviceptr)0x570CFD01ULL;
                    dsc_d->ptr = (CUdeviceptr)0x570CFD02ULL;
                    dsc_d->bytes = 256u;
                    pl_d->ops[0].dscratch = dsc_d;
                    armed = rt_plan_holds_cuda(pl_c) && rt_plan_holds_cuda(pl_d);
                    ffi_unbind_cuda(rt_p1);
                }
                ffi_unlock();
                size_t before_p1 = rt_cublas_stuck_handle_count();
                char pcmd[96];
                /* P1a: healthy capture + PLAN_FREE of the resource-free plan replies OK; the capture survives. */
                bool begin_ok = armed && st_rpc(st_p1, "V1 2 CGRAPH_BEGIN", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                                strncmp(resp, "OK ", 3) == 0;
                snprintf(pcmd, sizeof(pcmd), "V1 3 PLAN_FREE %llu", (unsigned long long)pid_h);
                bool free_ok = begin_ok && st_rpc(st_p1, pcmd, resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                               strncmp(resp, "OK ", 3) == 0;
                bool cap_alive = false;
                /* P1b: direct rt_plan_free_with_cg of a resource-holding plan inside the same healthy capture
                 * keeps the guard: returns false, 0 driver destroy/free/sync calls, exec and event deferred. */
                bool d_clean = true, d_unpoisoned = false;
                int d_ed = -1, d_mf = -1, d_ss = -1, d_ev = -1;
                ffi_lock();
                rt_p1 = st_w31d_find_rt(st_p1);
                if (rt_p1 && free_ok && ffi_bind_cuda(rt_p1) == RT_FFI_OK) {
                    cap_alive = rt_p1->cu.is_capturing && !rt_p1->cu.capture_stuck && !rt_p1->poisoned &&
                                rt_plan_lookup(rt_p1, (int)pid_h) == NULL;
                    CUresult (*sv_ed)(CUgraphExec) = rt_p1->cu.cuGraphExecDestroy;
                    CUresult (*sv_mf)(CUdeviceptr) = rt_p1->cu.cuMemFree_v2;
                    CUresult (*sv_ss)(CUstream) = rt_p1->cu.cuStreamSynchronize;
                    CUresult (*sv_ev)(CUevent) = rt_p1->cu.cuEventDestroy_v2;
                    rt_p1->cu.cuGraphExecDestroy = st_w31d_synth_exec_destroy;
                    rt_p1->cu.cuMemFree_v2 = st_w31d_synth_free;
                    g_st_w31d_orig_stream_sync = NULL;
                    rt_p1->cu.cuStreamSynchronize = st_w31d_count_stream_sync;
                    rt_p1->cu.cuEventDestroy_v2 = st_w31d_mock_ev_destroy;
                    g_st_w31d_exec_destroy_calls = 0;
                    g_st_w31d_synth_free_calls = 0;
                    g_st_w31d_stream_sync_calls = 0;
                    g_st_w31d_ev_destroy_calls = 0;
                    rt_p1->plans[(int)pid_d & (RT_MAX_PLANS - 1)] = NULL;
                    rt_p1->plan_mmap[(int)pid_d & (RT_MAX_PLANS - 1)].plan_id = 0;
                    d_clean = rt_plan_free_with_cg(rt_p1, pl_d);
                    pl_d = NULL;
                    d_ed = g_st_w31d_exec_destroy_calls;
                    d_mf = g_st_w31d_synth_free_calls;
                    d_ss = g_st_w31d_stream_sync_calls;
                    d_ev = g_st_w31d_ev_destroy_calls;
                    d_unpoisoned = !rt_p1->poisoned && rt_p1->cu.is_capturing && !rt_p1->cu.capture_stuck;
                    rt_p1->cu.cuGraphExecDestroy = sv_ed;
                    rt_p1->cu.cuMemFree_v2 = sv_mf;
                    rt_p1->cu.cuStreamSynchronize = sv_ss;
                    rt_p1->cu.cuEventDestroy_v2 = sv_ev;
                    ffi_unbind_cuda(rt_p1);
                }
                ffi_unlock();
                int gid_p1 = 0;
                bool end_ok = begin_ok && st_rpc(st_p1, "V1 5 CGRAPH_END", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                              sscanf(resp, "OK %*s %d", &gid_p1) == 1 && gid_p1 > 0;
                bool after_end_ok = false;
                ffi_lock();
                rt_p1 = st_w31d_find_rt(st_p1);
                if (rt_p1) after_end_ok = !rt_p1->poisoned && !rt_p1->cu.is_capturing && !rt_p1->cu.capture_stuck;
                ffi_unlock();
                /* Any error reply aborts an active capture, so PLAN_INFO of the freed id is asked after END. */
                snprintf(pcmd, sizeof(pcmd), "V1 4 PLAN_INFO %llu", (unsigned long long)pid_h);
                bool info_unknown = st_rpc(st_p1, pcmd, resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                                    strstr(resp, "ERR_INVALID_ARG") != NULL && strstr(resp, "unknown plan_id") != NULL;
                if (gid_p1 > 0) (void)alien_ml_ffi_cgraph_free(st_p1, (int32_t)gid_p1);
                size_t after_p1 = rt_cublas_stuck_handle_count();
                bool fexd = false, fevd = false;
                for (size_t idx = before_p1; idx < after_p1; ++idx) {
                    void *h = rt_cublas_stuck_handle_at(idx);
                    if (h == exec_d) fexd = true;
                    if (h == aev_d) fevd = true;
                }
                st_check(host_only && armed && begin_ok && free_ok && info_unknown && cap_alive && end_ok && after_end_ok,
                         "W31D R13-P1a PLAN_FREE of a resource-free plan mid-capture replies OK, PLAN_INFO unknown, CGRAPH_END clean (not poisoned)");
                st_check(!d_clean && d_unpoisoned && d_ed == 0 && d_mf == 0 && d_ss == 0 && d_ev == 0 && fexd && fevd,
                         "W31D R13-P1b rt_plan_free_with_cg of a CUDA-holding plan in a healthy capture guards: 0 exec_destroy/memfree/sync/ev_destroy, exec+event deferred");

                /* P1c: wire PLAN_FREE of a CUDA-holding plan mid-capture is still refused (ERR_CAPTURE) and the
                 * plan keeps its exec and event untouched. */
                bool begin2 = armed && st_rpc(st_p1, "V1 6 CGRAPH_BEGIN", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                              strncmp(resp, "OK ", 3) == 0;
                snprintf(pcmd, sizeof(pcmd), "V1 7 PLAN_FREE %llu", (unsigned long long)pid_c);
                bool c_rejected = begin2 && st_rpc(st_p1, pcmd, resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                                  strstr(resp, "ERR_CAPTURE") != NULL;
                bool c_kept = false;
                ffi_lock();
                rt_p1 = st_w31d_find_rt(st_p1);
                if (rt_p1) {
                    RtCompiledPlan *pc2 = rt_plan_lookup(rt_p1, (int)pid_c);
                    c_kept = pc2 == pl_c && pc2 && pc2->cg_exec == (CUgraphExec)exec_c && pc2->cg_async_ev == (CUevent)aev_c;
                    if (pc2) {
                        /* Drop the synthetic handles before teardown so no driver call ever sees them. */
                        rt_plan_cg_set_exec(rt_p1, pc2, NULL);
                        pc2->cg_async_ev = NULL;
                    }
                }
                ffi_unlock();
                st_check(c_rejected && c_kept,
                         "W31D R13-P1c wire PLAN_FREE of a CUDA-holding plan mid-capture is refused (ERR_CAPTURE) and keeps its exec+event");

                /* P1d: stuck capture (poisoned==false, then poisoned==true): the resource-free plan is released
                 * cleanly by the wire verb and by rt_plan_free_with_cg with 0 driver calls. */
                bool s_wire = false, s_direct = false, s_flags = false;
                int s_ed = -1, s_mf = -1, s_ss = -1, s_ev = -1;
                uint64_t pid_s2 = st_op(st_p1, pc);
                ffi_lock();
                rt_p1 = st_w31d_find_rt(st_p1);
                RtCompiledPlan *pl_s2 = (rt_p1 && pid_s2) ? rt_plan_lookup(rt_p1, (int)pid_s2) : NULL;
                bool s_armed = rt_p1 && pl_s && pl_s2 && !rt_p1->cu.is_capturing && !rt_p1->poisoned &&
                               rt_plan_lookup(rt_p1, (int)pid_s) == pl_s;
                CUresult (*sv_ed2)(CUgraphExec) = NULL;
                CUresult (*sv_mf2)(CUdeviceptr) = NULL;
                CUresult (*sv_ss2)(CUstream) = NULL;
                CUresult (*sv_ev2)(CUevent) = NULL;
                if (s_armed) {
                    sv_ed2 = rt_p1->cu.cuGraphExecDestroy;
                    sv_mf2 = rt_p1->cu.cuMemFree_v2;
                    sv_ss2 = rt_p1->cu.cuStreamSynchronize;
                    sv_ev2 = rt_p1->cu.cuEventDestroy_v2;
                    rt_p1->cu.cuGraphExecDestroy = st_w31d_synth_exec_destroy;
                    rt_p1->cu.cuMemFree_v2 = st_w31d_synth_free;
                    g_st_w31d_orig_stream_sync = NULL;
                    rt_p1->cu.cuStreamSynchronize = st_w31d_count_stream_sync;
                    rt_p1->cu.cuEventDestroy_v2 = st_w31d_mock_ev_destroy;
                    g_st_w31d_exec_destroy_calls = 0;
                    g_st_w31d_synth_free_calls = 0;
                    g_st_w31d_stream_sync_calls = 0;
                    g_st_w31d_ev_destroy_calls = 0;
                    rt_p1->poisoned = false;
                    rt_p1->cu.is_capturing = false;
                    rt_p1->cu.capture_stuck = true;
                }
                ffi_unlock();
                if (s_armed) {
                    snprintf(pcmd, sizeof(pcmd), "V1 8 PLAN_FREE %llu", (unsigned long long)pid_s);
                    s_wire = st_rpc(st_p1, pcmd, resp, sizeof(resp), &rlen) == RT_FFI_OK && strncmp(resp, "OK ", 3) == 0;
                    ffi_lock();
                    rt_p1 = st_w31d_find_rt(st_p1);
                    if (rt_p1) {
                        s_wire = s_wire && rt_plan_lookup(rt_p1, (int)pid_s) == NULL;
                        rt_p1->plans[(int)pid_s2 & (RT_MAX_PLANS - 1)] = NULL;
                        rt_p1->plan_mmap[(int)pid_s2 & (RT_MAX_PLANS - 1)].plan_id = 0;
                        rt_p1->poisoned = true;
                        rt_p1->cu.is_capturing = true;
                        rt_p1->cu.capture_stuck = true;
                        s_direct = rt_plan_free_with_cg(rt_p1, pl_s2);
                        s_flags = rt_p1->poisoned && rt_p1->cu.is_capturing && rt_p1->cu.capture_stuck;
                        s_ed = g_st_w31d_exec_destroy_calls;
                        s_mf = g_st_w31d_synth_free_calls;
                        s_ss = g_st_w31d_stream_sync_calls;
                        s_ev = g_st_w31d_ev_destroy_calls;
                        /* The mock never entered capture here: restore a healthy session for teardown. */
                        rt_p1->poisoned = false;
                        rt_p1->cu.is_capturing = false;
                        rt_p1->cu.capture_stuck = false;
                        rt_p1->cu.cuGraphExecDestroy = sv_ed2;
                        rt_p1->cu.cuMemFree_v2 = sv_mf2;
                        rt_p1->cu.cuStreamSynchronize = sv_ss2;
                        rt_p1->cu.cuEventDestroy_v2 = sv_ev2;
                    }
                    ffi_unlock();
                }
                st_check(s_armed && s_wire && s_direct && s_flags && s_ed == 0 && s_mf == 0 && s_ss == 0 && s_ev == 0,
                         "W31D R13-P1d resource-free plan free under stuck capture (wire PLAN_FREE OK + rt_plan_free_with_cg true) with 0 driver calls");
                bool d_ran = (pl_d == NULL);
                if (pl_d) {
                    /* P1b never ran: drop the synthetic handles so teardown never passes them to the driver. */
                    ffi_lock();
                    rt_p1 = st_w31d_find_rt(st_p1);
                    if (rt_p1 && rt_plan_lookup(rt_p1, (int)pid_d) == pl_d) {
                        rt_plan_cg_set_exec(rt_p1, pl_d, NULL);
                        pl_d->cg_async_ev = NULL;
                        pl_d->cg_n_in = 0;
                        pl_d->cg_in_bufs[0].dev_ptr = 0;
                        dsc_d->ptr = 0;
                    }
                    ffi_unlock();
                }
                st_check(alien_ml_ffi_destroy(st_p1) == RT_FFI_OK, "W31D R13-P1 destroy session");
                free(exec_c);
                free(aev_c);
                if (!d_ran || !fexd) free(exec_d);
                if (!d_ran || !fevd) free(aev_d);
                if (!armed) free(dsc_d);
            }

            /* P2: rt_cgraph_shutdown_all under stuck capture keeps ownership of a live graph exec:
             * Graph A stays live, capture B ends WRONG_THREAD (908), destroy defers A's exec. */
            RtFfiState *st_p2 = alien_ml_ffi_create("cuda", 0);
            st_check(st_p2 != NULL, "W31D R13-P2 create session");
            if (st_p2) {
                int gid_a = 0, end_rc = 0;
                bool stuck = false;
                void *exec_a = NULL;
                st_check(st_rpc(st_p2, "V1 1 CGRAPH_BEGIN", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                             strncmp(resp, "OK ", 3) == 0 &&
                             st_rpc(st_p2, "V1 2 CGRAPH_END", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                             sscanf(resp, "OK %*s %d", &gid_a) == 1 && gid_a > 0 &&
                             st_rpc(st_p2, "V1 3 CGRAPH_BEGIN", resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                             strncmp(resp, "OK ", 3) == 0,
                         "W31D R13-P2 Graph A live + capture B begun");
                size_t before_p2 = rt_cublas_stuck_handle_count();
                ec[0] = '\0'; eb[0] = '\0';
                ffi_lock();
                RtState *rt_p2 = st_w31d_find_rt(st_p2);
                int slot_a = (rt_p2 && gid_a > 0) ? rt_cgraph_lookup(rt_p2, gid_a) : 0;
                if (rt_p2 && slot_a > 0 && rt_p2->cgraphs[slot_a].exec && ffi_bind_cuda(rt_p2) == RT_FFI_OK) {
                    exec_a = (void *)rt_p2->cgraphs[slot_a].exec;
                    g_st_w31d_orig_end_cap = rt_p2->cu.cuStreamEndCapture;
                    g_st_w31d_orig_get_cap = rt_p2->cu.cuStreamGetCaptureInfo_v2;
                    g_st_w31d_end_cap_mode = 1;
                    g_st_w31d_end_cap_calls = 0;
                    g_st_w31d_cap_info_status = 1;
                    rt_p2->cu.cuStreamEndCapture = st_w31d_mock_end_cap;
                    rt_p2->cu.cuStreamGetCaptureInfo_v2 = st_w31d_mock_get_cap_info;
                    end_rc = rt_cgraph_end(rt_p2, ec, eb, sizeof(eb));
                    stuck = rt_p2->cu.capture_stuck && rt_p2->cu.is_capturing && rt_p2->poisoned &&
                            rt_p2->cgraphs[slot_a].exec == (CUgraphExec)exec_a;
                    /* End the mock's own capture so it frees its CUgraph; the session stays capture_stuck. */
                    if (g_st_w31d_orig_end_cap) {
                        CUgraph mg = NULL;
                        (void)g_st_w31d_orig_end_cap(rt_p2->cu.stream, &mg);
                        if (mg && rt_p2->cu.cuGraphDestroy) (void)rt_p2->cu.cuGraphDestroy(mg);
                    }
                    g_st_w31d_end_cap_mode = 0;
                    ffi_unbind_cuda(rt_p2);
                }
                ffi_unlock();
                int32_t d_rc = alien_ml_ffi_destroy(st_p2);
                size_t after_p2 = rt_cublas_stuck_handle_count();
                bool fexa = false;
                for (size_t idx = before_p2; idx < after_p2; ++idx) {
                    if (exec_a && rt_cublas_stuck_handle_at(idx) == exec_a) fexa = true;
                }
                st_check(exec_a != NULL && end_rc == -1 && strcmp(ec, "ERR_SESSION_POISONED") == 0 && stuck &&
                             d_rc == RT_FFI_OK && fexa,
                         "W31D R13-P2 stuck-capture shutdown defers the live Graph A exec instead of dropping it");
            }

            /* P3: direct rt_p2p_ar_teardown with a registered SHM mapping and an order event: under stuck
             * capture (poisoned==false) 0 cuMemHostUnregister/cuEventDestroy, the mapping stays mapped and
             * the event is deferred; outside capture both run once and the mapping is unmapped. */
            RtFfiState *st_p3 = alien_ml_ffi_create("cuda", 0);
            st_check(st_p3 != NULL, "W31D R13-P3 create session");
            if (st_p3) {
                RtNcclP2pApi sv_p2p = g_nccl_p2p;
                void *shm_s = mmap(NULL, 4096u, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
                void *shm_c = mmap(NULL, 4096u, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
                void *oev_s = calloc(1, 32u), *oev_c = calloc(1, 32u);
                RtDistGroup *pg_s = (RtDistGroup *)calloc(1, sizeof(*pg_s));
                RtDistGroup *pg_c = (RtDistGroup *)calloc(1, sizeof(*pg_c));
                size_t before_p3 = rt_cublas_stuck_handle_count();
                bool armed = false, s_cleared = false, c_cleared = false;
                int s_unreg = -1, s_evd = -1, c_unreg = -1, c_evd = -1;
                ffi_lock();
                RtState *rt_p3 = st_w31d_find_rt(st_p3);
                if (rt_p3 && shm_s != MAP_FAILED && shm_c != MAP_FAILED && oev_s && oev_c && pg_s && pg_c &&
                    ffi_bind_cuda(rt_p3) == RT_FFI_OK) {
                    RtDistGroup *pgs[2] = {pg_s, pg_c};
                    void *maps[2] = {shm_s, shm_c};
                    void *evs[2] = {oev_s, oev_c};
                    for (int k = 0; k < 2; ++k) {
                        pgs[k]->pg_id = 0;
                        pgs[k]->send_fd = -1;
                        pgs[k]->recv_fd = -1;
                        pgs[k]->p2p_ar_ready = true;
                        pgs[k]->p2p_is_shm = true;
                        pgs[k]->p2p_shm_host = maps[k];
                        pgs[k]->p2p_shm_bytes = 4096u;
                        pgs[k]->p2p_self_ptr = (CUdeviceptr)(0x570CFE01ULL + (unsigned)k);
                        pgs[k]->p2p_peer_ptrs[0] = pgs[k]->p2p_self_ptr;
                        pgs[k]->p2p_order_ev = (CUevent)evs[k];
                    }
                    g_nccl_p2p.tried = true;
                    g_nccl_p2p.ctrl_host[0] = NULL;
                    g_nccl_p2p.dev_gen[0] = 0;
                    g_nccl_p2p.cuMemHostUnregister = st_w31d_mock_host_unreg;
                    CUresult (*sv_evd)(CUevent) = rt_p3->cu.cuEventDestroy_v2;
                    rt_p3->cu.cuEventDestroy_v2 = st_w31d_mock_ev_destroy;
                    rt_p3->poisoned = false;
                    rt_p3->cu.is_capturing = true;
                    rt_p3->cu.capture_stuck = true;
                    g_st_w31d_host_unreg_calls = 0;
                    g_st_w31d_ev_destroy_calls = 0;
                    rt_p2p_ar_teardown(rt_p3, pg_s);
                    s_unreg = g_st_w31d_host_unreg_calls;
                    s_evd = g_st_w31d_ev_destroy_calls;
                    s_cleared = pg_s->p2p_shm_host == NULL && pg_s->p2p_order_ev == NULL && !pg_s->p2p_ar_ready;
                    rt_p3->cu.is_capturing = false;
                    rt_p3->cu.capture_stuck = false;
                    g_st_w31d_host_unreg_calls = 0;
                    g_st_w31d_ev_destroy_calls = 0;
                    rt_p2p_ar_teardown(rt_p3, pg_c);
                    c_unreg = g_st_w31d_host_unreg_calls;
                    c_evd = g_st_w31d_ev_destroy_calls;
                    c_cleared = pg_c->p2p_shm_host == NULL && pg_c->p2p_order_ev == NULL && !pg_c->p2p_ar_ready;
                    rt_p3->cu.cuEventDestroy_v2 = sv_evd;
                    armed = true;
                    ffi_unbind_cuda(rt_p3);
                }
                ffi_unlock();
                g_nccl_p2p = sv_p2p;
                /* mincore reports ENOMEM for an unmapped page without touching it. */
                unsigned char mc_vec = 0;
                bool s_mapped = armed && mincore(shm_s, 4096u, &mc_vec) == 0;
                errno = 0;
                bool c_unmapped = armed && mincore(shm_c, 4096u, &mc_vec) != 0 && errno == ENOMEM;
                size_t after_p3 = rt_cublas_stuck_handle_count();
                bool fev_s = false, fev_c = false;
                for (size_t idx = before_p3; idx < after_p3; ++idx) {
                    void *h = rt_cublas_stuck_handle_at(idx);
                    if (h == oev_s) fev_s = true;
                    if (h == oev_c) fev_c = true;
                }
                if (shm_s != MAP_FAILED) munmap(shm_s, 4096u);
                if (shm_c != MAP_FAILED && !c_unmapped) munmap(shm_c, 4096u);
                if (!armed || !fev_s) free(oev_s);
                if (!fev_c) free(oev_c);
                free(pg_s);
                free(pg_c);
                st_check(armed && s_cleared && s_unreg == 0 && s_evd == 0 && s_mapped && fev_s,
                         "W31D R13-P3a stuck rt_p2p_ar_teardown keeps the registered SHM mapped (0 unregister) and defers the order event");
                st_check(armed && c_cleared && c_unreg == 1 && c_evd == 1 && c_unmapped && !fev_c,
                         "W31D R13-P3b clean rt_p2p_ar_teardown unregisters + unmaps the SHM and destroys the order event");
                st_check(alien_ml_ffi_destroy(st_p3) == RT_FFI_OK, "W31D R13-P3 destroy session");
            }
        }
    }

    /* Cleanly release all intentionally withheld mock allocations under a validly bound CUDA context
     * so leak checkers see 0 leaked bytes and alien_mock_unbound_calls() stays 0. */
    if (g_st_w31d_n_withheld > 0) {
        RtFfiState *st_cln = alien_ml_ffi_create("cuda", 0);
        if (st_cln) {
            ffi_lock();
            RtState *rt_cln = st_w31d_find_rt(st_cln);
            if (rt_cln && ffi_bind_cuda(rt_cln) == RT_FFI_OK) {
                for (int wi = 0; wi < g_st_w31d_n_withheld; ++wi) {
                    if (g_st_w31d_withheld[wi] && rt_cln->cu.cuMemFree_v2) {
                        (void)rt_cln->cu.cuMemFree_v2(g_st_w31d_withheld[wi]);
                    }
                }
                ffi_unbind_cuda(rt_cln);
            }
            g_st_w31d_n_withheld = 0;
            ffi_unlock();
            (void)alien_ml_ffi_destroy(st_cln);
        }
    }
    g_st_w31d_active_rt = NULL;
}

static void st_cuda_mock(void) {
    const char *lib = getenv("ALIEN_ML_CUDA_LIB");
    RtFfiState *st = alien_ml_ffi_create("cuda", 2);
    st_check(st != NULL, "M5 create(cuda) on the context-tracking mock");
    if (!st || !lib) return;
    void *drv = dlopen(lib, RTLD_NOW | RTLD_NOLOAD);
    StCtxSetFn ctx_set = drv ? (StCtxSetFn)dlsym(drv, "cuCtxSetCurrent") : NULL;
    StCtxGetFn ctx_get = drv ? (StCtxGetFn)dlsym(drv, "cuCtxGetCurrent") : NULL;
    StShimCountFn unbound = drv ? (StShimCountFn)dlsym(drv, "alien_mock_unbound_calls") : NULL;
    st_check(ctx_set && ctx_get && unbound, "M5 the mock tracks the current context per thread");
    if (!ctx_set || !ctx_get || !unbound) {
        alien_ml_ffi_destroy(st);
        if (drv) dlclose(drv);
        return;
    }
    long base = unbound();
    pthread_t th[4];
    StCudaWorker ws[4];
    for (int t = 0; t < 4; ++t) {
        memset(&ws[t], 0, sizeof(ws[t]));
        ws[t].st = st;
        ws[t].ctx_set = ctx_set;
        ws[t].ctx_get = ctx_get;
        ws[t].tid = t + 1;
        pthread_create(&th[t], NULL, st_cuda_worker, &ws[t]);
    }
    int errors = 0, leaks = 0;
    for (int t = 0; t < 4; ++t) {
        pthread_join(th[t], NULL);
        errors += ws[t].errors;
        leaks += ws[t].ctx_leaks;
    }
    st_check(errors == 0, "M5 CUDA calls from 4 non-creating threads succeed (the session context is bound)");
    st_check(leaks == 0, "M5 each calling thread gets its own context back after every call");
    st_check(unbound() == base, "M5 no driver call ran without the session context bound");

    /* H1 on device memory: a freed slot's block waits on dl_zombies and is not pooled while exported. */
    const int64_t n = 4096;
    float *src = (float *)malloc((size_t)n * sizeof(float));
    for (int64_t i = 0; i < n; ++i) src[i] = 1.0f;
    uint64_t h = 0, h2 = 0;
    RtDLManagedTensor *mt = NULL;
    int64_t shp[1] = {n};
    st_check(alien_ml_ffi_upload_f32(st, src, n, &h) == RT_FFI_OK &&
                 alien_ml_ffi_dlpack_export(st, h, 1, shp, &mt) == RT_FFI_OK && mt &&
                 mt->dl_tensor.device.device_type == RT_FFI_DEVICE_CUDA,
             "H1 CUDA export");
    if (mt) {
        float *dev = (float *)mt->dl_tensor.data; /* the mock's device memory is host memory */
        st_check(alien_ml_ffi_free(st, h) == RT_FFI_OK && st_dl().detached == 1, "H1 CUDA FREE detaches the block");
        for (int64_t i = 0; i < n; ++i) src[i] = 7.0f;
        RtFfiTensorView v2;
        st_check(alien_ml_ffi_upload_f32(st, src, n, &h2) == RT_FFI_OK && alien_ml_ffi_tensor_view(st, h2, &v2) == RT_FFI_OK &&
                     v2.dev_ptr != (uint64_t)(uintptr_t)dev,
                 "H1 a new CUDA tensor never reuses an exported block");
        double sum = 0.0;
        for (int64_t i = 0; i < n; ++i) sum += (double)dev[i];
        st_check(sum == (double)n, "H1 the exported block keeps its data after FREE");
        mt->deleter(mt);
        char pong[64];
        uint64_t pn = 0;
        (void)alien_ml_ffi_rpc(st, "V1 1 PING", 9, pong, sizeof(pong), &pn); /* the next call reaps the block */
        st_check(st_dl().detached == 0 && st_dl().live == 0, "H1 CUDA block returns to the pool after its deleter");
        alien_ml_ffi_free(st, h2);
    }
    /* Capture-mode safety for REUSE_OUTS + pinned_free + async sync_io tracking on CUDA mock. */
    {
        uint64_t ha = 0, hb = 0, ho = 0;
        float va[4] = {1.0f, 2.0f, 3.0f, 4.0f}, vb[4] = {5.0f, 6.0f, 7.0f, 8.0f}, vo[4] = {0};
        st_check(alien_ml_ffi_upload_f32(st, va, 4, &ha) == RT_FFI_OK &&
                     alien_ml_ffi_upload_f32(st, vb, 4, &hb) == RT_FFI_OK &&
                     alien_ml_ffi_upload_f32(st, vo, 4, &ho) == RT_FFI_OK,
                 "CR12-W4 mock upload");
        uint64_t pid = st_op(st, "V1 1 PLAN_CREATE_INLINE INPUTS 2;OUTPUTS 1 0;NOPS 1;EW_BINARY add p:0 p:1");
        st_check(pid > 0, "CR12-W4 mock plan create");
        int64_t ins[2] = {(int64_t)ha, (int64_t)hb};
        int64_t outs[1] = {(int64_t)ho};
        int32_t nout = 0;
        /* Warm vec_ops module outside capture before exercising REUSE_OUTS inside capture. */
        st_check(alien_ml_ffi_plan_run_handles(st, (int32_t)pid, ins, 2, outs, 1, &nout, RT_FFI_PLAN_REUSE_OUTS) ==
                         RT_FFI_OK &&
                     nout == 1,
                 "CR12-W4 mock plan warmup");
        void *pin = NULL;
        st_check(alien_ml_ffi_pinned_alloc(st, 64, &pin) == RT_FFI_OK && pin != NULL,
                 "CR12-W4 mock pinned_alloc succeeds with cuMemHostAlloc");
        /* Capture 1: REUSE_OUTS inside capture must record without syncing or aborting capture. */
        st_check(alien_ml_ffi_cgraph_begin(st) == RT_FFI_OK, "CR12-W4 mock cgraph begin");
        st_check(alien_ml_ffi_plan_run_handles(st, (int32_t)pid, ins, 2, outs, 1, &nout, RT_FFI_PLAN_REUSE_OUTS) ==
                         RT_FFI_OK &&
                     nout == 1,
                 "CR12-W4 REUSE_OUTS inside CGRAPH capture does not sync/poison");
        int32_t gid = 0;
        st_check(alien_ml_ffi_cgraph_end(st, &gid) == RT_FFI_OK && gid > 0, "CR12-W4 mock cgraph end");
        st_check(alien_ml_ffi_cgraph_free(st, gid) == RT_FFI_OK, "CR12-W4 mock cgraph free");
        /* Capture 2: pinned_free mid-capture refuses with ERR_CAPTURE, aborts capture, and keeps pin tracked. */
        st_check(alien_ml_ffi_cgraph_begin(st) == RT_FFI_OK, "CR12-W4 mock cgraph begin 2");
        st_check(alien_ml_ffi_pinned_free(st, pin) == RT_FFI_E_UNSUPPORTED &&
                     strstr(alien_ml_ffi_last_error(), "ERR_CAPTURE") != NULL,
                 "CR12-W4 pinned_free during CGRAPH capture returns RT_FFI_E_UNSUPPORTED ERR_CAPTURE");
        int32_t gid2 = 0;
        ffi_lock();
        RtState *rt_st = g_ffi_ctxs[0].st;
        bool still_cap = rt_st != NULL && rt_st->cu.is_capturing;
        size_t pin_len_mid = g_ffi_pinned_len;
        ffi_unlock();
        st_check(!still_cap && pin_len_mid == 1,
                 "CR12-W4 refused pinned_free aborts capture without dropping pinned entry");
        st_check(alien_ml_ffi_cgraph_end(st, &gid2) != RT_FFI_OK,
                 "CR12-W4 cgraph_end fails after capture was aborted by refused pinned_free");
        st_check(alien_ml_ffi_pinned_free(st, pin) == RT_FFI_OK, "CR12-W4 pinned_free after capture");
        ffi_lock();
        bool pin_table_freed = (g_ffi_pinned_len == 0 && g_ffi_pinned == NULL);
        ffi_unlock();
        st_check(pin_table_freed, "CR12-W4 pinned table freed when last pinned buffer is released");
        /* Cold plan_sync_io ASYNC must mark pl->cg_async_pending & plan_async_maybe, joined by free/rpc. */
        float out_host[4] = {0};
        void *optrs[1] = {out_host};
        uint64_t ocaps[1] = {sizeof(out_host)}, onbs[1] = {0};
        int64_t async_out[1] = {0};
        ffi_lock();
        RtCompiledPlan *pl = rt_st ? rt_plan_lookup(rt_st, (int)pid) : NULL;
        bool pend0 = pl != NULL && pl->cg_async_pending;
        ffi_unlock();
        st_check(pl != NULL && !pend0, "CR12-W4 plan starts with cg_async_pending == false");
        st_check(alien_ml_ffi_plan_sync_io(st, (int32_t)pid, ins, NULL, NULL, 2, async_out, optrs, ocaps, onbs, 1,
                                           &nout, RT_FFI_PLAN_ASYNC) == RT_FFI_OK &&
                     nout == 1 && out_host[0] == 6.0f && out_host[3] == 12.0f,
                 "CR12-W4 cold plan_sync_io ASYNC succeeds with exact output");
        ffi_lock();
        bool pend1 = pl != NULL && pl->cg_async_pending;
        bool maybe1 = rt_st != NULL && rt_st->plan_async_maybe;
        ffi_unlock();
        st_check(pend1 && maybe1, "CR12-W4 cold plan_sync_io ASYNC marks cg_async_pending and plan_async_maybe");
        st_check(alien_ml_ffi_free(st, (uint64_t)async_out[0]) == RT_FFI_OK, "CR12-W4 mock free joins async D2H");
        ffi_lock();
        bool pend2 = pl != NULL && pl->cg_async_pending;
        bool maybe2 = rt_st != NULL && rt_st->plan_async_maybe;
        ffi_unlock();
        st_check(!pend2 && !maybe2, "CR12-W4 ffi_free clears cg_async_pending and plan_async_maybe");
        /* Second async D2H with REUSE_OUTS: verified joined by rpc (PING). */
        st_check(alien_ml_ffi_plan_sync_io(st, (int32_t)pid, ins, NULL, NULL, 2, outs, optrs, ocaps, onbs, 1,
                                           &nout, RT_FFI_PLAN_REUSE_OUTS | RT_FFI_PLAN_ASYNC) == RT_FFI_OK &&
                     nout == 1,
                 "CR12-W4 reuse plan_sync_io ASYNC succeeds");
        ffi_lock();
        bool pend3 = pl != NULL && pl->cg_async_pending;
        bool maybe3 = rt_st != NULL && rt_st->plan_async_maybe;
        ffi_unlock();
        st_check(pend3 && maybe3, "CR12-W4 reuse plan_sync_io ASYNC marks cg_async_pending and plan_async_maybe");
        char outp[64];
        uint64_t pn = 0;
        st_check(st_rpc(st, "V1 1 PING", outp, sizeof(outp), &pn) == RT_FFI_OK, "CR12-W4 PING joins async D2H");
        ffi_lock();
        bool pend4 = pl != NULL && pl->cg_async_pending;
        bool maybe4 = rt_st != NULL && rt_st->plan_async_maybe;
        ffi_unlock();
        st_check(!pend4 && !maybe4, "CR12-W4 rpc joins pending async plan and clears plan_async_maybe");
        /* R167: plan_sync_io with CUDA H2D must join a pending async replay before overwriting inputs. */
        st_check(alien_ml_ffi_plan_sync_io(st, (int32_t)pid, ins, NULL, NULL, 2, outs, optrs, ocaps, onbs, 1,
                                           &nout, RT_FFI_PLAN_REUSE_OUTS | RT_FFI_PLAN_ASYNC) == RT_FFI_OK &&
                     nout == 1,
                 "R167 seed async plan replay before sync_io H2D");
        const void *in_ptrs_h2d[2] = {va, NULL};
        uint64_t in_nbs_h2d[2] = {sizeof(va), 0};
        st_check(alien_ml_ffi_plan_sync_io(st, (int32_t)pid, ins, in_ptrs_h2d, in_nbs_h2d, 2, outs, NULL, NULL, NULL, 1,
                                           &nout, RT_FFI_PLAN_REUSE_OUTS | RT_FFI_PLAN_ASYNC) == RT_FFI_OK &&
                     nout == 1,
                 "R167 plan_sync_io H2D joins prior async replay before overwrite");
        ffi_lock();
        bool pend5 = pl != NULL && pl->cg_async_pending;
        bool maybe5 = rt_st != NULL && rt_st->plan_async_maybe;
        ffi_unlock();
        st_check(!pend5 && !maybe5, "R167 plan_sync_io H2D cleared prior async pending state");
        /* R167: ALIEN_ML_PLAN_CG_PATCH_RELEASE=0 must be honored by ffi_plan_run_resolved_locked. */
        setenv("ALIEN_ML_PLAN_CG_PATCH_RELEASE", "0", 1);
        st_check(alien_ml_ffi_plan_run_handles(st, (int32_t)pid, ins, 2, outs, 1, &nout,
                                               RT_FFI_PLAN_CG_PATCH | RT_FFI_PLAN_REUSE_OUTS) == RT_FFI_OK,
                 "R167 plan_run_handles CG_PATCH with RELEASE=0");
        ffi_lock();
        bool rel_off = pl != NULL && pl->cg_patch_enable && !pl->cg_patch_release;
        ffi_unlock();
        unsetenv("ALIEN_ML_PLAN_CG_PATCH_RELEASE");
        st_check(rel_off, "R167 CG_PATCH honors ALIEN_ML_PLAN_CG_PATCH_RELEASE=0");
        /* R167: Dynamic smem opt-in, static+dynamic bounds, exact PLAN_CREATE error codes, no side effects. */
        {
            static const char MOCK_SMEM_PTX[] =
                ".version 7.0\n.target sm_80\n.address_size 64\n"
                ".visible .entry r167_smem_k(.param .u64 p0, .param .s64 n0) { ret; }\n";
            int32_t kid0 = 0, kid1 = 0;
            st_check(alien_ml_dlpack_load_ptx(st, "r167_smem_k", 32, 1, 1, 0,
                                              MOCK_SMEM_PTX, sizeof(MOCK_SMEM_PTX) - 1, &kid0) == RT_FFI_OK &&
                         kid0 > 0,
                     "R167 load PTX kernel (0 static smem)");
            char kcmd[512], kresp[512];
            uint64_t kn = 0;
            /* Failed PLAN_CREATE (op 0 smem=131072, op 1 invalid) must not mutate configured_max_dyn_smem. */
            snprintf(kcmd, sizeof(kcmd),
                     "V1 1 PLAN_CREATE_INLINE INPUTS 1;OUTPUTS 1 0;NOPS 2;"
                     "KERNEL_LAUNCH %d 1 1 1 32 1 1 0 1 r:f32:p:0 smem=131072;BAD_OP_SYNTAX",
                     kid0);
            st_check(st_rpc(st, kcmd, kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                         strncmp(kresp, "ERR ", 4) == 0 && strstr(kresp, "ERR_PARSE") != NULL,
                     "R167 failed PLAN_CREATE after smem op returns ERR_PARSE");
            ffi_lock();
            uint32_t cfg_after_fail = (rt_st && kid0 > 0) ? rt_st->kernels[kid0].configured_max_dyn_smem : 999u;
            ffi_unlock();
            st_check(cfg_after_fail == 0u, "R167 failed PLAN_CREATE does not mutate configured_max_dyn_smem");
            /* PLAN_CREATE with smem > optin (166913) returns exact ERR_BAD_ARG (not ERR_PARSE). */
            snprintf(kcmd, sizeof(kcmd),
                     "V1 1 PLAN_CREATE_INLINE INPUTS 1;OUTPUTS 1 0;NOPS 1;"
                     "KERNEL_LAUNCH %d 1 1 1 32 1 1 0 1 r:f32:p:0 smem=166913",
                     kid0);
            st_check(st_rpc(st, kcmd, kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                         strncmp(kresp, "ERR ", 4) == 0 && strstr(kresp, "ERR_BAD_ARG") != NULL,
                     "R167 PLAN_CREATE smem > optin returns ERR_BAD_ARG");
            /* Valid opt-in smem=131072 in eager KERNEL_LAUNCH configures and caches attribute. */
            snprintf(kcmd, sizeof(kcmd),
                     "V1 1 KERNEL_LAUNCH %d 1 1 1 32 1 1 0 1 r:f32:%" PRIu64 " smem=131072", kid0, ha);
            st_check(st_rpc(st, kcmd, kresp, sizeof(kresp), &kn) == RT_FFI_OK && strncmp(kresp, "OK ", 3) == 0,
                     "R167 eager KERNEL_LAUNCH smem=131072 succeeds under mock optin");
            ffi_lock();
            uint32_t cfg_ok = (rt_st && kid0 > 0) ? rt_st->kernels[kid0].configured_max_dyn_smem : 0u;
            ffi_unlock();
            st_check(cfg_ok == 131072u, "R167 configured_max_dyn_smem cached at 131072");
            /* Malformed smem tokens rejected with ERR_PARSE without poisoning. */
            const char *bad_smem[4] = {"smem=", "smem=-1", "smem=+64", "smem=4294967296"};
            for (int bi = 0; bi < 4; ++bi) {
                snprintf(kcmd, sizeof(kcmd),
                         "V1 1 KERNEL_LAUNCH %d 1 1 1 32 1 1 0 1 r:f32:%" PRIu64 " %s", kid0, ha, bad_smem[bi]);
                st_check(st_rpc(st, kcmd, kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                             strncmp(kresp, "ERR ", 4) == 0 && strstr(kresp, "ERR_PARSE") != NULL,
                         "R167 malformed smem token rejected with ERR_PARSE");
            }
            /* Static smem (32768) + dynamic smem: 134145 > 166912 rejected, 134144 <= 166912 accepted. */
            static const char MOCK_STATIC32K_PTX[] =
                ".version 8.0\n.target sm_80\n.address_size 64\n"
                ".visible .entry r167_static32k_k(.param .u64 p0, .param .s64 n0) { ret; }\n";
            setenv("ALIEN_ML_MOCK_STATIC_SMEM", "32768", 1);
            st_check(alien_ml_dlpack_load_ptx(st, "r167_static32k_k", 32, 1, 1, 0,
                                              MOCK_STATIC32K_PTX, sizeof(MOCK_STATIC32K_PTX) - 1, &kid1) == RT_FFI_OK &&
                         kid1 > 0,
                     "R167 load PTX kernel with 32768 static smem");
            unsetenv("ALIEN_ML_MOCK_STATIC_SMEM");
            snprintf(kcmd, sizeof(kcmd),
                     "V1 1 KERNEL_LAUNCH %d 1 1 1 32 1 1 0 1 r:f32:%" PRIu64 " smem=134145", kid1, ha);
            st_check(st_rpc(st, kcmd, kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                         strncmp(kresp, "ERR ", 4) == 0 && strstr(kresp, "ERR_BAD_ARG") != NULL,
                     "R167 static+dynamic smem > optin rejected with ERR_BAD_ARG");
            snprintf(kcmd, sizeof(kcmd),
                     "V1 1 KERNEL_LAUNCH %d 1 1 1 32 1 1 0 1 r:f32:%" PRIu64 " smem=134144", kid1, ha);
            st_check(st_rpc(st, kcmd, kresp, sizeof(kresp), &kn) == RT_FFI_OK && strncmp(kresp, "OK ", 3) == 0,
                     "R167 static+dynamic smem == optin accepted");
            /* Pre-configured load-time dynamic SMEM (>48 KiB): <= optin caches attribute; > optin fails closed. */
            static const char MOCK_DYN_PTX[] =
                ".version 8.0\n.target sm_80\n.address_size 64\n"
                ".visible .entry r167_dyn_k(.param .u64 p0, .param .s64 n0) { ret; }\n";
            int kid_dyn = -1, kid_ovf = -1;
            st_check(alien_ml_dlpack_load_ptx(st, "r167_dyn_k", 32, 1, 1, 65536,
                                              MOCK_DYN_PTX, sizeof(MOCK_DYN_PTX) - 1, &kid_dyn) == RT_FFI_OK &&
                         kid_dyn > 0,
                     "load-time dyn smem=65536 succeeds under mock optin");
            ffi_lock();
            uint32_t cfg_dyn = (rt_st && kid_dyn > 0) ? rt_st->kernels[kid_dyn].configured_max_dyn_smem : 0u;
            ffi_unlock();
            st_check(cfg_dyn == 65536u, "load-time dyn smem=65536 caches configured_max_dyn_smem");
            st_check(alien_ml_dlpack_load_ptx(st, "r167_dyn_k", 32, 1, 1, 200000,
                                              MOCK_DYN_PTX, sizeof(MOCK_DYN_PTX) - 1, &kid_ovf) != RT_FFI_OK,
                     "load-time dyn smem=200000 (> optin) fails closed");
            /* Combined 32 KiB static + 32 KiB dynamic (> 48 KiB base): opts in at load time and captures cleanly. */
            static const char MOCK_COMBO_PTX[] =
                ".version 8.0\n.target sm_80\n.address_size 64\n"
                ".visible .entry r167_combo_k(.param .u64 p0, .param .s64 n0) { ret; }\n";
            int kid_combo = -1, kid_combo_ovf = -1;
            setenv("ALIEN_ML_MOCK_STATIC_SMEM", "32768", 1);
            st_check(alien_ml_dlpack_load_ptx(st, "r167_combo_k", 32, 1, 1, 32768,
                                              MOCK_COMBO_PTX, sizeof(MOCK_COMBO_PTX) - 1, &kid_combo) == RT_FFI_OK &&
                         kid_combo > 0,
                     "load-time 32K static + 32K dynamic opts in cleanly");
            st_check(alien_ml_dlpack_load_ptx(st, "r167_combo_k", 32, 1, 1, 134145,
                                              MOCK_COMBO_PTX, sizeof(MOCK_COMBO_PTX) - 1, &kid_combo_ovf) != RT_FFI_OK,
                     "load-time 32K static + 134145 dynamic (> optin) fails closed");
            unsetenv("ALIEN_ML_MOCK_STATIC_SMEM");
            ffi_lock();
            uint32_t cfg_combo = (rt_st && kid_combo > 0) ? rt_st->kernels[kid_combo].configured_max_dyn_smem : 0u;
            uint32_t st_combo = (rt_st && kid_combo > 0) ? rt_st->kernels[kid_combo].static_smem_bytes : 0u;
            ffi_unlock();
            st_check(st_combo == 32768u && cfg_combo == 32768u,
                     "32K static + 32K dynamic caches configured_max_dyn_smem=32768 at load time");
            st_check(st_rpc(st, "V1 1 CGRAPH_BEGIN", kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                         strncmp(kresp, "OK", 2) == 0,
                     "32K+32K CGRAPH_BEGIN succeeds");
            snprintf(kcmd, sizeof(kcmd),
                     "V1 1 KERNEL_LAUNCH %d 1 1 1 32 1 1 0 1 r:f32:%" PRIu64 " smem=32768", kid_combo, ha);
            st_check(st_rpc(st, kcmd, kresp, sizeof(kresp), &kn) == RT_FFI_OK && strncmp(kresp, "OK ", 3) == 0,
                     "32K static + 32K dynamic captures inside CUDA Graph with zero ERR_CAPTURE");
            st_check(st_rpc(st, "V1 1 CGRAPH_END", kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                         strncmp(kresp, "OK ", 3) == 0,
                     "32K+32K CGRAPH_END succeeds");
            int combo_gid = -1;
            st_check(sscanf(kresp, "OK %*s %d", &combo_gid) == 1 && combo_gid >= 0,
                     "32K+32K CGRAPH_END returns valid graph id");
            snprintf(kcmd, sizeof(kcmd), "V1 1 CGRAPH_FREE %d", combo_gid);
            st_check(st_rpc(st, kcmd, kresp, sizeof(kresp), &kn) == RT_FFI_OK && strncmp(kresp, "OK", 2) == 0,
                     "32K+32K CGRAPH_FREE succeeds");
            /* Sol M1: legacy KERNEL_LOAD static GIR smem hint (32768, no DYN_SMEM) must NOT double-count
             * even under a 48 KiB opt-in limit; explicit DYN_SMEM=32768 opts in; bad DYN_SMEM fails closed. */
            static const char MOCK_LEG_GIR_PTX[] =
                ".version 8.0\n.target sm_80\n.address_size 64\n"
                ".visible .entry r167_leg_gir_k(.param .u64 p0, .param .s64 n0) { ret; }\n";
            static const char MOCK_WIRE_DYN_PTX[] =
                ".version 8.0\n.target sm_80\n.address_size 64\n"
                ".visible .entry r167_wire_dyn_k(.param .u64 p0, .param .s64 n0) { ret; }\n";
            int saved_optin = rt_st ? rt_st->cu.max_smem_per_block_optin : 0;
            setenv("ALIEN_ML_MOCK_STATIC_SMEM", "32768", 1);
            ffi_lock();
            if (rt_st) rt_st->cu.max_smem_per_block_optin = 49152;
            ffi_unlock();
            char bpath[256] = {0};
            uint64_t bid_leg = 0, bid_wdyn = 0;
            st_check(st_rpc(st, "V1 1 BLOB_ALLOC 512", kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                         sscanf(kresp, "OK %*s %" SCNu64 " %255s", &bid_leg, bpath) == 2,
                     "Sol M1 BLOB_ALLOC for legacy GIR KERNEL_LOAD");
            {
                FILE *bf = fopen(bpath, "wb");
                st_check(bf != NULL && fwrite(MOCK_LEG_GIR_PTX, 1, sizeof(MOCK_LEG_GIR_PTX) - 1, bf) ==
                                           sizeof(MOCK_LEG_GIR_PTX) - 1,
                         "Sol M1 write legacy GIR PTX blob");
                if (bf) fclose(bf);
            }
            snprintf(kcmd, sizeof(kcmd), "V1 1 KERNEL_LOAD ptx r167_leg_gir_k 32 1 1 32768 0 %" PRIu64, bid_leg);
            int kid_leg = -1;
            st_check(st_rpc(st, kcmd, kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                         sscanf(kresp, "OK %*s %d", &kid_leg) == 1 && kid_leg > 0,
                     "Sol M1 legacy 32K static GIR KERNEL_LOAD succeeds under 48K optin (no double-count)");
            ffi_lock();
            uint32_t leg_dyn = (rt_st && kid_leg > 0) ? rt_st->kernels[kid_leg].configured_max_dyn_smem : 999u;
            if (rt_st) rt_st->cu.max_smem_per_block_optin = saved_optin;
            ffi_unlock();
            st_check(leg_dyn == 0u, "Sol M1 legacy GIR KERNEL_LOAD keeps configured_max_dyn_smem == 0");
            st_check(st_rpc(st, "V1 1 BLOB_ALLOC 512", kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                         sscanf(kresp, "OK %*s %" SCNu64 " %255s", &bid_wdyn, bpath) == 2,
                     "Sol M1 BLOB_ALLOC for wire DYN_SMEM KERNEL_LOAD");
            {
                FILE *bf = fopen(bpath, "wb");
                st_check(bf != NULL && fwrite(MOCK_WIRE_DYN_PTX, 1, sizeof(MOCK_WIRE_DYN_PTX) - 1, bf) ==
                                           sizeof(MOCK_WIRE_DYN_PTX) - 1,
                         "Sol M1 write wire DYN_SMEM PTX blob");
                if (bf) fclose(bf);
            }
            snprintf(kcmd, sizeof(kcmd),
                     "V1 1 KERNEL_LOAD ptx r167_wire_dyn_k 32 1 1 0 0 %" PRIu64 " DYN_SMEM=abc", bid_wdyn);
            st_check(st_rpc(st, kcmd, kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                         strncmp(kresp, "ERR ", 4) == 0 && strstr(kresp, "ERR_PARSE") != NULL,
                     "Sol M1 bad DYN_SMEM token rejected with ERR_PARSE without unlinking blob");
            snprintf(kcmd, sizeof(kcmd),
                     "V1 1 KERNEL_LOAD ptx r167_wire_dyn_k 32 1 1 0 0 %" PRIu64 " DYN_SMEM=4294967296", bid_wdyn);
            st_check(st_rpc(st, kcmd, kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                         strncmp(kresp, "ERR ", 4) == 0 && strstr(kresp, "ERR_INVALID_ARG") != NULL,
                     "Sol M1 DYN_SMEM > u32_max rejected with ERR_INVALID_ARG without unlinking blob");
            snprintf(kcmd, sizeof(kcmd),
                     "V1 1 KERNEL_LOAD ptx r167_wire_dyn_k 32 1 1 0 0 %" PRIu64 " DYN_SMEM=32768", bid_wdyn);
            int kid_wdyn = -1;
            st_check(st_rpc(st, kcmd, kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                         sscanf(kresp, "OK %*s %d", &kid_wdyn) == 1 && kid_wdyn > 0,
                     "Sol M1 wire KERNEL_LOAD with DYN_SMEM=32768 opts in cleanly");
            unsetenv("ALIEN_ML_MOCK_STATIC_SMEM");
            ffi_lock();
            uint32_t wdyn_cfg = (rt_st && kid_wdyn > 0) ? rt_st->kernels[kid_wdyn].configured_max_dyn_smem : 0u;
            uint32_t wdyn_st = (rt_st && kid_wdyn > 0) ? rt_st->kernels[kid_wdyn].static_smem_bytes : 0u;
            ffi_unlock();
            st_check(wdyn_st == 32768u && wdyn_cfg == 32768u,
                     "Sol M1 wire DYN_SMEM=32768 records 32K static and caches 32K dynamic");
            /* Sol M2: unknown static_smem (cuFuncGetAttribute absent) must fail closed on dyn_smem > 0
             * with zero leaked slots while dyn_smem == 0 still loads cleanly. */
            static const char MOCK_UNK_DYN_PTX[] =
                ".version 8.0\n.target sm_80\n.address_size 64\n"
                ".visible .entry r167_unk_dyn_k(.param .u64 p0, .param .s64 n0) { ret; }\n";
            static const char MOCK_UNK_ZERO_PTX[] =
                ".version 8.0\n.target sm_80\n.address_size 64\n"
                ".visible .entry r167_unk_zero_k(.param .u64 p0, .param .s64 n0) { ret; }\n";
            CUresult (*saved_get_attr)(int *, int, CUfunction) = rt_st ? rt_st->cu.cuFuncGetAttribute : NULL;
            int live_before_unk = 0, live_after_unk = 0;
            ffi_lock();
            g_st_mod_unload_calls = 0;
            g_st_orig_mod_unload = rt_st ? rt_st->cu.cuModuleUnload : NULL;
            if (rt_st) {
                for (int ki = 1; ki < RT_MAX_KERNELS; ++ki) live_before_unk += rt_st->kernels[ki].in_use ? 1 : 0;
                rt_st->cu.cuFuncGetAttribute = NULL;
                rt_st->cu.cuModuleUnload = st_track_cuModuleUnload;
            }
            ffi_unlock();
            int kid_unk_dyn = -1, kid_unk_zero = -1;
            st_check(alien_ml_dlpack_load_ptx(st, "r167_unk_dyn_k", 32, 1, 1, 51200,
                                              MOCK_UNK_DYN_PTX, sizeof(MOCK_UNK_DYN_PTX) - 1, &kid_unk_dyn) != RT_FFI_OK,
                     "Sol M2 dyn_smem > 0 fails closed when cuFuncGetAttribute unavailable");
            ffi_lock();
            int unk_unload_calls = g_st_mod_unload_calls;
            if (rt_st) {
                rt_st->cu.cuModuleUnload = g_st_orig_mod_unload;
                for (int ki = 1; ki < RT_MAX_KERNELS; ++ki) live_after_unk += rt_st->kernels[ki].in_use ? 1 : 0;
            }
            ffi_unlock();
            st_check(live_after_unk == live_before_unk && unk_unload_calls == 1,
                     "Sol M2 failed unknown-static load leaks zero kernel slots and unloads CUmodule once");
            st_check(alien_ml_dlpack_load_ptx(st, "r167_unk_zero_k", 32, 1, 1, 0,
                                              MOCK_UNK_ZERO_PTX, sizeof(MOCK_UNK_ZERO_PTX) - 1, &kid_unk_zero) == RT_FFI_OK &&
                         kid_unk_zero > 0,
                     "Sol M2 dyn_smem == 0 succeeds when cuFuncGetAttribute unavailable");
            snprintf(kcmd, sizeof(kcmd),
                     "V1 1 KERNEL_LAUNCH %d 1 1 1 32 1 1 0 1 r:f32:%" PRIu64 " smem=1024", kid_unk_zero, ha);
            st_check(st_rpc(st, kcmd, kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                         strncmp(kresp, "ERR ", 4) == 0 && strstr(kresp, "ERR_CUDA") != NULL,
                     "Sol M2 launch with smem > 0 on unknown-static kernel fails closed with ERR_CUDA");
            ffi_lock();
            if (rt_st) rt_st->cu.cuFuncGetAttribute = saved_get_attr;
            ffi_unlock();
            /* W31C: Header-level non-PTX DYN_SMEM=0/1 rejection (ERR_UNSUPPORTED, blob preserved!) +
             * O(1) kernel dedup hash table: dedup hit, dyn_smem upgrade on same handle, free/tombstone re-insert,
             * and full table stress up to RT_MAX_KERNELS - 1! */
            {
                uint64_t bid_c11 = 0;
                char c11_path[256] = {0};
                st_check(st_rpc(st, "V1 1 BLOB_ALLOC 128", kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                             sscanf(kresp, "OK %*s %" PRIu64 " %255s", &bid_c11, c11_path) == 2,
                         "W31C BLOB_ALLOC for non-PTX DYN_SMEM header rejection");
                {
                    FILE *bf = fopen(c11_path, "wb");
                    if (bf) { fputs("void alien_kernel_block(void) {}\n", bf); fclose(bf); }
                }
                snprintf(kcmd, sizeof(kcmd),
                         "V1 1 KERNEL_LOAD c11 w31c_c11_k 32 1 1 0 0 %" PRIu64 " DYN_SMEM=0", bid_c11);
                st_check(st_rpc(st, kcmd, kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                             strncmp(kresp, "ERR ", 4) == 0 && strstr(kresp, "ERR_UNSUPPORTED") != NULL,
                         "W31C c11 KERNEL_LOAD DYN_SMEM=0 rejected at header with ERR_UNSUPPORTED");
                snprintf(kcmd, sizeof(kcmd),
                         "V1 1 KERNEL_LOAD c11 w31c_c11_k 32 1 1 0 0 %" PRIu64 " DYN_SMEM=1", bid_c11);
                st_check(st_rpc(st, kcmd, kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                             strncmp(kresp, "ERR ", 4) == 0 && strstr(kresp, "ERR_UNSUPPORTED") != NULL,
                         "W31C c11 KERNEL_LOAD DYN_SMEM=1 rejected at header with ERR_UNSUPPORTED (blob preserved)");
                ffi_lock();
                RtBlob *b_kept = rt_st ? rt_blob_find(rt_st, bid_c11) : NULL;
                bool blob_still_live = (b_kept != NULL);
                if (b_kept) rt_blob_unlink(rt_st, b_kept);
                ffi_unlock();
                st_check(blob_still_live, "W31C rejected c11 DYN_SMEM=0/1 preserved code blob");

                static const char W31C_DEDUP_PTX[] =
                    ".version 8.0\n.target sm_80\n.address_size 64\n"
                    ".visible .entry w31c_dedup_k(.param .u64 p0, .param .s64 n0) { ret; }\n";
                int kd1 = -1, kd2 = -1, kd3 = -1;
                st_check(alien_ml_dlpack_load_ptx(st, "w31c_dedup_k", 32, 1, 1, 16384,
                                                  W31C_DEDUP_PTX, sizeof(W31C_DEDUP_PTX) - 1, &kd1) == RT_FFI_OK &&
                             kd1 > 0,
                         "W31C O(1) dedup initial PTX load (dyn_smem=16K)");
                st_check(alien_ml_dlpack_load_ptx(st, "w31c_dedup_k", 32, 1, 1, 16384,
                                                  W31C_DEDUP_PTX, sizeof(W31C_DEDUP_PTX) - 1, &kd2) == RT_FFI_OK &&
                             kd2 == kd1,
                         "W31C O(1) dedup identical reload returns same handle");
                st_check(alien_ml_dlpack_load_ptx(st, "w31c_dedup_k", 32, 1, 1, 65536,
                                                  W31C_DEDUP_PTX, sizeof(W31C_DEDUP_PTX) - 1, &kd3) == RT_FFI_OK &&
                             kd3 == kd1,
                         "W31C O(1) dedup reload with higher dyn_smem upgrades same handle in place");
                ffi_lock();
                uint32_t upg_smem = (rt_st && kd1 > 0) ? rt_st->kernels[kd1].configured_max_dyn_smem : 0u;
                bool freed_kd1 = rt_st && rt_kernel_free_slot(rt_st, kd1);
                ffi_unlock();
                st_check(upg_smem == 65536u && freed_kd1,
                         "W31C O(1) dedup upgraded configured_max_dyn_smem to 65536 and freed slot cleanly");
                int kd4 = -1;
                st_check(alien_ml_dlpack_load_ptx(st, "w31c_dedup_k", 32, 1, 1, 16384,
                                                  W31C_DEDUP_PTX, sizeof(W31C_DEDUP_PTX) - 1, &kd4) == RT_FFI_OK &&
                             kd4 == kd1,
                         "W31C O(1) free+reinsert across tombstone reuses freed slot");
                ffi_lock();
                if (rt_st && kd4 > 0) (void)rt_kernel_free_slot(rt_st, kd4);
                /* Seal 3: strict O(1) free-ID stack, full-table ERR_LIMIT + full-table dedup hit,
                 * tombstone chain re-lookup, automatic rehash trigger, and exact count/stack cleanup. */
                int stress_slots[RT_MAX_KERNELS];
                char stress_names[RT_MAX_KERNELS][32];
                int n_stress = 0;
                int base_count = rt_st ? rt_st->kernel_count : -1;
                bool stress_ok = (rt_st != NULL && base_count >= 0 &&
                                  rt_st->kernel_count + rt_st->kernel_free_top == rt_st->kernel_bump);
                bool rehash_observed = false;
                if (rt_st && stress_ok) {
                    char ec[64] = {0}, eb[128] = {0};
                    for (int si = 0; si < RT_MAX_KERNELS; ++si) {
                        char knm[32], kptx[256];
                        snprintf(knm, sizeof(knm), "w31c_fill_%d", si);
                        snprintf(kptx, sizeof(kptx),
                                 ".version 8.0\n.target sm_80\n.address_size 64\n"
                                 ".visible .entry %s(.param .u64 p0) { ret; }\n",
                                 knm);
                        int sid = rt_kernel_load(rt_st, true, knm, 32, 1, 1, 0, 0, 0, NULL,
                                                 (const uint8_t *)kptx, strlen(kptx), ec, eb, sizeof(eb));
                        if (sid > 0) {
                            stress_slots[n_stress] = sid;
                            snprintf(stress_names[n_stress], sizeof(stress_names[n_stress]), "%s", knm);
                            n_stress++;
                            if (rt_st->kernel_count + rt_st->kernel_free_top != rt_st->kernel_bump) stress_ok = false;
                            if ((si & 63) == 0) {
                                int dup = rt_kernel_load(rt_st, true, knm, 32, 1, 1, 0, 0, 0, NULL,
                                                         (const uint8_t *)kptx, strlen(kptx), ec, eb, sizeof(eb));
                                if (dup != sid) stress_ok = false;
                            }
                        } else {
                            if (strcmp(ec, "ERR_LIMIT") != 0 || rt_st->kernel_count != RT_MAX_KERNELS - 1 ||
                                rt_st->kernel_free_top != 0)
                                stress_ok = false;
                            break;
                        }
                    }
                    /* While completely full (4095 live), dedup lookup MUST still hit and new key MUST hit O(1) ERR_LIMIT. */
                    if (n_stress > 0) {
                        char kptx[256];
                        snprintf(kptx, sizeof(kptx),
                                 ".version 8.0\n.target sm_80\n.address_size 64\n"
                                 ".visible .entry %s(.param .u64 p0) { ret; }\n",
                                 stress_names[0]);
                        int full_dup = rt_kernel_load(rt_st, true, stress_names[0], 32, 1, 1, 0, 0, 0, NULL,
                                                      (const uint8_t *)kptx, strlen(kptx), ec, eb, sizeof(eb));
                        if (full_dup != stress_slots[0]) stress_ok = false;
                        ec[0] = '\0';
                        const char *ovf_ptx = ".version 8.0\n.target sm_80\n.address_size 64\n"
                                              ".visible .entry w31d_ovf(.param .u64 p0) { ret; }\n";
                        int ovf = rt_kernel_load(rt_st, true, "w31d_ovf", 32, 1, 1, 0, 0, 0, NULL,
                                                 (const uint8_t *)ovf_ptx, strlen(ovf_ptx), ec, eb, sizeof(eb));
                        if (ovf != -1 || strcmp(ec, "ERR_LIMIT") != 0) stress_ok = false;
                    }
                    /* Multi-wave half-free -> surviving re-lookup across tombstones -> refill to force auto-rehash. */
                    int half = n_stress / 2;
                    for (int wave = 0; wave < 3 && stress_ok; ++wave) {
                        for (int i = 0; i < half; ++i) {
                            if (!rt_kernel_free_slot(rt_st, stress_slots[i])) stress_ok = false;
                            stress_slots[i] = 0;
                        }
                        if (rt_st->kernel_free_top != half ||
                            rt_st->kernel_count + rt_st->kernel_free_top != rt_st->kernel_bump ||
                            rt_st->kernel_ht_used < rt_st->kernel_count)
                            stress_ok = false;
                        /* Re-lookup surviving upper-half entries across tombstone chains. */
                        for (int i = half; i < n_stress; i += 17) {
                            char kptx[256];
                            snprintf(kptx, sizeof(kptx),
                                     ".version 8.0\n.target sm_80\n.address_size 64\n"
                                     ".visible .entry %s(.param .u64 p0) { ret; }\n",
                                     stress_names[i]);
                            int hit = rt_kernel_load(rt_st, true, stress_names[i], 32, 1, 1, 0, 0, 0, NULL,
                                                     (const uint8_t *)kptx, strlen(kptx), ec, eb, sizeof(eb));
                            if (hit != stress_slots[i]) stress_ok = false;
                        }
                        /* Refill freed slots with brand-new names; pushes kernel_ht_used past 3/4 to trigger rehash. */
                        for (int i = 0; i < half; ++i) {
                            char knm[32], kptx[256];
                            snprintf(knm, sizeof(knm), "w31d_w%d_%d", wave, i);
                            snprintf(kptx, sizeof(kptx),
                                     ".version 8.0\n.target sm_80\n.address_size 64\n"
                                     ".visible .entry %s(.param .u64 p0) { ret; }\n",
                                     knm);
                            int prev_used = rt_st->kernel_ht_used;
                            int sid = rt_kernel_load(rt_st, true, knm, 32, 1, 1, 0, 0, 0, NULL,
                                                     (const uint8_t *)kptx, strlen(kptx), ec, eb, sizeof(eb));
                            if (sid <= 0) {
                                stress_ok = false;
                                break;
                            }
                            if (rt_st->kernel_ht_used < prev_used) rehash_observed = true;
                            stress_slots[i] = sid;
                            snprintf(stress_names[i], sizeof(stress_names[i]), "%s", knm);
                        }
                        /* Table is full again: confirm O(1) ERR_LIMIT after tombstone refill/rehash. */
                        ec[0] = '\0';
                        const char *ovf2_ptx = ".version 8.0\n.target sm_80\n.address_size 64\n"
                                               ".visible .entry w31d_ovf2(.param .u64 p0) { ret; }\n";
                        int ovf2 = rt_kernel_load(rt_st, true, "w31d_ovf2", 32, 1, 1, 0, 0, 0, NULL,
                                                  (const uint8_t *)ovf2_ptx, strlen(ovf2_ptx), ec, eb, sizeof(eb));
                        if (ovf2 != -1 || strcmp(ec, "ERR_LIMIT") != 0 || rt_st->kernel_free_top != 0)
                            stress_ok = false;
                    }
                    for (int i = 0; i < n_stress; ++i) {
                        if (stress_slots[i] > 0 && !rt_kernel_free_slot(rt_st, stress_slots[i])) stress_ok = false;
                    }
                    if (rt_st->kernel_count != base_count ||
                        rt_st->kernel_count + rt_st->kernel_free_top != rt_st->kernel_bump)
                        stress_ok = false;
                }
                ffi_unlock();
                st_check(stress_ok && rehash_observed && n_stress > 4000,
                         "W31D O(1) kernel free-ID stack, full ERR_LIMIT, tombstone re-lookup, auto-rehash & cleanup passed");
            }
            /* Failed PLAN_CREATE (ALLOC ZERO_ONCE output) must not mutate earlier KERNEL_LAUNCH SMEM attributes. */
            static const char MOCK_SIDE_PTX[] =
                ".version 8.0\n.target sm_80\n.address_size 64\n"
                ".visible .entry pcreate_side_k(.param .u64 p0, .param .s64 n0) { ret; }\n";
            int kid_side = -1;
            st_check(alien_ml_dlpack_load_ptx(st, "pcreate_side_k", 32, 1, 1, 0,
                                              MOCK_SIDE_PTX, sizeof(MOCK_SIDE_PTX) - 1, &kid_side) == RT_FFI_OK &&
                         kid_side > 0,
                     "load PTX kernel for PLAN_CREATE side-effect guard");
            snprintf(kcmd, sizeof(kcmd),
                     "V1 1 PLAN_CREATE_INLINE INPUTS 1;OUTPUTS 1 1;NOPS 2;"
                     "KERNEL_LAUNCH %d 1 1 1 32 1 1 0 1 r:f32:p:0 smem=65536;ALLOC f32 4 ZERO_ONCE",
                     kid_side);
            st_check(st_rpc(st, kcmd, kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                         strncmp(kresp, "ERR ", 4) == 0 && strstr(kresp, "ERR_INVALID_ARG") != NULL,
                     "PLAN_CREATE rejects ALLOC ZERO_ONCE output after KERNEL_LAUNCH smem");
            ffi_lock();
            uint32_t side_cfg = (rt_st && kid_side > 0) ? rt_st->kernels[kid_side].configured_max_dyn_smem : 999u;
            ffi_unlock();
            st_check(side_cfg == 0u,
                     "failed PLAN_CREATE leaves earlier kernel configured_max_dyn_smem untouched (0)");
            /* Wire KERNEL_LOAD with bad dims or during CGRAPH_BEGIN must fail closed without unlinking blob
             * or invoking cuModuleLoadDataEx mid-capture. */
            static const char MOCK_CAP_PTX[] =
                ".version 8.0\n.target sm_80\n.address_size 64\n"
                ".visible .entry cap_guard_k(.param .u64 p0, .param .s64 n0) { ret; }\n";
            uint64_t bid_cap = 0;
            st_check(st_rpc(st, "V1 1 BLOB_ALLOC 512", kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                         sscanf(kresp, "OK %*s %" SCNu64 " %255s", &bid_cap, bpath) == 2,
                     "BLOB_ALLOC for KERNEL_LOAD capture/dims guard");
            {
                FILE *bf = fopen(bpath, "wb");
                st_check(bf != NULL && fwrite(MOCK_CAP_PTX, 1, sizeof(MOCK_CAP_PTX) - 1, bf) ==
                                           sizeof(MOCK_CAP_PTX) - 1,
                         "write PTX blob for KERNEL_LOAD capture/dims guard");
                if (bf) fclose(bf);
            }
            snprintf(kcmd, sizeof(kcmd), "V1 1 KERNEL_LOAD ptx cap_guard_k 0 1 1 0 0 %" PRIu64, bid_cap);
            st_check(st_rpc(st, kcmd, kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                         strncmp(kresp, "ERR ", 4) == 0 && strstr(kresp, "ERR_INVALID_ARG") != NULL,
                     "KERNEL_LOAD bad bx=0 fails closed with ERR_INVALID_ARG without unlinking blob");
            snprintf(kcmd, sizeof(kcmd), "V1 1 KERNEL_LOAD ptx cap_guard_k 1 0 1 0 0 %" PRIu64, bid_cap);
            st_check(st_rpc(st, kcmd, kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                         strncmp(kresp, "ERR ", 4) == 0 && strstr(kresp, "ERR_INVALID_ARG") != NULL,
                     "KERNEL_LOAD bad by=0 fails closed without unlinking blob");
            snprintf(kcmd, sizeof(kcmd), "V1 1 KERNEL_LOAD ptx cap_guard_k 1 1 0 0 0 %" PRIu64, bid_cap);
            st_check(st_rpc(st, kcmd, kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                         strncmp(kresp, "ERR ", 4) == 0 && strstr(kresp, "ERR_INVALID_ARG") != NULL,
                     "KERNEL_LOAD bad bz=0 fails closed without unlinking blob");
            snprintf(kcmd, sizeof(kcmd), "V1 1 KERNEL_LOAD ptx cap_guard_k 4294967296 1 1 0 0 %" PRIu64, bid_cap);
            st_check(st_rpc(st, kcmd, kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                         strncmp(kresp, "ERR ", 4) == 0 && strstr(kresp, "ERR_INVALID_ARG") != NULL,
                     "KERNEL_LOAD bad bx>u32 fails closed without unlinking blob");
            snprintf(kcmd, sizeof(kcmd), "V1 1 KERNEL_LOAD ptx cap_guard_k 1 4294967296 1 0 0 %" PRIu64, bid_cap);
            st_check(st_rpc(st, kcmd, kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                         strncmp(kresp, "ERR ", 4) == 0 && strstr(kresp, "ERR_INVALID_ARG") != NULL,
                     "KERNEL_LOAD bad by>u32 fails closed without unlinking blob");
            snprintf(kcmd, sizeof(kcmd), "V1 1 KERNEL_LOAD ptx cap_guard_k 1 1 4294967296 0 0 %" PRIu64, bid_cap);
            st_check(st_rpc(st, kcmd, kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                         strncmp(kresp, "ERR ", 4) == 0 && strstr(kresp, "ERR_INVALID_ARG") != NULL,
                     "KERNEL_LOAD bad bz>u32 fails closed without unlinking blob");
            snprintf(kcmd, sizeof(kcmd), "V1 1 KERNEL_LOAD ptx cap_guard_k 32 1 1 -1 0 %" PRIu64, bid_cap);
            st_check(st_rpc(st, kcmd, kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                         strncmp(kresp, "ERR ", 4) == 0 && strstr(kresp, "ERR_INVALID_ARG") != NULL,
                     "KERNEL_LOAD bad smem=-1 fails closed without unlinking blob");
            snprintf(kcmd, sizeof(kcmd), "V1 1 KERNEL_LOAD ptx cap_guard_k 32 1 1 4294967296 0 %" PRIu64, bid_cap);
            st_check(st_rpc(st, kcmd, kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                         strncmp(kresp, "ERR ", 4) == 0 && strstr(kresp, "ERR_INVALID_ARG") != NULL,
                     "KERNEL_LOAD bad smem>u32 fails closed without unlinking blob");
            {
                char long_kn[129];
                memset(long_kn, 'k', 128);
                long_kn[128] = '\0';
                snprintf(kcmd, sizeof(kcmd), "V1 1 KERNEL_LOAD ptx %s 32 1 1 0 0 %" PRIu64, long_kn, bid_cap);
                st_check(st_rpc(st, kcmd, kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                             strncmp(kresp, "ERR ", 4) == 0 && strstr(kresp, "ERR_INVALID") != NULL,
                         "KERNEL_LOAD 128-byte name returns ERR_INVALID without unlinking blob");
            }
            st_check(st_rpc(st, "V1 1 CGRAPH_BEGIN", kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                         strncmp(kresp, "OK ", 3) == 0,
                     "CGRAPH_BEGIN before KERNEL_LOAD capture guard");
            snprintf(kcmd, sizeof(kcmd), "V1 1 KERNEL_LOAD ptx cap_guard_k 32 1 1 0 0 %" PRIu64, bid_cap);
            st_check(st_rpc(st, kcmd, kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                         strncmp(kresp, "ERR ", 4) == 0 && strstr(kresp, "ERR_CAPTURE") != NULL,
                     "KERNEL_LOAD ptx during CGRAPH_BEGIN returns ERR_CAPTURE without unlinking blob");
            /* Wire C11 KERNEL_LOAD during capture must not trip the PTX-only ERR_CAPTURE guard. */
            {
                uint64_t bid_c11 = 0;
                char c11path[256] = {0};
                st_check(st_rpc(st, "V1 1 BLOB_ALLOC 64", kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                             sscanf(kresp, "OK %*s %" SCNu64 " %255s", &bid_c11, c11path) == 2,
                         "BLOB_ALLOC for C11 capture non-regression check");
                FILE *cf = fopen(c11path, "wb");
                const char *bad_c11 = "#include <stdio.h>\n";
                st_check(cf != NULL && fwrite(bad_c11, 1, strlen(bad_c11), cf) == strlen(bad_c11),
                         "write C11 blob for capture non-regression check");
                if (cf) fclose(cf);
                st_check(st_rpc(st, "V1 1 CGRAPH_BEGIN", kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                             strncmp(kresp, "OK ", 3) == 0,
                         "CGRAPH_BEGIN before wire C11 KERNEL_LOAD check");
                snprintf(kcmd, sizeof(kcmd), "V1 1 KERNEL_LOAD c11 c11_cap_k 32 1 1 0 0 %" PRIu64, bid_c11);
                st_check(st_rpc(st, kcmd, kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                             strncmp(kresp, "ERR ", 4) == 0 && strstr(kresp, "ERR_COMPILE") != NULL &&
                             strstr(kresp, "ERR_CAPTURE") == NULL,
                         "wire KERNEL_LOAD c11 during CGRAPH_BEGIN is not rejected as ERR_CAPTURE");
            }
            snprintf(kcmd, sizeof(kcmd), "V1 1 KERNEL_LOAD ptx cap_guard_k 32 1 1 0 0 %" PRIu64, bid_cap);
            int kid_cap_ok = -1;
            st_check(st_rpc(st, kcmd, kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                         sscanf(kresp, "OK %*s %d", &kid_cap_ok) == 1 && kid_cap_ok > 0,
                     "same blob loads cleanly after capture abort (proves blob remained intact)");
            /* Direct rt_kernel_load mid-capture guard: PTX returns ERR_CAPTURE with 0 module loads,
             * C11 is not blocked by ERR_CAPTURE, and CGRAPH_END completes cleanly. */
            {
                st_check(st_rpc(st, "V1 1 CGRAPH_BEGIN", kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                             strncmp(kresp, "OK ", 3) == 0,
                         "CGRAPH_BEGIN before direct rt_kernel_load capture guard");
                int dkid_ptx = 0, dkid_c11 = 0, mod_calls = -1;
                char dec1[64] = {0}, deb1[256] = {0}, dec2[64] = {0}, deb2[256] = {0};
                ffi_lock();
                if (rt_st && ffi_bind_cuda(rt_st) == RT_FFI_OK) {
                    g_st_mod_orig_load = rt_st->cu.cuModuleLoadDataEx;
                    g_st_mod_load_calls = 0;
                    rt_st->cu.cuModuleLoadDataEx = st_hook_mod_load;
                    dkid_ptx = rt_kernel_load(rt_st, true, "cap_direct_ptx", 32, 1, 1, 0, 0, 0, NULL,
                                              (const uint8_t *)MOCK_CAP_PTX, sizeof(MOCK_CAP_PTX) - 1,
                                              dec1, deb1, sizeof(deb1));
                    const char *bad_c11 = "#include <stdio.h>\n";
                    dkid_c11 = rt_kernel_load(rt_st, false, "cap_direct_c11", 32, 1, 1, 0, 0, 0, NULL,
                                              (const uint8_t *)bad_c11, strlen(bad_c11),
                                              dec2, deb2, sizeof(deb2));
                    mod_calls = g_st_mod_load_calls;
                    rt_st->cu.cuModuleLoadDataEx = g_st_mod_orig_load;
                    ffi_unbind_cuda(rt_st);
                }
                ffi_unlock();
                st_check(dkid_ptx < 0 && strcmp(dec1, "ERR_CAPTURE") == 0 && mod_calls == 0,
                         "direct rt_kernel_load PTX mid-capture returns ERR_CAPTURE with 0 cuModuleLoadDataEx calls");
                st_check(dkid_c11 < 0 && strcmp(dec2, "ERR_COMPILE") == 0,
                         "direct rt_kernel_load C11 mid-capture is not rejected as ERR_CAPTURE");
                uint64_t cap_gid = 0;
                st_check(st_rpc(st, "V1 1 CGRAPH_END", kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                             sscanf(kresp, "OK %*s %" SCNu64, &cap_gid) == 1 && cap_gid > 0,
                         "CGRAPH_END succeeds cleanly after direct rt_kernel_load capture guard");
                if (cap_gid > 0) {
                    snprintf(kcmd, sizeof(kcmd), "V1 1 CGRAPH_FREE %" PRIu64, cap_gid);
                    st_check(st_rpc(st, kcmd, kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                                 strncmp(kresp, "OK ", 3) == 0,
                             "CGRAPH_FREE after direct rt_kernel_load capture guard");
                }
            }
            /* ALLOC zero-fill cuMemsetD8Async failure mid-capture must call rt_cgraph_mark_failed
             * in both rt_plan_exec_alloc and exec_compute_op. */
            {
                st_check(st_rpc(st, "V1 1 CGRAPH_BEGIN", kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                             strncmp(kresp, "OK ", 3) == 0,
                         "CGRAPH_BEGIN before ALLOC memset capture-failure guard");
                bool plan_alloc_ok = true, plan_marked = false;
                bool op_alloc_ok = true, op_marked = false;
                uint64_t ah1 = 999, ah2 = 999;
                ffi_lock();
                if (rt_st && rt_st->cu.is_capturing && rt_st->cu.capturing_gid > 0 &&
                    ffi_bind_cuda(rt_st) == RT_FFI_OK) {
                    int gid = rt_st->cu.capturing_gid;
                    g_st_memset_orig = rt_st->cu.cuMemsetD8Async;
                    g_st_memset_fail = true;
                    rt_st->cu.cuMemsetD8Async = st_hook_memset;
                    RtPlanOp aop;
                    memset(&aop, 0, sizeof(aop));
                    aop.kind = POP_ALLOC;
                    aop.dtype = DT_F32;
                    aop.dims[0] = 16;
                    aop.dims[1] = 0;
                    char aec[64] = {0}, aeb[256] = {0};
                    rt_st->cgraphs[gid].failed_capture = false;
                    plan_alloc_ok = rt_plan_exec_alloc(rt_st, &aop, &ah1, aec, aeb, sizeof(aeb));
                    plan_marked = rt_st->cgraphs[gid].failed_capture;
                    rt_st->cgraphs[gid].failed_capture = false;
                    char t0[] = "ALLOC", t1[] = "f32", t2[] = "16";
                    char *atoks[3] = {t0, t1, t2};
                    aec[0] = '\0'; aeb[0] = '\0';
                    op_alloc_ok = exec_compute_op(rt_st, atoks, 3, false, NULL, 0, &ah2, aec, aeb, sizeof(aeb));
                    op_marked = rt_st->cgraphs[gid].failed_capture;
                    g_st_memset_fail = false;
                    rt_st->cu.cuMemsetD8Async = g_st_memset_orig;
                    ffi_unbind_cuda(rt_st);
                }
                ffi_unlock();
                st_check(!plan_alloc_ok && ah1 == 0 && plan_marked,
                         "rt_plan_exec_alloc marks active capture failed on cuMemsetD8Async error");
                st_check(!op_alloc_ok && ah2 == 0 && op_marked,
                         "exec_compute_op ALLOC marks active capture failed on cuMemsetD8Async error");
                st_check(st_rpc(st, "V1 1 CGRAPH_END", kresp, sizeof(kresp), &kn) == RT_FFI_OK &&
                             strncmp(kresp, "ERR ", 4) == 0,
                         "CGRAPH_END fails closed after ALLOC memset marked capture failed");
            }
        }
        /* Verify real PLAN_RUN + real DLPack plan_run_ptrs capture/free maintain live_plan_cgraph_count
         * without manually touching counters: pid already captured via PLAN_RUN (count==1), pid_dlp
         * captures via dlp_plan_run_cgraph -> rt_plan_cg_set_exec (count==2), and PLAN_FREE drops 2->1->0. */
        {
            ffi_lock();
            int pc1 = rt_st ? rt_st->live_plan_cgraph_count : -1;
            bool live1 = rt_lt_graphs_live(rt_st);
            CUdeviceptr pa = 0, pb = 0, po = 0;
            uint64_t dlp_stream = 0;
            if (rt_st) {
                dlp_stream = (uint64_t)(uintptr_t)rt_st->cu.stream;
                RtSlot *sa_s = rt_lookup_handle(rt_st, ha);
                RtSlot *sb_s = rt_lookup_handle(rt_st, hb);
                RtSlot *so_s = rt_lookup_handle(rt_st, ho);
                if (sa_s) pa = sa_s->dev_ptr;
                if (sb_s) pb = sb_s->dev_ptr;
                if (so_s) po = so_s->dev_ptr;
            }
            ffi_unlock();
            st_check(pc1 == 1 && live1 && pa && pb && po,
                     "PLAN_RUN capture sets live_plan_cgraph_count == 1 and rt_lt_graphs_live == true");
            uint64_t pid_dlp = st_op(st, "V1 1 PLAN_CREATE_INLINE INPUTS 2;OUTPUTS 1 0;NOPS 1;EW_BINARY add p:0 p:1");
            RtDlPtrArg dlp_in[2] = {
                {(uint64_t)pa, 4, RT_FFI_F32, 0u},
                {(uint64_t)pb, 4, RT_FFI_F32, 0u},
            };
            RtDlPtrArg dlp_out[1] = {{(uint64_t)po, 4, RT_FFI_F32, 0u}};
            setenv("ALIEN_ML_PLAN_CGRAPH", "1", 1);
            int32_t drc1 = alien_ml_dlpack_plan_run_ptrs(st, (int64_t)pid_dlp, dlp_stream, 2, dlp_in, 1, dlp_out, 0u);
            int32_t drc2 = alien_ml_dlpack_plan_run_ptrs(st, (int64_t)pid_dlp, dlp_stream, 2, dlp_in, 1, dlp_out, 0u);
            unsetenv("ALIEN_ML_PLAN_CGRAPH");
            ffi_lock();
            int pc2 = rt_st ? rt_st->live_plan_cgraph_count : -1;
            bool live2 = rt_lt_graphs_live(rt_st);
            ffi_unlock();
            st_check(pid_dlp > 0 && drc1 == RT_FFI_OK && drc2 == RT_FFI_OK && pc2 == 2 && live2,
                     "DLPack plan_run_ptrs capture routes through rt_plan_cg_set_exec (live_plan_cgraph_count == 2)");
            char dcmd[64];
            snprintf(dcmd, sizeof(dcmd), "V1 1 PLAN_FREE %" PRIu64, pid_dlp);
            st_check(st_rpc(st, dcmd, outp, sizeof(outp), &pn) == RT_FFI_OK, "DLPack mock plan free");
            ffi_lock();
            int pc_after_dlp = rt_st ? rt_st->live_plan_cgraph_count : -1;
            ffi_unlock();
            st_check(pc_after_dlp == 1, "DLPack PLAN_FREE decrements live_plan_cgraph_count (2 -> 1)");
        }
        /* End-to-end ALLOC ZERO_ONCE PLAN_CREATE_INLINE + 6x PLAN_RUN (1 capture + 5 replays) +
         * dirty-scratch replay guard + PLAN_FREE under the real context-tracking CUDA driver mock. */
        {
            const float zo_in[4] = {1.5f, 2.5f, 3.5f, 4.5f};
            uint64_t hz = 0;
            st_check(alien_ml_ffi_upload(st, RT_FFI_F32, zo_in, 4, &hz) == RT_FFI_OK && hz > 0,
                     "ZERO_ONCE e2e mock upload input");
            setenv("ALIEN_ML_PLAN_CGRAPH", "1", 1);
            uint64_t pid_zo = st_op(
                st, "V1 1 PLAN_CREATE_INLINE INPUTS 1;OUTPUTS 1 1;NOPS 2;ALLOC f32 4 ZERO_ONCE;EW_BINARY add p:0 r:0");
            st_check(pid_zo > 0, "ZERO_ONCE e2e PLAN_CREATE_INLINE succeeds");
            int64_t zo_ins[1] = {(int64_t)hz};
            for (int ri = 0; ri < 6; ++ri) {
                int64_t zo_outs[1] = {0};
                int32_t zo_nout = 0;
                float zo_got[4] = {0};
                uint64_t zo_nb = 0;
                st_check(alien_ml_ffi_plan_run_handles(st, (int32_t)pid_zo, zo_ins, 1, zo_outs, 1, &zo_nout, 0u) ==
                                 RT_FFI_OK &&
                             zo_nout == 1 && zo_outs[0] > 0,
                         "ZERO_ONCE e2e PLAN_RUN succeeds");
                st_check(alien_ml_ffi_download(st, (uint64_t)zo_outs[0], zo_got, sizeof(zo_got), &zo_nb) == RT_FFI_OK &&
                             zo_nb == sizeof(zo_got) && zo_got[0] == 1.5f && zo_got[1] == 2.5f &&
                             zo_got[2] == 3.5f && zo_got[3] == 4.5f,
                         "ZERO_ONCE e2e PLAN_RUN returns exact input+0 output (all 4 elems)");
                st_check(alien_ml_ffi_free(st, (uint64_t)zo_outs[0]) == RT_FFI_OK, "ZERO_ONCE e2e free output");
            }
            const float zo_garbage[4] = {99.0f, 88.0f, 77.0f, 66.0f};
            ffi_lock();
            RtCompiledPlan *pl_zo = rt_st ? rt_plan_lookup(rt_st, (int)pid_zo) : NULL;
            uint64_t zo_caps = pl_zo ? pl_zo->cg_captures : 0u;
            uint64_t zo_reps = pl_zo ? pl_zo->cg_replays : 0u;
            CUdeviceptr zo_ptr = (pl_zo && pl_zo->ops[0].dscratch) ? pl_zo->ops[0].dscratch->ptr : 0;
            bool zo_in_cg_scratch = false;
            for (int si = 0; pl_zo && si < pl_zo->cg_n_scratch; ++si) {
                if (pl_zo->cg_scratch_bufs[si].dev_ptr == zo_ptr) zo_in_cg_scratch = true;
            }
            bool zo_poison1 = st_zo_poison_scratch(rt_st, zo_ptr, zo_garbage);
            if (pl_zo && zo_poison1) rt_plan_scratch_mark_dirty(pl_zo);
            bool zo_o1_dirty = rt_plan_has_dirty_zero_once(pl_zo);
            ffi_unlock();
            st_check(zo_caps == 1u && zo_reps == 5u && zo_ptr != 0 && !zo_in_cg_scratch && zo_poison1 && zo_o1_dirty,
                     "ZERO_ONCE e2e captures=1 replays=5, borrowed dscratch excluded from cg_scratch_bufs, verified poison & O(1) dirty=true");
            /* 1) FFI dirty-scratch PLAN_RUN must destroy stale graph, overwrite garbage with 0, recapture (1->2). */
            int64_t zo_outs2[1] = {0};
            int32_t zo_nout2 = 0;
            float zo_got2[4] = {0};
            uint64_t zo_nb2 = 0;
            st_check(alien_ml_ffi_plan_run_handles(st, (int32_t)pid_zo, zo_ins, 1, zo_outs2, 1, &zo_nout2, 0u) ==
                             RT_FFI_OK &&
                         zo_nout2 == 1 && zo_outs2[0] > 0,
                     "ZERO_ONCE e2e FFI dirty-scratch PLAN_RUN forces clean recapture");
            st_check(alien_ml_ffi_download(st, (uint64_t)zo_outs2[0], zo_got2, sizeof(zo_got2), &zo_nb2) == RT_FFI_OK &&
                         zo_got2[0] == 1.5f && zo_got2[1] == 2.5f && zo_got2[2] == 3.5f && zo_got2[3] == 4.5f,
                     "ZERO_ONCE e2e FFI dirty-scratch recapture returns exact re-zeroed output (all 4 elems)");
            st_check(alien_ml_ffi_free(st, (uint64_t)zo_outs2[0]) == RT_FFI_OK, "ZERO_ONCE e2e free FFI recapture output");
            ffi_lock();
            uint64_t zo_caps2 = pl_zo ? pl_zo->cg_captures : 0u;
            bool zo_clean2 = pl_zo && !rt_plan_has_dirty_zero_once(pl_zo) &&
                             pl_zo->ops[0].dscratch && !pl_zo->ops[0].dscratch->dirty;
            bool zo_poison2 = st_zo_poison_scratch(rt_st, zo_ptr, zo_garbage);
            if (pl_zo && zo_poison2) rt_plan_scratch_mark_dirty(pl_zo);
            ffi_unlock();
            st_check(zo_caps2 == 2u && zo_clean2 && zo_poison2,
                     "ZERO_ONCE e2e FFI dirty replay guard incremented captures 1->2, cleared O(1) dirty flag & verified poison #2");
            /* 2) Daemon RPC PLAN_RUN dirty-scratch replay guard must re-zero garbage and recapture (2->3). */
            char rcmd[128], rresp[256];
            size_t rlen = 0;
            snprintf(rcmd, sizeof(rcmd), "V1 1 PLAN_RUN %" PRIu64 " 1 %" PRIu64 " 0", pid_zo, hz);
            st_check(st_rpc(st, rcmd, rresp, sizeof(rresp), &rlen) == RT_FFI_OK && strncmp(rresp, "OK ", 3) == 0,
                     "ZERO_ONCE e2e daemon RPC dirty-scratch PLAN_RUN forces clean recapture");
            uint64_t rpc_hout = 0;
            st_check(sscanf(rresp, "OK %*s %" PRIu64, &rpc_hout) == 1 && rpc_hout > 0,
                     "ZERO_ONCE e2e daemon RPC PLAN_RUN parsed output handle");
            float zo_got3[4] = {0};
            uint64_t zo_nb3 = 0;
            st_check(alien_ml_ffi_download(st, rpc_hout, zo_got3, sizeof(zo_got3), &zo_nb3) == RT_FFI_OK &&
                         zo_got3[0] == 1.5f && zo_got3[1] == 2.5f && zo_got3[2] == 3.5f && zo_got3[3] == 4.5f,
                     "ZERO_ONCE e2e daemon RPC dirty-scratch recapture returns exact re-zeroed output (all 4 elems)");
            st_check(alien_ml_ffi_free(st, rpc_hout) == RT_FFI_OK, "ZERO_ONCE e2e free daemon RPC output");
            ffi_lock();
            uint64_t zo_caps3 = pl_zo ? pl_zo->cg_captures : 0u;
            bool zo_clean3 = pl_zo && !rt_plan_has_dirty_zero_once(pl_zo);
            CUdeviceptr p_hz = 0, p_ho = 0;
            uint64_t zo_stream = (uint64_t)(uintptr_t)rt_st->cu.stream;
            if (rt_lookup_handle(rt_st, hz)) p_hz = rt_lookup_handle(rt_st, hz)->dev_ptr;
            if (rt_lookup_handle(rt_st, ho)) p_ho = rt_lookup_handle(rt_st, ho)->dev_ptr;
            bool zo_poison3 = st_zo_poison_scratch(rt_st, zo_ptr, zo_garbage);
            if (pl_zo && zo_poison3) rt_plan_scratch_mark_dirty(pl_zo);
            ffi_unlock();
            st_check(zo_caps3 == 3u && zo_clean3 && p_hz && p_ho && zo_poison3,
                     "ZERO_ONCE e2e daemon RPC dirty guard incremented captures 2->3, cleared O(1) dirty flag & verified poison #3");
            /* 3) DLPack alien_ml_dlpack_plan_run_ptrs dirty-scratch replay guard must re-zero and recapture (3->4). */
            RtDlPtrArg zdlp_in[1] = {{(uint64_t)p_hz, 4, RT_FFI_F32, 0u}};
            RtDlPtrArg zdlp_out[1] = {{(uint64_t)p_ho, 4, RT_FFI_F32, 0u}};
            st_check(alien_ml_dlpack_plan_run_ptrs(st, (int64_t)pid_zo, zo_stream, 1, zdlp_in, 1, zdlp_out, 0u) ==
                         RT_FFI_OK,
                     "ZERO_ONCE e2e DLPack dirty-scratch plan_run_ptrs forces clean recapture");
            float zo_got4[4] = {0};
            uint64_t zo_nb4 = 0;
            st_check(alien_ml_ffi_download(st, ho, zo_got4, sizeof(zo_got4), &zo_nb4) == RT_FFI_OK &&
                         zo_got4[0] == 1.5f && zo_got4[1] == 2.5f && zo_got4[2] == 3.5f && zo_got4[3] == 4.5f,
                     "ZERO_ONCE e2e DLPack dirty-scratch recapture returns exact re-zeroed output (all 4 elems)");
            ffi_lock();
            uint64_t zo_caps4 = pl_zo ? pl_zo->cg_captures : 0u;
            bool zo_clean4 = pl_zo && !rt_plan_has_dirty_zero_once(pl_zo);
            ffi_unlock();
            st_check(zo_caps4 == 4u && zo_clean4,
                     "ZERO_ONCE e2e DLPack dirty guard incremented captures 3->4 and cleared O(1) dirty flag");
            /* 4) Sol M1 regression: failed run inside caller CGRAPH_BEGIN marks live captured plan dirty;
             * a subsequent clean caller CGRAPH_BEGIN capture MUST NOT call rt_plan_cg_destroy mid-capture,
             * must complete capture cleanly, replay exact output, and free with 0 leaks. */
            const int32_t bad_i32[4] = {1, 2, 3, 4};
            uint64_t hz_bad = 0;
            st_check(alien_ml_ffi_upload(st, RT_FFI_I32, bad_i32, 4, &hz_bad) == RT_FFI_OK && hz_bad > 0,
                     "ZERO_ONCE Sol M1 upload wrong-dtype handle");
            st_check(st_rpc(st, "V1 1 CGRAPH_BEGIN", rresp, sizeof(rresp), &rlen) == RT_FFI_OK &&
                         strncmp(rresp, "OK ", 3) == 0,
                     "ZERO_ONCE Sol M1 caller CGRAPH_BEGIN #1");
            snprintf(rcmd, sizeof(rcmd), "V1 1 PLAN_RUN %" PRIu64 " 1 %" PRIu64 " 0", pid_zo, hz_bad);
            st_check(st_rpc(st, rcmd, rresp, sizeof(rresp), &rlen) == RT_FFI_OK && strncmp(rresp, "ERR ", 4) == 0,
                     "ZERO_ONCE Sol M1 wrong-dtype PLAN_RUN inside caller CGRAPH_BEGIN fails & marks dirty");
            st_check(st_rpc(st, "V1 1 CGRAPH_END", rresp, sizeof(rresp), &rlen) == RT_FFI_OK &&
                         strncmp(rresp, "ERR ", 4) == 0,
                     "ZERO_ONCE Sol M1 caller CGRAPH_END #1 cleanly aborts failed capture");
            ffi_lock();
            bool still_cap_and_dirty = pl_zo && pl_zo->cg_captured && rt_plan_has_dirty_zero_once(pl_zo);
            ffi_unlock();
            st_check(still_cap_and_dirty,
                     "ZERO_ONCE Sol M1 plan stays cg_captured && zero_once_dirty after failed capture #1");
            /* Clean caller CGRAPH_BEGIN while pl_zo->cg_captured && zero_once_dirty is live. */
            st_check(st_rpc(st, "V1 1 CGRAPH_BEGIN", rresp, sizeof(rresp), &rlen) == RT_FFI_OK &&
                         strncmp(rresp, "OK ", 3) == 0,
                     "ZERO_ONCE Sol M1 clean caller CGRAPH_BEGIN #2 while dirty graph live");
            snprintf(rcmd, sizeof(rcmd), "V1 1 PLAN_RUN %" PRIu64 " 1 %" PRIu64 " 0", pid_zo, hz);
            st_check(st_rpc(st, rcmd, rresp, sizeof(rresp), &rlen) == RT_FFI_OK && strncmp(rresp, "OK ", 3) == 0,
                     "ZERO_ONCE Sol M1 daemon PLAN_RUN inside caller CGRAPH_BEGIN #2 defers teardown & succeeds");
            uint64_t cg_hout1 = 0;
            st_check(sscanf(rresp, "OK %*s %" PRIu64, &cg_hout1) == 1 && cg_hout1 > 0,
                     "ZERO_ONCE Sol M1 parsed captured daemon output handle");
            int64_t cg_outs[1] = {0};
            int32_t cg_nout = 0;
            st_check(alien_ml_ffi_plan_run_handles(st, (int32_t)pid_zo, zo_ins, 1, cg_outs, 1, &cg_nout, 0u) ==
                             RT_FFI_OK &&
                         cg_nout == 1 && cg_outs[0] > 0,
                     "ZERO_ONCE Sol M1 FFI PLAN_RUN inside caller CGRAPH_BEGIN #2 defers teardown & succeeds");
            st_check(st_rpc(st, "V1 1 CGRAPH_END", rresp, sizeof(rresp), &rlen) == RT_FFI_OK &&
                         strncmp(rresp, "OK ", 3) == 0,
                     "ZERO_ONCE Sol M1 clean caller CGRAPH_END #2 succeeds");
            uint64_t zo_gid2 = 0;
            st_check(sscanf(rresp, "OK %*s %" PRIu64, &zo_gid2) == 1 && zo_gid2 > 0,
                     "ZERO_ONCE Sol M1 parsed caller graph id #2");
            snprintf(rcmd, sizeof(rcmd), "V1 1 CGRAPH_RUN %" PRIu64 " 1", zo_gid2);
            st_check(st_rpc(st, rcmd, rresp, sizeof(rresp), &rlen) == RT_FFI_OK && strncmp(rresp, "OK ", 3) == 0,
                     "ZERO_ONCE Sol M1 caller CGRAPH_RUN #2 succeeds");
            float zo_got5[4] = {0};
            uint64_t zo_nb5 = 0;
            st_check(alien_ml_ffi_download(st, cg_hout1, zo_got5, sizeof(zo_got5), &zo_nb5) == RT_FFI_OK &&
                         zo_got5[0] == 1.5f && zo_got5[1] == 2.5f && zo_got5[2] == 3.5f && zo_got5[3] == 4.5f,
                     "ZERO_ONCE Sol M1 caller CGRAPH_RUN #2 produces exact output (all 4 elems)");
            snprintf(rcmd, sizeof(rcmd), "V1 1 CGRAPH_FREE %" PRIu64, zo_gid2);
            st_check(st_rpc(st, rcmd, rresp, sizeof(rresp), &rlen) == RT_FFI_OK && strncmp(rresp, "OK ", 3) == 0,
                     "ZERO_ONCE Sol M1 caller CGRAPH_FREE #2 succeeds");
            st_check(alien_ml_ffi_free(st, cg_hout1) == RT_FFI_OK &&
                         alien_ml_ffi_free(st, (uint64_t)cg_outs[0]) == RT_FFI_OK &&
                         alien_ml_ffi_free(st, hz_bad) == RT_FFI_OK,
                     "ZERO_ONCE Sol M1 free caller-capture handles");
            /* 5) Mid-warmup kernel-launch failure on a plan with a pooled warm-up op + ALLOC ZERO_ONCE
             * must drain the CUDA stream BEFORE freeing warm_reg_h and BEFORE the eager rerun launches. */
            {
                float wu_in[2049];
                for (int wi = 0; wi < 2049; ++wi) wu_in[wi] = (float)(wi + 1);
                uint64_t hwu = 0;
                st_check(alien_ml_ffi_upload(st, RT_FFI_F32, wu_in, 2049, &hwu) == RT_FFI_OK && hwu > 0,
                         "ZERO_ONCE warmup-drain upload 2049-float input");
                uint64_t pid_wu = st_op(
                    st, "V1 1 PLAN_CREATE_INLINE INPUTS 1;OUTPUTS 1 2;NOPS 3;"
                        "EW_BINARY add p:0 p:0;ALLOC f32 2049 ZERO_ONCE;EW_BINARY add r:0 r:1");
                st_check(pid_wu > 0, "ZERO_ONCE warmup-drain PLAN_CREATE_INLINE succeeds");
                int wu_active_before = -1;
                ffi_lock();
                if (rt_st) {
                    wu_active_before = rt_st->active_handles;
                    g_st_wu_rt = rt_st;
                    g_st_wu_pl = rt_plan_lookup(rt_st, (int)pid_wu);
                    g_st_wu_orig_launch = rt_st->cu.cuLaunchKernel;
                    g_st_wu_orig_sync = rt_st->cu.cuStreamSynchronize;
                    rt_st->cu.cuLaunchKernel = st_wu_hook_launch;
                    rt_st->cu.cuStreamSynchronize = st_wu_hook_sync;
                    g_st_wu_syncs_before_eager = 0;
                    g_st_wu_active_at_sync = -1;
                    g_st_wu_active_at_eager = -1;
                    g_st_wu_failed = false;
                    g_st_wu_eager_launched = false;
                    g_st_wu_fail_drain_sync = false;
                }
                ffi_unlock();
                snprintf(rcmd, sizeof(rcmd), "V1 1 PLAN_RUN %" PRIu64 " 1 %" PRIu64 " 0", pid_wu, hwu);
                st_check(st_rpc(st, rcmd, rresp, sizeof(rresp), &rlen) == RT_FFI_OK && strncmp(rresp, "OK ", 3) == 0,
                         "ZERO_ONCE mid-warmup launch failure falls back to eager and succeeds");
                uint64_t wu_hout = 0;
                st_check(sscanf(rresp, "OK %*s %" PRIu64, &wu_hout) == 1 && wu_hout > 0,
                         "ZERO_ONCE mid-warmup eager fallback parsed output handle");
                ffi_lock();
                RtCompiledPlan *pl_wu = rt_st ? rt_plan_lookup(rt_st, (int)pid_wu) : NULL;
                bool wu_dirty = pl_wu && pl_wu->ops[1].dscratch && pl_wu->ops[1].dscratch->dirty &&
                                rt_plan_has_dirty_zero_once(pl_wu);
                if (rt_st) {
                    rt_st->cu.cuLaunchKernel = g_st_wu_orig_launch;
                    rt_st->cu.cuStreamSynchronize = g_st_wu_orig_sync;
                }
                ffi_unlock();
                st_check(g_st_wu_failed && g_st_wu_eager_launched,
                         "ZERO_ONCE mid-warmup launch failure triggered and ran eager fallback");
                st_check(g_st_wu_syncs_before_eager >= 1,
                         "ZERO_ONCE mid-warmup launch failure drains stream before freeing warm_reg_h and eager rerun");
                st_check(wu_active_before >= 0 && g_st_wu_active_at_sync == wu_active_before + 2 &&
                             g_st_wu_active_at_eager >= 0 && g_st_wu_active_at_sync > g_st_wu_active_at_eager,
                         "ZERO_ONCE mid-warmup drain runs while warm_reg_h slots are still live (before free loop)");
                st_check(wu_dirty, "ZERO_ONCE mid-warmup failure marks dscratch and O(1) dirty flag");
                if (wu_hout > 0) st_check(alien_ml_ffi_free(st, wu_hout) == RT_FFI_OK, "ZERO_ONCE warmup-drain free output");
                snprintf(rcmd, sizeof(rcmd), "V1 1 PLAN_FREE %" PRIu64, pid_wu);
                st_check(st_rpc(st, rcmd, rresp, sizeof(rresp), &rlen) == RT_FFI_OK && strncmp(rresp, "OK ", 3) == 0,
                         "ZERO_ONCE warmup-drain PLAN_FREE succeeds");
                st_check(alien_ml_ffi_free(st, hwu) == RT_FFI_OK, "ZERO_ONCE warmup-drain free input");
            }
            unsetenv("ALIEN_ML_PLAN_CGRAPH");
            char zcmd[64];
            snprintf(zcmd, sizeof(zcmd), "V1 1 PLAN_FREE %" PRIu64, pid_zo);
            st_check(st_rpc(st, zcmd, outp, sizeof(outp), &pn) == RT_FFI_OK && strncmp(outp, "OK ", 3) == 0,
                     "ZERO_ONCE e2e PLAN_FREE destroys graph and frees dscratch without double-free");
            st_check(alien_ml_ffi_free(st, hz) == RT_FFI_OK, "ZERO_ONCE e2e free input handle");
        }
        st_check(alien_ml_ffi_free(st, ha) == RT_FFI_OK && alien_ml_ffi_free(st, hb) == RT_FFI_OK &&
                     alien_ml_ffi_free(st, ho) == RT_FFI_OK,
                 "CR12-W4 mock free inputs/output");
        char fcmd[64];
        snprintf(fcmd, sizeof(fcmd), "V1 1 PLAN_FREE %" PRIu64, pid);
        st_check(st_rpc(st, fcmd, outp, sizeof(outp), &pn) == RT_FFI_OK, "CR12-W4 mock plan free");
        ffi_lock();
        int pc0 = rt_st ? rt_st->live_plan_cgraph_count : -1;
        bool live0 = rt_lt_graphs_live(rt_st);
        ffi_unlock();
        st_check(pc0 == 0 && !live0, "PLAN_FREE drops live_plan_cgraph_count to 0 and rt_lt_graphs_live to false");
    }
    /* Destroy with a live CUDA export: the block outlives the session through the driver keepalive. */
    mt = NULL;
    st_check(alien_ml_ffi_upload_f32(st, src, n, &h) == RT_FFI_OK && alien_ml_ffi_dlpack_export(st, h, 1, shp, &mt) == RT_FFI_OK,
             "H1 CUDA export before destroy");
    st_check(alien_ml_ffi_destroy(st) == RT_FFI_OK, "H1 CUDA destroy with a live export");
    if (mt) {
        const float *dev = (const float *)mt->dl_tensor.data;
        double sum = 0.0;
        for (int64_t i = 0; i < n; ++i) sum += (double)dev[i];
        st_check(sum == 7.0 * (double)n && st_dl().detached == 1, "H1 the CUDA block stays valid after destroy");
        long before = unbound();
        mt->deleter(mt);
        st_check(st_dl().detached == 0 && st_dl().live == 0 && unbound() == before,
                 "H1 the deleter frees the block after destroy with its context bound");
    }
    free(src);
    st_cuda_ctx_lifecycle(drv, ctx_set, ctx_get, unbound);
    st_w31d_cuda_ws_invariants();
    dlclose(drv);
}

/* Regression pins for poisoned-session teardown propagation (wire + FFI), recapture join failure,
 * warm-up drain fault early exit, and explicit stream-drain poisoning. Each sub-test uses its own
 * CUDA session because it intentionally poisons it. */
static void st_cuda_mock_poison_and_guards(void) {
    char cmd[512], resp[512];
    uint64_t rlen = 0;
    const char *lib = getenv("ALIEN_ML_CUDA_LIB");
    void *drv = lib ? dlopen(lib, RTLD_NOW) : NULL;

    /* 1) Wire dirty-ZERO_ONCE poisoned teardown must reply ERR_SESSION_POISONED with 0 driver calls. */
    setenv("ALIEN_ML_PLAN_CGRAPH", "1", 1);
    {
        RtFfiState *st = alien_ml_ffi_create("cuda", 2);
        st_check(st != NULL, "poison dirty-ZO create");
        if (st) {
            st_psn_track_install(st);
            float x4[4] = {1.0f, 2.0f, 3.0f, 4.0f};
            uint64_t hx = 0;
            st_check(alien_ml_ffi_upload(st, RT_FFI_F32, x4, 4, &hx) == RT_FFI_OK && hx > 0, "poison dirty-ZO upload");
            uint64_t pid = st_op(
                st, "V1 1 PLAN_CREATE_INLINE INPUTS 1;OUTPUTS 1 1;NOPS 2;ALLOC f32 4 ZERO_ONCE;EW_BINARY add p:0 r:0");
            snprintf(cmd, sizeof(cmd), "V1 1 PLAN_RUN %" PRIu64 " 1 %" PRIu64 " 0", pid, hx);
            uint64_t ho1 = 0;
            st_check(st_rpc(st, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                         sscanf(resp, "OK %*s %" SCNu64, &ho1) == 1 && ho1 > 0,
                     "poison dirty-ZO initial capture run");
            CUevent ev = NULL;
            ffi_lock();
            RtState *rt = ffi_find_slot(st) ? ffi_find_slot(st)->st : NULL;
            RtCompiledPlan *pl = rt ? rt_plan_lookup(rt, (int)pid) : NULL;
            if (rt && pl) {
                rt_plan_scratch_mark_dirty(pl);
                ev = st_psn_arm_plan_join_fail(rt, pl);
            }
            ffi_unlock();
            st_check(st_rpc(st, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                         strncmp(resp, "ERR ", 4) == 0 && strstr(resp, "ERR_SESSION_POISONED") != NULL &&
                         strstr(resp, "join before dirty ZERO_ONCE reset failed") != NULL,
                     "wire dirty-ZERO_ONCE failed join replies ERR_SESSION_POISONED");
            st_check(g_st_psn_armed && g_st_psn_drv_calls == 0,
                     "wire dirty-ZERO_ONCE failed join submits 0 stray driver calls");
            ffi_lock();
            if (rt) st_psn_disarm(rt, ev);
            ffi_unlock();
            st_check(alien_ml_ffi_destroy(st) == RT_FFI_OK, "poison dirty-ZO destroy");
            st_psn_track_reclaim(drv, true, "poison dirty-ZO quarantined mock objects retained and reclaimed");
        }
    }

    /* 2) Wire aliased-input poisoned teardown must reply ERR_SESSION_POISONED with 0 driver calls. */
    {
        RtFfiState *st = alien_ml_ffi_create("cuda", 2);
        st_check(st != NULL, "poison alias create");
        if (st) {
            st_psn_track_install(st);
            int32_t flag0[1] = {0}, other0[1] = {1};
            uint64_t hflag = 0, hoth = 0;
            st_check(alien_ml_ffi_upload(st, RT_FFI_I32, flag0, 1, &hflag) == RT_FFI_OK &&
                         alien_ml_ffi_upload(st, RT_FFI_I32, other0, 1, &hoth) == RT_FFI_OK,
                     "poison alias uploads");
            snprintf(cmd, sizeof(cmd),
                     "V1 1 PLAN_CREATE_INLINE INPUTS 1;OUTPUTS 1 0;NOPS 2;ALLOC f32 4;GRAD_FINITE_INIT h:%" PRIu64,
                     hflag);
            uint64_t pid = st_op(st, cmd);
            snprintf(cmd, sizeof(cmd), "V1 1 PLAN_RUN %" PRIu64 " 1 %" PRIu64 " 0", pid, hoth);
            uint64_t ho1 = 0;
            st_check(st_rpc(st, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                         sscanf(resp, "OK %*s %" SCNu64, &ho1) == 1 && ho1 > 0,
                     "poison alias initial capture run");
            CUevent ev = NULL;
            ffi_lock();
            RtState *rt = ffi_find_slot(st) ? ffi_find_slot(st)->st : NULL;
            RtCompiledPlan *pl = rt ? rt_plan_lookup(rt, (int)pid) : NULL;
            if (rt && pl) ev = st_psn_arm_plan_join_fail(rt, pl);
            ffi_unlock();
            snprintf(cmd, sizeof(cmd), "V1 1 PLAN_RUN %" PRIu64 " 1 %" PRIu64 " 0", pid, hflag);
            st_check(st_rpc(st, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                         strncmp(resp, "ERR ", 4) == 0 && strstr(resp, "ERR_SESSION_POISONED") != NULL &&
                         strstr(resp, "join before aliased plan teardown failed") != NULL,
                     "wire aliased-input failed join replies ERR_SESSION_POISONED");
            st_check(g_st_psn_armed && g_st_psn_drv_calls == 0,
                     "wire aliased-input failed join submits 0 stray driver calls");
            ffi_lock();
            if (rt) st_psn_disarm(rt, ev);
            ffi_unlock();
            st_check(alien_ml_ffi_destroy(st) == RT_FFI_OK, "poison alias destroy");
            st_psn_track_reclaim(drv, true, "poison alias quarantined mock objects retained and reclaimed");
        }
    }

    /* 3) Wire recapture-site failed join (signature mismatch) must reply ERR_SESSION_POISONED with 0 driver calls. */
    {
        RtFfiState *st = alien_ml_ffi_create("cuda", 2);
        st_check(st != NULL, "poison recapture create");
        if (st) {
            st_psn_track_install(st);
            float x4[4] = {1, 2, 3, 4}, x8[8] = {1, 2, 3, 4, 5, 6, 7, 8};
            uint64_t hx4 = 0, hx8 = 0;
            st_check(alien_ml_ffi_upload(st, RT_FFI_F32, x4, 4, &hx4) == RT_FFI_OK &&
                         alien_ml_ffi_upload(st, RT_FFI_F32, x8, 8, &hx8) == RT_FFI_OK,
                     "poison recapture uploads");
            uint64_t pid = st_op(st, "V1 1 PLAN_CREATE_INLINE INPUTS 1;OUTPUTS 1 0;NOPS 1;EW_BINARY add p:0 p:0");
            snprintf(cmd, sizeof(cmd), "V1 1 PLAN_RUN %" PRIu64 " 1 %" PRIu64 " 0", pid, hx4);
            uint64_t ho1 = 0;
            st_check(st_rpc(st, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                         sscanf(resp, "OK %*s %" SCNu64, &ho1) == 1 && ho1 > 0,
                     "poison recapture initial capture run");
            CUevent ev = NULL;
            ffi_lock();
            RtState *rt = ffi_find_slot(st) ? ffi_find_slot(st)->st : NULL;
            RtCompiledPlan *pl = rt ? rt_plan_lookup(rt, (int)pid) : NULL;
            if (rt && pl) ev = st_psn_arm_plan_join_fail(rt, pl);
            ffi_unlock();
            snprintf(cmd, sizeof(cmd), "V1 1 PLAN_RUN %" PRIu64 " 1 %" PRIu64 " 0", pid, hx8);
            st_check(st_rpc(st, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                         strncmp(resp, "ERR ", 4) == 0 && strstr(resp, "ERR_SESSION_POISONED") != NULL &&
                         strstr(resp, "join before plan recapture failed") != NULL,
                     "wire recapture failed join replies ERR_SESSION_POISONED");
            st_check(g_st_psn_armed && g_st_psn_drv_calls == 0,
                     "wire recapture failed join submits 0 stray driver calls");
            ffi_lock();
            if (rt) st_psn_disarm(rt, ev);
            ffi_unlock();
            st_check(alien_ml_ffi_destroy(st) == RT_FFI_OK, "poison recapture destroy");
            st_psn_track_reclaim(drv, true, "poison recapture quarantined mock objects retained and reclaimed");
        }
    }

    /* 4) Warm-up drain cuStreamSynchronize fault must poison and return immediately with 0 eager launches. */
    {
        RtFfiState *st = alien_ml_ffi_create("cuda", 2);
        st_check(st != NULL, "poison drain-sync create");
        if (st) {
            st_psn_track_install(st);
            float wu_in[2049];
            for (int wi = 0; wi < 2049; ++wi) wu_in[wi] = (float)(wi + 1);
            uint64_t hwu = 0;
            st_check(alien_ml_ffi_upload(st, RT_FFI_F32, wu_in, 2049, &hwu) == RT_FFI_OK && hwu > 0,
                     "poison drain-sync upload");
            uint64_t pid = st_op(
                st, "V1 1 PLAN_CREATE_INLINE INPUTS 1;OUTPUTS 1 2;NOPS 3;"
                    "EW_BINARY add p:0 p:0;ALLOC f32 2049 ZERO_ONCE;EW_BINARY add r:0 r:1");
            ffi_lock();
            RtState *rt = ffi_find_slot(st) ? ffi_find_slot(st)->st : NULL;
            if (rt) {
                g_st_wu_rt = rt;
                g_st_wu_pl = rt_plan_lookup(rt, (int)pid);
                g_st_wu_orig_launch = rt->cu.cuLaunchKernel;
                g_st_wu_orig_sync = rt->cu.cuStreamSynchronize;
                rt->cu.cuLaunchKernel = st_wu_hook_launch;
                rt->cu.cuStreamSynchronize = st_wu_hook_sync;
                g_st_wu_syncs_before_eager = 0;
                g_st_wu_failed = false;
                g_st_wu_eager_launched = false;
                g_st_wu_fail_drain_sync = true;
            }
            ffi_unlock();
            snprintf(cmd, sizeof(cmd), "V1 1 PLAN_RUN %" PRIu64 " 1 %" PRIu64 " 0", pid, hwu);
            st_check(st_rpc(st, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                         strncmp(resp, "ERR ", 4) == 0 && strstr(resp, "ERR_SESSION_POISONED") != NULL,
                     "warm-up drain cuStreamSynchronize fault replies ERR_SESSION_POISONED");
            st_check(g_st_wu_failed && g_st_wu_syncs_before_eager == 1 && !g_st_wu_eager_launched,
                     "warm-up drain fault exits early with 0 stray eager launches");
            ffi_lock();
            if (rt) {
                rt->cu.cuLaunchKernel = g_st_wu_orig_launch;
                rt->cu.cuStreamSynchronize = g_st_wu_orig_sync;
            }
            g_st_wu_fail_drain_sync = false;
            ffi_unlock();
            st_check(alien_ml_ffi_destroy(st) == RT_FFI_OK, "poison drain-sync destroy");
            st_psn_track_reclaim(drv, false, "poison drain-sync quarantined mock objects retained and reclaimed");
        }
    }

    /* 5) Warm-up drain comm-stream fault (where rt_cuda_sync returns error without poisoning) must still
     * explicitly poison the session and exit with 0 eager launches. */
    {
        RtFfiState *st = alien_ml_ffi_create("cuda", 2);
        st_check(st != NULL, "poison dist-drain create");
        if (st) {
            st_psn_track_install(st);
            float wu_in[2049];
            for (int wi = 0; wi < 2049; ++wi) wu_in[wi] = (float)(wi + 1);
            uint64_t hwu = 0;
            st_check(alien_ml_ffi_upload(st, RT_FFI_F32, wu_in, 2049, &hwu) == RT_FFI_OK && hwu > 0,
                     "poison dist-drain upload");
            uint64_t pid = st_op(
                st, "V1 1 PLAN_CREATE_INLINE INPUTS 1;OUTPUTS 1 2;NOPS 3;"
                    "EW_BINARY add p:0 p:0;ALLOC f32 2049 ZERO_ONCE;EW_BINARY add r:0 r:1");
            RtDistSyncCommFn saved_dist = g_rt_dist_sync_comm_fn;
            ffi_lock();
            RtState *rt = ffi_find_slot(st) ? ffi_find_slot(st)->st : NULL;
            if (rt) {
                g_st_wu_rt = rt;
                g_st_wu_pl = rt_plan_lookup(rt, (int)pid);
                g_st_wu_orig_launch = rt->cu.cuLaunchKernel;
                rt->cu.cuLaunchKernel = st_wu_hook_launch;
                g_st_wu_failed = false;
                g_st_wu_eager_launched = false;
                g_rt_dist_sync_comm_fn = st_wu_fail_dist_sync;
            }
            ffi_unlock();
            snprintf(cmd, sizeof(cmd), "V1 1 PLAN_RUN %" PRIu64 " 1 %" PRIu64 " 0", pid, hwu);
            st_check(st_rpc(st, cmd, resp, sizeof(resp), &rlen) == RT_FFI_OK &&
                         strncmp(resp, "ERR ", 4) == 0 && strstr(resp, "ERR_SESSION_POISONED") != NULL,
                     "warm-up comm-stream drain fault explicitly poisons and replies ERR_SESSION_POISONED");
            ffi_lock();
            bool is_poisoned = rt ? rt->poisoned : false;
            if (rt) rt->cu.cuLaunchKernel = g_st_wu_orig_launch;
            g_rt_dist_sync_comm_fn = saved_dist;
            ffi_unlock();
            st_check(g_st_wu_failed && is_poisoned && !g_st_wu_eager_launched,
                     "warm-up comm-stream drain fault sets st->poisoned and runs 0 eager launches");
            st_check(alien_ml_ffi_destroy(st) == RT_FFI_OK, "poison dist-drain destroy");
            st_psn_track_reclaim(drv, false, "poison dist-drain quarantined mock objects retained and reclaimed");
        }
    }

    /* 6) FFI fast-path ffi_plan_try_cg_replay propagates join failure as RT_FFI_E_POISONED for both
     * dirty-ZERO_ONCE and aliased-input paths with 0 stray driver calls. */
    {
        RtFfiState *st = alien_ml_ffi_create("cuda", 2);
        st_check(st != NULL, "ffi poison dirty-ZO create");
        if (st) {
            st_psn_track_install(st);
            float x4[4] = {1.0f, 2.0f, 3.0f, 4.0f};
            uint64_t hx = 0;
            st_check(alien_ml_ffi_upload(st, RT_FFI_F32, x4, 4, &hx) == RT_FFI_OK && hx > 0, "ffi dirty-ZO upload");
            uint64_t pid = st_op(
                st, "V1 1 PLAN_CREATE_INLINE INPUTS 1;OUTPUTS 1 1;NOPS 2;ALLOC f32 4 ZERO_ONCE;EW_BINARY add p:0 r:0");
            int64_t ins[1] = {(int64_t)hx}, outs[1] = {0};
            int32_t nout = 0;
            st_check(alien_ml_ffi_plan_run_handles(st, (int32_t)pid, ins, 1, outs, 1, &nout, 0u) == RT_FFI_OK &&
                         nout == 1 && outs[0] > 0,
                     "ffi dirty-ZO initial capture run");
            CUevent ev = NULL;
            ffi_lock();
            RtState *rt = ffi_find_slot(st) ? ffi_find_slot(st)->st : NULL;
            RtCompiledPlan *pl = rt ? rt_plan_lookup(rt, (int)pid) : NULL;
            if (rt && pl) {
                rt_plan_scratch_mark_dirty(pl);
                ev = st_psn_arm_plan_join_fail(rt, pl);
            }
            ffi_unlock();
            int32_t rc = alien_ml_ffi_plan_run_handles(st, (int32_t)pid, ins, 1, outs, 1, &nout, 0u);
            st_check(rc == RT_FFI_E_POISONED &&
                         strstr(alien_ml_ffi_last_error(), "join before dirty ZERO_ONCE reset failed") != NULL &&
                         g_st_psn_armed && g_st_psn_drv_calls == 0,
                     "ffi dirty-ZERO_ONCE failed join returns RT_FFI_E_POISONED with 0 driver calls");
            ffi_lock();
            if (rt) st_psn_disarm(rt, ev);
            ffi_unlock();
            st_check(alien_ml_ffi_destroy(st) == RT_FFI_OK, "ffi poison dirty-ZO destroy");
            st_psn_track_reclaim(drv, true, "ffi poison dirty-ZO quarantined mock objects retained and reclaimed");
        }
    }
    {
        RtFfiState *st = alien_ml_ffi_create("cuda", 2);
        st_check(st != NULL, "ffi poison alias create");
        if (st) {
            st_psn_track_install(st);
            int32_t flag0[1] = {0}, other0[1] = {1};
            uint64_t hflag = 0, hoth = 0;
            st_check(alien_ml_ffi_upload(st, RT_FFI_I32, flag0, 1, &hflag) == RT_FFI_OK &&
                         alien_ml_ffi_upload(st, RT_FFI_I32, other0, 1, &hoth) == RT_FFI_OK,
                     "ffi poison alias uploads");
            snprintf(cmd, sizeof(cmd),
                     "V1 1 PLAN_CREATE_INLINE INPUTS 1;OUTPUTS 1 0;NOPS 2;ALLOC f32 4;GRAD_FINITE_INIT h:%" PRIu64,
                     hflag);
            uint64_t pid = st_op(st, cmd);
            int64_t ins_ok[1] = {(int64_t)hoth}, ins_al[1] = {(int64_t)hflag}, outs[1] = {0};
            int32_t nout = 0;
            st_check(alien_ml_ffi_plan_run_handles(st, (int32_t)pid, ins_ok, 1, outs, 1, &nout, 0u) == RT_FFI_OK &&
                         nout == 1 && outs[0] > 0,
                     "ffi alias initial capture run");
            CUevent ev = NULL;
            ffi_lock();
            RtState *rt = ffi_find_slot(st) ? ffi_find_slot(st)->st : NULL;
            RtCompiledPlan *pl = rt ? rt_plan_lookup(rt, (int)pid) : NULL;
            if (rt && pl) ev = st_psn_arm_plan_join_fail(rt, pl);
            ffi_unlock();
            int32_t rc = alien_ml_ffi_plan_run_handles(st, (int32_t)pid, ins_al, 1, outs, 1, &nout, 0u);
            st_check(rc == RT_FFI_E_POISONED &&
                         strstr(alien_ml_ffi_last_error(), "join before aliased plan teardown failed") != NULL &&
                         g_st_psn_armed && g_st_psn_drv_calls == 0,
                     "ffi aliased-input failed join returns RT_FFI_E_POISONED with 0 driver calls");
            ffi_lock();
            if (rt) st_psn_disarm(rt, ev);
            ffi_unlock();
            st_check(alien_ml_ffi_destroy(st) == RT_FFI_OK, "ffi poison alias destroy");
            st_psn_track_reclaim(drv, true, "ffi poison alias quarantined mock objects retained and reclaimed");
        }
    }
    unsetenv("ALIEN_ML_PLAN_CGRAPH");
    if (drv) dlclose(drv);
}

static CUresult st_rl_noop_launch(CUfunction f, unsigned gx, unsigned gy, unsigned gz,
                                  unsigned bx, unsigned by, unsigned bz, unsigned sh,
                                  CUstream s, void **p, void **e) {
    (void)f; (void)gx; (void)gy; (void)gz; (void)bx; (void)by; (void)bz; (void)sh; (void)s; (void)p; (void)e;
    return 0;
}

/* Wave 19 host-validation guards: SHM_DMA_AR_ASYNC negative slice rejection, SHM_CP_* capture guard,
 * and RL_RECORD_TOKS hb upper bound preventing signed (hb + 63) / 64 overflow. */
static void st_dma_rl_guards(void) {
    RtState *st = (RtState *)calloc(1, sizeof(RtState));
    st_check(st != NULL, "dma_rl_guards alloc");
    if (!st) return;
    st->is_cuda = true;
    st->cu.loaded = true;
    st->cu.is_mock = false;
    st->cu.cuLaunchKernel = st_rl_noop_launch;
    snprintf(st->sm_arch, sizeof(st->sm_arch), "sm_80");
    const void *prev_owner = g_rt_reg_owner;
    g_rt_reg_owner = st;

    st->slots[1].in_use = true; st->slots[1].gen = 1; st->slots[1].dtype = DT_F32;
    st->slots[1].numel = 16; st->slots[1].nbytes = 64; st->slots[1].is_cuda = true; st->slots[1].dev_ptr = 0x10000;
    st->slots[2].in_use = true; st->slots[2].gen = 1; st->slots[2].dtype = DT_F32;
    st->slots[2].numel = 16; st->slots[2].nbytes = 64; st->slots[2].is_cuda = true; st->slots[2].dev_ptr = 0x20000;
    RtDistGroup saved_pg = g_dist_groups[0];
    memset(&g_dist_groups[0], 0, sizeof(g_dist_groups[0]));
    g_dist_groups[0].active = true;
    g_dist_groups[0].is_nccl = true;
    g_dist_groups[0].owner = st;
    g_dist_groups[0].world_size = 1;
    g_dist_groups[0].rank = 0;
    g_dist_groups[0].nccl_comm = (ncclComm_t)(uintptr_t)0x1;

    bool saved_nccl_loaded = g_nccl.loaded;
    g_nccl.loaded = true;
    char h1s[32], h2s[32], code[64], err[256], payload[64];
    snprintf(h1s, sizeof(h1s), "%llu", (unsigned long long)rt_make_handle(1, 1));
    snprintf(h2s, sizeof(h2s), "%llu", (unsigned long long)rt_make_handle(2, 1));
    char *toks_ar[] = {"V1", "1", "SHM_DMA_AR_ASYNC", "0", h1s, h2s, "sum", "0", "0", "999", "-1"};
    memset(code, 0, sizeof(code)); memset(err, 0, sizeof(err));
    int rc_ar = rt_dma_try_dispatch(st, "SHM_DMA_AR_ASYNC", toks_ar, 11, payload, sizeof(payload), code, err, sizeof(err));
    g_nccl.loaded = saved_nccl_loaded;
    st_check(rc_ar == -1 && strcmp(code, "ERR_INVALID_ARG") == 0 && strstr(err, "slice range out of bounds") != NULL,
             "SHM_DMA_AR_ASYNC rejects negative slice_numel instead of overriding to full tensor");

    st->cu.is_capturing = true;
    char *toks_cp[] = {"V1", "2", "SHM_CP_KV_DONE", "0", "0"};
    memset(code, 0, sizeof(code)); memset(err, 0, sizeof(err));
    int rc_cp = rt_dma_try_dispatch(st, "SHM_CP_KV_DONE", toks_cp, 5, payload, sizeof(payload), code, err, sizeof(err));
    st_check(rc_cp == -1 && strcmp(code, "ERR_CAPTURE") == 0,
             "SHM_CP_* verbs reject during CUDA Graph capture");
    st->cu.is_capturing = false;

    RtRlCtx cx;
    memset(&cx, 0, sizeof(cx));
    cx.mod = (CUmodule)(uintptr_t)0x1;
    cx.fn[RL_FN_REC_TOKS] = (CUfunction)(uintptr_t)0x1;
    st->slots[3].in_use = true; st->slots[3].gen = 1; st->slots[3].dtype = DT_I32;
    st->slots[3].numel = 0x100000000LL; st->slots[3].is_cuda = true; st->slots[3].dev_ptr = 0x100000000ULL;
    st->slots[4].in_use = true; st->slots[4].gen = 1; st->slots[4].dtype = DT_I32;
    st->slots[4].numel = 0x100000000LL; st->slots[4].is_cuda = true; st->slots[4].dev_ptr = 0x500000000ULL;
    st->slots[5].in_use = true; st->slots[5].gen = 1; st->slots[5].dtype = DT_I32;
    st->slots[5].numel = 4; st->slots[5].is_cuda = true; st->slots[5].dev_ptr = 0x900000000ULL;
    st->slots[6].in_use = true; st->slots[6].gen = 1; st->slots[6].dtype = DT_I32;
    st->slots[6].numel = 4; st->slots[6].is_cuda = true; st->slots[6].dev_ptr = 0x900001000ULL;
    char s3[32], s4[32], s5[32], s6[32];
    snprintf(s3, sizeof(s3), "%llu", (unsigned long long)rt_make_handle(3, 1));
    snprintf(s4, sizeof(s4), "%llu", (unsigned long long)rt_make_handle(4, 1));
    snprintf(s5, sizeof(s5), "%llu", (unsigned long long)rt_make_handle(5, 1));
    snprintf(s6, sizeof(s6), "%llu", (unsigned long long)rt_make_handle(6, 1));
    char *args_rl[] = {s3, s4, s5, s6, "0", "2147483647", "2147483647", "1"};
    memset(code, 0, sizeof(code)); memset(err, 0, sizeof(err));
    int rc_rl = rt_rl_dispatch_rec_toks(st, &cx, args_rl, 8, code, err, sizeof(err));
    st_check(rc_rl == -1 && strcmp(code, "ERR_PARSE") == 0,
             "RL_RECORD_TOKS rejects hb > INT32_MAX - 64 before grid arithmetic");

    g_dist_groups[0] = saved_pg;
    g_rt_reg_owner = prev_owner;
    free(st->streams_state); /* rt_streams_pool allocated it on the SHM_DMA_AR_ASYNC path */
    free(st);
}

static uint8_t *g_st_cp_lo, *g_st_cp_hi;
static bool st_cp_host(CUdeviceptr p, size_t n) {
    uint8_t *q = (uint8_t *)(uintptr_t)p;
    return q >= g_st_cp_lo && q + n <= g_st_cp_hi;
}
static CUresult st_cp_h2d(CUdeviceptr d, const void *s, size_t n, CUstream st) {
    (void)st;
    if (st_cp_host(d, n)) memcpy((void *)(uintptr_t)d, s, n);
    return 0;
}
static CUresult st_cp_d2h(void *d, CUdeviceptr s, size_t n, CUstream st) {
    (void)st;
    if (st_cp_host(s, n)) memcpy(d, (const void *)(uintptr_t)s, n);
    return 0;
}
static CUresult st_cp_sync(CUstream s) { (void)s; return 0; }
static int g_st_cp_reg_fail;
static CUresult st_cp_reg(void *p, size_t n, unsigned f) {
    (void)p; (void)n; (void)f;
    return g_st_cp_reg_fail ? (CUresult)2 : (CUresult)0;
}
static CUresult st_cp_unreg(void *p) { (void)p; return 0; }
static ncclResult_t st_cp_allgather(const void *sb, void *rb, size_t n, ncclDataType_t dt, ncclComm_t comm, CUstream s) {
    (void)dt; (void)comm; (void)s;
    memcpy(rb, sb, n);
    memcpy((uint8_t *)rb + n, sb, n);
    ((RtDmaRec *)((uint8_t *)rb + n))->rank = 1;
    return ncclSuccess;
}

/* A healthy SHM_CP_PREPARE re-prepare (larger sizes) keeps the shared control page: it must not leave the CP wait
 * semaphores pre-released (cp_dkv_rdy / cp_dkv_dn = UINT64_MAX / 2), or the next DKV_GET / DKV_PUT GPU waits pass at
 * once and copy an unreduced accumulator or overwrite an unconsumed slot. Full teardown still releases them. */
static void st_dma_cp_reprepare_keeps_waits(void) {
    RtState *st = (RtState *)calloc(1, sizeof(RtState));
    uint8_t *dev = (uint8_t *)calloc(1, 1u << 16);
    void *ctl_mem = NULL;
    st_check(st && dev && posix_memalign(&ctl_mem, 4096, RT_DMA_CTL_BYTES) == 0, "cp_reprepare alloc");
    if (!st || !dev || !ctl_mem) return;
    memset(ctl_mem, 0, RT_DMA_CTL_BYTES);
    st->is_cuda = true; st->cu.loaded = true;
    st->cu.cuMemcpyHtoDAsync_v2 = st_cp_h2d; st->cu.cuMemcpyDtoHAsync_v2 = st_cp_d2h; st->cu.cuStreamSynchronize = st_cp_sync;
    g_st_cp_lo = dev; g_st_cp_hi = dev + (1u << 16);
    __typeof__(g_nccl) saved_nccl = g_nccl;
    __typeof__(g_osg) saved_osg = g_osg;
    RtDistGroup saved_pg = g_dist_groups[0];
    RtDmaChan saved_c = g_dma[0];
    const void *prev_owner = g_rt_reg_owner;
    g_rt_reg_owner = st;
    g_nccl.loaded = true; g_nccl.ncclAllGather = st_cp_allgather;
    g_osg.cuMemHostRegister = st_cp_reg; g_osg.cuMemHostUnregister = st_cp_unreg;
    RtDistGroup *pg = &g_dist_groups[0];
    memset(pg, 0, sizeof(*pg));
    pg->active = true; pg->is_nccl = true; pg->owner = st; pg->world_size = 2; pg->rank = 0; pg->pg_id = 0;
    pg->timeout_ms = 100; pg->nccl_comm = (ncclComm_t)(uintptr_t)0x1;
    RtDmaChan *c = &g_dma[0];
    memset(c, 0, sizeof(*c));
    c->map = (uint8_t *)ctl_mem; c->dev = (CUdeviceptr)(uintptr_t)ctl_mem; c->scratch = (CUdeviceptr)(uintptr_t)dev;
    c->stage = dev + (1u << 15);
    c->state = RT_DMA_READY; c->gen = g_dist_close_gen[0]; c->st = st; c->W = 2; c->rank = 0; c->node = -1;
    char code[64] = {0}, err[256] = {0};
    int ready = 0;
    bool ok1 = rt_dma_cp_prepare(st, 0, 4096, 4096, &ready, code, err, sizeof(err)) && ready == 1;
    RtDmaCtl *ctl = rt_dma_ctl(c);
    ctl->cp_dkv_rdy[0] = 3; ctl->cp_dkv_dn[0][0] = 2; ctl->cp_dkv_dn[1][0] = 3;
    bool ok2 = rt_dma_cp_prepare(st, 0, 65536, 65536, &ready, code, err, sizeof(err)) && ready == 1;
    st_check(ok1 && ok2 && ctl->cp_dkv_rdy[0] == 3 && ctl->cp_dkv_dn[0][0] == 2 && ctl->cp_dkv_dn[1][0] == 3 &&
             !atomic_load(&c->cp_fault), "SHM_CP_PREPARE re-prepare keeps the CP wait semaphores armed");
    rt_dma_cp_free(st, c, true);
    st_check(ctl->cp_dkv_rdy[0] == UINT64_MAX / 2u && ctl->cp_dkv_dn[1][0] == UINT64_MAX / 2u,
             "CP teardown releases the CP wait semaphores");
    g_dma[0] = saved_c;
    g_dist_groups[0] = saved_pg;
    g_rt_reg_owner = prev_owner;
    g_osg = saved_osg;
    g_nccl = saved_nccl;
    free(ctl_mem);
    free(dev);
    free(st);
}

/* The other release_waits sites: the SHM_CP_PREPARE verification-failure exit keeps the process group, and a retry
 * re-prepares the same control page, so it must leave the CP wait semaphores armed. Full teardown (rt_dma_free) must
 * release this rank's CP and ReduceScatter wait values on the mapped control page before it unmaps it. */
static void st_dma_cp_failed_prepare_and_teardown(void) {
    RtState *st = (RtState *)calloc(1, sizeof(RtState));
    uint8_t *dev = (uint8_t *)calloc(1, 1u << 16);
    void *ctl_mem = NULL;
    st_check(st && dev && posix_memalign(&ctl_mem, 4096, RT_DMA_CTL_BYTES) == 0, "cp_failed_prepare alloc");
    if (!st || !dev || !ctl_mem) {
        free(st); free(dev); free(ctl_mem);
        return;
    }
    memset(ctl_mem, 0, RT_DMA_CTL_BYTES);
    st->is_cuda = true; st->cu.loaded = true;
    st->cu.cuMemcpyHtoDAsync_v2 = st_cp_h2d; st->cu.cuMemcpyDtoHAsync_v2 = st_cp_d2h; st->cu.cuStreamSynchronize = st_cp_sync;
    g_st_cp_lo = dev; g_st_cp_hi = dev + (1u << 16);
    __typeof__(g_nccl) saved_nccl = g_nccl;
    __typeof__(g_osg) saved_osg = g_osg;
    RtDistGroup saved_pg = g_dist_groups[0];
    RtDmaChan saved_c = g_dma[0];
    const void *prev_owner = g_rt_reg_owner;
    g_rt_reg_owner = st;
    g_nccl.loaded = true; g_nccl.ncclAllGather = st_cp_allgather;
    g_osg.cuMemHostRegister = st_cp_reg; g_osg.cuMemHostUnregister = st_cp_unreg;
    RtDistGroup *pg = &g_dist_groups[0];
    memset(pg, 0, sizeof(*pg));
    pg->active = true; pg->is_nccl = true; pg->owner = st; pg->world_size = 2; pg->rank = 0; pg->pg_id = 0;
    pg->timeout_ms = 100; pg->nccl_comm = (ncclComm_t)(uintptr_t)0x1;
    RtDmaChan *c = &g_dma[0];
    memset(c, 0, sizeof(*c));
    c->map = (uint8_t *)ctl_mem; c->dev = (CUdeviceptr)(uintptr_t)ctl_mem; c->scratch = (CUdeviceptr)(uintptr_t)dev;
    c->stage = dev + (1u << 15);
    c->state = RT_DMA_READY; c->gen = g_dist_close_gen[0]; c->st = st; c->W = 2; c->rank = 0; c->node = -1;
    char code[64] = {0}, err[256] = {0};
    int ready = 0;
    bool ok1 = rt_dma_cp_prepare(st, 0, 4096, 4096, &ready, code, err, sizeof(err)) && ready == 1;
    RtDmaCtl *ctl = rt_dma_ctl(c);
    ctl->cp_dkv_rdy[0] = 3; ctl->cp_dkv_dn[0][0] = 2; ctl->cp_dkv_dn[1][0] = 3;
    g_st_cp_reg_fail = 1; /* every phase-3 record says ok=0: rt_dma_all_ok(..., 3) fails while NCCL stays healthy */
    bool ok2 = rt_dma_cp_prepare(st, 0, 65536, 65536, &ready, code, err, sizeof(err)) && ready == 0 &&
               c->cp_state == RT_DMA_FAILED;
    g_st_cp_reg_fail = 0;
    bool armed = ctl->cp_dkv_rdy[0] == 3 && ctl->cp_dkv_dn[0][0] == 2 && ctl->cp_dkv_dn[1][0] == 3;
    bool ok3 = rt_dma_cp_prepare(st, 0, 65536, 65536, &ready, code, err, sizeof(err)) && ready == 1;
    st_check(ok1 && ok2 && armed && ok3 && ctl->cp_dkv_rdy[0] == 3 && ctl->cp_dkv_dn[0][0] == 2 &&
             ctl->cp_dkv_dn[1][0] == 3 && !atomic_load(&c->cp_fault),
             "SHM_CP_PREPARE verification-failure exit and its retry keep the CP wait semaphores armed");
    rt_dma_cp_free(st, c, false); /* joins the CP worker before the control page moves */
    char nm[64];
    snprintf(nm, sizeof(nm), "/alien-st-ctl-%d", (int)getpid());
    int fd = shm_open(nm, O_RDWR | O_CREAT | O_EXCL, 0600);
    uint8_t *a = MAP_FAILED, *b = MAP_FAILED;
    if (fd >= 0) {
        (void)shm_unlink(nm);
        if (ftruncate(fd, RT_DMA_CTL_BYTES) == 0) {
            a = mmap(NULL, RT_DMA_CTL_BYTES, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
            b = mmap(NULL, RT_DMA_CTL_BYTES, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
        }
        close(fd);
    }
    bool mapped = a != MAP_FAILED && b != MAP_FAILED;
    st_check(mapped, "teardown control page mapping");
    if (mapped) {
        memcpy(a, ctl_mem, RT_DMA_CTL_BYTES);
        RtDmaCtl *bc = (RtDmaCtl *)(void *)b;
        bc->rs_go_up[0] = 7; bc->rs_go_dn[0] = 7;
        c->map = a; c->bytes = RT_DMA_CTL_BYTES; c->scratch = 0; c->stage = NULL;
        rt_dma_free(st, c); /* unmaps a; b still shows the page */
        st_check(bc->cp_dkv_rdy[0] == UINT64_MAX / 2u && bc->cp_dkv_dn[0][0] == UINT64_MAX / 2u &&
                 bc->cp_dkv_dn[1][0] == UINT64_MAX / 2u && bc->ag_up[0] == UINT64_MAX / 2u &&
                 bc->ag_dn[0] == UINT64_MAX / 2u && bc->rs_go_up[0] == UINT64_MAX / 2u &&
                 bc->rs_go_dn[0] == UINT64_MAX / 2u,
                 "rt_dma_free releases the CP, AllGather, and ReduceScatter wait semaphores");
    } else if (a != MAP_FAILED) {
        munmap(a, RT_DMA_CTL_BYTES);
    }
    if (b != MAP_FAILED) munmap(b, RT_DMA_CTL_BYTES);
    g_dma[0] = saved_c;
    g_dist_groups[0] = saved_pg;
    g_rt_reg_owner = prev_owner;
    g_osg = saved_osg;
    g_nccl = saved_nccl;
    free(ctl_mem);
    free(dev);
    free(st);
}

/* Host-reduce NUMA affinity, pool lifecycle/wakeup/join, and non-power-of-2 W=3,5,7 reduction parity. */
static void st_hostred_numa_and_pool(void) {
    /* 1. Atomic pre-pin capture & shift-overflow safety for node >= 64. */
    long avail = rt_hr_capture_avail_cpus();
    st_check(avail >= 1, "rt_hr_capture_avail_cpus returns >= 1");
    rt_hr_numa_place(NULL, 0, -1);
    rt_hr_numa_place(NULL, 0, 64);
    rt_hr_numa_place(NULL, 0, 1024);

    /* 2. rt_hr_numa_place preserves a tighter caller taskset affinity mask instead of widening it. */
#if defined(__linux__)
    cpu_set_t orig_set, pin_set, after_set;
    CPU_ZERO(&orig_set);
    if (sched_getaffinity(0, sizeof(orig_set), &orig_set) == 0 && CPU_COUNT(&orig_set) > 1) {
        int first_cpu = -1;
        for (int c = 0; c < CPU_SETSIZE; ++c) {
            if (CPU_ISSET(c, &orig_set)) { first_cpu = c; break; }
        }
        if (first_cpu >= 0) {
            CPU_ZERO(&pin_set);
            CPU_SET(first_cpu, &pin_set);
            if (sched_setaffinity(0, sizeof(pin_set), &pin_set) == 0) {
                rt_hr_numa_place(NULL, 0, 0);
                CPU_ZERO(&after_set);
                int got_rc = sched_getaffinity(0, sizeof(after_set), &after_set);
                (void)sched_setaffinity(0, sizeof(orig_set), &orig_set);
                st_check(got_rc == 0 && CPU_COUNT(&after_set) == 1 && CPU_ISSET(first_cpu, &after_set),
                         "rt_hr_numa_place preserves tighter caller affinity mask");
            }
        }
    }
#endif

    /* 3. Pool start (including invalid env fallback), sleeping-worker wakeup, W=3,5,7 BF16/F32 parity, clean join. */
    const char *old_env = getenv("ALIEN_ML_DIST_HOSTRED_THREADS");
    char saved_env[64] = {0};
    bool had_env = (old_env != NULL);
    if (had_env) snprintf(saved_env, sizeof(saved_env), "%s", old_env);
    setenv("ALIEN_ML_DIST_HOSTRED_THREADS", "not_a_number", 1);
    rt_hr_pool_destroy();
    rt_hr_pool_start(4, 16);
    st_check(g_hrp.started && g_hrp.n == 3, "rt_hr_pool_start ignores invalid env and sizes from avail_cpus");
    rt_hr_pool_destroy();
    st_check(!g_hrp.started && g_hrp.n == 0, "rt_hr_pool_destroy cleanly joins all worker threads");

    setenv("ALIEN_ML_DIST_HOSTRED_THREADS", "2", 1);
    rt_hr_pool_start(3, 12);
    st_check(g_hrp.started && g_hrp.n == 2, "rt_hr_pool_start starts 2 joinable helpers");

    /* Let helpers finish their 3 ms idle spin and sleep on g_hrp.cv, then invoke rt_hr_par_reduce directly. */
    struct timespec ts = { .tv_sec = 0, .tv_nsec = 6000000L };
    nanosleep(&ts, NULL);

    const int ws[3] = {3, 5, 7};
    const size_t n_elems = 8192;
    for (int wi = 0; wi < 3; ++wi) {
        int W = ws[wi];
        size_t map_bytes = RT_HR_CTL + ((size_t)W + 1u) * RT_HR_DEPTH * RT_HR_MAX_CHUNK;
        uint8_t *buf = (uint8_t *)calloc(1, map_bytes);
        st_check(buf != NULL, "hostred test map alloc");
        if (!buf) continue;
        RtHrChan c;
        memset(&c, 0, sizeof(c));
        c.W = W;
        c.map = buf;
        /* BF16 mean test with subnormals, negative values, and NaN. */
        for (int r = 0; r < W; ++r) {
            uint16_t *src = (uint16_t *)(buf + rt_hr_slot_off(&c, r, 0));
            for (size_t i = 0; i < n_elems; ++i) {
                float v = (i == 7 && r == 1) ? (0.0f / 0.0f) :
                          (i == 13) ? 1.0e-40f :
                          (float)((int)(i % 37u) - 18) * 0.25f + (float)(r + 1) * 0.125f;
                src[i] = rt_hr_f2bf(v);
            }
        }
        float scale = 1.0f / (float)W;
        rt_hr_par_reduce(&c, 0, true, scale, 0, n_elems);
        const uint16_t *out_bf = (const uint16_t *)(buf + rt_hr_out_off(&c, 0));
        bool bf_ok = true;
        for (size_t i = 0; i < n_elems && bf_ok; ++i) {
            float acc = 0.0f;
            for (int r = 0; r < W; ++r) {
                const uint16_t *src = (const uint16_t *)(buf + rt_hr_slot_off(&c, r, 0));
                acc += rt_hr_bf2f(src[i]);
            }
            uint16_t want = rt_hr_f2bf(acc * scale);
            if (out_bf[i] != want) bf_ok = false;
        }
        st_check(bf_ok, "rt_hr_par_reduce BF16 mean bit-exact across non-power-of-2 W=3,5,7 (including sleeping wakeup)");

        /* F32 sum test. */
        for (int r = 0; r < W; ++r) {
            float *src = (float *)(buf + rt_hr_slot_off(&c, r, 1));
            for (size_t i = 0; i < n_elems; ++i) src[i] = (float)(i & 63u) * 0.5f - (float)r;
        }
        rt_hr_par_reduce(&c, 1, false, 1.0f, 0, n_elems);
        const float *out_f32 = (const float *)(buf + rt_hr_out_off(&c, 1));
        bool f32_ok = true;
        for (size_t i = 0; i < n_elems && f32_ok; ++i) {
            float acc = 0.0f;
            for (int r = 0; r < W; ++r) {
                const float *src = (const float *)(buf + rt_hr_slot_off(&c, r, 1));
                acc += src[i];
            }
            if (out_f32[i] != acc) f32_ok = false;
        }
        st_check(f32_ok, "rt_hr_par_reduce F32 sum bit-exact across non-power-of-2 W=3,5,7");
        free(buf);
    }

    rt_hr_cleanup_all(NULL);
    st_check(!g_hrp.started && g_hrp.n == 0, "rt_hr_cleanup_all joins hostred pool cleanly");
    if (had_env) setenv("ALIEN_ML_DIST_HOSTRED_THREADS", saved_env, 1);
    else unsetenv("ALIEN_ML_DIST_HOSTRED_THREADS");
}

/* SHM DMA reduction parity (W=3,5,7, partial/zero slices) + CP fault/ownership/stale-gen + SHM_DMA_SYNC guards. */
static void st_dma_ar_and_cp_hardening(void) {
    /* 1. rt_dma_pool_reduce across W=3,5,7 for n=0, n=7 (tail), and n=24576 (parallel AVX-512/AVX2/scalar). */
    RtDmaPool pool;
    rt_dma_pool_init(&pool, -1);
    const int ws[3] = {3, 5, 7};
    const size_t ns[3] = {0, 7, 24576};
    for (int wi = 0; wi < 3; ++wi) {
        int W = ws[wi];
        for (int ni = 0; ni < 3; ++ni) {
            size_t n = ns[ni];
            uint16_t *srcs_bf[RT_DMA_MAX_W] = {0};
            const uint8_t *ptrs_bf[RT_DMA_MAX_W] = {0};
            uint16_t *dst_bf = (uint16_t *)calloc(n ? n : 1, sizeof(uint16_t));
            for (int r = 0; r < W; ++r) {
                srcs_bf[r] = (uint16_t *)calloc(n ? n : 1, sizeof(uint16_t));
                for (size_t i = 0; i < n; ++i) {
                    srcs_bf[r][i] = rt_hr_f2bf((float)((int)(i % 29u) - 14) * 0.25f + (float)r * 0.5f);
                }
                ptrs_bf[r] = (const uint8_t *)srcs_bf[r];
            }
            rt_dma_pool_reduce(&pool, ptrs_bf, W, (uint8_t *)dst_bf, n, true, 1.0f);
            bool ok = true;
            for (size_t i = 0; i < n && ok; ++i) {
                float acc = 0.0f;
                for (int r = 0; r < W; ++r) acc += rt_hr_bf2f(srcs_bf[r][i]);
                if (dst_bf[i] != rt_hr_f2bf(acc)) ok = false;
            }
            st_check(ok, "rt_dma_pool_reduce BF16 sum exact for W=3,5,7 and n=0,7,24576");
            for (int r = 0; r < W; ++r) free(srcs_bf[r]);
            free(dst_bf);
        }
    }
    rt_dma_pool_destroy(&pool);

    /* 2. CP verb fault/stale-gen/aborted-group rejection + foreign-owner SHM_DMA_SYNC rejection. */
    RtState *st = (RtState *)calloc(1, sizeof(RtState));
    RtState *other = (RtState *)calloc(1, sizeof(RtState));
    st_check(st && other, "dma_cp_hardening alloc");
    if (!st || !other) { free(st); free(other); return; }
    st->is_cuda = true; st->cu.loaded = true;
    snprintf(st->sm_arch, sizeof(st->sm_arch), "sm_80");
    const void *prev_owner = g_rt_reg_owner;
    g_rt_reg_owner = st;
    RtDistGroup saved_pg = g_dist_groups[0];
    RtDmaChan saved_c = g_dma[0];

    memset(&g_dist_groups[0], 0, sizeof(g_dist_groups[0]));
    g_dist_groups[0].active = true; g_dist_groups[0].is_nccl = true;
    g_dist_groups[0].owner = st; g_dist_groups[0].world_size = 3; g_dist_groups[0].rank = 0;

    memset(&g_dma[0], 0, sizeof(g_dma[0]));
    g_dma[0].state = RT_DMA_READY; g_dma[0].cp_state = RT_DMA_READY;
    g_dma[0].gen = g_dist_close_gen[0]; g_dma[0].st = st; g_dma[0].W = 3; g_dma[0].rank = 0;
    g_dma[0].cp_kv_gen[0] = 1; g_dma[0].cp_dkv_job_gen = 1;
    atomic_store(&g_dma[0].cp_fault, true);

    char code[64] = {0}, err[256] = {0}, payload[64] = {0};
    char *t_kv_done[] = {"V1", "1", "SHM_CP_KV_DONE", "0", "0"};
    int rc1 = rt_dma_try_dispatch(st, "SHM_CP_KV_DONE", t_kv_done, 5, payload, sizeof(payload), code, err, sizeof(err));
    st_check(rc1 == -1 && strcmp(code, "ERR_DIST_TIMEOUT") == 0,
             "SHM_CP_KV_DONE rejects faulted CP channel with ERR_DIST_TIMEOUT");

    /* Aborted group rejection on SHM_CP_KV_DONE after fault cleared. */
    atomic_store(&g_dma[0].cp_fault, false);
    memset(code, 0, sizeof(code)); memset(err, 0, sizeof(err));
    int rc2 = rt_dma_try_dispatch(st, "SHM_CP_KV_DONE", t_kv_done, 5, payload, sizeof(payload), code, err, sizeof(err));
    st_check(rc2 == -1 && strcmp(code, "ERR_DIST_GROUP_ABORTED") == 0,
             "SHM_CP_KV_DONE rejects aborted process group");

    /* Stale generation rejection. */
    g_dist_groups[0].aborted = false;
    g_dma[0].gen = g_dist_close_gen[0] + 99u;
    memset(code, 0, sizeof(code)); memset(err, 0, sizeof(err));
    int rc3 = rt_dma_try_dispatch(st, "SHM_CP_KV_DONE", t_kv_done, 5, payload, sizeof(payload), code, err, sizeof(err));
    st_check(rc3 == -1 && strcmp(code, "ERR_INVALID_ARG") == 0,
             "SHM_CP_KV_DONE rejects stale channel generation");

    /* Foreign-owner SHM_DMA_SYNC rejection. */
    g_dma[0].gen = g_dist_close_gen[0];
    g_dma[0].st = other;
    char *t_sync[] = {"V1", "2", "SHM_DMA_SYNC", "0"};
    memset(code, 0, sizeof(code)); memset(err, 0, sizeof(err));
    int rc4 = rt_dma_try_dispatch(st, "SHM_DMA_SYNC", t_sync, 4, payload, sizeof(payload), code, err, sizeof(err));
    st_check(rc4 == -1 && strcmp(code, "ERR_INVALID_ARG") == 0,
             "SHM_DMA_SYNC rejects foreign session channel");

    /* Foreign-owner rt_dma_ensure_chan rejection (blocks SHM_DMA_{AR,RS,AG}_ASYNC & SHM_CP_PREPARE bypass). */
    RtDmaChan *ch_out = (RtDmaChan *)(uintptr_t)0x1;
    memset(code, 0, sizeof(code)); memset(err, 0, sizeof(err));
    bool ok_ens = rt_dma_ensure_chan(st, &g_dist_groups[0], &ch_out, code, err, sizeof(err));
    st_check(!ok_ens && strcmp(code, "ERR_INVALID_ARG") == 0 && strstr(err, "another session") != NULL,
             "rt_dma_ensure_chan rejects foreign session channel");

    /* SHM_CP_PREPARE & SHM_DMA_AR_ASYNC hit rt_dma_ensure_chan and reject foreign g_dma[0].st = other. */
    bool saved_nccl_loaded = g_nccl.loaded;
    g_nccl.loaded = true;
    g_dist_groups[0].nccl_comm = (ncclComm_t)(uintptr_t)0x1;
    char *t_prep[] = {"V1", "6", "SHM_CP_PREPARE", "0", "4096", "4096"};
    memset(code, 0, sizeof(code)); memset(err, 0, sizeof(err));
    int rc5 = rt_dma_try_dispatch(st, "SHM_CP_PREPARE", t_prep, 6, payload, sizeof(payload), code, err, sizeof(err));
    st_check(rc5 == -1 && strcmp(code, "ERR_INVALID_ARG") == 0 && strstr(err, "another session") != NULL,
             "SHM_CP_PREPARE rejects foreign session channel via rt_dma_ensure_chan");

    /* Foreign-owner pg->owner rejection across SHM_DMA_{AR,RS,AG}_ASYNC, SHM_CP_PREPARE & SHM_DMA_SYNC. */
    g_dma[0].st = st;
    g_dist_groups[0].owner = other;
    char *t_ar[] = {"V1", "3", "SHM_DMA_AR_ASYNC", "0", "1", "1", "sum", "0", "0", "0", "16"};
    memset(code, 0, sizeof(code)); memset(err, 0, sizeof(err));
    int rc6 = rt_dma_try_dispatch(st, "SHM_DMA_AR_ASYNC", t_ar, 11, payload, sizeof(payload), code, err, sizeof(err));
    st_check(rc6 == -1 && strcmp(code, "ERR_INVALID_ARG") == 0,
             "SHM_DMA_AR_ASYNC rejects foreign pg->owner");
    char *t_rs[] = {"V1", "4", "SHM_DMA_RS_ASYNC", "0", "1", "2", "0", "0"};
    memset(code, 0, sizeof(code)); memset(err, 0, sizeof(err));
    int rc7 = rt_dma_try_dispatch(st, "SHM_DMA_RS_ASYNC", t_rs, 8, payload, sizeof(payload), code, err, sizeof(err));
    st_check(rc7 == -1 && strcmp(code, "ERR_INVALID_ARG") == 0,
             "SHM_DMA_RS_ASYNC rejects foreign pg->owner");
    char *t_ag[] = {"V1", "5", "SHM_DMA_AG_ASYNC", "0", "1", "2", "0", "0"};
    memset(code, 0, sizeof(code)); memset(err, 0, sizeof(err));
    int rc8 = rt_dma_try_dispatch(st, "SHM_DMA_AG_ASYNC", t_ag, 8, payload, sizeof(payload), code, err, sizeof(err));
    st_check(rc8 == -1 && strcmp(code, "ERR_INVALID_ARG") == 0,
             "SHM_DMA_AG_ASYNC rejects foreign pg->owner");
    memset(code, 0, sizeof(code)); memset(err, 0, sizeof(err));
    int rc9 = rt_dma_try_dispatch(st, "SHM_CP_PREPARE", t_prep, 6, payload, sizeof(payload), code, err, sizeof(err));
    st_check(rc9 == -1 && strcmp(code, "ERR_INVALID_ARG") == 0,
             "SHM_CP_PREPARE rejects foreign pg->owner");
    g_dma[0].st = NULL;
    memset(code, 0, sizeof(code)); memset(err, 0, sizeof(err));
    int rc10 = rt_dma_try_dispatch(st, "SHM_DMA_SYNC", t_sync, 4, payload, sizeof(payload), code, err, sizeof(err));
    st_check(rc10 == -1 && strcmp(code, "ERR_INVALID_ARG") == 0,
             "SHM_DMA_SYNC rejects foreign pg->owner even when g_dma.st is NULL");
    g_nccl.loaded = saved_nccl_loaded;
    free(st->streams_state);
    st->streams_state = NULL;

    /* SHM name validation, size/mode/UID verification, and symlink rejection. */
    st_check(rt_dma_shm_name_ok("/alien-dma-1-0-1-1", "/alien-dma-"), "valid dma shm name");
    st_check(rt_dma_shm_name_ok("/alien-cp-1-0-1-1", "/alien-cp-"), "valid cp shm name");
    st_check(!rt_dma_shm_name_ok("/alien-cp-1-0-1-1", "/alien-dma-"), "reject wrong shm prefix");
    st_check(!rt_dma_shm_name_ok("/alien-dma-..", "/alien-dma-"), "reject dot-dot in shm name");
    st_check(!rt_dma_shm_name_ok("/alien-dma-1/sub", "/alien-dma-"), "reject slash in shm name");
    st_check(!rt_dma_shm_name_ok("/other", "/alien-dma-"), "reject foreign shm prefix");
    st_check(!rt_dma_shm_name_ok("alien-dma-1", "/alien-dma-"), "reject missing leading slash");
    char shm_ok[64], shm_sym[64], dev_sym[128], dev_tgt[128];
    snprintf(shm_ok, sizeof(shm_ok), "/alien-dma-st-%d-1", (int)getpid());
    snprintf(shm_sym, sizeof(shm_sym), "/alien-dma-st-%d-sym", (int)getpid());
    snprintf(dev_tgt, sizeof(dev_tgt), "/dev/shm%s", shm_ok);
    snprintf(dev_sym, sizeof(dev_sym), "/dev/shm%s", shm_sym);
    bool linked = false;
    st_check(rt_dma_shm_create_sized(shm_ok, 4096u, 4096u, &linked) && linked, "create verified shm");
    int vfd = rt_dma_shm_open_verified(shm_ok, "/alien-dma-", 4096u);
    st_check(vfd >= 0, "open verified shm accepts exact size/mode/uid");
    if (vfd >= 0) close(vfd);
    st_check(rt_dma_shm_open_verified(shm_ok, "/alien-dma-", 8192u) < 0, "open verified shm rejects wrong size");
    st_check(rt_dma_shm_open_verified(shm_ok, "/alien-cp-", 4096u) < 0, "open verified shm rejects wrong prefix");
    if (symlink(dev_tgt, dev_sym) == 0) {
        st_check(rt_dma_shm_open_verified(shm_sym, "/alien-dma-", 4096u) < 0, "open verified shm rejects symlink");
        unlink(dev_sym);
    }
    if (chmod(dev_tgt, 0644) == 0) {
        st_check(rt_dma_shm_open_verified(shm_ok, "/alien-dma-", 4096u) < 0, "open verified shm rejects mode 0644");
    }
    shm_unlink(shm_ok);

    g_dma[0] = saved_c;
    g_dist_groups[0] = saved_pg;
    g_rt_reg_owner = prev_owner;
    free(other);
    free(st);
}

static RtState *g_st_xf_gemm_st = NULL;
static int g_st_xf_sgemm_calls = 0;
static int g_st_xf_gemm_ex_calls = 0;
static bool g_st_xf_observed_tf32 = true;
static cublasComputeType_t g_st_xf_observed_compute = (cublasComputeType_t)0;

static cublasStatus_t st_fake_cublas_set_math(cublasHandle_t h, cublasMath_t mode) {
    (void)h; (void)mode;
    return CUBLAS_STATUS_SUCCESS;
}

static cublasStatus_t st_fake_cublas_sgemm(cublasHandle_t h, cublasOperation_t ta, cublasOperation_t tb,
                                           int m, int n, int k, const float *alpha, const float *a, int lda,
                                           const float *b, int ldb, const float *beta, float *c, int ldc) {
    (void)h; (void)ta; (void)tb; (void)m; (void)n; (void)k; (void)alpha; (void)a; (void)lda;
    (void)b; (void)ldb; (void)beta; (void)c; (void)ldc;
    g_st_xf_sgemm_calls++;
    if (g_st_xf_gemm_st) g_st_xf_observed_tf32 = g_st_xf_gemm_st->tf32;
    return CUBLAS_STATUS_SUCCESS;
}

static cublasStatus_t st_fake_cublas_gemm_ex(cublasHandle_t h, cublasOperation_t ta, cublasOperation_t tb,
                                             int m, int n, int k, const void *alpha, const void *a,
                                             cudaDataType_t at, int lda, const void *b, cudaDataType_t bt, int ldb,
                                             const void *beta, void *c, cudaDataType_t ct, int ldc,
                                             cublasComputeType_t compute, cublasGemmAlgo_t algo) {
    (void)h; (void)ta; (void)tb; (void)m; (void)n; (void)k; (void)alpha; (void)a; (void)at; (void)lda;
    (void)b; (void)bt; (void)ldb; (void)beta; (void)c; (void)ct; (void)ldc; (void)algo;
    g_st_xf_gemm_ex_calls++;
    if (g_st_xf_gemm_st) g_st_xf_observed_tf32 = g_st_xf_gemm_st->tf32;
    g_st_xf_observed_compute = compute;
    return CUBLAS_STATUS_SUCCESS;
}

static int g_st_lt_ev_rec_calls = 0;
static int g_st_lt_ev_sync_calls = 0;
static int g_st_lt_ev_query_calls = 0;
static int g_st_lt_matmul_calls = 0;
static int g_st_lt_stream_sync_calls = 0;
static int g_st_lt_quarantine_allocs = 0;
static int g_st_lt_quarantine_frees = 0;
static CUresult g_st_lt_ev_sync_rc = CUDA_SUCCESS;
static CUresult g_st_lt_stream_sync_rc = CUDA_SUCCESS;

static CUresult st_fake_ev_record(CUevent ev, CUstream s) {
    (void)ev; (void)s;
    g_st_lt_ev_rec_calls++;
    return CUDA_SUCCESS;
}

static CUresult st_fake_ev_sync(CUevent ev) {
    (void)ev;
    g_st_lt_ev_sync_calls++;
    return g_st_lt_ev_sync_rc;
}

static CUresult st_fake_stream_sync_lt(CUstream s) {
    (void)s;
    g_st_lt_stream_sync_calls++;
    return g_st_lt_stream_sync_rc;
}

static CUresult st_fake_ev_query_ready(CUevent ev) {
    (void)ev;
    g_st_lt_ev_query_calls++;
    return CUDA_SUCCESS;
}

static CUresult st_fake_ev_sync_slow(CUevent ev) {
    (void)ev;
    g_st_lt_ev_sync_calls++;
    struct timespec ts = {0, 75000000}; /* 75 ms: completes AFTER a 50 ms deadline */
    (void)nanosleep(&ts, NULL);
    return CUDA_SUCCESS;
}

static CUresult st_fake_ev_query_slow(CUevent ev) {
    (void)ev;
    g_st_lt_ev_query_calls++;
    struct timespec ts = {0, 75000000}; /* 75 ms: completes AFTER a 50 ms deadline */
    (void)nanosleep(&ts, NULL);
    return CUDA_SUCCESS;
}

static CUresult st_fake_quarantine_alloc(CUdeviceptr *p, size_t n) {
    (void)n;
    g_st_lt_quarantine_allocs++;
    *p = (CUdeviceptr)(0x99000000u + (uintptr_t)g_st_lt_quarantine_allocs * 0x1000u);
    return CUDA_SUCCESS;
}

static CUresult st_fake_quarantine_free(CUdeviceptr p) {
    (void)p;
    g_st_lt_quarantine_frees++;
    return CUDA_SUCCESS;
}

static cublasStatus_t st_fake_lt_matmul_slow(RtLtHandle h, RtLtOp op, const void *al, const void *a, RtLtLayout la,
                                             const void *b, RtLtLayout lb, const void *be, const void *c, RtLtLayout lc,
                                             void *d, RtLtLayout ld, const RtLtAlgo *algo, void *ws, size_t wss,
                                             CUstream s) {
    (void)h; (void)op; (void)al; (void)a; (void)la; (void)b; (void)lb; (void)be; (void)c; (void)lc;
    (void)d; (void)ld; (void)algo; (void)ws; (void)wss; (void)s;
    g_st_lt_matmul_calls++;
    struct timespec ts = {0, 75000000}; /* 75 ms so a 50 ms deadline reliably expires after warmup #1 */
    (void)nanosleep(&ts, NULL);
    return CUBLAS_STATUS_SUCCESS;
}

static CUresult st_fake_ev_elapsed(float *ms, CUevent a, CUevent b) {
    (void)a; (void)b;
    if (ms) *ms = 1.0f;
    return CUDA_SUCCESS;
}

static cublasStatus_t st_fake_lt_matmul_fast(RtLtHandle h, RtLtOp op, const void *al, const void *a, RtLtLayout la,
                                             const void *b, RtLtLayout lb, const void *be, const void *c, RtLtLayout lc,
                                             void *d, RtLtLayout ld, const RtLtAlgo *algo, void *ws, size_t wss,
                                             CUstream s) {
    (void)h; (void)op; (void)al; (void)a; (void)la; (void)b; (void)lb; (void)be; (void)c; (void)lc;
    (void)d; (void)ld; (void)algo; (void)ws; (void)wss; (void)s;
    g_st_lt_matmul_calls++;
    return CUBLAS_STATUS_SUCCESS;
}

/* Verifies SLOT_INFO bounds query, XFORM_GEMM 'ieee' token & packed TF32 override,
 * deadline-aware wait/warmup drain, confirm reserve, SMEM carveout & tuning budgets. */
static void st_pr1_runtime_invariants(void) {
    st_check(RT_CU_CARVEOUT_MIN_SMEM_BYTES == 48640u, "SMEM carveout threshold == 48640 B");
    st_check(RT_LT_SELECT_BUDGET_NS == UINT64_C(200000000) &&
             RT_LT_ACC_F32_SWEEP_BUDGET_NS == UINT64_C(1200000000),
             "global cuBLASLt budget == 200 ms and scoped FP32 ACC sweep == 1200 ms");
    st_check(rt_lt_confirm_reserve_ns(RT_LT_SELECT_BUDGET_NS) >= UINT64_C(33000000) &&
             rt_lt_confirm_reserve_ns(RT_LT_ACC_F32_SWEEP_BUDGET_NS) == UINT64_C(200000000) &&
             rt_lt_confirm_reserve_ns(UINT64_C(30000000)) == UINT64_C(5000000) &&
             rt_lt_confirm_reserve_ns(UINT64_C(10000000)) == 0,
             "rt_lt_confirm_reserve_ns reserves non-zero confirmation slice for budgets >= 30 ms");
    /* Verify rt_lt_wait_event_deadline rejects an already-expired deadline BEFORE accepting readiness,
     * and rt_lt_measure drains enqueued warmup work when the deadline expires mid-warmup. */
    {
        RtState *dst = (RtState *)calloc(1, sizeof(RtState));
        struct RtCublasLt *dlt = (struct RtCublasLt *)calloc(1, sizeof(struct RtCublasLt));
        st_check(dst != NULL && dlt != NULL, "alloc mock RtState/RtCublasLt for deadline-drain checks");
        if (dst && dlt) {
            dst->cublaslt = dlt;
            dst->cu.cuEventRecord = st_fake_ev_record;
            dst->cu.cuEventSynchronize = st_fake_ev_sync;
            dlt->event_query = st_fake_ev_query_ready;
            dlt->matmul = st_fake_lt_matmul_slow;
            dlt->tune_start = (CUevent)(uintptr_t)0x11u;
            dlt->tune_stop = (CUevent)(uintptr_t)0x22u;
            g_st_lt_ev_rec_calls = 0;
            g_st_lt_ev_sync_calls = 0;
            g_st_lt_ev_query_calls = 0;
            g_st_lt_ev_sync_rc = CUDA_SUCCESS;
            uint64_t past = rt_lt_monotonic_ns();
            uint64_t expired_dl = past > 1u ? past - 1u : 1u;
            int wr = rt_lt_wait_event_deadline(&dst->cu, dlt, expired_dl);
            st_check(wr == 0 && g_st_lt_ev_query_calls == 0 && g_st_lt_ev_sync_calls == 1,
                     "rt_lt_wait_event_deadline checks expiry before readiness and drains in-flight event");
            dlt->event_query = NULL;
            g_st_lt_ev_sync_calls = 0;
            int wr_noq = rt_lt_wait_event_deadline(&dst->cu, dlt, expired_dl);
            st_check(wr_noq == 0 && g_st_lt_ev_sync_calls == 1,
                     "rt_lt_wait_event_deadline checks expiry unconditionally even when event_query == NULL");
            /* Post-completion expiry recheck: event completes AFTER deadline on BOTH sync & query paths -> 0! */
            dst->cu.cuEventSynchronize = st_fake_ev_sync_slow;
            dlt->event_query = NULL;
            g_st_lt_ev_sync_calls = 0;
            int wr_post_sync = rt_lt_wait_event_deadline(&dst->cu, dlt, rt_lt_monotonic_ns() + UINT64_C(50000000));
            st_check(wr_post_sync == 0 && g_st_lt_ev_sync_calls == 1,
                     "rt_lt_wait_event_deadline rechecks deadline after cuEventSynchronize returns");
            dst->cu.cuEventSynchronize = st_fake_ev_sync;
            dlt->event_query = st_fake_ev_query_slow;
            g_st_lt_ev_query_calls = 0;
            int wr_post_q = rt_lt_wait_event_deadline(&dst->cu, dlt, rt_lt_monotonic_ns() + UINT64_C(50000000));
            st_check(wr_post_q == 0 && g_st_lt_ev_query_calls == 1,
                     "rt_lt_wait_event_deadline rechecks deadline after event_query == CUDA_SUCCESS");
            dlt->event_query = st_fake_ev_query_ready;
            RtLtStreamBufs bufs;
            memset(&bufs, 0, sizeof(bufs));
            RtLtEntry ent;
            memset(&ent, 0, sizeof(ent));
            ent.key.m = 64; ent.key.n = 64; ent.key.k = 64; ent.key.ldc = 64; ent.key.dtype = DT_F32;
            RtSlot sa = {.in_use = true, .is_cuda = true, .dtype = DT_F32, .dev_ptr = 0x1000u, .numel = 4096};
            RtSlot sb = {.in_use = true, .is_cuda = true, .dtype = DT_F32, .dev_ptr = 0x2000u, .numel = 4096};
            RtLtHeuristic cand;
            memset(&cand, 0, sizeof(cand));
            g_st_lt_ev_rec_calls = 0;
            g_st_lt_ev_sync_calls = 0;
            g_st_lt_matmul_calls = 0;
            uint64_t short_dl = rt_lt_monotonic_ns() + UINT64_C(50000000); /* 50 ms vs 75 ms sleep -> expires */
            float mres = rt_lt_measure(dst, &bufs, &ent, &sa, &sb, NULL, (void *)(uintptr_t)0x3000u,
                                       &cand, INFINITY, short_dl);
            st_check(!isfinite(mres) && g_st_lt_matmul_calls == 1 &&
                     g_st_lt_ev_rec_calls == 1 && g_st_lt_ev_sync_calls == 1 && !dst->poisoned,
                     "rt_lt_measure drains enqueued warmup work on deadline expiry before returning INFINITY");
            /* Unconfirmed drain fallback & scratch_out quarantine: cuEventSynchronize fails AND
             * cuStreamSynchronize fails -> poisons session and NEVER calls cuMemFree_v2(scratch_out). */
            dst->is_cuda = true;
            dst->cu.loaded = true;
            dst->cu.has_batch_events = true;
            dst->cu.cuEventElapsedTime = st_fake_ev_elapsed;
            dst->cu.stream = (CUstream)(uintptr_t)0x44u;
            dst->cu.cuStreamSynchronize = st_fake_stream_sync_lt;
            dst->cu.cuMemAlloc_v2 = st_fake_quarantine_alloc;
            dst->cu.cuMemFree_v2 = st_fake_quarantine_free;
            dlt->event_query = NULL;
            dlt->matmul = st_fake_lt_matmul_fast;
            g_st_lt_ev_sync_rc = (CUresult)700;
            g_st_lt_stream_sync_rc = (CUresult)700;
            g_st_lt_stream_sync_calls = 0;
            g_st_lt_quarantine_allocs = 0;
            g_st_lt_quarantine_frees = 0;
            /* out_bytes = 4096*4096*4 = 64 MiB > RT_LT_WORKSPACE_BYTES (32 MiB) -> forces scratch_out alloc. */
            ent.key.m = 4096; ent.key.n = 4096; ent.key.k = 128; ent.key.ldc = 4096;
            ent.key.ep = RT_LT_NONE;
            RtLtHeuristic cands2[2];
            memset(cands2, 0, sizeof(cands2));
            (void)rt_lt_select_algo(dst, &bufs, &ent, &sa, &sb, NULL, cands2, 0, 2, NULL, NULL, NULL);
            st_check(g_st_lt_quarantine_allocs == 1 && g_st_lt_stream_sync_calls >= 1 &&
                     dst->poisoned && g_st_lt_quarantine_frees == 0,
                     "rt_lt_select_algo falls back to stream sync, poisons on drain failure, and quarantines scratch_out");
            g_st_lt_ev_sync_rc = CUDA_SUCCESS;
            g_st_lt_stream_sync_rc = CUDA_SUCCESS;
        }
        free(dlt);
        free(dst);
    }
    /* Public SLOT_INFO + XFORM_GEMM parse checks retired to m18_ffi_rt_cpu_selftest_cabi_test.aln. */
    /* Verify rt_xf_gemm_packed clears st->tf32 INSIDE the call when force_ieee=true (taking strict
     * IEEE cublasSgemm_v2, NOT TF32 cublasGemmEx), restores st->tf32 afterwards, and uses TF32 when false. */
    RtState *mst = (RtState *)calloc(1, sizeof(RtState));
    st_check(mst != NULL, "alloc mock RtState for packed ieee tf32 override");
    if (mst) {
        mst->tf32 = true;
        mst->is_cuda = true;
        mst->cu.loaded = true;
        mst->cu.is_mock = false;
        mst->cublas.loaded = true;
        mst->cublas.handle = (cublasHandle_t)(uintptr_t)0x1u;
        mst->cublas.cublasSetMathMode = st_fake_cublas_set_math;
        mst->cublas.cublasSgemm_v2 = st_fake_cublas_sgemm;
        mst->cublas.cublasGemmEx = st_fake_cublas_gemm_ex;
        XfArg args[3];
        memset(args, 0, sizeof(args));
        for (int i = 0; i < 3; ++i) {
            args[i].dt = DT_F32;
            args[i].avail = 16384;
            args[i].ptr = (CUdeviceptr)(0x100000u + (uintptr_t)i * 0x10000u);
        }
        char ec[64] = {0}, eb[128] = {0};
        g_st_xf_gemm_st = mst;
        g_st_xf_sgemm_calls = 0;
        g_st_xf_gemm_ex_calls = 0;
        g_st_xf_observed_tf32 = true;
        bool ok_ieee = rt_xf_gemm_packed(mst, args, 128, 128, 128, false, false, true, ec, eb, sizeof(eb));
        st_check(ok_ieee && g_st_xf_sgemm_calls == 1 && g_st_xf_gemm_ex_calls == 0 &&
                 g_st_xf_observed_tf32 == false && mst->tf32 == true,
                 "rt_xf_gemm_packed(force_ieee=true) clears st->tf32 during GEMM, calls IEEE Sgemm, and restores st->tf32");
        g_st_xf_sgemm_calls = 0;
        g_st_xf_gemm_ex_calls = 0;
        g_st_xf_observed_tf32 = false;
        g_st_xf_observed_compute = (cublasComputeType_t)0;
        bool ok_tf32 = rt_xf_gemm_packed(mst, args, 128, 128, 128, false, false, false, ec, eb, sizeof(eb));
        st_check(ok_tf32 && g_st_xf_gemm_ex_calls == 1 && g_st_xf_sgemm_calls == 0 &&
                 g_st_xf_observed_tf32 == true && g_st_xf_observed_compute == CUBLAS_COMPUTE_32F_FAST_TF32,
                 "rt_xf_gemm_packed(force_ieee=false) preserves st->tf32 and dispatches FAST_TF32");
        g_st_xf_gemm_st = NULL;
        free(mst);
    }
}

static int g_st_zo_allocs = 0;
static int g_st_zo_frees = 0;
static int g_st_zo_memsets = 0;
static CUdeviceptr g_st_zo_next_ptr = (CUdeviceptr)0x20000000u;

static CUresult st_zo_mem_alloc(CUdeviceptr *p, size_t bytes) {
    g_st_zo_allocs++;
    *p = g_st_zo_next_ptr;
    g_st_zo_next_ptr += (CUdeviceptr)(((bytes + 255u) & ~(size_t)255u) + 256u);
    return CUDA_SUCCESS;
}

static CUresult st_zo_mem_free(CUdeviceptr p) {
    if (p) g_st_zo_frees++;
    return CUDA_SUCCESS;
}

static CUresult st_zo_memset_d8(CUdeviceptr p, unsigned char v, size_t n, CUstream s) {
    (void)p; (void)v; (void)n; (void)s;
    g_st_zo_memsets++;
    return CUDA_SUCCESS;
}

static CUresult st_zo_stream_sync(CUstream s) {
    (void)s;
    return CUDA_SUCCESS;
}

/* Verifies ALLOC <dt> <n> ZERO_ONCE parser guards, warm-up zeroing, 0-memset graph capture,
 * dirty-on-error re-zeroing, eager/caller-capture fallback, and 0-leak plan teardown. */
static void st_alloc_zero_once(void) {
    RtState *mst = (RtState *)calloc(1, sizeof(RtState));
    st_check(mst != NULL, "alloc mock RtState for ALLOC ZERO_ONCE selftest");
    if (!mst) return;
    mst->is_cuda = true;
    mst->cu.loaded = true;
    mst->cu.is_mock = true;
    mst->cu.cuMemAlloc_v2 = st_zo_mem_alloc;
    mst->cu.cuMemFree_v2 = st_zo_mem_free;
    mst->cu.cuMemsetD8Async = st_zo_memset_d8;
    mst->cu.cuStreamSynchronize = st_zo_stream_sync;
    mst->handle_seed = 1u;

    /* 1. Parser & PLAN_CREATE validation: invalid flag, trailing token, overflow, and output rejection. */
    char eb[256] = {0}, ec[64] = {0};
    RtPlanOp op;
    char *t_badflag[] = {"ALLOC", "f32", "16", "BOGUS"};
    memset(&op, 0, sizeof(op));
    st_check(!rt_plan_parse_alloc(mst, t_badflag, 4, &op, eb, sizeof(eb)),
             "ALLOC ZERO_ONCE rejects unknown flag");
    char *t_extra[] = {"ALLOC", "f32", "16", "ZERO_ONCE", "EXTRA"};
    memset(&op, 0, sizeof(op));
    st_check(!rt_plan_parse_alloc(mst, t_extra, 5, &op, eb, sizeof(eb)),
             "ALLOC ZERO_ONCE rejects trailing token");
    char *t_ovf[] = {"ALLOC", "f32", "4611686018427387904", "ZERO_ONCE"};
    memset(&op, 0, sizeof(op));
    st_check(!rt_plan_parse_alloc(mst, t_ovf, 4, &op, eb, sizeof(eb)),
             "ALLOC ZERO_ONCE rejects byte-size overflow");

    int failed_at = -1, pid = 0;
    const char *bad_out_body = "INPUTS 0\nOUTPUTS 1 0\nNOPS 1\nALLOC f32 16 ZERO_ONCE";
    st_check(!rt_plan_create_buf(mst, bad_out_body, strlen(bad_out_body), &pid, &failed_at, ec, eb, sizeof(eb)) &&
             strstr(eb, "cannot be a plan output") != NULL && pid == 0,
             "PLAN_CREATE rejects ALLOC ZERO_ONCE as a plan output");

    /* 2. Valid plan with ALLOC f32 64 ZERO_ONCE + ALLOC f32 4 UNINIT (output). */
    const char *ok_body = "INPUTS 0\nOUTPUTS 1 1\nNOPS 2\nALLOC f32 64 ZERO_ONCE\nALLOC f32 4 UNINIT";
    failed_at = -1; pid = 0;
    ec[0] = '\0'; eb[0] = '\0';
    st_check(rt_plan_create_buf(mst, ok_body, strlen(ok_body), &pid, &failed_at, ec, eb, sizeof(eb)) && pid > 0,
             "PLAN_CREATE allocates op->dscratch for ALLOC ZERO_ONCE on CUDA");
    RtCompiledPlan *pl = rt_plan_lookup(mst, pid);
    st_check(pl != NULL && pl->has_zero_once && !pl->zero_once_dirty && pl->ops[0].dscratch != NULL,
             "ZERO_ONCE sets has_zero_once=true, zero_once_dirty=false, and allocates op->dscratch");
    if (!pl) { rt_session_scratch_free(mst); free(mst); return; }

    g_st_zo_allocs = 0; g_st_zo_frees = 0; g_st_zo_memsets = 0;

    /* 3. Warm-up dry run allocates dscratch once and zeroes once; freeing borrowed slot keeps dscratch. */
    mst->plan_warmup_dry = true;
    uint64_t wh = 0;
    st_check(rt_plan_exec_alloc(mst, &pl->ops[0], &wh, ec, eb, sizeof(eb)) && wh != 0 &&
             g_st_zo_allocs == 1 && g_st_zo_memsets == 1 && g_st_zo_frees == 0 &&
             mst->slots[rt_handle_slot(wh)].is_external && !pl->ops[0].dscratch->dirty,
             "ZERO_ONCE warm-up allocates & zeroes dscratch once via borrowed slot");
    rt_free_slot_idx(mst, rt_handle_slot(wh));
    mst->plan_warmup_dry = false;
    st_check(g_st_zo_frees == 0 && mst->active_handles == 0,
             "freeing borrowed ZERO_ONCE slot does not free dscratch and keeps active_handles=0");

    /* 4. Pre-capture reset re-zeroes dscratch outside capture; own capture emits 0 memsets and 0 allocs. */
    st_check(rt_plan_zero_once_reset(mst, pl) && g_st_zo_memsets == 2 && !pl->ops[0].dscratch->dirty,
             "rt_plan_zero_once_reset zeroes dscratch once before capture");
    mst->cu.is_capturing = true;
    mst->plan_own_capture = true;
    uint64_t ch = 0;
    st_check(rt_plan_exec_alloc(mst, &pl->ops[0], &ch, ec, eb, sizeof(eb)) && ch != 0 &&
             g_st_zo_allocs == 1 && g_st_zo_memsets == 2 &&
             mst->slots[rt_handle_slot(ch)].dev_ptr == pl->ops[0].dscratch->ptr,
             "ZERO_ONCE inside plan_own_capture emits 0 memsets and reuses dscratch");
    rt_free_slot_idx(mst, rt_handle_slot(ch));
    mst->cu.is_capturing = false;
    mst->plan_own_capture = false;

    /* 5. Marking dirty on error/abort sets O(1) zero_once_dirty, forces capture fail-closed, and resets cleanly. */
    rt_plan_scratch_mark_dirty(pl);
    st_check(pl->ops[0].dscratch->dirty && rt_plan_has_dirty_zero_once(pl),
             "rt_plan_scratch_mark_dirty marks ZERO_ONCE scratch & O(1) plan flag dirty");
    mst->cu.is_capturing = true;
    mst->plan_own_capture = true;
    uint64_t bad_ch = 0;
    st_check(!rt_plan_exec_alloc(mst, &pl->ops[0], &bad_ch, ec, eb, sizeof(eb)) && bad_ch == 0,
             "dirty ZERO_ONCE fails closed if capture runs without reset");
    mst->cu.is_capturing = false;
    mst->plan_own_capture = false;
    mst->plan_warmup_dry = true;
    uint64_t wh2 = 0;
    st_check(rt_plan_exec_alloc(mst, &pl->ops[0], &wh2, ec, eb, sizeof(eb)) && wh2 != 0 &&
             g_st_zo_allocs == 1 && g_st_zo_memsets == 3 && !pl->ops[0].dscratch->dirty,
             "dirty ZERO_ONCE re-zeroes on next warm-up without reallocating");
    rt_free_slot_idx(mst, rt_handle_slot(wh2));
    mst->plan_warmup_dry = false;
    st_check(rt_plan_zero_once_reset(mst, pl) && !rt_plan_has_dirty_zero_once(pl) && g_st_zo_memsets == 4,
             "rt_plan_zero_once_reset clears O(1) zero_once_dirty flag");

    /* 6. Eager CUDA run & caller-managed outer CGRAPH_BEGIN fall back to normal zeroed pooled slots. */
    uint64_t eh = 0;
    st_check(rt_plan_exec_alloc(mst, &pl->ops[0], &eh, ec, eb, sizeof(eb)) && eh != 0 &&
             !mst->slots[rt_handle_slot(eh)].is_external &&
             mst->slots[rt_handle_slot(eh)].dev_ptr != pl->ops[0].dscratch->ptr &&
             g_st_zo_memsets == 5,
             "eager ZERO_ONCE allocates independent zeroed slot without touching dscratch");
    rt_free_slot_idx(mst, rt_handle_slot(eh));

    mst->cu.is_capturing = true;
    mst->plan_own_capture = false;
    uint64_t ogh = 0;
    st_check(rt_plan_exec_alloc(mst, &pl->ops[0], &ogh, ec, eb, sizeof(eb)) && ogh != 0 &&
             !mst->slots[rt_handle_slot(ogh)].is_external && g_st_zo_memsets == 6,
             "caller-managed CGRAPH_BEGIN ZERO_ONCE allocates normal zeroed pooled slot");
    rt_free_slot_idx(mst, rt_handle_slot(ogh));
    mst->cu.is_capturing = false;

    /* 7. Plan teardown + pool drain releases every device allocation cleanly with 0 leaks. */
    for (int pi = 1; pi < RT_MAX_PLANS; ++pi) {
        if (mst->plans[pi] == pl) mst->plans[pi] = NULL;
    }
    st_check(rt_plan_free_with_cg(mst, pl), "rt_plan_free_with_cg releases ZERO_ONCE dscratch");
    rt_plan_pool_trim(mst, 0);
    st_check(g_st_zo_frees == g_st_zo_allocs && mst->active_handles == 0,
             "ZERO_ONCE teardown frees all device allocations with 0 leaks and active_handles=0");
    rt_session_scratch_free(mst);
    free(mst);
}

/* The BF16 session workspace contract holds on every build (including portable ones without AVX-512_BF16):
 * an empty or failed request returns NULL without taking the busy flag, and a held workspace forces a
 * private allocation that release frees. */
static void st_bf16_ws_lifecycle(void) {
    RtState *wst = (RtState *)calloc(1, sizeof(RtState));
    st_check(wst != NULL, "bf16 ws: alloc state");
    if (!wst) return;
    bool owned = true;
    st_check(rt_bf16_ws_acquire(wst, 0, &owned) == NULL && !owned && atomic_load(&wst->bf16_ws_busy) == 0,
             "bf16 ws: bytes == 0 returns NULL and leaves the busy flag clear");
    st_check(rt_bf16_ws_acquire(wst, SIZE_MAX - 100u, &owned) == NULL && atomic_load(&wst->bf16_ws_busy) == 0,
             "bf16 ws: page-rounding overflow returns NULL and leaves the busy flag clear");
    atomic_store(&g_rt_bf16_ws_fail_above, (size_t)4096);
    st_check(rt_bf16_ws_acquire(wst, 8192, &owned) == NULL && atomic_load(&wst->bf16_ws_busy) == 0 &&
                 wst->bf16_ws == NULL,
             "bf16 ws: injected OOM returns NULL and leaves the busy flag clear");
    atomic_store(&g_rt_bf16_ws_fail_above, (size_t)0);
    void *p = rt_bf16_ws_acquire(wst, 5000, &owned);
    st_check(p != NULL && !owned && p == wst->bf16_ws && wst->bf16_ws_cap == 8192 &&
                 atomic_load(&wst->bf16_ws_busy) == 1,
             "bf16 ws: first acquire grows the session buffer to whole pages and takes the busy flag");
    bool owned2 = false;
    void *q = rt_bf16_ws_acquire(wst, 100, &owned2);
    st_check(q != NULL && owned2 && q != p, "bf16 ws: a busy workspace hands a nested caller a private buffer");
    rt_bf16_ws_release(wst, q, owned2);
    rt_bf16_ws_release(wst, p, owned);
    st_check(atomic_load(&wst->bf16_ws_busy) == 0, "bf16 ws: release clears the busy flag");
    void *r = rt_bf16_ws_acquire(wst, 4000, &owned);
    st_check(r == p && !owned, "bf16 ws: a smaller request reuses the retained session buffer");
    rt_bf16_ws_release(wst, r, owned);
    rt_bf16_ws_free(wst);
    st_check(wst->bf16_ws == NULL && wst->bf16_ws_cap == 0, "bf16 ws: free drops the session buffer");
    free(wst);
}

typedef struct {
    int tid;
    bool ok;
} StW32bWorkerArg;

static void *st_w32b_worker(void *arg) {
    StW32bWorkerArg *wa = (StW32bWorkerArg *)arg;
    const int tid = wa->tid;
    const float c = (float)(tid + 1) * 2.0f;
    bool ok = true;
    RtFfiState *st = alien_ml_ffi_gpu_create("cpu", -1, 2);
    if (!st) { wa->ok = false; return NULL; }
    char plan_cmd[256], resp[512], rpc_cmd[256];
    uint64_t rn = 0;
    snprintf(plan_cmd, sizeof(plan_cmd),
             "V1 1 PLAN_CREATE_INLINE INPUTS 1;OUTPUTS 1 2;NOPS 3;"
             "FILL f32 16 %.1f;EW_BINARY add p:0 r:0;EW_BINARY mul r:1 r:0",
             (double)c);
    unsigned long long pid = 0;
    if (alien_ml_ffi_rpc(st, plan_cmd, strlen(plan_cmd), resp, sizeof(resp) - 1, &rn) != RT_FFI_OK) {
        ok = false;
    } else {
        resp[rn] = '\0';
        if (sscanf(resp, "OK 1 %llu", &pid) != 1 || pid == 0) ok = false;
    }
    float zeros[16] = {0};
    uint64_t in_hs[2] = {0, 0}, reuse_h = 0;
    if (ok) {
        ok = alien_ml_ffi_upload_f32(st, zeros, 16, &in_hs[0]) == RT_FFI_OK &&
             alien_ml_ffi_upload_f32(st, zeros, 16, &in_hs[1]) == RT_FFI_OK &&
             alien_ml_ffi_upload_f32(st, zeros, 16, &reuse_h) == RT_FFI_OK;
    }
    for (int it = 0; ok && it < 50; ++it) {
        float x0[16], x1[16], exp0[16], got0[16], got1[16];
        for (int k = 0; k < 16; ++k) {
            x0[k] = (float)(tid * 100 + it) + 0.25f * (float)k;
            x1[k] = x0[k] + 1.5f;
            exp0[k] = (x0[k] + c) * c;
        }
        /* 1. Multi-tensor write (fs->write_slots). */
        const void *wptrs[2] = {x0, x1};
        const uint64_t wnbs[2] = {sizeof(x0), sizeof(x1)};
        if (alien_ml_ffi_upload_multi_into(st, 2, in_hs, wptrs, wnbs) != RT_FFI_OK) { ok = false; break; }

        /* 2. PLAN_RUN RPC (ds->line_toks, ps->run_*, ps->out_buf) + download_multi (fs->dl_slots). */
        snprintf(rpc_cmd, sizeof(rpc_cmd), "V1 %d PLAN_RUN %llu 1 %" PRIu64 " 0", 10 + it, pid, in_hs[0]);
        unsigned long long out_rpc = 0;
        if (alien_ml_ffi_rpc(st, rpc_cmd, strlen(rpc_cmd), resp, sizeof(resp) - 1, &rn) != RT_FFI_OK) {
            ok = false; break;
        }
        resp[rn] = '\0';
        if (sscanf(resp, "OK %*d %llu", &out_rpc) != 1 || out_rpc == 0) { ok = false; break; }
        uint64_t dhs[2] = {(uint64_t)out_rpc, in_hs[1]};
        void *dptrs[2] = {got0, got1};
        uint64_t dcaps[2] = {sizeof(got0), sizeof(got1)};
        uint64_t dnbs[2] = {0, 0};
        memset(got0, 0, sizeof(got0));
        memset(got1, 0, sizeof(got1));
        if (alien_ml_ffi_download_multi(st, 2, dhs, dptrs, dcaps, dnbs) != RT_FFI_OK ||
            dnbs[0] != sizeof(got0) || dnbs[1] != sizeof(got1) ||
            memcmp(got0, exp0, sizeof(exp0)) != 0 || memcmp(got1, x1, sizeof(x1)) != 0) {
            ok = false;
        }
        if (alien_ml_ffi_free(st, (uint64_t)out_rpc) != RT_FFI_OK) ok = false;
        if (!ok) break;

        /* 3. alien_ml_ffi_plan_run_handles fresh + reuse (fs->one_*, fs->cold_tmp_hs). */
        int64_t in_i64[1] = {(int64_t)in_hs[0]};
        int64_t out_i64[1] = {0};
        int32_t out_n = 0;
        int64_t got_n = 0;
        if (alien_ml_ffi_plan_run_handles(st, (int32_t)pid, in_i64, 1, out_i64, 1, &out_n, 0u) != RT_FFI_OK ||
            out_n != 1 || out_i64[0] <= 0) { ok = false; break; }
        memset(got0, 0, sizeof(got0));
        if (alien_ml_ffi_download_f32(st, (uint64_t)out_i64[0], got0, 16, &got_n) != RT_FFI_OK ||
            got_n != 16 || memcmp(got0, exp0, sizeof(exp0)) != 0) ok = false;
        if (alien_ml_ffi_free(st, (uint64_t)out_i64[0]) != RT_FFI_OK) ok = false;
        if (!ok) break;

        out_i64[0] = (int64_t)reuse_h;
        out_n = 0;
        if (alien_ml_ffi_plan_run_handles(st, (int32_t)pid, in_i64, 1, out_i64, 1, &out_n, RT_FFI_PLAN_REUSE_OUTS) != RT_FFI_OK ||
            out_n != 1) { ok = false; break; }
        memset(got0, 0, sizeof(got0));
        if (alien_ml_ffi_download_f32(st, reuse_h, got0, 16, &got_n) != RT_FFI_OK ||
            got_n != 16 || memcmp(got0, exp0, sizeof(exp0)) != 0) { ok = false; break; }

        /* 4. alien_ml_ffi_plan_run_repeat. */
        out_i64[0] = (int64_t)reuse_h;
        out_n = 0;
        if (alien_ml_ffi_plan_run_repeat(st, (int32_t)pid, 2, in_i64, 1, 0, out_i64, 1, &out_n,
                                         RT_FFI_PLAN_REUSE_OUTS) != RT_FFI_OK || out_n != 1) { ok = false; break; }

        /* 5. alien_ml_ffi_plan_sync_io (fs->sync_*, fs->d2h_slots). */
        const void *s_in_ptrs[1] = {x0};
        const uint64_t s_in_nbs[1] = {sizeof(x0)};
        void *s_out_ptrs[1] = {got0};
        const uint64_t s_out_caps[1] = {sizeof(got0)};
        uint64_t s_out_nbs[1] = {0};
        out_i64[0] = (int64_t)reuse_h;
        out_n = 0;
        memset(got0, 0, sizeof(got0));
        if (alien_ml_ffi_plan_sync_io(st, (int32_t)pid, in_i64, s_in_ptrs, s_in_nbs, 1,
                                      out_i64, s_out_ptrs, s_out_caps, s_out_nbs, 1, &out_n,
                                      RT_FFI_PLAN_REUSE_OUTS) != RT_FFI_OK ||
            out_n != 1 || s_out_nbs[0] != sizeof(got0) || memcmp(got0, exp0, sizeof(exp0)) != 0) {
            ok = false; break;
        }

        /* 6. BATCH_INLINE (st->batch_scratch). */
        snprintf(rpc_cmd, sizeof(rpc_cmd),
                 "V1 %d BATCH_INLINE DONATE 0;OUTPUTS 1 1;NOPS 2;FILL f32 16 %.1f;EW_BINARY add h:%" PRIu64 " r:0",
                 500 + it, (double)c, in_hs[0]);
        unsigned long long bh = 0;
        if (alien_ml_ffi_rpc(st, rpc_cmd, strlen(rpc_cmd), resp, sizeof(resp) - 1, &rn) != RT_FFI_OK) {
            ok = false; break;
        }
        resp[rn] = '\0';
        if (sscanf(resp, "OK %*d %llu", &bh) != 1 || bh == 0) { ok = false; break; }
        memset(got0, 0, sizeof(got0));
        if (alien_ml_ffi_download_f32(st, (uint64_t)bh, got0, 16, &got_n) != RT_FFI_OK || got_n != 16) ok = false;
        for (int k = 0; ok && k < 16; ++k) {
            if (got0[k] != x0[k] + c) ok = false;
        }
        if (alien_ml_ffi_free(st, (uint64_t)bh) != RT_FFI_OK) ok = false;
    }
    if (pid > 0) {
        snprintf(rpc_cmd, sizeof(rpc_cmd), "V1 999 PLAN_FREE %llu", pid);
        (void)alien_ml_ffi_rpc(st, rpc_cmd, strlen(rpc_cmd), resp, sizeof(resp) - 1, &rn);
    }
    if (in_hs[0]) (void)alien_ml_ffi_free(st, in_hs[0]);
    if (in_hs[1]) (void)alien_ml_ffi_free(st, in_hs[1]);
    if (reuse_h) (void)alien_ml_ffi_free(st, reuse_h);
    int64_t active_h = -1, active_b = -1, active_bl = -1;
    if (alien_ml_ffi_stats(st, &active_h, &active_b, &active_bl) != RT_FFI_OK || active_h != 0) ok = false;
    if (alien_ml_ffi_destroy(st) != RT_FFI_OK) ok = false;
    wa->ok = ok;
    return NULL;
}

/* 4 concurrent pthreads with independent RtFfiState* sessions exercising plan, FFI multi, sync_io,
 * repeat, and batch per-session scratch buffers simultaneously (0 TSan races, 100% distinct outputs). */
static void st_plan_scratch_multi_session_concurrent(void) {
    enum { NT = 4 };
    pthread_t th[NT];
    bool created[NT];
    StW32bWorkerArg args[NT];
    for (int i = 0; i < NT; ++i) {
        args[i].tid = i;
        args[i].ok = false;
        created[i] = (pthread_create(&th[i], NULL, st_w32b_worker, &args[i]) == 0);
        st_check(created[i], "w32b concurrent: pthread_create");
    }
    bool all_ok = true;
    for (int i = 0; i < NT; ++i) {
        if (created[i]) pthread_join(th[i], NULL);
        if (!created[i] || !args[i].ok) all_ok = false;
    }
    st_check(all_ok, "w32b concurrent: 4 independent sessions x 50 iters (plan+multi+sync_io+batch) bit-exact");
}

/* Mock CUDA graph API callbacks for white-box rt_cgp_scan_graph OOM testing. */
static CUresult st_w32b_cgp_get_nodes(CUgraph graph, RtCgNode *nodes, size_t *n) {
    (void)graph;
    if (!n) return CUDA_ERROR_UNKNOWN;
    if (!nodes) {
        *n = 2;
        return CUDA_SUCCESS;
    }
    if (*n < 2) return CUDA_ERROR_UNKNOWN;
    nodes[0] = (RtCgNode)(uintptr_t)0x1001;
    nodes[1] = (RtCgNode)(uintptr_t)0x1002;
    *n = 2;
    return CUDA_SUCCESS;
}

static CUresult st_w32b_cgp_node_type(RtCgNode node, int *type) {
    (void)node;
    if (!type) return CUDA_ERROR_UNKNOWN;
    *type = RT_CGN_EMPTY;
    return CUDA_SUCCESS;
}

/* Returns the underlying RtState* of an opaque multi-context handle for white-box scratch tests. */
static RtState *st_w32b_raw_state(RtFfiState *handle) {
    ffi_lock();
    FfiCtxSlot *slot = ffi_find_slot(handle);
    RtState *st = slot ? slot->st : NULL;
    ffi_unlock();
    return st;
}

/* Deterministic OOM injection across every per-session scratch allocator: clean ERR_OOM / RT_FFI_E_OOM
 * (or eager fallback for optional plan_capture_scratch), zero crash, zero leak, full recovery. */
static void st_plan_scratch_oom_safety(void) {
    atomic_store(&g_rt_scratch_oom_mask, 0u);
    RtFfiState *st = alien_ml_ffi_gpu_create("cpu", -1, 1);
    st_check(st != NULL, "w32b oom: create cpu session");
    if (!st) return;
    RtState *rst = st_w32b_raw_state(st);
    st_check(rst != NULL, "w32b oom: raw cpu RtState");
    char resp[512], cmd[256];
    uint64_t rn = 0;
    const char *plan_cmd = "V1 1 PLAN_CREATE_INLINE INPUTS 1;OUTPUTS 1 2;NOPS 3;"
                           "FILL f32 16 4.0;EW_BINARY add p:0 r:0;EW_BINARY mul r:1 r:0";

    /* 1. plan_scratch OOM during PLAN_CREATE_INLINE -> ERR_OOM, then recovers. */
    atomic_store(&g_rt_scratch_oom_mask, 1u << 0);
    st_check(alien_ml_ffi_rpc(st, plan_cmd, strlen(plan_cmd), resp, sizeof(resp) - 1, &rn) == RT_FFI_OK &&
                 (resp[rn] = '\0', strstr(resp, "ERR_OOM") != NULL) && rst->plan_scratch == NULL,
             "w32b oom: PLAN_CREATE_INLINE returns ERR_OOM on plan_scratch OOM");
    atomic_store(&g_rt_scratch_oom_mask, 0u);
    unsigned long long pid = 0;
    st_check(alien_ml_ffi_rpc(st, plan_cmd, strlen(plan_cmd), resp, sizeof(resp) - 1, &rn) == RT_FFI_OK &&
                 (resp[rn] = '\0', sscanf(resp, "OK 1 %llu", &pid) == 1 && pid > 0) && rst->plan_scratch != NULL,
             "w32b oom: PLAN_CREATE_INLINE recovers once plan_scratch succeeds");

    float in[16], out[16];
    for (int i = 0; i < 16; ++i) in[i] = (float)(i + 1);
    uint64_t in_h = 0, reuse_h = 0;
    st_check(alien_ml_ffi_upload_f32(st, in, 16, &in_h) == RT_FFI_OK &&
                 alien_ml_ffi_upload_f32(st, in, 16, &reuse_h) == RT_FFI_OK,
             "w32b oom: upload input & reuse slots");

    /* 2. plan_scratch OOM during PLAN_RUN -> ERR_OOM, then recovers bit-exact. */
    ffi_lock();
    free(rst->plan_scratch);
    rst->plan_scratch = NULL;
    ffi_unlock();
    atomic_store(&g_rt_scratch_oom_mask, 1u << 0);
    snprintf(cmd, sizeof(cmd), "V1 2 PLAN_RUN %llu 1 %" PRIu64 " 0", pid, in_h);
    st_check(alien_ml_ffi_rpc(st, cmd, strlen(cmd), resp, sizeof(resp) - 1, &rn) == RT_FFI_OK &&
                 (resp[rn] = '\0', strstr(resp, "ERR_OOM") != NULL),
             "w32b oom: PLAN_RUN returns ERR_OOM on plan_scratch OOM");
    atomic_store(&g_rt_scratch_oom_mask, 0u);
    unsigned long long oh = 0;
    st_check(alien_ml_ffi_rpc(st, cmd, strlen(cmd), resp, sizeof(resp) - 1, &rn) == RT_FFI_OK &&
                 (resp[rn] = '\0', sscanf(resp, "OK 2 %llu", &oh) == 1 && oh > 0),
             "w32b oom: PLAN_RUN recovers once plan_scratch succeeds");
    if (oh > 0) (void)alien_ml_ffi_free(st, (uint64_t)oh);

    /* 3. disp_scratch OOM during PLAN_RUN -> ERR_OOM, then recovers. */
    ffi_lock();
    free(rst->disp_scratch);
    rst->disp_scratch = NULL;
    ffi_unlock();
    atomic_store(&g_rt_scratch_oom_mask, 1u << 4);
    st_check(alien_ml_ffi_rpc(st, cmd, strlen(cmd), resp, sizeof(resp) - 1, &rn) == RT_FFI_OK &&
                 (resp[rn] = '\0', strstr(resp, "ERR_OOM") != NULL) && rst->disp_scratch == NULL,
             "w32b oom: PLAN_RUN returns ERR_OOM on disp_scratch OOM");
    atomic_store(&g_rt_scratch_oom_mask, 0u);
    oh = 0;
    st_check(alien_ml_ffi_rpc(st, cmd, strlen(cmd), resp, sizeof(resp) - 1, &rn) == RT_FFI_OK &&
                 (resp[rn] = '\0', sscanf(resp, "OK 2 %llu", &oh) == 1 && oh > 0),
             "w32b oom: PLAN_RUN recovers once disp_scratch succeeds");
    if (oh > 0) (void)alien_ml_ffi_free(st, (uint64_t)oh);

    /* 4. ffi_scratch OOM across multi-tensor & plan FFI entry points -> RT_FFI_E_OOM, then recovers. */
    const void *wptrs[1] = {in};
    const uint64_t wnbs[1] = {sizeof(in)};
    void *dptrs[1] = {out};
    uint64_t dcaps[1] = {sizeof(out)}, dnbs[1] = {0};
    int64_t in_i64[1] = {(int64_t)in_h}, out_i64[1] = {(int64_t)reuse_h};
    int32_t out_n = 0;
    atomic_store(&g_rt_scratch_oom_mask, 1u << 2);
    st_check(alien_ml_ffi_upload_multi_into(st, 1, &in_h, wptrs, wnbs) == RT_FFI_E_OOM &&
                 alien_ml_ffi_download_multi(st, 1, &in_h, dptrs, dcaps, dnbs) == RT_FFI_E_OOM &&
                 alien_ml_ffi_plan_run_handles(st, (int32_t)pid, in_i64, 1, out_i64, 1, &out_n,
                                               RT_FFI_PLAN_REUSE_OUTS) == RT_FFI_E_OOM &&
                 alien_ml_ffi_plan_sync_io(st, (int32_t)pid, in_i64, wptrs, wnbs, 1, out_i64, dptrs, dcaps, dnbs, 1,
                                           &out_n, RT_FFI_PLAN_REUSE_OUTS) == RT_FFI_E_OOM &&
                 rst->ffi_scratch == NULL,
             "w32b oom: multi-tensor & plan FFI APIs return RT_FFI_E_OOM on ffi_scratch OOM");
    atomic_store(&g_rt_scratch_oom_mask, 0u);
    memset(out, 0, sizeof(out));
    st_check(alien_ml_ffi_plan_sync_io(st, (int32_t)pid, in_i64, wptrs, wnbs, 1, out_i64, dptrs, dcaps, dnbs, 1,
                                       &out_n, RT_FFI_PLAN_REUSE_OUTS) == RT_FFI_OK &&
                 out_n == 1 && out[0] == (in[0] + 4.0f) * 4.0f && out[15] == (in[15] + 4.0f) * 4.0f,
             "w32b oom: plan_sync_io recovers once ffi_scratch succeeds");

    /* 5. batch_scratch OOM -> ERR_OOM, then recovers. */
    const char *bcmd = "V1 3 BATCH_INLINE DONATE 0;OUTPUTS 1 0;NOPS 1;FILL f32 16 7.0";
    atomic_store(&g_rt_scratch_oom_mask, 1u << 6);
    st_check(alien_ml_ffi_rpc(st, bcmd, strlen(bcmd), resp, sizeof(resp) - 1, &rn) == RT_FFI_OK &&
                 (resp[rn] = '\0', strstr(resp, "ERR_OOM") != NULL) && rst->batch_scratch == NULL,
             "w32b oom: BATCH_INLINE returns ERR_OOM on batch_scratch OOM");
    atomic_store(&g_rt_scratch_oom_mask, 0u);
    unsigned long long bh = 0;
    st_check(alien_ml_ffi_rpc(st, bcmd, strlen(bcmd), resp, sizeof(resp) - 1, &rn) == RT_FFI_OK &&
                 (resp[rn] = '\0', sscanf(resp, "OK 3 %llu", &bh) == 1 && bh > 0),
             "w32b oom: BATCH_INLINE recovers once batch_scratch succeeds");
    if (bh > 0) (void)alien_ml_ffi_free(st, (uint64_t)bh);

    /* 6. dlp_scratch OOM -> RT_FFI_E_OOM, then recovers bit-exact. */
    RtDlPtrArg d_in[1] = {{.dev_ptr = (uint64_t)(uintptr_t)in, .numel = 16, .dtype = RT_FFI_F32, .flags = 0}};
    RtDlPtrArg d_out[1] = {{.dev_ptr = (uint64_t)(uintptr_t)out, .numel = 16, .dtype = RT_FFI_F32, .flags = 0}};
    atomic_store(&g_rt_scratch_oom_mask, 1u << 3);
    st_check(alien_ml_dlpack_plan_run_ptrs(st, (int64_t)pid, 0u, 1, d_in, 1, d_out, 0u) == RT_FFI_E_OOM &&
                 rst->dlp_scratch == NULL,
             "w32b oom: dlpack_plan_run_ptrs returns RT_FFI_E_OOM on dlp_scratch OOM");
    atomic_store(&g_rt_scratch_oom_mask, 0u);
    memset(out, 0, sizeof(out));
    st_check(alien_ml_dlpack_plan_run_ptrs(st, (int64_t)pid, 0u, 1, d_in, 1, d_out, 0u) == RT_FFI_OK &&
                 out[0] == (in[0] + 4.0f) * 4.0f && out[15] == (in[15] + 4.0f) * 4.0f,
             "w32b oom: dlpack_plan_run_ptrs recovers once dlp_scratch succeeds");

    /* 7. plan_capture_scratch OOM unit check (and live CUDA eager fallback when mock CUDA is enabled). */
    atomic_store(&g_rt_scratch_oom_mask, 1u << 1);
    st_check(rt_plan_ensure_capture_scratch(rst) == NULL && rst->plan_capture_scratch == NULL,
             "w32b oom: rt_plan_ensure_capture_scratch returns NULL under bit-1 OOM");
    atomic_store(&g_rt_scratch_oom_mask, 0u);
    st_check(rt_plan_ensure_capture_scratch(rst) != NULL && rst->plan_capture_scratch != NULL,
             "w32b oom: rt_plan_ensure_capture_scratch allocates cleanly after OOM cleared");

    /* 8. bulk_scratch OOM (bit 5) via rt_bulk_fused_plan + rt_bulk_ensure_scratch recovery. */
    ffi_lock();
    free(rst->bulk_scratch);
    rst->bulk_scratch = NULL;
    ffi_unlock();
    atomic_store(&g_rt_scratch_oom_mask, 1u << 5);
    {
        char *btoks[1] = {(char *)"1"};
        const char *bcode = NULL, *bmsg = NULL;
        int bat = -1;
        bool bok = rt_bulk_fused_plan(rst, 77u, btoks, 1, &bcode, &bmsg, &bat);
        st_check(!bok && bcode && strcmp(bcode, "ERR_OOM") == 0 && rst->bulk_scratch == NULL,
                 "w32b oom: rt_bulk_fused_plan returns ERR_OOM on bulk_scratch bit-5 OOM");
    }
    atomic_store(&g_rt_scratch_oom_mask, 0u);
    st_check(rt_bulk_ensure_scratch(rst) != NULL && rst->bulk_scratch != NULL,
             "w32b oom: rt_bulk_ensure_scratch allocates cleanly after bit-5 OOM cleared");

    /* 9. rt_cgp_scan_graph OOM (bit 7 nodes OOM + bit 8 param_scratch OOM) -> leak-free cleanup & recovery. */
    {
        RtCgPatch cg;
        memset(&cg, 0, sizeof(cg));
        cg.api.get_nodes = st_w32b_cgp_get_nodes;
        cg.api.node_type = st_w32b_cgp_node_type;
        atomic_store(&g_rt_scratch_oom_mask, 1u << 7);
        st_check(!rt_cgp_scan_graph(&cg, (CUgraph)(uintptr_t)0x2000),
                 "w32b oom: rt_cgp_scan_graph returns false and frees param_scratch on bit-7 nodes OOM");
        atomic_store(&g_rt_scratch_oom_mask, 1u << 8);
        st_check(!rt_cgp_scan_graph(&cg, (CUgraph)(uintptr_t)0x2000),
                 "w32b oom: rt_cgp_scan_graph returns false and frees nodes on bit-8 param_scratch OOM");
        atomic_store(&g_rt_scratch_oom_mask, 0u);
        st_check(rt_cgp_scan_graph(&cg, (CUgraph)(uintptr_t)0x2000),
                 "w32b oom: rt_cgp_scan_graph succeeds once bits 7 & 8 OOM are cleared");
    }

    snprintf(cmd, sizeof(cmd), "V1 4 PLAN_FREE %llu", pid);
    (void)alien_ml_ffi_rpc(st, cmd, strlen(cmd), resp, sizeof(resp) - 1, &rn);
    (void)alien_ml_ffi_free(st, in_h);
    (void)alien_ml_ffi_free(st, reuse_h);
    st_check(alien_ml_ffi_destroy(st) == RT_FFI_OK, "w32b oom: destroy cpu session cleanly");

    const char *cuda = getenv("ALIEN_ML_FFI_SELFTEST_CUDA");
    if (cuda && strcmp(cuda, "1") == 0) {
        const char *prev_pcg = getenv("ALIEN_ML_PLAN_CGRAPH");
        char prev_pcg_buf[64] = {0};
        bool had_pcg = prev_pcg != NULL;
        if (had_pcg) snprintf(prev_pcg_buf, sizeof(prev_pcg_buf), "%s", prev_pcg);
        setenv("ALIEN_ML_PLAN_CGRAPH", "1", 1);
        RtFfiState *cst = alien_ml_ffi_gpu_create("cuda", 0, 1);
        st_check(cst != NULL, "w32b oom cuda: create cuda session");
        if (cst) {
            RtState *crst = st_w32b_raw_state(cst);
            unsigned long long cpid = 0;
            uint64_t cin_h = 0;
            st_check(alien_ml_ffi_rpc(cst, plan_cmd, strlen(plan_cmd), resp, sizeof(resp) - 1, &rn) == RT_FFI_OK &&
                         (resp[rn] = '\0', sscanf(resp, "OK 1 %llu", &cpid) == 1 && cpid > 0) &&
                         alien_ml_ffi_upload_f32(cst, in, 16, &cin_h) == RT_FFI_OK,
                     "w32b oom cuda: compile plan & upload input");
            /* Inject OOM on plan_capture_scratch: PLAN_RUN must fall back to eager cleanly! */
            atomic_store(&g_rt_scratch_oom_mask, 1u << 1);
            snprintf(cmd, sizeof(cmd), "V1 5 PLAN_RUN %llu 1 %" PRIu64 " 0", cpid, cin_h);
            unsigned long long coh = 0;
            int64_t cgot = 0;
            memset(out, 0, sizeof(out));
            st_check(alien_ml_ffi_rpc(cst, cmd, strlen(cmd), resp, sizeof(resp) - 1, &rn) == RT_FFI_OK &&
                         (resp[rn] = '\0', sscanf(resp, "OK 5 %llu", &coh) == 1 && coh > 0) &&
                         crst->plan_capture_scratch == NULL &&
                         alien_ml_ffi_download_f32(cst, (uint64_t)coh, out, 16, &cgot) == RT_FFI_OK &&
                         cgot == 16 && out[0] == (in[0] + 4.0f) * 4.0f && out[15] == (in[15] + 4.0f) * 4.0f,
                     "w32b oom cuda: plan_capture_scratch OOM falls back to eager execution bit-exactly");
            if (coh > 0) (void)alien_ml_ffi_free(cst, (uint64_t)coh);
            /* Clear OOM: next PLAN_RUN captures CUDA Graph and allocates crst->plan_capture_scratch. */
            atomic_store(&g_rt_scratch_oom_mask, 0u);
            coh = 0;
            memset(out, 0, sizeof(out));
            st_check(alien_ml_ffi_rpc(cst, cmd, strlen(cmd), resp, sizeof(resp) - 1, &rn) == RT_FFI_OK &&
                         (resp[rn] = '\0', sscanf(resp, "OK 5 %llu", &coh) == 1 && coh > 0) &&
                         crst->plan_capture_scratch != NULL &&
                         alien_ml_ffi_download_f32(cst, (uint64_t)coh, out, 16, &cgot) == RT_FFI_OK &&
                         cgot == 16 && out[0] == (in[0] + 4.0f) * 4.0f && out[15] == (in[15] + 4.0f) * 4.0f,
                     "w32b oom cuda: capture recovers and allocates per-session plan_capture_scratch");
            if (coh > 0) (void)alien_ml_ffi_free(cst, (uint64_t)coh);
            snprintf(cmd, sizeof(cmd), "V1 6 PLAN_FREE %llu", cpid);
            (void)alien_ml_ffi_rpc(cst, cmd, strlen(cmd), resp, sizeof(resp) - 1, &rn);
            if (cin_h) (void)alien_ml_ffi_free(cst, cin_h);
            st_check(alien_ml_ffi_destroy(cst) == RT_FFI_OK, "w32b oom cuda: destroy frees plan_capture_scratch");
        }
        if (had_pcg) setenv("ALIEN_ML_PLAN_CGRAPH", prev_pcg_buf, 1);
        else unsetenv("ALIEN_ML_PLAN_CGRAPH");
    }
    atomic_store(&g_rt_scratch_oom_mask, 0u);
}

/* Worker for small-stack pthread regression test: exercises DIST_ALLREDUCE_MULTI,
 * DIST_ALL_TO_ALL_V, and DIST_ALLTOALLV_QUANT on tight 36 KiB / 40 KiB stacks without SIGSEGV. */
typedef struct {
    RtFfiState *st;
    bool ok;
} StW32bSmallStackArg;

static void *st_w32b_small_stack_worker(void *arg) {
    StW32bSmallStackArg *a = (StW32bSmallStackArg *)arg;
    char resp[512];
    uint64_t rn = 0;
    const char *c1 = "V1 1 DIST_ALLREDUCE_MULTI 0 0 sum 1 1";
    const char *c2 = "V1 2 DIST_ALL_TO_ALL_V 0 0 1 1 1 1";
    const char *c3 = "V1 3 DIST_ALLTOALLV_QUANT 0 0 1 f32 1 1 1 1";
    bool ok = true;
    ok = ok && alien_ml_ffi_rpc(a->st, c1, strlen(c1), resp, sizeof(resp) - 1, &rn) == RT_FFI_OK &&
         (resp[rn] = '\0', strstr(resp, "ERR_INVALID_ARG") != NULL);
    ok = ok && alien_ml_ffi_rpc(a->st, c2, strlen(c2), resp, sizeof(resp) - 1, &rn) == RT_FFI_OK &&
         (resp[rn] = '\0', strstr(resp, "ERR_INVALID_ARG") != NULL);
    ok = ok && alien_ml_ffi_rpc(a->st, c3, strlen(c3), resp, sizeof(resp) - 1, &rn) == RT_FFI_OK &&
         (resp[rn] = '\0', strstr(resp, "ERR_INVALID_ARG") != NULL);
    a->ok = ok;
    return NULL;
}

static bool st_w32b_run_small_stack_probe(size_t requested_stack_sz) {
    size_t stack_sz = requested_stack_sz;
#if defined(__SANITIZE_ADDRESS__) || defined(__SANITIZE_THREAD__)
    /* Sanitizer instrumentation inflates compiler frames; keep stack tight but sanitizer-safe. */
    if (stack_sz < 131072u) stack_sz = 131072u;
#elif defined(__has_feature)
#if __has_feature(address_sanitizer) || __has_feature(thread_sanitizer)
    if (stack_sz < 131072u) stack_sz = 131072u;
#endif
#endif
#ifdef PTHREAD_STACK_MIN
    if ((size_t)PTHREAD_STACK_MIN > stack_sz) stack_sz = (size_t)PTHREAD_STACK_MIN;
#endif
    fflush(stdout);
    fflush(stderr);
    pid_t pid = fork();
    if (pid < 0) return false;
    if (pid == 0) {
        RtFfiState *cst = alien_ml_ffi_gpu_create("cpu", -1, 1);
        if (!cst) _exit(2);
        pthread_attr_t attr;
        if (pthread_attr_init(&attr) != 0) _exit(3);
        if (pthread_attr_setstacksize(&attr, stack_sz) != 0) {
            pthread_attr_destroy(&attr);
            _exit(4);
        }
        StW32bSmallStackArg a = {.st = cst, .ok = false};
        pthread_t th;
        bool created = (pthread_create(&th, &attr, st_w32b_small_stack_worker, &a) == 0);
        pthread_attr_destroy(&attr);
        if (created) pthread_join(th, NULL);
        bool ok = created && a.ok && alien_ml_ffi_destroy(cst) == RT_FFI_OK;
        _exit(ok ? 0 : 1);
    }
    int wstatus = 0;
    while (waitpid(pid, &wstatus, 0) < 0) {
        if (errno != EINTR) return false;
    }
    return WIFEXITED(wstatus) && WEXITSTATUS(wstatus) == 0;
}

/* Regression test: distributed dispatchers must keep large handle/token arrays in
 * st->disp_scratch and handle_line / rt_try_ext_dispatch must keep small frames so 36 KiB and
 * 40 KiB pthread stacks return ERR_INVALID_ARG cleanly (isolated via fork so any stack overflow
 * reports FAIL cleanly instead of crashing the harness), and bit-4 OOM returns ERR_OOM. */
static void st_w32b_small_stack_dist_dispatch(void) {
    st_check(st_w32b_run_small_stack_probe(36864u),
             "w32b small-stack: 36 KiB pthread stack DIST_ALLREDUCE_MULTI / DIST_ALL_TO_ALL_V / DIST_ALLTOALLV_QUANT return ERR_INVALID_ARG cleanly");
    st_check(st_w32b_run_small_stack_probe(40960u),
             "w32b small-stack: 40 KiB pthread stack DIST_ALLREDUCE_MULTI / DIST_ALL_TO_ALL_V / DIST_ALLTOALLV_QUANT return ERR_INVALID_ARG cleanly");

    /* Verify clean ERR_OOM in-process when disp_scratch allocation fails (tracks leaks cleanly). */
    RtFfiState *st = alien_ml_ffi_gpu_create("cpu", -1, 1);
    st_check(st != NULL, "w32b small-stack: create cpu session for OOM check");
    if (!st) return;
    RtState *rst = st_w32b_raw_state(st);
    ffi_lock();
    free(rst->disp_scratch);
    rst->disp_scratch = NULL;
    ffi_unlock();
    atomic_store(&g_rt_scratch_oom_mask, 1u << 4);
    char resp[512];
    uint64_t rn = 0;
    const char *c1 = "V1 4 DIST_ALLREDUCE_MULTI 0 0 sum 1 1";
    const char *c2 = "V1 5 DIST_ALL_TO_ALL_V 0 0 1 1 1 1";
    const char *c3 = "V1 6 DIST_ALLTOALLV_QUANT 0 0 1 f32 1 1 1 1";
    st_check(alien_ml_ffi_rpc(st, c1, strlen(c1), resp, sizeof(resp) - 1, &rn) == RT_FFI_OK &&
                 (resp[rn] = '\0', strstr(resp, "ERR_OOM") != NULL) &&
                 alien_ml_ffi_rpc(st, c2, strlen(c2), resp, sizeof(resp) - 1, &rn) == RT_FFI_OK &&
                 (resp[rn] = '\0', strstr(resp, "ERR_OOM") != NULL) &&
                 alien_ml_ffi_rpc(st, c3, strlen(c3), resp, sizeof(resp) - 1, &rn) == RT_FFI_OK &&
                 (resp[rn] = '\0', strstr(resp, "ERR_OOM") != NULL) &&
                 rst->disp_scratch == NULL,
             "w32b small-stack: distributed dispatchers return ERR_OOM on disp_scratch bit-4 OOM");
    atomic_store(&g_rt_scratch_oom_mask, 0u);
    st_check(alien_ml_ffi_destroy(st) == RT_FFI_OK, "w32b small-stack: destroy cpu session cleanly");
}

/* Mock cuLaunchKernel state for white-box Valgrind-checked batch-copy tail-zeroing test. */
static int g_st_bcopy_launches = 0;
static uint32_t g_st_bcopy_seen_m[4];
static bool g_st_bcopy_tail_zero_ok = true;
static uint64_t g_st_bcopy_defined_acc = 0;

static CUresult st_w32b_mock_bcopy_launch(CUfunction fn, unsigned int gx, unsigned int gy, unsigned int gz,
                                          unsigned int bx, unsigned int by, unsigned int bz,
                                          unsigned int smem, CUstream stream, void **params, void **extra) {
    (void)fn; (void)gx; (void)gy; (void)gz; (void)bx; (void)by; (void)bz; (void)smem; (void)stream; (void)extra;
    if (!params || !params[0] || !params[1]) {
        g_st_bcopy_tail_zero_ok = false;
        return CUDA_ERROR_UNKNOWN;
    }
    const RtCudaCopy *tab = (const RtCudaCopy *)params[0];
    uint32_t m = *(const uint32_t *)params[1];
    if (g_st_bcopy_launches < 4) g_st_bcopy_seen_m[g_st_bcopy_launches] = m;
    g_st_bcopy_launches++;
    /* Touch and branch on EVERY byte of the 3,072 B by-value parameter struct so Valgrind flags
     * any uninitialized stack byte immediately. */
    const uint8_t *raw = (const uint8_t *)tab;
    size_t total_bytes = (size_t)RT_CUDA_BCOPY_MAX * sizeof(RtCudaCopy);
    uint64_t acc = 0;
    for (size_t i = 0; i < total_bytes; ++i) {
        if (raw[i] != 0u) acc += (uint64_t)raw[i];
    }
    g_st_bcopy_defined_acc += acc;
    if (m > RT_CUDA_BCOPY_MAX) {
        g_st_bcopy_tail_zero_ok = false;
        return CUDA_ERROR_UNKNOWN;
    }
    if (m < RT_CUDA_BCOPY_MAX) {
        size_t active_bytes = (size_t)m * sizeof(RtCudaCopy);
        for (size_t i = active_bytes; i < total_bytes; ++i) {
            if (raw[i] != 0u) {
                g_st_bcopy_tail_zero_ok = false;
                break;
            }
        }
    }
    return CUDA_SUCCESS;
}

/* Helper to dirty a 4 KiB stack frame before invoking rt_cuda_copy_many on a partial batch. */
#if defined(__GNUC__) || defined(__clang__)
__attribute__((noinline))
#endif
static uint8_t st_w32b_dirty_stack(uint8_t fill) {
    volatile uint8_t buf[4096];
    for (size_t i = 0; i < sizeof(buf); ++i) buf[i] = (uint8_t)(fill ^ (uint8_t)i);
    return buf[sizeof(buf) - 1];
}

/* Regression test: partial batch-copy launches (both standalone after a dirty stack and
 * trailing after a full RT_CUDA_BCOPY_MAX batch) must pass 0 uninitialized/stale bytes in all
 * 3,072 B of the by-value parameter struct, and batch-copy state is strictly per-session. */
static void st_w32b_bcopy_tail_zeroed(void) {
    RtState *mst = (RtState *)calloc(1, sizeof(RtState));
    RtState *mst2 = (RtState *)calloc(1, sizeof(RtState));
    st_check(mst != NULL && mst2 != NULL, "w32b bcopy: alloc mock RtStates");
    if (!mst || !mst2) { free(mst); free(mst2); return; }
    mst->cu.plan_recsys_mod = (CUmodule)(uintptr_t)0x1234;
    mst->cu.cuLaunchKernel = st_w32b_mock_bcopy_launch;
    mst->cu.fn_pr_bcopy = (CUfunction)(uintptr_t)0x5678;
    mst->cu.bcopy_probe_state = 1;
    mst2->cu.plan_recsys_mod = (CUmodule)(uintptr_t)0x9ABC;
    mst2->cu.fn_pr_bcopy = (CUfunction)(uintptr_t)0xDEF0;
    mst2->cu.bcopy_probe_state = -1;

    /* Case A: standalone 2-entry partial batch right after dirtying the stack. */
    RtCudaCopy copies[RT_CUDA_BCOPY_MAX + 2];
    for (int i = 0; i < RT_CUDA_BCOPY_MAX + 2; ++i) {
        copies[i].dst = (CUdeviceptr)(0x100000u + (uint64_t)i * 64u);
        copies[i].src = (CUdeviceptr)(0x200000u + (uint64_t)i * 64u);
        copies[i].nbytes = 64u;
    }
    (void)st_w32b_dirty_stack(0xA5u);
    g_st_bcopy_launches = 0;
    g_st_bcopy_tail_zero_ok = true;
    g_st_bcopy_defined_acc = 0;
    memset(g_st_bcopy_seen_m, 0, sizeof(g_st_bcopy_seen_m));
    uint64_t batches = 0;
    bool ok_a = rt_cuda_copy_many(mst, copies, 2, true, &batches);
    st_check(ok_a && batches == 1 && g_st_bcopy_launches == 1 && g_st_bcopy_seen_m[0] == 2 &&
                 g_st_bcopy_tail_zero_ok && g_st_bcopy_defined_acc > 0,
             "w32b bcopy: standalone 2-entry partial batch zeroes all 3,024 tail bytes (0 uninit under Valgrind)");

    /* Case B: full 128-entry batch immediately followed by a 2-entry partial tail batch. */
    g_st_bcopy_launches = 0;
    g_st_bcopy_tail_zero_ok = true;
    g_st_bcopy_defined_acc = 0;
    memset(g_st_bcopy_seen_m, 0, sizeof(g_st_bcopy_seen_m));
    batches = 0;
    bool ok_b = rt_cuda_copy_many(mst, copies, RT_CUDA_BCOPY_MAX + 2, true, &batches);
    st_check(ok_b && batches == 2 && g_st_bcopy_launches == 2 &&
                 g_st_bcopy_seen_m[0] == RT_CUDA_BCOPY_MAX && g_st_bcopy_seen_m[1] == 2 &&
                 g_st_bcopy_tail_zero_ok && g_st_bcopy_defined_acc > 0 &&
                 mst->cu.bcopy_probe_state == 1 && mst2->cu.bcopy_probe_state == -1,
             "w32b bcopy: full 128-entry batch + 2-entry tail zeroes all 3,024 tail bytes and isolates per-session probe cache");

    free(mst2);
    free(mst);
}

typedef struct {
    int tid;
    int errs;
} StAckptMtArg;

static void *st_ackpt_mt_worker(void *varg) {
    StAckptMtArg *a = (StAckptMtArg *)varg;
    for (int it = 0; it < 3; ++it) {
        RtFfiState *st = alien_ml_ffi_gpu_create("cpu", 0, 1);
        if (!st) { a->errs++; return NULL; }
        float vals[16];
        for (int i = 0; i < 16; ++i) vals[i] = (float)(a->tid * 100 + it * 10 + i);
        uint64_t h = 0;
        if (alien_ml_ffi_upload_f32(st, vals, 16, &h) != RT_FFI_OK) {
            a->errs++;
            (void)alien_ml_ffi_destroy(st);
            return NULL;
        }
        char out[512], cmd[256];
        uint64_t n = 0;
        unsigned long long jid = 0;
        int lid = -1;
        bool ok = st_rpc(st, "V1 1 CKPT_ASYNC_INIT 4096", out, sizeof(out), &n) == RT_FFI_OK &&
                  strncmp(out, "OK 1 4096 ", 10) == 0;
        snprintf(cmd, sizeof(cmd), "V1 2 CKPT_ASYNC_BEGIN mt_%d_%d.ackpt %d 0 1 0 0", a->tid, it, it + 1);
        ok = ok && st_rpc(st, cmd, out, sizeof(out), &n) == RT_FFI_OK && sscanf(out, "OK 2 %llu", &jid) == 1;
        snprintf(cmd, sizeof(cmd), "V1 3 CKPT_ASYNC_ADD %llu w %llu", jid, (unsigned long long)h);
        ok = ok && st_rpc(st, cmd, out, sizeof(out), &n) == RT_FFI_OK && strncmp(out, "OK 3", 4) == 0;
        snprintf(cmd, sizeof(cmd), "V1 4 CKPT_ASYNC_COMMIT %llu", jid);
        ok = ok && st_rpc(st, cmd, out, sizeof(out), &n) == RT_FFI_OK && strncmp(out, "OK 4", 4) == 0;
        snprintf(cmd, sizeof(cmd), "V1 5 CKPT_ASYNC_WAIT %llu", jid);
        ok = ok && st_rpc(st, cmd, out, sizeof(out), &n) == RT_FFI_OK && strncmp(out, "OK 5", 4) == 0;
        snprintf(cmd, sizeof(cmd), "V1 6 CKPT_LOAD_OPEN mt_%d_%d.ackpt", a->tid, it);
        ok = ok && st_rpc(st, cmd, out, sizeof(out), &n) == RT_FFI_OK && sscanf(out, "OK 6 %d", &lid) == 1 && lid >= 0;
        snprintf(cmd, sizeof(cmd), "V1 7 CKPT_LOAD_VERIFY %d", lid);
        ok = ok && st_rpc(st, cmd, out, sizeof(out), &n) == RT_FFI_OK && strstr(out, "verified") != NULL;
        snprintf(cmd, sizeof(cmd), "V1 8 CKPT_LOAD_CLOSE %d", lid);
        ok = ok && st_rpc(st, cmd, out, sizeof(out), &n) == RT_FFI_OK && strncmp(out, "OK 8", 4) == 0;
        if (!ok) a->errs++;
        if (alien_ml_ffi_destroy(st) != RT_FFI_OK) a->errs++;
    }
    return NULL;
}

typedef struct {
    pthread_mutex_t *mu;
    _Atomic bool locked;
    _Atomic bool release;
} StHoldMutexArg;

static void *st_hold_mutex_worker(void *varg) {
    StHoldMutexArg *a = (StHoldMutexArg *)varg;
    pthread_mutex_lock(a->mu);
    atomic_store_explicit(&a->locked, true, memory_order_release);
    while (!atomic_load_explicit(&a->release, memory_order_acquire)) {
        struct timespec sl = { 0, 1000000L }; /* 1 ms */
        nanosleep(&sl, NULL);
    }
    pthread_mutex_unlock(a->mu);
    return NULL;
}

typedef struct {
    RtAsyncCkptState *ackpt;
    bool cleared;
} StAckptIdleReleaseArg;

static void *st_ackpt_idle_release_worker(void *varg) {
    StAckptIdleReleaseArg *a = (StAckptIdleReleaseArg *)varg;
    struct timespec sl = { 0, 15000000L }; /* 15 ms */
    nanosleep(&sl, NULL);
    pthread_mutex_lock(&a->ackpt->mu);
    a->ackpt->writer_busy = false;
    a->cleared = true;
    pthread_cond_broadcast(&a->ackpt->cv_done);
    pthread_mutex_unlock(&a->ackpt->mu);
    return NULL;
}

static int g_st_ab_wgmma_freed = 0;
static void st_hsoc_ab_wgmma_free_cb(void *vp_st, void *vp_ctx) {
    (void)vp_st;
    g_st_ab_wgmma_freed++;
    free(vp_ctx);
}
static void st_hsoc_attach_wgmma(RtState *rf) {
    rf->cu.sm90a_wgmma = calloc(1, 64);
    rf->cu.hsoc_rms_state = 1;
}

static void st_multi_session_ext_ownership_cpu(void) {
    /* 0. Fork-safety pins BEFORE spawning threads: verify rt_async_ckpt_fork_check_busy
     *    (both writer_busy and locked-mutex trylock arms) and fork-child host cleanup
     *    (rt_async_ckpt_fork_drop + rt_session_ext_states_free_host, LSan-checked in child). */
    RtFfiState *sf = alien_ml_ffi_gpu_create("cpu", 0, 1);
    st_check(sf != NULL, "ext-own cpu fork: create sf");
    if (sf) {
        char out[512];
        uint64_t n = 0;
        bool prep_ok = st_rpc(sf, "V1 1 CKPT_ASYNC_INIT 4096", out, sizeof(out), &n) == RT_FFI_OK &&
                       strncmp(out, "OK 1 4096 ", 10) == 0;
        ffi_lock();
        RtState *rf = st_w31d_find_rt(sf);
        RtAsyncCkptState *af = rf ? (RtAsyncCkptState *)rf->ackpt_state : NULL;
        RtMigState *mgf = rf ? rt_mig_state(rf, true) : NULL;
        prep_ok = prep_ok && rf != NULL && af != NULL && af->mu_init && mgf != NULL;
        if (prep_ok) af->writer_busy = true;
        ffi_unlock();

        /* 0a. Busy writer arm: fork child must mark FFI_FORK_UNUSABLE and refuse create. */
        bool busy_fork_ok = false;
        if (prep_ok) {
            fflush(stdout); fflush(stderr);
            pid_t pid = fork();
            if (pid == 0) {
                alarm(10);
                RtFfiState *c = alien_ml_ffi_gpu_create("cpu", 0, 1);
                _exit((c == NULL && strstr(alien_ml_ffi_last_error(), "forked") != NULL) ? 0 : 1);
            }
            if (pid > 0) {
                int w = st_wait_child(pid);
                busy_fork_ok = WIFEXITED(w) && WEXITSTATUS(w) == 0;
            }
            ffi_lock();
            af->writer_busy = false;
            ffi_unlock();
        }
        st_check(busy_fork_ok, "ext-own cpu fork: writer_busy triggers FFI_FORK_UNUSABLE");

        /* 0b. Idle fork child drops inherited ackpt_state, ext states, and sm90a_wgmma without leaking (exit(0) runs LSan). */
        bool drop_fork_ok = false;
        if (prep_ok) {
            ffi_lock();
            st_hsoc_attach_wgmma(rf);
            ffi_unlock();
            fflush(stdout); fflush(stderr);
            pid_t pid = fork();
            if (pid == 0) {
                alarm(10);
                RtFfiState *c = alien_ml_ffi_gpu_create("cpu", 0, 1);
                int rc = (c != NULL && alien_ml_ffi_destroy(c) == RT_FFI_OK) ? 0 : 1;
                exit(rc);
            }
            ffi_lock();
            free(rf->cu.sm90a_wgmma);
            rf->cu.sm90a_wgmma = NULL;
            rf->cu.hsoc_rms_state = 0;
            ffi_unlock();
            if (pid > 0) {
                int w = st_wait_child(pid);
                drop_fork_ok = WIFEXITED(w) && WEXITSTATUS(w) == 0;
            }
        }
        st_check(drop_fork_ok, "ext-own cpu fork: idle child drops inherited ackpt, ext & sm90a_wgmma states with 0 leaks");

        /* 0b2. Abandoned CUDA shutdown (!loaded) must still free sm90a_wgmma & clear hsoc_rms_* with 0 leaks. */
        {
            RtState *ab_st = (RtState *)calloc(1, sizeof(*ab_st));
            bool ab_ok = (ab_st != NULL);
            if (ab_st) {
                ab_st->is_cuda = true;
                ab_st->cu.loaded = false;
                ab_st->cu.hsoc_rms_mod = (CUmodule)(uintptr_t)0x9001u;
                ab_st->cu.hsoc_rms_d8192 = (CUfunction)(uintptr_t)0x9002u;
                ab_st->cu.hsoc_rms_gen = (CUfunction)(uintptr_t)0x9003u;
                ab_st->cu.hsoc_rms_state = 1;
                RtSm90WgmmaState *ab_ws = (RtSm90WgmmaState *)calloc(1, sizeof(*ab_ws));
                if (!ab_ws) ab_ok = false;
                ab_st->cu.sm90a_wgmma = ab_ws;
                ab_st->cu.sm90a_wgmma_free = st_hsoc_ab_wgmma_free_cb;
                ab_st->cu.sm90a_tried = true;
                g_st_ab_wgmma_freed = 0;
                ab_st->cu.dl_handle = dlopen(NULL, RTLD_LAZY);
                rt_cuda_shutdown(ab_st);
                ab_ok = ab_ok && g_st_ab_wgmma_freed == 1 &&
                        ab_st->cu.sm90a_wgmma == NULL && ab_st->cu.sm90a_wgmma_free == NULL &&
                        !ab_st->cu.sm90a_tried && ab_st->cu.hsoc_rms_mod == NULL &&
                        ab_st->cu.hsoc_rms_d8192 == NULL && ab_st->cu.hsoc_rms_gen == NULL &&
                        ab_st->cu.hsoc_rms_state == 0;
                free(ab_st);
            }
            st_check(ab_ok, "ext-own cpu: abandoned rt_cuda_shutdown frees sm90a_wgmma and clears hsoc_rms state");
        }

        /* 0c. Locked-mutex trylock arm: another thread holds A->mu across fork() (matching the writer thread);
         *     fork child must reset A->mu and mark FFI_FORK_UNUSABLE without inverting g_ffi_mu -> A->mu. */
        bool lock_fork_ok = false;
        if (prep_ok) {
            StHoldMutexArg hm = { &af->mu, false, false };
            pthread_t hth;
            if (pthread_create(&hth, NULL, st_hold_mutex_worker, &hm) == 0) {
                while (!atomic_load_explicit(&hm.locked, memory_order_acquire)) {
                    struct timespec sl = { 0, 1000000L };
                    nanosleep(&sl, NULL);
                }
                fflush(stdout); fflush(stderr);
                pid_t pid = fork();
                if (pid == 0) {
                    alarm(10);
                    RtFfiState *c = alien_ml_ffi_gpu_create("cpu", 0, 1);
                    _exit((c == NULL && strstr(alien_ml_ffi_last_error(), "forked") != NULL) ? 0 : 1);
                }
                atomic_store_explicit(&hm.release, true, memory_order_release);
                pthread_join(hth, NULL);
                if (pid > 0) {
                    int w = st_wait_child(pid);
                    lock_fork_ok = WIFEXITED(w) && WEXITSTATUS(w) == 0;
                }
            }
        }
        st_check(lock_fork_ok, "ext-own cpu fork: locked ackpt mutex resets & triggers FFI_FORK_UNUSABLE");
        st_check(alien_ml_ffi_destroy(sf) == RT_FFI_OK, "ext-own cpu fork: destroy sf cleanly");
    }

    /* Direct host-free helper check over all 13 lazy extension state slots. */
    {
        RtState *tmp_st = (RtState *)calloc(1, sizeof(*tmp_st));
        bool cleared = (tmp_st != NULL);
        if (tmp_st) {
            void **slots[13] = {
                &tmp_st->scale8_state, &tmp_st->q3ep_state, &tmp_st->q3vl_state, &tmp_st->ds_state,
                &tmp_st->km_state, &tmp_st->l4_state, &tmp_st->mx_state, &tmp_st->mw_state,
                &tmp_st->wh_state, &tmp_st->tts_state, &tmp_st->omni_state, &tmp_st->ot_state,
                &tmp_st->mig_state
            };
            for (int i = 0; i < 13; ++i) {
                *slots[i] = calloc(1, 16);
                if (!*slots[i]) cleared = false;
            }
            rt_session_ext_states_free_host(tmp_st);
            for (int i = 0; i < 13; ++i) {
                if (*slots[i] != NULL) cleared = false;
            }
            free(tmp_st);
        }
        st_check(cleared, "ext-own cpu: rt_session_ext_states_free_host clears all 13 ext slots");
    }

    /* 1. Interleaved CPU multi-session CKPT_ASYNC isolation + process-wide tmp-tag monotonicity:
     *    destroying S2 while S1 is mid-staging must preserve S1's pinned buffer, staging state,
     *    and readers without leaking, while g_ackpt_tmp_seq advances across sessions. */
    RtFfiState *s1 = alien_ml_ffi_gpu_create("cpu", 0, 1);
    RtFfiState *s2 = alien_ml_ffi_gpu_create("cpu", 0, 1);
    st_check(s1 != NULL && s2 != NULL, "ext-own cpu: create s1 and s2");
    if (s1 && s2) {
        float v1[8] = {1, 2, 3, 4, 5, 6, 7, 8};
        float v2[8] = {9, 10, 11, 12, 13, 14, 15, 16};
        uint64_t h1 = 0, h2 = 0;
        char out[512], cmd[256];
        uint64_t n = 0;
        unsigned long long j1 = 0, j2 = 0;
        int lid1 = -1, lid2 = -1;
        unsigned long long seq0 = atomic_load_explicit(&g_ackpt_tmp_seq, memory_order_relaxed);
        bool ok = alien_ml_ffi_upload_f32(s1, v1, 8, &h1) == RT_FFI_OK &&
                  alien_ml_ffi_upload_f32(s2, v2, 8, &h2) == RT_FFI_OK;
        ok = ok && st_rpc(s1, "V1 1 CKPT_ASYNC_INIT 4096", out, sizeof(out), &n) == RT_FFI_OK &&
             strncmp(out, "OK 1 4096 ", 10) == 0;
        ok = ok && st_rpc(s1, "V1 2 CKPT_ASYNC_BEGIN s1_iso.ackpt 1 0 1 0 0", out, sizeof(out), &n) == RT_FFI_OK &&
             sscanf(out, "OK 2 %llu", &j1) == 1;
        snprintf(cmd, sizeof(cmd), "V1 3 CKPT_ASYNC_ADD %llu w %llu", j1, (unsigned long long)h1);
        ok = ok && st_rpc(s1, cmd, out, sizeof(out), &n) == RT_FFI_OK && strncmp(out, "OK 3", 4) == 0;
        /* S2 runs its own full async checkpoint cycle + reader while S1 is mid-staging, then destroys. */
        ok = ok && st_rpc(s2, "V1 1 CKPT_ASYNC_INIT 8192", out, sizeof(out), &n) == RT_FFI_OK &&
             strncmp(out, "OK 1 8192 ", 10) == 0;
        ok = ok && st_rpc(s2, "V1 2 CKPT_ASYNC_BEGIN s2_iso.ackpt 2 0 1 0 0", out, sizeof(out), &n) == RT_FFI_OK &&
             sscanf(out, "OK 2 %llu", &j2) == 1;
        snprintf(cmd, sizeof(cmd), "V1 3 CKPT_ASYNC_ADD %llu w %llu", j2, (unsigned long long)h2);
        ok = ok && st_rpc(s2, cmd, out, sizeof(out), &n) == RT_FFI_OK && strncmp(out, "OK 3", 4) == 0;
        snprintf(cmd, sizeof(cmd), "V1 4 CKPT_ASYNC_COMMIT %llu", j2);
        ok = ok && st_rpc(s2, cmd, out, sizeof(out), &n) == RT_FFI_OK && strncmp(out, "OK 4", 4) == 0;
        snprintf(cmd, sizeof(cmd), "V1 5 CKPT_ASYNC_WAIT %llu", j2);
        ok = ok && st_rpc(s2, cmd, out, sizeof(out), &n) == RT_FFI_OK && strncmp(out, "OK 5", 4) == 0;
        unsigned long long seq1 = atomic_load_explicit(&g_ackpt_tmp_seq, memory_order_relaxed);
        ok = ok && (seq1 == seq0 + 1ULL);
        ok = ok && st_rpc(s2, "V1 6 CKPT_LOAD_OPEN s2_iso.ackpt", out, sizeof(out), &n) == RT_FFI_OK &&
             sscanf(out, "OK 6 %d", &lid2) == 1 && lid2 >= 0;
        ok = ok && alien_ml_ffi_destroy(s2) == RT_FFI_OK;
        s2 = NULL;
        /* S1 must still hold pinned_cap==4096 and complete its mid-flight staging job cleanly. */
        ok = ok && st_rpc(s1, "V1 10 CKPT_ASYNC_STAT", out, sizeof(out), &n) == RT_FFI_OK &&
             strncmp(out, "OK 10 4096 ", 11) == 0;
        snprintf(cmd, sizeof(cmd), "V1 11 CKPT_ASYNC_COMMIT %llu", j1);
        ok = ok && st_rpc(s1, cmd, out, sizeof(out), &n) == RT_FFI_OK && strncmp(out, "OK 11", 5) == 0;
        snprintf(cmd, sizeof(cmd), "V1 12 CKPT_ASYNC_WAIT %llu", j1);
        ok = ok && st_rpc(s1, cmd, out, sizeof(out), &n) == RT_FFI_OK && strncmp(out, "OK 12", 5) == 0;
        unsigned long long seq2 = atomic_load_explicit(&g_ackpt_tmp_seq, memory_order_relaxed);
        ok = ok && (seq2 == seq0 + 2ULL);
        /* Also verify the synchronous commit path (sync_mode=1) advances g_ackpt_tmp_seq. */
        unsigned long long j3 = 0;
        ok = ok && st_rpc(s1, "V1 16 CKPT_ASYNC_BEGIN s1_sync.ackpt 3 0 1 1 0", out, sizeof(out), &n) == RT_FFI_OK &&
             sscanf(out, "OK 16 %llu", &j3) == 1;
        snprintf(cmd, sizeof(cmd), "V1 17 CKPT_ASYNC_ADD %llu w %llu", j3, (unsigned long long)h1);
        ok = ok && st_rpc(s1, cmd, out, sizeof(out), &n) == RT_FFI_OK && strncmp(out, "OK 17", 5) == 0;
        snprintf(cmd, sizeof(cmd), "V1 18 CKPT_ASYNC_COMMIT %llu", j3);
        ok = ok && st_rpc(s1, cmd, out, sizeof(out), &n) == RT_FFI_OK && strncmp(out, "OK 18", 5) == 0;
        unsigned long long seq3 = atomic_load_explicit(&g_ackpt_tmp_seq, memory_order_relaxed);
        ok = ok && (seq3 == seq0 + 3ULL);
        ok = ok && st_rpc(s1, "V1 13 CKPT_LOAD_OPEN s1_iso.ackpt", out, sizeof(out), &n) == RT_FFI_OK &&
             sscanf(out, "OK 13 %d", &lid1) == 1 && lid1 >= 0;
        snprintf(cmd, sizeof(cmd), "V1 14 CKPT_LOAD_VERIFY %d", lid1);
        ok = ok && st_rpc(s1, cmd, out, sizeof(out), &n) == RT_FFI_OK && strstr(out, "verified") != NULL;
        snprintf(cmd, sizeof(cmd), "V1 15 CKPT_LOAD_CLOSE %d", lid1);
        ok = ok && st_rpc(s1, cmd, out, sizeof(out), &n) == RT_FFI_OK && strncmp(out, "OK 15", 5) == 0;
        st_check(ok, "ext-own cpu: S2 CKPT_ASYNC cycle + destroy leaves S1 intact & g_ackpt_tmp_seq monotonic");
    }
    if (s2) (void)alien_ml_ffi_destroy(s2);
    if (s1) (void)alien_ml_ffi_destroy(s1);

    /* 2. Wait-for-idle-writer before pinned realloc (rt_ackpt_alloc_pinned must block until writer_busy clears). */
    RtFfiState *sw = alien_ml_ffi_gpu_create("cpu", 0, 1);
    st_check(sw != NULL, "ext-own cpu: create sw for pinned realloc wait check");
    if (sw) {
        char out[512], ec[64] = {0}, eb[256] = {0};
        uint64_t n = 0;
        bool ok = st_rpc(sw, "V1 1 CKPT_ASYNC_INIT 4096", out, sizeof(out), &n) == RT_FFI_OK &&
                  strncmp(out, "OK 1 4096 ", 10) == 0;
        ffi_lock();
        RtState *rw = st_w31d_find_rt(sw);
        RtAsyncCkptState *aw = rw ? (RtAsyncCkptState *)rw->ackpt_state : NULL;
        if (ok && aw && aw->mu_init) {
            pthread_mutex_lock(&aw->mu);
            aw->writer_busy = true;
            pthread_mutex_unlock(&aw->mu);
            StAckptIdleReleaseArg rel = { aw, false };
            pthread_t rel_th;
            if (pthread_create(&rel_th, NULL, st_ackpt_idle_release_worker, &rel) == 0) {
                bool alloc_ok = rt_ackpt_alloc_pinned(rw, aw, 8192u, ec, eb, sizeof(eb));
                pthread_mutex_lock(&aw->mu);
                bool idle_now = !aw->writer_busy && rel.cleared;
                pthread_mutex_unlock(&aw->mu);
                pthread_join(rel_th, NULL);
                ok = alloc_ok && idle_now && aw->pinned_cap == 8192u;
            } else {
                pthread_mutex_lock(&aw->mu);
                aw->writer_busy = false;
                pthread_mutex_unlock(&aw->mu);
                ok = false;
            }
        } else {
            ok = false;
        }
        ffi_unlock();
        st_check(ok, "ext-own cpu: rt_ackpt_alloc_pinned waits for active writer to go idle before realloc");
        st_check(alien_ml_ffi_destroy(sw) == RT_FFI_OK, "ext-own cpu: destroy sw cleanly");
    }

    /* 3. Writer-thread join pin retired to m18_ffi_rt_cpu_selftest_cabi_test.aln. */
    /* 4. Multi-threaded per-session CKPT_ASYNC isolation across two client threads and independent writers. */
    pthread_t th[2];
    StAckptMtArg args[2] = {{0, 0}, {1, 0}};
    bool th_ok = pthread_create(&th[0], NULL, st_ackpt_mt_worker, &args[0]) == 0 &&
                 pthread_create(&th[1], NULL, st_ackpt_mt_worker, &args[1]) == 0;
    if (th_ok) {
        pthread_join(th[0], NULL);
        pthread_join(th[1], NULL);
    }
    st_check(th_ok && args[0].errs == 0 && args[1].errs == 0,
             "ext-own cpu: multi-threaded CKPT_ASYNC across 2 sessions completes cleanly");
}

static CUresult (*g_st_ext_orig_mod_load)(CUmodule *, const void *, unsigned int, CUjit_option *, void **) = NULL;
static CUresult (*g_st_ext_orig_mod_unload)(CUmodule) = NULL;
static CUresult (*g_st_ext_orig_mem_free)(CUdeviceptr) = NULL;
static int g_st_ext_mod_loads = 0;
static int g_st_ext_mod_unloads = 0;
static int g_st_ext_mem_frees = 0;
static CUmodule g_st_ext_poison_mods[16];
static int g_st_ext_poison_nmods = 0;
static CUdeviceptr g_st_ext_poison_awq[4];
static int g_st_ext_poison_nawq = 0;
static int g_st_ext_poison_hits = 0;

static CUresult st_ext_count_mod_load(CUmodule *m, const void *img, unsigned int nopt,
                                      CUjit_option *opts, void **vals) {
    g_st_ext_mod_loads++;
    return g_st_ext_orig_mod_load ? g_st_ext_orig_mod_load(m, img, nopt, opts, vals) : CUDA_SUCCESS;
}

static CUresult st_ext_count_mod_unload(CUmodule m) {
    g_st_ext_mod_unloads++;
    return g_st_ext_orig_mod_unload ? g_st_ext_orig_mod_unload(m) : CUDA_SUCCESS;
}

static CUresult st_ext_count_mem_free(CUdeviceptr p) {
    g_st_ext_mem_frees++;
    return g_st_ext_orig_mem_free ? g_st_ext_orig_mem_free(p) : CUDA_SUCCESS;
}

static CUresult st_ext_fail_event_create(CUevent *ev, unsigned int flags) {
    (void)ev; (void)flags;
    return (CUresult)1;
}

static CUresult st_ext_track_poison_unload(CUmodule m) {
    for (int i = 0; i < g_st_ext_poison_nmods; ++i) {
        if (g_st_ext_poison_mods[i] == m) {
            g_st_ext_poison_hits++;
            return CUDA_SUCCESS;
        }
    }
    return g_st_ext_orig_mod_unload ? g_st_ext_orig_mod_unload(m) : CUDA_SUCCESS;
}

static CUresult st_ext_track_poison_free(CUdeviceptr p) {
    for (int i = 0; i < g_st_ext_poison_nawq; ++i) {
        if (g_st_ext_poison_awq[i] == p) {
            g_st_ext_poison_hits++;
            return CUDA_SUCCESS;
        }
    }
    return g_st_ext_orig_mem_free ? g_st_ext_orig_mem_free(p) : CUDA_SUCCESS;
}

static void st_multi_session_ext_ownership_cuda(void) {
    /* 1. Multi-session XFORM_SWIGLU_FWD (rt_xf_hot_cache -> per-session st->cu.xform_hot_fn). */
    RtFfiState *x1 = alien_ml_ffi_gpu_create("cuda", 0, 1);
    RtFfiState *x2 = alien_ml_ffi_gpu_create("cuda", 0, 1);
    st_check(x1 != NULL && x2 != NULL, "ext-own cuda: create xform sessions x1 and x2");
    if (x1 && x2) {
        float buf[16];
        for (int i = 0; i < 16; ++i) buf[i] = (float)(i + 1);
        uint64_t g1 = 0, u1 = 0, y1 = 0, g2 = 0, u2 = 0, y2 = 0;
        char cmd[256], out[512];
        uint64_t n = 0;
        bool ok = alien_ml_ffi_upload_f32(x1, buf, 16, &g1) == RT_FFI_OK &&
                  alien_ml_ffi_upload_f32(x1, buf, 16, &u1) == RT_FFI_OK &&
                  alien_ml_ffi_upload_f32(x1, buf, 16, &y1) == RT_FFI_OK &&
                  alien_ml_ffi_upload_f32(x2, buf, 16, &g2) == RT_FFI_OK &&
                  alien_ml_ffi_upload_f32(x2, buf, 16, &u2) == RT_FFI_OK &&
                  alien_ml_ffi_upload_f32(x2, buf, 16, &y2) == RT_FFI_OK;
        snprintf(cmd, sizeof(cmd), "V1 1 XFORM_SWIGLU_FWD %llu %llu %llu 1 16 16",
                 (unsigned long long)g1, (unsigned long long)u1, (unsigned long long)y1);
        ok = ok && st_rpc(x1, cmd, out, sizeof(out), &n) == RT_FFI_OK && strncmp(out, "OK 1", 4) == 0;
        snprintf(cmd, sizeof(cmd), "V1 2 XFORM_SWIGLU_FWD %llu %llu %llu 1 16 16",
                 (unsigned long long)g2, (unsigned long long)u2, (unsigned long long)y2);
        ok = ok && st_rpc(x2, cmd, out, sizeof(out), &n) == RT_FFI_OK && strncmp(out, "OK 2", 4) == 0;
        /* S1 must still launch vectorized alien_xf_swiglu_fwd_v4 after S2 loaded its own xform_mod. */
        snprintf(cmd, sizeof(cmd), "V1 3 XFORM_SWIGLU_FWD %llu %llu %llu 1 16 16",
                 (unsigned long long)g1, (unsigned long long)u1, (unsigned long long)y1);
        ok = ok && st_rpc(x1, cmd, out, sizeof(out), &n) == RT_FFI_OK && strncmp(out, "OK 3", 4) == 0;
        ok = ok && alien_ml_ffi_destroy(x2) == RT_FFI_OK;
        x2 = NULL;
        /* And S1 must still launch cleanly after S2 has been destroyed. */
        snprintf(cmd, sizeof(cmd), "V1 4 XFORM_SWIGLU_FWD %llu %llu %llu 1 16 16",
                 (unsigned long long)g1, (unsigned long long)u1, (unsigned long long)y1);
        ok = ok && st_rpc(x1, cmd, out, sizeof(out), &n) == RT_FFI_OK && strncmp(out, "OK 4", 4) == 0;
        st_check(ok, "ext-own cuda: XFORM_SWIGLU_FWD hot kernels isolated across concurrent sessions & destroy");
    }
    if (x2) (void)alien_ml_ffi_destroy(x2);
    if (x1) (void)alien_ml_ffi_destroy(x1);

    /* 2. Multi-session SCALE8_PREPARE + CKPT_ASYNC_INIT surviving unrelated CPU & CUDA session teardown. */
    RtFfiState *s1 = alien_ml_ffi_gpu_create("cuda", 0, 1);
    st_check(s1 != NULL, "ext-own cuda: create scale8/ackpt session s1");
    if (s1) {
        char out[512];
        uint64_t n = 0;
        bool ok = st_rpc(s1, "V1 1 SCALE8_PREPARE", out, sizeof(out), &n) == RT_FFI_OK &&
                  strncmp(out, "OK 1", 4) == 0 &&
                  st_rpc(s1, "V1 2 CKPT_ASYNC_INIT 4096", out, sizeof(out), &n) == RT_FFI_OK &&
                  strncmp(out, "OK 2 4096 ", 10) == 0;
        RtFfiState *scpu = alien_ml_ffi_gpu_create("cpu", -1, 1);
        ok = ok && scpu != NULL && alien_ml_ffi_destroy(scpu) == RT_FFI_OK;
        RtFfiState *s2 = alien_ml_ffi_gpu_create("cuda", 0, 1);
        ok = ok && s2 != NULL &&
             st_rpc(s2, "V1 1 SCALE8_PREPARE", out, sizeof(out), &n) == RT_FFI_OK && strncmp(out, "OK 1", 4) == 0 &&
             st_rpc(s2, "V1 2 CKPT_ASYNC_INIT 8192", out, sizeof(out), &n) == RT_FFI_OK && strncmp(out, "OK 2 8192 ", 10) == 0 &&
             alien_ml_ffi_destroy(s2) == RT_FFI_OK;
        ffi_lock();
        RtState *r1 = st_w31d_find_rt(s1);
        RtScale8Mod *m1 = r1 ? (RtScale8Mod *)r1->scale8_state : NULL;
        RtAsyncCkptState *a1 = r1 ? (RtAsyncCkptState *)r1->ackpt_state : NULL;
        ok = ok && m1 != NULL && m1->mod != NULL && m1->ctx == r1->cu.ctx &&
             a1 != NULL && a1->cuda_ready && a1->copy_stream != NULL && a1->pinned_cap == 4096u;
        ffi_unlock();
        ok = ok && st_rpc(s1, "V1 3 CKPT_ASYNC_STAT", out, sizeof(out), &n) == RT_FFI_OK &&
             strncmp(out, "OK 3 4096 ", 10) == 0;
        st_check(ok, "ext-own cuda: SCALE8_PREPARE & CKPT_ASYNC_INIT survive unrelated CPU/CUDA destroy with 0 leaks");
        st_check(alien_ml_ffi_destroy(s1) == RT_FFI_OK, "ext-own cuda: destroy s1 cleanly");
    }

    /* 3. White-box per-session module, ensure fast-path, SV_W4_MODE polarity, AWQ scratch,
     *    poisoned teardown quarantine, and real production-lifecycle singleton owner guards. */
    RtFfiState *m1 = alien_ml_ffi_gpu_create("cuda", 0, 1);
    RtFfiState *m2 = alien_ml_ffi_gpu_create("cuda", 0, 1);
    st_check(m1 != NULL && m2 != NULL, "ext-own cuda wb: create m1 and m2");
    if (m1 && m2) {
        char ec[64] = {0}, eb[256] = {0}, pay[256] = {0};
        ffi_lock();
        RtState *r1 = st_w31d_find_rt(m1);
        RtState *r2 = st_w31d_find_rt(m2);
        bool wb_ok = (r1 != NULL && r2 != NULL);
        if (wb_ok) {
            bool saved_m1 = r1->cu.is_mock, saved_m2 = r2->cu.is_mock;
            char saved_arch1[16], saved_arch2[16];
            memcpy(saved_arch1, r1->sm_arch, sizeof(saved_arch1));
            memcpy(saved_arch2, r2->sm_arch, sizeof(saved_arch2));
            r1->cu.is_mock = false;
            r2->cu.is_mock = false;
            snprintf(r1->sm_arch, sizeof(r1->sm_arch), "sm_80");
            snprintf(r2->sm_arch, sizeof(r2->sm_arch), "sm_80");

            /* Bind each session's CUDA context before invoking driver APIs directly in white-box checks. */
            if (r1->cu.cuCtxSetCurrent && r1->cu.ctx) (void)r1->cu.cuCtxSetCurrent(r1->cu.ctx);
            bool sv1 = rt_sv_ensure_module(r1, ec, eb, sizeof(eb));
            bool sc1 = rt_scale8_ensure_mod(r1, ec, eb, sizeof(eb));
            bool awq1 = rt_awq_ensure_buf(r1, &r1->cu.awq_qw_buf, &r1->cu.awq_qw_alloc, 256u) &&
                        rt_awq_ensure_buf(r1, &r1->cu.awq_xperm_buf, &r1->cu.awq_xperm_alloc, 256u);
            bool eng1 = rt_q3ep_ensure_module(r1, ec, eb, sizeof(eb)) &&
                        rt_q3vl_ensure_module(r1, ec, eb, sizeof(eb)) &&
                        rt_ds_ensure_module(r1, ec, eb, sizeof(eb)) &&
                        rt_km_ensure_module(r1, ec, eb, sizeof(eb)) &&
                        rt_l4_ensure_module(r1, ec, eb, sizeof(eb)) &&
                        rt_mx_ensure_module(r1, ec, eb, sizeof(eb)) &&
                        rt_mw_ensure_module(r1, ec, eb, sizeof(eb)) &&
                        rt_wh_ensure_module(r1, ec, eb, sizeof(eb)) &&
                        rt_tts_ensure_module(r1, ec, eb, sizeof(eb)) &&
                        rt_omni_ensure_module(r1, ec, eb, sizeof(eb)) &&
                        rt_ot_ensure_module(r1, ec, eb, sizeof(eb));

            /* Second ensure call on all 13 loaded modules must hit fast path with 0 extra module loads. */
            g_st_ext_orig_mod_load = r1->cu.cuModuleLoadDataEx;
            g_st_ext_mod_loads = 0;
            r1->cu.cuModuleLoadDataEx = st_ext_count_mod_load;
            bool fast_ok = rt_sv_ensure_module(r1, ec, eb, sizeof(eb)) &&
                           rt_scale8_ensure_mod(r1, ec, eb, sizeof(eb)) &&
                           rt_q3ep_ensure_module(r1, ec, eb, sizeof(eb)) &&
                           rt_q3vl_ensure_module(r1, ec, eb, sizeof(eb)) &&
                           rt_ds_ensure_module(r1, ec, eb, sizeof(eb)) &&
                           rt_km_ensure_module(r1, ec, eb, sizeof(eb)) &&
                           rt_l4_ensure_module(r1, ec, eb, sizeof(eb)) &&
                           rt_mx_ensure_module(r1, ec, eb, sizeof(eb)) &&
                           rt_mw_ensure_module(r1, ec, eb, sizeof(eb)) &&
                           rt_wh_ensure_module(r1, ec, eb, sizeof(eb)) &&
                           rt_tts_ensure_module(r1, ec, eb, sizeof(eb)) &&
                           rt_omni_ensure_module(r1, ec, eb, sizeof(eb)) &&
                           rt_ot_ensure_module(r1, ec, eb, sizeof(eb)) &&
                           g_st_ext_mod_loads == 0;
            r1->cu.cuModuleLoadDataEx = g_st_ext_orig_mod_load;

            if (r2->cu.cuCtxSetCurrent && r2->cu.ctx) (void)r2->cu.cuCtxSetCurrent(r2->cu.ctx);
            bool sv2 = rt_sv_ensure_module(r2, ec, eb, sizeof(eb));
            bool sc2 = rt_scale8_ensure_mod(r2, ec, eb, sizeof(eb));
            bool awq2 = rt_awq_ensure_buf(r2, &r2->cu.awq_qw_buf, &r2->cu.awq_qw_alloc, 256u) &&
                        rt_awq_ensure_buf(r2, &r2->cu.awq_xperm_buf, &r2->cu.awq_xperm_alloc, 256u);
            bool eng2 = rt_q3ep_ensure_module(r2, ec, eb, sizeof(eb)) &&
                        rt_q3vl_ensure_module(r2, ec, eb, sizeof(eb)) &&
                        rt_ds_ensure_module(r2, ec, eb, sizeof(eb)) &&
                        rt_km_ensure_module(r2, ec, eb, sizeof(eb)) &&
                        rt_l4_ensure_module(r2, ec, eb, sizeof(eb)) &&
                        rt_mx_ensure_module(r2, ec, eb, sizeof(eb)) &&
                        rt_mw_ensure_module(r2, ec, eb, sizeof(eb)) &&
                        rt_wh_ensure_module(r2, ec, eb, sizeof(eb)) &&
                        rt_tts_ensure_module(r2, ec, eb, sizeof(eb)) &&
                        rt_omni_ensure_module(r2, ec, eb, sizeof(eb)) &&
                        rt_ot_ensure_module(r2, ec, eb, sizeof(eb));

            /* Serve ext: per-session sv_mod + real SV_W4_MODE polarity across all 5 modes. */
            bool sv_ok = sv1 && sv2 && sc1 && sc2 &&
                         r1->cu.sv_mod != NULL && r2->cu.sv_mod != NULL && r1->cu.sv_mod != r2->cu.sv_mod &&
                         !r1->cu.sv_gemv_off && !r1->cu.sv_tc_off && !r1->cu.sv_tc_all &&
                         rt_sv_w4_use_tc(r1, 256u, 4096u, 4u) && !rt_sv_w4_use_tc(r1, 64u, 4096u, 4u);
            {
                char *t_l3[4]    = { (char *)"V1", (char *)"1", (char *)"SV_W4_MODE", (char *)"l3" };
                char *t_gemv[4]  = { (char *)"V1", (char *)"2", (char *)"SV_W4_MODE", (char *)"gemv" };
                char *t_slice[4] = { (char *)"V1", (char *)"3", (char *)"SV_W4_MODE", (char *)"slice" };
                char *t_tcall[4] = { (char *)"V1", (char *)"4", (char *)"SV_W4_MODE", (char *)"tcall" };
                char *t_tc[4]    = { (char *)"V1", (char *)"5", (char *)"SV_W4_MODE", (char *)"tc" };
                sv_ok = sv_ok && rt_cuda_serve_try_dispatch(r1, "SV_W4_MODE", t_l3, 4, pay, sizeof(pay), ec, eb, sizeof(eb)) == 1 &&
                        r1->cu.sv_gemv_off && !r2->cu.sv_gemv_off;
                sv_ok = sv_ok && rt_cuda_serve_try_dispatch(r1, "SV_W4_MODE", t_gemv, 4, pay, sizeof(pay), ec, eb, sizeof(eb)) == 1 &&
                        !r1->cu.sv_gemv_off;
                sv_ok = sv_ok && rt_cuda_serve_try_dispatch(r1, "SV_W4_MODE", t_slice, 4, pay, sizeof(pay), ec, eb, sizeof(eb)) == 1 &&
                        r1->cu.sv_tc_off && !r1->cu.sv_tc_all &&
                        !rt_sv_w4_use_tc(r1, 256u, 4096u, 4u) && rt_sv_w4_use_tc(r2, 256u, 4096u, 4u);
                sv_ok = sv_ok && rt_cuda_serve_try_dispatch(r1, "SV_W4_MODE", t_tcall, 4, pay, sizeof(pay), ec, eb, sizeof(eb)) == 1 &&
                        r1->cu.sv_tc_all &&
                        rt_sv_w4_use_tc(r1, 64u, 4096u, 4u) && !rt_sv_w4_use_tc(r2, 64u, 4096u, 4u);
                sv_ok = sv_ok && rt_cuda_serve_try_dispatch(r1, "SV_W4_MODE", t_tc, 4, pay, sizeof(pay), ec, eb, sizeof(eb)) == 1 &&
                        !r1->cu.sv_tc_off && !r1->cu.sv_tc_all &&
                        rt_sv_w4_use_tc(r1, 256u, 4096u, 4u) && !rt_sv_w4_use_tc(r1, 64u, 4096u, 4u);
            }

            /* AWQ scratch: per-session device pointers freed on rt_cuda_shutdown. */
            bool awq_ok = awq1 && awq2 &&
                          r1->cu.awq_qw_buf != r2->cu.awq_qw_buf && r1->cu.awq_xperm_buf != r2->cu.awq_xperm_buf;

            /* All 11 per-session model module engines + scale8 + mig_state. */
            bool eng_ok = eng1 && eng2 &&
                          r1->scale8_state != r2->scale8_state &&
                          r1->q3ep_state != r2->q3ep_state && r1->q3vl_state != r2->q3vl_state &&
                          r1->ds_state   != r2->ds_state   && r1->km_state   != r2->km_state &&
                          r1->l4_state   != r2->l4_state   && r1->mx_state   != r2->mx_state &&
                          r1->mw_state   != r2->mw_state   && r1->wh_state   != r2->wh_state &&
                          r1->tts_state  != r2->tts_state  && r1->omni_state != r2->omni_state &&
                          r1->ot_state   != r2->ot_state;
            RtMigState *mg1 = rt_mig_state(r1, true);
            if (mg1) mg1->pages_reclaimed = 42u;
            eng_ok = eng_ok && mg1 != NULL && r2->mig_state == NULL;

            g_st_ext_orig_mod_unload = r1->cu.cuModuleUnload;
            g_st_ext_orig_mem_free = r1->cu.cuMemFree_v2;
            g_st_ext_mod_unloads = 0;
            g_st_ext_mem_frees = 0;
            r1->cu.cuModuleUnload = st_ext_count_mod_unload;
            r2->cu.cuModuleUnload = st_ext_count_mod_unload;
            r1->cu.cuMemFree_v2 = st_ext_count_mem_free;
            r2->cu.cuMemFree_v2 = st_ext_count_mem_free;

            /* Owner-guarded singletons: g_ep8t and g_nccl_pack through REAL production init/ensure/dispatch/shutdown
             * paths; g_kvx through unowned and seeded-owner dispatch/guard paths. */
            RtKvXferState sv_kvx = g_kvx;
            RtEp8tState sv_ep8t = g_ep8t;
            RtNcclPackState sv_pk = g_nccl_pack;
            memset(&g_kvx, 0, sizeof(g_kvx));
            memset(&g_ep8t, 0, sizeof(g_ep8t));
            memset(&g_nccl_pack, 0, sizeof(g_nccl_pack));

            /* A. Real g_ep8t production lifecycle and unowned/owner/foreign dispatch and teardown checks. */
            char *t_ep_cs[4]   = { (char *)"V1", (char *)"1", (char *)"EP8T_COMM_STATS", (char *)"1" };
            char *t_ep_cs0[4]  = { (char *)"V1", (char *)"1", (char *)"EP8T_COMM_STATS", (char *)"0" };
            char *t_ep_prep[3] = { (char *)"V1", (char *)"2", (char *)"EP8T_PREPARE" };
            char *t_ep_rel[3]  = { (char *)"V1", (char *)"3", (char *)"EP8T_RELEASE_CACHES" };
            /* Unowned g_ep8t must allow EP8T_COMM_STATS from r2 (not return ERR_BUSY). */
            ec[0] = '\0';
            pay[0] = '\0';
            bool ep8t_ok = rt_cuda_ep8t_try_dispatch(r2, "EP8T_COMM_STATS", t_ep_cs0, 4, pay, sizeof(pay), ec, eb, sizeof(eb)) == 1 &&
                           ec[0] == '\0' && strcmp(pay, "0.000000 0 0") == 0 && g_ep8t.owner == NULL;
            if (r1->cu.cuCtxSetCurrent && r1->cu.ctx) (void)r1->cu.cuCtxSetCurrent(r1->cu.ctx);
            ep8t_ok = ep8t_ok && rt_ep8t_ensure_module(r1, ec, eb, sizeof(eb)) &&
                      g_ep8t.owner == r1 && g_ep8t.mod != NULL;
            g_st_ext_mod_loads = 0;
            r1->cu.cuModuleLoadDataEx = st_ext_count_mod_load;
            ep8t_ok = ep8t_ok && rt_ep8t_ensure_module(r1, ec, eb, sizeof(eb)) && g_st_ext_mod_loads == 0;
            r1->cu.cuModuleLoadDataEx = g_st_ext_orig_mod_load;
            CUdeviceptr p_lx = 0, p_rc = 0;
            g_ep8t.plans[0].valid = true;
            g_ep8t.plans[0].has_cache = true;
            g_ep8t.plans[0].has_comm_cache = false; /* idle comm cache released by EP8T_PREPARE */
            ep8t_ok = ep8t_ok &&
                      rt_ep8t_buf_ensure(r1, &g_ep8t.plans[0].c_local_x, 256u, &p_lx) &&
                      rt_ep8t_buf_ensure(r1, &g_ep8t.plans[0].c_recv, 256u, &p_rc);
            g_ep8t.a2a_ms = 5.5;
            g_ep8t.a2a_bytes = 1234u;
            g_ep8t.a2a_calls = 7u;
            ec[0] = '\0';
            pay[0] = '\0';
            ep8t_ok = ep8t_ok &&
                      rt_cuda_ep8t_try_dispatch(r1, "EP8T_COMM_STATS", t_ep_cs0, 4, pay, sizeof(pay), ec, eb, sizeof(eb)) == 1 &&
                      ec[0] == '\0' && strcmp(pay, "5.500000 1234 7") == 0;

            if (r2->cu.cuCtxSetCurrent && r2->cu.ctx) (void)r2->cu.cuCtxSetCurrent(r2->cu.ctx);
            int r2_pool_before = r2->cu_pool_len;
            ec[0] = '\0';
            ep8t_ok = ep8t_ok &&
                      rt_cuda_ep8t_try_dispatch(r2, "EP8T_COMM_STATS", t_ep_cs, 4, pay, sizeof(pay), ec, eb, sizeof(eb)) == -1 &&
                      strcmp(ec, "ERR_BUSY") == 0 && g_ep8t.a2a_calls == 7u && g_ep8t.a2a_bytes == 1234u;
            ec[0] = '\0';
            ep8t_ok = ep8t_ok &&
                      rt_cuda_ep8t_try_dispatch(r2, "EP8T_PREPARE", t_ep_prep, 3, pay, sizeof(pay), ec, eb, sizeof(eb)) == -1 &&
                      strcmp(ec, "ERR_BUSY") == 0 && g_ep8t.plans[0].c_recv.ptr == p_rc && r2->cu_pool_len == r2_pool_before;
            ec[0] = '\0';
            ep8t_ok = ep8t_ok &&
                      rt_cuda_ep8t_try_dispatch(r2, "EP8T_RELEASE_CACHES", t_ep_rel, 3, pay, sizeof(pay), ec, eb, sizeof(eb)) == -1 &&
                      strcmp(ec, "ERR_BUSY") == 0 && g_ep8t.plans[0].c_local_x.ptr == p_lx && r2->cu_pool_len == r2_pool_before;
            ec[0] = '\0';
            ep8t_ok = ep8t_ok && !rt_ep8t_ensure_module(r2, ec, eb, sizeof(eb)) && strcmp(ec, "ERR_BUSY") == 0;
            int u_ep_before = g_st_ext_mod_unloads;
            rt_ep8t_shutdown(r2);
            ep8t_ok = ep8t_ok && g_st_ext_mod_unloads == u_ep_before && g_ep8t.owner == r1 && g_ep8t.mod != NULL;
            if (r1->cu.cuCtxSetCurrent && r1->cu.ctx) (void)r1->cu.cuCtxSetCurrent(r1->cu.ctx);
            rt_ep8t_shutdown(r1);
            ep8t_ok = ep8t_ok && g_st_ext_mod_unloads == u_ep_before + 1 && g_ep8t.mod == NULL && g_ep8t.owner == NULL;

            /* B. Real g_nccl_pack production lifecycle (both success path and event-create failure path)
             *    plus rt_nccl_pack_upload_cap owner check. */
            if (r1->cu.cuCtxSetCurrent && r1->cu.ctx) (void)r1->cu.cuCtxSetCurrent(r1->cu.ctx);
            rt_nccl_pack_init(r1);
            bool pk_ok = g_nccl_pack.tried && g_nccl_pack.usable && g_nccl_pack.owner == r1 && g_nccl_pack.mod != NULL;
            pk_ok = pk_ok && rt_nccl_pack_ensure(r1) && rt_nccl_pack_capture_ready(r1);
            uint64_t up_word = 0x12345678ULL;
            pk_ok = pk_ok && rt_nccl_pack_upload_cap(r1, g_nccl_pack.dev_desc, &up_word, sizeof(up_word)) == 1;
            if (r2->cu.cuCtxSetCurrent && r2->cu.ctx) (void)r2->cu.cuCtxSetCurrent(r2->cu.ctx);
            pk_ok = pk_ok && !rt_nccl_pack_ensure(r2) && !rt_nccl_pack_capture_ready(r2) &&
                    rt_nccl_pack_upload_cap(r2, g_nccl_pack.dev_desc, &up_word, sizeof(up_word)) == 0;
            int u_pk_before = g_st_ext_mod_unloads;
            rt_nccl_opt_shutdown(r2);
            pk_ok = pk_ok && g_st_ext_mod_unloads == u_pk_before && g_nccl_pack.owner == r1 && g_nccl_pack.mod != NULL;
            if (r1->cu.cuCtxSetCurrent && r1->cu.ctx) (void)r1->cu.cuCtxSetCurrent(r1->cu.ctx);
            rt_nccl_opt_shutdown(r1);
            pk_ok = pk_ok && g_st_ext_mod_unloads == u_pk_before + 1 && g_nccl_pack.mod == NULL && g_nccl_pack.owner == NULL;

            /* Failure path inside rt_nccl_pack_init must still assign pk->owner = st so foreign shutdown cannot reset tried. */
            CUresult (*orig_ev_create)(CUevent *, unsigned int) = r1->cu.cuEventCreate;
            r1->cu.cuEventCreate = st_ext_fail_event_create;
            rt_nccl_pack_init(r1);
            r1->cu.cuEventCreate = orig_ev_create;
            pk_ok = pk_ok && g_nccl_pack.tried && !g_nccl_pack.usable && g_nccl_pack.owner == r1;
            rt_nccl_opt_shutdown(r2);
            pk_ok = pk_ok && g_nccl_pack.tried && g_nccl_pack.owner == r1;
            rt_nccl_opt_shutdown(r1);
            pk_ok = pk_ok && !g_nccl_pack.tried && g_nccl_pack.owner == NULL;

            /* C. g_kvx unowned and foreign-owner checks across cleanup, ensure_init, release_staging,
             *    recv_poll, recv_commit, mig_recv_commit, and LLAMA3_KV_INFO dispatch. */
            char *kv_args[2] = { (char *)"0", (char *)"0" };
            char *t_kv_info[3] = { (char *)"V1", (char *)"4", (char *)"LLAMA3_KV_INFO" };
            /* Unowned g_kvx must allow LLAMA3_KV_INFO with the all-zero reply (not return ERR_BUSY). */
            ec[0] = '\0';
            pay[0] = '\0';
            bool kvx_ok = rt_kvx_try_dispatch(r2, "LLAMA3_KV_INFO", t_kv_info, 3, pay, sizeof(pay), ec, eb, sizeof(eb)) == 1 &&
                          ec[0] == '\0' && strcmp(pay, "0 0 0 0") == 0;
            g_kvx.ready = true;
            g_kvx.owner = r1;
            g_kvx.ctx = r1->cu.ctx;
            g_kvx.mod = (CUmodule)(uintptr_t)0xA001u;
            g_kvx.stage_buf = (CUdeviceptr)0xA005u;
            g_kvx.stage_cap = 256u;
            g_kvx.async_pending = true;
            int u_kvx_before = g_st_ext_mod_unloads;
            int f_kvx_before = g_st_ext_mem_frees;
            rt_kvx_cleanup(r2);
            rt_kvx_release_staging(r2);
            kvx_ok = kvx_ok && (g_st_ext_mod_unloads == u_kvx_before && g_st_ext_mem_frees == f_kvx_before &&
                                g_kvx.owner == r1 && g_kvx.mod != NULL &&
                                g_kvx.stage_buf == (CUdeviceptr)0xA005u && g_kvx.async_pending);
            ec[0] = '\0';
            kvx_ok = kvx_ok && !rt_kvx_ensure_init(r2, ec, eb, sizeof(eb)) && strcmp(ec, "ERR_BUSY") == 0;
            ec[0] = '\0';
            kvx_ok = kvx_ok && !rt_kvx_recv_poll(r2, pay, sizeof(pay), ec, eb, sizeof(eb)) &&
                     strcmp(ec, "ERR_BUSY") == 0 && g_kvx.async_pending;
            ec[0] = '\0';
            kvx_ok = kvx_ok && !rt_kvx_recv_commit(r2, NULL, kv_args, pay, sizeof(pay), ec, eb, sizeof(eb)) &&
                     strcmp(ec, "ERR_BUSY") == 0 && g_kvx.async_pending;
            ec[0] = '\0';
            kvx_ok = kvx_ok && !rt_mig_recv_commit(r2, NULL, kv_args, pay, sizeof(pay), ec, eb, sizeof(eb)) &&
                     strcmp(ec, "ERR_BUSY") == 0 && g_kvx.async_pending;
            ec[0] = '\0';
            kvx_ok = kvx_ok && rt_kvx_try_dispatch(r2, "LLAMA3_KV_INFO", t_kv_info, 3, pay, sizeof(pay), ec, eb, sizeof(eb)) == -1 &&
                     strcmp(ec, "ERR_BUSY") == 0;

            g_kvx = sv_kvx;
            g_ep8t = sv_ep8t;
            g_nccl_pack = sv_pk;

            /* 13 extension modules loaded above (sv + scale8 + 11 model engines) + 1 rt_cuda_cast = 14 per session. */
            int exp_m1_u = 14;
            int exp_m2_u = 14;
            if (r1->cu.cuCtxSetCurrent) (void)r1->cu.cuCtxSetCurrent(NULL);
            r1->cu.is_mock = saved_m1;
            r2->cu.is_mock = saved_m2;
            memcpy(r1->sm_arch, saved_arch1, sizeof(saved_arch1));
            memcpy(r2->sm_arch, saved_arch2, sizeof(saved_arch2));
            ffi_unlock();

            /* D. Poisoned-session teardown quarantine pin: while m1 keeps mock_libcuda.so mapped,
             *    verify poisoned destroy does NOT unload any of the 13 engine/sv modules or free any of the
             *    4 AWQ scratch buffers, then reclaim those mock handles cleanly (0 LSan leaks). */
            bool poison_ok = false;
            RtFfiState *mp = alien_ml_ffi_gpu_create("cuda", 0, 1);
            if (mp) {
                ffi_lock();
                RtState *rp = st_w31d_find_rt(mp);
                if (rp) {
                    bool saved_mp = rp->cu.is_mock;
                    rp->cu.is_mock = false;
                    if (rp->cu.cuCtxSetCurrent && rp->cu.ctx) (void)rp->cu.cuCtxSetCurrent(rp->cu.ctx);
                    bool pl = rt_sv_ensure_module(rp, ec, eb, sizeof(eb)) &&
                              rt_scale8_ensure_mod(rp, ec, eb, sizeof(eb)) &&
                              rt_q3ep_ensure_module(rp, ec, eb, sizeof(eb)) &&
                              rt_q3vl_ensure_module(rp, ec, eb, sizeof(eb)) &&
                              rt_ds_ensure_module(rp, ec, eb, sizeof(eb)) &&
                              rt_km_ensure_module(rp, ec, eb, sizeof(eb)) &&
                              rt_l4_ensure_module(rp, ec, eb, sizeof(eb)) &&
                              rt_mx_ensure_module(rp, ec, eb, sizeof(eb)) &&
                              rt_mw_ensure_module(rp, ec, eb, sizeof(eb)) &&
                              rt_wh_ensure_module(rp, ec, eb, sizeof(eb)) &&
                              rt_tts_ensure_module(rp, ec, eb, sizeof(eb)) &&
                              rt_omni_ensure_module(rp, ec, eb, sizeof(eb)) &&
                              rt_ot_ensure_module(rp, ec, eb, sizeof(eb)) &&
                              rt_awq_ensure_buf(rp, &rp->cu.awq_qw_buf, &rp->cu.awq_qw_alloc, 64u) &&
                              rt_awq_ensure_buf(rp, &rp->cu.awq_qz_buf, &rp->cu.awq_qz_alloc, 64u) &&
                              rt_awq_ensure_buf(rp, &rp->cu.awq_sc_buf, &rp->cu.awq_sc_alloc, 64u) &&
                              rt_awq_ensure_buf(rp, &rp->cu.awq_xperm_buf, &rp->cu.awq_xperm_alloc, 64u);
                    g_st_ext_poison_nmods = 0;
                    g_st_ext_poison_nawq = 0;
                    g_st_ext_poison_hits = 0;
                    if (pl) {
                        g_st_ext_poison_mods[g_st_ext_poison_nmods++] = rp->cu.sv_mod;
                        g_st_ext_poison_mods[g_st_ext_poison_nmods++] = ((RtScale8Mod *)rp->scale8_state)->mod;
                        g_st_ext_poison_mods[g_st_ext_poison_nmods++] = ((RtQ3EpState *)rp->q3ep_state)->mod;
                        g_st_ext_poison_mods[g_st_ext_poison_nmods++] = ((RtQ3VlState *)rp->q3vl_state)->mod;
                        g_st_ext_poison_mods[g_st_ext_poison_nmods++] = ((RtDsState *)rp->ds_state)->mod;
                        g_st_ext_poison_mods[g_st_ext_poison_nmods++] = ((RtKimiState *)rp->km_state)->mod;
                        g_st_ext_poison_mods[g_st_ext_poison_nmods++] = ((RtL4State *)rp->l4_state)->mod;
                        g_st_ext_poison_mods[g_st_ext_poison_nmods++] = ((RtMlaState *)rp->mx_state)->mod;
                        g_st_ext_poison_mods[g_st_ext_poison_nmods++] = ((RtMwState *)rp->mw_state)->mod;
                        g_st_ext_poison_mods[g_st_ext_poison_nmods++] = ((RtWhisperState *)rp->wh_state)->mod;
                        g_st_ext_poison_mods[g_st_ext_poison_nmods++] = ((RtTtsState *)rp->tts_state)->mod;
                        g_st_ext_poison_mods[g_st_ext_poison_nmods++] = ((RtOmniState *)rp->omni_state)->mod;
                        g_st_ext_poison_mods[g_st_ext_poison_nmods++] = ((RtOtState *)rp->ot_state)->mod;
                        g_st_ext_poison_awq[g_st_ext_poison_nawq++] = rp->cu.awq_qw_buf;
                        g_st_ext_poison_awq[g_st_ext_poison_nawq++] = rp->cu.awq_qz_buf;
                        g_st_ext_poison_awq[g_st_ext_poison_nawq++] = rp->cu.awq_sc_buf;
                        g_st_ext_poison_awq[g_st_ext_poison_nawq++] = rp->cu.awq_xperm_buf;
                        rp->cu.cuModuleUnload = st_ext_track_poison_unload;
                        rp->cu.cuMemFree_v2 = st_ext_track_poison_free;
                        rp->poisoned = true;
                    }
                    if (rp->cu.cuCtxSetCurrent) (void)rp->cu.cuCtxSetCurrent(NULL);
                    rp->cu.is_mock = saved_mp;
                    ffi_unlock();
                    bool mp_dest = alien_ml_ffi_destroy(mp) == RT_FFI_OK;
                    mp = NULL;
                    poison_ok = pl && mp_dest && g_st_ext_poison_nmods == 13 &&
                                g_st_ext_poison_nawq == 4 && g_st_ext_poison_hits == 0;
                    /* Reclaim quarantined mock handles while m1 keeps mock_libcuda.so mapped. */
                    ffi_lock();
                    RtState *r1_ctx = st_w31d_find_rt(m1);
                    if (r1_ctx && r1_ctx->cu.cuCtxSetCurrent && r1_ctx->cu.ctx)
                        (void)r1_ctx->cu.cuCtxSetCurrent(r1_ctx->cu.ctx);
                    for (int i = 0; i < g_st_ext_poison_nmods; ++i)
                        if (g_st_ext_poison_mods[i] && g_st_ext_orig_mod_unload)
                            (void)g_st_ext_orig_mod_unload(g_st_ext_poison_mods[i]);
                    for (int i = 0; i < g_st_ext_poison_nawq; ++i)
                        if (g_st_ext_poison_awq[i] && g_st_ext_orig_mem_free)
                            (void)g_st_ext_orig_mem_free(g_st_ext_poison_awq[i]);
                    if (r1_ctx && r1_ctx->cu.cuCtxSetCurrent) (void)r1_ctx->cu.cuCtxSetCurrent(NULL);
                    ffi_unlock();
                } else {
                    ffi_unlock();
                    (void)alien_ml_ffi_destroy(mp);
                }
            }

            /* Unrelated CPU session destroy must unload 0 CUDA modules and leave r1/r2 intact. */
            int u_cpu_before = g_st_ext_mod_unloads;
            RtFfiState *scpu = alien_ml_ffi_gpu_create("cpu", -1, 1);
            bool cpu_ok = scpu != NULL && alien_ml_ffi_destroy(scpu) == RT_FFI_OK && g_st_ext_mod_unloads == u_cpu_before;

            /* Destroying m2 must unload m2's 13 extension modules (+ cast mod) and free m2's 2 AWQ device bufs,
             * leaving all 13 of m1's modules, m1's 2 AWQ bufs, and m1's mig_state intact. */
            int unloads_before_m2 = g_st_ext_mod_unloads;
            int frees_before_m2 = g_st_ext_mem_frees;
            bool m2_ok = alien_ml_ffi_destroy(m2) == RT_FFI_OK;
            m2 = NULL;
            int m2_unloads = g_st_ext_mod_unloads - unloads_before_m2;
            int m2_frees = g_st_ext_mem_frees - frees_before_m2;

            ffi_lock();
            RtState *r1_live = st_w31d_find_rt(m1);
            RtMigState *mg1_live = r1_live ? (RtMigState *)r1_live->mig_state : NULL;
            bool m1_intact = r1_live != NULL && r1_live->cu.sv_mod != NULL &&
                             r1_live->scale8_state != NULL &&
                             r1_live->cu.awq_qw_buf != 0 && r1_live->cu.awq_xperm_buf != 0 &&
                             r1_live->q3ep_state != NULL && r1_live->q3vl_state != NULL &&
                             r1_live->ds_state != NULL && r1_live->km_state != NULL &&
                             r1_live->l4_state != NULL && r1_live->mx_state != NULL &&
                             r1_live->mw_state != NULL && r1_live->wh_state != NULL &&
                             r1_live->tts_state != NULL && r1_live->omni_state != NULL &&
                             r1_live->ot_state != NULL && mg1_live != NULL && mg1_live->pages_reclaimed == 42u;
            ffi_unlock();

            /* Destroying m1 must unload m1's 13 extension modules (+ cast mod) and free m1's 2 AWQ device bufs. */
            int unloads_before_m1 = g_st_ext_mod_unloads;
            int frees_before_m1 = g_st_ext_mem_frees;
            bool m1_ok = alien_ml_ffi_destroy(m1) == RT_FFI_OK;
            m1 = NULL;
            int m1_unloads = g_st_ext_mod_unloads - unloads_before_m1;
            int m1_frees = g_st_ext_mem_frees - frees_before_m1;

            st_check(fast_ok, "ext-own cuda wb: second ensure on all 13 modules hits fast path (0 reloads)");
            st_check(sv_ok, "ext-own cuda wb: rt_sv_ensure_module per-session sv_mod & SV_W4_MODE polarity");
            st_check(awq_ok, "ext-own cuda wb: AWQ scratch per-session device buffers");
            st_check(eng_ok, "ext-own cuda wb: all 11 model modules, scale8 & mig_state per-session");
            st_check(ep8t_ok, "ext-own cuda wb: real g_ep8t owner lifecycle & foreign dispatch/teardown blocked");
            st_check(pk_ok, "ext-own cuda wb: real g_nccl_pack owner lifecycle (ok/fail) & upload_cap blocked");
            st_check(kvx_ok, "ext-own cuda wb: g_kvx foreign cleanup/staging/poll/commit/info blocked");
            st_check(poison_ok, "ext-own cuda wb: poisoned teardown quarantines all 13 engine modules & 4 AWQ bufs");
            st_check(cpu_ok && m2_ok && m1_intact && m1_ok &&
                     m2_unloads == exp_m2_u && m1_unloads == exp_m1_u && m2_frees == 2 && m1_frees >= 2,
                     "ext-own cuda wb: exact per-session unload and AWQ free counts with 0 leaks");
        } else {
            ffi_unlock();
            st_check(false, "ext-own cuda wb: failed to resolve r1/r2");
        }
    }
    if (m2) (void)alien_ml_ffi_destroy(m2);
    if (m1) (void)alien_ml_ffi_destroy(m1);
}

static CUfunction g_st_tbf_fail_fn = NULL;
static int g_st_tbf_launches = 0;
static CUresult st_tbf_fake_launch(CUfunction fn, unsigned gx, unsigned gy, unsigned gz,
                                   unsigned bx, unsigned by, unsigned bz, unsigned smem,
                                   CUstream s, void **args, void **ex) {
    (void)gx; (void)gy; (void)gz; (void)bx; (void)by; (void)bz;
    (void)smem; (void)s; (void)args; (void)ex;
    g_st_tbf_launches++;
    return (fn == g_st_tbf_fail_fn) ? (CUresult)700 : CUDA_SUCCESS;
}
static CUresult st_tbf_fake_memset32(CUdeviceptr d, unsigned int v, size_t n, CUstream s) {
    (void)d; (void)v; (void)n; (void)s;
    return CUDA_SUCCESS;
}
static void st_tbe_fast_bwd_mutated_boundary(void) {
    RtState *st = (RtState *)calloc(1, sizeof(*st));
    st_check(st != NULL, "tbe-fast-mut: alloc RtState");
    if (!st) return;
    st->is_cuda = true; st->cu.loaded = true; st->cu.is_mock = false;
    st->cu.stream = (CUstream)(uintptr_t)0x5555u;
    st->cu.cuLaunchKernel = st_tbf_fake_launch;
    st->cu.cuMemsetD32Async = st_tbf_fake_memset32;
    RtTbeFastFns fn; memset(&fn, 0, sizeof(fn));
    fn.owner = (CUfunction)(uintptr_t)0x101u; fn.keys = (CUfunction)(uintptr_t)0x102u;
    fn.hist = (CUfunction)(uintptr_t)0x103u; fn.scan = (CUfunction)(uintptr_t)0x104u;
    fn.scatter = (CUfunction)(uintptr_t)0x105u; fn.heads = (CUfunction)(uintptr_t)0x106u;
    fn.upd4 = (CUfunction)(uintptr_t)0x107u; fn.long4 = (CUfunction)(uintptr_t)0x108u;
    RtSlot sw = {0}, sa = {0}, sd = {0}, sro = {0}, si = {0}, sbo = {0};
    sw.dtype = sa.dtype = sd.dtype = DT_F32; sro.dtype = si.dtype = sbo.dtype = DT_I64;
    sw.dev_ptr = 0x100000u; sa.dev_ptr = 0x200000u; sd.dev_ptr = 0x300000u;
    sro.dev_ptr = 0x400000u; si.dev_ptr = 0x500000u; sbo.dev_ptr = 0x600000u;
    si.numel = 256; /* >= RT_TBF_LONG_MIN (128) => launches both upd4 and long4 */
    RtTbeFastBwdArgs a = { &sw, &sa, &sd, &sro, &si, &sbo, NULL, 1, 1, 32, 64, 0.01f, 1e-6f, 0.0f, 1.0f / 32.0f, 0 };
    RtTbeFastLayout lo; rt_tbe_fast_layout(256, 64, &lo);
    char ec[32], eb[128];
    /* Boundary A: setup kernels succeed, update kernel fails -> mutated must stay false (no over-poison). */
    bool mut = false; g_st_tbf_fail_fn = fn.upd4; g_st_tbf_launches = 0;
    bool ok = rt_tbe_fast_bwd_launch(st, &fn, &lo, &a, (CUdeviceptr)0x700000u, (CUdeviceptr)0x800000u, &mut, ec, eb, sizeof(eb));
    st_check(!ok && !mut && g_st_tbf_launches > 4, "tbe-fast-mut: failure on upd4 after setup keeps mutated=false");
    /* Boundary B: update kernel succeeds, long-run kernel fails -> mutated must be true (poisons session). */
    mut = false; g_st_tbf_fail_fn = fn.long4; g_st_tbf_launches = 0;
    ok = rt_tbe_fast_bwd_launch(st, &fn, &lo, &a, (CUdeviceptr)0x700000u, (CUdeviceptr)0x800000u, &mut, ec, eb, sizeof(eb));
    st_check(!ok && mut, "tbe-fast-mut: failure on long4 after upd4 sets mutated=true");
    /* Boundary C: both succeed -> ok && mutated. */
    mut = false; g_st_tbf_fail_fn = NULL;
    ok = rt_tbe_fast_bwd_launch(st, &fn, &lo, &a, (CUdeviceptr)0x700000u, (CUdeviceptr)0x800000u, &mut, ec, eb, sizeof(eb));
    st_check(ok && mut, "tbe-fast-mut: full fast launch sets mutated=true");
    free(st);
}

int main(int argc, char **argv) {
    if (argc == 3 && strcmp(argv[1], "--dlopen") == 0) return st_dlopen_host(argv[2]);
    if (argc == 3 && strcmp(argv[1], "--dlopen-plan-clean") == 0) return st_dlclose_plan_clean(argv[2]);
    if (argc == 2 && strcmp(argv[1], "--selftest-w32b-only") == 0) {
        fprintf(stderr, "[ERROR] --selftest-w32b-only retired: run tests/ml/m19_w32b_bigo_ffi_test.aln "
                        "(remaining thread/stack checks run in default selftest)\n");
        return 2;
    }
    st_check(alien_ml_ffi_abi_version() == RT_FFI_ABI_VERSION, "ABI version");
    st_check(alien_ml_ffi_create("tpu", 0) == NULL && strstr(alien_ml_ffi_last_error(), "invalid backend") != NULL,
             "unknown backend");
    st_concurrent_session();
    st_bf16_ws_lifecycle();
    st_check(rt_ffi_shampoo_selftest() == 0, "optimizer FFI selftest");
    st_dlpack_race();
    st_shm_verbs_direct_bypass();
    st_dma_rl_guards();
    st_dma_cp_reprepare_keeps_waits();
    st_dma_cp_failed_prepare_and_teardown();
    st_hostred_numa_and_pool();
    st_dma_ar_and_cp_hardening();
    st_session_id_limit();
    st_sigbus();
    st_safetensors_sigbus();
    st_lt_graph_workspace_lease_reclaim();
    st_pr1_runtime_invariants();
    st_alloc_zero_once();
    st_sigbus_race();
    st_sigbus_resethand();
    st_sigbus_async();
    st_fork_exit(false);
    st_fork_exit(true);
    st_fork_child_safetensors_ckpt();
    st_fork_concurrent_ackpt_commit();
    st_fork_sigbus_quiescence();
    st_plan_scratch_multi_session_concurrent();
    st_plan_scratch_oom_safety();
    st_w32b_small_stack_dist_dispatch();
    st_w32b_bcopy_tail_zeroed();
    st_tbe_fast_bwd_mutated_boundary();
    st_multi_session_ext_ownership_cpu();
    const char *cuda = getenv("ALIEN_ML_FFI_SELFTEST_CUDA");
    if (cuda && strcmp(cuda, "1") == 0) {
        st_cuda_mock();
        st_cuda_mock_poison_and_guards();
        st_multi_session_ext_ownership_cuda();
    } else {
        printf("[SKIP] CUDA mock checks: ALIEN_ML_FFI_SELFTEST_CUDA not set\n");
    }
    if (g_st_fail) {
        printf("[FAIL] rt_ffi selftest: %d failed checks\n", g_st_fail);
        return 1;
    }
    printf("[PASS] rt_ffi selftest\n");
    return 0;
}
#endif /* ALIEN_ML_RT_FFI_SELFTEST */
