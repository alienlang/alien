/* ext/game/android/jni/alien_game_jni.c -- Thin Android JNI bridge over AlienGames C11 ABI. */
#include <jni.h>
#include <stdint.h>
#include <stdlib.h>
#include "alien_game_abi.h"

JNIEXPORT jint JNICALL
Java_org_alienlang_games_AlienGameBridge_nativeBoot(JNIEnv *env, jclass cls, jint seed, jint vw, jint vh) {
    (void)env; (void)cls;
    if (alien_lib_init() != 0 || ag_abi_version() != AG_ABI_VERSION) return AG_ERR_INTERNAL;
    return ag_init((int32_t)seed, (int32_t)vw, (int32_t)vh);
}

JNIEXPORT jbyteArray JNICALL
Java_org_alienlang_games_AlienGameBridge_nativeStepAndRender(
        JNIEnv *env, jclass cls, jbyteArray aginArr, jint dtUs) {
    (void)cls;
    if (!aginArr) return NULL;
    jsize inLen = (*env)->GetArrayLength(env, aginArr);
    if (inLen < 64 || inLen > 128) return NULL;
    uint8_t inBuf[128];
    (*env)->GetByteArrayRegion(env, aginArr, 0, inLen, (jbyte *)inBuf);
    int32_t rc = ag_step(inBuf, (int32_t)inLen, NULL, 0, (int32_t)dtUs);
    if (rc < 0) return NULL;
    int32_t cap = 65536;
    uint8_t *out = (uint8_t *)malloc((size_t)cap);
    if (!out) return NULL;
    int32_t n = ag_render(out, cap);
    if (n == AG_ERR_BUF_TOO_SMALL) {
        int32_t need = ag_last_needed();
        if (need <= 0 || need > 524288) { free(out); return NULL; }
        uint8_t *grown = (uint8_t *)realloc(out, (size_t)need);
        if (!grown) { free(out); return NULL; }
        out = grown;
        n = ag_render(out, need);
    }
    if (n < 40) { free(out); return NULL; }
    jbyteArray res = (*env)->NewByteArray(env, (jsize)n);
    if (res) (*env)->SetByteArrayRegion(env, res, 0, (jsize)n, (const jbyte *)out);
    free(out);
    return res;
}
