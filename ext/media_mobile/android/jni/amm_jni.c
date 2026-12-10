/*
 * ext/media_mobile/android/jni/amm_jni.c -- Zero-pin C11 JNI bridge for Android 15 (Wave 11).
 *
 * Uses strictly GetByteArrayRegion / NewByteArray + SetByteArrayRegion (ZERO GetByteArrayElements
 * or GetPrimitiveArrayCritical pins) and checks (*env)->ExceptionCheck(env) after every JNI call.
 * Link with -Wl,-z,max-page-size=16384 for Android 15 16 KiB ELF alignment.
 */
#include <jni.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#include "amm_core.h"

#define AMM_JNI_MAX_BYTES ((size_t)(64u * 1024u * 1024u))

static void amm_jni_throw(JNIEnv *env, AmmError code, const char *local_msg) {
    if ((*env)->ExceptionCheck(env)) {
        return;
    }
    jclass ex_cls = (*env)->FindClass(env, "java/lang/IllegalStateException");
    if (ex_cls == NULL) {
        return;
    }
    const char *msg = (local_msg != NULL) ? local_msg : amm_last_error();
    char buf[600];
    if (msg != NULL && msg[0] != '\0') {
        size_t mlen = strlen(msg);
        if (mlen > 500u) {
            mlen = 500u;
        }
        memcpy(buf, "amm_error=", 10u);
        buf[10] = (char)('0' + (code >= 0 && code <= 9 ? code : 8));
        buf[11] = ':';
        buf[12] = ' ';
        memcpy(buf + 13, msg, mlen);
        buf[13u + mlen] = '\0';
    } else {
        memcpy(buf, "amm_error=0", 12u);
        buf[10] = (char)('0' + (code >= 0 && code <= 9 ? code : 8));
    }
    (void)(*env)->ThrowNew(env, ex_cls, buf);
    (*env)->DeleteLocalRef(env, ex_cls);
}

static uint8_t *amm_jni_copy_in(JNIEnv *env, jbyteArray arr, size_t *out_len, AmmError *out_err) {
    *out_len = 0u;
    *out_err = AMM_OK;
    if (arr == NULL) {
        *out_err = AMM_ERR_INVALID_ARG;
        return NULL;
    }
    jsize n = (*env)->GetArrayLength(env, arr);
    if ((*env)->ExceptionCheck(env)) {
        return NULL;
    }
    if (n <= 0 || (size_t)n > AMM_JNI_MAX_BYTES) {
        *out_err = AMM_ERR_INVALID_ARG;
        return NULL;
    }
    uint8_t *buf = (uint8_t *)malloc((size_t)n);
    if (buf == NULL) {
        *out_err = AMM_ERR_OOM;
        return NULL;
    }
    (*env)->GetByteArrayRegion(env, arr, 0, n, (jbyte *)buf);
    if ((*env)->ExceptionCheck(env)) {
        free(buf);
        return NULL;
    }
    *out_len = (size_t)n;
    return buf;
}

static jbyteArray amm_jni_copy_out(JNIEnv *env, const uint8_t *src, size_t len) {
    if (len > (size_t)INT32_MAX) {
        return NULL;
    }
    jbyteArray out = (*env)->NewByteArray(env, (jsize)len);
    if (out == NULL || (*env)->ExceptionCheck(env)) {
        return NULL;
    }
    if (len > 0u) {
        (*env)->SetByteArrayRegion(env, out, 0, (jsize)len, (const jbyte *)src);
        if ((*env)->ExceptionCheck(env)) {
            (*env)->DeleteLocalRef(env, out);
            return NULL;
        }
    }
    return out;
}

JNIEXPORT jint JNICALL
Java_dev_alien_media_AlienMedia_nativeAbiVersion(JNIEnv *env, jclass cls) {
    (void)env;
    (void)cls;
    return (jint)amm_abi_version();
}

JNIEXPORT jint JNICALL
Java_dev_alien_media_AlienMedia_nativeExifOrientation(JNIEnv *env, jclass cls, jbyteArray data) {
    (void)cls;
    size_t in_len = 0u;
    AmmError copy_err = AMM_OK;
    uint8_t *in_buf = amm_jni_copy_in(env, data, &in_len, &copy_err);
    if (in_buf == NULL) {
        if (copy_err != AMM_OK) {
            amm_jni_throw(env, copy_err,
                          (copy_err == AMM_ERR_OOM) ? "amm_jni: input allocation failed"
                                                    : "amm_jni: invalid input byte array");
        }
        return 1;
    }
    uint8_t ori = 1u;
    AmmError rc = amm_exif_orientation(in_buf, in_len, &ori);
    free(in_buf);
    if (rc != AMM_OK) {
        amm_jni_throw(env, rc, NULL);
        return 1;
    }
    return (jint)ori;
}

JNIEXPORT jbyteArray JNICALL
Java_dev_alien_media_AlienMedia_nativeDecode(JNIEnv *env, jclass cls, jbyteArray data,
                                             jboolean autoOrient, jintArray outMeta6) {
    (void)cls;
    if (outMeta6 == NULL || (*env)->GetArrayLength(env, outMeta6) < 6 || (*env)->ExceptionCheck(env)) {
        amm_jni_throw(env, AMM_ERR_INVALID_ARG, "amm_jni: outMeta6 must have length >= 6");
        return NULL;
    }
    size_t in_len = 0u;
    AmmError copy_err = AMM_OK;
    uint8_t *in_buf = amm_jni_copy_in(env, data, &in_len, &copy_err);
    if (in_buf == NULL) {
        if (copy_err != AMM_OK) {
            amm_jni_throw(env, copy_err,
                          (copy_err == AMM_ERR_OOM) ? "amm_jni: input allocation failed"
                                                    : "amm_jni: invalid input byte array");
        }
        return NULL;
    }
    AmmLimits lim = amm_limits_default();
    lim.auto_orient = autoOrient ? 1u : 0u;

    AmmImage img;
    amm_image_init(&img);
    AmmError rc = amm_decode(in_buf, in_len, &lim, &img);
    free(in_buf);
    if (rc != AMM_OK) {
        amm_image_free(&img);
        amm_jni_throw(env, rc, NULL);
        return NULL;
    }

    jint meta[6];
    meta[0] = (jint)img.width;
    meta[1] = (jint)img.height;
    meta[2] = (jint)img.channels;
    meta[3] = (jint)img.pixel_format;
    meta[4] = (jint)img.orientation;
    meta[5] = (jint)img.orientation_applied;
    (*env)->SetIntArrayRegion(env, outMeta6, 0, 6, meta);
    if ((*env)->ExceptionCheck(env)) {
        amm_image_free(&img);
        return NULL;
    }

    jbyteArray out = amm_jni_copy_out(env, img.data, img.len);
    amm_image_free(&img);
    return out;
}

JNIEXPORT jbyteArray JNICALL
Java_dev_alien_media_AlienMedia_nativeEncode(JNIEnv *env, jclass cls, jbyteArray pixels,
                                             jint w, jint h, jint pixFmt, jint dstFmt, jint quality) {
    (void)cls;
    if (w <= 0 || h <= 0 || quality < 0 || quality > 100) {
        amm_jni_throw(env, AMM_ERR_INVALID_ARG, "amm_jni: invalid encode dimensions or quality");
        return NULL;
    }
    size_t pix_len = 0u;
    AmmError copy_err = AMM_OK;
    uint8_t *pix_buf = amm_jni_copy_in(env, pixels, &pix_len, &copy_err);
    if (pix_buf == NULL) {
        if (copy_err != AMM_OK) {
            amm_jni_throw(env, copy_err,
                          (copy_err == AMM_ERR_OOM) ? "amm_jni: pixel allocation failed"
                                                    : "amm_jni: invalid pixel byte array");
        }
        return NULL;
    }
    uint8_t *enc_buf = NULL;
    size_t enc_len = 0u;
    AmmError rc = amm_encode(pix_buf, pix_len, (uint32_t)w, (uint32_t)h,
                             (AmmPixelFormat)pixFmt, (AmmContainerFormat)dstFmt,
                             (uint8_t)quality, NULL, &enc_buf, &enc_len);
    free(pix_buf);
    if (rc != AMM_OK) {
        amm_buffer_free(enc_buf);
        amm_jni_throw(env, rc, NULL);
        return NULL;
    }
    jbyteArray out = amm_jni_copy_out(env, enc_buf, enc_len);
    amm_buffer_free(enc_buf);
    return out;
}

JNIEXPORT jint JNICALL
Java_dev_alien_media_AlienMedia_nativeShutdown(JNIEnv *env, jclass cls) {
    (void)env;
    (void)cls;
    return (jint)amm_shutdown();
}
