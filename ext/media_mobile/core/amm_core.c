/* Alien Mobile Media C11 Core SDK: Thin pthread worker lifecycle, malloc/free host
 * allocators, and TLS error boundary delegating all pure validation, overlap, wire
 * packing/unpacking, and contract checks to `lib/media_core_leaf_s.aln` (Typed Alien-S). */
#if !defined(_POSIX_C_SOURCE)
#define _POSIX_C_SOURCE 200809L
#endif
#include "amm_core.h"
#include "amm_leaf_s.h"
#include <pthread.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "amm_core requires a little-endian target matching lib/media_core_leaf_s.aln"
#endif

extern int32_t amm_alien_lib_init(void), amm_alien_lib_thread_detach(void), amm_alien_lib_shutdown(void);
extern const char *amm_alien_last_error(void);
extern int64_t amm_profile_level(void);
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

#define AMM_MAX_SPAN_BYTES UINT64_C(268435456)
#define AMM_W12_INPUT_CAP  UINT64_C(67108864)
#define AMM_U60_MAX        ((UINT64_C(1) << 60) - UINT64_C(1))

typedef enum { AMM_LC_INIT, AMM_LC_STARTING, AMM_LC_RUNNING, AMM_LC_DRAINING, AMM_LC_SHUTDOWN } AmmLifecycle;
typedef enum {
    AMM_CMD_NONE, AMM_CMD_EXIF, AMM_CMD_DECODE, AMM_CMD_ENCODE, AMM_CMD_CAMERA,
    AMM_CMD_STOP, AMM_CMD_PROBE, AMM_CMD_DECODE_REGION, AMM_CMD_EXTRACT_META, AMM_CMD_DECODE_THUMBNAIL
} AmmCmdKind;
typedef struct { uint8_t *buf; size_t len; } AmmAllocCtx;
typedef struct { uint8_t *buf[3]; size_t len[3]; } AmmMetaAllocCtx;
typedef struct { AmmError rc; const char *msg; } AmmErrEntry;

/* Compile-time ABI pinning for all structs, fields, wire buffers, and constants mirrored in lib/media_core_leaf_s.aln. */
#define AMM_FSZ(T, f) sizeof(((const T *)0)->f)
_Static_assert(sizeof(uintptr_t) == 8u && sizeof(size_t) == 8u && sizeof(uint8_t *) == 8u &&
               sizeof(AmmLimits) == 48u && offsetof(AmmLimits, struct_size) == 0u && AMM_FSZ(AmmLimits, struct_size) == 4u &&
               offsetof(AmmLimits, max_width) == 4u && AMM_FSZ(AmmLimits, max_width) == 4u &&
               offsetof(AmmLimits, max_height) == 8u && AMM_FSZ(AmmLimits, max_height) == 4u &&
               offsetof(AmmLimits, max_pixels) == 16u && AMM_FSZ(AmmLimits, max_pixels) == 8u &&
               offsetof(AmmLimits, max_bytes) == 24u && AMM_FSZ(AmmLimits, max_bytes) == 8u &&
               offsetof(AmmLimits, max_frames) == 32u && AMM_FSZ(AmmLimits, max_frames) == 4u &&
               offsetof(AmmLimits, max_input_bytes) == 36u && AMM_FSZ(AmmLimits, max_input_bytes) == 4u &&
               offsetof(AmmLimits, max_output_bytes) == 40u && AMM_FSZ(AmmLimits, max_output_bytes) == 4u &&
               offsetof(AmmLimits, auto_orient) == 44u && AMM_FSZ(AmmLimits, auto_orient) == 1u, "AmmLimits ABI drift");
_Static_assert(sizeof(AmmImage) == 48u && offsetof(AmmImage, struct_size) == 0u && AMM_FSZ(AmmImage, struct_size) == 4u &&
               offsetof(AmmImage, data) == 8u && AMM_FSZ(AmmImage, data) == 8u &&
               offsetof(AmmImage, len) == 16u && AMM_FSZ(AmmImage, len) == 8u &&
               offsetof(AmmImage, width) == 24u && AMM_FSZ(AmmImage, width) == 4u &&
               offsetof(AmmImage, height) == 28u && AMM_FSZ(AmmImage, height) == 4u &&
               offsetof(AmmImage, channels) == 32u && AMM_FSZ(AmmImage, channels) == 1u &&
               offsetof(AmmImage, pixel_format) == 36u && AMM_FSZ(AmmImage, pixel_format) == 4u &&
               offsetof(AmmImage, orientation) == 40u && AMM_FSZ(AmmImage, orientation) == 1u &&
               offsetof(AmmImage, orientation_applied) == 41u && AMM_FSZ(AmmImage, orientation_applied) == 1u, "AmmImage ABI drift");
_Static_assert(sizeof(AmmProbe) == 24u && offsetof(AmmProbe, struct_size) == 0u && AMM_FSZ(AmmProbe, struct_size) == 4u &&
               offsetof(AmmProbe, format) == 4u && AMM_FSZ(AmmProbe, format) == 4u &&
               offsetof(AmmProbe, width) == 8u && AMM_FSZ(AmmProbe, width) == 4u &&
               offsetof(AmmProbe, height) == 12u && AMM_FSZ(AmmProbe, height) == 4u &&
               offsetof(AmmProbe, channels) == 16u && AMM_FSZ(AmmProbe, channels) == 1u &&
               offsetof(AmmProbe, bit_depth) == 17u && AMM_FSZ(AmmProbe, bit_depth) == 1u &&
               offsetof(AmmProbe, interlaced) == 18u && AMM_FSZ(AmmProbe, interlaced) == 1u &&
               offsetof(AmmProbe, progressive) == 19u && AMM_FSZ(AmmProbe, progressive) == 1u &&
               offsetof(AmmProbe, orientation) == 20u && AMM_FSZ(AmmProbe, orientation) == 1u, "AmmProbe ABI drift");
_Static_assert(sizeof(AmmMeta) == 56u && offsetof(AmmMeta, struct_size) == 0u && AMM_FSZ(AmmMeta, struct_size) == 4u &&
               offsetof(AmmMeta, icc_data) == 8u && AMM_FSZ(AmmMeta, icc_data) == 8u &&
               offsetof(AmmMeta, icc_len) == 16u && AMM_FSZ(AmmMeta, icc_len) == 8u &&
               offsetof(AmmMeta, exif_data) == 24u && AMM_FSZ(AmmMeta, exif_data) == 8u &&
               offsetof(AmmMeta, exif_len) == 32u && AMM_FSZ(AmmMeta, exif_len) == 8u &&
               offsetof(AmmMeta, xmp_data) == 40u && AMM_FSZ(AmmMeta, xmp_data) == 8u &&
               offsetof(AmmMeta, xmp_len) == 48u && AMM_FSZ(AmmMeta, xmp_len) == 8u &&
               sizeof(AmmAllocCtx) == 16u && offsetof(AmmAllocCtx, buf) == 0u && AMM_FSZ(AmmAllocCtx, buf) == 8u &&
               offsetof(AmmAllocCtx, len) == 8u && AMM_FSZ(AmmAllocCtx, len) == 8u &&
               sizeof(AmmMetaAllocCtx) == 48u && offsetof(AmmMetaAllocCtx, buf) == 0u && AMM_FSZ(AmmMetaAllocCtx, buf) == 24u &&
               offsetof(AmmMetaAllocCtx, len) == 24u && AMM_FSZ(AmmMetaAllocCtx, len) == 24u, "AmmMeta / AllocCtx ABI drift");
_Static_assert(AMM_OK == 0 && AMM_ERR_INVALID_ARG == 1 && AMM_ERR_UNSUPPORTED_FORMAT == 2 && AMM_ERR_LIMIT_EXCEEDED == 3 &&
               AMM_ERR_CORRUPT_INPUT == 4 && AMM_ERR_OOM == 5 && AMM_ERR_ENCODE_FAILED == 6 && AMM_ERR_PROFILE_DISABLED == 7 &&
               AMM_ERR_TRAPPED == 8 && AMM_ERR_SHUTDOWN == 9 && AMM_PIX_GRAY8 == 1u && AMM_PIX_RGB8 == 2u && AMM_PIX_RGBA8 == 3u &&
               AMM_FMT_PNG == 1u && AMM_FMT_WEBP_LL == 2u && AMM_FMT_WEBP_VP8 == 3u && AMM_FMT_JPEG == 4u &&
               AMM_LC_INIT == 0 && AMM_LC_STARTING == 1 && AMM_LC_RUNNING == 2 && AMM_LC_DRAINING == 3 && AMM_LC_SHUTDOWN == 4 &&
               AMM_MAX_SPAN_BYTES == UINT64_C(268435456) && AMM_W12_INPUT_CAP == UINT64_C(67108864) &&
               AMM_U60_MAX == UINT64_C(1152921504606846975), "Amm enum/constant ABI drift");

typedef struct {
    AmmCmdKind kind;
    const uint8_t *in_ptr;
    size_t in_len, out_cap;
    uint8_t limits_wire[56], meta_wire[24], probe_wire[32], meta_lens_wire[16];
    uint32_t w, h, rx, ry, y_stride, uv_stride, dst_w, dst_h, pix_fmt, dst_fmt, quality, preset_id, frame_seed;
    uint8_t *out_rgba;
    AmmAllocCtx alloc_ctx;
    AmmMetaAllocCtx meta_alloc_ctx;
    uint8_t out_orient;
    AmmError rc;
    bool done;
    char err_msg[512];
} AmmRequest;
_Static_assert(AMM_FSZ(AmmRequest, limits_wire) == 56u && AMM_FSZ(AmmRequest, meta_wire) == 24u &&
               AMM_FSZ(AmmRequest, probe_wire) == 32u && AMM_FSZ(AmmRequest, meta_lens_wire) == 16u, "AmmRequest wire ABI drift");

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
void amm_test_set_fail_meta_slot(int slot) { pthread_mutex_lock(&g_cmd_mu); g_amm_fail_meta_slot = slot; pthread_mutex_unlock(&g_cmd_mu); }
#endif
void amm_test_set_hooks(const AmmTestHooks *h) {
    pthread_mutex_lock(&g_cmd_mu);
    if (h != NULL) g_hooks = *h; else memset(&g_hooks, 0, sizeof(g_hooks));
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
    if (ms > 0) { struct timespec ts = { ms / 1000, (long)(ms % 1000) * 1000000L }; nanosleep(&ts, NULL); }
}
#endif

static AmmError amm_err(AmmError code, const char *msg) {
    (void)amm_s_copy_cstr((uint8_t *)amm_tls_err, (int64_t)sizeof(amm_tls_err), (const uint8_t *)msg);
    return code;
}
static AmmError amm_val_err(const AmmErrEntry *tab, size_t n, int64_t idx) {
    if (idx < 1 || (uint64_t)idx > (uint64_t)n) return amm_err(AMM_ERR_TRAPPED, "amm: internal validation error");
    return amm_err(tab[idx - 1].rc, tab[idx - 1].msg);
}
#define AMM_VAL_ERR(tab, idx) amm_val_err((tab), sizeof(tab) / sizeof((tab)[0]), (idx))

static const AmmErrEntry k_img_errs[] = {
    { AMM_ERR_INVALID_ARG, "amm: overlapping image decode arguments" }, { AMM_ERR_INVALID_ARG, "amm: invalid AmmLimits" },
    { AMM_ERR_INVALID_ARG, "amm: invalid decode_region dimensions" },   { AMM_ERR_INVALID_ARG, "amm: invalid input span" },
    { AMM_ERR_LIMIT_EXCEEDED, "amm: input exceeds effective max_input_bytes" },
};
static const AmmErrEntry k_enc_errs[] = {
    { AMM_ERR_INVALID_ARG, "amm: overlapping encode arguments" }, { AMM_ERR_INVALID_ARG, "amm: out_buf and out_len must be non-NULL" },
    { AMM_ERR_PROFILE_DISABLED, "amm: encode disabled in AMM_PROFILE=0 (decode-only)" }, { AMM_ERR_INVALID_ARG, "amm: invalid AmmLimits" },
    { AMM_ERR_UNSUPPORTED_FORMAT, "amm: unsupported destination container format" }, { AMM_ERR_INVALID_ARG, "amm: invalid pixel format" },
    { AMM_ERR_INVALID_ARG, "amm: RGBA8 is not supported by JPEG or WebP-VP8" }, { AMM_ERR_INVALID_ARG, "amm: invalid encode argument" },
    { AMM_ERR_INVALID_ARG, "amm: pixel buffer byte count mismatch or overflow" }, { AMM_ERR_LIMIT_EXCEEDED, "amm: image exceeds encode limits" },
};
#if AMM_PROFILE >= 1
static const AmmErrEntry k_cam_errs[] = {
    { AMM_ERR_INVALID_ARG, "amm: invalid camera grade argument" }, { AMM_ERR_INVALID_ARG, "amm: invalid NV21 stride" },
    { AMM_ERR_INVALID_ARG, "amm: NV21 buffer length invalid" },    { AMM_ERR_LIMIT_EXCEEDED, "amm: out_rgba capacity too small" },
    { AMM_ERR_INVALID_ARG, "amm: nv21 and out_rgba must not overlap" },
};
#endif

static void amm_zero_struct(void *p, size_t sz) { if (p != NULL) (void)amm_s_zero_struct((uint8_t *)p, (int64_t)sz); }
static AmmError amm_check_in_span(const uint8_t *in, size_t in_len, uint64_t eff_cap, const char *cap_err) {
    int64_t r = amm_s_check_in_span((int64_t)(uintptr_t)in, (int64_t)in_len, (int64_t)eff_cap);
    return (r == 1) ? amm_err(AMM_ERR_INVALID_ARG, "amm: invalid input span")
                    : ((r == 3) ? amm_err(AMM_ERR_LIMIT_EXCEEDED, cap_err) : AMM_OK);
}
static bool amm_image_out_valid(const AmmImage *out) {
    if (out != NULL && amm_s_image_out_valid((const uint8_t *)out, (int64_t)sizeof(*out)) != 0) return true;
    (void)amm_err(AMM_ERR_INVALID_ARG, "amm: out must be non-NULL, initialized, with out->data == NULL");
    return false;
}
static bool amm_out_contract_ok(const AmmRequest *req) {
    return amm_s_out_contract_ok((const uint8_t *)&req->alloc_ctx, (int64_t)sizeof(req->alloc_ctx),
                                 req->meta_wire, (int64_t)sizeof(req->meta_wire)) != 0;
}

void *amm_host_alloc(void *vctx, int64_t nbytes) {
    AmmAllocCtx *ctx = (AmmAllocCtx *)vctx;
    if (ctx == NULL || amm_s_host_alloc_ok((const uint8_t *)ctx, (int64_t)sizeof(*ctx), nbytes) == 0) return NULL;
    uint8_t *p = (uint8_t *)malloc((nbytes > 0) ? (size_t)nbytes : 1u);
    if (p == NULL) return NULL;
    ctx->buf = p; ctx->len = (size_t)nbytes; return p;
}

#if AMM_PROFILE >= 1
void *amm_host_alloc_meta(void *vctx, int64_t slot, int64_t nbytes) {
    AmmMetaAllocCtx *ctx = (AmmMetaAllocCtx *)vctx;
    if (ctx == NULL || amm_s_host_alloc_meta_ok((const uint8_t *)ctx, (int64_t)sizeof(*ctx), slot, nbytes) == 0) return NULL;
#ifdef AMM_TESTING
    pthread_mutex_lock(&g_cmd_mu); int fail_slot = g_amm_fail_meta_slot; pthread_mutex_unlock(&g_cmd_mu);
    if (fail_slot >= 0 && slot == (int64_t)fail_slot) return NULL;
#endif
    uint8_t *p = (uint8_t *)malloc((size_t)nbytes);
    if (p == NULL) return NULL;
    ctx->buf[slot] = p; ctx->len[slot] = (size_t)nbytes; return p;
}
#endif

static void amm_free_req_allocs(AmmRequest *req) {
    free(req->alloc_ctx.buf); req->alloc_ctx.buf = NULL; req->alloc_ctx.len = 0u;
#if AMM_PROFILE >= 1
    for (int i = 0; i < 3; ++i) { free(req->meta_alloc_ctx.buf[i]); req->meta_alloc_ctx.buf[i] = NULL; req->meta_alloc_ctx.len[i] = 0u; }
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
        raw_rc = amm_native_encode(req->in_ptr, (int64_t)req->in_len, (int64_t)req->w, (int64_t)req->h, (int64_t)req->pix_fmt,
                                   (int64_t)req->dst_fmt, (int64_t)req->quality, req->limits_wire, &req->alloc_ctx, req->meta_wire, req->err_msg, ecap);
        ok = (raw_rc == 1 && amm_out_contract_ok(req)); break;
    case AMM_CMD_CAMERA:
        raw_rc = amm_native_camera_grade(req->in_ptr, (int64_t)req->in_len, (int64_t)req->w, (int64_t)req->h, (int64_t)req->y_stride,
                                         (int64_t)req->uv_stride, (int64_t)req->dst_w, (int64_t)req->dst_h, (int64_t)req->preset_id,
                                         (int64_t)req->frame_seed, req->out_rgba, (int64_t)req->out_cap, req->err_msg, ecap);
        ok = (raw_rc == 1); break;
    case AMM_CMD_PROBE:
        raw_rc = amm_native_probe(req->in_ptr, (int64_t)req->in_len, req->probe_wire, req->err_msg, ecap);
        ok = (raw_rc == 1); break;
    case AMM_CMD_DECODE_REGION:
        raw_rc = amm_native_decode_region(req->in_ptr, (int64_t)req->in_len, (int64_t)req->rx, (int64_t)req->ry,
                                          (int64_t)req->w, (int64_t)req->h, req->limits_wire, &req->alloc_ctx, req->meta_wire, req->err_msg, ecap);
        ok = (raw_rc == 1 && amm_out_contract_ok(req)); break;
    case AMM_CMD_EXTRACT_META:
        raw_rc = amm_native_extract_meta(req->in_ptr, (int64_t)req->in_len, &req->meta_alloc_ctx, req->meta_lens_wire, req->err_msg, ecap);
        ok = (raw_rc == 1 && amm_s_check_meta_contract((const uint8_t *)&req->meta_alloc_ctx, (int64_t)sizeof(req->meta_alloc_ctx),
                                                       req->meta_lens_wire, (int64_t)sizeof(req->meta_lens_wire)) != 0); break;
    case AMM_CMD_DECODE_THUMBNAIL:
        raw_rc = amm_native_decode_thumbnail(req->in_ptr, (int64_t)req->in_len, (int64_t)req->w, (int64_t)req->h,
                                             req->limits_wire, &req->alloc_ctx, req->meta_wire, req->err_msg, ecap);
        ok = (raw_rc == 1 && amm_out_contract_ok(req)); break;
#endif
    default: raw_rc = -AMM_ERR_INVALID_ARG; break;
    }
    if (ok) { req->rc = AMM_OK; return; }
#ifdef AMM_TESTING
handle_err:
#endif
    amm_free_req_allocs(req);
    int64_t cls = amm_s_classify_raw_rc(raw_rc, 0);
    if (cls > 0) { req->rc = (AmmError)cls; req->err_msg[sizeof(req->err_msg) - 1u] = '\0'; return; }
    *out_trapped = true; req->rc = AMM_ERR_TRAPPED;
    const char *e = amm_alien_last_error(), *s = (e != NULL && e[0] != '\0') ? e : "amm: runtime trap";
    (void)amm_s_copy_cstr((uint8_t *)req->err_msg, (int64_t)sizeof(req->err_msg), (const uint8_t *)s);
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
                    pthread_mutex_lock(&g_cmd_mu); g_trapped = g_teardown_failed = true;
                    snprintf(g_teardown_err, sizeof(g_teardown_err),
                             "amm: runtime teardown failed (detach=%d, shutdown=%d)", (int)detach_rc, (int)shut_rc);
                    pthread_mutex_unlock(&g_cmd_mu);
                }
            }
            return NULL;
        }
        pthread_mutex_unlock(&g_cmd_mu);
        bool trapped = false; amm_worker_exec_req(req, &trapped);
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
    pthread_mutex_unlock(&g_cmd_mu); return amm_err(AMM_ERR_TRAPPED, msg);
}

static AmmError amm_submit_impl(AmmRequest *req) {
    pthread_mutex_lock(&g_cmd_mu);
    for (;;) {
        int64_t act = amm_s_submit_action((int64_t)g_lifecycle, g_trapped ? 1 : 0, g_slot_busy);
        if (act == -8) { pthread_mutex_unlock(&g_cmd_mu); return amm_err(AMM_ERR_TRAPPED, "amm: runtime is trapped"); }
        if (act == -9) { pthread_mutex_unlock(&g_cmd_mu); return amm_err(AMM_ERR_SHUTDOWN, "amm: runtime is shut down"); }
        if (act == 1) { pthread_cond_wait(&g_idle_cv, &g_cmd_mu); continue; }
        if (act == 2) {
            g_lifecycle = AMM_LC_STARTING; g_init_done = g_init_ok = 0;
            if (amm_spawn_worker() != 0) return amm_fail_startup_locked("amm: worker spawn failed");
            while (!g_init_done) pthread_cond_wait(&g_idle_cv, &g_cmd_mu);
            if (!g_init_ok) {
                pthread_mutex_unlock(&g_cmd_mu); (void)pthread_join(g_worker, NULL); pthread_mutex_lock(&g_cmd_mu);
                return amm_fail_startup_locked("amm: alien_lib_init failed");
            }
            g_rt_inited = true; g_lifecycle = AMM_LC_RUNNING; pthread_cond_broadcast(&g_idle_cv);
        }
        break;
    }
    req->done = false; g_active_req = req; g_slot_busy = g_has_cmd = 1; pthread_cond_signal(&g_cmd_cv);
    while (!req->done) pthread_cond_wait(&g_done_cv, &g_cmd_mu);
    AmmError rc = req->rc; (void)amm_err(rc, req->err_msg);
    g_active_req = NULL; g_slot_busy = 0; pthread_cond_broadcast(&g_idle_cv); pthread_mutex_unlock(&g_cmd_mu);
    return rc;
}

static AmmError amm_submit(AmmRequest *req) {
    int s = 0; amm_cancel_disable(&s); AmmError rc = amm_submit_impl(req); amm_cancel_restore(s); return rc;
}
static void amm_latch_trapped(void) {
    pthread_mutex_lock(&g_cmd_mu); g_trapped = true; pthread_cond_broadcast(&g_idle_cv); pthread_mutex_unlock(&g_cmd_mu);
}
static AmmError amm_take_out_buf(AmmRequest *req, uint8_t **buf_out, size_t *len_out, const char *err_msg) {
    if (!amm_out_contract_ok(req)) { free(req->alloc_ctx.buf); amm_latch_trapped(); return amm_err(AMM_ERR_TRAPPED, err_msg); }
    *buf_out = req->alloc_ctx.buf; *len_out = req->alloc_ctx.len; return AMM_OK;
}

/* flags: bit 0 = has_orient, bit 1 = init_early, bit 2 = check_dims (w/h > 0). */
static AmmError amm_run_image_op(AmmRequest *req, const AmmLimits *limits, AmmImage *out, unsigned flags) {
    if (amm_s_spans_overlap((int64_t)(uintptr_t)req->in_ptr, (int64_t)req->in_len,
                            (int64_t)(uintptr_t)out, (int64_t)sizeof(*out)) != 0)
        return AMM_VAL_ERR(k_img_errs, 1);
    int64_t lsz = amm_s_lim_span((const uint32_t *)(const void *)limits);
    int64_t ia[7] = { (int64_t)(uintptr_t)req->in_ptr, (int64_t)req->in_len, (int64_t)(uintptr_t)limits,
                      (int64_t)(uintptr_t)out, (int64_t)req->w, (int64_t)req->h, (int64_t)flags };
    int64_t vr = amm_s_validate_image_op(ia, (const uint8_t *)limits, lsz, req->limits_wire, (int64_t)sizeof(req->limits_wire));
    if (vr == 1) return AMM_VAL_ERR(k_img_errs, 1);
    if (flags & 2u) amm_image_init(out);
    if (vr != 0) return AMM_VAL_ERR(k_img_errs, vr);
    AmmError rc = amm_submit(req);
    if (rc != AMM_OK) { amm_image_init(out); return rc; }
    uint8_t *buf = NULL; size_t olen = 0u;
    rc = amm_take_out_buf(req, &buf, &olen, "amm: internal image output length mismatch");
    if (rc != AMM_OK) { amm_image_init(out); return rc; }
    out->data = buf; out->len = olen;
    (void)amm_s_unpack_image_meta(req->meta_wire, (int64_t)sizeof(req->meta_wire),
                                  (uint8_t *)out, (int64_t)sizeof(*out), (int64_t)(flags & 1u));
    return AMM_OK;
}

#if AMM_PROFILE >= 1
static AmmError amm_submit_simple_req(AmmRequest *req, AmmCmdKind kind, const uint8_t *data, size_t len, void *out, size_t out_sz) {
    if (amm_s_spans_overlap((int64_t)(uintptr_t)data, (int64_t)len, (int64_t)(uintptr_t)out, (int64_t)out_sz) != 0)
        return amm_err(AMM_ERR_INVALID_ARG, "amm: overlapping arguments");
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
void amm_image_free(AmmImage *img) { if (img != NULL) { free(img->data); amm_image_init(img); } }
void amm_meta_free(AmmMeta *m) { if (m != NULL) { free(m->icc_data); free(m->exif_data); free(m->xmp_data); amm_meta_init(m); } }
AmmLimits amm_limits_default(void) { AmmLimits l; (void)amm_s_limits_default((uint8_t *)&l, (int64_t)sizeof(l)); return l; }

AmmError amm_exif_orientation(const uint8_t *in, size_t in_len, uint8_t *out_orientation) {
    if (out_orientation == NULL) return amm_err(AMM_ERR_INVALID_ARG, "amm: out_orientation is NULL");
    if (amm_s_spans_overlap((int64_t)(uintptr_t)in, (int64_t)in_len, (int64_t)(uintptr_t)out_orientation, 1) != 0)
        return amm_err(AMM_ERR_INVALID_ARG, "amm: overlapping exif arguments");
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
    int64_t lsz = amm_s_lim_span((const uint32_t *)(const void *)limits);
    int64_t ea[11] = { (int64_t)(uintptr_t)pixels, (int64_t)pixels_len, (int64_t)w, (int64_t)h, (int64_t)pix_fmt,
                       (int64_t)dst_fmt, (int64_t)quality, (int64_t)(uintptr_t)limits, (int64_t)(uintptr_t)out_buf,
                       (int64_t)(uintptr_t)out_len, AMM_PROFILE };
    AmmRequest req = { .kind = AMM_CMD_ENCODE, .in_ptr = pixels, .in_len = pixels_len,
                       .w = w, .h = h, .pix_fmt = pix_fmt, .dst_fmt = dst_fmt, .quality = quality };
    int64_t vr = amm_s_validate_encode_args(ea, (const uint8_t *)limits, lsz, req.limits_wire, (int64_t)sizeof(req.limits_wire));
    if (vr == 1) return AMM_VAL_ERR(k_enc_errs, 1);
    if (out_buf != NULL) *out_buf = NULL;
    if (out_len != NULL) *out_len = 0u;
    if (vr != 0) return AMM_VAL_ERR(k_enc_errs, vr);
#if AMM_PROFILE >= 1
    AmmError rc = amm_submit(&req);
    return (rc != AMM_OK) ? rc : amm_take_out_buf(&req, out_buf, out_len, "amm: internal encode output length mismatch");
#else
    return AMM_VAL_ERR(k_enc_errs, 3);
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
    int64_t ca[12] = { (int64_t)(uintptr_t)nv21, (int64_t)nv21_len, (int64_t)src_w, (int64_t)src_h,
                       (int64_t)y_stride, (int64_t)uv_stride, (int64_t)dst_w, (int64_t)dst_h,
                       (int64_t)preset_id, (int64_t)frame_seed, (int64_t)(uintptr_t)out_rgba, (int64_t)out_cap };
    int64_t dst_bytes = amm_s_validate_camera_nv21(ca);
    if (dst_bytes < 0) return AMM_VAL_ERR(k_cam_errs, -dst_bytes);
    AmmRequest req = { .kind = AMM_CMD_CAMERA, .in_ptr = nv21, .in_len = nv21_len, .w = src_w, .h = src_h,
                       .y_stride = y_stride, .uv_stride = uv_stride, .dst_w = dst_w, .dst_h = dst_h,
                       .preset_id = preset_id, .frame_seed = frame_seed, .out_rgba = out_rgba, .out_cap = (size_t)dst_bytes };
    return amm_submit(&req);
#endif
}

AmmError amm_probe(const uint8_t *data, size_t len, AmmProbe *out) {
    if (out == NULL || amm_s_probe_out_valid((const uint8_t *)out, (int64_t)sizeof(*out)) == 0)
        return amm_err(AMM_ERR_INVALID_ARG, "amm: out must be non-NULL and initialized via amm_probe_init");
#if AMM_PROFILE < 1
    (void)data; (void)len;
    return amm_err(AMM_ERR_PROFILE_DISABLED, "amm: probe disabled in AMM_PROFILE=0 (decode-only)");
#else
    AmmRequest req;
    AmmError rc = amm_submit_simple_req(&req, AMM_CMD_PROBE, data, len, out, sizeof(*out));
    if (rc == AMM_OK) (void)amm_s_unpack_probe(req.probe_wire, (int64_t)sizeof(req.probe_wire), (uint8_t *)out, (int64_t)sizeof(*out));
    return rc;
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
    if (amm_s_check_thumb_dims((int64_t)max_w, (int64_t)max_h) == 0)
        return amm_err(AMM_ERR_INVALID_ARG, "amm: invalid decode_thumbnail max dimensions");
    AmmRequest req = { .kind = AMM_CMD_DECODE_THUMBNAIL, .in_ptr = data, .in_len = len, .w = max_w, .h = max_h };
    return amm_run_image_op(&req, limits, out, 1u);
#endif
}

AmmError amm_extract_meta(const uint8_t *data, size_t len, AmmMeta *out) {
    if (out == NULL || amm_s_meta_out_valid((const uint8_t *)out, (int64_t)sizeof(*out)) == 0)
        return amm_err(AMM_ERR_INVALID_ARG, "amm: out must be non-NULL, initialized, with all owned pointers NULL");
#if AMM_PROFILE < 1
    (void)data; (void)len;
    return amm_err(AMM_ERR_PROFILE_DISABLED, "amm: extract_meta disabled in AMM_PROFILE=0 (decode-only)");
#else
    AmmRequest req;
    AmmError rc = amm_submit_simple_req(&req, AMM_CMD_EXTRACT_META, data, len, out, sizeof(*out));
    if (rc != AMM_OK) return rc;
    if (amm_s_unpack_meta((const uint8_t *)&req.meta_alloc_ctx, (int64_t)sizeof(req.meta_alloc_ctx),
                          req.meta_lens_wire, (int64_t)sizeof(req.meta_lens_wire), (uint8_t *)out, (int64_t)sizeof(*out)) == 0) {
        amm_free_req_allocs(&req); amm_meta_init(out); amm_latch_trapped();
        return amm_err(AMM_ERR_TRAPPED, "amm: internal extract_meta output length mismatch");
    }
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
        g_lifecycle = AMM_LC_SHUTDOWN; pthread_cond_broadcast(&g_idle_cv); pthread_cond_broadcast(&g_shutdown_cv);
        return amm_shutdown_unlock_finish();
    }
    if (g_lifecycle == AMM_LC_DRAINING) while (g_lifecycle != AMM_LC_SHUTDOWN) pthread_cond_wait(&g_shutdown_cv, &g_cmd_mu);
    if (g_lifecycle == AMM_LC_SHUTDOWN) return amm_shutdown_unlock_finish();
    g_lifecycle = AMM_LC_DRAINING; pthread_cond_broadcast(&g_idle_cv);
    while (g_slot_busy) pthread_cond_wait(&g_idle_cv, &g_cmd_mu);
    AmmRequest stop_req = { .kind = AMM_CMD_STOP };
    g_active_req = &stop_req; g_has_cmd = 1; pthread_cond_signal(&g_cmd_cv); pthread_mutex_unlock(&g_cmd_mu);
    (void)pthread_join(g_worker, NULL);
    pthread_mutex_lock(&g_cmd_mu);
    g_active_req = NULL; g_lifecycle = AMM_LC_SHUTDOWN;
    pthread_cond_broadcast(&g_shutdown_cv); pthread_cond_broadcast(&g_idle_cv);
    return amm_shutdown_unlock_finish();
}

AmmError amm_shutdown(void) {
    int s = 0; amm_cancel_disable(&s); AmmError rc = amm_shutdown_impl(); amm_cancel_restore(s); return rc;
}

#if defined(__GNUC__) || defined(__clang__)
/* Bind internal-only and profile-1 amm_s_* leaves so shared-library links hide every amm_s_* symbol. */
__attribute__((used)) static int64_t amm_s_bind_hidden_(int k) {
    if (k == 1) return amm_s_load_pack_limits(NULL, 0, NULL, 0);
#if AMM_PROFILE < 1
    if (k == 2) return amm_s_host_alloc_meta_ok(NULL, 0, 0, 0) + amm_s_check_meta_contract(NULL, 0, NULL, 0);
    if (k == 3) return amm_s_unpack_probe(NULL, 0, NULL, 0) + amm_s_unpack_meta(NULL, 0, NULL, 0, NULL, 0);
    if (k == 4) return amm_s_check_thumb_dims(0, 0) + amm_s_validate_camera_nv21(NULL);
#endif
    return 0;
}
#endif
