/*
 * tests/mobile/test_r15_regress.c -- R15 audit regressions for the iOS C11
 * host adapter (ext/mobile/ios/am_ios_reconciler.c) and the shared lazy-list
 * geometry helpers (ext/mobile/core/am_protocol.h).
 *
 * Covers:
 *   C-2  Pass 2 never dereferences a node that a later op of the same patch
 *        destroyed (OP_CREATE -> OP_LIST_WINDOW|OP_SCROLL_TO|OP_SCROLL_RESTORE
 *        -> OP_DESTROY, plus destroy-and-recreate as another kind).
 *   H-2  OP_LIST_WINDOW geometry is range-checked before the logical base is
 *        derived, and the shared helpers are overflow-free for any int64.
 *   M-4  empty (NULL, 0) text edits are accepted, a refused edit does not burn
 *        its revision, an accepted one does, and hot reload from inside a host
 *        callback is refused with AM_ERR_BUSY.
 *   M-6  the raw u32 host revision reaches update() unsigned.
 *   H-1  host-side viewport insets stay inside the q4 size envelope.
 *   Neon follow-ups: HIGH-2 (re-entry from measure_text, deferred destroy)
 *   and MEDIUM-2 (OP_LIST_WINDOW / scrolls replayed at the commit boundary
 *   for the surviving incarnation, after every row OP_CREATE).
 *   R16  a parent whose children were all removed by a committed patch can be
 *        refilled (the Pass 1 clone no longer keeps a capacity without a
 *        buffer, which made OP_INSERT_CHILD write through NULL).
 *
 * Usage: test_r15_regress TEXTFIELD.ambc   (built by run_mobile_tests.aln from
 * tests/mobile/r15_textfield.aln). Exits 0 and prints [PASS] lines on success.
 * Built with -fsanitize=undefined -fsanitize-trap=undefined and run under
 * Valgrind by the consolidated runner.
 */
#include "AMUIKitMockRuntime.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int g_checks = 0;

static void need(bool ok, const char *what) {
  g_checks++;
  if (!ok) {
    fprintf(stderr, "[FAIL] R15 regress: %s\n", what);
    exit(1);
  }
}

static int apply(AmIosHost *h, const uint8_t *b, uint32_t n) {
  bool reset = false;
  AmPatchEnvelope e;
  am_memset(&e, 0, sizeof(e));
  e.patch_bytes = b;
  e.patch_len = n;
  e.measure_env_gen = 1;
  return am_ios_host_apply_patch(h, &e, &reset);
}

static uint8_t g_patch[65536];

/* Fresh mock host with no application code loaded. */
static AmIosHost *fresh_host(AmMockUIKit *m, AMUIKitOps *o) {
  am_mock_uikit_init(m);
  *o = am_mock_uikit_ops();
  AmIosHost *h = am_ios_host_create(0, o, m);
  need(h != NULL, "host create");
  return h;
}

/* C-2: CREATE(1) -> <op on 1> -> DESTROY(1), FULL_RESET. kind_after != 0
 * re-creates id 1 as that kind after the destroy. */
static uint32_t destroyed_target_patch(uint8_t list_op, uint8_t kind,
                                       uint8_t kind_after) {
  AmPw w;
  am_pw_begin(&w, g_patch, sizeof(g_patch), false);
  am_pw_create(&w, 1, kind);
  if (list_op == AM_BP_LIST_WINDOW)
    am_pw_list_window(&w, 1, 42, 10, 0, 0, 640, 6400, 0, 0, 0, 0);
  else if (list_op == AM_BP_SCROLL_TO)
    am_pw_scroll_to(&w, 1, 320, 1);
  else
    am_pw_scroll_restore(&w, 1, 160, 1);
  am_pw_destroy(&w, 1);
  if (kind_after != 0U) {
    am_pw_create(&w, 1, kind_after);
    am_pw_set_root(&w, 1);
    am_pw_frame(&w, 1, 0, 0, 1600, 1600);
  }
  am_pw_finish(&w, AMBP_FLAG_FULL_RESET, 1, 1);
  return w.len;
}

static void test_c2_destroyed_targets(AmMockUIKit *m) {
  static const struct {
    uint8_t op, kind, after;
    const char *what;
  } cases[] = {
      {AM_BP_LIST_WINDOW, AM_VIEW_LAZY_LIST, 0, "LIST_WINDOW on a destroyed list"},
      {AM_BP_SCROLL_TO, AM_VIEW_LAZY_LIST, 0, "SCROLL_TO on a destroyed list"},
      {AM_BP_SCROLL_TO, AM_VIEW_SCROLL_VIEW, 0, "SCROLL_TO on a destroyed scroll view"},
      {AM_BP_SCROLL_RESTORE, AM_VIEW_SCROLL_VIEW, 0, "SCROLL_RESTORE on a destroyed scroll view"},
      {AM_BP_LIST_WINDOW, AM_VIEW_LAZY_LIST, AM_VIEW_TEXT, "LIST_WINDOW then re-create as TEXT"},
      {AM_BP_SCROLL_TO, AM_VIEW_LAZY_LIST, AM_VIEW_BOX, "SCROLL_TO then re-create as BOX"},
  };
  for (size_t i = 0; i < sizeof(cases) / sizeof(cases[0]); ++i) {
    AMUIKitOps o;
    AmIosHost *h = fresh_host(m, &o);
    uint32_t n = destroyed_target_patch(cases[i].op, cases[i].kind, cases[i].after);
    need(apply(h, g_patch, n) == AM_OK, cases[i].what);
    const AmMockView *v = am_mock_uikit_find(m, 1);
    if (cases[i].after == 0U) {
      need(am_ios_host_live_count(h) == 0U && (v == NULL || !v->alive),
           "destroyed target leaves no live node");
    } else {
      need(am_ios_host_live_count(h) == 1U && v != NULL &&
               v->kind == (AmViewKind)cases[i].after,
           "re-created node has its final kind");
    }
    am_ios_host_destroy(h);
  }
  puts("[PASS] C-2: Pass 2 skips window/scroll ops on nodes destroyed later in the patch");
}

/* H-2: one LIST_WINDOW with explicit geometry on a fresh 1600-q4-tall lazy
 * list, materializing end - first TEXT rows (when that count is small). */
static uint32_t list_window_patch(uint32_t total, uint32_t first, uint32_t end,
                                  int32_t item_h, int64_t content_h,
                                  int64_t origin) {
  AmPw w;
  am_pw_begin(&w, g_patch, sizeof(g_patch), false);
  am_pw_create(&w, 1, AM_VIEW_LAZY_LIST);
  am_pw_set_root(&w, 1);
  am_pw_frame(&w, 1, 0, 0, 1600, 1600);
  uint32_t rows = (end >= first && end - first <= 16U) ? end - first : 0U;
  for (uint32_t k = 0; k < rows; ++k) {
    int64_t y = am_clamp_i64((int64_t)k * item_h, 0, AM_Q4_COORD_MAX);
    am_pw_create(&w, 2U + k, AM_VIEW_TEXT);
    am_pw_insert_child(&w, 1, 2U + k, k);
    am_pw_frame(&w, 2U + k, 0, (int32_t)y, 1600,
                (int32_t)am_clamp_i64(item_h, 0, AM_Q4_COORD_MAX));
  }
  am_pw_list_window(&w, 1, 42, total, first, end, item_h, content_h, origin, 0,
                    0, 0);
  am_pw_finish(&w, AMBP_FLAG_FULL_RESET, 1, 1);
  return w.len;
}

static void test_h2_list_window_geometry(AmMockUIKit *m) {
  static const struct {
    uint32_t total, first, end;
    int32_t item_h;
    int64_t content_h, origin;
  } bad[] = {
      {10, 0, 2, 800, INT64_MAX, INT64_MIN},
      {10, 0, 2, 800, 8000, INT64_MIN},
      {10, 0, 2, 800, INT64_MIN, INT64_MAX},
      {10, 0, 2, 800, 8000, INT64_MAX},
      {10, 0, 2, INT32_MIN, 8000, 0},
      {10, 0, 2, INT32_MAX, 8000, 0},
      {UINT32_MAX, 0, 2, 800, INT64_MAX, 0},
      {10, 0, 11, 800, 8000, 0},
      {10, 5, 7, 800, 8000, 0},
  };
  for (size_t i = 0; i < sizeof(bad) / sizeof(bad[0]); ++i) {
    AMUIKitOps o;
    AmIosHost *h = fresh_host(m, &o);
    uint32_t n = list_window_patch(bad[i].total, bad[i].first, bad[i].end,
                                   bad[i].item_h, bad[i].content_h,
                                   bad[i].origin);
    need(apply(h, g_patch, n) == AM_ERR_INVALID && m->mutation_calls == 0U,
         "out-of-range OP_LIST_WINDOW geometry rejected in Pass 1");
    am_ios_host_destroy(h);
  }
  /* A legal window still applies. */
  AMUIKitOps o;
  AmIosHost *h = fresh_host(m, &o);
  need(apply(h, g_patch, list_window_patch(10, 0, 2, 800, 8000, 0)) == AM_OK,
       "legal OP_LIST_WINDOW geometry applies");
  am_ios_host_destroy(h);
  /* The shared helpers are total over int64 (no signed overflow). */
  const int64_t ext[] = {INT64_MIN, INT64_MIN + 1, -1, 0, 1, INT64_MAX - 1,
                         INT64_MAX};
  const size_t ne = sizeof(ext) / sizeof(ext[0]);
  int64_t sink = 0;
  for (size_t a = 0; a < ne; ++a)
    for (size_t b = 0; b < ne; ++b)
      for (size_t c = 0; c < ne; ++c) {
        int64_t base = am_lazy_logical_base_q4(ext[a], ext[b], ext[c], 16);
        need(base >= 0, "logical base clamps to >= 0");
        sink ^= base;
        for (size_t d = 0; d < ne; ++d)
          sink += am_lazy_is_viewport_covered(ext[a], ext[b], ext[c], ext[d],
                                              am_lazy_phys_surface_q4(48),
                                              ext[(a + d) % ne], ext[(b + c) % ne])
                      ? 1
                      : 0;
      }
  (void)sink;
  need(am_lazy_logical_base_q4(0, 0, 6400, 16) == 0,
       "small content keeps a zero base");
  puts("[PASS] H-2: OP_LIST_WINDOW range checks precede the overflow-free lazy-list math");
}

/* ---- M-4 hot reload refused from inside a host callback ---------------- */

#ifndef ALIEN_MOBILE_RELEASE
static AmIosHost *g_reentry_host;
static int g_reentry_reload_rc = 12345, g_reentry_auth_rc = 12345;
static int (*g_mock_set_frame)(void *, uint32_t, int32_t, int32_t, int32_t,
                               int32_t);

/* set_frame callback that re-enters the host with both hot-reload entry
 * points while Pass 2 of a patch is running. */
static int reentrant_set_frame(void *ctx, uint32_t id, int32_t x, int32_t y,
                               int32_t w, int32_t h) {
  static const uint8_t junk[64];
  if (g_reentry_host != NULL) {
    AmReloadAuth auth;
    uint8_t mac[32];
    am_memset(&auth, 0, sizeof(auth));
    am_memset(mac, 0xA5, sizeof(mac));
    g_reentry_reload_rc =
        am_ios_host_hot_reload(g_reentry_host, junk, sizeof(junk), NULL, 0);
    g_reentry_auth_rc = am_ios_host_hot_reload_authenticated(
        g_reentry_host, &auth, junk, sizeof(junk), NULL, 0, mac);
    for (size_t i = 0; i < sizeof(mac); ++i)
      need(mac[i] == 0U, "refused authenticated reload zeroes the host MAC");
    g_reentry_host = NULL;
  }
  return g_mock_set_frame(ctx, id, x, y, w, h);
}
#endif

static void test_m4_reload_busy(AmMockUIKit *m) {
#ifndef ALIEN_MOBILE_RELEASE
  am_mock_uikit_init(m);
  AMUIKitOps o = am_mock_uikit_ops();
  g_mock_set_frame = o.set_frame;
  o.set_frame = reentrant_set_frame;
  AmIosHost *h = am_ios_host_create(0, &o, m);
  need(h != NULL, "reentrant host create");
  AmPw w;
  am_pw_begin(&w, g_patch, sizeof(g_patch), false);
  am_pw_create(&w, 1, AM_VIEW_BOX);
  am_pw_set_root(&w, 1);
  am_pw_frame(&w, 1, 0, 0, 1600, 1600);
  am_pw_finish(&w, AMBP_FLAG_FULL_RESET, 1, 1);
  g_reentry_host = h;
  need(apply(h, g_patch, w.len) == AM_OK, "patch with reentrant callback applies");
  need(g_reentry_reload_rc == AM_ERR_BUSY, "hot reload inside a callback is AM_ERR_BUSY");
  need(g_reentry_auth_rc == AM_ERR_BUSY,
       "authenticated hot reload inside a callback is AM_ERR_BUSY");
  am_ios_host_destroy(h);
  puts("[PASS] M-4: hot reload from a host callback is refused with AM_ERR_BUSY");
#else
  (void)m;
  puts("[SKIP] M-4 reload busy: hot reload is absent from ALIEN_MOBILE_RELEASE");
#endif
}

/* ---- M-4 / M-6 text edits ------------------------------------------------ */

/* First live mock view of the given kind, or NULL. */
static const AmMockView *find_kind(const AmMockUIKit *m, AmViewKind kind) {
  for (uint32_t i = 0; i < AM_MOCK_MAX_VIEWS; ++i)
    if (m->views[i].alive && m->views[i].kind == kind)
      return &m->views[i];
  return NULL;
}

static size_t read_file(const char *p, uint8_t *b, size_t cap) {
  FILE *f = fopen(p, "rb");
  need(f != NULL, "open textfield AMBC");
  size_t n = fread(b, 1, cap, f);
  need(n > 0 && feof(f) && !ferror(f), "read textfield AMBC");
  need(fclose(f) == 0, "close textfield AMBC");
  return n;
}

/* Committed State(text, rev) of the text-field fixture app. */
static void app_state(AmIosHost *h, const uint8_t **text, uint32_t *text_len,
                      int64_t *rev) {
  AmApp *app = am_ios_host_app(h);
  need(app != NULL, "fixture app");
  int err = 0;
  AmVal st = app->committed_state;
  AmVal t = am_rt_struct_get(&app->ctx, st, 0, &err);
  need(err == 0 && am_val_get_str(&app->ctx, t, text, text_len), "state text");
  need(am_val_get_i64(am_rt_struct_get(&app->ctx, st, 1, &err), rev) && err == 0,
       "state rev");
}

static void test_m4_text_edits(AmMockUIKit *m, const char *fixture) {
  /* Refused edits keep their revision; a NULL buffer needs length 0. */
  {
    AMUIKitOps o;
    AmIosHost *h = fresh_host(m, &o);
    AmPw w;
    am_pw_begin(&w, g_patch, sizeof(g_patch), false);
    am_pw_create(&w, 1, AM_VIEW_TEXT_FIELD);
    am_pw_set_root(&w, 1);
    am_pw_set_i32(&w, 1, AM_PROP_FIELD_ID, 7);
    am_pw_set_str(&w, 1, AM_PROP_TEXT, (const uint8_t *)"", 0);
    am_pw_set_i32(&w, 1, AM_PROP_TEXT_REV, 1);
    am_pw_bind(&w, 1, AM_EV_TEXT_CHANGE, 9);
    am_pw_frame(&w, 1, 0, 0, 1600, 320);
    am_pw_finish(&w, AMBP_FLAG_FULL_RESET, 1, 1);
    need(apply(h, g_patch, w.len) == AM_OK, "text field patch applies");
    /* No code is loaded, so the core refuses every step after the host
     * accepted the edit: the revision must stay usable for a retry. */
    need(am_ios_host_send_text_change(h, 1, 9, 1, 2, NULL, 0, 0) == AM_ERR_INVALID,
         "empty (NULL, 0) edit passes host validation");
    need(am_ios_host_send_text_change(h, 1, 9, 1, 2, (const uint8_t *)"a", 1, 0) ==
             AM_ERR_INVALID,
         "refused edit does not burn its revision");
    need(am_ios_host_send_text_change(h, 1, 9, 1, 4, NULL, 1, 0) ==
             AM_IOS_ERR_STALE_EVENT,
         "NULL buffer with non-zero length rejected");
    am_ios_host_destroy(h);
  }
  /* Accepted edits through a real app: burned on success, unsigned rev. */
  static uint8_t bc[1 << 16];
  size_t n = read_file(fixture, bc, sizeof(bc));
  AMUIKitOps o;
  AmIosHost *h = fresh_host(m, &o);
  need(am_ios_host_load_bytecode(h, bc, n) == AM_OK, "textfield load");
  need(am_ios_host_send_viewport(h, 390 * 16, 844 * 16, 0, 0, 48) == AM_OK,
       "textfield viewport");
  const AmMockView *f = find_kind(m, AM_VIEW_TEXT_FIELD);
  need(f != NULL, "textfield mounted");
  uint32_t id = f->node_id, hd = f->handlers[AM_EV_TEXT_CHANGE],
           ep = f->handler_epoch[AM_EV_TEXT_CHANGE];
  const uint8_t *t = NULL;
  uint32_t tl = 0;
  int64_t rev = -1;
  need(am_ios_host_send_text_change(h, id, hd, ep, 2, (const uint8_t *)"hi", 2, 1) ==
           AM_OK,
       "accepted edit");
  app_state(h, &t, &tl, &rev);
  need(tl == 2 && memcmp(t, "hi", 2) == 0 && rev == 2, "edit reached update()");
  need(am_ios_host_send_text_change(h, id, hd, ep, 2, (const uint8_t *)"hj", 2, 2) ==
           AM_IOS_ERR_STALE_EVENT,
       "accepted revision is burned");
  need(am_ios_host_send_text_change(h, id, hd, ep, 4, NULL, 0, 3) == AM_OK,
       "empty (NULL, 0) clear accepted end to end");
  app_state(h, &t, &tl, &rev);
  need(tl == 0 && rev == 4, "field cleared");
  uint32_t big = UINT32_C(0x80000002);
  need(am_ios_host_send_text_change(h, id, hd, ep, big, (const uint8_t *)"big", 3, 4) ==
           AM_OK,
       "revision above 2^31 accepted");
  app_state(h, &t, &tl, &rev);
  need(rev == (int64_t)big, "update() sees the raw u32 revision (M-6)");
  /* H-1 host-side: insets outside the q4 envelope never reach the core. */
  need(am_ios_host_send_viewport(h, 390 * 16, 844 * 16, AM_Q4_COORD_MAX + 1, 0, 48) ==
           AM_ERR_INVALID,
       "safe_top above the q4 envelope rejected");
  need(am_ios_host_send_viewport(h, 390 * 16, 844 * 16, 0, INT32_MAX, 48) ==
           AM_ERR_INVALID,
       "safe_bot INT32_MAX rejected");
  need(am_ios_host_send_viewport(h, 390 * 16, 844 * 16, 64, 64, 48) == AM_OK,
       "legal insets accepted");
  am_ios_host_destroy(h);
  puts("[PASS] M-4/M-6/H-1: text edit revisions, empty edits, u32 revs, viewport insets");
}

/* ---- Neon MEDIUM-2: windows and scrolls apply at the commit boundary ---- */

/* 1600-q4-tall lazy list 1 whose rows 2 and 3 (800 q4 each) are created and
 * framed AFTER its OP_LIST_WINDOW. With first > 0 the projected row origin
 * (window origin - logical base + row y) differs from the raw row SET_FRAME,
 * so a raw frame replayed after the projection would be visible. */
static uint32_t window_before_rows_patch(uint32_t first, bool recreate) {
  AmPw w;
  am_pw_begin(&w, g_patch, sizeof(g_patch), false);
  if (recreate) {
    /* A first incarnation of id 1 with its own window, destroyed in-patch. */
    am_pw_create(&w, 1, AM_VIEW_LAZY_LIST);
    am_pw_list_window(&w, 1, 41, 10, 0, 0, 800, 8000, 0, 0, 0, 0);
    am_pw_destroy(&w, 1);
  }
  int64_t origin = (int64_t)first * 800;
  am_pw_create(&w, 1, AM_VIEW_LAZY_LIST);
  am_pw_set_root(&w, 1);
  am_pw_frame(&w, 1, 0, 0, 1600, 1600);
  if (!recreate)
    am_pw_list_window(&w, 1, 43, 10, first, first + 2U, 800, 8000, origin,
                      origin, 0, 0);
  am_pw_create(&w, 2, AM_VIEW_TEXT);
  am_pw_create(&w, 3, AM_VIEW_TEXT);
  am_pw_insert_child(&w, 1, 2, 0);
  am_pw_insert_child(&w, 1, 3, 1);
  am_pw_frame(&w, 2, 0, 0, 1600, 800);
  am_pw_frame(&w, 3, 0, 800, 1600, 800);
  if (recreate)
    am_pw_list_window(&w, 1, 43, 10, first, first + 2U, 800, 8000, origin,
                      origin, 0, 0);
  am_pw_finish(&w, AMBP_FLAG_FULL_RESET, 1, 1);
  return w.len;
}

static void test_m2_window_order(AmMockUIKit *m) {
  for (int recreate = 0; recreate < 2; ++recreate) {
    for (uint32_t first = 0; first <= 5U; first += 5U) {
      AMUIKitOps o;
      AmIosHost *h = fresh_host(m, &o);
      uint32_t n = window_before_rows_patch(first, recreate != 0);
      need(apply(h, g_patch, n) == AM_OK,
           recreate ? "window of a re-created LAZY_LIST applies"
                    : "OP_LIST_WINDOW before its row OP_CREATEs applies");
      const AmMockView *list = am_mock_uikit_find(m, 1);
      const AmMockView *r0 = am_mock_uikit_find(m, 2);
      const AmMockView *r1 = am_mock_uikit_find(m, 3);
      need(list && list->kind == AM_VIEW_LAZY_LIST && list->list_id == 43U &&
               list->first == first && list->end == first + 2U,
           "only the surviving incarnation's window is installed");
      int64_t base = list->logical_base_y_q4;
      need(r0 && r1 &&
               r0->y_q4 == (int32_t)((int64_t)first * 800 - base) &&
               r1->y_q4 == (int32_t)((int64_t)first * 800 - base + 800),
           "rows are projected after their creation, over any raw frame");
      am_ios_host_destroy(h);
    }
  }
  /* A scroll target issued to an incarnation destroyed later in the patch
   * never reaches the re-created view with the same id. */
  AMUIKitOps o;
  AmIosHost *h = fresh_host(m, &o);
  AmPw w;
  am_pw_begin(&w, g_patch, sizeof(g_patch), false);
  am_pw_create(&w, 1, AM_VIEW_SCROLL_VIEW);
  am_pw_scroll_to(&w, 1, 160, 1);
  am_pw_destroy(&w, 1);
  am_pw_create(&w, 1, AM_VIEW_SCROLL_VIEW);
  am_pw_set_root(&w, 1);
  am_pw_frame(&w, 1, 0, 0, 1600, 1600);
  am_pw_finish(&w, AMBP_FLAG_FULL_RESET, 1, 1);
  need(apply(h, g_patch, w.len) == AM_OK, "scroll then destroy and re-create applies");
  const AmMockView *sv = am_mock_uikit_find(m, 1);
  need(sv && sv->scroll_y_q4 == 0 && sv->jump_seq == 0U,
       "re-created view receives no stale scroll target");
  am_ios_host_destroy(h);
  puts("[PASS] MEDIUM-2: list windows and scrolls replay at the commit boundary for surviving incarnations");
}

/* ---- R16: refill a parent whose children were all removed --------------- */

/* Patch for frame `seq` (FULL_RESET when seq == 1) that leaves VSTACK 1 as the
 * root with exactly the children `ids[0..n)`, creating each one. */
static uint32_t refill_patch(uint32_t seq, const uint32_t *ids, uint32_t n) {
  AmPw w;
  am_pw_begin(&w, g_patch, sizeof(g_patch), false);
  if (seq == 1U) {
    am_pw_create(&w, 1, AM_VIEW_VSTACK);
    am_pw_set_root(&w, 1);
    am_pw_frame(&w, 1, 0, 0, 1600, 1600);
  }
  for (uint32_t i = 0; i < n; ++i) {
    am_pw_create(&w, ids[i], AM_VIEW_TEXT);
    am_pw_insert_child(&w, 1, ids[i], i);
    am_pw_frame(&w, ids[i], 0, (int32_t)(160U * i), 1600, 160);
  }
  am_pw_finish(&w, seq == 1U ? AMBP_FLAG_FULL_RESET : 0U, 1, seq);
  return w.len;
}

/* Remove and destroy every child of VSTACK 1 in frame `seq`. */
static uint32_t empty_patch(uint32_t seq, const uint32_t *ids, uint32_t n) {
  AmPw w;
  am_pw_begin(&w, g_patch, sizeof(g_patch), false);
  for (uint32_t i = 0; i < n; ++i) {
    am_pw_remove_child(&w, 1, ids[i]);
    am_pw_destroy(&w, ids[i]);
  }
  am_pw_finish(&w, 0U, 1, seq);
  return w.len;
}

/* A committed node whose children were all removed keeps a spare child
 * buffer. Pass 1 clones it into the candidate tree, and the clone must not
 * inherit that capacity without the buffer: INSERT_CHILD into the emptied
 * parent used to write through a NULL children array (SIGSEGV). */
static void test_r16_refill_emptied_parent(AmMockUIKit *m) {
  AMUIKitOps o;
  AmIosHost *h = fresh_host(m, &o);
  const uint32_t first[3] = {2, 3, 4}, second[1] = {5}, third[2] = {6, 7};
  need(apply(h, g_patch, refill_patch(1, first, 3)) == AM_OK, "mount VSTACK with three children");
  need(apply(h, g_patch, empty_patch(2, first, 3)) == AM_OK, "remove every child");
  const AmMockView *root = am_mock_uikit_find(m, 1);
  need(root && root->child_count == 0U && m->live_count == 1U, "root is empty");
  need(apply(h, g_patch, refill_patch(3, second, 1)) == AM_OK, "insert into the emptied parent");
  root = am_mock_uikit_find(m, 1);
  need(root && root->child_count == 1U && root->children[0] == 5U && m->live_count == 2U,
       "refilled parent holds its new child");
  need(apply(h, g_patch, empty_patch(4, second, 1)) == AM_OK, "empty the parent again");
  need(apply(h, g_patch, refill_patch(5, third, 2)) == AM_OK, "refill with two children");
  root = am_mock_uikit_find(m, 1);
  need(root && root->child_count == 2U && root->children[0] == 6U && root->children[1] == 7U &&
           am_ios_host_live_count(h) == 3U && m->live_count == 3U,
       "second refill keeps child order and live counts");
  am_ios_host_destroy(h);
  puts("[PASS] R16: a parent emptied by a committed patch can be refilled");
}

/* ---- Neon HIGH-2: re-entry from measure_text ---------------------------- */

static AmIosHost *g_mt_host;
static bool g_mt_destroy;
static int g_mt_apply_rc, g_mt_reload_rc, g_mt_vp_rc, g_mt_step_rc;
static int (*g_mock_measure)(void *, uint16_t, uint16_t, int32_t, int32_t,
                             uint16_t, const uint8_t *, uint16_t, int32_t *,
                             int32_t *);

/* measure_text that re-enters the host once: apply, reload, viewport and a
 * raw step are all refused; optionally it destroys the host. */
static int reentrant_measure(void *ctx, uint16_t fid, uint16_t fw, int32_t fs,
                             int32_t mw, uint16_t ml, const uint8_t *s,
                             uint16_t sl, int32_t *w, int32_t *hh) {
  AmIosHost *host = g_mt_host;
  if (host != NULL) {
    g_mt_host = NULL;
    static uint8_t inner[256];
    AmPw pw;
    am_pw_begin(&pw, inner, sizeof(inner), false);
    am_pw_create(&pw, 99, AM_VIEW_BOX);
    am_pw_set_root(&pw, 99);
    am_pw_frame(&pw, 99, 0, 0, 16, 16);
    am_pw_finish(&pw, AMBP_FLAG_FULL_RESET, 9, 1);
    g_mt_apply_rc = apply(host, inner, pw.len);
#ifndef ALIEN_MOBILE_RELEASE
    static const uint8_t junk[64];
    g_mt_reload_rc =
        am_ios_host_hot_reload(host, junk, sizeof(junk), NULL, 0);
#else
    g_mt_reload_rc = AM_ERR_BUSY;
#endif
    g_mt_vp_rc = am_ios_host_send_viewport(host, 390 * 16, 844 * 16, 0, 0, 48);
    uint8_t ev[AM_AMEV_HDR_SIZE];
    int n = am_amev_write_header(ev, sizeof(ev), 0, 0, 0, 0);
    g_mt_step_rc = n > 0 ? am_ios_host_step_raw(host, ev, (size_t)n) : n;
    if (g_mt_destroy)
      am_ios_host_destroy(host);
  }
  return g_mock_measure(ctx, fid, fw, fs, mw, ml, s, sl, w, hh);
}

static void test_h2_measure_reentry(AmMockUIKit *m, const char *fixture) {
  static uint8_t bc[1 << 16];
  size_t n = read_file(fixture, bc, sizeof(bc));
  for (int destroy = 0; destroy < 2; ++destroy) {
    am_mock_uikit_init(m);
    AMUIKitOps o = am_mock_uikit_ops();
    g_mock_measure = o.measure_text;
    o.measure_text = reentrant_measure;
    AmIosHost *h = am_ios_host_create(0, &o, m);
    need(h != NULL, "measure host create");
    need(am_ios_host_load_bytecode(h, bc, n) == AM_OK, "measure host load");
    g_mt_apply_rc = g_mt_reload_rc = g_mt_vp_rc = g_mt_step_rc = 12345;
    g_mt_destroy = destroy != 0;
    g_mt_host = h;
    int rc = am_ios_host_send_viewport(h, 390 * 16, 844 * 16, 0, 0, 48);
    need(g_mt_host == NULL && m->measure_calls > 0U,
         "bootstrap turn measured text");
    need(g_mt_apply_rc == AM_ERR_BUSY, "apply_patch inside measure_text is AM_ERR_BUSY");
    need(g_mt_reload_rc == AM_ERR_BUSY, "hot reload inside measure_text is AM_ERR_BUSY");
    need(g_mt_vp_rc == AM_ERR_BUSY, "viewport inside measure_text is AM_ERR_BUSY");
    need(g_mt_step_rc == AM_ERR_BUSY, "raw step inside measure_text is AM_ERR_BUSY");
    if (destroy) {
      /* The host is gone: only the return code may be inspected. */
      need(rc != AM_OK, "turn whose measure_text destroyed the host fails");
    } else {
      need(rc == AM_OK && find_kind(m, AM_VIEW_TEXT_FIELD) != NULL,
           "turn completes after refused re-entry");
      am_ios_host_destroy(h);
    }
  }
  puts("[PASS] HIGH-2: measure_text re-entry is refused and a destroy is deferred past the turn");
}

int main(int argc, char **argv) {
  if (argc != 2) {
    fprintf(stderr, "usage: %s TEXTFIELD.ambc\n", argv[0]);
    return 2;
  }
  /* Reset one heap-backed mock per case instead of accumulating view tables
   * in the sanitizer-instrumented stack frame. */
  AmMockUIKit *m = malloc(sizeof(*m));
  if (m == NULL) {
    fprintf(stderr, "R15 regress: mock UIKit allocation failed\n");
    return 1;
  }
  test_c2_destroyed_targets(m);
  test_h2_list_window_geometry(m);
  test_m4_reload_busy(m);
  test_m4_text_edits(m, argv[1]);
  test_m2_window_order(m);
  test_r16_refill_emptied_parent(m);
  test_h2_measure_reentry(m, argv[1]);
  free(m);
  printf("[PASS] R15 iOS host regressions: %d checks\n", g_checks);
  return 0;
}
