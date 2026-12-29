/* Source-build C boundary. The XCFramework also stages the compiler-emitted leaf declarations. */
#ifndef AM_IOS_LEAF_S_H
#define AM_IOS_LEAF_S_H
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "am_ios_leaf_s requires a little-endian target"
#endif
/* am_ios_s_index_* open-addressed entry: key 0 is empty, value 0 is missing. */
typedef struct {
  uint32_t key, value;
} AmIosIndexEntry;
#ifdef __cplusplus
extern "C" {
#endif
#if defined(__GNUC__) || defined(__clang__)
#pragma GCC visibility push(hidden)
#endif
/* The reconciler's calls into lib/touch/am_ios_leaf_s.aln. */
int64_t am_ios_s_validate_misc(const uint8_t *buf, int64_t n, int64_t a, int64_t b, int64_t c, int64_t mode);
int64_t am_ios_s_valid_uri(const uint8_t *buf, int64_t n, int64_t mode);
int64_t am_ios_s_dl_op(uint8_t *fifo, int64_t fifo_len, const uint8_t *route, int64_t rl, int64_t *meta, int64_t mode);
/* Continue one patch, turn or event of the host words `w` in frame `f` until it needs C:
 * a request for host_call, or 32 when done. */
int64_t am_ios_s_run(uint32_t *w, int64_t *f);
int64_t am_ios_s_scroll_state(const uint32_t *w, int64_t id, int64_t *out);
/* Native-service parser, from ext/touch/core/am_native_service.als. */
int64_t am_nsv_parse(const uint8_t *id_base, int64_t id_len, const uint8_t *s_base, int64_t s_len,
                     uint8_t *title_base, int64_t title_len, uint8_t *text_base, int64_t text_len,
                     uint8_t *url_base, int64_t url_len, uint8_t *scratch_base, int64_t scratch_len, int64_t *result);
#if defined(__GNUC__) || defined(__clang__)
#pragma GCC visibility pop
#endif
#ifdef __cplusplus
}
#endif
/* Host-owned storage; its layout is not part of the leaf ABI. */
typedef struct {
  bool has_title, has_text, has_url;
  uint8_t title[124]; size_t title_len;
  uint8_t text[7808]; size_t text_len;
  uint8_t url[2056]; size_t url_len;
} AmNativeServiceArgs;
/* Keep the fallback local so this header can precede the protocol enum. */
#pragma push_macro("AM_ERR_DISPATCH_FAILED")
#ifndef AM_ERR_DISPATCH_FAILED
#define AM_ERR_DISPATCH_FAILED (-26)
#endif
static inline int am_validate_native_service_json(const char *id, const uint8_t *s, size_t n, AmNativeServiceArgs *out) {
  if (!id || !s || !out) return AM_ERR_DISPATCH_FAILED;
  int64_t r[4]; uint8_t key[32];
  __builtin_memset(out, 0, sizeof(*out));
  int64_t rc = am_nsv_parse((const uint8_t *)id, __builtin_strlen(id), s, n, out->title, sizeof(out->title),
                            out->text, sizeof(out->text), out->url, sizeof(out->url), key, sizeof(key), r);
  out->title_len = r[0]; out->text_len = r[1]; out->url_len = r[2];
  out->has_title = r[3] & 1; out->has_text = r[3] & 2; out->has_url = r[3] & 4;
  return (int)rc;
}
#pragma pop_macro("AM_ERR_DISPATCH_FAILED")

/* Opt-in ABI checks for the C test bridge, which provides the S, M and C macros. */
#ifdef AM_IOS_ABI_ASSERTS
S(AmIosIndexEntry, 8) M(AmIosIndexEntry, key, 0, u32) M(AmIosIndexEntry, value, 4, u32)
S(AmScrollAckReceipt, 12) M(AmScrollAckReceipt, list_id, 0, u32)
M(AmScrollAckReceipt, origin_scroll_gen, 4, u32) M(AmScrollAckReceipt, sample_seq, 8, u32)
M(AmPrimSection, top, 8, i64) M(AmPrimSection, height, 16, i64)
M(AmBpOp, op, 0, u8) M(AmBpOp, node_id, 4, u32) M(AmBpOp, c, 16, u32) M(AmBpOp, i32, 24, i32)
M(AmBpOp, x, 28, i32) M(AmBpOp, y, 32, i32) M(AmBpOp, w, 36, i32) M(AmBpOp, h, 40, i32)
M(AmBpOp, a, 8, u32) M(AmBpOp, b, 12, u32) M(AmBpOp, list_id, 60, u32) M(AmBpOp, total, 64, u32)
M(AmBpOp, first, 68, u32) M(AmBpOp, end, 72, u32) M(AmBpOp, scroll_gen, 76, u32) M(AmBpOp, jump_seq, 80, u32)
M(AmBpOp, item_h, 84, i32) M(AmBpOp, content_h, 88, i64) M(AmBpOp, origin, 96, i64) M(AmBpOp, restore, 104, i64)
M(AmBpOp, target, 112, i64) M(AmBpOp, payload_len, 128, u32)
M(AmPatchEnvelope, consumed_count, 28, u32) M(AmPatchEnvelope, committed_scroll_ack_count, 56, u32)
M(AmPatchEnvelope, committed_scroll_acks, 64, const AmScrollAckReceipt *)
M(AmAmbsHostGate, reader.dst, 0, u8 *) M(AmAmbsHostGate, reader.dst_cap, 8, u32)
M(AmAmbsHostGate, dst, 40, u8 *) M(AmAmbsHostGate, dst_cap, 48, u32)
C(AM_ERR_DUP_KEY, -13) C(AM_ERR_MEASURE_LIMIT, -14) C(AM_ERR_MEASURE_ENV, -15)
C(AM_IOS_ERR_UNSUPPORTED, -100) C(AM_IOS_ERR_HOST_APPLY, -101) C(AM_IOS_ERR_STALE_EVENT, -102)
C(AM_ABORT_VALIDATION, 1) C(AM_ABORT_HOST_RESET, 2) C(AM_LIFECYCLE_THEME_DARK, 4) C(AM_EV_VIEWPORT, 1)
C(AM_EV_NAV_POP, 7) C(AM_EV_EFFECT_RESULT, 9) C(AM_EV_INSETS, 13) C(AM_EV_DEEP_LINK, 14)
C(AM_EV_TAP, 2) C(AM_EV_TEXT_CHANGE, 4) C(AM_EV_TOGGLE, 5) C(AM_EV_SCROLL, 6) C(AM_EV_REFRESH, 12)
C(AM_EV_FLAG_REQUEST_RESET, 1) C(AM_GEST_PHASE_BEGIN, 0) C(AM_GEST_PHASE_CANCEL, 3) C(AM_NATIVE_EVENT_STR_MAX, 4096)
C(AMBP_FLAG_FULL_RESET, 1) C(AM_SCALE_Q4_MIN, 16) C(AM_SCALE_Q4_MAX, 128) C(AM_VIEW_TEXT_FIELD, 6) C(AM_VIEW_TOGGLE, 10)
C(AM_BP_CREATE, 1) C(AM_BP_SET_ROOT, 2) C(AM_BP_PRESENT_STACK, 3) C(AM_BP_REMOVE_CHILD, 4) C(AM_BP_DESTROY, 5)
C(AM_BP_MOVE_CHILD, 6) C(AM_BP_INSERT_CHILD, 7) C(AM_BP_SET_FRAME, 12) C(AM_BP_SET_PROP_I32, 8) C(AM_BP_SET_PROP_STR, 9)
C(AM_BP_UNSET_PROP, 10) C(AM_BP_BIND_EVENT, 11) C(AM_BP_LIST_WINDOW, 13) C(AM_BP_SCROLL_TO, 14)
C(AM_PROP_TEXT_REV, 13) C(AM_PROP_FIELD_ID, 16) C(AM_PROP_TEXT, 100) C(AM_NATIVE_CONFIG_MAX_BYTES, 8192)
C(AM_NATIVE_KIND_MAX_BYTES, 64) C(AM_EVENT_BUF_MAX_BYTES, 1048576) C(AM_MAX_TREE_DEPTH, 256) C(AM_MAX_CHILDREN, 65536)
C(AM_MAX_LAZY_TOTAL, 16777216) C(AM_LAZY_ITEM_H_MIN, 16) C(AM_LAZY_ITEM_H_MAX, 65536) C(AM_MAX_LAZY_ROWS, 256)
C(AM_WINDOW_SPAN_MAX_PX * INT64_C(256), 536870912) C(AM_PHYS_SCROLL_MAX_PX * INT64_C(256), 1073741824)
C(AM_Q4_COORD_MIN, -536870912) C(AM_Q4_COORD_MAX, 536870911) C(AM_AMEV_HDR_SIZE, 20) C(AM_AMMR_HDR_SIZE, 24)
C(AM_PROTO_VERSION, 1) C(AM_MAX_MEASURE_BATCH, 512) C(AM_VARLIST_COORD_MAX, 70368744177664) C(AM_PRIM_MAX_EXTENT_Q4, 1000000000)
#endif
#endif /* AM_IOS_LEAF_S_H */
