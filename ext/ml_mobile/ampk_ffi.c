/* AMPK handle FFI shim for lib/ml_mobile/rt.aln (Section 7.10): 64-slot ABA-safe handle table
 * `(gen << 7) | (slot + 1)` with busy tracking and non-wrapping retired generations. Cold (-Os). */
#define _DARWIN_C_SOURCE 1
#define _DEFAULT_SOURCE
#define _POSIX_C_SOURCE 200809L
#include "ampk_rt_internal.h"
#if defined(__clang__) && !defined(__wasm__)
#pragma clang attribute push (__attribute__((minsize)), apply_to = function)
#endif
#if defined(__wasm__) || (UINTPTR_MAX == 0xFFFFFFFFu)
_Static_assert(sizeof(ampk_open_opts) == 56u && offsetof(ampk_open_opts, force_tier) == 44u && offsetof(ampk_open_opts, metal_profile_policy) == 48u, "ampk_open_opts ILP32/wasm32 layout mismatch");
#else
_Static_assert(sizeof(ampk_open_opts) == 64u && offsetof(ampk_open_opts, force_tier) == 48u && offsetof(ampk_open_opts, metal_profile_policy) == 56u, "ampk_open_opts LP64 layout mismatch");
#endif
#if defined(__STDC_HOSTED__) && __STDC_HOSTED__ == 1 && !defined(AMPK_FREESTANDING) && !defined(__wasm__)
#if defined(__has_include)
#if __has_include(<pthread.h>)
#define AMPK_FFI_PTHREAD 1
#endif
#else
#define AMPK_FFI_PTHREAD 1
#endif
#endif
#if defined(AMPK_FFI_PTHREAD)
#include <pthread.h>
static pthread_mutex_t g_ffi_mu = PTHREAD_MUTEX_INITIALIZER;
#define FFI_TLS _Thread_local
#define FFI_LOCK() pthread_mutex_lock(&g_ffi_mu)
#define FFI_UNLOCK() pthread_mutex_unlock(&g_ffi_mu)
#else
#define FFI_TLS
#define FFI_LOCK() ((void)0)
#define FFI_UNLOCK() ((void)0)
#endif
#if defined(__GNUC__) || defined(__clang__)
#define FFI_NOINLINE static __attribute__((noinline))
#else
#define FFI_NOINLINE static
#endif
static FFI_TLS int32_t g_last_err_code = 0, g_last_err_len = 0;
static FFI_TLS const char *g_last_err_msg = "";
FFI_NOINLINE int32_t ffi_record_msg(int rc, const char *msg) {
    const char *s = msg ? msg : ""; int32_t n = 0; while (n < 256 && s[n] != '\0') n++;
    g_last_err_code = (int32_t)rc; g_last_err_msg = s; g_last_err_len = n; return -(int32_t)rc;
}
int32_t ampk_ffi_set_arg_err(void) { return ffi_record_msg(AMPK_ERR_ARG, "argument out of range"); }
int32_t ampk_ffi_last_err(void) { return g_last_err_code; }
int32_t ampk_ffi_last_err_len(void) { return g_last_err_len; }
int32_t ampk_ffi_last_err_byte(int32_t i) { return (i >= 0 && i < g_last_err_len) ? (int32_t)(uint8_t)g_last_err_msg[i] : -1; }
#if !defined(__wasm__)
enum { AMPK_FFI_MAX_HANDLES = 64, AMPK_FFI_GEN_MAX = 0x00FFFFFFu };
typedef struct { ampk_model *model; uint32_t gen, busy, retired; } ffi_slot;
static ffi_slot g_slots[AMPK_FFI_MAX_HANDLES];
#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__)
_Static_assert(__BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__, "ml_mobile_host_native.aln assumes little-endian");
#endif
#define P(T, f, o, s) (offsetof(T, f) == (o) && sizeof(((const T *)0)->f) == (s))
_Static_assert(sizeof(void *) == 8u && sizeof(ffi_slot) == 24u && P(ffi_slot, model, 0u, 8u) && P(ffi_slot, gen, 8u, 4u) && P(ffi_slot, busy, 12u, 4u) &&
               P(ffi_slot, retired, 16u, 4u) && sizeof(ampk_sampling) == 48u && P(ampk_sampling, temperature, 0u, 8u) && P(ampk_sampling, top_k, 8u, 4u) &&
               P(ampk_sampling, top_p, 16u, 8u) && P(ampk_sampling, min_p, 24u, 8u) && P(ampk_sampling, repetition_penalty, 32u, 8u) &&
               P(ampk_sampling, seed, 40u, 8u) && AMPK_FFI_GEN_MAX == 16777215u && AMPK_VIS_MAX_EDGE == 4096u && AMPK_M_MODEL_KIND == 0u &&
               AMPK_M_AUDIO_WINDOW == 92u && AMPK_META_PREFIX_BYTES >= 96u && AMPK_KIND_WHISPER == 2 && AMPK_KIND_VAD == 3 && AMPK_KIND_VISION == 4,
               "host_native FFI ABI pin");
#undef P
AMPK_INTERNAL int64_t ampk_ffi_e8_media_arg(int64_t mode, int64_t kind, int64_t flag1, int64_t ptr_nz, int64_t n, int64_t lim);
static void ffi_clear_err(void) { (void)ffi_record_msg(0, ""); }
static int32_t ffi_record_err(int rc, const ampk_err *e) { return ffi_record_msg(rc, (e && e->message) ? e->message : ""); }
FFI_NOINLINE int64_t ffi_finish64(int32_t s, int rc, const ampk_err *e, int64_t v) {
    FFI_LOCK(); g_slots[s].busy = 0u; FFI_UNLOCK();
    int32_t r = ffi_record_msg(rc, (rc != AMPK_OK && e && e->message) ? e->message : "");
    return rc != AMPK_OK ? (int64_t)r : v;
}
static inline int32_t ffi_finish(int32_t s, int rc, const ampk_err *e, int32_t v) { return (int32_t)ffi_finish64(s, rc, e, (int64_t)v); }
FFI_NOINLINE int32_t ffi_release_msg(int32_t s, int rc, const char *m) { ampk_err e = {rc, m}; return (int32_t)ffi_finish64(s, rc, &e, 0); }
FFI_NOINLINE int32_t slot_lookup_op(int32_t h, int do_close, ampk_model **out_m, int32_t *out_slot) {
    uint64_t out16[2] = {0u, 0u}; FFI_LOCK();
    int64_t st = ampk_ffi_e3_slot_op(g_slots, (int64_t)sizeof(g_slots), out16, 16, (int64_t)h, do_close ? 2 : 1);
    FFI_UNLOCK();
    if (st) return ffi_record_msg(AMPK_ERR_ARG, st == 1 ? "invalid handle" : st == 2 ? "closed or stale handle"
        : do_close ? "cannot close handle while call is in flight" : "handle busy in concurrent call");
    *out_m = (ampk_model *)(uintptr_t)out16[0]; if (!do_close && out_slot) *out_slot = (int32_t)out16[1];
    return AMPK_OK;
}
#define FFI_ACQ(h, m, s) ampk_model *m = NULL; int32_t s = 0, _acq = slot_lookup_op((h), 0, &(m), &(s)); if (_acq != AMPK_OK) return _acq
int32_t ampk_ffi_open(const char *path, uint32_t wmode, uint32_t max_ctx, uint32_t threads, uint64_t ceil_b, uint32_t dis_av) {
    ampk_open_opts opts = {.weights = wmode, .max_ctx = max_ctx, .threads = threads, .memory_ceiling = ceil_b, .disable_avail_check = dis_av};
    ampk_model *m = NULL; ampk_err e = {0, NULL}; int rc = ampk_open_path(path, &opts, &m, &e);
    if (rc != AMPK_OK) return ffi_record_err(rc, &e);
    FFI_LOCK(); int32_t h = (int32_t)ampk_ffi_e3_slot_op(g_slots, (int64_t)sizeof(g_slots), NULL, 0, (int64_t)(uintptr_t)m, 0); FFI_UNLOCK();
    if (!h) { ampk_close(m); return ffi_record_msg(AMPK_ERR_MEMORY, "FFI handle table full"); }
    ffi_clear_err(); return h;
}
int32_t ampk_ffi_close(int32_t h) { ampk_model *m = NULL; int32_t a = slot_lookup_op(h, 1, &m, NULL); if (a != AMPK_OK) return a; ampk_close(m); ffi_clear_err(); return 0; }
FFI_NOINLINE const char *ffi_check_hex_u32s(const char *x, int32_t n, float *d, const char *b, const char *l) {
    int64_t r = ampk_ffi_e3_hex_op(x, 8 * (int64_t)n + 1, d, d ? 4 * (int64_t)n : 0, (int64_t)n, 1); return !r ? NULL : (r == 2 ? l : b);
}
static int hex_tok_iter(const void *c, uint32_t i, int32_t *o) { int64_t v = ampk_ffi_e3_hex_op(c, 8 * ((int64_t)i + 1), NULL, 0, (int64_t)i, 2); if (v < 0) return 0; *o = (int32_t)v; return 1; }
int32_t ampk_ffi_prefill_hex(int32_t handle, const char *hex, int32_t count) {
    if (!hex || count <= 0 || count > 131072) return ffi_record_msg(AMPK_ERR_ARG, "invalid prefill arguments");
    FFI_ACQ(handle, m, slot);
    const char *herr = ffi_check_hex_u32s(hex, count, NULL, "invalid hex token in prefill", "prefill hex length mismatch");
    if (herr) return ffi_release_msg(slot, AMPK_ERR_ARG, herr);
    ampk_err e = {0, NULL}; return ffi_finish(slot, ampk_prefill_iter(m, count, hex_tok_iter, hex, &e), &e, 0);
}
FFI_NOINLINE int32_t ffi_simple_op(int32_t handle, int op, int32_t arg) {
    FFI_ACQ(handle, m, slot); ampk_err e = {0, NULL};
    int rc = (op == 0) ? ampk_append(m, arg, &e) : (op == 1) ? ampk_reset(m, arg, &e) : ampk_vad_reset(m, &e);
    return ffi_finish(slot, rc, &e, 0);
}
int32_t ampk_ffi_append(int32_t h, int32_t t) { return ffi_simple_op(h, 0, t); }
int32_t ampk_ffi_reset(int32_t h, int32_t k) { return ffi_simple_op(h, 1, k); }
int32_t ampk_ffi_vad_reset(int32_t h) { return ffi_simple_op(h, 2, 0); }
static int32_t run_sample_or_decode(int32_t h, const ampk_sampling *s, int d) {
    FFI_ACQ(h, m, slot); int32_t t = -1; ampk_err e = {0, NULL};
    int rc = d ? ampk_decode(m, s, &t, &e) : ampk_sample(m, s, &t, &e);
    return ffi_finish(slot, rc, &e, t);
}
FFI_NOINLINE int32_t run_samp_f64(int32_t h, double t, int32_t k, double p, double m, double r, uint32_t l, uint32_t hi, int d) {
    ampk_sampling s = {t, k, p, m, r, ((uint64_t)hi << 32) | l}; return run_sample_or_decode(h, &s, d);
}
FFI_NOINLINE int32_t run_samp_bits(int32_t h, uint32_t tb, int32_t tk, uint32_t pb, uint32_t mb, uint32_t rb, uint32_t l, uint32_t hi, int d) {
    uint32_t in28[7] = {tb, (uint32_t)tk, pb, mb, rb, l, hi}; ampk_sampling s;
    (void)ampk_ffi_e4_sampling_bits(in28, 28, &s, (int64_t)sizeof(s)); return run_sample_or_decode(h, &s, d);
}
#define FFI_S(fn, d) int32_t fn(int32_t h, double t, int32_t k, double p, double m, double r, uint32_t l, uint32_t hi) { return run_samp_f64(h, t, k, p, m, r, l, hi, d); }
#define FFI_SB(fn, d) int32_t fn(int32_t h, uint32_t t, int32_t k, uint32_t p, uint32_t m, uint32_t r, uint32_t l, uint32_t hi) { return run_samp_bits(h, t, k, p, m, r, l, hi, d); }
FFI_S(ampk_ffi_sample, 0) FFI_S(ampk_ffi_decode, 1) FFI_SB(ampk_ffi_sample_bits, 0) FFI_SB(ampk_ffi_decode_bits, 1)
#undef FFI_S
#undef FFI_SB
int32_t ampk_ffi_vocab(int32_t h) { ampk_model *m = NULL; int32_t s = 0, v = 0; if (slot_lookup_op(h, 0, &m, &s) != AMPK_OK) return 0; (void)ampk_logits(m, &v); return ffi_finish(s, AMPK_OK, NULL, v); }
FFI_NOINLINE int64_t ffi_read_u32(int32_t handle, int32_t idx, int kind) {
    FFI_ACQ(handle, m, slot); int32_t lim = 0;
    const void *arr = !kind ? (const void *)ampk_logits(m, &lim)
                    : kind == 1 ? (lim = m->ffi_emb_dim, (const void *)m->role_ptr[AMPK_ROLE_EMBEDDING_OUT])
                                : (lim = m->ffi_tok_count, (const void *)m->r0_bounce);
    int64_t v = ampk_ffi_e5_tok_slice(arr, (arr && lim > 0) ? 4 * (int64_t)lim : 0, idx, lim, 0, 1);
    if (v < 0) return (int64_t)ffi_release_msg(slot, AMPK_ERR_ARG, !kind ? "logits unavailable or index out of range"
        : kind == 1 ? "embedding index out of range" : "tokenize output index out of range");
    return ffi_finish64(slot, AMPK_OK, NULL, v);
}
int64_t ampk_ffi_logit_bits(int32_t h, int32_t i) { return ffi_read_u32(h, i, 0); }
int64_t ampk_ffi_embed_bits(int32_t h, int32_t i) { return ffi_read_u32(h, i, 1); }
int32_t ampk_ffi_tok_out(int32_t h, int32_t i) { int64_t r = ffi_read_u32(h, i, 2); return r < 0 ? (int32_t)r : (int32_t)(uint32_t)r; }
static int32_t ffi_token_query(int32_t handle, int32_t token, int32_t idx, int wb) {
    FFI_ACQ(handle, m, slot); const uint8_t *b = NULL; size_t n = 0u; int rc = ampk_token_bytes(m, token, &b, &n);
    int64_t out = ampk_ffi_e5_tok_slice(b, (rc == AMPK_OK && b) ? (int64_t)n : 0, idx, wb, rc, 0);
    if (out < 0) return ffi_release_msg(slot, rc == AMPK_OK ? AMPK_ERR_ARG : rc, wb ? "token byte index out of range" : "invalid token id or missing tokenizer");
    return ffi_finish(slot, AMPK_OK, NULL, (int32_t)out);
}
int32_t ampk_ffi_token_len(int32_t h, int32_t t) { return ffi_token_query(h, t, 0, 0); }
int32_t ampk_ffi_token_byte(int32_t h, int32_t t, int32_t i) { return ffi_token_query(h, t, i, 1); }
int32_t ampk_ffi_tokenize_utf8(int32_t handle, const char *text, int32_t len, uint32_t flags) {
    FFI_ACQ(handle, m, slot);
    int ac = (len < 0 || (len > 0 && !text)) ? 1 : (!m->r0_bounce ? 2 : 0);
    if (ac) { m->ffi_tok_count = 0; return ffi_release_msg(slot, ac == 1 ? AMPK_ERR_ARG : AMPK_ERR_BACKEND, ac == 1 ? "invalid tokenize text length" : "bounce buffer unavailable"); }
    int32_t n = 0; ampk_err e = {0, NULL};
    int rc = ampk_tokenize(m, (const uint8_t *)text, (size_t)len, flags, (int32_t *)(void *)m->r0_bounce, (int32_t)(AMPK_BOUNCE_BYTES / sizeof(int32_t)), &n, &e);
    m->ffi_tok_count = (rc == AMPK_OK) ? n : 0; return ffi_finish(slot, rc, &e, n);
}
FFI_NOINLINE int64_t ffi_pcm_hex_run(int32_t slot, ampk_model *m, const char *hex, int32_t n, float *dst, int vad) {
    const char *herr = ffi_check_hex_u32s(hex, n, dst, vad ? "invalid hex sample in vad_step" : "invalid hex sample in audio_encode",
        vad ? "vad_step hex length mismatch" : "audio_encode hex length mismatch");
    if (herr) return (int64_t)ffi_release_msg(slot, AMPK_ERR_ARG, herr);
    ampk_err e = {0, NULL}; float prob = 0.0f;
    int rc = vad ? ampk_vad_step(m, dst, &prob, &e) : ampk_audio_encode(m, dst, n, &e);
    return ffi_finish64(slot, rc, &e, vad ? (int64_t)ampk_f32_bits(prob) : 0);
}
/* VAD-only noinline frame so vad_pcm[512] (2 KiB) is never allocated on Whisper's audio_encode stack. */
FFI_NOINLINE int64_t ffi_vad_hex_run(int32_t slot, ampk_model *m, const char *hex) { float p[512]; return ffi_pcm_hex_run(slot, m, hex, 512, p, 1); }
FFI_NOINLINE int64_t ffi_pcm_hex_op(int32_t handle, const char *hex, int32_t n_samples, int is_vad) {
    FFI_ACQ(handle, m, slot);
    int64_t ac = ampk_ffi_e8_media_arg(is_vad, ampk_meta32(&m->pi, AMPK_M_MODEL_KIND), m->role_ptr[AMPK_ROLE_PCM_IN] != NULL, hex != NULL, n_samples, ampk_meta32(&m->pi, AMPK_M_AUDIO_WINDOW));
    if (ac) return (int64_t)ffi_release_msg(slot, ac == 1 ? AMPK_ERR_UNSUPPORTED : AMPK_ERR_ARG,
        ac == 1 ? (is_vad ? "model lacks VAD_STEP program" : "model lacks Whisper AUDIO_ENCODE program") : (is_vad ? "null VAD PCM hex" : "invalid PCM input or sample count"));
    return is_vad ? ffi_vad_hex_run(slot, m, hex) : ffi_pcm_hex_run(slot, m, hex, n_samples, (float *)(void *)m->role_ptr[AMPK_ROLE_PCM_IN], 0);
}
int32_t ampk_ffi_audio_encode_hex(int32_t h, const char *x, int32_t n) { return (int32_t)ffi_pcm_hex_op(h, x, n, 0); }
int64_t ampk_ffi_vad_step_hex(int32_t h, const char *x) { return ffi_pcm_hex_op(h, x, 512, 1); }
typedef struct { const char *hex; uint32_t w; } ffi_hex_rows;
static const uint8_t *ffi_hex_row(void *c, uint32_t y, uint8_t *s) { const ffi_hex_rows *r = (const ffi_hex_rows *)c; int64_t nb = 3 * (int64_t)r->w; return ampk_ffi_e3_hex_op(r->hex + 6ull * r->w * y, 2 * nb, s, nb, nb, 3) ? s : NULL; }
/* Shared vision embed entry (Section 7.2): UNSUPPORTED precedes ARG; rejected calls keep ffi_emb_dim intact. */
FFI_NOINLINE int32_t ffi_image_embed_common(int32_t handle, int is_hex, const char *hex, const uint8_t *rgb, int64_t blen, int32_t w, int32_t h) {
    FFI_ACQ(handle, m, slot);
    int v_ok = (m->image_op_count != 0u) & (m->role_ptr[AMPK_ROLE_RGB_IN] != NULL) & (m->role_ptr[AMPK_ROLE_EMBEDDING_OUT] != NULL) & (m->lay.vis_ws_size != 0u);
    int64_t ac = ampk_ffi_e8_media_arg(2, ampk_meta32(&m->pi, AMPK_M_MODEL_KIND), v_ok, (is_hex ? (const void *)hex : (const void *)rgb) != NULL, w, h);
    if (ac == 1) return ffi_release_msg(slot, AMPK_ERR_UNSUPPORTED, "model lacks vision IMAGE_ENCODE program");
    int64_t n = 0;
    if (ac || (n = 3 * (int64_t)w * (int64_t)h, !is_hex && blen != n))
        return ffi_release_msg(slot, AMPK_ERR_ARG, is_hex ? "invalid image size or null hex" : "invalid image size, null buffer, or length mismatch");
    const float *emb = NULL; int32_t dim = 0; ampk_err e = {0, NULL}; int rc;
    if (is_hex) {
        int64_t hrc = ampk_ffi_e3_hex_op(hex, 2 * n + 1, NULL, 0, 2 * n, 0);
        if (hrc) return ffi_release_msg(slot, AMPK_ERR_ARG, hrc == 2 ? "image hex length mismatch" : "invalid or short hex image");
        ffi_hex_rows rows = {hex, (uint32_t)w}; rc = ampk_image_embed_rows(m, ffi_hex_row, &rows, w, h, &emb, &dim, &e);
    } else rc = ampk_image_embed(m, rgb, (size_t)n, w, h, 3 * w, &emb, &dim, &e);
    m->ffi_emb_dim = (rc == AMPK_OK) ? dim : 0; return ffi_finish(slot, rc, &e, dim);
}
int32_t ampk_ffi_image_embed_hex(int32_t h, const char *x, int32_t w, int32_t y) { return ffi_image_embed_common(h, 1, x, NULL, 0, w, y); }
int32_t ampk_ffi_image_embed_raw(int32_t h, const uint8_t *r, int64_t n, int32_t w, int32_t y) { return ffi_image_embed_common(h, 0, NULL, r, n, w, y); }
#undef FFI_ACQ
#else /* __wasm__: ampk_wasm.c supplies browser/WASI API; keep link-audit stubs minimal. */
#if defined(__GNUC__) || defined(__clang__)
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wunused-parameter"
#endif
static int32_t ffi_wu(void) { return ffi_record_msg(AMPK_ERR_UNSUPPORTED, "unsupported on wasm32"); }
#define WU(r, sig) r sig { return (r)ffi_wu(); }
#define WS(f) WU(int32_t, f(int32_t h, double a, int32_t b, double c, double d, double e, uint32_t f0, uint32_t g))
#define WB(f) WU(int32_t, f(int32_t h, uint32_t a, int32_t b, uint32_t c, uint32_t d, uint32_t e, uint32_t f0, uint32_t g))
WU(int32_t, ampk_ffi_open(const char *p, uint32_t w, uint32_t m, uint32_t t, uint64_t c, uint32_t d)) WU(int32_t, ampk_ffi_close(int32_t h)) WU(int32_t, ampk_ffi_prefill_hex(int32_t h, const char *x, int32_t n))
WU(int32_t, ampk_ffi_append(int32_t h, int32_t t)) WU(int32_t, ampk_ffi_reset(int32_t h, int32_t k)) WU(int32_t, ampk_ffi_vad_reset(int32_t h)) WS(ampk_ffi_sample) WS(ampk_ffi_decode) WB(ampk_ffi_sample_bits) WB(ampk_ffi_decode_bits)
int32_t ampk_ffi_vocab(int32_t h) { return 0; } WU(int64_t, ampk_ffi_logit_bits(int32_t h, int32_t i)) WU(int64_t, ampk_ffi_embed_bits(int32_t h, int32_t i)) WU(int32_t, ampk_ffi_token_len(int32_t h, int32_t t))
WU(int32_t, ampk_ffi_token_byte(int32_t h, int32_t t, int32_t i)) WU(int32_t, ampk_ffi_tokenize_utf8(int32_t h, const char *s, int32_t l, uint32_t f)) WU(int32_t, ampk_ffi_tok_out(int32_t h, int32_t i))
WU(int32_t, ampk_ffi_audio_encode_hex(int32_t h, const char *x, int32_t n)) WU(int64_t, ampk_ffi_vad_step_hex(int32_t h, const char *x)) WU(int32_t, ampk_ffi_image_embed_hex(int32_t h, const char *x, int32_t w, int32_t y)) WU(int32_t, ampk_ffi_image_embed_raw(int32_t h, const uint8_t *r, int64_t l, int32_t w, int32_t y))
#undef WB
#undef WS
#undef WU
#if defined(__GNUC__) || defined(__clang__)
#pragma GCC diagnostic pop
#endif
#endif
#if defined(__clang__) && !defined(__wasm__)
#pragma clang attribute pop
#endif
