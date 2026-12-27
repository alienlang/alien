/* Android JNI boundary for the AlienGames C ABI.
 * Length, frame and PCM logic live in ag_agdl_s.aln.
 */
#include <jni.h>
#include <stdint.h>
#include <stdlib.h>
#include "alien_game_abi.h"

#if defined(__BYTE_ORDER__) && (__BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__)
#error "alien_game_jni.c requires a little-endian host matching AGDL v1 and Typed Alien-S"
#endif

_Static_assert(sizeof(jshort) == 2, "jshort must be 16-bit PCM");

#define AG_HIDDEN __attribute__((visibility("hidden")))
typedef struct AgGlesRenderer AgGlesRenderer;
AG_HIDDEN extern size_t ag_gles3_struct_size(void);
AG_HIDDEN extern int ag_gles3_init_cpu(AgGlesRenderer *ren);
AG_HIDDEN extern void ag_gles3_destroy_cpu(AgGlesRenderer *ren);
AG_HIDDEN extern int ag_gles3_parse_agdl(AgGlesRenderer *ren, const uint8_t *dl, uint32_t len);
AG_HIDDEN extern int64_t ag_jni_size_ok(int64_t kind, int64_t n);
AG_HIDDEN extern int64_t ag_jni_frame_ok(const uint8_t *out, int64_t cap, int64_t n);
AG_HIDDEN extern int64_t ag_synth_sfx_pcm(int64_t sfx_id, int64_t sample_rate, uint8_t *out_pcm, int64_t out_bytes);
enum { AG_JNI_AGDL = 0, AG_JNI_AGIN = 1, AG_JNI_AGOV = 2, AG_JNI_PCM = 3 };
#ifdef __ANDROID__
AG_HIDDEN extern int ag_gles3_init_gl(AgGlesRenderer *ren);
AG_HIDDEN extern void ag_gles3_destroy_gl(AgGlesRenderer *ren);
AG_HIDDEN extern void ag_gles3_draw_gl(AgGlesRenderer *ren, int vw, int vh);
#endif

JNIEXPORT jint JNICALL
Java_org_alienlang_games_AlienGameBridge_nativeBoot(JNIEnv *env, jclass cls, jint seed, jint vw, jint vh) {
    (void)cls;
    if (!env) return AG_ERR_INTERNAL;
    if (alien_lib_init() != 0 || ag_abi_version() != AG_ABI_VERSION) return AG_ERR_INTERNAL;
    return ag_init((int32_t)seed, (int32_t)vw, (int32_t)vh);
}

JNIEXPORT jlong JNICALL
Java_org_alienlang_games_AlienGameBridge_nativeGlInit(JNIEnv *env, jclass cls) {
    (void)env; (void)cls;
    AgGlesRenderer *ren = (AgGlesRenderer *)malloc(ag_gles3_struct_size());
    if (!ren) return 0;
    if (ag_gles3_init_cpu(ren) != 0) { free(ren); return 0; }
#ifdef __ANDROID__
    if (ag_gles3_init_gl(ren) != 0) { ag_gles3_destroy_cpu(ren); free(ren); return 0; }
#endif
    return (jlong)(uintptr_t)ren;
}

JNIEXPORT void JNICALL
Java_org_alienlang_games_AlienGameBridge_nativeGlDrawAgdl(
        JNIEnv *env, jclass cls, jlong handle, jbyteArray agdlArr, jint vw, jint vh) {
    (void)cls;
    if (!env || handle == 0 || !agdlArr) return;
    jsize len = (*env)->GetArrayLength(env, agdlArr);
    if (!ag_jni_size_ok(AG_JNI_AGDL, len)) return;
    uint8_t *buf = (uint8_t *)malloc((size_t)len);
    if (!buf) return;
    (*env)->GetByteArrayRegion(env, agdlArr, 0, len, (jbyte *)buf);
    if (!(*env)->ExceptionCheck(env)) {
        AgGlesRenderer *ren = (AgGlesRenderer *)(uintptr_t)handle;
        if (ag_gles3_parse_agdl(ren, buf, (uint32_t)len) >= 0) {
#ifdef __ANDROID__
            ag_gles3_draw_gl(ren, (int)vw, (int)vh);
#else
            (void)vw; (void)vh;
#endif
        }
    }
    free(buf);
}

JNIEXPORT void JNICALL
Java_org_alienlang_games_AlienGameBridge_nativeGlDestroy(JNIEnv *env, jclass cls, jlong handle) {
    (void)env; (void)cls;
    if (handle == 0) return;
    AgGlesRenderer *ren = (AgGlesRenderer *)(uintptr_t)handle;
#ifdef __ANDROID__
    ag_gles3_destroy_gl(ren);
#endif
    ag_gles3_destroy_cpu(ren);
    free(ren);
}

static jbyteArray step_and_render_impl(JNIEnv *env, jbyteArray aginArr, jbyteArray agovArr, jint dtUs) {
    if (!env || !aginArr) return NULL;
    jsize inLen = (*env)->GetArrayLength(env, aginArr);
    if (!ag_jni_size_ok(AG_JNI_AGIN, inLen)) return NULL;
    uint8_t inBuf[128], ovrBuf[2320];
    (*env)->GetByteArrayRegion(env, aginArr, 0, inLen, (jbyte *)inBuf);
    if ((*env)->ExceptionCheck(env)) return NULL;
    jsize ovrLen = agovArr ? (*env)->GetArrayLength(env, agovArr) : 0;
    if (ovrLen > 0) {
        if (!ag_jni_size_ok(AG_JNI_AGOV, ovrLen)) return NULL;
        (*env)->GetByteArrayRegion(env, agovArr, 0, ovrLen, (jbyte *)ovrBuf);
        if ((*env)->ExceptionCheck(env)) return NULL;
    } else ovrLen = 0;
    if (ag_step(inBuf, inLen, ovrLen ? ovrBuf : NULL, ovrLen, dtUs) < 0) return NULL;
    uint8_t stackBuf[8192], *out = stackBuf;
    int32_t cap = sizeof(stackBuf), n = ag_render(out, cap);
    if (n == AG_ERR_BUF_TOO_SMALL) {
        cap = ag_last_needed();
        if (!ag_jni_size_ok(AG_JNI_AGDL, cap)) return NULL;
        out = (uint8_t *)malloc((size_t)cap);
        if (!out) return NULL;
        n = ag_render(out, cap);
    }
    jbyteArray res = ag_jni_frame_ok(out, cap, n) ? (*env)->NewByteArray(env, n) : NULL;
    if (res) (*env)->SetByteArrayRegion(env, res, 0, n, (const jbyte *)out);
    if (out != stackBuf) free(out);
    return res && !(*env)->ExceptionCheck(env) ? res : NULL;
}

JNIEXPORT jbyteArray JNICALL
Java_org_alienlang_games_AlienGameBridge_nativeStepAndRender(
        JNIEnv *env, jclass cls, jbyteArray aginArr, jint dtUs) {
    (void)cls; return step_and_render_impl(env, aginArr, NULL, dtUs);
}

JNIEXPORT jbyteArray JNICALL
Java_org_alienlang_games_AlienGameBridge_nativeStepWithOvr(
        JNIEnv *env, jclass cls, jbyteArray aginArr, jbyteArray agovArr, jint dtUs) {
    (void)cls; return step_and_render_impl(env, aginArr, agovArr, dtUs);
}

JNIEXPORT void JNICALL
Java_org_alienlang_games_AlienGameBridge_nativeSynthSfxPcm(
        JNIEnv *env, jclass cls, jint sfxId, jint sampleRate, jshortArray pcmOut) {
    (void)cls;
    if (!env || !pcmOut || sfxId < 1) return;
    jsize n = (*env)->GetArrayLength(env, pcmOut);
    if (!ag_jni_size_ok(AG_JNI_PCM, n)) return;
    jshort *buf = (jshort *)calloc((size_t)n, sizeof(jshort));
    if (!buf) return;
    ag_synth_sfx_pcm((int64_t)sfxId, (int64_t)sampleRate, (uint8_t *)buf, (int64_t)n * 2);
    (*env)->SetShortArrayRegion(env, pcmOut, 0, n, buf);
    free(buf);
    if ((*env)->ExceptionCheck(env)) (*env)->ExceptionClear(env);
}
