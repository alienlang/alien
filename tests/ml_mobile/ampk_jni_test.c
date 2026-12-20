/* Standalone recording test double for examples/ml_mobile/android/ampk_jni.c (compiled with
 * -DAMPK_JNI_IMG_PROBE, no real model needed): proves ampk_jni.c forwards the exact direct-ByteBuffer
 * capacity as `len` to ampk_image_embed and rejects NULL/oversized tokenBytes without signed wrap.
 * All host E2E JNI tests (text, Whisper, VAD, Vision, sNaN FP-env, ABA, direct C parity) live in
 * tests/ml_mobile/rt_jni_test.aln; compile-time LP64 layout pins below guard its FFI struct offsets. */
#include <fenv.h>
#include <jni.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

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
_Static_assert(sizeof(ampk_err) == 16 && offsetof(ampk_err, code) == 0 && offsetof(ampk_err, message) == 8, "ampk_err ABI");
_Static_assert(sizeof(ampk_open_opts) == 64 && offsetof(ampk_open_opts, weights) == 0 &&
               offsetof(ampk_open_opts, threads) == 8 && offsetof(ampk_open_opts, memory_ceiling) == 16 &&
               offsetof(ampk_open_opts, disable_avail_check) == 32, "ampk_open_opts ABI");
_Static_assert(sizeof(ampk_sampling) == 48 && offsetof(ampk_sampling, temperature) == 0 &&
               offsetof(ampk_sampling, top_k) == 8 && offsetof(ampk_sampling, top_p) == 16 &&
               offsetof(ampk_sampling, min_p) == 24 && offsetof(ampk_sampling, repetition_penalty) == 32 &&
               offsetof(ampk_sampling, seed) == 40, "ampk_sampling ABI");

extern jlong Java_com_alienlang_ampk_Ampk_nativeOpenPath(
    JNIEnv *, jclass, jobject, jint, jint, jint, jlong, jint, jint);
extern jint Java_com_alienlang_ampk_Ampk_nativeClose(JNIEnv *, jclass, jlong);
extern jint Java_com_alienlang_ampk_Ampk_nativeTokenBytes(JNIEnv *, jclass, jlong, jint, jobject);
extern jint Java_com_alienlang_ampk_Ampk_nativeImageEmbed(JNIEnv *, jclass, jlong, jobject, jint, jint, jint, jobject);

static char g_ret_str[256];
static int g_dummy_model;
static size_t g_last_len = 0u;
static const float g_fake_emb[4] = {1.5f, -2.25f, 3.0f, 0.5f};

static const char *m_get_str(JNIEnv *e, jstring s, jboolean *ic) { (void)e; if (ic) *ic = 0u; return (const char *)s; }
static void m_rel_str(JNIEnv *e, jstring s, const char *u) { (void)e; (void)s; (void)u; }
static jstring m_new_str(JNIEnv *e, const char *u) {
    (void)e;
    size_t n = u ? strlen(u) : 0u;
    if (n >= sizeof(g_ret_str)) n = sizeof(g_ret_str) - 1u;
    if (n > 0u) memcpy(g_ret_str, u, n);
    g_ret_str[n] = '\0';
    return (jstring)g_ret_str;
}
static void *m_buf_addr(JNIEnv *e, jobject b) { (void)e; mock_buf *mb = (mock_buf *)b; return (mb && mb->direct) ? mb->ptr : NULL; }
static jlong m_buf_cap(JNIEnv *e, jobject b) { (void)e; mock_buf *mb = (mock_buf *)b; return (mb && mb->direct) ? mb->cap : -1; }
static jobject m_new_buf(JNIEnv *e, void *a, jlong c) { (void)e; (void)a; (void)c; return NULL; }

int ampk_open_path(const char *p, const ampk_open_opts *o, ampk_model **out, ampk_err *e) {
    (void)p; (void)o; (void)e;
    *out = (ampk_model *)&g_dummy_model;
    return AMPK_OK;
}
void ampk_close(ampk_model *m) { (void)m; }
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
int ampk_image_embed(ampk_model *m, const uint8_t *rgb, size_t len, int32_t w, int32_t h,
                     int32_t stride, const float **out_emb, int32_t *out_dim, ampk_err *e) {
    (void)m; (void)rgb;
    g_last_len = len;
    uint64_t need = (uint64_t)(h - 1) * (uint64_t)stride + (uint64_t)w * 3u;
    if (len < need) {
        if (e) { e->code = AMPK_ERR_ARG; e->message = "short rgb buffer"; }
        return AMPK_ERR_ARG;
    }
    *out_emb = g_fake_emb;
    *out_dim = 4;
    return AMPK_OK;
}

int main(void) {
    JNINativeInterface iface = {m_get_str, m_rel_str, m_new_str, m_buf_addr, m_buf_cap, m_new_buf};
    JNIEnv env_val = &iface;
    JNIEnv *env = &env_val;
    const char *dp = "dummy";
    mock_buf pbuf = {(void *)(uintptr_t)dp, 5, 1};
    jlong h = Java_com_alienlang_ampk_Ampk_nativeOpenPath(env, NULL, &pbuf, 5, 1, 0, 1024, 0, 1);
    if (h <= 0) return 1;
    int rc = 1;
    uint8_t rgb[64];
    float out[4] = {0, 0, 0, 0};
    memset(rgb, 7, sizeof(rgb));
    mock_buf short_rgb = {rgb, 47, 1}, ok_rgb = {rgb, 48, 1};
    mock_buf dst_ok = {out, 16, 1}, dst_short = {out, 12, 1}, dst_mis = {rgb + 1, 16, 1};
    if (Java_com_alienlang_ampk_Ampk_nativeImageEmbed(env, NULL, h, &short_rgb, 4, 4, 12, &dst_ok) != -AMPK_ERR_ARG ||
        g_last_len != 47u) {
        fprintf(stderr, "[FAIL] jni img probe short-buf len=%zu\n", g_last_len);
        goto done;
    }
    if (Java_com_alienlang_ampk_Ampk_nativeImageEmbed(env, NULL, h, &ok_rgb, 4, 4, 12, &dst_mis) != -AMPK_ERR_ARG) {
        fprintf(stderr, "[FAIL] jni img probe accepted misaligned dst\n");
        goto done;
    }
    if (Java_com_alienlang_ampk_Ampk_nativeImageEmbed(env, NULL, h, &ok_rgb, 4, 4, 12, &dst_short) != -AMPK_ERR_ARG) {
        fprintf(stderr, "[FAIL] jni img probe accepted short dst\n");
        goto done;
    }
    jint dim = Java_com_alienlang_ampk_Ampk_nativeImageEmbed(env, NULL, h, &ok_rgb, 4, 4, 12, &dst_ok);
    mock_buf tb_big = {rgb, (jlong)sizeof(rgb), 1}, tb_huge = {rgb, (jlong)INT32_MAX + 2, 1};
    jint tb_null = Java_com_alienlang_ampk_Ampk_nativeTokenBytes(env, NULL, h, 77, &tb_big);
    jint tb_ovf = Java_com_alienlang_ampk_Ampk_nativeTokenBytes(env, NULL, h, 78, &tb_huge);
    if (dim != 4 || g_last_len != 48u || memcmp(out, g_fake_emb, sizeof(g_fake_emb)) != 0 ||
        tb_null != -AMPK_ERR_ARG || tb_ovf != -AMPK_ERR_ARG) {
        fprintf(stderr, "[FAIL] jni img probe valid dim=%d len=%zu tb=%d,%d\n",
                (int)dim, g_last_len, (int)tb_null, (int)tb_ovf);
        goto done;
    }
    printf("[PASS] ampk_jni imageEmbed probe: exact backing extent forwarded (47 rejected, 48 accepted + 4 floats copied)\n");
    rc = 0;
done:
    if (Java_com_alienlang_ampk_Ampk_nativeClose(env, NULL, h) != AMPK_OK) {
        fprintf(stderr, "[FAIL] jni img probe nativeClose failed\n");
        rc = 1;
    }
    return rc;
}
