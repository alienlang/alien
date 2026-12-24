/* Full two-pass AMBP v1 reconciler and transactional iOS host adapter.
 * Pure freestanding index, capacity, pending-scroll, tree-walk, node-lifecycle, pass-1,
 * lazy-list, and validation logic lives in `lib/touch/am_ios_leaf_s.aln` (Typed Alien-S). */
#include "am_ios_reconciler.h"
#include "am_ambp_stream.h"
#include "am_ios_leaf_s.h"

#if defined(__STDC_HOSTED__) && __STDC_HOSTED__ && (defined(__unix__) || defined(__APPLE__))
#include <pthread.h>
#define IOS_HAS_OWNER_THREAD 1
#endif
#if !defined(AM_HOST_ALLOC) && !defined(AM_NO_HOST_ALLOC) && defined(__STDC_HOSTED__) && __STDC_HOSTED__
#define AM_HOST_ALLOC 1
#endif
#ifdef AM_HOST_ALLOC
#include <stdlib.h>
#else
extern void *calloc(size_t, size_t);
extern void *realloc(void *, size_t);
extern void free(void *);
#endif
#define ios_calloc(n, s) calloc((n), (s))
#define ios_realloc(p, s) realloc((p), (s))
#define ios_free(p) free((p))
#define IOS_EVENT_SLOTS (AM_EV_KIND_MAX_UI + 1U)
#define IOS_NODE_EMPTY  ((uint8_t)AM_VIEW_KIND_COUNT_UI)
#define U32P(p) ((uint32_t *)(void *)(p))
#define CU32P(p) ((const uint32_t *)(const void *)(p))
#define U64P(lo, hi) ((int64_t)((uint64_t)(uint32_t)(lo) | ((uint64_t)(uint32_t)(hi) << 32)))

enum { AM_IOS_IDX_GET = 0, AM_IOS_IDX_PUT = 1, AM_IOS_IDX_ERASE = 2,
       AM_IOS_PEND_SLOT = 0, AM_IOS_PEND_RM = 1, AM_IOS_PEND_ACKS = 2, AM_IOS_PEND_JUMPS = 3,
       AM_IOS_WALK_ANC = 0, AM_IOS_WALK_DEPTH = 1, AM_IOS_WALK_PUBCNT = 2, AM_IOS_WALK_INS = 3, AM_IOS_WALK_ROOT = 4,
       AM_IOS_LIFE_INIT = 0, AM_IOS_LIFE_COPY = 1, AM_IOS_LIFE_PUB1 = 2, AM_IOS_LIFE_RM = 3, AM_IOS_LIFE_PUBFULL = 4,
       AM_IOS_CH_FIND = 0, AM_IOS_CH_INS = 1, AM_IOS_CH_RM = 2, AM_IOS_CH_MV = 3,
       AM_IOS_NODE_FRAME = 0, AM_IOS_NODE_PROJY = 1, AM_IOS_NODE_SCROLL = 2, AM_IOS_NODE_LROW = 3,
       AM_IOS_NODE_P2DEF = 4, AM_IOS_NODE_P1MUT = 5, AM_IOS_NODE_LREV = 6,
       AM_IOS_PRES_HAS = 0, AM_IOS_PRES_DUPS = 1,
       AM_IOS_MISC_OPS = 0, AM_IOS_MISC_PHDR = 1, AM_IOS_MISC_AMMQ = 2, AM_IOS_MISC_STICKY = 3, AM_IOS_MISC_NOOP = 4 };
typedef enum { AM_ROLE_MAIN_ROOT = 1, AM_ROLE_CHILD = 2, AM_ROLE_PRES_ROOT = 3, AM_ROLE_DETACHED_NEW = 4 } IosNodeRole;

typedef struct { uint8_t *bytes; uint16_t len; } IosString;
typedef struct { int32_t w, h, st, sb, sl, sr, kb; } IosViewportEnv;
typedef struct { uint32_t code_epoch; uint16_t len; uint8_t route[2049]; } IosDlSlot;
typedef struct { uint32_t screen_id, root_id; uint8_t kind; IosString title; } ShadowPresentation;
typedef struct { uint32_t list_id; int64_t logical_scroll_y_q4; uint32_t sent_scroll_gen, sent_sample_seq, sent_jump_seq; } PendingScroll;
typedef struct { AmIosIndexEntry *entries; uint32_t cap, count; } IosIndex;
typedef struct { uint16_t flags; uint32_t epoch, seq, count, frame_run; uint64_t next_bind; bool may_have_lazy; } PatchHeader;

typedef struct {
  uint32_t node_id, parent_id, child_count, child_cap;
  uint8_t kind, frame_role; uint16_t subtree_h; uint32_t field_id;
  int32_t scroll_content_h, x, y, w, h;
  uint32_t last_create, last_frame, scroll_jump_seq, committed_text_rev, local_text_rev, last_scroll_sample_seq;
  uint16_t text_len; uint8_t native_kind_len, _pad17;
  bool has_frame, owns_children, reparented, saw_text, saw_text_rev, saw_list_window, saw_scroll_to, scroll_restore;
  int64_t scroll_target_y_q4; uint32_t *children; const uint8_t *text;
  AmIosListWindow list; uint32_t handlers[IOS_EVENT_SLOTS]; uint8_t native_kind[AM_NATIVE_KIND_MAX_BYTES]; uint32_t _pad_tail;
} ShadowNode;

typedef struct ShadowTree {
  const struct ShadowTree *base; ShadowNode *nodes; IosIndex ids, fields, lists;
  uint32_t count, cap, root_id; ShadowPresentation present[AM_IOS_MAX_PRESENT_DEPTH];
  uint8_t present_count; bool owns_present, oom;
} ShadowTree;

struct AmIosHost {
  AmApp *app; uint32_t profile; AMUIKitOps ops; void *ops_ctx; ShadowTree live, stage;
  uint32_t committed_view_epoch, committed_frame_seq, measure_env_gen; int32_t display_scale_q4, prev_scale_q4;
  IosViewportEnv w3_env, pend_w3_env; bool w3_has_env, pending_w3_env, pending_scale_rollback;
  IosDlSlot dl_fifo[16];
  uint32_t dl_head, dl_count; uint64_t next_bind_incarnation; AmBpOp *decoded_ops; uint32_t decoded_ops_cap;
  PendingScroll *pending_scrolls; IosIndex pending_idx; uint32_t pending_scroll_count, pending_scroll_cap;
  bool apply_in_progress, bulk_update_in_progress, full_reset_in_progress, deferred_destroy, needs_full_reset;
  AmAmbsHostGate ambs_gate; uint8_t *ambs_buf; bool ambs_gate_active;
  AmVarList varlist; int32_t *varlist_heights; int64_t *varlist_bit; bool varlist_inited;
#if !defined(ALIEN_TOUCH_RELEASE) && !defined(ALIEN_TOUCH_AOT_ONLY)
  AmDevTape *dev_tape; bool dev_tape_recording; const uint8_t *tape_pending; size_t tape_pending_len;
#endif
#ifdef IOS_HAS_OWNER_THREAD
  pthread_t owner_thread;
#endif
};

/* Compile-time LP64/ABI pinning for all structs, fields, signedness, and constants mirrored in lib/touch/am_ios_leaf_s.aln. */
#define IOS_OFF(T, f, o) (offsetof(T, f) == (o))
#define IOS_U8(T, f) _Generic((((const T *)0)->f), uint8_t: 1, default: 0)
#define IOS_U16(T, f) _Generic((((const T *)0)->f), uint16_t: 1, default: 0)
#define IOS_BOOL(T, f) _Generic((((const T *)0)->f), bool: 1, default: 0)
#define IOS_U32(T, f) _Generic((((const T *)0)->f), uint32_t: 1, default: 0)
#define IOS_I32(T, f) _Generic((((const T *)0)->f), int32_t: 1, default: 0)
#define IOS_I64(T, f) _Generic((((const T *)0)->f), int64_t: 1, default: 0)
#define IOS_U64(T, f) _Generic((((const T *)0)->f), uint64_t: 1, default: 0)
_Static_assert(sizeof(void *) == 8U && sizeof(size_t) == 8U && sizeof(bool) == 1U &&
               sizeof(IosViewportEnv) == 7U * sizeof(int32_t) && AM_NATIVE_KIND_MAX_BYTES == 64U &&
               AM_IOS_IDX_GET == 0 && AM_IOS_IDX_PUT == 1 && AM_IOS_IDX_ERASE == 2 &&
               AM_IOS_PEND_SLOT == 0 && AM_IOS_PEND_RM == 1 && AM_IOS_PEND_ACKS == 2 && AM_IOS_PEND_JUMPS == 3 &&
               AM_IOS_WALK_ANC == 0 && AM_IOS_WALK_DEPTH == 1 && AM_IOS_WALK_PUBCNT == 2 && AM_IOS_WALK_INS == 3 && AM_IOS_WALK_ROOT == 4 &&
               AM_IOS_LIFE_INIT == 0 && AM_IOS_LIFE_COPY == 1 && AM_IOS_LIFE_PUB1 == 2 && AM_IOS_LIFE_RM == 3 && AM_IOS_LIFE_PUBFULL == 4 &&
               AM_IOS_CH_FIND == 0 && AM_IOS_CH_INS == 1 && AM_IOS_CH_RM == 2 && AM_IOS_CH_MV == 3 &&
               AM_IOS_NODE_FRAME == 0 && AM_IOS_NODE_PROJY == 1 && AM_IOS_NODE_SCROLL == 2 && AM_IOS_NODE_LROW == 3 &&
               AM_IOS_NODE_P2DEF == 4 && AM_IOS_NODE_P1MUT == 5 && AM_IOS_NODE_LREV == 6 &&
               AM_IOS_PRES_HAS == 0 && AM_IOS_PRES_DUPS == 1 && AM_IOS_MISC_OPS == 0 && AM_IOS_MISC_PHDR == 1 &&
               AM_IOS_MISC_AMMQ == 2 && AM_IOS_MISC_STICKY == 3 && AM_IOS_MISC_NOOP == 4 &&
               sizeof(IosDlSlot) == 2056U && IOS_OFF(IosDlSlot, code_epoch, 0U) && IOS_U32(IosDlSlot, code_epoch) &&
               IOS_OFF(IosDlSlot, len, 4U) && IOS_U16(IosDlSlot, len) && IOS_OFF(IosDlSlot, route, 6U) &&
               IOS_U8(IosDlSlot, route[0]) && sizeof(((const IosDlSlot *)0)->route) == 2049U &&
               IOS_OFF(IosViewportEnv, w, 0U) && IOS_I32(IosViewportEnv, w) && IOS_OFF(IosViewportEnv, h, 4U) && IOS_I32(IosViewportEnv, h) &&
               IOS_OFF(IosViewportEnv, st, 8U) && IOS_I32(IosViewportEnv, st) && IOS_OFF(IosViewportEnv, sb, 12U) && IOS_I32(IosViewportEnv, sb) &&
               IOS_OFF(IosViewportEnv, sl, 16U) && IOS_I32(IosViewportEnv, sl) && IOS_OFF(IosViewportEnv, sr, 20U) && IOS_I32(IosViewportEnv, sr) &&
               IOS_OFF(IosViewportEnv, kb, 24U) && IOS_I32(IosViewportEnv, kb),
               "LP64/selector ABI drift");
_Static_assert(sizeof(AmIosIndexEntry) == 8U && IOS_OFF(AmIosIndexEntry, key, 0U) && IOS_U32(AmIosIndexEntry, key) &&
               IOS_OFF(AmIosIndexEntry, value, 4U) && IOS_U32(AmIosIndexEntry, value) && sizeof(PendingScroll) == 32U &&
               IOS_OFF(PendingScroll, list_id, 0U) && IOS_U32(PendingScroll, list_id) && IOS_OFF(PendingScroll, logical_scroll_y_q4, 8U) &&
               IOS_I64(PendingScroll, logical_scroll_y_q4) && IOS_OFF(PendingScroll, sent_scroll_gen, 16U) && IOS_U32(PendingScroll, sent_scroll_gen) &&
               IOS_OFF(PendingScroll, sent_sample_seq, 20U) && IOS_U32(PendingScroll, sent_sample_seq) && IOS_OFF(PendingScroll, sent_jump_seq, 24U) &&
               IOS_U32(PendingScroll, sent_jump_seq) && sizeof(AmScrollAckReceipt) == 12U && IOS_OFF(AmScrollAckReceipt, list_id, 0U) &&
               IOS_U32(AmScrollAckReceipt, list_id) && IOS_OFF(AmScrollAckReceipt, origin_scroll_gen, 4U) && IOS_U32(AmScrollAckReceipt, origin_scroll_gen) &&
               IOS_OFF(AmScrollAckReceipt, sample_seq, 8U) && IOS_U32(AmScrollAckReceipt, sample_seq) && sizeof(ShadowPresentation) == 32U &&
               IOS_OFF(ShadowPresentation, screen_id, 0U) && IOS_U32(ShadowPresentation, screen_id) && IOS_OFF(ShadowPresentation, root_id, 4U) &&
               IOS_U32(ShadowPresentation, root_id) && sizeof(AmPrimSection) == 24U && IOS_OFF(AmPrimSection, top, 8U) && IOS_I64(AmPrimSection, top) &&
               IOS_OFF(AmPrimSection, height, 16U) && IOS_I64(AmPrimSection, height) && sizeof(AMUIKitOps) >= 96U &&
               IOS_OFF(AMUIKitOps, reset_all, 0U) && IOS_OFF(AMUIKitOps, create_view, 8U) && IOS_OFF(AMUIKitOps, destroy_view, 16U) &&
               IOS_OFF(AMUIKitOps, set_root, 24U) && IOS_OFF(AMUIKitOps, insert_child, 32U) && IOS_OFF(AMUIKitOps, remove_child, 40U) &&
               IOS_OFF(AMUIKitOps, move_child, 48U) && IOS_OFF(AMUIKitOps, set_frame, 56U) && IOS_OFF(AMUIKitOps, set_prop_i32, 64U) &&
               IOS_OFF(AMUIKitOps, set_prop_str, 72U) && IOS_OFF(AMUIKitOps, unset_prop, 80U) && IOS_OFF(AMUIKitOps, bind_tap, 88U) &&
               IOS_OFF(AmBpOp, a, 8U) && IOS_U32(AmBpOp, a) && IOS_OFF(AmBpOp, b, 12U) && IOS_U32(AmBpOp, b) &&
               IOS_OFF(AmBpOp, list_id, 60U) && IOS_U32(AmBpOp, list_id) && IOS_OFF(AmBpOp, total, 64U) && IOS_U32(AmBpOp, total) &&
               IOS_OFF(AmBpOp, first, 68U) && IOS_U32(AmBpOp, first) && IOS_OFF(AmBpOp, end, 72U) && IOS_U32(AmBpOp, end) &&
               IOS_OFF(AmBpOp, scroll_gen, 76U) && IOS_U32(AmBpOp, scroll_gen) && IOS_OFF(AmBpOp, jump_seq, 80U) && IOS_U32(AmBpOp, jump_seq) &&
               IOS_OFF(AmBpOp, item_h, 84U) && IOS_I32(AmBpOp, item_h) && IOS_OFF(AmBpOp, content_h, 88U) && IOS_I64(AmBpOp, content_h) &&
               IOS_OFF(AmBpOp, origin, 96U) && IOS_I64(AmBpOp, origin) && IOS_OFF(AmBpOp, restore, 104U) && IOS_I64(AmBpOp, restore) &&
               IOS_OFF(AmBpOp, target, 112U) && IOS_I64(AmBpOp, target), "Aux/AmBpOp struct ABI drift");
_Static_assert(sizeof(ShadowNode) == 320U && sizeof(AmIosListWindow) == 72U && IOS_OFF(ShadowNode, node_id, 0U) && IOS_U32(ShadowNode, node_id) &&
               IOS_OFF(ShadowNode, parent_id, 4U) && IOS_U32(ShadowNode, parent_id) && IOS_OFF(ShadowNode, child_count, 8U) && IOS_U32(ShadowNode, child_count) &&
               IOS_OFF(ShadowNode, kind, 16U) && IOS_U8(ShadowNode, kind) && IOS_OFF(ShadowNode, frame_role, 17U) && IOS_U8(ShadowNode, frame_role) &&
               IOS_OFF(ShadowNode, subtree_h, 18U) && IOS_U16(ShadowNode, subtree_h) &&
               IOS_OFF(ShadowNode, field_id, 20U) && IOS_U32(ShadowNode, field_id) && IOS_OFF(ShadowNode, scroll_content_h, 24U) &&
               IOS_I32(ShadowNode, scroll_content_h) && IOS_OFF(ShadowNode, x, 28U) && IOS_I32(ShadowNode, x) && IOS_OFF(ShadowNode, y, 32U) &&
               IOS_I32(ShadowNode, y) && IOS_OFF(ShadowNode, w, 36U) && IOS_I32(ShadowNode, w) && IOS_OFF(ShadowNode, h, 40U) && IOS_I32(ShadowNode, h) &&
               IOS_OFF(ShadowNode, last_create, 44U) && IOS_U32(ShadowNode, last_create) && IOS_OFF(ShadowNode, last_frame, 48U) && IOS_U32(ShadowNode, last_frame) &&
               IOS_OFF(ShadowNode, scroll_jump_seq, 52U) && IOS_U32(ShadowNode, scroll_jump_seq) && IOS_OFF(ShadowNode, committed_text_rev, 56U) &&
               IOS_U32(ShadowNode, committed_text_rev) && IOS_OFF(ShadowNode, local_text_rev, 60U) && IOS_U32(ShadowNode, local_text_rev) &&
               IOS_OFF(ShadowNode, last_scroll_sample_seq, 64U) && IOS_U32(ShadowNode, last_scroll_sample_seq) &&
               IOS_OFF(ShadowNode, text_len, 68U) && IOS_U16(ShadowNode, text_len) && IOS_OFF(ShadowNode, native_kind_len, 70U) &&
               IOS_U8(ShadowNode, native_kind_len) && IOS_OFF(ShadowNode, has_frame, 72U) && IOS_BOOL(ShadowNode, has_frame) &&
               IOS_OFF(ShadowNode, owns_children, 73U) && IOS_BOOL(ShadowNode, owns_children) && IOS_OFF(ShadowNode, reparented, 74U) &&
               IOS_BOOL(ShadowNode, reparented) && IOS_OFF(ShadowNode, saw_text, 75U) && IOS_BOOL(ShadowNode, saw_text) &&
               IOS_OFF(ShadowNode, saw_text_rev, 76U) && IOS_BOOL(ShadowNode, saw_text_rev) && IOS_OFF(ShadowNode, saw_list_window, 77U) &&
               IOS_BOOL(ShadowNode, saw_list_window) && IOS_OFF(ShadowNode, saw_scroll_to, 78U) && IOS_BOOL(ShadowNode, saw_scroll_to) &&
               IOS_OFF(ShadowNode, scroll_restore, 79U) && IOS_BOOL(ShadowNode, scroll_restore) && IOS_OFF(ShadowNode, scroll_target_y_q4, 80U) &&
               IOS_I64(ShadowNode, scroll_target_y_q4) && IOS_OFF(ShadowNode, text, 96U) && IOS_OFF(ShadowNode, list, 104U) &&
               IOS_OFF(ShadowNode, handlers, 176U) && IOS_U32(ShadowNode, handlers[0]) && IOS_OFF(ShadowNode, native_kind, 252U) &&
               IOS_OFF(AmIosListWindow, list_id, 0U) && IOS_U32(AmIosListWindow, list_id) && IOS_OFF(AmIosListWindow, total_items, 4U) &&
               IOS_U32(AmIosListWindow, total_items) && IOS_OFF(AmIosListWindow, first_idx, 8U) && IOS_U32(AmIosListWindow, first_idx) &&
               IOS_OFF(AmIosListWindow, end_idx, 12U) && IOS_U32(AmIosListWindow, end_idx) && IOS_OFF(AmIosListWindow, item_h_q4, 16U) &&
               IOS_I32(AmIosListWindow, item_h_q4) && IOS_OFF(AmIosListWindow, content_h_q4, 24U) && IOS_I64(AmIosListWindow, content_h_q4) &&
               IOS_OFF(AmIosListWindow, logical_base_y_q4, 32U) && IOS_I64(AmIosListWindow, logical_base_y_q4) &&
               IOS_OFF(AmIosListWindow, window_origin_y_q4, 40U) && IOS_I64(AmIosListWindow, window_origin_y_q4) &&
               IOS_OFF(AmIosListWindow, restore_scroll_y_q4, 48U) && IOS_I64(AmIosListWindow, restore_scroll_y_q4) &&
               IOS_OFF(AmIosListWindow, scroll_gen, 56U) && IOS_U32(AmIosListWindow, scroll_gen) && IOS_OFF(AmIosListWindow, jump_seq, 60U) &&
               IOS_U32(AmIosListWindow, jump_seq) && IOS_OFF(AmIosListWindow, bind_incarnation, 64U) && IOS_U64(AmIosListWindow, bind_incarnation),
               "ShadowNode/ListWindow ABI drift");
_Static_assert(AM_OK == 0 && AM_ERR_INVALID == -1 && AM_ERR_OVERFLOW == -2 && AM_ERR_MEASURE_ENV == -15 &&
               AM_ERR_EPOCH_EXHAUSTED == -18 && AM_ERR_BUSY == -21 && AM_IOS_ERR_UNSUPPORTED == -100 && AM_IOS_ERR_STALE_EVENT == -102 &&
               AM_EV_TAP == 2 && AM_EV_TEXT_CHANGE == 4 && AM_EV_TOGGLE == 5 && AM_EV_SCROLL == 6 && AM_EV_REFRESH == 12 &&
               AM_EV_PAN == 16 && AM_EV_NATIVE_EVENT == 18 && AM_EV_KIND_MAX_UI == 18 && AM_EV_FLAG_REQUEST_RESET == 1U &&
               AM_GEST_PHASE_BEGIN == 0 && AM_GEST_PHASE_CANCEL == 3 && AM_NATIVE_EVENT_STR_MAX == 4096U &&
               AM_SCALE_Q4_MIN == 16 && AM_SCALE_Q4_MAX == 128 && AM_ROLLOVER_LIMIT == 0xFFFFFF00U &&
               AM_VIEW_TEXT_FIELD == 6 && AM_VIEW_SCROLL_VIEW == 8 && AM_VIEW_LAZY_LIST == 9 && AM_VIEW_TOGGLE == 10 &&
               AM_VIEW_NATIVE == 12 && IOS_NODE_EMPTY == 13 && AM_BP_SET_PROP_I32 == 8 && AM_BP_SET_PROP_STR == 9 &&
               AM_BP_UNSET_PROP == 10 && AM_BP_BIND_EVENT == 11 && AM_BP_LIST_WINDOW == 13 && AM_BP_SCROLL_TO == 14 &&
               AM_BP_SCROLL_RESTORE == 15 && AM_PROP_TEXT_REV == 13 && AM_PROP_FIELD_ID == 16 && AM_PROP_SCROLL_CONTENT_H == 17 &&
               AM_PROP_TEXT == 100 && AM_PROP_NATIVE_KIND == 108 && AM_PROP_NATIVE_CONFIG == 109 && AM_NATIVE_CONFIG_MAX_BYTES == 8192U &&
               AM_IOS_MAX_PRESENT_DEPTH == 8U && AM_MAX_TREE_DEPTH == 256U && AM_MAX_CHILDREN == 65536U && AM_MAX_LAZY_TOTAL == 16777216U &&
               AM_LAZY_ITEM_H_MIN == 16 && AM_LAZY_ITEM_H_MAX == 65536 && AM_MAX_LAZY_ROWS == 256U &&
               AM_WINDOW_SPAN_MAX_PX * INT64_C(256) == INT64_C(536870912) && AM_PHYS_SCROLL_MAX_PX * INT64_C(256) == INT64_C(1073741824) &&
               AM_Q4_COORD_MIN == -536870912 && AM_Q4_COORD_MAX == 536870911 && AM_AMBP_HDR_SIZE == 20U &&
               AM_AMEV_HDR_SIZE == 20U && AM_AMEV_REC_HDR_SIZE == 44U && AM_AMMQ_HDR_SIZE == 24U && AM_AMMR_HDR_SIZE == 24U &&
               AM_MAGIC_AMBP == 0x50424D41U && AM_MAGIC_AMEV == 0x56454D41U && AM_MAGIC_AMMQ == 0x514D4D41U && AM_MAGIC_AMMR == 0x524D4D41U &&
               AM_PROTO_VERSION == 1U && AM_MAX_MEASURE_BATCH == 512U &&
               AM_VARLIST_COORD_MAX == INT64_C(70368744177664) && AM_PRIM_MAX_EXTENT_Q4 == INT64_C(1000000000) &&
               AM_ROLE_CHILD == 2 && AM_ROLE_DETACHED_NEW == 4, "Protocol constant ABI drift");

/* Zero-code ELF .hidden directives keep internal call-leaf helpers out of .dynsym with 0 stubs. */
#if defined(__ELF__) && (defined(__GNUC__) || defined(__clang__))
__asm__(".hidden am_ios_s_index_get\n.hidden am_ios_s_pending_rm\n.hidden am_ios_s_sat_add\n.hidden am_ios_s_utf8_ok\n");
#endif

static bool on_owner_thread(const AmIosHost *h) {
#ifdef IOS_HAS_OWNER_THREAD
  return h && pthread_equal(h->owner_thread, pthread_self()) != 0;
#else
  return h != NULL;
#endif
}
static int owner_status(const AmIosHost *h) { return !h ? AM_ERR_INVALID : (on_owner_thread(h) ? AM_OK : AM_ERR_THREAD); }
static int owned_host_ready(const AmIosHost *h, bool valid) {
  if (!h->app || !valid) return AM_ERR_INVALID;
  return h->apply_in_progress ? AM_ERR_BUSY : AM_OK;
}
static int host_ready_guard(const AmIosHost *h, bool valid) {
  int rc = owner_status(h);
  return rc != AM_OK ? rc : owned_host_ready(h, valid);
}
static void *grow_pow2(void *buf, uint32_t *cap_io, uint64_t need, uint32_t init, uint32_t max_cap, size_t elem_sz) {
  int64_t c = need <= (uint64_t)max_cap ? am_ios_s_grow_cap(*cap_io, (int64_t)need, init, max_cap, (int64_t)elem_sz) : 0;
  void *p = c > 0 ? ios_realloc(buf, (size_t)c * elem_sz) : NULL;
  if (p) *cap_io = (uint32_t)c;
  return p;
}
static void string_clear(IosString *s) { ios_free(s->bytes); *s = (IosString){0}; }
static int string_set(IosString *s, const uint8_t *p, uint16_t len) {
  uint8_t *copy = len ? (uint8_t *)ios_calloc(len, 1U) : NULL;
  if (len && !copy) return AM_ERR_OOM;
  if (len) am_memcpy(copy, p, len);
  string_clear(s); s->bytes = copy; s->len = len; return AM_OK;
}
static uint32_t index_get(const IosIndex *m, uint32_t k) { return (uint32_t)am_ios_s_index_op(U32P(m->entries), (int64_t)m->cap, k, 0); }
static void index_put(IosIndex *m, uint32_t k, uint32_t v) { if (am_ios_s_index_op(U32P(m->entries), U64P(m->cap, AM_IOS_IDX_PUT), k, v) > 0) ++m->count; }
static void index_remove(IosIndex *m, uint32_t k) { if (am_ios_s_index_op(U32P(m->entries), U64P(m->cap, AM_IOS_IDX_ERASE), k, 0) > 0) --m->count; }
static void ios_index_free(IosIndex *m) { ios_free(m->entries); *m = (IosIndex){0}; }
static bool index_reserve(IosIndex *m, uint64_t count) {
  if (count > UINT32_MAX / 2U) return false;
  if (count <= m->cap / 2U) return true;
  int64_t cap = am_ios_s_grow_cap(m->cap, (int64_t)(count * 2U), 16, (int64_t)0x80000000U, (int64_t)sizeof(*m->entries));
  AmIosIndexEntry *p = cap > 0 ? ios_calloc((size_t)cap, sizeof(*p)) : NULL;
  if (!p) return false;
  if (m->cap && am_ios_s_index_rehash(U32P(p), cap, CU32P(m->entries), m->cap) < 0) { ios_free(p); return false; }
  ios_free(m->entries); m->entries = p; m->cap = (uint32_t)cap; return true;
}
static uint32_t pending_slot(const AmIosHost *h, uint32_t list_id) {
  int64_t meta[3] = {h->pending_scroll_count, h->pending_idx.cap, list_id}, s = am_ios_s_pending_op(NULL, U32P(h->pending_idx.entries), NULL, meta, AM_IOS_PEND_SLOT);
  return s >= 0 ? (uint32_t)s : UINT32_MAX;
}
static PendingScroll *pending_get(AmIosHost *h, uint32_t list_id) {
  if (!list_id) return NULL;
  uint32_t slot = pending_slot(h, list_id);
  if (slot != UINT32_MAX) return &h->pending_scrolls[slot];
  uint64_t need = (uint64_t)h->pending_scroll_count + 1U;
  if (need > UINT32_MAX || !index_reserve(&h->pending_idx, need)) return NULL;
  if (need > h->pending_scroll_cap) {
    void *p = grow_pow2(h->pending_scrolls, &h->pending_scroll_cap, need, 8U, UINT32_MAX, sizeof(PendingScroll));
    if (!p) return NULL;
    h->pending_scrolls = (PendingScroll *)p;
  }
  uint32_t idx = h->pending_scroll_count++;
  index_put(&h->pending_idx, list_id, idx + 1U); h->pending_scrolls[idx] = (PendingScroll){.list_id = list_id}; return &h->pending_scrolls[idx];
}
static void pending_retire(AmIosHost *h, const void *extra, uint32_t count, int64_t mode) {
  if (!h->pending_scroll_count || !count) return;
  int64_t meta[3] = {h->pending_scroll_count, h->pending_idx.cap, count};
  int64_t rem = am_ios_s_pending_op(U32P(h->pending_scrolls), U32P(h->pending_idx.entries), CU32P(extra), meta, mode);
  if (rem >= 0) h->pending_scroll_count = h->pending_idx.count = (uint32_t)rem;
}

static void present_clear(ShadowTree *t) {
  if (t->owns_present) for (uint32_t i = 0; i < t->present_count; ++i) string_clear(&t->present[i].title);
  t->present_count = 0; t->owns_present = false;
}
static void tree_clear(ShadowTree *t) {
  for (uint32_t i = 0; i < t->count; ++i) if (t->nodes[i].owns_children) ios_free(t->nodes[i].children);
  present_clear(t); ios_free(t->nodes); ios_index_free(&t->ids); ios_index_free(&t->fields); ios_index_free(&t->lists);
  am_memset(t, 0, sizeof(*t));
}
static int64_t tree_caps(const ShadowTree *t) { return U64P(t->ids.cap, t->base ? t->base->ids.cap : 0U); }
static ShadowNode *node_local(ShadowTree *t, uint32_t id) { uint32_t s = index_get(&t->ids, id); return s ? &t->nodes[s - 1U] : NULL; }
static const ShadowNode *node_find_c(const ShadowTree *t, uint32_t id) {
  int64_t sl = am_ios_s_node_find(CU32P(t->nodes), CU32P(t->ids.entries),
                                  t->base ? CU32P(t->base->nodes) : NULL, t->base ? CU32P(t->base->ids.entries) : NULL, tree_caps(t), id);
  return sl > 0 ? &t->nodes[sl - 1] : (sl < 0 ? &t->base->nodes[-sl - 1] : NULL);
}
static bool tree_reserve(ShadowTree *t, uint64_t count) {
  if (count > UINT32_MAX || !index_reserve(&t->ids, count)) return false;
  if (count <= t->cap) return true;
  ShadowNode *p = grow_pow2(t->nodes, &t->cap, count, 16U, UINT32_MAX, sizeof(*t->nodes));
  return p ? (t->nodes = p, true) : false;
}
static ShadowNode *node_append(ShadowTree *t, uint32_t id) {
  if (!tree_reserve(t, (uint64_t)t->count + 1U)) { t->oom = true; return NULL; }
  index_put(&t->ids, id, ++t->count); return &t->nodes[t->count - 1U];
}
static ShadowNode *node_stage(ShadowTree *t, uint32_t id) {
  ShadowNode *n = node_local(t, id);
  if (n) return n->kind == IOS_NODE_EMPTY ? NULL : n;
  const ShadowNode *old = t->base ? node_find_c(t->base, id) : NULL;
  if (!old || !(n = node_append(t, id))) return NULL;
  (void)am_ios_s_node_life(U32P(n), NULL, CU32P(old), 0, 0, AM_IOS_LIFE_COPY);
  return n;
}
static int tree_create(ShadowTree *t, uint32_t id, uint8_t kind, uint32_t op) {
  if (t->base && node_find_c(t->base, id)) return AM_ERR_INVALID;
  ShadowNode *n = node_local(t, id);
  if (n && n->kind != IOS_NODE_EMPTY) return AM_ERR_INVALID;
  if (!n && !(n = node_append(t, id))) return AM_ERR_OOM;
  (void)am_ios_s_node_life(U32P(n), NULL, NULL, U64P(id, kind),
                           U64P(op, (uint32_t)am_prop_i32_default(AM_PROP_SCROLL_CONTENT_H)), AM_IOS_LIFE_INIT);
  return AM_OK;
}
static void tree_erase(ShadowTree *t, ShadowNode *n) {
  if (n->kind == AM_VIEW_TEXT_FIELD) index_remove(&t->fields, n->field_id);
  if (n->kind == AM_VIEW_LAZY_LIST) index_remove(&t->lists, n->list.list_id);
  ios_free(n->children);
  int64_t rem = am_ios_s_node_life(U32P(t->nodes), U32P(t->ids.entries), NULL, (int64_t)(n - t->nodes),
                                   U64P(t->count, t->ids.cap), AM_IOS_LIFE_RM);
  if (rem >= 0) t->count = t->ids.count = (uint32_t)rem;
}
static void stage_discard(ShadowTree *t) {
  bool dense = t->count >= t->ids.cap / 4U;
  if (dense && t->count) am_memset(t->ids.entries, 0, (size_t)t->ids.cap * sizeof(*t->ids.entries));
  for (uint32_t i = 0; i < t->count; ++i) {
    ShadowNode *n = &t->nodes[i];
    if (!dense) index_remove(&t->ids, n->node_id);
    if (n->owns_children) ios_free(n->children);
    if (n->kind == AM_VIEW_TEXT_FIELD && index_get(&t->fields, n->field_id) == n->node_id) index_remove(&t->fields, n->field_id);
    if (n->kind == AM_VIEW_LAZY_LIST && index_get(&t->lists, n->list.list_id) == n->node_id) index_remove(&t->lists, n->list.list_id);
  }
  t->count = t->ids.count = t->root_id = 0; t->base = NULL; t->oom = false; present_clear(t);
}
static bool is_present_root(const ShadowTree *t, uint32_t id) {
  return am_ios_s_check_present(CU32P(t->present), t->present_count, id, AM_IOS_PRES_HAS) != 0;
}
static int tree_destroy(ShadowTree *t, uint32_t id) {
  ShadowNode *n = node_stage(t, id);
  if (!n || n->parent_id || n->child_count || t->root_id == id || is_present_root(t, id)) return AM_ERR_INVALID;
  if (n->owns_children) ios_free(n->children);
  n->children = NULL; n->owns_children = false; n->kind = IOS_NODE_EMPTY; return AM_OK;
}

static int64_t tree_walk(const ShadowTree *t, int64_t *meta) { /* meta = {AM_IOS_WALK_*, args ...} */
  return am_ios_s_tree_walk(CU32P(t->nodes), CU32P(t->ids.entries), t->base ? CU32P(t->base->nodes) : NULL,
                            t->base ? CU32P(t->base->ids.entries) : NULL, tree_caps(t), meta);
}
static uint32_t height(const ShadowTree *t, uint32_t id, uint32_t guard) {
  const ShadowNode *n = guard <= AM_MAX_TREE_DEPTH ? node_find_c(t, id) : NULL;
  if (!n) return AM_MAX_TREE_DEPTH + 1U;
  uint32_t best = 0;
  for (uint32_t i = 0; i < n->child_count; ++i) { uint32_t h = height(t, n->children[i], guard + 1U); if (h > best) best = h; }
  return best + 1U;
}
static bool subtree_h_grow(ShadowTree *t, uint32_t id, uint16_t min_h) {
  for (uint32_t k = 0; id && k <= AM_MAX_TREE_DEPTH; ++k, ++min_h) {
    const ShadowNode *cn = node_find_c(t, id);
    if (!cn) return true;
    if (min_h > cn->subtree_h) { ShadowNode *sn = node_stage(t, id); if (!sn) return false; sn->subtree_h = min_h; id = sn->parent_id; }
    else id = cn->parent_id;
  }
  return true;
}
static bool stage_pair(ShadowTree *t, uint32_t pid, uint32_t cid, ShadowNode **p, ShadowNode **c) {
  if (!node_stage(t, pid) || !node_stage(t, cid)) return false;
  *p = node_local(t, pid); *c = node_local(t, cid); return true;
}
static bool children_write(ShadowNode *n, uint32_t count) {
  uint32_t cap = n->child_cap;
  if (n->owns_children && count <= cap) return true;
  if (count > cap) {
    int64_t nc = am_ios_s_grow_cap(cap, count, 4, AM_MAX_CHILDREN, (int64_t)sizeof(uint32_t));
    if (nc <= 0) return false;
    cap = (uint32_t)nc;
  }
  uint32_t *p = ios_realloc(n->owns_children ? n->children : NULL, (size_t)cap * sizeof(*p));
  if (!p) return false;
  if (!n->owns_children && n->child_count) am_memcpy(p, n->children, (size_t)n->child_count * sizeof(*p));
  n->children = p; n->child_cap = cap; n->owns_children = true; return true;
}

static int insert_child(ShadowTree *t, uint32_t pid, uint32_t cid, uint32_t at) {
  int64_t m[6] = {AM_IOS_WALK_INS, pid, cid, at, t->root_id, is_present_root(t, cid)};
  int64_t chk = tree_walk(t, m);
  ShadowNode *p, *c;
  if (chk < 0 || !stage_pair(t, pid, cid, &p, &c)) return t->oom ? AM_ERR_OOM : AM_ERR_INVALID;
  if (chk > 0) {
    uint32_t eh = height(t, cid, 0U);
    if (eh > AM_MAX_TREE_DEPTH || (uint32_t)m[1] + eh > AM_MAX_TREE_DEPTH) return AM_ERR_INVALID;
    c->subtree_h = (uint16_t)eh;
  }
  if (!children_write(p, p->child_count + 1U)) return AM_ERR_OOM;
  int64_t nc = am_ios_s_children_op(p->children, p->child_count, cid, U64P(at, AM_IOS_CH_INS));
  if (nc < 0) return AM_ERR_INVALID;
  p->child_count = (uint32_t)nc; c->parent_id = pid; c->reparented = true; c->frame_role = AM_ROLE_CHILD;
  return subtree_h_grow(t, pid, (uint16_t)(c->subtree_h + 1U)) ? AM_OK : AM_ERR_OOM;
}
static int remove_child(ShadowTree *t, uint32_t pid, uint32_t cid) {
  ShadowNode *p, *c;
  if (!stage_pair(t, pid, cid, &p, &c) || c->parent_id != pid ||
      am_ios_s_children_op(p->children, p->child_count, cid, AM_IOS_CH_FIND) == (int64_t)p->child_count)
    return AM_ERR_INVALID;
  if (!children_write(p, p->child_count)) return AM_ERR_OOM;
  int64_t nc = am_ios_s_children_op(p->children, p->child_count, cid, U64P(0U, AM_IOS_CH_RM));
  if (nc < 0) return AM_ERR_INVALID;
  p->child_count = (uint32_t)nc; c->parent_id = 0; c->reparented = true; return AM_OK;
}
static int move_child(ShadowTree *t, uint32_t pid, uint32_t cid, uint32_t to) {
  ShadowNode *p = node_stage(t, pid); const ShadowNode *c = node_find_c(t, cid);
  if (!p || !c || c->parent_id != pid || to >= p->child_count) return AM_ERR_INVALID;
  int64_t from = am_ios_s_children_op(p->children, p->child_count, cid, AM_IOS_CH_FIND);
  if (from == (int64_t)p->child_count) return AM_ERR_INVALID;
  if (from == (int64_t)to) return AM_OK;
  if (!children_write(p, p->child_count)) return AM_ERR_OOM;
  return am_ios_s_children_op(p->children, p->child_count, cid, U64P(to, AM_IOS_CH_MV)) == 0 ? AM_OK : AM_ERR_INVALID;
}
static int parse_present(ShadowTree *t, const AmBpOp *op) {
  if (op->a > AM_IOS_MAX_PRESENT_DEPTH) return AM_ERR_INVALID;
  present_clear(t); t->owns_present = true;
  const uint8_t *p = op->payload + 1U;
  for (uint32_t i = 0; i < op->a; ++i) {
    ShadowPresentation *e = &t->present[i];
    e->screen_id = am_rd_u32(p); e->root_id = am_rd_u32(p + 4); e->kind = p[8]; uint16_t n = am_rd_u16(p + 9);
    ShadowNode *root = node_stage(t, e->root_id);
    if (!root || (root->frame_role != AM_ROLE_PRES_ROOT && root->frame_role != AM_ROLE_DETACHED_NEW)) return AM_ERR_INVALID;
    root->frame_role = AM_ROLE_PRES_ROOT; e->title = (IosString){0};
    int rc = string_set(&e->title, p + 11, n); if (rc != AM_OK) return rc;
    t->present_count++; p += 11U + n;
  }
  return AM_OK;
}

static int validate_identity(ShadowTree *t, IosIndex *m, const IosIndex *base, uint32_t key, uint32_t id) {
  if (!key) return AM_ERR_INVALID;
  uint32_t old = base ? index_get(base, key) : 0U;
  if (old == id) return AM_OK;
  if (index_get(m, key) || (old && node_find_c(t, old))) return AM_ERR_DUP_KEY;
  if (!index_reserve(m, (uint64_t)m->count + 1U)) return AM_ERR_OOM;
  index_put(m, key, id); return AM_OK;
}
static int64_t projected_y(const ShadowNode *p, int32_t y) { return am_ios_s_node_op(NULL, CU32P(p), y, AM_IOS_NODE_PROJY); }
static int validate_final(const AmIosHost *host, ShadowTree *t) {
  if (tree_walk(t, (int64_t[3]){AM_IOS_WALK_ROOT, t->root_id}) != 0 ||
      am_ios_s_check_present(CU32P(t->present), t->present_count, t->root_id, AM_IOS_PRES_DUPS) != 0) return AM_ERR_INVALID;
  for (uint32_t i = 0; i < t->present_count; ++i)
    if (!t->present[i].root_id || tree_walk(t, (int64_t[3]){AM_IOS_WALK_ROOT, t->present[i].root_id}) != 0)
      return AM_ERR_INVALID;
  int64_t s_phys = am_lazy_phys_surface_q4(host->display_scale_q4);
  for (uint32_t i = 0; i < t->count; ++i) {
    ShadowNode *n = &t->nodes[i]; int rc = AM_OK;
    if (n->kind == AM_VIEW_NATIVE && (n->child_count || !n->native_kind_len)) return AM_ERR_INVALID;
    if (n->kind == AM_VIEW_TEXT_FIELD) { if (n->saw_text != n->saw_text_rev) return AM_ERR_INVALID; rc = validate_identity(t, &t->fields, t->base ? &t->base->fields : NULL, n->field_id, n->node_id); }
    else if (n->kind == AM_VIEW_LAZY_LIST) {
      if ((rc = validate_identity(t, &t->lists, t->base ? &t->base->lists : NULL, n->list.list_id, n->node_id)) != AM_OK) return rc;
      if (am_ios_s_validate_lazy(U32P(n), CU32P(t->base ? node_find_c(t->base, n->node_id) : NULL), host->display_scale_q4, s_phys) != 0) return AM_ERR_INVALID;
      for (uint32_t k = 0; k < n->child_count; ++k) { const ShadowNode *r = node_find_c(t, n->children[k]); if (!r || am_ios_s_node_op(U32P(r), CU32P(n), k, AM_IOS_NODE_LROW) != 0) return AM_ERR_INVALID; }
    } else if (n->kind == AM_VIEW_SCROLL_VIEW) rc = (int)am_ios_s_node_op(U32P(n), NULL, host->display_scale_q4, AM_IOS_NODE_SCROLL);
    if (rc != AM_OK) return rc;
  }
  return AM_OK;
}
static void write_shadow_frame(ShadowNode *n, const AmBpOp *op, uint32_t num) { int32_t xywh[4] = {op->x, op->y, op->w, op->h}; (void)am_ios_s_node_op(U32P(n), CU32P(xywh), num, AM_IOS_NODE_FRAME); }
static int stage_frame(ShadowTree *cand, AmBpOp *op, PatchHeader *h, uint32_t i) {
  ShadowNode *n;
  if (cand->base && !h->may_have_lazy && !(n = node_local(cand, op->node_id))) {
    uint32_t slot = index_get(&cand->base->ids, op->node_id); if (!slot) return AM_ERR_INVALID;
    if (cand->base->nodes[slot - 1U].kind != AM_VIEW_SCROLL_VIEW) { op->a = slot; if (h->frame_run == h->count) h->frame_run = i; return AM_OK; }
    n = node_stage(cand, op->node_id);
  } else n = node_stage(cand, op->node_id);
  if (!n || n->kind == IOS_NODE_EMPTY) return AM_ERR_INVALID;
  write_shadow_frame(n, op, i + 1U);
  if (h->may_have_lazy) { const ShadowNode *p = node_find_c(cand, n->parent_id); if (p && p->kind == AM_VIEW_LAZY_LIST) (void)node_stage(cand, p->node_id); }
  return AM_OK;
}
static int flush_frame_run(ShadowTree *cand, const AmBpOp *ops, uint32_t first, uint32_t end) {
  for (uint32_t j = first; j < end; ++j) if (ops[j].a) { ShadowNode *n = node_stage(cand, ops[j].node_id); if (!n) return AM_ERR_OOM; write_shadow_frame(n, &ops[j], j + 1U); }
  return AM_OK;
}
static int pass1_prop(ShadowTree *cand, AmBpOp *decoded) {
  const AmBpOp op = *decoded; const ShadowNode *v = node_find_c(cand, op.node_id);
  if (!v) return AM_ERR_INVALID;
  uint32_t op_pid = (uint32_t)op.op | ((uint32_t)op.prop_id << 16);
  bool mut = am_ios_s_node_op(U32P((uintptr_t)v), NULL, op_pid, AM_IOS_NODE_P1MUT) != 0;
  ShadowNode *n = mut ? node_stage(cand, op.node_id) : NULL;
  if (mut && !n) return AM_ERR_OOM;
  uint32_t def_sch = (op.op == AM_BP_UNSET_PROP && op.prop_id == AM_PROP_SCROLL_CONTENT_H) ? (uint32_t)am_prop_i32_default(op.prop_id) : 0U;
  int64_t r = am_ios_s_pass1_prop(mut ? U32P(n) : U32P((uintptr_t)v), op.op == AM_BP_SET_PROP_STR ? op.str : NULL,
                                  op.op == AM_BP_SET_PROP_STR ? (int64_t)op.str_len : 0, U64P(op_pid, def_sch), op.i32);
  if (r < 0) return (int)r;
  if (r > 0) { decoded->a = (uint32_t)(n - cand->nodes) + 1U; if (op.op == AM_BP_SET_PROP_STR) n->text = op.str; }
  return AM_OK;
}
static int pass1_scroll(const AmIosHost *host, ShadowTree *cand, const AmBpOp *op, bool reset, uint64_t *next_bind) {
  ShadowNode *n = node_stage(cand, op->node_id);
  if (!n) return cand->oom ? AM_ERR_OOM : AM_ERR_INVALID;
  bool has_cb = op->op == AM_BP_BIND_EVENT ? (host->ops.bind_event != NULL)
              : (op->op == AM_BP_LIST_WINDOW ? (host->ops.list_window != NULL) : (host->ops.scroll_to != NULL));
  bool ok = op->op == AM_BP_BIND_EVENT ? am_profile_event_bindable(host->profile, n->kind, op->a) : true;
  int64_t lb = (op->op == AM_BP_LIST_WINDOW && n->kind == AM_VIEW_LAZY_LIST)
                   ? am_lazy_logical_base_q4(op->origin, (int64_t)(op->end - op->first) * op->item_h, op->content_h, host->display_scale_q4) : 0;
  int64_t nb[2] = {(int64_t)*next_bind, lb};
  int64_t fl = (int64_t)op->op | ((int64_t)(reset ? 1 : 0) << 8) | ((int64_t)(has_cb ? 1 : 0) << 9) | ((int64_t)(ok ? 1 : 0) << 10);
  int rc = (int)am_ios_s_pass1_scroll(U32P(n), CU32P(op), nb, fl);
  *next_bind = (uint64_t)nb[0];
  return rc;
}

static int pass1(AmIosHost *host, const uint8_t *buf, size_t len, PatchHeader *h, ShadowTree *cand) {
  int rc = am_ambp_parse_header(buf, len, &h->flags, &h->epoch, &h->seq, &h->count);
  if (rc != AM_OK) return rc;
  bool reset = (h->flags & AMBP_FLAG_FULL_RESET) != 0U;
  int64_t ha = (int64_t)((uint64_t)(reset ? 1U : 0U) | ((uint64_t)(host->needs_full_reset ? 1U : 0U) << 1) | ((uint64_t)h->epoch << 8));
  if (am_ios_s_validate_misc(NULL, 0, ha, U64P(host->committed_view_epoch, h->seq), host->committed_frame_seq, AM_IOS_MISC_PHDR) != 0)
    return AM_ERR_INVALID;
  if (h->count > AM_MAX_PATCH_OPS) return AM_ERR_OOM;
  if (h->count > host->decoded_ops_cap) {
    void *p = grow_pow2(host->decoded_ops, &host->decoded_ops_cap, h->count, 16U, AM_MAX_PATCH_OPS, sizeof(AmBpOp));
    if (!p) return AM_ERR_OOM;
    host->decoded_ops = (AmBpOp *)p;
  }
  if (!reset) {
    cand->base = &host->live; cand->root_id = host->live.root_id; cand->present_count = host->live.present_count;
    am_memcpy(cand->present, host->live.present, (size_t)cand->present_count * sizeof(*cand->present));
  }
  h->frame_run = h->count; h->may_have_lazy = cand->base && cand->base->lists.count;
  uint64_t next_bind = host->next_bind_incarnation; size_t pos = AM_AMBP_HDR_SIZE;
  for (uint32_t i = 0; i < h->count && rc == AM_OK; ++i) {
    AmBpOp *decoded = &host->decoded_ops[i];
    if ((rc = am_ambp_next_op_profile(host->profile, buf, len, &pos, decoded)) != AM_OK) break;
    const AmBpOp op = *decoded;
    if (op.op != AM_BP_SET_FRAME && h->frame_run != h->count) {
      if ((rc = flush_frame_run(cand, host->decoded_ops, h->frame_run, i)) != AM_OK) break;
      h->frame_run = h->count;
    }
    switch (op.op) {
    case AM_BP_CREATE: h->may_have_lazy |= op.a == AM_VIEW_LAZY_LIST; rc = tree_create(cand, op.node_id, (uint8_t)op.a, i + 1U); break;
    case AM_BP_SET_ROOT:
      if (op.node_id) {
        ShadowNode *r = node_stage(cand, op.node_id);
        if (!r || r->parent_id || (r->frame_role != AM_ROLE_MAIN_ROOT && r->frame_role != AM_ROLE_DETACHED_NEW)) { rc = AM_ERR_INVALID; break; }
        r->frame_role = AM_ROLE_MAIN_ROOT;
      }
      cand->root_id = op.node_id; break;
    case AM_BP_PRESENT_STACK: rc = op.a && !host->ops.present_stack ? AM_IOS_ERR_UNSUPPORTED : parse_present(cand, decoded); break;
    case AM_BP_REMOVE_CHILD: rc = remove_child(cand, op.a, op.b); break;
    case AM_BP_DESTROY: rc = tree_destroy(cand, op.node_id); break;
    case AM_BP_MOVE_CHILD: rc = move_child(cand, op.a, op.b, op.c); break;
    case AM_BP_INSERT_CHILD: rc = insert_child(cand, op.a, op.b, op.c); break;
    case AM_BP_SET_PROP_I32: case AM_BP_SET_PROP_STR: case AM_BP_UNSET_PROP: rc = pass1_prop(cand, decoded); break;
    case AM_BP_SET_FRAME: rc = stage_frame(cand, decoded, h, i); break;
    case AM_BP_BIND_EVENT: case AM_BP_LIST_WINDOW: case AM_BP_SCROLL_TO: case AM_BP_SCROLL_RESTORE:
      rc = pass1_scroll(host, cand, decoded, reset, &next_bind); break;
    default: rc = AM_ERR_INVALID; break;
    }
  }
  if (cand->oom) return AM_ERR_OOM;
  if (rc == AM_OK && pos != len) rc = AM_ERR_INVALID;
  h->next_bind = next_bind;
  return rc == AM_OK ? validate_final(host, cand) : rc;
}

static int callback_result(AmIosHost *h, int rc) { return (h->deferred_destroy || rc != AM_OK) ? AM_IOS_ERR_HOST_APPLY : AM_OK; }
static int project_frame(AmIosHost *host, const ShadowNode *n, const ShadowNode *parent) {
  return callback_result(host, host->ops.set_frame(host->ops_ctx, n->node_id, n->x, (int32_t)projected_y(parent, n->y), n->w, n->h));
}
static int pass2_deferred(AmIosHost *host, const ShadowTree *cand, bool may_have_lazy) {
  int rc = AM_OK;
  for (uint32_t i = 0; i < cand->count && rc == AM_OK; ++i) {
    const ShadowNode *n = &cand->nodes[i];
    if (n->kind == IOS_NODE_EMPTY) continue;
    const ShadowNode *parent = may_have_lazy ? node_find_c(cand, n->parent_id) : NULL;
    const ShadowNode *old = (may_have_lazy && !n->last_frame && cand->base) ? node_find_c(cand->base, n->node_id) : NULL;
    const ShadowNode *op = old ? node_find_c(cand->base, old->parent_id) : NULL;
    int64_t dm = am_ios_s_node_op(U32P((uintptr_t)n), CU32P(parent), (may_have_lazy ? 1 : 0) | ((op && op->kind == AM_VIEW_LAZY_LIST) ? 2 : 0), AM_IOS_NODE_P2DEF);
    if (dm & 1) {
      rc = callback_result(host, host->ops.set_prop_str(host->ops_ctx, n->node_id, AM_PROP_TEXT, n->text, n->text_len));
      if (rc == AM_OK) rc = callback_result(host, host->ops.set_prop_i32(host->ops_ctx, n->node_id, AM_PROP_TEXT_REV, am_u32_to_i32(n->committed_text_rev)));
    }
    if (rc == AM_OK && (dm & 2)) {
      rc = callback_result(host, host->ops.list_window(host->ops_ctx, n->node_id, &n->list));
      for (uint32_t c = 0; c < n->child_count && rc == AM_OK; ++c) rc = project_frame(host, node_find_c(cand, n->children[c]), n);
    }
    if (rc == AM_OK && (dm & 4)) rc = callback_result(host, host->ops.scroll_to(host->ops_ctx, n->node_id, n->scroll_target_y_q4, n->scroll_jump_seq, n->list.bind_incarnation, n->scroll_restore));
    if (rc == AM_OK && (dm & 24)) rc = project_frame(host, n, (dm & 8) ? parent : NULL);
  }
  return rc;
}
static int pass2_op(AmIosHost *host, const PatchHeader *h, const ShadowTree *cand, uint32_t i) {
  const AmBpOp op = host->decoded_ops[i]; void *ctx = host->ops_ctx;
  switch (op.op) {
  case AM_BP_CREATE: return host->ops.create_view(ctx, op.node_id, (AmViewKind)op.a);
  case AM_BP_SET_ROOT: return host->ops.set_root(ctx, op.node_id);
  case AM_BP_REMOVE_CHILD: return host->ops.remove_child(ctx, op.a, op.b);
  case AM_BP_DESTROY: return host->ops.destroy_view(ctx, op.node_id);
  case AM_BP_MOVE_CHILD: return host->ops.move_child(ctx, op.a, op.b, op.c);
  case AM_BP_INSERT_CHILD: return host->ops.insert_child(ctx, op.a, op.b, op.c);
  case AM_BP_UNSET_PROP: return host->ops.unset_prop(ctx, op.node_id, op.prop_id);
  case AM_BP_SET_FRAME: return host->ops.set_frame(ctx, op.node_id, op.x, op.y, op.w, op.h);
  case AM_BP_PRESENT_STACK: case AM_BP_LIST_WINDOW: case AM_BP_SCROLL_TO: case AM_BP_SCROLL_RESTORE: return AM_OK;
  case AM_BP_SET_PROP_I32: case AM_BP_SET_PROP_STR:
    if (op.a && cand->nodes[op.a - 1U].kind == AM_VIEW_TEXT_FIELD && i + 1U > cand->nodes[op.a - 1U].last_create) return AM_OK;
    return op.op == AM_BP_SET_PROP_I32 ? host->ops.set_prop_i32(ctx, op.node_id, op.prop_id, op.i32) : host->ops.set_prop_str(ctx, op.node_id, op.prop_id, op.str, (uint16_t)op.str_len);
  case AM_BP_BIND_EVENT: {
    const ShadowNode *n = op.a == AM_EV_SCROLL ? node_find_c(cand, op.node_id) : NULL;
    if (n && i + 1U < n->last_create) n = NULL;
    if (!host->ops.bind_event) return host->ops.bind_tap(ctx, op.node_id, op.b, h->epoch);
    return host->ops.bind_event(ctx, op.node_id, (uint8_t)op.a, op.b, h->epoch, n ? n->list.bind_incarnation : 0U, n && n->kind == AM_VIEW_LAZY_LIST ? n->list.scroll_gen : 0U, n && n->kind == AM_VIEW_LAZY_LIST ? n->list.jump_seq : (n ? n->scroll_jump_seq : 0U));
  }
  default: return AM_ERR_INVALID;
  }
}
static int pass2(AmIosHost *host, const PatchHeader *h, const ShadowTree *cand) {
  int rc = AM_OK; bool prev = host->full_reset_in_progress;
  if (h->flags & AMBP_FLAG_FULL_RESET) {
    host->full_reset_in_progress = true;
    if ((rc = callback_result(host, host->ops.reset_all(host->ops_ctx))) != AM_OK) { host->full_reset_in_progress = prev; return rc; }
  }
  for (uint32_t i = 0; i < h->count && rc == AM_OK; ++i) rc = callback_result(host, pass2_op(host, h, cand, i));
  if (rc == AM_OK) rc = pass2_deferred(host, cand, h->may_have_lazy);
  if (rc == AM_OK && cand->owns_present) {
    AmIosPresentation e[AM_IOS_MAX_PRESENT_DEPTH];
    for (uint32_t i = 0; i < cand->present_count; ++i) e[i] = (AmIosPresentation){cand->present[i].screen_id, cand->present[i].root_id, cand->present[i].kind, cand->present[i].title.bytes, cand->present[i].title.len};
    rc = callback_result(host, host->ops.present_stack ? host->ops.present_stack(host->ops_ctx, e, cand->present_count, h->epoch) : (cand->present_count ? AM_IOS_ERR_UNSUPPORTED : AM_OK));
  }
  host->full_reset_in_progress = prev; return rc == AM_OK ? AM_OK : AM_IOS_ERR_HOST_APPLY;
}
static int measure_once(AmIosHost *host, const AmMeasureEnvelope *m, AmPatchEnvelope *patch, AmMeasureEnvelope *next) {
  if (!host->ops.measure_text || !m->ammq_bytes || m->ammq_len < AM_AMMQ_HDR_SIZE) return AM_IOS_ERR_UNSUPPORTED;
  const uint8_t *q = m->ammq_bytes;
  int64_t cnt64 = am_ios_s_validate_misc(q, (int64_t)m->ammq_len, (int64_t)m->pending_token, host->measure_env_gen, 0, AM_IOS_MISC_AMMQ);
  if (cnt64 < 0) return (int)cnt64;
  uint32_t count = (uint32_t)cnt64; size_t qp = AM_AMMQ_HDR_SIZE, bytes = AM_AMMR_HDR_SIZE + (size_t)count * 12U;
  uint8_t *r = (uint8_t *)ios_calloc(bytes, 1U); if (!r) return AM_ERR_OOM;
  int64_t rhdr[4] = {am_rd_u16(q + 6), (int64_t)m->pending_token, host->measure_env_gen, count};
  (void)am_ios_s_ammq_op(r, (int64_t)bytes, NULL, 0, -1000, rhdr);
  int rc = AM_OK;
  for (uint32_t i = 0; i < count && rc == AM_OK; ++i) {
    int64_t mf[7] = {0}, nqp = am_ios_s_ammq_op(NULL, 0, q, (int64_t)m->ammq_len, (int64_t)qp, mf);
    if (nqp < 0) { rc = AM_ERR_INVALID; break; }
    int32_t w = 0, hh = 0;
    rc = host->ops.measure_text(host->ops_ctx, (uint16_t)mf[1], (uint16_t)mf[2], (int32_t)mf[3], (int32_t)mf[4], (uint16_t)mf[5], q + qp + 20, (uint16_t)mf[6], &w, &hh);
    if (host->deferred_destroy) { rc = AM_IOS_ERR_HOST_APPLY; break; }
    int64_t mr[3] = {mf[0], w, hh};
    if (rc == AM_OK && am_ios_s_ammq_op(r, (int64_t)bytes, NULL, 0, -1 - (int64_t)i, mr) != 0) rc = AM_ERR_INVALID;
    qp = (size_t)nqp;
  }
  if (rc == AM_OK && qp != m->ammq_len) rc = AM_ERR_INVALID;
  if (rc == AM_OK && am_rd_u32(q + 16) != host->measure_env_gen) rc = AM_ERR_STALE;
  if (rc == AM_OK) rc = am_app_provide_measures(host->app, m->pending_token, r, bytes, patch, next);
  ios_free(r); return rc;
}
static void destroy_now(AmIosHost *h) {
  if (!h) return;
  tree_clear(&h->stage); tree_clear(&h->live);
  ios_free(h->pending_scrolls); ios_index_free(&h->pending_idx); ios_free(h->decoded_ops); ios_free(h->ambs_buf); ios_free(h->varlist_heights); ios_free(h->varlist_bit);
#if !defined(ALIEN_TOUCH_RELEASE) && !defined(ALIEN_TOUCH_AOT_ONLY)
  ios_free(h->dev_tape);
#endif
  if (h->app) am_app_destroy(h->app);
  ios_free(h);
}
AmIosHost *am_ios_host_create(uint32_t m, const AMUIKitOps *o, void *c) { return am_ios_host_create_with_config_profile(AM_PROFILE_LEGACY_V1, m, o, c, &AM_SLAB_MAX); }
AmIosHost *am_ios_host_create_with_config(uint32_t m, const AMUIKitOps *o, void *c, const AmSlabConfig *cfg) { return am_ios_host_create_with_config_profile(AM_PROFILE_LEGACY_V1, m, o, c, cfg); }
AmIosHost *am_ios_host_create_with_config_profile(uint32_t profile, uint32_t mask, const AMUIKitOps *ops, void *ctx, const AmSlabConfig *cfg) {
  if (!am_profile_valid(profile) || !ops || !am_ios_s_validate_misc((const uint8_t *)ops, (int64_t)sizeof(*ops), 0, 0, 0, AM_IOS_MISC_OPS) || !am_slab_config_valid(cfg)) return NULL;
  AmIosHost *h = (AmIosHost *)ios_calloc(1, sizeof(*h));
  if (!h || !(h->app = am_app_create_with_config_profile(profile, mask, cfg))) { ios_free(h); return NULL; }
  h->profile = profile; h->ops = *ops; h->ops_ctx = ctx; h->measure_env_gen = 1; h->display_scale_q4 = AM_SCALE_Q4_MIN;
#ifdef IOS_HAS_OWNER_THREAD
  h->owner_thread = pthread_self();
#endif
  return h;
}
uint32_t am_ios_host_profile(const AmIosHost *h) { return on_owner_thread(h) ? h->profile : 0U; }
void am_ios_host_destroy(AmIosHost *h) { if (on_owner_thread(h)) { if (h->apply_in_progress) h->deferred_destroy = true; else destroy_now(h); } }
#ifndef ALIEN_TOUCH_AOT_ONLY
int am_ios_host_load_bytecode(AmIosHost *h, const uint8_t *b, size_t n) { int rc = host_ready_guard(h, b && n); return rc != AM_OK ? rc : am_app_load_bytecode(h->app, b, n); }
#endif
int am_ios_host_register_aot(AmIosHost *h, const AmAotVTable *v) { int rc = host_ready_guard(h, v != NULL); return rc != AM_OK ? rc : am_app_register_aot(h->app, v); }

static bool stage_reserve_publish(ShadowTree *live, const ShadowTree *stage) {
  int64_t cnt = tree_walk(stage, (int64_t[3]){AM_IOS_WALK_PUBCNT, live->count, stage->count});
  return cnt >= 0 && tree_reserve(live, (uint64_t)cnt) &&
         index_reserve(&live->fields, (uint64_t)live->fields.count + stage->fields.count) &&
         index_reserve(&live->lists, (uint64_t)live->lists.count + stage->lists.count);
}
static void stage_publish(ShadowTree *live, ShadowTree *stage) {
  if (!stage->base) {
    int64_t nc = am_ios_s_node_life(U32P(stage->nodes), U32P(stage->ids.entries), NULL, stage->count, stage->ids.cap, AM_IOS_LIFE_PUBFULL);
    if (nc >= 0) stage->count = stage->ids.count = (uint32_t)nc;
    ShadowTree old = *live; *live = *stage; *stage = old;
  } else {
    for (uint32_t i = 0; i < stage->count; ++i)
      if (stage->nodes[i].kind == IOS_NODE_EMPTY) { ShadowNode *old = node_local(live, stage->nodes[i].node_id); if (old) tree_erase(live, old); }
    for (uint32_t i = 0; i < stage->count; ++i) {
      ShadowNode *n = &stage->nodes[i], *dst; if (n->kind == IOS_NODE_EMPTY) continue;
      if (n->last_create) {
        index_put(&live->ids, n->node_id, ++live->count); dst = &live->nodes[live->count - 1U];
        if (n->kind == AM_VIEW_TEXT_FIELD) index_put(&live->fields, n->field_id, n->node_id);
        if (n->kind == AM_VIEW_LAZY_LIST) index_put(&live->lists, n->list.list_id, n->node_id);
      } else { dst = node_local(live, n->node_id); if (n->owns_children) ios_free(dst->children); }
      *dst = *n; (void)am_ios_s_node_life(U32P(dst), NULL, NULL, 0, 0, AM_IOS_LIFE_PUB1); n->owns_children = false;
    }
    live->root_id = stage->root_id;
    if (stage->owns_present) {
      present_clear(live); live->present_count = stage->present_count;
      am_memcpy(live->present, stage->present, (size_t)stage->present_count * sizeof(*stage->present));
      live->owns_present = true; stage->owns_present = false;
    }
  }
  stage_discard(stage);
}

static int apply_patch_locked(AmIosHost *h, const AmPatchEnvelope *e, bool *need_reset, bool commit_turn) {
  if (need_reset) *need_reset = false;
  if (!e || !e->patch_bytes) return AM_ERR_INVALID;
  if (e->measure_env_gen && e->measure_env_gen != h->measure_env_gen) return AM_ERR_STALE;
  PatchHeader ph; ShadowTree *cand = &h->stage;
  int rc = pass1(h, e->patch_bytes, e->patch_len, &ph, cand);
  if (rc == AM_OK && cand->base && !stage_reserve_publish(&h->live, cand)) rc = AM_ERR_OOM;
  if (rc != AM_OK) { stage_discard(cand); return rc; }
  h->next_bind_incarnation = ph.next_bind;
  rc = pass2(h, &ph, cand);
  if (rc == AM_OK && e->measure_env_gen && e->measure_env_gen != h->measure_env_gen) rc = AM_ERR_STALE;
  if (rc == AM_OK && commit_turn) rc = am_app_commit(h->app, e->pending_token);
  if (rc != AM_OK) {
    if (!h->deferred_destroy) (void)h->ops.reset_all(h->ops_ctx);
    stage_discard(cand); tree_clear(&h->live); h->needs_full_reset = true;
    if (need_reset) *need_reset = true;
    return rc;
  }
  pending_retire(h, cand->nodes, cand->count, AM_IOS_PEND_JUMPS);
  for (uint32_t i = ph.frame_run; i < ph.count; ++i)
    if (h->decoded_ops[i].a) write_shadow_frame(&h->live.nodes[h->decoded_ops[i].a - 1U], &h->decoded_ops[i], i + 1U);
  stage_publish(&h->live, cand);
  h->committed_view_epoch = ph.epoch; h->committed_frame_seq = ph.seq; h->needs_full_reset = false;
  return AM_OK;
}

static int ensure_ambs_gate(AmIosHost *h, bool need_buf) {
  if (!h->ambs_gate_active) { int rc = am_ambs_gate_init(&h->ambs_gate, h->ambs_buf, h->ambs_buf ? 65536U : 0U); if (rc != AM_OK) return rc; h->ambs_gate_active = true; }
  if (need_buf && !h->ambs_buf) {
    if (!(h->ambs_buf = (uint8_t *)ios_calloc(1U, 65536U))) return AM_ERR_OOM;
    h->ambs_gate.dst = h->ambs_gate.reader.dst = h->ambs_buf; h->ambs_gate.dst_cap = h->ambs_gate.reader.dst_cap = 65536U;
  }
  return AM_OK;
}
static int ios_apply_patch_entry(AmIosHost *h, const AmPatchEnvelope *e, const uint8_t *ch, size_t len, bool *nr, int kind) {
  int rc = owner_status(h); if (rc != AM_OK) return rc;
  if (kind == 0 && h->ambs_gate_active) kind = 1;
  if (nr) *nr = false;
  bool ok = kind == 0 ? true : (kind == 1 ? (e && e->patch_bytes) : (ch && len && len <= 65536U + AM_AMBS_HDR_SIZE));
  if (!ok) return AM_ERR_INVALID;
  if (h->apply_in_progress) return AM_ERR_BUSY;
  uint32_t ep = 0U, seq = 0U, bl = 0U; const uint8_t *bp = NULL; AmPatchEnvelope aenv = {0};
  if (kind > 0 && (rc = ensure_ambs_gate(h, kind == 2)) != AM_OK) return rc;
  if (kind == 1 && (rc = am_ambs_gate_admit_direct(&h->ambs_gate, e->patch_bytes, e->patch_len, &ep, &seq)) != AM_OK) return rc;
  if (kind == 2) {
    if ((rc = am_ambs_gate_feed_chunk(&h->ambs_gate, ch, (uint32_t)len, &bp, &bl, &ep, &seq)) != AM_OK) return rc;
    aenv.patch_bytes = bp; aenv.patch_len = bl; e = &aenv;
  }
  h->apply_in_progress = true; rc = apply_patch_locked(h, e, nr, false);
  if (kind == 1 && rc == AM_OK) rc = am_ambs_gate_commit_direct(&h->ambs_gate, ep, seq);
  else if (kind == 2) { if (rc == AM_OK) rc = am_ambs_gate_commit_ambs(&h->ambs_gate, ep, seq); else am_ambs_gate_abort_inflight(&h->ambs_gate); }
  h->apply_in_progress = false; if (h->deferred_destroy) destroy_now(h); return rc;
}
int am_ios_host_apply_patch(AmIosHost *h, const AmPatchEnvelope *e, bool *nr) { return ios_apply_patch_entry(h, e, NULL, 0U, nr, 0); }
int am_ios_host_apply_patch_gated(AmIosHost *h, const AmPatchEnvelope *e, bool *nr) { return ios_apply_patch_entry(h, e, NULL, 0U, nr, 1); }
int am_ios_host_apply_ambs_chunk(AmIosHost *h, const uint8_t *ch, size_t len, bool *nr) { return ios_apply_patch_entry(h, NULL, ch, len, nr, 2); }
static int varlist_ready(const AmIosHost *h) { int rc = owner_status(h); return rc != AM_OK ? rc : (h->varlist_inited ? AM_OK : AM_ERR_INVALID); }
int am_ios_host_varlist_init(AmIosHost *h, uint32_t count, int32_t default_h_q4) {
  int rc = owner_status(h); if (rc != AM_OK) return rc;
  if (!count || count > AM_VARLIST_MAX_ITEMS) return AM_ERR_INVALID;
  int32_t *nh = (int32_t *)ios_calloc((size_t)count, sizeof(int32_t));
  int64_t *nb = nh ? (int64_t *)ios_calloc((size_t)count + 1U, sizeof(int64_t)) : NULL;
  if (!nb) { ios_free(nh); return AM_ERR_OOM; }
  AmVarList next = {0};
  if ((rc = am_varlist_init(&next, nh, nb, count, count, NULL, default_h_q4)) != AM_OK) { ios_free(nh); ios_free(nb); return rc; }
  ios_free(h->varlist_heights); ios_free(h->varlist_bit); h->varlist_heights = nh; h->varlist_bit = nb; h->varlist = next; h->varlist_inited = true; return AM_OK;
}
int am_ios_host_varlist_set_height_anchored(AmIosHost *h, uint32_t idx, int32_t nh, uint32_t ai, int64_t os, int64_t vh, int64_t *od, int64_t *ons) {
  int rc = varlist_ready(h); return rc != AM_OK ? rc : am_varlist_set_height_anchored(&h->varlist, idx, nh, ai, os, vh, od, ons);
}
int am_ios_host_varlist_window(const AmIosHost *h, int64_t sy, int64_t vh, uint32_t ov, AmVarListWindow *out) {
  int rc = owner_status(h);
  if (rc != AM_OK) return rc;
  if (!out) return AM_ERR_INVALID;
  *out = (AmVarListWindow){0};
  if (!h->varlist_inited) return AM_ERR_INVALID;
  return am_varlist_window_checked(&h->varlist, sy, vh, ov, out);
}
int am_ios_host_sticky_header(const AmPrimSection *sections, size_t count, int64_t sy, AmPrimPinned *out) {
  if (!out) return AM_ERR_INVALID;
  int64_t v = am_ios_s_validate_misc((const uint8_t *)sections, (sections && count <= 4096U) ? (int64_t)(count * sizeof(*sections)) : 0, (int64_t)(count > 4096U ? 4097U : count), sy, 0, AM_IOS_MISC_STICKY);
  return v <= 0 ? (int)v : (am_prim_sticky_header(sections, count, sy, out) ? 1 : 0);
}

static int finish_turn_locked(AmIosHost *h, int rc, AmPatchEnvelope *p, AmMeasureEnvelope *m) {
  uint32_t rounds = 0;
  while (rc == AM_STATUS_MEASURE_PENDING) {
    if (++rounds > 16U) { am_app_abort(h->app, m->pending_token, AM_ABORT_VALIDATION); return AM_ERR_MEASURE_LIMIT; }
    uint64_t tok = m->pending_token;
    if ((rc = measure_once(h, m, p, m)) < 0) { am_app_abort(h->app, tok, AM_ABORT_VALIDATION); return rc; }
  }
  if (rc != AM_STATUS_PATCH_PENDING) return rc;
  if (am_ios_s_validate_misc(p->patch_bytes, p->patch_bytes ? (int64_t)p->patch_len : 0, am_app_committed_view_epoch(h->app),
                             am_app_committed_frame_seq(h->app), p->consumed_count, AM_IOS_MISC_NOOP) != 0)
    return am_app_commit(h->app, p->pending_token);
  bool reset = false; int ar = apply_patch_locked(h, p, &reset, true);
  if (ar != AM_OK) am_app_abort(h->app, p->pending_token, reset ? AM_ABORT_HOST_RESET : AM_ABORT_VALIDATION);
  else pending_retire(h, p->committed_scroll_acks, p->committed_scroll_ack_count, AM_IOS_PEND_ACKS);
  return ar;
}
#if !defined(ALIEN_TOUCH_RELEASE) && !defined(ALIEN_TOUCH_AOT_ONLY)
static void tape_note_turn(AmIosHost *h, int rc, int out) {
  const uint8_t *b = h->tape_pending; size_t n = h->tape_pending_len; h->tape_pending = NULL; h->tape_pending_len = 0U;
  if (b && out == AM_OK && h->dev_tape_recording && h->dev_tape &&
      (rc == AM_STATUS_PATCH_PENDING || rc == AM_STATUS_MEASURE_PENDING) && am_dev_tape_record(h->dev_tape, b, n) != AM_OK)
    h->dev_tape_recording = false;
}
#endif
static int finish_turn(AmIosHost *h, int rc, AmPatchEnvelope *p, AmMeasureEnvelope *m, const AmEvRec *origin, bool bulk) {
  h->apply_in_progress = true; if (bulk) h->bulk_update_in_progress = true;
  int out = finish_turn_locked(h, rc, p, m);
#if !defined(ALIEN_TOUCH_RELEASE) && !defined(ALIEN_TOUCH_AOT_ONLY)
  tape_note_turn(h, rc, out);
#endif
  if (out == AM_OK && origin && origin->kind == AM_EV_TEXT_CHANGE && h->committed_view_epoch == (uint32_t)origin->arg3) {
    ShadowNode *n = node_local(&h->live, origin->target_node_id);
    if (n) (void)am_ios_s_node_op(U32P(n), NULL, (uint32_t)origin->arg1, AM_IOS_NODE_LREV);
  }
  if (h->pending_w3_env) { h->pending_w3_env = false; if (out == AM_OK) { h->w3_env = h->pend_w3_env; h->w3_has_env = true; } else h->display_scale_q4 = h->prev_scale_q4; }
  if (h->pending_scale_rollback) { h->pending_scale_rollback = false; if (out != AM_OK) h->display_scale_q4 = h->prev_scale_q4; }
  h->apply_in_progress = false; if (bulk) h->bulk_update_in_progress = false;
  if (h->deferred_destroy) destroy_now(h);
  return out;
}
static int step_raw(AmIosHost *h, const uint8_t *b, size_t n, const AmEvRec *origin) {
  int rc = host_ready_guard(h, b && n >= AM_AMEV_HDR_SIZE && n <= AM_EVENT_BUF_MAX_BYTES); if (rc != AM_OK) return rc;
  AmPatchEnvelope p = {0}; AmMeasureEnvelope m = {0};
#if !defined(ALIEN_TOUCH_RELEASE) && !defined(ALIEN_TOUCH_AOT_ONLY)
  if (h->dev_tape_recording) { h->tape_pending = b; h->tape_pending_len = n; }
#endif
  return finish_turn(h, am_app_step(h->app, b, n, &p, &m), &p, &m, origin, false);
}
int am_ios_host_step_raw(AmIosHost *h, const uint8_t *b, size_t n) { return step_raw(h, b, n, NULL); }

#if !defined(ALIEN_TOUCH_RELEASE) && !defined(ALIEN_TOUCH_AOT_ONLY)
/* Unified dev hot-reload & tape-replay turn runner: kind 0=reload, 1=diff, 2=auth, 3=live, 4=tape_replay. */
static int run_dev_reload(AmIosHost *h, int kind, const uint8_t *b, size_t n, const uint8_t *vp, size_t vn,
                          AmReloadAuth *a, uint8_t mac[32], uint32_t fl, void *rep) {
  int rc = owner_status(h);
  if (rc != AM_OK) return rc;
  if (kind == 2 && mac) am_memset(mac, 0, 32);
  if (kind == 4 && rep) { am_memset(rep, 0, sizeof(AmTapeReplayReport)); ((AmTapeReplayReport *)rep)->failed_turn_idx = -1; }
  rc = owned_host_ready(h, kind == 2 ? (a && b) : (kind == 4 ? (b && n) : (b != NULL)));
  if (rc != AM_OK) return rc;
  if (kind == 3 && rep) am_memset(rep, 0, sizeof(AmLiveReloadReport));
  if (kind == 4 && (!h->dev_tape || !h->dev_tape->has_ckpt)) return AM_ERR_INVALID;
  AmPatchEnvelope p = {0}; AmMeasureEnvelope m = {0};
  int sr = kind == 0 ? am_app_hot_reload(h->app, b, n, vp, vn, &p, &m)
         : kind == 1 ? am_app_hot_reload_diff(h->app, b, n, vp, vn, &p, &m)
         : kind == 2 ? am_app_hot_reload_authenticated(h->app, a, b, n, vp, vn, &p, &m, mac)
         : kind == 3 ? am_app_hot_reload_live(h->app, b, n, NULL, 0, fl, &p, &m, (AmLiveReloadReport *)rep)
                     : am_dev_tape_replay_reload(h->app, h->dev_tape, b, n, fl, &p, &m, (AmTapeReplayReport *)rep);
  return finish_turn(h, sr, &p, &m, NULL, true);
}
int am_ios_host_hot_reload(AmIosHost *h, const uint8_t *b, size_t n, const uint8_t *vp, size_t vn) { return run_dev_reload(h, 0, b, n, vp, vn, NULL, NULL, 0, NULL); }
int am_ios_host_hot_reload_diff(AmIosHost *h, const uint8_t *b, size_t n, const uint8_t *vp, size_t vn) { return run_dev_reload(h, 1, b, n, vp, vn, NULL, NULL, 0, NULL); }
int am_ios_host_hot_reload_authenticated(AmIosHost *h, AmReloadAuth *a, const uint8_t *r, size_t rn, const uint8_t *vp, size_t vn, uint8_t mac[32]) { return run_dev_reload(h, 2, r, rn, vp, vn, a, mac, 0, NULL); }
int am_ios_host_hot_reload_live(AmIosHost *h, const uint8_t *b, size_t n, uint32_t fl, AmLiveReloadReport *rep) { return run_dev_reload(h, 3, b, n, NULL, 0, NULL, NULL, fl, rep); }
int am_ios_host_tape_replay_reload(AmIosHost *h, const uint8_t *b, size_t n, uint32_t fl, AmTapeReplayReport *rep) { return run_dev_reload(h, 4, b, n, NULL, 0, NULL, NULL, fl, rep); }
int am_ios_host_tape_start(AmIosHost *h) {
  int rc = host_ready_guard(h, true); if (rc != AM_OK) return rc;
  h->dev_tape_recording = false;
  if (!h->dev_tape && !(h->dev_tape = (AmDevTape *)ios_calloc(1, sizeof(AmDevTape)))) return AM_ERR_OOM;
  am_dev_tape_init(h->dev_tape);
  if ((rc = am_dev_tape_checkpoint(h->dev_tape, h->app)) != AM_OK) { am_dev_tape_init(h->dev_tape); return rc; }
  h->dev_tape_recording = true; return AM_OK;
}
int am_ios_host_tape_stop(AmIosHost *h) { int rc = owner_status(h); return rc != AM_OK ? rc : (h->apply_in_progress ? AM_ERR_BUSY : (h->dev_tape_recording = false, AM_OK)); }
uint32_t am_ios_host_tape_count(const AmIosHost *h) { return on_owner_thread(h) && h->dev_tape ? h->dev_tape->turn_count : 0U; }
bool am_ios_host_tape_recording(const AmIosHost *h) { return on_owner_thread(h) && h->dev_tape_recording; }
#endif
bool am_ios_host_is_bulk_update(const AmIosHost *h) { return on_owner_thread(h) && h->bulk_update_in_progress; }
bool am_ios_host_is_full_reset(const AmIosHost *h) { return on_owner_thread(h) && h->full_reset_in_progress; }

#include "am_ios_reconciler_events.h"
