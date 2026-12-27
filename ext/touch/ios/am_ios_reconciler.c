/* Full two-pass AMBP v1 reconciler and transactional iOS host adapter.
 * The staged tree (pass-1 ops, final check, pass-2 plan), index, capacity, pending-scroll, node-lifecycle and
 * validation logic lives in `lib/touch/am_ios_leaf_s.aln` (Typed Alien-S). C keeps allocation, callbacks and publication. */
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
       AM_IOS_LIFE_PUB1 = 2, AM_IOS_LIFE_RM = 3, AM_IOS_LIFE_PUBFULL = 4,
       AM_IOS_NODE_PROJY = 1, AM_IOS_NODE_LREV = 6,
       AM_IOS_STEP_OPS = 0, AM_IOS_STEP_MODALS = 1, AM_IOS_STEP_FINAL = 2, AM_IOS_STEP_PUBCNT = 3, AM_IOS_STEP_PLAN = 4,
       AM_IOS_STEP_LAND = 5, AM_IOS_STEP_LAZY = 256, /* flag: lazy lists may exist */
       AM_IOS_GROW_NODES = 1, AM_IOS_GROW_KIDS = 2, AM_IOS_GROW_FIELDS = 3, AM_IOS_GROW_LISTS = 4, AM_IOS_GROW_NEW_KID = 5,
       AM_IOS_MISC_OPS = 0, AM_IOS_MISC_PHDR = 1, AM_IOS_MISC_AMMQ = 2, AM_IOS_MISC_STICKY = 3, AM_IOS_MISC_NOOP = 4 };
#define IOS_STEP_GROW (INT64_C(1) << 62)
#define IOS_DECODE_AHEAD 2048U

typedef struct { int32_t w, h, st, sb, sl, sr, kb; } IosViewportEnv;
typedef struct { uint32_t code_epoch; uint16_t len; uint8_t route[2049]; } IosDlSlot;
typedef struct { uint32_t list_id; int64_t logical_scroll_y_q4; uint32_t sent_scroll_gen, sent_sample_seq, sent_jump_seq; } PendingScroll;
typedef struct { AmIosIndexEntry *entries; uint32_t cap, count; } IosIndex;
typedef struct {
  uint16_t flags;
  uint32_t epoch, seq, count, frame_run;
  uint64_t next_bind;
  bool may_have_lazy, presenting;
  AmIosPresentation entries[AM_IOS_MAX_PRESENT_DEPTH]; /* Titles borrow the patch only through pass2. */
} PatchHeader;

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
  const struct ShadowTree *base; ShadowNode *nodes; IosIndex ids, fields, lists, base_ids;
  const ShadowNode *base_nodes; /* with base_ids, the base's own fields: see tree_sync */
  uint32_t count, cap;
  struct { uint32_t id, modal[AM_IOS_MAX_PRESENT_DEPTH]; } roots; /* Only root ids outlive the patch. */
  uint32_t present_count, step, arg, end, at, run; /* the last five belong to tree_step */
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
#define IOS_F(T, f, o, ty) (IOS_OFF(T, f, o) && _Generic(((T *)0)->f, ty: 1, default: 0))
#define VP(f, o) IOS_F(IosViewportEnv, f, o, int32_t)
#define OP(f, o, ty) IOS_F(AmBpOp, f, o, ty)
#define NODE(f, o, ty) IOS_F(ShadowNode, f, o, ty)
#define TREE(f, o, ty) IOS_F(ShadowTree, f, o, ty)
#define WIN(f, o, ty) IOS_F(AmIosListWindow, f, o, ty)
_Static_assert(sizeof(void *) == 8U && sizeof(size_t) == 8U && sizeof(bool) == 1U &&
               sizeof(IosViewportEnv) == 7U * sizeof(int32_t) && AM_NATIVE_KIND_MAX_BYTES == 64U &&
               AM_IOS_IDX_GET == 0 && AM_IOS_IDX_PUT == 1 && AM_IOS_IDX_ERASE == 2 &&
               AM_IOS_PEND_SLOT == 0 && AM_IOS_PEND_RM == 1 && AM_IOS_PEND_ACKS == 2 && AM_IOS_PEND_JUMPS == 3 &&
               AM_IOS_LIFE_PUB1 == 2 && AM_IOS_LIFE_RM == 3 && AM_IOS_LIFE_PUBFULL == 4 &&
               AM_IOS_NODE_PROJY == 1 && AM_IOS_NODE_LREV == 6 &&
               AM_IOS_MISC_OPS == 0 && AM_IOS_MISC_PHDR == 1 && AM_IOS_MISC_AMMQ == 2 && AM_IOS_MISC_STICKY == 3 &&
               AM_IOS_MISC_NOOP == 4 && sizeof(IosDlSlot) == 2056U && IOS_F(IosDlSlot, code_epoch, 0, uint32_t) &&
               IOS_F(IosDlSlot, len, 4, uint16_t) && IOS_F(IosDlSlot, route[0], 6, uint8_t) &&
               sizeof(((const IosDlSlot *)0)->route) == 2049U && VP(w, 0) && VP(h, 4) && VP(st, 8) && VP(sb, 12) &&
               VP(sl, 16) && VP(sr, 20) && VP(kb, 24), "LP64/selector ABI drift");
_Static_assert(sizeof(AmIosPresentation) == 32 && IOS_F(AmIosPresentation, screen_id, 0, uint32_t) &&
    IOS_F(AmIosPresentation, root_node_id, 4, uint32_t) && IOS_F(AmIosPresentation, pres_kind, 8, uint8_t) &&
    IOS_F(AmIosPresentation, title_utf8, 16, const uint8_t *) && IOS_F(AmIosPresentation, title_len, 24, uint16_t) &&
    AM_PRES_NAV == 1 && AM_PRES_SHEET == 2 && AM_PRES_ALERT == 3, "Presentation ABI drift");
_Static_assert(sizeof(AmIosIndexEntry) == 8 && IOS_F(AmIosIndexEntry, key, 0, uint32_t) &&
    IOS_F(AmIosIndexEntry, value, 4, uint32_t) && sizeof(PendingScroll) == 32 &&
    IOS_F(PendingScroll, list_id, 0, uint32_t) && IOS_F(PendingScroll, logical_scroll_y_q4, 8, int64_t) &&
    IOS_F(PendingScroll, sent_scroll_gen, 16, uint32_t) && IOS_F(PendingScroll, sent_sample_seq, 20, uint32_t) &&
    IOS_F(PendingScroll, sent_jump_seq, 24, uint32_t) && sizeof(AmScrollAckReceipt) == 12 &&
    IOS_F(AmScrollAckReceipt, list_id, 0, uint32_t) && IOS_F(AmScrollAckReceipt, origin_scroll_gen, 4, uint32_t) &&
    IOS_F(AmScrollAckReceipt, sample_seq, 8, uint32_t) && sizeof(AmPrimSection) == 24 &&
    IOS_F(AmPrimSection, top, 8, int64_t) && IOS_F(AmPrimSection, height, 16, int64_t), "Auxiliary ABI drift");
_Static_assert(sizeof(AMUIKitOps) >= 96 &&
               IOS_OFF(AMUIKitOps, reset_all, 0U) && IOS_OFF(AMUIKitOps, create_view, 8U) && IOS_OFF(AMUIKitOps, destroy_view, 16U) &&
               IOS_OFF(AMUIKitOps, set_root, 24U) && IOS_OFF(AMUIKitOps, insert_child, 32U) && IOS_OFF(AMUIKitOps, remove_child, 40U) &&
               IOS_OFF(AMUIKitOps, move_child, 48U) && IOS_OFF(AMUIKitOps, set_frame, 56U) && IOS_OFF(AMUIKitOps, set_prop_i32, 64U) &&
               IOS_OFF(AMUIKitOps, set_prop_str, 72U) && IOS_OFF(AMUIKitOps, unset_prop, 80U) && IOS_OFF(AMUIKitOps, bind_tap, 88U) &&
               OP(op, 0, uint8_t) && OP(node_id, 4, uint32_t) && OP(c, 16, uint32_t) && OP(prop_id, 20, uint16_t) &&
               OP(i32, 24, int32_t) && OP(x, 28, int32_t) && OP(y, 32, int32_t) && OP(w, 36, int32_t) && OP(h, 40, int32_t) &&
               OP(str, 48, const uint8_t *) && OP(str_len, 56, uint32_t) && OP(a, 8, uint32_t) &&
               OP(b, 12, uint32_t) && OP(list_id, 60, uint32_t) && OP(total, 64, uint32_t) && sizeof(AmBpOp) == 136U &&
               OP(first, 68, uint32_t) && OP(end, 72, uint32_t) && OP(scroll_gen, 76, uint32_t) &&
               OP(jump_seq, 80, uint32_t) && OP(item_h, 84, int32_t) && OP(content_h, 88, int64_t) &&
               OP(origin, 96, int64_t) && OP(restore, 104, int64_t) && OP(target, 112, int64_t), "AmBpOp ABI drift");
_Static_assert(sizeof(ShadowNode) == 320 && NODE(node_id, 0, uint32_t) && NODE(parent_id, 4, uint32_t) &&
               NODE(child_count, 8, uint32_t) && NODE(child_cap, 12, uint32_t) && NODE(kind, 16, uint8_t) && NODE(frame_role, 17, uint8_t) &&
               NODE(subtree_h, 18, uint16_t) && NODE(field_id, 20, uint32_t) && NODE(scroll_content_h, 24, int32_t) &&
               NODE(x, 28, int32_t) && NODE(y, 32, int32_t) && NODE(w, 36, int32_t) && NODE(h, 40, int32_t) &&
               NODE(last_create, 44, uint32_t) && NODE(last_frame, 48, uint32_t) &&
               NODE(scroll_jump_seq, 52, uint32_t) && NODE(committed_text_rev, 56, uint32_t) &&
               NODE(local_text_rev, 60, uint32_t) && NODE(last_scroll_sample_seq, 64, uint32_t) &&
               NODE(text_len, 68, uint16_t) && NODE(native_kind_len, 70, uint8_t) && NODE(has_frame, 72, bool) &&
               NODE(owns_children, 73, bool) && NODE(reparented, 74, bool) && NODE(saw_text, 75, bool) &&
               NODE(saw_text_rev, 76, bool) && NODE(saw_list_window, 77, bool) && NODE(saw_scroll_to, 78, bool) &&
               NODE(scroll_restore, 79, bool) && NODE(scroll_target_y_q4, 80, int64_t) &&
               NODE(children, 88, uint32_t *) && NODE(text, 96, const uint8_t *) && NODE(list, 104, AmIosListWindow) &&
               NODE(handlers[0], 176, uint32_t) && NODE(native_kind[0], 252, uint8_t), "ShadowNode ABI drift");
_Static_assert(IOS_F(IosIndex, entries, 0, AmIosIndexEntry *) && IOS_F(IosIndex, cap, 8, uint32_t) &&
               IOS_F(IosIndex, count, 12, uint32_t) && TREE(base, 0, const ShadowTree *) && TREE(nodes, 8, ShadowNode *) &&
               TREE(ids, 16, IosIndex) && TREE(fields, 32, IosIndex) && TREE(lists, 48, IosIndex) && TREE(base_ids, 64, IosIndex) &&
               TREE(base_nodes, 80, const ShadowNode *) && TREE(count, 88, uint32_t) && TREE(cap, 92, uint32_t) &&
               TREE(roots.id, 96, uint32_t) && TREE(roots.modal[0], 100, uint32_t) && TREE(present_count, 132, uint32_t) &&
               TREE(step, 136, uint32_t) && TREE(arg, 140, uint32_t) && TREE(end, 144, uint32_t) && TREE(at, 148, uint32_t) &&
               TREE(run, 152, uint32_t), "ShadowTree ABI drift");
_Static_assert(sizeof(AmIosListWindow) == 72 && WIN(list_id, 0, uint32_t) && WIN(total_items, 4, uint32_t) &&
               WIN(first_idx, 8, uint32_t) && WIN(end_idx, 12, uint32_t) && WIN(item_h_q4, 16, int32_t) &&
               WIN(content_h_q4, 24, int64_t) && WIN(logical_base_y_q4, 32, int64_t) &&
               WIN(window_origin_y_q4, 40, int64_t) && WIN(restore_scroll_y_q4, 48, int64_t) &&
               WIN(scroll_gen, 56, uint32_t) && WIN(jump_seq, 60, uint32_t) && WIN(bind_incarnation, 64, uint64_t),
               "ListWindow ABI drift");
_Static_assert(AM_OK == 0 && AM_ERR_INVALID == -1 && AM_ERR_OVERFLOW == -2 && AM_ERR_MEASURE_ENV == -15 &&
               AM_ERR_EPOCH_EXHAUSTED == -18 && AM_ERR_BUSY == -21 && AM_IOS_ERR_UNSUPPORTED == -100 && AM_ERR_DUP_KEY == -13 &&
               AM_IOS_ERR_STALE_EVENT == -102 &&
               AM_EV_TAP == 2 && AM_EV_TEXT_CHANGE == 4 && AM_EV_TOGGLE == 5 && AM_EV_SCROLL == 6 && AM_EV_REFRESH == 12 &&
               AM_EV_PAN == 16 && AM_EV_NATIVE_EVENT == 18 && AM_EV_KIND_MAX_UI == 18 && AM_EV_FLAG_REQUEST_RESET == 1U &&
               AM_GEST_PHASE_BEGIN == 0 && AM_GEST_PHASE_CANCEL == 3 && AM_NATIVE_EVENT_STR_MAX == 4096U &&
               AM_SCALE_Q4_MIN == 16 && AM_SCALE_Q4_MAX == 128 && AM_ROLLOVER_LIMIT == 0xFFFFFF00U &&
               AM_VIEW_TEXT_FIELD == 6 && AM_VIEW_SCROLL_VIEW == 8 && AM_VIEW_LAZY_LIST == 9 && AM_VIEW_TOGGLE == 10 &&
               AM_VIEW_NATIVE == 12 && IOS_NODE_EMPTY == 13 && AM_BP_CREATE == 1 && AM_BP_SET_ROOT == 2 && AM_BP_PRESENT_STACK == 3 &&
               AM_BP_REMOVE_CHILD == 4 && AM_BP_DESTROY == 5 && AM_BP_MOVE_CHILD == 6 && AM_BP_INSERT_CHILD == 7 &&
               AM_BP_SET_FRAME == 12 && AM_BP_SET_PROP_I32 == 8 && AM_BP_SET_PROP_STR == 9 &&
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
               AM_VARLIST_COORD_MAX == INT64_C(70368744177664) && AM_PRIM_MAX_EXTENT_Q4 == INT64_C(1000000000), "Protocol constant ABI drift");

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

static void tree_clear(ShadowTree *t) {
  for (uint32_t i = 0; i < t->count; ++i) if (t->nodes[i].owns_children) ios_free(t->nodes[i].children);
  ios_free(t->nodes);
  ios_index_free(&t->ids);
  ios_index_free(&t->fields);
  ios_index_free(&t->lists);
  am_memset(t, 0, sizeof(*t));
}
static ShadowNode *node_local(ShadowTree *t, uint32_t id) { uint32_t s = index_get(&t->ids, id); return s ? &t->nodes[s - 1U] : NULL; }
/* The committed arrays may grow between passes, so every overlay call mirrors them again. */
static uint32_t *tree_sync(ShadowTree *t) {
  t->base_ids = t->base ? t->base->ids : (IosIndex){0};
  t->base_nodes = t->base ? t->base->nodes : NULL;
  return U32P(t);
}
static const ShadowNode *node_find_c(ShadowTree *t, uint32_t id) {
  int64_t sl = am_ios_s_node_find(tree_sync(t), id);
  return sl > 0 ? &t->nodes[sl - 1] : (sl < 0 ? &t->base_nodes[-sl - 1] : NULL);
}
static bool tree_reserve(ShadowTree *t, uint64_t count) {
  if (count > UINT32_MAX || !index_reserve(&t->ids, count)) return false;
  if (count <= t->cap) return true;
  ShadowNode *p = grow_pow2(t->nodes, &t->cap, count, 16U, UINT32_MAX, sizeof(*t->nodes));
  return p ? (t->nodes = p, true) : false;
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
  t->count = t->ids.count = t->roots.id = t->present_count = 0;
  t->base = NULL;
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

/* Grow the one array that the current step ran out of. */
static bool tree_grow(ShadowTree *t, int64_t kind) {
  if (kind == AM_IOS_GROW_NODES) return tree_reserve(t, (uint64_t)t->count + 1U);
  if (kind == AM_IOS_GROW_KIDS || kind == AM_IOS_GROW_NEW_KID) {
    ShadowNode *n = &t->nodes[t->at - 1U];
    return children_write(n, n->child_count + (kind == AM_IOS_GROW_NEW_KID));
  }
  IosIndex *m = kind == AM_IOS_GROW_FIELDS ? &t->fields : &t->lists;
  return index_reserve(m, (uint64_t)m->count + 1U);
}
/* Run one Typed Alien-S tree step for arg = op index, node index or count. C only allocates between its phases. */
static int64_t tree_step(ShadowTree *t, void *op, uint32_t step, uint32_t arg) {
  uint32_t *tr = tree_sync(t);
  t->step = step; t->arg = arg;
  for (int64_t r;;) {
    if ((r = am_ios_s_tree_walk(tr, U32P(op))) < IOS_STEP_GROW) return r;
    if (!tree_grow(t, r - IOS_STEP_GROW)) return AM_ERR_OOM;
  }
}
static int parse_present(ShadowTree *t, const AmBpOp *op, PatchHeader *h) {
  int64_t depth = am_ios_s_present(op->payload, op->payload_len, t->roots.modal, U32P(h->entries));
  if (depth < 0) return AM_ERR_INVALID;
  t->present_count = (uint32_t)depth;
  h->presenting = true;
  return (int)tree_step(t, NULL, AM_IOS_STEP_MODALS, 0);
}
static int pass1_scroll(const AmIosHost *host, ShadowNode *n, const AmBpOp *op, bool reset, uint64_t *next_bind) {
  bool has_cb = op->op == AM_BP_BIND_EVENT ? (host->ops.bind_event != NULL)
              : (op->op == AM_BP_LIST_WINDOW ? (host->ops.list_window != NULL) : (host->ops.scroll_to != NULL));
  bool ok = op->op == AM_BP_BIND_EVENT ? am_profile_event_bindable(host->profile, n->kind, op->a) : true;
  int64_t lb = (op->op == AM_BP_LIST_WINDOW && n->kind == AM_VIEW_LAZY_LIST)
                   ? am_lazy_logical_base_q4(op->origin, (int64_t)(op->end - op->first) * op->item_h, op->content_h, host->display_scale_q4) : 0;
  int64_t nb[2] = {(int64_t)*next_bind, lb};
  int64_t fl = op->op | reset << 8 | has_cb << 9 | ok << 10;
  int rc = (int)am_ios_s_pass1_scroll(U32P(n), CU32P(op), nb, fl);
  *next_bind = (uint64_t)nb[0];
  return rc;
}

static int pass1(AmIosHost *host, const uint8_t *buf, size_t len, PatchHeader *h, ShadowTree *cand) {
  int rc = am_ambp_parse_header(buf, len, &h->flags, &h->epoch, &h->seq, &h->count);
  if (rc != AM_OK) return rc;
  bool reset = (h->flags & AMBP_FLAG_FULL_RESET) != 0U;
  int64_t ha = reset | host->needs_full_reset << 1 | (int64_t)h->epoch << 8;
  if (am_ios_s_validate_misc(NULL, 0, ha, U64P(host->committed_view_epoch, h->seq), host->committed_frame_seq, AM_IOS_MISC_PHDR) != 0)
    return AM_ERR_INVALID;
  if (h->count > AM_MAX_PATCH_OPS) return AM_ERR_OOM;
  if (h->count > host->decoded_ops_cap) {
    void *p = grow_pow2(host->decoded_ops, &host->decoded_ops_cap, h->count, 16U, AM_MAX_PATCH_OPS, sizeof(AmBpOp));
    if (!p) return AM_ERR_OOM;
    host->decoded_ops = (AmBpOp *)p;
  }
  h->presenting = false;
  if (!reset) {
    cand->base = &host->live;
    cand->roots = host->live.roots;
    cand->present_count = host->live.present_count;
  }
  h->may_have_lazy = cand->base && cand->base->lists.count;
  uint64_t next_bind = host->next_bind_incarnation; size_t pos = AM_AMBP_HDR_SIZE;
  cand->end = 0; cand->run = UINT32_MAX;
  /* Decode only a little ahead of the tree ops, so a rejected patch costs no more than that: the first op of a batch may
   * have any size, and the others must end within IOS_DECODE_AHEAD bytes of its start. */
  for (uint32_t i = 0; rc == AM_OK && i < h->count;) {
    size_t near_end = pos + IOS_DECODE_AHEAD < len ? pos + IOS_DECODE_AHEAD : len;
    int bad = AM_OK;
    for (size_t end = len; cand->end < h->count; end = near_end, ++cand->end)
      if ((bad = am_ambp_next_op_profile(host->profile, buf, end, &pos, &host->decoded_ops[cand->end])) != AM_OK) break;
    if (cand->end == i) rc = bad; /* else the ops before it come first, and the next batch decodes it against the whole patch */
    while (rc == AM_OK && i < cand->end) {
      int64_t r = tree_step(cand, host->decoded_ops, AM_IOS_STEP_OPS | (h->may_have_lazy ? AM_IOS_STEP_LAZY : 0U), i);
      h->may_have_lazy = (cand->step & AM_IOS_STEP_LAZY) != 0U;
      const AmBpOp *op = &host->decoded_ops[cand->arg];
      i = r > 0 ? cand->arg + 1U : cand->end;
      if (r <= 0) rc = (int)r;
      else if (op->op == AM_BP_PRESENT_STACK)
        rc = op->a && !host->ops.present_stack ? AM_IOS_ERR_UNSUPPORTED : parse_present(cand, op, h);
      else if (op->op == AM_BP_DESTROY) {
        ShadowNode *d = &cand->nodes[r - 1];
        if (d->owns_children) ios_free(d->children);
        d->children = NULL; d->owns_children = false; d->kind = IOS_NODE_EMPTY;
      } else rc = pass1_scroll(host, &cand->nodes[r - 1], op, reset, &next_bind);
    }
  }
  h->frame_run = cand->run; /* the frames from here to the last op land at publish */
  if (rc == AM_OK && pos != len) rc = AM_ERR_INVALID;
  h->next_bind = next_bind;
  int64_t lim[2] = {host->display_scale_q4, am_lazy_phys_surface_q4(host->display_scale_q4)};
  return rc == AM_OK ? (int)tree_step(cand, lim, AM_IOS_STEP_FINAL, 0) : rc;
}

static int callback_result(AmIosHost *h, int rc) { return (h->deferred_destroy || rc != AM_OK) ? AM_IOS_ERR_HOST_APPLY : AM_OK; }
static int send_frame(AmIosHost *host, const ShadowNode *n, int64_t y) {
  return callback_result(host, host->ops.set_frame(host->ops_ctx, n->node_id, n->x, (int32_t)y, n->w, n->h));
}
static int pass2_deferred(AmIosHost *host, ShadowTree *cand, bool may_have_lazy) {
  int rc = AM_OK;
  uint32_t step = AM_IOS_STEP_PLAN | (may_have_lazy ? AM_IOS_STEP_LAZY : 0U);
  for (int64_t dm, i = 0; rc == AM_OK && (dm = tree_step(cand, NULL, step, (uint32_t)i)) != 0; i = (int64_t)cand->arg + 1) {
    const ShadowNode *n = &cand->nodes[cand->arg];
    if (dm & 1) {
      rc = callback_result(host, host->ops.set_prop_str(host->ops_ctx, n->node_id, AM_PROP_TEXT, n->text, n->text_len));
      if (rc == AM_OK) rc = callback_result(host, host->ops.set_prop_i32(host->ops_ctx, n->node_id, AM_PROP_TEXT_REV, am_u32_to_i32(n->committed_text_rev)));
    }
    if (rc == AM_OK && (dm & 2)) {
      rc = callback_result(host, host->ops.list_window(host->ops_ctx, n->node_id, &n->list));
      for (uint32_t c = 0; c < n->child_count && rc == AM_OK; ++c) {
        const ShadowNode *row = node_find_c(cand, n->children[c]);
        rc = send_frame(host, row, am_ios_s_node_op(NULL, CU32P(n), row->y, AM_IOS_NODE_PROJY));
      }
    }
    if (rc == AM_OK && (dm & 4)) rc = callback_result(host, host->ops.scroll_to(host->ops_ctx, n->node_id, n->scroll_target_y_q4, n->scroll_jump_seq, n->list.bind_incarnation, n->scroll_restore));
    if (rc == AM_OK && (dm & 24)) rc = send_frame(host, n, dm >> 32);
  }
  return rc;
}
static int pass2_op(AmIosHost *host, const PatchHeader *h, ShadowTree *cand, uint32_t i) {
  const AmBpOp *op = &host->decoded_ops[i]; void *ctx = host->ops_ctx;
  switch (op->op) {
  case AM_BP_CREATE: return host->ops.create_view(ctx, op->node_id, (AmViewKind)op->a);
  case AM_BP_SET_ROOT: return host->ops.set_root(ctx, op->node_id);
  case AM_BP_REMOVE_CHILD: return host->ops.remove_child(ctx, op->a, op->b);
  case AM_BP_DESTROY: return host->ops.destroy_view(ctx, op->node_id);
  case AM_BP_MOVE_CHILD: return host->ops.move_child(ctx, op->a, op->b, op->c);
  case AM_BP_INSERT_CHILD: return host->ops.insert_child(ctx, op->a, op->b, op->c);
  case AM_BP_UNSET_PROP: return host->ops.unset_prop(ctx, op->node_id, op->prop_id);
  case AM_BP_SET_FRAME: return host->ops.set_frame(ctx, op->node_id, op->x, op->y, op->w, op->h);
  case AM_BP_PRESENT_STACK: case AM_BP_LIST_WINDOW: case AM_BP_SCROLL_TO: case AM_BP_SCROLL_RESTORE: return AM_OK;
  case AM_BP_SET_PROP_I32: case AM_BP_SET_PROP_STR:
    if (op->a && cand->nodes[op->a - 1U].kind == AM_VIEW_TEXT_FIELD && i + 1U > cand->nodes[op->a - 1U].last_create) return AM_OK;
    return op->op == AM_BP_SET_PROP_I32 ? host->ops.set_prop_i32(ctx, op->node_id, op->prop_id, op->i32) : host->ops.set_prop_str(ctx, op->node_id, op->prop_id, op->str, (uint16_t)op->str_len);
  case AM_BP_BIND_EVENT: {
    const ShadowNode *n = op->a == AM_EV_SCROLL ? node_find_c(cand, op->node_id) : NULL;
    uint64_t inc = 0U; uint32_t gen = 0U, jump = 0U;
    if (!host->ops.bind_event) return host->ops.bind_tap(ctx, op->node_id, op->b, h->epoch);
    if (n && i + 1U >= n->last_create) {
      bool lazy = n->kind == AM_VIEW_LAZY_LIST;
      inc = n->list.bind_incarnation; gen = lazy ? n->list.scroll_gen : 0U; jump = lazy ? n->list.jump_seq : n->scroll_jump_seq;
    }
    return host->ops.bind_event(ctx, op->node_id, (uint8_t)op->a, op->b, h->epoch, inc, gen, jump);
  }
  default: return AM_ERR_INVALID;
  }
}
static int pass2(AmIosHost *host, const PatchHeader *h, ShadowTree *cand) {
  int rc = AM_OK; bool prev = host->full_reset_in_progress;
  if (h->flags & AMBP_FLAG_FULL_RESET) {
    host->full_reset_in_progress = true;
    if ((rc = callback_result(host, host->ops.reset_all(host->ops_ctx))) != AM_OK) { host->full_reset_in_progress = prev; return rc; }
  }
  for (uint32_t i = 0; i < h->count && rc == AM_OK; ++i) rc = callback_result(host, pass2_op(host, h, cand, i));
  if (rc == AM_OK) rc = pass2_deferred(host, cand, h->may_have_lazy);
  if (rc == AM_OK && h->presenting && host->ops.present_stack)
    rc = callback_result(host, host->ops.present_stack(host->ops_ctx, h->entries, (uint8_t)cand->present_count, h->epoch));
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

static bool stage_reserve_publish(ShadowTree *live, ShadowTree *stage) {
  int64_t cnt = tree_step(stage, NULL, AM_IOS_STEP_PUBCNT, live->count);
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
    live->roots = stage->roots;
    live->present_count = stage->present_count;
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
  h->live.end = ph.count;
  if (ph.frame_run < ph.count) (void)tree_step(&h->live, h->decoded_ops, AM_IOS_STEP_LAND, ph.frame_run);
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
