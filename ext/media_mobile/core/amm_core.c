/* Mobile Media C11 boundary: public ABI, host allocation, TLS and the pthread worker.
 * lib/media_core_leaf_s.aln owns admission, diagnostics, wire formats and output transfer. */
#if !defined(_POSIX_C_SOURCE)
#define _POSIX_C_SOURCE 200809L
#endif
#include "amm_core.h"
#include "amm_leaf_s.h"
#include <pthread.h>
#include <stdbool.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

extern int32_t amm_alien_lib_init(void), amm_alien_lib_thread_detach(void), amm_alien_lib_shutdown(void);
extern const char *amm_alien_last_error(void);
extern int64_t amm_native_exif_orient(const void *in, int64_t n, void *e, int64_t ec);
extern int64_t amm_native_decode(const void *in, int64_t n, const void *lw, void *ac, void *mw, void *e, int64_t ec);
#if AMM_PROFILE >= 1
extern int64_t amm_native_encode(const void *p, int64_t n, int64_t w, int64_t h, int64_t pf, int64_t df,
                                 int64_t q, const void *lw, void *ac, void *mw, void *e, int64_t ec);
extern int64_t amm_native_camera_grade(const void *nv, int64_t n, int64_t sw, int64_t sh, int64_t ys, int64_t us,
                                       int64_t dw, int64_t dh, int64_t pr, int64_t sd, void *o, int64_t oc, void *e, int64_t ec);
extern int64_t amm_native_probe(const void *in, int64_t n, void *pw, void *e, int64_t ec);
extern int64_t amm_native_decode_region(const void *in, int64_t n, int64_t rx, int64_t ry, int64_t rw, int64_t rh,
                                        const void *lw, void *ac, void *mw, void *e, int64_t ec);
extern int64_t amm_native_extract_meta(const void *in, int64_t n, void *mc, void *lw, void *e, int64_t ec);
extern int64_t amm_native_decode_thumbnail(const void *in, int64_t n, int64_t mw, int64_t mh, const void *lw,
                                           void *ac, void *mt, void *e, int64_t ec);
#endif

typedef enum { AMM_LC_INIT, AMM_LC_STARTING, AMM_LC_RUNNING, AMM_LC_DRAINING, AMM_LC_SHUTDOWN } AmmLifecycle;
/* Fixed tags shared with amm_s_gate/admit/result/publish. No C enum is embedded in a wire record. */
typedef enum {
    AMM_CMD_EXIF = 1, AMM_CMD_DECODE = 2, AMM_CMD_ENCODE = 3, AMM_CMD_CAMERA = 4,
    AMM_CMD_PROBE = 6, AMM_CMD_DECODE_REGION = 7, AMM_CMD_EXTRACT_META = 8, AMM_CMD_DECODE_THUMBNAIL = 9
} AmmCmdKind;
typedef struct { uint8_t *buf; size_t len; } AmmAllocCtx;
typedef struct { uint8_t *buf[3]; size_t len[3]; } AmmMetaAllocCtx;

/* Compile-time ABI pinning for fields mirrored in lib/media_core_leaf_s.aln. */
#define AMM_PIN(T, f, off, sz) (offsetof(T, f) == (off) && sizeof(((const T *)0)->f) == (sz))
_Static_assert(sizeof(uintptr_t) == 8u && sizeof(size_t) == 8u && sizeof(uint8_t *) == 8u && sizeof(AmmLimits) == 48u &&
               AMM_PIN(AmmLimits, struct_size, 0u, 4u) && AMM_PIN(AmmLimits, max_width, 4u, 4u) &&
               AMM_PIN(AmmLimits, max_height, 8u, 4u) && AMM_PIN(AmmLimits, max_pixels, 16u, 8u) &&
               AMM_PIN(AmmLimits, max_bytes, 24u, 8u) && AMM_PIN(AmmLimits, max_frames, 32u, 4u) &&
               AMM_PIN(AmmLimits, max_input_bytes, 36u, 4u) && AMM_PIN(AmmLimits, max_output_bytes, 40u, 4u) &&
               AMM_PIN(AmmLimits, auto_orient, 44u, 1u), "AmmLimits ABI drift");
_Static_assert(sizeof(AmmImage) == 48u && AMM_PIN(AmmImage, struct_size, 0u, 4u) && AMM_PIN(AmmImage, data, 8u, 8u) &&
               AMM_PIN(AmmImage, len, 16u, 8u) && AMM_PIN(AmmImage, width, 24u, 4u) && AMM_PIN(AmmImage, height, 28u, 4u) &&
               AMM_PIN(AmmImage, channels, 32u, 1u) && AMM_PIN(AmmImage, pixel_format, 36u, 4u) &&
               AMM_PIN(AmmImage, orientation, 40u, 1u) && AMM_PIN(AmmImage, orientation_applied, 41u, 1u), "AmmImage ABI drift");
_Static_assert(sizeof(AmmProbe) == 24u && AMM_PIN(AmmProbe, struct_size, 0u, 4u) && AMM_PIN(AmmProbe, format, 4u, 4u) &&
               AMM_PIN(AmmProbe, width, 8u, 4u) && AMM_PIN(AmmProbe, height, 12u, 4u) && AMM_PIN(AmmProbe, channels, 16u, 1u) &&
               AMM_PIN(AmmProbe, bit_depth, 17u, 1u) && AMM_PIN(AmmProbe, interlaced, 18u, 1u) &&
               AMM_PIN(AmmProbe, progressive, 19u, 1u) && AMM_PIN(AmmProbe, orientation, 20u, 1u), "AmmProbe ABI drift");
_Static_assert(sizeof(AmmMeta) == 56u && AMM_PIN(AmmMeta, struct_size, 0u, 4u) && AMM_PIN(AmmMeta, icc_data, 8u, 8u) &&
               AMM_PIN(AmmMeta, icc_len, 16u, 8u) && AMM_PIN(AmmMeta, exif_data, 24u, 8u) && AMM_PIN(AmmMeta, exif_len, 32u, 8u) &&
               AMM_PIN(AmmMeta, xmp_data, 40u, 8u) && AMM_PIN(AmmMeta, xmp_len, 48u, 8u) && sizeof(AmmAllocCtx) == 16u &&
               AMM_PIN(AmmAllocCtx, buf, 0u, 8u) && AMM_PIN(AmmAllocCtx, len, 8u, 8u) && sizeof(AmmMetaAllocCtx) == 48u &&
               AMM_PIN(AmmMetaAllocCtx, buf, 0u, 24u) && AMM_PIN(AmmMetaAllocCtx, len, 24u, 24u), "AmmMeta/AllocCtx ABI drift");
_Static_assert(AMM_OK == 0 && AMM_ERR_INVALID_ARG == 1 && AMM_ERR_UNSUPPORTED_FORMAT == 2 && AMM_ERR_LIMIT_EXCEEDED == 3 &&
               AMM_ERR_CORRUPT_INPUT == 4 && AMM_ERR_OOM == 5 && AMM_ERR_ENCODE_FAILED == 6 && AMM_ERR_PROFILE_DISABLED == 7 &&
               AMM_ERR_TRAPPED == 8 && AMM_ERR_SHUTDOWN == 9 && AMM_PIX_GRAY8 == 1u && AMM_PIX_RGB8 == 2u && AMM_PIX_RGBA8 == 3u &&
               AMM_FMT_PNG == 1u && AMM_FMT_WEBP_LL == 2u && AMM_FMT_WEBP_VP8 == 3u && AMM_FMT_JPEG == 4u &&
               AMM_LC_INIT == 0 && AMM_LC_STARTING == 1 && AMM_LC_RUNNING == 2 && AMM_LC_DRAINING == 3 && AMM_LC_SHUTDOWN == 4,
               "Amm enum/constant ABI drift");

typedef struct {
    AmmCmdKind kind;
    const int64_t *args;
    int64_t extent, raw;
    uint8_t limits[56], wire[32]; /* image/encode (24), probe (32) or metadata lengths (16) */
    AmmAllocCtx alloc;
    AmmMetaAllocCtx meta;
    uint8_t *ctx;
    int64_t ctx_len;
    AmmError rc;
    bool done;
    char err_msg[512];
} AmmRequest;
_Static_assert(sizeof(((AmmRequest *)0)->limits) == 56 && sizeof(((AmmRequest *)0)->wire) == 32, "AmmRequest ABI");

static pthread_mutex_t g_cmd_mu = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t g_cmd_cv = PTHREAD_COND_INITIALIZER, g_done_cv = PTHREAD_COND_INITIALIZER;
static pthread_cond_t g_idle_cv = PTHREAD_COND_INITIALIZER, g_shutdown_cv = PTHREAD_COND_INITIALIZER;
static AmmLifecycle g_lifecycle = AMM_LC_INIT;
static bool g_trapped, g_teardown_failed, g_init_done, g_init_ok, g_slot_busy, g_has_cmd;
static char g_teardown_err[512];
static pthread_t g_worker;
static AmmRequest *g_active_req;
static _Thread_local char amm_tls_err[512];
#define AMM_TLS (uint8_t *)amm_tls_err, sizeof(amm_tls_err)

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
void amm_test_set_fail_meta_slot(int slot) { pthread_mutex_lock(&g_cmd_mu); g_amm_fail_meta_slot = slot; pthread_mutex_unlock(&g_cmd_mu); }
#endif
void amm_test_set_hooks(const AmmTestHooks *h) {
    pthread_mutex_lock(&g_cmd_mu);
    g_hooks = h ? *h : (AmmTestHooks){0};
    pthread_mutex_unlock(&g_cmd_mu);
}
void amm_test_reset_after_shutdown(void) {
    pthread_mutex_lock(&g_cmd_mu);
    if (g_lifecycle == AMM_LC_SHUTDOWN && !g_slot_busy && !g_has_cmd) {
        g_lifecycle = AMM_LC_INIT; g_trapped = g_teardown_failed = g_init_done = g_init_ok = false;
        g_teardown_err[0] = '\0'; g_active_req = NULL; g_hooks = (AmmTestHooks){0};
#if AMM_PROFILE >= 1
        g_amm_fail_meta_slot = -1;
#endif
    }
    pthread_mutex_unlock(&g_cmd_mu);
}
static int amm_worker_hook(bool start) {
    pthread_mutex_lock(&g_cmd_mu);
    void (*hook)(void) = start ? g_hooks.on_starting_hook : g_hooks.on_cmd_enter_hook;
    int ms = start ? g_hooks.delay_start_ms : g_hooks.delay_cmd_ms;
    int fail = start ? g_hooks.fail_lib_init : g_hooks.force_trap_once;
    if (!start) g_hooks.force_trap_once = 0;
    pthread_mutex_unlock(&g_cmd_mu);
    if (hook) hook();
    if (ms > 0) { struct timespec ts = { ms / 1000, (long)(ms % 1000) * 1000000L }; nanosleep(&ts, NULL); }
    return fail;
}
#else
#define amm_worker_hook(start) 0
#endif

static AmmError amm_err(AmmError code, const char *msg) {
    (void)amm_s_copy_cstr(AMM_TLS, (const uint8_t *)msg);
    return code;
}
void *amm_host_alloc(void *vctx, int64_t nbytes) {
    AmmAllocCtx *ctx = vctx;
    if (!ctx || !amm_s_host_alloc_ok(vctx, sizeof(*ctx), nbytes)) return NULL;
    uint8_t *p = malloc(nbytes > 0 ? (size_t)nbytes : 1u);
    if (p) { ctx->buf = p; ctx->len = (size_t)nbytes; }
    return p;
}
#if AMM_PROFILE >= 1
void *amm_host_alloc_meta(void *vctx, int64_t slot, int64_t nbytes) {
    AmmMetaAllocCtx *ctx = vctx;
    if (!ctx || !amm_s_host_alloc_meta_ok(vctx, sizeof(*ctx), slot, nbytes)) return NULL;
#ifdef AMM_TESTING
    pthread_mutex_lock(&g_cmd_mu); int fail_slot = g_amm_fail_meta_slot; pthread_mutex_unlock(&g_cmd_mu);
    if (slot == fail_slot) return NULL;
#endif
    uint8_t *p = malloc((size_t)nbytes);
    if (p) { ctx->buf[slot] = p; ctx->len[slot] = (size_t)nbytes; }
    return p;
}
#endif
static void amm_discard(AmmRequest *r) {
    free(r->alloc.buf);
    for (int i = 0; i < 3; ++i) free(r->meta.buf[i]);
}

/* The validated argument vectors are the existing leaf ABI. Profile 0 must never link full-only exports. */
static int64_t amm_native_call(AmmRequest *r) {
    const int64_t *a = r->args;
    const void *in = (const void *)(uintptr_t)a[0];
    int64_t n = a[1], cap = sizeof(r->err_msg);
    void *e = r->err_msg, *w = r->wire, *l = r->limits;
    switch (r->kind) {
    case AMM_CMD_EXIF: return amm_native_exif_orient(in, n, e, cap);
    case AMM_CMD_DECODE: return amm_native_decode(in, n, l, r->ctx, w, e, cap);
#if AMM_PROFILE >= 1
    case AMM_CMD_ENCODE: return amm_native_encode(in, n, a[2], a[3], a[4], a[5], a[6], l, r->ctx, w, e, cap);
    case AMM_CMD_CAMERA: return amm_native_camera_grade(in, n, a[2], a[3], a[4], a[5], a[6], a[7], a[8], a[9],
                                                        (void *)(uintptr_t)a[10], r->extent, e, cap);
    case AMM_CMD_PROBE: return amm_native_probe(in, n, w, e, cap);
    case AMM_CMD_DECODE_REGION: return amm_native_decode_region(in, n, a[7], a[8], a[4], a[5], l, r->ctx, w, e, cap);
    case AMM_CMD_EXTRACT_META: return amm_native_extract_meta(in, n, r->ctx, w, e, cap);
    case AMM_CMD_DECODE_THUMBNAIL: return amm_native_decode_thumbnail(in, n, a[4], a[5], l, r->ctx, w, e, cap);
#endif
    default: return -AMM_ERR_INVALID_ARG;
    }
}

static bool amm_worker_exec(AmmRequest *r) {
    r->raw = amm_worker_hook(false) ? 0 : amm_native_call(r);
    int64_t status = amm_s_result(r->kind, r->raw, r->ctx, r->ctx_len, r->wire, sizeof(r->wire));
    if (status != 0) amm_discard(r);
    if (status >= 0) {
        r->rc = (AmmError)status; r->err_msg[sizeof(r->err_msg) - 1] = '\0';
        return false;
    }
    r->rc = AMM_ERR_TRAPPED;
    const char *e = amm_alien_last_error();
    (void)amm_s_copy_cstr((uint8_t *)r->err_msg, sizeof(r->err_msg), (const uint8_t *)(e && *e ? e : "amm: runtime trap"));
    return true;
}

static void *amm_worker_main(void *arg) {
    (void)arg;
    bool ok = !amm_worker_hook(true) && amm_alien_lib_init() == 0;
    pthread_mutex_lock(&g_cmd_mu);
    g_init_ok = ok; g_init_done = true; pthread_cond_broadcast(&g_idle_cv);
    if (!ok) { pthread_mutex_unlock(&g_cmd_mu); return NULL; }
    for (;;) {
        while (!g_has_cmd) pthread_cond_wait(&g_cmd_cv, &g_cmd_mu);
        AmmRequest *req = g_active_req; g_has_cmd = false;
        if (!req) break; /* Only an initialized worker receives the stop signal. */
        pthread_mutex_unlock(&g_cmd_mu);
        bool trapped = amm_worker_exec(req);
        pthread_mutex_lock(&g_cmd_mu);
        if (trapped) g_trapped = true;
        req->done = true; pthread_cond_signal(&g_done_cv);
    }
#ifdef AMM_TESTING
    int fail_td = g_hooks.fail_teardown;
#endif
    pthread_mutex_unlock(&g_cmd_mu);
    int32_t detach_rc = amm_alien_lib_thread_detach(), shut_rc = amm_alien_lib_shutdown();
#ifdef AMM_TESTING
    if (fail_td) shut_rc = -1;
#endif
    if (detach_rc || shut_rc) {
        pthread_mutex_lock(&g_cmd_mu); g_trapped = g_teardown_failed = true;
        (void)amm_s_format_teardown_err((uint8_t *)g_teardown_err, sizeof(g_teardown_err), detach_rc, shut_rc);
        pthread_mutex_unlock(&g_cmd_mu);
    }
    return NULL;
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

static void amm_stopped_locked(void) {
    g_lifecycle = AMM_LC_SHUTDOWN;
    pthread_cond_broadcast(&g_idle_cv); pthread_cond_broadcast(&g_shutdown_cv);
}
static AmmError amm_fail_startup_locked(const char *msg) {
    g_trapped = true; amm_stopped_locked();
    pthread_mutex_unlock(&g_cmd_mu); return amm_err(AMM_ERR_TRAPPED, msg);
}
static AmmError amm_submit(AmmRequest *req) {
    pthread_mutex_lock(&g_cmd_mu);
    for (;;) {
        int64_t act = amm_s_submit_action(g_lifecycle, g_trapped, g_slot_busy);
        if (act == -8) { pthread_mutex_unlock(&g_cmd_mu); return amm_err(AMM_ERR_TRAPPED, "amm: runtime is trapped"); }
        if (act == -9) { pthread_mutex_unlock(&g_cmd_mu); return amm_err(AMM_ERR_SHUTDOWN, "amm: runtime is shut down"); }
        if (act == 1) { pthread_cond_wait(&g_idle_cv, &g_cmd_mu); continue; }
        if (act == 2) {
            g_lifecycle = AMM_LC_STARTING; g_init_done = g_init_ok = false;
            if (amm_spawn_worker() != 0) return amm_fail_startup_locked("amm: worker spawn failed");
            while (!g_init_done) pthread_cond_wait(&g_idle_cv, &g_cmd_mu);
            if (!g_init_ok) {
                pthread_mutex_unlock(&g_cmd_mu); (void)pthread_join(g_worker, NULL); pthread_mutex_lock(&g_cmd_mu);
                return amm_fail_startup_locked("amm: alien_lib_init failed");
            }
            g_lifecycle = AMM_LC_RUNNING; pthread_cond_broadcast(&g_idle_cv);
        }
        break;
    }
    g_active_req = req; g_slot_busy = g_has_cmd = true; pthread_cond_signal(&g_cmd_cv);
    while (!req->done) pthread_cond_wait(&g_done_cv, &g_cmd_mu);
    AmmError rc = amm_err(req->rc, req->err_msg);
    g_active_req = NULL; g_slot_busy = false; pthread_cond_broadcast(&g_idle_cv); pthread_mutex_unlock(&g_cmd_mu);
    return rc;
}

/* The caller's stack owns the arguments and request until the worker hands the slot back. */
static AmmError amm_run(AmmCmdKind kind, const int64_t *args, const AmmLimits *lim, void *out, int64_t sz, size_t *olen) {
    int64_t span = amm_s_gate(kind, AMM_PROFILE, args, out, sz, (const uint32_t *)(const void *)lim, AMM_TLS);
    if (span < 0) return (AmmError)-span;
    AmmRequest r = { .kind = kind, .args = args };
    r.extent = amm_s_admit(kind, args, (const uint8_t *)lim, span, r.limits, sizeof(r.limits),
                           out, sz, (uint8_t *)olen, sizeof(*olen), AMM_TLS);
    if (r.extent < 0) return (AmmError)-r.extent;
    if (kind == AMM_CMD_EXTRACT_META) { r.ctx = (uint8_t *)&r.meta; r.ctx_len = sizeof(r.meta); }
    else { r.ctx = (uint8_t *)&r.alloc; r.ctx_len = sizeof(r.alloc); }
    int s = 0; amm_cancel_disable(&s);
    AmmError rc = amm_submit(&r);
    amm_cancel_restore(s);
    int64_t result = amm_s_publish(kind, rc, r.raw, r.ctx, r.ctx_len, r.wire, sizeof(r.wire),
                                   out, sz, (uint8_t *)olen, sizeof(*olen), AMM_TLS);
    if (result >= 0) return (AmmError)result;
    amm_discard(&r);
    pthread_mutex_lock(&g_cmd_mu); g_trapped = true; pthread_cond_broadcast(&g_idle_cv); pthread_mutex_unlock(&g_cmd_mu);
    return AMM_ERR_TRAPPED;
}

uint32_t amm_abi_version(void) { return AMM_ABI_VERSION_CURRENT; }
void amm_image_init(AmmImage *img) { if (img) (void)amm_s_zero_struct((uint8_t *)img, sizeof(*img)); }
void amm_probe_init(AmmProbe *out) { if (out) (void)amm_s_zero_struct((uint8_t *)out, sizeof(*out)); }
void amm_meta_init(AmmMeta *out) { if (out) (void)amm_s_zero_struct((uint8_t *)out, sizeof(*out)); }
void amm_buffer_free(uint8_t *buf) { free(buf); }
const char *amm_last_error(void) { return amm_tls_err; }
void amm_image_free(AmmImage *img) { if (img) { free(img->data); amm_image_init(img); } }
void amm_meta_free(AmmMeta *m) { if (m) { free(m->icc_data); free(m->exif_data); free(m->xmp_data); amm_meta_init(m); } }
AmmLimits amm_limits_default(void) { AmmLimits l; (void)amm_s_limits_default((uint8_t *)&l, sizeof(l)); return l; }
uint8_t amm_exif_tiff_orientation(const uint8_t *tiff, size_t len) {
    return !tiff ? 1u : (uint8_t)amm_s_tiff_exif_orient(tiff, len > 65536u ? 65536 : (int64_t)len);
}

#define AMM_ADDR(p) ((int64_t)(uintptr_t)(p))
AmmError amm_exif_orientation(const uint8_t *in, size_t n, uint8_t *out) {
    const int64_t a[] = { AMM_ADDR(in), (int64_t)n, AMM_ADDR(out) };
    return amm_run(AMM_CMD_EXIF, a, NULL, out, sizeof(*out), NULL);
}
AmmError amm_probe(const uint8_t *in, size_t n, AmmProbe *out) {
    const int64_t a[] = { AMM_ADDR(in), (int64_t)n, AMM_ADDR(out) };
    return amm_run(AMM_CMD_PROBE, a, NULL, out, sizeof(*out), NULL);
}
AmmError amm_extract_meta(const uint8_t *in, size_t n, AmmMeta *out) {
    const int64_t a[] = { AMM_ADDR(in), (int64_t)n, AMM_ADDR(out) };
    return amm_run(AMM_CMD_EXTRACT_META, a, NULL, out, sizeof(*out), NULL);
}
AmmError amm_decode(const uint8_t *in, size_t n, const AmmLimits *lim, AmmImage *out) {
    const int64_t a[] = { AMM_ADDR(in), (int64_t)n, AMM_ADDR(lim), AMM_ADDR(out), 0, 0, 0 };
    return amm_run(AMM_CMD_DECODE, a, lim, out, sizeof(*out), NULL);
}
AmmError amm_decode_region(const uint8_t *in, size_t n, uint32_t x, uint32_t y, uint32_t w, uint32_t h,
                           const AmmLimits *lim, AmmImage *out) {
    const int64_t a[] = { AMM_ADDR(in), (int64_t)n, AMM_ADDR(lim), AMM_ADDR(out), w, h, 4, x, y };
    return amm_run(AMM_CMD_DECODE_REGION, a, lim, out, sizeof(*out), NULL);
}
AmmError amm_decode_thumbnail(const uint8_t *in, size_t n, uint32_t w, uint32_t h, const AmmLimits *lim, AmmImage *out) {
    const int64_t a[] = { AMM_ADDR(in), (int64_t)n, AMM_ADDR(lim), AMM_ADDR(out), w, h, 0 };
    return amm_run(AMM_CMD_DECODE_THUMBNAIL, a, lim, out, sizeof(*out), NULL);
}
AmmError amm_encode(const uint8_t *in, size_t n, uint32_t w, uint32_t h, AmmPixelFormat pf, AmmContainerFormat fmt,
                    uint8_t q, const AmmLimits *lim, uint8_t **out, size_t *olen) {
    const int64_t a[] = { AMM_ADDR(in), (int64_t)n, w, h, pf, fmt, q, AMM_ADDR(lim), AMM_ADDR(out), AMM_ADDR(olen), AMM_PROFILE };
    return amm_run(AMM_CMD_ENCODE, a, lim, out, sizeof(*out), olen);
}
AmmError amm_camera_nv21_grade(const uint8_t *in, size_t n, uint32_t sw, uint32_t sh, uint32_t ys, uint32_t us,
                               uint32_t dw, uint32_t dh, uint32_t preset, uint32_t seed, uint8_t *rgba, size_t cap) {
    const int64_t a[] = { AMM_ADDR(in), (int64_t)n, sw, sh, ys, us, dw, dh, preset, seed, AMM_ADDR(rgba), (int64_t)cap };
    return amm_run(AMM_CMD_CAMERA, a, NULL, NULL, 0, NULL);
}

static AmmError amm_shutdown_impl(void) {
    pthread_mutex_lock(&g_cmd_mu);
    for (;;) {
        int64_t act = amm_s_shutdown_action(g_lifecycle);
        if (act == 1) { pthread_cond_wait(&g_idle_cv, &g_cmd_mu); continue; }
        if (act == 2) { pthread_cond_wait(&g_shutdown_cv, &g_cmd_mu); continue; }
        if (act == 4) {
            g_lifecycle = AMM_LC_DRAINING; pthread_cond_broadcast(&g_idle_cv);
            while (g_slot_busy) pthread_cond_wait(&g_idle_cv, &g_cmd_mu);
            g_active_req = NULL; g_has_cmd = true; pthread_cond_signal(&g_cmd_cv); pthread_mutex_unlock(&g_cmd_mu);
            (void)pthread_join(g_worker, NULL);
            pthread_mutex_lock(&g_cmd_mu);
        }
        if (act != 3) amm_stopped_locked();
        break;
    }
    AmmError rc = g_teardown_failed ? amm_err(AMM_ERR_TRAPPED, g_teardown_err) :
                  g_trapped ? amm_err(AMM_ERR_TRAPPED, "amm: runtime is trapped") : amm_err(AMM_OK, "");
    pthread_mutex_unlock(&g_cmd_mu);
    return rc;
}
AmmError amm_shutdown(void) {
    int s = 0; amm_cancel_disable(&s); AmmError rc = amm_shutdown_impl(); amm_cancel_restore(s); return rc;
}
