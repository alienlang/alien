/* In-process shared-library build of the Alien-ML runtime: libalien_ml_rt.so.
 *
 * This file compiles the daemon translation unit itself (alien_ml_rt.c with ALIEN_ML_RT_LIBRARY, which
 * only removes main()), then adds the C ABI declared in rt_ffi_api.h on top of the daemon's own RtState,
 * handle_line dispatcher, BATCH/PLAN executors, rt_op_* kernels and worker pool. No kernel, parser or
 * executor code is duplicated: alien_ml_ffi_rpc answers through the same send_all capture path the SHM ring
 * uses (shm_resp_capture), pointed at the caller's buffer instead of a shared mapping.
 *
 * Build (the flags match rt-build-daemon so results are bit-identical to the daemon):
 *   cc -std=c11 -O3 -march=native -ffp-contract=off -fno-fast-math -Wall -Wextra -Werror \
 *      -fPIC -shared -fvisibility=hidden ext/ml/alien_ml_rt_lib.c \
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

#include "rt_ffi_api.h"

_Static_assert(RT_FFI_F32 == DT_F32 && RT_FFI_F64 == DT_F64 && RT_FFI_I32 == DT_I32 && RT_FFI_U32 == DT_U32 &&
                   RT_FFI_I64 == DT_I64 && RT_FFI_U64 == DT_U64 && RT_FFI_BOOL == DT_BOOL &&
                   RT_FFI_F16 == DT_F16 && RT_FFI_BF16 == DT_BF16 && RT_FFI_U8 == DT_U8,
               "RT_FFI dtype codes must match RtDtype");
_Static_assert(sizeof(RtDLTensor) == 48 && sizeof(RtDLManagedTensor) == 64, "legacy DLPack layout");

/* Request/response scratch for the typed helpers: PLAN_RUN carries at most 2 * RT_PLAN_MAX_IO handles. */
#define RT_FFI_SCRATCH_BYTES ((size_t)(2 * RT_PLAN_MAX_IO + 16) * 24u)

/* Serializes every entry point: the dispatcher and its static scratch are single-threaded by design. */
static pthread_mutex_t g_ffi_mu = PTHREAD_MUTEX_INITIALIZER;
/* The one live in-process runtime, or NULL. */
static RtState *g_ffi_live = NULL;
/* Unique id of the live session (0 when none); never reused, so a stale handle never matches a new session. */
static uint64_t g_ffi_session_id = 0;
static uint64_t g_ffi_next_session_id = 0;
/* Set once SHUTDOWN was processed: the session then only accepts alien_ml_ffi_destroy / alien_ml_ffi_stats. */
static bool g_ffi_closed = false;
/* Private copy of the current alien_ml_ffi_rpc request (the caller's bytes are never parsed in place). */
static char *g_ffi_line = NULL;
static size_t g_ffi_line_cap = 0;
/* Internal request/response buffers of the typed helpers. */
static char *g_ffi_req = NULL;
static char *g_ffi_resp = NULL;
/* Per-thread last error message. */
static _Thread_local char g_ffi_err[512];
/* True while this thread holds g_ffi_mu: the runtime forks its C11 kernel compiler from inside a call. */
static _Thread_local bool g_ffi_in_call = false;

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
enum { FFI_FORK_NONE = 0, FFI_FORK_ABANDONED = 1, FFI_FORK_UNUSABLE = 2 };
static int g_ffi_fork_state = FFI_FORK_NONE;
static pthread_once_t g_ffi_atfork_once = PTHREAD_ONCE_INIT;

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

/* pthread_atfork prepare: holds g_ffi_mu across fork() when no call is in flight, so the child's copy is
 * consistent; never blocks (see above), and is a no-op for the runtime's own compiler fork. */
static void ffi_atfork_prepare(void) {
    g_ffi_fork_held = !g_ffi_in_call && pthread_mutex_trylock(&g_ffi_mu) == 0;
}

/* pthread_atfork parent: releases what prepare took. */
static void ffi_atfork_parent(void) {
    if (g_ffi_fork_held) pthread_mutex_unlock(&g_ffi_mu);
    g_ffi_fork_held = false;
}

/* pthread_atfork child: abandons the inherited runtime (see above). The runtime's own compiler child,
 * forked from inside a call, only execs or _exits and is left untouched. */
static void ffi_atfork_child(void) {
    if (g_ffi_in_call) return;
    if (g_ffi_fork_held) {
        g_ffi_fork_held = false;
        pthread_mutex_unlock(&g_ffi_mu);
    } else {
        /* Another thread held the mutex when this thread's prepare ran (inside a call, or across its own
         * concurrent fork()) and does not exist here: reset it, and refuse every later create because a call
         * may have left the state half-updated. */
        static const pthread_mutex_t fresh = PTHREAD_MUTEX_INITIALIZER;
        memcpy(&g_ffi_mu, &fresh, sizeof(fresh));
        g_ffi_fork_state = FFI_FORK_UNUSABLE;
        g_ffi_line = NULL;
        g_ffi_line_cap = 0;
    }
    if (g_ffi_live != NULL) {
        if (g_ffi_fork_state == FFI_FORK_NONE) g_ffi_fork_state = FFI_FORK_ABANDONED;
        g_ffi_live = NULL;
        g_ffi_session_id = 0;
        g_ffi_closed = false;
        g_wire_st = NULL;
        g_ffi_req = NULL;
        g_ffi_resp = NULL;
    }
}

/* Registers the fork handlers once per process (glibc drops them again if the library is unloaded). */
static void ffi_atfork_register(void) {
    (void)pthread_atfork(ffi_atfork_prepare, ffi_atfork_parent, ffi_atfork_child);
}

/* Library unload: the SIGBUS guard for mmap-backed tables (rt_sigbus_init) installs rt_sigbus_handler
 * process-wide and nothing else removes it, so after dlclose() the disposition would point into unmapped
 * code and the host's next SIGBUS would crash with SIGSEGV instead of reaching its own handler. Restores
 * the disposition the guard replaced, unless something else has been installed since. */
__attribute__((destructor)) static void ffi_lib_unload(void) {
    struct sigaction cur;
    if (sigaction(SIGBUS, NULL, &cur) == 0 && !(cur.sa_flags & SA_SIGINFO) && cur.sa_handler == rt_sigbus_handler) {
        (void)sigaction(SIGBUS, &g_rt_sigbus_prev, NULL);
    }
}

/* Records a formatted message for alien_ml_ffi_last_error() and returns code. */
static int32_t ffi_fail(int32_t code, const char *fmt, ...) __attribute__((format(printf, 2, 3)));
static int32_t ffi_fail(int32_t code, const char *fmt, ...) {
    va_list ap;
    va_start(ap, fmt);
    vsnprintf(g_ffi_err, sizeof(g_ffi_err), fmt, ap);
    va_end(ap);
    return code;
}

/* Locks the runtime and checks that st is the live, open session; returns RT_FFI_OK with the lock held. */
static int32_t ffi_enter(RtFfiState *st, bool allow_closed) {
    g_ffi_err[0] = '\0';
    ffi_lock();
    if (st == NULL || (RtState *)st != g_ffi_live) {
        ffi_unlock();
        return ffi_fail(RT_FFI_E_CLOSED, "ERR_CLOSED not the live in-process runtime");
    }
    if (g_ffi_closed && !allow_closed) {
        ffi_unlock();
        return ffi_fail(RT_FFI_E_CLOSED, "ERR_CLOSED session was shut down");
    }
    return RT_FFI_OK;
}

/* Unlocks and returns rc, so call sites read `return ffi_leave(rc);`. A failed call ends an open CUDA
 * Graph capture, as send_err and the SHM binary frames do (the graph would silently lack its work). */
static int32_t ffi_leave(int32_t rc) {
    if (rc < 0 && g_ffi_live != NULL) (void)rt_cgraph_abort_capture(g_ffi_live);
    ffi_unlock();
    return rc;
}

/* Maps a daemon error code string to the closest RT_FFI_E_* status. */
static int32_t ffi_code_status(const char *code) {
    if (strcmp(code, "ERR_SESSION_POISONED") == 0) return RT_FFI_E_POISONED;
    if (strcmp(code, "ERR_STALE_HANDLE") == 0) return RT_FFI_E_STALE;
    if (strcmp(code, "ERR_OOM") == 0) return RT_FFI_E_OOM;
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

/* Classifies "V1 <id> SHM_INIT|SHM_ENTER|SHM_DETACH" (transport verbs with no meaning in-process). They
 * must never reach handle_line: during a call st->shm_base holds the caller's response buffer, so
 * SHM_ENTER would serve a ring out of it. Tokens split exactly as rt_parse_header3 splits them and the
 * verb is matched before the req_id, so no req_id spelling (for example one zero-padded past 31 digits)
 * gets one through; FFI_SHM_BAD_ID is a req_id handle_line would reject as well. Any other verb,
 * including unknown SHM_* names, is FFI_NOT_SHM and reaches handle_line unchanged. */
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
    bool shm = (tlen[2] == 8 && memcmp(tok[2], "SHM_INIT", 8) == 0) ||
               (tlen[2] == 9 && memcmp(tok[2], "SHM_ENTER", 9) == 0) ||
               (tlen[2] == 10 && memcmp(tok[2], "SHM_DETACH", 10) == 0);
    if (!shm) return FFI_NOT_SHM;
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
    ffi_capture_begin(st, g_ffi_resp, RT_FFI_SCRATCH_BYTES - 1u);
    (void)handle_line(st, -1, line);
    bool overflow = st->shm_resp_overflow;
    size_t n = st->shm_resp_pos;
    ffi_capture_end(st);
    if (overflow) {
        return ffi_fail(RT_FFI_E_OVERFLOW, "ERR_INTERNAL internal response exceeds scratch");
    }
    if (n > 0 && g_ffi_resp[n - 1] == '\n') n--;
    g_ffi_resp[n] = '\0';
    char *r = g_ffi_resp;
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
        char code[64];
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

RT_FFI_API uint32_t alien_ml_ffi_abi_version(void) {
    return RT_FFI_ABI_VERSION;
}

RT_FFI_API const char *alien_ml_ffi_last_error(void) {
    return g_ffi_err;
}

RT_FFI_API uint64_t alien_ml_ffi_session_id(RtFfiState *handle) {
    ffi_lock();
    uint64_t id = (handle != NULL && (RtState *)handle == g_ffi_live) ? g_ffi_session_id : 0u;
    ffi_unlock();
    return id;
}

/* Releases the process-wide registry entries a fork() child inherited from its abandoned runtime (columnar
 * readers, ANN indexes, dynamic embedding tables, batch scratch, process groups), so a runtime created in the
 * child starts empty. They are this process's private copies; NCCL communicators are dropped without calling
 * NCCL (a forked child cannot use the parent's CUDA context). */
static void ffi_fork_drop_inherited(void) {
    pq_cleanup();
    rt_ann_release_all();
    rt_dyn_emb_release_all();
    rt_batch_scratch_free();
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

RT_FFI_API RtFfiState *alien_ml_ffi_create(const char *backend, int32_t threads) {
    g_ffi_err[0] = '\0';
    const char *be = backend ? backend : "auto";
    bool cpu = strcmp(be, "cpu") == 0;
    bool cuda = strcmp(be, "cuda") == 0;
    if (!cpu && !cuda && strcmp(be, "auto") != 0) {
        ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG invalid backend: %.64s", be);
        return NULL;
    }
    (void)pthread_once(&g_ffi_atfork_once, ffi_atfork_register);
    ffi_lock();
    if (g_ffi_live != NULL) {
        ffi_unlock();
        ffi_fail(RT_FFI_E_BUSY, "ERR_BUSY an in-process runtime is already live in this process");
        return NULL;
    }
    if (g_ffi_fork_state == FFI_FORK_UNUSABLE) {
        ffi_unlock();
        ffi_fail(RT_FFI_E_INIT, "ERR_INIT this process was forked while another thread was inside an "
                                "alien_ml_ffi_* call or a concurrent fork(); create the runtime in a freshly "
                                "started process");
        return NULL;
    }
    if (g_ffi_fork_state == FFI_FORK_ABANDONED) {
        ffi_fork_drop_inherited();
        g_ffi_fork_state = FFI_FORK_NONE;
    }
    /* Same device selection as the daemon's main(): ALIEN_ML_DEVICE_ID unless the backend is cpu. */
    int device_id = 0;
    bool device_set = false;
    if (!cpu) {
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
    char errbuf[256] = {0};
    int32_t rc = RT_FFI_OK;
    if (getentropy(&st->handle_seed, sizeof(st->handle_seed)) != 0) {
        rc = ffi_fail(RT_FFI_E_INIT, "ERR_INIT handle namespace: %s", strerror(errno));
    } else {
        st->handle_seed &= RT_HANDLE_GEN_MASK;
        const char *env_det = getenv("ALIEN_ML_DETERMINISTIC");
        st->deterministic = env_det && strcmp(env_det, "1") == 0;
        if (!cpu && !rt_cuda_init(st, cuda || device_set, device_id, errbuf, sizeof(errbuf))) {
            rc = ffi_fail(RT_FFI_E_INIT, "ERR_INIT cuda init failed: %s", errbuf);
        } else if (!rt_setup_cache_dir(st, errbuf, sizeof(errbuf))) {
            rt_cuda_shutdown(st);
            rc = ffi_fail(RT_FFI_E_INIT, "ERR_INIT cache dir failed: %s", errbuf);
        } else if (!rt_create_session_dir(st, errbuf, sizeof(errbuf))) {
            rt_cuda_shutdown(st);
            rc = ffi_fail(RT_FFI_E_INIT, "ERR_INIT session dir failed: %s", errbuf);
        }
    }
    if (rc != RT_FFI_OK) {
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
    g_ffi_req = req;
    g_ffi_resp = resp;
    g_ffi_closed = false;
    g_ffi_live = st;
    g_ffi_session_id = ++g_ffi_next_session_id;
    g_wire_st = st;
    ffi_unlock();
    return (RtFfiState *)st;
}

RT_FFI_API int32_t alien_ml_ffi_destroy(RtFfiState *handle) {
    int32_t rc = ffi_enter(handle, true);
    if (rc != RT_FFI_OK) return rc;
    RtState *st = (RtState *)handle;
    (void)rt_cgraph_abort_capture(st); /* a departed client cannot finish its capture, as in main() */
    rt_cleanup_all(st, -1, -1);
    g_wire_st = NULL;
    g_ffi_live = NULL;
    g_ffi_session_id = 0;
    g_ffi_closed = false;
    free(st);
    free(g_ffi_line);
    g_ffi_line = NULL;
    g_ffi_line_cap = 0;
    free(g_ffi_req);
    free(g_ffi_resp);
    g_ffi_req = NULL;
    g_ffi_resp = NULL;
    return ffi_leave(RT_FFI_OK);
}

RT_FFI_API int32_t alien_ml_ffi_rpc(RtFfiState *handle, const char *cmd, uint64_t cmd_len, char *out, uint64_t out_cap,
                              uint64_t *out_len) {
    if ((cmd == NULL && cmd_len > 0) || out == NULL || out_cap == 0 || out_len == NULL) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG NULL buffer or zero out_cap");
    }
    int32_t rc = ffi_enter(handle, false);
    if (rc != RT_FFI_OK) return rc;
    *out_len = 0; /* caller memory is touched only once the session is known live */
    RtState *st = (RtState *)handle;
    uint32_t cap32 = out_cap > UINT32_MAX ? UINT32_MAX : (uint32_t)out_cap;
    if (cmd_len > (uint64_t)RT_MAX_LINE_BYTES) {
        return ffi_leave(ffi_text_reply(st, out, cap32, "ERR 0 0 ERR_PARSE line exceeds max bytes\n", out_len));
    }
    size_t len = (size_t)cmd_len;
    if (len + 1u > g_ffi_line_cap) {
        size_t ncap = g_ffi_line_cap ? g_ffi_line_cap : 4096u;
        while (ncap < len + 1u) ncap *= 2u;
        char *nb = (char *)realloc(g_ffi_line, ncap);
        if (!nb) {
            return ffi_leave(ffi_text_reply(st, out, cap32, "ERR 0 0 ERR_OOM failed to allocate line buffer\n", out_len));
        }
        g_ffi_line = nb;
        g_ffi_line_cap = ncap;
    }
    char *line = g_ffi_line;
    if (len > 0) memcpy(line, cmd, len);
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
        return ffi_leave(ffi_text_reply(st, out, cap32, bad, out_len));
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
    if (overflow) {
        /* The caller sees a failure, so a capture must not keep the request's work (as the SHM ring). */
        *out_len = rt_shm_text_err(st, (uint8_t *)out, cap32, "ERR 0 0 ERR_INTERNAL response exceeds out_cap\n");
        rc = ffi_fail(RT_FFI_E_OVERFLOW, "ERR_INTERNAL response exceeds out_cap");
    } else {
        *out_len = n;
    }
    if (!cont) {
        g_ffi_closed = true;
        if (rc == RT_FFI_OK) rc = RT_FFI_SHUTDOWN;
    }
    return ffi_leave(rc);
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
        } else if (!from_f64) {
            memmove(s->host_ptr, src, nbytes); /* src may alias runtime memory (a tensor_ptr view) */
        }
    }
    *out_h = h;
    return RT_FFI_OK;
}

RT_FFI_API int32_t alien_ml_ffi_upload(RtFfiState *handle, int32_t dtype, const void *src, int64_t numel, uint64_t *out_h) {
    int32_t rc = ffi_enter(handle, false);
    if (rc != RT_FFI_OK) return rc;
    return ffi_leave(ffi_upload_locked((RtState *)handle, dtype, src, numel, false, out_h));
}

RT_FFI_API int32_t alien_ml_ffi_upload_f32(RtFfiState *handle, const float *src, int64_t numel, uint64_t *out_h) {
    return alien_ml_ffi_upload(handle, RT_FFI_F32, src, numel, out_h);
}

RT_FFI_API int32_t alien_ml_ffi_upload_f32_from_f64(RtFfiState *handle, const double *src, int64_t numel,
                                              uint64_t *out_h) {
    int32_t rc = ffi_enter(handle, false);
    if (rc != RT_FFI_OK) return rc;
    return ffi_leave(ffi_upload_locked((RtState *)handle, RT_FFI_F32, src, numel, true, out_h));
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
        if (rt_cuda_sync(st) != CUDA_SUCCESS) {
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
    rt_sigbus_init();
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
        if (!ffi_host_copy_guarded(FFI_COPY_BYTES, dst, s->host_ptr, nbytes)) return ffi_mmap_fault(false);
    } else {
        memcpy(dst, s->host_ptr, nbytes);
    }
    return RT_FFI_OK;
}

RT_FFI_API int32_t alien_ml_ffi_write(RtFfiState *handle, uint64_t h, const void *src, uint64_t nbytes) {
    int32_t rc = ffi_enter(handle, false);
    if (rc != RT_FFI_OK) return rc;
    RtState *st = (RtState *)handle;
    rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s) return ffi_leave(ffi_fail(RT_FFI_E_STALE, "ERR_STALE_HANDLE stale handle"));
    if (nbytes != (uint64_t)s->nbytes) {
        return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG write of %" PRIu64 " bytes into a %zu-byte tensor",
                                  nbytes, s->nbytes));
    }
    if (src == NULL && nbytes > 0) return ffi_leave(ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG NULL src"));
    if (s->is_mmap && !s->mmap_writable) {
        return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_INVALID_ARG tensor is a read-only mapping"));
    }
    if (nbytes == 0) return ffi_leave(RT_FFI_OK);
    if (s->is_cuda) {
        if (st->cu.is_capturing && !rt_cuda_upload_capturable((size_t)nbytes)) {
            return ffi_leave(ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_CAPTURE %s", RT_CGRAPH_NO_UPLOAD));
        }
        if (rt_cuda_upload_bytes_cap_safe(st, s->dev_ptr, src, (size_t)nbytes) != CUDA_SUCCESS) {
            if (st->poisoned) {
                return ffi_leave(ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED cuMemcpyHtoD_v2 failed"));
            }
            return ffi_leave(ffi_fail(RT_FFI_E_CUDA, "ERR_CUDA cuMemcpyHtoD_v2 failed"));
        }
    } else if (s->is_mmap) {
        /* A shared file mapping faults once its backing file was truncated or the disk is full. */
        if (!ffi_host_copy_guarded(FFI_MOVE_BYTES, s->host_ptr, src, (size_t)nbytes)) {
            return ffi_leave(ffi_mmap_fault(true));
        }
    } else {
        memmove(s->host_ptr, src, (size_t)nbytes); /* src may be a view of this very tensor */
    }
    return ffi_leave(RT_FFI_OK);
}

RT_FFI_API int32_t alien_ml_ffi_download(RtFfiState *handle, uint64_t h, void *dst, uint64_t dst_cap, uint64_t *out_nbytes) {
    int32_t rc = ffi_enter(handle, false);
    if (rc != RT_FFI_OK) return rc;
    if (out_nbytes) *out_nbytes = 0;
    RtState *st = (RtState *)handle;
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
    int32_t rc = ffi_enter(handle, false);
    if (rc != RT_FFI_OK) return rc;
    if (out_numel) *out_numel = 0;
    RtState *st = (RtState *)handle;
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

/* Fills a validated view of slot s (shared by tensor_view, tensor_ptr and dlpack_export). */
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
    v->read_only = (s->is_mmap && !s->mmap_writable) ? 1 : 0;
}

RT_FFI_API int32_t alien_ml_ffi_tensor_view(RtFfiState *handle, uint64_t h, RtFfiTensorView *out) {
    if (out == NULL) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG NULL view");
    int32_t rc = ffi_enter(handle, false);
    if (rc != RT_FFI_OK) return rc;
    RtState *st = (RtState *)handle;
    RtSlot *s = NULL;
    rc = ffi_lookup_for_read(st, h, &s);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    ffi_fill_view(st, s, h, out);
    return ffi_leave(RT_FFI_OK);
}

RT_FFI_API const void *alien_ml_ffi_tensor_ptr(RtFfiState *handle, uint64_t h, int32_t *out_dtype, int64_t *out_numel) {
    RtFfiTensorView v;
    if (alien_ml_ffi_tensor_view(handle, h, &v) != RT_FFI_OK) return NULL;
    if (v.device_type != RT_FFI_DEVICE_CPU) {
        ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_UNSUPPORTED_BACKEND tensor lives on a CUDA device; use alien_ml_ffi_tensor_view");
        return NULL;
    }
    if (out_dtype) *out_dtype = v.dtype;
    if (out_numel) *out_numel = v.numel;
    return v.data;
}

/* DLPack descriptor plus its shape storage in one allocation; the deleter frees exactly this block. */
typedef struct {
    RtDLManagedTensor mt;
    int64_t shape[8];
} RtFfiDLBlock;

/* Frees one exported descriptor; never touches the runtime, so it is safe after alien_ml_ffi_destroy. */
static void ffi_dl_deleter(RtDLManagedTensor *self) {
    free(self);
}

RT_FFI_API int32_t alien_ml_ffi_dlpack_export(RtFfiState *handle, uint64_t h, int32_t ndim, const int64_t *shape,
                                        RtDLManagedTensor **out) {
    if (out == NULL) return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG NULL out");
    if (ndim < 0 || ndim > 8 || (shape == NULL && ndim > 1)) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG ndim must be 0..8 (NULL shape needs ndim 0 or 1)");
    }
    RtFfiTensorView v;
    int32_t rc = alien_ml_ffi_tensor_view(handle, h, &v);
    if (rc != RT_FFI_OK) return rc;
    *out = NULL;
    static const RtDLDataType dl_types[] = {
        {2, 32, 1}, {2, 64, 1}, {0, 32, 1}, {1, 32, 1}, {0, 64, 1},
        {1, 64, 1}, {6, 8, 1},  {2, 16, 1}, {4, 16, 1}, {1, 8, 1},
    };
    _Static_assert(sizeof(dl_types) / sizeof(dl_types[0]) == (size_t)DT_U8 + 1u, "one DLPack type per RtDtype");
    if (v.dtype < 0 || v.dtype > (int32_t)DT_U8) return ffi_fail(RT_FFI_E_DTYPE, "ERR_BAD_DTYPE unknown dtype");
    /* Legacy DLManagedTensor has no read-only flag, so a consumer could write through a PROT_READ mapping. */
    if (v.read_only) {
        return ffi_fail(RT_FFI_E_UNSUPPORTED, "ERR_INVALID_ARG read-only mappings cannot be exported as DLPack");
    }
    int64_t prod = 1;
    int64_t dims[8];
    for (int32_t i = 0; i < ndim; ++i) {
        dims[i] = shape ? shape[i] : v.numel;
        if (dims[i] < 0 || __builtin_mul_overflow(prod, dims[i], &prod)) {
            return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG negative or overflowing shape");
        }
    }
    if (prod != v.numel) {
        return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG shape product %" PRId64 " != numel %" PRId64, prod, v.numel);
    }
    /* strides == NULL tells the consumer to derive compact row-major strides from the shape, which PyTorch
     * and NumPy do with max(dim, 1). A zero dimension lets the product be 0 while such a stride overflows
     * (shape [0, 2^62, 2^62]): no consumer can represent that tensor (PyTorch raises after taking the
     * capsule), so refuse every shape whose compact byte strides do not fit in int64. */
    int64_t stride = v.elem_bytes;
    for (int32_t i = ndim - 1; i > 0; --i) {
        if (__builtin_mul_overflow(stride, dims[i] > 1 ? dims[i] : 1, &stride)) {
            return ffi_fail(RT_FFI_E_INVAL, "ERR_INVALID_ARG compact strides of the shape overflow int64");
        }
    }
    RtFfiDLBlock *b = (RtFfiDLBlock *)calloc(1, sizeof(RtFfiDLBlock));
    if (!b) return ffi_fail(RT_FFI_E_OOM, "ERR_OOM DLPack descriptor allocation failed");
    for (int32_t i = 0; i < ndim; ++i) b->shape[i] = dims[i];
    b->mt.dl_tensor.data = v.device_type == RT_FFI_DEVICE_CPU ? (void *)v.data : (void *)(uintptr_t)v.dev_ptr;
    b->mt.dl_tensor.device.device_type = v.device_type;
    b->mt.dl_tensor.device.device_id = v.device_id;
    b->mt.dl_tensor.ndim = ndim;
    b->mt.dl_tensor.dtype = dl_types[v.dtype];
    b->mt.dl_tensor.shape = ndim > 0 ? b->shape : NULL;
    b->mt.dl_tensor.strides = NULL;
    b->mt.dl_tensor.byte_offset = 0;
    b->mt.manager_ctx = b;
    b->mt.deleter = ffi_dl_deleter;
    *out = &b->mt;
    return RT_FFI_OK;
}

RT_FFI_API int32_t alien_ml_ffi_free(RtFfiState *handle, uint64_t h) {
    int32_t rc = ffi_enter(handle, false);
    if (rc != RT_FFI_OK) return rc;
    RtState *st = (RtState *)handle;
    rc = ffi_check_poison(st);
    if (rc != RT_FFI_OK) return ffi_leave(rc);
    /* Same order as the FREE verb in handle_line. */
    if (rt_dyn_emb_try_free(st, h)) return ffi_leave(RT_FFI_OK);
    if (!rt_lookup_handle(st, h)) return ffi_leave(ffi_fail(RT_FFI_E_STALE, "ERR_STALE_HANDLE stale handle"));
    rt_free_slot_idx(st, rt_handle_slot(h));
    if (st->poisoned) {
        return ffi_leave(ffi_fail(RT_FFI_E_POISONED, "ERR_SESSION_POISONED cuStreamSynchronize failed during free"));
    }
    return ffi_leave(RT_FFI_OK);
}

RT_FFI_API int32_t alien_ml_ffi_stats(RtFfiState *handle, int64_t *active_handles, int64_t *active_bytes,
                                int64_t *active_blobs) {
    int32_t rc = ffi_enter(handle, true);
    if (rc != RT_FFI_OK) return rc;
    RtState *st = (RtState *)handle;
    if (active_handles) *active_handles = st->active_handles;
    if (active_bytes) *active_bytes = (int64_t)st->active_bytes;
    if (active_blobs) *active_blobs = st->active_blobs;
    return ffi_leave(RT_FFI_OK);
}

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
    int32_t rc = ffi_enter(handle, false);
    if (rc != RT_FFI_OK) return rc;
    RtState *st = (RtState *)handle;
    *n_out = 0;
    /* Refuse a too-small output buffer before running: the run would allocate outputs the caller could
     * never learn (or free) and would consume donated inputs. */
    RtCompiledPlan *pl = (plan_id >= INT_MIN && plan_id <= INT_MAX) ? rt_plan_lookup(st, (int)plan_id) : NULL;
    if (pl != NULL && pl->n_outputs > out_cap) {
        *n_out = pl->n_outputs;
        return ffi_leave(ffi_fail(RT_FFI_E_OVERFLOW, "ERR_TOO_LARGE plan has %d outputs, out_cap is %d",
                                  pl->n_outputs, (int)out_cap));
    }
    char *req = g_ffi_req;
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
    int32_t rc = ffi_enter(handle, false);
    if (rc != RT_FFI_OK) return rc;
    RtState *st = (RtState *)handle;
    char *req = g_ffi_req;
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
    int32_t rc = ffi_enter(handle, false);
    if (rc != RT_FFI_OK) return rc;
    RtState *st = (RtState *)handle;
    char *req = g_ffi_req;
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

#ifdef ALIEN_ML_RT_FFI_SELFTEST
/* Standalone C self-test of the in-process ABI (built as an executable, not part of the library):
 *   cc ... -DALIEN_ML_RT_FFI_SELFTEST ext/ml/alien_ml_rt_lib.c -o rt_ffi_selftest -pthread -ldl -lm
 * tests/ml/m13_ffi_inproc_rt_test.aln builds it with -O3, ASan+UBSan and TSan. It checks the lifecycle,
 * every typed helper, protocol and error paths, concurrent callers, and active_handles == 0. */

static int g_st_fail = 0;
/* Session id of the previous round, to check ids are never reused. */
static uint64_t g_st_last_sid = 0;

/* Records one failed expectation without stopping, so a run reports every broken check. */
static void st_check(bool ok, const char *what) {
    if (!ok) {
        fprintf(stderr, "[FAIL] %s (last_error=%s)\n", what, alien_ml_ffi_last_error());
        g_st_fail++;
    }
}

/* Sends one V1 line and returns the response length; the response is NUL-terminated in out. */
static int32_t st_rpc(RtFfiState *st, const char *line, char *out, size_t cap, uint64_t *n) {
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

/* Maps a 16-float file through TBE_MMAP_OPEN (writable or read-only) and returns the handle; *path keeps the
 * file name for unlink. */
static uint64_t st_map_fixture(RtFfiState *st, char *path, size_t cap, bool writable) {
    const char *tmpdir = getenv("TMPDIR");
    snprintf(path, cap, "%s/rt_ffi_trunc_XXXXXX", (tmpdir && tmpdir[0] == '/') ? tmpdir : "/tmp");
    float w[16];
    for (int i = 0; i < 16; ++i) w[i] = (float)i;
    int fd = mkstemp(path);
    st_check(fd >= 0 && write(fd, w, sizeof(w)) == (ssize_t)sizeof(w), "create a mapping fixture");
    if (fd >= 0) close(fd);
    char mline[PATH_MAX + 64];
    snprintf(mline, sizeof(mline), "V1 14 TBE_MMAP_OPEN %s f32 16 %d", path, writable ? 1 : 0);
    return st_op(st, mline);
}

/* After the backing files of mmap tables are truncated, every typed copy out of (or into) them must fail with
 * RT_FFI_E_RPC "ERR_IO ..." (the SIGBUS guard caught the fault) instead of killing the process. */
static void st_mmap_truncated(RtFfiState *st) {
    char ro[PATH_MAX], rw[PATH_MAX], out[64];
    uint64_t hro = st_map_fixture(st, ro, sizeof(ro), false), hrw = st_map_fixture(st, rw, sizeof(rw), true);
    float y[16];
    double yd[16];
    int64_t got = 0;
    uint64_t nb = 0, n = 0;
    st_check(alien_ml_ffi_download_f32(st, hro, y, 16, &got) == RT_FFI_OK && got == 16 && y[15] == 15.0f &&
                 alien_ml_ffi_write(st, hrw, y, sizeof(y)) == RT_FFI_OK,
             "copies of intact mappings");
    st_check(truncate(ro, 0) == 0 && truncate(rw, 0) == 0, "truncate the mapped files");
    st_check(alien_ml_ffi_download(st, hro, y, sizeof(y), &nb) == RT_FFI_E_RPC &&
                 strncmp(alien_ml_ffi_last_error(), "ERR_IO ", 7) == 0,
             "download of a truncated mapping fails with ERR_IO");
    st_check(alien_ml_ffi_download_f32(st, hro, y, 16, &got) == RT_FFI_E_RPC &&
                 strncmp(alien_ml_ffi_last_error(), "ERR_IO ", 7) == 0,
             "download_f32 of a truncated mapping fails with ERR_IO");
    st_check(alien_ml_ffi_download_f32_as_f64(st, hro, yd, 16, &got) == RT_FFI_E_RPC &&
                 strncmp(alien_ml_ffi_last_error(), "ERR_IO ", 7) == 0,
             "download_f32_as_f64 of a truncated mapping fails with ERR_IO");
    st_check(alien_ml_ffi_write(st, hrw, y, sizeof(y)) == RT_FFI_E_RPC &&
                 strncmp(alien_ml_ffi_last_error(), "ERR_IO ", 7) == 0,
             "write into a truncated shared mapping fails with ERR_IO");
    st_check(st_rpc(st, "V1 15 PING", out, sizeof(out), &n) == RT_FFI_OK && strcmp(out, "OK 15 PONG\n") == 0,
             "the session keeps working after caught SIGBUS faults");
    st_check(alien_ml_ffi_free(st, hro) == RT_FFI_OK && alien_ml_ffi_free(st, hrw) == RT_FFI_OK,
             "free the truncated mappings");
    unlink(ro);
    unlink(rw);
}

/* Exercises one full session: protocol, typed helpers, error paths, and leak accounting. */
static void st_session(int round) {
    RtFfiState *st = alien_ml_ffi_create("cpu", round == 1 ? 2 : 0);
    st_check(st != NULL, "alien_ml_ffi_create(cpu)");
    if (!st) return;
    st_check(alien_ml_ffi_create("cpu", 0) == NULL && strstr(alien_ml_ffi_last_error(), "ERR_BUSY") != NULL,
             "second live runtime is refused with ERR_BUSY");
    char out[4096];
    uint64_t n = 0;
    st_check(st_rpc(st, "V1 7 PING\n", out, sizeof(out), &n) == RT_FFI_OK && strcmp(out, "OK 7 PONG\n") == 0,
             "PING round trip");
    st_check(st_rpc(st, "V1 8 SHM_INIT", out, sizeof(out), &n) == RT_FFI_OK &&
                 strncmp(out, "ERR 8 0 ERR_UNSUPPORTED ", 24) == 0,
             "SHM_INIT is refused in-process");
    st_check(alien_ml_ffi_rpc(st, "V1 9 PING\r", 10, out, sizeof(out), &n) == RT_FFI_OK &&
                 n == strlen("ERR 0 0 ERR_PARSE CR not allowed\n") && memcmp(out, "ERR 0 0 ERR_PARSE CR", 20) == 0,
             "CR framing error text matches the SHM ring");
    st_check(alien_ml_ffi_rpc(st, "V1 9 PI\0NG", 10, out, sizeof(out), &n) == RT_FFI_OK &&
                 memcmp(out, "ERR 0 0 ERR_PARSE NUL", 21) == 0,
             "NUL framing error");
    st_check(alien_ml_ffi_rpc(st, "V1 10 INFO", 10, out, 8, &n) == RT_FFI_E_OVERFLOW && n <= 8,
             "short out_cap reports overflow");
    st_check(alien_ml_ffi_rpc(st, "V1 10 PING", 10, NULL, 8, &n) == RT_FFI_E_INVAL, "NULL out is rejected");
    st_check(alien_ml_ffi_rpc(st, "V1 9 PING\r", 10, out, 8, &n) == RT_FFI_E_OVERFLOW && n == 8,
             "truncated framing error reports overflow, not success");
    st_check(st_rpc(st, "V1 11 SHM_BOGUS", out, sizeof(out), &n) == RT_FFI_OK && strncmp(out, "ERR 11 ", 7) == 0 &&
                 strstr(out, "ERR_UNSUPPORTED") == NULL,
             "unknown SHM_* verbs reach the dispatcher");
    st_check(st_rpc(st, "V1 12 SHM_DETACH", out, sizeof(out), &n) == RT_FFI_OK &&
                 strncmp(out, "ERR 12 0 ERR_UNSUPPORTED ", 25) == 0,
             "SHM_DETACH is refused in-process");
    st_check(st_rpc(st, "V1 0000000000000000000000000000000000000013 SHM_ENTER", out, sizeof(out), &n) == RT_FFI_OK &&
                 strncmp(out, "ERR 13 0 ERR_UNSUPPORTED ", 25) == 0,
             "a zero-padded req_id does not let SHM_ENTER reach the dispatcher");
    uint64_t sid = alien_ml_ffi_session_id(st);
    st_check(sid != 0 && sid != g_st_last_sid, "session id is live and never reused");
    g_st_last_sid = sid;
    st_check(st_rpc(st, "garbage", out, sizeof(out), &n) == RT_FFI_OK && strncmp(out, "ERR 0 0 ERR_PARSE", 17) == 0,
             "malformed line answered with ERR_PARSE");

    /* Typed upload/download and zero-copy views. */
    float x[48], y[48];
    for (int i = 0; i < 48; ++i) x[i] = (float)i * 0.25f - 3.0f;
    uint64_t hx = 0;
    int64_t got = 0;
    st_check(alien_ml_ffi_upload_f32(st, x, 48, &hx) == RT_FFI_OK && hx != 0, "upload_f32");
    st_check(alien_ml_ffi_download_f32(st, hx, y, 48, &got) == RT_FFI_OK && got == 48 && memcmp(x, y, sizeof(x)) == 0,
             "download_f32 round trip");
    st_check(alien_ml_ffi_download_f32(st, hx, y, 47, &got) == RT_FFI_E_OVERFLOW && got == 48, "short f32 dst overflows");
    double xd[48];
    st_check(alien_ml_ffi_download_f32_as_f64(st, hx, xd, 48, &got) == RT_FFI_OK && xd[5] == (double)x[5],
             "download_f32_as_f64 widens exactly");
    uint64_t hxd = 0;
    st_check(alien_ml_ffi_upload_f32_from_f64(st, xd, 48, &hxd) == RT_FFI_OK, "upload_f32_from_f64");
    int32_t dt = -1;
    int64_t numel = 0;
    const float *px = (const float *)alien_ml_ffi_tensor_ptr(st, hxd, &dt, &numel);
    st_check(px != NULL && dt == RT_FFI_F32 && numel == 48 && memcmp(px, x, sizeof(x)) == 0,
             "tensor_ptr is a zero-copy view of the narrowed upload");
    RtFfiTensorView v;
    st_check(alien_ml_ffi_tensor_view(st, hx, &v) == RT_FFI_OK && v.nbytes == 192 && v.elem_bytes == 4 &&
                 v.device_type == RT_FFI_DEVICE_CPU && v.handle == hx,
             "tensor_view fields");
    int64_t shp[2] = {6, 8};
    RtDLManagedTensor *mt = NULL;
    st_check(alien_ml_ffi_dlpack_export(st, hx, 2, shp, &mt) == RT_FFI_OK && mt && mt->dl_tensor.ndim == 2 &&
                 mt->dl_tensor.shape[1] == 8 && mt->dl_tensor.dtype.code == 2 && mt->dl_tensor.dtype.bits == 32 &&
                 mt->dl_tensor.data == v.data,
             "DLPack export");
    if (mt) mt->deleter(mt);
    int64_t bad_shp[2] = {5, 8};
    st_check(alien_ml_ffi_dlpack_export(st, hx, 2, bad_shp, &mt) == RT_FFI_E_INVAL && mt == NULL,
             "DLPack shape mismatch is rejected");
    st_check(alien_ml_ffi_dlpack_export(st, hx, 2, NULL, &mt) == RT_FFI_E_INVAL, "NULL shape with ndim 2");
    uint64_t hs1 = 0;
    st_check(alien_ml_ffi_upload_f32(st, x, 1, &hs1) == RT_FFI_OK &&
                 alien_ml_ffi_dlpack_export(st, hs1, 0, NULL, &mt) == RT_FFI_OK && mt && mt->dl_tensor.ndim == 0 &&
                 mt->dl_tensor.shape == NULL,
             "0-D DLPack scalar export");
    if (mt) mt->deleter(mt);
    st_check(alien_ml_ffi_free(st, hs1) == RT_FFI_OK, "free scalar");
    {
        const char *tmpdir = getenv("TMPDIR");
        char pbuf[PATH_MAX];
        snprintf(pbuf, sizeof(pbuf), "%s/rt_ffi_selftest_XXXXXX", (tmpdir && tmpdir[0] == '/') ? tmpdir : "/tmp");
        int fd = mkstemp(pbuf);
        st_check(fd >= 0 && write(fd, x, 64) == 64, "create read-only mapping fixture");
        if (fd >= 0) close(fd);
        char mline[PATH_MAX + 64];
        snprintf(mline, sizeof(mline), "V1 13 TBE_MMAP_OPEN %s f32 16", pbuf);
        uint64_t hm = st_op(st, mline);
        RtFfiTensorView mv;
        st_check(alien_ml_ffi_tensor_view(st, hm, &mv) == RT_FFI_OK && mv.read_only == 1, "mmap view is read-only");
        st_check(alien_ml_ffi_dlpack_export(st, hm, 1, NULL, &mt) == RT_FFI_E_UNSUPPORTED && mt == NULL,
                 "read-only mapping is not exported as writable DLPack");
        st_check(alien_ml_ffi_write(st, hm, x, 64) == RT_FFI_E_UNSUPPORTED, "write into read-only mapping");
        st_check(alien_ml_ffi_free(st, hm) == RT_FFI_OK, "free mapping");
        unlink(pbuf);
    }
    st_mmap_truncated(st);
    float z[48];
    memset(z, 0, sizeof(z));
    st_check(alien_ml_ffi_write(st, hxd, z, sizeof(z)) == RT_FFI_OK && px[7] == 0.0f, "in-place write");
    st_check(alien_ml_ffi_write(st, hxd, z, 4) == RT_FFI_E_INVAL, "short write is rejected");
    st_check(alien_ml_ffi_write(st, hx, alien_ml_ffi_tensor_ptr(st, hx, NULL, NULL), sizeof(x)) == RT_FFI_OK &&
                 alien_ml_ffi_download_f32(st, hx, y, 48, &got) == RT_FFI_OK && memcmp(x, y, sizeof(x)) == 0,
             "self-aliasing write is a no-op");
    st_check(alien_ml_ffi_upload(st, 42, x, 1, &hx) == RT_FFI_E_DTYPE, "unknown dtype code");
    uint64_t he = 0;
    st_check(alien_ml_ffi_upload(st, RT_FFI_U8, NULL, 0, &he) == RT_FFI_OK, "zero-element upload");
    uint64_t nb = 99;
    st_check(alien_ml_ffi_download(st, he, NULL, 0, &nb) == RT_FFI_OK && nb == 0, "zero-element download");
    st_check(alien_ml_ffi_free(st, he) == RT_FFI_OK, "free zero-element tensor");
    st_check(alien_ml_ffi_free(st, he) == RT_FFI_E_STALE, "double free is stale");
    st_check(alien_ml_ffi_download(st, he, y, sizeof(y), &nb) == RT_FFI_E_STALE, "download of a freed handle");
    st_check(alien_ml_ffi_tensor_ptr(st, he, NULL, NULL) == NULL, "tensor_ptr of a freed handle");

    /* Plans through the RPC and the typed PLAN_RUN helper. */
    uint64_t pid = st_op(st, "V1 20 PLAN_CREATE_INLINE INPUTS 2;OUTPUTS 1 1;NOPS 2;EW_BINARY add p:0 p:1;EW_UNARY relu r:0");
    uint64_t ins[2] = {hx, hxd}, outs[4] = {0};
    int32_t nout = 0;
    st_check(alien_ml_ffi_plan_run(st, (int64_t)pid, ins, 2, NULL, 0, outs, 4, &nout) == RT_FFI_OK && nout == 1,
             "plan_run");
    st_check(alien_ml_ffi_download_f32(st, outs[0], y, 48, &got) == RT_FFI_OK && y[0] == 0.0f && y[47] == x[47],
             "plan output relu(x + 0)");
    st_check(alien_ml_ffi_free(st, outs[0]) == RT_FFI_OK, "free plan output");
    st_check(alien_ml_ffi_plan_run(st, (int64_t)pid, ins, 1, NULL, 0, outs, 4, &nout) == RT_FFI_E_RPC &&
                 strstr(alien_ml_ffi_last_error(), "input count") != NULL,
             "plan_run input count mismatch is reported");
    int64_t ah0 = -1;
    alien_ml_ffi_stats(st, &ah0, NULL, NULL);
    uint64_t don[1] = {hxd};
    int64_t ah1 = -1;
    st_check(alien_ml_ffi_plan_run(st, (int64_t)pid, ins, 2, don, 1, outs, 0, &nout) == RT_FFI_E_OVERFLOW &&
                 nout == 1 && alien_ml_ffi_stats(st, &ah1, NULL, NULL) == RT_FFI_OK && ah1 == ah0 &&
                 alien_ml_ffi_tensor_view(st, hxd, &v) == RT_FFI_OK,
             "too-small plan_run output buffer reports the count without running or consuming donations");
    char line[256];
    snprintf(line, sizeof(line), "V1 21 PLAN_FREE %" PRIu64, pid);
    st_check(st_rpc(st, line, out, sizeof(out), &n) == RT_FFI_OK && strncmp(out, "OK 21", 5) == 0, "PLAN_FREE");

    /* Paged attention decode step: K/V append + attention, 1 sequence, GQA 2:1, block size 4, head dim 8. */
    uint64_t kp = st_op(st, "V1 30 KV_POOL_ALLOC f32 2 1 4 8");
    uint64_t vp = st_op(st, "V1 31 KV_POOL_ALLOC f32 2 1 4 8");
    float kn[8], vn[8], q[16];
    for (int i = 0; i < 8; ++i) {
        kn[i] = 0.1f * (float)i;
        vn[i] = 1.0f + (float)i;
    }
    for (int i = 0; i < 16; ++i) q[i] = 0.05f * (float)i;
    int32_t bt[2] = {0, 1}, ql[1] = {1}, sl[1] = {1}, sm[2] = {0, 0};
    uint64_t hs[RT_FFI_PA_NHANDLES] = {0}, hy = 0;
    alien_ml_ffi_upload_f32(st, q, 16, &hs[RT_FFI_PA_Q]);
    hs[RT_FFI_PA_K_POOL] = kp;
    hs[RT_FFI_PA_V_POOL] = vp;
    alien_ml_ffi_upload(st, RT_FFI_I32, bt, 2, &hs[RT_FFI_PA_BLOCK_TABLE]);
    alien_ml_ffi_upload(st, RT_FFI_I32, ql, 1, &hs[RT_FFI_PA_Q_LENS]);
    alien_ml_ffi_upload(st, RT_FFI_I32, sl, 1, &hs[RT_FFI_PA_SEQ_LENS]);
    alien_ml_ffi_upload_f32(st, kn, 8, &hs[RT_FFI_PA_K_NEW]);
    alien_ml_ffi_upload_f32(st, vn, 8, &hs[RT_FFI_PA_V_NEW]);
    alien_ml_ffi_upload(st, RT_FFI_I32, sm, 2, &hs[RT_FFI_PA_SLOT_MAP]);
    st_check(alien_ml_ffi_paged_attn_step(st, hs, 1, 1, 2, 1, 2, 1, 0.35355339, &hy) == RT_FFI_OK, "paged_attn_step");
    float pa[16];
    st_check(alien_ml_ffi_download_f32(st, hy, pa, 16, &got) == RT_FFI_OK && got == 16 && pa[0] == vn[0] && pa[15] == vn[7],
             "single-token attention returns V");
    st_check(alien_ml_ffi_free(st, hy) == RT_FFI_OK, "free attention output");
    st_check(alien_ml_ffi_paged_attn_step(st, hs, 1, 1, 3, 1, 2, 1, 0.5, &hy) == RT_FFI_E_RPC,
             "bad head count is reported");
    for (int i = 0; i < RT_FFI_PA_NHANDLES; ++i) {
        if (i != RT_FFI_PA_K_POOL && i != RT_FFI_PA_V_POOL) alien_ml_ffi_free(st, hs[i]);
    }

    /* Quantized GEMM step. */
    float w[4 * 64], a[2 * 64];
    for (int i = 0; i < 4 * 64; ++i) w[i] = (float)((i * 7) % 13) * 0.1f - 0.6f;
    for (int i = 0; i < 2 * 64; ++i) a[i] = (float)((i * 5) % 11) * 0.1f - 0.5f;
    uint64_t hw = 0, ha = 0, hq = 0;
    alien_ml_ffi_upload_f32(st, w, 4 * 64, &hw);
    alien_ml_ffi_upload_f32(st, a, 2 * 64, &ha);
    snprintf(line, sizeof(line), "V1 40 QUANT_PACK_W q8_0 %" PRIu64 " 4 64 0", hw);
    uint64_t qw = st_op(st, line);
    snprintf(line, sizeof(line), "V1 41 QUANT_PACK_S q8_0 %" PRIu64 " 4 64 0", hw);
    uint64_t qs = st_op(st, line);
    st_check(alien_ml_ffi_qgemm_step(st, "q8_0", ha, qw, qs, 2, 4, 64, &hq) == RT_FFI_OK, "qgemm_step");
    float qo[8];
    st_check(alien_ml_ffi_download_f32(st, hq, qo, 8, &got) == RT_FFI_OK && got == 8, "qgemm output");
    double ref = 0.0;
    for (int k = 0; k < 64; ++k) ref += (double)a[k] * (double)w[k];
    st_check(fabs((double)qo[0] - ref) < 0.05, "qgemm approximates the f32 dot product");
    st_check(alien_ml_ffi_qgemm_step(st, "q8 0", ha, qw, qs, 2, 4, 64, &hq) == RT_FFI_E_INVAL, "mode with a space");
    uint64_t list[] = {hw, ha, qw, qs, hq, kp, vp, hx, hxd};
    for (size_t i = 0; i < sizeof(list) / sizeof(list[0]); ++i) {
        st_check(alien_ml_ffi_free(st, list[i]) == RT_FFI_OK, "free typed-helper tensors");
    }

    /* Concurrent callers on one session (the TSan build checks the mutex discipline). */
    pthread_t th[4];
    StWorker ws[4];
    for (int t = 0; t < 4; ++t) {
        ws[t].st = st;
        ws[t].tid = t;
        ws[t].iters = 150;
        ws[t].errors = 0;
        pthread_create(&th[t], NULL, st_worker, &ws[t]);
    }
    int werr = 0;
    for (int t = 0; t < 4; ++t) {
        pthread_join(th[t], NULL);
        werr += ws[t].errors;
    }
    st_check(werr == 0, "concurrent callers see consistent results");

    int64_t ah = -1, ab = -1, abl = -1;
    st_check(alien_ml_ffi_stats(st, &ah, &ab, &abl) == RT_FFI_OK, "stats");
    st_check(ah == 0 && ab == 0 && abl == 0, "active_handles == 0 before destroy");
    if (round == 2) {
        st_check(st_rpc(st, "V1 99 SHUTDOWN", out, sizeof(out), &n) == RT_FFI_SHUTDOWN &&
                     strcmp(out, "OK 99 BYE\n") == 0,
                 "SHUTDOWN acknowledged");
        st_check(st_rpc(st, "V1 100 PING", out, sizeof(out), &n) == RT_FFI_E_CLOSED, "calls after SHUTDOWN");
        st_check(alien_ml_ffi_upload_f32(st, x, 1, &hx) == RT_FFI_E_CLOSED, "typed calls after SHUTDOWN");
    }
    st_check(alien_ml_ffi_destroy(st) == RT_FFI_OK, "destroy");
    st_check(alien_ml_ffi_destroy(st) == RT_FFI_E_CLOSED, "double destroy is refused");
    st_check(alien_ml_ffi_session_id(st) == 0, "destroyed session has id 0");
    st_check(alien_ml_ffi_rpc(st, "V1 1 PING", 9, out, sizeof(out), &n) == RT_FFI_E_CLOSED, "use after destroy");
    printf("[INFO] round %d: live before destroy: handles=%" PRId64 " bytes=%" PRId64 " blobs=%" PRId64 "\n",
           round, ah, ab, abl);
}

/* Monotonic nanoseconds for the in-process latency probe. */
static int64_t st_now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (int64_t)ts.tv_sec * 1000000000 + ts.tv_nsec;
}

/* Reports the raw C cost of one in-process V1 call and of one typed upload + free (no Alien, no IPC). */
static void st_bench(void) {
#if defined(RT_HAS_ASAN) || defined(RT_HAS_TSAN)
    const int iters = 2000;
#else
    const int iters = 200000;
#endif
    RtFfiState *st = alien_ml_ffi_create("cpu", 0);
    st_check(st != NULL, "bench create");
    if (!st) return;
    char out[256];
    uint64_t n = 0, h = 0;
    float x[64] = {0};
    int64_t t0 = st_now_ns();
    for (int i = 0; i < iters; ++i) (void)alien_ml_ffi_rpc(st, "V1 1 PING", 9, out, sizeof(out), &n);
    int64_t t1 = st_now_ns();
    for (int i = 0; i < iters; ++i) {
        (void)alien_ml_ffi_upload_f32(st, x, 64, &h);
        (void)alien_ml_ffi_free(st, h);
    }
    int64_t t2 = st_now_ns();
    printf("[BENCH] C alien_ml_ffi_rpc PING ns/call=%" PRId64 " upload_f32(64)+free ns/iter=%" PRId64 "\n",
           (t1 - t0) / iters, (t2 - t1) / iters);
    st_check(alien_ml_ffi_destroy(st) == RT_FFI_OK, "bench destroy");
}

int main(void) {
    st_check(alien_ml_ffi_abi_version() == RT_FFI_ABI_VERSION, "ABI version");
    st_check(alien_ml_ffi_create("tpu", 0) == NULL && strstr(alien_ml_ffi_last_error(), "invalid backend") != NULL,
             "unknown backend");
    for (int round = 0; round < 3; ++round) st_session(round);
    st_bench();
    if (g_st_fail) {
        printf("[FAIL] rt_ffi selftest: %d failed checks\n", g_st_fail);
        return 1;
    }
    printf("[PASS] rt_ffi selftest\n");
    return 0;
}
#endif /* ALIEN_ML_RT_FFI_SELFTEST */
