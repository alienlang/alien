/*
 * tests/mobile/test_ios_wave3.c -- Wave 3 iOS reconciler & host parity suite:
 *   - am_ios_valid_image_uri (§A.5.1 bundle:// + https:// DNS/path grammar)
 *   - am_ios_valid_deep_link_route (§A.5.4 canonical dot-free route grammar)
 *   - am_ios_host_send_viewport_insets paired mount + offered root rect + env_gen bump
 *   - am_ios_host_send_long_press, am_ios_host_send_swipe (4 dirs), am_ios_host_send_refresh
 *   - am_ios_host_enqueue_deep_link (16-cap drop-newest FIFO) + am_ios_host_drain_deep_link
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

int main(void) {
  test_uri_and_route_validators();
  test_ios_wave3_lifecycle();
  if (g_fails != 0) {
    fprintf(stderr, "[FAIL] test_ios_wave3: %d failure(s)\n", g_fails);
    return 1;
  }
  printf("[PASS] Wave 3 iOS reconciler + host parity suite (URI/route/insets/swipe/refresh/long_press/deep_link FIFO)\n");
  return 0;
}
