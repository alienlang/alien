/* ext/touch/android/am_jni_bridge.c -- Bounded TOUCH 5.2 JNI bridge for AlienTouch Android Host.
 * Thin JNI (*env)->... + mutex + malloc/free boundary; pure freestanding slot-table, handle,
 * owner-thread, AOT-registry, tape-staging, metadata/receipt packing & validation live in
 * `lib/touch/am_jni_leaf_s.aln` (Typed Alien-S, `--alien-s --hidden`). */

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#if defined(ALIEN_TOUCH_ANDROID_SHIM)
/* Compile-only shim for off-NDK cross-object checks. Not ABI-compatible with ART. */
void *malloc(size_t); void *calloc(size_t, size_t); void free(void *);
typedef int8_t jbyte; typedef int32_t jint; typedef int64_t jlong; typedef double jdouble;
typedef int32_t jsize; typedef uint8_t jboolean;
typedef void *jobject, *jclass, *jstring, *jbyteArray, *jintArray, *jlongArray;
#define JNIEXPORT __attribute__((visibility("default")))
#define JNICALL
#define JNI_TRUE 1
#define JNI_FALSE 0
struct JNINativeInterface_ {
  jclass (*FindClass)(void *, const char *);
  jint (*ThrowNew)(void *, jclass, const char *);
  jboolean (*ExceptionCheck)(void *);
  void (*DeleteLocalRef)(void *, jobject);
  jsize (*GetStringLength)(void *, jstring);
  jsize (*GetStringUTFLength)(void *, jstring);
  void (*GetStringUTFRegion)(void *, jstring, jsize, jsize, char *);
  jsize (*GetArrayLength)(void *, void *);
  void (*GetByteArrayRegion)(void *, jbyteArray, jsize, jsize, jbyte *);
  jbyteArray (*NewByteArray)(void *, jsize);
  void (*SetByteArrayRegion)(void *, jbyteArray, jsize, jsize, const jbyte *);
  void (*SetIntArrayRegion)(void *, jintArray, jsize, jsize, const jint *);
  void (*SetLongArrayRegion)(void *, jlongArray, jsize, jsize, const jlong *);
  void (*GetLongArrayRegion)(void *, jlongArray, jsize, jsize, jlong *);
};
typedef const struct JNINativeInterface_ *JNIEnv;
typedef int am_mutex_t;
#define AM_MUTEX_INIT 0
static inline void am_mutex_lock(am_mutex_t *m) { (void)m; }
static inline void am_mutex_unlock(am_mutex_t *m) { (void)m; }
#else
#include <jni.h>
#include <pthread.h>
#include <stdlib.h>
typedef pthread_mutex_t am_mutex_t;
#define AM_MUTEX_INIT PTHREAD_MUTEX_INITIALIZER
static inline void am_mutex_lock(am_mutex_t *m) { (void)pthread_mutex_lock(m); }
static inline void am_mutex_unlock(am_mutex_t *m) { (void)pthread_mutex_unlock(m); }
#endif

#include "am_aot_rt.h"
#include "am_runtime.h"
#include "am_anim.h"
#include "am_primitives.h"
#include "am_ambp_stream.h"
#include "am_layout_v2.h"
#include "am_jni_leaf_s.h"

#define AM_JNI_MAX_SLOTS 64U
#define AM_JNI_MAX_GEN 0x7FFFFFFFU
#define AM_JNI_MAX_AOT_ENTRIES 16U
#define AM_JNI_AOT_NAME_MAX 128U
#define AM_JNI_STACK_COPY_BYTES 4096U
#define AM_JNI_AMMR_MAX_BYTES (AM_AMMR_HDR_SIZE + 12U * AM_MAX_MEASURE_BATCH)
#define JNI_FN(name) JNIEXPORT jint JNICALL Java_com_alien_touch_AlienJniBridge_##name
#define JNI_FN_T(ret, name) JNIEXPORT ret JNICALL Java_com_alien_touch_AlienJniBridge_##name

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
typedef struct { uint64_t pending_token; uint32_t pending_len; uint8_t pending[AM_DEV_TAPE_BUF_BYTES]; } AmJniPendingTurn;
typedef struct { AmDevTape tape; AmJniPendingTurn staged; } AmJniDevTape;
#endif

typedef struct {
  bool in_use, busy, apply_in_progress, deferred_destroy;
  uint32_t gen; uint64_t owner_tid; AmApp *app; AmAnimEngine *anim;
  AmAmbsHostGate *ambs_gate; uint8_t *ambs_buf; AmVarList varlist;
  int32_t *varlist_heights; int64_t *varlist_bit; bool varlist_inited;
#ifdef AM_JNI_HAS_DEV_TAPE
  AmJniDevTape *dev_tape; bool tape_recording;
#endif
} AmJniSlot;

static am_mutex_t g_slots_mu = AM_MUTEX_INIT;
static AmJniSlot g_slots[AM_JNI_MAX_SLOTS];

#ifdef AM_JNI_ALLOW_MUTABLE_AOT_REGISTRY
typedef struct { bool in_use; char name[AM_JNI_AOT_NAME_MAX]; const AmAotVTable *vtable; } AmJniAotEntry;
static AmJniAotEntry g_aot_entries[AM_JNI_MAX_AOT_ENTRIES];
#endif

/* Compile-time ABI pinning for all structs, fields, enums, and constants mirrored in lib/touch/am_jni_leaf_s.aln. */
#define AM_JNI_FSZ(T, f) sizeof(((const T *)0)->f)
#define AM_JNI_U32(T, f) _Generic((((const T *)0)->f), uint32_t: 1, default: 0)
#define AM_JNI_I64(T, f) _Generic((((const T *)0)->f), int64_t: 1, default: 0)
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
               sizeof(AmPrimSection) == 24U && offsetof(AmPrimSection, id) == 0U && AM_JNI_FSZ(AmPrimSection, id) == 8U && AM_JNI_I64(AmPrimSection, id) &&
               offsetof(AmPrimSection, top) == 8U && AM_JNI_FSZ(AmPrimSection, top) == 8U && AM_JNI_I64(AmPrimSection, top) &&
               offsetof(AmPrimSection, height) == 16U && AM_JNI_FSZ(AmPrimSection, height) == 8U && AM_JNI_I64(AmPrimSection, height) &&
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
static AmApp *slot_detach(uint32_t idx) {
  AmJniSlot *s = &g_slots[idx]; AmApp *app = s->app;
  free(s->anim); free(s->ambs_gate); free(s->ambs_buf); free(s->varlist_heights); free(s->varlist_bit);
#ifdef AM_JNI_HAS_DEV_TAPE
  free(s->dev_tape);
#endif
  (void)am_jni_s_slot_op((uint8_t *)g_slots, (int64_t)sizeof(g_slots), slot_op_code(AM_SLOT_OP_RESET), (int64_t)idx, 0, NULL);
  return app;
}

#if !defined(ALIEN_TOUCH_ANDROID_SHIM)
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
  if (!g_thread_owner) { am_mutex_lock(&g_slots_mu); if (g_last_owner != UINT64_MAX) g_thread_owner = ++g_last_owner; am_mutex_unlock(&g_slots_mu); }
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
JNIEXPORT int JNICALL am_jni_register_aot_vtable(const char *name, const AmAotVTable *vtable) {
  am_mutex_lock(&g_slots_mu);
  int rc = (int)am_jni_s_aot_op((uint8_t *)g_aot_entries, (int64_t)sizeof(g_aot_entries), (const uint8_t *)name, (int64_t)(uintptr_t)vtable, 1);
  am_mutex_unlock(&g_slots_mu); return rc;
}
static const AmAotVTable *lookup_aot_vtable(const char *name) {
  am_mutex_lock(&g_slots_mu);
  const AmAotVTable *found = (const AmAotVTable *)(uintptr_t)am_jni_s_aot_op((uint8_t *)g_aot_entries, (int64_t)sizeof(g_aot_entries), (const uint8_t *)name, 0, 0);
  am_mutex_unlock(&g_slots_mu);
#ifdef AM_JNI_HAS_EMBED_AOT
#ifdef AM_ANDROID_EMBEDDED_AOT_NAME
  const uint8_t *en = (const uint8_t *)AM_ANDROID_EMBEDDED_AOT_NAME;
#else
  const uint8_t *en = NULL;
#endif
  if (!found && am_jni_s_aot_match((const uint8_t *)name, en)) found = &AM_ANDROID_EMBEDDED_AOT_SYMBOL;
#endif
  return found;
}
#endif

static int slot_acquire(jlong handle, AmApp **out_app, uint32_t *out_idx) {
  int64_t idx64 = 0; AmApp *app = NULL; am_mutex_lock(&g_slots_mu);
  int rc = (int)am_jni_s_slot_op((uint8_t *)g_slots, (int64_t)sizeof(g_slots), slot_op_code(AM_SLOT_OP_ACQUIRE), (int64_t)handle, (int64_t)am_jni_current_tid(), &idx64);
  if (rc == AM_OK) app = g_slots[idx64].app;
  am_mutex_unlock(&g_slots_mu);
  if (rc == AM_OK) { *out_app = app; *out_idx = (uint32_t)idx64; }
  return rc;
}
static void slot_release(uint32_t idx) {
  AmApp *td = NULL; am_mutex_lock(&g_slots_mu);
  if (am_jni_s_slot_op((uint8_t *)g_slots, (int64_t)sizeof(g_slots), slot_op_code(AM_SLOT_OP_RELEASE), (int64_t)idx, 0, NULL) == 1) td = slot_detach(idx);
  am_mutex_unlock(&g_slots_mu); if (td) am_app_destroy(td);
}
static jint slot_lifecycle_op(jlong handle, int op) {
  int64_t idx64 = 0; AmApp *td = NULL; am_mutex_lock(&g_slots_mu);
  int rc = (int)am_jni_s_slot_op((uint8_t *)g_slots, (int64_t)sizeof(g_slots), slot_op_code(op), (int64_t)handle, (int64_t)am_jni_current_tid(), &idx64);
  if (rc == 1) { td = slot_detach((uint32_t)idx64); rc = AM_OK; }
  am_mutex_unlock(&g_slots_mu); if (td) am_app_destroy(td); return (jint)rc;
}

#ifdef AM_JNI_HAS_DEV_TAPE
enum { AM_TAPE_OP_STAGE_CLEAR = 0, AM_TAPE_OP_STAGE_PENDING = 1, AM_TAPE_OP_CONSUME_OFF = 2, AM_TAPE_OP_CONSUME_REC = 3 };
static void jni_tape_stage(uint32_t idx, const uint8_t *amev, size_t len, int rc, const AmPatchEnvelope *p, const AmMeasureEnvelope *m) {
  AmJniSlot *s = &g_slots[idx]; if (!s->tape_recording || !s->dev_tape) return;
  bool pend = (rc == AM_STATUS_PATCH_PENDING || rc == AM_STATUS_MEASURE_PENDING);
  uint64_t tok = (rc == AM_STATUS_PATCH_PENDING) ? p->pending_token : (rc == AM_STATUS_MEASURE_PENDING ? m->pending_token : 0ULL);
  if (!am_jni_s_tape_op((uint8_t *)&s->dev_tape->staged, (int64_t)sizeof(s->dev_tape->staged), amev, (int64_t)len,
                        pend ? AM_TAPE_OP_STAGE_PENDING : AM_TAPE_OP_STAGE_CLEAR, (int64_t)tok)) s->tape_recording = false;
}
static void jni_tape_commit(uint32_t idx, uint64_t token) {
  AmJniSlot *s = &g_slots[idx]; if (!s->dev_tape) return;
  int64_t n = am_jni_s_tape_op((uint8_t *)&s->dev_tape->staged, (int64_t)sizeof(s->dev_tape->staged), NULL, 0,
                               s->tape_recording ? AM_TAPE_OP_CONSUME_REC : AM_TAPE_OP_CONSUME_OFF, (int64_t)token);
  if (n > 0 && am_dev_tape_record(&s->dev_tape->tape, s->dev_tape->staged.pending, (size_t)n) != AM_OK) s->tape_recording = false;
}
#endif

static inline jsize jni_arr_len(JNIEnv *env, void *arr) {
  if (!arr) return -1;
  jsize n = (*env)->GetArrayLength(env, arr);
  return (*env)->ExceptionCheck(env) ? -1 : n;
}
static void throw_java_exception(JNIEnv *env, const char *cls_name, const char *msg) {
  if ((*env)->ExceptionCheck(env)) return;
  jclass cls = (*env)->FindClass(env, cls_name);
  if (cls) { if (!(*env)->ExceptionCheck(env)) (*env)->ThrowNew(env, cls, msg); (*env)->DeleteLocalRef(env, cls); }
}
static int copy_in_bytes_slice(JNIEnv *env, jbyteArray arr, jsize req_len, bool full, size_t max_b,
                               uint8_t *sbuf, size_t scap, uint8_t **out_buf, size_t *out_len) {
  *out_buf = NULL; *out_len = 0U;
  jsize alen = jni_arr_len(env, arr); if (alen < 0) return AM_ERR_INVALID;
  int64_t len = am_jni_s_check_len(full ? 1 : 0, (int64_t)alen, (int64_t)req_len, (int64_t)max_b);
  if (len <= 0) return (len < 0) ? (int)len : AM_OK;
  uint8_t *buf = (sbuf && (size_t)len <= scap) ? sbuf : (uint8_t *)malloc((size_t)len);
  if (!buf) return AM_ERR_OOM;
  (*env)->GetByteArrayRegion(env, arr, 0, (jsize)len, (jbyte *)buf);
  if ((*env)->ExceptionCheck(env)) { if (buf != sbuf) free(buf); return AM_ERR_INVALID; }
  *out_buf = buf; *out_len = (size_t)len; return AM_OK;
}
static inline void free_copied_bytes(uint8_t *buf, uint8_t *sbuf) { if (buf && buf != sbuf) free(buf); }
#ifdef AM_JNI_ALLOW_BYTECODE_LOAD
static int copy_in_bytecode(JNIEnv *env, const AmApp *app, jbyteArray arr, uint8_t **ob, size_t *ol) {
  jsize len = jni_arr_len(env, arr); if (len < 0) return AM_ERR_INVALID;
  int64_t vr = am_jni_s_check_len(2, (int64_t)len, (int64_t)app->cfg.bc_max_bytes, 0);
  return vr < 0 ? (int)vr : copy_in_bytes_slice(env, arr, len, false, app->cfg.bc_max_bytes, NULL, 0U, ob, ol);
}
#endif
static bool write_meta_n(JNIEnv *env, jlongArray om, const jlong *vals, jsize exp, bool req_full) {
  jsize len = jni_arr_len(env, om);
  if (len <= 0 || (req_full && len < exp)) return false;
  (*env)->SetLongArrayRegion(env, om, 0, (len < exp) ? len : exp, vals);
  return !(*env)->ExceptionCheck(env);
}
static bool write_receipts(JNIEnv *env, jintArray out_r, const AmPatchEnvelope *p) {
  if (!p || !out_r) return true;
  int64_t tw = am_jni_s_receipts_op(NULL, 0, 0, (const uint8_t *)p, (int64_t)sizeof(*p), 3);
  if (tw <= 0) return tw == 0;
  if (jni_arr_len(env, out_r) < (jsize)tw) return false;
  jint sb[128], *buf = (tw > 128) ? (jint *)malloc((size_t)tw * sizeof(jint)) : sb;
  if (!buf) return false;
  int64_t dlen = tw * (int64_t)sizeof(jint);
  int64_t off = am_jni_s_receipts_op((uint8_t *)buf, dlen, 0, (const uint8_t *)p->consumed_async, (int64_t)p->consumed_count * 8, 0);
  if (off >= 0) off = am_jni_s_receipts_op((uint8_t *)buf, dlen, off, (const uint8_t *)p->committed_text_revs, (int64_t)p->committed_text_rev_count * 8, 1);
  if (off >= 0) off = am_jni_s_receipts_op((uint8_t *)buf, dlen, off, (const uint8_t *)p->committed_scroll_acks, (int64_t)p->committed_scroll_ack_count * 12, 2);
  bool ok = (off == dlen) && ((*env)->SetIntArrayRegion(env, out_r, 0, (jsize)tw, buf), !(*env)->ExceptionCheck(env));
  if (buf != sb) free(buf);
  return ok;
}
static jbyteArray copy_out_bytes_into(JNIEnv *env, const uint8_t *src, uint32_t len, size_t max_b,
                                      jbyteArray out_buf, bool into, bool *used_into) {
  if (used_into) *used_into = false;
  if (!am_jni_s_check_len(4, (int64_t)len, (int64_t)max_b, (int64_t)(uintptr_t)src)) return NULL;
  if (into && out_buf) {
    jsize cap = jni_arr_len(env, out_buf); if (cap < 0) return NULL;
    if (cap >= (jsize)len) {
      if (len) { (*env)->SetByteArrayRegion(env, out_buf, 0, (jsize)len, (const jbyte *)src); if ((*env)->ExceptionCheck(env)) return NULL; }
      if (used_into) *used_into = true;
      return NULL;
    }
  }
  jbyteArray out = (*env)->NewByteArray(env, (jsize)len);
  if (!out) return NULL;
  if ((*env)->ExceptionCheck(env)) { (*env)->DeleteLocalRef(env, out); return NULL; }
  if (len) { (*env)->SetByteArrayRegion(env, out, 0, (jsize)len, (const jbyte *)src); if ((*env)->ExceptionCheck(env)) { (*env)->DeleteLocalRef(env, out); return NULL; } }
  return out;
}
static inline jbyteArray copy_out_bytes(JNIEnv *env, const uint8_t *src, uint32_t len, size_t max_b) {
  return copy_out_bytes_into(env, src, len, max_b, NULL, false, NULL);
}

static jbyteArray finish_staged_core(JNIEnv *env, AmApp *app, int rc, const AmPatchEnvelope *p, const AmMeasureEnvelope *m,
                                     jlongArray om, jintArray or_, jbyteArray op, bool into) {
  jsize mlen = into ? AM_META_EXT_LEN : AM_META_LEN; jlong meta[AM_META_EXT_LEN];
  const uint8_t *ep = (rc == AM_STATUS_PATCH_PENDING && p) ? (const uint8_t *)p : ((rc == AM_STATUS_MEASURE_PENDING && m) ? (const uint8_t *)m : NULL);
  const uint8_t *src = (rc == AM_STATUS_PATCH_PENDING && p) ? p->patch_bytes : ((rc == AM_STATUS_MEASURE_PENDING && m) ? m->ammq_bytes : NULL);
  int64_t esz = (rc == AM_STATUS_PATCH_PENDING && p) ? (int64_t)sizeof(*p) : ((rc == AM_STATUS_MEASURE_PENDING && m) ? (int64_t)sizeof(*m) : 0);
  uint64_t eps = (app && ep) ? ((uint64_t)am_app_committed_view_epoch(app) | ((uint64_t)am_app_committed_code_epoch(app) << 32)) : 0ULL;
  int64_t st = am_jni_s_pack_staged_meta((uint8_t *)meta, (int64_t)sizeof(meta), ep, esz, (int64_t)rc, (int64_t)eps);
  if (st == 0) { if (!(*env)->ExceptionCheck(env) && om) (void)write_meta_n(env, om, meta, mlen, false); return NULL; }
  bool mok = write_meta_n(env, om, meta, mlen, true);
  bool rok = mok && (rc != AM_STATUS_PATCH_PENDING || write_receipts(env, or_, p));
  int64_t ek = am_jni_s_check_args(5, rc, st, mok ? 1 : 0, rok ? 1 : 0);
  if (ek != 0) {
    static const char *const k_cls[3] = { "java/lang/IllegalArgumentException", "java/lang/IllegalArgumentException", "java/lang/OutOfMemoryError" };
    static const char *const k_msg[3] = { "Invalid outMeta buffer for staged response", "Invalid outReceipts buffer for staged PATCH_PENDING response", "Staged response payload exceeds cap" };
    (void)am_app_abort(app, (uint64_t)meta[AM_META_TOKEN], AM_ABORT_VALIDATION);
    throw_java_exception(env, k_cls[ek - 1], k_msg[ek - 1]); return NULL;
  }
  bool ui = false;
  jbyteArray out = copy_out_bytes_into(env, src, (uint32_t)meta[AM_META_PAYLOAD_LEN], AM_PATCH_BUF_BYTES, op, into, &ui);
  if (!out && !ui) { (void)am_app_abort(app, (uint64_t)meta[AM_META_TOKEN], AM_ABORT_VALIDATION); throw_java_exception(env, "java/lang/OutOfMemoryError", "Failed to allocate byte[] for staged response"); }
  return out;
}

/* ========================================================================= */
/* JNI Exports: com.alien.touch.AlienJniBridge                               */
/* ========================================================================= */

static jlong jni_install_app(AmApp *app) {
  if (!app) return 0;
  uint64_t tid = jni_claim_owner(); if (!tid) { am_app_destroy(app); return 0; }
  am_mutex_lock(&g_slots_mu);
  jlong h = (jlong)am_jni_s_slot_op((uint8_t *)g_slots, (int64_t)sizeof(g_slots), slot_op_code(AM_SLOT_OP_INSTALL), (int64_t)(uintptr_t)app, (int64_t)tid, NULL);
  am_mutex_unlock(&g_slots_mu);
  if (!h) am_app_destroy(app);
  return h;
}
static const AmSlabConfig *jni_tier_to_cfg(jint tier) {
  static const AmSlabConfig *const k_tiers[4] = { &AM_SLAB_MAX, &AM_SLAB_COMPACT, &AM_SLAB_FEED, &AM_SLAB_WIDGET };
  return k_tiers[am_jni_s_check_args(1, (int64_t)tier, 0, 0, 0)];
}
JNI_FN_T(jlong, nativeCreate)(JNIEnv *e, jclass c, jint m) { (void)e; (void)c; return jni_install_app(am_app_create((uint32_t)m)); }
JNI_FN_T(jlong, nativeCreateWithTier)(JNIEnv *e, jclass c, jint m, jint t) { (void)e; (void)c; return jni_install_app(am_app_create_with_config((uint32_t)m, jni_tier_to_cfg(t))); }
JNI_FN_T(jlong, nativeCreateWithTierProfile)(JNIEnv *e, jclass c, jint m, jint t, jint p) {
  (void)e; (void)c; uint32_t up = (uint32_t)p, um = (uint32_t)m;
  return am_jni_s_check_args(0, t, p, um, am_profile_cap_mask(up)) ? jni_install_app(am_app_create_with_config_profile(up, um, jni_tier_to_cfg(t))) : 0;
}

#ifdef AM_JNI_ALLOW_BYTECODE_LOAD
JNI_FN(nativeLoadBytecode)(JNIEnv *env, jclass c, jlong h, jbyteArray bc) {
  (void)c; AmApp *app = NULL; uint32_t idx = 0U; int rc = slot_acquire(h, &app, &idx); if (rc != AM_OK) return (jint)rc;
  uint8_t *buf = NULL; size_t len = 0U;
  if ((rc = copy_in_bytecode(env, app, bc, &buf, &len)) == AM_OK) rc = am_app_load_bytecode(app, buf, len);
  free(buf); slot_release(idx); return (jint)rc;
}
#endif
#ifdef AM_JNI_ALLOW_MUTABLE_AOT_REGISTRY
JNI_FN(nativeRegisterAot)(JNIEnv *env, jclass c, jlong h, jstring mod) {
  (void)c; AmApp *app = NULL; uint32_t idx = 0U; int rc = slot_acquire(h, &app, &idx); if (rc != AM_OK) return (jint)rc;
  char nb[AM_JNI_AOT_NAME_MAX] = {0};
  if (mod) {
    jsize cl = (*env)->GetStringLength(env, mod);
    jsize ul = (!(*env)->ExceptionCheck(env) && cl >= 0 && (size_t)cl < sizeof(nb)) ? (*env)->GetStringUTFLength(env, mod) : -1;
    if ((*env)->ExceptionCheck(env) || !am_jni_s_check_args(4, cl, ul, 0, 0)) { slot_release(idx); return (jint)AM_ERR_INVALID; }
    if (cl > 0) { (*env)->GetStringUTFRegion(env, mod, 0, cl, nb); if ((*env)->ExceptionCheck(env)) { slot_release(idx); return (jint)AM_ERR_INVALID; } }
    nb[ul] = '\0';
  }
  const AmAotVTable *vt = lookup_aot_vtable(nb);
  rc = vt ? am_app_register_aot(app, vt) : AM_ERR_INVALID;
  slot_release(idx); return (jint)rc;
}
#endif
/* Shared slot-guarded simple app operations: 0=bind_embed, 1=commit, 2=ack_eff, 3=abort, 4=tape_stop, 5=tape_count. */
static jint jni_slot_int_op(jlong h, int op, jlong a0, jint a1) {
  AmApp *app = NULL; uint32_t idx = 0U; int rc = slot_acquire(h, &app, &idx); if (rc != AM_OK) return (jint)rc;
  if (op == 0) {
#ifdef AM_JNI_HAS_EMBED_AOT
    rc = am_app_register_aot(app, &AM_ANDROID_EMBEDDED_AOT_SYMBOL);
#else
    rc = AM_ERR_UNAVAILABLE;
#endif
  } else if (op == 1) {
    rc = am_app_commit(app, (uint64_t)a0);
#ifdef AM_JNI_HAS_DEV_TAPE
    if (rc == AM_OK) jni_tape_commit(idx, (uint64_t)a0);
#endif
  } else if (op == 2) rc = am_app_ack_effects(app);
  else if (op == 3) rc = am_app_abort(app, (uint64_t)a0, (a1 == (jint)AM_ABORT_HOST_RESET) ? AM_ABORT_HOST_RESET : AM_ABORT_VALIDATION);
#ifdef AM_JNI_HAS_DEV_TAPE
  else if (op == 4) { g_slots[idx].tape_recording = false; if (g_slots[idx].dev_tape) g_slots[idx].dev_tape->staged.pending_len = 0U; rc = AM_OK; }
  else if (op == 5) rc = g_slots[idx].dev_tape ? (int)g_slots[idx].dev_tape->tape.turn_count : 0;
#endif
  slot_release(idx); return (jint)rc;
}
JNI_FN(nativeBindEmbeddedAot)(JNIEnv *e, jclass c, jlong h) { (void)e; (void)c; return jni_slot_int_op(h, 0, 0, 0); }

/* Unified staged-turn dispatcher: kind 0=step, 1=measures, 2=recovery, 3=reload, 4=reload_diff, 5=reload_live, 6=tape_replay. */
static jbyteArray jni_staged_call(JNIEnv *env, int kind, jlong h, jlong tok, jbyteArray a0, jbyteArray a1,
                                  jsize req_len, bool full, jint flags, jlongArray om, jintArray or_, jbyteArray op, bool into) {
  (void)a1; (void)flags;
  AmApp *app = NULL; uint32_t idx = 0U; int rc = slot_acquire(h, &app, &idx);
  if (rc != AM_OK) return finish_staged_core(env, NULL, rc, NULL, NULL, om, or_, op, into);
  AmPatchEnvelope p = {0}; AmMeasureEnvelope m = {0};
  if (kind == 0) {
    uint8_t sb[AM_JNI_STACK_COPY_BYTES], *b = NULL; size_t n = 0U;
    if ((rc = copy_in_bytes_slice(env, a0, req_len, full, AM_EVENT_BUF_MAX_BYTES, sb, sizeof(sb), &b, &n)) == AM_OK) {
      rc = am_app_step(app, b, n, &p, &m);
#ifdef AM_JNI_HAS_DEV_TAPE
      jni_tape_stage(idx, b, n, rc, &p, &m);
#endif
    }
    free_copied_bytes(b, sb);
  } else if (kind == 1) {
    uint8_t sb[AM_JNI_AMMR_MAX_BYTES], *b = NULL; size_t n = 0U;
    if ((rc = copy_in_bytes_slice(env, a0, req_len, full, sizeof(sb), sb, sizeof(sb), &b, &n)) == AM_OK)
      rc = am_app_provide_measures(app, (uint64_t)tok, b, n, &p, &m);
    free_copied_bytes(b, sb);
  } else if (kind == 2) {
    rc = am_app_emit_recovery_reset(app, &p);
#ifdef AM_JNI_HAS_DEV_TAPE
  } else if (kind == 6) {
    AmJniDevTape *t = g_slots[idx].dev_tape; uint8_t *bc = NULL; size_t bn = 0U; AmTapeReplayReport rep;
    rc = (t && t->tape.has_ckpt) ? copy_in_bytecode(env, app, a0, &bc, &bn) : AM_ERR_INVALID;
    if (rc == AM_OK) { t->staged.pending_len = 0U; rc = am_dev_tape_replay_reload(app, &t->tape, bc, bn, (uint32_t)flags, &p, &m, &rep); }
    free(bc);
  } else {
    if (kind == 3 && am_app_profile(app) == AM_PROFILE_WAVE3_V1) rc = AM_ERR_INVALID;
    else {
      uint8_t *bc = NULL, *vp = NULL, vs[AM_JNI_STACK_COPY_BYTES]; size_t bn = 0U, vn = 0U; AmLiveReloadReport rep;
      rc = copy_in_bytecode(env, app, a0, &bc, &bn);
      if (rc == AM_OK && a1) rc = copy_in_bytes_slice(env, a1, 0, true, AM_EVENT_BUF_MAX_BYTES, vs, sizeof(vs), &vp, &vn);
      if (rc == AM_OK) {
        if (kind == 3) rc = am_app_hot_reload(app, bc, bn, vp, vn, &p, &m);
        else if (kind == 4) rc = am_app_hot_reload_diff(app, bc, bn, vp, vn, &p, &m);
        else { am_memset(&rep, 0, sizeof(rep)); rc = am_app_hot_reload_live(app, bc, bn, vp, vn, (uint32_t)flags, &p, &m, &rep); }
      }
      free_copied_bytes(vp, vs); free(bc);
    }
#endif
  }
  jbyteArray res = finish_staged_core(env, app, rc, &p, &m, om, or_, op, into);
  slot_release(idx); return res;
}

#ifdef AM_JNI_HAS_DEV_TAPE
JNI_FN_T(jbyteArray, nativeHotReload)(JNIEnv *e, jclass c, jlong h, jbyteArray bc, jbyteArray vp, jlongArray om, jintArray or_) { (void)c; return jni_staged_call(e, 3, h, 0, bc, vp, 0, true, 0, om, or_, NULL, false); }
JNI_FN_T(jbyteArray, nativeHotReloadDiff)(JNIEnv *e, jclass c, jlong h, jbyteArray bc, jbyteArray vp, jlongArray om, jintArray or_) { (void)c; return jni_staged_call(e, 4, h, 0, bc, vp, 0, true, 0, om, or_, NULL, false); }
JNI_FN_T(jbyteArray, nativeHotReloadLive)(JNIEnv *e, jclass c, jlong h, jbyteArray bc, jbyteArray vp, jint fl, jlongArray om, jintArray or_) { (void)c; return jni_staged_call(e, 5, h, 0, bc, vp, 0, true, fl, om, or_, NULL, false); }
JNI_FN_T(jbyteArray, nativeTapeReplayReload)(JNIEnv *e, jclass c, jlong h, jbyteArray bc, jint fl, jlongArray om, jintArray or_) { (void)c; return jni_staged_call(e, 6, h, 0, bc, NULL, 0, true, fl, om, or_, NULL, false); }

JNI_FN_T(jbyteArray, nativeApplyDeltaAmdp)(JNIEnv *env, jclass c, jbyteArray base, jbyteArray amdp) {
  (void)c; if (!base || !amdp) return NULL;
  int64_t cap = am_jni_s_check_len(3, jni_arr_len(env, base), jni_arr_len(env, amdp), (int64_t)AM_BC_MAX_BYTES);
  if (cap <= 0) return NULL;
  uint8_t *b = NULL, *d = NULL; size_t bl = 0U, dl = 0U; jbyteArray ret = NULL;
  if (copy_in_bytes_slice(env, base, 0, true, AM_BC_MAX_BYTES, NULL, 0U, &b, &bl) == AM_OK &&
      copy_in_bytes_slice(env, amdp, 0, true, AM_BC_MAX_BYTES, NULL, 0U, &d, &dl) == AM_OK) {
    uint8_t *out = (uint8_t *)malloc((size_t)cap); size_t ol = 0U;
    if (out && am_bc_apply_delta(b, bl, d, dl, out, (size_t)cap, &ol) == AM_OK && ol <= (size_t)cap)
      ret = copy_out_bytes(env, out, (uint32_t)ol, AM_BC_MAX_BYTES);
    free(out);
  }
  free(b); free(d); return ret;
}
JNI_FN(nativeTapeStart)(JNIEnv *e, jclass c, jlong h) {
  (void)e; (void)c; AmApp *app = NULL; uint32_t idx = 0U; int rc = slot_acquire(h, &app, &idx); if (rc != AM_OK) return (jint)rc;
  AmJniSlot *s = &g_slots[idx]; s->tape_recording = false;
  if (!s->dev_tape && !(s->dev_tape = (AmJniDevTape *)malloc(sizeof(AmJniDevTape)))) rc = AM_ERR_OOM;
  if (rc == AM_OK) {
    am_memset(s->dev_tape, 0, sizeof(*s->dev_tape)); am_dev_tape_init(&s->dev_tape->tape);
    if ((rc = am_dev_tape_checkpoint(&s->dev_tape->tape, app)) != AM_OK) am_dev_tape_init(&s->dev_tape->tape);
    s->tape_recording = (rc == AM_OK);
  }
  slot_release(idx); return (jint)rc;
}
JNI_FN(nativeTapeStop)(JNIEnv *e, jclass c, jlong h) { (void)e; (void)c; return jni_slot_int_op(h, 4, 0, 0); }
JNI_FN(nativeTapeCount)(JNIEnv *e, jclass c, jlong h) { (void)e; (void)c; return jni_slot_int_op(h, 5, 0, 0); }
#endif

JNI_FN_T(jbyteArray, nativeStep)(JNIEnv *e, jclass c, jlong h, jbyteArray ev, jlongArray om, jintArray or_) { (void)c; return jni_staged_call(e, 0, h, 0, ev, NULL, 0, true, 0, om, or_, NULL, false); }
JNI_FN_T(jbyteArray, nativeStepInto)(JNIEnv *e, jclass c, jlong h, jbyteArray ev, jint n, jlongArray om, jintArray or_, jbyteArray op) { (void)c; return jni_staged_call(e, 0, h, 0, ev, NULL, (jsize)n, false, 0, om, or_, op, true); }
JNI_FN_T(jbyteArray, nativeProvideMeasures)(JNIEnv *e, jclass c, jlong h, jlong tok, jbyteArray mr, jlongArray om, jintArray or_) { (void)c; return jni_staged_call(e, 1, h, tok, mr, NULL, 0, true, 0, om, or_, NULL, false); }
JNI_FN_T(jbyteArray, nativeProvideMeasuresInto)(JNIEnv *e, jclass c, jlong h, jlong tok, jbyteArray mr, jint n, jlongArray om, jintArray or_, jbyteArray op) { (void)c; return jni_staged_call(e, 1, h, tok, mr, NULL, (jsize)n, false, 0, om, or_, op, true); }
JNI_FN_T(jbyteArray, nativeEmitRecoveryReset)(JNIEnv *e, jclass c, jlong h, jlongArray om, jintArray or_) { (void)c; return jni_staged_call(e, 2, h, 0, NULL, NULL, 0, true, 0, om, or_, NULL, false); }
JNI_FN(nativeCommit)(JNIEnv *e, jclass c, jlong h, jlong tok) { (void)e; (void)c; return jni_slot_int_op(h, 1, tok, 0); }
JNI_FN(nativeAckEffects)(JNIEnv *e, jclass c, jlong h) { (void)e; (void)c; return jni_slot_int_op(h, 2, 0, 0); }
JNI_FN(nativeAbort)(JNIEnv *e, jclass c, jlong h, jlong tok, jint reason) { (void)e; (void)c; return jni_slot_int_op(h, 3, tok, reason); }
static jbyteArray jni_read_effects_common(JNIEnv *env, jlong h, jbyteArray ob, jintArray ol, bool into) {
  if (into) {
    if (jni_arr_len(env, ol) < 1) { throw_java_exception(env, "java/lang/IllegalArgumentException", "outLen must be a non-null int[1+]"); return NULL; }
    jint z = 0; (*env)->SetIntArrayRegion(env, ol, 0, 1, &z); if ((*env)->ExceptionCheck(env)) return NULL;
  }
  AmApp *app = NULL; uint32_t idx = 0U; if (slot_acquire(h, &app, &idx) != AM_OK) return NULL;
  const uint8_t *buf = NULL; uint32_t len = 0U; jbyteArray out = NULL;
  if (am_app_read_effects(app, &buf, &len) == AM_OK && (!into || len > 0U)) {
    bool ui = false; out = copy_out_bytes_into(env, buf, len, AM_EFFECT_BUF_BYTES, ob, into, &ui);
    if (into && (ui || out) && !(*env)->ExceptionCheck(env)) {
      jint jl = (jint)len; (*env)->SetIntArrayRegion(env, ol, 0, 1, &jl);
      if ((*env)->ExceptionCheck(env) && out) { (*env)->DeleteLocalRef(env, out); out = NULL; }
    }
  }
  slot_release(idx); return out;
}
JNI_FN_T(jbyteArray, nativeReadEffects)(JNIEnv *env, jclass c, jlong h) { (void)c; return jni_read_effects_common(env, h, NULL, NULL, false); }
JNI_FN_T(jbyteArray, nativeReadEffectsInto)(JNIEnv *env, jclass c, jlong h, jbyteArray ob, jintArray ol) { (void)c; return jni_read_effects_common(env, h, ob, ol, true); }
JNI_FN(nativeDestroy)(JNIEnv *e, jclass c, jlong h) { (void)e; (void)c; return slot_lifecycle_op(h, AM_SLOT_OP_DESTROY); }
JNI_FN(nativeSetApplyInProgress)(JNIEnv *e, jclass c, jlong h, jboolean ip) {
  (void)e; (void)c; return slot_lifecycle_op(h, (ip == JNI_TRUE) ? AM_SLOT_OP_SET_APPLY_ON : AM_SLOT_OP_SET_APPLY_OFF);
}
JNI_FN(nativeFinishApplyAndCommit)(JNIEnv *e, jclass c, jlong h, jlong tok) {
  (void)e; (void)c; int64_t idx64 = 0; AmApp *app = NULL, *td = NULL;
  am_mutex_lock(&g_slots_mu);
  int rc = (int)am_jni_s_slot_op((uint8_t *)g_slots, (int64_t)sizeof(g_slots), slot_op_code(AM_SLOT_OP_FINISH_APPLY), (int64_t)h, (int64_t)am_jni_current_tid(), &idx64);
  if (rc == 1) td = slot_detach((uint32_t)idx64); else if (rc == AM_OK) app = g_slots[idx64].app;
  am_mutex_unlock(&g_slots_mu);
  if (td) { am_app_destroy(td); return (jint)AM_OK; }
  if (rc != AM_OK) return (jint)rc;
  rc = am_app_commit(app, (uint64_t)tok);
#ifdef AM_JNI_HAS_DEV_TAPE
  if (rc == AM_OK) jni_tape_commit((uint32_t)idx64, (uint64_t)tok);
#endif
  if (rc == AM_OK) { const uint8_t *eb = NULL; uint32_t el = 0U; if (am_app_read_effects(app, &eb, &el) == AM_OK && el > 0U) rc = 1; }
  slot_release((uint32_t)idx64); return (jint)rc;
}

static jlong jni_query_u32(jlong h, uint32_t (*fn)(const AmApp *)) {
  AmApp *app = NULL; uint32_t idx = 0U; if (slot_acquire(h, &app, &idx) != AM_OK) return -1;
  jlong v = (jlong)fn(app); slot_release(idx); return v;
}
JNI_FN_T(jlong, nativeCommittedViewEpoch)(JNIEnv *e, jclass c, jlong h) { (void)e; (void)c; return jni_query_u32(h, am_app_committed_view_epoch); }
JNI_FN_T(jlong, nativeCommittedFrameSeq)(JNIEnv *e, jclass c, jlong h) { (void)e; (void)c; return jni_query_u32(h, am_app_committed_frame_seq); }
JNI_FN_T(jlong, nativeCommittedCodeEpoch)(JNIEnv *e, jclass c, jlong h) { (void)e; (void)c; return jni_query_u32(h, am_app_committed_code_epoch); }
JNI_FN(nativeCommittedProfile)(JNIEnv *e, jclass c, jlong h) { (void)e; (void)c; return (jint)jni_query_u32(h, am_app_profile); }
#ifdef ALIEN_TOUCH_RELEASE
#define AM_JNI_REL_FLAG JNI_TRUE
#else
#define AM_JNI_REL_FLAG JNI_FALSE
#endif
#ifdef AM_JNI_HAS_EMBED_AOT
#define AM_JNI_EMB_FLAG JNI_TRUE
#else
#define AM_JNI_EMB_FLAG JNI_FALSE
#endif
JNI_FN_T(jboolean, nativeIsReleaseBuild)(JNIEnv *e, jclass c) { (void)e; (void)c; return AM_JNI_REL_FLAG; }
JNI_FN_T(jboolean, nativeHasEmbeddedAot)(JNIEnv *e, jclass c) { (void)e; (void)c; return AM_JNI_EMB_FLAG; }

#include "am_jni_v2_prim.h"

/* Zero-code ELF .hidden directives keep unreferenced single-.text leaves out of .dynsym with 0 stubs. */
#if defined(__ELF__) && (defined(__GNUC__) || defined(__clang__))
#if !defined(AM_JNI_HAS_DEV_TAPE)
__asm__(".hidden am_jni_s_tape_op\n");
#endif
#if !defined(AM_JNI_ALLOW_MUTABLE_AOT_REGISTRY)
__asm__(".hidden am_jni_s_aot_op\n.hidden am_jni_s_cstr_eq\n.hidden am_jni_s_aot_match\n");
#elif !defined(AM_JNI_HAS_EMBED_AOT)
__asm__(".hidden am_jni_s_cstr_eq\n.hidden am_jni_s_aot_match\n");
#else
__asm__(".hidden am_jni_s_cstr_eq\n");
#endif
#endif
