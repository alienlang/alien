/* LP64 Android JNI boundary. Link the hidden lib/ml_mobile/jni_native.aln leaves alongside libampk.a. */
#include <jni.h>
#include <pthread.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>
#include "ampk.h"

_Static_assert(sizeof(size_t) == 8 && sizeof(void *) == 8 && sizeof(jdouble) == 8, "JNI LP64 ABI");
_Static_assert(AMPK_OK == 0 && AMPK_ERR_ARG == 1 && AMPK_ERR_MEMORY == 3, "JNI error ABI");
_Static_assert(sizeof(ampk_sampling) == 48 && offsetof(ampk_sampling, temperature) == 0 &&
               offsetof(ampk_sampling, top_k) == 8 && offsetof(ampk_sampling, top_p) == 16 &&
               offsetof(ampk_sampling, min_p) == 24 && offsetof(ampk_sampling, repetition_penalty) == 32 &&
               offsetof(ampk_sampling, seed) == 40, "JNI binary64 sampling ABI");

enum { INSTALL, ACQUIRE, CLOSE, RELEASE };
enum { TOKENIZE, WORDS, LOGITS, BYTES, IMAGE, VAD };
enum { VALUE, STATUS };
extern int64_t ampk_jni_slot(void *, size_t, int64_t, int64_t);
extern int64_t ampk_jni_path(const void *, int64_t, char *, size_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t ampk_jni_error(char *, size_t, const char *, size_t);
extern int64_t ampk_jni_buffers(int64_t, uintptr_t, int64_t, uintptr_t, int64_t, int64_t, int64_t);
extern int64_t ampk_jni_bytes(uintptr_t, uint64_t, int64_t, int64_t);
extern int64_t ampk_jni_sampling(const ampk_sampling *, size_t);
extern int64_t ampk_jni_result(int64_t, int64_t, int64_t);

static pthread_mutex_t mutex = PTHREAD_MUTEX_INITIALIZER;
static uint64_t slots[64][2];
static _Thread_local char last_error[160];

static void set_error(const char *msg) {
    ampk_jni_error(last_error, sizeof last_error, msg, msg ? strlen(msg) : 0);
}

static jint reject(const char *msg, int status) {
    set_error(msg);
    return ampk_jni_result(AMPK_ERR_ARG, 0, status);
}

static int64_t transition(int op, int64_t arg) {
    pthread_mutex_lock(&mutex);
    int64_t result = ampk_jni_slot(slots, sizeof slots, arg, op);
    pthread_mutex_unlock(&mutex);
    return result;
}

/* The mutex protects transitions only. A successful acquire excludes close until finish. */
static ampk_model *lookup(jlong h, int op) {
    int64_t p = transition(op, h);
    if ((uintptr_t)p > 1) return (ampk_model *)(uintptr_t)p;
    set_error(p ? "stale or busy handle" : (op == CLOSE ? NULL : "invalid handle"));
    return NULL;
}

static jint finish(jlong h, int rc, const char *msg, jint value, int status) {
    set_error(rc ? msg : NULL);
    transition(RELEASE, h);
    return ampk_jni_result(rc, value, status);
}

typedef struct { void *p; jlong cap; } buffer;
static buffer direct(JNIEnv *env, jobject obj) {
    if (!obj) return (buffer){NULL, -2}; /* distinct from JNI's non-direct -1 */
    return (buffer){(*env)->GetDirectBufferAddress(env, obj), (*env)->GetDirectBufferCapacity(env, obj)};
}

static int check(int op, buffer dst, buffer src, jint n, jint flags) {
    return ampk_jni_buffers(op, (uintptr_t)dst.p, dst.cap, (uintptr_t)src.p, src.cap, n, flags);
}

JNIEXPORT jlong JNICALL Java_com_alienlang_ampk_Ampk_nativeOpenPath(
    JNIEnv *env, jclass cls, jobject buf, jint len, jint threads, jint weights,
    jlong ceiling, jint no_pin, jint no_avail) {
    (void)cls;
    buffer b = direct(env, buf);
    char path[4096];
    int v = ampk_jni_path(b.p, b.cap, path, sizeof path, len, threads, weights, ceiling);
    if (v) return reject(v == -1 ? "invalid openPath arguments" :
                         "openPath requires direct UTF-8 ByteBuffer without embedded NUL", VALUE);
    ampk_open_opts opts = {.threads = threads, .weights = weights, .memory_ceiling = ceiling,
                           .disable_thread_pinning = !!no_pin, .disable_avail_check = !!no_avail};
    ampk_model *m = NULL;
    ampk_err err = {0};
    int rc = ampk_open_path(path, &opts, &m, &err);
    if (rc) {
        set_error(err.message ? err.message : "ampk_open_path failed");
        return ampk_jni_result(rc, 0, VALUE);
    }
    jlong h = transition(INSTALL, (int64_t)(uintptr_t)m);
    if (h <= 0) ampk_close(m);
    set_error(h <= 0 ? "JNI handle table full" : NULL);
    return h;
}

JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeClose(JNIEnv *env, jclass cls, jlong h) {
    (void)env; (void)cls;
    ampk_model *m = lookup(h, CLOSE);
    if (!m) return AMPK_ERR_ARG;
    ampk_close(m);
    set_error(NULL);
    return AMPK_OK;
}

JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeTokenize(
    JNIEnv *env, jclass cls, jlong h, jobject text, jint len, jint flags, jobject out) {
    (void)cls;
    buffer src = direct(env, text), dst = direct(env, out);
    int cap = check(TOKENIZE, dst, src, len, flags);
    if (cap < 0) return reject(cap == -1 ? "invalid tokenize args" :
                               "tokenize requires aligned direct ByteBuffers with sufficient capacity", VALUE);
    ampk_model *m = lookup(h, ACQUIRE);
    if (!m) return -AMPK_ERR_ARG;
    ampk_err err = {0};
    int32_t n = 0;
    int rc = ampk_tokenize(m, src.p, len, flags, dst.p, cap, &n, &err);
    return finish(h, rc, err.message, n, VALUE);
}

JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativePrefill(
    JNIEnv *env, jclass cls, jlong h, jobject tokens, jint count) {
    (void)cls;
    buffer b = direct(env, tokens);
    int v = check(WORDS, b, (buffer){0}, count, 0);
    if (v) return reject(v == -1 ? "invalid prefill args" :
                         "prefill requires 4-byte aligned direct ByteBuffer of >= 4*count bytes", STATUS);
    ampk_model *m = lookup(h, ACQUIRE);
    if (!m) return AMPK_ERR_ARG;
    ampk_err err = {0};
    int rc = ampk_prefill(m, b.p, count, &err);
    return finish(h, rc, err.message, 0, STATUS);
}

static jint sample(jlong h, const ampk_sampling *s, int decode) {
    ampk_model *m = lookup(h, ACQUIRE);
    if (!m) return -AMPK_ERR_ARG;
    int rc = ampk_jni_sampling(s, sizeof *s);
    /* Without logits the API's unsupported-model or readiness error takes precedence. */
    if (rc && ampk_logits(m, NULL)) return finish(h, rc, "invalid sampling arguments", 0, VALUE);
    ampk_err err = {0};
    int32_t tok = -1;
    rc = decode ? ampk_decode(m, s, &tok, &err) : ampk_sample(m, s, &tok, &err);
    return finish(h, rc, err.message, tok, VALUE);
}

JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeSample(
    JNIEnv *env, jclass cls, jlong h, jdouble temp, jint k, jdouble p, jdouble min, jdouble rep, jlong seed) {
    (void)env; (void)cls;
    return sample(h, &(ampk_sampling){temp, k, p, min, rep, seed}, 0);
}

JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeDecode(
    JNIEnv *env, jclass cls, jlong h, jdouble temp, jint k, jdouble p, jdouble min, jdouble rep, jlong seed) {
    (void)env; (void)cls;
    return sample(h, &(ampk_sampling){temp, k, p, min, rep, seed}, 1);
}

JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeAppend(JNIEnv *env, jclass cls, jlong h, jint token) {
    (void)env; (void)cls;
    ampk_model *m = lookup(h, ACQUIRE);
    if (!m) return AMPK_ERR_ARG;
    ampk_err err = {0};
    int rc = ampk_append(m, token, &err);
    return finish(h, rc, err.message, 0, STATUS);
}

JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeReset(JNIEnv *env, jclass cls, jlong h, jint keep) {
    (void)env; (void)cls;
    ampk_model *m = lookup(h, ACQUIRE);
    if (!m) return AMPK_ERR_ARG;
    ampk_err err = {0};
    int rc = ampk_reset(m, keep, &err);
    return finish(h, rc, err.message, 0, STATUS);
}

/* The source belongs to the model. Never release it before the checked copy. */
static jint copy_result(jlong h, buffer dst, const void *src, uint64_t n, int width,
                        const char *unavailable, const char *small) {
    int64_t bytes = ampk_jni_bytes((uintptr_t)src, n, dst.cap, width);
    if (bytes < 0) return finish(h, AMPK_ERR_ARG, bytes == -1 ? unavailable : small, 0, VALUE);
    if (bytes) memcpy(dst.p, src, (size_t)bytes);
    return finish(h, AMPK_OK, NULL, (jint)n, VALUE);
}

JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeCopyLogits(JNIEnv *env, jclass cls, jlong h, jobject out) {
    (void)cls;
    buffer dst = direct(env, out);
    int v = check(LOGITS, dst, (buffer){0}, 0, 0);
    if (v) return reject(v == -1 ? "null dst ByteBuffer" : "copyLogits requires 4-byte aligned direct ByteBuffer", VALUE);
    ampk_model *m = lookup(h, ACQUIRE);
    if (!m) return -AMPK_ERR_ARG;
    int32_t vocab = 0;
    const float *lg = ampk_logits(m, &vocab);
    return copy_result(h, dst, lg, vocab, 4, "logits unavailable", "copyLogits dst ByteBuffer too small");
}

JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeTokenBytes(
    JNIEnv *env, jclass cls, jlong h, jint token, jobject out) {
    (void)cls;
    buffer dst = direct(env, out);
    int v = check(BYTES, dst, (buffer){0}, 0, 0);
    if (v) return reject(v == -1 ? "null dst ByteBuffer" : "dst must be a direct ByteBuffer", VALUE);
    ampk_model *m = lookup(h, ACQUIRE);
    if (!m) return -AMPK_ERR_ARG;
    const uint8_t *bytes = NULL;
    size_t len = 0;
    int rc = ampk_token_bytes(m, token, &bytes, &len);
    const char *msg = "tokenBytes failed or dst too small";
    return rc ? finish(h, rc, msg, 0, VALUE) : copy_result(h, dst, bytes, len, 1, msg, msg);
}

JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeImageEmbed(
    JNIEnv *env, jclass cls, jlong h, jobject rgb, jint w, jint height, jint stride, jobject out) {
    (void)cls;
    buffer src = direct(env, rgb), dst = direct(env, out);
    int v = check(IMAGE, dst, src, 0, 0);
    if (v) return reject(v == -1 ? "null rgb or dst ByteBuffer" :
                         "imageEmbed requires direct ByteBuffers (4-byte aligned dst)", VALUE);
    ampk_model *m = lookup(h, ACQUIRE);
    if (!m) return -AMPK_ERR_ARG;
    const float *emb = NULL;
    int32_t dim = 0;
    ampk_err err = {0};
    int rc = ampk_image_embed(m, src.p, src.cap, w, height, stride, &emb, &dim, &err);
    if (rc) return finish(h, rc, err.message ? err.message : "imageEmbed failed", 0, VALUE);
    const char *msg = "imageEmbed dst ByteBuffer too small";
    return copy_result(h, dst, emb, dim, 4, msg, msg);
}

#if !defined(AMPK_JNI_IMG_PROBE)
JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeAudioEncode(
    JNIEnv *env, jclass cls, jlong h, jobject pcm, jint n) {
    (void)cls;
    buffer b = direct(env, pcm);
    int v = check(WORDS, b, (buffer){0}, n, 0);
    if (v) return reject(v == -1 ? "invalid audioEncode args" :
                         "audioEncode requires 4-byte aligned direct ByteBuffer of >= 4*n_samples bytes", STATUS);
    ampk_model *m = lookup(h, ACQUIRE);
    if (!m) return AMPK_ERR_ARG;
    ampk_err err = {0};
    int rc = ampk_audio_encode(m, b.p, n, &err);
    return finish(h, rc, err.message ? err.message : "audioEncode failed", 0, STATUS);
}

JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeVadStep(
    JNIEnv *env, jclass cls, jlong h, jobject pcm, jobject out) {
    (void)cls;
    buffer src = direct(env, pcm), dst = direct(env, out);
    int v = check(VAD, dst, src, 0, 0);
    if (v) return reject(v == -1 ? "null pcm or out_prob ByteBuffer" :
                         "vadStep requires 4-byte aligned direct ByteBuffers (pcm >= 2048 B, out >= 4 B)", STATUS);
    ampk_model *m = lookup(h, ACQUIRE);
    if (!m) return AMPK_ERR_ARG;
    float prob = 0;
    ampk_err err = {0};
    int rc = ampk_vad_step(m, src.p, &prob, &err);
    if (rc == AMPK_OK) memcpy(dst.p, &prob, sizeof prob);
    return finish(h, rc, err.message ? err.message : "vadStep failed", 0, STATUS);
}

JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeVadReset(JNIEnv *env, jclass cls, jlong h) {
    (void)env; (void)cls;
    ampk_model *m = lookup(h, ACQUIRE);
    if (!m) return AMPK_ERR_ARG;
    ampk_err err = {0};
    int rc = ampk_vad_reset(m, &err);
    return finish(h, rc, err.message ? err.message : "vadReset failed", 0, STATUS);
}
#endif

JNIEXPORT jstring JNICALL Java_com_alienlang_ampk_Ampk_nativeLastError(JNIEnv *env, jclass cls) {
    (void)cls;
    return (*env)->NewStringUTF(env, last_error);
}
