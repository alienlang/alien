/*
 * ext/media_mobile/android/jni/amm_jni.c -- Zero-pin C11 JNI bridge for Android 15.
 *
 * Uses strictly GetByteArrayRegion / NewByteArray + SetByteArrayRegion (ZERO pinning)
 * and checks (*env)->ExceptionCheck(env) after every JNI call.
 * Link with -Wl,-z,max-page-size=16384 for Android 15 16 KiB ELF alignment.
 */
#include <jni.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#include "amm_core.h"

#define AMM_JNI_MAX_BYTES ((size_t)(64u * 1024u * 1024u))

static void amm_jni_throw(JNIEnv *env, AmmError code, const char *local_msg) {
    if ((*env)->ExceptionCheck(env)) return;
    jclass ex_cls = (*env)->FindClass(env, "java/lang/IllegalStateException");
    if ((*env)->ExceptionCheck(env)) {
        if (ex_cls != NULL) (*env)->DeleteLocalRef(env, ex_cls);
        return;
    }
    if (ex_cls == NULL) return;
    const char *msg = (local_msg != NULL) ? local_msg : amm_last_error();
    char buf[600];
    char d = (char)('0' + (code >= 0 && code <= 9 ? code : 8));
    if (msg != NULL && msg[0] != '\0') {
        size_t mlen = strlen(msg);
        if (mlen > 500u) mlen = 500u;
        memcpy(buf, "amm_error=", 10u);
        buf[10] = d; buf[11] = ':'; buf[12] = ' ';
        for (size_t i = 0u; i < mlen; ++i) {
            unsigned char c = (unsigned char)msg[i];
            buf[13u + i] = (c >= 0x20u && c <= 0x7Eu) ? (char)c : '?';
        }
        buf[13u + mlen] = '\0';
    } else {
        memcpy(buf, "amm_error=0", 12u);
        buf[10] = d;
    }
    (void)(*env)->ThrowNew(env, ex_cls, buf);
    (*env)->DeleteLocalRef(env, ex_cls);
}

static void amm_jni_throw_oom_if_none(JNIEnv *env, const char *msg) {
    if ((*env)->ExceptionCheck(env)) return;
    amm_jni_throw(env, AMM_ERR_OOM, msg);
    if (!(*env)->ExceptionCheck(env)) {
        jclass oom_cls = (*env)->FindClass(env, "java/lang/OutOfMemoryError");
        if (!(*env)->ExceptionCheck(env) && oom_cls != NULL) (void)(*env)->ThrowNew(env, oom_cls, msg);
        if (oom_cls != NULL) (*env)->DeleteLocalRef(env, oom_cls);
    }
}

static void amm_jni_throw_copy_err(JNIEnv *env, AmmError copy_err) {
    if (copy_err == AMM_OK) return;
    const char *msg = (copy_err == AMM_ERR_OOM) ? "amm_jni: input allocation failed"
                    : (copy_err == AMM_ERR_LIMIT_EXCEEDED) ? "amm_jni: input exceeds 64 MiB limit"
                    : "amm_jni: invalid input byte array";
    amm_jni_throw(env, copy_err, msg);
}

static bool amm_jni_check_int_array(JNIEnv *env, jintArray arr, jsize min_len, const char *err_msg) {
    if ((*env)->ExceptionCheck(env)) return false;
    if (arr == NULL) { amm_jni_throw(env, AMM_ERR_INVALID_ARG, err_msg); return false; }
    jsize n = (*env)->GetArrayLength(env, arr);
    if ((*env)->ExceptionCheck(env)) return false;
    if (n < min_len) { amm_jni_throw(env, AMM_ERR_INVALID_ARG, err_msg); return false; }
    return true;
}

static uint8_t *amm_jni_copy_in(JNIEnv *env, jbyteArray arr, size_t *out_len, AmmError *out_err) {
    *out_len = 0u;
    *out_err = AMM_OK;
    if ((*env)->ExceptionCheck(env)) return NULL;
    if (arr == NULL) { *out_err = AMM_ERR_INVALID_ARG; return NULL; }
    jsize n = (*env)->GetArrayLength(env, arr);
    if ((*env)->ExceptionCheck(env)) return NULL;
    if (n <= 0) { *out_err = AMM_ERR_INVALID_ARG; return NULL; }
    if ((size_t)n > AMM_JNI_MAX_BYTES) { *out_err = AMM_ERR_LIMIT_EXCEEDED; return NULL; }
    uint8_t *buf = (uint8_t *)malloc((size_t)n);
    if (buf == NULL) { *out_err = AMM_ERR_OOM; return NULL; }
    (*env)->GetByteArrayRegion(env, arr, 0, n, (jbyte *)buf);
    if ((*env)->ExceptionCheck(env)) { free(buf); return NULL; }
    *out_len = (size_t)n;
    return buf;
}

static jbyteArray amm_jni_copy_out(JNIEnv *env, const uint8_t *src, size_t len) {
    if ((*env)->ExceptionCheck(env)) return NULL;
    if (len > (size_t)INT32_MAX) { amm_jni_throw(env, AMM_ERR_LIMIT_EXCEEDED, "amm_jni: output exceeds JVM array limit"); return NULL; }
    if (len > 0u && src == NULL) { amm_jni_throw(env, AMM_ERR_TRAPPED, "amm_jni: null output buffer with nonzero length"); return NULL; }
    jbyteArray out = (*env)->NewByteArray(env, (jsize)len);
    if ((*env)->ExceptionCheck(env)) { if (out != NULL) (*env)->DeleteLocalRef(env, out); return NULL; }
    if (out == NULL) { amm_jni_throw_oom_if_none(env, "amm_jni: NewByteArray returned NULL"); return NULL; }
    if (len > 0u) {
        (*env)->SetByteArrayRegion(env, out, 0, (jsize)len, (const jbyte *)src);
        if ((*env)->ExceptionCheck(env)) { (*env)->DeleteLocalRef(env, out); return NULL; }
    }
    return out;
}

static jbyteArray amm_jni_finish_image(JNIEnv *env, AmmError rc, AmmImage *img,
                                       jintArray outMeta6, const char *range_err) {
    if (rc != AMM_OK) { amm_image_free(img); amm_jni_throw(env, rc, NULL); return NULL; }
    if (img->width > (uint32_t)INT32_MAX || img->height > (uint32_t)INT32_MAX || img->pixel_format > (uint32_t)INT32_MAX) {
        amm_image_free(img);
        amm_jni_throw(env, AMM_ERR_LIMIT_EXCEEDED, range_err);
        return NULL;
    }
    jbyteArray out = amm_jni_copy_out(env, img->data, img->len);
    jint meta[6] = {
        (jint)img->width, (jint)img->height, (jint)img->channels,
        (jint)img->pixel_format, (jint)img->orientation, (jint)img->orientation_applied
    };
    amm_image_free(img);
    if (out == NULL) return NULL;
    (*env)->SetIntArrayRegion(env, outMeta6, 0, 6, meta);
    if ((*env)->ExceptionCheck(env)) { (*env)->DeleteLocalRef(env, out); return NULL; }
    return out;
}

JNIEXPORT jint JNICALL
Java_dev_alien_media_AlienMedia_nativeAbiVersion(JNIEnv *env, jclass cls) {
    (void)env; (void)cls;
    return (jint)amm_abi_version();
}

JNIEXPORT jint JNICALL
Java_dev_alien_media_AlienMedia_nativeExifOrientation(JNIEnv *env, jclass cls, jbyteArray data) {
    (void)cls;
    size_t in_len = 0u;
    AmmError copy_err = AMM_OK;
    uint8_t *in_buf = amm_jni_copy_in(env, data, &in_len, &copy_err);
    if (in_buf == NULL) { amm_jni_throw_copy_err(env, copy_err); return 1; }
    uint8_t ori = 1u;
    AmmError rc = amm_exif_orientation(in_buf, in_len, &ori);
    free(in_buf);
    if (rc != AMM_OK) { amm_jni_throw(env, rc, NULL); return 1; }
    return (jint)ori;
}

JNIEXPORT jbyteArray JNICALL
Java_dev_alien_media_AlienMedia_nativeDecode(JNIEnv *env, jclass cls, jbyteArray data,
                                             jboolean autoOrient, jintArray outMeta6) {
    (void)cls;
    if (!amm_jni_check_int_array(env, outMeta6, 6, "amm_jni: outMeta6 must have length >= 6")) return NULL;
    size_t in_len = 0u;
    AmmError copy_err = AMM_OK;
    uint8_t *in_buf = amm_jni_copy_in(env, data, &in_len, &copy_err);
    if (in_buf == NULL) { amm_jni_throw_copy_err(env, copy_err); return NULL; }
    AmmLimits lim = amm_limits_default();
    lim.auto_orient = autoOrient ? 1u : 0u;
    AmmImage img;
    amm_image_init(&img);
    AmmError rc = amm_decode(in_buf, in_len, &lim, &img);
    free(in_buf);
    return amm_jni_finish_image(env, rc, &img, outMeta6, "amm_jni: decoded metadata exceeds signed jint range");
}

JNIEXPORT jbyteArray JNICALL
Java_dev_alien_media_AlienMedia_nativeEncode(JNIEnv *env, jclass cls, jbyteArray pixels,
                                             jint w, jint h, jint pixFmt, jint dstFmt, jint quality) {
    (void)cls;
    if ((*env)->ExceptionCheck(env)) return NULL;
#if AMM_PROFILE < 1
    (void)pixels; (void)w; (void)h; (void)pixFmt; (void)dstFmt; (void)quality;
    uint8_t *enc_buf = NULL;
    size_t enc_len = 0u;
    amm_jni_throw(env, amm_encode(NULL, 0u, 0u, 0u, 0u, 0u, 0u, NULL, &enc_buf, &enc_len), NULL);
    return NULL;
#else
    if (dstFmt < (jint)AMM_FMT_PNG || dstFmt > (jint)AMM_FMT_JPEG) {
        amm_jni_throw(env, AMM_ERR_UNSUPPORTED_FORMAT, "amm_jni: unsupported destination container format");
        return NULL;
    }
    if (pixFmt < (jint)AMM_PIX_GRAY8 || pixFmt > (jint)AMM_PIX_RGBA8 ||
        w <= 0 || h <= 0 || quality < 0 || quality > 100) {
        amm_jni_throw(env, AMM_ERR_INVALID_ARG, "amm_jni: invalid encode dimensions, pixel format, or quality");
        return NULL;
    }
    size_t pix_len = 0u;
    AmmError copy_err = AMM_OK;
    uint8_t *pix_buf = amm_jni_copy_in(env, pixels, &pix_len, &copy_err);
    if (pix_buf == NULL) { amm_jni_throw_copy_err(env, copy_err); return NULL; }
    uint8_t *enc_buf = NULL;
    size_t enc_len = 0u;
    AmmError rc = amm_encode(pix_buf, pix_len, (uint32_t)w, (uint32_t)h,
                             (AmmPixelFormat)pixFmt, (AmmContainerFormat)dstFmt,
                             (uint8_t)quality, NULL, &enc_buf, &enc_len);
    free(pix_buf);
    if (rc != AMM_OK) { amm_buffer_free(enc_buf); amm_jni_throw(env, rc, NULL); return NULL; }
    jbyteArray out = amm_jni_copy_out(env, enc_buf, enc_len);
    amm_buffer_free(enc_buf);
    return out;
#endif
}

JNIEXPORT void JNICALL
Java_dev_alien_media_AlienMedia_nativeProbe(JNIEnv *env, jclass cls, jbyteArray data, jintArray outProbe8) {
    (void)cls;
    if (!amm_jni_check_int_array(env, outProbe8, 8, "amm_jni: outProbe8 must have length >= 8")) return;
    AmmProbe pr;
    amm_probe_init(&pr);
#if AMM_PROFILE < 1
    (void)data;
    amm_jni_throw(env, amm_probe(NULL, 0u, &pr), NULL);
#else
    size_t in_len = 0u;
    AmmError copy_err = AMM_OK;
    uint8_t *in_buf = amm_jni_copy_in(env, data, &in_len, &copy_err);
    if (in_buf == NULL) { amm_jni_throw_copy_err(env, copy_err); return; }
    AmmError rc = amm_probe(in_buf, in_len, &pr);
    free(in_buf);
    if (rc != AMM_OK) { amm_jni_throw(env, rc, NULL); return; }
    if (pr.format > (uint32_t)INT32_MAX || pr.width > (uint32_t)INT32_MAX || pr.height > (uint32_t)INT32_MAX) {
        amm_jni_throw(env, AMM_ERR_LIMIT_EXCEEDED, "amm_jni: probe dimensions exceed signed jint range");
        return;
    }
    jint fields[8] = {
        (jint)pr.format, (jint)pr.width, (jint)pr.height, (jint)pr.channels,
        (jint)pr.bit_depth, (jint)pr.interlaced, (jint)pr.progressive, (jint)pr.orientation
    };
    (*env)->SetIntArrayRegion(env, outProbe8, 0, 8, fields);
    (void)(*env)->ExceptionCheck(env);
#endif
}

JNIEXPORT jbyteArray JNICALL
Java_dev_alien_media_AlienMedia_nativeDecodeRegion(JNIEnv *env, jclass cls, jbyteArray data,
                                                   jint x, jint y, jint w, jint h, jintArray outMeta6) {
    (void)cls;
    if (!amm_jni_check_int_array(env, outMeta6, 6, "amm_jni: outMeta6 must have length >= 6")) return NULL;
    AmmImage img;
    amm_image_init(&img);
#if AMM_PROFILE < 1
    (void)data; (void)x; (void)y; (void)w; (void)h;
    AmmError rc = amm_decode_region(NULL, 0u, 0u, 0u, 0u, 0u, NULL, &img);
    amm_image_free(&img);
    amm_jni_throw(env, rc, NULL);
    return NULL;
#else
    if (x < 0 || y < 0 || w <= 0 || h <= 0) {
        amm_jni_throw(env, AMM_ERR_INVALID_ARG, "amm_jni: invalid region coordinates or dimensions");
        return NULL;
    }
    size_t in_len = 0u;
    AmmError copy_err = AMM_OK;
    uint8_t *in_buf = amm_jni_copy_in(env, data, &in_len, &copy_err);
    if (in_buf == NULL) { amm_jni_throw_copy_err(env, copy_err); return NULL; }
    AmmLimits lim = amm_limits_default();
    AmmError rc = amm_decode_region(in_buf, in_len, (uint32_t)x, (uint32_t)y, (uint32_t)w, (uint32_t)h, &lim, &img);
    free(in_buf);
    return amm_jni_finish_image(env, rc, &img, outMeta6, "amm_jni: decoded region metadata exceeds signed jint range");
#endif
}

JNIEXPORT jobjectArray JNICALL
Java_dev_alien_media_AlienMedia_nativeExtractMeta(JNIEnv *env, jclass cls, jbyteArray data) {
    (void)cls;
    if ((*env)->ExceptionCheck(env)) return NULL;
    AmmMeta meta;
    amm_meta_init(&meta);
#if AMM_PROFILE < 1
    (void)data;
    AmmError rc = amm_extract_meta(NULL, 0u, &meta);
    amm_meta_free(&meta);
    amm_jni_throw(env, rc, NULL);
    return NULL;
#else
    size_t in_len = 0u;
    AmmError copy_err = AMM_OK;
    uint8_t *in_buf = amm_jni_copy_in(env, data, &in_len, &copy_err);
    if (in_buf == NULL) { amm_jni_throw_copy_err(env, copy_err); return NULL; }
    AmmError rc = amm_extract_meta(in_buf, in_len, &meta);
    free(in_buf);
    if (rc != AMM_OK) { amm_meta_free(&meta); amm_jni_throw(env, rc, NULL); return NULL; }

    jclass byte_arr_cls = (*env)->FindClass(env, "[B");
    if ((*env)->ExceptionCheck(env) || byte_arr_cls == NULL) {
        if (byte_arr_cls != NULL) (*env)->DeleteLocalRef(env, byte_arr_cls);
        amm_meta_free(&meta);
        amm_jni_throw_oom_if_none(env, "amm_jni: FindClass([B) returned NULL");
        return NULL;
    }
    jobjectArray out = (*env)->NewObjectArray(env, 3, byte_arr_cls, NULL);
    jboolean new_exc = (*env)->ExceptionCheck(env);
    (*env)->DeleteLocalRef(env, byte_arr_cls);
    if (new_exc || out == NULL) {
        if (out != NULL) (*env)->DeleteLocalRef(env, out);
        amm_meta_free(&meta);
        amm_jni_throw_oom_if_none(env, "amm_jni: NewObjectArray returned NULL");
        return NULL;
    }

    const uint8_t *ptrs[3] = { meta.icc_data, meta.exif_data, meta.xmp_data };
    const size_t   lens[3] = { meta.icc_len,  meta.exif_len,  meta.xmp_len  };
    for (jsize i = 0; i < 3; ++i) {
        if (ptrs[i] != NULL && lens[i] > 0u) {
            jbyteArray slot = amm_jni_copy_out(env, ptrs[i], lens[i]);
            if ((*env)->ExceptionCheck(env) || slot == NULL) {
                if (slot != NULL) (*env)->DeleteLocalRef(env, slot);
                (*env)->DeleteLocalRef(env, out);
                amm_meta_free(&meta);
                amm_jni_throw_oom_if_none(env, "amm_jni: copy_out returned NULL");
                return NULL;
            }
            (*env)->SetObjectArrayElement(env, out, i, slot);
            jboolean set_exc = (*env)->ExceptionCheck(env);
            (*env)->DeleteLocalRef(env, slot);
            if (set_exc) { (*env)->DeleteLocalRef(env, out); amm_meta_free(&meta); return NULL; }
        }
    }
    amm_meta_free(&meta);
    return out;
#endif
}

JNIEXPORT jbyteArray JNICALL
Java_dev_alien_media_AlienMedia_nativeDecodeThumbnail(JNIEnv *env, jclass cls, jbyteArray data,
                                                      jint maxW, jint maxH, jboolean autoOrient,
                                                      jintArray outMeta6) {
    (void)cls;
    if (!amm_jni_check_int_array(env, outMeta6, 6, "amm_jni: outMeta6 must have length >= 6")) return NULL;
    AmmImage img;
    amm_image_init(&img);
#if AMM_PROFILE < 1
    (void)data; (void)maxW; (void)maxH; (void)autoOrient;
    AmmError rc = amm_decode_thumbnail(NULL, 0u, 0u, 0u, NULL, &img);
    amm_image_free(&img);
    amm_jni_throw(env, rc, NULL);
    return NULL;
#else
    if (maxW <= 0 || maxH <= 0 || maxW > 65535 || maxH > 65535) {
        amm_jni_throw(env, AMM_ERR_INVALID_ARG, "amm_jni: invalid thumbnail max dimensions");
        return NULL;
    }
    size_t in_len = 0u;
    AmmError copy_err = AMM_OK;
    uint8_t *in_buf = amm_jni_copy_in(env, data, &in_len, &copy_err);
    if (in_buf == NULL) { amm_jni_throw_copy_err(env, copy_err); return NULL; }
    AmmLimits lim = amm_limits_default();
    lim.auto_orient = (autoOrient != JNI_FALSE) ? 1u : 0u;
    AmmError rc = amm_decode_thumbnail(in_buf, in_len, (uint32_t)maxW, (uint32_t)maxH, &lim, &img);
    free(in_buf);
    return amm_jni_finish_image(env, rc, &img, outMeta6, "amm_jni: decoded thumbnail metadata exceeds signed jint range");
#endif
}

JNIEXPORT jint JNICALL
Java_dev_alien_media_AlienMedia_nativeShutdown(JNIEnv *env, jclass cls) {
    (void)env; (void)cls;
    return (jint)amm_shutdown();
}
