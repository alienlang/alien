/*
 * Alien Mobile Media C11 Core SDK: Razor-thin owned-worker lifecycle,
 * single-pass host output allocation, and C11 ABI boundary shim.
 */
#if !defined(_POSIX_C_SOURCE)
#define _POSIX_C_SOURCE 200809L
#endif

#include "amm_core.h"

#include <limits.h>
#include <pthread.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

extern int32_t     amm_alien_lib_init(void);
extern int32_t     amm_alien_lib_thread_detach(void);
extern int32_t     amm_alien_lib_shutdown(void);
extern const char *amm_alien_last_error(void);
extern int64_t     amm_profile_level(void);
extern int64_t     amm_native_exif_orient(const void *in_ptr, int64_t in_len, void *err_ptr, int64_t err_cap);
extern int64_t     amm_native_decode(const void *in_ptr, int64_t in_len, const void *limits_ptr,
                                     void *alloc_ctx, void *meta_ptr, void *err_ptr, int64_t err_cap);
#if AMM_PROFILE >= 1
extern int64_t     amm_native_encode(const void *pix_ptr, int64_t pix_len, int64_t w, int64_t h,
                                     int64_t pix_fmt, int64_t dst_fmt, int64_t quality, const void *limits_ptr,
                                     void *alloc_ctx, void *meta_ptr, void *err_ptr, int64_t err_cap);
extern int64_t     amm_native_camera_grade(const void *nv21_ptr, int64_t nv21_len, int64_t src_w, int64_t src_h,
                                           int64_t y_stride, int64_t uv_stride, int64_t dst_w, int64_t dst_h,
                                           int64_t preset_id, int64_t frame_seed, void *out_ptr, int64_t out_cap,
                                           void *err_ptr, int64_t err_cap);
extern int64_t     amm_native_probe(const void *in_ptr, int64_t in_len, void *probe_ptr, void *err_ptr, int64_t err_cap);
extern int64_t     amm_native_decode_region(const void *in_ptr, int64_t in_len, int64_t rx, int64_t ry,
                                            int64_t rw, int64_t rh, const void *limits_ptr, void *alloc_ctx,
                                            void *meta_ptr, void *err_ptr, int64_t err_cap);
extern int64_t     amm_native_extract_meta(const void *in_ptr, int64_t in_len, void *meta_alloc_ctx,
                                           void *lens_ptr, void *err_ptr, int64_t err_cap);
extern int64_t     amm_native_decode_thumbnail(const void *in_ptr, int64_t in_len, int64_t max_w, int64_t max_h,
                                               const void *limits_ptr, void *alloc_ctx, void *meta_ptr,
                                               void *err_ptr, int64_t err_cap);
#endif

#define AMM_MAX_SPAN_BYTES  UINT64_C(268435456)
#define AMM_W12_INPUT_CAP   UINT64_C(67108864)
#define AMM_U60_MAX         ((UINT64_C(1) << 60) - UINT64_C(1))

_Static_assert(offsetof(AmmImage, struct_size) == 0u, "AmmImage.struct_size != 0");
_Static_assert(offsetof(AmmProbe, struct_size) == 0u, "AmmProbe.struct_size != 0");
_Static_assert(offsetof(AmmMeta, struct_size) == 0u, "AmmMeta.struct_size != 0");

typedef enum { AMM_LC_INIT, AMM_LC_STARTING, AMM_LC_RUNNING, AMM_LC_DRAINING, AMM_LC_SHUTDOWN } AmmLifecycle;
typedef enum {
    AMM_CMD_NONE, AMM_CMD_EXIF, AMM_CMD_DECODE, AMM_CMD_ENCODE, AMM_CMD_CAMERA,
    AMM_CMD_STOP, AMM_CMD_PROBE, AMM_CMD_DECODE_REGION, AMM_CMD_EXTRACT_META, AMM_CMD_DECODE_THUMBNAIL
} AmmCmdKind;

typedef struct { uint8_t *buf; size_t len; } AmmAllocCtx;
typedef struct { uint8_t *buf[3]; size_t len[3]; } AmmMetaAllocCtx;

typedef struct {
    AmmCmdKind      kind;
    const uint8_t  *in_ptr;
    size_t          in_len, out_cap;
    uint8_t         limits_wire[56], meta_wire[24], probe_wire[32], meta_lens_wire[16];
    uint32_t        w, h, rx, ry, y_stride, uv_stride, dst_w, dst_h;
    uint32_t        pix_fmt, dst_fmt, quality, preset_id, frame_seed;
    uint8_t        *out_rgba;
    AmmAllocCtx     alloc_ctx;
    AmmMetaAllocCtx meta_alloc_ctx;
    uint8_t         out_orient;
    AmmError        rc;
    bool            done;
    char            err_msg[512];
} AmmRequest;

static pthread_mutex_t g_cmd_mu = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t  g_cmd_cv = PTHREAD_COND_INITIALIZER, g_done_cv = PTHREAD_COND_INITIALIZER;
static pthread_cond_t  g_idle_cv = PTHREAD_COND_INITIALIZER, g_shutdown_cv = PTHREAD_COND_INITIALIZER;

static AmmLifecycle    g_lifecycle = AMM_LC_INIT;
static bool            g_trapped, g_teardown_failed, g_rt_inited;
static char            g_teardown_err[512];
static int             g_init_done, g_init_ok, g_slot_busy, g_has_cmd;
static pthread_t       g_worker;
static AmmRequest     *g_active_req;
static _Thread_local char amm_tls_err[512];

#if !defined(__ANDROID__)
static void amm_cancel_disable(int *s) { (void)pthread_setcancelstate(PTHREAD_CANCEL_DISABLE, s); }
static void amm_cancel_restore(int s) { (void)pthread_setcancelstate(s, NULL); }
#else
static void amm_cancel_disable(int *s) { *s = 0; }
static void amm_cancel_restore(int s) { (void)s; }
#endif

#ifdef AMM_TESTING
static AmmTestHooks g_hooks;
#if AMM_PROFILE >= 1
static int g_amm_fail_meta_slot = -1;
void amm_test_set_fail_meta_slot(int slot) {
    pthread_mutex_lock(&g_cmd_mu); g_amm_fail_meta_slot = slot; pthread_mutex_unlock(&g_cmd_mu);
}
#endif

void amm_test_set_hooks(const AmmTestHooks *hooks) {
    pthread_mutex_lock(&g_cmd_mu);
    if (hooks != NULL) g_hooks = *hooks; else memset(&g_hooks, 0, sizeof(g_hooks));
    pthread_mutex_unlock(&g_cmd_mu);
}

void amm_test_reset_after_shutdown(void) {
    pthread_mutex_lock(&g_cmd_mu);
    if (g_lifecycle == AMM_LC_SHUTDOWN && !g_slot_busy && !g_has_cmd) {
        g_lifecycle = AMM_LC_INIT; g_trapped = g_teardown_failed = g_rt_inited = false;
        g_teardown_err[0] = '\0'; g_init_done = g_init_ok = 0; g_active_req = NULL;
        memset(&g_hooks, 0, sizeof(g_hooks));
#if AMM_PROFILE >= 1
        g_amm_fail_meta_slot = -1;
#endif
    }
    pthread_mutex_unlock(&g_cmd_mu);
}

static void amm_sleep_ms(int ms) {
    if (ms <= 0) return;
    struct timespec ts = { ms / 1000, (long)(ms % 1000) * 1000000L };
    nanosleep(&ts, NULL);
}
#endif

static AmmError amm_err(AmmError code, const char *msg) {
    if (msg == NULL || msg[0] == '\0') { amm_tls_err[0] = '\0'; return code; }
    size_t n = strlen(msg);
    if (n >= sizeof(amm_tls_err)) n = sizeof(amm_tls_err) - 1u;
    memcpy(amm_tls_err, msg, n); amm_tls_err[n] = '\0';
    return code;
}

static void amm_zero_struct(void *p, size_t sz) {
    if (p == NULL) return;
    memset(p, 0, sz);
    uint32_t s = (uint32_t)sz; memcpy(p, &s, sizeof(s));
}

static void amm_store_u32_le(uint8_t *p, uint32_t v) {
    p[0] = (uint8_t)(v & 0xFFu); p[1] = (uint8_t)((v >> 8) & 0xFFu);
    p[2] = (uint8_t)((v >> 16) & 0xFFu); p[3] = (uint8_t)((v >> 24) & 0xFFu);
}

static void amm_store_u64_le(uint8_t *p, uint64_t v) {
    amm_store_u32_le(p, (uint32_t)(v & UINT64_C(0xFFFFFFFF))); amm_store_u32_le(p + 4, (uint32_t)(v >> 32));
}

static uint32_t amm_load_u32_le(const uint8_t *p) {
    return (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
}

static bool amm_spans_overlap(const void *a, size_t alen, const void *b, size_t blen) {
    if (a == NULL || b == NULL || !alen || !blen) return false;
    uintptr_t a0 = (uintptr_t)a, b0 = (uintptr_t)b;
    return (a0 == b0) ? true : (a0 < b0 ? (b0 - a0) < alen : (a0 - b0) < blen);
}

static size_t amm_lim_span(const AmmLimits *l) {
    return (l == NULL) ? 0u : ((l->struct_size == (uint32_t)sizeof(AmmLimits)) ? sizeof(AmmLimits) : sizeof(uint32_t));
}

static bool amm_load_and_pack_limits(const AmmLimits *limits, AmmLimits *eff, uint8_t wire[56]) {
    if (limits != NULL) {
        if (limits->struct_size != (uint32_t)sizeof(AmmLimits)) return false;
        *eff = *limits;
    } else {
        *eff = amm_limits_default();
    }
    if (!eff->max_width || !eff->max_height || !eff->max_pixels || eff->max_pixels > AMM_U60_MAX ||
        !eff->max_bytes || eff->max_bytes > AMM_U60_MAX || !eff->max_frames ||
        !eff->max_input_bytes || !eff->max_output_bytes || eff->auto_orient > 1u) {
        return false;
    }
    amm_store_u64_le(wire + 0, eff->max_width);  amm_store_u64_le(wire + 8, eff->max_height);
    amm_store_u64_le(wire + 16, eff->max_pixels); amm_store_u64_le(wire + 24, eff->max_bytes);
    amm_store_u64_le(wire + 32, eff->max_frames); amm_store_u64_le(wire + 40, eff->max_input_bytes);
    amm_store_u32_le(wire + 48, eff->auto_orient); amm_store_u32_le(wire + 52, eff->max_output_bytes);
    return true;
}

static AmmError amm_check_in_span(const uint8_t *in, size_t in_len, uint64_t eff_cap, const char *cap_err) {
    if (in == NULL || !in_len || (uint64_t)in_len > AMM_MAX_SPAN_BYTES) {
        return amm_err(AMM_ERR_INVALID_ARG, "amm: invalid input span");
    }
    return ((uint64_t)in_len > eff_cap) ? amm_err(AMM_ERR_LIMIT_EXCEEDED, cap_err) : AMM_OK;
}

static bool amm_image_out_valid(const AmmImage *out) {
    if (out != NULL && out->struct_size == (uint32_t)sizeof(AmmImage) && out->data == NULL) return true;
    (void)amm_err(AMM_ERR_INVALID_ARG, "amm: out must be non-NULL, initialized, with out->data == NULL");
    return false;
}

void *amm_host_alloc(void *vctx, int64_t nbytes) {
    AmmAllocCtx *ctx = (AmmAllocCtx *)vctx;
    if (ctx == NULL || nbytes < 0 || (uint64_t)nbytes > AMM_MAX_SPAN_BYTES || ctx->buf != NULL) return NULL;
    uint8_t *p = (uint8_t *)malloc((nbytes > 0) ? (size_t)nbytes : 1u);
    if (p == NULL) return NULL;
    ctx->buf = p; ctx->len = (size_t)nbytes;
    return p;
}

#if AMM_PROFILE >= 1
void *amm_host_alloc_meta(void *vctx, int64_t slot, int64_t nbytes) {
    AmmMetaAllocCtx *ctx = (AmmMetaAllocCtx *)vctx;
    if (ctx == NULL || slot < 0 || slot >= 3 || nbytes <= 0 ||
        (uint64_t)nbytes > AMM_MAX_SPAN_BYTES || ctx->buf[slot] != NULL) return NULL;
#ifdef AMM_TESTING
    pthread_mutex_lock(&g_cmd_mu); int fail_slot = g_amm_fail_meta_slot; pthread_mutex_unlock(&g_cmd_mu);
    if (fail_slot >= 0 && slot == (int64_t)fail_slot) return NULL;
#endif
    uint8_t *p = (uint8_t *)malloc((size_t)nbytes);
    if (p == NULL) return NULL;
    ctx->buf[slot] = p; ctx->len[slot] = (size_t)nbytes;
    return p;
}
#endif

static bool amm_out_contract_ok(const AmmRequest *req) {
    return req->alloc_ctx.buf != NULL && (size_t)amm_load_u32_le(req->meta_wire + 20) == req->alloc_ctx.len;
}

#if AMM_PROFILE >= 1
static bool amm_meta_contract_ok(const AmmRequest *req) {
    for (int i = 0; i < 3; ++i) {
        uint32_t expected = amm_load_u32_le(req->meta_lens_wire + (size_t)i * 4u);
        if (expected > 0u) {
            if (req->meta_alloc_ctx.buf[i] == NULL || req->meta_alloc_ctx.len[i] != (size_t)expected) return false;
        } else if (req->meta_alloc_ctx.buf[i] != NULL) return false;
    }
    return true;
}
#endif

static void amm_free_req_allocs(AmmRequest *req) {
    free(req->alloc_ctx.buf); req->alloc_ctx.buf = NULL; req->alloc_ctx.len = 0u;
#if AMM_PROFILE >= 1
    for (int i = 0; i < 3; ++i) {
        free(req->meta_alloc_ctx.buf[i]); req->meta_alloc_ctx.buf[i] = NULL; req->meta_alloc_ctx.len[i] = 0u;
    }
#endif
}

static void amm_worker_exec_req(AmmRequest *req, bool *out_trapped) {
    *out_trapped = false; req->err_msg[0] = '\0';
    int64_t raw_rc = 0, ecap = (int64_t)sizeof(req->err_msg);
    bool ok = false;

#ifdef AMM_TESTING
    pthread_mutex_lock(&g_cmd_mu);
    void (*enter_hook)(void) = g_hooks.on_cmd_enter_hook;
    int delay_ms = g_hooks.delay_cmd_ms, force_trap = g_hooks.force_trap_once;
    if (force_trap) g_hooks.force_trap_once = 0;
    pthread_mutex_unlock(&g_cmd_mu);
    if (enter_hook != NULL) enter_hook();
    if (delay_ms > 0) amm_sleep_ms(delay_ms);
    if (force_trap) goto handle_err;
#endif

    switch (req->kind) {
    case AMM_CMD_EXIF:
        raw_rc = amm_native_exif_orient(req->in_ptr, (int64_t)req->in_len, req->err_msg, ecap);
        if (raw_rc >= 1 && raw_rc <= 8) { req->out_orient = (uint8_t)raw_rc; req->rc = AMM_OK; return; }
        break;
    case AMM_CMD_DECODE:
        raw_rc = amm_native_decode(req->in_ptr, (int64_t)req->in_len, req->limits_wire, &req->alloc_ctx, req->meta_wire, req->err_msg, ecap);
        ok = (raw_rc == 1 && amm_out_contract_ok(req)); break;
#if AMM_PROFILE >= 1
    case AMM_CMD_ENCODE:
        raw_rc = amm_native_encode(req->in_ptr, (int64_t)req->in_len, (int64_t)req->w, (int64_t)req->h,
                                   (int64_t)req->pix_fmt, (int64_t)req->dst_fmt, (int64_t)req->quality,
                                   req->limits_wire, &req->alloc_ctx, req->meta_wire, req->err_msg, ecap);
        ok = (raw_rc == 1 && amm_out_contract_ok(req)); break;
    case AMM_CMD_CAMERA:
        raw_rc = amm_native_camera_grade(req->in_ptr, (int64_t)req->in_len, (int64_t)req->w, (int64_t)req->h,
                                         (int64_t)req->y_stride, (int64_t)req->uv_stride, (int64_t)req->dst_w,
                                         (int64_t)req->dst_h, (int64_t)req->preset_id, (int64_t)req->frame_seed,
                                         req->out_rgba, (int64_t)req->out_cap, req->err_msg, ecap);
        ok = (raw_rc == 1); break;
    case AMM_CMD_PROBE:
        raw_rc = amm_native_probe(req->in_ptr, (int64_t)req->in_len, req->probe_wire, req->err_msg, ecap);
        ok = (raw_rc == 1); break;
    case AMM_CMD_DECODE_REGION:
        raw_rc = amm_native_decode_region(req->in_ptr, (int64_t)req->in_len, (int64_t)req->rx, (int64_t)req->ry,
                                          (int64_t)req->w, (int64_t)req->h, req->limits_wire, &req->alloc_ctx,
                                          req->meta_wire, req->err_msg, ecap);
        ok = (raw_rc == 1 && amm_out_contract_ok(req)); break;
    case AMM_CMD_EXTRACT_META:
        raw_rc = amm_native_extract_meta(req->in_ptr, (int64_t)req->in_len, &req->meta_alloc_ctx, req->meta_lens_wire, req->err_msg, ecap);
        ok = (raw_rc == 1 && amm_meta_contract_ok(req)); break;
    case AMM_CMD_DECODE_THUMBNAIL:
        raw_rc = amm_native_decode_thumbnail(req->in_ptr, (int64_t)req->in_len, (int64_t)req->w, (int64_t)req->h,
                                             req->limits_wire, &req->alloc_ctx, req->meta_wire, req->err_msg, ecap);
        ok = (raw_rc == 1 && amm_out_contract_ok(req)); break;
#endif
    default: raw_rc = -AMM_ERR_INVALID_ARG; break;
    }
    if (ok) { req->rc = AMM_OK; return; }
    if (raw_rc == 1) raw_rc = 0;

#ifdef AMM_TESTING
handle_err:
#endif
    amm_free_req_allocs(req);
    if (raw_rc < 0 && raw_rc >= -9) {
        req->rc = (AmmError)(-raw_rc); req->err_msg[sizeof(req->err_msg) - 1u] = '\0';
    } else {
        *out_trapped = true; req->rc = AMM_ERR_TRAPPED;
        const char *e = amm_alien_last_error(), *s = (e != NULL && e[0] != '\0') ? e : "amm: runtime trap";
        size_t n = strlen(s);
        if (n >= sizeof(req->err_msg)) n = sizeof(req->err_msg) - 1u;
        memcpy(req->err_msg, s, n); req->err_msg[n] = '\0';
    }
}

static void *amm_worker_main(void *arg) {
    (void)arg;
    int init_rc = 0;
#ifdef AMM_TESTING
    pthread_mutex_lock(&g_cmd_mu);
    int delay_ms = g_hooks.delay_start_ms, force_fail = g_hooks.fail_lib_init;
    void (*start_hook)(void) = g_hooks.on_starting_hook;
    pthread_mutex_unlock(&g_cmd_mu);
    if (start_hook != NULL) start_hook();
    if (delay_ms > 0) amm_sleep_ms(delay_ms);
    init_rc = force_fail ? -1 : amm_alien_lib_init();
#else
    init_rc = amm_alien_lib_init();
#endif

    pthread_mutex_lock(&g_cmd_mu);
    g_init_ok = (init_rc == 0) ? 1 : 0; g_init_done = 1;
    pthread_cond_broadcast(&g_idle_cv);
    if (!g_init_ok) { pthread_mutex_unlock(&g_cmd_mu); return NULL; }

    for (;;) {
        while (!g_has_cmd) pthread_cond_wait(&g_cmd_cv, &g_cmd_mu);
        AmmRequest *req = g_active_req; g_has_cmd = 0;
        if (req == NULL || req->kind == AMM_CMD_STOP) {
            bool rt_inited = g_rt_inited;
#ifdef AMM_TESTING
            int fail_td = g_hooks.fail_teardown;
#endif
            pthread_mutex_unlock(&g_cmd_mu);
            if (rt_inited) {
                int32_t detach_rc = amm_alien_lib_thread_detach(), shut_rc = amm_alien_lib_shutdown();
#ifdef AMM_TESTING
                if (fail_td) shut_rc = -1;
#endif
                if (detach_rc != 0 || shut_rc != 0) {
                    pthread_mutex_lock(&g_cmd_mu);
                    g_trapped = g_teardown_failed = true;
                    snprintf(g_teardown_err, sizeof(g_teardown_err),
                             "amm: runtime teardown failed (detach=%d, shutdown=%d)", (int)detach_rc, (int)shut_rc);
                    pthread_mutex_unlock(&g_cmd_mu);
                }
            }
            return NULL;
        }
        pthread_mutex_unlock(&g_cmd_mu);
        bool trapped = false;
        amm_worker_exec_req(req, &trapped);
        pthread_mutex_lock(&g_cmd_mu);
        if (trapped) g_trapped = true;
        req->done = true; pthread_cond_signal(&g_done_cv);
    }
}

static int amm_spawn_worker(void) {
#ifdef AMM_TESTING
    if (g_hooks.fail_pthread_create) return -1;
#endif
    pthread_attr_t attr;
    int rc = pthread_attr_init(&attr);
    if (rc == 0) {
        (void)pthread_attr_setstacksize(&attr, (size_t)8u * 1024u * 1024u);
        rc = pthread_create(&g_worker, &attr, amm_worker_main, NULL);
        (void)pthread_attr_destroy(&attr);
    }
    return rc;
}

static AmmError amm_fail_startup_locked(const char *msg) {
    g_trapped = true; g_lifecycle = AMM_LC_SHUTDOWN;
    pthread_cond_broadcast(&g_idle_cv); pthread_cond_broadcast(&g_shutdown_cv);
    pthread_mutex_unlock(&g_cmd_mu);
    return amm_err(AMM_ERR_TRAPPED, msg);
}

static AmmError amm_submit_impl(AmmRequest *req) {
    pthread_mutex_lock(&g_cmd_mu);
    for (;;) {
        if (g_trapped) { pthread_mutex_unlock(&g_cmd_mu); return amm_err(AMM_ERR_TRAPPED, "amm: runtime is trapped"); }
        if (g_lifecycle >= AMM_LC_DRAINING) { pthread_mutex_unlock(&g_cmd_mu); return amm_err(AMM_ERR_SHUTDOWN, "amm: runtime is shut down"); }
        if (g_lifecycle == AMM_LC_INIT) {
            g_lifecycle = AMM_LC_STARTING; g_init_done = g_init_ok = 0;
            if (amm_spawn_worker() != 0) return amm_fail_startup_locked("amm: worker spawn failed");
            while (!g_init_done) pthread_cond_wait(&g_idle_cv, &g_cmd_mu);
            if (!g_init_ok) {
                pthread_mutex_unlock(&g_cmd_mu); (void)pthread_join(g_worker, NULL); pthread_mutex_lock(&g_cmd_mu);
                return amm_fail_startup_locked("amm: alien_lib_init failed");
            }
            g_rt_inited = true; g_lifecycle = AMM_LC_RUNNING; pthread_cond_broadcast(&g_idle_cv);
            break;
        }
        if (g_lifecycle == AMM_LC_STARTING || g_slot_busy) { pthread_cond_wait(&g_idle_cv, &g_cmd_mu); continue; }
        break;
    }

    req->done = false; g_active_req = req; g_slot_busy = g_has_cmd = 1;
    pthread_cond_signal(&g_cmd_cv);
    while (!req->done) pthread_cond_wait(&g_done_cv, &g_cmd_mu);

    AmmError rc = req->rc; (void)amm_err(rc, req->err_msg);
    g_active_req = NULL; g_slot_busy = 0;
    pthread_cond_broadcast(&g_idle_cv); pthread_mutex_unlock(&g_cmd_mu);
    return rc;
}

static AmmError amm_submit(AmmRequest *req) {
    int old_cancel = 0; amm_cancel_disable(&old_cancel);
    AmmError rc = amm_submit_impl(req);
    amm_cancel_restore(old_cancel);
    return rc;
}

static void amm_latch_trapped(void) {
    pthread_mutex_lock(&g_cmd_mu); g_trapped = true; pthread_cond_broadcast(&g_idle_cv); pthread_mutex_unlock(&g_cmd_mu);
}

static AmmError amm_take_out_buf(AmmRequest *req, uint8_t **buf_out, size_t *len_out, const char *err_msg) {
    size_t olen = (size_t)amm_load_u32_le(req->meta_wire + 20);
    if (req->alloc_ctx.buf == NULL || olen != req->alloc_ctx.len) {
        free(req->alloc_ctx.buf); amm_latch_trapped(); return amm_err(AMM_ERR_TRAPPED, err_msg);
    }
    *buf_out = req->alloc_ctx.buf; *len_out = olen;
    return AMM_OK;
}

/* flags: bit 0 = has_orient, bit 1 = init_early, bit 2 = check_dims (w/h > 0). */
static AmmError amm_run_image_op(AmmRequest *req, const AmmLimits *limits, AmmImage *out, unsigned flags) {
    if (amm_spans_overlap(req->in_ptr, req->in_len, out, sizeof(*out)) ||
        amm_spans_overlap(limits, amm_lim_span(limits), out, sizeof(*out))) {
        return amm_err(AMM_ERR_INVALID_ARG, "amm: overlapping image decode arguments");
    }
    if (flags & 2u) amm_image_init(out);

    AmmLimits eff;
    if (!amm_load_and_pack_limits(limits, &eff, req->limits_wire)) return amm_err(AMM_ERR_INVALID_ARG, "amm: invalid AmmLimits");
    if ((flags & 4u) && (!req->w || !req->h)) return amm_err(AMM_ERR_INVALID_ARG, "amm: invalid decode_region dimensions");
    uint64_t cap = ((uint64_t)eff.max_input_bytes < AMM_W12_INPUT_CAP) ? (uint64_t)eff.max_input_bytes : AMM_W12_INPUT_CAP;
    AmmError rc = amm_check_in_span(req->in_ptr, req->in_len, cap, "amm: input exceeds effective max_input_bytes");
    if (rc != AMM_OK) return rc;

    rc = amm_submit(req);
    if (rc != AMM_OK) { amm_image_init(out); return rc; }

    uint8_t *buf = NULL; size_t olen = 0u;
    rc = amm_take_out_buf(req, &buf, &olen, "amm: internal image output length mismatch");
    if (rc != AMM_OK) { amm_image_init(out); return rc; }

    uint32_t ori_word = amm_load_u32_le(req->meta_wire + 16);
    out->data = buf; out->len = olen;
    out->width = amm_load_u32_le(req->meta_wire + 0); out->height = amm_load_u32_le(req->meta_wire + 4);
    out->channels = (uint8_t)amm_load_u32_le(req->meta_wire + 8);
    out->pixel_format = amm_load_u32_le(req->meta_wire + 12);
    out->orientation = (flags & 1u) ? (uint8_t)(ori_word & 0xFFu) : 1u;
    out->orientation_applied = (flags & 1u) ? (uint8_t)((ori_word >> 8) & 0xFFu) : 0u;
    return AMM_OK;
}

#if AMM_PROFILE >= 1
static AmmError amm_submit_simple_req(AmmRequest *req, AmmCmdKind kind, const uint8_t *data, size_t len,
                                      void *out, size_t out_sz) {
    if (amm_spans_overlap(data, len, out, out_sz)) return amm_err(AMM_ERR_INVALID_ARG, "amm: overlapping arguments");
    AmmError rc = amm_check_in_span(data, len, AMM_W12_INPUT_CAP, "amm: input exceeds 64 MiB limit");
    if (rc != AMM_OK) return rc;
    memset(req, 0, sizeof(*req)); req->kind = kind; req->in_ptr = data; req->in_len = len;
    rc = amm_submit(req);
    if (rc != AMM_OK) amm_zero_struct(out, out_sz);
    return rc;
}
#endif

uint32_t amm_abi_version(void) { return AMM_ABI_VERSION_CURRENT; }
void amm_image_init(AmmImage *img) { amm_zero_struct(img, sizeof(*img)); }
void amm_probe_init(AmmProbe *out) { amm_zero_struct(out, sizeof(*out)); }
void amm_meta_init(AmmMeta *out) { amm_zero_struct(out, sizeof(*out)); }
void amm_buffer_free(uint8_t *buf) { free(buf); }
const char *amm_last_error(void) { return amm_tls_err; }

void amm_image_free(AmmImage *img) {
    if (img == NULL) return;
    free(img->data); amm_image_init(img);
}

void amm_meta_free(AmmMeta *meta) {
    if (meta == NULL) return;
    free(meta->icc_data); free(meta->exif_data); free(meta->xmp_data); amm_meta_init(meta);
}

AmmLimits amm_limits_default(void) {
    AmmLimits lim = { (uint32_t)sizeof(AmmLimits), 16384u, 16384u, UINT64_C(16777216), UINT64_C(67108864),
                      64u, 67108864u, 67108864u, 1u };
    return lim;
}

AmmError amm_exif_orientation(const uint8_t *in, size_t in_len, uint8_t *out_orientation) {
    if (out_orientation == NULL) return amm_err(AMM_ERR_INVALID_ARG, "amm: out_orientation is NULL");
    if (amm_spans_overlap(in, in_len, out_orientation, sizeof(*out_orientation))) {
        return amm_err(AMM_ERR_INVALID_ARG, "amm: overlapping exif arguments");
    }
    *out_orientation = 1u;
    AmmError rc = amm_check_in_span(in, in_len, AMM_W12_INPUT_CAP, "amm: input exceeds 64 MiB exif_orientation limit");
    if (rc != AMM_OK) return rc;
    AmmRequest req = { .kind = AMM_CMD_EXIF, .in_ptr = in, .in_len = in_len };
    rc = amm_submit(&req);
    if (rc == AMM_OK) *out_orientation = req.out_orient;
    return rc;
}

AmmError amm_decode(const uint8_t *in, size_t in_len, const AmmLimits *limits, AmmImage *out) {
    if (!amm_image_out_valid(out)) return AMM_ERR_INVALID_ARG;
    AmmRequest req = { .kind = AMM_CMD_DECODE, .in_ptr = in, .in_len = in_len };
    return amm_run_image_op(&req, limits, out, 3u);
}

AmmError amm_encode(const uint8_t *pixels, size_t pixels_len, uint32_t w, uint32_t h,
                    AmmPixelFormat pix_fmt, AmmContainerFormat dst_fmt, uint8_t quality,
                    const AmmLimits *limits, uint8_t **out_buf, size_t *out_len) {
    size_t lsz = amm_lim_span(limits);
    if (amm_spans_overlap(out_buf, sizeof(*out_buf), out_len, sizeof(*out_len)) ||
        amm_spans_overlap(pixels, pixels_len, out_buf, sizeof(*out_buf)) ||
        amm_spans_overlap(limits, lsz, out_buf, sizeof(*out_buf)) ||
        amm_spans_overlap(pixels, pixels_len, out_len, sizeof(*out_len)) ||
        amm_spans_overlap(limits, lsz, out_len, sizeof(*out_len))) {
        return amm_err(AMM_ERR_INVALID_ARG, "amm: overlapping encode arguments");
    }
    if (out_buf != NULL) *out_buf = NULL;
    if (out_len != NULL) *out_len = 0u;
    if (out_buf == NULL || out_len == NULL) return amm_err(AMM_ERR_INVALID_ARG, "amm: out_buf and out_len must be non-NULL");

#if AMM_PROFILE < 1
    (void)pixels; (void)pixels_len; (void)w; (void)h; (void)pix_fmt; (void)dst_fmt; (void)quality; (void)limits;
    return amm_err(AMM_ERR_PROFILE_DISABLED, "amm: encode disabled in AMM_PROFILE=0 (decode-only)");
#else
    AmmLimits eff;
    AmmRequest req = {
        .kind = AMM_CMD_ENCODE, .in_ptr = pixels, .in_len = pixels_len,
        .w = w, .h = h, .pix_fmt = pix_fmt, .dst_fmt = dst_fmt, .quality = quality
    };
    if (!amm_load_and_pack_limits(limits, &eff, req.limits_wire)) return amm_err(AMM_ERR_INVALID_ARG, "amm: invalid AmmLimits");
    if (dst_fmt < AMM_FMT_PNG || dst_fmt > AMM_FMT_JPEG) return amm_err(AMM_ERR_UNSUPPORTED_FORMAT, "amm: unsupported destination container format");
    uint64_t bpp = (pix_fmt == AMM_PIX_GRAY8) ? 1u : (pix_fmt == AMM_PIX_RGB8) ? 3u : (pix_fmt == AMM_PIX_RGBA8) ? 4u : 0u;
    if (!bpp) return amm_err(AMM_ERR_INVALID_ARG, "amm: invalid pixel format");
    if (pix_fmt == AMM_PIX_RGBA8 && (dst_fmt == AMM_FMT_JPEG || dst_fmt == AMM_FMT_WEBP_VP8)) {
        return amm_err(AMM_ERR_INVALID_ARG, "amm: RGBA8 is not supported by JPEG or WebP-VP8");
    }
    if (pixels == NULL || !w || !h || quality > 100u) return amm_err(AMM_ERR_INVALID_ARG, "amm: invalid encode argument");
    uint64_t px_prod = (uint64_t)w * (uint64_t)h;
    if (px_prod > AMM_MAX_SPAN_BYTES / bpp || (uint64_t)pixels_len != px_prod * bpp) {
        return amm_err(AMM_ERR_INVALID_ARG, "amm: pixel buffer byte count mismatch or overflow");
    }
    if (w > eff.max_width || h > eff.max_height || px_prod > eff.max_pixels || px_prod * bpp > eff.max_bytes) {
        return amm_err(AMM_ERR_LIMIT_EXCEEDED, "amm: image exceeds encode limits");
    }
    AmmError rc = amm_submit(&req);
    return (rc != AMM_OK) ? rc : amm_take_out_buf(&req, out_buf, out_len, "amm: internal encode output length mismatch");
#endif
}

AmmError amm_camera_nv21_grade(const uint8_t *nv21, size_t nv21_len, uint32_t src_w, uint32_t src_h,
                               uint32_t y_stride, uint32_t uv_stride, uint32_t dst_w, uint32_t dst_h,
                               uint32_t preset_id, uint32_t frame_seed, uint8_t *out_rgba, size_t out_cap) {
#if AMM_PROFILE < 1
    (void)nv21; (void)nv21_len; (void)src_w; (void)src_h; (void)y_stride; (void)uv_stride;
    (void)dst_w; (void)dst_h; (void)preset_id; (void)frame_seed; (void)out_rgba; (void)out_cap;
    return amm_err(AMM_ERR_PROFILE_DISABLED, "amm: camera grading disabled in AMM_PROFILE=0 (decode-only)");
#else
    if (nv21 == NULL || out_rgba == NULL || !src_w || src_w > 4096u || !src_h || src_h > 4096u ||
        !dst_w || dst_w > 4096u || !dst_h || dst_h > 4096u || preset_id > 5u || frame_seed > 2147483647u) {
        return amm_err(AMM_ERR_INVALID_ARG, "amm: invalid camera grade argument");
    }
    uint64_t uv_h = ((uint64_t)src_h + 1u) >> 1, uv_row = (((uint64_t)src_w + 1u) >> 1) * 2u;
    if ((uint64_t)y_stride < (uint64_t)src_w || (uint64_t)uv_stride < uv_row ||
        y_stride > AMM_W12_INPUT_CAP || uv_stride > AMM_W12_INPUT_CAP) {
        return amm_err(AMM_ERR_INVALID_ARG, "amm: invalid NV21 stride");
    }
    uint64_t need_nv21 = (uint64_t)src_h * (uint64_t)y_stride + (uv_h - 1u) * (uint64_t)uv_stride + uv_row;
    if (need_nv21 > AMM_MAX_SPAN_BYTES || (uint64_t)nv21_len != need_nv21) {
        return amm_err(AMM_ERR_INVALID_ARG, "amm: NV21 buffer length invalid");
    }
    uint64_t dst_bytes = (uint64_t)dst_w * (uint64_t)dst_h * 4u;
    if (dst_bytes > AMM_W12_INPUT_CAP || (uint64_t)out_cap < dst_bytes) {
        return amm_err(AMM_ERR_LIMIT_EXCEEDED, "amm: out_rgba capacity too small");
    }
    if (amm_spans_overlap(nv21, nv21_len, out_rgba, (size_t)dst_bytes)) {
        return amm_err(AMM_ERR_INVALID_ARG, "amm: nv21 and out_rgba must not overlap");
    }
    AmmRequest req = {
        .kind = AMM_CMD_CAMERA, .in_ptr = nv21, .in_len = nv21_len, .w = src_w, .h = src_h,
        .y_stride = y_stride, .uv_stride = uv_stride, .dst_w = dst_w, .dst_h = dst_h,
        .preset_id = preset_id, .frame_seed = frame_seed, .out_rgba = out_rgba, .out_cap = (size_t)dst_bytes
    };
    return amm_submit(&req);
#endif
}

AmmError amm_probe(const uint8_t *data, size_t len, AmmProbe *out) {
    if (out == NULL || out->struct_size != (uint32_t)sizeof(AmmProbe)) {
        return amm_err(AMM_ERR_INVALID_ARG, "amm: out must be non-NULL and initialized via amm_probe_init");
    }
#if AMM_PROFILE < 1
    (void)data; (void)len;
    return amm_err(AMM_ERR_PROFILE_DISABLED, "amm: probe disabled in AMM_PROFILE=0 (decode-only)");
#else
    AmmRequest req;
    AmmError rc = amm_submit_simple_req(&req, AMM_CMD_PROBE, data, len, out, sizeof(*out));
    if (rc != AMM_OK) return rc;
    out->format = amm_load_u32_le(req.probe_wire + 0); out->width = amm_load_u32_le(req.probe_wire + 4);
    out->height = amm_load_u32_le(req.probe_wire + 8); out->channels = (uint8_t)amm_load_u32_le(req.probe_wire + 12);
    out->bit_depth = (uint8_t)amm_load_u32_le(req.probe_wire + 16); out->interlaced = (uint8_t)amm_load_u32_le(req.probe_wire + 20);
    out->progressive = (uint8_t)amm_load_u32_le(req.probe_wire + 24); out->orientation = (uint8_t)amm_load_u32_le(req.probe_wire + 28);
    return AMM_OK;
#endif
}

AmmError amm_decode_region(const uint8_t *data, size_t len, uint32_t rx, uint32_t ry,
                           uint32_t rw, uint32_t rh, const AmmLimits *limits, AmmImage *out) {
    if (!amm_image_out_valid(out)) return AMM_ERR_INVALID_ARG;
#if AMM_PROFILE < 1
    (void)data; (void)len; (void)rx; (void)ry; (void)rw; (void)rh; (void)limits;
    return amm_err(AMM_ERR_PROFILE_DISABLED, "amm: decode_region disabled in AMM_PROFILE=0 (decode-only)");
#else
    AmmRequest req = { .kind = AMM_CMD_DECODE_REGION, .in_ptr = data, .in_len = len, .rx = rx, .ry = ry, .w = rw, .h = rh };
    return amm_run_image_op(&req, limits, out, 4u);
#endif
}

AmmError amm_decode_thumbnail(const uint8_t *data, size_t len, uint32_t max_w, uint32_t max_h,
                              const AmmLimits *limits, AmmImage *out) {
    if (!amm_image_out_valid(out)) return AMM_ERR_INVALID_ARG;
#if AMM_PROFILE < 1
    (void)data; (void)len; (void)max_w; (void)max_h; (void)limits;
    return amm_err(AMM_ERR_PROFILE_DISABLED, "amm: decode_thumbnail disabled in AMM_PROFILE=0 (decode-only)");
#else
    if (!max_w || !max_h || max_w > 65535u || max_h > 65535u) {
        return amm_err(AMM_ERR_INVALID_ARG, "amm: invalid decode_thumbnail max dimensions");
    }
    AmmRequest req = { .kind = AMM_CMD_DECODE_THUMBNAIL, .in_ptr = data, .in_len = len, .w = max_w, .h = max_h };
    return amm_run_image_op(&req, limits, out, 1u);
#endif
}

AmmError amm_extract_meta(const uint8_t *data, size_t len, AmmMeta *out) {
    if (out == NULL || out->struct_size != (uint32_t)sizeof(AmmMeta) ||
        out->icc_data != NULL || out->exif_data != NULL || out->xmp_data != NULL) {
        return amm_err(AMM_ERR_INVALID_ARG, "amm: out must be non-NULL, initialized, with all owned pointers NULL");
    }
#if AMM_PROFILE < 1
    (void)data; (void)len;
    return amm_err(AMM_ERR_PROFILE_DISABLED, "amm: extract_meta disabled in AMM_PROFILE=0 (decode-only)");
#else
    AmmRequest req;
    AmmError rc = amm_submit_simple_req(&req, AMM_CMD_EXTRACT_META, data, len, out, sizeof(*out));
    if (rc != AMM_OK) return rc;
    if (!amm_meta_contract_ok(&req)) {
        amm_free_req_allocs(&req); amm_meta_init(out); amm_latch_trapped();
        return amm_err(AMM_ERR_TRAPPED, "amm: internal extract_meta output length mismatch");
    }
    out->icc_data = req.meta_alloc_ctx.buf[0];  out->icc_len = (size_t)amm_load_u32_le(req.meta_lens_wire + 0);
    out->exif_data = req.meta_alloc_ctx.buf[1]; out->exif_len = (size_t)amm_load_u32_le(req.meta_lens_wire + 4);
    out->xmp_data = req.meta_alloc_ctx.buf[2];  out->xmp_len = (size_t)amm_load_u32_le(req.meta_lens_wire + 8);
    return AMM_OK;
#endif
}

static AmmError amm_shutdown_unlock_finish(void) {
    bool trapped = g_trapped, td_fail = g_teardown_failed;
    char td_err[512]; memcpy(td_err, g_teardown_err, sizeof(td_err));
    pthread_mutex_unlock(&g_cmd_mu);
    if (td_fail) return amm_err(AMM_ERR_TRAPPED, td_err);
    return trapped ? amm_err(AMM_ERR_TRAPPED, "amm: runtime is trapped") : amm_err(AMM_OK, "");
}

static AmmError amm_shutdown_impl(void) {
    pthread_mutex_lock(&g_cmd_mu);
    while (g_lifecycle == AMM_LC_STARTING) pthread_cond_wait(&g_idle_cv, &g_cmd_mu);
    if (g_lifecycle == AMM_LC_INIT) {
        g_lifecycle = AMM_LC_SHUTDOWN;
        pthread_cond_broadcast(&g_idle_cv); pthread_cond_broadcast(&g_shutdown_cv);
        return amm_shutdown_unlock_finish();
    }
    if (g_lifecycle == AMM_LC_DRAINING) {
        while (g_lifecycle != AMM_LC_SHUTDOWN) pthread_cond_wait(&g_shutdown_cv, &g_cmd_mu);
    }
    if (g_lifecycle == AMM_LC_SHUTDOWN) return amm_shutdown_unlock_finish();

    g_lifecycle = AMM_LC_DRAINING; pthread_cond_broadcast(&g_idle_cv);
    while (g_slot_busy) pthread_cond_wait(&g_idle_cv, &g_cmd_mu);

    AmmRequest stop_req = { .kind = AMM_CMD_STOP };
    g_active_req = &stop_req; g_has_cmd = 1;
    pthread_cond_signal(&g_cmd_cv); pthread_mutex_unlock(&g_cmd_mu);
    (void)pthread_join(g_worker, NULL);

    pthread_mutex_lock(&g_cmd_mu);
    g_active_req = NULL; g_lifecycle = AMM_LC_SHUTDOWN;
    pthread_cond_broadcast(&g_shutdown_cv); pthread_cond_broadcast(&g_idle_cv);
    return amm_shutdown_unlock_finish();
}

AmmError amm_shutdown(void) {
    int old_cancel = 0; amm_cancel_disable(&old_cancel);
    AmmError rc = amm_shutdown_impl();
    amm_cancel_restore(old_cancel);
    return rc;
}
