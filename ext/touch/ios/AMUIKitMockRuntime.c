/* AMUIKitOps vtable for the in-memory test double in am_mock_leaf_s.aln (Typed Alien-S). The leaf holds
 * every operation; C keeps the function pointers it cannot take and the re-entrant host destroy. */
#include "AMUIKitMockRuntime.h"

#define MK(T, f, o) (offsetof(T, f) == (o))
#define MKV(f, o) MK(AmMockView, f, o)
#define MKM(f, o) MK(AmMockUIKit, f, o)
/* The leaf reads the mock, a presentation and a list window as little-endian u32 words. */
_Static_assert(sizeof(void *) == 8U && sizeof(bool) == 1U && sizeof(AmMockView) == 3696U &&
               MKV(alive, 0) && MKV(node_id, 4) && MKV(kind, 8) && MKV(parent_id, 12) && MKV(children, 16) &&
               MKV(child_count, 1040) && MKV(x_q4, 1044) && MKV(props, 1060) && MKV(bg_rgba, 1192) &&
               MKV(text, 1208) && MKV(placeholder, 2232) && MKV(text_len, 3256) && MKV(placeholder_len, 3258) &&
               MKV(native_kind, 3260) && MKV(native_kind_len, 3326) && MKV(native_config, 3328) &&
               MKV(native_config_len, 3456) && MKV(handlers, 3460) && MKV(handler_epoch, 3536) &&
               MKV(tap_handler_id, 3612) && MKV(list_id, 3620) && MKV(scroll_gen, 3636) &&
               MKV(bind_incarnation, 3648) && MKV(item_h_q4, 3656) && MKV(content_h_q4, 3664) &&
               MKV(scroll_y_q4, 3688), "mock view leaf ABI");
_Static_assert(sizeof(AmMockUIKit) == 1911104U && MKM(ids, 1892352) && MKM(free_slots, 1900544) &&
               MKM(free_count, 1902592) && MKM(next_slot, 1902596) && MKM(live_count, 1902600) &&
               MKM(root_id, 1902604) && MKM(mutation_calls, 1902608) && MKM(reset_calls, 1902612) &&
               MKM(measure_calls, 1902616) && MKM(last_insert_order, 1902620) && MKM(last_frame_order, 1902624) &&
               MKM(present_order, 1902628) && MKM(presentation, 1902632) && MKM(presentation_titles, 1902888) &&
               MKM(presentation_depth, 1911080) && MKM(fail_on_mutation_n, 1911084) &&
               MKM(destroy_host_on_next_set_frame, 1911088) && MKM(host_for_reentrant_destroy, 1911096) &&
               sizeof(AmIosPresentation) == 32U && MK(AmIosPresentation, root_node_id, 4) &&
               MK(AmIosPresentation, title_utf8, 16) && MK(AmIosPresentation, title_len, 24) &&
               sizeof(AmIosListWindow) == 72U && MK(AmIosListWindow, item_h_q4, 16) &&
               MK(AmIosListWindow, content_h_q4, 24) && MK(AmIosListWindow, restore_scroll_y_q4, 48) &&
               MK(AmIosListWindow, scroll_gen, 56) && MK(AmIosListWindow, bind_incarnation, 64), "mock leaf ABI");
_Static_assert(AM_MOCK_MAX_VIEWS == 512U && AM_MOCK_MAX_CHILDREN == 256U && AM_MOCK_MAX_TEXT == 1024U &&
               AM_OK == 0 && AM_ERR_INVALID == -1 && AM_ERR_OOM == -7 && AM_IOS_ERR_HOST_APPLY == -101 &&
               AM_VIEW_SCROLL_VIEW == 8 && AM_VIEW_LAZY_LIST == 9 && AM_VIEW_NATIVE == 12 &&
               AM_VIEW_KIND_COUNT_UI == 13 && AM_PROP_BG_RGBA == 1 && AM_PROP_FG_RGBA == 2 &&
               AM_PROP_FONT_SIZE_Q4 == 3 && AM_PROP_FONT_WEIGHT == 4 && AM_PROP_OPACITY_Q8 == 8 &&
               AM_PROP_ENABLED == 11 && AM_PROP_SCROLL_CONTENT_H == 17 && AM_PROP_SCALE_Q8 == 23 &&
               AM_PROP_FOCUSED == 32 && AM_PROP_TEXT == 100 && AM_PROP_PLACEHOLDER == 101 &&
               AM_PROP_NATIVE_KIND == 108 && AM_PROP_NATIVE_CONFIG == 109 && AM_NATIVE_KIND_MAX_BYTES == 64U &&
               AM_EV_TAP == 2 && AM_EV_SCROLL == 6 && AM_EV_SWIPE == 11 && AM_EV_REFRESH == 12 &&
               AM_EV_PINCH == 15 && AM_EV_DOUBLE_TAP == 17 && AM_EV_NATIVE_EVENT == 18 &&
               AM_EV_KIND_MAX_UI == 18 && AM_IOS_MAX_PRESENT_DEPTH == 8U && AM_Q4_COORD_MAX == 536870911 &&
               sizeof(((AmMockView *)0)->native_config) == 128U, "mock constants");

#if defined(__GNUC__) || defined(__clang__)
#pragma GCC visibility push(hidden)
#endif
int64_t am_mock_s_find(const uint32_t *m, int64_t id);
int64_t am_mock_s_reset(uint32_t *m);
int64_t am_mock_s_create(uint32_t *m, int64_t id, int64_t kind);
int64_t am_mock_s_destroy(uint32_t *m, int64_t id);
int64_t am_mock_s_root(uint32_t *m, int64_t id);
int64_t am_mock_s_insert(uint32_t *m, int64_t p, int64_t id, int64_t at);
int64_t am_mock_s_remove(uint32_t *m, int64_t p, int64_t id);
int64_t am_mock_s_move(uint32_t *m, int64_t p, int64_t id, int64_t to);
int64_t am_mock_s_frame(uint32_t *m, int64_t id, int64_t x, int64_t y, int64_t w, int64_t h);
int64_t am_mock_s_i32(uint32_t *m, int64_t id, int64_t p, int64_t x);
int64_t am_mock_s_str(uint32_t *m, int64_t id, int64_t p, const uint8_t *s, int64_t n);
int64_t am_mock_s_unset(uint32_t *m, int64_t id, int64_t p);
int64_t am_mock_s_bind(uint32_t *m, int64_t id, int64_t ev, int64_t hd, int64_t ep, int64_t inc,
                              int64_t gen, int64_t jump);
int64_t am_mock_s_present(uint32_t *m, const uint32_t *e, int64_t n);
int64_t am_mock_s_window(uint32_t *m, int64_t id, const uint32_t *w);
int64_t am_mock_s_scroll(uint32_t *m, int64_t id, int64_t y, int64_t seq, int64_t inc);
int64_t am_mock_s_measure(uint32_t *m, int64_t fs, int64_t mw, int64_t ml, const uint8_t *s, int64_t n,
                                 uint32_t *ow, uint32_t *oh);
#if defined(__GNUC__) || defined(__clang__)
#pragma GCC visibility pop
#endif
#define W(c) ((uint32_t *)(void *)(c))

void am_mock_uikit_init(AmMockUIKit *m) { am_memset(m, 0, sizeof(*m)); }
const AmMockView *am_mock_uikit_find(const AmMockUIKit *m, uint32_t id) {
  return (const AmMockView *)(uintptr_t)am_mock_s_find((const uint32_t *)(const void *)m, id);
}
static int reset(void *c) { return (int)am_mock_s_reset(W(c)); }
static int create(void *c, uint32_t id, AmViewKind k) { return (int)am_mock_s_create(W(c), id, (uint32_t)k); }
static int destroy(void *c, uint32_t id) { return (int)am_mock_s_destroy(W(c), id); }
static int root(void *c, uint32_t id) { return (int)am_mock_s_root(W(c), id); }
static int insert(void *c, uint32_t p, uint32_t id, uint32_t at) { return (int)am_mock_s_insert(W(c), p, id, at); }
static int remove_c(void *c, uint32_t p, uint32_t id) { return (int)am_mock_s_remove(W(c), p, id); }
static int move(void *c, uint32_t p, uint32_t id, uint32_t to) { return (int)am_mock_s_move(W(c), p, id, to); }
static int frame(void *c, uint32_t id, int32_t x, int32_t y, int32_t w, int32_t h) {
  int rc = (int)am_mock_s_frame(W(c), id, x, y, w, h);
  if (rc != 1) return rc;
  am_ios_host_destroy(((AmMockUIKit *)c)->host_for_reentrant_destroy); /* the leaf cleared the flag */
  return AM_OK;
}
static int i32(void *c, uint32_t id, uint16_t p, int32_t x) { return (int)am_mock_s_i32(W(c), id, p, x); }
static int str(void *c, uint32_t id, uint16_t p, const uint8_t *s, uint16_t n) {
  return (int)am_mock_s_str(W(c), id, p, s, n);
}
static int unset(void *c, uint32_t id, uint16_t p) { return (int)am_mock_s_unset(W(c), id, p); }
static int bind_event(void *c, uint32_t id, uint8_t ev, uint32_t hd, uint32_t ep,
                      uint64_t incarnation, uint32_t gen, uint32_t jump) {
  return (int)am_mock_s_bind(W(c), id, ev, hd, ep, (int64_t)incarnation, gen, jump);
}
static int tap(void *c, uint32_t id, uint32_t hd, uint32_t ep) { return bind_event(c, id, AM_EV_TAP, hd, ep, 0, 0, 0); }
static int present(void *c, const AmIosPresentation *e, uint8_t n, uint32_t ep) {
  (void)ep; return (int)am_mock_s_present(W(c), (const uint32_t *)(const void *)e, n);
}
static int window(void *c, uint32_t id, const AmIosListWindow *w) {
  return (int)am_mock_s_window(W(c), id, (const uint32_t *)(const void *)w);
}
static int scroll(void *c, uint32_t id, int64_t y, uint32_t seq, uint64_t incarnation, bool restore) {
  (void)restore; return (int)am_mock_s_scroll(W(c), id, y, seq, (int64_t)incarnation);
}
static int measure(void *c, uint16_t fid, uint16_t fw, int32_t fs, int32_t mw, uint16_t ml,
                   const uint8_t *s, uint16_t n, int32_t *ow, int32_t *oh) {
  (void)fid; (void)fw;
  return (int)am_mock_s_measure(W(c), fs, mw, ml, s, n, (uint32_t *)(void *)ow, (uint32_t *)(void *)oh);
}
AMUIKitOps am_mock_uikit_ops(void) {
  return (AMUIKitOps){
      .reset_all = reset, .create_view = create, .destroy_view = destroy, .set_root = root,
      .insert_child = insert, .remove_child = remove_c, .move_child = move, .set_frame = frame,
      .set_prop_i32 = i32, .set_prop_str = str, .unset_prop = unset, .bind_tap = tap,
      .measure_text = measure, .bind_event = bind_event, .present_stack = present,
      .list_window = window, .scroll_to = scroll,
  };
}
