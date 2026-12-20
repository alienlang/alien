/* Full Linux smoke suite for the AMBP v1 iOS adapter and mock UIKit. */
#include "AMUIKitMockRuntime.h"
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static void need(bool ok, const char *s) { if (!ok) { fprintf(stderr, "iOS smoke: %s\n", s); exit(1); } }
static size_t read_file(const char *p, uint8_t *b, size_t cap) {
  FILE *f = fopen(p, "rb");
  need(f != NULL, "open AMBC");
  size_t n = fread(b, 1, cap, f);
  need(n && feof(f) && !ferror(f) && fclose(f) == 0, "read/close AMBC");
  return n;
}
static int apply(AmIosHost *h, uint8_t *b, uint32_t n, uint32_t gen, bool *reset) {
  AmPatchEnvelope e = {.patch_bytes = b, .patch_len = n, .measure_env_gen = gen};
  return am_ios_host_apply_patch(h, &e, reset);
}
static int finish_apply(AmIosHost *h, AmPw *w, uint16_t flags, uint32_t ep, uint32_t seq, uint32_t gen, bool *reset) {
  am_pw_finish(w, flags, ep, seq);
  return apply(h, w->buf, w->len, gen, reset);
}
static AmIosHost *make_host(AmMockUIKit *m) {
  am_mock_uikit_init(m);
  AMUIKitOps o = am_mock_uikit_ops();
  AmIosHost *h = am_ios_host_create(0, &o, m);
  need(h != NULL, "host create");
  return h;
}
static AmIosHost *boot_ambc(AmMockUIKit *m, const char *path, uint32_t profile, const AmSlabConfig *cfg) {
  uint8_t bc[4096];
  size_t n = read_file(path, bc, sizeof(bc));
  am_mock_uikit_init(m);
  AMUIKitOps o = am_mock_uikit_ops();
  AmIosHost *h = cfg ? am_ios_host_create_with_config_profile(profile, 0, &o, m, cfg) : am_ios_host_create(0, &o, m);
  need(h && am_ios_host_load_bytecode(h, bc, n) == AM_OK &&
       am_ios_host_send_viewport(h, 390 * 16, 844 * 16, 0, 0, 48) == AM_OK, "boot AMBC");
  return h;
}
static void pw_list_win(AmPw *w, uint32_t first, uint32_t gen, uint32_t jump) {
  int64_t o = (int64_t)first * 65536;
  am_pw_list_window(w, 2, 42, 10000, first, first + 2, 65536, (int64_t)10000 * 65536, o, o, gen, jump);
}
static void pw_rm_destroy(AmPw *w, uint32_t p, uint32_t c) { am_pw_remove_child(w, p, c); am_pw_destroy(w, c); }

typedef struct { AmIosHost *host; int result; } WrongThreadCall;
static void *wrong_thread_tap(void *arg) {
  WrongThreadCall *call = arg;
  call->result = am_ios_host_send_tap(call->host, 1, 1, 1, 0);
  return NULL;
}

static void test_counter(AmMockUIKit *m, const char *path) {
  AmIosHost *h = boot_ambc(m, path, AM_PROFILE_LEGACY_V1, NULL);
  const AmMockView *r = am_mock_uikit_find(m, m->root_id);
  need(r && r->kind == AM_VIEW_VSTACK && r->child_count == 2, "counter tree");
  uint32_t label = r->children[0], button = r->children[1];
  for (unsigned i = 0; i <= 12; i++) {
    const AmMockView *l = am_mock_uikit_find(m, label), *b = am_mock_uikit_find(m, button);
    char want[32];
    int z = snprintf(want, sizeof(want), "Count: %u", i);
    need(l && l->text_len == (uint16_t)z && !memcmp(l->text, want, (size_t)z), "counter label");
    if (i < 12) need(am_ios_host_send_tap(h, button, b->tap_handler_id, b->tap_view_epoch, i) == AM_OK, "counter tap");
  }
  const uint8_t *ef = NULL; uint32_t el = 0;
  need(am_ios_host_send_tap(h, button, 1, 0, 0) == AM_IOS_ERR_STALE_EVENT &&
       am_ios_host_read_effects(h, &ef, &el) == AM_OK && am_ios_host_ack_effects(h) == AM_OK, "stale+effects");
  am_ios_host_destroy(h);
  puts("[PASS] counter.ambc: mount, 12 taps, stale-event rejection, effects API");
}

static void test_pulse(AmMockUIKit *m, const char *path) {
  AmIosHost *h = boot_ambc(m, path, AM_PROFILE_LEGACY_V1, NULL);
  for (uint32_t i = 1; i <= 120; i++) {
    const AmMockView *v = am_mock_uikit_find(m, m->root_id);
    need(v && v->kind == AM_VIEW_LAZY_LIST && v->total == 10000, "pulse list");
    int64_t y = ((int64_t)i * (v->content_h_q4 - v->h_q4)) / 120;
    need(am_ios_host_send_scroll(h, v->node_id, v->handlers[AM_EV_SCROLL], v->handler_epoch[AM_EV_SCROLL],
                                 v->scroll_gen, i, y, v->h_q4, 512, i) == AM_OK, "pulse scroll");
    v = am_mock_uikit_find(m, m->root_id);
    need(v && v->end > v->first && v->child_count == v->end - v->first, "pulse window rows");
    for (uint32_t k = 0; k < v->child_count; k++) {
      const AmMockView *row = am_mock_uikit_find(m, v->children[k]);
      need(row && row->y_q4 == (int32_t)(v->window_origin_y_q4 - v->logical_base_y_q4 + (int64_t)k * v->item_h_q4),
           "pulse projected frame");
    }
  }
  am_ios_host_destroy(h);
  puts("[PASS] pulse_feed.ambc: 10,000 rows and 120 committed scroll frames");
}

static uint32_t make_full_patch(uint8_t *b, bool paired, bool deep) {
  AmPw w;
  am_pw_begin(&w, b, 65536, false);
  const AmViewKind ks[8] = {AM_VIEW_BOX, AM_VIEW_LAZY_LIST, AM_VIEW_TEXT, AM_VIEW_TEXT,
                            AM_VIEW_TOGGLE, AM_VIEW_SCROLL_VIEW, AM_VIEW_TEXT_FIELD, AM_VIEW_BOX};
  for (uint32_t i = 0; i < 8; i++) am_pw_create(&w, i + 1U, ks[i]);
  am_pw_set_root(&w, 1);
  am_pw_present_begin(&w, 1, 5);
  am_pw_present_entry(&w, 77, 8, AM_PRES_SHEET, (const uint8_t *)"Sheet", 5);
  am_pw_insert_child(&w, 1, 2, 0); am_pw_insert_child(&w, 1, 5, 1);
  am_pw_insert_child(&w, 1, 6, 2); am_pw_insert_child(&w, 1, 7, 3);
  am_pw_insert_child(&w, 2, 3, 0); am_pw_insert_child(&w, 2, 4, 1);
  am_pw_set_i32(&w, 5, AM_PROP_CHECKED, 1); am_pw_set_i32(&w, 6, AM_PROP_SCROLL_CONTENT_H, 20000);
  am_pw_set_i32(&w, 7, AM_PROP_FIELD_ID, 99);
  if (paired) am_pw_set_str(&w, 7, AM_PROP_TEXT, (const uint8_t *)"abc", 3);
  am_pw_set_i32(&w, 7, AM_PROP_TEXT_REV, 1);
  am_pw_set_str(&w, 7, AM_PROP_PLACEHOLDER, (const uint8_t *)"type", 4);
  am_pw_bind(&w, 5, AM_EV_TOGGLE, 9); am_pw_bind(&w, 6, AM_EV_SCROLL, 10); am_pw_bind(&w, 7, AM_EV_TEXT_CHANGE, 11);
  const int32_t fr[8][4] = {{0,0,4000,8000},{0,0,4000,131072},{0,0,4000,65536},{0,65536,4000,65536},
                            {0,0,816,496},{0,0,4000,1000},{0,0,4000,500},{0,0,4000,4000}};
  for (uint32_t i = 0; i < 8; i++) am_pw_frame(&w, i + 1U, fr[i][0], fr[i][1], fr[i][2], fr[i][3]);
  pw_list_win(&w, deep ? 5000U : 0U, 3, 4);
  am_pw_finish(&w, AMBP_FLAG_FULL_RESET, 1, 1);
  return w.len;
}

static void test_crafted_roles_and_depth(AmMockUIKit *m, AmIosHost *h, uint8_t *p, uint32_t new_jump) {
  AmPw w; bool reset = false, has_pending = false;
  int64_t origin = (int64_t)6000 * 65536, pending_y = 0;
  uint32_t role_mut = m->mutation_calls;
  am_pw_begin(&w, p, 65536, false); am_pw_present_begin(&w, 0, 0); am_pw_set_root(&w, 8);
  need(finish_apply(h, &w, 0, 1, 4, 1, &reset) == AM_ERR_INVALID && m->mutation_calls == role_mut, "pres cross-role");
  am_pw_begin(&w, p, 65536, false); am_pw_remove_child(&w, 1, 5); am_pw_set_root(&w, 5);
  need(finish_apply(h, &w, 0, 1, 4, 1, &reset) == AM_ERR_INVALID && m->mutation_calls == role_mut, "child cross-role");
  am_pw_begin(&w, p, 65536, false); am_pw_present_begin(&w, 0, 0); am_pw_destroy(&w, 8);
  need(finish_apply(h, &w, 0, 1, 4, 1, &reset) == AM_OK && !m->presentation_depth && !am_mock_uikit_find(m, 8), "dismiss+destroy");
  uint32_t mut = m->mutation_calls;
  am_pw_begin(&w, p, 65536, false); am_pw_insert_child(&w, 2, 1, 2);
  need(finish_apply(h, &w, 0, 1, 5, 1, &reset) == AM_ERR_INVALID && m->mutation_calls == mut, "root-under-child");
  /* Detach non-root subtree A->B and reattach A beneath its own descendant B. */
  am_pw_begin(&w, p, 65536, false);
  am_pw_create(&w, 90, AM_VIEW_BOX); am_pw_create(&w, 91, AM_VIEW_BOX);
  am_pw_insert_child(&w, 1, 90, 4); am_pw_insert_child(&w, 90, 91, 0);
  am_pw_remove_child(&w, 1, 90); am_pw_insert_child(&w, 91, 90, 0);
  need(finish_apply(h, &w, 0, 1, 5, 1, &reset) == AM_ERR_INVALID && m->mutation_calls == mut, "non-root cycle");
  am_pw_begin(&w, p, 65536, false); pw_list_win(&w, 6000, 5, new_jump);
  need(finish_apply(h, &w, 0, 1, 5, 1, &reset) == AM_OK &&
       am_ios_host_get_scroll_state(h, 2, NULL, NULL, NULL, &pending_y, &has_pending) == AM_OK &&
       has_pending && pending_y == origin, "same-jump keeps drag");
  am_pw_begin(&w, p, 65536, false); pw_list_win(&w, 6000, 6, new_jump + 1U);
  need(finish_apply(h, &w, 0, 1, 6, 1, &reset) == AM_OK &&
       am_ios_host_get_scroll_state(h, 2, NULL, NULL, NULL, NULL, &has_pending) == AM_OK && !has_pending, "jump retires drag");
  am_ios_host_destroy(h);
  /* Multi-list pending-scroll O(1) index + swap-delete consistency check. */
  h = make_host(m);
  am_pw_begin(&w, p, 65536, false); am_pw_create(&w, 1, AM_VIEW_BOX); am_pw_set_root(&w, 1);
  am_pw_frame(&w, 1, 0, 0, 4000, 8000);
  for (uint32_t i = 0; i < 3; i++) {
    am_pw_create(&w, 2 + i, AM_VIEW_LAZY_LIST); am_pw_create(&w, 10 + i, AM_VIEW_TEXT);
    am_pw_insert_child(&w, 1, 2 + i, i); am_pw_insert_child(&w, 2 + i, 10 + i, 0);
    am_pw_frame(&w, 2 + i, 0, 0, 4000, 65536); am_pw_frame(&w, 10 + i, 0, 0, 4000, 65536);
    am_pw_list_window(&w, 2 + i, 101 + i, 100, 0, 1, 65536, (int64_t)100 * 65536, 0, 0, 1, 1);
  }
  need(finish_apply(h, &w, AMBP_FLAG_FULL_RESET, 1, 1, 1, &reset) == AM_OK, "3-list init");
  for (uint32_t i = 0; i < 3; i++) {
    uint64_t inc = 0;
    need(am_ios_host_get_scroll_state(h, 2 + i, &inc, NULL, NULL, NULL, NULL) == AM_OK &&
         am_ios_host_send_scroll_provenance(h, 2 + i, 0, 1, inc, 1, 1, 1, (int64_t)(i + 1U) * 16, 65536, 0, 0) != AM_OK,
         "3-list pending record");
  }
  am_pw_begin(&w, p, 65536, false); am_pw_list_window(&w, 2, 101, 100, 0, 1, 65536, (int64_t)100 * 65536, 0, 0, 2, 2);
  need(finish_apply(h, &w, 0, 1, 2, 1, &reset) == AM_OK &&
       am_ios_host_get_scroll_state(h, 2, NULL, NULL, NULL, NULL, &has_pending) == AM_OK && !has_pending &&
       am_ios_host_get_scroll_state(h, 4, NULL, NULL, NULL, &pending_y, &has_pending) == AM_OK &&
       has_pending && pending_y == 48, "swap-delete updates moved list index");
  am_ios_host_destroy(h);
  /* 257-level candidate rejected in Pass 1 with zero native mutations. */
  h = make_host(m);
  am_pw_begin(&w, p, 65536, false);
  for (uint32_t i = 1; i <= 257; i++) am_pw_create(&w, i, AM_VIEW_BOX);
  am_pw_set_root(&w, 1);
  for (uint32_t i = 1; i < 257; i++) am_pw_insert_child(&w, i, i + 1, 0);
  need(finish_apply(h, &w, AMBP_FLAG_FULL_RESET, 1, 1, 1, &reset) == AM_ERR_INVALID && !m->mutation_calls, "depth 257");
  am_ios_host_destroy(h);
}

static void test_crafted(AmMockUIKit *m) {
  uint8_t *p = malloc(65536); need(p != NULL, "patch alloc");
  AmIosHost *h = make_host(m);
  bool reset = false, has_pending = false;
  need(apply(h, p, make_full_patch(p, false, true), 1, &reset) == AM_ERR_INVALID && !reset && !m->mutation_calls, "unpaired TEXT/REV");
  need(apply(h, p, make_full_patch(p, true, true), 1, &reset) == AM_OK, "full crafted patch");
  const AmMockView *list = am_mock_uikit_find(m, 2), *row = am_mock_uikit_find(m, 3),
                   *field = am_mock_uikit_find(m, 7), *toggle = am_mock_uikit_find(m, 5);
  need(list && list->logical_base_y_q4 > 0 && row &&
       row->y_q4 == (int32_t)(list->window_origin_y_q4 - list->logical_base_y_q4) &&
       field && field->props[AM_PROP_TEXT_REV] == 1 && field->text_len == 3 &&
       toggle && toggle->props[AM_PROP_CHECKED] == 1 && m->presentation_depth == 1 &&
       m->present_order > m->last_insert_order && m->present_order > m->last_frame_order, "crafted invariants");
  uint64_t old_inc = 0, new_inc = 0; uint32_t old_gen = 0, old_jump = 0, new_gen = 0, new_jump = 0;
  need(am_ios_host_get_scroll_state(h, 2, &old_inc, &old_gen, &old_jump, NULL, NULL) == AM_OK &&
       old_inc && old_gen == 3 && old_jump == 4, "initial scroll provenance");
  AmPw w; am_pw_begin(&w, p, 65536, false); pw_list_win(&w, 6000, 4, 4);
  uint32_t before = m->mutation_calls;
  need(finish_apply(h, &w, 0, 1, 2, 1, &reset) == AM_OK, "retained-row rebase");
  list = am_mock_uikit_find(m, 2); row = am_mock_uikit_find(m, 3);
  need(m->mutation_calls == before + 3 && row->y_q4 == (int32_t)(list->window_origin_y_q4 - list->logical_base_y_q4) &&
       am_ios_host_get_scroll_state(h, 2, &new_inc, &new_gen, &new_jump, NULL, NULL) == AM_OK &&
       new_inc > old_inc && new_gen == 4 && new_jump == old_jump, "rebase+incarnation");
  int64_t origin = (int64_t)6000 * 65536, pending_y = 0;
  need(am_ios_host_send_scroll_provenance(h, 2, 0, 1, old_inc, old_gen, old_jump, 1, origin, 131072, 0, 0) == AM_IOS_ERR_STALE_EVENT &&
       am_ios_host_send_scroll_provenance(h, 2, 0, 1, new_inc, new_gen, new_jump - 1U, 1, origin, 131072, 0, 0) == AM_IOS_ERR_STALE_EVENT,
       "stale scroll rejected");
  need(am_ios_host_send_scroll_provenance(h, 2, 0, 1, new_inc, new_gen, new_jump, 2, origin, 131072, 0, 0) != AM_OK &&
       am_ios_host_get_scroll_state(h, 2, NULL, NULL, NULL, &pending_y, &has_pending) == AM_OK &&
       has_pending && pending_y == origin, "failed scroll retains pending");
  need(am_ios_host_send_scroll_provenance(h, 2, 0, 1, new_inc, new_gen, new_jump, 1, origin + 1, 131072, 0, 0) == AM_IOS_ERR_STALE_EVENT &&
       am_ios_host_get_scroll_state(h, 2, NULL, NULL, NULL, &pending_y, &has_pending) == AM_OK &&
       has_pending && pending_y == origin, "ooo scroll blocked");
  int32_t projected = row->y_q4; uint32_t before_row = m->mutation_calls;
  am_pw_begin(&w, p, 65536, false); am_pw_frame(&w, 3, 12, 1, 4000, 65536);
  need(finish_apply(h, &w, 0, 1, 3, 1, &reset) == AM_ERR_INVALID && !reset &&
       m->mutation_calls == before_row && row->y_q4 == projected, "row-only invalid frame");
  am_pw_begin(&w, p, 65536, false); am_pw_frame(&w, 3, 12, 0, 4000, 65536); am_pw_scroll_to(&w, 6, INT64_MAX, 1);
  need(finish_apply(h, &w, 0, 1, 3, 1, &reset) == AM_OK && row->x_q4 == 12 && row->y_q4 == projected &&
       am_mock_uikit_find(m, 6)->scroll_y_q4 == 19000 && !memcmp(m->presentation[0].title_utf8, "Sheet", 5), "row+clamp+modal");
  test_crafted_roles_and_depth(m, h, p, new_jump);
  free(p);
  puts("[PASS] crafted AMBP: TEXT-before-REV pairing, toggle, scroll/list, modal, cycle/depth, atomic rebase");
}

static void test_environment_and_thread_guards(AmMockUIKit *m) {
  uint8_t *p = malloc(65536); need(p != NULL, "guard alloc");
  AmIosHost *h = make_host(m); bool reset = false;
  need(apply(h, p, make_full_patch(p, true, false), 1, &reset) == AM_OK, "guard patch");
  WrongThreadCall call = {h, AM_OK}; pthread_t thread;
  need(pthread_create(&thread, NULL, wrong_thread_tap, &call) == 0 &&
       pthread_join(thread, NULL) == 0 && call.result == AM_ERR_THREAD, "wrong-thread guard");
  uint32_t old_gen = am_ios_host_measure_env_gen(h), before = m->mutation_calls;
  need(am_ios_host_invalidate_measure_env(h) == AM_OK && am_ios_host_measure_env_gen(h) != old_gen, "invalidate gen");
  AmPw w; am_pw_begin(&w, p, 65536, false);
  need(finish_apply(h, &w, 0, 1, 2, old_gen, &reset) == AM_ERR_STALE && m->mutation_calls == before, "stale gen");
  am_ios_host_destroy(h); free(p);
  puts("[PASS] owner-thread and measure-environment generation guards");
}

static void test_faults(AmMockUIKit *m) {
  uint8_t *p = malloc(65536); need(p != NULL, "fault alloc");
  uint32_t n = make_full_patch(p, true, false); bool reset = false;
  AmIosHost *h = make_host(m); m->fail_on_mutation_n = 8;
  need(apply(h, p, n, 1, &reset) == AM_IOS_ERR_HOST_APPLY && reset && !m->live_count, "Pass 2 rollback");
  am_ios_host_destroy(h);
  h = make_host(m); m->host_for_reentrant_destroy = h; m->destroy_host_on_next_set_frame = true;
  need(apply(h, p, n, 1, &reset) == AM_IOS_ERR_HOST_APPLY, "deferred destroy");
  free(p);
  puts("[PASS] Pass 2 fault rollback and destroy-inside-callback guard");
}

static uint32_t sparse_id(uint32_t i) { return UINT32_MAX - i * UINT32_C(1048573); }
static int (*mock_frame)(void *, uint32_t, int32_t, int32_t, int32_t, int32_t);
static int observe_frame(void *ctx, uint32_t id, int32_t x, int32_t y, int32_t w, int32_t h) {
  AmIosHost *host = ((AmMockUIKit *)ctx)->host_for_reentrant_destroy;
  need(am_ios_host_live_count(host) == 49 && am_ios_host_frame_seq(host) == 1 &&
       am_ios_host_root_id(host) == sparse_id(0), "Pass 2 sees committed shadow");
  return mock_frame(ctx, id, x, y, w, h);
}

static void test_indexed_delta(AmMockUIKit *m) {
  uint8_t p[4096]; am_mock_uikit_init(m);
  AMUIKitOps o = am_mock_uikit_ops(); mock_frame = o.set_frame; o.set_frame = observe_frame;
  AmIosHost *h = am_ios_host_create(0, &o, m); need(h != NULL, "indexed host");
  m->host_for_reentrant_destroy = h;
  AmPw w; bool reset = false;
  uint32_t parent = sparse_id(0), old_field = sparse_id(1), new_field = sparse_id(49);
  am_pw_begin(&w, p, sizeof(p), false); am_pw_create(&w, parent, AM_VIEW_BOX); am_pw_set_root(&w, parent);
  for (uint32_t i = 1; i <= 48; ++i) {
    am_pw_create(&w, sparse_id(i), i == 1 ? AM_VIEW_TEXT_FIELD : AM_VIEW_TEXT);
    am_pw_insert_child(&w, parent, sparse_id(i), i - 1U);
  }
  am_pw_set_i32(&w, old_field, AM_PROP_FIELD_ID, 12345);
  need(finish_apply(h, &w, AMBP_FLAG_FULL_RESET, 1, 1, 1, &reset) == AM_OK && am_ios_host_live_count(h) == 49, "indexed reset");
  uint32_t before = m->mutation_calls;
  am_pw_begin(&w, p, sizeof(p), false);
  for (uint32_t i = 2; i < 17; ++i) am_pw_frame(&w, sparse_id(i), 0, 0, 100, 100);
  pw_rm_destroy(&w, parent, sparse_id(17));
  am_pw_create(&w, new_field, AM_VIEW_TEXT_FIELD); am_pw_set_i32(&w, new_field, AM_PROP_FIELD_ID, 12345);
  need(finish_apply(h, &w, 0, 1, 2, 1, &reset) == AM_ERR_DUP_KEY && !reset &&
       m->mutation_calls == before && am_ios_host_live_count(h) == 49, "dup field rollback");
  am_pw_begin(&w, p, sizeof(p), false);
  am_pw_create(&w, new_field, AM_VIEW_TEXT_FIELD);
  am_pw_set_i32(&w, new_field, AM_PROP_FIELD_ID, 12345); am_pw_set_i32(&w, new_field, AM_PROP_TEXT_REV, 1);
  am_pw_set_str(&w, new_field, AM_PROP_TEXT, (const uint8_t *)"first", 5);
  am_pw_set_str(&w, new_field, AM_PROP_TEXT, (const uint8_t *)"final", 5);
  pw_rm_destroy(&w, parent, old_field); pw_rm_destroy(&w, parent, sparse_id(17));
  am_pw_insert_child(&w, parent, new_field, 0); am_pw_frame(&w, sparse_id(48), 7, 9, 100, 100);
  need(finish_apply(h, &w, 0, 1, 2, 1, &reset) == AM_OK && !reset &&
       am_ios_host_live_count(h) == 48 && !am_mock_uikit_find(m, old_field), "reuse+compact");
  const AmMockView *field = am_mock_uikit_find(m, new_field);
  need(field && field->text_len == 5 && !memcmp(field->text, "final", 5) &&
       field->props[AM_PROP_TEXT_REV] == 1 && m->mutation_calls == before + 10, "final TEXT/REV");
  am_pw_begin(&w, p, sizeof(p), false); am_pw_create(&w, sparse_id(50), AM_VIEW_BOX);
  am_pw_insert_child(&w, parent, sparse_id(50), 0); am_pw_remove_child(&w, parent, sparse_id(50)); am_pw_set_root(&w, sparse_id(50));
  before = m->mutation_calls;
  need(finish_apply(h, &w, 0, 1, 3, 1, &reset) == AM_ERR_INVALID && m->mutation_calls == before && !reset, "child-to-root");
  am_pw_begin(&w, p, sizeof(p), false);
  am_pw_set_str(&w, sparse_id(48), AM_PROP_TEXT, (const uint8_t *)"ok", 2); am_pw_move_child(&w, parent, sparse_id(48), 0);
  m->fail_on_mutation_n = before + 2;
  need(finish_apply(h, &w, 0, 1, 3, 1, &reset) == AM_IOS_ERR_HOST_APPLY && reset &&
       !m->live_count && !am_ios_host_live_count(h) && am_ios_host_frame_seq(h) == 2, "inc Pass 2 reset");
  before = m->mutation_calls; am_pw_begin(&w, p, sizeof(p), false);
  need(finish_apply(h, &w, 0, 1, 3, 1, &reset) == AM_ERR_INVALID && m->mutation_calls == before, "barred until reset");
  am_pw_begin(&w, p, sizeof(p), false); am_pw_create(&w, parent, AM_VIEW_BOX); am_pw_set_root(&w, parent);
  need(finish_apply(h, &w, AMBP_FLAG_FULL_RESET, 2, 1, 1, &reset) == AM_OK && am_ios_host_live_count(h) == 1, "recovery");
  am_ios_host_destroy(h);
  puts("[PASS] sparse IDs, COW rollback, identity reuse, committed callback reads");
}

static void test_frame_replay(AmMockUIKit *m) {
  uint8_t p[2048]; AmPw w; bool reset = false; const uint8_t bad_utf8[] = {0xff};
  AmIosHost *h = make_host(m);
  am_pw_begin(&w, p, sizeof(p), false); am_pw_create(&w, 1, AM_VIEW_BOX); am_pw_set_root(&w, 1);
  for (uint32_t id = 2; id <= 3; ++id) { am_pw_create(&w, id, AM_VIEW_TEXT); am_pw_insert_child(&w, 1, id, id - 2); }
  need(finish_apply(h, &w, AMBP_FLAG_FULL_RESET, 1, 1, 1, &reset) == AM_OK, "replay setup");
  am_pw_begin(&w, p, sizeof(p), false); am_pw_frame(&w, 2, 0, 1, 4000, 640); am_pw_frame(&w, 2, 0, 0, 4000, 640);
  need(finish_apply(h, &w, 0, 1, 2, 1, &reset) == AM_OK && !reset, "commit frame run");
  uint32_t before = m->mutation_calls;
  am_pw_begin(&w, p, sizeof(p), false);
  for (uint32_t i = 0; i < 48; ++i) am_pw_frame(&w, 2, 0, 99, 4000, 640);
  am_pw_set_str(&w, 2, AM_PROP_TEXT, bad_utf8, sizeof(bad_utf8));
  need(finish_apply(h, &w, 0, 1, 3, 1, &reset) == AM_ERR_UTF8 && !reset &&
       m->mutation_calls == before && am_ios_host_frame_seq(h) == 2, "bad UTF-8 aborts prefix");
  am_pw_begin(&w, p, sizeof(p), false);
  am_pw_frame(&w, 3, 0, 640, 4000, 640); am_pw_create(&w, 4, AM_VIEW_LAZY_LIST);
  am_pw_remove_child(&w, 1, 2); am_pw_remove_child(&w, 1, 3); am_pw_insert_child(&w, 1, 4, 0);
  am_pw_insert_child(&w, 4, 2, 0); am_pw_insert_child(&w, 4, 3, 1);
  am_pw_frame(&w, 4, 0, 0, 4000, 1280); am_pw_list_window(&w, 4, 42, 2, 0, 2, 640, 1280, 0, 0, 0, 0);
  need(finish_apply(h, &w, 0, 1, 3, 1, &reset) == AM_OK && !reset, "lazy-list sees flushed geometry");
  am_ios_host_destroy(h);
  puts("[PASS] single decode, frame journal publication and rollback");
}

static void test_text_replay_incarnations(AmMockUIKit *m) {
  uint8_t p[256]; AmPw w; bool reset = false;
  AmIosHost *h = make_host(m);
  am_pw_begin(&w, p, sizeof(p), false);
  am_pw_create(&w, 1, AM_VIEW_TEXT_FIELD); am_pw_set_str(&w, 1, AM_PROP_TEXT, (const uint8_t *)"old", 3);
  am_pw_set_i32(&w, 1, AM_PROP_TEXT_REV, 1); am_pw_destroy(&w, 1);
  am_pw_create(&w, 1, AM_VIEW_TEXT_FIELD); am_pw_set_root(&w, 1); am_pw_set_i32(&w, 1, AM_PROP_FIELD_ID, 42);
  am_pw_set_str(&w, 1, AM_PROP_TEXT, (const uint8_t *)"new", 3); am_pw_set_i32(&w, 1, AM_PROP_TEXT_REV, 3);
  need(finish_apply(h, &w, AMBP_FLAG_FULL_RESET, 1, 1, 1, &reset) == AM_OK && m->mutation_calls == 9, "incarnations");
  const AmMockView *field = am_mock_uikit_find(m, 1);
  need(field && field->text_len == 3 && !memcmp(field->text, "new", 3) && field->props[AM_PROP_TEXT_REV] == 3, "new pair");
  am_ios_host_destroy(h);
  puts("[PASS] text replay preserves same-patch node incarnations");
}

static void test_compact_slab_tiers(AmMockUIKit *m, const char *counter_path, const char *pulse_path) {
  AMUIKitOps o = am_mock_uikit_ops(); am_mock_uikit_init(m);
  AmSlabConfig bad = AM_SLAB_COMPACT; bad.tree_snapshot_bytes = 4097U;
  need(!am_ios_host_create_with_config(0, &o, m, NULL) && !am_ios_host_create_with_config(0, &o, m, &bad), "bad slab");
  AmIosHost *h = boot_ambc(m, counter_path, AM_PROFILE_LEGACY_V1, &AM_SLAB_COMPACT);
  const AmMockView *r = am_mock_uikit_find(m, m->root_id);
  need(r && r->kind == AM_VIEW_VSTACK && r->child_count == 2, "compact tree");
  const AmMockView *b = am_mock_uikit_find(m, r->children[1]);
  need(b && am_ios_host_send_tap(h, r->children[1], b->tap_handler_id, b->tap_view_epoch, 0) == AM_OK, "compact tap");
  const AmMockView *l = am_mock_uikit_find(m, r->children[0]);
  need(l && l->text_len == 8 && !memcmp(l->text, "Count: 1", 8), "compact text");
  am_ios_host_destroy(h);
  h = boot_ambc(m, pulse_path, AM_PROFILE_LEGACY_V1, &AM_SLAB_FEED);
  need(m->root_id != 0 && am_ios_host_send_lifecycle(h, 5U, 100U) == AM_ERR_INVALID, "feed+invalid lifecycle");
  am_ios_host_destroy(h);
  AmIosHost *hu = boot_ambc(m, counter_path, AM_PROFILE_UI_V1, &AM_SLAB_COMPACT);
  need(am_ios_host_send_lifecycle(hu, AM_LIFECYCLE_BACKGROUND, 2) == AM_OK &&
       am_ios_host_send_lifecycle(hu, AM_LIFECYCLE_THEME_DARK, 3) == AM_OK &&
       am_ios_host_send_lifecycle(hu, 5U, 4) == AM_ERR_INVALID, "UI_V1 lifecycle");
  am_ios_host_destroy(hu);
  /* Regression: mock props 30..32 set/unset must not overflow AmMockView.props[]. */
  am_mock_uikit_init(m);
  need(o.create_view(m, 99U, AM_VIEW_TEXT_FIELD) == AM_OK &&
       o.set_prop_i32(m, 99U, AM_PROP_BG_RGBA, (int32_t)0x112233FFU) == AM_OK &&
       o.set_prop_i32(m, 99U, AM_PROP_FG_RGBA, (int32_t)0x445566FFU) == AM_OK &&
       o.set_prop_i32(m, 99U, AM_PROP_FONT_SIZE_Q4, 320) == AM_OK &&
       o.set_prop_i32(m, 99U, AM_PROP_INPUT_TYPE, AM_INPUT_PASSWORD) == AM_OK &&
       o.set_prop_i32(m, 99U, AM_PROP_RETURN_KEY, AM_RETURN_SEND) == AM_OK &&
       o.set_prop_i32(m, 99U, AM_PROP_FOCUSED, 1) == AM_OK, "mock props 30..32 set");
  const AmMockView *mv = am_mock_uikit_find(m, 99U);
  need(mv && mv->props[AM_PROP_INPUT_TYPE] == AM_INPUT_PASSWORD && mv->props[AM_PROP_RETURN_KEY] == AM_RETURN_SEND &&
       mv->props[AM_PROP_FOCUSED] == 1 && mv->bg_rgba == (int32_t)0x112233FFU &&
       mv->fg_rgba == (int32_t)0x445566FFU && mv->font_size_q4 == 320 &&
       o.unset_prop(m, 99U, AM_PROP_INPUT_TYPE) == AM_OK && o.unset_prop(m, 99U, AM_PROP_RETURN_KEY) == AM_OK &&
       o.unset_prop(m, 99U, AM_PROP_FOCUSED) == AM_OK && !mv->props[AM_PROP_INPUT_TYPE] &&
       !mv->props[AM_PROP_RETURN_KEY] && !mv->props[AM_PROP_FOCUSED] &&
       mv->bg_rgba == (int32_t)0x112233FFU && mv->font_size_q4 == 320, "mock props 30..32 bounds");
  puts("[PASS] iOS am_ios_host_create_with_config COMPACT/FEED tiers + UI_V1 lifecycle + mock props 30..32 + fail-closed");
}

int main(int argc, char **argv) {
  need(argc == 3, "usage: test_ios_smoke counter.ambc pulse_feed.ambc");
  /* Keep large view table off stack even under aggressive sanitizer inlining. */
  AmMockUIKit *m = malloc(sizeof(*m)); need(m != NULL, "mock alloc");
  test_counter(m, argv[1]); test_pulse(m, argv[2]); test_crafted(m);
  test_environment_and_thread_guards(m); test_faults(m); test_indexed_delta(m);
  test_frame_replay(m); test_text_replay_incarnations(m); test_compact_slab_tiers(m, argv[1], argv[2]);
  free(m);
  puts("[PASS] full iOS host-adapter smoke suite");
  return 0;
}
