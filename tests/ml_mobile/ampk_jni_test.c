/* Host test for examples/ml_mobile/android/ampk_jni.c using a lightweight mock JNIEnv:
 *   - Default mode: exercises zero-copy direct ByteBuffer prefill/tokenize/sample/append/decode/
 *     reset/copyLogits/tokenBytes, misaligned & non-direct ByteBuffer refusal, jdouble sNaN FP-env
 *     preservation, stale handle ABA, and bit-exact E2E parity with native ampk_* calls.
 *   - `-DAMPK_JNI_IMG_PROBE`: links a recording ampk_image_embed test double (no real model needed)
 *     proving ampk_jni.c forwards the exact direct-ByteBuffer capacity as `len` (rejecting short
 *     buffers while succeeding and copying valid embeddings into caller's direct dst buffer). */
#include <fenv.h>
#include <jni.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "ampk.h"

extern jlong Java_com_alienlang_ampk_Ampk_nativeOpenPath(
    JNIEnv *, jclass, jobject, jint, jint, jint, jlong, jint, jint);
extern jint Java_com_alienlang_ampk_Ampk_nativeClose(JNIEnv *, jclass, jlong);
extern jint Java_com_alienlang_ampk_Ampk_nativeTokenize(JNIEnv *, jclass, jlong, jobject, jint, jint, jobject);
extern jint Java_com_alienlang_ampk_Ampk_nativePrefill(JNIEnv *, jclass, jlong, jobject, jint);
extern jint Java_com_alienlang_ampk_Ampk_nativeSample(JNIEnv *, jclass, jlong, jdouble, jint, jdouble, jdouble, jdouble, jlong);
extern jint Java_com_alienlang_ampk_Ampk_nativeAppend(JNIEnv *, jclass, jlong, jint);
extern jint Java_com_alienlang_ampk_Ampk_nativeDecode(JNIEnv *, jclass, jlong, jdouble, jint, jdouble, jdouble, jdouble, jlong);
extern jint Java_com_alienlang_ampk_Ampk_nativeReset(JNIEnv *, jclass, jlong, jint);
extern jint Java_com_alienlang_ampk_Ampk_nativeCopyLogits(JNIEnv *, jclass, jlong, jobject);
extern jint Java_com_alienlang_ampk_Ampk_nativeTokenBytes(JNIEnv *, jclass, jlong, jint, jobject);
extern jint Java_com_alienlang_ampk_Ampk_nativeImageEmbed(JNIEnv *, jclass, jlong, jobject, jint, jint, jint, jobject);
extern jstring Java_com_alienlang_ampk_Ampk_nativeLastError(JNIEnv *, jclass);

typedef struct {
    void *ptr;
    jlong cap;
    int direct;
} mock_buf;

static char g_ret_str[256];

static const char *m_get_str(JNIEnv *e, jstring s, jboolean *ic) {
    (void)e;
    if (ic) *ic = 0u;
    return (const char *)s;
}
static void m_rel_str(JNIEnv *e, jstring s, const char *u) { (void)e; (void)s; (void)u; }
static jstring m_new_str(JNIEnv *e, const char *u) {
    (void)e;
    size_t n = u ? strlen(u) : 0u;
    if (n >= sizeof(g_ret_str)) n = sizeof(g_ret_str) - 1u;
    if (n > 0u) memcpy(g_ret_str, u, n);
    g_ret_str[n] = '\0';
    return (jstring)g_ret_str;
}
static void *m_buf_addr(JNIEnv *e, jobject b) {
    (void)e;
    mock_buf *mb = (mock_buf *)b;
    return (mb && mb->direct) ? mb->ptr : NULL;
}
static jlong m_buf_cap(JNIEnv *e, jobject b) {
    (void)e;
    mock_buf *mb = (mock_buf *)b;
    return (mb && mb->direct) ? mb->cap : -1;
}
static jobject m_new_buf(JNIEnv *e, void *addr, jlong cap) {
    (void)e; (void)addr; (void)cap;
    return NULL;
}

#if defined(AMPK_JNI_IMG_PROBE)
static int g_dummy_model;
static size_t g_last_len = 0u;
static const float g_fake_emb[4] = {1.5f, -2.25f, 3.0f, 0.5f};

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
    uint8_t rgb[64];
    float out[4] = {0, 0, 0, 0};
    memset(rgb, 7, sizeof(rgb));
    mock_buf short_rgb = {rgb, 47, 1};
    mock_buf ok_rgb = {rgb, 48, 1};
    mock_buf dst_ok = {out, 16, 1};
    mock_buf dst_short = {out, 12, 1};
    mock_buf dst_mis = {rgb + 1, 16, 1};
    if (h <= 0) return 1;
    /* Short backing buffer (47 < 4*12=48): must pass exact len=47 and return -AMPK_ERR_ARG! */
    if (Java_com_alienlang_ampk_Ampk_nativeImageEmbed(env, NULL, h, &short_rgb, 4, 4, 12, &dst_ok) != -AMPK_ERR_ARG ||
        g_last_len != 47u) {
        fprintf(stderr, "[FAIL] jni img probe short-buf len=%zu\n", g_last_len);
        return 1;
    }
    /* Misaligned dst buffer must be rejected before calling ampk_image_embed. */
    if (Java_com_alienlang_ampk_Ampk_nativeImageEmbed(env, NULL, h, &ok_rgb, 4, 4, 12, &dst_mis) != -AMPK_ERR_ARG) {
        fprintf(stderr, "[FAIL] jni img probe accepted misaligned dst\n");
        return 1;
    }
    /* Short dst buffer (12 < 16) must fail cleanly. */
    if (Java_com_alienlang_ampk_Ampk_nativeImageEmbed(env, NULL, h, &ok_rgb, 4, 4, 12, &dst_short) != -AMPK_ERR_ARG) {
        fprintf(stderr, "[FAIL] jni img probe accepted short dst\n");
        return 1;
    }
    /* Exact backing buffer (48 == 4*12): must pass len=48 and copy 4 floats into caller's direct dst! */
    jint dim = Java_com_alienlang_ampk_Ampk_nativeImageEmbed(env, NULL, h, &ok_rgb, 4, 4, 12, &dst_ok);
    /* Oversized or NULL-pointer tokenBytes must fail closed with -AMPK_ERR_ARG (never negative len wrap).
     * tb_huge gives cap > INT32_MAX so len > cap is false and the INT32_MAX guard itself is pinned. */
    mock_buf tb_big = {rgb, (jlong)sizeof(rgb), 1};
    mock_buf tb_huge = {rgb, (jlong)INT32_MAX + 2, 1};
    jint tb_null = Java_com_alienlang_ampk_Ampk_nativeTokenBytes(env, NULL, h, 77, &tb_big);
    jint tb_ovf = Java_com_alienlang_ampk_Ampk_nativeTokenBytes(env, NULL, h, 78, &tb_huge);
    Java_com_alienlang_ampk_Ampk_nativeClose(env, NULL, h);
    if (dim != 4 || g_last_len != 48u || memcmp(out, g_fake_emb, sizeof(g_fake_emb)) != 0 ||
        tb_null != -AMPK_ERR_ARG || tb_ovf != -AMPK_ERR_ARG) {
        fprintf(stderr, "[FAIL] jni img probe valid dim=%d len=%zu tb=%d,%d\n",
                (int)dim, g_last_len, (int)tb_null, (int)tb_ovf);
        return 1;
    }
    printf("[PASS] ampk_jni imageEmbed probe: exact backing extent forwarded (47 rejected, 48 accepted + 4 floats copied)\n");
    return 0;
}
#else
static uint64_t hash_f32(const float *p, int n) {
    uint64_t h = 14695981039346656037ull;
    for (int i = 0; i < n; i++) {
        uint32_t u = 0u;
        memcpy(&u, p + i, 4u);
        h ^= (uint64_t)u;
        h *= 1099511628211ull;
    }
    return h;
}

int main(int argc, char **argv) {
    if (argc != 2) { fprintf(stderr, "usage: ampk_jni_test <model.ampk>\n"); return 2; }
    const char *path = argv[1];
    JNINativeInterface iface = {m_get_str, m_rel_str, m_new_str, m_buf_addr, m_buf_cap, m_new_buf};
    JNIEnv env_val = &iface;
    JNIEnv *env = &env_val;

    /* 1. Reject embedded-NUL path, then open via standard UTF-8 direct ByteBuffer (supports supplementary Unicode). */
    char nul_path[8] = {'a', '\0', 'b', '\0', 0, 0, 0, 0};
    mock_buf nul_pb = {nul_path, 3, 1};
    if (Java_com_alienlang_ampk_Ampk_nativeOpenPath(env, NULL, &nul_pb, 3, 2, 0, 65536, 0, 1) != -AMPK_ERR_ARG) {
        fprintf(stderr, "[FAIL] jni openPath accepted embedded-NUL path\n");
        return 1;
    }
    mock_buf path_pb = {(void *)(uintptr_t)path, (jlong)strlen(path), 1};
    jlong h1 = Java_com_alienlang_ampk_Ampk_nativeOpenPath(
        env, NULL, &path_pb, (jint)strlen(path), 2, AMPK_WEIGHTS_COPY, (jlong)(256ull * 1024ull * 1024ull), 0, 1);
    if (h1 <= 0) {
        fprintf(stderr, "[FAIL] jni openPath failed: %s\n",
                (const char *)Java_com_alienlang_ampk_Ampk_nativeLastError(env, NULL));
        return 1;
    }

    /* 2. Negative checks: non-direct, short, and unaligned ByteBuffers refused. */
    int32_t toks[4] = {1, 2, 3, 4};
    uint8_t raw_mis[32];
    memset(raw_mis, 0, sizeof(raw_mis));
    mock_buf nondir = {toks, 16, 0};
    mock_buf short_tok = {toks, 12, 1};
    mock_buf mis_tok = {raw_mis + 1, 16, 1};
    if (Java_com_alienlang_ampk_Ampk_nativePrefill(env, NULL, h1, &nondir, 4) != AMPK_ERR_ARG ||
        Java_com_alienlang_ampk_Ampk_nativePrefill(env, NULL, h1, &short_tok, 4) != AMPK_ERR_ARG ||
        Java_com_alienlang_ampk_Ampk_nativePrefill(env, NULL, h1, &mis_tok, 4) != AMPK_ERR_ARG) {
        fprintf(stderr, "[FAIL] jni prefill accepted non-direct/short/misaligned ByteBuffer\n");
        return 1;
    }
    const char *txt = "hello hi 1234'S jeho<|eot_id|>";
    mock_buf tb_in = {(void *)(uintptr_t)txt, (jlong)strlen(txt), 1};
    if (Java_com_alienlang_ampk_Ampk_nativeTokenize(env, NULL, h1, &tb_in, (jint)strlen(txt), 1, &mis_tok) != -AMPK_ERR_ARG) {
        fprintf(stderr, "[FAIL] jni tokenize accepted misaligned output ByteBuffer\n");
        return 1;
    }

    /* 3. Tokenize via aligned direct ByteBuffer and verify round-trip tokenBytes. */
    int32_t tok_out[64];
    mock_buf tb_out = {tok_out, (jlong)sizeof(tok_out), 1};
    jint nt = Java_com_alienlang_ampk_Ampk_nativeTokenize(env, NULL, h1, &tb_in, (jint)strlen(txt), 1, &tb_out);
    if (nt <= 0) {
        fprintf(stderr, "[FAIL] jni tokenize failed rc=%d\n", (int)nt);
        return 1;
    }
    uint8_t dec_b[256];
    mock_buf tb_dec = {dec_b, (jlong)sizeof(dec_b), 1};
    jint bl = Java_com_alienlang_ampk_Ampk_nativeTokenBytes(env, NULL, h1, tok_out[0], &tb_dec);
    if (bl <= 0 || memcmp(dec_b, "hello", 5u) != 0) {
        fprintf(stderr, "[FAIL] jni tokenBytes mismatch bl=%d\n", (int)bl);
        return 1;
    }

    /* 4. Prefill + copyLogits (no raw pointer exposure!) + sNaN FP-env clean + sample/append/decode/reset. */
    mock_buf pb = {tok_out, (jlong)nt * 4, 1};
    if (Java_com_alienlang_ampk_Ampk_nativePrefill(env, NULL, h1, &pb, nt) != AMPK_OK) return 1;
    float logits_copy[512];
    mock_buf lb_short = {logits_copy, 16, 1};
    mock_buf lb_ok = {logits_copy, (jlong)sizeof(logits_copy), 1};
    if (Java_com_alienlang_ampk_Ampk_nativeCopyLogits(env, NULL, h1, &lb_short) != -AMPK_ERR_ARG ||
        Java_com_alienlang_ampk_Ampk_nativeCopyLogits(env, NULL, h1, &mis_tok) != -AMPK_ERR_ARG) {
        fprintf(stderr, "[FAIL] jni copyLogits accepted short or misaligned dst\n");
        return 1;
    }
    jint vocab = Java_com_alienlang_ampk_Ampk_nativeCopyLogits(env, NULL, h1, &lb_ok);
    if (vocab <= 0 || vocab > 512) {
        fprintf(stderr, "[FAIL] jni copyLogits failed vocab=%d\n", (int)vocab);
        return 1;
    }
    uint64_t jni_h = hash_f32(logits_copy, (int)vocab);

    /* sNaN double passed to nativeSample must fail with -AMPK_ERR_ARG without raising FE_INVALID! */
    uint64_t snan_u = 0x7ff0000000000001ull;
    jdouble snan_d = 0.0;
    memcpy(&snan_d, &snan_u, sizeof(snan_d));
    feclearexcept(FE_ALL_EXCEPT);
    jint s_rc = Java_com_alienlang_ampk_Ampk_nativeSample(env, NULL, h1, snan_d, 0, 1.0, 0.0, 1.0, 0);
    int raised = fetestexcept(FE_INVALID);
    if (s_rc != -AMPK_ERR_ARG || raised != 0) {
        fprintf(stderr, "[FAIL] jni sNaN sample rc=%d FE_INVALID=%d\n", (int)s_rc, raised);
        return 1;
    }

    jint d0 = Java_com_alienlang_ampk_Ampk_nativeDecode(env, NULL, h1, 0.0, 0, 1.0, 0.0, 1.0, 42);
    jint d1 = Java_com_alienlang_ampk_Ampk_nativeSample(env, NULL, h1, 0.7, 0, 0.9, 0.0, 1.0, 43);
    if (d0 < 0 || d1 < 0 || Java_com_alienlang_ampk_Ampk_nativeAppend(env, NULL, h1, d1) != AMPK_OK) return 1;
    if (Java_com_alienlang_ampk_Ampk_nativeReset(env, NULL, h1, 0) != AMPK_OK) return 1;

    /* 5. Close & verify ABA generation safety. */
    if (Java_com_alienlang_ampk_Ampk_nativeClose(env, NULL, h1) != AMPK_OK) return 1;
    jlong h2 = Java_com_alienlang_ampk_Ampk_nativeOpenPath(
        env, NULL, &path_pb, (jint)strlen(path), 2, AMPK_WEIGHTS_COPY, (jlong)(256ull * 1024ull * 1024ull), 0, 1);
    if (h2 <= 0 || h2 == h1 || Java_com_alienlang_ampk_Ampk_nativeAppend(env, NULL, h1, 1) != AMPK_ERR_ARG) return 1;
    Java_com_alienlang_ampk_Ampk_nativeClose(env, NULL, h2);

    /* 6. Compare against direct C API bit-for-bit (incl. exact binary64 top_p=0.9!). */
    ampk_open_opts opts;
    memset(&opts, 0, sizeof(opts));
    opts.threads = 2u;
    opts.disable_avail_check = 1u;
    opts.memory_ceiling = 256ull * 1024ull * 1024ull;
    ampk_model *cm = NULL;
    ampk_err err = {0, NULL};
    if (ampk_open_path(path, &opts, &cm, &err) != AMPK_OK) return 1;
    if (ampk_prefill(cm, tok_out, nt, &err) != AMPK_OK) { ampk_close(cm); return 1; }
    int32_t cv = 0;
    const float *clg = ampk_logits(cm, &cv);
    uint64_t c_h = hash_f32(clg, cv);
    ampk_sampling cs = {0.0, 0, 1.0, 0.0, 1.0, 42u};
    int32_t cd0 = -1, cd1 = -1;
    if (ampk_decode(cm, &cs, &cd0, &err) != AMPK_OK) { ampk_close(cm); return 1; }
    ampk_sampling cs1 = {0.7, 0, 0.9, 0.0, 1.0, 43u};
    if (ampk_sample(cm, &cs1, &cd1, &err) != AMPK_OK) { ampk_close(cm); return 1; }
    ampk_close(cm);
    if (cv != (int32_t)vocab || c_h != jni_h || cd0 != (int32_t)d0 || cd1 != (int32_t)d1) {
        fprintf(stderr, "[FAIL] jni != C parity hash=%016llx/%016llx dec=%d,%d/%d,%d\n",
                (unsigned long long)jni_h, (unsigned long long)c_h, (int)d0, (int)d1, (int)cd0, (int)cd1);
        return 1;
    }
    printf("[PASS] ampk_jni: copyLogits/align/sNaN-clean/ABA (%lld!=%lld), hash=%016llx dec=%d,%d bit-exact with C\n",
           (long long)h1, (long long)h2, (unsigned long long)jni_h, (int)d0, (int)d1);
    return 0;
}
#endif
