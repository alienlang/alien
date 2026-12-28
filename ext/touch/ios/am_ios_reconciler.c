/* AMBP v1 reconciler and transactional iOS host adapter. `lib/touch/am_ios_leaf_s.aln` owns the trees, pending scrolls,
 * patches, turns and events, and runs them as steps: am_ios_s_run returns the next request, and host_call answers it with
 * a typed view callback, a core call or memory. C keeps those calls, the owner check and the public ABI. */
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
#if !defined(ALIEN_TOUCH_RELEASE) && !defined(ALIEN_TOUCH_AOT_ONLY)
#define IOS_DEV 1
#endif
#define IOS_DECODE_AHEAD 2048U
#define IOS_DL_SLOTS 16U
#define IOS_DL_BYTES 2056U /* {u32 code epoch, u16 length, route[2049]} */
#define PTR(T, v) ((T *)(uintptr_t)(v))

/* Host words, run-frame words, first states and requests of am_ios_s_run, by their numbers in the leaf. */
enum { W_LIVE_COUNT = 22, W_ROOT = 24, W_EPOCH = 80, W_SEQ, W_GEN, W_SCALE, W_BUSY = 86, W_BULK, W_FULL_RESET, W_DEFER, W_TAPE, W_OPTIONAL,
       W_ADMIT, W_DL_HEAD, W_DL_COUNT, W_BINDS = 124, W_COUNT = 144,
       F_STATE = 10, F_PATCH = 28, F_MEASURE, F_WAS_RESET = 31, F_KIND = 80, F_NODE, F_HANDLER, F_TS, F_A0, F_A1, F_A2, F_EPOCH, F_A4,
       F_AUX, F_BUF = 104, F_LEN, F_STR, F_STR_LEN, F_BULK = 123, F_ENV, F_INC = 131, F_JUMP, F_PROVENANCE, F_COUNT = 152,
       IOS_EVENT = 1, IOS_VIEWPORT = 2, IOS_RAW = 6, IOS_TURN = 20, IOS_PATCH = 40, IOS_DESTROY = 88,
       IOS_RESET_ALL = 16, IOS_MEASURE = 17, IOS_REALLOC = 19, IOS_HEADER, IOS_DECODE, IOS_COMMIT, IOS_ABORT, IOS_PROVIDE,
       IOS_STEP, IOS_RECORD, IOS_DONE = 32 };

struct AmIosHost {
  _Alignas(8) uint32_t w[W_COUNT];
  AmApp *app; uint32_t profile; AMUIKitOps ops; void *ops_ctx; uint8_t dl[IOS_DL_SLOTS * IOS_DL_BYTES];
  AmAmbsHostGate ambs_gate; uint8_t *ambs_buf; bool ambs_gate_active;
  AmVarList varlist; int32_t *varlist_heights; int64_t *varlist_bit; bool varlist_inited;
#ifdef IOS_DEV
  AmDevTape *dev_tape;
#endif
#ifdef IOS_HAS_OWNER_THREAD
  pthread_t owner_thread;
#endif
};

/* Compile-time LP64/ABI pinning for all structs, fields, signedness, and constants mirrored in lib/touch/am_ios_leaf_s.aln. */
#define IOS_OFF(T, f, o) (offsetof(T, f) == (o))
#define IOS_F(T, f, o, ty) (IOS_OFF(T, f, o) && _Generic(((T *)0)->f, ty: 1, default: 0))
#define OP(f, o, ty) IOS_F(AmBpOp, f, o, ty)
#define WIN(f, o, ty) IOS_F(AmIosListWindow, f, o, ty)
#define PATCH(f, o, ty) IOS_F(AmPatchEnvelope, f, o, ty)
_Static_assert(sizeof(void *) == 8U && sizeof(size_t) == 8U && sizeof(int) == 4U && sizeof(AmIosPresentation) == 32 &&
    IOS_F(AmIosPresentation, screen_id, 0, uint32_t) && IOS_F(AmIosPresentation, root_node_id, 4, uint32_t) &&
    IOS_F(AmIosPresentation, pres_kind, 8, uint8_t) && IOS_F(AmIosPresentation, title_utf8, 16, const uint8_t *) &&
    IOS_F(AmIosPresentation, title_len, 24, uint16_t) && AM_PRES_NAV == 1 && AM_PRES_SHEET == 2 && AM_PRES_ALERT == 3, "Presentation ABI drift");
_Static_assert(sizeof(AmIosIndexEntry) == 8 && IOS_F(AmIosIndexEntry, key, 0, uint32_t) && IOS_F(AmIosIndexEntry, value, 4, uint32_t) &&
    sizeof(AmScrollAckReceipt) == 12 && IOS_F(AmScrollAckReceipt, list_id, 0, uint32_t) && IOS_F(AmScrollAckReceipt, origin_scroll_gen, 4, uint32_t) &&
    IOS_F(AmScrollAckReceipt, sample_seq, 8, uint32_t) && sizeof(AmPrimSection) == 24 &&
    IOS_F(AmPrimSection, top, 8, int64_t) && IOS_F(AmPrimSection, height, 16, int64_t), "Auxiliary ABI drift");
_Static_assert(PATCH(pending_token, 0, uint64_t) && PATCH(measure_env_gen, 12, uint32_t) && PATCH(patch_bytes, 16, const uint8_t *) &&
    PATCH(patch_len, 24, uint32_t) && PATCH(consumed_count, 28, uint32_t) && PATCH(committed_scroll_ack_count, 56, uint32_t) &&
    PATCH(committed_scroll_acks, 64, const AmScrollAckReceipt *) && IOS_F(AmMeasureEnvelope, pending_token, 0, uint64_t) &&
    IOS_F(AmMeasureEnvelope, ammq_bytes, 16, const uint8_t *) && IOS_F(AmMeasureEnvelope, ammq_len, 24, uint32_t), "Envelope ABI drift");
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
               OP(jump_seq, 80, uint32_t) && OP(item_h, 84, int32_t) && OP(content_h, 88, int64_t) && OP(origin, 96, int64_t) &&
               OP(restore, 104, int64_t) && OP(target, 112, int64_t) && OP(payload, 120, const uint8_t *) && OP(payload_len, 128, uint32_t),
               "AmBpOp ABI drift");
_Static_assert(sizeof(AmIosListWindow) == 72 && WIN(list_id, 0, uint32_t) && WIN(total_items, 4, uint32_t) &&
               WIN(first_idx, 8, uint32_t) && WIN(end_idx, 12, uint32_t) && WIN(item_h_q4, 16, int32_t) &&
               WIN(content_h_q4, 24, int64_t) && WIN(logical_base_y_q4, 32, int64_t) &&
               WIN(window_origin_y_q4, 40, int64_t) && WIN(restore_scroll_y_q4, 48, int64_t) &&
               WIN(scroll_gen, 56, uint32_t) && WIN(jump_seq, 60, uint32_t) && WIN(bind_incarnation, 64, uint64_t),
               "ListWindow ABI drift");
_Static_assert(AM_OK == 0 && AM_STATUS_MEASURE_PENDING == 1 && AM_STATUS_PATCH_PENDING == 2 && AM_ERR_INVALID == -1 && AM_ERR_OVERFLOW == -2 &&
               AM_ERR_OOM == -7 && AM_ERR_DUP_KEY == -13 && AM_ERR_MEASURE_LIMIT == -14 && AM_ERR_MEASURE_ENV == -15 &&
               AM_ERR_EPOCH_EXHAUSTED == -18 && AM_ERR_BUSY == -21 && AM_IOS_ERR_UNSUPPORTED == -100 && AM_IOS_ERR_HOST_APPLY == -101 &&
               AM_IOS_ERR_STALE_EVENT == -102 && AM_ABORT_VALIDATION == 1 && AM_ABORT_HOST_RESET == 2 && AM_LIFECYCLE_THEME_DARK == 4 &&
               AM_EV_VIEWPORT == 1 && AM_EV_NAV_POP == 7 && AM_EV_EFFECT_RESULT == 9 && AM_EV_INSETS == 13 && AM_EV_DEEP_LINK == 14 && AM_EV_LIFECYCLE == 19 &&
               AM_EV_TAP == 2 && AM_EV_TEXT_CHANGE == 4 && AM_EV_TOGGLE == 5 && AM_EV_SCROLL == 6 && AM_EV_REFRESH == 12 &&
               AM_EV_PAN == 16 && AM_EV_NATIVE_EVENT == 18 && AM_EV_KIND_MAX_UI == 18 && AM_EV_FLAG_REQUEST_RESET == 1U &&
               AM_GEST_PHASE_BEGIN == 0 && AM_GEST_PHASE_CANCEL == 3 && AM_NATIVE_EVENT_STR_MAX == 4096U && AMBP_FLAG_FULL_RESET == 1U &&
               AM_SCALE_Q4_MIN == 16 && AM_SCALE_Q4_MAX == 128 && AM_ROLLOVER_LIMIT == 0xFFFFFF00U &&
               AM_VIEW_TEXT_FIELD == 6 && AM_VIEW_SCROLL_VIEW == 8 && AM_VIEW_LAZY_LIST == 9 && AM_VIEW_TOGGLE == 10 &&
               AM_VIEW_NATIVE == 12 && AM_VIEW_KIND_COUNT_UI == 13 && AM_BP_CREATE == 1 && AM_BP_SET_ROOT == 2 && AM_BP_PRESENT_STACK == 3 &&
               AM_BP_REMOVE_CHILD == 4 && AM_BP_DESTROY == 5 && AM_BP_MOVE_CHILD == 6 && AM_BP_INSERT_CHILD == 7 &&
               AM_BP_SET_FRAME == 12 && AM_BP_SET_PROP_I32 == 8 && AM_BP_SET_PROP_STR == 9 &&
               AM_BP_UNSET_PROP == 10 && AM_BP_BIND_EVENT == 11 && AM_BP_LIST_WINDOW == 13 && AM_BP_SCROLL_TO == 14 &&
               AM_BP_SCROLL_RESTORE == 15 && AM_PROP_TEXT_REV == 13 && AM_PROP_FIELD_ID == 16 && AM_PROP_SCROLL_CONTENT_H == 17 &&
               AM_PROP_TEXT == 100 && AM_PROP_NATIVE_KIND == 108 && AM_PROP_NATIVE_CONFIG == 109 && AM_NATIVE_CONFIG_MAX_BYTES == 8192U &&
               AM_NATIVE_KIND_MAX_BYTES == 64U && AM_MAX_PATCH_OPS == 65536U && AM_EVENT_BUF_MAX_BYTES == 1048576U &&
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
static int owned_host_ready(const AmIosHost *h, bool valid) { return !valid ? AM_ERR_INVALID : (h->w[W_BUSY] ? AM_ERR_BUSY : AM_OK); }
static int host_ready_guard(const AmIosHost *h, bool valid) {
  int rc = owner_status(h);
  return rc != AM_OK ? rc : owned_host_ready(h, valid);
}

/* Requests 1..17: `a` holds the callback's arguments after its context, in order. */
static int view_call(const AmIosHost *h, int64_t k, int64_t *a) {
  const AMUIKitOps *o = &h->ops; void *c = h->ops_ctx;
  uint32_t id = (uint32_t)a[0], b = (uint32_t)a[1], d = (uint32_t)a[2];
  switch (k) {
  case AM_BP_CREATE: return o->create_view(c, id, (AmViewKind)b);
  case AM_BP_SET_ROOT: return o->set_root(c, id);
  case AM_BP_PRESENT_STACK: return o->present_stack(c, PTR(const AmIosPresentation, a[0]), (uint8_t)b, d);
  case AM_BP_REMOVE_CHILD: return o->remove_child(c, id, b);
  case AM_BP_DESTROY: return o->destroy_view(c, id);
  case AM_BP_MOVE_CHILD: return o->move_child(c, id, b, d);
  case AM_BP_INSERT_CHILD: return o->insert_child(c, id, b, d);
  case AM_BP_SET_PROP_I32: return o->set_prop_i32(c, id, (uint16_t)b, (int32_t)a[2]);
  case AM_BP_SET_PROP_STR: return o->set_prop_str(c, id, (uint16_t)b, PTR(const uint8_t, a[2]), (uint16_t)a[3]);
  case AM_BP_UNSET_PROP: return o->unset_prop(c, id, (uint16_t)b);
  case AM_BP_BIND_EVENT:
    return o->bind_event ? o->bind_event(c, id, (uint8_t)b, d, (uint32_t)a[3], (uint64_t)a[4], (uint32_t)a[5], (uint32_t)a[6])
                         : o->bind_tap(c, id, d, (uint32_t)a[3]);
  case AM_BP_SET_FRAME: return o->set_frame(c, id, (int32_t)a[1], (int32_t)a[2], (int32_t)a[3], (int32_t)a[4]);
  case AM_BP_LIST_WINDOW: return o->list_window(c, id, PTR(const AmIosListWindow, a[1]));
  case AM_BP_SCROLL_TO: return o->scroll_to(c, id, a[1], d, (uint64_t)a[3], a[4] != 0);
  case IOS_RESET_ALL: return o->reset_all(c);
  case IOS_MEASURE: default: break;
  }
  int32_t w = 0, hh = 0;
  int rc = o->measure_text(c, (uint16_t)a[0], (uint16_t)a[1], (int32_t)a[2], (int32_t)a[3], (uint16_t)a[4], PTR(const uint8_t, a[5]),
                           (uint16_t)a[6], &w, &hh);
  a[0] = w; a[1] = hh;
  return rc;
}
/* Decode only a little ahead of the tree ops, so a rejected patch costs no more than that: the first op of a batch may have
 * any size, and the others must end within IOS_DECODE_AHEAD bytes of its start. */
static int decode_batch(const AmIosHost *h, int64_t *a) {
  size_t pos = (size_t)a[1], len = (size_t)a[2], near_end = pos + IOS_DECODE_AHEAD < len ? pos + IOS_DECODE_AHEAD : len;
  AmBpOp *ops = PTR(AmBpOp, a[5]);
  int rc = AM_OK;
  for (size_t end = len; a[0] < a[3]; end = near_end, ++a[0])
    if ((rc = am_ambp_next_op_profile(h->profile, PTR(const uint8_t, a[4]), end, &pos, &ops[a[0]])) != AM_OK) break;
  a[1] = (int64_t)pos;
  return rc;
}
static int64_t host_call(AmIosHost *h, int64_t k, int64_t *a, AmPatchEnvelope *p, AmMeasureEnvelope *m) {
  switch (k) {
  case IOS_REALLOC: {
    void *old = PTR(void, a[0]);
    if (a[1]) return (int64_t)(uintptr_t)realloc(old, (size_t)a[1]);
    free(old);
    return 0;
  }
  case IOS_HEADER: {
    uint16_t fl = 0; uint32_t ep = 0, seq = 0, n = 0;
    int rc = am_ambp_parse_header(PTR(const uint8_t, a[0]), (size_t)a[1], &fl, &ep, &seq, &n);
    a[0] = fl; a[1] = ep; a[2] = seq; a[3] = n; a[4] = am_app_committed_view_epoch(h->app); a[5] = am_app_committed_frame_seq(h->app);
    return rc;
  }
  case IOS_DECODE: return decode_batch(h, a);
  case IOS_COMMIT: return am_app_commit(h->app, (uint64_t)a[0]);
  case IOS_ABORT: return am_app_abort(h->app, (uint64_t)a[0], (AmAbortReason)a[1]);
  case IOS_PROVIDE: return am_app_provide_measures(h->app, (uint64_t)a[0], PTR(const uint8_t, a[1]), (size_t)a[2], p, m);
  case IOS_STEP: return am_app_step(h->app, PTR(const uint8_t, a[0]), (size_t)a[1], p, m);
#ifdef IOS_DEV
  case IOS_RECORD: h->w[W_TAPE] = am_dev_tape_record(h->dev_tape, PTR(const uint8_t, a[0]), (size_t)a[1]) == AM_OK; return 0;
#endif
  default: return view_call(h, k, a);
  }
}
static int run_steps(AmIosHost *h, int64_t state, int64_t *f, AmPatchEnvelope *p, AmMeasureEnvelope *m) {
  f[F_STATE] = state; f[F_PATCH] = (int64_t)(uintptr_t)p; f[F_MEASURE] = (int64_t)(uintptr_t)m;
  for (int64_t k; (k = am_ios_s_run(h->w, f)) != IOS_DONE;) f[0] = host_call(h, k, &f[1], p, m);
  return (int)f[0];
}
static void destroy_now(AmIosHost *h) {
  int64_t f[F_COUNT] = {0};
  (void)run_steps(h, IOS_DESTROY, f, NULL, NULL);
  free(h->ambs_buf); free(h->varlist_heights); free(h->varlist_bit);
#ifdef IOS_DEV
  free(h->dev_tape);
#endif
  am_app_destroy(h->app);
  free(h);
}
/* A callback may destroy the host. That waits until the outermost run ends. */
static int settle(AmIosHost *h, int rc) {
  if (h->w[W_DEFER] && !h->w[W_BUSY]) destroy_now(h);
  return rc;
}
static int run_turn(AmIosHost *h, int64_t state, int64_t *f) {
  AmPatchEnvelope p = {0}; AmMeasureEnvelope m = {0};
  return settle(h, run_steps(h, state, f, &p, &m));
}

AmIosHost *am_ios_host_create(uint32_t m, const AMUIKitOps *o, void *c) { return am_ios_host_create_with_config_profile(AM_PROFILE_LEGACY_V1, m, o, c, &AM_SLAB_MAX); }
AmIosHost *am_ios_host_create_with_config(uint32_t m, const AMUIKitOps *o, void *c, const AmSlabConfig *cfg) { return am_ios_host_create_with_config_profile(AM_PROFILE_LEGACY_V1, m, o, c, cfg); }
AmIosHost *am_ios_host_create_with_config_profile(uint32_t profile, uint32_t mask, const AMUIKitOps *ops, void *ctx, const AmSlabConfig *cfg) {
  if (!am_profile_valid(profile) || !ops || !am_ios_s_validate_misc((const uint8_t *)ops, (int64_t)sizeof(*ops), 0, 0, 0, 0) || !am_slab_config_valid(cfg)) return NULL;
  AmIosHost *h = (AmIosHost *)calloc(1, sizeof(*h));
  if (!h || !(h->app = am_app_create_with_config_profile(profile, mask, cfg))) { free(h); return NULL; }
  h->profile = profile; h->ops = *ops; h->ops_ctx = ctx; h->w[W_GEN] = 1; h->w[W_SCALE] = AM_SCALE_Q4_MIN;
  h->w[W_OPTIONAL] = (ops->bind_event != NULL) | (ops->list_window != NULL) << 1 | (ops->scroll_to != NULL) << 2 |
                     (ops->present_stack != NULL) << 3 | (ops->measure_text != NULL) << 4;
  for (uint32_t ev = 0; ev <= AM_EV_KIND_MAX_UI; ++ev) {
    h->w[W_ADMIT] |= (uint32_t)am_profile_event_admitted(profile, ev) << ev;
    for (uint32_t k = 0; k < AM_VIEW_KIND_COUNT_UI; ++k) h->w[W_BINDS + k] |= (uint32_t)am_profile_event_bindable(profile, k, ev) << ev;
  }
#ifdef IOS_HAS_OWNER_THREAD
  h->owner_thread = pthread_self();
#endif
  return h;
}
uint32_t am_ios_host_profile(const AmIosHost *h) { return on_owner_thread(h) ? h->profile : 0U; }
void am_ios_host_destroy(AmIosHost *h) { if (on_owner_thread(h)) { h->w[W_DEFER] = 1; (void)settle(h, AM_OK); } }
#ifndef ALIEN_TOUCH_AOT_ONLY
int am_ios_host_load_bytecode(AmIosHost *h, const uint8_t *b, size_t n) { int rc = host_ready_guard(h, b && n); return rc != AM_OK ? rc : am_app_load_bytecode(h->app, b, n); }
#endif
int am_ios_host_register_aot(AmIosHost *h, const AmAotVTable *v) { int rc = host_ready_guard(h, v != NULL); return rc != AM_OK ? rc : am_app_register_aot(h->app, v); }

static int ensure_ambs_gate(AmIosHost *h, bool need_buf) {
  if (!h->ambs_gate_active) { int rc = am_ambs_gate_init(&h->ambs_gate, h->ambs_buf, h->ambs_buf ? 65536U : 0U); if (rc != AM_OK) return rc; h->ambs_gate_active = true; }
  if (need_buf && !h->ambs_buf) {
    if (!(h->ambs_buf = (uint8_t *)calloc(1U, 65536U))) return AM_ERR_OOM;
    h->ambs_gate.dst = h->ambs_gate.reader.dst = h->ambs_buf; h->ambs_gate.dst_cap = h->ambs_gate.reader.dst_cap = 65536U;
  }
  return AM_OK;
}
static int ios_apply_patch_entry(AmIosHost *h, const AmPatchEnvelope *e, const uint8_t *ch, size_t len, bool *nr, int kind) {
  int rc = owner_status(h); if (rc != AM_OK) return rc;
  if (kind == 0 && h->ambs_gate_active) kind = 1;
  if (nr) *nr = false;
  if ((rc = owned_host_ready(h, kind == 0 || (kind == 1 ? (e && e->patch_bytes) : (ch && len && len <= 65536U + AM_AMBS_HDR_SIZE)))) != AM_OK) return rc;
  uint32_t ep = 0U, seq = 0U; AmPatchEnvelope env = {0};
  if (e) env = *e;
  if (kind > 0 && (rc = ensure_ambs_gate(h, kind == 2)) != AM_OK) return rc;
  if (kind == 1) rc = am_ambs_gate_admit_direct(&h->ambs_gate, env.patch_bytes, env.patch_len, &ep, &seq);
  if (kind == 2) rc = am_ambs_gate_feed_chunk(&h->ambs_gate, ch, (uint32_t)len, &env.patch_bytes, &env.patch_len, &ep, &seq);
  if (rc != AM_OK) return rc;
  int64_t f[F_COUNT] = {0};
  h->w[W_BUSY] = 1; rc = run_steps(h, IOS_PATCH, f, &env, NULL);
  if (nr) *nr = f[F_WAS_RESET] != 0;
  if (rc != AM_OK) { if (kind == 2) am_ambs_gate_abort_inflight(&h->ambs_gate); }
  else if (kind > 0) rc = (kind == 1 ? am_ambs_gate_commit_direct : am_ambs_gate_commit_ambs)(&h->ambs_gate, ep, seq);
  h->w[W_BUSY] = 0; return settle(h, rc);
}
int am_ios_host_apply_patch(AmIosHost *h, const AmPatchEnvelope *e, bool *nr) { return ios_apply_patch_entry(h, e, NULL, 0U, nr, 0); }
int am_ios_host_apply_patch_gated(AmIosHost *h, const AmPatchEnvelope *e, bool *nr) { return ios_apply_patch_entry(h, e, NULL, 0U, nr, 1); }
int am_ios_host_apply_ambs_chunk(AmIosHost *h, const uint8_t *ch, size_t len, bool *nr) { return ios_apply_patch_entry(h, NULL, ch, len, nr, 2); }
int am_ios_host_varlist_init(AmIosHost *h, uint32_t count, int32_t default_h_q4) {
  int rc = owner_status(h); if (rc != AM_OK) return rc;
  if (!count || count > AM_VARLIST_MAX_ITEMS) return AM_ERR_INVALID;
  int32_t *nh = (int32_t *)calloc((size_t)count, sizeof(int32_t));
  int64_t *nb = nh ? (int64_t *)calloc((size_t)count + 1U, sizeof(int64_t)) : NULL;
  AmVarList next = {0};
  if ((rc = nb ? am_varlist_init(&next, nh, nb, count, count, NULL, default_h_q4) : AM_ERR_OOM) != AM_OK) { free(nh); free(nb); return rc; }
  free(h->varlist_heights); free(h->varlist_bit); h->varlist_heights = nh; h->varlist_bit = nb; h->varlist = next; h->varlist_inited = true; return AM_OK;
}
int am_ios_host_varlist_set_height_anchored(AmIosHost *h, uint32_t idx, int32_t nh, uint32_t ai, int64_t os, int64_t vh, int64_t *od, int64_t *ons) {
  int rc = owner_status(h); if (rc != AM_OK) return rc;
  return h->varlist_inited ? am_varlist_set_height_anchored(&h->varlist, idx, nh, ai, os, vh, od, ons) : AM_ERR_INVALID;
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
  int64_t v = am_ios_s_validate_misc((const uint8_t *)sections, (sections && count <= 4096U) ? (int64_t)(count * sizeof(*sections)) : 0, (int64_t)(count > 4096U ? 4097U : count), sy, 0, 3);
  return v <= 0 ? (int)v : (am_prim_sticky_header(sections, count, sy, out) ? 1 : 0);
}
int am_ios_host_step_raw(AmIosHost *h, const uint8_t *b, size_t n) {
  int rc = host_ready_guard(h, b && n >= AM_AMEV_HDR_SIZE && n <= AM_EVENT_BUF_MAX_BYTES); if (rc != AM_OK) return rc;
  int64_t f[F_COUNT] = {[F_BUF] = (int64_t)(uintptr_t)b, [F_LEN] = (int64_t)n};
  return run_turn(h, IOS_RAW, f);
}

#ifdef IOS_DEV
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
  AmPatchEnvelope p = {0}; AmMeasureEnvelope m = {0}; int64_t f[F_COUNT] = {[F_BULK] = 1};
  f[0] = kind == 0 ? am_app_hot_reload(h->app, b, n, vp, vn, &p, &m)
       : kind == 1 ? am_app_hot_reload_diff(h->app, b, n, vp, vn, &p, &m)
       : kind == 2 ? am_app_hot_reload_authenticated(h->app, a, b, n, vp, vn, &p, &m, mac)
       : kind == 3 ? am_app_hot_reload_live(h->app, b, n, NULL, 0, fl, &p, &m, (AmLiveReloadReport *)rep)
                   : am_dev_tape_replay_reload(h->app, h->dev_tape, b, n, fl, &p, &m, (AmTapeReplayReport *)rep);
  return settle(h, run_steps(h, IOS_TURN, f, &p, &m));
}
int am_ios_host_hot_reload(AmIosHost *h, const uint8_t *b, size_t n, const uint8_t *vp, size_t vn) { return run_dev_reload(h, 0, b, n, vp, vn, NULL, NULL, 0, NULL); }
int am_ios_host_hot_reload_diff(AmIosHost *h, const uint8_t *b, size_t n, const uint8_t *vp, size_t vn) { return run_dev_reload(h, 1, b, n, vp, vn, NULL, NULL, 0, NULL); }
int am_ios_host_hot_reload_authenticated(AmIosHost *h, AmReloadAuth *a, const uint8_t *r, size_t rn, const uint8_t *vp, size_t vn, uint8_t mac[32]) { return run_dev_reload(h, 2, r, rn, vp, vn, a, mac, 0, NULL); }
int am_ios_host_hot_reload_live(AmIosHost *h, const uint8_t *b, size_t n, uint32_t fl, AmLiveReloadReport *rep) { return run_dev_reload(h, 3, b, n, NULL, 0, NULL, NULL, fl, rep); }
int am_ios_host_tape_replay_reload(AmIosHost *h, const uint8_t *b, size_t n, uint32_t fl, AmTapeReplayReport *rep) { return run_dev_reload(h, 4, b, n, NULL, 0, NULL, NULL, fl, rep); }
int am_ios_host_tape_start(AmIosHost *h) {
  int rc = host_ready_guard(h, true); if (rc != AM_OK) return rc;
  h->w[W_TAPE] = 0;
  if (!h->dev_tape && !(h->dev_tape = (AmDevTape *)calloc(1, sizeof(AmDevTape)))) return AM_ERR_OOM;
  am_dev_tape_init(h->dev_tape);
  if ((rc = am_dev_tape_checkpoint(h->dev_tape, h->app)) != AM_OK) { am_dev_tape_init(h->dev_tape); return rc; }
  h->w[W_TAPE] = 1; return AM_OK;
}
int am_ios_host_tape_stop(AmIosHost *h) { int rc = host_ready_guard(h, true); if (rc == AM_OK) h->w[W_TAPE] = 0; return rc; }
uint32_t am_ios_host_tape_count(const AmIosHost *h) { return on_owner_thread(h) && h->dev_tape ? h->dev_tape->turn_count : 0U; }
bool am_ios_host_tape_recording(const AmIosHost *h) { return on_owner_thread(h) && h->w[W_TAPE] != 0; }
#endif

#include "am_ios_reconciler_events.h"
