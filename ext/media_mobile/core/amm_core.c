/*
 * Alien Mobile Media C11 Core SDK: Deadlock-free owned-worker lifecycle,
 * single-pass host output allocation, and strict ABI validation (Wave 11).
 */
#if !defined(_POSIX_C_SOURCE)
#define _POSIX_C_SOURCE 200809L
#endif

#include "amm_core.h"

#include <limits.h>
#include <pthread.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

/* Linked symbols from amm_decode.o (AMM_PROFILE=0) or amm_full.o (AMM_PROFILE=1). */
extern int32_t     amm_alien_lib_init(void);
extern int32_t     amm_alien_lib_thread_detach(void);
extern int32_t     amm_alien_lib_shutdown(void);
extern const char *amm_alien_last_error(void);
extern int64_t     amm_profile_level(void);
extern int64_t     amm_native_exif_orient(const void *in_ptr, int64_t in_len,
                                          void *err_ptr, int64_t err_cap);
extern int64_t     amm_native_decode(const void *in_ptr, int64_t in_len, const void *limits_ptr,
                                     void *alloc_ctx, void *meta_ptr,
                                     void *err_ptr, int64_t err_cap);

#if AMM_PROFILE >= 1
extern int64_t     amm_native_encode(const void *pix_ptr, int64_t pix_len, int64_t w, int64_t h,
                                     int64_t pix_fmt, int64_t dst_fmt, int64_t quality,
                                     const void *limits_ptr, void *alloc_ctx, void *meta_ptr,
                                     void *err_ptr, int64_t err_cap);
extern int64_t     amm_native_camera_grade(const void *nv21_ptr, int64_t nv21_len,
                                           int64_t src_w, int64_t src_h,
                                           int64_t y_stride, int64_t uv_stride,
                                           int64_t dst_w, int64_t dst_h,
                                           int64_t preset_id, int64_t frame_seed,
                                           void *out_ptr, int64_t out_cap,
                                           void *err_ptr, int64_t err_cap);
extern int64_t     amm_native_probe(const void *in_ptr, int64_t in_len,
                                    void *probe_ptr, void *err_ptr, int64_t err_cap);
extern int64_t     amm_native_decode_region(const void *in_ptr, int64_t in_len,
                                            int64_t rx, int64_t ry, int64_t rw, int64_t rh,
                                            const void *limits_ptr, void *alloc_ctx,
                                            void *meta_ptr, void *err_ptr, int64_t err_cap);
extern int64_t     amm_native_extract_meta(const void *in_ptr, int64_t in_len,
                                           void *meta_alloc_ctx, void *lens_ptr,
                                           void *err_ptr, int64_t err_cap);
extern int64_t     amm_native_decode_thumbnail(const void *in_ptr, int64_t in_len,
                                               int64_t max_w, int64_t max_h,
                                               const void *limits_ptr, void *alloc_ctx,
                                               void *meta_ptr, void *err_ptr, int64_t err_cap);
#endif

#define AMM_MAX_SPAN_BYTES  UINT64_C(268435456) /* 256 MiB */
#define AMM_W12_INPUT_CAP   UINT64_C(67108864)  /* 64 MiB runtime str cap */
#define AMM_U60_MAX         ((UINT64_C(1) << 60) - UINT64_C(1))

typedef enum AmmLifecycle {
    AMM_LC_INIT = 0,
    AMM_LC_STARTING = 1,
    AMM_LC_RUNNING = 2,
    AMM_LC_DRAINING = 3,
    AMM_LC_SHUTDOWN = 4
} AmmLifecycle;

typedef enum AmmCmdKind {
    AMM_CMD_NONE = 0,
    AMM_CMD_EXIF = 1,
    AMM_CMD_DECODE = 2,
    AMM_CMD_ENCODE = 3,
    AMM_CMD_CAMERA = 4,
    AMM_CMD_STOP = 5,
    AMM_CMD_PROBE = 6,
    AMM_CMD_DECODE_REGION = 7,
    AMM_CMD_EXTRACT_META = 8,
    AMM_CMD_DECODE_THUMBNAIL = 9
} AmmCmdKind;

typedef struct AmmAllocCtx {
    uint8_t *buf;
    size_t   len;
} AmmAllocCtx;

typedef struct AmmMetaAllocCtx {
    uint8_t *buf[3];
    size_t   len[3];
} AmmMetaAllocCtx;

typedef struct AmmRequest {
    AmmCmdKind         kind;
    const uint8_t     *in_ptr;
    size_t             in_len;
    uint8_t            limits_wire[56];
    uint8_t            meta_wire[24];
    uint8_t            probe_wire[32];
    uint8_t            meta_lens_wire[16];
    uint32_t           w;
    uint32_t           h;
    uint32_t           rx;
    uint32_t           ry;
    uint32_t           y_stride;
    uint32_t           uv_stride;
    uint32_t           dst_w;
    uint32_t           dst_h;
    uint32_t           pix_fmt;
    uint32_t           dst_fmt;
    uint32_t           quality;
    uint32_t           preset_id;
    uint32_t           frame_seed;
    uint8_t           *out_rgba;
    size_t             out_cap;
    AmmAllocCtx        alloc_ctx;
    AmmMetaAllocCtx    meta_alloc_ctx;
    uint8_t            out_orient;
    AmmError           rc;
    bool               done;
    char               err_msg[512];
} AmmRequest;

static pthread_mutex_t g_cmd_mu = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t  g_cmd_cv = PTHREAD_COND_INITIALIZER;
static pthread_cond_t  g_done_cv = PTHREAD_COND_INITIALIZER;
static pthread_cond_t  g_idle_cv = PTHREAD_COND_INITIALIZER;
static pthread_cond_t  g_shutdown_cv = PTHREAD_COND_INITIALIZER;

static AmmLifecycle    g_lifecycle = AMM_LC_INIT;
static bool            g_trapped = false;
static bool            g_teardown_failed = false;
static char            g_teardown_err[512];
static bool            g_rt_inited = false;
static int             g_init_done = 0;
static int             g_init_ok = 0;
static int             g_slot_busy = 0;
static int             g_has_cmd = 0;
static pthread_t       g_worker;
static AmmRequest     *g_active_req = NULL;

static _Thread_local char amm_tls_err[512];

static void amm_cancel_disable(int *old_state) {
#if !defined(__ANDROID__)
    (void)pthread_setcancelstate(PTHREAD_CANCEL_DISABLE, old_state);
#else
    *old_state = 0;
#endif
}

static void amm_cancel_restore(int old_state) {
#if !defined(__ANDROID__)
    (void)pthread_setcancelstate(old_state, NULL);
#else
    (void)old_state;
#endif
}

#ifdef AMM_TESTING
static AmmTestHooks g_hooks;
#if AMM_PROFILE >= 1
static int g_amm_fail_meta_slot = -1;
#endif

void amm_test_set_hooks(const AmmTestHooks *hooks) {
    pthread_mutex_lock(&g_cmd_mu);
    if (hooks != NULL) {
        g_hooks = *hooks;
    } else {
        memset(&g_hooks, 0, sizeof(g_hooks));
    }
    pthread_mutex_unlock(&g_cmd_mu);
}

void amm_test_reset_after_shutdown(void) {
    pthread_mutex_lock(&g_cmd_mu);
    if (g_lifecycle == AMM_LC_SHUTDOWN && g_slot_busy == 0 && g_has_cmd == 0) {
        g_lifecycle = AMM_LC_INIT;
        g_trapped = false;
        g_teardown_failed = false;
        g_teardown_err[0] = '\0';
        g_rt_inited = false;
        g_init_done = 0;
        g_init_ok = 0;
        g_active_req = NULL;
        memset(&g_hooks, 0, sizeof(g_hooks));
#if AMM_PROFILE >= 1
        g_amm_fail_meta_slot = -1;
#endif
    }
    pthread_mutex_unlock(&g_cmd_mu);
}

static void amm_sleep_ms(int ms) {
    if (ms <= 0) {
        return;
    }
    struct timespec ts;
    ts.tv_sec = ms / 1000;
    ts.tv_nsec = (long)(ms % 1000) * 1000000L;
    nanosleep(&ts, NULL);
}
#endif

static void amm_set_tls_err(const char *msg) {
    if (msg == NULL || msg[0] == '\0') {
        amm_tls_err[0] = '\0';
        return;
    }
    size_t n = strlen(msg);
    if (n >= sizeof(amm_tls_err)) {
        n = sizeof(amm_tls_err) - 1u;
    }
    memcpy(amm_tls_err, msg, n);
    amm_tls_err[n] = '\0';
}

static void amm_store_u32_le(uint8_t *p, uint32_t v) {
    p[0] = (uint8_t)(v & 0xFFu);
    p[1] = (uint8_t)((v >> 8) & 0xFFu);
    p[2] = (uint8_t)((v >> 16) & 0xFFu);
    p[3] = (uint8_t)((v >> 24) & 0xFFu);
}

static void amm_store_u64_le(uint8_t *p, uint64_t v) {
    amm_store_u32_le(p, (uint32_t)(v & UINT64_C(0xFFFFFFFF)));
    amm_store_u32_le(p + 4, (uint32_t)(v >> 32));
}

static uint32_t amm_load_u32_le(const uint8_t *p) {
    return (uint32_t)p[0] |
           ((uint32_t)p[1] << 8) |
           ((uint32_t)p[2] << 16) |
           ((uint32_t)p[3] << 24);
}

static bool amm_spans_overlap(const void *a, size_t alen, const void *b, size_t blen) {
    if (a == NULL || b == NULL || alen == 0u || blen == 0u) {
        return false;
    }
    uintptr_t a0 = (uintptr_t)a;
    uintptr_t b0 = (uintptr_t)b;
    if (a0 == b0) {
        return true;
    }
    if (a0 < b0) {
        return (b0 - a0) < alen;
    }
    return (a0 - b0) < blen;
}

static bool amm_pack_limits(const AmmLimits *lim, uint8_t wire[56]) {
    if (lim->struct_size != (uint32_t)sizeof(AmmLimits)) {
        return false;
    }
    if (lim->max_width == 0u || lim->max_height == 0u ||
        lim->max_pixels == 0u || lim->max_pixels > AMM_U60_MAX ||
        lim->max_bytes == 0u || lim->max_bytes > AMM_U60_MAX ||
        lim->max_frames == 0u || lim->max_input_bytes == 0u ||
        lim->max_output_bytes == 0u || lim->auto_orient > 1u) {
        return false;
    }
    amm_store_u64_le(wire + 0, (uint64_t)lim->max_width);
    amm_store_u64_le(wire + 8, (uint64_t)lim->max_height);
    amm_store_u64_le(wire + 16, lim->max_pixels);
    amm_store_u64_le(wire + 24, lim->max_bytes);
    amm_store_u64_le(wire + 32, (uint64_t)lim->max_frames);
    amm_store_u64_le(wire + 40, (uint64_t)lim->max_input_bytes);
    amm_store_u32_le(wire + 48, (uint32_t)lim->auto_orient);
    amm_store_u32_le(wire + 52, lim->max_output_bytes);
    return true;
}

/* Validates limits->struct_size BEFORE reading or copying any remaining fields of *limits. */
static bool amm_load_and_pack_limits(const AmmLimits *limits, AmmLimits *out_eff, uint8_t wire[56]) {
    if (limits != NULL) {
        if (limits->struct_size != (uint32_t)sizeof(AmmLimits)) {
            return false;
        }
        *out_eff = *limits;
    } else {
        *out_eff = amm_limits_default();
    }
    return amm_pack_limits(out_eff, wire);
}

void *amm_host_alloc(void *vctx, int64_t nbytes) {
    AmmAllocCtx *ctx = (AmmAllocCtx *)vctx;
    if (ctx == NULL || nbytes < 0 || (uint64_t)nbytes > AMM_MAX_SPAN_BYTES || ctx->buf != NULL) {
        return NULL;
    }
    size_t sz = (nbytes > 0) ? (size_t)nbytes : 1u;
    uint8_t *p = (uint8_t *)malloc(sz);
    if (p == NULL) {
        return NULL;
    }
    ctx->buf = p;
    ctx->len = (size_t)nbytes;
    return p;
}

#if AMM_PROFILE >= 1
#ifdef AMM_TESTING
void amm_test_set_fail_meta_slot(int slot) {
    pthread_mutex_lock(&g_cmd_mu);
    g_amm_fail_meta_slot = slot;
    pthread_mutex_unlock(&g_cmd_mu);
}
#endif

void *amm_host_alloc_meta(void *vctx, int64_t slot, int64_t nbytes) {
    AmmMetaAllocCtx *ctx = (AmmMetaAllocCtx *)vctx;
    if (ctx == NULL || slot < 0 || slot >= 3 || nbytes <= 0 ||
        (uint64_t)nbytes > AMM_MAX_SPAN_BYTES || ctx->buf[slot] != NULL) {
        return NULL;
    }
#ifdef AMM_TESTING
    pthread_mutex_lock(&g_cmd_mu);
    int fail_slot = g_amm_fail_meta_slot;
    pthread_mutex_unlock(&g_cmd_mu);
    if (fail_slot >= 0 && slot == (int64_t)fail_slot) {
        return NULL;
    }
#endif
    uint8_t *p = (uint8_t *)malloc((size_t)nbytes);
    if (p == NULL) {
        return NULL;
    }
    ctx->buf[slot] = p;
    ctx->len[slot] = (size_t)nbytes;
    return p;
}
#endif

static void amm_worker_fetch_trap_err(char dst[512]) {
    dst[0] = '\0';
    const char *e = amm_alien_last_error();
    if (e != NULL && e[0] != '\0') {
        size_t n = strlen(e);
        if (n >= 512u) {
            n = 511u;
        }
        memcpy(dst, e, n);
        dst[n] = '\0';
        return;
    }
    memcpy(dst, "amm: runtime trap", 18u);
}

static bool amm_out_contract_ok(const AmmRequest *req) {
    return req->alloc_ctx.buf != NULL &&
           (size_t)amm_load_u32_le(req->meta_wire + 20) == req->alloc_ctx.len;
}

#if AMM_PROFILE >= 1
static bool amm_meta_contract_ok(const AmmRequest *req) {
    for (int i = 0; i < 3; ++i) {
        uint32_t expected = amm_load_u32_le(req->meta_lens_wire + (size_t)i * 4u);
        if (expected > 0u) {
            if (req->meta_alloc_ctx.buf[i] == NULL ||
                req->meta_alloc_ctx.len[i] != (size_t)expected) {
                return false;
            }
        } else if (req->meta_alloc_ctx.buf[i] != NULL) {
            return false;
        }
    }
    return true;
}
#endif

static void amm_worker_exec_req(AmmRequest *req, bool *out_trapped) {
    *out_trapped = false;
    req->err_msg[0] = '\0';
    int64_t raw_rc = 0;

#ifdef AMM_TESTING
    void (*enter_hook)(void) = NULL;
    int delay_ms = 0;
    int force_trap = 0;
    pthread_mutex_lock(&g_cmd_mu);
    enter_hook = g_hooks.on_cmd_enter_hook;
    delay_ms = g_hooks.delay_cmd_ms;
    if (g_hooks.force_trap_once) {
        force_trap = 1;
        g_hooks.force_trap_once = 0;
    }
    pthread_mutex_unlock(&g_cmd_mu);
    if (enter_hook != NULL) {
        enter_hook();
    }
    if (delay_ms > 0) {
        amm_sleep_ms(delay_ms);
    }
    if (force_trap) {
        raw_rc = 0;
        goto handle_rc;
    }
#endif

    switch (req->kind) {
    case AMM_CMD_EXIF:
        raw_rc = amm_native_exif_orient(req->in_ptr, (int64_t)req->in_len,
                                        req->err_msg, (int64_t)sizeof(req->err_msg));
        if (raw_rc >= 1 && raw_rc <= 8) {
            req->out_orient = (uint8_t)raw_rc;
            req->rc = AMM_OK;
            return;
        }
        break;
    case AMM_CMD_DECODE:
        raw_rc = amm_native_decode(req->in_ptr, (int64_t)req->in_len,
                                   req->limits_wire, &req->alloc_ctx, req->meta_wire,
                                   req->err_msg, (int64_t)sizeof(req->err_msg));
        if (raw_rc == 1 && amm_out_contract_ok(req)) {
            req->rc = AMM_OK;
            return;
        }
        if (raw_rc == 1) {
            raw_rc = 0; /* output contract violated: trap under g_cmd_mu at completion */
        }
        break;
#if AMM_PROFILE >= 1
    case AMM_CMD_ENCODE:
        raw_rc = amm_native_encode(req->in_ptr, (int64_t)req->in_len,
                                   (int64_t)req->w, (int64_t)req->h,
                                   (int64_t)req->pix_fmt, (int64_t)req->dst_fmt,
                                   (int64_t)req->quality, req->limits_wire,
                                   &req->alloc_ctx, req->meta_wire,
                                   req->err_msg, (int64_t)sizeof(req->err_msg));
        if (raw_rc == 1 && amm_out_contract_ok(req)) {
            req->rc = AMM_OK;
            return;
        }
        if (raw_rc == 1) {
            raw_rc = 0; /* output contract violated: trap under g_cmd_mu at completion */
        }
        break;
    case AMM_CMD_CAMERA:
        raw_rc = amm_native_camera_grade(req->in_ptr, (int64_t)req->in_len,
                                         (int64_t)req->w, (int64_t)req->h,
                                         (int64_t)req->y_stride, (int64_t)req->uv_stride,
                                         (int64_t)req->dst_w, (int64_t)req->dst_h,
                                         (int64_t)req->preset_id, (int64_t)req->frame_seed,
                                         req->out_rgba, (int64_t)req->out_cap,
                                         req->err_msg, (int64_t)sizeof(req->err_msg));
        if (raw_rc == 1) {
            req->rc = AMM_OK;
            return;
        }
        break;
    case AMM_CMD_PROBE:
        raw_rc = amm_native_probe(req->in_ptr, (int64_t)req->in_len,
                                  req->probe_wire, req->err_msg, (int64_t)sizeof(req->err_msg));
        if (raw_rc == 1) {
            req->rc = AMM_OK;
            return;
        }
        break;
    case AMM_CMD_DECODE_REGION:
        raw_rc = amm_native_decode_region(req->in_ptr, (int64_t)req->in_len,
                                          (int64_t)req->rx, (int64_t)req->ry,
                                          (int64_t)req->w, (int64_t)req->h,
                                          req->limits_wire, &req->alloc_ctx, req->meta_wire,
                                          req->err_msg, (int64_t)sizeof(req->err_msg));
        if (raw_rc == 1 && amm_out_contract_ok(req)) {
            req->rc = AMM_OK;
            return;
        }
        if (raw_rc == 1) {
            raw_rc = 0; /* output contract violated: trap under g_cmd_mu at completion */
        }
        break;
    case AMM_CMD_EXTRACT_META:
        raw_rc = amm_native_extract_meta(req->in_ptr, (int64_t)req->in_len,
                                         &req->meta_alloc_ctx, req->meta_lens_wire,
                                         req->err_msg, (int64_t)sizeof(req->err_msg));
        if (raw_rc == 1 && amm_meta_contract_ok(req)) {
            req->rc = AMM_OK;
            return;
        }
        if (raw_rc == 1) {
            raw_rc = 0; /* output contract violated: trap under g_cmd_mu at completion */
        }
        break;
    case AMM_CMD_DECODE_THUMBNAIL:
        raw_rc = amm_native_decode_thumbnail(req->in_ptr, (int64_t)req->in_len,
                                             (int64_t)req->w, (int64_t)req->h,
                                             req->limits_wire, &req->alloc_ctx, req->meta_wire,
                                             req->err_msg, (int64_t)sizeof(req->err_msg));
        if (raw_rc == 1 && amm_out_contract_ok(req)) {
            req->rc = AMM_OK;
            return;
        }
        if (raw_rc == 1) {
            raw_rc = 0; /* output contract violated: trap under g_cmd_mu at completion */
        }
        break;
#endif
    default:
        raw_rc = -AMM_ERR_INVALID_ARG;
        break;
    }

#ifdef AMM_TESTING
handle_rc:
#endif
    /* Unconditionally release any single-pass host allocations on error or trap. */
    if (req->alloc_ctx.buf != NULL) {
        free(req->alloc_ctx.buf);
        req->alloc_ctx.buf = NULL;
        req->alloc_ctx.len = 0u;
    }
#if AMM_PROFILE >= 1
    for (int i = 0; i < 3; ++i) {
        if (req->meta_alloc_ctx.buf[i] != NULL) {
            free(req->meta_alloc_ctx.buf[i]);
            req->meta_alloc_ctx.buf[i] = NULL;
            req->meta_alloc_ctx.len[i] = 0u;
        }
    }
#endif
    if (raw_rc == 0) {
        *out_trapped = true;
        req->rc = AMM_ERR_TRAPPED;
        amm_worker_fetch_trap_err(req->err_msg);
    } else if (raw_rc < 0 && raw_rc >= -9) {
        req->rc = (AmmError)(-raw_rc);
        req->err_msg[sizeof(req->err_msg) - 1u] = '\0';
    } else {
        *out_trapped = true;
        req->rc = AMM_ERR_TRAPPED;
        amm_worker_fetch_trap_err(req->err_msg);
    }
}

static void *amm_worker_main(void *arg) {
    (void)arg;
    int init_rc = 0;

#ifdef AMM_TESTING
    int delay_ms = 0;
    int force_fail = 0;
    void (*start_hook)(void) = NULL;
    pthread_mutex_lock(&g_cmd_mu);
    delay_ms = g_hooks.delay_start_ms;
    force_fail = g_hooks.fail_lib_init;
    start_hook = g_hooks.on_starting_hook;
    pthread_mutex_unlock(&g_cmd_mu);
    if (start_hook != NULL) {
        start_hook();
    }
    if (delay_ms > 0) {
        amm_sleep_ms(delay_ms);
    }
    if (force_fail) {
        init_rc = -1;
    } else {
        init_rc = amm_alien_lib_init();
    }
#else
    init_rc = amm_alien_lib_init();
#endif

    pthread_mutex_lock(&g_cmd_mu);
    g_init_ok = (init_rc == 0) ? 1 : 0;
    g_init_done = 1;
    pthread_cond_broadcast(&g_idle_cv);
    if (!g_init_ok) {
        pthread_mutex_unlock(&g_cmd_mu);
        return NULL;
    }

    for (;;) {
        while (!g_has_cmd) {
            pthread_cond_wait(&g_cmd_cv, &g_cmd_mu);
        }
        AmmRequest *req = g_active_req;
        g_has_cmd = 0;
        if (req == NULL || req->kind == AMM_CMD_STOP) {
            bool rt_inited = g_rt_inited;
#ifdef AMM_TESTING
            int fail_td = g_hooks.fail_teardown;
#endif
            pthread_mutex_unlock(&g_cmd_mu);
            /* Always detach & shut down Alien runtime when initialized (even after recoverable trap). */
            if (rt_inited) {
                int32_t detach_rc = amm_alien_lib_thread_detach();
                int32_t shut_rc = amm_alien_lib_shutdown();
#ifdef AMM_TESTING
                if (fail_td) {
                    shut_rc = -1;
                }
#endif
                if (detach_rc != 0 || shut_rc != 0) {
                    pthread_mutex_lock(&g_cmd_mu);
                    g_trapped = true;
                    g_teardown_failed = true;
                    snprintf(g_teardown_err, sizeof(g_teardown_err),
                             "amm: runtime teardown failed (detach=%d, shutdown=%d)",
                             (int)detach_rc, (int)shut_rc);
                    pthread_mutex_unlock(&g_cmd_mu);
                }
            }
            return NULL;
        }
        pthread_mutex_unlock(&g_cmd_mu);

        bool trapped = false;
        amm_worker_exec_req(req, &trapped);

        pthread_mutex_lock(&g_cmd_mu);
        if (trapped) {
            g_trapped = true;
        }
        req->done = true;
        pthread_cond_signal(&g_done_cv);
    }
}

static AmmError amm_submit_impl(AmmRequest *req) {
    pthread_mutex_lock(&g_cmd_mu);

    for (;;) {
        if (g_trapped) {
            pthread_mutex_unlock(&g_cmd_mu);
            amm_set_tls_err("amm: runtime is trapped");
            return AMM_ERR_TRAPPED;
        }
        if (g_lifecycle >= AMM_LC_DRAINING) {
            pthread_mutex_unlock(&g_cmd_mu);
            amm_set_tls_err("amm: runtime is shut down");
            return AMM_ERR_SHUTDOWN;
        }
        if (g_lifecycle == AMM_LC_INIT) {
            g_lifecycle = AMM_LC_STARTING;
            g_init_done = 0;
            g_init_ok = 0;

            int rc_create = 0;
#ifdef AMM_TESTING
            if (g_hooks.fail_pthread_create) {
                rc_create = -1;
            } else {
                pthread_attr_t attr;
                rc_create = pthread_attr_init(&attr);
                if (rc_create == 0) {
                    (void)pthread_attr_setstacksize(&attr, (size_t)8u * 1024u * 1024u);
                    rc_create = pthread_create(&g_worker, &attr, amm_worker_main, NULL);
                    (void)pthread_attr_destroy(&attr);
                }
            }
#else
            {
                pthread_attr_t attr;
                rc_create = pthread_attr_init(&attr);
                if (rc_create == 0) {
                    (void)pthread_attr_setstacksize(&attr, (size_t)8u * 1024u * 1024u);
                    rc_create = pthread_create(&g_worker, &attr, amm_worker_main, NULL);
                    (void)pthread_attr_destroy(&attr);
                }
            }
#endif
            if (rc_create != 0) {
                g_trapped = true;
                g_lifecycle = AMM_LC_SHUTDOWN;
                pthread_cond_broadcast(&g_idle_cv);
                pthread_cond_broadcast(&g_shutdown_cv);
                pthread_mutex_unlock(&g_cmd_mu);
                amm_set_tls_err("amm: worker spawn failed");
                return AMM_ERR_TRAPPED;
            }

            while (!g_init_done) {
                pthread_cond_wait(&g_idle_cv, &g_cmd_mu);
            }
            if (g_init_ok == 0) {
                pthread_mutex_unlock(&g_cmd_mu);
                (void)pthread_join(g_worker, NULL);
                pthread_mutex_lock(&g_cmd_mu);
                g_trapped = true;
                g_lifecycle = AMM_LC_SHUTDOWN;
                pthread_cond_broadcast(&g_idle_cv);
                pthread_cond_broadcast(&g_shutdown_cv);
                pthread_mutex_unlock(&g_cmd_mu);
                amm_set_tls_err("amm: alien_lib_init failed");
                return AMM_ERR_TRAPPED;
            }

            g_rt_inited = true;
            g_lifecycle = AMM_LC_RUNNING;
            pthread_cond_broadcast(&g_idle_cv);
            break;
        }
        if (g_lifecycle == AMM_LC_STARTING) {
            pthread_cond_wait(&g_idle_cv, &g_cmd_mu);
            continue;
        }
        if (g_slot_busy) {
            pthread_cond_wait(&g_idle_cv, &g_cmd_mu);
            continue;
        }
        break;
    }

    while (g_slot_busy && g_lifecycle == AMM_LC_RUNNING && !g_trapped) {
        pthread_cond_wait(&g_idle_cv, &g_cmd_mu);
    }
    if (g_trapped) {
        pthread_mutex_unlock(&g_cmd_mu);
        amm_set_tls_err("amm: runtime is trapped");
        return AMM_ERR_TRAPPED;
    }
    if (g_lifecycle != AMM_LC_RUNNING) {
        pthread_mutex_unlock(&g_cmd_mu);
        amm_set_tls_err("amm: runtime is shut down");
        return AMM_ERR_SHUTDOWN;
    }

    req->done = false;
    g_active_req = req;
    g_slot_busy = 1;
    g_has_cmd = 1;
    pthread_cond_signal(&g_cmd_cv);

    while (!req->done) {
        pthread_cond_wait(&g_done_cv, &g_cmd_mu);
    }

    AmmError rc = req->rc;
    amm_set_tls_err(req->err_msg);
    g_active_req = NULL;
    g_slot_busy = 0;
    pthread_cond_broadcast(&g_idle_cv);
    pthread_mutex_unlock(&g_cmd_mu);
    return rc;
}

static AmmError amm_submit(AmmRequest *req) {
    int old_cancel = 0;
    amm_cancel_disable(&old_cancel);
    AmmError rc = amm_submit_impl(req);
    amm_cancel_restore(old_cancel);
    return rc;
}

uint32_t amm_abi_version(void) {
    return AMM_ABI_VERSION_CURRENT;
}

void amm_image_init(AmmImage *img) {
    if (img == NULL) {
        return;
    }
    memset(img, 0, sizeof(*img));
    img->struct_size = (uint32_t)sizeof(AmmImage);
}

void amm_probe_init(AmmProbe *out) {
    if (out == NULL) {
        return;
    }
    memset(out, 0, sizeof(*out));
    out->struct_size = (uint32_t)sizeof(AmmProbe);
}

void amm_meta_init(AmmMeta *out) {
    if (out == NULL) {
        return;
    }
    memset(out, 0, sizeof(*out));
    out->struct_size = (uint32_t)sizeof(AmmMeta);
}

void amm_meta_free(AmmMeta *meta) {
    if (meta == NULL) {
        return;
    }
    if (meta->icc_data != NULL) {
        amm_buffer_free(meta->icc_data);
    }
    if (meta->exif_data != NULL) {
        amm_buffer_free(meta->exif_data);
    }
    if (meta->xmp_data != NULL) {
        amm_buffer_free(meta->xmp_data);
    }
    amm_meta_init(meta);
}

AmmLimits amm_limits_default(void) {
    AmmLimits lim;
    memset(&lim, 0, sizeof(lim));
    lim.struct_size = (uint32_t)sizeof(AmmLimits);
    lim.max_width = 16384u;
    lim.max_height = 16384u;
    lim.max_pixels = UINT64_C(16777216);
    lim.max_bytes = UINT64_C(67108864);
    lim.max_frames = 64u;
    lim.max_input_bytes = 67108864u;
    lim.max_output_bytes = 67108864u;
    lim.auto_orient = 1u;
    return lim;
}

static void amm_latch_trapped(void) {
    pthread_mutex_lock(&g_cmd_mu);
    g_trapped = true;
    pthread_cond_broadcast(&g_idle_cv);
    pthread_mutex_unlock(&g_cmd_mu);
}

AmmError amm_exif_orientation(const uint8_t *in, size_t in_len, uint8_t *out_orientation) {
    if (out_orientation == NULL) {
        amm_set_tls_err("amm: out_orientation is NULL");
        return AMM_ERR_INVALID_ARG;
    }
    if (in != NULL && in_len > 0u &&
        amm_spans_overlap(in, in_len, out_orientation, sizeof(*out_orientation))) {
        amm_set_tls_err("amm: overlapping exif arguments");
        return AMM_ERR_INVALID_ARG;
    }
    *out_orientation = 1u;
    if (in == NULL || in_len == 0u || (uint64_t)in_len > AMM_MAX_SPAN_BYTES) {
        amm_set_tls_err("amm: invalid input span");
        return AMM_ERR_INVALID_ARG;
    }
    if ((uint64_t)in_len > AMM_W12_INPUT_CAP) {
        amm_set_tls_err("amm: input exceeds 64 MiB exif_orientation limit");
        return AMM_ERR_LIMIT_EXCEEDED;
    }
    AmmRequest req;
    memset(&req, 0, sizeof(req));
    req.kind = AMM_CMD_EXIF;
    req.in_ptr = in;
    req.in_len = in_len;
    AmmError rc = amm_submit(&req);
    if (rc == AMM_OK) {
        *out_orientation = req.out_orient;
    }
    return rc;
}

AmmError amm_decode(const uint8_t *in, size_t in_len, const AmmLimits *limits, AmmImage *out) {
    if (out == NULL || out->struct_size != (uint32_t)sizeof(AmmImage) || out->data != NULL) {
        amm_set_tls_err("amm: out must be non-NULL, initialized, with out->data == NULL");
        return AMM_ERR_INVALID_ARG;
    }
    size_t lim_span = 0u;
    if (limits != NULL) {
        lim_span = (limits->struct_size == (uint32_t)sizeof(AmmLimits))
                       ? sizeof(AmmLimits)
                       : sizeof(uint32_t);
    }
    if ((in != NULL && in_len > 0u && amm_spans_overlap(in, in_len, out, sizeof(*out))) ||
        (limits != NULL && amm_spans_overlap(limits, lim_span, out, sizeof(*out)))) {
        amm_set_tls_err("amm: overlapping decode arguments");
        return AMM_ERR_INVALID_ARG;
    }
    amm_image_init(out);

    AmmLimits eff;
    uint8_t lwire[56];
    if (!amm_load_and_pack_limits(limits, &eff, lwire)) {
        amm_set_tls_err("amm: invalid AmmLimits");
        return AMM_ERR_INVALID_ARG;
    }
    if (in == NULL || in_len == 0u || (uint64_t)in_len > AMM_MAX_SPAN_BYTES) {
        amm_set_tls_err("amm: invalid input span");
        return AMM_ERR_INVALID_ARG;
    }
    uint64_t eff_max_input = ((uint64_t)eff.max_input_bytes < AMM_W12_INPUT_CAP)
                                 ? (uint64_t)eff.max_input_bytes
                                 : AMM_W12_INPUT_CAP;
    if ((uint64_t)in_len > eff_max_input) {
        amm_set_tls_err("amm: input exceeds effective max_input_bytes");
        return AMM_ERR_LIMIT_EXCEEDED;
    }

    AmmRequest req;
    memset(&req, 0, sizeof(req));
    req.kind = AMM_CMD_DECODE;
    req.in_ptr = in;
    req.in_len = in_len;
    memcpy(req.limits_wire, lwire, sizeof(lwire));

    AmmError rc = amm_submit(&req);
    if (rc != AMM_OK) {
        amm_image_init(out);
        return rc;
    }

    uint32_t w = amm_load_u32_le(req.meta_wire + 0);
    uint32_t h = amm_load_u32_le(req.meta_wire + 4);
    uint32_t ch = amm_load_u32_le(req.meta_wire + 8);
    uint32_t pfmt = amm_load_u32_le(req.meta_wire + 12);
    uint32_t ori_word = amm_load_u32_le(req.meta_wire + 16);
    uint32_t olen = amm_load_u32_le(req.meta_wire + 20);
    if (req.alloc_ctx.buf == NULL || (size_t)olen != req.alloc_ctx.len) {
        free(req.alloc_ctx.buf);
        amm_latch_trapped();
        amm_set_tls_err("amm: internal decode output length mismatch");
        return AMM_ERR_TRAPPED;
    }

    out->data = req.alloc_ctx.buf;
    out->len = (size_t)olen;
    out->width = w;
    out->height = h;
    out->channels = (uint8_t)ch;
    out->pixel_format = pfmt;
    out->orientation = (uint8_t)(ori_word & 0xFFu);
    out->orientation_applied = (uint8_t)((ori_word >> 8) & 0xFFu);
    return AMM_OK;
}

AmmError amm_encode(const uint8_t *pixels, size_t pixels_len, uint32_t w, uint32_t h,
                    AmmPixelFormat pix_fmt, AmmContainerFormat dst_fmt, uint8_t quality,
                    const AmmLimits *limits, uint8_t **out_buf, size_t *out_len) {
    size_t lim_span = 0u;
    if (limits != NULL) {
        lim_span = (limits->struct_size == (uint32_t)sizeof(AmmLimits))
                       ? sizeof(AmmLimits)
                       : sizeof(uint32_t);
    }
    bool buf_overlaps = (out_buf != NULL) &&
        ((out_len != NULL && amm_spans_overlap(out_buf, sizeof(*out_buf), out_len, sizeof(*out_len))) ||
         (pixels != NULL && pixels_len > 0u && amm_spans_overlap(pixels, pixels_len, out_buf, sizeof(*out_buf))) ||
         (limits != NULL && amm_spans_overlap(limits, lim_span, out_buf, sizeof(*out_buf))));
    bool len_overlaps = (out_len != NULL) &&
        ((out_buf != NULL && amm_spans_overlap(out_buf, sizeof(*out_buf), out_len, sizeof(*out_len))) ||
         (pixels != NULL && pixels_len > 0u && amm_spans_overlap(pixels, pixels_len, out_len, sizeof(*out_len))) ||
         (limits != NULL && amm_spans_overlap(limits, lim_span, out_len, sizeof(*out_len))));
    if (buf_overlaps || len_overlaps) {
        amm_set_tls_err("amm: overlapping encode arguments");
        return AMM_ERR_INVALID_ARG;
    }
    if (out_buf != NULL) {
        *out_buf = NULL;
    }
    if (out_len != NULL) {
        *out_len = 0u;
    }
    if (out_buf == NULL || out_len == NULL) {
        amm_set_tls_err("amm: out_buf and out_len must be non-NULL");
        return AMM_ERR_INVALID_ARG;
    }

#if AMM_PROFILE < 1
    (void)pixels;
    (void)pixels_len;
    (void)w;
    (void)h;
    (void)pix_fmt;
    (void)dst_fmt;
    (void)quality;
    (void)limits;
    amm_set_tls_err("amm: encode disabled in AMM_PROFILE=0 (decode-only)");
    return AMM_ERR_PROFILE_DISABLED;
#else
    AmmLimits eff;
    uint8_t lwire[56];
    if (!amm_load_and_pack_limits(limits, &eff, lwire)) {
        amm_set_tls_err("amm: invalid AmmLimits");
        return AMM_ERR_INVALID_ARG;
    }
    if (dst_fmt < AMM_FMT_PNG || dst_fmt > AMM_FMT_JPEG) {
        amm_set_tls_err("amm: unsupported destination container format");
        return AMM_ERR_UNSUPPORTED_FORMAT;
    }
    uint64_t bpp = 0u;
    if (pix_fmt == AMM_PIX_GRAY8) {
        bpp = 1u;
    } else if (pix_fmt == AMM_PIX_RGB8) {
        bpp = 3u;
    } else if (pix_fmt == AMM_PIX_RGBA8) {
        bpp = 4u;
    } else {
        amm_set_tls_err("amm: invalid pixel format");
        return AMM_ERR_INVALID_ARG;
    }
    if (pix_fmt == AMM_PIX_RGBA8 && (dst_fmt == AMM_FMT_JPEG || dst_fmt == AMM_FMT_WEBP_VP8)) {
        amm_set_tls_err("amm: RGBA8 is not supported by JPEG or WebP-VP8");
        return AMM_ERR_INVALID_ARG;
    }
    if (pixels == NULL || w == 0u || h == 0u || quality > 100u) {
        amm_set_tls_err("amm: invalid encode argument");
        return AMM_ERR_INVALID_ARG;
    }
    uint64_t px_prod = (uint64_t)w * (uint64_t)h;
    if (px_prod > AMM_MAX_SPAN_BYTES / bpp) {
        amm_set_tls_err("amm: pixel buffer byte count overflow");
        return AMM_ERR_INVALID_ARG;
    }
    uint64_t need_bytes = px_prod * bpp;
    if ((uint64_t)pixels_len != need_bytes) {
        amm_set_tls_err("amm: pixels_len does not match w * h * bpp");
        return AMM_ERR_INVALID_ARG;
    }
    if (w > eff.max_width || h > eff.max_height ||
        px_prod > eff.max_pixels || need_bytes > eff.max_bytes) {
        amm_set_tls_err("amm: image exceeds encode limits");
        return AMM_ERR_LIMIT_EXCEEDED;
    }

    AmmRequest req;
    memset(&req, 0, sizeof(req));
    req.kind = AMM_CMD_ENCODE;
    req.in_ptr = pixels;
    req.in_len = pixels_len;
    req.w = w;
    req.h = h;
    req.pix_fmt = pix_fmt;
    req.dst_fmt = dst_fmt;
    req.quality = quality;
    memcpy(req.limits_wire, lwire, sizeof(lwire));

    AmmError rc = amm_submit(&req);
    if (rc != AMM_OK) {
        return rc;
    }
    size_t olen = (size_t)amm_load_u32_le(req.meta_wire + 20);
    if (req.alloc_ctx.buf == NULL || olen != req.alloc_ctx.len) {
        free(req.alloc_ctx.buf);
        amm_latch_trapped();
        amm_set_tls_err("amm: internal encode output length mismatch");
        return AMM_ERR_TRAPPED;
    }
    *out_buf = req.alloc_ctx.buf;
    *out_len = olen;
    return AMM_OK;
#endif
}

AmmError amm_camera_nv21_grade(const uint8_t *nv21, size_t nv21_len, uint32_t src_w, uint32_t src_h,
                               uint32_t y_stride, uint32_t uv_stride, uint32_t dst_w, uint32_t dst_h,
                               uint32_t preset_id, uint32_t frame_seed, uint8_t *out_rgba, size_t out_cap) {
#if AMM_PROFILE < 1
    (void)nv21;
    (void)nv21_len;
    (void)src_w;
    (void)src_h;
    (void)y_stride;
    (void)uv_stride;
    (void)dst_w;
    (void)dst_h;
    (void)preset_id;
    (void)frame_seed;
    (void)out_rgba;
    (void)out_cap;
    amm_set_tls_err("amm: camera grading disabled in AMM_PROFILE=0 (decode-only)");
    return AMM_ERR_PROFILE_DISABLED;
#else
    if (nv21 == NULL || out_rgba == NULL ||
        src_w == 0u || src_w > 4096u || src_h == 0u || src_h > 4096u ||
        dst_w == 0u || dst_w > 4096u || dst_h == 0u || dst_h > 4096u ||
        preset_id > 5u || frame_seed > 2147483647u) {
        amm_set_tls_err("amm: invalid camera grade argument");
        return AMM_ERR_INVALID_ARG;
    }
    uint64_t uv_w = ((uint64_t)src_w + 1u) >> 1;
    uint64_t uv_h = ((uint64_t)src_h + 1u) >> 1;
    uint64_t uv_row = uv_w * 2u;
    if ((uint64_t)y_stride < (uint64_t)src_w || (uint64_t)uv_stride < uv_row ||
        y_stride > 67108864u || uv_stride > 67108864u) {
        amm_set_tls_err("amm: invalid NV21 stride");
        return AMM_ERR_INVALID_ARG;
    }
    uint64_t y_bytes = (uint64_t)src_h * (uint64_t)y_stride;
    uint64_t uv_bytes = (uv_h - 1u) * (uint64_t)uv_stride + uv_row;
    uint64_t need_nv21 = y_bytes + uv_bytes;
    if (need_nv21 > AMM_MAX_SPAN_BYTES || (uint64_t)nv21_len != need_nv21) {
        amm_set_tls_err("amm: NV21 buffer length invalid");
        return AMM_ERR_INVALID_ARG;
    }
    uint64_t dst_bytes = (uint64_t)dst_w * (uint64_t)dst_h * 4u;
    if (dst_bytes > UINT64_C(67108864) || (uint64_t)out_cap < dst_bytes) {
        amm_set_tls_err("amm: out_rgba capacity too small");
        return AMM_ERR_LIMIT_EXCEEDED;
    }
    if (amm_spans_overlap(nv21, nv21_len, out_rgba, (size_t)dst_bytes)) {
        amm_set_tls_err("amm: nv21 and out_rgba must not overlap");
        return AMM_ERR_INVALID_ARG;
    }

    AmmRequest req;
    memset(&req, 0, sizeof(req));
    req.kind = AMM_CMD_CAMERA;
    req.in_ptr = nv21;
    req.in_len = nv21_len;
    req.w = src_w;
    req.h = src_h;
    req.y_stride = y_stride;
    req.uv_stride = uv_stride;
    req.dst_w = dst_w;
    req.dst_h = dst_h;
    req.preset_id = preset_id;
    req.frame_seed = frame_seed;
    req.out_rgba = out_rgba;
    req.out_cap = (size_t)dst_bytes;
    return amm_submit(&req);
#endif
}

AmmError amm_probe(const uint8_t *data, size_t len, AmmProbe *out) {
    /* Step 1: validate out without mutating out. */
    if (out == NULL || out->struct_size != (uint32_t)sizeof(AmmProbe)) {
        amm_set_tls_err("amm: out must be non-NULL and initialized via amm_probe_init");
        return AMM_ERR_INVALID_ARG;
    }
    /* Step 2: AMM_PROFILE=0 disabled stub without mutating out. */
#if AMM_PROFILE < 1
    (void)data;
    (void)len;
    amm_set_tls_err("amm: probe disabled in AMM_PROFILE=0 (decode-only)");
    return AMM_ERR_PROFILE_DISABLED;
#else
    if (data != NULL && len > 0u && amm_spans_overlap(data, len, out, sizeof(*out))) {
        amm_set_tls_err("amm: overlapping probe arguments");
        return AMM_ERR_INVALID_ARG;
    }
    /* Step 4: validate raw input span without mutating out. */
    if (data == NULL || len == 0u || (uint64_t)len > AMM_MAX_SPAN_BYTES) {
        amm_set_tls_err("amm: invalid input span");
        return AMM_ERR_INVALID_ARG;
    }
    /* Step 5: enforce eff_max_input (64 MiB) without mutating out. */
    if ((uint64_t)len > AMM_W12_INPUT_CAP) {
        amm_set_tls_err("amm: input exceeds 64 MiB probe limit");
        return AMM_ERR_LIMIT_EXCEEDED;
    }
    /* Step 6: submit to worker thread. */
    AmmRequest req;
    memset(&req, 0, sizeof(req));
    req.kind = AMM_CMD_PROBE;
    req.in_ptr = data;
    req.in_len = len;

    AmmError rc = amm_submit(&req);
    if (rc != AMM_OK) {
        /* Step 7: reset out to initialized-empty preserving struct_size. */
        amm_probe_init(out);
        return rc;
    }
    out->format = amm_load_u32_le(req.probe_wire + 0);
    out->width = amm_load_u32_le(req.probe_wire + 4);
    out->height = amm_load_u32_le(req.probe_wire + 8);
    out->channels = (uint8_t)amm_load_u32_le(req.probe_wire + 12);
    out->bit_depth = (uint8_t)amm_load_u32_le(req.probe_wire + 16);
    out->interlaced = (uint8_t)amm_load_u32_le(req.probe_wire + 20);
    out->progressive = (uint8_t)amm_load_u32_le(req.probe_wire + 24);
    out->orientation = (uint8_t)amm_load_u32_le(req.probe_wire + 28);
    return AMM_OK;
#endif
}

AmmError amm_decode_region(const uint8_t *data, size_t len, uint32_t rx, uint32_t ry,
                           uint32_t rw, uint32_t rh, const AmmLimits *limits, AmmImage *out) {
    /* Step 1: validate out without mutating out. */
    if (out == NULL || out->struct_size != (uint32_t)sizeof(AmmImage) || out->data != NULL) {
        amm_set_tls_err("amm: out must be non-NULL, initialized, with out->data == NULL");
        return AMM_ERR_INVALID_ARG;
    }
    /* Step 2: AMM_PROFILE=0 disabled stub without mutating out. */
#if AMM_PROFILE < 1
    (void)data;
    (void)len;
    (void)rx;
    (void)ry;
    (void)rw;
    (void)rh;
    (void)limits;
    amm_set_tls_err("amm: decode_region disabled in AMM_PROFILE=0 (decode-only)");
    return AMM_ERR_PROFILE_DISABLED;
#else
    size_t lim_span = 0u;
    if (limits != NULL) {
        lim_span = (limits->struct_size == (uint32_t)sizeof(AmmLimits))
                       ? sizeof(AmmLimits)
                       : sizeof(uint32_t);
    }
    if ((data != NULL && len > 0u && amm_spans_overlap(data, len, out, sizeof(*out))) ||
        (limits != NULL && amm_spans_overlap(limits, lim_span, out, sizeof(*out)))) {
        amm_set_tls_err("amm: overlapping decode_region arguments");
        return AMM_ERR_INVALID_ARG;
    }
    /* Step 3: validate limits without mutating out. */
    AmmLimits eff;
    uint8_t lwire[56];
    if (!amm_load_and_pack_limits(limits, &eff, lwire)) {
        amm_set_tls_err("amm: invalid AmmLimits");
        return AMM_ERR_INVALID_ARG;
    }
    /* Step 4: validate raw input span and rw/rh without mutating out. */
    if (data == NULL || len == 0u || (uint64_t)len > AMM_MAX_SPAN_BYTES || rw == 0u || rh == 0u) {
        amm_set_tls_err("amm: invalid decode_region input span or region dimensions");
        return AMM_ERR_INVALID_ARG;
    }
    /* Step 5: enforce eff_max_input = min(lim.max_input_bytes, 64 MiB) without mutating out. */
    uint64_t eff_max_input = ((uint64_t)eff.max_input_bytes < AMM_W12_INPUT_CAP)
                                 ? (uint64_t)eff.max_input_bytes
                                 : AMM_W12_INPUT_CAP;
    if ((uint64_t)len > eff_max_input) {
        amm_set_tls_err("amm: input exceeds effective max_input_bytes");
        return AMM_ERR_LIMIT_EXCEEDED;
    }
    /* Step 6: submit to worker thread. */
    AmmRequest req;
    memset(&req, 0, sizeof(req));
    req.kind = AMM_CMD_DECODE_REGION;
    req.in_ptr = data;
    req.in_len = len;
    req.rx = rx;
    req.ry = ry;
    req.w = rw;
    req.h = rh;
    memcpy(req.limits_wire, lwire, sizeof(lwire));

    AmmError rc = amm_submit(&req);
    if (rc != AMM_OK) {
        /* Step 7: reset out to initialized-empty preserving struct_size. */
        amm_image_init(out);
        return rc;
    }

    uint32_t w = amm_load_u32_le(req.meta_wire + 0);
    uint32_t h = amm_load_u32_le(req.meta_wire + 4);
    uint32_t ch = amm_load_u32_le(req.meta_wire + 8);
    uint32_t pfmt = amm_load_u32_le(req.meta_wire + 12);
    uint32_t olen = amm_load_u32_le(req.meta_wire + 20);
    if (req.alloc_ctx.buf == NULL || (size_t)olen != req.alloc_ctx.len) {
        free(req.alloc_ctx.buf);
        amm_image_init(out);
        amm_latch_trapped();
        amm_set_tls_err("amm: internal decode_region output length mismatch");
        return AMM_ERR_TRAPPED;
    }

    out->data = req.alloc_ctx.buf;
    out->len = (size_t)olen;
    out->width = w;
    out->height = h;
    out->channels = (uint8_t)ch;
    out->pixel_format = pfmt;
    out->orientation = 1u;
    out->orientation_applied = 0u;
    return AMM_OK;
#endif
}

AmmError amm_decode_thumbnail(const uint8_t *data, size_t len, uint32_t max_w, uint32_t max_h,
                              const AmmLimits *limits, AmmImage *out) {
    /* Step 1: validate out without mutating out. */
    if (out == NULL || out->struct_size != (uint32_t)sizeof(AmmImage) || out->data != NULL) {
        amm_set_tls_err("amm: out must be non-NULL, initialized, with out->data == NULL");
        return AMM_ERR_INVALID_ARG;
    }
    /* Step 2: AMM_PROFILE=0 disabled stub without mutating out. */
#if AMM_PROFILE < 1
    (void)data;
    (void)len;
    (void)max_w;
    (void)max_h;
    (void)limits;
    amm_set_tls_err("amm: decode_thumbnail disabled in AMM_PROFILE=0 (decode-only)");
    return AMM_ERR_PROFILE_DISABLED;
#else
    /* Step 3: validate max_w/max_h and non-overlapping spans without mutating out. */
    if (max_w == 0u || max_h == 0u || max_w > 65535u || max_h > 65535u) {
        amm_set_tls_err("amm: invalid decode_thumbnail max dimensions");
        return AMM_ERR_INVALID_ARG;
    }
    size_t lim_span = 0u;
    if (limits != NULL) {
        lim_span = (limits->struct_size == (uint32_t)sizeof(AmmLimits))
                       ? sizeof(AmmLimits)
                       : sizeof(uint32_t);
    }
    if ((data != NULL && len > 0u && amm_spans_overlap(data, len, out, sizeof(*out))) ||
        (limits != NULL && amm_spans_overlap(limits, lim_span, out, sizeof(*out)))) {
        amm_set_tls_err("amm: overlapping decode_thumbnail arguments");
        return AMM_ERR_INVALID_ARG;
    }
    /* Step 4: validate limits without mutating out. */
    AmmLimits eff;
    uint8_t lwire[56];
    if (!amm_load_and_pack_limits(limits, &eff, lwire)) {
        amm_set_tls_err("amm: invalid AmmLimits");
        return AMM_ERR_INVALID_ARG;
    }
    /* Step 5: validate raw input span (<= 256 MiB) and effective input cap (<= 64 MiB) without mutating out. */
    if (data == NULL || len == 0u || (uint64_t)len > AMM_MAX_SPAN_BYTES) {
        amm_set_tls_err("amm: invalid decode_thumbnail input span");
        return AMM_ERR_INVALID_ARG;
    }
    uint64_t eff_max_input = ((uint64_t)eff.max_input_bytes < AMM_W12_INPUT_CAP)
                                 ? (uint64_t)eff.max_input_bytes
                                 : AMM_W12_INPUT_CAP;
    if ((uint64_t)len > eff_max_input) {
        amm_set_tls_err("amm: input exceeds effective max_input_bytes");
        return AMM_ERR_LIMIT_EXCEEDED;
    }
    /* Step 6: submit to worker thread. */
    AmmRequest req;
    memset(&req, 0, sizeof(req));
    req.kind = AMM_CMD_DECODE_THUMBNAIL;
    req.in_ptr = data;
    req.in_len = len;
    req.w = max_w;
    req.h = max_h;
    memcpy(req.limits_wire, lwire, sizeof(lwire));

    AmmError rc = amm_submit(&req);
    if (rc != AMM_OK) {
        /* Step 7: reset out to initialized-empty preserving struct_size. */
        amm_image_init(out);
        return rc;
    }

    uint32_t w = amm_load_u32_le(req.meta_wire + 0);
    uint32_t h = amm_load_u32_le(req.meta_wire + 4);
    uint32_t ch = amm_load_u32_le(req.meta_wire + 8);
    uint32_t pfmt = amm_load_u32_le(req.meta_wire + 12);
    uint32_t ori_word = amm_load_u32_le(req.meta_wire + 16);
    uint32_t olen = amm_load_u32_le(req.meta_wire + 20);
    if (req.alloc_ctx.buf == NULL || (size_t)olen != req.alloc_ctx.len) {
        free(req.alloc_ctx.buf);
        amm_image_init(out);
        amm_latch_trapped();
        amm_set_tls_err("amm: internal decode_thumbnail output length mismatch");
        return AMM_ERR_TRAPPED;
    }

    out->data = req.alloc_ctx.buf;
    out->len = (size_t)olen;
    out->width = w;
    out->height = h;
    out->channels = (uint8_t)ch;
    out->pixel_format = pfmt;
    out->orientation = (uint8_t)(ori_word & 0xFFu);
    out->orientation_applied = (uint8_t)((ori_word >> 8) & 0xFFu);
    return AMM_OK;
#endif
}

AmmError amm_extract_meta(const uint8_t *data, size_t len, AmmMeta *out) {
    /* Step 1: validate out without mutating out. */
    if (out == NULL || out->struct_size != (uint32_t)sizeof(AmmMeta) ||
        out->icc_data != NULL || out->exif_data != NULL || out->xmp_data != NULL) {
        amm_set_tls_err("amm: out must be non-NULL, initialized, with all owned pointers NULL");
        return AMM_ERR_INVALID_ARG;
    }
    /* Step 2: AMM_PROFILE=0 disabled stub without mutating out. */
#if AMM_PROFILE < 1
    (void)data;
    (void)len;
    amm_set_tls_err("amm: extract_meta disabled in AMM_PROFILE=0 (decode-only)");
    return AMM_ERR_PROFILE_DISABLED;
#else
    if (data != NULL && len > 0u && amm_spans_overlap(data, len, out, sizeof(*out))) {
        amm_set_tls_err("amm: overlapping extract_meta arguments");
        return AMM_ERR_INVALID_ARG;
    }
    /* Step 4: validate raw input span without mutating out. */
    if (data == NULL || len == 0u || (uint64_t)len > AMM_MAX_SPAN_BYTES) {
        amm_set_tls_err("amm: invalid input span");
        return AMM_ERR_INVALID_ARG;
    }
    /* Step 5: enforce eff_max_input (64 MiB) without mutating out. */
    if ((uint64_t)len > AMM_W12_INPUT_CAP) {
        amm_set_tls_err("amm: input exceeds 64 MiB extract_meta limit");
        return AMM_ERR_LIMIT_EXCEEDED;
    }
    /* Step 6: submit to worker thread. */
    AmmRequest req;
    memset(&req, 0, sizeof(req));
    req.kind = AMM_CMD_EXTRACT_META;
    req.in_ptr = data;
    req.in_len = len;

    AmmError rc = amm_submit(&req);
    if (rc != AMM_OK) {
        /* Step 7: reset out to initialized-empty preserving struct_size. */
        amm_meta_init(out);
        return rc;
    }

    uint32_t lens[3];
    lens[0] = amm_load_u32_le(req.meta_lens_wire + 0);
    lens[1] = amm_load_u32_le(req.meta_lens_wire + 4);
    lens[2] = amm_load_u32_le(req.meta_lens_wire + 8);
    for (int i = 0; i < 3; ++i) {
        if ((lens[i] > 0u && (req.meta_alloc_ctx.buf[i] == NULL ||
                              req.meta_alloc_ctx.len[i] != (size_t)lens[i])) ||
            (lens[i] == 0u && req.meta_alloc_ctx.buf[i] != NULL)) {
            for (int j = 0; j < 3; ++j) {
                free(req.meta_alloc_ctx.buf[j]);
            }
            amm_meta_init(out);
            amm_latch_trapped();
            amm_set_tls_err("amm: internal extract_meta output length mismatch");
            return AMM_ERR_TRAPPED;
        }
    }

    out->icc_data = req.meta_alloc_ctx.buf[0];
    out->icc_len = (size_t)lens[0];
    out->exif_data = req.meta_alloc_ctx.buf[1];
    out->exif_len = (size_t)lens[1];
    out->xmp_data = req.meta_alloc_ctx.buf[2];
    out->xmp_len = (size_t)lens[2];
    return AMM_OK;
#endif
}

const char *amm_last_error(void) {
    return amm_tls_err;
}

static AmmError amm_shutdown_finish(bool trapped, bool teardown_failed, const char *teardown_err) {
    if (teardown_failed) {
        amm_set_tls_err(teardown_err);
        return AMM_ERR_TRAPPED;
    }
    if (trapped) {
        amm_set_tls_err("amm: runtime is trapped");
        return AMM_ERR_TRAPPED;
    }
    amm_set_tls_err("");
    return AMM_OK;
}

static AmmError amm_shutdown_impl(void) {
    pthread_mutex_lock(&g_cmd_mu);

    while (g_lifecycle == AMM_LC_STARTING) {
        pthread_cond_wait(&g_idle_cv, &g_cmd_mu);
    }
    if (g_lifecycle == AMM_LC_INIT) {
        g_lifecycle = AMM_LC_SHUTDOWN;
        pthread_cond_broadcast(&g_idle_cv);
        pthread_cond_broadcast(&g_shutdown_cv);
        bool trapped = g_trapped;
        bool td_fail = g_teardown_failed;
        char td_err[512];
        memcpy(td_err, g_teardown_err, sizeof(td_err));
        pthread_mutex_unlock(&g_cmd_mu);
        return amm_shutdown_finish(trapped, td_fail, td_err);
    }
    if (g_lifecycle == AMM_LC_SHUTDOWN) {
        bool trapped = g_trapped;
        bool td_fail = g_teardown_failed;
        char td_err[512];
        memcpy(td_err, g_teardown_err, sizeof(td_err));
        pthread_mutex_unlock(&g_cmd_mu);
        return amm_shutdown_finish(trapped, td_fail, td_err);
    }
    if (g_lifecycle == AMM_LC_DRAINING) {
        while (g_lifecycle != AMM_LC_SHUTDOWN) {
            pthread_cond_wait(&g_shutdown_cv, &g_cmd_mu);
        }
        bool trapped = g_trapped;
        bool td_fail = g_teardown_failed;
        char td_err[512];
        memcpy(td_err, g_teardown_err, sizeof(td_err));
        pthread_mutex_unlock(&g_cmd_mu);
        return amm_shutdown_finish(trapped, td_fail, td_err);
    }

    /* AMM_LC_RUNNING: single join owner drains any in-flight request, stops worker, and joins. */
    g_lifecycle = AMM_LC_DRAINING;
    pthread_cond_broadcast(&g_idle_cv);
    while (g_slot_busy) {
        pthread_cond_wait(&g_idle_cv, &g_cmd_mu);
    }

    AmmRequest stop_req;
    memset(&stop_req, 0, sizeof(stop_req));
    stop_req.kind = AMM_CMD_STOP;
    g_active_req = &stop_req;
    g_has_cmd = 1;
    pthread_cond_signal(&g_cmd_cv);
    pthread_mutex_unlock(&g_cmd_mu);

    (void)pthread_join(g_worker, NULL);

    pthread_mutex_lock(&g_cmd_mu);
    g_active_req = NULL;
    g_lifecycle = AMM_LC_SHUTDOWN;
    pthread_cond_broadcast(&g_shutdown_cv);
    pthread_cond_broadcast(&g_idle_cv);
    bool trapped = g_trapped;
    bool td_fail = g_teardown_failed;
    char td_err[512];
    memcpy(td_err, g_teardown_err, sizeof(td_err));
    pthread_mutex_unlock(&g_cmd_mu);
    return amm_shutdown_finish(trapped, td_fail, td_err);
}

AmmError amm_shutdown(void) {
    int old_cancel = 0;
    amm_cancel_disable(&old_cancel);
    AmmError rc = amm_shutdown_impl();
    amm_cancel_restore(old_cancel);
    return rc;
}

void amm_image_free(AmmImage *img) {
    if (img == NULL) {
        return;
    }
    if (img->data != NULL) {
        free(img->data);
    }
    amm_image_init(img);
}

void amm_buffer_free(uint8_t *buf) {
    if (buf != NULL) {
        free(buf);
    }
}
