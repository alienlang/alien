/* LP64 ABI pins and recording link-seam stubs for Pure-Alien tests/ml_mobile/rt_jni_test.aln.
 * Compiled without -DAMPK_JNI_IMG_PROBE alongside libampk.a (verifying ABI pins under Clang,
 * UBSan-trap, and GCC), or with -DAMPK_JNI_IMG_PROBE (no real model needed) so `rt_jni_test --img-probe`
 * proves examples/ml_mobile/android/ampk_jni.c forwards the exact direct-ByteBuffer capacity as `len`
 * to ampk_image_embed and rejects NULL/oversized tokenBytes without signed wrap. */
#include <fenv.h>
#include <jni.h>
#include <stddef.h>
#include <stdint.h>

#include "ampk.h"

typedef struct {
    void *ptr;
    jlong cap;
    int direct;
} mock_buf;

/* Compile-time LP64 ABI pins verified against tests/ml_mobile/rt_jni_test.aln & rt_ffi_common.aln. */
_Static_assert(FE_INVALID == 1, "FE_INVALID ABI pin");
_Static_assert(sizeof(mock_buf) == 24 && offsetof(mock_buf, ptr) == 0 &&
               offsetof(mock_buf, cap) == 8 && offsetof(mock_buf, direct) == 16, "mock_buf ABI");
_Static_assert(sizeof(JNINativeInterface) == 48 &&
               offsetof(JNINativeInterface, GetStringUTFChars) == 0 &&
               offsetof(JNINativeInterface, ReleaseStringUTFChars) == 8 &&
               offsetof(JNINativeInterface, NewStringUTF) == 16 &&
               offsetof(JNINativeInterface, GetDirectBufferAddress) == 24 &&
               offsetof(JNINativeInterface, GetDirectBufferCapacity) == 32 &&
               offsetof(JNINativeInterface, NewDirectByteBuffer) == 40, "JNINativeInterface ABI");
_Static_assert(sizeof(ampk_err) == 16 && offsetof(ampk_err, code) == 0 && offsetof(ampk_err, message) == 8,
               "ampk_err ABI");
_Static_assert(sizeof(ampk_open_opts) == 64 && offsetof(ampk_open_opts, weights) == 0 &&
               offsetof(ampk_open_opts, threads) == 8 && offsetof(ampk_open_opts, memory_ceiling) == 16 &&
               offsetof(ampk_open_opts, disable_avail_check) == 32, "ampk_open_opts ABI");
_Static_assert(sizeof(ampk_sampling) == 48 && offsetof(ampk_sampling, temperature) == 0 &&
               offsetof(ampk_sampling, top_k) == 8 && offsetof(ampk_sampling, top_p) == 16 &&
               offsetof(ampk_sampling, min_p) == 24 && offsetof(ampk_sampling, repetition_penalty) == 32 &&
               offsetof(ampk_sampling, seed) == 40, "ampk_sampling ABI");

uint64_t jni_probe_last_len(void);
uint64_t jni_probe_closes(void);

#ifdef AMPK_JNI_IMG_PROBE
static int g_dummy_model;
static uint64_t g_last_len = 0u;
static uint64_t g_closes = 0u;
static const float g_fake_emb[4] = {1.5f, -2.25f, 3.0f, 0.5f};

uint64_t jni_probe_last_len(void) { return g_last_len; }
uint64_t jni_probe_closes(void) { return g_closes; }

int ampk_open_path(const char *p, const ampk_open_opts *o, ampk_model **out, ampk_err *e) {
    (void)p; (void)o; (void)e;
    g_last_len = 0u;
    g_closes = 0u;
    *out = (ampk_model *)&g_dummy_model;
    return AMPK_OK;
}
void ampk_close(ampk_model *m) { (void)m; g_closes++; }
int ampk_prefill(ampk_model *m, const int32_t *t, int32_t n, ampk_err *e) { (void)m; (void)t; (void)n; (void)e; return AMPK_ERR_UNSUPPORTED; }
int ampk_sample(ampk_model *m, const ampk_sampling *s, int32_t *o, ampk_err *e) { (void)m; (void)s; (void)o; (void)e; return AMPK_ERR_UNSUPPORTED; }
int ampk_append(ampk_model *m, int32_t t, ampk_err *e) { (void)m; (void)t; (void)e; return AMPK_ERR_UNSUPPORTED; }
int ampk_decode(ampk_model *m, const ampk_sampling *s, int32_t *o, ampk_err *e) { (void)m; (void)s; (void)o; (void)e; return AMPK_ERR_UNSUPPORTED; }
int ampk_reset(ampk_model *m, int32_t k, ampk_err *e) { (void)m; (void)k; (void)e; return AMPK_ERR_UNSUPPORTED; }
const float *ampk_logits(const ampk_model *m, int32_t *v) { (void)m; if (v) *v = 0; return NULL; }
int ampk_tokenize(ampk_model *m, const uint8_t *t, size_t l, uint32_t f, int32_t *o, int32_t c, int32_t *on, ampk_err *e) {
    (void)m; (void)t; (void)l; (void)f; (void)o; (void)c; (void)on; (void)e; return AMPK_ERR_UNSUPPORTED;
}
int ampk_token_bytes(const ampk_model *m, int32_t t, const uint8_t **b, size_t *l) {
    (void)m;
    if (t == 77) { *b = NULL; *l = 4u; return AMPK_OK; }
    if (t == 78) { *b = (const uint8_t *)"x"; *l = (size_t)INT32_MAX + 1u; return AMPK_OK; }
    return AMPK_ERR_UNSUPPORTED;
}
int ampk_audio_encode(ampk_model *m, const float *p, int32_t n, ampk_err *e) { (void)m; (void)p; (void)n; (void)e; return AMPK_ERR_UNSUPPORTED; }
int ampk_vad_step(ampk_model *m, const float *p, float *o, ampk_err *e) { (void)m; (void)p; (void)o; (void)e; return AMPK_ERR_UNSUPPORTED; }
int ampk_vad_reset(ampk_model *m, ampk_err *e) { (void)m; (void)e; return AMPK_ERR_UNSUPPORTED; }
int ampk_image_embed(ampk_model *m, const uint8_t *rgb, size_t len, int32_t w, int32_t h,
                     int32_t stride, const float **out_emb, int32_t *out_dim, ampk_err *e) {
    (void)m; (void)rgb;
    g_last_len = (uint64_t)len;
    uint64_t need = (uint64_t)(h - 1) * (uint64_t)stride + (uint64_t)w * 3u;
    if (len < need) {
        if (e) { e->code = AMPK_ERR_ARG; e->message = "short rgb buffer"; }
        return AMPK_ERR_ARG;
    }
    *out_emb = g_fake_emb;
    *out_dim = 4;
    return AMPK_OK;
}
#else
uint64_t jni_probe_last_len(void) { return 0u; }
uint64_t jni_probe_closes(void) { return 0u; }
#endif
