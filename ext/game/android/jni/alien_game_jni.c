/* ext/game/android/jni/alien_game_jni.c -- Thin Android JNI boundary shim over AlienGames C11 ABI.
 * AGDL v1 header validation and FM SFX PCM synthesis live in Typed Alien-S (ag_agdl_s.aln).
 */
#include <jni.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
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
AG_HIDDEN extern int64_t ag_agdl_validate_hdr(const uint8_t *dl, int64_t dl_len, uint8_t *meta, int64_t meta_len);
AG_HIDDEN extern int64_t ag_synth_sfx_pcm(int64_t sfx_id, int64_t sample_rate, uint8_t *out_pcm, int64_t out_bytes);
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
    AgGlesRenderer *ren = (AgGlesRenderer *)calloc(1, ag_gles3_struct_size());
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
    if (len < 40 || len > 524288) return;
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
    if (inLen < 64 || inLen > 128) return NULL;
    uint8_t inBuf[128], ovrBuf[2320];
    (*env)->GetByteArrayRegion(env, aginArr, 0, inLen, (jbyte *)inBuf);
    if ((*env)->ExceptionCheck(env)) return NULL;
    const uint8_t *ovrPtr = NULL;
    int32_t ovrLen = 0;
    if (agovArr != NULL) {
        jsize ol = (*env)->GetArrayLength(env, agovArr);
        if (ol > 0) {
            if (ol < 16 || ol > 2320) return NULL;
            (*env)->GetByteArrayRegion(env, agovArr, 0, ol, (jbyte *)ovrBuf);
            if ((*env)->ExceptionCheck(env)) return NULL;
            ovrPtr = ovrBuf; ovrLen = (int32_t)ol;
        }
    }
    if (ag_step(inBuf, (int32_t)inLen, ovrPtr, ovrLen, (int32_t)dtUs) < 0) return NULL;
    uint8_t stackBuf[8192], *heapBuf = NULL, *out = stackBuf;
    uint32_t meta[4] = {0, 0, 0, 0};
    int32_t cap = (int32_t)sizeof(stackBuf), n = ag_render(out, cap);
    if (n == AG_ERR_BUF_TOO_SMALL) {
        int32_t need = ag_last_needed();
        if (need < 40 || need > 524288) return NULL;
        heapBuf = (uint8_t *)malloc((size_t)need);
        if (!heapBuf) return NULL;
        out = heapBuf; cap = need; n = ag_render(out, cap);
    }
    if (n < 40 || n > cap ||
        ag_agdl_validate_hdr(out, (int64_t)n, (uint8_t *)meta, (int64_t)sizeof(meta)) < 0 ||
        meta[1] != (uint32_t)n) {
        free(heapBuf); return NULL;
    }
    jbyteArray res = (*env)->NewByteArray(env, (jsize)n);
    if (!res) { free(heapBuf); return NULL; }
    (*env)->SetByteArrayRegion(env, res, 0, (jsize)n, (const jbyte *)out);
    free(heapBuf);
    return (*env)->ExceptionCheck(env) ? NULL : res;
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
    if (n < 64 || n > 16384) return;
    jshort *buf = (jshort *)calloc((size_t)n, sizeof(jshort));
    if (!buf) return;
    ag_synth_sfx_pcm((int64_t)sfxId, (int64_t)sampleRate, (uint8_t *)buf, (int64_t)n * 2);
    (*env)->SetShortArrayRegion(env, pcmOut, 0, n, buf);
    free(buf);
    if ((*env)->ExceptionCheck(env)) (*env)->ExceptionClear(env);
}
