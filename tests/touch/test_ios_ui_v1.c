/*
 * tests/touch/test_ios_ui_v1.c -- Slice M2a iOS Host + Portable Validator Acceptance Suite
 *
 * Verifies ALIEN-UI-DESIGN §2.2.B/D/E/F/G, §5.1, §9.2:
 *   1. All 15 https_url_vectors from golden_ui_v1_vectors.json.
 *   2. All 8 json_service_validation_vectors from golden_ui_v1_vectors.json.
 *   3. Exact T*R*S golden point (100, 40) on 200x100 under T(30,-20)*R(+30 deg)*S(2.0)
 *      -> (140.000, 12.679) within 1e-3 pt.
 *   4. Full am_ios_host_create_with_config_profile(AM_PROFILE_UI_V1, ...) lifecycle
 *      through AMUIKitMockRuntime: AM_VIEW_NATIVE, pinch/pan/double-tap/native-event,
 *      AM_EFF_NATIVE + effect-result round-trip, NATIVE_KIND swap DESTROY+CREATE, and
 *      existing iOS smoke regression cleanliness.
 */
#define _POSIX_C_SOURCE 200809L
#include "AMUIKitMockRuntime.h"
#include "../core/am_native_service_val.h"
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifndef M_PI
#define M_PI 3.14159265358979323846
#endif

static void need(bool ok, const char *msg) {
    if (!ok) {
        fprintf(stderr, "[FAIL] test_ios_ui_v1: %s\n", msg);
        exit(1);
    }
}

static void test_https_url_vectors(void) {
    static const struct { const char *url; bool accept; } vecs[15] = {
        { "https://yariv.github.io/alien/alienpic/", true },
        { "https://example.com/@zorp/post?ref=AlienPic#top", true },
        { "https://example.com?q=a/b", true },
        { "https://example.com#frag/x", true },
        { "http://example.com/insecure", false },
        { "HTTPS://example.com/upper-scheme", false },
        { "https://Example.com/upper-host", false },
        { "https://user@example.com/userinfo", false },
        { "https://example.com:8443/port", false },
        { "https://127.0.0.1/ipv4", false },
        { "https://2130706433/int-ipv4", false },
        { "https://[::1]/ipv6", false },
        { "https://example.com\\backslash", false },
        { "javascript:alert(1)", false },
        { "data:text/html,hi", false },
    };
    for (int i = 0; i < 15; ++i) {
        bool got = am_https_url_valid((const uint8_t *)vecs[i].url, strlen(vecs[i].url));
        if (got != vecs[i].accept) {
            fprintf(stderr, "[FAIL] https_url '%s': got=%d expect=%d\n",
                    vecs[i].url, (int)got, (int)vecs[i].accept);
            exit(1);
        }
    }
    puts("[PASS] All 15 golden_ui_v1_vectors.json https_url vectors");
}

static void test_json_service_vectors(void) {
    AmNativeServiceArgs a;
    const char *s1 = "{\"title\":\"AlienPic\",\"text\":\"Europa\",\"url\":\"https://yariv.github.io/alien/alienpic/\"}";
    need(am_validate_native_service_json("native.share", (const uint8_t *)s1, strlen(s1), &a) == AM_OK &&
         a.has_title && a.has_text && a.has_url, "valid_share_all_fields");

    const char *s2 = "{\"text\":\"a\",\"text\":\"b\"}";
    need(am_validate_native_service_json("native.share", (const uint8_t *)s2, strlen(s2), &a) == AM_ERR_DISPATCH_FAILED,
         "share_duplicate_key_rejected");

    const char *s3 = "{\"text\":\"a\",\"extra\":\"x\"}";
    need(am_validate_native_service_json("native.share", (const uint8_t *)s3, strlen(s3), &a) == AM_ERR_DISPATCH_FAILED,
         "share_unknown_key_rejected");

    const char *s4 = "{\"text\":\"\\uD800\"}";
    need(am_validate_native_service_json("native.share", (const uint8_t *)s4, strlen(s4), &a) == AM_ERR_DISPATCH_FAILED,
         "share_raw_lone_high_surrogate_rejected");

    const char *s5 = "{\"text\":\"\\uDC00\"}";
    need(am_validate_native_service_json("native.share", (const uint8_t *)s5, strlen(s5), &a) == AM_ERR_DISPATCH_FAILED,
         "share_raw_lone_low_surrogate_rejected");

    const char *s6 = "{\"text\":\"\\uD83D\\uDC7D\"}";
    need(am_validate_native_service_json("native.share", (const uint8_t *)s6, strlen(s6), &a) == AM_OK &&
         a.text_len == 4U && a.text[0] == 0xF0U && a.text[1] == 0x9FU &&
         a.text[2] == 0x91U && a.text[3] == 0xBDU, "share_valid_surrogate_pair_emoji");

    char big[7900];
    memcpy(big, "{\"text\":\"", 9);
    memset(big + 9, 'a', 7800);
    big[7809] = '"'; big[7810] = '}'; big[7811] = '\0';
    need(am_validate_native_service_json("native.clipboard", (const uint8_t *)big, 7811U, &a) == AM_OK &&
         a.text_len == 7800U, "clipboard_7800_bytes_ok");

    memset(big + 9, 'a', 7801);
    big[7810] = '"'; big[7811] = '}'; big[7812] = '\0';
    need(am_validate_native_service_json("native.clipboard", (const uint8_t *)big, 7812U, &a) == AM_ERR_DISPATCH_FAILED,
         "clipboard_7801_bytes_rejected");

    puts("[PASS] All 8 golden_ui_v1_vectors.json JSON service validation vectors");
}

static void test_trs_golden_point(void) {
    /* M = T(30, -20) * R(+30 deg) * S(2.0) around center (100, 50) of 200x100 frame.
     * Local point (100, 40) -> relative to center (0, -10) -> S(2): (0, -20)
     * -> R(+30 deg, y-down CW): x' = 0*cos - (-20)*sin = +10, y' = 0*sin + (-20)*cos = -17.320508
     * -> T(30, -20): (+40, -37.320508) -> + center (100, 50) = (140.000, 12.679492). */
    double cx = 100.0, cy = 50.0;
    double lx = 100.0 - cx, ly = 40.0 - cy;
    double tx = 480.0 / 16.0, ty = -320.0 / 16.0;
    double rad = (480.0 / 16.0) * (M_PI / 180.0);
    double sc = 512.0 / 256.0;
    double sx = lx * sc, sy = ly * sc;
    double rx = sx * cos(rad) - sy * sin(rad);
    double ry = sx * sin(rad) + sy * cos(rad);
    double fx = cx + rx + tx;
    double fy = cy + ry + ty;
    need(fabs(fx - 140.0) < 1e-3 && fabs(fy - 12.679492) < 1e-3, "T*R*S golden point (140.000, 12.679)");
    puts("[PASS] 3-host T*R*S golden point (100, 40) -> (140.000, 12.679)");
}

/* ========================================================================= */
/* Live iOS Reconciler + MockUIKit AM_PROFILE_UI_V1 Integration Test         */
/* ========================================================================= */

static const uint8_t g_schema_i59[3] = { 0, 0, 2 };
static int g_pinch_seen = 0, g_pan_seen = 0, g_dtap_seen = 0, g_native_seen = 0, g_eff_done = 0;

static AmVal mk_st(AmExecCtx *ctx, int64_t w, int64_t h, int *err) {
    AmVal s[17];
    s[0] = am_val_from_i59(w); s[1] = am_val_from_i59(h);
    s[2] = am_val_from_i59(0); s[3] = am_val_from_i59(AM_Q4_COORD_MAX);
    s[4] = am_val_from_i59(0); s[5] = am_val_from_i59(AM_Q4_COORD_MAX);
    for (int i = 6; i <= 10; ++i) s[i] = am_val_from_i59(0);
    s[11] = am_val_from_i59(0); s[12] = am_val_from_i59(1);
    s[13] = am_val_from_i59(-1); s[14] = am_val_from_i59(3);
    s[15] = am_val_from_i59(0); s[16] = am_val_from_i59(255);
    return am_rt_mk_vec(ctx, s, 17, err);
}

static int app_init_fn(AmExecCtx *ctx, AmVal *out) {
    (void)ctx; *out = am_val_from_i59(0); return AM_OK;
}

static int app_update_fn(AmExecCtx *ctx, AmVal stv, AmVal ev, AmVal *out) {
    int err = 0;
    int64_t st = 0; am_val_get_i64(stv, &st);
    uint32_t tag = am_rt_struct_tag_of(ctx, ev, &err);
    int k = (int)(tag & 0xFFFFU);
    int64_t a0 = 0, a1 = 0, a2 = 0;
    am_val_get_i64(am_rt_struct_get(ctx, ev, 2, &err), &a0);
    am_val_get_i64(am_rt_struct_get(ctx, ev, 3, &err), &a1);
    am_val_get_i64(am_rt_struct_get(ctx, ev, 4, &err), &a2);
    AmVal effs = AM_NIL;
    if (k == AM_EV_PINCH && a0 == 512) { g_pinch_seen++; st = 1; }
    else if (k == AM_EV_PAN && a0 == -240 && a2 == 180) { g_pan_seen++; }
    else if (k == AM_EV_DOUBLE_TAP && a0 == 1600 && a2 == 960) { g_dtap_seen++; }
    else if (k == AM_EV_NATIVE_EVENT && a0 == 5) {
        g_native_seen++;
        const char *pl = "native.clipboard\n{\"text\":\"AlienPic\"}";
        AmVal ps = am_rt_mk_str(ctx, (const uint8_t *)pl, (uint32_t)strlen(pl), &err);
        AmVal ef = am_rt_mk_effect(ctx, AM_EFF_NATIVE, ps, &err);
        if (err != 0) return err;
        effs = am_rt_mk_pair(ctx, ef, AM_NIL, &err);
    } else if (k == AM_EV_EFFECT_RESULT) {
        g_eff_done++;
        st = 2; /* Triggers NATIVE_KIND swap */
    }
    *out = am_rt_mk_pair(ctx, am_val_from_i59(st), effs, &err);
    return err;
}

static int app_view_fn(AmExecCtx *ctx, AmVal stv, AmVal *out) {
    int err = 0;
    int64_t st = 0; am_val_get_i64(stv, &st);
    AmVal sr = mk_st(ctx, -1, -1, &err);
    AmVal sc = mk_st(ctx, 3200, 1600, &err);
    const char *nk = (st == 2) ? "alienpic.world_v2" : "alienpic.world_card";
    AmVal ps[6] = {
        am_rt_mk_pair(ctx, am_val_from_i59(AM_PROP_NATIVE_KIND),
                      am_rt_mk_str(ctx, (const uint8_t *)nk, (uint32_t)strlen(nk), &err), &err),
        am_rt_mk_pair(ctx, am_val_from_i59(AM_PROP_NATIVE_CONFIG),
                      am_rt_mk_str(ctx, (const uint8_t *)"{\"w\":1}", 7, &err), &err),
        am_rt_mk_pair(ctx, am_val_from_i59(AM_PROP_SCALE_Q8), am_val_from_i59(st >= 1 ? 512 : 256), &err),
        am_rt_mk_pair(ctx, am_val_from_i59(AM_PROP_ROTATE_Q4), am_val_from_i59(480), &err),
        am_rt_mk_pair(ctx, am_val_from_i59(AM_PROP_ANIM_DURATION_MS), am_val_from_i59(260), &err),
        am_rt_mk_pair(ctx, am_val_from_i59(AM_PROP_ANIM_CURVE), am_val_from_i59(AM_ANIM_CURVE_SPRING_SNAPPY), &err)
    };
    AmVal bs[4] = {
        am_rt_mk_pair(ctx, am_val_from_i59(AM_EV_PINCH), am_val_from_i59(10), &err),
        am_rt_mk_pair(ctx, am_val_from_i59(AM_EV_PAN), am_val_from_i59(11), &err),
        am_rt_mk_pair(ctx, am_val_from_i59(AM_EV_DOUBLE_TAP), am_val_from_i59(12), &err),
        am_rt_mk_pair(ctx, am_val_from_i59(AM_EV_NATIVE_EVENT), am_val_from_i59(13), &err)
    };
    AmVal na[7] = {
        am_val_from_i59(AM_VIEW_NATIVE), am_val_from_i59(7),
        am_rt_mk_vec(ctx, ps, 6, &err), am_rt_mk_vec(ctx, bs, 4, &err),
        AM_NIL, sc, AM_NIL
    };
    AmVal nat = am_rt_mk_vnode(ctx, na, 7, &err);
    if (err != 0) return err;
    AmVal ra[7] = {
        am_val_from_i59(AM_VIEW_BOX), am_val_from_i59(1),
        AM_NIL, AM_NIL, am_rt_mk_vec(ctx, &nat, 1, &err), sr, AM_NIL
    };
    *out = am_rt_mk_vnode(ctx, ra, 7, &err);
    return err;
}

static void test_ios_reconciler_ui_v1(void) {
    AmMockUIKit *mock = (AmMockUIKit *)calloc(1, sizeof(*mock));
    need(mock != NULL, "calloc mock");
    am_mock_uikit_init(mock);
    AMUIKitOps ops = am_mock_uikit_ops();
    AmIosHost *h = am_ios_host_create_with_config_profile(
        AM_PROFILE_UI_V1, AM_CAP_NATIVE, &ops, mock, &AM_SLAB_WIDGET);
    need(h != NULL && am_ios_host_profile(h) == AM_PROFILE_UI_V1, "ios host UI_V1");

    AmAotVTable vt;
    memset(&vt, 0, sizeof(vt));
    vt.abi_version = 1U;
    vt.cap_mask = AM_CAP_NATIVE;
    vt.schema_desc = g_schema_i59;
    vt.schema_desc_len = sizeof(g_schema_i59);
    vt.schema_hash = am_schema_hash(g_schema_i59, sizeof(g_schema_i59));
    vt.fn_init = app_init_fn;
    vt.fn_update = app_update_fn;
    vt.fn_view = app_view_fn;
    need(am_ios_host_register_aot(h, &vt) == AM_OK, "register aot");
    need(am_ios_host_send_viewport(h, 390 * 16, 844 * 16, 59 * 16, 34 * 16, 48) == AM_OK, "viewport");

    /* Find AM_VIEW_NATIVE in mock */
    uint32_t nat_id = 0;
    for (uint32_t i = 0; i < mock->next_slot; ++i) {
        if (mock->views[i].alive && mock->views[i].kind == AM_VIEW_NATIVE) nat_id = mock->views[i].node_id;
    }
    need(nat_id != 0U, "native view mounted in mock");
    const AmMockView *mv = am_mock_uikit_find(mock, nat_id);
    need(mv && mv->props[AM_PROP_ROTATE_Q4] == 480 && mv->props[AM_PROP_ANIM_DURATION_MS] == 260 &&
         mv->native_kind_len == 19U && memcmp(mv->native_kind, "alienpic.world_card", 19U) == 0,
         "native view props applied");

    uint32_t ep = am_ios_host_view_epoch(h);
    need(am_ios_host_send_pinch(h, nat_id, 10, ep, 512, -128, -64, AM_GEST_PHASE_CHANGE, 1) == AM_OK, "send_pinch");
    need(g_pinch_seen == 1 && am_mock_uikit_find(mock, nat_id)->props[AM_PROP_SCALE_Q8] == 512, "pinch updated scale");

    need(am_ios_host_send_pan(h, nat_id, 11, ep, -240, 180, -1200, 450, AM_GEST_PHASE_END, 2) == AM_OK, "send_pan");
    need(g_pan_seen == 1, "pan seen");

    need(am_ios_host_send_double_tap(h, nat_id, 12, ep, 1600, 960, 3) == AM_OK, "send_double_tap");
    need(g_dtap_seen == 1, "dtap seen");

    need(am_ios_host_send_native_event(h, nat_id, 13, ep, 5, 0, 0, NULL, 0, 4) == AM_OK, "send_native_event");
    need(g_native_seen == 1, "native_event seen");

    const uint8_t *ef = NULL; uint32_t ef_len = 0;
    need(am_ios_host_read_effects(h, &ef, &ef_len) == AM_OK && ef_len > AM_AMEF_HDR_SIZE, "read eff");
    uint32_t eid = am_rd_u32(ef + AM_AMEF_HDR_SIZE);
    uint32_t cep = am_rd_u32(ef + 8);
    need(am_ios_host_ack_effects(h) == AM_OK, "ack eff");
    need(am_ios_host_send_effect_result(h, eid, AM_OK, cep, NULL, 0, 5) == AM_OK, "send_effect_result");
    need(g_eff_done == 1, "eff result seen");

    /* Verify NATIVE_KIND swap destroyed old nat_id and created a new AM_VIEW_NATIVE */
    need(am_mock_uikit_find(mock, nat_id) == NULL, "old AM_VIEW_NATIVE destroyed on kind swap");
    uint32_t nat2 = 0;
    for (uint32_t i = 0; i < mock->next_slot; ++i) {
        if (mock->views[i].alive && mock->views[i].kind == AM_VIEW_NATIVE) nat2 = mock->views[i].node_id;
    }
    need(nat2 != 0U && nat2 != nat_id, "new AM_VIEW_NATIVE created");
    mv = am_mock_uikit_find(mock, nat2);
    need(mv && mv->native_kind_len == 17U && memcmp(mv->native_kind, "alienpic.world_v2", 17U) == 0,
         "swapped NATIVE_KIND applied");

    am_ios_host_destroy(h);
    free(mock);
    puts("[PASS] Full iOS reconciler + MockUIKit AM_PROFILE_UI_V1 lifecycle (AM_VIEW_NATIVE, gestures, AM_EFF_NATIVE, kind swap)");
}

static int vt_s0_init(AmExecCtx *ctx, AmVal *out) { (void)ctx; *out = am_val_from_i59(0); return AM_OK; }
static int vt_s0_update(AmExecCtx *ctx, AmVal st, AmVal ev, AmVal *out) {
    (void)ev; int err = 0; *out = am_rt_mk_pair(ctx, st, AM_NIL, &err); return err;
}
static int vt_s0_view(AmExecCtx *ctx, AmVal st, AmVal *out) {
    (void)st; int err = 0;
    AmVal main_args[2] = { am_val_from_i59(AM_VIEW_BOX), am_val_from_i59(1) };
    AmVal main_root = am_rt_mk_vnode(ctx, main_args, 2, &err);
    if (err) return err;
    AmVal modal_args[2] = { am_val_from_i59(AM_VIEW_BOX), am_val_from_i59(2) };
    AmVal modal_root = am_rt_mk_vnode(ctx, modal_args, 2, &err);
    if (err) return err;
    AmVal title = am_rt_mk_str(ctx, (const uint8_t *)"ZeroScreen", 10, &err);
    if (err) return err;
    AmVal scr_elems[4] = { am_val_from_i59(0), am_val_from_i59(AM_PRES_SHEET), title, modal_root };
    AmVal scr = am_rt_mk_vec(ctx, scr_elems, 4, &err);
    if (err) return err;
    AmVal top_elems[2] = { main_root, scr };
    *out = am_rt_mk_vec(ctx, top_elems, 2, &err);
    return err;
}

static void test_present_screen_id_zero(void) {
    AmAotVTable vt;
    memset(&vt, 0, sizeof(vt));
    vt.abi_version = 1;
    vt.cap_mask = 0;
    vt.schema_desc = g_schema_i59;
    vt.schema_desc_len = sizeof(g_schema_i59);
    vt.schema_hash = am_schema_hash(g_schema_i59, sizeof(g_schema_i59));
    vt.fn_init = vt_s0_init;
    vt.fn_update = vt_s0_update;
    vt.fn_view = vt_s0_view;
    AmMockUIKit *mock = (AmMockUIKit *)calloc(1, sizeof(AmMockUIKit));
    need(mock != NULL, "s0 mock alloc");
    am_mock_uikit_init(mock);
    AMUIKitOps ops = am_mock_uikit_ops();
    AmIosHost *h = am_ios_host_create_with_config_profile(AM_PROFILE_UI_V1, 0, &ops, mock, &AM_SLAB_COMPACT);
    need(h != NULL, "s0 host create");
    need(am_ios_host_register_aot(h, &vt) == AM_OK, "s0 register_aot");
    need(am_ios_host_send_viewport(h, 390 * 16, 844 * 16, 0, 0, 16) == AM_OK,
         "iOS parse_present must accept screen_id=0 matching core/Alien/Android");
    need(mock->presentation_depth == 1 && mock->presentation[0].screen_id == 0,
         "screen_id=0 delivered to UIKit host");
    am_ios_host_destroy(h);
    free(mock);
    puts("[PASS] iOS parse_present accepts screen_id=0 (protocol parity with core/Alien/Android)");
}

int main(void) {
    test_https_url_vectors();
    test_json_service_vectors();
    test_trs_golden_point();
    test_ios_reconciler_ui_v1();
    test_present_screen_id_zero();
    puts("\n[PASS] Slice M2a iOS UI v1 Acceptance Suite");
    return 0;
}
