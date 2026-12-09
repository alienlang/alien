/* Host test for examples/ml_mobile/android/ampk_jni.c using a lightweight mock JNIEnv:
 * verifies zero-copy direct ByteBuffer prefill/tokenize/sample/append/decode/reset/logits/tokenBytes,
 * non-direct ByteBuffer refusal, short-buffer imageEmbed refusal (Section 7.2), stale handle ABA,
 * and bit-exact E2E parity with native ampk_* calls. */
#include <jni.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "ampk.h"

extern jlong Java_com_alienlang_ampk_Ampk_nativeOpenPath(
    JNIEnv *, jclass, jstring, jint, jint, jlong, jint, jint);
extern jint Java_com_alienlang_ampk_Ampk_nativeClose(JNIEnv *, jclass, jlong);
extern jint Java_com_alienlang_ampk_Ampk_nativeTokenize(JNIEnv *, jclass, jlong, jobject, jint, jint, jobject);
extern jint Java_com_alienlang_ampk_Ampk_nativePrefill(JNIEnv *, jclass, jlong, jobject, jint);
extern jint Java_com_alienlang_ampk_Ampk_nativeSample(JNIEnv *, jclass, jlong, jfloat, jint, jfloat, jfloat, jfloat, jlong);
extern jint Java_com_alienlang_ampk_Ampk_nativeAppend(JNIEnv *, jclass, jlong, jint);
extern jint Java_com_alienlang_ampk_Ampk_nativeDecode(JNIEnv *, jclass, jlong, jfloat, jint, jfloat, jfloat, jfloat, jlong);
extern jint Java_com_alienlang_ampk_Ampk_nativeReset(JNIEnv *, jclass, jlong, jint);
extern jobject Java_com_alienlang_ampk_Ampk_nativeLogitsView(JNIEnv *, jclass, jlong);
extern jint Java_com_alienlang_ampk_Ampk_nativeTokenBytes(JNIEnv *, jclass, jlong, jint, jobject);
extern jobject Java_com_alienlang_ampk_Ampk_nativeImageEmbed(JNIEnv *, jclass, jlong, jobject, jint, jint, jint);
extern jstring Java_com_alienlang_ampk_Ampk_nativeLastError(JNIEnv *, jclass);

typedef struct {
    void *ptr;
    jlong cap;
    int direct;
} mock_buf;

static mock_buf g_ret_buf;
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
    (void)e;
    g_ret_buf.ptr = addr;
    g_ret_buf.cap = cap;
    g_ret_buf.direct = 1;
    return (jobject)&g_ret_buf;
}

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

    /* 1. Open through JNI shim and verify generation-checked handle. */
    jlong h1 = Java_com_alienlang_ampk_Ampk_nativeOpenPath(
        env, NULL, (jstring)path, 2, AMPK_WEIGHTS_COPY, (jlong)(256ull * 1024ull * 1024ull), 0, 1);
    if (h1 <= 0) {
        fprintf(stderr, "[FAIL] jni openPath failed: %s\n",
                (const char *)Java_com_alienlang_ampk_Ampk_nativeLastError(env, NULL));
        return 1;
    }

    /* 2. Negative checks: non-direct ByteBuffer refused, short imageEmbed refused (Section 7.2). */
    int32_t toks[4] = {1, 2, 3, 4};
    mock_buf nondir = {toks, 16, 0};
    if (Java_com_alienlang_ampk_Ampk_nativePrefill(env, NULL, h1, &nondir, 4) != AMPK_ERR_ARG) {
        fprintf(stderr, "[FAIL] jni prefill accepted non-direct ByteBuffer\n");
        return 1;
    }
    mock_buf short_tok = {toks, 12, 1};
    if (Java_com_alienlang_ampk_Ampk_nativePrefill(env, NULL, h1, &short_tok, 4) != AMPK_ERR_ARG) {
        fprintf(stderr, "[FAIL] jni prefill accepted short direct ByteBuffer\n");
        return 1;
    }
    uint8_t rgb[16];
    memset(rgb, 0, sizeof(rgb));
    mock_buf short_rgb = {rgb, 16, 1};
    if (Java_com_alienlang_ampk_Ampk_nativeImageEmbed(env, NULL, h1, &short_rgb, 4, 4, 12) != NULL) {
        fprintf(stderr, "[FAIL] jni imageEmbed accepted short/unsupported buffer\n");
        return 1;
    }

    /* 3. Tokenize via direct ByteBuffer and verify round-trip tokenBytes. */
    const char *txt = "hello hi 1234'S jeho<|eot_id|>";
    int32_t tok_out[64];
    mock_buf tb_in = {(void *)(uintptr_t)txt, (jlong)strlen(txt), 1};
    mock_buf tb_out = {tok_out, (jlong)sizeof(tok_out), 1};
    jint nt = Java_com_alienlang_ampk_Ampk_nativeTokenize(env, NULL, h1, &tb_in, (jint)strlen(txt), 1, &tb_out);
    if (nt <= 0) {
        fprintf(stderr, "[FAIL] jni tokenize failed rc=%d err=%s\n", (int)nt,
                (const char *)Java_com_alienlang_ampk_Ampk_nativeLastError(env, NULL));
        return 1;
    }
    uint8_t dec_b[256];
    mock_buf tb_dec = {dec_b, (jlong)sizeof(dec_b), 1};
    jint bl = Java_com_alienlang_ampk_Ampk_nativeTokenBytes(env, NULL, h1, tok_out[0], &tb_dec);
    if (bl <= 0 || memcmp(dec_b, "hello", 5u) != 0) {
        fprintf(stderr, "[FAIL] jni tokenBytes mismatch bl=%d\n", (int)bl);
        return 1;
    }

    /* 4. Prefill + logitsView + sample + append + decode + reset + bit-exact parity vs direct C API. */
    mock_buf pb = {tok_out, (jlong)nt * 4, 1};
    if (Java_com_alienlang_ampk_Ampk_nativePrefill(env, NULL, h1, &pb, nt) != AMPK_OK) {
        fprintf(stderr, "[FAIL] jni prefill failed\n");
        return 1;
    }
    mock_buf *lv = (mock_buf *)Java_com_alienlang_ampk_Ampk_nativeLogitsView(env, NULL, h1);
    if (!lv || !lv->ptr || lv->cap <= 0 || (lv->cap % 4) != 0) {
        fprintf(stderr, "[FAIL] jni logitsView failed\n");
        return 1;
    }
    int vocab = (int)(lv->cap / 4);
    uint64_t jni_h = hash_f32((const float *)lv->ptr, vocab);
    jint d0 = Java_com_alienlang_ampk_Ampk_nativeDecode(env, NULL, h1, 0.0f, 0, 1.0f, 0.0f, 1.0f, 42);
    jint d1 = Java_com_alienlang_ampk_Ampk_nativeSample(env, NULL, h1, 0.0f, 0, 1.0f, 0.0f, 1.0f, 43);
    if (d0 < 0 || d1 < 0 || Java_com_alienlang_ampk_Ampk_nativeAppend(env, NULL, h1, d1) != AMPK_OK) {
        fprintf(stderr, "[FAIL] jni decode/sample/append failed d0=%d d1=%d\n", (int)d0, (int)d1);
        return 1;
    }
    if (Java_com_alienlang_ampk_Ampk_nativeReset(env, NULL, h1, 0) != AMPK_OK) {
        fprintf(stderr, "[FAIL] jni reset failed\n");
        return 1;
    }

    /* 5. Close & verify ABA generation safety (reopen gets new handle, old handle rejected). */
    if (Java_com_alienlang_ampk_Ampk_nativeClose(env, NULL, h1) != AMPK_OK) {
        fprintf(stderr, "[FAIL] jni close failed\n");
        return 1;
    }
    jlong h2 = Java_com_alienlang_ampk_Ampk_nativeOpenPath(
        env, NULL, (jstring)path, 2, AMPK_WEIGHTS_COPY, (jlong)(256ull * 1024ull * 1024ull), 0, 1);
    if (h2 <= 0 || h2 == h1) {
        fprintf(stderr, "[FAIL] jni ABA reopen handle collision h1=%lld h2=%lld\n", (long long)h1, (long long)h2);
        return 1;
    }
    if (Java_com_alienlang_ampk_Ampk_nativeAppend(env, NULL, h1, 1) != AMPK_ERR_ARG) {
        fprintf(stderr, "[FAIL] jni stale handle h1 accepted after close+reopen\n");
        return 1;
    }
    Java_com_alienlang_ampk_Ampk_nativeClose(env, NULL, h2);

    /* 6. Compare against direct C API bit-for-bit. */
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
    cs.seed = 43u;
    if (ampk_sample(cm, &cs, &cd1, &err) != AMPK_OK) { ampk_close(cm); return 1; }
    ampk_close(cm);
    if (cv != vocab || c_h != jni_h || cd0 != (int32_t)d0 || cd1 != (int32_t)d1) {
        fprintf(stderr, "[FAIL] jni != C parity hash=%016llx/%016llx dec=%d,%d/%d,%d\n",
                (unsigned long long)jni_h, (unsigned long long)c_h, (int)d0, (int)d1, (int)cd0, (int)cd1);
        return 1;
    }
    printf("[PASS] ampk_jni: direct-ByteBuffer zero-copy E2E, short-buffer/non-direct refusal, ABA (%lld!=%lld), hash=%016llx dec=%d,%d bit-exact with C\n",
           (long long)h1, (long long)h2, (unsigned long long)jni_h, (int)d0, (int)d1);
    return 0;
}
