/* Private internal prototypes for Typed Alien-S leaves (`lib/touch/am_jni_leaf_s.aln`).
 * Internal to `ext/touch/android/am_jni_bridge.c`; never export from `libalien_touch_jni.so`. */
#ifndef AM_JNI_LEAF_S_H
#define AM_JNI_LEAF_S_H
#include <stdint.h>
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
/* Private leaf ABI shared by the bridge and standalone C callers. */
enum { AM_JNI_MAX_SLOTS = 64, AM_JNI_MAX_GEN = 0x7FFFFFFF, AM_JNI_MAX_AOT_ENTRIES = 16, AM_JNI_AOT_NAME_MAX = 128 };
enum { AM_META_TOKEN = 1, AM_META_PAYLOAD_LEN = 9, AM_META_EXT_LEN = 10 };
enum {
  AM_SLOT_OP_ACQUIRE = 0, AM_SLOT_OP_DESTROY = 1, AM_SLOT_OP_SET_APPLY_OFF = 2,
  AM_SLOT_OP_SET_APPLY_ON = 3, AM_SLOT_OP_FINISH_APPLY = 4, AM_SLOT_OP_RELEASE = 5,
  AM_SLOT_OP_RESET = 6, AM_SLOT_OP_INSTALL = 7
};
AM_JNI_LEAF_HIDDEN int64_t am_jni_s_slot_op(uint8_t *slots_base, int64_t slots_len, int64_t stride_op, int64_t handle, int64_t tid, int64_t *out_idx);
AM_JNI_LEAF_HIDDEN int64_t am_jni_s_cstr_eq(const uint8_t *a, const uint8_t *b, int64_t max_len);
AM_JNI_LEAF_HIDDEN int64_t am_jni_s_aot_op(uint8_t *table_base, int64_t table_len, const uint8_t *name, int64_t vtable_addr, int64_t is_reg);
AM_JNI_LEAF_HIDDEN int64_t am_jni_s_tape_op(uint8_t *staged_base, int64_t staged_len, const uint8_t *amev_base,
                                            int64_t amev_len, int64_t op, int64_t tape_id);
enum { AM_COPY_SLICE = 0, AM_COPY_FULL = 1, AM_COPY_BYTECODE = 2, AM_COPY_CHUNK = 6 };
enum { AM_PLAN_PAYLOAD = 6, AM_PLAN_EFFECTS = 7, AM_PLAN_INPUT = 8 };
enum { AM_INPUT_RESET = -2 };
AM_JNI_LEAF_HIDDEN int64_t am_jni_s_check_len(int64_t mode, int64_t a, int64_t b, int64_t c);
AM_JNI_LEAF_HIDDEN int64_t am_jni_s_check_args(int64_t mode, int64_t a, int64_t b, int64_t c, int64_t d);
AM_JNI_LEAF_HIDDEN int64_t am_jni_s_pack_staged_meta(uint8_t *meta_base, int64_t meta_len, const uint8_t *env_buf_base, int64_t env_buf_len, int64_t rc, int64_t epochs);
AM_JNI_LEAF_HIDDEN int64_t am_jni_s_receipts_op(uint8_t *dst_base, int64_t dst_len, int64_t dst_off, const uint8_t *src_base, int64_t src_len, int64_t mode);
AM_JNI_LEAF_HIDDEN int64_t am_jni_s_anim_op(int64_t mode, int64_t a, int64_t b, int64_t c);
AM_JNI_LEAF_HIDDEN int64_t am_jni_s_pack_v2(uint8_t *dst_base, int64_t dst_len, const uint8_t *src_base, int64_t src_len, int64_t n);
AM_JNI_LEAF_HIDDEN int64_t am_jni_s_sticky_op(uint8_t *secs_base, int64_t secs_len, const int64_t *ids, const int64_t *tops, const int64_t *heights, int64_t *meta);
AM_JNI_LEAF_HIDDEN int64_t am_jni_s_aot_match(const uint8_t *name, const uint8_t *embed_name);
#ifdef __cplusplus
}
#endif
#endif /* AM_JNI_LEAF_S_H */
