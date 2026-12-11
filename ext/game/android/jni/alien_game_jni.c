/* ext/game/android/jni/alien_game_jni.c -- Android JNI bridge over AlienGames C11 ABI + GLES3 + FM SFX. */
#include <jni.h>
#include <math.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include "alien_game_abi.h"

/* Forward declarations from alien_game_gles3.c */
typedef struct AgGlesRenderer AgGlesRenderer;
extern size_t ag_gles3_struct_size(void);
extern int ag_gles3_init_cpu(AgGlesRenderer *ren);
extern void ag_gles3_destroy_cpu(AgGlesRenderer *ren);
extern int ag_gles3_parse_agdl(AgGlesRenderer *ren, const uint8_t *dl, uint32_t len);
#ifdef __ANDROID__
extern int ag_gles3_init_gl(AgGlesRenderer *ren);
extern void ag_gles3_destroy_gl(AgGlesRenderer *ren);
extern void ag_gles3_draw_gl(AgGlesRenderer *ren, int vw, int vh);
#endif

static uint32_t read_u32_le(const uint8_t *p) {
    return ((uint32_t)p[0])
         | ((uint32_t)p[1] << 8)
         | ((uint32_t)p[2] << 16)
         | ((uint32_t)p[3] << 24);
}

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
    uint8_t inBuf[128];
    (*env)->GetByteArrayRegion(env, aginArr, 0, inLen, (jbyte *)inBuf);
    if ((*env)->ExceptionCheck(env)) return NULL;

    uint8_t ovrBuf[2320];
    const uint8_t *ovrPtr = NULL;
    int32_t ovrLen = 0;
    if (agovArr != NULL) {
        jsize ol = (*env)->GetArrayLength(env, agovArr);
        if (ol > 0) {
            if (ol < 16 || ol > 2320) return NULL;
            (*env)->GetByteArrayRegion(env, agovArr, 0, ol, (jbyte *)ovrBuf);
            if ((*env)->ExceptionCheck(env)) return NULL;
            ovrPtr = ovrBuf;
            ovrLen = (int32_t)ol;
        }
    }

    int32_t rc = ag_step(inBuf, (int32_t)inLen, ovrPtr, ovrLen, (int32_t)dtUs);
    if (rc < 0) return NULL;
    uint8_t stackBuf[8192];
    uint8_t *heapBuf = NULL;
    uint8_t *out = stackBuf;
    int32_t cap = (int32_t)sizeof(stackBuf);
    int32_t n = ag_render(out, cap);
    if (n == AG_ERR_BUF_TOO_SMALL) {
        int32_t need = ag_last_needed();
        if (need < 40 || need > 524288) return NULL;
        heapBuf = (uint8_t *)malloc((size_t)need);
        if (!heapBuf) return NULL;
        out = heapBuf;
        cap = need;
        n = ag_render(out, cap);
    }
    if (n < 40 || n > cap ||
        read_u32_le(out) != AG_MAGIC_AGDL || read_u32_le(out + 12) != (uint32_t)n) {
        free(heapBuf);
        return NULL;
    }
    jbyteArray res = (*env)->NewByteArray(env, (jsize)n);
    if (!res) { free(heapBuf); return NULL; }
    (*env)->SetByteArrayRegion(env, res, 0, (jsize)n, (const jbyte *)out);
    free(heapBuf);
    if ((*env)->ExceptionCheck(env)) return NULL;
    return res;
}

JNIEXPORT jbyteArray JNICALL
Java_org_alienlang_games_AlienGameBridge_nativeStepAndRender(
        JNIEnv *env, jclass cls, jbyteArray aginArr, jint dtUs) {
    (void)cls;
    return step_and_render_impl(env, aginArr, NULL, dtUs);
}

JNIEXPORT jbyteArray JNICALL
Java_org_alienlang_games_AlienGameBridge_nativeStepWithOvr(
        JNIEnv *env, jclass cls, jbyteArray aginArr, jbyteArray agovArr, jint dtUs) {
    (void)cls;
    return step_and_render_impl(env, aginArr, agovArr, dtUs);
}

/* Lock-free deterministic 16-bit PCM FM SFX burst generator for Android AudioTrack (G-P13 bounds: sfxId in [1,32]) */
JNIEXPORT void JNICALL
Java_org_alienlang_games_AlienGameBridge_nativeSynthSfxPcm(
        JNIEnv *env, jclass cls, jint sfxId, jint sampleRate, jshortArray pcmOut) {
    (void)cls;
    if (!env || !pcmOut || sfxId < 1) return;
    int id = sfxId > 32 ? 32 : (int)sfxId;
    jsize n = (*env)->GetArrayLength(env, pcmOut);
    if (n < 64 || n > 16384) return;
    int sr = sampleRate < 8000 ? 44100 : (sampleRate > 96000 ? 96000 : (int)sampleRate);
    float freq = 220.0f + (float)id * 95.0f;
    float invSr = 6.28318530718f / (float)sr;
    jshort *buf = (jshort *)calloc((size_t)n, sizeof(jshort));
    if (!buf) return;
    float ph = 0.0f, envAmp = 0.7f;
    for (jsize i = 0; i < n; i++) {
        ph = fmodf(ph + freq * invSr, 6.28318530718f);
        float s = sinf(ph + 0.45f * sinf(ph * 2.0f)) * envAmp * 0.28f;
        envAmp *= 0.9992f;
        int v = (int)(s * 32767.0f);
        if (v < -32767) v = -32767; else if (v > 32767) v = 32767;
        buf[i] = (jshort)v;
    }
    (*env)->SetShortArrayRegion(env, pcmOut, 0, n, buf);
    free(buf);
    if ((*env)->ExceptionCheck(env)) (*env)->ExceptionClear(env);
}
