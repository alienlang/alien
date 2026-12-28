/* LP64 Android JNI boundary. Link the two hidden ampk_jni_s.als objects alongside libampk.a. */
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
_Static_assert(offsetof(ampk_open_opts, weights) == 0 && offsetof(ampk_open_opts, threads) == 8 &&
               offsetof(ampk_open_opts, memory_ceiling) == 16 && offsetof(ampk_open_opts, disable_avail_check) == 32 &&
               offsetof(ampk_open_opts, disable_thread_pinning) == 36, "JNI open options ABI");

enum { TOKENIZE, PREFILL, LOGITS, BYTES, IMAGE, VAD, SAMPLE, AUDIO, VAD_RESET, APPEND, RESET, OPEN, HANDLE };
enum { INSTALL, ACQUIRE, CLOSE, RELEASE };
/* Shared diagnostic layout: operation * CAUSES + cause. The native leaf pins
 * OPEN=11 and HANDLE=12; the text leaf has (HANDLE+1)*CAUSES rows. */
enum { ARGUMENT, BUFFER, FAILED, NO_RESULT, FULL, CAUSES };
_Static_assert(VAD == 5 && AUDIO == 7 && RESET == 10 && OPEN == 11 && HANDLE == 12 &&
               CAUSES == 5 && (HANDLE + 1) * CAUSES == 65, "JNI diagnostic row ABI");
typedef struct { int64_t value, diagnostic; } jni_handle;
typedef struct { int64_t result, copy; } jni_reply;
extern jni_handle ampk_jni_transition(void *, size_t, int64_t, int64_t);
extern int64_t ampk_jni_open_path(const void *, int64_t, char *, size_t, ampk_open_opts *, size_t,
                                  int64_t, int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t ampk_jni_error(char *, size_t, const char *, size_t);
extern int64_t ampk_jni_text(char *, size_t, int64_t);
extern int64_t ampk_jni_prepare(int64_t, uintptr_t, int64_t, uintptr_t, int64_t, int64_t, int64_t);
extern jni_reply ampk_jni_reply(int64_t, int64_t, int64_t, uintptr_t, uint64_t, int64_t);
extern int64_t ampk_jni_sampling(const ampk_sampling *, size_t);
static pthread_mutex_t mutex = PTHREAD_MUTEX_INITIALIZER;
static uint64_t slots[64][2];
static _Thread_local char last_error[160];

/* A negative diagnostic clears this thread's error. */
static void report(int text, const char *msg) {
    if (text < 0) last_error[0] = 0;
    else if (msg) ampk_jni_error(last_error, sizeof last_error, msg, strlen(msg));
    else ampk_jni_text(last_error, sizeof last_error, text);
}

static jni_handle transition(int op, int64_t arg) {
    pthread_mutex_lock(&mutex);
    jni_handle result = ampk_jni_transition(slots, sizeof slots, arg, op);
    pthread_mutex_unlock(&mutex);
    return result;
}

typedef struct { void *p; jlong cap; } buffer;
static buffer direct(JNIEnv *env, jobject obj) {
    buffer b = {NULL, -2}; /* distinct from JNI's non-direct -1 */
    if (!obj) return b;
    b.p = (*env)->GetDirectBufferAddress(env, obj);
    b.cap = (*env)->GetDirectBufferCapacity(env, obj);
    return b;
}

/* JNIEnv stays in direct(). A lease covers the runtime call, result copy and diagnostic. */
static jint run(JNIEnv *env, int op, jlong h, jobject in, jobject out,
                jint a, jint b, jint c, const ampk_sampling *s) {
    buffer src = direct(env, in), dst = direct(env, out);
    int cap = ampk_jni_prepare(op, (uintptr_t)dst.p, dst.cap, (uintptr_t)src.p, src.cap, a, b);
    jni_handle lease = {0, ~cap};
    if (cap >= 0) lease = transition(ACQUIRE, h);
    ampk_model *m = (ampk_model *)(uintptr_t)lease.value;
    if (!m) {
        report(lease.diagnostic, NULL);
        return ampk_jni_reply(op, AMPK_ERR_ARG, 0, 0, 0, 0).result;
    }

    ampk_err err = {0};
    int32_t value = 0;
    const uint8_t *bytes = NULL;
    const float *floats = NULL;
    float prob = 0;
    size_t n = 0;
    int rc = AMPK_OK, invalid_sampling = 0;
    switch (op) {
    case TOKENIZE: rc = ampk_tokenize(m, src.p, a, b, dst.p, cap, &value, &err); break;
    case PREFILL: rc = ampk_prefill(m, dst.p, a, &err); break;
    case SAMPLE:
        /* Without logits the API's unsupported-model or readiness error takes precedence.
         * Keep local validation separate from every signed runtime return code. */
        if (ampk_jni_sampling(s, sizeof *s) && ampk_logits(m, NULL)) { invalid_sampling = 1; break; }
        value = -1;
        rc = a ? ampk_decode(m, s, &value, &err) : ampk_sample(m, s, &value, &err);
        break;
    case APPEND: rc = ampk_append(m, a, &err); break;
    case RESET: rc = ampk_reset(m, a, &err); break;
    case AUDIO: rc = ampk_audio_encode(m, dst.p, a, &err); break;
    case VAD_RESET: rc = ampk_vad_reset(m, &err); break;
    case VAD: rc = ampk_vad_step(m, src.p, &prob, &err); break;
    case LOGITS: floats = ampk_logits(m, &value); break;
    case BYTES: rc = ampk_token_bytes(m, a, &bytes, &n); break;
    case IMAGE: rc = ampk_image_embed(m, src.p, src.cap, a, b, c, &floats, &value, &err); break;
    }
    const void *data = op == VAD ? (const void *)&prob : op == BYTES ? (const void *)bytes : floats;
    jni_reply reply = invalid_sampling ? (jni_reply){-AMPK_ERR_ARG, ~(SAMPLE * CAUSES + ARGUMENT)} :
                      ampk_jni_reply(op, rc, value, (uintptr_t)data, n, dst.cap);
    if (reply.copy > 0) memcpy(dst.p, data, (size_t)reply.copy);
    report(reply.copy < 0 ? ~reply.copy : -1, rc != 0 ? err.message : NULL);
    transition(RELEASE, h);
    return reply.result;
}

JNIEXPORT jlong JNICALL Java_com_alienlang_ampk_Ampk_nativeOpenPath(
    JNIEnv *env, jclass cls, jobject buf, jint len, jint threads, jint weights,
    jlong ceiling, jint no_pin, jint no_avail) {
    (void)cls;
    buffer b = direct(env, buf);
    char path[4096];
    ampk_open_opts opts = {0};
    int v = ampk_jni_open_path(b.p, b.cap, path, sizeof path, &opts, sizeof opts,
                               len, threads, weights, ceiling, no_pin, no_avail);
    if (v) {
        report(~v, NULL);
        return -AMPK_ERR_ARG;
    }
    ampk_model *m = NULL;
    ampk_err err = {0};
    int rc = ampk_open_path(path, &opts, &m, &err);
    if (rc) {
        report(OPEN * CAUSES + FAILED, err.message);
        return -(int64_t)rc;
    }
    jni_handle handle = transition(INSTALL, (uintptr_t)m);
    last_error[0] = 0;
    if (handle.diagnostic >= 0) {
        ampk_close(m);
        report(handle.diagnostic, NULL);
    }
    return handle.value;
}

JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeClose(JNIEnv *env, jclass cls, jlong h) {
    (void)env; (void)cls;
    jni_handle handle = transition(CLOSE, h);
    if (handle.value) ampk_close((ampk_model *)(uintptr_t)handle.value);
    report(handle.diagnostic, NULL);
    return handle.value ? AMPK_OK : AMPK_ERR_ARG;
}

JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeSample(
    JNIEnv *env, jclass cls, jlong h, jdouble temp, jint k, jdouble p, jdouble min, jdouble rep, jlong seed) {
    (void)env; (void)cls;
    return run(NULL, SAMPLE, h, NULL, NULL, 0, 0, 0, &(ampk_sampling){temp, k, p, min, rep, seed});
}

JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeDecode(
    JNIEnv *env, jclass cls, jlong h, jdouble temp, jint k, jdouble p, jdouble min, jdouble rep, jlong seed) {
    (void)env; (void)cls;
    return run(NULL, SAMPLE, h, NULL, NULL, 1, 0, 0, &(ampk_sampling){temp, k, p, min, rep, seed});
}

/* Status and value methods share the same dispatch. Keep each JNI signature explicit. */
#define JNI_RUN(name, params, op, in, out, a, b, c) \
    JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_native##name params { \
        (void)cls; \
        return run(env, op, h, in, out, a, b, c, NULL); \
    }

JNI_RUN(Tokenize, (JNIEnv *env, jclass cls, jlong h, jobject text, jint len, jint flags, jobject out),
        TOKENIZE, text, out, len, flags, 0)
JNI_RUN(Prefill, (JNIEnv *env, jclass cls, jlong h, jobject tokens, jint count), PREFILL, NULL, tokens, count, 0, 0)
JNI_RUN(Append, (JNIEnv *env, jclass cls, jlong h, jint token), APPEND, NULL, NULL, token, 0, 0)
JNI_RUN(Reset, (JNIEnv *env, jclass cls, jlong h, jint keep), RESET, NULL, NULL, keep, 0, 0)
JNI_RUN(CopyLogits, (JNIEnv *env, jclass cls, jlong h, jobject out), LOGITS, NULL, out, 0, 0, 0)
JNI_RUN(TokenBytes, (JNIEnv *env, jclass cls, jlong h, jint token, jobject out), BYTES, NULL, out, token, 0, 0)
JNI_RUN(ImageEmbed, (JNIEnv *env, jclass cls, jlong h, jobject rgb, jint w, jint height, jint stride, jobject out),
        IMAGE, rgb, out, w, height, stride)
JNI_RUN(AudioEncode, (JNIEnv *env, jclass cls, jlong h, jobject pcm, jint n), AUDIO, NULL, pcm, n, 0, 0)
JNI_RUN(VadStep, (JNIEnv *env, jclass cls, jlong h, jobject pcm, jobject out), VAD, pcm, out, 0, 0, 0)
JNI_RUN(VadReset, (JNIEnv *env, jclass cls, jlong h), VAD_RESET, NULL, NULL, 0, 0, 0)

#undef JNI_RUN

JNIEXPORT jstring JNICALL Java_com_alienlang_ampk_Ampk_nativeLastError(JNIEnv *env, jclass cls) {
    (void)cls;
    return (*env)->NewStringUTF(env, last_error);
}
