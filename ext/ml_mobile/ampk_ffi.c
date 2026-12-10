/* AMPK small-integer handle FFI shim for Alien's lib/ml_mobile/rt.aln (docs/ALIEN-ML-MOBILE-DESIGN.md,
 * Section 7.10). Encodes handles as `(generation << 7) | (slot + 1)` over a 64-slot table with
 * per-slot busy tracking and non-wrapping retired generations so stale handles (ABA) and concurrent
 * close/use on the same handle fail closed with -AMPK_ERR_ARG (zero UAF, zero raw pointers).
 * Note: freestanding/wasm32 builds omit pthreads and require single-threaded host access. Cold (-Os). */
#define _DARWIN_C_SOURCE 1
#define _DEFAULT_SOURCE
#define _POSIX_C_SOURCE 200809L

#include "ampk_rt_internal.h"

/* Compile-time ABI layout lock for ampk_open_opts (Bounded-FTZ Addendum Section 2). */
#if defined(__wasm__) || (UINTPTR_MAX == 0xFFFFFFFFu)
_Static_assert(sizeof(ampk_open_opts) == 56u, "ampk_open_opts ILP32/wasm32 size mismatch");
_Static_assert(offsetof(ampk_open_opts, force_tier) == 44u, "force_tier ILP32/wasm32 offset mismatch");
_Static_assert(offsetof(ampk_open_opts, metal_profile_policy) == 48u, "metal_profile_policy ILP32/wasm32 offset mismatch");
#else
_Static_assert(sizeof(ampk_open_opts) == 64u, "ampk_open_opts LP64 size mismatch");
_Static_assert(offsetof(ampk_open_opts, force_tier) == 48u, "force_tier LP64 offset mismatch");
_Static_assert(offsetof(ampk_open_opts, metal_profile_policy) == 56u, "metal_profile_policy LP64 offset mismatch");
#endif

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
    uint32_t retired;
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

/* Pure integer IEEE-754 binary32 -> binary64 widening (never executes FP instructions or touches MXCSR/FPCR). */
static double ffi_f32_bits_to_f64_pure(uint32_t u) {
    uint64_t sign = (uint64_t)(u >> 31) << 63;
    uint32_t exp = (u >> 23) & 0xFFu;
    uint32_t frac = u & 0x7FFFFFu;
    uint64_t bits64 = 0u;
    if (exp == 0u) {
        if (frac == 0u) {
            bits64 = sign;
        } else {
            uint32_t e = 1023u - 126u;
            while ((frac & 0x800000u) == 0u) {
                frac <<= 1;
                e--;
            }
            frac &= 0x7FFFFFu;
            bits64 = sign | ((uint64_t)e << 52) | ((uint64_t)frac << 29);
        }
    } else if (exp == 0xFFu) {
        if (frac == 0u) bits64 = sign | (0x7FFull << 52);
        else bits64 = sign | (0x7FFull << 52) | (1ull << 51) | ((uint64_t)frac << 29);
    } else {
        bits64 = sign | ((uint64_t)(exp + (1023u - 127u)) << 52) | ((uint64_t)frac << 29);
    }
    double d = 0.0;
    AMPK_MEMCPY(&d, &bits64, sizeof(d));
    return d;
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

int32_t ampk_ffi_set_arg_err(void) { return ffi_record_msg(AMPK_ERR_ARG, "argument out of range"); }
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
        if (!g_slots[i].model && g_slots[i].busy == 0u && g_slots[i].retired == 0u) {
            if (g_slots[i].gen == 0u) g_slots[i].gen = 1u;
            g_slots[i].model = m;
            handle = (int32_t)((g_slots[i].gen << 7) | (i + 1u));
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
    if (s->gen >= AMPK_FFI_GEN_MAX) s->retired = 1u;
    else s->gen++;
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

static int hex_tok_iter(const void *ctx, uint32_t idx, int32_t *out) {
    const char *hex = (const char *)ctx;
    uint32_t v = 0u;
    if (!parse_hex_u32(hex + 8u * (size_t)idx, &v) || v > 0x7FFFFFFFu) return 0;
    *out = (int32_t)v;
    return 1;
}

/* Single-transaction atomic prefill of arbitrary `count` tokens (1..131072) via ampk_prefill_iter:
 * validates entire hex string + length + vocab upfront, runs terminal LOGITS only on the final chunk. */
int32_t ampk_ffi_prefill_hex(int32_t handle, const char *hex, int32_t count) {
    if (!hex || count <= 0 || count > 131072) return ffi_record_msg(AMPK_ERR_ARG, "invalid prefill arguments");
    ampk_model *m = NULL;
    int32_t slot = 0;
    int32_t acq = acquire_handle(handle, &m, &slot);
    if (acq != AMPK_OK) return acq;
    for (int32_t i = 0; i < count; i++) {
        uint32_t tok = 0u;
        if (!parse_hex_u32(hex + 8 * (size_t)i, &tok)) {
            release_handle(slot);
            return ffi_record_msg(AMPK_ERR_ARG, "invalid hex token in prefill");
        }
    }
    if (hex[8 * (size_t)count] != '\0') {
        release_handle(slot);
        return ffi_record_msg(AMPK_ERR_ARG, "prefill hex length mismatch");
    }
    ampk_err e = {0, NULL};
    int rc = ampk_prefill_iter(m, count, hex_tok_iter, hex, &e);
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

static int32_t run_sample_or_decode_bits(int32_t handle, uint32_t temp_b, int32_t top_k, uint32_t top_p_b,
                                         uint32_t min_p_b, uint32_t rp_b, uint32_t seed_lo, uint32_t seed_hi,
                                         int do_decode) {
    ampk_sampling s = {ffi_f32_bits_to_f64_pure(temp_b), top_k, ffi_f32_bits_to_f64_pure(top_p_b),
                       ffi_f32_bits_to_f64_pure(min_p_b), ffi_f32_bits_to_f64_pure(rp_b),
                       ((uint64_t)seed_hi << 32) | (uint64_t)seed_lo};
    return run_sample_or_decode(handle, &s, do_decode);
}

int32_t ampk_ffi_sample_bits(int32_t handle, uint32_t temp_b, int32_t top_k, uint32_t top_p_b,
                             uint32_t min_p_b, uint32_t rp_b, uint32_t seed_lo, uint32_t seed_hi) {
    return run_sample_or_decode_bits(handle, temp_b, top_k, top_p_b, min_p_b, rp_b, seed_lo, seed_hi, 0);
}

int32_t ampk_ffi_decode_bits(int32_t handle, uint32_t temp_b, int32_t top_k, uint32_t top_p_b,
                             uint32_t min_p_b, uint32_t rp_b, uint32_t seed_lo, uint32_t seed_hi) {
    return run_sample_or_decode_bits(handle, temp_b, top_k, top_p_b, min_p_b, rp_b, seed_lo, seed_hi, 1);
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

static int32_t ffi_token_query(int32_t handle, int32_t token, int32_t idx, int want_byte) {
    ampk_model *m = NULL;
    int32_t slot = 0;
    int32_t acq = acquire_handle(handle, &m, &slot);
    if (acq != AMPK_OK) return acq;
    const uint8_t *b = NULL;
    size_t n = 0u;
    int rc = ampk_token_bytes(m, token, &b, &n);
    int32_t out = -1;
    if (rc == AMPK_OK) {
        if (!want_byte) out = (int32_t)n;
        else if (idx >= 0 && (size_t)idx < n) out = (int32_t)b[idx];
    }
    release_handle(slot);
    if (out < 0) {
        return ffi_record_msg(rc == AMPK_OK ? AMPK_ERR_ARG : rc,
                              want_byte ? "token byte index out of range"
                                        : "invalid token id or missing tokenizer");
    }
    ffi_clear_err();
    return out;
}

int32_t ampk_ffi_token_len(int32_t handle, int32_t token) {
    return ffi_token_query(handle, token, 0, 0);
}

int32_t ampk_ffi_token_byte(int32_t handle, int32_t token, int32_t idx) {
    return ffi_token_query(handle, token, idx, 1);
}

/* Tokenize a NUL-free UTF-8 string into m->r0_bounce (up to 16,384 tokens); returns count >= 0 or -err. */
int32_t ampk_ffi_tokenize_utf8(int32_t handle, const char *text, int32_t len, uint32_t flags) {
    ampk_model *m = NULL;
    int32_t slot = 0;
    int32_t acq = acquire_handle(handle, &m, &slot);
    if (acq != AMPK_OK) return acq;
    if (len < 0 || (len > 0 && !text)) {
        m->ffi_tok_count = 0;
        release_handle(slot);
        return ffi_record_msg(AMPK_ERR_ARG, "invalid tokenize text length");
    }
    if (!m->r0_bounce) {
        m->ffi_tok_count = 0;
        release_handle(slot);
        return ffi_record_msg(AMPK_ERR_BACKEND, "bounce buffer unavailable");
    }
    int32_t n = 0;
    ampk_err e = {0, NULL};
    int32_t cap = (int32_t)(AMPK_BOUNCE_BYTES / sizeof(int32_t));
    int rc = ampk_tokenize(m, (const uint8_t *)text, (size_t)len, flags,
                           (int32_t *)(void *)m->r0_bounce, cap, &n, &e);
    m->ffi_tok_count = (rc == AMPK_OK) ? n : 0;
    release_handle(slot);
    if (rc != AMPK_OK) return ffi_record_err(rc, &e);
    ffi_clear_err();
    return n;
}

/* Read token id idx (0 <= idx < ffi_tok_count) from the last ampk_ffi_tokenize_utf8 call. */
int32_t ampk_ffi_tok_out(int32_t handle, int32_t idx) {
    ampk_model *m = NULL;
    int32_t slot = 0;
    int32_t acq = acquire_handle(handle, &m, &slot);
    if (acq != AMPK_OK) return acq;
    if (!m->r0_bounce || idx < 0 || idx >= m->ffi_tok_count) {
        release_handle(slot);
        return ffi_record_msg(AMPK_ERR_ARG, "tokenize output index out of range");
    }
    int32_t tok = ((const int32_t *)(const void *)m->r0_bounce)[idx];
    release_handle(slot);
    ffi_clear_err();
    return tok;
}

/* Encode Whisper 16 kHz PCM samples supplied as packed lowercase/uppercase hex binary32 bit patterns
 * (8 hex chars per sample, zero malloc: validates full hex string upfront, decodes into PCM_IN). */
int32_t ampk_ffi_audio_encode_hex(int32_t handle, const char *hex, int32_t n_samples) {
    ampk_model *m = NULL;
    int32_t slot = 0;
    int32_t acq = acquire_handle(handle, &m, &slot);
    if (acq != AMPK_OK) return acq;
    if (ampk_meta32(&m->pi, AMPK_M_MODEL_KIND) != AMPK_KIND_WHISPER || !m->role_ptr[AMPK_ROLE_PCM_IN]) {
        release_handle(slot);
        return ffi_record_msg(AMPK_ERR_UNSUPPORTED, "model lacks Whisper AUDIO_ENCODE program");
    }
    uint32_t win = ampk_meta32(&m->pi, AMPK_M_AUDIO_WINDOW);
    if (!hex || n_samples <= 0 || (uint32_t)n_samples > win) {
        release_handle(slot);
        return ffi_record_msg(AMPK_ERR_ARG, "invalid PCM input or sample count");
    }
    for (int32_t i = 0; i < n_samples; i++) {
        uint32_t bits = 0u;
        if (!parse_hex_u32(hex + 8u * (size_t)i, &bits)) {
            release_handle(slot);
            return ffi_record_msg(AMPK_ERR_ARG, "invalid hex sample in audio_encode");
        }
    }
    if (hex[8u * (size_t)n_samples] != '\0') {
        release_handle(slot);
        return ffi_record_msg(AMPK_ERR_ARG, "audio_encode hex length mismatch");
    }
    float *pcm_dst = (float *)(void *)m->role_ptr[AMPK_ROLE_PCM_IN];
    for (int32_t i = 0; i < n_samples; i++) {
        uint32_t bits = 0u;
        (void)parse_hex_u32(hex + 8u * (size_t)i, &bits);
        pcm_dst[i] = ampk_bits_f32(bits);
    }
    ampk_err e = {0, NULL};
    int rc = ampk_audio_encode(m, pcm_dst, n_samples, &e);
    release_handle(slot);
    if (rc != AMPK_OK) return ffi_record_err(rc, &e);
    ffi_clear_err();
    return 0;
}

/* Run one 512-sample Silero VAD v5 step from 4,096-char hex binary32 PCM; returns unsigned f32 bits
 * (0..0xFFFFFFFF) of speech probability on success, or -err_code < 0 on failure. */
int64_t ampk_ffi_vad_step_hex(int32_t handle, const char *hex) {
    ampk_model *m = NULL;
    int32_t slot = 0;
    int32_t acq = acquire_handle(handle, &m, &slot);
    if (acq != AMPK_OK) return (int64_t)acq;
    if (ampk_meta32(&m->pi, AMPK_M_MODEL_KIND) != AMPK_KIND_VAD) {
        release_handle(slot);
        return (int64_t)ffi_record_msg(AMPK_ERR_UNSUPPORTED, "model lacks VAD_STEP program");
    }
    if (!hex) {
        release_handle(slot);
        return (int64_t)ffi_record_msg(AMPK_ERR_ARG, "null VAD PCM hex");
    }
    float pcm[512];
    for (uint32_t i = 0u; i < 512u; i++) {
        uint32_t bits = 0u;
        if (!parse_hex_u32(hex + 8u * (size_t)i, &bits)) {
            release_handle(slot);
            return (int64_t)ffi_record_msg(AMPK_ERR_ARG, "invalid hex sample in vad_step");
        }
        pcm[i] = ampk_bits_f32(bits);
    }
    if (hex[8u * 512u] != '\0') {
        release_handle(slot);
        return (int64_t)ffi_record_msg(AMPK_ERR_ARG, "vad_step hex length mismatch");
    }
    float prob = 0.0f;
    ampk_err e = {0, NULL};
    int rc = ampk_vad_step(m, pcm, &prob, &e);
    release_handle(slot);
    if (rc != AMPK_OK) return (int64_t)ffi_record_err(rc, &e);
    ffi_clear_err();
    return (int64_t)ampk_f32_bits(prob);
}

/* Reset Silero VAD v5 recurrent state; returns 0 on success or -err_code < 0 on failure. */
int32_t ampk_ffi_vad_reset(int32_t handle) {
    ampk_model *m = NULL;
    int32_t slot = 0;
    int32_t acq = acquire_handle(handle, &m, &slot);
    if (acq != AMPK_OK) return acq;
    ampk_err e = {0, NULL};
    int rc = ampk_vad_reset(m, &e);
    release_handle(slot);
    if (rc != AMPK_OK) return ffi_record_err(rc, &e);
    ffi_clear_err();
    return 0;
}

/* Row provider over a validated packed hex RGB8 image (6 hex chars per pixel, rows 6 * w chars apart): decodes
 * row y into the vision workspace's row buffer, so the FFI embeds without any allocation. */
typedef struct {
    const char *hex;
    uint32_t w;
} ffi_hex_rows;

static const uint8_t *ffi_hex_row(void *ctx, uint32_t y, uint8_t *scratch) {
    const ffi_hex_rows *r = (const ffi_hex_rows *)ctx;
    const uint8_t *p = (const uint8_t *)r->hex + 6ull * r->w * y;
    for (uint32_t i = 0u; i < 3u * r->w; i++) {
        int hi = hex_nibble(p[2u * i]), lo = hex_nibble(p[2u * i + 1u]);
        if (hi < 0 || lo < 0) return NULL;
        scratch[i] = (uint8_t)((hi << 4) | lo);
    }
    return scratch;
}

/* Validate that model m is a vision model with IMAGE_ENCODE and roles (Section 7.2). */
static int32_t ffi_image_kind_ok(const ampk_model *m) {
    if (ampk_meta32(&m->pi, AMPK_M_MODEL_KIND) != AMPK_KIND_VISION || m->image_op_count == 0u ||
        !m->role_ptr[AMPK_ROLE_RGB_IN] || !m->role_ptr[AMPK_ROLE_EMBEDDING_OUT] || m->lay.vis_ws_size == 0u) {
        return ffi_record_msg(AMPK_ERR_UNSUPPORTED, "model lacks vision IMAGE_ENCODE program");
    }
    return AMPK_OK;
}

/* Validate an image-embed request before anything changes (Section 7.2): a non-vision model is
 * AMPK_ERR_UNSUPPORTED, then the size, the hex digits and the exact length are AMPK_ERR_ARG. */
static int32_t ffi_image_precheck(const ampk_model *m, const char *hex, int32_t w, int32_t h) {
    int32_t kind_rc = ffi_image_kind_ok(m);
    if (kind_rc != AMPK_OK) return kind_rc;
    if (!hex || w < 1 || h < 1 || w > (int32_t)AMPK_VIS_MAX_EDGE || h > (int32_t)AMPK_VIS_MAX_EDGE) {
        return ffi_record_msg(AMPK_ERR_ARG, "invalid image size or null hex");
    }
    uint64_t nch = 6ull * (uint32_t)w * (uint32_t)h;
    for (uint64_t i = 0u; i < nch; i++) {
        if (hex_nibble((uint8_t)hex[i]) < 0) return ffi_record_msg(AMPK_ERR_ARG, "invalid or short hex image");
    }
    if (hex[nch] != '\0') return ffi_record_msg(AMPK_ERR_ARG, "image hex length mismatch");
    return AMPK_OK;
}

/* Embed a tightly packed w x h RGB8 image supplied as 6 * w * h hex chars (validated upfront, exact length);
 * returns the embedding dimension (read it with ampk_ffi_embed_bits) or -err_code < 0. A rejected request
 * (UNSUPPORTED or ARG) keeps the previous embedding readable; only a failure after execution starts, which zeroes
 * EMBEDDING_OUT, invalidates it. */
int32_t ampk_ffi_image_embed_hex(int32_t handle, const char *hex, int32_t w, int32_t h) {
    ampk_model *m = NULL;
    int32_t slot = 0;
    int32_t acq = acquire_handle(handle, &m, &slot);
    if (acq != AMPK_OK) return acq;
    int32_t pre = ffi_image_precheck(m, hex, w, h);
    if (pre != AMPK_OK) {
        release_handle(slot);
        return pre;
    }
    ffi_hex_rows rows = {hex, (uint32_t)w};
    const float *emb = NULL;
    int32_t dim = 0;
    ampk_err e = {0, NULL};
    int rc = ampk_image_embed_rows(m, ffi_hex_row, &rows, w, h, &emb, &dim, &e);
    m->ffi_emb_dim = (rc == AMPK_OK) ? dim : 0;
    release_handle(slot);
    if (rc != AMPK_OK) return ffi_record_err(rc, &e);
    ffi_clear_err();
    return dim;
}

/* Embed a tightly packed w x h RGB8 image from raw bytes (exact length 3 * w * h, embedded 0x00 bytes safe,
 * up to 4096 x 4096 = 50,331,648 B with zero hex expansion). Non-vision models fail AMPK_ERR_UNSUPPORTED
 * before argument checks; rejected requests keep m->ffi_emb_dim and EMBEDDING_OUT intact. */
int32_t ampk_ffi_image_embed_raw(int32_t handle, const uint8_t *rgb, int64_t byte_len, int32_t w, int32_t h) {
    ampk_model *m = NULL;
    int32_t slot = 0;
    int32_t acq = acquire_handle(handle, &m, &slot);
    if (acq != AMPK_OK) return acq;
    int32_t kind_rc = ffi_image_kind_ok(m);
    if (kind_rc != AMPK_OK) {
        release_handle(slot);
        return kind_rc;
    }
    if (!rgb || w < 1 || h < 1 || w > (int32_t)AMPK_VIS_MAX_EDGE || h > (int32_t)AMPK_VIS_MAX_EDGE ||
        byte_len != (int64_t)(3ull * (uint32_t)w * (uint32_t)h)) {
        release_handle(slot);
        return ffi_record_msg(AMPK_ERR_ARG, "invalid image size, null buffer, or length mismatch");
    }
    const float *emb = NULL;
    int32_t dim = 0;
    ampk_err e = {0, NULL};
    int rc = ampk_image_embed(m, rgb, (size_t)byte_len, w, h, 3 * w, &emb, &dim, &e);
    m->ffi_emb_dim = (rc == AMPK_OK) ? dim : 0;
    release_handle(slot);
    if (rc != AMPK_OK) return ffi_record_err(rc, &e);
    ffi_clear_err();
    return dim;
}

/* Raw unsigned binary32 bits (0..0xFFFFFFFF) of embedding value idx of the last successful image embed. */
int64_t ampk_ffi_embed_bits(int32_t handle, int32_t idx) {
    ampk_model *m = NULL;
    int32_t slot = 0;
    int32_t acq = acquire_handle(handle, &m, &slot);
    if (acq != AMPK_OK) return (int64_t)acq;
    if (idx < 0 || idx >= m->ffi_emb_dim || !m->role_ptr[AMPK_ROLE_EMBEDDING_OUT]) {
        release_handle(slot);
        return (int64_t)ffi_record_msg(AMPK_ERR_ARG, "embedding index out of range");
    }
    float v = ((const float *)(const void *)m->role_ptr[AMPK_ROLE_EMBEDDING_OUT])[idx];
    release_handle(slot);
    ffi_clear_err();
    return (int64_t)ampk_f32_bits(v);
}
