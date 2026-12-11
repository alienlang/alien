/* Full Linux smoke suite for the AMBP v1 iOS adapter and mock UIKit. */
#include "AMUIKitMockRuntime.h"
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static void need(bool ok, const char *s) {
  if (!ok) {
    fprintf(stderr, "iOS smoke: %s\n", s);
    exit(1);
  }
}
static size_t read_file(const char *p, uint8_t *b, size_t cap) {
  FILE *f = fopen(p, "rb");
  need(f != NULL, "open AMBC");
  size_t n = fread(b, 1, cap, f);
  need(n && feof(f) && !ferror(f), "read AMBC");
  need(fclose(f) == 0, "close AMBC");
  return n;
}
static int apply(AmIosHost *h, uint8_t *b, uint32_t n, uint32_t gen,
                 bool *reset) {
  AmPatchEnvelope e;
  am_memset(&e, 0, sizeof(e));
  e.patch_bytes = b;
  e.patch_len = n;
  e.measure_env_gen = gen;
  return am_ios_host_apply_patch(h, &e, reset);
}

typedef struct {
  AmIosHost *host;
  int result;
} WrongThreadCall;

static void *wrong_thread_tap(void *arg) {
  WrongThreadCall *call = arg;
  call->result = am_ios_host_send_tap(call->host, 1, 1, 1, 0);
  return NULL;
}

static void test_counter(AmMockUIKit *m, const char *path) {
  uint8_t bc[4096];
  size_t n = read_file(path, bc, sizeof(bc));
  am_mock_uikit_init(m);
  AMUIKitOps o = am_mock_uikit_ops();
  AmIosHost *h = am_ios_host_create(0, &o, m);
  need(h && am_ios_host_load_bytecode(h, bc, n) == AM_OK, "counter load");
  need(am_ios_host_send_viewport(h, 390 * 16, 844 * 16, 0, 0, 48) == AM_OK,
       "counter viewport");
  const AmMockView *r = am_mock_uikit_find(m, m->root_id);
  need(r && r->kind == AM_VIEW_VSTACK && r->child_count == 2, "counter tree");
  uint32_t label = r->children[0], button = r->children[1];
  for (unsigned i = 0; i <= 12; i++) {
    const AmMockView *l = am_mock_uikit_find(m, label),
                     *b = am_mock_uikit_find(m, button);
    char want[32];
    int z = snprintf(want, sizeof(want), "Count: %u", i);
    need(l && l->text_len == (uint16_t)z && !memcmp(l->text, want, (size_t)z),
         "counter label");
    if (i < 12)
      need(am_ios_host_send_tap(h, button, b->tap_handler_id, b->tap_view_epoch,
                                i) == AM_OK,
           "counter tap");
  }
  need(am_ios_host_send_tap(h, button, 1, 0, 0) == AM_IOS_ERR_STALE_EVENT,
       "stale epoch rejection");
  const uint8_t *ef = NULL;
  uint32_t el = 0;
  need(am_ios_host_read_effects(h, &ef, &el) == AM_OK, "effect read");
  need(am_ios_host_ack_effects(h) == AM_OK, "effect ack");
  am_ios_host_destroy(h);
  puts("[PASS] counter.ambc: mount, 12 taps, stale-event rejection, effects "
       "API");
}

static void test_pulse(AmMockUIKit *m, const char *path) {
  uint8_t bc[4096];
  size_t n = read_file(path, bc, sizeof(bc));
  am_mock_uikit_init(m);
  AMUIKitOps o = am_mock_uikit_ops();
  AmIosHost *h = am_ios_host_create(0, &o, m);
  need(h && am_ios_host_load_bytecode(h, bc, n) == AM_OK, "pulse load");
  need(am_ios_host_send_viewport(h, 390 * 16, 844 * 16, 0, 0, 48) == AM_OK,
       "pulse viewport");
  for (uint32_t i = 1; i <= 120; i++) {
    const AmMockView *v = am_mock_uikit_find(m, m->root_id);
    need(v && v->kind == AM_VIEW_LAZY_LIST && v->total == 10000, "pulse list");
    int64_t max = v->content_h_q4 - v->h_q4;
    int64_t y = ((int64_t)i * max) / 120;
    need(am_ios_host_send_scroll(h, v->node_id, v->handlers[AM_EV_SCROLL],
                                 v->handler_epoch[AM_EV_SCROLL], v->scroll_gen,
                                 i, y, v->h_q4, 512, i) == AM_OK,
         "pulse scroll");
    v = am_mock_uikit_find(m, m->root_id);
    need(v && v->end > v->first && v->child_count == v->end - v->first,
         "pulse window rows");
    for (uint32_t k = 0; k < v->child_count; k++) {
      const AmMockView *row = am_mock_uikit_find(m, v->children[k]);
      need(row && row->y_q4 ==
                      (int32_t)(v->window_origin_y_q4 - v->logical_base_y_q4 +
                                (int64_t)k * v->item_h_q4),
           "pulse projected frame");
    }
  }
  am_ios_host_destroy(h);
  puts("[PASS] pulse_feed.ambc: 10,000 rows and 120 committed scroll frames");
}

static uint32_t make_full_patch(uint8_t *b, bool paired, bool deep) {
  AmPw w;
  am_pw_begin(&w, b, 65536, false);
  am_pw_create(&w, 1, AM_VIEW_BOX);
  am_pw_create(&w, 2, AM_VIEW_LAZY_LIST);
  am_pw_create(&w, 3, AM_VIEW_TEXT);
  am_pw_create(&w, 4, AM_VIEW_TEXT);
  am_pw_create(&w, 5, AM_VIEW_TOGGLE);
  am_pw_create(&w, 6, AM_VIEW_SCROLL_VIEW);
  am_pw_create(&w, 7, AM_VIEW_TEXT_FIELD);
  am_pw_create(&w, 8, AM_VIEW_BOX);
  am_pw_set_root(&w, 1);
  am_pw_present_begin(&w, 1, 5);
  am_pw_present_entry(&w, 77, 8, AM_PRES_SHEET, (const uint8_t *)"Sheet", 5);
  am_pw_insert_child(&w, 1, 2, 0);
  am_pw_insert_child(&w, 1, 5, 1);
  am_pw_insert_child(&w, 1, 6, 2);
  am_pw_insert_child(&w, 1, 7, 3);
  am_pw_insert_child(&w, 2, 3, 0);
  am_pw_insert_child(&w, 2, 4, 1);
  am_pw_set_i32(&w, 5, AM_PROP_CHECKED, 1);
  am_pw_set_i32(&w, 6, AM_PROP_SCROLL_CONTENT_H, 20000);
  am_pw_set_i32(&w, 7, AM_PROP_FIELD_ID, 99);
  if (paired)
    am_pw_set_str(&w, 7, AM_PROP_TEXT, (const uint8_t *)"abc", 3);
  am_pw_set_i32(&w, 7, AM_PROP_TEXT_REV, 1);
  am_pw_set_str(&w, 7, AM_PROP_PLACEHOLDER, (const uint8_t *)"type", 4);
  am_pw_bind(&w, 5, AM_EV_TOGGLE, 9);
  am_pw_bind(&w, 6, AM_EV_SCROLL, 10);
  am_pw_bind(&w, 7, AM_EV_TEXT_CHANGE, 11);
  am_pw_frame(&w, 1, 0, 0, 4000, 8000);
  am_pw_frame(&w, 2, 0, 0, 4000, 131072);
  am_pw_frame(&w, 3, 0, 0, 4000, 65536);
  am_pw_frame(&w, 4, 0, 65536, 4000, 65536);
  am_pw_frame(&w, 5, 0, 0, 816, 496);
  am_pw_frame(&w, 6, 0, 0, 4000, 1000);
  am_pw_frame(&w, 7, 0, 0, 4000, 500);
  am_pw_frame(&w, 8, 0, 0, 4000, 4000);
  uint32_t first = deep ? 5000 : 0;
  int32_t ih = 65536;
  int64_t origin = (int64_t)first * ih;
  am_pw_list_window(&w, 2, 42, 10000, first, first + 2, ih, (int64_t)10000 * ih,
                    origin, origin, 3, 4);
  am_pw_finish(&w, AMBP_FLAG_FULL_RESET, 1, 1);
  return w.len;
}

static void test_crafted(AmMockUIKit *m) {
  uint8_t *p = malloc(65536);
  need(p != NULL, "patch allocation");
  am_mock_uikit_init(m);
  AMUIKitOps o = am_mock_uikit_ops();
  AmIosHost *h = am_ios_host_create(0, &o, m);
  bool reset = false;
  uint32_t n = make_full_patch(p, false, true);
  need(apply(h, p, n, 1, &reset) == AM_ERR_INVALID && !reset &&
           m->mutation_calls == 0,
       "unpaired TEXT/TEXT_REV Pass 1 rejection");
  n = make_full_patch(p, true, true);
  need(apply(h, p, n, 1, &reset) == AM_OK, "full crafted patch");
  const AmMockView *list = am_mock_uikit_find(m, 2),
                   *row = am_mock_uikit_find(m, 3),
                   *field = am_mock_uikit_find(m, 7),
                   *toggle = am_mock_uikit_find(m, 5);
  need(list && list->logical_base_y_q4 > 0 && row &&
           row->y_q4 ==
               (int32_t)(list->window_origin_y_q4 - list->logical_base_y_q4),
       "deep-list rebase projection");
  need(field && field->props[AM_PROP_TEXT_REV] == 1 && field->text_len == 3,
       "TEXT-before-REV paired text field");
  need(toggle && toggle->props[AM_PROP_CHECKED] == 1 &&
           m->presentation_depth == 1,
       "toggle and modal push");
  need(m->present_order > m->last_insert_order &&
           m->present_order > m->last_frame_order,
       "presentation deferred until after structure and frames");
  uint64_t old_incarnation = 0;
  uint32_t old_gen = 0, old_jump = 0;
  need(am_ios_host_get_scroll_state(h, 2, &old_incarnation, &old_gen,
                                    &old_jump, NULL, NULL) == AM_OK &&
           old_incarnation != 0 && old_gen == 3 && old_jump == 4,
       "initial scroll provenance");
  /* Rebase retained rows with no SET_FRAME ops. */ AmPw w;
  am_pw_begin(&w, p, 65536, false);
  int64_t origin = (int64_t)6000 * 65536;
  am_pw_list_window(&w, 2, 42, 10000, 6000, 6002, 65536, (int64_t)10000 * 65536,
                    origin, origin, 4, 4);
  am_pw_finish(&w, 0, 1, 2);
  uint32_t before_rebase_calls = m->mutation_calls;
  need(apply(h, p, w.len, 1, &reset) == AM_OK, "retained-row rebase");
  list = am_mock_uikit_find(m, 2);
  row = am_mock_uikit_find(m, 3);
  need(m->mutation_calls == before_rebase_calls + 3 &&
           row->y_q4 ==
               (int32_t)(list->window_origin_y_q4 - list->logical_base_y_q4),
       "atomic retained-row reprojection");
  uint64_t new_incarnation = 0;
  uint32_t new_gen = 0, new_jump = 0;
  need(am_ios_host_get_scroll_state(h, 2, &new_incarnation, &new_gen,
                                    &new_jump, NULL, NULL) == AM_OK &&
           new_incarnation > old_incarnation && new_gen == 4 &&
           new_jump == old_jump,
       "rebase bumps scroll binding incarnation");
  need(am_ios_host_send_scroll_provenance(
           h, 2, 0, 1, old_incarnation, old_gen, old_jump, 1, origin, 131072,
           0, 0) == AM_IOS_ERR_STALE_EVENT,
       "stale scroll incarnation and generation rejection");
  need(am_ios_host_send_scroll_provenance(
           h, 2, 0, 1, new_incarnation, new_gen, new_jump - 1U, 1, origin,
           131072, 0, 0) == AM_IOS_ERR_STALE_EVENT,
       "stale scroll jump rejection");
  int scroll_rc = am_ios_host_send_scroll_provenance(
      h, 2, 0, 1, new_incarnation, new_gen, new_jump, 2, origin, 131072, 0, 0);
  bool has_pending = false;
  int64_t pending_y = 0;
  need(scroll_rc != AM_OK &&
           am_ios_host_get_scroll_state(h, 2, NULL, NULL, NULL, &pending_y,
                                        &has_pending) == AM_OK &&
           has_pending && pending_y == origin,
       "failed scroll turn retains durable pending logical scroll");
  need(am_ios_host_send_scroll_provenance(
           h, 2, 0, 1, new_incarnation, new_gen, new_jump, 1, origin + 1,
           131072, 0, 0) == AM_IOS_ERR_STALE_EVENT &&
           am_ios_host_get_scroll_state(h, 2, NULL, NULL, NULL, &pending_y,
                                        &has_pending) == AM_OK &&
           has_pending && pending_y == origin,
       "out-of-order scroll cannot overwrite a newer pending sample");

  /* A row-only frame update must still validate the unchanged list and
   * retain its physical projection. */
  int32_t projected = row->y_q4;
  am_pw_begin(&w, p, 65536, false);
  am_pw_frame(&w, 3, 12, 1, 4000, 65536);
  am_pw_finish(&w, 0, 1, 3);
  uint32_t before_row = m->mutation_calls;
  need(apply(h, p, w.len, 1, &reset) == AM_ERR_INVALID && !reset &&
           m->mutation_calls == before_row && row->y_q4 == projected,
       "row-only frame update validates the otherwise untouched list");
  am_pw_begin(&w, p, 65536, false);
  am_pw_frame(&w, 3, 12, 0, 4000, 65536);
  am_pw_scroll_to(&w, 6, INT64_MAX, 1);
  am_pw_finish(&w, 0, 1, 3);
  need(apply(h, p, w.len, 1, &reset) == AM_OK && row->x_q4 == 12 &&
           row->y_q4 == projected && am_mock_uikit_find(m, 6)->scroll_y_q4 == 19000 &&
           !memcmp(m->presentation[0].title_utf8, "Sheet", 5),
       "row-only frame keeps projection, scroll target clamps, modal title survives");

  /* Dismissed presentation roots cannot be promoted to main root. */
  uint32_t role_mutations = m->mutation_calls;
  am_pw_begin(&w, p, 65536, false);
  am_pw_present_begin(&w, 0, 0);
  am_pw_set_root(&w, 8);
  am_pw_finish(&w, 0, 1, 4);
  need(apply(h, p, w.len, 1, &reset) == AM_ERR_INVALID &&
           m->mutation_calls == role_mutations,
       "dismissed presentation root cross-role rejection");
  /* A detached child likewise cannot become the main root. */
  am_pw_begin(&w, p, 65536, false);
  am_pw_remove_child(&w, 1, 5);
  am_pw_set_root(&w, 5);
  am_pw_finish(&w, 0, 1, 4);
  need(apply(h, p, w.len, 1, &reset) == AM_ERR_INVALID &&
           m->mutation_calls == role_mutations,
       "detached child cross-role rejection");

  /* Dismiss then shallow-destroy the released presentation root. */
  am_pw_begin(&w, p, 65536, false);
  am_pw_present_begin(&w, 0, 0);
  am_pw_destroy(&w, 8);
  am_pw_finish(&w, 0, 1, 4);
  need(apply(h, p, w.len, 1, &reset) == AM_OK && m->presentation_depth == 0 &&
           !am_mock_uikit_find(m, 8),
       "modal dismiss and destroy");
  /* Cycle and depth are both checked entirely in Pass 1. */
  uint32_t mut = m->mutation_calls;
  am_pw_begin(&w, p, 65536, false);
  am_pw_insert_child(&w, 2, 1, 2);
  am_pw_finish(&w, 0, 1, 5);
  need(apply(h, p, w.len, 1, &reset) == AM_ERR_INVALID &&
           m->mutation_calls == mut,
       "cycle rejection");

  am_pw_begin(&w, p, 65536, false);
  am_pw_list_window(&w, 2, 42, 10000, 6000, 6002, 65536, (int64_t)10000 * 65536,
                    origin, origin, 5, new_jump);
  am_pw_finish(&w, 0, 1, 5);
  need(apply(h, p, w.len, 1, &reset) == AM_OK &&
           am_ios_host_get_scroll_state(h, 2, NULL, NULL, NULL, &pending_y,
                                        &has_pending) == AM_OK &&
           has_pending && pending_y == origin,
       "same-jump window keeps an unacknowledged drag");
  am_pw_begin(&w, p, 65536, false);
  am_pw_list_window(&w, 2, 42, 10000, 6000, 6002, 65536, (int64_t)10000 * 65536,
                    origin, origin, 6, new_jump + 1U);
  am_pw_finish(&w, 0, 1, 6);
  need(apply(h, p, w.len, 1, &reset) == AM_OK &&
           am_ios_host_get_scroll_state(h, 2, NULL, NULL, NULL, NULL,
                                        &has_pending) == AM_OK && !has_pending,
       "window-only jump retires a pre-jump drag");

  am_ios_host_destroy(h);
  /* Build a 257-level candidate and reject before native mutation. */
  am_mock_uikit_init(m);
  h = am_ios_host_create(0, &o, m);
  am_pw_begin(&w, p, 65536, false);
  for (uint32_t i = 1; i <= 257; i++)
    am_pw_create(&w, i, AM_VIEW_BOX);
  am_pw_set_root(&w, 1);
  for (uint32_t i = 1; i < 257; i++)
    am_pw_insert_child(&w, i, i + 1, 0);
  am_pw_finish(&w, AMBP_FLAG_FULL_RESET, 1, 1);
  need(apply(h, p, w.len, 1, &reset) == AM_ERR_INVALID && m->mutation_calls == 0,
       "depth 257 rejection");
  am_ios_host_destroy(h);
  free(p);
  puts("[PASS] crafted AMBP: TEXT-before-REV pairing, toggle, scroll/list, "
       "modal, cycle/depth, atomic rebase");
}

static void test_environment_and_thread_guards(AmMockUIKit *m) {
  uint8_t *p = malloc(65536);
  need(p != NULL, "guard patch allocation");
  am_mock_uikit_init(m);
  AMUIKitOps o = am_mock_uikit_ops();
  AmIosHost *h = am_ios_host_create(0, &o, m);
  bool reset = false;
  uint32_t n = make_full_patch(p, true, false);
  need(h && apply(h, p, n, 1, &reset) == AM_OK, "guard initial patch");

  WrongThreadCall call = {h, AM_OK};
  pthread_t thread;
  need(pthread_create(&thread, NULL, wrong_thread_tap, &call) == 0,
       "create wrong-thread probe");
  need(pthread_join(thread, NULL) == 0 && call.result == AM_ERR_THREAD,
       "wrong-thread call rejected before host state");

  uint32_t old_gen = am_ios_host_measure_env_gen(h);
  uint32_t before = m->mutation_calls;
  need(am_ios_host_invalidate_measure_env(h) == AM_OK &&
           am_ios_host_measure_env_gen(h) != old_gen,
       "measure environment invalidation");
  AmPw w;
  am_pw_begin(&w, p, 65536, false);
  am_pw_finish(&w, 0, 1, 2);
  need(apply(h, p, w.len, old_gen, &reset) == AM_ERR_STALE &&
           m->mutation_calls == before,
       "stale measure-generation patch rejected before mutation");

  am_ios_host_destroy(h);
  free(p);
  puts("[PASS] owner-thread and measure-environment generation guards");
}

static void test_faults(AmMockUIKit *m) {
  uint8_t *p = malloc(65536);
  need(p != NULL, "fault patch allocation");
  uint32_t n = make_full_patch(p, true, false);
  am_mock_uikit_init(m);
  AMUIKitOps o = am_mock_uikit_ops();
  AmIosHost *h = am_ios_host_create(0, &o, m);
  m->fail_on_mutation_n = 8;
  bool reset = false;
  need(apply(h, p, n, 1, &reset) == AM_IOS_ERR_HOST_APPLY && reset &&
           m->live_count == 0,
       "Pass 2 rollback");
  am_ios_host_destroy(h);
  am_mock_uikit_init(m);
  h = am_ios_host_create(0, &o, m);
  m->host_for_reentrant_destroy = h;
  m->destroy_host_on_next_set_frame = true;
  need(apply(h, p, n, 1, &reset) == AM_IOS_ERR_HOST_APPLY, "deferred destroy");
  free(p);
  puts("[PASS] Pass 2 fault rollback and destroy-inside-callback guard");
}

/* Use sparse, high-bit IDs and erase from the middle of the live vector. */
static uint32_t sparse_id(uint32_t i) {
  return UINT32_MAX - i * UINT32_C(1048573);
}

static int (*mock_frame)(void *, uint32_t, int32_t, int32_t, int32_t, int32_t);
static int observe_frame(void *ctx, uint32_t id, int32_t x, int32_t y, int32_t w,
                         int32_t h) {
  AmMockUIKit *m = ctx;
  AmIosHost *host = m->host_for_reentrant_destroy;
  need(am_ios_host_live_count(host) == 49 && am_ios_host_frame_seq(host) == 1 &&
           am_ios_host_root_id(host) == sparse_id(0),
       "Pass 2 callbacks see only the committed shadow");
  return mock_frame(ctx, id, x, y, w, h);
}

static void test_indexed_delta(AmMockUIKit *m) {
  uint8_t p[4096];
  am_mock_uikit_init(m);
  AMUIKitOps o = am_mock_uikit_ops();
  mock_frame = o.set_frame;
  o.set_frame = observe_frame;
  AmIosHost *h = am_ios_host_create(0, &o, m);
  need(h != NULL, "indexed host allocation");
  m->host_for_reentrant_destroy = h;
  AmPw w;
  bool reset = false;
  uint32_t parent = sparse_id(0), old_field = sparse_id(1), new_field = sparse_id(49);
  am_pw_begin(&w, p, sizeof(p), false);
  am_pw_create(&w, parent, AM_VIEW_BOX);
  am_pw_set_root(&w, parent);
  for (uint32_t i = 1; i <= 48; ++i) {
    am_pw_create(&w, sparse_id(i), i == 1 ? AM_VIEW_TEXT_FIELD : AM_VIEW_TEXT);
    am_pw_insert_child(&w, parent, sparse_id(i), i - 1U);
  }
  am_pw_set_i32(&w, old_field, AM_PROP_FIELD_ID, 12345);
  am_pw_finish(&w, AMBP_FLAG_FULL_RESET, 1, 1);
  need(apply(h, p, w.len, 1, &reset) == AM_OK && am_ios_host_live_count(h) == 49,
       "indexed full reset with sparse IDs");

  /* An invalid patch stages enough nodes to grow the vector halfway through
   * staging a parent/child pair. The child array and live index must survive. */
  uint32_t before = m->mutation_calls;
  am_pw_begin(&w, p, sizeof(p), false);
  for (uint32_t i = 2; i < 17; ++i)
    am_pw_frame(&w, sparse_id(i), 0, 0, 100, 100);
  am_pw_remove_child(&w, parent, sparse_id(17));
  am_pw_destroy(&w, sparse_id(17));
  am_pw_create(&w, new_field, AM_VIEW_TEXT_FIELD);
  am_pw_set_i32(&w, new_field, AM_PROP_FIELD_ID, 12345);
  am_pw_finish(&w, 0, 1, 2);
  need(apply(h, p, w.len, 1, &reset) == AM_ERR_DUP_KEY && !reset &&
           m->mutation_calls == before && am_ios_host_live_count(h) == 49,
       "duplicate of untouched field rolls back the entire staged delta");

  am_pw_begin(&w, p, sizeof(p), false);
  am_pw_create(&w, new_field, AM_VIEW_TEXT_FIELD);
  am_pw_set_i32(&w, new_field, AM_PROP_FIELD_ID, 12345);
  am_pw_set_i32(&w, new_field, AM_PROP_TEXT_REV, 1);
  am_pw_set_str(&w, new_field, AM_PROP_TEXT, (const uint8_t *)"first", 5);
  am_pw_set_str(&w, new_field, AM_PROP_TEXT, (const uint8_t *)"final", 5);
  am_pw_remove_child(&w, parent, old_field);
  am_pw_destroy(&w, old_field);
  am_pw_remove_child(&w, parent, sparse_id(17));
  am_pw_destroy(&w, sparse_id(17));
  am_pw_insert_child(&w, parent, new_field, 0);
  am_pw_frame(&w, sparse_id(48), 7, 9, 100, 100);
  am_pw_finish(&w, 0, 1, 2);
  need(apply(h, p, w.len, 1, &reset) == AM_OK && !reset &&
           am_ios_host_live_count(h) == 48 && !am_mock_uikit_find(m, old_field),
       "destroyed identity can be reused and removals compact live slots");
  const AmMockView *field = am_mock_uikit_find(m, new_field);
  need(field && field->text_len == 5 && !memcmp(field->text, "final", 5) &&
           field->props[AM_PROP_TEXT_REV] == 1 && m->mutation_calls == before + 10,
       "Pass 2 projects only the final TEXT/TEXT_REV pair");

  /* A newly created node cannot change role after it has been attached. */
  am_pw_begin(&w, p, sizeof(p), false);
  am_pw_create(&w, sparse_id(50), AM_VIEW_BOX);
  am_pw_insert_child(&w, parent, sparse_id(50), 0);
  am_pw_remove_child(&w, parent, sparse_id(50));
  am_pw_set_root(&w, sparse_id(50));
  am_pw_finish(&w, 0, 1, 3);
  before = m->mutation_calls;
  need(apply(h, p, w.len, 1, &reset) == AM_ERR_INVALID &&
           m->mutation_calls == before && !reset,
       "same-frame child-to-root promotion rejected without callbacks");

  am_pw_begin(&w, p, sizeof(p), false);
  am_pw_set_str(&w, sparse_id(48), AM_PROP_TEXT, (const uint8_t *)"ok", 2);
  am_pw_move_child(&w, parent, sparse_id(48), 0);
  am_pw_finish(&w, 0, 1, 3);
  m->fail_on_mutation_n = before + 2;
  need(apply(h, p, w.len, 1, &reset) == AM_IOS_ERR_HOST_APPLY && reset &&
           !m->live_count && !am_ios_host_live_count(h) && am_ios_host_frame_seq(h) == 2,
       "incremental Pass 2 failure resets native and shadow without publishing");
  before = m->mutation_calls;
  am_pw_begin(&w, p, sizeof(p), false);
  am_pw_finish(&w, 0, 1, 3);
  need(apply(h, p, w.len, 1, &reset) == AM_ERR_INVALID && m->mutation_calls == before,
       "incremental updates barred until a full reset repairs the host");
  am_pw_begin(&w, p, sizeof(p), false);
  am_pw_create(&w, parent, AM_VIEW_BOX);
  am_pw_set_root(&w, parent);
  am_pw_finish(&w, AMBP_FLAG_FULL_RESET, 2, 1);
  need(apply(h, p, w.len, 1, &reset) == AM_OK && am_ios_host_live_count(h) == 1,
       "recovery reset replaces the failed native frame");
  am_ios_host_destroy(h);
  puts("[PASS] sparse IDs, COW rollback, identity reuse, committed callback reads");
}

/* Journaled frames must publish only on success, and a later structural
 * edit must see earlier frames even when it creates the first lazy list. */
static void test_frame_replay(AmMockUIKit *m) {
  uint8_t p[2048];
  AmPw w;
  bool reset = false;
  const uint8_t bad_utf8[] = {0xff};
  am_mock_uikit_init(m);
  AMUIKitOps o = am_mock_uikit_ops();
  AmIosHost *h = am_ios_host_create(0, &o, m);
  am_pw_begin(&w, p, sizeof(p), false);
  am_pw_create(&w, 1, AM_VIEW_BOX);
  am_pw_set_root(&w, 1);
  for (uint32_t id = 2; id <= 3; ++id) {
    am_pw_create(&w, id, AM_VIEW_TEXT);
    am_pw_insert_child(&w, 1, id, id - 2);
  }
  am_pw_finish(&w, AMBP_FLAG_FULL_RESET, 1, 1);
  need(h && apply(h, p, w.len, 1, &reset) == AM_OK, "frame replay setup");

  am_pw_begin(&w, p, sizeof(p), false);
  am_pw_frame(&w, 2, 0, 1, 4000, 640);
  am_pw_frame(&w, 2, 0, 0, 4000, 640);
  am_pw_finish(&w, 0, 1, 2);
  need(apply(h, p, w.len, 1, &reset) == AM_OK && !reset, "commit frame run");
  uint32_t before = m->mutation_calls;

  /* Force replay-buffer growth, then fail after a long valid prefix. */
  am_pw_begin(&w, p, sizeof(p), false);
  for (uint32_t i = 0; i < 48; ++i)
    am_pw_frame(&w, 2, 0, 99, 4000, 640);
  am_pw_set_str(&w, 2, AM_PROP_TEXT, bad_utf8, sizeof(bad_utf8));
  am_pw_finish(&w, 0, 1, 3);
  need(apply(h, p, w.len, 1, &reset) == AM_ERR_UTF8 && !reset &&
           m->mutation_calls == before && am_ios_host_frame_seq(h) == 2,
       "malformed UTF-8 does not replay the already-decoded prefix");

  am_pw_begin(&w, p, sizeof(p), false);
  am_pw_frame(&w, 3, 0, 640, 4000, 640);
  am_pw_create(&w, 4, AM_VIEW_LAZY_LIST);
  am_pw_remove_child(&w, 1, 2);
  am_pw_remove_child(&w, 1, 3);
  am_pw_insert_child(&w, 1, 4, 0);
  am_pw_insert_child(&w, 4, 2, 0);
  am_pw_insert_child(&w, 4, 3, 1);
  am_pw_frame(&w, 4, 0, 0, 4000, 1280);
  am_pw_list_window(&w, 4, 42, 2, 0, 2, 640, 1280, 0, 0, 0, 0);
  am_pw_finish(&w, 0, 1, 3);
  need(apply(h, p, w.len, 1, &reset) == AM_OK && !reset,
       "lazy-list validation sees both committed and flushed row geometry");
  am_ios_host_destroy(h);
  puts("[PASS] single decode, frame journal publication and rollback");
}

/* Text operations belonging to a destroyed field still replay in wire order;
 * only the surviving field's final pair is deferred. */
static void test_text_replay_incarnations(AmMockUIKit *m) {
  uint8_t p[256];
  AmPw w;
  bool reset = false;
  am_mock_uikit_init(m);
  AMUIKitOps o = am_mock_uikit_ops();
  AmIosHost *h = am_ios_host_create(0, &o, m);
  am_pw_begin(&w, p, sizeof(p), false);
  am_pw_create(&w, 1, AM_VIEW_TEXT_FIELD);
  am_pw_set_str(&w, 1, AM_PROP_TEXT, (const uint8_t *)"old", 3);
  am_pw_set_i32(&w, 1, AM_PROP_TEXT_REV, 1);
  am_pw_destroy(&w, 1);
  am_pw_create(&w, 1, AM_VIEW_TEXT_FIELD);
  am_pw_set_root(&w, 1);
  am_pw_set_i32(&w, 1, AM_PROP_FIELD_ID, 42);
  am_pw_set_str(&w, 1, AM_PROP_TEXT, (const uint8_t *)"new", 3);
  am_pw_set_i32(&w, 1, AM_PROP_TEXT_REV, 3);
  am_pw_finish(&w, AMBP_FLAG_FULL_RESET, 1, 1);
  need(h && apply(h, p, w.len, 1, &reset) == AM_OK && m->mutation_calls == 9,
       "recycled stage slot does not suppress the old incarnation's callbacks");
  const AmMockView *field = am_mock_uikit_find(m, 1);
  need(field && field->text_len == 3 && !memcmp(field->text, "new", 3) &&
           field->props[AM_PROP_TEXT_REV] == 3,
       "new incarnation receives its own deferred text pair");
  am_ios_host_destroy(h);
  puts("[PASS] text replay preserves same-patch node incarnations");
}

static void test_compact_slab_tiers(AmMockUIKit *m, const char *counter_path,
                                    const char *pulse_path) {
  AMUIKitOps o = am_mock_uikit_ops();

  /* NULL / invalid config fails closed */
  am_mock_uikit_init(m);
  need(am_ios_host_create_with_config(0, &o, m, NULL) == NULL,
       "ios create_with_config rejects NULL cfg");
  AmSlabConfig bad = AM_SLAB_COMPACT;
  bad.tree_snapshot_bytes = 4097U;
  need(am_ios_host_create_with_config(0, &o, m, &bad) == NULL,
       "ios create_with_config rejects invalid cfg");

  /* COMPACT tier on counter.ambc */
  uint8_t bc[4096];
  size_t n = read_file(counter_path, bc, sizeof(bc));
  am_mock_uikit_init(m);
  AmIosHost *h = am_ios_host_create_with_config(0, &o, m, &AM_SLAB_COMPACT);
  need(h && am_ios_host_load_bytecode(h, bc, n) == AM_OK,
       "ios compact counter load");
  need(am_ios_host_send_viewport(h, 390 * 16, 844 * 16, 0, 0, 48) == AM_OK,
       "ios compact counter viewport");
  const AmMockView *r = am_mock_uikit_find(m, m->root_id);
  need(r && r->kind == AM_VIEW_VSTACK && r->child_count == 2,
       "ios compact counter tree");
  uint32_t label = r->children[0], button = r->children[1];
  const AmMockView *b = am_mock_uikit_find(m, button);
  need(b != NULL, "ios compact counter button");
  need(am_ios_host_send_tap(h, button, b->tap_handler_id, b->tap_view_epoch,
                            0) == AM_OK,
       "ios compact counter tap");
  const AmMockView *l = am_mock_uikit_find(m, label);
  need(l && l->text_len == 8 && memcmp(l->text, "Count: 1", 8) == 0,
       "ios compact counter text after tap");
  am_ios_host_destroy(h);

  /* FEED tier on pulse_feed.ambc */
  n = read_file(pulse_path, bc, sizeof(bc));
  am_mock_uikit_init(m);
  h = am_ios_host_create_with_config(0, &o, m, &AM_SLAB_FEED);
  need(h && am_ios_host_load_bytecode(h, bc, n) == AM_OK,
       "ios feed pulse load");
  need(am_ios_host_send_viewport(h, 390 * 16, 844 * 16, 0, 0, 48) == AM_OK,
       "ios feed pulse viewport");
  need(m->root_id != 0, "ios feed pulse mounted");
  /* Wave 26D: am_ios_host_send_lifecycle rejects invalid code 5 and works under UI_V1. */
  need(am_ios_host_send_lifecycle(h, 5U, 100U) == AM_ERR_INVALID, "ios lifecycle invalid code rejected");
  am_ios_host_destroy(h);
  /* UI_V1 lifecycle delivery smoke */
  am_mock_uikit_init(m);
  n = read_file(counter_path, bc, sizeof(bc));
  AmIosHost *hu = am_ios_host_create_with_config_profile(AM_PROFILE_UI_V1, AM_CAP_NONE, &o, m, &AM_SLAB_COMPACT);
  need(hu != NULL, "ios ui_v1 host create");
  need(am_ios_host_load_bytecode(hu, bc, n) == AM_OK, "ios ui_v1 load counter");
  need(am_ios_host_send_viewport(hu, 390 * 16, 844 * 16, 0, 0, 48) == AM_OK, "ios ui_v1 viewport");
  need(am_ios_host_send_lifecycle(hu, AM_LIFECYCLE_BACKGROUND, 2) == AM_OK, "ios ui_v1 lifecycle background ok");
  need(am_ios_host_send_lifecycle(hu, AM_LIFECYCLE_THEME_DARK, 3) == AM_OK, "ios ui_v1 lifecycle theme_dark ok");
  need(am_ios_host_send_lifecycle(hu, 5U, 4) == AM_ERR_INVALID, "ios ui_v1 lifecycle out-of-range rejected");
  am_ios_host_destroy(hu);
  /* Wave 26D regression: AMUIKitMockRuntime props 30..32 set/unset must not overflow AmMockView.props[] */
  am_mock_uikit_init(m);
  need(o.create_view(m, 99U, AM_VIEW_TEXT_FIELD) == AM_OK, "mock create text_field");
  need(o.set_prop_i32(m, 99U, AM_PROP_BG_RGBA, (int32_t)0x112233FFU) == AM_OK, "mock set bg");
  need(o.set_prop_i32(m, 99U, AM_PROP_FG_RGBA, (int32_t)0x445566FFU) == AM_OK, "mock set fg");
  need(o.set_prop_i32(m, 99U, AM_PROP_FONT_SIZE_Q4, 320) == AM_OK, "mock set font_size");
  need(o.set_prop_i32(m, 99U, AM_PROP_INPUT_TYPE, AM_INPUT_PASSWORD) == AM_OK, "mock set INPUT_TYPE");
  need(o.set_prop_i32(m, 99U, AM_PROP_RETURN_KEY, AM_RETURN_SEND) == AM_OK, "mock set RETURN_KEY");
  need(o.set_prop_i32(m, 99U, AM_PROP_FOCUSED, 1) == AM_OK, "mock set FOCUSED");
  {
    const AmMockView *mv = am_mock_uikit_find(m, 99U);
    need(mv && mv->props[AM_PROP_INPUT_TYPE] == AM_INPUT_PASSWORD &&
         mv->props[AM_PROP_RETURN_KEY] == AM_RETURN_SEND &&
         mv->props[AM_PROP_FOCUSED] == 1 &&
         mv->bg_rgba == (int32_t)0x112233FFU &&
         mv->fg_rgba == (int32_t)0x445566FFU &&
         mv->font_size_q4 == 320,
         "mock props 30..32 preserve adjacent AmMockView fields");
    need(o.unset_prop(m, 99U, AM_PROP_INPUT_TYPE) == AM_OK &&
         o.unset_prop(m, 99U, AM_PROP_RETURN_KEY) == AM_OK &&
         o.unset_prop(m, 99U, AM_PROP_FOCUSED) == AM_OK &&
         mv->props[AM_PROP_INPUT_TYPE] == 0 && mv->props[AM_PROP_RETURN_KEY] == 0 &&
         mv->props[AM_PROP_FOCUSED] == 0 &&
         mv->bg_rgba == (int32_t)0x112233FFU && mv->font_size_q4 == 320,
         "mock unset props 30..32 reset cleanly without OOB");
  }
  puts("[PASS] iOS am_ios_host_create_with_config COMPACT/FEED tiers + UI_V1 lifecycle + mock props 30..32 + fail-closed");
}

int main(int argc, char **argv) {
  need(argc == 3, "usage: test_ios_smoke counter.ambc pulse_feed.ambc");
  /* Each case resets this fixture. Keep the large view table off the stack
   * even when Clang inlines all of the cases in a sanitizer build. */
  AmMockUIKit *m = malloc(sizeof(*m));
  need(m != NULL, "mock UIKit allocation");
  test_counter(m, argv[1]);
  test_pulse(m, argv[2]);
  test_crafted(m);
  test_environment_and_thread_guards(m);
  test_faults(m);
  test_indexed_delta(m);
  test_frame_replay(m);
  test_text_replay_incarnations(m);
  test_compact_slab_tiers(m, argv[1], argv[2]);
  free(m);
  puts("[PASS] full iOS host-adapter smoke suite");
  return 0;
}
