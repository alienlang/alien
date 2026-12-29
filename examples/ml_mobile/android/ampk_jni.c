/* LP64 Android JNI boundary. Link the two hidden ampk_jni_s.als objects alongside libampk.a. */
#include <jni.h>
#include <pthread.h>
#include <string.h>
#include "ampk.h"

/* Operations, numbered as in both leaves and in the first entries of calls. DONE is the action that ends a method. */
enum { TOKENIZE, PREFILL, LOGITS, BYTES, IMAGE, VAD, SAMPLE, AUDIO, VAD_RESET, APPEND, RESET, OPEN, CLOSE,
       DECODE, DONE = 21 };
/* One native method call, mirrored by JniCall in the native leaf, which keeps its state in the last member. */
typedef struct {
    int64_t op, handle, a[6];
    ampk_sampling sampling;
    JNIEnv *env;
    pthread_mutex_t *mutex;
    char (*error)[160], (*path)[4096];
    jobject in, out;
    int64_t rc, result, arg[9], state[25];
} jni_call;
_Static_assert(sizeof(jni_call) == 448 && sizeof(void *) == 8 && sizeof(ampk_open_opts) == 64, "JNI call ABI");
_Static_assert(AMPK_OK == 0 && AMPK_ERR_ARG == 1 && AMPK_ERR_MEMORY == 3, "JNI error ABI");
extern int64_t ampk_jni_step(jni_call *, size_t, char (*)[4096], size_t);
extern int64_t ampk_jni_report(char *, size_t, int64_t, const char *);
typedef int64_t call_fn(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t);
static pthread_mutex_t mutex = PTHREAD_MUTEX_INITIALIZER;
static _Thread_local char last_error[160];

/* The leaf reads the buffers, checks arguments, tracks the lease and plans the reply. Alien-S cannot call through a
 * pointer, so C makes each call it asks for. As in ampk_pool.c, every argument is one word of the platform ABI.
 * No prototype matches call_fn, so this loop opts out of Clang's CFI-icall and KCFI checks. */
#ifdef __clang__
__attribute__((no_sanitize("cfi-icall", "kcfi")))
#endif
__attribute__((no_sanitize("undefined"))) static jlong run(jni_call *k) {
    void *const calls[DONE] = {
        ampk_tokenize, ampk_prefill, ampk_logits, ampk_token_bytes, ampk_image_embed, ampk_vad_step, ampk_sample,
        ampk_audio_encode, ampk_vad_reset, ampk_append, ampk_reset, ampk_open_path, ampk_close, ampk_decode,
        pthread_mutex_lock, pthread_mutex_unlock, memcpy, ampk_jni_report, (*k->env)->ExceptionCheck,
        (*k->env)->GetDirectBufferAddress, (*k->env)->GetDirectBufferCapacity,
    };
    const int64_t *a = k->arg;
    int64_t action;
    while ((action = ampk_jni_step(k, sizeof *k, k->path, sizeof *k->path)) != DONE)
        k->rc = ((call_fn *)calls[action])(a[0], a[1], a[2], a[3], a[4], a[5], a[6], a[7], a[8]);
    return k->result;
}

/* Every method starts one call from its operation and arguments. Keep each JNI signature explicit. */
#define PARAMS(...) (JNIEnv *env, jclass cls, __VA_ARGS__)
#define METHOD(type, name, params, ...) \
    JNIEXPORT type JNICALL Java_com_alienlang_ampk_Ampk_native##name PARAMS params { \
        (void)cls; \
        return run(&(jni_call){.env = env, .mutex = &mutex, .error = &last_error, __VA_ARGS__}); \
    }

METHOD(jlong, OpenPath, (jobject path, jint n, jint threads, jint weights, jlong ceiling, jint no_pin, jint no_avail),
       .op = OPEN, .in = path, .path = &(char[4096]){0}, .a = {n, threads, weights, ceiling, no_pin, no_avail})
METHOD(jint, Close, (jlong h), .op = CLOSE, .handle = h)
METHOD(jint, Sample, (jlong h, jdouble temp, jint k, jdouble p, jdouble min, jdouble rep, jlong seed),
       .op = SAMPLE, .handle = h, .sampling = {temp, k, p, min, rep, seed})
METHOD(jint, Decode, (jlong h, jdouble temp, jint k, jdouble p, jdouble min, jdouble rep, jlong seed),
       .op = DECODE, .handle = h, .sampling = {temp, k, p, min, rep, seed})
METHOD(jint, Tokenize, (jlong h, jobject text, jint n, jint flags, jobject out),
       .op = TOKENIZE, .handle = h, .in = text, .out = out, .a = {n, flags})
METHOD(jint, Prefill, (jlong h, jobject tokens, jint n), .op = PREFILL, .handle = h, .out = tokens, .a = {n})
METHOD(jint, Append, (jlong h, jint token), .op = APPEND, .handle = h, .a = {token})
METHOD(jint, Reset, (jlong h, jint keep), .op = RESET, .handle = h, .a = {keep})
METHOD(jint, CopyLogits, (jlong h, jobject out), .op = LOGITS, .handle = h, .out = out)
METHOD(jint, TokenBytes, (jlong h, jint token, jobject out), .op = BYTES, .handle = h, .out = out, .a = {token})
METHOD(jint, ImageEmbed, (jlong h, jobject rgb, jint w, jint height, jint stride, jobject out),
       .op = IMAGE, .handle = h, .in = rgb, .out = out, .a = {w, height, stride})
METHOD(jint, AudioEncode, (jlong h, jobject pcm, jint n), .op = AUDIO, .handle = h, .out = pcm, .a = {n})
METHOD(jint, VadStep, (jlong h, jobject pcm, jobject out), .op = VAD, .handle = h, .in = pcm, .out = out)
METHOD(jint, VadReset, (jlong h), .op = VAD_RESET, .handle = h)

JNIEXPORT jstring JNICALL Java_com_alienlang_ampk_Ampk_nativeLastError(JNIEnv *env, jclass cls) {
    (void)cls;
    return (*env)->ExceptionCheck(env) ? NULL : (*env)->NewStringUTF(env, last_error);
}
