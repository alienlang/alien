/* ext/media_mobile/android/jni/amm_jni.c -- Zero-pin C11 JNI bridge for Android 15.
 * Uses strictly GetByteArrayRegion / NewByteArray + SetByteArrayRegion (ZERO pinning),
 * checks ExceptionCheck after every JNI call, and delegates argument and range checks, their
 * error text, and metadata packing to `lib/media_core_leaf_s.aln`. */
#include <jni.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>

#include "amm_core.h"
#include "amm_leaf_s.h"

/* Holds any bridge diagnostic that the leaf writes. */
#define AMM_JNI_WHY 96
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
    jsize n = arr == NULL ? -1 : (*env)->GetArrayLength(env, arr);
    if ((*env)->ExceptionCheck(env)) return false;
    if (n < min_len) { amm_jni_throw(env, AMM_ERR_INVALID_ARG, err_msg); return false; }
    return true;
}

static uint8_t *amm_jni_copy_in(JNIEnv *env, jbyteArray arr, size_t *out_len) {
    *out_len = 0u;
    if ((*env)->ExceptionCheck(env)) return NULL;
    jsize n = arr == NULL ? 0 : (*env)->GetArrayLength(env, arr);
    if ((*env)->ExceptionCheck(env)) return NULL;
    char why[AMM_JNI_WHY];
    int64_t bad = amm_s_jni_check_in_len(n, (uint8_t *)why, sizeof(why));
    if (bad != 0) { amm_jni_throw(env, (AmmError)-bad, why); return NULL; }
    uint8_t *buf = (uint8_t *)malloc((size_t)n);
    if (buf == NULL) { amm_jni_throw(env, AMM_ERR_OOM, "amm_jni: input allocation failed"); return NULL; }
    (*env)->GetByteArrayRegion(env, arr, 0, n, (jbyte *)buf);
    if ((*env)->ExceptionCheck(env)) { free(buf); return NULL; }
    *out_len = (size_t)n;
    return buf;
}

static jbyteArray amm_jni_copy_out(JNIEnv *env, const uint8_t *src, size_t len) {
    if ((*env)->ExceptionCheck(env)) return NULL;
    char why[AMM_JNI_WHY];
    int64_t bad = amm_s_jni_check_out_span((int64_t)(uintptr_t)src, (int64_t)len, (uint8_t *)why, sizeof(why));
    if (bad != 0) { amm_jni_throw(env, (AmmError)-bad, why); return NULL; }
    jbyteArray out = (*env)->NewByteArray(env, (jsize)len);
    if ((*env)->ExceptionCheck(env)) { if (out != NULL) (*env)->DeleteLocalRef(env, out); return NULL; }
    if (out == NULL) { amm_jni_throw_oom_if_none(env, "amm_jni: NewByteArray returned NULL"); return NULL; }
    if (len > 0u) {
        (*env)->SetByteArrayRegion(env, out, 0, (jsize)len, (const jbyte *)src);
        if ((*env)->ExceptionCheck(env)) { (*env)->DeleteLocalRef(env, out); return NULL; }
    }
    return out;
}

/* Command tags shared with lib/media_core_leaf_s.aln. */
typedef enum {
    AMM_JNI_DECODE = 2, AMM_JNI_ENCODE = 3, AMM_JNI_PROBE = 6, AMM_JNI_REGION = 7, AMM_JNI_META = 8, AMM_JNI_THUMBNAIL = 9
} AmmJniOp;
typedef enum { AMM_JNI_IMAGE, AMM_JNI_FIELDS, AMM_JNI_BYTES, AMM_JNI_SPANS } AmmJniResult;
typedef struct { AmmImage img; AmmProbe probe; AmmMeta meta; uint8_t *enc; size_t enc_len; } AmmJniOut;
static const jint amm_jni_no_args[5] = {0};

static AmmError amm_jni_call(AmmJniOp op, const uint8_t *in, size_t n, const jint *a, const AmmLimits *lim, AmmJniOut *o) {
    switch (op) {
    case AMM_JNI_REGION: return amm_decode_region(in, n, (uint32_t)a[0], (uint32_t)a[1], (uint32_t)a[2], (uint32_t)a[3], lim, &o->img);
    case AMM_JNI_THUMBNAIL: return amm_decode_thumbnail(in, n, (uint32_t)a[0], (uint32_t)a[1], lim, &o->img);
    case AMM_JNI_ENCODE: return amm_encode(in, n, (uint32_t)a[0], (uint32_t)a[1], (AmmPixelFormat)a[2],
                                           (AmmContainerFormat)a[3], (uint8_t)a[4], NULL, &o->enc, &o->enc_len);
    case AMM_JNI_PROBE: return amm_probe(in, n, &o->probe);
    case AMM_JNI_META: return amm_extract_meta(in, n, &o->meta);
    case AMM_JNI_DECODE: return amm_decode(in, n, lim, &o->img);
    }
    return AMM_ERR_INVALID_ARG;
}

/* byte[3][] of ICC, EXIF and XMP with null for absent spans. *oom names a failure that raised no exception, to report
 * once the spans are freed. */
static jobjectArray amm_jni_meta_array(JNIEnv *env, const AmmMeta *meta, const char **oom) {
    *oom = "amm_jni: FindClass([B) returned NULL";
    jclass cls = (*env)->FindClass(env, "[B");
    jobjectArray out = ((*env)->ExceptionCheck(env) || cls == NULL) ? NULL : (*env)->NewObjectArray(env, 3, cls, NULL);
    bool failed = (*env)->ExceptionCheck(env) || out == NULL;
    if (cls != NULL) { (*env)->DeleteLocalRef(env, cls); if (failed) *oom = "amm_jni: NewObjectArray returned NULL"; }
    const uint8_t *ptrs[3] = { meta->icc_data, meta->exif_data, meta->xmp_data };
    const size_t   lens[3] = { meta->icc_len,  meta->exif_len,  meta->xmp_len  };
    for (jsize i = 0; i < 3 && !failed; ++i) {
        if (ptrs[i] == NULL || lens[i] == 0u) continue;
        jbyteArray slot = amm_jni_copy_out(env, ptrs[i], lens[i]);
        if (slot == NULL) { *oom = "amm_jni: copy_out returned NULL"; failed = true; break; }
        (*env)->SetObjectArrayElement(env, out, i, slot);
        failed = (*env)->ExceptionCheck(env);
        (*env)->DeleteLocalRef(env, slot);
    }
    if (!failed || (*env)->ExceptionCheck(env)) *oom = NULL;
    if (!failed) return out;
    if (out != NULL) (*env)->DeleteLocalRef(env, out);
    return NULL;
}

/* Shared path of every operation that returns an object or fills ints: check, copy in, call, release, copy out. */
static jobject amm_jni_run(JNIEnv *env, AmmJniOp op, jbyteArray data, const jint *a, jboolean autoOrient, jintArray ints) {
    AmmJniResult kind = AMM_JNI_IMAGE;
    jsize n_ints = 0; /* Length the caller's int array needs, or 0 when the operation takes none. */
    switch (op) {
    case AMM_JNI_DECODE: case AMM_JNI_REGION: case AMM_JNI_THUMBNAIL: kind = AMM_JNI_IMAGE; n_ints = 6; break;
    case AMM_JNI_PROBE: kind = AMM_JNI_FIELDS; n_ints = 8; break;
    case AMM_JNI_ENCODE: kind = AMM_JNI_BYTES; break;
    case AMM_JNI_META: kind = AMM_JNI_SPANS; break;
    }
    if ((*env)->ExceptionCheck(env)) return NULL;
    if (n_ints > 0 && !amm_jni_check_int_array(env, ints, n_ints, kind == AMM_JNI_IMAGE ? "amm_jni: outMeta6 must have length >= 6"
                                                                                       : "amm_jni: outProbe8 must have length >= 8")) return NULL;
    AmmJniOut o = { .enc = NULL };
    amm_image_init(&o.img); amm_probe_init(&o.probe); amm_meta_init(&o.meta);
    AmmError rc;
    char why[AMM_JNI_WHY] = "";
    const char *msg = NULL, *oom = NULL;
    if (AMM_PROFILE < 1 && op != AMM_JNI_DECODE) rc = amm_jni_call(op, NULL, 0u, amm_jni_no_args, NULL, &o);
    else {
        int64_t bad = amm_s_jni_admit(op, (const uint8_t *)a, sizeof(amm_jni_no_args), (uint8_t *)why, sizeof(why));
        if (bad != 0) { amm_jni_throw(env, (AmmError)-bad, why); return NULL; }
        size_t n = 0u;
        uint8_t *in = amm_jni_copy_in(env, data, &n);
        if (in == NULL) return NULL;
        AmmLimits lim = amm_limits_default();
        if (op != AMM_JNI_REGION) lim.auto_orient = (autoOrient != JNI_FALSE) ? 1u : 0u;
        rc = amm_jni_call(op, in, n, a, &lim, &o);
        free(in);
    }
    jint fields[8];
    if (rc == AMM_OK && n_ints > 0) {
        const void *rec = kind == AMM_JNI_IMAGE ? (const void *)&o.img : (const void *)&o.probe;
        rc = (AmmError)-amm_s_jni_pack(op, rec, kind == AMM_JNI_IMAGE ? sizeof(o.img) : sizeof(o.probe), (uint8_t *)fields, sizeof(fields),
                                       (uint8_t *)why, sizeof(why));
        msg = why;
    }
    jobject out = NULL;
    if (rc == AMM_OK && kind == AMM_JNI_IMAGE) out = amm_jni_copy_out(env, o.img.data, o.img.len);
    if (rc == AMM_OK && kind == AMM_JNI_BYTES) out = amm_jni_copy_out(env, o.enc, o.enc_len);
    if (rc == AMM_OK && kind == AMM_JNI_SPANS) out = amm_jni_meta_array(env, &o.meta, &oom);
    amm_image_free(&o.img); amm_buffer_free(o.enc); amm_meta_free(&o.meta);
    if (rc != AMM_OK) amm_jni_throw(env, rc, msg);
    if (oom != NULL) amm_jni_throw_oom_if_none(env, oom);
    if (rc == AMM_OK && n_ints > 0 && (kind == AMM_JNI_FIELDS || out != NULL)) {
        (*env)->SetIntArrayRegion(env, ints, 0, n_ints, fields);
        if ((*env)->ExceptionCheck(env) && out != NULL) { (*env)->DeleteLocalRef(env, out); return NULL; }
    }
    return out;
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
    (void)c; return amm_jni_run(e, AMM_JNI_DECODE, d, amm_jni_no_args, ao, m6);
}
JNIEXPORT jbyteArray JNICALL Java_dev_alien_media_AlienMedia_nativeDecodeRegion(JNIEnv *e, jclass c, jbyteArray d, jint x, jint y, jint w, jint h, jintArray m6) {
    (void)c; return amm_jni_run(e, AMM_JNI_REGION, d, (const jint[5]){ x, y, w, h, 0 }, JNI_FALSE, m6);
}
JNIEXPORT jbyteArray JNICALL Java_dev_alien_media_AlienMedia_nativeDecodeThumbnail(JNIEnv *e, jclass c, jbyteArray d, jint mw, jint mh, jboolean ao, jintArray m6) {
    (void)c; return amm_jni_run(e, AMM_JNI_THUMBNAIL, d, (const jint[5]){ mw, mh, 0, 0, 0 }, ao, m6);
}
JNIEXPORT jbyteArray JNICALL Java_dev_alien_media_AlienMedia_nativeEncode(
    JNIEnv *e, jclass c, jbyteArray pixels, jint w, jint h, jint pixFmt, jint dstFmt, jint quality) {
    (void)c; return amm_jni_run(e, AMM_JNI_ENCODE, pixels, (const jint[5]){ w, h, pixFmt, dstFmt, quality }, JNI_FALSE, NULL);
}
JNIEXPORT void JNICALL Java_dev_alien_media_AlienMedia_nativeProbe(JNIEnv *e, jclass c, jbyteArray data, jintArray outProbe8) {
    (void)c; (void)amm_jni_run(e, AMM_JNI_PROBE, data, amm_jni_no_args, JNI_FALSE, outProbe8);
}
JNIEXPORT jobjectArray JNICALL Java_dev_alien_media_AlienMedia_nativeExtractMeta(JNIEnv *e, jclass c, jbyteArray data) {
    (void)c; return amm_jni_run(e, AMM_JNI_META, data, amm_jni_no_args, JNI_FALSE, NULL);
}
