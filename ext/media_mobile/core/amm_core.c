/* Mobile Media C11 boundary: public ABI, host allocation, TLS and the pthread worker.
 * lib/media_core_leaf_s.aln owns admission, diagnostics, wire formats, output transfer
 * and every lifecycle decision.
 * The compiler generates amm_leaf_s.h and amm_native.h with the objects linked here (--emit-header). */
#if !defined(_POSIX_C_SOURCE)
#define _POSIX_C_SOURCE 200809L
#endif
#include "amm_core.h"
#include "amm_leaf_s.h"
#include "amm_native.h"
#include <pthread.h>
#include <stdbool.h>
#include <stdlib.h>
#include <time.h>

/* Fixed tags shared with amm_s_prepare/result/publish. No C enum is embedded in a wire record. */
typedef enum {
    AMM_CMD_EXIF = 1, AMM_CMD_DECODE = 2, AMM_CMD_ENCODE = 3, AMM_CMD_CAMERA = 4,
    AMM_CMD_PROBE = 6, AMM_CMD_DECODE_REGION = 7, AMM_CMD_EXTRACT_META = 8, AMM_CMD_DECODE_THUMBNAIL = 9
} AmmCmdKind;
/* Events raised here for amm_s_step, which names all others itself. DONE + 1 is a trap, INIT + 1 a started runtime. */
enum {
    AMM_EV_SUBMIT = 1, AMM_EV_AWAIT = 2, AMM_EV_SHUTDOWN = 3, AMM_EV_TAKE = 4, AMM_EV_DONE = 5, AMM_EV_INIT = 7,
    AMM_EV_TRAP = 9, AMM_EV_SPAWN_FAILED = 10
};
/* Contexts of the two exported allocator callbacks. */
typedef struct { void *buf; size_t len; } AmmAllocCtx;
typedef struct { void *buf[3]; size_t len[3]; } AmmMetaAllocCtx;
typedef struct {
    AmmCmdKind kind;
    const int64_t *args;
    int64_t extent, raw;
    uint8_t limits[56], wire[32]; /* image/encode (24), probe (32) or metadata lengths (16) */
    union { AmmMetaAllocCtx meta; AmmAllocCtx one; } own; /* The larger member first, so an initializer clears both. */
    char err[512]; /* Not the caller's amm_tls_err, which may be the input of this command. */
    AmmError rc;
} AmmRequest;

/* Compile-time pins of the v1 ABI. Both amm_core.h and the leaf's generated layout must match the frozen numbers. */
#define AMM_SIZE(T, G, n) (sizeof(T) == (n) && G##_SIZEOF == (n))
#define AMM_AT(T, G, f, at, w) (offsetof(T, f) == (at) && G##_OFF_##f == (at) && sizeof(((const T *)0)->f) == (w))
_Static_assert(sizeof(void *) == 8u && sizeof(size_t) == 8u && AMM_SIZE(AmmLimits, ammlimits, 48u) &&
               AMM_AT(AmmLimits, ammlimits, struct_size, 0u, 4u) && AMM_AT(AmmLimits, ammlimits, max_width, 4u, 4u) &&
               AMM_AT(AmmLimits, ammlimits, max_height, 8u, 4u) && AMM_AT(AmmLimits, ammlimits, max_pixels, 16u, 8u) &&
               AMM_AT(AmmLimits, ammlimits, max_bytes, 24u, 8u) && AMM_AT(AmmLimits, ammlimits, max_frames, 32u, 4u) &&
               AMM_AT(AmmLimits, ammlimits, max_input_bytes, 36u, 4u) &&
               AMM_AT(AmmLimits, ammlimits, max_output_bytes, 40u, 4u) &&
               AMM_AT(AmmLimits, ammlimits, auto_orient, 44u, 1u), "AmmLimits ABI drift");
_Static_assert(AMM_SIZE(AmmImage, ammimage, 48u) && AMM_AT(AmmImage, ammimage, struct_size, 0u, 4u) &&
               AMM_AT(AmmImage, ammimage, data, 8u, 8u) && AMM_AT(AmmImage, ammimage, len, 16u, 8u) &&
               AMM_AT(AmmImage, ammimage, width, 24u, 4u) && AMM_AT(AmmImage, ammimage, height, 28u, 4u) &&
               AMM_AT(AmmImage, ammimage, channels, 32u, 1u) && AMM_AT(AmmImage, ammimage, pixel_format, 36u, 4u) &&
               AMM_AT(AmmImage, ammimage, orientation, 40u, 1u) &&
               AMM_AT(AmmImage, ammimage, orientation_applied, 41u, 1u), "AmmImage ABI drift");
_Static_assert(AMM_SIZE(AmmProbe, ammprobe, 24u) && AMM_AT(AmmProbe, ammprobe, struct_size, 0u, 4u) &&
               AMM_AT(AmmProbe, ammprobe, format, 4u, 4u) && AMM_AT(AmmProbe, ammprobe, width, 8u, 4u) &&
               AMM_AT(AmmProbe, ammprobe, height, 12u, 4u) && AMM_AT(AmmProbe, ammprobe, channels, 16u, 1u) &&
               AMM_AT(AmmProbe, ammprobe, bit_depth, 17u, 1u) && AMM_AT(AmmProbe, ammprobe, interlaced, 18u, 1u) &&
               AMM_AT(AmmProbe, ammprobe, progressive, 19u, 1u) &&
               AMM_AT(AmmProbe, ammprobe, orientation, 20u, 1u), "AmmProbe ABI drift");
_Static_assert(AMM_SIZE(AmmMeta, ammmeta, 56u) && AMM_AT(AmmMeta, ammmeta, struct_size, 0u, 4u) &&
               AMM_AT(AmmMeta, ammmeta, icc_data, 8u, 8u) && AMM_AT(AmmMeta, ammmeta, icc_len, 16u, 8u) &&
               AMM_AT(AmmMeta, ammmeta, exif_data, 24u, 8u) && AMM_AT(AmmMeta, ammmeta, exif_len, 32u, 8u) &&
               AMM_AT(AmmMeta, ammmeta, xmp_data, 40u, 8u) &&
               AMM_AT(AmmMeta, ammmeta, xmp_len, 48u, 8u), "AmmMeta ABI drift");
_Static_assert(AMM_SIZE(AmmAllocCtx, ammallocctx, 16u) && AMM_AT(AmmAllocCtx, ammallocctx, buf, 0u, 8u) &&
               AMM_AT(AmmAllocCtx, ammallocctx, len, 8u, 8u), "AmmAllocCtx ABI drift");
_Static_assert(AMM_SIZE(AmmMetaAllocCtx, ammmetaallocctx, 48u) &&
               offsetof(AmmMetaAllocCtx, buf[0]) == 0u && ammmetaallocctx_OFF_buf0 == 0u &&
               offsetof(AmmMetaAllocCtx, buf[1]) == 8u && ammmetaallocctx_OFF_buf1 == 8u &&
               offsetof(AmmMetaAllocCtx, buf[2]) == 16u && ammmetaallocctx_OFF_buf2 == 16u &&
               offsetof(AmmMetaAllocCtx, len[0]) == 24u && ammmetaallocctx_OFF_len0 == 24u &&
               offsetof(AmmMetaAllocCtx, len[1]) == 32u && ammmetaallocctx_OFF_len1 == 32u &&
               offsetof(AmmMetaAllocCtx, len[2]) == 40u && ammmetaallocctx_OFF_len2 == 40u, "AmmMetaAllocCtx ABI drift");
_Static_assert(AMM_OK == 0 && AMM_ERR_INVALID_ARG == 1 && AMM_ERR_UNSUPPORTED_FORMAT == 2 &&
               AMM_ERR_LIMIT_EXCEEDED == 3 && AMM_ERR_CORRUPT_INPUT == 4 && AMM_ERR_OOM == 5 &&
               AMM_ERR_ENCODE_FAILED == 6 && AMM_ERR_PROFILE_DISABLED == 7 && AMM_ERR_TRAPPED == 8 &&
               AMM_ERR_SHUTDOWN == 9 && AMM_PIX_GRAY8 == 1u && AMM_PIX_RGB8 == 2u && AMM_PIX_RGBA8 == 3u &&
               AMM_FMT_PNG == 1u && AMM_FMT_WEBP_LL == 2u && AMM_FMT_WEBP_VP8 == 3u && AMM_FMT_JPEG == 4u &&
               AMM_FMT_GIF == 5u && AMM_FMT_BMP == 6u && AMM_FMT_WEBP_ANIM == 7u, "Amm constant ABI drift");

static pthread_mutex_t g_mu = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t g_cv[4] = { /* idle, stopped, command, done */
    PTHREAD_COND_INITIALIZER, PTHREAD_COND_INITIALIZER, PTHREAD_COND_INITIALIZER, PTHREAD_COND_INITIALIZER
};
static uint32_t g_state;
static int32_t g_detach_rc, g_shut_rc;
static pthread_t g_worker;
static AmmRequest *g_req;
static _Thread_local char amm_tls_err[512];
#define AMM_BYTES(p) (uint8_t *)(p), sizeof(*(p))
#define AMM_TLS AMM_BYTES(&amm_tls_err)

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
void amm_test_set_fail_meta_slot(int slot) { pthread_mutex_lock(&g_mu); g_amm_fail_meta_slot = slot; pthread_mutex_unlock(&g_mu); }
#endif
void amm_test_set_hooks(const AmmTestHooks *h) {
    pthread_mutex_lock(&g_mu);
    g_hooks = h ? *h : (AmmTestHooks){0};
    pthread_mutex_unlock(&g_mu);
}
void amm_test_reset_after_shutdown(void) {
    pthread_mutex_lock(&g_mu);
    if ((g_state & 7u) == 4u) { /* Stopped, which no command outlives. */
        g_state = 0u; g_detach_rc = g_shut_rc = 0; g_hooks = (AmmTestHooks){0};
#if AMM_PROFILE >= 1
        g_amm_fail_meta_slot = -1;
#endif
    }
    pthread_mutex_unlock(&g_mu);
}
static int amm_worker_hook(bool start) {
    pthread_mutex_lock(&g_mu);
    void (*hook)(void) = start ? g_hooks.on_starting_hook : g_hooks.on_cmd_enter_hook;
    int ms = start ? g_hooks.delay_start_ms : g_hooks.delay_cmd_ms;
    int fail = start ? g_hooks.fail_lib_init : g_hooks.force_trap_once;
    if (!start) g_hooks.force_trap_once = 0;
    pthread_mutex_unlock(&g_mu);
    if (hook) hook();
    if (ms > 0) { struct timespec ts = { ms / 1000, (long)(ms % 1000) * 1000000L }; nanosleep(&ts, NULL); }
    return fail;
}
#else
#define amm_worker_hook(start) 0
#endif

void *amm_host_alloc(void *vctx, int64_t nbytes) {
    AmmAllocCtx *ctx = vctx;
    if (!amm_s_host_alloc_ok(AMM_BYTES(ctx), 0, nbytes)) return NULL;
    void *p = malloc(nbytes > 0 ? (size_t)nbytes : 1u);
    if (p) { ctx->buf = p; ctx->len = (size_t)nbytes; }
    return p;
}
#if AMM_PROFILE >= 1
void *amm_host_alloc_meta(void *vctx, int64_t slot, int64_t nbytes) {
    AmmMetaAllocCtx *ctx = vctx;
    if (!amm_s_host_alloc_ok(AMM_BYTES(ctx), slot, nbytes)) return NULL;
#ifdef AMM_TESTING
    pthread_mutex_lock(&g_mu); int fail_slot = g_amm_fail_meta_slot; pthread_mutex_unlock(&g_mu);
    if (slot == fail_slot) return NULL;
#endif
    void *p = malloc((size_t)nbytes);
    if (p) { ctx->buf[slot] = p; ctx->len[slot] = (size_t)nbytes; }
    return p;
}
#endif
static void amm_discard(AmmRequest *r) {
    if (r->kind != AMM_CMD_EXTRACT_META) free(r->own.one.buf);
    else for (int i = 0; i < 3; ++i) free(r->own.meta.buf[i]);
}

/* The validated argument vectors are the existing leaf ABI. Profile 0 must never link full-only exports. */
static int64_t amm_native_call(AmmRequest *r) {
    const int64_t *a = r->args;
    void *in = (void *)(uintptr_t)a[0];
    int64_t n = a[1], cap = sizeof(r->err);
    void *e = r->err, *w = r->wire, *l = r->limits, *o = &r->own;
    switch (r->kind) {
    case AMM_CMD_EXIF: return amm_native_exif_orient(in, n, e, cap);
    case AMM_CMD_DECODE: return amm_native_decode(in, n, l, o, w, e, cap);
#if AMM_PROFILE >= 1
    case AMM_CMD_ENCODE: return amm_native_encode(in, n, a[2], a[3], a[4], a[5], a[6], l, o, w, e, cap);
    case AMM_CMD_CAMERA: return amm_native_camera_grade(in, n, a[2], a[3], a[4], a[5], a[6], a[7], a[8], a[9],
                                                        (void *)(uintptr_t)a[10], r->extent, e, cap);
    case AMM_CMD_PROBE: return amm_native_probe(in, n, w, e, cap);
    case AMM_CMD_DECODE_REGION: return amm_native_decode_region(in, n, a[7], a[8], a[4], a[5], l, o, w, e, cap);
    case AMM_CMD_EXTRACT_META: return amm_native_extract_meta(in, n, o, w, e, cap);
    case AMM_CMD_DECODE_THUMBNAIL: return amm_native_decode_thumbnail(in, n, a[4], a[5], l, o, w, e, cap);
#endif
    default: return -AMM_ERR_INVALID_ARG;
    }
}

static void *amm_worker_main(void *arg);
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

/* Run one event to its result with g_mu held. The leaf decides every transition, and this loop performs its effects. */
static int64_t amm_step(int64_t ev) {
    for (;;) {
        int64_t fx = amm_s_step(g_state, ev), op = fx >> 20 & 15;
        g_state = (uint32_t)fx & 511u;
        ev = fx >> 24 & 15;
        for (int64_t i = 0, mask = fx >> 16 & 15; mask; ++i, mask >>= 1)
            if (mask & 1) pthread_cond_broadcast(&g_cv[i]);
        if (op == 0) return fx >> 32;
        if (op <= 4) pthread_cond_wait(&g_cv[op - 1], &g_mu);
        else if (op == 5) { if (amm_spawn_worker() != 0) ev = AMM_EV_SPAWN_FAILED; }
        else { pthread_mutex_unlock(&g_mu); (void)pthread_join(g_worker, NULL); pthread_mutex_lock(&g_mu); }
    }
}

static bool amm_worker_exec(AmmRequest *r) {
    r->raw = amm_worker_hook(false) ? 0 : amm_native_call(r);
    int64_t rc = amm_s_result(r->kind, r->raw, AMM_BYTES(&r->own), AMM_BYTES(&r->wire));
    bool trapped = rc < 0;
    if (rc != 0) amm_discard(r);
    if (trapped) rc = amm_s_trap_text(AMM_BYTES(&r->err), (const uint8_t *)amm_alien_last_error());
    r->rc = (AmmError)rc;
    return trapped;
}

static void *amm_worker_main(void *arg) {
    (void)arg;
    bool ok = !amm_worker_hook(true) && amm_alien_lib_init() == 0;
    pthread_mutex_lock(&g_mu);
    (void)amm_step(AMM_EV_INIT + ok);
    while (ok && amm_step(AMM_EV_TAKE) == 0) {
        AmmRequest *req = g_req;
        pthread_mutex_unlock(&g_mu);
        bool trapped = amm_worker_exec(req);
        pthread_mutex_lock(&g_mu);
        (void)amm_step(AMM_EV_DONE + trapped);
    }
#ifdef AMM_TESTING
    int fail_td = g_hooks.fail_teardown;
#endif
    pthread_mutex_unlock(&g_mu);
    if (!ok) return NULL;
    int32_t detach_rc = amm_alien_lib_thread_detach(), shut_rc = amm_alien_lib_shutdown();
#ifdef AMM_TESTING
    if (fail_td) shut_rc = -1;
#endif
    if (detach_rc || shut_rc) {
        pthread_mutex_lock(&g_mu);
        g_detach_rc = detach_rc; g_shut_rc = shut_rc; (void)amm_step(AMM_EV_TRAP);
        pthread_mutex_unlock(&g_mu);
    }
    return NULL;
}

/* The caller's stack owns the arguments and request until the worker hands the slot back. */
static AmmError amm_run(AmmCmdKind kind, const int64_t *args, const AmmLimits *lim, void *out, int64_t sz, size_t *olen) {
    AmmRequest r = { .kind = kind, .args = args };
    r.extent = amm_s_prepare(kind, AMM_PROFILE, args, (const uint8_t *)lim, sizeof(*lim), AMM_BYTES(&r.limits), out, sz,
                             AMM_BYTES(olen), AMM_TLS);
    if (r.extent < 0) return (AmmError)-r.extent;
    int s = 0; amm_cancel_disable(&s);
    pthread_mutex_lock(&g_mu);
    int64_t why = amm_step(AMM_EV_SUBMIT);
    if (why == 0) { g_req = &r; (void)amm_step(AMM_EV_AWAIT); g_req = NULL; }
    pthread_mutex_unlock(&g_mu);
    amm_cancel_restore(s);
    if (why != 0) r.rc = (AmmError)amm_s_outcome(why, AMM_TLS);
    else (void)amm_s_copy_cstr(AMM_TLS, (const uint8_t *)r.err);
    int64_t rc = amm_s_publish(kind, r.rc, r.raw, AMM_BYTES(&r.own), AMM_BYTES(&r.wire), out, sz, AMM_BYTES(olen), AMM_TLS);
    if (rc >= 0) return (AmmError)rc;
    amm_discard(&r);
    pthread_mutex_lock(&g_mu); (void)amm_step(AMM_EV_TRAP); pthread_mutex_unlock(&g_mu);
    return AMM_ERR_TRAPPED;
}

uint32_t amm_abi_version(void) { return AMM_ABI_VERSION_CURRENT; }
void amm_image_init(AmmImage *img) { if (img) (void)amm_s_zero_struct(AMM_BYTES(img)); }
void amm_probe_init(AmmProbe *out) { if (out) (void)amm_s_zero_struct(AMM_BYTES(out)); }
void amm_meta_init(AmmMeta *out) { if (out) (void)amm_s_zero_struct(AMM_BYTES(out)); }
void amm_buffer_free(uint8_t *buf) { free(buf); }
const char *amm_last_error(void) { return amm_tls_err; }
void amm_image_free(AmmImage *img) { if (img) { free(img->data); amm_image_init(img); } }
void amm_meta_free(AmmMeta *m) { if (m) { free(m->icc_data); free(m->exif_data); free(m->xmp_data); amm_meta_init(m); } }
AmmLimits amm_limits_default(void) { AmmLimits l; (void)amm_s_limits_default(AMM_BYTES(&l)); return l; }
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

AmmError amm_shutdown(void) {
    int s = 0; amm_cancel_disable(&s);
    pthread_mutex_lock(&g_mu);
    int64_t why = amm_step(AMM_EV_SHUTDOWN);
    int32_t detach_rc = g_detach_rc, shut_rc = g_shut_rc;
    pthread_mutex_unlock(&g_mu);
    amm_cancel_restore(s);
    if (!detach_rc && !shut_rc) return (AmmError)amm_s_outcome(why, AMM_TLS);
    (void)amm_s_format_teardown_err(AMM_TLS, detach_rc, shut_rc);
    return AMM_ERR_TRAPPED;
}
