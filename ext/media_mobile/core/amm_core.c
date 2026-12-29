/* Mobile Media C11 boundary: host allocation, TLS and the pthread worker, and the public functions that need them.
 * amm_core_leaf_s.als owns the record initializers and amm_abi_version, admission, diagnostics, wire formats, allocator
 * records, output transfer and every lifecycle decision.
 * The compiler generates amm_leaf_s.h and amm_native.h with the objects linked here (--emit-header). */
#if !defined(_POSIX_C_SOURCE)
#define _POSIX_C_SOURCE 200809L
#endif
#include "amm_core.h"
/* The generated header has lower-case struct tags. With the public ones, its prototypes are checked against amm_core.h. */
#define ammimage AmmImage
#define ammprobe AmmProbe
#define ammmeta AmmMeta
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
/* Events raised here for amm_s_step_fx, which names all others itself. INIT + 1 is a started runtime. */
enum {
    AMM_EV_SUBMIT = 1, AMM_EV_AWAIT = 2, AMM_EV_SHUTDOWN = 3, AMM_EV_INIT = 7, AMM_EV_TRAP = 9, AMM_EV_SPAWN_FAILED = 10
};
/* Set in the Android build, where Java threads attach to the runtime too, through media_jni.aln. The runtime cannot shut
 * down while a thread is attached, so amm_shutdown then stops the worker and keeps the runtime loaded. */
#if defined(AMM_KEEP_RUNTIME) && AMM_KEEP_RUNTIME
#define amm_alien_lib_shutdown() 0
__attribute__((visibility("hidden"))) int64_t amm_profile(void) { return AMM_PROFILE; }
#endif
typedef struct {
    int64_t kind;
    const int64_t *args;
    int64_t extent, raw;
    uint8_t limits[56], wire[32]; /* image/encode (24), probe (32) or metadata lengths (16) */
    uint64_t own[ammmetaallocctx_SIZEOF / 8]; /* Allocator context: output addresses, then their lengths. */
    char err[512]; /* Not the caller's amm_tls_err, which may be the input of this command. */
    AmmError rc;
} AmmRequest;

/* Compile-time pins of the v1 ABI: amm_core.h must lay out each record as the leaf does. The tests pin the numbers. */
#define AMM_SIZE(T, G) (sizeof(T) == G##_SIZEOF)
#define AMM_AT(T, G, f, w) (offsetof(T, f) == G##_OFF_##f && sizeof(((const T *)0)->f) == (w))
#define AMM_LIM(f, w) AMM_AT(AmmLimits, ammlimits, f, w)
#define AMM_IMG(f, w) AMM_AT(AmmImage, ammimage, f, w)
#define AMM_PRB(f, w) AMM_AT(AmmProbe, ammprobe, f, w)
#define AMM_MET(f, w) AMM_AT(AmmMeta, ammmeta, f, w)
_Static_assert(sizeof(void *) == 8u && sizeof(size_t) == 8u && AMM_SIZE(AmmLimits, ammlimits) && AMM_LIM(struct_size, 4u) &&
               AMM_LIM(max_width, 4u) && AMM_LIM(max_height, 4u) && AMM_LIM(max_pixels, 8u) && AMM_LIM(max_bytes, 8u) &&
               AMM_LIM(max_frames, 4u) && AMM_LIM(max_input_bytes, 4u) && AMM_LIM(max_output_bytes, 4u) &&
               AMM_LIM(auto_orient, 1u), "AmmLimits ABI drift");
_Static_assert(AMM_SIZE(AmmImage, ammimage) && AMM_IMG(struct_size, 4u) && AMM_IMG(data, 8u) && AMM_IMG(len, 8u) &&
               AMM_IMG(width, 4u) && AMM_IMG(height, 4u) && AMM_IMG(channels, 1u) && AMM_IMG(pixel_format, 4u) &&
               AMM_IMG(orientation, 1u) && AMM_IMG(orientation_applied, 1u) && AMM_IMG(thumbnail_source, 1u),
               "AmmImage ABI drift");
_Static_assert(AMM_SIZE(AmmProbe, ammprobe) && AMM_PRB(struct_size, 4u) && AMM_PRB(format, 4u) && AMM_PRB(width, 4u) &&
               AMM_PRB(height, 4u) && AMM_PRB(channels, 1u) && AMM_PRB(bit_depth, 1u) && AMM_PRB(interlaced, 1u) &&
               AMM_PRB(progressive, 1u) && AMM_PRB(orientation, 1u), "AmmProbe ABI drift");
_Static_assert(AMM_SIZE(AmmMeta, ammmeta) && AMM_MET(struct_size, 4u) && AMM_MET(icc_data, 8u) && AMM_MET(icc_len, 8u) &&
               AMM_MET(exif_data, 8u) && AMM_MET(exif_len, 8u) && AMM_MET(xmp_data, 8u) && AMM_MET(xmp_len, 8u),
               "AmmMeta ABI drift");
_Static_assert(AMM_OK == 0 && AMM_ERR_INVALID_ARG == 1 && AMM_ERR_UNSUPPORTED_FORMAT == 2 &&
               AMM_ERR_LIMIT_EXCEEDED == 3 && AMM_ERR_CORRUPT_INPUT == 4 && AMM_ERR_OOM == 5 &&
               AMM_ERR_ENCODE_FAILED == 6 && AMM_ERR_PROFILE_DISABLED == 7 && AMM_ERR_TRAPPED == 8 &&
               AMM_ERR_SHUTDOWN == 9 && AMM_PIX_GRAY8 == 1u && AMM_PIX_RGB8 == 2u && AMM_PIX_RGBA8 == 3u &&
               AMM_FMT_PNG == 1u && AMM_FMT_WEBP_LL == 2u && AMM_FMT_WEBP_VP8 == 3u && AMM_FMT_JPEG == 4u &&
               AMM_FMT_GIF == 5u && AMM_FMT_BMP == 6u && AMM_FMT_WEBP_ANIM == 7u &&
               AMM_ABI_VERSION_CURRENT == 1u, "Amm constant ABI drift");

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

static void *amm_alloc(void *ctx, int64_t ctx_len, int64_t slot, int64_t nbytes) {
    int64_t want = amm_s_host_alloc_size((const uint8_t *)ctx, ctx_len, slot, nbytes);
    void *p = want ? malloc((size_t)want) : NULL;
    if (p && !amm_s_host_alloc_record((uint8_t *)ctx, ctx_len, slot, (int64_t)(uintptr_t)p, nbytes)) { free(p); return NULL; }
    return p;
}
void *amm_host_alloc(void *vctx, int64_t nbytes) { return amm_alloc(vctx, ammallocctx_SIZEOF, 0, nbytes); }
#if AMM_PROFILE >= 1
void *amm_host_alloc_meta(void *vctx, int64_t slot, int64_t nbytes) {
#ifdef AMM_TESTING
    pthread_mutex_lock(&g_mu); int fail_slot = g_amm_fail_meta_slot; pthread_mutex_unlock(&g_mu);
    if (slot == fail_slot) return NULL;
#endif
    return amm_alloc(vctx, ammmetaallocctx_SIZEOF, slot, nbytes);
}
#endif
static void amm_discard(AmmRequest *r) {
    for (int64_t i = 0; i < amm_s_owned_slots(r->kind); ++i) free((void *)(uintptr_t)r->own[i]);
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

static bool amm_worker_exec(AmmRequest *r) {
    r->raw = amm_worker_hook(false) ? 0 :
        amm_native_execute(r->kind, (uintptr_t)r->args, r->extent, r->limits, r->own, r->wire, r->err, sizeof(r->err));
    int64_t rc = amm_s_result(r->kind, r->raw, AMM_BYTES(&r->own), AMM_BYTES(&r->wire));
    bool trapped = rc < 0;
    if (rc != 0) amm_discard(r);
    if (trapped) rc = amm_s_trap_text(AMM_BYTES(&r->err), (const uint8_t *)amm_alien_last_error());
    r->rc = (AmmError)rc;
    return trapped;
}

/* Run one event to its result with g_mu held. The leaf decides every transition, and this loop performs its effects. */
static int64_t amm_step(int64_t ev) {
    for (;;) {
        int64_t fx[5]; (void)amm_s_step_fx(g_state, ev, (uint8_t *)fx, sizeof(fx));
        g_state = (uint32_t)fx[0]; ev = fx[1];
        for (int64_t i = 0, mask = fx[2]; mask; ++i, mask >>= 1)
            if (mask & 1) pthread_cond_broadcast(&g_cv[i]);
        int64_t op = fx[3];
        if (op == 0) return fx[4];
        if (op <= 4) { pthread_cond_wait(&g_cv[op - 1], &g_mu); continue; }
        if (op == 5) { if (amm_spawn_worker() != 0) ev = AMM_EV_SPAWN_FAILED; continue; }
        AmmRequest *req = g_req;
        int32_t detach_rc = 0, shut_rc = 0;
        pthread_mutex_unlock(&g_mu);
        if (op == 6) (void)pthread_join(g_worker, NULL);
        else if (op == 7) ev += amm_worker_exec(req);
        else { detach_rc = amm_alien_lib_thread_detach(); shut_rc = amm_alien_lib_shutdown(); }
        pthread_mutex_lock(&g_mu);
        if (op != 8) continue;
#ifdef AMM_TESTING
        if (g_hooks.fail_teardown) shut_rc = -1;
#endif
        g_detach_rc = detach_rc; g_shut_rc = shut_rc;
        if (!detach_rc && !shut_rc) return 0;
    }
}

static void *amm_worker_main(void *arg) {
    (void)arg;
    bool ok = !amm_worker_hook(true) && amm_alien_lib_init() == 0;
    pthread_mutex_lock(&g_mu); (void)amm_step(AMM_EV_INIT + ok); pthread_mutex_unlock(&g_mu);
    return NULL;
}

/* The caller's stack owns the arguments and request until the worker hands the slot back. */
__attribute__((visibility("hidden")))
AmmError amm_run(int64_t kind, const int64_t *args, const AmmLimits *lim, void *out, int64_t sz, size_t *olen) {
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
    r.rc = (AmmError)amm_s_handback(why, r.rc, (const uint8_t *)r.err, AMM_TLS);
    int64_t rc = amm_s_publish(kind, r.rc, r.raw, AMM_BYTES(&r.own), AMM_BYTES(&r.wire), out, sz, AMM_BYTES(olen), AMM_TLS);
    if (rc >= 0) return (AmmError)rc;
    amm_discard(&r);
    pthread_mutex_lock(&g_mu); (void)amm_step(AMM_EV_TRAP); pthread_mutex_unlock(&g_mu);
    return AMM_ERR_TRAPPED;
}

void amm_buffer_free(uint8_t *buf) { free(buf); }
const char *amm_last_error(void) { return amm_tls_err; }
void amm_image_free(AmmImage *img) { if (img) { free(img->data); amm_image_init(img); } }
void amm_meta_free(AmmMeta *m) { if (m) { free(m->icc_data); free(m->exif_data); free(m->xmp_data); amm_meta_init(m); } }
AmmLimits amm_limits_default(void) { AmmLimits l; (void)amm_s_limits_default(AMM_BYTES(&l)); return l; }
/* The length crosses as i64, so it shrinks before the cast. */
uint8_t amm_exif_tiff_orientation(const uint8_t *tiff, size_t len) {
    return (uint8_t)amm_s_tiff_exif_orient(tiff, len > 65536u ? 65536 : (int64_t)len);
}

#define AMM_ADDR(p) ((int64_t)(uintptr_t)(p))
static AmmError amm_read(AmmCmdKind kind, const uint8_t *in, size_t n, void *out, size_t sz) {
    const int64_t a[] = { AMM_ADDR(in), (int64_t)n, AMM_ADDR(out) };
    return amm_run(kind, a, NULL, out, sz, NULL);
}
AmmError amm_exif_orientation(const uint8_t *in, size_t n, uint8_t *out) { return amm_read(AMM_CMD_EXIF, in, n, out, sizeof(*out)); }
AmmError amm_probe(const uint8_t *in, size_t n, AmmProbe *out) { return amm_read(AMM_CMD_PROBE, in, n, out, sizeof(*out)); }
AmmError amm_extract_meta(const uint8_t *in, size_t n, AmmMeta *out) { return amm_read(AMM_CMD_EXTRACT_META, in, n, out, sizeof(*out)); }
AmmError amm_decode(const uint8_t *in, size_t n, const AmmLimits *lim, AmmImage *out) {
    const int64_t a[] = { AMM_ADDR(in), (int64_t)n, AMM_ADDR(lim), AMM_ADDR(out), 0, 0, 0 };
    return amm_run(AMM_CMD_DECODE, a, lim, out, sizeof(*out), NULL);
}
AmmError amm_decode_region(const uint8_t *in, size_t n, uint32_t x, uint32_t y, uint32_t w, uint32_t h,
                           const AmmLimits *lim, AmmImage *out) {
    const int64_t a[] = { AMM_ADDR(in), (int64_t)n, AMM_ADDR(lim), AMM_ADDR(out), w, h, 4, x, y };
    return amm_run(AMM_CMD_DECODE_REGION, a, lim, out, sizeof(*out), NULL);
}
AmmError amm_decode_thumbnail_ex(const uint8_t *in, size_t n, uint32_t w, uint32_t h,
                                 uint32_t prefer_preview, const AmmLimits *lim, AmmImage *out) {
    const int64_t a[] = { AMM_ADDR(in), (int64_t)n, AMM_ADDR(lim), AMM_ADDR(out), w, h, prefer_preview };
    return amm_run(AMM_CMD_DECODE_THUMBNAIL, a, lim, out, sizeof(*out), NULL);
}
AmmError amm_decode_thumbnail(const uint8_t *in, size_t n, uint32_t w, uint32_t h, const AmmLimits *lim, AmmImage *out) {
    return amm_decode_thumbnail_ex(in, n, w, h, 0, lim, out);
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
    return (AmmError)amm_s_shutdown_outcome(why, detach_rc, shut_rc, AMM_TLS);
}
