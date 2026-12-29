/* LP64 Android JNI boundary. Link the two hidden ampk_jni_s.als objects alongside libampk.a. */
#include <jni.h>
#include <pthread.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>
#include "ampk.h"

_Static_assert(sizeof(size_t) == 8 && sizeof(void *) == 8 && sizeof(jdouble) == 8, "JNI LP64 ABI");
_Static_assert(AMPK_OK == 0 && AMPK_ERR_ARG == 1 && AMPK_ERR_MEMORY == 3, "JNI error ABI");
/* The leaf reads ampk_sampling and ampk_open_opts by offset. mlm_abi_pins.aln pins every field of both. */
_Static_assert(sizeof(ampk_sampling) == 48 && sizeof(ampk_open_opts) == 64, "JNI record ABI");
/* Operations. The native leaf and the rows of the text leaf use the same numbers. */
enum { TOKENIZE, PREFILL, LOGITS, BYTES, IMAGE, VAD, SAMPLE, AUDIO, VAD_RESET, APPEND, RESET, OPEN, HANDLE };
/* Actions that the native leaf asks for besides the runtime call of an operation. */
enum { PROBE = HANDLE + 1, LOCK, COPY, DISCARD, REPORT, DONE, UNLOCK, DECODE = SAMPLE + 16 };
_Static_assert(VAD == 5 && AUDIO == 7 && RESET == 10 && OPEN == 11 && HANDLE == 12 && UNLOCK == 19 && DECODE == 22,
               "JNI operation and action ABI");
typedef struct { void *p; jlong cap; } buffer;
typedef struct { ampk_open_opts opts; char path[4096]; } jni_open;
/* One native method call, mirrored by JniCall in the native leaf. */
typedef struct {
    int64_t script, phase, handle, move, outcome, rc, result, text;
    int32_t op, a, b, cap, value;
    float prob;
    buffer in, out;
    ampk_model *model;
    ampk_err err;
    union { const void *data; const uint8_t *bytes; const float *floats; };
    size_t n;
} jni_call;
_Static_assert(sizeof(jni_call) == 160 && offsetof(jni_call, handle) == 16 && offsetof(jni_call, outcome) == 32 &&
               offsetof(jni_call, rc) == 40 && offsetof(jni_call, op) == 64 && offsetof(jni_call, value) == 80 &&
               offsetof(jni_call, in) == 88 && offsetof(jni_call, out) == 104 && offsetof(jni_call, model) == 120 &&
               offsetof(jni_call, err) == 128 && offsetof(jni_call, data) == 144 && offsetof(jni_call, n) == 152 &&
               sizeof(jni_open) == 4160 && offsetof(jni_open, path) == 64, "JNI call ABI");
extern int64_t ampk_jni_step(jni_call *, size_t, void *, int64_t, const void *, int64_t);
extern int64_t ampk_jni_report(char *, size_t, int64_t, const char *);
static pthread_mutex_t mutex = PTHREAD_MUTEX_INITIALIZER;
static _Thread_local char last_error[160];

/* JNI allows neither buffer function while an exception is pending. The leaf then refuses the call, as for null. */
static buffer direct(JNIEnv *env, jobject obj) {
    buffer b = {NULL, -2}; /* distinct from JNI's non-direct -1 */
    if (!obj || (*env)->ExceptionCheck(env)) return b;
    b.p = (*env)->GetDirectBufferAddress(env, obj);
    b.cap = (*env)->GetDirectBufferCapacity(env, obj);
    return b;
}

/* The leaf validates arguments, tracks the lease and plans the reply; C makes the calls it asks for. A lease covers the
 * runtime call, result copy and diagnostic. arg is the operation's own record: a jni_open or an ampk_sampling, with its
 * size in b, or the stride of an image. */
static jlong run(JNIEnv *env, int op, jlong h, jobject in, jobject out, jint a, jint b, void *arg) {
    jni_call k = {.handle = h, .op = op, .a = a, .b = b};
    k.in = direct(env, in);
    k.out = direct(env, out);
    for (;;) {
        switch (ampk_jni_step(&k, sizeof k, arg, b, k.in.p, k.in.cap)) {
        case TOKENIZE: k.rc = ampk_tokenize(k.model, k.in.p, a, b, k.out.p, k.cap, &k.value, &k.err); break;
        case PREFILL: k.rc = ampk_prefill(k.model, k.out.p, a, &k.err); break;
        case LOGITS: k.floats = ampk_logits(k.model, &k.value); break;
        case BYTES: k.rc = ampk_token_bytes(k.model, a, &k.bytes, &k.n); break;
        case IMAGE:
            k.rc = ampk_image_embed(k.model, k.in.p, k.in.cap, a, b, *(jint *)arg, &k.floats, &k.value, &k.err); break;
        case VAD: k.rc = ampk_vad_step(k.model, k.in.p, &k.prob, &k.err); break;
        case SAMPLE: k.rc = ampk_sample(k.model, arg, &k.value, &k.err); break;
        case DECODE: k.rc = ampk_decode(k.model, arg, &k.value, &k.err); break;
        case AUDIO: k.rc = ampk_audio_encode(k.model, k.out.p, a, &k.err); break;
        case VAD_RESET: k.rc = ampk_vad_reset(k.model, &k.err); break;
        case APPEND: k.rc = ampk_append(k.model, a, &k.err); break;
        case RESET: k.rc = ampk_reset(k.model, a, &k.err); break;
        case OPEN: k.rc = ampk_open_path(((jni_open *)arg)->path, arg, &k.model, &k.err); break;
        case PROBE: k.floats = ampk_logits(k.model, NULL); break;
        case LOCK: pthread_mutex_lock(&mutex); break;
        case UNLOCK: pthread_mutex_unlock(&mutex); break;
        case COPY: memcpy(k.out.p, k.data, k.n); break;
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
        OPEN, 0, buf, NULL, len, sizeof(jni_open),
        (&(jni_open){.opts = {.weights = weights, .threads = threads, .memory_ceiling = ceiling,
                              .disable_avail_check = no_avail, .disable_thread_pinning = no_pin}}))
JNI_RUN(jint, Close, (JNIEnv *env, jclass cls, jlong h), HANDLE, h, NULL, NULL, 0, 0, NULL)
JNI_RUN(jint, Sample, (JNIEnv *env, jclass cls, jlong h, jdouble temp, jint k, jdouble p, jdouble min, jdouble rep,
                       jlong seed),
        SAMPLE, h, NULL, NULL, 0, sizeof(ampk_sampling), (&(ampk_sampling){temp, k, p, min, rep, seed}))
JNI_RUN(jint, Decode, (JNIEnv *env, jclass cls, jlong h, jdouble temp, jint k, jdouble p, jdouble min, jdouble rep,
                       jlong seed),
        SAMPLE, h, NULL, NULL, 1, sizeof(ampk_sampling), (&(ampk_sampling){temp, k, p, min, rep, seed}))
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
    return (*env)->ExceptionCheck(env) ? NULL : (*env)->NewStringUTF(env, last_error);
}
