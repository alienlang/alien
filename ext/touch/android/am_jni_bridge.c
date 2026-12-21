/*
 * ext/touch/android/am_jni_bridge.c -- Bounded TOUCH 5.2 JNI bridge for AlienTouch Android Host.
 * Thin JNI (*env)->... + mutex + malloc/free boundary; all pure freestanding slot-table,
 * handle-encoding, owner-thread, AOT-registry, tape-staging, metadata/receipt packing, and
 * bounds-validation logic lives in `lib/touch/am_jni_leaf_s.aln` (Typed Alien-S).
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
typedef void    *jobject, *jclass, *jstring, *jbyteArray, *jintArray, *jlongArray;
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
#include "am_jni_leaf_s.h"

#define AM_JNI_MAX_SLOTS        64U
#define AM_JNI_MAX_GEN          0x7FFFFFFFU
#define AM_JNI_MAX_AOT_ENTRIES  16U
#define AM_JNI_AOT_NAME_MAX     128U
#define AM_JNI_STACK_COPY_BYTES 4096U
#define AM_JNI_AMMR_MAX_BYTES   (AM_AMMR_HDR_SIZE + 12U * AM_MAX_MEASURE_BATCH)

enum {
    AM_META_STATUS = 0, AM_META_TOKEN = 1, AM_META_CODE_EPOCH = 2, AM_META_MEASURE_ENV_GEN = 3,
    AM_META_ROUND = 4, AM_META_VIEW_EPOCH = 5, AM_META_CONSUMED_COUNT = 6,
    AM_META_TEXT_REV_COUNT = 7, AM_META_SCROLL_ACK_COUNT = 8,
    AM_META_LEN = 9, AM_META_PAYLOAD_LEN = 9, AM_META_EXT_LEN = 10
};
enum {
    AM_SLOT_OP_ACQUIRE = 0, AM_SLOT_OP_DESTROY = 1, AM_SLOT_OP_SET_APPLY_OFF = 2,
    AM_SLOT_OP_SET_APPLY_ON = 3, AM_SLOT_OP_FINISH_APPLY = 4, AM_SLOT_OP_RELEASE = 5,
    AM_SLOT_OP_RESET = 6, AM_SLOT_OP_INSTALL = 7
};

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
typedef struct {
    uint64_t pending_token;
    uint32_t pending_len;
    uint8_t  pending[AM_DEV_TAPE_BUF_BYTES];
} AmJniPendingTurn;
typedef struct {
    AmDevTape        tape;
    AmJniPendingTurn staged;
} AmJniDevTape;
#endif

typedef struct {
    bool            in_use, busy, apply_in_progress, deferred_destroy;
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

/* Compile-time ABI pinning for all structs, fields, enums, and constants mirrored in lib/touch/am_jni_leaf_s.aln. */
#define AM_JNI_FSZ(T, f) sizeof(((const T *)0)->f)
#define AM_JNI_U32(T, f) _Generic((((const T *)0)->f), uint32_t: 1, default: 0)
_Static_assert(sizeof(uintptr_t) == 8U && sizeof(size_t) == 8U && sizeof(void *) == 8U &&
               sizeof(bool) == 1U && sizeof(jint) == 4U && sizeof(jlong) == 8U &&
               AM_JNI_MAX_SLOTS == 64U && AM_JNI_MAX_GEN == 0x7FFFFFFFU &&
               AM_SLOT_OP_ACQUIRE == 0 && AM_SLOT_OP_DESTROY == 1 && AM_SLOT_OP_SET_APPLY_OFF == 2 &&
               AM_SLOT_OP_SET_APPLY_ON == 3 && AM_SLOT_OP_FINISH_APPLY == 4 && AM_SLOT_OP_RELEASE == 5 &&
               AM_SLOT_OP_RESET == 6 && AM_SLOT_OP_INSTALL == 7 &&
               offsetof(AmJniSlot, in_use) == 0U && offsetof(AmJniSlot, busy) == 1U &&
               offsetof(AmJniSlot, apply_in_progress) == 2U && offsetof(AmJniSlot, deferred_destroy) == 3U &&
               offsetof(AmJniSlot, gen) == 4U && AM_JNI_FSZ(AmJniSlot, gen) == 4U &&
               offsetof(AmJniSlot, owner_tid) == 8U && AM_JNI_FSZ(AmJniSlot, owner_tid) == 8U &&
               offsetof(AmJniSlot, app) == 16U && AM_JNI_FSZ(AmJniSlot, app) == 8U, "LP64/AmJniSlot ABI drift");
#ifdef AM_JNI_HAS_DEV_TAPE
_Static_assert(sizeof(AmJniSlot) == 112U && AM_DEV_TAPE_BUF_BYTES == 65536U && sizeof(AmJniPendingTurn) >= 65548U &&
               offsetof(AmJniPendingTurn, pending_token) == 0U && AM_JNI_FSZ(AmJniPendingTurn, pending_token) == 8U &&
               offsetof(AmJniPendingTurn, pending_len) == 8U && AM_JNI_FSZ(AmJniPendingTurn, pending_len) == 4U &&
               offsetof(AmJniPendingTurn, pending) == 12U && AM_JNI_FSZ(AmJniPendingTurn, pending) == 65536U, "DevTape ABI drift");
#else
_Static_assert(sizeof(AmJniSlot) == 96U, "AmJniSlot release stride ABI drift");
#endif
#ifdef AM_JNI_ALLOW_MUTABLE_AOT_REGISTRY
_Static_assert(AM_JNI_MAX_AOT_ENTRIES == 16U && AM_JNI_AOT_NAME_MAX == 128U && sizeof(AmJniAotEntry) == 144U &&
               offsetof(AmJniAotEntry, in_use) == 0U && offsetof(AmJniAotEntry, name) == 1U &&
               AM_JNI_FSZ(AmJniAotEntry, name) == 128U && offsetof(AmJniAotEntry, vtable) == 136U &&
               AM_JNI_FSZ(AmJniAotEntry, vtable) == 8U, "AmJniAotEntry ABI drift");
#endif
_Static_assert(sizeof(AmPatchEnvelope) == 72U &&
               offsetof(AmPatchEnvelope, pending_token) == 0U && AM_JNI_FSZ(AmPatchEnvelope, pending_token) == 8U &&
               offsetof(AmPatchEnvelope, code_epoch) == 8U && AM_JNI_FSZ(AmPatchEnvelope, code_epoch) == 4U &&
               offsetof(AmPatchEnvelope, measure_env_gen) == 12U && AM_JNI_FSZ(AmPatchEnvelope, measure_env_gen) == 4U &&
               offsetof(AmPatchEnvelope, patch_bytes) == 16U && AM_JNI_FSZ(AmPatchEnvelope, patch_bytes) == 8U &&
               offsetof(AmPatchEnvelope, patch_len) == 24U && AM_JNI_FSZ(AmPatchEnvelope, patch_len) == 4U &&
               offsetof(AmPatchEnvelope, consumed_count) == 28U && AM_JNI_FSZ(AmPatchEnvelope, consumed_count) == 4U &&
               offsetof(AmPatchEnvelope, consumed_async) == 32U && AM_JNI_FSZ(AmPatchEnvelope, consumed_async) == 8U &&
               offsetof(AmPatchEnvelope, committed_text_rev_count) == 40U && AM_JNI_FSZ(AmPatchEnvelope, committed_text_rev_count) == 4U &&
               offsetof(AmPatchEnvelope, committed_text_revs) == 48U && AM_JNI_FSZ(AmPatchEnvelope, committed_text_revs) == 8U &&
               offsetof(AmPatchEnvelope, committed_scroll_ack_count) == 56U && AM_JNI_FSZ(AmPatchEnvelope, committed_scroll_ack_count) == 4U &&
               offsetof(AmPatchEnvelope, committed_scroll_acks) == 64U && AM_JNI_FSZ(AmPatchEnvelope, committed_scroll_acks) == 8U &&
               sizeof(AmMeasureEnvelope) == 32U &&
               offsetof(AmMeasureEnvelope, pending_token) == 0U && AM_JNI_FSZ(AmMeasureEnvelope, pending_token) == 8U &&
               offsetof(AmMeasureEnvelope, measure_env_gen) == 8U && AM_JNI_FSZ(AmMeasureEnvelope, measure_env_gen) == 4U &&
               offsetof(AmMeasureEnvelope, round) == 12U && AM_JNI_FSZ(AmMeasureEnvelope, round) == 2U &&
               offsetof(AmMeasureEnvelope, ammq_bytes) == 16U && AM_JNI_FSZ(AmMeasureEnvelope, ammq_bytes) == 8U &&
               offsetof(AmMeasureEnvelope, ammq_len) == 24U && AM_JNI_FSZ(AmMeasureEnvelope, ammq_len) == 4U &&
               sizeof(AmAsyncReceipt) == 8U && offsetof(AmAsyncReceipt, kind) == 0U && AM_JNI_FSZ(AmAsyncReceipt, kind) == 1U &&
               offsetof(AmAsyncReceipt, id) == 4U && AM_JNI_FSZ(AmAsyncReceipt, id) == 4U &&
               sizeof(AmTextRevReceipt) == 8U && offsetof(AmTextRevReceipt, field_id) == 0U && AM_JNI_FSZ(AmTextRevReceipt, field_id) == 4U &&
               offsetof(AmTextRevReceipt, rev) == 4U && AM_JNI_FSZ(AmTextRevReceipt, rev) == 4U &&
               sizeof(AmScrollAckReceipt) == 12U && offsetof(AmScrollAckReceipt, list_id) == 0U && AM_JNI_FSZ(AmScrollAckReceipt, list_id) == 4U &&
               offsetof(AmScrollAckReceipt, origin_scroll_gen) == 4U && AM_JNI_FSZ(AmScrollAckReceipt, origin_scroll_gen) == 4U &&
               offsetof(AmScrollAckReceipt, sample_seq) == 8U && AM_JNI_FSZ(AmScrollAckReceipt, sample_seq) == 4U,
               "Envelope/Receipt ABI drift");
_Static_assert(sizeof(AmAnimHandle) == 4U && offsetof(AmAnimHandle, slot) == 0U && AM_JNI_FSZ(AmAnimHandle, slot) == 2U &&
               offsetof(AmAnimHandle, generation) == 2U && AM_JNI_FSZ(AmAnimHandle, generation) == 2U &&
               AM_ANIM_MAX_SLOTS == 64U && AM_ANIM_INVALID_SLOT == 0xFFFFU && AM_ANIM_FMT_Q4 == 0 && AM_ANIM_FMT_Q8 == 1 &&
               sizeof(AmAnimOut) == 12U && offsetof(AmAnimOut, node_id) == 0U && AM_JNI_FSZ(AmAnimOut, node_id) == 4U &&
               offsetof(AmAnimOut, prop_kind) == 4U && AM_JNI_FSZ(AmAnimOut, prop_kind) == 1U &&
               offsetof(AmAnimOut, value_format) == 5U && AM_JNI_FSZ(AmAnimOut, value_format) == 1U &&
               offsetof(AmAnimOut, settled) == 6U && AM_JNI_FSZ(AmAnimOut, settled) == 1U &&
               offsetof(AmAnimOut, value) == 8U && AM_JNI_FSZ(AmAnimOut, value) == 4U &&
               sizeof(AmVarListWindow) == 40U &&
               offsetof(AmVarListWindow, first_idx) == 0U && AM_JNI_FSZ(AmVarListWindow, first_idx) == 4U && AM_JNI_U32(AmVarListWindow, first_idx) &&
               offsetof(AmVarListWindow, end_idx) == 4U && AM_JNI_FSZ(AmVarListWindow, end_idx) == 4U && AM_JNI_U32(AmVarListWindow, end_idx) &&
               offsetof(AmVarListWindow, window_origin_y_q4) == 8U && AM_JNI_FSZ(AmVarListWindow, window_origin_y_q4) == 8U &&
               offsetof(AmVarListWindow, content_h_q4) == 16U && AM_JNI_FSZ(AmVarListWindow, content_h_q4) == 8U &&
               offsetof(AmVarListWindow, max_scroll_q4) == 24U && AM_JNI_FSZ(AmVarListWindow, max_scroll_q4) == 8U &&
               offsetof(AmVarListWindow, clamped_scroll_q4) == 32U && AM_JNI_FSZ(AmVarListWindow, clamped_scroll_q4) == 8U &&
               sizeof(AmPrimSection) == 24U && offsetof(AmPrimSection, id) == 0U && AM_JNI_FSZ(AmPrimSection, id) == 8U &&
               offsetof(AmPrimSection, top) == 8U && AM_JNI_FSZ(AmPrimSection, top) == 8U &&
               offsetof(AmPrimSection, height) == 16U && AM_JNI_FSZ(AmPrimSection, height) == 8U &&
               AM_OK == 0 && AM_STATUS_MEASURE_PENDING == 1 && AM_STATUS_PATCH_PENDING == 2 &&
               AM_ERR_INVALID == -1 && AM_ERR_OOM == -7 && AM_ERR_WRONG_THREAD == -20 &&
               AM_ERR_BUSY == -21 && AM_ERR_VERIFY == -22 && AM_ERR_PAYLOAD_TOO_LARGE == -27 &&
               AM_PROFILE_LEGACY_V1 == 0 && AM_PROFILE_WAVE3_V1 == 1 && AM_PROFILE_UI_V1 == 2 && AM_PROFILE_MAX == 2 &&
               AM_PATCH_BUF_BYTES == 4194304U && AM_BC_MAX_BYTES == 4194304U && AM_VARLIST_MAX_ITEMS == 65536U &&
               AM_META_STATUS == 0 && AM_META_TOKEN == 1 && AM_META_CODE_EPOCH == 2 && AM_META_MEASURE_ENV_GEN == 3 &&
               AM_META_ROUND == 4 && AM_META_VIEW_EPOCH == 5 && AM_META_CONSUMED_COUNT == 6 &&
               AM_META_TEXT_REV_COUNT == 7 && AM_META_SCROLL_ACK_COUNT == 8 && AM_META_PAYLOAD_LEN == 9 &&
               AM_META_EXT_LEN == 10 && AM_VARLIST_COORD_MAX == INT64_C(70368744177664) &&
               AM_PRIM_MAX_EXTENT_Q4 == INT64_C(1000000000), "Anim/VarList/Prim/Const ABI drift");

static inline int64_t slot_op_code(int op) { return (int64_t)sizeof(AmJniSlot) | ((int64_t)op << 16); }

/* Invalidate the handle under g_slots_mu before destroying AmApp outside the lock. */
static AmApp *slot_detach(uint32_t idx) {
    AmJniSlot *s = &g_slots[idx];
    AmApp *app = s->app;
    free(s->anim); free(s->ambs_gate); free(s->ambs_buf);
    free(s->varlist_heights); free(s->varlist_bit);
#ifdef AM_JNI_HAS_DEV_TAPE
    free(s->dev_tape);
#endif
    (void)am_jni_s_slot_op((uint8_t *)g_slots, (int64_t)sizeof(g_slots),
                           slot_op_code(AM_SLOT_OP_RESET), (int64_t)idx, 0, NULL);
    return app;
}

#if !defined(ALIEN_TOUCH_ANDROID_SHIM)
/* Non-recycled owner ID (unlike pthread_t). Handles must be closed by owner before exit. */
static _Thread_local uint64_t g_thread_owner;
static uint64_t g_last_owner;
#endif

static inline uint64_t am_jni_current_tid(void) {
#if defined(ALIEN_TOUCH_ANDROID_SHIM)
    return 1U;
#else
    return g_thread_owner;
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
JNIEXPORT int JNICALL
am_jni_register_aot_vtable(const char *name, const AmAotVTable *vtable) {
    am_mutex_lock(&g_slots_mu);
    int rc = (int)am_jni_s_aot_op((uint8_t *)g_aot_entries, (int64_t)sizeof(g_aot_entries),
                                  (const uint8_t *)name, (int64_t)(uintptr_t)vtable, 1);
    am_mutex_unlock(&g_slots_mu);
    return rc;
}

static const AmAotVTable *lookup_aot_vtable(const char *name) {
    am_mutex_lock(&g_slots_mu);
    const AmAotVTable *found = (const AmAotVTable *)(uintptr_t)am_jni_s_aot_op(
        (uint8_t *)g_aot_entries, (int64_t)sizeof(g_aot_entries), (const uint8_t *)name, 0, 0);
    am_mutex_unlock(&g_slots_mu);
#ifdef AM_JNI_HAS_EMBED_AOT
    if (found == NULL && (name == NULL || name[0] == '\0' ||
                          am_jni_s_cstr_eq((const uint8_t *)name, (const uint8_t *)"default", AM_JNI_AOT_NAME_MAX) != 0
#ifdef AM_ANDROID_EMBEDDED_AOT_NAME
                          || am_jni_s_cstr_eq((const uint8_t *)name, (const uint8_t *)AM_ANDROID_EMBEDDED_AOT_NAME, AM_JNI_AOT_NAME_MAX) != 0
#endif
        )) {
        found = &AM_ANDROID_EMBEDDED_AOT_SYMBOL;
    }
#endif
    return found;
}
#endif

static int slot_acquire(jlong handle, AmApp **out_app, uint32_t *out_idx) {
    int64_t idx64 = 0;
    AmApp *app = NULL;
    am_mutex_lock(&g_slots_mu);
    int rc = (int)am_jni_s_slot_op((uint8_t *)g_slots, (int64_t)sizeof(g_slots),
                                   slot_op_code(AM_SLOT_OP_ACQUIRE), (int64_t)handle,
                                   (int64_t)am_jni_current_tid(), &idx64);
    if (rc == AM_OK) app = g_slots[idx64].app;
    am_mutex_unlock(&g_slots_mu);
    if (rc == AM_OK) { *out_app = app; *out_idx = (uint32_t)idx64; }
    return rc;
}

static void slot_release(uint32_t idx) {
    AmApp *to_destroy = NULL;
    am_mutex_lock(&g_slots_mu);
    if (am_jni_s_slot_op((uint8_t *)g_slots, (int64_t)sizeof(g_slots),
                         slot_op_code(AM_SLOT_OP_RELEASE), (int64_t)idx, 0, NULL) == 1) {
        to_destroy = slot_detach(idx);
    }
    am_mutex_unlock(&g_slots_mu);
    if (to_destroy != NULL) am_app_destroy(to_destroy);
}

static jint slot_lifecycle_op(jlong handle, int op) {
    int64_t idx64 = 0;
    AmApp *to_destroy = NULL;
    am_mutex_lock(&g_slots_mu);
    int rc = (int)am_jni_s_slot_op((uint8_t *)g_slots, (int64_t)sizeof(g_slots),
                                   slot_op_code(op), (int64_t)handle,
                                   (int64_t)am_jni_current_tid(), &idx64);
    if (rc == 1) { to_destroy = slot_detach((uint32_t)idx64); rc = AM_OK; }
    am_mutex_unlock(&g_slots_mu);
    if (to_destroy != NULL) am_app_destroy(to_destroy);
    return (jint)rc;
}

#ifdef AM_JNI_HAS_DEV_TAPE
enum { AM_TAPE_OP_STAGE_CLEAR = 0, AM_TAPE_OP_STAGE_PENDING = 1, AM_TAPE_OP_CONSUME_OFF = 2, AM_TAPE_OP_CONSUME_REC = 3 };
static void jni_tape_stage(uint32_t idx, const uint8_t *amev, size_t len, int rc,
                           const AmPatchEnvelope *patch, const AmMeasureEnvelope *measure) {
    AmJniSlot *s = &g_slots[idx];
    if (!s->tape_recording || s->dev_tape == NULL) return;
    bool pending = (rc == AM_STATUS_PATCH_PENDING || rc == AM_STATUS_MEASURE_PENDING);
    uint64_t tok = (rc == AM_STATUS_PATCH_PENDING) ? patch->pending_token
                 : (rc == AM_STATUS_MEASURE_PENDING ? measure->pending_token : 0ULL);
    if (am_jni_s_tape_op((uint8_t *)&s->dev_tape->staged, (int64_t)sizeof(s->dev_tape->staged), amev, (int64_t)len,
                         pending ? AM_TAPE_OP_STAGE_PENDING : AM_TAPE_OP_STAGE_CLEAR, (int64_t)tok) == 0) s->tape_recording = false;
}

static void jni_tape_commit(uint32_t idx, uint64_t token) {
    AmJniSlot *s = &g_slots[idx];
    if (s->dev_tape == NULL) return;
    int64_t plen = am_jni_s_tape_op((uint8_t *)&s->dev_tape->staged, (int64_t)sizeof(s->dev_tape->staged), NULL, 0,
                                    s->tape_recording ? AM_TAPE_OP_CONSUME_REC : AM_TAPE_OP_CONSUME_OFF, (int64_t)token);
    if (plen > 0 && am_dev_tape_record(&s->dev_tape->tape, s->dev_tape->staged.pending, (size_t)plen) != AM_OK) {
        s->tape_recording = false;
    }
}
#endif

/* ========================================================================= */
/* Bounded JNI Copy, Metadata & Universal Staged-Response Rollback Helpers   */
/* ========================================================================= */

static inline jsize jni_arr_len(JNIEnv *env, void *arr) {
    if (arr == NULL) return -1;
    jsize n = (*env)->GetArrayLength(env, arr);
    return (*env)->ExceptionCheck(env) ? -1 : n;
}

static void throw_java_exception(JNIEnv *env, const char *cls_name, const char *msg) {
    if ((*env)->ExceptionCheck(env)) return;
    jclass cls = (*env)->FindClass(env, cls_name);
    if (cls != NULL) {
        if (!(*env)->ExceptionCheck(env)) (*env)->ThrowNew(env, cls, msg);
        (*env)->DeleteLocalRef(env, cls);
    }
}

static int copy_in_bytes_slice(JNIEnv *env, jbyteArray arr, jsize req_len, bool use_full_len,
                               size_t max_bytes, uint8_t *stack_buf, size_t stack_cap,
                               uint8_t **out_buf, size_t *out_len) {
    *out_buf = NULL; *out_len = 0U;
    jsize arr_len = jni_arr_len(env, arr);
    if (arr_len < 0) return AM_ERR_INVALID;
    int64_t len = am_jni_s_check_len(use_full_len ? 1 : 0, (int64_t)arr_len, (int64_t)req_len, (int64_t)max_bytes);
    if (len <= 0) return (len < 0) ? (int)len : AM_OK;
    uint8_t *buf = (stack_buf != NULL && (size_t)len <= stack_cap) ? stack_buf : (uint8_t *)malloc((size_t)len);
    if (buf == NULL) return AM_ERR_OOM;
    (*env)->GetByteArrayRegion(env, arr, 0, (jsize)len, (jbyte *)buf);
    if ((*env)->ExceptionCheck(env)) { if (buf != stack_buf) free(buf); return AM_ERR_INVALID; }
    *out_buf = buf; *out_len = (size_t)len;
    return AM_OK;
}

static inline void free_copied_bytes(uint8_t *buf, uint8_t *stack_buf) {
    if (buf != NULL && buf != stack_buf) free(buf);
}

#ifdef AM_JNI_ALLOW_BYTECODE_LOAD
static int copy_in_bytecode(JNIEnv *env, const AmApp *app, jbyteArray arr, uint8_t **out_buf, size_t *out_len) {
    jsize len = jni_arr_len(env, arr);
    if (len < 0) return AM_ERR_INVALID;
    int64_t vr = am_jni_s_check_len(2, (int64_t)len, (int64_t)app->cfg.bc_max_bytes, 0);
    if (vr < 0) return (int)vr;
    return copy_in_bytes_slice(env, arr, len, false, app->cfg.bc_max_bytes, NULL, 0U, out_buf, out_len);
}
#endif

static bool write_meta_n(JNIEnv *env, jlongArray out_meta, const jlong *vals, jsize expected_len, bool require_full) {
    jsize len = jni_arr_len(env, out_meta);
    if (len <= 0 || (require_full && len < expected_len)) return false;
    (*env)->SetLongArrayRegion(env, out_meta, 0, (len < expected_len) ? len : expected_len, vals);
    return !(*env)->ExceptionCheck(env);
}

static bool write_receipts(JNIEnv *env, jintArray out_receipts, const AmPatchEnvelope *patch) {
    if (patch == NULL || out_receipts == NULL) return true;
    int64_t total_words = am_jni_s_receipts_op(NULL, 0, 0, (const uint8_t *)patch, (int64_t)sizeof(*patch), 3);
    if (total_words <= 0) return total_words == 0;
    if ((patch->consumed_count > 0U && patch->consumed_async == NULL) ||
        (patch->committed_text_rev_count > 0U && patch->committed_text_revs == NULL) ||
        (patch->committed_scroll_ack_count > 0U && patch->committed_scroll_acks == NULL)) return false;
    if (jni_arr_len(env, out_receipts) < (jsize)total_words) return false;
    jint stack_buf[128];
    jint *buf = (total_words > 128) ? (jint *)malloc((size_t)total_words * sizeof(jint)) : stack_buf;
    if (buf == NULL) return false;
    int64_t dlen = total_words * (int64_t)sizeof(jint);
    int64_t off = am_jni_s_receipts_op((uint8_t *)buf, dlen, 0,
        (const uint8_t *)patch->consumed_async, (int64_t)patch->consumed_count * 8, 0);
    if (off >= 0) off = am_jni_s_receipts_op((uint8_t *)buf, dlen, off,
        (const uint8_t *)patch->committed_text_revs, (int64_t)patch->committed_text_rev_count * 8, 1);
    if (off >= 0) off = am_jni_s_receipts_op((uint8_t *)buf, dlen, off,
        (const uint8_t *)patch->committed_scroll_acks, (int64_t)patch->committed_scroll_ack_count * 12, 2);
    bool ok = false;
    if (off == dlen) {
        (*env)->SetIntArrayRegion(env, out_receipts, 0, (jsize)total_words, buf);
        ok = !(*env)->ExceptionCheck(env);
    }
    if (buf != stack_buf) free(buf);
    return ok;
}

/* Copy src[0..len) into caller out_buf when into_mode && cap >= len, else allocate a new byte[]. */
static jbyteArray copy_out_bytes_into(JNIEnv *env, const uint8_t *src, uint32_t len, size_t max_bytes,
                                      jbyteArray out_buf, bool into_mode, bool *used_into) {
    if (used_into != NULL) *used_into = false;
    if (am_jni_s_check_len(4, (int64_t)len, (int64_t)max_bytes, (int64_t)(uintptr_t)src) == 0) return NULL;
    if (into_mode && out_buf != NULL) {
        jsize cap = jni_arr_len(env, out_buf);
        if (cap < 0) return NULL;
        if (cap >= (jsize)len) {
            if (len > 0U) {
                (*env)->SetByteArrayRegion(env, out_buf, 0, (jsize)len, (const jbyte *)src);
                if ((*env)->ExceptionCheck(env)) return NULL;
            }
            if (used_into != NULL) *used_into = true;
            return NULL;
        }
    }
    jbyteArray out = (*env)->NewByteArray(env, (jsize)len);
    if (out == NULL) return NULL;
    if ((*env)->ExceptionCheck(env)) { (*env)->DeleteLocalRef(env, out); return NULL; }
    if (len > 0U) {
        (*env)->SetByteArrayRegion(env, out, 0, (jsize)len, (const jbyte *)src);
        if ((*env)->ExceptionCheck(env)) { (*env)->DeleteLocalRef(env, out); return NULL; }
    }
    return out;
}

static inline jbyteArray copy_out_bytes(JNIEnv *env, const uint8_t *src, uint32_t len, size_t max_bytes) {
    return copy_out_bytes_into(env, src, len, max_bytes, NULL, false, NULL);
}

/* Universal staged-response materializer & rollback guard (TOUCH 5.2). */
static jbyteArray finish_staged_core(JNIEnv *env, AmApp *app, int rc,
                                     const AmPatchEnvelope *patch, const AmMeasureEnvelope *measure,
                                     jlongArray out_meta, jintArray out_receipts,
                                     jbyteArray out_payload, bool into_mode) {
    jsize meta_len = into_mode ? AM_META_EXT_LEN : AM_META_LEN;
    jlong meta[AM_META_EXT_LEN];
    const uint8_t *env_ptr = NULL, *src = NULL;
    int64_t env_sz = 0;
    if (rc == AM_STATUS_PATCH_PENDING && patch != NULL) {
        env_ptr = (const uint8_t *)patch; env_sz = (int64_t)sizeof(*patch); src = patch->patch_bytes;
    } else if (rc == AM_STATUS_MEASURE_PENDING && measure != NULL) {
        env_ptr = (const uint8_t *)measure; env_sz = (int64_t)sizeof(*measure); src = measure->ammq_bytes;
    }
    uint64_t epochs = (app != NULL && env_ptr != NULL)
        ? ((uint64_t)am_app_committed_view_epoch(app) | ((uint64_t)am_app_committed_code_epoch(app) << 32)) : 0ULL;
    int64_t staged = am_jni_s_pack_staged_meta((uint8_t *)meta, (int64_t)sizeof(meta), env_ptr, env_sz,
                                               (int64_t)rc, (int64_t)epochs);
    if (staged == 0) {
        if (!(*env)->ExceptionCheck(env) && out_meta != NULL) (void)write_meta_n(env, out_meta, meta, meta_len, false);
        return NULL;
    }
    uint64_t pending_token = (uint64_t)meta[AM_META_TOKEN];
    uint32_t payload_len = (uint32_t)meta[AM_META_PAYLOAD_LEN];
    const char *err_cls = NULL, *err_msg = NULL;
    if (!write_meta_n(env, out_meta, meta, meta_len, true)) {
        err_cls = "java/lang/IllegalArgumentException"; err_msg = "Invalid outMeta buffer for staged response";
    } else if (rc == AM_STATUS_PATCH_PENDING && !write_receipts(env, out_receipts, patch)) {
        err_cls = "java/lang/IllegalArgumentException"; err_msg = "Invalid outReceipts buffer for staged PATCH_PENDING response";
    } else if (staged != 1) {
        err_cls = "java/lang/OutOfMemoryError"; err_msg = "Staged response payload exceeds cap";
    }
    if (err_cls != NULL) {
        (void)am_app_abort(app, pending_token, AM_ABORT_VALIDATION);
        throw_java_exception(env, err_cls, err_msg);
        return NULL;
    }
    bool used_into = false;
    jbyteArray out = copy_out_bytes_into(env, src, payload_len, AM_PATCH_BUF_BYTES, out_payload, into_mode, &used_into);
    if (out == NULL && !used_into) {
        (void)am_app_abort(app, pending_token, AM_ABORT_VALIDATION);
        throw_java_exception(env, "java/lang/OutOfMemoryError", "Failed to allocate byte[] for staged response");
    }
    return out;
}

/* ========================================================================= */
/* JNI Exports: com.alien.touch.AlienJniBridge                               */
/* ========================================================================= */

static jlong jni_install_app(AmApp *app) {
    if (app == NULL) return 0;
    uint64_t tid = jni_claim_owner();
    if (tid == 0U) { am_app_destroy(app); return 0; }
    am_mutex_lock(&g_slots_mu);
    jlong handle = (jlong)am_jni_s_slot_op((uint8_t *)g_slots, (int64_t)sizeof(g_slots),
                                           slot_op_code(AM_SLOT_OP_INSTALL), (int64_t)(uintptr_t)app,
                                           (int64_t)tid, NULL);
    am_mutex_unlock(&g_slots_mu);
    if (handle == 0) am_app_destroy(app);
    return handle;
}

static const AmSlabConfig *jni_tier_to_cfg(jint tier) {
    static const AmSlabConfig *const k_tiers[4] = { &AM_SLAB_MAX, &AM_SLAB_COMPACT, &AM_SLAB_FEED, &AM_SLAB_WIDGET };
    return k_tiers[am_jni_s_check_args(1, (int64_t)tier, 0, 0, 0)];
}

JNIEXPORT jlong JNICALL Java_com_alien_touch_AlienJniBridge_nativeCreate(JNIEnv *env, jclass cls, jint hostPolicyMask) {
    (void)env; (void)cls; return jni_install_app(am_app_create((uint32_t)hostPolicyMask));
}

JNIEXPORT jlong JNICALL Java_com_alien_touch_AlienJniBridge_nativeCreateWithTier(JNIEnv *env, jclass cls, jint hostPolicyMask, jint tier) {
    (void)env; (void)cls; return jni_install_app(am_app_create_with_config((uint32_t)hostPolicyMask, jni_tier_to_cfg(tier)));
}

JNIEXPORT jlong JNICALL Java_com_alien_touch_AlienJniBridge_nativeCreateWithTierProfile(JNIEnv *env, jclass cls, jint hostPolicyMask, jint tier, jint profile) {
    (void)env; (void)cls;
    uint32_t uprof = (uint32_t)profile, umask = (uint32_t)hostPolicyMask;
    if (am_jni_s_check_args(0, (int64_t)tier, (int64_t)profile,
                            (int64_t)umask, (int64_t)am_profile_cap_mask(uprof)) == 0) return 0;
    return jni_install_app(am_app_create_with_config_profile(uprof, umask, jni_tier_to_cfg(tier)));
}

#ifdef AM_JNI_ALLOW_BYTECODE_LOAD
JNIEXPORT jint JNICALL Java_com_alien_touch_AlienJniBridge_nativeLoadBytecode(JNIEnv *env, jclass cls, jlong handle, jbyteArray ambc) {
    (void)cls;
    AmApp *app = NULL; uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;
    uint8_t *buf = NULL; size_t len = 0U;
    rc = copy_in_bytecode(env, app, ambc, &buf, &len);
    if (rc == AM_OK) rc = am_app_load_bytecode(app, buf, len);
    free(buf); slot_release(idx);
    return (jint)rc;
}
#endif

#ifdef AM_JNI_ALLOW_MUTABLE_AOT_REGISTRY
JNIEXPORT jint JNICALL Java_com_alien_touch_AlienJniBridge_nativeRegisterAot(JNIEnv *env, jclass cls, jlong handle, jstring moduleName) {
    (void)cls;
    AmApp *app = NULL; uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;
    char name_buf[AM_JNI_AOT_NAME_MAX] = {0};
    if (moduleName != NULL) {
        jsize char_len = (*env)->GetStringLength(env, moduleName);
        jsize utf_len = (!(*env)->ExceptionCheck(env) && char_len >= 0 && (size_t)char_len < sizeof(name_buf))
            ? (*env)->GetStringUTFLength(env, moduleName) : -1;
        if ((*env)->ExceptionCheck(env) || utf_len < 0 || (size_t)utf_len >= sizeof(name_buf)) {
            slot_release(idx); return (jint)AM_ERR_INVALID;
        }
        if (char_len > 0) {
            (*env)->GetStringUTFRegion(env, moduleName, 0, char_len, name_buf);
            if ((*env)->ExceptionCheck(env)) { slot_release(idx); return (jint)AM_ERR_INVALID; }
        }
        name_buf[utf_len] = '\0';
    }
    const AmAotVTable *vt = lookup_aot_vtable(name_buf);
    rc = (vt == NULL) ? AM_ERR_INVALID : am_app_register_aot(app, vt);
    slot_release(idx);
    return (jint)rc;
}
#endif

JNIEXPORT jint JNICALL Java_com_alien_touch_AlienJniBridge_nativeBindEmbeddedAot(JNIEnv *env, jclass cls, jlong handle) {
    (void)env; (void)cls;
    AmApp *app = NULL; uint32_t idx = 0U;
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

#if !defined(ALIEN_TOUCH_RELEASE) && defined(AM_JNI_ALLOW_BYTECODE_LOAD)
static jbyteArray jni_hot_reload_common(JNIEnv *env, jlong handle, jbyteArray ambc, jbyteArray optViewportAmev,
                                        int mode, jint flags, jlongArray outMeta, jintArray outReceipts) {
    AmApp *app = NULL; uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return finish_staged_core(env, NULL, rc, NULL, NULL, outMeta, outReceipts, NULL, false);
    if (mode == 0 && am_app_profile(app) == AM_PROFILE_WAVE3_V1) {
        jbyteArray res = finish_staged_core(env, app, AM_ERR_INVALID, NULL, NULL, outMeta, outReceipts, NULL, false);
        slot_release(idx); return res;
    }
    uint8_t *bc_buf = NULL, *vp_buf = NULL, vp_stack[AM_JNI_STACK_COPY_BYTES];
    size_t bc_len = 0U, vp_len = 0U;
    AmPatchEnvelope patch; AmMeasureEnvelope measure; AmLiveReloadReport rep;
    rc = copy_in_bytecode(env, app, ambc, &bc_buf, &bc_len);
    if (rc == AM_OK && optViewportAmev != NULL) {
        rc = copy_in_bytes_slice(env, optViewportAmev, 0, true, AM_EVENT_BUF_MAX_BYTES, vp_stack, sizeof(vp_stack), &vp_buf, &vp_len);
    }
    if (rc == AM_OK) {
        if (mode == 0) rc = am_app_hot_reload(app, bc_buf, bc_len, vp_buf, vp_len, &patch, &measure);
        else if (mode == 1) rc = am_app_hot_reload_diff(app, bc_buf, bc_len, vp_buf, vp_len, &patch, &measure);
        else { am_memset(&rep, 0, sizeof(rep)); rc = am_app_hot_reload_live(app, bc_buf, bc_len, vp_buf, vp_len, (uint32_t)flags, &patch, &measure, &rep); }
    }
    free_copied_bytes(vp_buf, vp_stack); free(bc_buf);
    jbyteArray result = finish_staged_core(env, app, rc, &patch, &measure, outMeta, outReceipts, NULL, false);
    slot_release(idx);
    return result;
}

JNIEXPORT jbyteArray JNICALL Java_com_alien_touch_AlienJniBridge_nativeHotReload(JNIEnv *env, jclass cls, jlong h, jbyteArray bc, jbyteArray vp, jlongArray om, jintArray or_) {
    (void)cls; return jni_hot_reload_common(env, h, bc, vp, 0, 0, om, or_);
}
JNIEXPORT jbyteArray JNICALL Java_com_alien_touch_AlienJniBridge_nativeHotReloadDiff(JNIEnv *env, jclass cls, jlong h, jbyteArray bc, jbyteArray vp, jlongArray om, jintArray or_) {
    (void)cls; return jni_hot_reload_common(env, h, bc, vp, 1, 0, om, or_);
}
JNIEXPORT jbyteArray JNICALL Java_com_alien_touch_AlienJniBridge_nativeHotReloadLive(JNIEnv *env, jclass cls, jlong h, jbyteArray bc, jbyteArray vp, jint fl, jlongArray om, jintArray or_) {
    (void)cls; return jni_hot_reload_common(env, h, bc, vp, 2, fl, om, or_);
}

JNIEXPORT jbyteArray JNICALL Java_com_alien_touch_AlienJniBridge_nativeApplyDeltaAmdp(JNIEnv *env, jclass cls, jbyteArray baseAmbc, jbyteArray amdp) {
    (void)cls;
    if (baseAmbc == NULL || amdp == NULL) return NULL;
    int64_t cap = am_jni_s_check_len(3, (int64_t)jni_arr_len(env, baseAmbc), (int64_t)jni_arr_len(env, amdp), (int64_t)AM_BC_MAX_BYTES);
    if (cap <= 0) return NULL;
    uint8_t *b = NULL, *d = NULL; size_t blen = 0U, dlen = 0U; jbyteArray ret = NULL;
    if (copy_in_bytes_slice(env, baseAmbc, 0, true, AM_BC_MAX_BYTES, NULL, 0U, &b, &blen) == AM_OK &&
        copy_in_bytes_slice(env, amdp, 0, true, AM_BC_MAX_BYTES, NULL, 0U, &d, &dlen) == AM_OK) {
        uint8_t *out = (uint8_t *)malloc((size_t)cap);
        if (out != NULL) {
            size_t out_len = 0U;
            if (am_bc_apply_delta(b, blen, d, dlen, out, (size_t)cap, &out_len) == AM_OK && out_len <= (size_t)cap) {
                ret = copy_out_bytes(env, out, (uint32_t)out_len, AM_BC_MAX_BYTES);
            }
            free(out);
        }
    }
    free(b); free(d);
    return ret;
}

JNIEXPORT jint JNICALL Java_com_alien_touch_AlienJniBridge_nativeTapeStart(JNIEnv *env, jclass cls, jlong handle) {
    (void)env; (void)cls;
    AmApp *app = NULL; uint32_t idx = 0U;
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

JNIEXPORT jint JNICALL Java_com_alien_touch_AlienJniBridge_nativeTapeStop(JNIEnv *env, jclass cls, jlong handle) {
    (void)env; (void)cls;
    AmApp *app = NULL; uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;
    g_slots[idx].tape_recording = false;
    if (g_slots[idx].dev_tape != NULL) g_slots[idx].dev_tape->staged.pending_len = 0U;
    slot_release(idx);
    return (jint)AM_OK;
}

JNIEXPORT jint JNICALL Java_com_alien_touch_AlienJniBridge_nativeTapeCount(JNIEnv *env, jclass cls, jlong handle) {
    (void)env; (void)cls;
    AmApp *app = NULL; uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;
    jint n = (g_slots[idx].dev_tape != NULL) ? (jint)g_slots[idx].dev_tape->tape.turn_count : 0;
    slot_release(idx);
    return n;
}

JNIEXPORT jbyteArray JNICALL Java_com_alien_touch_AlienJniBridge_nativeTapeReplayReload(JNIEnv *env, jclass cls, jlong handle, jbyteArray ambc, jint flags, jlongArray outMeta, jintArray outReceipts) {
    (void)cls;
    AmApp *app = NULL; uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return finish_staged_core(env, NULL, rc, NULL, NULL, outMeta, outReceipts, NULL, false);
    AmJniDevTape *t = g_slots[idx].dev_tape;
    uint8_t *bc_buf = NULL; size_t bc_len = 0U;
    AmPatchEnvelope patch = {0}; AmMeasureEnvelope measure = {0}; AmTapeReplayReport rep;
    rc = (t != NULL && t->tape.has_ckpt) ? copy_in_bytecode(env, app, ambc, &bc_buf, &bc_len) : AM_ERR_INVALID;
    if (rc == AM_OK) {
        t->staged.pending_len = 0U;
        rc = am_dev_tape_replay_reload(app, &t->tape, bc_buf, bc_len, (uint32_t)flags, &patch, &measure, &rep);
    }
    free(bc_buf);
    jbyteArray result = finish_staged_core(env, app, rc, &patch, &measure, outMeta, outReceipts, NULL, false);
    slot_release(idx);
    return result;
}
#endif

static jbyteArray jni_step_common(JNIEnv *env, jlong handle, jbyteArray amev, jsize req_len, bool use_full,
                                  jlongArray outMeta, jintArray outReceipts, jbyteArray outPayload, bool into_mode) {
    AmApp *app = NULL; uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return finish_staged_core(env, NULL, rc, NULL, NULL, outMeta, outReceipts, outPayload, into_mode);
    uint8_t stack_buf[AM_JNI_STACK_COPY_BYTES], *buf = NULL; size_t len = 0U;
    AmPatchEnvelope patch; AmMeasureEnvelope measure;
    rc = copy_in_bytes_slice(env, amev, req_len, use_full, AM_EVENT_BUF_MAX_BYTES, stack_buf, sizeof(stack_buf), &buf, &len);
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

JNIEXPORT jbyteArray JNICALL Java_com_alien_touch_AlienJniBridge_nativeStep(JNIEnv *env, jclass cls, jlong h, jbyteArray ev, jlongArray om, jintArray or_) {
    (void)cls; return jni_step_common(env, h, ev, 0, true, om, or_, NULL, false);
}
JNIEXPORT jbyteArray JNICALL Java_com_alien_touch_AlienJniBridge_nativeStepInto(JNIEnv *env, jclass cls, jlong h, jbyteArray ev, jint n, jlongArray om, jintArray or_, jbyteArray op) {
    (void)cls; return jni_step_common(env, h, ev, (jsize)n, false, om, or_, op, true);
}

static jbyteArray jni_measures_common(JNIEnv *env, jlong handle, jlong token, jbyteArray ammr, jsize req_len, bool use_full,
                                      jlongArray outMeta, jintArray outReceipts, jbyteArray outPayload, bool into_mode) {
    AmApp *app = NULL; uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return finish_staged_core(env, NULL, rc, NULL, NULL, outMeta, outReceipts, outPayload, into_mode);
    uint8_t stack_buf[AM_JNI_AMMR_MAX_BYTES], *buf = NULL; size_t len = 0U;
    AmPatchEnvelope patch; AmMeasureEnvelope measure;
    rc = copy_in_bytes_slice(env, ammr, req_len, use_full, sizeof(stack_buf), stack_buf, sizeof(stack_buf), &buf, &len);
    if (rc == AM_OK) rc = am_app_provide_measures(app, (uint64_t)token, buf, len, &patch, &measure);
    free_copied_bytes(buf, stack_buf);
    jbyteArray result = finish_staged_core(env, app, rc, &patch, &measure, outMeta, outReceipts, outPayload, into_mode);
    slot_release(idx);
    return result;
}

JNIEXPORT jbyteArray JNICALL Java_com_alien_touch_AlienJniBridge_nativeProvideMeasures(JNIEnv *env, jclass cls, jlong h, jlong tok, jbyteArray mr, jlongArray om, jintArray or_) {
    (void)cls; return jni_measures_common(env, h, tok, mr, 0, true, om, or_, NULL, false);
}
JNIEXPORT jbyteArray JNICALL Java_com_alien_touch_AlienJniBridge_nativeProvideMeasuresInto(JNIEnv *env, jclass cls, jlong h, jlong tok, jbyteArray mr, jint n, jlongArray om, jintArray or_, jbyteArray op) {
    (void)cls; return jni_measures_common(env, h, tok, mr, (jsize)n, false, om, or_, op, true);
}

JNIEXPORT jbyteArray JNICALL Java_com_alien_touch_AlienJniBridge_nativeEmitRecoveryReset(JNIEnv *env, jclass cls, jlong handle, jlongArray outMeta, jintArray outReceipts) {
    (void)cls;
    AmApp *app = NULL; uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return finish_staged_core(env, NULL, rc, NULL, NULL, outMeta, outReceipts, NULL, false);
    AmPatchEnvelope patch;
    rc = am_app_emit_recovery_reset(app, &patch);
    jbyteArray result = finish_staged_core(env, app, rc, &patch, NULL, outMeta, outReceipts, NULL, false);
    slot_release(idx);
    return result;
}

JNIEXPORT jint JNICALL Java_com_alien_touch_AlienJniBridge_nativeCommit(JNIEnv *env, jclass cls, jlong handle, jlong token) {
    (void)env; (void)cls;
    AmApp *app = NULL; uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;
    rc = am_app_commit(app, (uint64_t)token);
#ifdef AM_JNI_HAS_DEV_TAPE
    if (rc == AM_OK) jni_tape_commit(idx, (uint64_t)token);
#endif
    slot_release(idx);
    return (jint)rc;
}

JNIEXPORT jbyteArray JNICALL Java_com_alien_touch_AlienJniBridge_nativeReadEffects(JNIEnv *env, jclass cls, jlong handle) {
    (void)cls;
    AmApp *app = NULL; uint32_t idx = 0U;
    if (slot_acquire(handle, &app, &idx) != AM_OK) return NULL;
    const uint8_t *buf = NULL; uint32_t len = 0U;
    jbyteArray out = (am_app_read_effects(app, &buf, &len) == AM_OK) ? copy_out_bytes(env, buf, len, AM_EFFECT_BUF_BYTES) : NULL;
    slot_release(idx);
    return out;
}

JNIEXPORT jbyteArray JNICALL Java_com_alien_touch_AlienJniBridge_nativeReadEffectsInto(JNIEnv *env, jclass cls, jlong handle, jbyteArray outBuf, jintArray outLen) {
    (void)cls;
    if (jni_arr_len(env, outLen) < 1) {
        throw_java_exception(env, "java/lang/IllegalArgumentException", "outLen must be a non-null int[1+]");
        return NULL;
    }
    jint zero = 0;
    (*env)->SetIntArrayRegion(env, outLen, 0, 1, &zero);
    if ((*env)->ExceptionCheck(env)) return NULL;
    AmApp *app = NULL; uint32_t idx = 0U;
    if (slot_acquire(handle, &app, &idx) != AM_OK) return NULL;
    const uint8_t *buf = NULL; uint32_t len = 0U; jbyteArray out = NULL;
    if (am_app_read_effects(app, &buf, &len) == AM_OK && len > 0U) {
        bool used_into = false;
        out = copy_out_bytes_into(env, buf, len, AM_EFFECT_BUF_BYTES, outBuf, true, &used_into);
        if ((used_into || out != NULL) && !(*env)->ExceptionCheck(env)) {
            jint jlen = (jint)len;
            (*env)->SetIntArrayRegion(env, outLen, 0, 1, &jlen);
            if ((*env)->ExceptionCheck(env) && out != NULL) { (*env)->DeleteLocalRef(env, out); out = NULL; }
        }
    }
    slot_release(idx);
    return out;
}

JNIEXPORT jint JNICALL Java_com_alien_touch_AlienJniBridge_nativeAckEffects(JNIEnv *env, jclass cls, jlong handle) {
    (void)env; (void)cls;
    AmApp *app = NULL; uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;
    rc = am_app_ack_effects(app);
    slot_release(idx);
    return (jint)rc;
}

JNIEXPORT jint JNICALL Java_com_alien_touch_AlienJniBridge_nativeAbort(JNIEnv *env, jclass cls, jlong handle, jlong token, jint reason) {
    (void)env; (void)cls;
    AmApp *app = NULL; uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;
    rc = am_app_abort(app, (uint64_t)token, (reason == (jint)AM_ABORT_HOST_RESET) ? AM_ABORT_HOST_RESET : AM_ABORT_VALIDATION);
    slot_release(idx);
    return (jint)rc;
}

JNIEXPORT jint JNICALL Java_com_alien_touch_AlienJniBridge_nativeDestroy(JNIEnv *env, jclass cls, jlong handle) {
    (void)env; (void)cls; return slot_lifecycle_op(handle, AM_SLOT_OP_DESTROY);
}

JNIEXPORT jint JNICALL Java_com_alien_touch_AlienJniBridge_nativeSetApplyInProgress(JNIEnv *env, jclass cls, jlong handle, jboolean inProgress) {
    (void)env; (void)cls;
    return slot_lifecycle_op(handle, (inProgress == JNI_TRUE) ? AM_SLOT_OP_SET_APPLY_ON : AM_SLOT_OP_SET_APPLY_OFF);
}

JNIEXPORT jint JNICALL Java_com_alien_touch_AlienJniBridge_nativeFinishApplyAndCommit(JNIEnv *env, jclass cls, jlong handle, jlong token) {
    (void)env; (void)cls;
    int64_t idx64 = 0; AmApp *app = NULL, *to_destroy = NULL;
    am_mutex_lock(&g_slots_mu);
    int rc = (int)am_jni_s_slot_op((uint8_t *)g_slots, (int64_t)sizeof(g_slots),
                                   slot_op_code(AM_SLOT_OP_FINISH_APPLY), (int64_t)handle,
                                   (int64_t)am_jni_current_tid(), &idx64);
    if (rc == 1) to_destroy = slot_detach((uint32_t)idx64);
    else if (rc == AM_OK) app = g_slots[idx64].app;
    am_mutex_unlock(&g_slots_mu);
    if (to_destroy != NULL) { am_app_destroy(to_destroy); return (jint)AM_OK; }
    if (rc != AM_OK) return (jint)rc;
    rc = am_app_commit(app, (uint64_t)token);
#ifdef AM_JNI_HAS_DEV_TAPE
    if (rc == AM_OK) jni_tape_commit((uint32_t)idx64, (uint64_t)token);
#endif
    if (rc == AM_OK) {
        const uint8_t *ebuf = NULL; uint32_t elen = 0U;
        if (am_app_read_effects(app, &ebuf, &elen) == AM_OK && elen > 0U) rc = 1;
    }
    slot_release((uint32_t)idx64);
    return (jint)rc;
}

static jlong jni_query_u32(jlong handle, uint32_t (*fn)(const AmApp *)) {
    AmApp *app = NULL; uint32_t idx = 0U;
    if (slot_acquire(handle, &app, &idx) != AM_OK) return -1;
    jlong v = (jlong)fn(app);
    slot_release(idx);
    return v;
}

JNIEXPORT jlong JNICALL Java_com_alien_touch_AlienJniBridge_nativeCommittedViewEpoch(JNIEnv *e, jclass c, jlong h) { (void)e; (void)c; return jni_query_u32(h, am_app_committed_view_epoch); }
JNIEXPORT jlong JNICALL Java_com_alien_touch_AlienJniBridge_nativeCommittedFrameSeq(JNIEnv *e, jclass c, jlong h)  { (void)e; (void)c; return jni_query_u32(h, am_app_committed_frame_seq); }
JNIEXPORT jlong JNICALL Java_com_alien_touch_AlienJniBridge_nativeCommittedCodeEpoch(JNIEnv *e, jclass c, jlong h) { (void)e; (void)c; return jni_query_u32(h, am_app_committed_code_epoch); }
JNIEXPORT jint  JNICALL Java_com_alien_touch_AlienJniBridge_nativeCommittedProfile(JNIEnv *e, jclass c, jlong h)   { (void)e; (void)c; return (jint)jni_query_u32(h, am_app_profile); }

JNIEXPORT jboolean JNICALL Java_com_alien_touch_AlienJniBridge_nativeIsReleaseBuild(JNIEnv *e, jclass c) {
    (void)e; (void)c;
#ifdef ALIEN_TOUCH_RELEASE
    return JNI_TRUE;
#else
    return JNI_FALSE;
#endif
}

JNIEXPORT jboolean JNICALL Java_com_alien_touch_AlienJniBridge_nativeHasEmbeddedAot(JNIEnv *e, jclass c) {
    (void)e; (void)c;
#ifdef AM_JNI_HAS_EMBED_AOT
    return JNI_TRUE;
#else
    return JNI_FALSE;
#endif
}

#include "am_jni_v2_prim.h"

/* Zero-code ELF .hidden directives keep unreferenced single-.text leaves out of .dynsym with 0 runtime stubs. */
#if defined(__ELF__) && (defined(__GNUC__) || defined(__clang__))
#if !defined(AM_JNI_HAS_DEV_TAPE)
__asm__(".hidden am_jni_s_tape_op\n");
#endif
#if !defined(AM_JNI_ALLOW_MUTABLE_AOT_REGISTRY)
__asm__(".hidden am_jni_s_aot_op\n.hidden am_jni_s_cstr_eq\n");
#elif !defined(AM_JNI_HAS_EMBED_AOT)
__asm__(".hidden am_jni_s_cstr_eq\n");
#endif
#endif
