/*
 * tests/touch/test_ios_wave3.c -- Wave 3 iOS reconciler & host parity suite:
 * URI/route validators, paired viewport+insets mount, swipe/refresh/long_press,
 * deep-link 16-cap FIFO, and w6 bulk_update_in_progress / deferred-destroy UAF guard.
 */
#include "AMUIKitMockRuntime.h"
#include "am_ios_reconciler.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int g_fails = 0;
static void need(int ok, const char *msg) { if (!ok) { fprintf(stderr, "[FAIL] %s\n", msg); g_fails++; } }

static const uint8_t W3_IOS_SCHEMA[3] = { 0, 0, 2 };
static struct { int ins, sw, sw_dir, rf, lp, dl; char route[64]; } g_tr;

static int fn_init(AmExecCtx *c, AmVal *o) { (void)c; *o = am_val_from_i59(0); return AM_OK; }
static int fn_update(AmExecCtx *ctx, AmVal st, AmVal ev, AmVal *out) {
    int err = 0; int64_t s = 0, dir = 0; am_val_get_i64(st, &s);
    uint32_t k = am_rt_struct_tag_of(ctx, ev, &err) & 0xFFFFU; if (err) return err;
    if (k == AM_EV_INSETS) g_tr.ins++;
    else if (k == AM_EV_SWIPE) { am_val_get_i64(am_rt_struct_get(ctx, ev, 3, &err), &dir); g_tr.sw++; g_tr.sw_dir = (int)dir; }
    else if (k == AM_EV_REFRESH) g_tr.rf++;
    else if (k == AM_EV_LONG_PRESS) g_tr.lp++;
    else if (k == AM_EV_DEEP_LINK) {
        const uint8_t *sp = NULL; uint32_t sl = 0;
        if (am_val_get_str(ctx, am_rt_struct_get(ctx, ev, 7, &err), &sp, &sl)) {
            size_t cp = sl < 63U ? sl : 63U; memcpy(g_tr.route, sp, cp); g_tr.route[cp] = '\0';
        }
        g_tr.dl++;
    }
    *out = am_rt_mk_pair(ctx, am_val_from_i59(s + 1), AM_NIL, &err); return err;
}

static int fn_view(AmExecCtx *ctx, AmVal state, AmVal *out) {
    (void)state; int err = 0; AmVal sv[17];
    for (int i = 0; i < 17; ++i) sv[i] = am_val_from_i59(0);
    sv[0] = sv[1] = sv[13] = am_val_from_i59(-1); sv[3] = sv[5] = am_val_from_i59(AM_Q4_COORD_MAX);
    sv[12] = am_val_from_i59(1); sv[14] = am_val_from_i59(3); sv[16] = am_val_from_i59(255);
    AmVal st = am_rt_mk_vec(ctx, sv, 17, &err);
    AmVal ba_b[2] = { am_rt_mk_pair(ctx, am_val_from_i59(AM_EV_SWIPE), am_val_from_i59(11), &err),
                      am_rt_mk_pair(ctx, am_val_from_i59(AM_EV_LONG_PRESS), am_val_from_i59(13), &err) };
    AmVal ba_p[2] = { am_rt_mk_pair(ctx, am_val_from_i59(AM_PROP_A11Y_ROLE), am_rt_mk_str(ctx, (const uint8_t *)"button", 6, &err), &err),
                      am_rt_mk_pair(ctx, am_val_from_i59(AM_PROP_A11Y_TRAITS), am_val_from_i59(2), &err) };
    AmVal ba[7] = { am_val_from_i59(AM_VIEW_BOX), am_val_from_i59(2), am_rt_mk_vec(ctx, ba_p, 2, &err), am_rt_mk_vec(ctx, ba_b, 2, &err), AM_NIL, st, AM_NIL };
    AmVal br = am_rt_mk_pair(ctx, am_val_from_i59(AM_EV_REFRESH), am_val_from_i59(12), &err);
    AmVal pr = am_rt_mk_pair(ctx, am_val_from_i59(AM_PROP_REFRESHING), am_val_from_i59(0), &err);
    AmVal sa[7] = { am_val_from_i59(AM_VIEW_SCROLL_VIEW), am_val_from_i59(3), am_rt_mk_vec(ctx, &pr, 1, &err), am_rt_mk_vec(ctx, &br, 1, &err), AM_NIL, st, AM_NIL };
    AmVal kids[2] = { am_rt_mk_vnode(ctx, ba, 7, &err), am_rt_mk_vnode(ctx, sa, 7, &err) };
    AmVal ra[7] = { am_val_from_i59(AM_VIEW_VSTACK), am_val_from_i59(1), AM_NIL, AM_NIL, am_rt_mk_vec(ctx, kids, 2, &err), st, AM_NIL };
    *out = am_rt_mk_vnode(ctx, ra, 7, &err); return err;
}

static void test_uri_and_lifecycle(void) {
    static const char *uris[20] = {
        "bundle://photo_0", "bundle://avatar_11", "https://cdn.example.com/photo.jpg",
        "https://img.alien.org/a/b/c_1-2.png", "https://cdn.example.com/",
        "", "http://cdn.example.com/a.jpg", "bundle://", "bundle://BadUpper", "bundle://a/b",
        "https://localhost/a.png", "https://cdn.example.com/a/../b.png", "https://cdn.example.com/a/./b.png",
        "https://cdn.example.com/a.png?q=1", "https://cdn.example.com/a.png#h", "https://cdn.example.com:443/a.png",
        "https://user@cdn.example.com/a.png", "https://cdn.example.com/a%20b.png", "https://127.0.0.1/a.png", "https://cdn.example.com/dir/"
    };
    for (int i = 0; i < 20; ++i) need(am_ios_valid_image_uri((const uint8_t *)uris[i], strlen(uris[i])) == (i < 5), uris[i]);
    static const char *routes[8] = { "/", "/photo/42", "/user/xen_0-1", "", "photo/42", "/photo/42/", "/photo/a.b", "/photo?x=1" };
    for (int i = 0; i < 8; ++i) need(am_ios_valid_deep_link_route((const uint8_t *)routes[i], strlen(routes[i])) == (i < 3), routes[i]);

    AmMockUIKit *mock = (AmMockUIKit *)calloc(1, sizeof(*mock)); need(mock != NULL, "mock"); if (!mock) return;
    am_mock_uikit_init(mock); AMUIKitOps ops = am_mock_uikit_ops();
    AmIosHost *h = am_ios_host_create_with_config_profile(AM_PROFILE_WAVE3_V1, 0U, &ops, mock, &AM_SLAB_COMPACT);
    need(h != NULL, "w3 host");
    AmAotVTable vt; memset(&vt, 0, sizeof(vt)); vt.abi_version = 1U; vt.schema_desc = W3_IOS_SCHEMA;
    vt.schema_desc_len = 3U; vt.schema_hash = am_schema_hash(W3_IOS_SCHEMA, 3U);
    vt.fn_init = fn_init; vt.fn_update = fn_update; vt.fn_view = fn_view;
    need(am_app_register_aot(am_ios_host_app(h), &vt) == AM_OK, "reg aot");
    memset(&g_tr, 0, sizeof(g_tr));
    for (int i = 0; i < 18; ++i) {
        char r[32]; int n = snprintf(r, sizeof(r), "/item/%d", i);
        need(am_ios_host_enqueue_deep_link(h, (const uint8_t *)r, (uint16_t)n) == AM_OK, "enq dl");
    }
    need(am_ios_host_pending_deep_links(h) == 16U
         && am_ios_host_send_viewport_insets(h, 6240, 13504, 944, 544, 160, 240, 4800, 32, false, 10) == AM_OK
         && g_tr.ins == 1, "mount+insets");
    const AmMockView *rv = am_mock_uikit_find(mock, am_ios_host_root_id(h));
    need(rv && rv->x_q4 == 160 && rv->y_q4 == 944 && rv->w_q4 == 5840 && rv->h_q4 == 7760, "offered root");
    need(am_ios_host_drain_deep_link(h, 20) == AM_OK && g_tr.dl == 1 && strcmp(g_tr.route, "/item/0") == 0
         && am_ios_host_pending_deep_links(h) == 15U, "drain dl 0");

    uint32_t bid = 0, sid = 0;
    for (uint32_t i = 0; i < AM_MOCK_MAX_VIEWS; ++i) if (mock->views[i].alive) {
        if (mock->views[i].kind == AM_VIEW_BOX) bid = mock->views[i].node_id;
        if (mock->views[i].kind == AM_VIEW_SCROLL_VIEW) sid = mock->views[i].node_id;
    }
    uint32_t ep = am_ios_host_view_epoch(h);
    need(bid && sid && am_ios_host_send_swipe(h, bid, 11, ep, -1024, 1, 0, 120, 30) == AM_OK && g_tr.sw == 1 && g_tr.sw_dir == 1
         && am_ios_host_send_long_press(h, bid, 13, ep, 31) == AM_OK && g_tr.lp == 1
         && am_ios_host_send_refresh(h, sid, 12, ep, 1024, 32) == AM_OK && g_tr.rf == 1
         && am_ios_host_send_refresh(h, bid, 12, ep, 1024, 33) == AM_IOS_ERR_STALE_EVENT, "gestures");
    need(am_ios_host_send_viewport_insets(h, 6240, 13504, 944, 544, 160, 240, 0, 32, false, 40) == AM_OK, "kb dismiss");
    rv = am_mock_uikit_find(mock, am_ios_host_root_id(h));
    need(rv && rv->h_q4 == 13504 - 944 - 544, "height restored");
    am_ios_host_destroy(h); free(mock);
}

#ifndef ALIEN_TOUCH_RELEASE
static AmIosHost *g_obs_h = NULL;
static int g_bulk_seen = 0, g_sf_calls = 0;
static int (*g_del_sf)(void *, uint32_t, int32_t, int32_t, int32_t, int32_t);
static int obs_sf(void *ctx, uint32_t id, int32_t x, int32_t y, int32_t w, int32_t h) {
    if (g_obs_h && am_ios_host_is_bulk_update(g_obs_h)) g_bulk_seen = 1;
    g_sf_calls++; return g_del_sf(ctx, id, x, y, w, h);
}

static void test_bulk_update_suite(const char *fixture_path) {
    AmMockUIKit *mock = (AmMockUIKit *)calloc(1, sizeof(*mock)); need(mock != NULL, "err mock"); if (!mock) return;
    am_mock_uikit_init(mock); AMUIKitOps ops = am_mock_uikit_ops();
    AmIosHost *h = am_ios_host_create(0U, &ops, mock);
    uint8_t trash[48] = { 0xFF, 0xFF, 0xFF, 0xFF };
    need(h && !am_ios_host_is_bulk_update(h)
         && am_ios_host_hot_reload(h, NULL, 0, NULL, 0) == AM_ERR_INVALID && !am_ios_host_is_bulk_update(h)
         && am_ios_host_hot_reload_diff(h, NULL, 0, NULL, 0) == AM_ERR_INVALID && !am_ios_host_is_bulk_update(h), "err bulk");
    (void)am_ios_host_hot_reload(h, trash, 8, NULL, 0); need(!am_ios_host_is_bulk_update(h), "trash hr");
    (void)am_ios_host_hot_reload_diff(h, trash, 8, NULL, 0); need(!am_ios_host_is_bulk_update(h), "trash hrd");
    am_ios_host_destroy(h);

    if (!fixture_path || !fixture_path[0]) {
        free(mock); fprintf(stderr, "[SKIP] w6 bulk_update_in_progress fixture suite: pass counter.ambc as argv[1]\n"); return;
    }
    FILE *f = fopen(fixture_path, "rb");
    long n = (f && fseek(f, 0, SEEK_END) == 0) ? ftell(f) : -1;
    uint8_t *fx = (n >= 48 && n <= (1L << 20)) ? (uint8_t *)malloc((size_t)n) : NULL;
    if (fx) { rewind(f); if (fread(fx, 1, (size_t)n, f) != (size_t)n) { free(fx); fx = NULL; } }
    if (f) fclose(f);
    if (!fx) { free(mock); fprintf(stderr, "[SKIP] test_ios_wave3 bulk_update suite: cannot read %s\n", fixture_path); return; }

    am_mock_uikit_init(mock); ops = am_mock_uikit_ops(); g_del_sf = ops.set_frame; ops.set_frame = obs_sf;
    h = am_ios_host_create(0U, &ops, mock); g_obs_h = h; g_bulk_seen = g_sf_calls = 0;
    need(h && am_ios_host_load_bytecode(h, fx, (size_t)n) == AM_OK && am_ios_host_send_viewport(h, 6240, 13440, 0, 0, 48) == AM_OK
         && g_bulk_seen == 0 && g_sf_calls > 0 && !am_ios_host_is_bulk_update(h), "step_raw not bulk");
    g_bulk_seen = g_sf_calls = 0;
    need(am_ios_host_hot_reload(h, fx, (size_t)n, NULL, 0) == AM_OK && g_sf_calls > 0 && g_bulk_seen == 1
         && !am_ios_host_is_bulk_update(h), "hot_reload bulk");
    (void)am_ios_host_hot_reload_diff(h, trash, sizeof(trash), NULL, 0);
    need(!am_ios_host_is_bulk_update(h), "err reset");
    g_obs_h = NULL; am_ios_host_destroy(h);

    am_mock_uikit_init(mock); ops = am_mock_uikit_ops();
    h = am_ios_host_create(0U, &ops, mock);
    need(h && am_ios_host_load_bytecode(h, fx, (size_t)n) == AM_OK && am_ios_host_send_viewport(h, 6240, 13440, 0, 0, 48) == AM_OK, "uaf boot");
    mock->host_for_reentrant_destroy = h; mock->destroy_host_on_next_set_frame = true;
    need(am_ios_host_hot_reload(h, fx, (size_t)n, NULL, 0) != AM_OK, "deferred destroy UAF guard");
    free(mock); free(fx);
    puts("[PASS] w6 bulk_update_in_progress reset + deferred-destroy UAF guard");
}
#endif

int main(int argc, char **argv) {
    test_uri_and_lifecycle();
#ifndef ALIEN_TOUCH_RELEASE
    test_bulk_update_suite(argc >= 2 ? argv[1] : NULL);
#else
    (void)argc; (void)argv;
    fprintf(stderr, "[SKIP] w6 bulk_update_in_progress suite: hot_reload stripped under ALIEN_TOUCH_RELEASE\n");
#endif
    if (g_fails != 0) { fprintf(stderr, "[FAIL] test_ios_wave3: %d failure(s)\n", g_fails); return 1; }
    puts("[PASS] Wave 3 iOS reconciler + host parity suite (URI/route/insets/swipe/refresh/long_press/deep_link FIFO)");
    return 0;
}
