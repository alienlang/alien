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
/* Shared diagnostic layout: operation * CAUSES + cause. The native leaf pins
 * OPEN=11 and HANDLE=12; the text leaf has (HANDLE+1)*CAUSES rows. */
enum { ARGUMENT, BUFFER, FAILED, NO_RESULT, FULL, CAUSES };
_Static_assert(VAD == 5 && AUDIO == 7 && RESET == 10 && OPEN == 11 && HANDLE == 12 &&
               CAUSES == 5 && (HANDLE + 1) * CAUSES == 65, "JNI diagnostic row ABI");
/* Actions that the native leaf asks for besides a runtime call, which it names by its operation. */
enum { PROBE = HANDLE + 1, TRANSITION, COPY, DISCARD, REPORT, DONE };
_Static_assert(DONE == 18, "JNI action ABI");
typedef struct { void *p; jlong cap; } buffer;
typedef struct { ampk_open_opts opts; char path[4096]; } jni_open;
/* One native method call, mirrored by JniCall in the native leaf. */
typedef struct {
    int64_t script, phase, handle, move, outcome, diagnostic, rc, result, text;
    int32_t op, a, b, cap, value;
    float prob;
    buffer in, out;
    ampk_model *model;
    ampk_err err;
    union { const void *data; const uint8_t *bytes; const float *floats; };
    size_t n;
} jni_call;
_Static_assert(sizeof(jni_call) == 168 && offsetof(jni_call, handle) == 16 && offsetof(jni_call, outcome) == 32 &&
               offsetof(jni_call, rc) == 48 && offsetof(jni_call, op) == 72 && offsetof(jni_call, value) == 88 &&
               offsetof(jni_call, in) == 96 && offsetof(jni_call, out) == 112 && offsetof(jni_call, model) == 128 &&
               offsetof(jni_call, err) == 136 && offsetof(jni_call, data) == 152 && offsetof(jni_call, n) == 160 &&
               sizeof(jni_open) == 4160 && offsetof(jni_open, path) == 64, "JNI call ABI");
extern int64_t ampk_jni_step(jni_call *, size_t, void *, size_t, const void *, int64_t);
extern int64_t ampk_jni_transition(void *, size_t, jni_call *, size_t);
extern int64_t ampk_jni_report(char *, size_t, int64_t, const char *);
static pthread_mutex_t mutex = PTHREAD_MUTEX_INITIALIZER;
static uint64_t slots[64][2];
static _Thread_local char last_error[160];

static buffer direct(JNIEnv *env, jobject obj) {
    buffer b = {NULL, -2}; /* distinct from JNI's non-direct -1 */
    if (!obj) return b;
    b.p = (*env)->GetDirectBufferAddress(env, obj);
    b.cap = (*env)->GetDirectBufferCapacity(env, obj);
    return b;
}

/* JNIEnv stays in direct(). The leaf validates arguments, tracks the lease and plans the reply; C makes the calls it
 * asks for. A lease covers the runtime call, result copy and diagnostic. arg is the operation's own record: an
 * ampk_sampling, a jni_open, or the stride of an image. */
static jlong run(JNIEnv *env, int op, jlong h, jobject in, jobject out, jint a, jint b, void *arg) {
    size_t size = op == OPEN ? sizeof(jni_open) : op == SAMPLE ? sizeof(ampk_sampling) : 0;
    buffer src = direct(env, in), dst = direct(env, out);
    jni_call k = {.handle = h, .op = op, .a = a, .b = b, .in = src, .out = dst};
    for (;;) {
        switch (ampk_jni_step(&k, sizeof k, arg, size, src.p, src.cap)) {
        case TOKENIZE: k.rc = ampk_tokenize(k.model, src.p, a, b, dst.p, k.cap, &k.value, &k.err); break;
        case PREFILL: k.rc = ampk_prefill(k.model, dst.p, a, &k.err); break;
        case LOGITS: k.floats = ampk_logits(k.model, &k.value); break;
        case BYTES: k.rc = ampk_token_bytes(k.model, a, &k.bytes, &k.n); break;
        case IMAGE:
            k.rc = ampk_image_embed(k.model, src.p, src.cap, a, b, *(jint *)arg, &k.floats, &k.value, &k.err);
            break;
        case VAD: k.floats = &k.prob; k.rc = ampk_vad_step(k.model, src.p, &k.prob, &k.err); break;
        case SAMPLE: k.rc = (a ? ampk_decode : ampk_sample)(k.model, arg, &k.value, &k.err); break;
        case AUDIO: k.rc = ampk_audio_encode(k.model, dst.p, a, &k.err); break;
        case VAD_RESET: k.rc = ampk_vad_reset(k.model, &k.err); break;
        case APPEND: k.rc = ampk_append(k.model, a, &k.err); break;
        case RESET: k.rc = ampk_reset(k.model, a, &k.err); break;
        case OPEN: k.rc = ampk_open_path(((jni_open *)arg)->path, arg, &k.model, &k.err); break;
        case PROBE: k.floats = ampk_logits(k.model, NULL); break;
        case TRANSITION:
            pthread_mutex_lock(&mutex);
            ampk_jni_transition(slots, sizeof slots, &k, sizeof k);
            pthread_mutex_unlock(&mutex);
            break;
        case COPY: memcpy(dst.p, k.data, k.n); break;
        case DISCARD: ampk_close(k.model); break;
        case REPORT: ampk_jni_report(last_error, sizeof last_error, k.text, k.err.message); break;
        default: return k.result;
        }
    }
}

/* Every method shares the same dispatch. Keep each JNI signature explicit. */
#define JNI_RUN(type, name, params, op, h, in, out, a, b, arg) \
    JNIEXPORT type JNICALL Java_com_alienlang_ampk_Ampk_native##name params { \
        (void)cls; \
        return run(env, op, h, in, out, a, b, arg); \
    }

JNI_RUN(jlong, OpenPath, (JNIEnv *env, jclass cls, jobject buf, jint len, jint threads, jint weights,
                          jlong ceiling, jint no_pin, jint no_avail),
        OPEN, 0, buf, NULL, len, 0,
        (&(jni_open){.opts = {.weights = weights, .threads = threads, .memory_ceiling = ceiling,
                              .disable_avail_check = no_avail, .disable_thread_pinning = no_pin}}))
JNI_RUN(jint, Close, (JNIEnv *env, jclass cls, jlong h), HANDLE, h, NULL, NULL, 0, 0, NULL)
JNI_RUN(jint, Sample, (JNIEnv *env, jclass cls, jlong h, jdouble temp, jint k, jdouble p, jdouble min, jdouble rep,
                       jlong seed),
        SAMPLE, h, NULL, NULL, 0, 0, (&(ampk_sampling){temp, k, p, min, rep, seed}))
JNI_RUN(jint, Decode, (JNIEnv *env, jclass cls, jlong h, jdouble temp, jint k, jdouble p, jdouble min, jdouble rep,
                       jlong seed),
        SAMPLE, h, NULL, NULL, 1, 0, (&(ampk_sampling){temp, k, p, min, rep, seed}))
JNI_RUN(jint, Tokenize, (JNIEnv *env, jclass cls, jlong h, jobject text, jint len, jint flags, jobject out),
        TOKENIZE, h, text, out, len, flags, NULL)
JNI_RUN(jint, Prefill, (JNIEnv *env, jclass cls, jlong h, jobject tokens, jint count),
        PREFILL, h, NULL, tokens, count, 0, NULL)
JNI_RUN(jint, Append, (JNIEnv *env, jclass cls, jlong h, jint token), APPEND, h, NULL, NULL, token, 0, NULL)
JNI_RUN(jint, Reset, (JNIEnv *env, jclass cls, jlong h, jint keep), RESET, h, NULL, NULL, keep, 0, NULL)
JNI_RUN(jint, CopyLogits, (JNIEnv *env, jclass cls, jlong h, jobject out), LOGITS, h, NULL, out, 0, 0, NULL)
JNI_RUN(jint, TokenBytes, (JNIEnv *env, jclass cls, jlong h, jint token, jobject out),
        BYTES, h, NULL, out, token, 0, NULL)
JNI_RUN(jint, ImageEmbed, (JNIEnv *env, jclass cls, jlong h, jobject rgb, jint w, jint height, jint stride,
                           jobject out),
        IMAGE, h, rgb, out, w, height, &stride)
JNI_RUN(jint, AudioEncode, (JNIEnv *env, jclass cls, jlong h, jobject pcm, jint n), AUDIO, h, NULL, pcm, n, 0, NULL)
JNI_RUN(jint, VadStep, (JNIEnv *env, jclass cls, jlong h, jobject pcm, jobject out), VAD, h, pcm, out, 0, 0, NULL)
JNI_RUN(jint, VadReset, (JNIEnv *env, jclass cls, jlong h), VAD_RESET, h, NULL, NULL, 0, 0, NULL)

#undef JNI_RUN

JNIEXPORT jstring JNICALL Java_com_alienlang_ampk_Ampk_nativeLastError(JNIEnv *env, jclass cls) {
    (void)cls;
    return (*env)->NewStringUTF(env, last_error);
}
