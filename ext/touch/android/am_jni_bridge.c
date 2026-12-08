/*
 * ext/touch/android/am_jni_bridge.c -- Full TOUCH §5.2 bounded JNI bridge
 * for AlienTouch Android Host.
 *
 * Exposes all 12 core JNI methods to JVM/ART:
 *   1.  nativeCreate
 *   2.  nativeLoadBytecode
 *   3.  nativeRegisterAot
 *   4.  nativeHotReload          (omitted completely under -DALIEN_TOUCH_RELEASE or -DALIEN_TOUCH_AOT_ONLY)
 *   5.  nativeStep
 *   6.  nativeProvideMeasures
 *   7.  nativeEmitRecoveryReset
 *   8.  nativeCommit             (returns jint only: zero JNI allocation)
 *   9.  nativeReadEffects        (retryable copy of committed AMEF bytes)
 *   10. nativeAckEffects         (acknowledges committed effects, unblocking step)
 *   11. nativeAbort
 *   12. nativeDestroy
 *
 * Dev-only AmDevTape gesture replay (omitted with nativeHotReload):
 *   nativeTapeStart, nativeTapeStop, nativeTapeCount, nativeTapeReplayReload.
 *   nativeStep / nativeStepInto stage each accepted raw AMEV turn; it joins the
 *   tape only when nativeCommit / nativeFinishApplyAndCommit commits that turn.
 *
 * Security & JNI discipline:
 *   - Stable generation-checked handle table AmJniSlot[64] (no raw C pointers in Java).
 *   - Strictly bounded GetByteArrayRegion / NewByteArray + SetByteArrayRegion copies
 *     (ZERO GetPrimitiveArrayCritical, jsize overflow checks, <= 16 local refs).
 *   - Owner-thread enforcement + busy/apply_in_progress/deferred_destroy lifetime guard.
 *   - Universal staged-response rollback: any JNI allocation, copy, or envelope failure
 *     while returning a staged MEASURE_PENDING or PATCH_PENDING response unconditionally
 *     calls am_app_abort(app, token, AM_ABORT_VALIDATION) before throwing/returning.
 */

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#if defined(ALIEN_TOUCH_ANDROID_SHIM)
/* Compile-only shim for off-NDK cross-object checks. Not ABI-compatible with ART. */
void *malloc(size_t len);
void *calloc(size_t nmemb, size_t size);
void  free(void *ptr);
typedef int8_t   jbyte;
typedef int32_t  jint;
typedef int64_t  jlong;
typedef double   jdouble;
typedef int32_t  jsize;
typedef uint8_t  jboolean;
typedef void    *jobject;
typedef void    *jclass;
typedef void    *jstring;
typedef void    *jbyteArray;
typedef void    *jintArray;
typedef void    *jlongArray;
#define JNIEXPORT __attribute__((visibility("default")))
#define JNICALL
#define JNI_TRUE  1
#define JNI_FALSE 0
struct JNINativeInterface_ {
    jclass     (*FindClass)(void *env, const char *name);
    jint       (*ThrowNew)(void *env, jclass clazz, const char *msg);
    jboolean   (*ExceptionCheck)(void *env);
    void       (*DeleteLocalRef)(void *env, jobject ref);
    jsize      (*GetStringLength)(void *env, jstring str);
    jsize      (*GetStringUTFLength)(void *env, jstring str);
    void       (*GetStringUTFRegion)(void *env, jstring str, jsize start, jsize len, char *buf);
    jsize      (*GetArrayLength)(void *env, void *arr);
    void       (*GetByteArrayRegion)(void *env, jbyteArray arr, jsize start, jsize len, jbyte *buf);
    jbyteArray (*NewByteArray)(void *env, jsize len);
    void       (*SetByteArrayRegion)(void *env, jbyteArray arr, jsize start, jsize len, const jbyte *buf);
    void       (*SetIntArrayRegion)(void *env, jintArray arr, jsize start, jsize len, const jint *buf);
    void       (*SetLongArrayRegion)(void *env, jlongArray arr, jsize start, jsize len, const jlong *buf);
    void       (*GetLongArrayRegion)(void *env, jlongArray arr, jsize start, jsize len, jlong *buf);
};
typedef const struct JNINativeInterface_ *JNIEnv;
typedef int am_mutex_t;
#define AM_MUTEX_INIT 0
static inline void am_mutex_lock(am_mutex_t *m)   { (void)m; }
static inline void am_mutex_unlock(am_mutex_t *m) { (void)m; }
#else
#include <jni.h>
#include <pthread.h>
#include <stdlib.h>
typedef pthread_mutex_t am_mutex_t;
#define AM_MUTEX_INIT PTHREAD_MUTEX_INITIALIZER
static inline void am_mutex_lock(am_mutex_t *m)   { (void)pthread_mutex_lock(m); }
static inline void am_mutex_unlock(am_mutex_t *m) { (void)pthread_mutex_unlock(m); }
#endif

#include "am_aot_rt.h"
#include "am_runtime.h"
#include "am_anim.h"
#include "am_primitives.h"
#include "am_ambp_stream.h"
#include "am_layout_v2.h"

/* ========================================================================= */
/* Stable Handle Table (AmJniSlot[64]) & AOT Registry                        */
/* ========================================================================= */

#define AM_JNI_MAX_SLOTS        64U
#define AM_JNI_MAX_GEN          0x7FFFFFFFU
#define AM_JNI_MAX_AOT_ENTRIES  16U
#define AM_JNI_AOT_NAME_MAX     128U
#define AM_JNI_STACK_COPY_BYTES 4096U
#define AM_JNI_AMMR_MAX_BYTES (AM_AMMR_HDR_SIZE + 12U * AM_MAX_MEASURE_BATCH)

/* Step/measure/reload/recovery metadata slots written into Java long[9] / long[10] outMeta. */
#define AM_META_STATUS           0
#define AM_META_TOKEN            1
#define AM_META_CODE_EPOCH       2
#define AM_META_MEASURE_ENV_GEN  3
#define AM_META_ROUND            4
#define AM_META_VIEW_EPOCH       5
#define AM_META_CONSUMED_COUNT   6
#define AM_META_TEXT_REV_COUNT   7
#define AM_META_SCROLL_ACK_COUNT 8
#define AM_META_LEN              9
#define AM_META_PAYLOAD_LEN      9
#define AM_META_EXT_LEN          10

#if defined(ALIEN_TOUCH_EMBED_AOT) || defined(ALIEN_TOUCH_ANDROID_EMBED_AOT)
#define AM_JNI_HAS_EMBED_AOT 1
#endif

#if !defined(ALIEN_TOUCH_WAVE3_SHELL) && !defined(ALIEN_TOUCH_AOT_ONLY)
#define AM_JNI_ALLOW_MUTABLE_AOT_REGISTRY 1
#endif

#if !defined(ALIEN_TOUCH_AOT_ONLY)
#define AM_JNI_ALLOW_BYTECODE_LOAD 1
#endif

#if !defined(ALIEN_TOUCH_RELEASE) && defined(AM_JNI_ALLOW_BYTECODE_LOAD)
#define AM_JNI_HAS_DEV_TAPE 1
/* Heap-owned dev tape plus the raw AMEV of the step turn awaiting commit. */
typedef struct {
    AmDevTape tape;
    uint64_t  pending_token;
    uint32_t  pending_len;
    uint8_t   pending[AM_DEV_TAPE_BUF_BYTES];
} AmJniDevTape;
#endif

typedef struct {
    bool     in_use;
    bool     busy;
    bool     apply_in_progress;
    bool     deferred_destroy;
    uint32_t gen;
    uint64_t owner_tid;
    AmApp   *app;
    AmAnimEngine *anim;
    AmAmbsHostGate *ambs_gate;
    uint8_t        *ambs_buf;
    AmVarList       varlist;
    int32_t        *varlist_heights;
    int64_t        *varlist_bit;
    bool            varlist_inited;
#ifdef AM_JNI_HAS_DEV_TAPE
    AmJniDevTape *dev_tape;
    bool          tape_recording;
#endif
} AmJniSlot;

static am_mutex_t    g_slots_mu = AM_MUTEX_INIT;
static AmJniSlot     g_slots[AM_JNI_MAX_SLOTS];

#ifdef AM_JNI_ALLOW_MUTABLE_AOT_REGISTRY
typedef struct {
    bool               in_use;
    char               name[AM_JNI_AOT_NAME_MAX];
    const AmAotVTable *vtable;
} AmJniAotEntry;

static AmJniAotEntry g_aot_entries[AM_JNI_MAX_AOT_ENTRIES];
#endif

/* Invalidate the handle under the table lock before destroying outside it. */
static AmApp *slot_detach(AmJniSlot *slot) {
    AmApp *app = slot->app;
    slot->app = NULL;
    slot->in_use = false;
    slot->busy = false;
    slot->apply_in_progress = false;
    slot->deferred_destroy = false;
    slot->owner_tid = 0U;
    free(slot->anim);
    slot->anim = NULL;
    free(slot->ambs_gate);
    slot->ambs_gate = NULL;
    free(slot->ambs_buf);
    slot->ambs_buf = NULL;
    free(slot->varlist_heights);
    slot->varlist_heights = NULL;
    free(slot->varlist_bit);
    slot->varlist_bit = NULL;
    slot->varlist = (AmVarList){0};
    slot->varlist_inited = false;
#ifdef AM_JNI_HAS_DEV_TAPE
    free(slot->dev_tape);
    slot->dev_tape = NULL;
    slot->tape_recording = false;
#endif
    return app;
}

#if !defined(ALIEN_TOUCH_ANDROID_SHIM)
/* Unlike pthread_t, this ID is never recycled. Handles must still be closed
 * by their owner before it exits. No pthread destructor outlives the JNI DSO. */
static _Thread_local uint64_t g_thread_owner;
static uint64_t g_last_owner;
#endif

static uint64_t am_jni_current_tid(void) {
#if defined(ALIEN_TOUCH_ANDROID_SHIM)
    return 1U;
#else
    return g_thread_owner; /* A wrong-thread probe never takes the slot lock here. */
#endif
}

/* Only creation claims an owner ID, and does so before locking for a slot. */
static uint64_t jni_claim_owner(void) {
#if defined(ALIEN_TOUCH_ANDROID_SHIM)
    return am_jni_current_tid();
#else
    if (g_thread_owner == 0U) {
        am_mutex_lock(&g_slots_mu);
        if (g_last_owner != UINT64_MAX) g_thread_owner = ++g_last_owner;
        am_mutex_unlock(&g_slots_mu);
    }
    return g_thread_owner;
#endif
}

#ifdef AM_JNI_HAS_EMBED_AOT
#ifndef AM_ANDROID_EMBEDDED_AOT_SYMBOL
#define AM_ANDROID_EMBEDDED_AOT_SYMBOL am_aot_vtable
#endif
extern const AmAotVTable AM_ANDROID_EMBEDDED_AOT_SYMBOL;
#endif

#ifdef AM_JNI_ALLOW_MUTABLE_AOT_REGISTRY
static bool jni_streq(const char *a, const char *b) {
    size_t i = 0;
    while (a[i] != '\0' && b[i] != '\0') {
        if (a[i] != b[i]) return false;
        ++i;
    }
    return a[i] == b[i];
}

static bool jni_strcopy(char *dst, size_t cap, const char *src) {
    if (dst == NULL || src == NULL || cap == 0U) return false;
    size_t i = 0;
    while (src[i] != '\0') {
        if (i + 1U >= cap) return false;
        dst[i] = src[i];
        ++i;
    }
    dst[i] = '\0';
    return true;
}

/* Native C registration helper for embedding/linking named AmAotVTable instances. */
JNIEXPORT int JNICALL
am_jni_register_aot_vtable(const char *name, const AmAotVTable *vtable) {
    if (name == NULL || name[0] == '\0' || vtable == NULL) {
        return AM_ERR_INVALID;
    }
    int rc = AM_ERR_OOM;
    am_mutex_lock(&g_slots_mu);
    for (uint32_t i = 0; i < AM_JNI_MAX_AOT_ENTRIES; ++i) {
        if (g_aot_entries[i].in_use && jni_streq(g_aot_entries[i].name, name)) {
            g_aot_entries[i].vtable = vtable;
            rc = AM_OK;
            break;
        }
    }
    if (rc != AM_OK) {
        for (uint32_t i = 0; i < AM_JNI_MAX_AOT_ENTRIES; ++i) {
            if (!g_aot_entries[i].in_use) {
                if (jni_strcopy(g_aot_entries[i].name, AM_JNI_AOT_NAME_MAX, name)) {
                    g_aot_entries[i].vtable = vtable;
                    g_aot_entries[i].in_use = true;
                    rc = AM_OK;
                } else {
                    rc = AM_ERR_INVALID;
                }
                break;
            }
        }
    }
    am_mutex_unlock(&g_slots_mu);
    return rc;
}

static const AmAotVTable *lookup_aot_vtable(const char *name) {
    const AmAotVTable *found = NULL;
    am_mutex_lock(&g_slots_mu);
    if (name != NULL && name[0] != '\0') {
        for (uint32_t i = 0; i < AM_JNI_MAX_AOT_ENTRIES; ++i) {
            if (g_aot_entries[i].in_use && jni_streq(g_aot_entries[i].name, name)) {
                found = g_aot_entries[i].vtable;
                break;
            }
        }
    }
    am_mutex_unlock(&g_slots_mu);
#ifdef AM_JNI_HAS_EMBED_AOT
    if (found == NULL && (name == NULL || name[0] == '\0' || jni_streq(name, "default")
#ifdef AM_ANDROID_EMBEDDED_AOT_NAME
            || jni_streq(name, AM_ANDROID_EMBEDDED_AOT_NAME)
#endif
        )) {
        found = &AM_ANDROID_EMBEDDED_AOT_SYMBOL;
    }
#endif
    return found;
}
#endif /* AM_JNI_ALLOW_MUTABLE_AOT_REGISTRY */

static inline jlong encode_handle(uint32_t gen, uint32_t idx) {
    return (jlong)((((uint64_t)gen) << 32) | (uint64_t)idx);
}

static inline bool decode_handle(jlong handle, uint32_t *out_gen, uint32_t *out_idx) {
    if (handle == 0) {
        return false;
    }
    uint64_t u = (uint64_t)handle;
    uint32_t idx = (uint32_t)(u & 0xFFFFFFFFULL);
    uint32_t gen = (uint32_t)(u >> 32);
    if (idx >= AM_JNI_MAX_SLOTS || gen == 0U || gen > AM_JNI_MAX_GEN) {
        return false;
    }
    *out_gen = gen;
    *out_idx = idx;
    return true;
}

/* Acquire exclusive access to slot on its owner thread. */
static int slot_acquire(jlong handle, AmApp **out_app, uint32_t *out_idx) {
    uint32_t gen = 0U, idx = 0U;
    if (!decode_handle(handle, &gen, &idx)) {
        return AM_ERR_INVALID;
    }
    uint64_t tid = am_jni_current_tid();
    int rc = AM_OK;
    AmApp *app = NULL;

    am_mutex_lock(&g_slots_mu);
    AmJniSlot *s = &g_slots[idx];
    if (!s->in_use || s->gen != gen || s->app == NULL) {
        rc = AM_ERR_INVALID;
    } else if (s->owner_tid != tid) {
        rc = AM_ERR_WRONG_THREAD;
    } else if (s->busy) {
        rc = AM_ERR_BUSY;
    } else {
        s->busy = true;
        app = s->app;
    }
    am_mutex_unlock(&g_slots_mu);

    if (rc == AM_OK) {
        *out_app = app;
        *out_idx = idx;
    }
    return rc;
}

static void slot_release(uint32_t idx) {
    AmApp *to_destroy = NULL;
    am_mutex_lock(&g_slots_mu);
    AmJniSlot *s = &g_slots[idx];
    s->busy = false;
    if (s->deferred_destroy && !s->apply_in_progress) {
        to_destroy = slot_detach(s);
    }
    am_mutex_unlock(&g_slots_mu);

    if (to_destroy != NULL) {
        am_app_destroy(to_destroy);
    }
}

#ifdef AM_JNI_HAS_DEV_TAPE
/* Stage the raw AMEV of an accepted step turn (slot held busy by the caller).
 * Oversized batches stop recording: the tape could never hold them. */
static void jni_tape_stage(uint32_t idx, const uint8_t *amev, size_t len, int rc,
                           const AmPatchEnvelope *patch, const AmMeasureEnvelope *measure) {
    AmJniSlot *s = &g_slots[idx];
    AmJniDevTape *t = s->dev_tape;
    if (!s->tape_recording || t == NULL) return;
    t->pending_len = 0U;
    t->pending_token = 0U;
    if (rc != AM_STATUS_PATCH_PENDING && rc != AM_STATUS_MEASURE_PENDING) return;
    if (len == 0U || len > sizeof(t->pending)) {
        s->tape_recording = false;
        return;
    }
    am_memcpy(t->pending, amev, len);
    t->pending_len = (uint32_t)len;
    t->pending_token = rc == AM_STATUS_PATCH_PENDING ? patch->pending_token : measure->pending_token;
}

/* Append the staged turn once its token commits; a full tape stops recording. */
static void jni_tape_commit(uint32_t idx, uint64_t token) {
    AmJniSlot *s = &g_slots[idx];
    AmJniDevTape *t = s->dev_tape;
    if (t == NULL || t->pending_len == 0U) return;
    uint32_t len = t->pending_len;
    bool match = t->pending_token == token;
    t->pending_len = 0U;
    t->pending_token = 0U;
    if (match && s->tape_recording && am_dev_tape_record(&t->tape, t->pending, len) != AM_OK) {
        s->tape_recording = false;
    }
}
#endif

/* ========================================================================= */
/* Bounded JNI Copy & Exception Helpers (Zero GetPrimitiveArrayCritical)     */
/* ========================================================================= */

static void throw_java_exception(JNIEnv *env, const char *cls_name, const char *msg) {
    if ((*env)->ExceptionCheck(env)) {
        return; /* Preserve already-pending exception (e.g., OutOfMemoryError). */
    }
    jclass cls = (*env)->FindClass(env, cls_name);
    if (cls != NULL) {
        if (!(*env)->ExceptionCheck(env)) {
            (*env)->ThrowNew(env, cls, msg);
        }
        (*env)->DeleteLocalRef(env, cls);
    }
}

/* Copy arr[0..len) into stack_buf when it fits, falling back to malloc for large payloads. */
static int copy_in_bytes_slice(JNIEnv *env, jbyteArray arr, jsize req_len, bool use_full_len,
                               size_t max_bytes, uint8_t *stack_buf, size_t stack_cap,
                               uint8_t **out_buf, size_t *out_len) {
    *out_buf = NULL;
    *out_len = 0U;
    if (arr == NULL) {
        return AM_ERR_INVALID;
    }
    jsize arr_len = (*env)->GetArrayLength(env, arr);
    if ((*env)->ExceptionCheck(env)) {
        return AM_ERR_INVALID;
    }
    jsize len = use_full_len ? arr_len : req_len;
    if (len < 0 || len > arr_len) {
        return AM_ERR_INVALID;
    }
    if ((size_t)len > max_bytes) {
        return AM_ERR_PAYLOAD_TOO_LARGE;
    }
    if (len == 0) {
        return AM_OK;
    }
    uint8_t *buf;
    if (stack_buf != NULL && (size_t)len <= stack_cap) {
        buf = stack_buf;
    } else {
        buf = (uint8_t *)malloc((size_t)len);
        if (buf == NULL) {
            return AM_ERR_OOM;
        }
    }
    (*env)->GetByteArrayRegion(env, arr, 0, len, (jbyte *)buf);
    if ((*env)->ExceptionCheck(env)) {
        if (buf != stack_buf) {
            free(buf);
        }
        return AM_ERR_INVALID;
    }
    *out_buf = buf;
    *out_len = (size_t)len;
    return AM_OK;
}

static inline void free_copied_bytes(uint8_t *buf, uint8_t *stack_buf) {
    if (buf != NULL && buf != stack_buf) {
        free(buf);
    }
}

#ifdef AM_JNI_ALLOW_BYTECODE_LOAD
static int copy_in_bytecode(JNIEnv *env, const AmApp *app, jbyteArray arr,
                            uint8_t **out_buf, size_t *out_len) {
    if (arr == NULL) return AM_ERR_INVALID;
    jsize len = (*env)->GetArrayLength(env, arr);
    if ((*env)->ExceptionCheck(env) || len < 0) return AM_ERR_INVALID;
    if ((size_t)len > AM_BC_MAX_BYTES) return AM_ERR_PAYLOAD_TOO_LARGE;
    if ((size_t)len > app->cfg.bc_max_bytes) return AM_ERR_VERIFY;
    return copy_in_bytes_slice(env, arr, len, false, app->cfg.bc_max_bytes,
                               NULL, 0U, out_buf, out_len);
}
#endif

static bool write_meta_n(JNIEnv *env, jlongArray out_meta, const jlong *vals,
                         jsize expected_len, bool require_full) {
    if (out_meta == NULL) {
        return false;
    }
    jsize len = (*env)->GetArrayLength(env, out_meta);
    if ((*env)->ExceptionCheck(env)) {
        return false;
    }
    if (require_full && len < expected_len) {
        return false;
    }
    jsize count = (len < expected_len) ? len : expected_len;
    if (count <= 0) {
        return false;
    }
    (*env)->SetLongArrayRegion(env, out_meta, 0, count, vals);
    return !(*env)->ExceptionCheck(env);
}

static bool write_meta(JNIEnv *env, jlongArray out_meta, const jlong vals[AM_META_LEN],
                       bool require_full) {
    return write_meta_n(env, out_meta, vals, AM_META_LEN, require_full);
}

static bool write_receipts(JNIEnv *env, jintArray out_receipts, const AmPatchEnvelope *patch) {
    if (patch == NULL) {
        return true;
    }
    uint64_t total_words = (uint64_t)patch->consumed_count * 2ULL
                         + (uint64_t)patch->committed_text_rev_count * 2ULL
                         + (uint64_t)patch->committed_scroll_ack_count * 3ULL;
    if (total_words == 0ULL || out_receipts == NULL) {
        return true;
    }
    if (total_words > (uint64_t)INT32_MAX) {
        return false;
    }
    jsize cap = (*env)->GetArrayLength(env, out_receipts);
    if ((*env)->ExceptionCheck(env) || cap < (jsize)total_words) {
        return false;
    }
    jint stack_buf[128];
    jint *buf = stack_buf;
    if (total_words > 128ULL) {
        buf = (jint *)malloc((size_t)total_words * sizeof(jint));
        if (buf == NULL) {
            return false;
        }
    }
    size_t pos = 0;
    for (uint32_t i = 0; i < patch->consumed_count; ++i) {
        buf[pos++] = (jint)(uint32_t)patch->consumed_async[i].kind;
        buf[pos++] = (jint)patch->consumed_async[i].id;
    }
    for (uint32_t i = 0; i < patch->committed_text_rev_count; ++i) {
        buf[pos++] = (jint)patch->committed_text_revs[i].field_id;
        buf[pos++] = (jint)patch->committed_text_revs[i].rev;
    }
    for (uint32_t i = 0; i < patch->committed_scroll_ack_count; ++i) {
        buf[pos++] = (jint)patch->committed_scroll_acks[i].list_id;
        buf[pos++] = (jint)patch->committed_scroll_acks[i].origin_scroll_gen;
        buf[pos++] = (jint)patch->committed_scroll_acks[i].sample_seq;
    }
    (*env)->SetIntArrayRegion(env, out_receipts, 0, (jsize)total_words, buf);
    bool ok = !(*env)->ExceptionCheck(env);
    if (buf != stack_buf) {
        free(buf);
    }
    return ok;
}

static jbyteArray copy_out_bytes(JNIEnv *env, const uint8_t *src, uint32_t len, size_t max_bytes) {
    if ((size_t)len > max_bytes || len > (uint32_t)INT32_MAX) {
        return NULL;
    }
    if (len > 0U && src == NULL) {
        return NULL;
    }
    jbyteArray out = (*env)->NewByteArray(env, (jsize)len);
    if (out == NULL) return NULL;
    if ((*env)->ExceptionCheck(env)) {
        (*env)->DeleteLocalRef(env, out);
        return NULL;
    }
    if (len > 0U) {
        (*env)->SetByteArrayRegion(env, out, 0, (jsize)len, (const jbyte *)src);
        if ((*env)->ExceptionCheck(env)) {
            (*env)->DeleteLocalRef(env, out);
            return NULL;
        }
    }
    return out;
}

/*
 * Universal staged-response materializer & rollback guard (TOUCH §5.2).
 * If ANY JNI allocation, copy, or envelope-construction failure occurs while
 * returning a staged MEASURE_PENDING or PATCH_PENDING token, unconditionally
 * aborts the staged token in core BEFORE throwing the Java exception so no
 * pending token is ever stranded.
 */
static jbyteArray finish_staged_response(JNIEnv *env, AmApp *app, int rc,
                                         const AmPatchEnvelope *patch,
                                         const AmMeasureEnvelope *measure,
                                         jlongArray out_meta,
                                         jintArray out_receipts) {
    jlong meta[AM_META_LEN];
    for (int i = 0; i < AM_META_LEN; ++i) meta[i] = 0;
    meta[AM_META_STATUS] = (jlong)rc;

    if (rc == AM_STATUS_PATCH_PENDING && patch != NULL) {
        meta[AM_META_TOKEN]            = (jlong)patch->pending_token;
        meta[AM_META_CODE_EPOCH]       = (jlong)patch->code_epoch;
        meta[AM_META_MEASURE_ENV_GEN]  = (jlong)patch->measure_env_gen;
        meta[AM_META_ROUND]            = 0;
        meta[AM_META_VIEW_EPOCH]       = (jlong)am_app_committed_view_epoch(app);
        meta[AM_META_CONSUMED_COUNT]   = (jlong)patch->consumed_count;
        meta[AM_META_TEXT_REV_COUNT]   = (jlong)patch->committed_text_rev_count;
        meta[AM_META_SCROLL_ACK_COUNT] = (jlong)patch->committed_scroll_ack_count;

        if (!write_meta(env, out_meta, meta, true)) {
            (void)am_app_abort(app, patch->pending_token, AM_ABORT_VALIDATION);
            throw_java_exception(env, "java/lang/IllegalArgumentException",
                                 "Invalid outMeta buffer for staged PATCH_PENDING response");
            return NULL;
        }
        if (!write_receipts(env, out_receipts, patch)) {
            (void)am_app_abort(app, patch->pending_token, AM_ABORT_VALIDATION);
            throw_java_exception(env, "java/lang/IllegalArgumentException",
                                 "Invalid outReceipts buffer for staged PATCH_PENDING response");
            return NULL;
        }
        jbyteArray out = copy_out_bytes(env, patch->patch_bytes, patch->patch_len, AM_PATCH_BUF_BYTES);
        if (out == NULL) {
            (void)am_app_abort(app, patch->pending_token, AM_ABORT_VALIDATION);
            throw_java_exception(env, "java/lang/OutOfMemoryError",
                                 "Failed to allocate byte[] for staged PATCH_PENDING response");
            return NULL;
        }
        return out;
    }

    if (rc == AM_STATUS_MEASURE_PENDING && measure != NULL) {
        meta[AM_META_TOKEN]           = (jlong)measure->pending_token;
        meta[AM_META_CODE_EPOCH]      = (jlong)am_app_committed_code_epoch(app);
        meta[AM_META_MEASURE_ENV_GEN] = (jlong)measure->measure_env_gen;
        meta[AM_META_ROUND]           = (jlong)measure->round;
        meta[AM_META_VIEW_EPOCH]      = (jlong)am_app_committed_view_epoch(app);

        if (!write_meta(env, out_meta, meta, true)) {
            (void)am_app_abort(app, measure->pending_token, AM_ABORT_VALIDATION);
            throw_java_exception(env, "java/lang/IllegalArgumentException",
                                 "Invalid outMeta buffer for staged MEASURE_PENDING response");
            return NULL;
        }
        jbyteArray out = copy_out_bytes(env, measure->ammq_bytes, measure->ammq_len, AM_PATCH_BUF_BYTES);
        if (out == NULL) {
            (void)am_app_abort(app, measure->pending_token, AM_ABORT_VALIDATION);
            throw_java_exception(env, "java/lang/OutOfMemoryError",
                                 "Failed to allocate byte[] for staged MEASURE_PENDING response");
            return NULL;
        }
        return out;
    }

    if (!(*env)->ExceptionCheck(env) && out_meta != NULL) {
        (void)write_meta(env, out_meta, meta, false);
    }
    return NULL;
}

/*
 * Zero-allocation variant of finish_staged_response writing into a caller-supplied
 * scratch byte[] when payload fits; falls back to returning a newly allocated byte[]
 * only when payload exceeds out_payload's capacity (still upholding universal rollback).
 */
static jbyteArray finish_staged_response_into(JNIEnv *env, AmApp *app, int rc,
                                              const AmPatchEnvelope *patch,
                                              const AmMeasureEnvelope *measure,
                                              jlongArray out_meta,
                                              jintArray out_receipts,
                                              jbyteArray out_payload) {
    jlong meta[AM_META_EXT_LEN];
    for (int i = 0; i < AM_META_EXT_LEN; ++i) meta[i] = 0;
    meta[AM_META_STATUS] = (jlong)rc;

    const uint8_t *src = NULL;
    uint32_t payload_len = 0U;
    uint64_t pending_token = 0ULL;
    bool is_staged = false;

    if (rc == AM_STATUS_PATCH_PENDING && patch != NULL) {
        is_staged = true;
        pending_token = patch->pending_token;
        src = patch->patch_bytes;
        payload_len = patch->patch_len;

        meta[AM_META_TOKEN]            = (jlong)patch->pending_token;
        meta[AM_META_CODE_EPOCH]       = (jlong)patch->code_epoch;
        meta[AM_META_MEASURE_ENV_GEN]  = (jlong)patch->measure_env_gen;
        meta[AM_META_ROUND]            = 0;
        meta[AM_META_VIEW_EPOCH]       = (jlong)am_app_committed_view_epoch(app);
        meta[AM_META_CONSUMED_COUNT]   = (jlong)patch->consumed_count;
        meta[AM_META_TEXT_REV_COUNT]   = (jlong)patch->committed_text_rev_count;
        meta[AM_META_SCROLL_ACK_COUNT] = (jlong)patch->committed_scroll_ack_count;
        meta[AM_META_PAYLOAD_LEN]      = (jlong)payload_len;
    } else if (rc == AM_STATUS_MEASURE_PENDING && measure != NULL) {
        is_staged = true;
        pending_token = measure->pending_token;
        src = measure->ammq_bytes;
        payload_len = measure->ammq_len;

        meta[AM_META_TOKEN]           = (jlong)measure->pending_token;
        meta[AM_META_CODE_EPOCH]      = (jlong)am_app_committed_code_epoch(app);
        meta[AM_META_MEASURE_ENV_GEN] = (jlong)measure->measure_env_gen;
        meta[AM_META_ROUND]           = (jlong)measure->round;
        meta[AM_META_VIEW_EPOCH]      = (jlong)am_app_committed_view_epoch(app);
        meta[AM_META_PAYLOAD_LEN]     = (jlong)payload_len;
    }

    if (!is_staged) {
        if (!(*env)->ExceptionCheck(env) && out_meta != NULL) {
            (void)write_meta_n(env, out_meta, meta, AM_META_EXT_LEN, false);
        }
        return NULL;
    }

    if (!write_meta_n(env, out_meta, meta, AM_META_EXT_LEN, true)) {
        (void)am_app_abort(app, pending_token, AM_ABORT_VALIDATION);
        throw_java_exception(env, "java/lang/IllegalArgumentException",
                             "Invalid outMeta buffer for staged response");
        return NULL;
    }
    if (rc == AM_STATUS_PATCH_PENDING && !write_receipts(env, out_receipts, patch)) {
        (void)am_app_abort(app, pending_token, AM_ABORT_VALIDATION);
        throw_java_exception(env, "java/lang/IllegalArgumentException",
                             "Invalid outReceipts buffer for staged PATCH_PENDING response");
        return NULL;
    }
    if ((size_t)payload_len > AM_PATCH_BUF_BYTES || payload_len > (uint32_t)INT32_MAX ||
        (payload_len > 0U && src == NULL)) {
        (void)am_app_abort(app, pending_token, AM_ABORT_VALIDATION);
        throw_java_exception(env, "java/lang/OutOfMemoryError",
                             "Staged response payload exceeds cap");
        return NULL;
    }

    if (out_payload != NULL) {
        jsize cap = (*env)->GetArrayLength(env, out_payload);
        if ((*env)->ExceptionCheck(env)) {
            (void)am_app_abort(app, pending_token, AM_ABORT_VALIDATION);
            return NULL;
        }
        if (cap >= (jsize)payload_len) {
            if (payload_len > 0U) {
                (*env)->SetByteArrayRegion(env, out_payload, 0, (jsize)payload_len,
                                           (const jbyte *)src);
                if ((*env)->ExceptionCheck(env)) {
                    (void)am_app_abort(app, pending_token, AM_ABORT_VALIDATION);
                    return NULL;
                }
            }
            return NULL; /* Payload written directly into caller's scratch byte[]. */
        }
    }

    jbyteArray out = copy_out_bytes(env, src, payload_len, AM_PATCH_BUF_BYTES);
    if (out == NULL) {
        (void)am_app_abort(app, pending_token, AM_ABORT_VALIDATION);
        throw_java_exception(env, "java/lang/OutOfMemoryError",
                             "Failed to allocate byte[] for staged response");
        return NULL;
    }
    return out;
}

/* ========================================================================= */
/* JNI Exports: com.alien.touch.AlienJniBridge (All 12 §5.2 Methods)        */
/* ========================================================================= */

/* Install a freshly created AmApp into the handle table under the slot mutex.
 * Returns the opaque handle, or 0 when app is NULL or no slot is free (in the
 * latter case app is destroyed before returning). */
static jlong jni_install_app(AmApp *app) {
    if (app == NULL) {
        return 0;
    }
    uint64_t tid = jni_claim_owner();
    if (tid == 0U) {
        am_app_destroy(app);
        return 0;
    }
    jlong handle = 0;

    am_mutex_lock(&g_slots_mu);
    for (uint32_t i = 0; i < AM_JNI_MAX_SLOTS; ++i) {
        if (!g_slots[i].in_use && g_slots[i].gen < AM_JNI_MAX_GEN) {
            uint32_t next_gen = g_slots[i].gen + 1U;
            g_slots[i].in_use = true;
            g_slots[i].busy = false;
            g_slots[i].apply_in_progress = false;
            g_slots[i].deferred_destroy = false;
            g_slots[i].gen = next_gen;
            g_slots[i].owner_tid = tid;
            g_slots[i].app = app;
#ifdef AM_JNI_HAS_DEV_TAPE
            g_slots[i].dev_tape = NULL;
            g_slots[i].tape_recording = false;
#endif
            handle = encode_handle(next_gen, i);
            break;
        }
    }
    am_mutex_unlock(&g_slots_mu);

    if (handle == 0) {
        am_app_destroy(app);
    }
    return handle;
}

/* feat-compact-slab: translate a Java tier enum (0 = MAX, 1 = COMPACT,
 * 2 = FEED) to the corresponding preset. Any other value falls back to
 * MAX for forward-compatibility with future tiers. */
static const AmSlabConfig *jni_tier_to_cfg(jint tier) {
    switch (tier) {
        case 1:
            return &AM_SLAB_COMPACT;
        case 2:
            return &AM_SLAB_FEED;
        case 3:
            return &AM_SLAB_WIDGET;
        default:
            return &AM_SLAB_MAX;
    }
}

/* 1. nativeCreate */
JNIEXPORT jlong JNICALL
Java_com_alien_touch_AlienJniBridge_nativeCreate(JNIEnv *env, jclass cls, jint hostPolicyMask) {
    (void)env;
    (void)cls;
    return jni_install_app(am_app_create((uint32_t)hostPolicyMask));
}

/* 1b. nativeCreateWithTier (feat-compact-slab). Backward-compatible extension:
 * tier 0 (or any unknown value) behaves identically to nativeCreate. Tiers
 * 1 (COMPACT), 2 (FEED), and 3 (WIDGET) allocate the smaller slabs. */
JNIEXPORT jlong JNICALL
Java_com_alien_touch_AlienJniBridge_nativeCreateWithTier(JNIEnv *env, jclass cls,
                                                          jint hostPolicyMask, jint tier) {
    (void)env;
    (void)cls;
    return jni_install_app(am_app_create_with_config((uint32_t)hostPolicyMask,
                                                     jni_tier_to_cfg(tier)));
}

/* 1c. nativeCreateWithTierProfile (Wave 3 & AM_PROFILE_UI_V1).
 * Unknown profile or tier fails closed with handle 0; Wave 3 also rejects
 * unknown capability policy bits outside am_profile_cap_mask(AM_PROFILE_WAVE3_V1). */
JNIEXPORT jlong JNICALL
Java_com_alien_touch_AlienJniBridge_nativeCreateWithTierProfile(JNIEnv *env, jclass cls,
                                                                 jint hostPolicyMask,
                                                                 jint tier, jint profile) {
    (void)env;
    (void)cls;
    if (tier < 0 || tier > 3) {
        return 0;
    }
    if (profile < 0 || !am_profile_valid((uint32_t)profile)) {
        return 0;
    }
    uint32_t uprof = (uint32_t)profile;
    uint32_t umask = (uint32_t)hostPolicyMask;
    if (uprof == AM_PROFILE_WAVE3_V1 && (umask & ~am_profile_cap_mask(uprof)) != 0U) {
        return 0;
    }
    return jni_install_app(am_app_create_with_config_profile(
        uprof, umask, jni_tier_to_cfg(tier)));
}

/* 2. nativeLoadBytecode (excluded under -DALIEN_TOUCH_AOT_ONLY). */
#ifdef AM_JNI_ALLOW_BYTECODE_LOAD
JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeLoadBytecode(JNIEnv *env, jclass cls,
                                                        jlong handle, jbyteArray ambc) {
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) {
        return (jint)rc;
    }

    uint8_t *buf = NULL;
    size_t len = 0U;
    rc = copy_in_bytecode(env, app, ambc, &buf, &len);
    if (rc == AM_OK) {
        rc = am_app_load_bytecode(app, buf, len);
    }
    free(buf);
    slot_release(idx);
    return (jint)rc;
}
#endif /* AM_JNI_ALLOW_BYTECODE_LOAD */

/* 3. nativeRegisterAot (excluded under -DALIEN_TOUCH_WAVE3_SHELL / -DALIEN_TOUCH_AOT_ONLY). */
#ifdef AM_JNI_ALLOW_MUTABLE_AOT_REGISTRY
JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeRegisterAot(JNIEnv *env, jclass cls,
                                                       jlong handle, jstring moduleName) {
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) {
        return (jint)rc;
    }

    char name_buf[AM_JNI_AOT_NAME_MAX];
    name_buf[0] = '\0';
    if (moduleName != NULL) {
        jsize char_len = (*env)->GetStringLength(env, moduleName);
        /* Bound UTF-16 length before asking JNI to scan/count modified UTF-8. */
        if ((*env)->ExceptionCheck(env) || char_len < 0 || (size_t)char_len >= sizeof(name_buf)) {
            slot_release(idx);
            return (jint)AM_ERR_INVALID;
        }
        jsize utf_len = (*env)->GetStringUTFLength(env, moduleName);
        if ((*env)->ExceptionCheck(env) || utf_len < 0 || (size_t)utf_len >= sizeof(name_buf)) {
            slot_release(idx);
            return (jint)AM_ERR_INVALID;
        }
        if (char_len > 0) {
            (*env)->GetStringUTFRegion(env, moduleName, 0, char_len, name_buf);
            if ((*env)->ExceptionCheck(env)) {
                slot_release(idx);
                return (jint)AM_ERR_INVALID;
            }
        }
        name_buf[utf_len] = '\0';
    }

    const AmAotVTable *vt = lookup_aot_vtable(name_buf);
    if (vt == NULL) {
        slot_release(idx);
        return (jint)AM_ERR_INVALID;
    }
    rc = am_app_register_aot(app, vt);
    slot_release(idx);
    return (jint)rc;
}
#endif /* AM_JNI_ALLOW_MUTABLE_AOT_REGISTRY */

/* 3b. nativeBindEmbeddedAot -- fixed-linked embedded AOT admission (no caller-selected name). */
JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeBindEmbeddedAot(JNIEnv *env, jclass cls,
                                                           jlong handle) {
    (void)env;
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) {
        return (jint)rc;
    }
#ifdef AM_JNI_HAS_EMBED_AOT
    rc = am_app_register_aot(app, &AM_ANDROID_EMBEDDED_AOT_SYMBOL);
#else
    rc = AM_ERR_UNAVAILABLE;
#endif
    slot_release(idx);
    return (jint)rc;
}

/* 4. nativeHotReload -- legacy-only; omitted in -DALIEN_TOUCH_RELEASE and -DALIEN_TOUCH_AOT_ONLY builds! */
#if !defined(ALIEN_TOUCH_RELEASE) && defined(AM_JNI_ALLOW_BYTECODE_LOAD)
JNIEXPORT jbyteArray JNICALL
Java_com_alien_touch_AlienJniBridge_nativeHotReload(JNIEnv *env, jclass cls,
                                                     jlong handle, jbyteArray ambc,
                                                     jbyteArray optViewportAmev,
                                                     jlongArray outMeta,
                                                     jintArray outReceipts) {
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) {
        return finish_staged_response(env, NULL, rc, NULL, NULL, outMeta, outReceipts);
    }

    /* Wave 3 dev-reload boundary (TOUCH-WAVE3 §A.2): legacy reload rejects Wave 3 instances. */
    if (am_app_profile(app) == AM_PROFILE_WAVE3_V1) {
        jbyteArray res = finish_staged_response(
            env, app, AM_ERR_INVALID, NULL, NULL, outMeta, outReceipts);
        slot_release(idx);
        return res;
    }

    uint8_t *bc_buf = NULL;
    size_t bc_len = 0U;
    uint8_t vp_stack[AM_JNI_STACK_COPY_BYTES];
    uint8_t *vp_buf = NULL;
    size_t vp_len = 0U;
    AmPatchEnvelope patch;
    AmMeasureEnvelope measure;
    rc = copy_in_bytecode(env, app, ambc, &bc_buf, &bc_len);
    if (rc == AM_OK && optViewportAmev != NULL) {
        rc = copy_in_bytes_slice(env, optViewportAmev, 0, true, AM_EVENT_BUF_MAX_BYTES,
                                 vp_stack, sizeof(vp_stack), &vp_buf, &vp_len);
    }
    if (rc == AM_OK) {
        rc = am_app_hot_reload(app, bc_buf, bc_len, vp_buf, vp_len, &patch, &measure);
    }
    free_copied_bytes(vp_buf, vp_stack);
    free(bc_buf);

    jbyteArray result = finish_staged_response(env, app, rc, &patch, &measure, outMeta, outReceipts);
    slot_release(idx);
    return result;
}

/* 4b. nativeHotReloadDiff (dev only: differential shadow-tree hot reload) */
JNIEXPORT jbyteArray JNICALL
Java_com_alien_touch_AlienJniBridge_nativeHotReloadDiff(JNIEnv *env, jclass cls,
                                                         jlong handle, jbyteArray ambc,
                                                         jbyteArray optViewportAmev,
                                                         jlongArray outMeta, jintArray outReceipts) {
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) {
        return finish_staged_response(env, NULL, rc, NULL, NULL, outMeta, outReceipts);
    }
    uint8_t *bc_buf = NULL;
    size_t bc_len = 0U;
    uint8_t vp_stack[AM_JNI_STACK_COPY_BYTES];
    uint8_t *vp_buf = NULL;
    size_t vp_len = 0U;
    AmPatchEnvelope patch;
    AmMeasureEnvelope measure;
    rc = copy_in_bytecode(env, app, ambc, &bc_buf, &bc_len);
    if (rc == AM_OK && optViewportAmev != NULL) {
        rc = copy_in_bytes_slice(env, optViewportAmev, 0, true, AM_EVENT_BUF_MAX_BYTES,
                                 vp_stack, sizeof(vp_stack), &vp_buf, &vp_len);
    }
    if (rc == AM_OK) {
        rc = am_app_hot_reload_diff(app, bc_buf, bc_len, vp_buf, vp_len, &patch, &measure);
    }
    free_copied_bytes(vp_buf, vp_stack);
    free(bc_buf);

    jbyteArray result = finish_staged_response(env, app, rc, &patch, &measure, outMeta, outReceipts);
    slot_release(idx);
    return result;
}

/* 4c. nativeHotReloadLive (dev only: flagged diff + structural State auto-migration) */
JNIEXPORT jbyteArray JNICALL
Java_com_alien_touch_AlienJniBridge_nativeHotReloadLive(JNIEnv *env, jclass cls,
                                                        jlong handle, jbyteArray ambc,
                                                        jbyteArray optViewportAmev, jint flags,
                                                        jlongArray outMeta, jintArray outReceipts) {
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) {
        return finish_staged_response(env, NULL, rc, NULL, NULL, outMeta, outReceipts);
    }
    uint8_t *bc_buf = NULL;
    size_t bc_len = 0U;
    uint8_t vp_stack[256];
    uint8_t *vp_buf = NULL;
    size_t vp_len = 0U;
    AmPatchEnvelope patch;
    AmMeasureEnvelope measure;
    AmLiveReloadReport rep;
    am_memset(&rep, 0, sizeof(rep));
    rc = copy_in_bytecode(env, app, ambc, &bc_buf, &bc_len);
    if (rc == AM_OK && optViewportAmev != NULL) {
        rc = copy_in_bytes_slice(env, optViewportAmev, 0, true, AM_EVENT_BUF_MAX_BYTES,
                                 vp_stack, sizeof(vp_stack), &vp_buf, &vp_len);
    }
    if (rc == AM_OK) {
        rc = am_app_hot_reload_live(app, bc_buf, bc_len, vp_buf, vp_len,
                                    (uint32_t)flags, &patch, &measure, &rep);
    }
    free_copied_bytes(vp_buf, vp_stack);
    free(bc_buf);

    jbyteArray result = finish_staged_response(env, app, rc, &patch, &measure, outMeta, outReceipts);
    slot_release(idx);
    return result;
}

/* 4d. nativeApplyDeltaAmdp (dev only: apply AMDP v1 delta bytecode patch to base AMBC) */
JNIEXPORT jbyteArray JNICALL
Java_com_alien_touch_AlienJniBridge_nativeApplyDeltaAmdp(JNIEnv *env, jclass cls,
                                                         jbyteArray baseAmbc, jbyteArray amdp) {
    (void)cls;
    if (baseAmbc == NULL || amdp == NULL) return NULL;
    jsize blen = (*env)->GetArrayLength(env, baseAmbc);
    jsize dlen = (*env)->GetArrayLength(env, amdp);
    if (blen <= 0 || dlen <= 0 || (uint64_t)blen > AM_BC_MAX_BYTES ||
        (uint64_t)dlen > AM_BC_MAX_BYTES) return NULL;
    size_t cap = (size_t)blen + (size_t)dlen * 2U + 4096U;
    if (cap > AM_BC_MAX_BYTES) cap = AM_BC_MAX_BYTES;
    uint8_t *b = (uint8_t *)malloc((size_t)blen);
    uint8_t *d = (uint8_t *)malloc((size_t)dlen);
    uint8_t *out = (uint8_t *)malloc(cap);
    if (b == NULL || d == NULL || out == NULL) {
        free(b); free(d); free(out);
        return NULL;
    }
    (*env)->GetByteArrayRegion(env, baseAmbc, 0, blen, (jbyte *)b);
    if ((*env)->ExceptionCheck(env)) {
        free(b); free(d); free(out);
        return NULL;
    }
    (*env)->GetByteArrayRegion(env, amdp, 0, dlen, (jbyte *)d);
    if ((*env)->ExceptionCheck(env)) {
        free(b); free(d); free(out);
        return NULL;
    }
    size_t out_len = 0U;
    int rc = am_bc_apply_delta(b, (size_t)blen, d, (size_t)dlen, out, cap, &out_len);
    free(b); free(d);
    jbyteArray ret = NULL;
    if (rc == AM_OK && out_len <= cap && out_len <= (size_t)AM_BC_MAX_BYTES) {
        ret = (*env)->NewByteArray(env, (jsize)out_len);
        if (ret != NULL) {
            (*env)->SetByteArrayRegion(env, ret, 0, (jsize)out_len, (const jbyte *)out);
        }
    }
    free(out);
    return ret;
}

/* 4e. nativeTapeStart (dev only): checkpoint committed State, start recording. */
JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeTapeStart(JNIEnv *env, jclass cls, jlong handle) {
    (void)env;
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;
    AmJniSlot *s = &g_slots[idx];
    s->tape_recording = false;
    if (s->dev_tape == NULL) {
        s->dev_tape = (AmJniDevTape *)malloc(sizeof(AmJniDevTape));
        if (s->dev_tape == NULL) rc = AM_ERR_OOM;
    }
    if (rc == AM_OK) {
        am_memset(s->dev_tape, 0, sizeof(*s->dev_tape));
        am_dev_tape_init(&s->dev_tape->tape);
        rc = am_dev_tape_checkpoint(&s->dev_tape->tape, app);
        if (rc != AM_OK) am_dev_tape_init(&s->dev_tape->tape);
        s->tape_recording = (rc == AM_OK);
    }
    slot_release(idx);
    return (jint)rc;
}

/* 4f. nativeTapeStop (dev only): stop recording, keep the tape for replay. */
JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeTapeStop(JNIEnv *env, jclass cls, jlong handle) {
    (void)env;
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;
    AmJniSlot *s = &g_slots[idx];
    s->tape_recording = false;
    if (s->dev_tape != NULL) s->dev_tape->pending_len = 0U;
    slot_release(idx);
    return (jint)AM_OK;
}

/* 4g. nativeTapeCount (dev only): recorded turns, or a negative status. */
JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeTapeCount(JNIEnv *env, jclass cls, jlong handle) {
    (void)env;
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;
    const AmJniDevTape *t = g_slots[idx].dev_tape;
    jint n = t != NULL ? (jint)t->tape.turn_count : 0;
    slot_release(idx);
    return n;
}

/* 4h. nativeTapeReplayReload (dev only): replay checkpoint + recorded turns through
 * the new AMBC's update() and stage the final patch like nativeHotReloadLive. */
JNIEXPORT jbyteArray JNICALL
Java_com_alien_touch_AlienJniBridge_nativeTapeReplayReload(JNIEnv *env, jclass cls,
                                                           jlong handle, jbyteArray ambc, jint flags,
                                                           jlongArray outMeta, jintArray outReceipts) {
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) {
        return finish_staged_response(env, NULL, rc, NULL, NULL, outMeta, outReceipts);
    }
    AmJniDevTape *t = g_slots[idx].dev_tape;
    uint8_t *bc_buf = NULL;
    size_t bc_len = 0U;
    AmPatchEnvelope patch;
    AmMeasureEnvelope measure;
    AmTapeReplayReport rep;
    am_memset(&patch, 0, sizeof(patch));
    am_memset(&measure, 0, sizeof(measure));
    rc = (t != NULL && t->tape.has_ckpt) ? copy_in_bytecode(env, app, ambc, &bc_buf, &bc_len)
                                          : AM_ERR_INVALID;
    if (rc == AM_OK) {
        t->pending_len = 0U;
        rc = am_dev_tape_replay_reload(app, &t->tape, bc_buf, bc_len, (uint32_t)flags,
                                       &patch, &measure, &rep);
    }
    free(bc_buf);

    jbyteArray result = finish_staged_response(env, app, rc, &patch, &measure, outMeta, outReceipts);
    slot_release(idx);
    return result;
}
#endif /* !ALIEN_TOUCH_RELEASE && AM_JNI_ALLOW_BYTECODE_LOAD */

/* 5. nativeStep */
JNIEXPORT jbyteArray JNICALL
Java_com_alien_touch_AlienJniBridge_nativeStep(JNIEnv *env, jclass cls,
                                                jlong handle, jbyteArray amev,
                                                jlongArray outMeta, jintArray outReceipts) {
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) {
        return finish_staged_response(env, NULL, rc, NULL, NULL, outMeta, outReceipts);
    }

    uint8_t stack_buf[AM_JNI_STACK_COPY_BYTES];
    uint8_t *buf = NULL;
    size_t len = 0U;
    AmPatchEnvelope patch;
    AmMeasureEnvelope measure;
    rc = copy_in_bytes_slice(env, amev, 0, true, AM_EVENT_BUF_MAX_BYTES,
                             stack_buf, sizeof(stack_buf), &buf, &len);
    if (rc == AM_OK) {
        rc = am_app_step(app, buf, len, &patch, &measure);
#ifdef AM_JNI_HAS_DEV_TAPE
        jni_tape_stage(idx, buf, len, rc, &patch, &measure);
#endif
    }
    free_copied_bytes(buf, stack_buf);

    jbyteArray result = finish_staged_response(env, app, rc, &patch, &measure, outMeta, outReceipts);
    slot_release(idx);
    return result;
}

/* 5b. nativeStepInto -- zero-malloc, scratch-buffer hot path for AlienTouchHost. */
JNIEXPORT jbyteArray JNICALL
Java_com_alien_touch_AlienJniBridge_nativeStepInto(JNIEnv *env, jclass cls,
                                                    jlong handle, jbyteArray amev, jint amevLen,
                                                    jlongArray outMeta, jintArray outReceipts,
                                                    jbyteArray outPayload) {
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) {
        return finish_staged_response_into(env, NULL, rc, NULL, NULL, outMeta, outReceipts, outPayload);
    }

    uint8_t stack_buf[AM_JNI_STACK_COPY_BYTES];
    uint8_t *buf = NULL;
    size_t len = 0U;
    AmPatchEnvelope patch;
    AmMeasureEnvelope measure;
    rc = copy_in_bytes_slice(env, amev, (jsize)amevLen, false, AM_EVENT_BUF_MAX_BYTES,
                             stack_buf, sizeof(stack_buf), &buf, &len);
    if (rc == AM_OK) {
        rc = am_app_step(app, buf, len, &patch, &measure);
#ifdef AM_JNI_HAS_DEV_TAPE
        jni_tape_stage(idx, buf, len, rc, &patch, &measure);
#endif
    }
    free_copied_bytes(buf, stack_buf);

    jbyteArray result = finish_staged_response_into(
        env, app, rc, &patch, &measure, outMeta, outReceipts, outPayload);
    slot_release(idx);
    return result;
}

/* 6. nativeProvideMeasures */
JNIEXPORT jbyteArray JNICALL
Java_com_alien_touch_AlienJniBridge_nativeProvideMeasures(JNIEnv *env, jclass cls,
                                                           jlong handle, jlong token,
                                                           jbyteArray ammr, jlongArray outMeta,
                                                           jintArray outReceipts) {
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) {
        return finish_staged_response(env, NULL, rc, NULL, NULL, outMeta, outReceipts);
    }

    uint8_t stack_buf[AM_JNI_AMMR_MAX_BYTES];
    uint8_t *buf = NULL;
    size_t len = 0U;
    AmPatchEnvelope patch;
    AmMeasureEnvelope measure;
    rc = copy_in_bytes_slice(env, ammr, 0, true, sizeof(stack_buf),
                             stack_buf, sizeof(stack_buf), &buf, &len);
    if (rc == AM_OK) {
        rc = am_app_provide_measures(app, (uint64_t)token, buf, len, &patch, &measure);
    }
    free_copied_bytes(buf, stack_buf);

    jbyteArray result = finish_staged_response(env, app, rc, &patch, &measure, outMeta, outReceipts);
    slot_release(idx);
    return result;
}

/* 6b. nativeProvideMeasuresInto -- zero-malloc, scratch-buffer hot path for AMMR replies. */
JNIEXPORT jbyteArray JNICALL
Java_com_alien_touch_AlienJniBridge_nativeProvideMeasuresInto(JNIEnv *env, jclass cls,
                                                               jlong handle, jlong token,
                                                               jbyteArray ammr, jint ammrLen,
                                                               jlongArray outMeta,
                                                               jintArray outReceipts,
                                                               jbyteArray outPayload) {
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) {
        return finish_staged_response_into(env, NULL, rc, NULL, NULL, outMeta, outReceipts, outPayload);
    }

    uint8_t stack_buf[AM_JNI_AMMR_MAX_BYTES];
    uint8_t *buf = NULL;
    size_t len = 0U;
    AmPatchEnvelope patch;
    AmMeasureEnvelope measure;
    rc = copy_in_bytes_slice(env, ammr, (jsize)ammrLen, false, sizeof(stack_buf),
                             stack_buf, sizeof(stack_buf), &buf, &len);
    if (rc == AM_OK) {
        rc = am_app_provide_measures(app, (uint64_t)token, buf, len, &patch, &measure);
    }
    free_copied_bytes(buf, stack_buf);

    jbyteArray result = finish_staged_response_into(
        env, app, rc, &patch, &measure, outMeta, outReceipts, outPayload);
    slot_release(idx);
    return result;
}

/* 7. nativeEmitRecoveryReset */
JNIEXPORT jbyteArray JNICALL
Java_com_alien_touch_AlienJniBridge_nativeEmitRecoveryReset(JNIEnv *env, jclass cls,
                                                             jlong handle, jlongArray outMeta,
                                                             jintArray outReceipts) {
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) {
        return finish_staged_response(env, NULL, rc, NULL, NULL, outMeta, outReceipts);
    }

    AmPatchEnvelope patch;
    rc = am_app_emit_recovery_reset(app, &patch);
    jbyteArray result = finish_staged_response(env, app, rc, &patch, NULL, outMeta, outReceipts);
    slot_release(idx);
    return result;
}

/* 8. nativeCommit -- returns jint ONLY (zero JNI allocation, zero failure ambiguity). */
JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeCommit(JNIEnv *env, jclass cls,
                                                  jlong handle, jlong token) {
    (void)env;
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) {
        return (jint)rc;
    }
    rc = am_app_commit(app, (uint64_t)token);
#ifdef AM_JNI_HAS_DEV_TAPE
    if (rc == AM_OK) jni_tape_commit(idx, (uint64_t)token);
#endif
    slot_release(idx);
    return (jint)rc;
}

/* 9. nativeReadEffects -- retryable copy of committed frame's AMEF bytes. */
JNIEXPORT jbyteArray JNICALL
Java_com_alien_touch_AlienJniBridge_nativeReadEffects(JNIEnv *env, jclass cls, jlong handle) {
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) {
        return NULL;
    }
    const uint8_t *buf = NULL;
    uint32_t len = 0U;
    rc = am_app_read_effects(app, &buf, &len);
    jbyteArray out = NULL;
    if (rc == AM_OK) {
        out = copy_out_bytes(env, buf, len, AM_EFFECT_BUF_BYTES);
    }
    slot_release(idx);
    return out;
}

/* 10. nativeAckEffects -- acknowledges committed effects, unblocking next step. */
JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeAckEffects(JNIEnv *env, jclass cls, jlong handle) {
    (void)env;
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) {
        return (jint)rc;
    }
    rc = am_app_ack_effects(app);
    slot_release(idx);
    return (jint)rc;
}

/* 11. nativeAbort */
JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeAbort(JNIEnv *env, jclass cls,
                                                 jlong handle, jlong token, jint reason) {
    (void)env;
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) {
        return (jint)rc;
    }
    AmAbortReason r = (reason == (jint)AM_ABORT_HOST_RESET)
        ? AM_ABORT_HOST_RESET
        : AM_ABORT_VALIDATION;
    rc = am_app_abort(app, (uint64_t)token, r);
    slot_release(idx);
    return (jint)rc;
}

/* 12. nativeDestroy -- honors apply_in_progress / busy deferred-destroy guard. */
JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeDestroy(JNIEnv *env, jclass cls, jlong handle) {
    (void)env;
    (void)cls;
    uint32_t gen = 0U, idx = 0U;
    if (!decode_handle(handle, &gen, &idx)) {
        return (jint)AM_ERR_INVALID;
    }
    uint64_t tid = am_jni_current_tid();
    int rc = AM_OK;
    AmApp *to_destroy = NULL;

    am_mutex_lock(&g_slots_mu);
    AmJniSlot *s = &g_slots[idx];
    if (!s->in_use || s->gen != gen || s->app == NULL) {
        rc = AM_ERR_INVALID;
    } else if (s->owner_tid != tid) {
        rc = AM_ERR_WRONG_THREAD;
    } else if (s->busy || s->apply_in_progress) {
        s->deferred_destroy = true;
    } else {
        to_destroy = slot_detach(s);
    }
    am_mutex_unlock(&g_slots_mu);

    if (to_destroy != NULL) {
        am_app_destroy(to_destroy);
    }
    return (jint)rc;
}

/* ========================================================================= */
/* Auxiliary Guard & Epoch Queries                                           */
/* ========================================================================= */

JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeSetApplyInProgress(JNIEnv *env, jclass cls,
                                                              jlong handle, jboolean inProgress) {
    (void)env;
    (void)cls;
    uint32_t gen = 0U, idx = 0U;
    if (!decode_handle(handle, &gen, &idx)) {
        return (jint)AM_ERR_INVALID;
    }
    uint64_t tid = am_jni_current_tid();
    int rc = AM_OK;
    AmApp *to_destroy = NULL;

    am_mutex_lock(&g_slots_mu);
    AmJniSlot *s = &g_slots[idx];
    if (!s->in_use || s->gen != gen || s->app == NULL) {
        rc = AM_ERR_INVALID;
    } else if (s->owner_tid != tid) {
        rc = AM_ERR_WRONG_THREAD;
    } else {
        s->apply_in_progress = (inProgress == JNI_TRUE);
        if (!s->apply_in_progress && !s->busy && s->deferred_destroy) {
            to_destroy = slot_detach(s);
        }
    }
    am_mutex_unlock(&g_slots_mu);

    if (to_destroy != NULL) {
        am_app_destroy(to_destroy);
    }
    return (jint)rc;
}

/* 8b. nativeFinishApplyAndCommit -- atomically clears apply_in_progress, honors deferred_destroy,
 * commits the staged token, and returns 1 if non-empty AMEF effects are pending, 0 if none,
 * or < 0 on error (zero JNI allocation). */
JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeFinishApplyAndCommit(JNIEnv *env, jclass cls,
                                                                jlong handle, jlong token) {
    (void)env;
    (void)cls;
    uint32_t gen = 0U, idx = 0U;
    if (!decode_handle(handle, &gen, &idx)) {
        return (jint)AM_ERR_INVALID;
    }
    uint64_t tid = am_jni_current_tid();
    int rc = AM_OK;
    AmApp *app = NULL;
    AmApp *to_destroy = NULL;

    am_mutex_lock(&g_slots_mu);
    AmJniSlot *s = &g_slots[idx];
    if (!s->in_use || s->gen != gen || s->app == NULL) {
        rc = AM_ERR_INVALID;
    } else if (s->owner_tid != tid) {
        rc = AM_ERR_WRONG_THREAD;
    } else if (s->busy) {
        rc = AM_ERR_BUSY;
    } else {
        s->apply_in_progress = false;
        if (s->deferred_destroy) {
            to_destroy = slot_detach(s);
        } else {
            s->busy = true;
            app = s->app;
        }
    }
    am_mutex_unlock(&g_slots_mu);

    if (to_destroy != NULL) {
        am_app_destroy(to_destroy);
        return (jint)AM_OK;
    }
    if (rc != AM_OK) {
        return (jint)rc;
    }

    rc = am_app_commit(app, (uint64_t)token);
#ifdef AM_JNI_HAS_DEV_TAPE
    if (rc == AM_OK) jni_tape_commit(idx, (uint64_t)token);
#endif
    if (rc == AM_OK) {
        const uint8_t *ebuf = NULL;
        uint32_t elen = 0U;
        if (am_app_read_effects(app, &ebuf, &elen) == AM_OK && elen > 0U) {
            rc = 1;
        }
    }
    slot_release(idx);
    return (jint)rc;
}

JNIEXPORT jlong JNICALL
Java_com_alien_touch_AlienJniBridge_nativeCommittedViewEpoch(JNIEnv *env, jclass cls, jlong handle) {
    (void)env;
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) {
        return -1;
    }
    uint32_t epoch = am_app_committed_view_epoch(app);
    slot_release(idx);
    return (jlong)epoch;
}

JNIEXPORT jlong JNICALL
Java_com_alien_touch_AlienJniBridge_nativeCommittedFrameSeq(JNIEnv *env, jclass cls, jlong handle) {
    (void)env;
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) {
        return -1;
    }
    uint32_t seq = am_app_committed_frame_seq(app);
    slot_release(idx);
    return (jlong)seq;
}

JNIEXPORT jlong JNICALL
Java_com_alien_touch_AlienJniBridge_nativeCommittedCodeEpoch(JNIEnv *env, jclass cls, jlong handle) {
    (void)env;
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) {
        return -1;
    }
    uint32_t epoch = am_app_committed_code_epoch(app);
    slot_release(idx);
    return (jlong)epoch;
}

JNIEXPORT jboolean JNICALL
Java_com_alien_touch_AlienJniBridge_nativeIsReleaseBuild(JNIEnv *env, jclass cls) {
    (void)env;
    (void)cls;
#ifdef ALIEN_TOUCH_RELEASE
    return JNI_TRUE;
#else
    return JNI_FALSE;
#endif
}

JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeCommittedProfile(JNIEnv *env, jclass cls, jlong handle) {
    (void)env;
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) {
        return -1;
    }
    uint32_t prof = am_app_profile(app);
    slot_release(idx);
    return (jint)prof;
}

JNIEXPORT jboolean JNICALL
Java_com_alien_touch_AlienJniBridge_nativeHasEmbeddedAot(JNIEnv *env, jclass cls) {
    (void)env;
    (void)cls;
#ifdef AM_JNI_HAS_EMBED_AOT
    return JNI_TRUE;
#else
    return JNI_FALSE;
#endif
}

/* Wave 12A: 120 Hz interruptible physics (am_anim) + consumer primitives (am_primitives). */
static AmAnimEngine *jni_ensure_anim(uint32_t idx) {
    if (g_slots[idx].anim == NULL) {
        AmAnimEngine *eng = (AmAnimEngine *)malloc(sizeof(AmAnimEngine));
        if (eng == NULL) return NULL;
        am_memset(eng, 0, sizeof(AmAnimEngine));
        am_anim_init(eng);
        g_slots[idx].anim = eng;
    }
    return g_slots[idx].anim;
}

static jlong jni_pack_anim_handle(AmAnimHandle h) {
    if (!am_anim_handle_valid(h)) return (jlong)-1;
    return (jlong)(((uint64_t)h.generation << 16U) | (uint64_t)h.slot);
}

static AmAnimHandle jni_unpack_anim_handle(jlong packed) {
    if (packed < 0 || ((uint64_t)packed >> 32U) != 0ULL) return AM_ANIM_INVALID_HANDLE;
    uint64_t u = (uint64_t)packed;
    AmAnimHandle h;
    h.slot = (uint16_t)(u & 0xFFFFU);
    h.generation = (uint16_t)((u >> 16U) & 0xFFFFU);
    return h;
}

JNIEXPORT jlong JNICALL
Java_com_alien_touch_AlienJniBridge_nativeAnimStartSpring(JNIEnv *env, jclass cls,
                                                          jlong handle, jint nodeId,
                                                          jint propKind, jint valueFormat,
                                                          jdouble pos, jdouble vel, jdouble target,
                                                          jdouble stiffness, jdouble damping) {
    (void)env;
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    if (slot_acquire(handle, &app, &idx) != AM_OK) return (jlong)-1;
    AmAnimEngine *eng = jni_ensure_anim(idx);
    jlong out = (jlong)-1;
    if (eng != NULL && nodeId >= 0 && propKind >= 0 && propKind <= 255 &&
        (valueFormat == AM_ANIM_FMT_Q4 || valueFormat == AM_ANIM_FMT_Q8)) {
        AmSpringConfig cfg = {stiffness, damping, 1.0, AM_ANIM_DEFAULT_POS_EPS, AM_ANIM_DEFAULT_VEL_EPS};
        out = jni_pack_anim_handle(am_anim_spring_start(eng, (uint32_t)nodeId, (uint8_t)propKind,
                                                        (uint8_t)valueFormat, pos, vel, target, cfg));
    }
    slot_release(idx);
    return out;
}

JNIEXPORT jboolean JNICALL
Java_com_alien_touch_AlienJniBridge_nativeAnimRetargetSpring(JNIEnv *env, jclass cls,
                                                             jlong handle, jlong animHandle,
                                                             jdouble newTarget) {
    (void)env;
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    if (slot_acquire(handle, &app, &idx) != AM_OK) return JNI_FALSE;
    jboolean ok = JNI_FALSE;
    if (g_slots[idx].anim != NULL) {
        ok = am_anim_spring_retarget(g_slots[idx].anim, jni_unpack_anim_handle(animHandle), newTarget)
                 ? JNI_TRUE : JNI_FALSE;
    }
    slot_release(idx);
    return ok;
}

JNIEXPORT jboolean JNICALL
Java_com_alien_touch_AlienJniBridge_nativeAnimCancel(JNIEnv *env, jclass cls,
                                                     jlong handle, jlong animHandle) {
    (void)env;
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    if (slot_acquire(handle, &app, &idx) != AM_OK) return JNI_FALSE;
    jboolean ok = JNI_FALSE;
    if (g_slots[idx].anim != NULL) {
        ok = am_anim_cancel(g_slots[idx].anim, jni_unpack_anim_handle(animHandle)) ? JNI_TRUE : JNI_FALSE;
    }
    slot_release(idx);
    return ok;
}

JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeAnimActiveCount(JNIEnv *env, jclass cls, jlong handle) {
    (void)env;
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    if (slot_acquire(handle, &app, &idx) != AM_OK) return 0;
    jint cnt = g_slots[idx].anim != NULL ? (jint)am_anim_active_count(g_slots[idx].anim) : 0;
    slot_release(idx);
    return cnt;
}

/* Writes up to cap records into outRecords (stride 4 ints: nodeId, propKind, flags, value). */
JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeAnimTick(JNIEnv *env, jclass cls,
                                                   jlong handle, jint dtUs,
                                                   jintArray outRecords) {
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    if (slot_acquire(handle, &app, &idx) != AM_OK) return 0;
    jint written = 0;
    if (g_slots[idx].anim != NULL && dtUs > 0 && outRecords != NULL) {
        _Static_assert(AM_ANIM_MAX_SLOTS <= 64U, "packed stack array assumes <= 64 slots");
        jsize arr_len = (*env)->GetArrayLength(env, outRecords);
        if (!(*env)->ExceptionCheck(env) && arr_len >= 4) {
            uint32_t cap = (uint32_t)(arr_len / 4);
            if (cap > AM_ANIM_MAX_SLOTS) cap = AM_ANIM_MAX_SLOTS;
            AmAnimOut outs[AM_ANIM_MAX_SLOTS];
            uint32_t n = am_anim_tick(g_slots[idx].anim, (uint32_t)dtUs, outs, cap);
            jint packed[AM_ANIM_MAX_SLOTS * 4];
            for (uint32_t i = 0U; i < n; ++i) {
                packed[i * 4U + 0U] = (jint)outs[i].node_id;
                packed[i * 4U + 1U] = (jint)outs[i].prop_kind;
                packed[i * 4U + 2U] = (jint)(((uint32_t)outs[i].value_format) | ((uint32_t)outs[i].settled << 8U));
                packed[i * 4U + 3U] = (jint)outs[i].value;
            }
            if (n > 0U) {
                (*env)->SetIntArrayRegion(env, outRecords, 0, (jsize)(n * 4U), packed);
                if (!(*env)->ExceptionCheck(env)) {
                    written = (jint)n;
                }
            }
        }
    }
    slot_release(idx);
    return written;
}

JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeSheetAnchor(JNIEnv *env, jclass cls,
                                                      jint detent, jint viewport,
                                                      jint keyboard, jint peek, jint top) {
    (void)env;
    (void)cls;
    return (jint)am_prim_sheet_anchor((int64_t)detent, (int64_t)viewport,
                                       (int64_t)keyboard, (int64_t)peek, (int64_t)top);
}

/* Wave 13B: Universal monotonic AMBS v2 chunk + gated direct AMBP transport. */
static AmAmbsHostGate *jni_ensure_ambs_gate(uint32_t idx, bool need_buf) {
    if (g_slots[idx].ambs_gate == NULL) {
        AmAmbsHostGate *g = (AmAmbsHostGate *)calloc(1U, sizeof(AmAmbsHostGate));
        if (g == NULL) return NULL;
        am_ambs_gate_init(g, NULL, 0U);
        g_slots[idx].ambs_gate = g;
    }
    if (need_buf && g_slots[idx].ambs_buf == NULL) {
        uint8_t *b = (uint8_t *)calloc(1U, 65536U);
        if (b == NULL) return NULL;
        g_slots[idx].ambs_buf = b;
        g_slots[idx].ambs_gate->dst = b;
        g_slots[idx].ambs_gate->dst_cap = 65536U;
        g_slots[idx].ambs_gate->reader.dst = b;
        g_slots[idx].ambs_gate->reader.dst_cap = 65536U;
    }
    return g_slots[idx].ambs_gate;
}

JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeAmbsAdmitDirect(JNIEnv *env, jclass cls,
                                                          jlong handle, jbyteArray ambp,
                                                          jlongArray outEpochSeq) {
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;
    if (ambp == NULL) {
        slot_release(idx);
        return (jint)AM_ERR_INVALID;
    }
    jsize len = (*env)->GetArrayLength(env, ambp);
    if ((*env)->ExceptionCheck(env) || len < (jsize)AM_AMBP_HDR_SIZE) {
        slot_release(idx);
        return (jint)AM_ERR_INVALID;
    }
    jbyte hdr_bytes[AM_AMBP_HDR_SIZE];
    (*env)->GetByteArrayRegion(env, ambp, 0, (jsize)AM_AMBP_HDR_SIZE, hdr_bytes);
    if ((*env)->ExceptionCheck(env)) {
        slot_release(idx);
        return (jint)AM_ERR_INVALID;
    }
    AmAmbsHostGate *g = jni_ensure_ambs_gate(idx, false);
    if (g == NULL) {
        slot_release(idx);
        return (jint)AM_ERR_OOM;
    }
    uint32_t epoch = 0U, seq = 0U;
    rc = am_ambs_gate_admit_direct(g, (const uint8_t *)hdr_bytes, (size_t)len, &epoch, &seq);
    if (rc == AM_OK && outEpochSeq != NULL && (*env)->GetArrayLength(env, outEpochSeq) >= 2 &&
        !(*env)->ExceptionCheck(env)) {
        jlong pair[2] = {(jlong)epoch, (jlong)seq};
        (*env)->SetLongArrayRegion(env, outEpochSeq, 0, 2, pair);
    }
    slot_release(idx);
    return (jint)rc;
}

JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeAmbsCommitDirect(JNIEnv *env, jclass cls,
                                                           jlong handle, jlong epoch, jlong seq) {
    (void)env;
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;
    AmAmbsHostGate *g = jni_ensure_ambs_gate(idx, false);
    if (g == NULL) {
        slot_release(idx);
        return (jint)AM_ERR_OOM;
    }
    rc = am_ambs_gate_commit_direct(g, (uint32_t)epoch, (uint32_t)seq);
    slot_release(idx);
    return (jint)rc;
}

JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeAmbsFeedChunk(JNIEnv *env, jclass cls,
                                                        jlong handle, jbyteArray chunk,
                                                        jlongArray outEpochSeq) {
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;
    if (chunk == NULL) {
        slot_release(idx);
        return (jint)AM_ERR_INVALID;
    }
    jsize len = (*env)->GetArrayLength(env, chunk);
    if ((*env)->ExceptionCheck(env) || len <= 0 || (uint32_t)len > 65536U + AM_AMBS_HDR_SIZE) {
        slot_release(idx);
        return (jint)AM_ERR_INVALID;
    }
    AmAmbsHostGate *g = jni_ensure_ambs_gate(idx, true);
    if (g == NULL) {
        slot_release(idx);
        return (jint)AM_ERR_OOM;
    }
    uint8_t *tmp = (uint8_t *)malloc((size_t)len);
    if (tmp == NULL) {
        slot_release(idx);
        return (jint)AM_ERR_OOM;
    }
    (*env)->GetByteArrayRegion(env, chunk, 0, len, (jbyte *)tmp);
    if ((*env)->ExceptionCheck(env)) {
        free(tmp);
        slot_release(idx);
        return (jint)AM_ERR_INVALID;
    }
    const uint8_t *bp = NULL;
    uint32_t bp_len = 0U, epoch = 0U, seq = 0U;
    rc = am_ambs_gate_feed_chunk(g, tmp, (uint32_t)len, &bp, &bp_len, &epoch, &seq);
    free(tmp);
    if (rc == AM_OK && outEpochSeq != NULL && (*env)->GetArrayLength(env, outEpochSeq) >= 2 &&
        !(*env)->ExceptionCheck(env)) {
        jlong pair[2] = {(jlong)epoch, (jlong)seq};
        (*env)->SetLongArrayRegion(env, outEpochSeq, 0, 2, pair);
    }
    slot_release(idx);
    return (jint)rc;
}

JNIEXPORT jbyteArray JNICALL
Java_com_alien_touch_AlienJniBridge_nativeAmbsTakeCompleted(JNIEnv *env, jclass cls, jlong handle) {
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    if (slot_acquire(handle, &app, &idx) != AM_OK) return NULL;
    jbyteArray out = NULL;
    AmAmbsHostGate *g = g_slots[idx].ambs_gate;
    if (g != NULL && am_ambs_reader_is_complete(&g->reader)) {
        out = copy_out_bytes(env, g->dst, g->reader.dst_used, 65536U);
    }
    slot_release(idx);
    return out;
}

JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeAmbsCommitCompleted(JNIEnv *env, jclass cls,
                                                              jlong handle, jlong epoch, jlong seq) {
    (void)env;
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;
    if (g_slots[idx].ambs_gate != NULL) {
        rc = am_ambs_gate_commit_ambs(g_slots[idx].ambs_gate, (uint32_t)epoch, (uint32_t)seq);
    } else {
        rc = AM_ERR_INVALID;
    }
    slot_release(idx);
    return (jint)rc;
}

JNIEXPORT void JNICALL
Java_com_alien_touch_AlienJniBridge_nativeAmbsAbortInflight(JNIEnv *env, jclass cls, jlong handle) {
    (void)env;
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    if (slot_acquire(handle, &app, &idx) != AM_OK) return;
    if (g_slots[idx].ambs_gate != NULL) {
        am_ambs_gate_abort_inflight(g_slots[idx].ambs_gate);
    }
    slot_release(idx);
}

/* ========================================================================= */
/* Wave 14C: Variable-Height LazyList (AmVarList) & Native Primitives JNI    */
/* ========================================================================= */

JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeVarListInit(JNIEnv *env, jclass cls,
                                                      jlong handle, jint count, jint defaultHQ4) {
    (void)env;
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;
    if (count <= 0 || (uint32_t)count > AM_VARLIST_MAX_ITEMS) {
        slot_release(idx);
        return (jint)AM_ERR_INVALID;
    }
    uint32_t n = (uint32_t)count;
    int32_t *nh = (int32_t *)calloc((size_t)n, sizeof(int32_t));
    if (nh == NULL) {
        slot_release(idx);
        return (jint)AM_ERR_OOM;
    }
    int64_t *nb = (int64_t *)calloc((size_t)n + 1U, sizeof(int64_t));
    if (nb == NULL) {
        free(nh);
        slot_release(idx);
        return (jint)AM_ERR_OOM;
    }
    AmVarList next = {0};
    rc = am_varlist_init(&next, nh, nb, n, n, NULL, (int32_t)defaultHQ4);
    if (rc != AM_OK) {
        free(nh);
        free(nb);
        slot_release(idx);
        return (jint)rc;
    }
    free(g_slots[idx].varlist_heights);
    free(g_slots[idx].varlist_bit);
    g_slots[idx].varlist_heights = nh;
    g_slots[idx].varlist_bit = nb;
    g_slots[idx].varlist = next;
    g_slots[idx].varlist_inited = true;
    slot_release(idx);
    return (jint)AM_OK;
}

JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeVarListSetHeightAnchored(
    JNIEnv *env, jclass cls, jlong handle, jint itemIdx, jint newHQ4,
    jint anchorIdx, jlong oldScrollQ4, jlong viewportHQ4, jlongArray outDeltaScroll) {
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;
    if (!g_slots[idx].varlist_inited || itemIdx < 0 || anchorIdx < 0 ||
        outDeltaScroll == NULL || (*env)->GetArrayLength(env, outDeltaScroll) < 2 ||
        (*env)->ExceptionCheck(env)) {
        slot_release(idx);
        return (jint)AM_ERR_INVALID;
    }
    int64_t delta = 0, new_scroll = 0;
    rc = am_varlist_set_height_anchored(&g_slots[idx].varlist, (uint32_t)itemIdx,
                                        (int32_t)newHQ4, (uint32_t)anchorIdx,
                                        (int64_t)oldScrollQ4, (int64_t)viewportHQ4,
                                        &delta, &new_scroll);
    if (rc == AM_OK) {
        jlong pair[2] = {(jlong)delta, (jlong)new_scroll};
        (*env)->SetLongArrayRegion(env, outDeltaScroll, 0, 2, pair);
        if ((*env)->ExceptionCheck(env)) rc = AM_ERR_INVALID;
    }
    slot_release(idx);
    return (jint)rc;
}

JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeVarListWindow(
    JNIEnv *env, jclass cls, jlong handle, jlong scrollYQ4, jlong viewportHQ4,
    jint overscan, jlongArray outWindow) {
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;
    if (!g_slots[idx].varlist_inited || overscan < 0 ||
        outWindow == NULL || (*env)->GetArrayLength(env, outWindow) < 6 ||
        (*env)->ExceptionCheck(env)) {
        slot_release(idx);
        return (jint)AM_ERR_INVALID;
    }
    AmVarListWindow win = {0};
    rc = am_varlist_window_checked(&g_slots[idx].varlist, (int64_t)scrollYQ4,
                                   (int64_t)viewportHQ4, (uint32_t)overscan, &win);
    jlong vals[6] = {
        (jlong)win.first_idx, (jlong)win.end_idx, (jlong)win.window_origin_y_q4,
        (jlong)win.content_h_q4, (jlong)win.max_scroll_q4, (jlong)win.clamped_scroll_q4
    };
    (*env)->SetLongArrayRegion(env, outWindow, 0, 6, vals);
    if ((*env)->ExceptionCheck(env)) rc = AM_ERR_INVALID;
    slot_release(idx);
    return (jint)rc;
}

JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeStickyHeader(
    JNIEnv *env, jclass cls, jlongArray ids, jlongArray tops, jlongArray heights,
    jlong scrollYQ4, jlongArray outPinned) {
    (void)cls;
    if (outPinned == NULL || (*env)->GetArrayLength(env, outPinned) < 2 ||
        (*env)->ExceptionCheck(env)) {
        return (jint)AM_ERR_INVALID;
    }
    if ((int64_t)scrollYQ4 < -AM_VARLIST_COORD_MAX || (int64_t)scrollYQ4 > AM_VARLIST_COORD_MAX) {
        return (jint)AM_ERR_INVALID;
    }
    if (ids == NULL || tops == NULL || heights == NULL) return (jint)AM_ERR_INVALID;
    jsize n = (*env)->GetArrayLength(env, ids);
    if ((*env)->ExceptionCheck(env) || n < 0 || n > 4096 ||
        (*env)->GetArrayLength(env, tops) != n ||
        (*env)->GetArrayLength(env, heights) != n ||
        (*env)->ExceptionCheck(env)) {
        return (jint)AM_ERR_INVALID;
    }
    if (n == 0) return 0;

    AmPrimSection stack_buf[128];
    AmPrimSection *secs = (n <= 128) ? stack_buf : (AmPrimSection *)malloc((size_t)n * sizeof(AmPrimSection));
    if (secs == NULL) return (jint)AM_ERR_OOM;

    jlong id_chunk[128], top_chunk[128], h_chunk[128];
    int64_t prev_top = -AM_VARLIST_COORD_MAX;
    bool ok = true;
    for (jsize base = 0; base < n && ok; base += 128) {
        jsize cnt = (n - base < 128) ? (n - base) : 128;
        (*env)->GetLongArrayRegion(env, ids, base, cnt, id_chunk);
        (*env)->GetLongArrayRegion(env, tops, base, cnt, top_chunk);
        (*env)->GetLongArrayRegion(env, heights, base, cnt, h_chunk);
        if ((*env)->ExceptionCheck(env)) { ok = false; break; }
        for (jsize j = 0; j < cnt; ++j) {
            int64_t tp = (int64_t)top_chunk[j];
            int64_t hh = (int64_t)h_chunk[j];
            if (tp < -AM_VARLIST_COORD_MAX || tp > AM_VARLIST_COORD_MAX ||
                hh < 0 || hh > AM_PRIM_MAX_EXTENT_Q4 ||
                ((base + j) > 0 && tp < prev_top)) {
                ok = false;
                break;
            }
            prev_top = tp;
            secs[base + j].id = (int64_t)id_chunk[j];
            secs[base + j].top = tp;
            secs[base + j].height = hh;
        }
    }
    int rc = AM_ERR_INVALID;
    if (ok) {
        AmPrimPinned pin = {0, 0};
        if (am_prim_sticky_header(secs, (size_t)n, (int64_t)scrollYQ4, &pin)) {
            jlong out_pair[2] = {(jlong)pin.id, (jlong)pin.y};
            (*env)->SetLongArrayRegion(env, outPinned, 0, 2, out_pair);
            rc = (*env)->ExceptionCheck(env) ? AM_ERR_INVALID : 1;
        } else {
            rc = 0;
        }
    }
    if (secs != stack_buf) free(secs);
    return (jint)rc;
}

JNIEXPORT jlong JNICALL
Java_com_alien_touch_AlienJniBridge_nativePullStep(JNIEnv *env, jclass cls,
                                                   jlong state, jint ev, jlong dragQ4) {
    (void)env; (void)cls;
    return (jlong)am_prim_pull_step((AmPrimGesture)state, (AmPrimEvent)ev, (int64_t)dragQ4);
}

JNIEXPORT jlong JNICALL
Java_com_alien_touch_AlienJniBridge_nativeSheetStep(JNIEnv *env, jclass cls,
                                                    jlong state, jint ev, jlong yQ4,
                                                    jlong velQ4, jlong vpHQ4, jlong kbQ4,
                                                    jlong peekQ4, jlong topQ4, jboolean dismiss) {
    (void)env; (void)cls;
    return (jlong)am_prim_sheet_step((AmPrimGesture)state, (AmPrimEvent)ev, (int64_t)yQ4,
                                     (int64_t)velQ4, (int64_t)vpHQ4, (int64_t)kbQ4,
                                     (int64_t)peekQ4, (int64_t)topQ4, dismiss != 0);
}

JNIEXPORT jlong JNICALL
Java_com_alien_touch_AlienJniBridge_nativeSwipeStep(JNIEnv *env, jclass cls,
                                                    jlong state, jint ev, jlong travelQ4,
                                                    jlong rowWQ4, jlong actionWQ4) {
    (void)env; (void)cls;
    return (jlong)am_prim_swipe_step((AmPrimGesture)state, (AmPrimEvent)ev, (int64_t)travelQ4,
                                     (int64_t)rowWQ4, (int64_t)actionWQ4);
}
