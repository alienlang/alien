/* AMPK small-integer handle FFI shim for Alien's lib/ml_mobile/rt.aln (docs/ALIEN-ML-MOBILE-DESIGN.md,
 * Section 7.10). Encodes handles as `(generation << 7) | (slot + 1)` over a 64-slot table with
 * per-slot busy tracking so stale handles (ABA) and concurrent close/use on the same handle fail
 * closed with -AMPK_ERR_ARG (zero use-after-free, zero raw pointers exposed to Alien). Cold (-Os). */
#define _DARWIN_C_SOURCE 1
#define _DEFAULT_SOURCE
#define _POSIX_C_SOURCE 200809L

#include "ampk_rt_internal.h"

#if defined(__STDC_HOSTED__) && __STDC_HOSTED__ == 1 && !defined(__wasm__) && !defined(AMPK_FREESTANDING)
#if defined(__has_include)
#if __has_include(<pthread.h>)
#define AMPK_FFI_HOSTED 1
#endif
#else
#define AMPK_FFI_HOSTED 1
#endif
#endif

#define AMPK_FFI_MAX_HANDLES 64
#define AMPK_FFI_GEN_MAX 0x00FFFFFFu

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

typedef struct {
    ampk_model *model;
    uint32_t gen;
    uint32_t busy;
} ffi_slot;

static ffi_slot g_slots[AMPK_FFI_MAX_HANDLES];

static void ffi_clear_err(void) {
    g_last_err_code = 0;
    g_last_err_msg = "";
}

static int32_t ffi_record_msg(int rc, const char *msg) {
    g_last_err_code = (int32_t)rc;
    g_last_err_msg = msg ? msg : "";
    return -(int32_t)rc;
}

static int32_t ffi_record_err(int rc, const ampk_err *e) {
    return ffi_record_msg(rc, (e && e->message) ? e->message : "");
}

/* Validate `(gen << 7) | (slot + 1)` and mark slot busy while the C call runs (prevents UAF & ABA). */
static int32_t acquire_handle(int32_t h, ampk_model **out_m, int32_t *out_slot) {
    if (h <= 0) return ffi_record_msg(AMPK_ERR_ARG, "invalid handle");
    uint32_t slot = ((uint32_t)h & 0x7Fu) - 1u;
    uint32_t gen = (uint32_t)h >> 7;
    if (slot >= AMPK_FFI_MAX_HANDLES || gen == 0u) return ffi_record_msg(AMPK_ERR_ARG, "invalid handle");
    FFI_LOCK();
    ffi_slot *s = &g_slots[slot];
    if (!s->model || s->gen != gen) {
        FFI_UNLOCK();
        return ffi_record_msg(AMPK_ERR_ARG, "closed or stale handle");
    }
    if (s->busy != 0u) {
        FFI_UNLOCK();
        return ffi_record_msg(AMPK_ERR_ARG, "handle busy in concurrent call");
    }
    s->busy = 1u;
    *out_m = s->model;
    *out_slot = (int32_t)slot;
    FFI_UNLOCK();
    return AMPK_OK;
}

static void release_handle(int32_t slot) {
    FFI_LOCK();
    g_slots[slot].busy = 0u;
    FFI_UNLOCK();
}

int32_t ampk_ffi_last_err(void) { return g_last_err_code; }

int32_t ampk_ffi_last_err_len(void) {
    const char *s = g_last_err_msg ? g_last_err_msg : "";
    int32_t n = 0;
    while (s[n] != '\0' && n < 256) n++;
    return n;
}

int32_t ampk_ffi_last_err_byte(int32_t idx) {
    const char *s = g_last_err_msg ? g_last_err_msg : "";
    int32_t n = ampk_ffi_last_err_len();
    if (idx < 0 || idx >= n) return -1;
    return (int32_t)(uint8_t)s[idx];
}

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
    int32_t handle = 0;
    for (uint32_t i = 0u; i < AMPK_FFI_MAX_HANDLES; i++) {
        if (!g_slots[i].model && g_slots[i].busy == 0u) {
            uint32_t g = (g_slots[i].gen == 0u || g_slots[i].gen >= AMPK_FFI_GEN_MAX) ? 1u : (g_slots[i].gen + 1u);
            g_slots[i].gen = g;
            g_slots[i].model = m;
            handle = (int32_t)((g << 7) | (i + 1u));
            break;
        }
    }
    FFI_UNLOCK();
    if (handle == 0) {
        ampk_close(m);
        return ffi_record_msg(AMPK_ERR_MEMORY, "FFI handle table full");
    }
    ffi_clear_err();
    return handle;
}

int32_t ampk_ffi_close(int32_t handle) {
    if (handle <= 0) return ffi_record_msg(AMPK_ERR_ARG, "invalid handle");
    uint32_t slot = ((uint32_t)handle & 0x7Fu) - 1u;
    uint32_t gen = (uint32_t)handle >> 7;
    if (slot >= AMPK_FFI_MAX_HANDLES || gen == 0u) return ffi_record_msg(AMPK_ERR_ARG, "invalid handle");
    FFI_LOCK();
    ffi_slot *s = &g_slots[slot];
    if (!s->model || s->gen != gen) {
        FFI_UNLOCK();
        return ffi_record_msg(AMPK_ERR_ARG, "closed or stale handle");
    }
    if (s->busy != 0u) {
        FFI_UNLOCK();
        return ffi_record_msg(AMPK_ERR_ARG, "cannot close handle while call is in flight");
    }
    ampk_model *m = s->model;
    s->model = NULL;
    s->gen = (s->gen >= AMPK_FFI_GEN_MAX) ? 1u : (s->gen + 1u);
    FFI_UNLOCK();
    ampk_close(m);
    ffi_clear_err();
    return 0;
}

static int hex_nibble(uint8_t c) {
    if (c >= '0' && c <= '9') return (int)(c - '0');
    if (c >= 'a' && c <= 'f') return (int)(c - 'a' + 10);
    if (c >= 'A' && c <= 'F') return (int)(c - 'A' + 10);
    return -1;
}

static int parse_hex_u32(const char *p, uint32_t *out) {
    uint32_t v = 0u;
    for (int i = 0; i < 8; i++) {
        int d = hex_nibble((uint8_t)p[i]);
        if (d < 0) return 0;
        v = (v << 4) | (uint32_t)d;
    }
    *out = v;
    return 1;
}

int32_t ampk_ffi_prefill_hex(int32_t handle, const char *hex, int32_t count) {
    if (!hex || count <= 0 || count > 131072) return ffi_record_msg(AMPK_ERR_ARG, "invalid prefill arguments");
    ampk_model *m = NULL;
    int32_t slot = 0;
    int32_t acq = acquire_handle(handle, &m, &slot);
    if (acq != AMPK_OK) return acq;
    uint32_t vocab = ampk_meta32(&m->pi, AMPK_M_VOCAB);
    if (m->state == AMPK_STATE_POISONED || (uint32_t)count > m->eff_ctx - m->committed_pos) {
        release_handle(slot);
        return ffi_record_msg(AMPK_ERR_ARG, "invalid prefill state or token count");
    }
    for (int32_t i = 0; i < count; i++) {
        uint32_t tok = 0u;
        if (!parse_hex_u32(hex + 8 * (size_t)i, &tok) || tok >= vocab) {
            release_handle(slot);
            return ffi_record_msg(AMPK_ERR_ARG, "invalid hex token or token id out of vocab range");
        }
    }
    if (hex[8 * (size_t)count] != '\0') {
        release_handle(slot);
        return ffi_record_msg(AMPK_ERR_ARG, "prefill hex length mismatch");
    }
    int32_t buf[1024];
    ampk_err e = {0, NULL};
    int rc = AMPK_OK;
    for (int32_t done = 0; done < count && rc == AMPK_OK; ) {
        int32_t chunk = (count - done > 1024) ? 1024 : (count - done);
        for (int32_t i = 0; i < chunk; i++) {
            uint32_t tok = 0u;
            (void)parse_hex_u32(hex + 8 * (size_t)(done + i), &tok);
            buf[i] = (int32_t)tok;
        }
        rc = ampk_prefill(m, buf, chunk, &e);
        done += chunk;
    }
    release_handle(slot);
    if (rc != AMPK_OK) return ffi_record_err(rc, &e);
    ffi_clear_err();
    return 0;
}

int32_t ampk_ffi_append(int32_t handle, int32_t token) {
    ampk_model *m = NULL;
    int32_t slot = 0;
    int32_t acq = acquire_handle(handle, &m, &slot);
    if (acq != AMPK_OK) return acq;
    ampk_err e = {0, NULL};
    int rc = ampk_append(m, token, &e);
    release_handle(slot);
    if (rc != AMPK_OK) return ffi_record_err(rc, &e);
    ffi_clear_err();
    return 0;
}

static int32_t run_sample_or_decode(int32_t handle, const ampk_sampling *s, int do_decode) {
    ampk_model *m = NULL;
    int32_t slot = 0;
    int32_t acq = acquire_handle(handle, &m, &slot);
    if (acq != AMPK_OK) return acq;
    int32_t tok = -1;
    ampk_err e = {0, NULL};
    int rc = do_decode ? ampk_decode(m, s, &tok, &e) : ampk_sample(m, s, &tok, &e);
    release_handle(slot);
    if (rc != AMPK_OK) return ffi_record_err(rc, &e);
    ffi_clear_err();
    return tok;
}

int32_t ampk_ffi_sample(int32_t handle, double temp, int32_t top_k, double top_p, double min_p,
                        double rp, uint32_t seed_lo, uint32_t seed_hi) {
    ampk_sampling s = {temp, top_k, top_p, min_p, rp, ((uint64_t)seed_hi << 32) | (uint64_t)seed_lo};
    return run_sample_or_decode(handle, &s, 0);
}

int32_t ampk_ffi_decode(int32_t handle, double temp, int32_t top_k, double top_p, double min_p,
                        double rp, uint32_t seed_lo, uint32_t seed_hi) {
    ampk_sampling s = {temp, top_k, top_p, min_p, rp, ((uint64_t)seed_hi << 32) | (uint64_t)seed_lo};
    return run_sample_or_decode(handle, &s, 1);
}

static float ffi_f32_from_bits(uint32_t u) {
    float f = 0.0f;
    AMPK_MEMCPY(&f, &u, sizeof(f));
    return f;
}

int32_t ampk_ffi_sample_bits(int32_t handle, uint32_t temp_b, int32_t top_k, uint32_t top_p_b,
                             uint32_t min_p_b, uint32_t rp_b, uint32_t seed_lo, uint32_t seed_hi) {
    ampk_sampling s = {(double)ffi_f32_from_bits(temp_b), top_k, (double)ffi_f32_from_bits(top_p_b),
                       (double)ffi_f32_from_bits(min_p_b), (double)ffi_f32_from_bits(rp_b),
                       ((uint64_t)seed_hi << 32) | (uint64_t)seed_lo};
    return run_sample_or_decode(handle, &s, 0);
}

int32_t ampk_ffi_decode_bits(int32_t handle, uint32_t temp_b, int32_t top_k, uint32_t top_p_b,
                             uint32_t min_p_b, uint32_t rp_b, uint32_t seed_lo, uint32_t seed_hi) {
    ampk_sampling s = {(double)ffi_f32_from_bits(temp_b), top_k, (double)ffi_f32_from_bits(top_p_b),
                       (double)ffi_f32_from_bits(min_p_b), (double)ffi_f32_from_bits(rp_b),
                       ((uint64_t)seed_hi << 32) | (uint64_t)seed_lo};
    return run_sample_or_decode(handle, &s, 1);
}

int32_t ampk_ffi_reset(int32_t handle, int32_t keep_pos) {
    ampk_model *m = NULL;
    int32_t slot = 0;
    int32_t acq = acquire_handle(handle, &m, &slot);
    if (acq != AMPK_OK) return acq;
    ampk_err e = {0, NULL};
    int rc = ampk_reset(m, keep_pos, &e);
    release_handle(slot);
    if (rc != AMPK_OK) return ffi_record_err(rc, &e);
    ffi_clear_err();
    return 0;
}

int32_t ampk_ffi_vocab(int32_t handle) {
    ampk_model *m = NULL;
    int32_t slot = 0;
    int32_t acq = acquire_handle(handle, &m, &slot);
    if (acq != AMPK_OK) return 0;
    int32_t v = 0;
    (void)ampk_logits(m, &v);
    release_handle(slot);
    ffi_clear_err();
    return v;
}

int64_t ampk_ffi_logit_bits(int32_t handle, int32_t idx) {
    ampk_model *m = NULL;
    int32_t slot = 0;
    int32_t acq = acquire_handle(handle, &m, &slot);
    if (acq != AMPK_OK) return (int64_t)acq;
    int32_t v = 0;
    const float *lg = ampk_logits(m, &v);
    if (!lg || idx < 0 || idx >= v) {
        release_handle(slot);
        return (int64_t)ffi_record_msg(AMPK_ERR_ARG, "logits unavailable or index out of range");
    }
    uint32_t bits = ampk_f32_bits(lg[idx]);
    release_handle(slot);
    ffi_clear_err();
    return (int64_t)bits;
}

int32_t ampk_ffi_token_len(int32_t handle, int32_t token) {
    ampk_model *m = NULL;
    int32_t slot = 0;
    int32_t acq = acquire_handle(handle, &m, &slot);
    if (acq != AMPK_OK) return acq;
    const uint8_t *b = NULL;
    size_t n = 0u;
    int rc = ampk_token_bytes(m, token, &b, &n);
    release_handle(slot);
    if (rc != AMPK_OK) return ffi_record_msg(rc, "invalid token id or missing tokenizer");
    ffi_clear_err();
    return (int32_t)n;
}

int32_t ampk_ffi_token_byte(int32_t handle, int32_t token, int32_t idx) {
    ampk_model *m = NULL;
    int32_t slot = 0;
    int32_t acq = acquire_handle(handle, &m, &slot);
    if (acq != AMPK_OK) return acq;
    const uint8_t *b = NULL;
    size_t n = 0u;
    int rc = ampk_token_bytes(m, token, &b, &n);
    int32_t out = (rc == AMPK_OK && idx >= 0 && (size_t)idx < n) ? (int32_t)b[idx] : -1;
    release_handle(slot);
    if (out < 0) return ffi_record_msg(rc == AMPK_OK ? AMPK_ERR_ARG : rc, "token byte index out of range");
    ffi_clear_err();
    return out;
}
