/* Private prototypes of `lib/touch/am_jni_leaf_s.aln`. Keep them out of `libalien_touch_jni.so`. */
#ifndef AM_JNI_LEAF_S_H
#define AM_JNI_LEAF_S_H
#include <stddef.h>
#include <stdint.h>
#ifdef ALIEN_TOUCH_ANDROID_SHIM
/* One mock JNI table for off-NDK builds and tests. Never use on ART. */
typedef int8_t jbyte; typedef int32_t jint, jsize; typedef int64_t jlong;
typedef double jdouble; typedef uint8_t jboolean; typedef uint16_t jchar;
#ifdef AM_JNI_REF /* Tests: declare one distinct pointer type. */
typedef void *jobject; AM_JNI_REF(jclass); AM_JNI_REF(jstring);
AM_JNI_REF(jarray); AM_JNI_REF(jbyteArray); AM_JNI_REF(jintArray); AM_JNI_REF(jlongArray);
#else
typedef void *jobject, *jclass, *jstring, *jbyteArray, *jintArray, *jlongArray;
#endif
#define JNIEXPORT __attribute__((visibility("default")))
#define JNICALL
#define JNI_TRUE 1
#define JNI_FALSE 0
#define JNI_ABORT 2
struct JNINativeInterface_ {
  jclass (*FindClass)(void *, const char *);
  jint (*ThrowNew)(void *, jclass, const char *);
  jboolean (*ExceptionCheck)(void *);
  jobject (*NewGlobalRef)(void *, jobject);
  void (*DeleteGlobalRef)(void *, jobject);
  void (*DeleteLocalRef)(void *, jobject);
  jboolean (*IsInstanceOf)(void *, jobject, jclass);
  jboolean (*IsSameObject)(void *, jobject, jobject);
  jsize (*GetStringLength)(void *, jstring);
  jsize (*GetStringUTFLength)(void *, jstring);
  void (*GetStringUTFRegion)(void *, jstring, jsize, jsize, char *);
  void (*GetStringRegion)(void *, jstring, jsize, jsize, jchar *);
  jsize (*GetArrayLength)(void *, void *);
  void *(*GetPrimitiveArrayCritical)(void *, void *, jboolean *);
  void (*ReleasePrimitiveArrayCritical)(void *, void *, void *, jint);
  void (*GetByteArrayRegion)(void *, jbyteArray, jsize, jsize, jbyte *);
  jbyteArray (*NewByteArray)(void *, jsize);
  void (*SetByteArrayRegion)(void *, jbyteArray, jsize, jsize, const jbyte *);
  void (*SetIntArrayRegion)(void *, jintArray, jsize, jsize, const jint *);
  void (*SetLongArrayRegion)(void *, jlongArray, jsize, jsize, const jlong *);
  void (*GetLongArrayRegion)(void *, jlongArray, jsize, jsize, jlong *);
  jlongArray (*NewLongArray)(void *, jsize);
  jlong *(*GetLongArrayElements)(void *, jlongArray, jboolean *);
  void (*ReleaseLongArrayElements)(void *, jlongArray, jlong *, jint);
};
typedef const struct JNINativeInterface_ *JNIEnv;
#elif defined(AM_JNI_BRIDGE_ABI)
#include <jni.h>
#endif
#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "am_jni_leaf_s requires a little-endian target"
#endif
#if defined(__GNUC__) || defined(__clang__)
#define AM_JNI_LEAF_HIDDEN __attribute__((visibility("hidden")))
#else
#define AM_JNI_LEAF_HIDDEN
#endif
#ifdef __cplusplus
extern "C" {
#endif
enum { AM_JNI_MAX_SLOTS = 64, AM_JNI_MAX_GEN = 0x7FFFFFFF, AM_JNI_MAX_AOT_ENTRIES = 16, AM_JNI_AOT_NAME_MAX = 128 };
enum { AM_META_TOKEN = 1, AM_META_PAYLOAD_LEN = 9, AM_META_EXT_LEN = 10 };
enum {
  AM_SLOT_OP_ACQUIRE = 0, AM_SLOT_OP_DESTROY = 1, AM_SLOT_OP_SET_APPLY_OFF = 2,
  AM_SLOT_OP_SET_APPLY_ON = 3, AM_SLOT_OP_FINISH_APPLY = 4, AM_SLOT_OP_RELEASE = 5,
  AM_SLOT_OP_INSTALL = 7
};
/* Non-install calls require one disjoint slot of scratch. Only result 1 transfers ownership to the caller. */
AM_JNI_LEAF_HIDDEN int64_t am_jni_s_slots(uint8_t *slots_base, int64_t slots_len, int64_t op, int64_t handle,
                                        int64_t tid, uint8_t *dead_base, int64_t dead_len);
AM_JNI_LEAF_HIDDEN int64_t am_jni_s_key_eq(const uint8_t *name, const uint8_t *key_base, int64_t key_len);
AM_JNI_LEAF_HIDDEN int64_t am_jni_s_registry(uint8_t *table_base, int64_t table_len, const uint8_t *name,
                                           int64_t vt, int64_t reg, const uint8_t *alias);
enum { AM_TAPE_COMMIT = 3, AM_TAPE_DISCARD = 4 };
AM_JNI_LEAF_HIDDEN int64_t am_jni_s_tape_turn(uint8_t *staged_base, int64_t staged_len, const uint8_t *amev_base,
                                             int64_t amev_len, int64_t op, int64_t token, int64_t patch);
enum { AM_COPY_SLICE = 0, AM_COPY_FULL = 1, AM_COPY_BYTECODE = 2, AM_COPY_CHUNK = 6 };
enum { AM_PLAN_PAYLOAD = 6, AM_PLAN_EFFECTS = 7, AM_PLAN_INPUT = 8 };
enum { AM_INPUT_RESET = -2 };
AM_JNI_LEAF_HIDDEN int64_t am_jni_s_check_len(int64_t mode, int64_t a, int64_t b, int64_t c);
AM_JNI_LEAF_HIDDEN int64_t am_jni_s_check_args(int64_t mode, int64_t a, int64_t b, int64_t c, int64_t d);
AM_JNI_LEAF_HIDDEN int64_t am_jni_s_pack_staged_meta(uint8_t *meta_base, int64_t meta_len, const uint8_t *env_buf_base, int64_t env_buf_len, int64_t rc, int64_t epochs);
AM_JNI_LEAF_HIDDEN int64_t am_jni_s_pack_receipts(uint32_t *dst, int64_t cap, const uint8_t *env_base, int64_t env_len,
                                                 const uint32_t *events, const uint32_t *revs, const uint32_t *acks);
AM_JNI_LEAF_HIDDEN int64_t am_jni_s_protocol(int64_t op, int64_t kind, int64_t a, int64_t b, int64_t c,
                                            int64_t d, int64_t e);
AM_JNI_LEAF_HIDDEN int64_t am_jni_s_anim_op(int64_t mode, int64_t a, int64_t b, int64_t c);
AM_JNI_LEAF_HIDDEN int64_t am_jni_s_pack_v2(uint8_t *dst_base, int64_t dst_len, const uint8_t *src_base, int64_t src_len, int64_t n);
AM_JNI_LEAF_HIDDEN int64_t am_jni_s_sticky_op(uint8_t *secs_base, int64_t secs_len, const int64_t *ids, const int64_t *tops, const int64_t *heights, int64_t *meta);

/* Storage operations: size, attach buffer, bytes used, chunk header size. */
enum { AM_AMBS_STORAGE_SIZE, AM_AMBS_STORAGE_ATTACH, AM_AMBS_STORAGE_USED, AM_AMBS_CHUNK_HEADER_SIZE };
AM_JNI_LEAF_HIDDEN size_t am_ambs_gate_storage(uint8_t *g, uint8_t *dst, uint32_t cap, uint32_t op);
AM_JNI_LEAF_HIDDEN int am_ambs_gate_init(uint8_t *g, uint8_t *dst, uint32_t cap);
AM_JNI_LEAF_HIDDEN int am_ambs_gate_admit_direct(const uint8_t *g, const uint8_t *bp, size_t len, uint32_t *epoch, uint32_t *seq);
AM_JNI_LEAF_HIDDEN int am_ambs_gate_feed_chunk(uint8_t *g, const uint8_t *chunk, uint32_t len,
                                               const uint8_t **bp, uint32_t *bp_len, uint32_t *epoch, uint32_t *seq);
AM_JNI_LEAF_HIDDEN int am_ambs_gate_commit_direct(uint8_t *g, uint32_t epoch, uint32_t seq);
AM_JNI_LEAF_HIDDEN int am_ambs_gate_commit_ambs(uint8_t *g, uint32_t epoch, uint32_t seq);
AM_JNI_LEAF_HIDDEN void am_ambs_gate_abort_inflight(uint8_t *g);
AM_JNI_LEAF_HIDDEN uint32_t am_ambs_reader_is_complete(const uint8_t *r);
#ifdef __cplusplus
}
#endif

/* Pin the layouts that only the bridge sees. */
#ifdef AM_JNI_BRIDGE_ABI
#include "am_aot_rt.h"
#include "am_runtime.h"
#include "am_anim.h"
#include "am_primitives.h"
#include "am_layout_v2.h"
_Static_assert(AM_BP_SET_PROP_I32 == 8 && AM_BP_BIND_EVENT == 11 && AM_BP_SET_FRAME == 12 && AM_BP_LIST_WINDOW == 13 &&
    AM_BP_SCROLL_TO == 14 && AM_BP_SCROLL_RESTORE == 15 && AM_VIEW_SCROLL_VIEW == 8 && AM_VIEW_LAZY_LIST == 9 &&
    AM_VIEW_SPACER == 11 && AM_VIEW_NATIVE == 12 && AM_VIEW_KIND_COUNT == 12 && AM_VIEW_KIND_COUNT_UI == 13 &&
    AM_PROFILE_LEGACY_V1 == 0 && AM_PROFILE_WAVE3_V1 == 1 && AM_PROFILE_UI_V1 == 2 && AM_EV_TAP == 2 &&
    AM_EV_LONG_PRESS == 3 && AM_EV_SCROLL == 6 && AM_EV_SWIPE == 11 && AM_EV_REFRESH == 12 && AM_EV_PINCH == 15 &&
    AM_EV_DOUBLE_TAP == 17 && AM_EV_NATIVE_EVENT == 18, "AMBP plan ABI drift");
_Static_assert(_Generic(&am_jni_s_protocol, int64_t (*)(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t,
    int64_t): 1, default: 0), "am_jni_s_protocol ABI drift");
#ifdef ALIEN_TOUCH_RELEASE
#define AM_JNI_REL_FLAG JNI_TRUE
#else
#define AM_JNI_REL_FLAG JNI_FALSE
#ifndef ALIEN_TOUCH_AOT_ONLY
#define AM_JNI_HAS_DEV_TAPE 1
typedef struct {
  uint64_t pending_token;
  uint32_t pending_len;
  uint8_t pending[AM_DEV_TAPE_BUF_BYTES];
} AmJniPendingTurn;
typedef struct {
  AmDevTape tape;
  AmJniPendingTurn staged;
} AmJniDevTape;
#endif
#endif
typedef struct {
  bool in_use, busy, apply_in_progress, deferred_destroy;
  uint32_t gen;
  uint64_t owner_tid;
  AmApp *app;
  AmAnimEngine *anim;
  uint8_t *ambs_gate;
  uint8_t *ambs_buf;
  AmVarList varlist;
  int32_t *varlist_heights;
  int64_t *varlist_bit;
  bool varlist_inited;
#ifdef AM_JNI_HAS_DEV_TAPE
  AmJniDevTape *dev_tape;
  bool tape_recording;
#endif
} AmJniSlot;
#define AM_JNI_STACK_COPY_BYTES 4096U
#define AM_JNI_AMMR_MAX_BYTES (AM_AMMR_HDR_SIZE + 12U * AM_MAX_MEASURE_BATCH)
#define FIELD(T, f, off, bytes) (offsetof(T, f) == (off) && sizeof(((const T *)0)->f) == (bytes))
#define TYPED(T, f, off, ty) (FIELD(T, f, off, sizeof(ty)) && _Generic(((const T *)0)->f, ty: 1, default: 0))
_Static_assert(sizeof(uintptr_t) == 8 && sizeof(size_t) == 8 && sizeof(void *) == 8 &&
    sizeof(bool) == 1 && sizeof(jint) == 4 && sizeof(jlong) == 8 &&
    AM_JNI_MAX_SLOTS == 64 && AM_JNI_MAX_GEN == 0x7FFFFFFF && AM_SLOT_OP_ACQUIRE == 0 && AM_SLOT_OP_DESTROY == 1 &&
    AM_SLOT_OP_SET_APPLY_OFF == 2 && AM_SLOT_OP_SET_APPLY_ON == 3 && AM_SLOT_OP_FINISH_APPLY == 4 &&
    AM_SLOT_OP_RELEASE == 5 && AM_SLOT_OP_INSTALL == 7 &&
    FIELD(AmJniSlot, in_use, 0, 1) && FIELD(AmJniSlot, busy, 1, 1) && FIELD(AmJniSlot, apply_in_progress, 2, 1) &&
    FIELD(AmJniSlot, deferred_destroy, 3, 1) && FIELD(AmJniSlot, gen, 4, 4) && FIELD(AmJniSlot, owner_tid, 8, 8) &&
    FIELD(AmJniSlot, app, 16, 8), "LP64/AmJniSlot ABI drift");
#ifdef AM_JNI_HAS_DEV_TAPE
_Static_assert(sizeof(AmJniSlot) == 112 && AM_DEV_TAPE_BUF_BYTES == 65536 && sizeof(AmJniPendingTurn) >= 65548 &&
    FIELD(AmJniPendingTurn, pending_token, 0, 8) && FIELD(AmJniPendingTurn, pending_len, 8, 4) &&
    FIELD(AmJniPendingTurn, pending, 12, 65536), "DevTape ABI drift");
#else
_Static_assert(sizeof(AmJniSlot) == 96, "AmJniSlot release stride ABI drift");
#endif
#define PATCH(f, off, n) FIELD(AmPatchEnvelope, f, off, n)
#define MEASURE(f, off, n) FIELD(AmMeasureEnvelope, f, off, n)
_Static_assert(sizeof(AmPatchEnvelope) == 72 && sizeof(AmMeasureEnvelope) == 32 &&
    PATCH(pending_token, 0, 8) && PATCH(code_epoch, 8, 4) && PATCH(measure_env_gen, 12, 4) &&
    PATCH(patch_bytes, 16, 8) && PATCH(patch_len, 24, 4) && PATCH(consumed_count, 28, 4) &&
    PATCH(committed_text_rev_count, 40, 4) && PATCH(committed_scroll_ack_count, 56, 4) &&
    MEASURE(pending_token, 0, 8) && MEASURE(measure_env_gen, 8, 4) && MEASURE(round, 12, 2) &&
    MEASURE(ammq_bytes, 16, 8) && MEASURE(ammq_len, 24, 4) && AM_MAX_EVENTS_PER_BATCH == 1024 &&
    sizeof(AmAsyncReceipt) == 8 && FIELD(AmAsyncReceipt, kind, 0, 1) && FIELD(AmAsyncReceipt, id, 4, 4) &&
    sizeof(AmTextRevReceipt) == 8 && FIELD(AmTextRevReceipt, field_id, 0, 4) && FIELD(AmTextRevReceipt, rev, 4, 4) &&
    sizeof(AmScrollAckReceipt) == 12 && FIELD(AmScrollAckReceipt, list_id, 0, 4) &&
    FIELD(AmScrollAckReceipt, origin_scroll_gen, 4, 4) && FIELD(AmScrollAckReceipt, sample_seq, 8, 4),
    "Envelope/Receipt ABI drift");
#undef PATCH
#undef MEASURE
_Static_assert(sizeof(AmAnimHandle) == 4 && FIELD(AmAnimHandle, slot, 0, 2) && FIELD(AmAnimHandle, generation, 2, 2) &&
    AM_ANIM_MAX_SLOTS == 64 && AM_ANIM_INVALID_SLOT == 0xFFFF && AM_ANIM_FMT_Q4 == 0 && AM_ANIM_FMT_Q8 == 1 &&
    sizeof(AmAnimOut) == 12 && FIELD(AmAnimOut, node_id, 0, 4) && FIELD(AmAnimOut, prop_kind, 4, 1) &&
    FIELD(AmAnimOut, value_format, 5, 1) && FIELD(AmAnimOut, settled, 6, 1) && FIELD(AmAnimOut, value, 8, 4) &&
    sizeof(AmVarListWindow) == 40 && TYPED(AmVarListWindow, first_idx, 0, uint32_t) &&
    TYPED(AmVarListWindow, end_idx, 4, uint32_t) && FIELD(AmVarListWindow, window_origin_y_q4, 8, 8) &&
    FIELD(AmVarListWindow, content_h_q4, 16, 8) && FIELD(AmVarListWindow, max_scroll_q4, 24, 8) &&
    FIELD(AmVarListWindow, clamped_scroll_q4, 32, 8) && sizeof(AmPrimSection) == 24 &&
    TYPED(AmPrimSection, id, 0, int64_t) && TYPED(AmPrimSection, top, 8, int64_t) &&
    TYPED(AmPrimSection, height, 16, int64_t), "Anim/VarList/Prim ABI drift");
#undef FIELD
#undef TYPED
_Static_assert(AM_OK == 0 && AM_STATUS_MEASURE_PENDING == 1 && AM_STATUS_PATCH_PENDING == 2 &&
    AM_JNI_MAX_AOT_ENTRIES == 16 && AM_JNI_AOT_NAME_MAX == 128 && AM_ERR_INVALID == -1 && AM_ERR_OOM == -7 &&
    AM_ERR_WRONG_THREAD == -20 && AM_ERR_BUSY == -21 && AM_ERR_VERIFY == -22 && AM_ERR_PAYLOAD_TOO_LARGE == -27 &&
    AM_PROFILE_LEGACY_V1 == 0 && AM_PROFILE_WAVE3_V1 == 1 && AM_PROFILE_UI_V1 == 2 && AM_PROFILE_MAX == 2 &&
    AM_PATCH_BUF_BYTES == 4194304 && AM_BC_MAX_BYTES == 4194304 && AM_VARLIST_MAX_ITEMS == 65536 &&
    AM_EFFECT_BUF_BYTES == 262144 && AM_EVENT_BUF_MAX_BYTES == 1048576 && AM_JNI_AMMR_MAX_BYTES == 6168 &&
    AM_JNI_STACK_COPY_BYTES <= AM_JNI_AMMR_MAX_BYTES && AM_META_TOKEN == 1 && AM_META_PAYLOAD_LEN == 9 &&
    AM_META_EXT_LEN == 10 && AM_VARLIST_COORD_MAX == INT64_C(70368744177664) &&
    AM_PRIM_MAX_EXTENT_Q4 == INT64_C(1000000000), "JNI constant ABI drift");
#endif
#endif /* AM_JNI_LEAF_S_H */
