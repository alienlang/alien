/* AMPK small-integer handle FFI shim for Alien's lib/ml_mobile/rt.aln (docs/ALIEN-ML-MOBILE-DESIGN.md,
 * Section 7.10). Maps handles 1..64 to ampk_model * without ever exposing raw pointers to Alien;
 * generation steps pass only fixnum integers and doubles with zero heap allocation on either side.
 * Cold (-Os). */
#define _DARWIN_C_SOURCE 1
#define _DEFAULT_SOURCE
#define _POSIX_C_SOURCE 200809L

#include "ampk_rt_internal.h"

#if defined(__has_include)
#if __has_include(<pthread.h>) && !defined(__wasm__)
#define AMPK_FFI_HOSTED 1
#endif
#elif defined(__STDC_HOSTED__) && __STDC_HOSTED__ == 1 && !defined(__wasm__)
#define AMPK_FFI_HOSTED 1
#endif

#define AMPK_FFI_MAX_HANDLES 64

#if defined(AMPK_FFI_HOSTED)
#include <pthread.h>
static pthread_mutex_t g_ffi_mu = PTHREAD_MUTEX_INITIALIZER;
static _Thread_local int32_t g_last_err_code = 0;
static _Thread_local const char *g_last_err_msg = "";
#define FFI_LOCK() pthread_mutex_lock(&g_ffi_mu)
#define FFI_UNLOCK() pthread_mutex_unlock(&g_ffi_mu)
#else
static int32_t g_last_err_code = 0;
static const char *g_last_err_msg = "";
#define FFI_LOCK() ((void)0)
#define FFI_UNLOCK() ((void)0)
#endif

static ampk_model *g_handles[AMPK_FFI_MAX_HANDLES];

static int32_t ffi_record_err(int rc, const ampk_err *e) {
    g_last_err_code = (int32_t)rc;
    g_last_err_msg = (e && e->message) ? e->message : "";
    return -(int32_t)rc;
}

static ampk_model *lookup_handle(int32_t h) {
    if (h < 1 || h > AMPK_FFI_MAX_HANDLES) return NULL;
    FFI_LOCK();
    ampk_model *m = g_handles[h - 1];
    FFI_UNLOCK();
    return m;
}

int32_t ampk_ffi_last_err(void) { return g_last_err_code; }
const char *ampk_ffi_last_err_msg(void) { return g_last_err_msg ? g_last_err_msg : ""; }

int32_t ampk_ffi_open(const char *path, uint32_t weights_mode, uint32_t max_ctx, uint32_t threads,
                      uint64_t memory_ceiling, uint32_t disable_avail) {
    ampk_open_opts opts;
    AMPK_MEMSET(&opts, 0, sizeof(opts));
    opts.weights = weights_mode;
    opts.max_ctx = max_ctx;
    opts.threads = threads;
    opts.memory_ceiling = memory_ceiling;
    opts.disable_avail_check = disable_avail;
    ampk_model *m = NULL;
    ampk_err e = {0, NULL};
    int rc = ampk_open_path(path, &opts, &m, &e);
    if (rc != AMPK_OK) return ffi_record_err(rc, &e);
    FFI_LOCK();
    int32_t slot = 0;
    for (int i = 0; i < AMPK_FFI_MAX_HANDLES; i++) {
        if (!g_handles[i]) {
            g_handles[i] = m;
            slot = i + 1;
            break;
        }
    }
    FFI_UNLOCK();
    if (slot == 0) {
        ampk_close(m);
        e.code = AMPK_ERR_MEMORY;
        e.message = "FFI handle table full";
        return ffi_record_err(AMPK_ERR_MEMORY, &e);
    }
    g_last_err_code = 0;
    g_last_err_msg = "";
    return slot;
}

void ampk_ffi_close(int32_t handle) {
    if (handle < 1 || handle > AMPK_FFI_MAX_HANDLES) return;
    FFI_LOCK();
    ampk_model *m = g_handles[handle - 1];
    g_handles[handle - 1] = NULL;
    FFI_UNLOCK();
    if (m) ampk_close(m);
}

int32_t ampk_ffi_append(int32_t handle, int32_t token) {
    ampk_model *m = lookup_handle(handle);
    ampk_err e = {0, NULL};
    int rc = ampk_append(m, token, &e);
    return (rc == AMPK_OK) ? 0 : ffi_record_err(rc, &e);
}

int32_t ampk_ffi_sample(int32_t handle, double temp, int32_t top_k, double top_p, double min_p,
                        double rp, uint32_t seed_lo, uint32_t seed_hi) {
    ampk_model *m = lookup_handle(handle);
    ampk_sampling s = {temp, top_k, top_p, min_p, rp, ((uint64_t)seed_hi << 32) | (uint64_t)seed_lo};
    int32_t tok = -1;
    ampk_err e = {0, NULL};
    int rc = ampk_sample(m, &s, &tok, &e);
    return (rc == AMPK_OK) ? tok : ffi_record_err(rc, &e);
}

int32_t ampk_ffi_decode(int32_t handle, double temp, int32_t top_k, double top_p, double min_p,
                        double rp, uint32_t seed_lo, uint32_t seed_hi) {
    ampk_model *m = lookup_handle(handle);
    ampk_sampling s = {temp, top_k, top_p, min_p, rp, ((uint64_t)seed_hi << 32) | (uint64_t)seed_lo};
    int32_t tok = -1;
    ampk_err e = {0, NULL};
    int rc = ampk_decode(m, &s, &tok, &e);
    return (rc == AMPK_OK) ? tok : ffi_record_err(rc, &e);
}

int32_t ampk_ffi_reset(int32_t handle, int32_t keep_pos) {
    ampk_model *m = lookup_handle(handle);
    ampk_err e = {0, NULL};
    int rc = ampk_reset(m, keep_pos, &e);
    return (rc == AMPK_OK) ? 0 : ffi_record_err(rc, &e);
}

int32_t ampk_ffi_vocab(int32_t handle) {
    ampk_model *m = lookup_handle(handle);
    int32_t v = 0;
    (void)ampk_logits(m, &v);
    return v;
}

int32_t ampk_ffi_logit_bits(int32_t handle, int32_t idx) {
    ampk_model *m = lookup_handle(handle);
    int32_t v = 0;
    const float *lg = ampk_logits(m, &v);
    if (!lg || idx < 0 || idx >= v) return 0;
    return (int32_t)ampk_f32_bits(lg[idx]);
}

int32_t ampk_ffi_token_len(int32_t handle, int32_t token) {
    ampk_model *m = lookup_handle(handle);
    const uint8_t *b = NULL;
    size_t n = 0u;
    int rc = ampk_token_bytes(m, token, &b, &n);
    return (rc == AMPK_OK) ? (int32_t)n : -(int32_t)rc;
}

int32_t ampk_ffi_token_byte(int32_t handle, int32_t token, int32_t idx) {
    ampk_model *m = lookup_handle(handle);
    const uint8_t *b = NULL;
    size_t n = 0u;
    int rc = ampk_token_bytes(m, token, &b, &n);
    if (rc != AMPK_OK || idx < 0 || (size_t)idx >= n) return -1;
    return (int32_t)b[idx];
}
