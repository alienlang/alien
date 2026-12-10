/*
 * tests/touch/test_ios_wave3.c -- Wave 3 iOS reconciler & host parity suite:
 *   - am_ios_valid_image_uri (§A.5.1 bundle:// + https:// DNS/path grammar)
 *   - am_ios_valid_deep_link_route (§A.5.4 canonical dot-free route grammar)
 *   - am_ios_host_send_viewport_insets paired mount + offered root rect + env_gen bump
 *   - am_ios_host_send_long_press, am_ios_host_send_swipe (4 dirs), am_ios_host_send_refresh
 *   - am_ios_host_enqueue_deep_link (16-cap drop-newest FIFO) + am_ios_host_drain_deep_link
 *   - [w6] am_ios_host_is_bulk_update flag reset across the hot_reload
 *     success/error/deferred_destroy paths (UAF guard: finish_turn must
 *     clear bulk_update_in_progress BEFORE destroy_now, so the Objective-C
 *     host never reads the flag through a freed AmIosHost).
 *
 * Optional argv[1]: path to counter.ambc (any valid AMBC fixture). When
 * provided, the `bulk_update_in_progress` lifecycle regression suite runs;
 * otherwise it reports [SKIP] so the test stays runnable standalone.
 */
#include "AMUIKitMockRuntime.h"
#include "am_ios_reconciler.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int g_fails = 0;

static void need(int ok, const char *msg) {
  if (!ok) {
    fprintf(stderr, "[FAIL] %s\n", msg);
    g_fails++;
  }
}

static const uint8_t W3_IOS_SCHEMA[3] = { 0, 0, 2 }; /* SD_I59 */

typedef struct {
  int insets_calls;
  int swipe_calls;
  int last_swipe_dir;
  int refresh_calls;
  int long_press_calls;
  int deep_link_calls;
  char last_route[64];
} W3IosTracker;

static W3IosTracker g_tr;

static AmVal mk_style_auto(AmExecCtx *ctx, int *err) {
  AmVal s[17];
  s[0] = am_val_from_i59(-1); s[1] = am_val_from_i59(-1);
  s[2] = am_val_from_i59(0);  s[3] = am_val_from_i59(AM_Q4_COORD_MAX);
  s[4] = am_val_from_i59(0);  s[5] = am_val_from_i59(AM_Q4_COORD_MAX);
  for (int i = 6; i <= 10; ++i) s[i] = am_val_from_i59(0);
  s[11] = am_val_from_i59(0); s[12] = am_val_from_i59(1);
  s[13] = am_val_from_i59(-1); s[14] = am_val_from_i59(3);
  s[15] = am_val_from_i59(0); s[16] = am_val_from_i59(255);
  return am_rt_mk_vec(ctx, s, 17, err);
}

static int fn_init(AmExecCtx *ctx, AmVal *out) {
  (void)ctx;
  *out = am_val_from_i59(0);
  return AM_OK;
}

static int fn_update(AmExecCtx *ctx, AmVal state, AmVal ev, AmVal *out) {
  int err = 0;
  int64_t s = 0;
  am_val_get_i64(state, &s);
  uint32_t tag = am_rt_struct_tag_of(ctx, ev, &err);
  if (err != 0) return err;
  uint32_t kind = tag & 0xFFFFU;
  if (kind == AM_EV_INSETS) {
    g_tr.insets_calls++;
  } else if (kind == AM_EV_SWIPE) {
    int64_t dir = 0;
    am_val_get_i64(am_rt_struct_get(ctx, ev, 3, &err), &dir);
    g_tr.swipe_calls++;
    g_tr.last_swipe_dir = (int)dir;
  } else if (kind == AM_EV_REFRESH) {
    g_tr.refresh_calls++;
  } else if (kind == AM_EV_LONG_PRESS) {
    g_tr.long_press_calls++;
  } else if (kind == AM_EV_DEEP_LINK) {
    AmVal f7 = am_rt_struct_get(ctx, ev, 7, &err);
    const uint8_t *sp = NULL;
    uint32_t slen = 0;
    if (am_val_get_str(ctx, f7, &sp, &slen)) {
      size_t cp = slen < sizeof(g_tr.last_route) - 1U ? slen : sizeof(g_tr.last_route) - 1U;
      memcpy(g_tr.last_route, sp, cp);
      g_tr.last_route[cp] = '\0';
    }
    g_tr.deep_link_calls++;
  }
  *out = am_rt_mk_pair(ctx, am_val_from_i59(s + 1), AM_NIL, &err);
  return err;
}

static int fn_view(AmExecCtx *ctx, AmVal state, AmVal *out) {
  (void)state;
  int err = 0;
  AmVal st = mk_style_auto(ctx, &err);
  AmVal b_sw = am_rt_mk_pair(ctx, am_val_from_i59(AM_EV_SWIPE), am_val_from_i59(11), &err);
  AmVal b_lp = am_rt_mk_pair(ctx, am_val_from_i59(AM_EV_LONG_PRESS), am_val_from_i59(13), &err);
  AmVal b_arr[2] = { b_sw, b_lp };
  AmVal p_role = am_rt_mk_pair(ctx, am_val_from_i59(AM_PROP_A11Y_ROLE),
                               am_rt_mk_str(ctx, (const uint8_t *)"button", 6, &err), &err);
  AmVal p_tr = am_rt_mk_pair(ctx, am_val_from_i59(AM_PROP_A11Y_TRAITS), am_val_from_i59(2), &err);
  AmVal ps[2] = { p_role, p_tr };
  AmVal ba[7] = {
    am_val_from_i59(AM_VIEW_BOX), am_val_from_i59(2),
    am_rt_mk_vec(ctx, ps, 2, &err), am_rt_mk_vec(ctx, b_arr, 2, &err),
    AM_NIL, st, AM_NIL
  };
  AmVal n_box = am_rt_mk_vnode(ctx, ba, 7, &err);

  AmVal b_rf = am_rt_mk_pair(ctx, am_val_from_i59(AM_EV_REFRESH), am_val_from_i59(12), &err);
  AmVal p_rf = am_rt_mk_pair(ctx, am_val_from_i59(AM_PROP_REFRESHING), am_val_from_i59(0), &err);
  AmVal sa[7] = {
    am_val_from_i59(AM_VIEW_SCROLL_VIEW), am_val_from_i59(3),
    am_rt_mk_vec(ctx, &p_rf, 1, &err), am_rt_mk_vec(ctx, &b_rf, 1, &err),
    AM_NIL, st, AM_NIL
  };
  AmVal n_sv = am_rt_mk_vnode(ctx, sa, 7, &err);

  AmVal kids[2] = { n_box, n_sv };
  AmVal ra[7] = {
    am_val_from_i59(AM_VIEW_VSTACK), am_val_from_i59(1),
    AM_NIL, AM_NIL, am_rt_mk_vec(ctx, kids, 2, &err), st, AM_NIL
  };
  *out = am_rt_mk_vnode(ctx, ra, 7, &err);
  return err;
}

static void test_uri_and_route_validators(void) {
  static const char *good_uris[] = {
    "bundle://photo_0", "bundle://avatar_11",
    "https://cdn.example.com/photo.jpg", "https://img.alien.org/a/b/c_1-2.png",
    "https://cdn.example.com/"
  };
  static const char *bad_uris[] = {
    "", "http://cdn.example.com/a.jpg", "bundle://", "bundle://BadUpper",
    "bundle://a/b", "https://localhost/a.png", "https://cdn.example.com/a/../b.png",
    "https://cdn.example.com/a/./b.png", "https://cdn.example.com/a.png?q=1",
    "https://cdn.example.com/a.png#h", "https://cdn.example.com:443/a.png",
    "https://user@cdn.example.com/a.png", "https://cdn.example.com/a%20b.png",
    "https://127.0.0.1/a.png", "https://cdn.example.com/dir/"
  };
  for (size_t i = 0; i < sizeof(good_uris) / sizeof(good_uris[0]); ++i) {
    need(am_ios_valid_image_uri((const uint8_t *)good_uris[i], strlen(good_uris[i])), good_uris[i]);
  }
  for (size_t i = 0; i < sizeof(bad_uris) / sizeof(bad_uris[0]); ++i) {
    need(!am_ios_valid_image_uri((const uint8_t *)bad_uris[i], strlen(bad_uris[i])), "bad image uri rejected");
  }
  need(am_ios_valid_deep_link_route((const uint8_t *)"/", 1), "route /");
  need(am_ios_valid_deep_link_route((const uint8_t *)"/photo/42", 9), "route /photo/42");
  need(am_ios_valid_deep_link_route((const uint8_t *)"/user/xen_0-1", 13), "route /user/xen_0-1");
  need(!am_ios_valid_deep_link_route((const uint8_t *)"", 0), "empty route");
  need(!am_ios_valid_deep_link_route((const uint8_t *)"photo/42", 8), "no leading /");
  need(!am_ios_valid_deep_link_route((const uint8_t *)"/photo/42/", 10), "trailing /");
  need(!am_ios_valid_deep_link_route((const uint8_t *)"/photo/a.b", 10), "dot in route");
  need(!am_ios_valid_deep_link_route((const uint8_t *)"/photo?x=1", 10), "query in route");
}

static void test_ios_wave3_lifecycle(void) {
  AmMockUIKit *mock = (AmMockUIKit *)calloc(1, sizeof(*mock));
  need(mock != NULL, "alloc mock");
  if (!mock) return;
  am_mock_uikit_init(mock);
  AMUIKitOps ops = am_mock_uikit_ops();

  AmIosHost *host = am_ios_host_create_with_config_profile(
      AM_PROFILE_WAVE3_V1, 0U, &ops, mock, &AM_SLAB_COMPACT);
  need(host != NULL, "create iOS Wave 3 host");

  AmAotVTable vt;
  memset(&vt, 0, sizeof(vt));
  vt.abi_version = 1U;
  vt.schema_desc = W3_IOS_SCHEMA;
  vt.schema_desc_len = sizeof(W3_IOS_SCHEMA);
  vt.schema_hash = am_schema_hash(W3_IOS_SCHEMA, sizeof(W3_IOS_SCHEMA));
  vt.fn_init = fn_init;
  vt.fn_update = fn_update;
  vt.fn_view = fn_view;
  need(am_app_register_aot(am_ios_host_app(host), &vt) == AM_OK, "register Wave 3 AOT");

  memset(&g_tr, 0, sizeof(g_tr));
  /* Enqueue 18 deep links before mount -> 16 kept, 2 newest dropped (§A.5.4). */
  for (int i = 0; i < 18; ++i) {
    char r[32];
    int n = snprintf(r, sizeof(r), "/item/%d", i);
    need(am_ios_host_enqueue_deep_link(host, (const uint8_t *)r, (uint16_t)n) == AM_OK, "enqueue dl");
  }
  need(am_ios_host_pending_deep_links(host) == 16U, "16-cap drop-newest FIFO");

  /* Mount with paired VIEWPORT+INSETS -> root rect (160, 944, 5840, 7760) + 1 EvInsets call. */
  need(am_ios_host_send_viewport_insets(host, 6240, 13504, 944, 544, 160, 240, 4800, 32, false, 10) == AM_OK,
       "paired viewport+insets mount");
  need(g_tr.insets_calls == 1, "EvInsets called once on mount");
  const AmMockView *rv = am_mock_uikit_find(mock, am_ios_host_root_id(host));
  need(rv != NULL && rv->x_q4 == 160 && rv->y_q4 == 944 && rv->w_q4 == 5840 && rv->h_q4 == 7760,
       "offered Wave 3 root rect matches (160,944,5840,7760)");

  /* Drain head deep link -> must be /item/0 (oldest preserved). */
  need(am_ios_host_drain_deep_link(host, 20) == AM_OK, "drain dl 0");
  need(g_tr.deep_link_calls == 1 && strcmp(g_tr.last_route, "/item/0") == 0, "dl 0 is /item/0");
  need(am_ios_host_pending_deep_links(host) == 15U, "15 remaining after drain");

  /* Locate child BOX (swipe + long_press) and SCROLL_VIEW (refresh). */
  uint32_t box_id = 0, sv_id = 0;
  for (uint32_t i = 0; i < AM_MOCK_MAX_VIEWS; ++i) {
    if (!mock->views[i].alive) continue;
    if (mock->views[i].kind == AM_VIEW_BOX) box_id = mock->views[i].node_id;
    if (mock->views[i].kind == AM_VIEW_SCROLL_VIEW) sv_id = mock->views[i].node_id;
  }
  need(box_id != 0U && sv_id != 0U, "found box + scroll_view nodes");
  uint32_t ep = am_ios_host_view_epoch(host);

  need(am_ios_host_send_swipe(host, box_id, 11, ep, -1024, 1, 0, 120, 30) == AM_OK, "send_swipe left");
  need(g_tr.swipe_calls == 1 && g_tr.last_swipe_dir == 1, "swipe left received");
  need(am_ios_host_send_long_press(host, box_id, 13, ep, 31) == AM_OK, "send_long_press");
  need(g_tr.long_press_calls == 1, "long_press received");
  need(am_ios_host_send_refresh(host, sv_id, 12, ep, 1024, 32) == AM_OK, "send_refresh on SCROLL_VIEW");
  need(g_tr.refresh_calls == 1, "refresh received");
  /* Refresh on non-scroll BOX must fail with STALE_EVENT. */
  need(am_ios_host_send_refresh(host, box_id, 12, ep, 1024, 33) == AM_IOS_ERR_STALE_EVENT,
       "refresh rejected on BOX");

  /* Keyboard dismiss bumps measure_env_gen automatically & restores full height. */
  need(am_ios_host_send_viewport_insets(host, 6240, 13504, 944, 544, 160, 240, 0, 32, false, 40) == AM_OK,
       "keyboard dismiss insets update");
  rv = am_mock_uikit_find(mock, am_ios_host_root_id(host));
  need(rv != NULL && rv->h_q4 == 13504 - 944 - 544, "height restored after keyboard dismiss");

  am_ios_host_destroy(host);
  free(mock);
}

/* ------------------------------------------------------------------------- *
 * [w6] bulk_update_in_progress lifecycle regression suite.
 *
 * Guarded by #ifndef ALIEN_TOUCH_RELEASE because am_ios_host_hot_reload*
 * is intentionally stripped from release builds (the release gate
 * `audit-no-reload` depends on these symbols being absent). Release
 * builds therefore simply skip the suite instead of breaking the link.
 *
 * Historical bug: am_ios_host_hot_reload* set bulk_update_in_progress true
 * before finish_turn() and false after, but finish_turn() may invoke
 * destroy_now() when a measure_text/UIKit callback set deferred_destroy =
 * true. Writing to h->bulk_update_in_progress = false after destroy_now()
 * is a use-after-free (Valgrind: `Invalid write of size 1`).
 *
 * Fix: finish_turn() takes a `bulk` flag and manages
 * bulk_update_in_progress inside its own apply_in_progress window,
 * clearing it BEFORE the deferred_destroy check.
 * ------------------------------------------------------------------------- */

#ifndef ALIEN_TOUCH_RELEASE

/* Wrap AMUIKitOps.set_frame so we can observe am_ios_host_is_bulk_update()
 * at the instant a native callback runs from inside finish_turn(). */
static AmIosHost *g_observed_host = NULL;
static int g_bulk_observed_in_callback = 0;
static int g_frame_calls_in_observer = 0;
static int (*g_delegate_frame)(void *, uint32_t, int32_t, int32_t, int32_t, int32_t);

static int observe_bulk_frame(void *ctx, uint32_t id, int32_t x, int32_t y,
                              int32_t w, int32_t h) {
  if (g_observed_host && am_ios_host_is_bulk_update(g_observed_host))
    g_bulk_observed_in_callback = 1;
  g_frame_calls_in_observer++;
  return g_delegate_frame(ctx, id, x, y, w, h);
}

/* Load a fixture AMBC into a freshly allocated host-owned buffer. The
 * caller owns the returned buffer. Returns NULL + sets *out_len=0 on I/O
 * error so the caller can [SKIP]. Capped at 1 MiB which comfortably fits
 * every AMBC fixture the suite emits. */
static uint8_t *slurp_ambc(const char *path, size_t *out_len) {
  *out_len = 0;
  FILE *f = fopen(path, "rb");
  if (!f) return NULL;
  if (fseek(f, 0, SEEK_END) != 0) { fclose(f); return NULL; }
  long n = ftell(f);
  if (n < 0 || n > (long)(1U << 20)) { fclose(f); return NULL; }
  rewind(f);
  uint8_t *buf = (uint8_t *)malloc((size_t)n);
  if (!buf) { fclose(f); return NULL; }
  size_t got = fread(buf, 1, (size_t)n, f);
  fclose(f);
  if (got != (size_t)n) { free(buf); return NULL; }
  *out_len = (size_t)n;
  return buf;
}

/* Confirms the initial flag state + that error-path hot_reloads
 * consistently reset bulk_update_in_progress to false. These exercise the
 * finish_turn(bulk=true) path on paths that return rc<0 before reaching
 * measure/patch, i.e. the simplest invariant: no value of `rc` may leave
 * the flag stuck true. */
static void test_bulk_flag_error_paths(void) {
  AmMockUIKit *mock = (AmMockUIKit *)calloc(1, sizeof(*mock));
  need(mock != NULL, "alloc mock (error paths)");
  if (!mock) return;
  am_mock_uikit_init(mock);
  AMUIKitOps ops = am_mock_uikit_ops();
  AmIosHost *host = am_ios_host_create(0U, &ops, mock);
  need(host != NULL, "create host (error paths)");

  /* Freshly created host must report is_bulk_update == false. */
  need(am_ios_host_is_bulk_update(host) == false, "fresh host not bulk");

  /* Common hot_reload rejection shapes before any callback window opens.
   * All of them must leave the bulk flag false on return. */
  need(am_ios_host_hot_reload(host, NULL, 0, NULL, 0) == AM_ERR_INVALID,
       "hot_reload(NULL, 0) rejected");
  need(am_ios_host_is_bulk_update(host) == false,
       "bulk clear after NULL hot_reload");
  need(am_ios_host_hot_reload_diff(host, NULL, 0, NULL, 0) == AM_ERR_INVALID,
       "hot_reload_diff(NULL, 0) rejected");
  need(am_ios_host_is_bulk_update(host) == false,
       "bulk clear after NULL hot_reload_diff");

  /* A short / malformed buffer passes the wrapper's null-pointer guard
   * then the core rejects it. Either way, no callback runs, and bulk
   * stays false. */
  uint8_t trash[8] = { 0xFF, 0xFF, 0xFF, 0xFF, 0, 0, 0, 0 };
  (void)am_ios_host_hot_reload(host, trash, sizeof(trash), NULL, 0);
  need(am_ios_host_is_bulk_update(host) == false,
       "bulk clear after malformed hot_reload");
  (void)am_ios_host_hot_reload_diff(host, trash, sizeof(trash), NULL, 0);
  need(am_ios_host_is_bulk_update(host) == false,
       "bulk clear after malformed hot_reload_diff");

  am_ios_host_destroy(host);
  free(mock);
}

/* Live fixture test. Loads a valid AMBC, mounts it, then performs a
 * second hot_reload with the same bytes:
 *   (1) during the hot_reload set_frame callback, is_bulk_update MUST be
 *       true so the Objective-C host can suppress mid-reload animations;
 *   (2) after the call returns, is_bulk_update MUST be false regardless
 *       of the return code;
 *   (3) a step-raw path (e.g. a synthetic tap) never reports bulk;
 *   (4) UAF guard: with destroy_host_on_next_set_frame=true on the mock,
 *       the set_frame callback destroys the host, finish_turn clears bulk
 *       before destroy_now, and Valgrind sees zero use-after-free writes.
 *
 * The entire call tree is also what runs under the Wave 3 iOS UBSan+
 * Valgrind gate, so (4) actively fails that gate if the UAF regresses. */
static void test_bulk_flag_hot_reload(const char *fixture_path) {
  size_t fx_len = 0;
  uint8_t *fx = slurp_ambc(fixture_path, &fx_len);
  if (!fx || fx_len < 48U) {
    free(fx);
    fprintf(stderr, "[SKIP] test_ios_wave3 bulk_update suite: cannot read %s\n",
            fixture_path);
    return;
  }

  /* Observation: is_bulk_update is true during a hot_reload set_frame
   * callback and clears before the call returns. */
  {
    AmMockUIKit *mock = (AmMockUIKit *)calloc(1, sizeof(*mock));
    need(mock != NULL, "alloc mock (hot_reload observe)");
    if (!mock) { free(fx); return; }
    am_mock_uikit_init(mock);
    AMUIKitOps ops = am_mock_uikit_ops();
    g_delegate_frame = ops.set_frame;
    ops.set_frame = observe_bulk_frame;
    AmIosHost *host = am_ios_host_create(0U, &ops, mock);
    need(host != NULL, "create host (hot_reload observe)");
    g_observed_host = host;
    g_bulk_observed_in_callback = 0;
    g_frame_calls_in_observer = 0;

    need(am_ios_host_load_bytecode(host, fx, fx_len) == AM_OK,
         "load counter.ambc fixture");
    /* Mount via viewport: step_raw path, so bulk stays false. */
    need(am_ios_host_send_viewport(host, 6240, 13440, 0, 0, 48) == AM_OK,
         "mount viewport");
    need(g_bulk_observed_in_callback == 0,
         "bulk flag stays false during step_raw mount");
    need(g_frame_calls_in_observer > 0,
         "step_raw mount actually invoked set_frame");
    need(am_ios_host_is_bulk_update(host) == false,
         "bulk clear after step_raw mount");

    /* Reset observer, then hot_reload with the SAME bytecode. This forces
     * at least one measure/apply round whose callbacks run under
     * bulk_update_in_progress = true. */
    g_bulk_observed_in_callback = 0;
    g_frame_calls_in_observer = 0;
    int reload_rc = am_ios_host_hot_reload(host, fx, fx_len, NULL, 0);
    need(reload_rc == AM_OK, "hot_reload same-schema OK");
    need(g_frame_calls_in_observer > 0,
         "hot_reload actually invoked set_frame callbacks");
    need(g_bulk_observed_in_callback == 1,
         "bulk_update_in_progress true inside hot_reload callback");
    need(am_ios_host_is_bulk_update(host) == false,
         "bulk_update_in_progress clears after hot_reload(OK)");

    /* A trash hot_reload bytecode hits finish_turn with rc<0; flag resets. */
    uint8_t trash[48];
    memset(trash, 0, sizeof(trash));
    (void)am_ios_host_hot_reload_diff(host, trash, sizeof(trash), NULL, 0);
    need(am_ios_host_is_bulk_update(host) == false,
         "bulk_update_in_progress clears after hot_reload(ERR)");

    g_observed_host = NULL;
    am_ios_host_destroy(host);
    free(mock);
  }

  /* UAF guard: a hot_reload whose set_frame callback triggers
   * am_ios_host_destroy must unwind without writing to the freed host.
   * Observable behavior: the call returns an error, the host is actually
   * freed (so we cannot touch `host` afterwards), and Valgrind reports
   * zero invalid writes. */
  {
    AmMockUIKit *mock = (AmMockUIKit *)calloc(1, sizeof(*mock));
    need(mock != NULL, "alloc mock (hot_reload UAF)");
    if (!mock) { free(fx); return; }
    am_mock_uikit_init(mock);
    AMUIKitOps ops = am_mock_uikit_ops();
    AmIosHost *host = am_ios_host_create(0U, &ops, mock);
    need(host != NULL, "create host (hot_reload UAF)");
    need(am_ios_host_load_bytecode(host, fx, fx_len) == AM_OK,
         "load fixture (UAF)");
    need(am_ios_host_send_viewport(host, 6240, 13440, 0, 0, 48) == AM_OK,
         "mount viewport (UAF)");
    /* Arm the callback-triggered destroy: the first set_frame during the
     * next hot_reload will invoke am_ios_host_destroy(host), setting
     * deferred_destroy=true because apply_in_progress is held through the
     * callback window. */
    mock->host_for_reentrant_destroy = host;
    mock->destroy_host_on_next_set_frame = true;
    int rc = am_ios_host_hot_reload(host, fx, fx_len, NULL, 0);
    /* The deferred destroy aborts the staged turn: finish_turn returns
     * the host-apply error and then runs destroy_now. Any nonzero rc is
     * acceptable; the critical invariant is that we got here without
     * touching freed memory. */
    need(rc != AM_OK, "deferred_destroy returns an error from hot_reload");
    /* host is destroyed now; do NOT dereference it. */
    free(mock);
  }

  free(fx);
  printf("[PASS] w6 bulk_update_in_progress reset + deferred-destroy UAF guard\n");
}

#endif /* !ALIEN_TOUCH_RELEASE */

int main(int argc, char **argv) {
  test_uri_and_route_validators();
  test_ios_wave3_lifecycle();
#ifndef ALIEN_TOUCH_RELEASE
  test_bulk_flag_error_paths();
  if (argc >= 2 && argv[1] && argv[1][0] != '\0') {
    test_bulk_flag_hot_reload(argv[1]);
  } else {
    fprintf(stderr, "[SKIP] w6 bulk_update_in_progress fixture suite: pass counter.ambc as argv[1]\n");
  }
#else
  (void)argc;
  (void)argv;
  fprintf(stderr, "[SKIP] w6 bulk_update_in_progress suite: hot_reload stripped under ALIEN_TOUCH_RELEASE\n");
#endif
  if (g_fails != 0) {
    fprintf(stderr, "[FAIL] test_ios_wave3: %d failure(s)\n", g_fails);
    return 1;
  }
  printf("[PASS] Wave 3 iOS reconciler + host parity suite (URI/route/insets/swipe/refresh/long_press/deep_link FIFO)\n");
  return 0;
}
