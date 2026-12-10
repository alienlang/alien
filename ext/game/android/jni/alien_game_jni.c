/* ext/game/android/jni/alien_game_jni.c -- Thin Android JNI bridge over AlienGames C11 ABI. */
#include <jni.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include "alien_game_abi.h"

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

JNIEXPORT jbyteArray JNICALL
Java_org_alienlang_games_AlienGameBridge_nativeStepAndRender(
        JNIEnv *env, jclass cls, jbyteArray aginArr, jint dtUs) {
    (void)cls;
    if (!env || !aginArr) return NULL;
    jsize inLen = (*env)->GetArrayLength(env, aginArr);
    if (inLen < 64 || inLen > 128) return NULL;
    uint8_t inBuf[128];
    (*env)->GetByteArrayRegion(env, aginArr, 0, inLen, (jbyte *)inBuf);
    if ((*env)->ExceptionCheck(env)) return NULL;
    int32_t rc = ag_step(inBuf, (int32_t)inLen, NULL, 0, (int32_t)dtUs);
    if (rc < 0) return NULL;
    uint8_t stackBuf[4096];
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
