/* ext/media_mobile/android/jni/amm_jni.c -- Zero-pin C11 JNI bridge for Android 15.
 * Uses strictly GetByteArrayRegion / NewByteArray + SetByteArrayRegion (ZERO pinning),
 * checks ExceptionCheck after every JNI call, and delegates pure error formatting,
 * range validation, and metadata packing to `lib/media_core_leaf_s.aln`. */
#include <jni.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>

#include "amm_core.h"
#include "amm_leaf_s.h"

_Static_assert(sizeof(jint) == 4u, "amm_jni requires 32-bit jint matching lib/media_core_leaf_s.aln");

static void amm_jni_throw(JNIEnv *env, AmmError code, const char *local_msg) {
    if ((*env)->ExceptionCheck(env)) return;
    jclass ex_cls = (*env)->FindClass(env, "java/lang/IllegalStateException");
    if ((*env)->ExceptionCheck(env) || ex_cls == NULL) {
        if (ex_cls != NULL) (*env)->DeleteLocalRef(env, ex_cls);
        return;
    }
    const char *msg = (local_msg != NULL) ? local_msg : amm_last_error();
    char buf[600];
    (void)amm_s_jni_format_error((uint8_t *)buf, (int64_t)sizeof(buf), (int64_t)code, (const uint8_t *)msg);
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

static bool amm_jni_check_int_array(JNIEnv *env, jintArray arr, jsize min_len, const char *err_msg) {
    if ((*env)->ExceptionCheck(env)) return false;
    if (arr == NULL) { amm_jni_throw(env, AMM_ERR_INVALID_ARG, err_msg); return false; }
    jsize n = (*env)->GetArrayLength(env, arr);
    if ((*env)->ExceptionCheck(env)) return false;
    if (n < min_len) { amm_jni_throw(env, AMM_ERR_INVALID_ARG, err_msg); return false; }
    return true;
}

static uint8_t *amm_jni_copy_in(JNIEnv *env, jbyteArray arr, size_t *out_len) {
    *out_len = 0u;
    if ((*env)->ExceptionCheck(env)) return NULL;
    if (arr == NULL) { amm_jni_throw(env, AMM_ERR_INVALID_ARG, "amm_jni: invalid input byte array"); return NULL; }
    jsize n = (*env)->GetArrayLength(env, arr);
    if ((*env)->ExceptionCheck(env)) return NULL;
    int64_t vr = amm_s_jni_check_in_len((int64_t)n);
    if (vr != 0) {
        amm_jni_throw(env, (AmmError)vr, vr == 1 ? "amm_jni: invalid input byte array" : "amm_jni: input exceeds 64 MiB limit");
        return NULL;
    }
    uint8_t *buf = (uint8_t *)malloc((size_t)n);
    if (buf == NULL) { amm_jni_throw(env, AMM_ERR_OOM, "amm_jni: input allocation failed"); return NULL; }
    (*env)->GetByteArrayRegion(env, arr, 0, n, (jbyte *)buf);
    if ((*env)->ExceptionCheck(env)) { free(buf); return NULL; }
    *out_len = (size_t)n;
    return buf;
}

static jbyteArray amm_jni_copy_out(JNIEnv *env, const uint8_t *src, size_t len) {
    if ((*env)->ExceptionCheck(env)) return NULL;
    int64_t vr = amm_s_jni_check_out_span((int64_t)(uintptr_t)src, (int64_t)len);
    if (vr != 0) {
        amm_jni_throw(env, (AmmError)vr, vr == 3 ? "amm_jni: output exceeds JVM array limit" : "amm_jni: null output buffer with nonzero length");
        return NULL;
    }
    jbyteArray out = (*env)->NewByteArray(env, (jsize)len);
    if ((*env)->ExceptionCheck(env)) { if (out != NULL) (*env)->DeleteLocalRef(env, out); return NULL; }
    if (out == NULL) { amm_jni_throw_oom_if_none(env, "amm_jni: NewByteArray returned NULL"); return NULL; }
    if (len > 0u) {
        (*env)->SetByteArrayRegion(env, out, 0, (jsize)len, (const jbyte *)src);
        if ((*env)->ExceptionCheck(env)) { (*env)->DeleteLocalRef(env, out); return NULL; }
    }
    return out;
}

static jbyteArray amm_jni_finish_image(JNIEnv *env, AmmError rc, AmmImage *img, jintArray outMeta6) {
    if (rc != AMM_OK) { amm_image_free(img); amm_jni_throw(env, rc, NULL); return NULL; }
    jint meta[6];
    if (amm_s_jni_pack_image_meta((const uint8_t *)img, (int64_t)sizeof(*img), (uint8_t *)meta, (int64_t)sizeof(meta)) == 0) {
        amm_image_free(img); amm_jni_throw(env, AMM_ERR_LIMIT_EXCEEDED, "amm_jni: decoded metadata exceeds signed jint range"); return NULL;
    }
    jbyteArray out = amm_jni_copy_out(env, img->data, img->len);
    amm_image_free(img);
    if (out == NULL) return NULL;
    (*env)->SetIntArrayRegion(env, outMeta6, 0, 6, meta);
    if ((*env)->ExceptionCheck(env)) { (*env)->DeleteLocalRef(env, out); return NULL; }
    return out;
}

/* kind: 0 = decode, 1 = decodeRegion(a=x,b=y,c=w,d=h), 2 = decodeThumbnail(a=maxW,b=maxH). */
static jbyteArray amm_jni_run_image(JNIEnv *env, int kind, jbyteArray data, jint a, jint b, jint c, jint d,
                                    jboolean autoOrient, jintArray outMeta6) {
    if (!amm_jni_check_int_array(env, outMeta6, 6, "amm_jni: outMeta6 must have length >= 6")) return NULL;
    AmmImage img; amm_image_init(&img);
#if AMM_PROFILE < 1
    (void)a; (void)b; (void)c; (void)d;
    if (kind == 1) return amm_jni_finish_image(env, amm_decode_region(NULL, 0u, 0u, 0u, 0u, 0u, NULL, &img), &img, outMeta6);
    if (kind == 2) return amm_jni_finish_image(env, amm_decode_thumbnail(NULL, 0u, 0u, 0u, NULL, &img), &img, outMeta6);
#else
    int64_t ar = amm_s_jni_validate_image_args((int64_t)kind, (int64_t)a, (int64_t)b, (int64_t)c, (int64_t)d);
    if (ar != 0) {
        amm_jni_throw(env, AMM_ERR_INVALID_ARG, ar == 1 ? "amm_jni: invalid region coordinates or dimensions" : "amm_jni: invalid thumbnail max dimensions");
        return NULL;
    }
#endif
    size_t in_len = 0u;
    uint8_t *in_buf = amm_jni_copy_in(env, data, &in_len);
    if (in_buf == NULL) return NULL;
    AmmLimits lim = amm_limits_default();
    if (kind != 1) lim.auto_orient = (autoOrient != JNI_FALSE) ? 1u : 0u;
    AmmError rc;
#if AMM_PROFILE >= 1
    if (kind == 1) rc = amm_decode_region(in_buf, in_len, (uint32_t)a, (uint32_t)b, (uint32_t)c, (uint32_t)d, &lim, &img);
    else if (kind == 2) rc = amm_decode_thumbnail(in_buf, in_len, (uint32_t)a, (uint32_t)b, &lim, &img);
    else rc = amm_decode(in_buf, in_len, &lim, &img);
#else
    rc = amm_decode(in_buf, in_len, &lim, &img);
#endif
    free(in_buf);
    return amm_jni_finish_image(env, rc, &img, outMeta6);
}

JNIEXPORT jint JNICALL Java_dev_alien_media_AlienMedia_nativeAbiVersion(JNIEnv *e, jclass c) { (void)e; (void)c; return (jint)amm_abi_version(); }
JNIEXPORT jint JNICALL Java_dev_alien_media_AlienMedia_nativeShutdown(JNIEnv *e, jclass c) { (void)e; (void)c; return (jint)amm_shutdown(); }

JNIEXPORT jint JNICALL Java_dev_alien_media_AlienMedia_nativeExifOrientation(JNIEnv *env, jclass cls, jbyteArray data) {
    (void)cls;
    size_t in_len = 0u;
    uint8_t *in_buf = amm_jni_copy_in(env, data, &in_len), ori = 1u;
    if (in_buf == NULL) return 1;
    AmmError rc = amm_exif_orientation(in_buf, in_len, &ori); free(in_buf);
    if (rc != AMM_OK) { amm_jni_throw(env, rc, NULL); return 1; }
    return (jint)ori;
}

JNIEXPORT jbyteArray JNICALL Java_dev_alien_media_AlienMedia_nativeDecode(JNIEnv *e, jclass c, jbyteArray d, jboolean ao, jintArray m6) {
    (void)c; return amm_jni_run_image(e, 0, d, 0, 0, 0, 0, ao, m6);
}
JNIEXPORT jbyteArray JNICALL Java_dev_alien_media_AlienMedia_nativeDecodeRegion(JNIEnv *e, jclass c, jbyteArray d, jint x, jint y, jint w, jint h, jintArray m6) {
    (void)c; return amm_jni_run_image(e, 1, d, x, y, w, h, JNI_FALSE, m6);
}
JNIEXPORT jbyteArray JNICALL Java_dev_alien_media_AlienMedia_nativeDecodeThumbnail(JNIEnv *e, jclass c, jbyteArray d, jint mw, jint mh, jboolean ao, jintArray m6) {
    (void)c; return amm_jni_run_image(e, 2, d, mw, mh, 0, 0, ao, m6);
}

JNIEXPORT jbyteArray JNICALL Java_dev_alien_media_AlienMedia_nativeEncode(
    JNIEnv *env, jclass cls, jbyteArray pixels, jint w, jint h, jint pixFmt, jint dstFmt, jint quality) {
    (void)cls;
    if ((*env)->ExceptionCheck(env)) return NULL;
    uint8_t *enc_buf = NULL; size_t enc_len = 0u;
#if AMM_PROFILE < 1
    (void)pixels; (void)w; (void)h; (void)pixFmt; (void)dstFmt; (void)quality;
    amm_jni_throw(env, amm_encode(NULL, 0u, 0u, 0u, 0u, 0u, 0u, NULL, &enc_buf, &enc_len), NULL); return NULL;
#else
    int64_t ev = amm_s_jni_validate_encode_args((int64_t)w, (int64_t)h, (int64_t)pixFmt, (int64_t)dstFmt, (int64_t)quality);
    if (ev != 0) {
        amm_jni_throw(env, (AmmError)ev, ev == 2 ? "amm_jni: unsupported destination container format" : "amm_jni: invalid encode dimensions, pixel format, or quality");
        return NULL;
    }
    size_t pix_len = 0u;
    uint8_t *pix_buf = amm_jni_copy_in(env, pixels, &pix_len);
    if (pix_buf == NULL) return NULL;
    AmmError rc = amm_encode(pix_buf, pix_len, (uint32_t)w, (uint32_t)h, (AmmPixelFormat)pixFmt,
                             (AmmContainerFormat)dstFmt, (uint8_t)quality, NULL, &enc_buf, &enc_len);
    free(pix_buf);
    if (rc != AMM_OK) { amm_buffer_free(enc_buf); amm_jni_throw(env, rc, NULL); return NULL; }
    jbyteArray out = amm_jni_copy_out(env, enc_buf, enc_len);
    amm_buffer_free(enc_buf);
    return out;
#endif
}

JNIEXPORT void JNICALL Java_dev_alien_media_AlienMedia_nativeProbe(JNIEnv *env, jclass cls, jbyteArray data, jintArray outProbe8) {
    (void)cls;
    if (!amm_jni_check_int_array(env, outProbe8, 8, "amm_jni: outProbe8 must have length >= 8")) return;
    AmmProbe pr; amm_probe_init(&pr);
#if AMM_PROFILE < 1
    (void)data; amm_jni_throw(env, amm_probe(NULL, 0u, &pr), NULL);
#else
    size_t in_len = 0u;
    uint8_t *in_buf = amm_jni_copy_in(env, data, &in_len);
    if (in_buf == NULL) return;
    AmmError rc = amm_probe(in_buf, in_len, &pr); free(in_buf);
    if (rc != AMM_OK) { amm_jni_throw(env, rc, NULL); return; }
    jint fields[8];
    if (amm_s_jni_pack_probe((const uint8_t *)&pr, (int64_t)sizeof(pr), (uint8_t *)fields, (int64_t)sizeof(fields)) == 0) {
        amm_jni_throw(env, AMM_ERR_LIMIT_EXCEEDED, "amm_jni: probe dimensions exceed signed jint range"); return;
    }
    (*env)->SetIntArrayRegion(env, outProbe8, 0, 8, fields);
    (void)(*env)->ExceptionCheck(env);
#endif
}

JNIEXPORT jobjectArray JNICALL Java_dev_alien_media_AlienMedia_nativeExtractMeta(JNIEnv *env, jclass cls, jbyteArray data) {
    (void)cls;
    if ((*env)->ExceptionCheck(env)) return NULL;
    AmmMeta meta; amm_meta_init(&meta);
#if AMM_PROFILE < 1
    (void)data; AmmError rc = amm_extract_meta(NULL, 0u, &meta); amm_meta_free(&meta); amm_jni_throw(env, rc, NULL); return NULL;
#else
    size_t in_len = 0u;
    uint8_t *in_buf = amm_jni_copy_in(env, data, &in_len);
    if (in_buf == NULL) return NULL;
    AmmError rc = amm_extract_meta(in_buf, in_len, &meta); free(in_buf);
    if (rc != AMM_OK) { amm_meta_free(&meta); amm_jni_throw(env, rc, NULL); return NULL; }
    jobjectArray out = NULL;
    const char *oom_msg = "amm_jni: FindClass([B) returned NULL";
    jclass byte_arr_cls = (*env)->FindClass(env, "[B");
    if ((*env)->ExceptionCheck(env) || byte_arr_cls == NULL) {
        if (byte_arr_cls != NULL) (*env)->DeleteLocalRef(env, byte_arr_cls);
        goto fail_oom;
    }
    out = (*env)->NewObjectArray(env, 3, byte_arr_cls, NULL);
    jboolean exc = (*env)->ExceptionCheck(env);
    (*env)->DeleteLocalRef(env, byte_arr_cls);
    if (exc || out == NULL) { oom_msg = "amm_jni: NewObjectArray returned NULL"; goto fail_oom; }
    const uint8_t *ptrs[3] = { meta.icc_data, meta.exif_data, meta.xmp_data };
    const size_t   lens[3] = { meta.icc_len,  meta.exif_len,  meta.xmp_len  };
    for (jsize i = 0; i < 3; ++i) {
        if (ptrs[i] == NULL || lens[i] == 0u) continue;
        jbyteArray slot = amm_jni_copy_out(env, ptrs[i], lens[i]);
        if ((*env)->ExceptionCheck(env) || slot == NULL) {
            if (slot != NULL) (*env)->DeleteLocalRef(env, slot);
            oom_msg = "amm_jni: copy_out returned NULL"; goto fail_oom;
        }
        (*env)->SetObjectArrayElement(env, out, i, slot);
        exc = (*env)->ExceptionCheck(env);
        (*env)->DeleteLocalRef(env, slot);
        if (exc) goto fail_clean;
    }
    amm_meta_free(&meta); return out;
fail_oom:
    if (out != NULL) (*env)->DeleteLocalRef(env, out);
    amm_meta_free(&meta); amm_jni_throw_oom_if_none(env, oom_msg); return NULL;
fail_clean:
    if (out != NULL) (*env)->DeleteLocalRef(env, out);
    amm_meta_free(&meta); return NULL;
#endif
}
