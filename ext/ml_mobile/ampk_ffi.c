/* AMPK small-integer handle FFI shim for Alien's lib/ml_mobile/rt.aln (docs/ALIEN-ML-MOBILE-DESIGN.md,
 * Section 7.10). Encodes handles as `(generation << 7) | (slot + 1)` over a 64-slot table with
 * per-slot busy tracking and non-wrapping retired generations so stale handles (ABA) and concurrent
 * close/use on the same handle fail closed with -AMPK_ERR_ARG (zero UAF, zero raw pointers).
 * Note: freestanding/wasm32 builds omit pthreads and require single-threaded host access. Cold (-Os). */
#define _DARWIN_C_SOURCE 1
#define _DEFAULT_SOURCE
#define _POSIX_C_SOURCE 200809L

#include "ampk_rt_internal.h"

#if defined(__clang__) && !defined(__wasm__)
#pragma clang attribute push (__attribute__((minsize)), apply_to = function)
#endif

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

#if defined(__STDC_HOSTED__) && __STDC_HOSTED__ == 1 && !defined(AMPK_FREESTANDING) && !defined(__wasm__)
#if defined(__has_include)
#if __has_include(<pthread.h>)
#define AMPK_FFI_HOSTED 1
#endif
#else
#define AMPK_FFI_HOSTED 1
#endif
#endif

#if defined(__GNUC__) || defined(__clang__)
#define FFI_NOINLINE static __attribute__((noinline))
#else
#define FFI_NOINLINE static
#endif

#if defined(AMPK_FFI_HOSTED)
#include <pthread.h>
static pthread_mutex_t g_ffi_mu = PTHREAD_MUTEX_INITIALIZER;
static _Thread_local int32_t g_last_err_code = 0;
static _Thread_local const char *g_last_err_msg = "";
static _Thread_local int32_t g_last_err_len = 0;
#define FFI_LOCK() pthread_mutex_lock(&g_ffi_mu)
#define FFI_UNLOCK() pthread_mutex_unlock(&g_ffi_mu)
#else
static int32_t g_last_err_code = 0;
static const char *g_last_err_msg = "";
static int32_t g_last_err_len = 0;
#define FFI_LOCK() ((void)0)
#define FFI_UNLOCK() ((void)0)
#endif

/* Shared O(1)-query error state (identical across native & Wasm32; caches bounded length on write). */
FFI_NOINLINE int32_t ffi_record_msg(int rc, const char *msg) {
    const char *s = msg ? msg : "";
    int32_t n = 0;
    while (n < 256 && s[n] != '\0') n++;
    g_last_err_code = (int32_t)rc;
    g_last_err_msg = s;
    g_last_err_len = n;
    return -(int32_t)rc;
}

int32_t ampk_ffi_set_arg_err(void) { return ffi_record_msg(AMPK_ERR_ARG, "argument out of range"); }
int32_t ampk_ffi_last_err(void) { return g_last_err_code; }
int32_t ampk_ffi_last_err_len(void) { return g_last_err_len; }
int32_t ampk_ffi_last_err_byte(int32_t idx) {
    return (idx >= 0 && idx < g_last_err_len) ? (int32_t)(uint8_t)g_last_err_msg[idx] : -1;
}

#if !defined(__wasm__)
static void ffi_clear_err(void) { g_last_err_code = 0; g_last_err_msg = ""; g_last_err_len = 0; }
#define AMPK_FFI_MAX_HANDLES 64
#define AMPK_FFI_GEN_MAX 0x00FFFFFFu

typedef struct { ampk_model *model; uint32_t gen, busy, retired; } ffi_slot;

static ffi_slot g_slots[AMPK_FFI_MAX_HANDLES];

/* Compile-time ABI pins for Wave E3 freestanding Typed Alien-S leaves in lib/ml_mobile_host_native.aln. */
#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__)
_Static_assert(__BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__, "ml_mobile_host_native.aln assumes little-endian");
#endif
_Static_assert(sizeof(void *) == 8u && sizeof(ffi_slot) == 24u &&
               offsetof(ffi_slot, model) == 0u && offsetof(ffi_slot, gen) == 8u &&
               offsetof(ffi_slot, busy) == 12u && offsetof(ffi_slot, retired) == 16u &&
               sizeof(((ffi_slot *)0)->gen) == 4u && sizeof(((ffi_slot *)0)->busy) == 4u &&
               sizeof(((ffi_slot *)0)->retired) == 4u && sizeof(ampk_sampling) == 48u &&
               offsetof(ampk_sampling, temperature) == 0u && offsetof(ampk_sampling, top_k) == 8u &&
               offsetof(ampk_sampling, top_p) == 16u && offsetof(ampk_sampling, min_p) == 24u &&
               offsetof(ampk_sampling, repetition_penalty) == 32u && offsetof(ampk_sampling, seed) == 40u &&
               sizeof(((ampk_sampling *)0)->temperature) == 8u && sizeof(((ampk_sampling *)0)->top_k) == 4u &&
               sizeof(((ampk_sampling *)0)->top_p) == 8u && sizeof(((ampk_sampling *)0)->min_p) == 8u &&
               sizeof(((ampk_sampling *)0)->repetition_penalty) == 8u && sizeof(((ampk_sampling *)0)->seed) == 8u &&
               AMPK_FFI_GEN_MAX == 16777215u && AMPK_VIS_MAX_EDGE == 4096u,
               "ml_mobile_host_native.aln FFI ABI pin");

static int32_t ffi_record_err(int rc, const ampk_err *e) {
    return ffi_record_msg(rc, (e && e->message) ? e->message : "");
}

FFI_NOINLINE int64_t ffi_finish64(int32_t slot, int rc, const ampk_err *e, int64_t ok_val) {
    FFI_LOCK(); g_slots[slot].busy = 0u; FFI_UNLOCK();
    if (rc != AMPK_OK) return (int64_t)ffi_record_err(rc, e);
    ffi_clear_err();
    return ok_val;
}

static inline int32_t ffi_finish(int32_t slot, int rc, const ampk_err *e, int32_t ok_val) {
    return (int32_t)ffi_finish64(slot, rc, e, (int64_t)ok_val);
}

FFI_NOINLINE int32_t ffi_release_msg(int32_t slot, int rc, const char *msg) {
    FFI_LOCK(); g_slots[slot].busy = 0u; FFI_UNLOCK();
    return ffi_record_msg(rc, msg);
}

/* Decode `(gen << 7) | (slot + 1)` and lock/acquire or close the slot via host_e3_native.o. */
FFI_NOINLINE int32_t slot_lookup_op(int32_t h, int do_close, ampk_model **out_m, int32_t *out_slot) {
    uint64_t out16[2] = {0u, 0u};
    FFI_LOCK();
    int64_t st = ampk_ffi_e3_slot_op(g_slots, (int64_t)sizeof(g_slots), out16, 16, (int64_t)h, do_close ? 2 : 1);
    FFI_UNLOCK();
    if (st == 1) return ffi_record_msg(AMPK_ERR_ARG, "invalid handle");
    if (st == 2) return ffi_record_msg(AMPK_ERR_ARG, "closed or stale handle");
    if (st == 3)
        return ffi_record_msg(AMPK_ERR_ARG, do_close ? "cannot close handle while call is in flight"
                                                     : "handle busy in concurrent call");
    *out_m = (ampk_model *)(uintptr_t)out16[0];
    if (!do_close && out_slot) *out_slot = (int32_t)out16[1];
    return AMPK_OK;
}

static inline int32_t acquire_handle(int32_t h, ampk_model **out_m, int32_t *out_slot) {
    return slot_lookup_op(h, 0, out_m, out_slot);
}

int32_t ampk_ffi_open(const char *path, uint32_t weights_mode, uint32_t max_ctx, uint32_t threads,
                      uint64_t memory_ceiling, uint32_t disable_avail) {
    ampk_open_opts opts; AMPK_MEMSET(&opts, 0, sizeof(opts));
    opts.weights = weights_mode; opts.max_ctx = max_ctx; opts.threads = threads;
    opts.memory_ceiling = memory_ceiling; opts.disable_avail_check = disable_avail;
    ampk_model *m = NULL; ampk_err e = {0, NULL};
    int rc = ampk_open_path(path, &opts, &m, &e);
    if (rc != AMPK_OK) return ffi_record_err(rc, &e);
    FFI_LOCK();
    int32_t handle = (int32_t)ampk_ffi_e3_slot_op(g_slots, (int64_t)sizeof(g_slots), NULL, 0,
                                                  (int64_t)(uintptr_t)m, 0);
    FFI_UNLOCK();
    if (handle == 0) { ampk_close(m); return ffi_record_msg(AMPK_ERR_MEMORY, "FFI handle table full"); }
    ffi_clear_err(); return handle;
}

int32_t ampk_ffi_close(int32_t handle) {
    ampk_model *m = NULL;
    int32_t acq = slot_lookup_op(handle, 1, &m, NULL);
    if (acq != AMPK_OK) return acq;
    ampk_close(m); ffi_clear_err(); return 0;
}

/* Validate exact 8*count hex digits + NUL via host_e3_native.o; decode dst only after full validation. */
FFI_NOINLINE const char *ffi_check_hex_u32s(const char *hex, int32_t count, float *dst,
                                            const char *bad_msg, const char *len_msg) {
    int64_t rc = ampk_ffi_e3_hex_op(hex, 8 * (int64_t)count + 1, dst, dst ? 4 * (int64_t)count : 0, (int64_t)count, 1);
    return (rc == 0) ? NULL : (rc == 2 ? len_msg : bad_msg);
}

static int hex_tok_iter(const void *ctx, uint32_t idx, int32_t *out) {
    int64_t v = ampk_ffi_e3_hex_op(ctx, 8 * ((int64_t)idx + 1), NULL, 0, (int64_t)idx, 2);
    if (v < 0) return 0;
    *out = (int32_t)v; return 1;
}

/* Single-transaction atomic prefill of arbitrary `count` tokens (1..131072) via ampk_prefill_iter. */
int32_t ampk_ffi_prefill_hex(int32_t handle, const char *hex, int32_t count) {
    if (!hex || count <= 0 || count > 131072) return ffi_record_msg(AMPK_ERR_ARG, "invalid prefill arguments");
    ampk_model *m = NULL; int32_t slot = 0, acq = acquire_handle(handle, &m, &slot);
    if (acq != AMPK_OK) return acq;
    const char *herr = ffi_check_hex_u32s(hex, count, NULL, "invalid hex token in prefill",
                                          "prefill hex length mismatch");
    if (herr) return ffi_release_msg(slot, AMPK_ERR_ARG, herr);
    ampk_err e = {0, NULL};
    return ffi_finish(slot, ampk_prefill_iter(m, count, hex_tok_iter, hex, &e), &e, 0);
}

FFI_NOINLINE int32_t ffi_simple_op(int32_t handle, int op, int32_t arg) {
    ampk_model *m = NULL; int32_t slot = 0, acq = acquire_handle(handle, &m, &slot);
    if (acq != AMPK_OK) return acq;
    ampk_err e = {0, NULL};
    int rc = (op == 0) ? ampk_append(m, arg, &e) : (op == 1) ? ampk_reset(m, arg, &e) : ampk_vad_reset(m, &e);
    return ffi_finish(slot, rc, &e, 0);
}

int32_t ampk_ffi_append(int32_t handle, int32_t token) { return ffi_simple_op(handle, 0, token); }
int32_t ampk_ffi_reset(int32_t handle, int32_t keep_pos) { return ffi_simple_op(handle, 1, keep_pos); }
/* Reset Silero VAD v5 recurrent state; returns 0 on success or -err_code < 0 on failure. */
int32_t ampk_ffi_vad_reset(int32_t handle) { return ffi_simple_op(handle, 2, 0); }

static int32_t run_sample_or_decode(int32_t handle, const ampk_sampling *s, int do_decode) {
    ampk_model *m = NULL; int32_t slot = 0, tok = -1, acq = acquire_handle(handle, &m, &slot);
    if (acq != AMPK_OK) return acq;
    ampk_err e = {0, NULL};
    int rc = do_decode ? ampk_decode(m, s, &tok, &e) : ampk_sample(m, s, &tok, &e);
    return ffi_finish(slot, rc, &e, tok);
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

FFI_NOINLINE int32_t run_sample_or_decode_bits(int32_t handle, uint32_t temp_b, int32_t top_k, uint32_t top_p_b,
                                               uint32_t min_p_b, uint32_t rp_b, uint32_t seed_lo, uint32_t seed_hi,
                                               int do_decode) {
    uint32_t in28[7] = {temp_b, (uint32_t)top_k, top_p_b, min_p_b, rp_b, seed_lo, seed_hi};
    ampk_sampling s;
    (void)ampk_ffi_e4_sampling_bits(in28, 28, &s, (int64_t)sizeof(s));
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

int32_t ampk_ffi_vocab(int32_t handle) {
    ampk_model *m = NULL; int32_t slot = 0, v = 0;
    if (acquire_handle(handle, &m, &slot) != AMPK_OK) return 0;
    (void)ampk_logits(m, &v);
    return ffi_finish(slot, AMPK_OK, NULL, v);
}

FFI_NOINLINE int64_t ffi_read_f32_bits(int32_t handle, int32_t idx, int is_emb) {
    ampk_model *m = NULL; int32_t slot = 0, lim = 0, acq = acquire_handle(handle, &m, &slot);
    if (acq != AMPK_OK) return (int64_t)acq;
    const void *arr = is_emb ? (const void *)m->role_ptr[AMPK_ROLE_EMBEDDING_OUT] : (const void *)ampk_logits(m, &lim);
    if (is_emb) lim = m->ffi_emb_dim;
    int64_t v = ampk_ffi_e5_tok_slice(arr, (arr && lim > 0) ? 4 * (int64_t)lim : 0, idx, lim, 0, 1);
    if (v < 0)
        return (int64_t)ffi_release_msg(slot, AMPK_ERR_ARG,
                                        is_emb ? "embedding index out of range"
                                               : "logits unavailable or index out of range");
    return ffi_finish64(slot, AMPK_OK, NULL, v);
}

int64_t ampk_ffi_logit_bits(int32_t handle, int32_t idx) { return ffi_read_f32_bits(handle, idx, 0); }
/* Raw unsigned binary32 bits (0..0xFFFFFFFF) of embedding value idx of the last successful image embed. */
int64_t ampk_ffi_embed_bits(int32_t handle, int32_t idx) { return ffi_read_f32_bits(handle, idx, 1); }

static int32_t ffi_token_query(int32_t handle, int32_t token, int32_t idx, int want_byte) {
    ampk_model *m = NULL; int32_t slot = 0, acq = acquire_handle(handle, &m, &slot);
    if (acq != AMPK_OK) return acq;
    const uint8_t *b = NULL; size_t n = 0u;
    int rc = ampk_token_bytes(m, token, &b, &n);
    int64_t out = ampk_ffi_e5_tok_slice(b, (rc == AMPK_OK && b) ? (int64_t)n : 0, idx, want_byte, rc, 0);
    if (out < 0)
        return ffi_release_msg(slot, rc == AMPK_OK ? AMPK_ERR_ARG : rc,
                               want_byte ? "token byte index out of range"
                                         : "invalid token id or missing tokenizer");
    return ffi_finish(slot, AMPK_OK, NULL, (int32_t)out);
}

int32_t ampk_ffi_token_len(int32_t handle, int32_t token) { return ffi_token_query(handle, token, 0, 0); }
int32_t ampk_ffi_token_byte(int32_t handle, int32_t token, int32_t idx) {
    return ffi_token_query(handle, token, idx, 1);
}

/* Tokenize a NUL-free UTF-8 string into m->r0_bounce (up to 16,384 tokens); returns count >= 0 or -err. */
int32_t ampk_ffi_tokenize_utf8(int32_t handle, const char *text, int32_t len, uint32_t flags) {
    ampk_model *m = NULL; int32_t slot = 0, n = 0, acq = acquire_handle(handle, &m, &slot);
    if (acq != AMPK_OK) return acq;
    if (len < 0 || (len > 0 && !text) || !m->r0_bounce) {
        m->ffi_tok_count = 0;
        int bad_len = (len < 0 || (len > 0 && !text));
        return ffi_release_msg(slot, bad_len ? AMPK_ERR_ARG : AMPK_ERR_BACKEND,
                               bad_len ? "invalid tokenize text length" : "bounce buffer unavailable");
    }
    ampk_err e = {0, NULL};
    int rc = ampk_tokenize(m, (const uint8_t *)text, (size_t)len, flags, (int32_t *)(void *)m->r0_bounce,
                           (int32_t)(AMPK_BOUNCE_BYTES / sizeof(int32_t)), &n, &e);
    m->ffi_tok_count = (rc == AMPK_OK) ? n : 0;
    return ffi_finish(slot, rc, &e, n);
}

/* Read token id idx (0 <= idx < ffi_tok_count) from the last ampk_ffi_tokenize_utf8 call. */
int32_t ampk_ffi_tok_out(int32_t handle, int32_t idx) {
    ampk_model *m = NULL; int32_t slot = 0, acq = acquire_handle(handle, &m, &slot);
    if (acq != AMPK_OK) return acq;
    int64_t lim = (m->r0_bounce && m->ffi_tok_count > 0) ? (int64_t)m->ffi_tok_count : 0;
    int64_t v = ampk_ffi_e5_tok_slice(m->r0_bounce, 4 * lim, idx, lim, 0, 1);
    if (v < 0) return ffi_release_msg(slot, AMPK_ERR_ARG, "tokenize output index out of range");
    return ffi_finish(slot, AMPK_OK, NULL, (int32_t)(uint32_t)v);
}

/* Shared hex PCM decode and dispatch body (used with caller-provided buffer so vad_pcm[512] stays VAD-only). */
FFI_NOINLINE int64_t ffi_pcm_hex_run(int32_t slot, ampk_model *m, const char *hex, int32_t n_samples,
                                     float *dst, int is_vad) {
    const char *herr = ffi_check_hex_u32s(hex, n_samples, dst,
                                          is_vad ? "invalid hex sample in vad_step"
                                                 : "invalid hex sample in audio_encode",
                                          is_vad ? "vad_step hex length mismatch"
                                                 : "audio_encode hex length mismatch");
    if (herr) return (int64_t)ffi_release_msg(slot, AMPK_ERR_ARG, herr);
    ampk_err e = {0, NULL}; float prob = 0.0f;
    int rc = is_vad ? ampk_vad_step(m, dst, &prob, &e) : ampk_audio_encode(m, dst, n_samples, &e);
    return ffi_finish64(slot, rc, &e, is_vad ? (int64_t)ampk_f32_bits(prob) : 0);
}

/* VAD-only noinline frame so vad_pcm[512] (2 KiB) is never allocated on Whisper's audio_encode stack. */
FFI_NOINLINE int64_t ffi_vad_hex_run(int32_t slot, ampk_model *m, const char *hex) {
    float vad_pcm[512];
    return ffi_pcm_hex_run(slot, m, hex, 512, vad_pcm, 1);
}

/* Shared Whisper AUDIO_ENCODE / Silero VAD_STEP hex binary32 PCM decode and dispatch helper. */
FFI_NOINLINE int64_t ffi_pcm_hex_op(int32_t handle, const char *hex, int32_t n_samples, int is_vad) {
    ampk_model *m = NULL; int32_t slot = 0, acq = acquire_handle(handle, &m, &slot);
    if (acq != AMPK_OK) return (int64_t)acq;
    uint32_t kind = ampk_meta32(&m->pi, AMPK_M_MODEL_KIND);
    if (is_vad ? (kind != AMPK_KIND_VAD) : (kind != AMPK_KIND_WHISPER || !m->role_ptr[AMPK_ROLE_PCM_IN]))
        return (int64_t)ffi_release_msg(slot, AMPK_ERR_UNSUPPORTED,
                                        is_vad ? "model lacks VAD_STEP program"
                                               : "model lacks Whisper AUDIO_ENCODE program");
    if (!hex || (!is_vad && (n_samples <= 0 || (uint32_t)n_samples > ampk_meta32(&m->pi, AMPK_M_AUDIO_WINDOW))))
        return (int64_t)ffi_release_msg(slot, AMPK_ERR_ARG,
                                        is_vad ? "null VAD PCM hex" : "invalid PCM input or sample count");
    if (is_vad) return ffi_vad_hex_run(slot, m, hex);
    return ffi_pcm_hex_run(slot, m, hex, n_samples, (float *)(void *)m->role_ptr[AMPK_ROLE_PCM_IN], 0);
}

/* Encode Whisper 16 kHz PCM samples supplied as packed hex binary32 bit patterns. */
int32_t ampk_ffi_audio_encode_hex(int32_t handle, const char *hex, int32_t n_samples) {
    return (int32_t)ffi_pcm_hex_op(handle, hex, n_samples, 0);
}

/* Run one 512-sample Silero VAD v5 step from 4,096-char hex binary32 PCM; returns unsigned f32 bits or -err. */
int64_t ampk_ffi_vad_step_hex(int32_t handle, const char *hex) { return ffi_pcm_hex_op(handle, hex, 512, 1); }

typedef struct { const char *hex; uint32_t w; } ffi_hex_rows;

static const uint8_t *ffi_hex_row(void *ctx, uint32_t y, uint8_t *scratch) {
    const ffi_hex_rows *r = (const ffi_hex_rows *)ctx;
    int64_t nb = 3 * (int64_t)r->w;
    return ampk_ffi_e3_hex_op(r->hex + 6ull * r->w * y, 2 * nb, scratch, nb, nb, 3) ? scratch : NULL;
}

/* Shared vision embed entry (Section 7.2): UNSUPPORTED precedes ARG; rejected requests keep ffi_emb_dim intact. */
FFI_NOINLINE int32_t ffi_image_embed_common(int32_t handle, int is_hex, const char *hex, const uint8_t *rgb,
                                            int64_t byte_len, int32_t w, int32_t h) {
    ampk_model *m = NULL; int32_t slot = 0, dim = 0, acq = acquire_handle(handle, &m, &slot);
    if (acq != AMPK_OK) return acq;
    if (ampk_meta32(&m->pi, AMPK_M_MODEL_KIND) != AMPK_KIND_VISION || m->image_op_count == 0u ||
        !m->role_ptr[AMPK_ROLE_RGB_IN] || !m->role_ptr[AMPK_ROLE_EMBEDDING_OUT] || m->lay.vis_ws_size == 0u)
        return ffi_release_msg(slot, AMPK_ERR_UNSUPPORTED, "model lacks vision IMAGE_ENCODE program");
    int64_t n = ampk_ffi_e5_tok_slice(is_hex ? (const void *)hex : (const void *)rgb,
                                      is_hex ? (hex ? 1 : 0) : (rgb && byte_len > 0 ? byte_len : 0),
                                      w, h, is_hex, 2);
    if (n < 0)
        return ffi_release_msg(slot, AMPK_ERR_ARG,
                               is_hex ? "invalid image size or null hex"
                                      : "invalid image size, null buffer, or length mismatch");
    const float *emb = NULL; ampk_err e = {0, NULL}; int rc;
    if (is_hex) {
        int64_t hrc = ampk_ffi_e3_hex_op(hex, n + 1, NULL, 0, n, 0);
        if (hrc != 0)
            return ffi_release_msg(slot, AMPK_ERR_ARG,
                                   hrc == 2 ? "image hex length mismatch" : "invalid or short hex image");
        ffi_hex_rows rows = {hex, (uint32_t)w};
        rc = ampk_image_embed_rows(m, ffi_hex_row, &rows, w, h, &emb, &dim, &e);
    } else {
        rc = ampk_image_embed(m, rgb, (size_t)n, w, h, 3 * w, &emb, &dim, &e);
    }
    m->ffi_emb_dim = (rc == AMPK_OK) ? dim : 0;
    return ffi_finish(slot, rc, &e, dim);
}

/* Embed a tightly packed w x h RGB8 image from 6*w*h hex chars (validated upfront, exact length). */
int32_t ampk_ffi_image_embed_hex(int32_t handle, const char *hex, int32_t w, int32_t h) {
    return ffi_image_embed_common(handle, 1, hex, NULL, 0, w, h);
}

/* Embed a tightly packed w x h RGB8 image from raw bytes (exact length 3*w*h, embedded 0x00 safe). */
int32_t ampk_ffi_image_embed_raw(int32_t handle, const uint8_t *rgb, int64_t byte_len, int32_t w, int32_t h) {
    return ffi_image_embed_common(handle, 0, NULL, rgb, byte_len, w, h);
}
#else /* __wasm__: ampk_wasm.c supplies the shipping browser/WASI API; keep link-audit stubs minimal. */
#if defined(__GNUC__) || defined(__clang__)
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wunused-parameter"
#endif
static int32_t ffi_wasm_unsup(void) { return ffi_record_msg(AMPK_ERR_UNSUPPORTED, "unsupported on wasm32"); }
#define FFI_WASM_U(sig) int32_t sig { return ffi_wasm_unsup(); }
FFI_WASM_U(ampk_ffi_open(const char *p, uint32_t w, uint32_t mc, uint32_t t, uint64_t c, uint32_t d))
FFI_WASM_U(ampk_ffi_close(int32_t h))
FFI_WASM_U(ampk_ffi_prefill_hex(int32_t h, const char *x, int32_t n))
FFI_WASM_U(ampk_ffi_append(int32_t h, int32_t t))
FFI_WASM_U(ampk_ffi_reset(int32_t h, int32_t k))
FFI_WASM_U(ampk_ffi_vad_reset(int32_t h))
FFI_WASM_U(ampk_ffi_sample(int32_t h, double a, int32_t b, double c, double d, double e, uint32_t f, uint32_t g))
FFI_WASM_U(ampk_ffi_decode(int32_t h, double a, int32_t b, double c, double d, double e, uint32_t f, uint32_t g))
FFI_WASM_U(ampk_ffi_sample_bits(int32_t h, uint32_t a, int32_t b, uint32_t c, uint32_t d,
                                uint32_t e, uint32_t f, uint32_t g))
FFI_WASM_U(ampk_ffi_decode_bits(int32_t h, uint32_t a, int32_t b, uint32_t c, uint32_t d,
                                uint32_t e, uint32_t f, uint32_t g))
int32_t ampk_ffi_vocab(int32_t h) { return 0; }
int64_t ampk_ffi_logit_bits(int32_t h, int32_t i) { return (int64_t)ffi_wasm_unsup(); }
int64_t ampk_ffi_embed_bits(int32_t h, int32_t i) { return (int64_t)ffi_wasm_unsup(); }
FFI_WASM_U(ampk_ffi_token_len(int32_t h, int32_t t))
FFI_WASM_U(ampk_ffi_token_byte(int32_t h, int32_t t, int32_t i))
FFI_WASM_U(ampk_ffi_tokenize_utf8(int32_t h, const char *s, int32_t l, uint32_t f))
FFI_WASM_U(ampk_ffi_tok_out(int32_t h, int32_t i))
FFI_WASM_U(ampk_ffi_audio_encode_hex(int32_t h, const char *x, int32_t n))
int64_t ampk_ffi_vad_step_hex(int32_t h, const char *x) { return (int64_t)ffi_wasm_unsup(); }
FFI_WASM_U(ampk_ffi_image_embed_hex(int32_t h, const char *x, int32_t w, int32_t y))
FFI_WASM_U(ampk_ffi_image_embed_raw(int32_t h, const uint8_t *r, int64_t l, int32_t w, int32_t y))
#undef FFI_WASM_U
#if defined(__GNUC__) || defined(__clang__)
#pragma GCC diagnostic pop
#endif
#endif /* !defined(__wasm__) */

#if defined(__clang__) && !defined(__wasm__)
#pragma clang attribute pop
#endif
