/* LP64 Android JNI boundary. Link the hidden leaves of lib/ml_mobile/jni_native.aln and ampk_jni_s.als alongside libampk.a. */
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
/* Operation * CAUSES + cause is the row of a diagnostic in ampk_jni_s.als. The first six operations are also the buffer
 * checks of jni_native.aln. PREFILL, VAD and everything from AUDIO to RESET return a status, the others a value. */
enum { TOKENIZE, PREFILL, LOGITS, BYTES, IMAGE, VAD, SAMPLE, AUDIO, VAD_RESET, APPEND, RESET, OPEN, HANDLE };
enum { ARGUMENT, BUFFER, FAILED, NO_RESULT, FULL, CAUSES };
_Static_assert(VAD == 5 && AUDIO == 7 && RESET == 10 && (HANDLE + 1) * CAUSES == 65, "order shared with the leaves");
extern int64_t ampk_jni_slot(void *, size_t, int64_t, int64_t);
extern int64_t ampk_jni_path(const void *, int64_t, char *, size_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t ampk_jni_error(char *, size_t, const char *, size_t);
extern int64_t ampk_jni_text(char *, size_t, int64_t);
extern int64_t ampk_jni_buffers(int64_t, uintptr_t, int64_t, uintptr_t, int64_t, int64_t, int64_t);
extern int64_t ampk_jni_bytes(uintptr_t, uint64_t, int64_t, int64_t);
extern int64_t ampk_jni_sampling(const ampk_sampling *, size_t);
extern int64_t ampk_jni_result(int64_t, int64_t, int64_t);

static pthread_mutex_t mutex = PTHREAD_MUTEX_INITIALIZER;
static uint64_t slots[64][2];
static _Thread_local char last_error[160];

/* Set this thread's diagnostic to msg, or without one to the bridge's own text. A success clears it in place instead. */
static void report(int text, const char *msg) {
    if (msg) ampk_jni_error(last_error, sizeof last_error, msg, strlen(msg));
    else ampk_jni_text(last_error, sizeof last_error, text);
}

static inline __attribute__((always_inline)) int64_t transition(int op, int64_t arg) {
    pthread_mutex_lock(&mutex);
    int64_t result = ampk_jni_slot(slots, sizeof slots, arg, op);
    pthread_mutex_unlock(&mutex);
    return result;
}

/* Acquire the model for op unless the buffer check failed (cap < 0). HANDLE takes the model out instead, to close it.
 * The mutex protects transitions only. A successful acquire excludes close until release. */
static ampk_model *lookup(int op, jlong h, int cap) {
    if (cap < 0) {
        report(op * CAUSES - cap - 1, NULL);
        return NULL;
    }
    int64_t p = transition(op == HANDLE ? CLOSE : ACQUIRE, h);
    if ((uintptr_t)p > 1) return (ampk_model *)(uintptr_t)p;
    if (!p && op == HANDLE) last_error[0] = 0;
    else report(HANDLE * CAUSES + (p ? BUFFER : ARGUMENT), NULL);
    return NULL;
}

typedef struct { void *p; jlong cap; } buffer;
static buffer direct(JNIEnv *env, jobject obj) {
    buffer b = {NULL, -2}; /* distinct from JNI's non-direct -1 */
    if (!obj) return b;
    b.p = (*env)->GetDirectBufferAddress(env, obj);
    b.cap = (*env)->GetDirectBufferCapacity(env, obj);
    return b;
}

/* End an acquired operation. The message can belong to the model, so copy it before the release. */
static __attribute__((noinline)) int finish(jlong h, int rc, int text, const char *msg) {
    if (rc) report(text, msg);
    else last_error[0] = 0;
    transition(RELEASE, h);
    return rc;
}

/* Shared path of every operation on an open model: check, acquire, call, copy out, finish. Each entry point passes a constant
 * op, so inlining leaves it only its own checks and call. `out` is the buffer that jni_native.aln treats as primary: the
 * destination, or the only input of prefill and audio. */
static inline __attribute__((always_inline)) jint run(JNIEnv *env, int op, jlong h, jobject in, jobject out,
                                                      jint a, jint b, jint c, const ampk_sampling *s) {
    int status = op == PREFILL || op == VAD || op >= AUDIO;
    buffer src = direct(env, in), dst = direct(env, out);
    int cap = 0;
    if (op <= VAD || op == AUDIO)
        cap = ampk_jni_buffers(op == AUDIO ? PREFILL : op, (uintptr_t)dst.p, dst.cap, (uintptr_t)src.p, src.cap, a, b);
    ampk_model *m = lookup(op, h, cap);
    if (!m) return status ? AMPK_ERR_ARG : -AMPK_ERR_ARG;

    ampk_err err = {0};
    int32_t value = 0;
    const uint8_t *bytes = NULL;
    const float *floats = NULL;
    size_t n = 0;
    int rc = AMPK_OK, why = FAILED;
    switch (op) {
    case TOKENIZE: rc = ampk_tokenize(m, src.p, a, b, dst.p, cap, &value, &err); break;
    case PREFILL: rc = ampk_prefill(m, dst.p, a, &err); break;
    case SAMPLE:
        rc = ampk_jni_sampling(s, sizeof *s);
        /* Without logits the API's unsupported-model or readiness error takes precedence. */
        if (rc && ampk_logits(m, NULL)) { why = ARGUMENT; break; }
        value = -1;
        rc = a ? ampk_decode(m, s, &value, &err) : ampk_sample(m, s, &value, &err);
        break;
    case APPEND: rc = ampk_append(m, a, &err); break;
    case RESET: rc = ampk_reset(m, a, &err); break;
    case AUDIO: rc = ampk_audio_encode(m, dst.p, a, &err); break;
    case VAD_RESET: rc = ampk_vad_reset(m, &err); break;
    case VAD: {
        float prob = 0;
        rc = ampk_vad_step(m, src.p, &prob, &err);
        if (rc == AMPK_OK) memcpy(dst.p, &prob, sizeof prob);
        break;
    }
    case LOGITS: floats = ampk_logits(m, &value); n = value; break;
    case BYTES: rc = ampk_token_bytes(m, a, &bytes, &n); break;
    case IMAGE:
        rc = ampk_image_embed(m, src.p, src.cap, a, b, c, &floats, &value, &err);
        n = value;
        break;
    }
    /* The result belongs to the model. Never release it before the checked copy. */
    if (rc == AMPK_OK && (op == LOGITS || op == BYTES || op == IMAGE)) {
        const void *data = op == BYTES ? (const void *)bytes : floats;
        int64_t size = ampk_jni_bytes((uintptr_t)data, n, dst.cap, op == BYTES ? 1 : 4);
        if (size > 0) memcpy(dst.p, data, (size_t)size);
        if (size < 0) { rc = AMPK_ERR_ARG; why = size == -1 ? NO_RESULT : FULL; }
        value = (jint)n;
    }
    return ampk_jni_result(finish(h, rc, op * CAUSES + why, why == FAILED ? err.message : NULL), value, status);
}

JNIEXPORT jlong JNICALL Java_com_alienlang_ampk_Ampk_nativeOpenPath(
    JNIEnv *env, jclass cls, jobject buf, jint len, jint threads, jint weights,
    jlong ceiling, jint no_pin, jint no_avail) {
    (void)cls;
    buffer b = direct(env, buf);
    char path[4096];
    int v = ampk_jni_path(b.p, b.cap, path, sizeof path, len, threads, weights, ceiling);
    if (v) {
        report(OPEN * CAUSES - v - 1, NULL);
        return -AMPK_ERR_ARG;
    }
    ampk_open_opts opts = {.threads = threads, .weights = weights, .memory_ceiling = ceiling,
                           .disable_thread_pinning = !!no_pin, .disable_avail_check = !!no_avail};
    ampk_model *m = NULL;
    ampk_err err = {0};
    int rc = ampk_open_path(path, &opts, &m, &err);
    if (rc) {
        report(OPEN * CAUSES + FAILED, err.message);
        return ampk_jni_result(rc, 0, 0);
    }
    jlong h = transition(INSTALL, (int64_t)(uintptr_t)m);
    last_error[0] = 0;
    if (h > 0) return h;
    ampk_close(m);
    report(OPEN * CAUSES + FULL, NULL);
    return h;
}

JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeClose(JNIEnv *env, jclass cls, jlong h) {
    (void)env; (void)cls;
    ampk_model *m = lookup(HANDLE, h, 0);
    if (!m) return AMPK_ERR_ARG;
    ampk_close(m);
    last_error[0] = 0;
    return AMPK_OK;
}

JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeTokenize(
    JNIEnv *env, jclass cls, jlong h, jobject text, jint len, jint flags, jobject out) {
    (void)cls;
    return run(env, TOKENIZE, h, text, out, len, flags, 0, NULL);
}

JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativePrefill(
    JNIEnv *env, jclass cls, jlong h, jobject tokens, jint count) {
    (void)cls;
    return run(env, PREFILL, h, NULL, tokens, count, 0, 0, NULL);
}

/* Sample and decode differ in one call, so they share a copy. */
static jint sample(jlong h, int decode, const ampk_sampling *s) {
    return run(NULL, SAMPLE, h, NULL, NULL, decode, 0, 0, s);
}

JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeSample(
    JNIEnv *env, jclass cls, jlong h, jdouble temp, jint k, jdouble p, jdouble min, jdouble rep, jlong seed) {
    (void)env; (void)cls;
    return sample(h, 0, &(ampk_sampling){temp, k, p, min, rep, seed});
}

JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeDecode(
    JNIEnv *env, jclass cls, jlong h, jdouble temp, jint k, jdouble p, jdouble min, jdouble rep, jlong seed) {
    (void)env; (void)cls;
    return sample(h, 1, &(ampk_sampling){temp, k, p, min, rep, seed});
}

JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeAppend(JNIEnv *env, jclass cls, jlong h, jint token) {
    (void)cls;
    return run(env, APPEND, h, NULL, NULL, token, 0, 0, NULL);
}

JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeReset(JNIEnv *env, jclass cls, jlong h, jint keep) {
    (void)cls;
    return run(env, RESET, h, NULL, NULL, keep, 0, 0, NULL);
}

JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeCopyLogits(JNIEnv *env, jclass cls, jlong h, jobject out) {
    (void)cls;
    return run(env, LOGITS, h, NULL, out, 0, 0, 0, NULL);
}

JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeTokenBytes(
    JNIEnv *env, jclass cls, jlong h, jint token, jobject out) {
    (void)cls;
    return run(env, BYTES, h, NULL, out, token, 0, 0, NULL);
}

JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeImageEmbed(
    JNIEnv *env, jclass cls, jlong h, jobject rgb, jint w, jint height, jint stride, jobject out) {
    (void)cls;
    return run(env, IMAGE, h, rgb, out, w, height, stride, NULL);
}

JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeAudioEncode(
    JNIEnv *env, jclass cls, jlong h, jobject pcm, jint n) {
    (void)cls;
    return run(env, AUDIO, h, NULL, pcm, n, 0, 0, NULL);
}

JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeVadStep(
    JNIEnv *env, jclass cls, jlong h, jobject pcm, jobject out) {
    (void)cls;
    return run(env, VAD, h, pcm, out, 0, 0, 0, NULL);
}

JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeVadReset(JNIEnv *env, jclass cls, jlong h) {
    (void)cls;
    return run(env, VAD_RESET, h, NULL, NULL, 0, 0, 0, NULL);
}

JNIEXPORT jstring JNICALL Java_com_alienlang_ampk_Ampk_nativeLastError(JNIEnv *env, jclass cls) {
    (void)cls;
    return (*env)->NewStringUTF(env, last_error);
}
