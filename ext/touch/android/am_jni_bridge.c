/*
 * ext/touch/android/am_jni_bridge.c -- Bounded TOUCH 5.2 JNI bridge for AlienTouch Android Host.
 *
 * Security invariants:
 *   - Generation-checked handle table g_slots[64] (zero raw C pointers exposed to Java).
 *   - Bounded Get*Region/Set*Region copies only (zero GetPrimitiveArrayCritical, <= 16 local refs).
 *   - Non-recycled owner-thread enforcement + busy/apply_in_progress/deferred_destroy guard.
 *   - Universal staged-response rollback: any JNI/copy failure while returning a staged
 *     MEASURE_PENDING or PATCH_PENDING token aborts that token in core before throwing/returning.
 *   - -DALIEN_TOUCH_RELEASE / -DALIEN_TOUCH_AOT_ONLY omit nativeHotReload & dev tape completely.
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

#define AM_JNI_MAX_SLOTS        64U
#define AM_JNI_MAX_GEN          0x7FFFFFFFU
#define AM_JNI_MAX_AOT_ENTRIES  16U
#define AM_JNI_AOT_NAME_MAX     128U
#define AM_JNI_STACK_COPY_BYTES 4096U
#define AM_JNI_AMMR_MAX_BYTES   (AM_AMMR_HDR_SIZE + 12U * AM_MAX_MEASURE_BATCH)

/* Metadata indices written into Java long[9] / long[10] outMeta. */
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
/* Heap-owned dev tape plus raw AMEV of the step turn awaiting commit. */
typedef struct {
    AmDevTape tape;
    uint64_t  pending_token;
    uint32_t  pending_len;
    uint8_t   pending[AM_DEV_TAPE_BUF_BYTES];
} AmJniDevTape;
#endif

typedef struct {
    bool            in_use;
    bool            busy;
    bool            apply_in_progress;
    bool            deferred_destroy;
    uint32_t        gen;
    uint64_t        owner_tid;
    AmApp          *app;
    AmAnimEngine   *anim;
    AmAmbsHostGate *ambs_gate;
    uint8_t        *ambs_buf;
    AmVarList       varlist;
    int32_t        *varlist_heights;
    int64_t        *varlist_bit;
    bool            varlist_inited;
#ifdef AM_JNI_HAS_DEV_TAPE
    AmJniDevTape   *dev_tape;
    bool            tape_recording;
#endif
} AmJniSlot;

static am_mutex_t g_slots_mu = AM_MUTEX_INIT;
static AmJniSlot  g_slots[AM_JNI_MAX_SLOTS];

#ifdef AM_JNI_ALLOW_MUTABLE_AOT_REGISTRY
typedef struct {
    bool               in_use;
    char               name[AM_JNI_AOT_NAME_MAX];
    const AmAotVTable *vtable;
} AmJniAotEntry;
static AmJniAotEntry g_aot_entries[AM_JNI_MAX_AOT_ENTRIES];
#endif

/* Invalidate the handle under g_slots_mu before destroying AmApp outside the lock. */
static AmApp *slot_detach(AmJniSlot *s) {
    AmApp *app = s->app;
    free(s->anim);
    free(s->ambs_gate);
    free(s->ambs_buf);
    free(s->varlist_heights);
    free(s->varlist_bit);
#ifdef AM_JNI_HAS_DEV_TAPE
    free(s->dev_tape);
#endif
    uint32_t keep_gen = s->gen;
    am_memset(s, 0, sizeof(*s));
    s->gen = keep_gen;
    return app;
}

#if !defined(ALIEN_TOUCH_ANDROID_SHIM)
/* Non-recycled owner ID (unlike pthread_t). Handles must be closed by owner before exit. */
static _Thread_local uint64_t g_thread_owner;
static uint64_t g_last_owner;
#endif

static uint64_t am_jni_current_tid(void) {
#if defined(ALIEN_TOUCH_ANDROID_SHIM)
    return 1U;
#else
    return g_thread_owner; /* Wrong-thread probes never take g_slots_mu here. */
#endif
}

static uint64_t jni_claim_owner(void) {
#if defined(ALIEN_TOUCH_ANDROID_SHIM)
    return 1U;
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
    while (a[i] != '\0' && a[i] == b[i]) ++i;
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
    if (name == NULL || name[0] == '\0' || vtable == NULL) return AM_ERR_INVALID;
    int rc = AM_ERR_OOM;
    int free_idx = -1;
    am_mutex_lock(&g_slots_mu);
    for (uint32_t i = 0; i < AM_JNI_MAX_AOT_ENTRIES; ++i) {
        if (g_aot_entries[i].in_use && jni_streq(g_aot_entries[i].name, name)) {
            g_aot_entries[i].vtable = vtable;
            rc = AM_OK;
            break;
        }
        if (!g_aot_entries[i].in_use && free_idx < 0) free_idx = (int)i;
    }
    if (rc != AM_OK && free_idx >= 0) {
        if (jni_strcopy(g_aot_entries[free_idx].name, AM_JNI_AOT_NAME_MAX, name)) {
            g_aot_entries[free_idx].vtable = vtable;
            g_aot_entries[free_idx].in_use = true;
            rc = AM_OK;
        } else {
            rc = AM_ERR_INVALID;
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
    if (handle == 0) return false;
    uint64_t u = (uint64_t)handle;
    uint32_t idx = (uint32_t)(u & 0xFFFFFFFFULL);
    uint32_t gen = (uint32_t)(u >> 32);
    if (idx >= AM_JNI_MAX_SLOTS || gen == 0U || gen > AM_JNI_MAX_GEN) return false;
    *out_gen = gen;
    *out_idx = idx;
    return true;
}

/* Validate handle + owner thread under g_slots_mu; caller holds g_slots_mu. */
static int slot_validate_locked(uint32_t gen, uint32_t idx, uint64_t tid, AmJniSlot **out_slot) {
    AmJniSlot *s = &g_slots[idx];
    if (!s->in_use || s->gen != gen || s->app == NULL) return AM_ERR_INVALID;
    if (s->owner_tid != tid) return AM_ERR_WRONG_THREAD;
    *out_slot = s;
    return AM_OK;
}

/* Acquire exclusive access to slot on its owner thread. */
static int slot_acquire(jlong handle, AmApp **out_app, uint32_t *out_idx) {
    uint32_t gen = 0U, idx = 0U;
    if (!decode_handle(handle, &gen, &idx)) return AM_ERR_INVALID;
    uint64_t tid = am_jni_current_tid();
    AmJniSlot *s = NULL;
    AmApp *app = NULL;
    am_mutex_lock(&g_slots_mu);
    int rc = slot_validate_locked(gen, idx, tid, &s);
    if (rc == AM_OK) {
        if (s->busy) {
            rc = AM_ERR_BUSY;
        } else {
            s->busy = true;
            app = s->app;
        }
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
    if (s->deferred_destroy && !s->apply_in_progress) to_destroy = slot_detach(s);
    am_mutex_unlock(&g_slots_mu);
    if (to_destroy != NULL) am_app_destroy(to_destroy);
}

#ifdef AM_JNI_HAS_DEV_TAPE
/* Stage raw AMEV of an accepted step turn; oversized batches stop recording. */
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
    t->pending_token = (rc == AM_STATUS_PATCH_PENDING) ? patch->pending_token : measure->pending_token;
}

/* Append the staged turn once its token commits; a full tape stops recording. */
static void jni_tape_commit(uint32_t idx, uint64_t token) {
    AmJniSlot *s = &g_slots[idx];
    AmJniDevTape *t = s->dev_tape;
    if (t == NULL || t->pending_len == 0U) return;
    uint32_t len = t->pending_len;
    bool match = (t->pending_token == token);
    t->pending_len = 0U;
    t->pending_token = 0U;
    if (match && s->tape_recording && am_dev_tape_record(&t->tape, t->pending, len) != AM_OK) {
        s->tape_recording = false;
    }
}
#endif

/* ========================================================================= */
/* Bounded JNI Copy, Metadata & Universal Staged-Response Rollback Helpers   */
/* ========================================================================= */

static void throw_java_exception(JNIEnv *env, const char *cls_name, const char *msg) {
    if ((*env)->ExceptionCheck(env)) return; /* Preserve already-pending exception. */
    jclass cls = (*env)->FindClass(env, cls_name);
    if (cls != NULL) {
        if (!(*env)->ExceptionCheck(env)) (*env)->ThrowNew(env, cls, msg);
        (*env)->DeleteLocalRef(env, cls);
    }
}

/* Copy arr[0..len) into stack_buf when it fits, falling back to malloc for large payloads. */
static int copy_in_bytes_slice(JNIEnv *env, jbyteArray arr, jsize req_len, bool use_full_len,
                               size_t max_bytes, uint8_t *stack_buf, size_t stack_cap,
                               uint8_t **out_buf, size_t *out_len) {
    *out_buf = NULL;
    *out_len = 0U;
    if (arr == NULL) return AM_ERR_INVALID;
    jsize arr_len = (*env)->GetArrayLength(env, arr);
    if ((*env)->ExceptionCheck(env)) return AM_ERR_INVALID;
    jsize len = use_full_len ? arr_len : req_len;
    if (len < 0 || len > arr_len) return AM_ERR_INVALID;
    if ((size_t)len > max_bytes) return AM_ERR_PAYLOAD_TOO_LARGE;
    if (len == 0) return AM_OK;
    uint8_t *buf = (stack_buf != NULL && (size_t)len <= stack_cap)
        ? stack_buf : (uint8_t *)malloc((size_t)len);
    if (buf == NULL) return AM_ERR_OOM;
    (*env)->GetByteArrayRegion(env, arr, 0, len, (jbyte *)buf);
    if ((*env)->ExceptionCheck(env)) {
        if (buf != stack_buf) free(buf);
        return AM_ERR_INVALID;
    }
    *out_buf = buf;
    *out_len = (size_t)len;
    return AM_OK;
}

static inline void free_copied_bytes(uint8_t *buf, uint8_t *stack_buf) {
    if (buf != NULL && buf != stack_buf) free(buf);
}

#ifdef AM_JNI_ALLOW_BYTECODE_LOAD
static int copy_in_bytecode(JNIEnv *env, const AmApp *app, jbyteArray arr,
                            uint8_t **out_buf, size_t *out_len) {
    if (arr == NULL) return AM_ERR_INVALID;
    jsize len = (*env)->GetArrayLength(env, arr);
    if ((*env)->ExceptionCheck(env) || len < 0) return AM_ERR_INVALID;
    if ((size_t)len > AM_BC_MAX_BYTES) return AM_ERR_PAYLOAD_TOO_LARGE;
    if ((size_t)len > app->cfg.bc_max_bytes) return AM_ERR_VERIFY;
    return copy_in_bytes_slice(env, arr, len, false, app->cfg.bc_max_bytes, NULL, 0U, out_buf, out_len);
}
#endif

static bool write_meta_n(JNIEnv *env, jlongArray out_meta, const jlong *vals,
                         jsize expected_len, bool require_full) {
    if (out_meta == NULL) return false;
    jsize len = (*env)->GetArrayLength(env, out_meta);
    if ((*env)->ExceptionCheck(env) || (require_full && len < expected_len)) return false;
    jsize count = (len < expected_len) ? len : expected_len;
    if (count <= 0) return false;
    (*env)->SetLongArrayRegion(env, out_meta, 0, count, vals);
    return !(*env)->ExceptionCheck(env);
}

static bool write_receipts(JNIEnv *env, jintArray out_receipts, const AmPatchEnvelope *patch) {
    if (patch == NULL) return true;
    uint64_t total_words = (uint64_t)patch->consumed_count * 2ULL
                         + (uint64_t)patch->committed_text_rev_count * 2ULL
                         + (uint64_t)patch->committed_scroll_ack_count * 3ULL;
    if (total_words == 0ULL || out_receipts == NULL) return true;
    if (total_words > (uint64_t)INT32_MAX || total_words > (uint64_t)(SIZE_MAX / sizeof(jint))) return false;
    jsize cap = (*env)->GetArrayLength(env, out_receipts);
    if ((*env)->ExceptionCheck(env) || cap < (jsize)total_words) return false;
    jint stack_buf[128];
    jint *buf = (total_words > 128ULL) ? (jint *)malloc((size_t)total_words * sizeof(jint)) : stack_buf;
    if (buf == NULL) return false;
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
    if (buf != stack_buf) free(buf);
    return ok;
}

static jbyteArray copy_out_bytes(JNIEnv *env, const uint8_t *src, uint32_t len, size_t max_bytes) {
    if ((size_t)len > max_bytes || len > (uint32_t)INT32_MAX || (len > 0U && src == NULL)) return NULL;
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

/* Universal staged-response materializer & rollback guard (TOUCH 5.2).
 * When into_mode is true, uses AM_META_EXT_LEN and writes into caller scratch out_payload if it fits.
 * Any failure on a staged token aborts it in core BEFORE throwing/returning. */
static jbyteArray finish_staged_core(JNIEnv *env, AmApp *app, int rc,
                                     const AmPatchEnvelope *patch,
                                     const AmMeasureEnvelope *measure,
                                     jlongArray out_meta, jintArray out_receipts,
                                     jbyteArray out_payload, bool into_mode) {
    jsize meta_len = into_mode ? AM_META_EXT_LEN : AM_META_LEN;
    jlong meta[AM_META_EXT_LEN] = {0};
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
            (void)write_meta_n(env, out_meta, meta, meta_len, false);
        }
        return NULL;
    }
    if (!write_meta_n(env, out_meta, meta, meta_len, true)) {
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
        throw_java_exception(env, "java/lang/OutOfMemoryError", "Staged response payload exceeds cap");
        return NULL;
    }
    if (into_mode && out_payload != NULL) {
        jsize cap = (*env)->GetArrayLength(env, out_payload);
        if ((*env)->ExceptionCheck(env)) {
            (void)am_app_abort(app, pending_token, AM_ABORT_VALIDATION);
            return NULL;
        }
        if (cap >= (jsize)payload_len) {
            if (payload_len > 0U) {
                (*env)->SetByteArrayRegion(env, out_payload, 0, (jsize)payload_len, (const jbyte *)src);
                if ((*env)->ExceptionCheck(env)) {
                    (void)am_app_abort(app, pending_token, AM_ABORT_VALIDATION);
                    return NULL;
                }
            }
            return NULL;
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
/* JNI Exports: com.alien.touch.AlienJniBridge                               */
/* ========================================================================= */

static jlong jni_install_app(AmApp *app) {
    if (app == NULL) return 0;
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
            am_memset(&g_slots[i], 0, sizeof(g_slots[i]));
            g_slots[i].in_use = true;
            g_slots[i].gen = next_gen;
            g_slots[i].owner_tid = tid;
            g_slots[i].app = app;
            handle = encode_handle(next_gen, i);
            break;
        }
    }
    am_mutex_unlock(&g_slots_mu);
    if (handle == 0) am_app_destroy(app);
    return handle;
}

static const AmSlabConfig *jni_tier_to_cfg(jint tier) {
    switch (tier) {
        case 1: return &AM_SLAB_COMPACT;
        case 2: return &AM_SLAB_FEED;
        case 3: return &AM_SLAB_WIDGET;
        default: return &AM_SLAB_MAX;
    }
}

JNIEXPORT jlong JNICALL
Java_com_alien_touch_AlienJniBridge_nativeCreate(JNIEnv *env, jclass cls, jint hostPolicyMask) {
    (void)env; (void)cls;
    return jni_install_app(am_app_create((uint32_t)hostPolicyMask));
}

JNIEXPORT jlong JNICALL
Java_com_alien_touch_AlienJniBridge_nativeCreateWithTier(JNIEnv *env, jclass cls,
                                                         jint hostPolicyMask, jint tier) {
    (void)env; (void)cls;
    return jni_install_app(am_app_create_with_config((uint32_t)hostPolicyMask, jni_tier_to_cfg(tier)));
}

/* Fail closed on unknown tier/profile or unknown Wave 3 capability bits. */
JNIEXPORT jlong JNICALL
Java_com_alien_touch_AlienJniBridge_nativeCreateWithTierProfile(JNIEnv *env, jclass cls,
                                                                jint hostPolicyMask,
                                                                jint tier, jint profile) {
    (void)env; (void)cls;
    if (tier < 0 || tier > 3 || profile < 0 || !am_profile_valid((uint32_t)profile)) return 0;
    uint32_t uprof = (uint32_t)profile;
    uint32_t umask = (uint32_t)hostPolicyMask;
    if (uprof == AM_PROFILE_WAVE3_V1 && (umask & ~am_profile_cap_mask(uprof)) != 0U) return 0;
    return jni_install_app(am_app_create_with_config_profile(uprof, umask, jni_tier_to_cfg(tier)));
}

#ifdef AM_JNI_ALLOW_BYTECODE_LOAD
JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeLoadBytecode(JNIEnv *env, jclass cls,
                                                       jlong handle, jbyteArray ambc) {
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;
    uint8_t *buf = NULL;
    size_t len = 0U;
    rc = copy_in_bytecode(env, app, ambc, &buf, &len);
    if (rc == AM_OK) rc = am_app_load_bytecode(app, buf, len);
    free(buf);
    slot_release(idx);
    return (jint)rc;
}
#endif

#ifdef AM_JNI_ALLOW_MUTABLE_AOT_REGISTRY
JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeRegisterAot(JNIEnv *env, jclass cls,
                                                      jlong handle, jstring moduleName) {
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;

    char name_buf[AM_JNI_AOT_NAME_MAX];
    name_buf[0] = '\0';
    if (moduleName != NULL) {
        /* Bound UTF-16 length before asking JNI to scan/count modified UTF-8. */
        jsize char_len = (*env)->GetStringLength(env, moduleName);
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
    rc = (vt == NULL) ? AM_ERR_INVALID : am_app_register_aot(app, vt);
    slot_release(idx);
    return (jint)rc;
}
#endif

JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeBindEmbeddedAot(JNIEnv *env, jclass cls, jlong handle) {
    (void)env; (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;
#ifdef AM_JNI_HAS_EMBED_AOT
    rc = am_app_register_aot(app, &AM_ANDROID_EMBEDDED_AOT_SYMBOL);
#else
    rc = AM_ERR_UNAVAILABLE;
#endif
    slot_release(idx);
    return (jint)rc;
}

/* Dev-only reload and AmDevTape exports (omitted under -DALIEN_TOUCH_RELEASE or -DALIEN_TOUCH_AOT_ONLY). */
#if !defined(ALIEN_TOUCH_RELEASE) && defined(AM_JNI_ALLOW_BYTECODE_LOAD)
static jbyteArray jni_hot_reload_common(JNIEnv *env, jlong handle, jbyteArray ambc,
                                        jbyteArray optViewportAmev, int mode, jint flags,
                                        jlongArray outMeta, jintArray outReceipts) {
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) {
        return finish_staged_core(env, NULL, rc, NULL, NULL, outMeta, outReceipts, NULL, false);
    }
    /* Wave 3 dev-reload boundary: legacy reload (mode 0) rejects Wave 3 instances. */
    if (mode == 0 && am_app_profile(app) == AM_PROFILE_WAVE3_V1) {
        jbyteArray res = finish_staged_core(env, app, AM_ERR_INVALID, NULL, NULL, outMeta, outReceipts, NULL, false);
        slot_release(idx);
        return res;
    }
    uint8_t *bc_buf = NULL, *vp_buf = NULL;
    size_t bc_len = 0U, vp_len = 0U;
    uint8_t vp_stack[AM_JNI_STACK_COPY_BYTES];
    AmPatchEnvelope patch;
    AmMeasureEnvelope measure;
    AmLiveReloadReport rep;
    rc = copy_in_bytecode(env, app, ambc, &bc_buf, &bc_len);
    if (rc == AM_OK && optViewportAmev != NULL) {
        rc = copy_in_bytes_slice(env, optViewportAmev, 0, true, AM_EVENT_BUF_MAX_BYTES,
                                 vp_stack, sizeof(vp_stack), &vp_buf, &vp_len);
    }
    if (rc == AM_OK) {
        if (mode == 0) {
            rc = am_app_hot_reload(app, bc_buf, bc_len, vp_buf, vp_len, &patch, &measure);
        } else if (mode == 1) {
            rc = am_app_hot_reload_diff(app, bc_buf, bc_len, vp_buf, vp_len, &patch, &measure);
        } else {
            am_memset(&rep, 0, sizeof(rep));
            rc = am_app_hot_reload_live(app, bc_buf, bc_len, vp_buf, vp_len, (uint32_t)flags,
                                        &patch, &measure, &rep);
        }
    }
    free_copied_bytes(vp_buf, vp_stack);
    free(bc_buf);
    jbyteArray result = finish_staged_core(env, app, rc, &patch, &measure, outMeta, outReceipts, NULL, false);
    slot_release(idx);
    return result;
}

JNIEXPORT jbyteArray JNICALL
Java_com_alien_touch_AlienJniBridge_nativeHotReload(JNIEnv *env, jclass cls, jlong handle,
                                                    jbyteArray ambc, jbyteArray optViewportAmev,
                                                    jlongArray outMeta, jintArray outReceipts) {
    (void)cls;
    return jni_hot_reload_common(env, handle, ambc, optViewportAmev, 0, 0, outMeta, outReceipts);
}

JNIEXPORT jbyteArray JNICALL
Java_com_alien_touch_AlienJniBridge_nativeHotReloadDiff(JNIEnv *env, jclass cls, jlong handle,
                                                        jbyteArray ambc, jbyteArray optViewportAmev,
                                                        jlongArray outMeta, jintArray outReceipts) {
    (void)cls;
    return jni_hot_reload_common(env, handle, ambc, optViewportAmev, 1, 0, outMeta, outReceipts);
}

JNIEXPORT jbyteArray JNICALL
Java_com_alien_touch_AlienJniBridge_nativeHotReloadLive(JNIEnv *env, jclass cls, jlong handle,
                                                        jbyteArray ambc, jbyteArray optViewportAmev,
                                                        jint flags, jlongArray outMeta, jintArray outReceipts) {
    (void)cls;
    return jni_hot_reload_common(env, handle, ambc, optViewportAmev, 2, flags, outMeta, outReceipts);
}

JNIEXPORT jbyteArray JNICALL
Java_com_alien_touch_AlienJniBridge_nativeApplyDeltaAmdp(JNIEnv *env, jclass cls,
                                                         jbyteArray baseAmbc, jbyteArray amdp) {
    (void)cls;
    if (baseAmbc == NULL || amdp == NULL) return NULL;
    jsize blen_j = (*env)->GetArrayLength(env, baseAmbc);
    if ((*env)->ExceptionCheck(env) || blen_j <= 0 || (size_t)blen_j > AM_BC_MAX_BYTES) return NULL;
    jsize dlen_j = (*env)->GetArrayLength(env, amdp);
    if ((*env)->ExceptionCheck(env) || dlen_j <= 0 || (size_t)dlen_j > AM_BC_MAX_BYTES) return NULL;
    uint8_t *b = NULL, *d = NULL;
    size_t blen = 0U, dlen = 0U;
    if (copy_in_bytes_slice(env, baseAmbc, 0, true, AM_BC_MAX_BYTES, NULL, 0U, &b, &blen) != AM_OK || blen == 0U) {
        free(b);
        return NULL;
    }
    if (copy_in_bytes_slice(env, amdp, 0, true, AM_BC_MAX_BYTES, NULL, 0U, &d, &dlen) != AM_OK || dlen == 0U) {
        free(b); free(d);
        return NULL;
    }
    size_t cap = blen + dlen * 2U + 4096U;
    if (cap > AM_BC_MAX_BYTES) cap = AM_BC_MAX_BYTES;
    uint8_t *out = (uint8_t *)malloc(cap);
    jbyteArray ret = NULL;
    if (out != NULL) {
        size_t out_len = 0U;
        if (am_bc_apply_delta(b, blen, d, dlen, out, cap, &out_len) == AM_OK && out_len <= cap) {
            ret = copy_out_bytes(env, out, (uint32_t)out_len, AM_BC_MAX_BYTES);
        }
        free(out);
    }
    free(b); free(d);
    return ret;
}

JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeTapeStart(JNIEnv *env, jclass cls, jlong handle) {
    (void)env; (void)cls;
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

JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeTapeStop(JNIEnv *env, jclass cls, jlong handle) {
    (void)env; (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;
    g_slots[idx].tape_recording = false;
    if (g_slots[idx].dev_tape != NULL) g_slots[idx].dev_tape->pending_len = 0U;
    slot_release(idx);
    return (jint)AM_OK;
}

JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeTapeCount(JNIEnv *env, jclass cls, jlong handle) {
    (void)env; (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;
    const AmJniDevTape *t = g_slots[idx].dev_tape;
    jint n = (t != NULL) ? (jint)t->tape.turn_count : 0;
    slot_release(idx);
    return n;
}

JNIEXPORT jbyteArray JNICALL
Java_com_alien_touch_AlienJniBridge_nativeTapeReplayReload(JNIEnv *env, jclass cls,
                                                           jlong handle, jbyteArray ambc, jint flags,
                                                           jlongArray outMeta, jintArray outReceipts) {
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) {
        return finish_staged_core(env, NULL, rc, NULL, NULL, outMeta, outReceipts, NULL, false);
    }
    AmJniDevTape *t = g_slots[idx].dev_tape;
    uint8_t *bc_buf = NULL;
    size_t bc_len = 0U;
    AmPatchEnvelope patch = {0};
    AmMeasureEnvelope measure = {0};
    AmTapeReplayReport rep;
    rc = (t != NULL && t->tape.has_ckpt) ? copy_in_bytecode(env, app, ambc, &bc_buf, &bc_len)
                                         : AM_ERR_INVALID;
    if (rc == AM_OK) {
        t->pending_len = 0U;
        rc = am_dev_tape_replay_reload(app, &t->tape, bc_buf, bc_len, (uint32_t)flags,
                                       &patch, &measure, &rep);
    }
    free(bc_buf);
    jbyteArray result = finish_staged_core(env, app, rc, &patch, &measure, outMeta, outReceipts, NULL, false);
    slot_release(idx);
    return result;
}
#endif /* !ALIEN_TOUCH_RELEASE && AM_JNI_ALLOW_BYTECODE_LOAD */

static jbyteArray jni_step_common(JNIEnv *env, jlong handle, jbyteArray amev, jsize req_len,
                                  bool use_full, jlongArray outMeta, jintArray outReceipts,
                                  jbyteArray outPayload, bool into_mode) {
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) {
        return finish_staged_core(env, NULL, rc, NULL, NULL, outMeta, outReceipts, outPayload, into_mode);
    }
    uint8_t stack_buf[AM_JNI_STACK_COPY_BYTES];
    uint8_t *buf = NULL;
    size_t len = 0U;
    AmPatchEnvelope patch;
    AmMeasureEnvelope measure;
    rc = copy_in_bytes_slice(env, amev, req_len, use_full, AM_EVENT_BUF_MAX_BYTES,
                             stack_buf, sizeof(stack_buf), &buf, &len);
    if (rc == AM_OK) {
        rc = am_app_step(app, buf, len, &patch, &measure);
#ifdef AM_JNI_HAS_DEV_TAPE
        jni_tape_stage(idx, buf, len, rc, &patch, &measure);
#endif
    }
    free_copied_bytes(buf, stack_buf);
    jbyteArray result = finish_staged_core(env, app, rc, &patch, &measure, outMeta, outReceipts, outPayload, into_mode);
    slot_release(idx);
    return result;
}

JNIEXPORT jbyteArray JNICALL
Java_com_alien_touch_AlienJniBridge_nativeStep(JNIEnv *env, jclass cls, jlong handle, jbyteArray amev,
                                               jlongArray outMeta, jintArray outReceipts) {
    (void)cls;
    return jni_step_common(env, handle, amev, 0, true, outMeta, outReceipts, NULL, false);
}

JNIEXPORT jbyteArray JNICALL
Java_com_alien_touch_AlienJniBridge_nativeStepInto(JNIEnv *env, jclass cls, jlong handle,
                                                   jbyteArray amev, jint amevLen, jlongArray outMeta,
                                                   jintArray outReceipts, jbyteArray outPayload) {
    (void)cls;
    return jni_step_common(env, handle, amev, (jsize)amevLen, false, outMeta, outReceipts, outPayload, true);
}

static jbyteArray jni_measures_common(JNIEnv *env, jlong handle, jlong token, jbyteArray ammr,
                                      jsize req_len, bool use_full, jlongArray outMeta,
                                      jintArray outReceipts, jbyteArray outPayload, bool into_mode) {
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) {
        return finish_staged_core(env, NULL, rc, NULL, NULL, outMeta, outReceipts, outPayload, into_mode);
    }
    uint8_t stack_buf[AM_JNI_AMMR_MAX_BYTES];
    uint8_t *buf = NULL;
    size_t len = 0U;
    AmPatchEnvelope patch;
    AmMeasureEnvelope measure;
    rc = copy_in_bytes_slice(env, ammr, req_len, use_full, sizeof(stack_buf),
                             stack_buf, sizeof(stack_buf), &buf, &len);
    if (rc == AM_OK) {
        rc = am_app_provide_measures(app, (uint64_t)token, buf, len, &patch, &measure);
    }
    free_copied_bytes(buf, stack_buf);
    jbyteArray result = finish_staged_core(env, app, rc, &patch, &measure, outMeta, outReceipts, outPayload, into_mode);
    slot_release(idx);
    return result;
}

JNIEXPORT jbyteArray JNICALL
Java_com_alien_touch_AlienJniBridge_nativeProvideMeasures(JNIEnv *env, jclass cls, jlong handle,
                                                          jlong token, jbyteArray ammr,
                                                          jlongArray outMeta, jintArray outReceipts) {
    (void)cls;
    return jni_measures_common(env, handle, token, ammr, 0, true, outMeta, outReceipts, NULL, false);
}

JNIEXPORT jbyteArray JNICALL
Java_com_alien_touch_AlienJniBridge_nativeProvideMeasuresInto(JNIEnv *env, jclass cls, jlong handle,
                                                              jlong token, jbyteArray ammr, jint ammrLen,
                                                              jlongArray outMeta, jintArray outReceipts,
                                                              jbyteArray outPayload) {
    (void)cls;
    return jni_measures_common(env, handle, token, ammr, (jsize)ammrLen, false, outMeta, outReceipts, outPayload, true);
}

JNIEXPORT jbyteArray JNICALL
Java_com_alien_touch_AlienJniBridge_nativeEmitRecoveryReset(JNIEnv *env, jclass cls, jlong handle,
                                                            jlongArray outMeta, jintArray outReceipts) {
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) {
        return finish_staged_core(env, NULL, rc, NULL, NULL, outMeta, outReceipts, NULL, false);
    }
    AmPatchEnvelope patch;
    rc = am_app_emit_recovery_reset(app, &patch);
    jbyteArray result = finish_staged_core(env, app, rc, &patch, NULL, outMeta, outReceipts, NULL, false);
    slot_release(idx);
    return result;
}

/* nativeCommit: returns jint ONLY (zero JNI allocation, zero failure ambiguity). */
JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeCommit(JNIEnv *env, jclass cls, jlong handle, jlong token) {
    (void)env; (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;
    rc = am_app_commit(app, (uint64_t)token);
#ifdef AM_JNI_HAS_DEV_TAPE
    if (rc == AM_OK) jni_tape_commit(idx, (uint64_t)token);
#endif
    slot_release(idx);
    return (jint)rc;
}

JNIEXPORT jbyteArray JNICALL
Java_com_alien_touch_AlienJniBridge_nativeReadEffects(JNIEnv *env, jclass cls, jlong handle) {
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    if (slot_acquire(handle, &app, &idx) != AM_OK) return NULL;
    const uint8_t *buf = NULL;
    uint32_t len = 0U;
    jbyteArray out = (am_app_read_effects(app, &buf, &len) == AM_OK)
        ? copy_out_bytes(env, buf, len, AM_EFFECT_BUF_BYTES) : NULL;
    slot_release(idx);
    return out;
}

JNIEXPORT jbyteArray JNICALL
Java_com_alien_touch_AlienJniBridge_nativeReadEffectsInto(JNIEnv *env, jclass cls, jlong handle,
                                                          jbyteArray outBuf, jintArray outLen) {
    (void)cls;
    if (outLen == NULL || (*env)->GetArrayLength(env, outLen) < 1) {
        if (!(*env)->ExceptionCheck(env)) {
            throw_java_exception(env, "java/lang/IllegalArgumentException", "outLen must be a non-null int[1+]");
        }
        return NULL;
    }
    jint zero = 0;
    (*env)->SetIntArrayRegion(env, outLen, 0, 1, &zero);
    if ((*env)->ExceptionCheck(env)) return NULL;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    if (slot_acquire(handle, &app, &idx) != AM_OK) return NULL;
    const uint8_t *buf = NULL;
    uint32_t len = 0U;
    jbyteArray out = NULL;
    if (am_app_read_effects(app, &buf, &len) == AM_OK && len > 0U && len <= AM_EFFECT_BUF_BYTES && buf != NULL) {
        jint jlen = (jint)len;
        if (outBuf != NULL) {
            jsize cap = (*env)->GetArrayLength(env, outBuf);
            if ((*env)->ExceptionCheck(env)) { slot_release(idx); return NULL; }
            if (cap >= jlen) {
                (*env)->SetByteArrayRegion(env, outBuf, 0, jlen, (const jbyte *)buf);
                /* Write outLen only after copying effect bytes succeeds. */
                if (!(*env)->ExceptionCheck(env)) (*env)->SetIntArrayRegion(env, outLen, 0, 1, &jlen);
                slot_release(idx);
                return NULL;
            }
        }
        out = copy_out_bytes(env, buf, len, AM_EFFECT_BUF_BYTES);
        if (out != NULL && !(*env)->ExceptionCheck(env)) {
            (*env)->SetIntArrayRegion(env, outLen, 0, 1, &jlen);
            if ((*env)->ExceptionCheck(env)) { (*env)->DeleteLocalRef(env, out); out = NULL; }
        }
    }
    slot_release(idx);
    return out;
}

JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeAckEffects(JNIEnv *env, jclass cls, jlong handle) {
    (void)env; (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;
    rc = am_app_ack_effects(app);
    slot_release(idx);
    return (jint)rc;
}

JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeAbort(JNIEnv *env, jclass cls, jlong handle,
                                                jlong token, jint reason) {
    (void)env; (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;
    rc = am_app_abort(app, (uint64_t)token,
                      (reason == (jint)AM_ABORT_HOST_RESET) ? AM_ABORT_HOST_RESET : AM_ABORT_VALIDATION);
    slot_release(idx);
    return (jint)rc;
}

/* nativeDestroy: honors apply_in_progress / busy deferred-destroy guard. */
JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeDestroy(JNIEnv *env, jclass cls, jlong handle) {
    (void)env; (void)cls;
    uint32_t gen = 0U, idx = 0U;
    if (!decode_handle(handle, &gen, &idx)) return (jint)AM_ERR_INVALID;
    uint64_t tid = am_jni_current_tid();
    AmJniSlot *s = NULL;
    AmApp *to_destroy = NULL;
    am_mutex_lock(&g_slots_mu);
    int rc = slot_validate_locked(gen, idx, tid, &s);
    if (rc == AM_OK) {
        if (s->busy || s->apply_in_progress) s->deferred_destroy = true;
        else to_destroy = slot_detach(s);
    }
    am_mutex_unlock(&g_slots_mu);
    if (to_destroy != NULL) am_app_destroy(to_destroy);
    return (jint)rc;
}

JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeSetApplyInProgress(JNIEnv *env, jclass cls,
                                                             jlong handle, jboolean inProgress) {
    (void)env; (void)cls;
    uint32_t gen = 0U, idx = 0U;
    if (!decode_handle(handle, &gen, &idx)) return (jint)AM_ERR_INVALID;
    uint64_t tid = am_jni_current_tid();
    AmJniSlot *s = NULL;
    AmApp *to_destroy = NULL;
    am_mutex_lock(&g_slots_mu);
    int rc = slot_validate_locked(gen, idx, tid, &s);
    if (rc == AM_OK) {
        s->apply_in_progress = (inProgress == JNI_TRUE);
        if (!s->apply_in_progress && !s->busy && s->deferred_destroy) to_destroy = slot_detach(s);
    }
    am_mutex_unlock(&g_slots_mu);
    if (to_destroy != NULL) am_app_destroy(to_destroy);
    return (jint)rc;
}

/* Atomically clears apply_in_progress, honors deferred_destroy, commits token, and returns 1 if AMEF pending. */
JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeFinishApplyAndCommit(JNIEnv *env, jclass cls,
                                                               jlong handle, jlong token) {
    (void)env; (void)cls;
    uint32_t gen = 0U, idx = 0U;
    if (!decode_handle(handle, &gen, &idx)) return (jint)AM_ERR_INVALID;
    uint64_t tid = am_jni_current_tid();
    AmJniSlot *s = NULL;
    AmApp *app = NULL, *to_destroy = NULL;
    am_mutex_lock(&g_slots_mu);
    int rc = slot_validate_locked(gen, idx, tid, &s);
    if (rc == AM_OK) {
        if (s->busy) {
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
    }
    am_mutex_unlock(&g_slots_mu);
    if (to_destroy != NULL) { am_app_destroy(to_destroy); return (jint)AM_OK; }
    if (rc != AM_OK) return (jint)rc;
    rc = am_app_commit(app, (uint64_t)token);
#ifdef AM_JNI_HAS_DEV_TAPE
    if (rc == AM_OK) jni_tape_commit(idx, (uint64_t)token);
#endif
    if (rc == AM_OK) {
        const uint8_t *ebuf = NULL;
        uint32_t elen = 0U;
        if (am_app_read_effects(app, &ebuf, &elen) == AM_OK && elen > 0U) rc = 1;
    }
    slot_release(idx);
    return (jint)rc;
}

static jlong jni_query_u32(jlong handle, uint32_t (*fn)(const AmApp *)) {
    AmApp *app = NULL;
    uint32_t idx = 0U;
    if (slot_acquire(handle, &app, &idx) != AM_OK) return -1;
    jlong v = (jlong)fn(app);
    slot_release(idx);
    return v;
}

JNIEXPORT jlong JNICALL
Java_com_alien_touch_AlienJniBridge_nativeCommittedViewEpoch(JNIEnv *env, jclass cls, jlong handle) {
    (void)env; (void)cls;
    return jni_query_u32(handle, am_app_committed_view_epoch);
}

JNIEXPORT jlong JNICALL
Java_com_alien_touch_AlienJniBridge_nativeCommittedFrameSeq(JNIEnv *env, jclass cls, jlong handle) {
    (void)env; (void)cls;
    return jni_query_u32(handle, am_app_committed_frame_seq);
}

JNIEXPORT jlong JNICALL
Java_com_alien_touch_AlienJniBridge_nativeCommittedCodeEpoch(JNIEnv *env, jclass cls, jlong handle) {
    (void)env; (void)cls;
    return jni_query_u32(handle, am_app_committed_code_epoch);
}

JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeCommittedProfile(JNIEnv *env, jclass cls, jlong handle) {
    (void)env; (void)cls;
    return (jint)jni_query_u32(handle, am_app_profile);
}

JNIEXPORT jboolean JNICALL
Java_com_alien_touch_AlienJniBridge_nativeIsReleaseBuild(JNIEnv *env, jclass cls) {
    (void)env; (void)cls;
#ifdef ALIEN_TOUCH_RELEASE
    return JNI_TRUE;
#else
    return JNI_FALSE;
#endif
}

JNIEXPORT jboolean JNICALL
Java_com_alien_touch_AlienJniBridge_nativeHasEmbeddedAot(JNIEnv *env, jclass cls) {
    (void)env; (void)cls;
#ifdef AM_JNI_HAS_EMBED_AOT
    return JNI_TRUE;
#else
    return JNI_FALSE;
#endif
}

#include "am_jni_v2_prim.h"
