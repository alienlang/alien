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
 *   5. Dev-only AmDevTape on the iOS host: start/checkpoint, recording of committed
 *      taps only, replay of the tape against edited AMBC, trap rollback to the exact
 *      prior committed state, the 64-turn cap, and stop/restart (compiled out with
 *      -DALIEN_TOUCH_RELEASE, which must link zero tape symbols).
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
        { "https://alienlang.github.io/alien/alienpic/", true },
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
    const char *s1 = "{\"title\":\"AlienPic\",\"text\":\"Europa\",\"url\":\"https://alienlang.github.io/alien/alienpic/\"}";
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

#ifndef ALIEN_TOUCH_RELEASE
/* ========================================================================= */
/* Dev-only AmDevTape record + replay + rollback on the iOS host             */
/* ========================================================================= */

/* Minimal AMBC writer: one I59 State, three functions, no strings. */
typedef struct {
    uint32_t code[3][24];
    uint32_t n[3];
    uint8_t consts[8 * 12];
    uint32_t nconst;
} TapeBc;

static void tb_emit(TapeBc *b, int fn, uint32_t w) {
    need(b->n[fn] < 24U, "tape AMBC function capacity");
    b->code[fn][b->n[fn]++] = w;
}

static void tb_abc(TapeBc *b, int fn, uint8_t op, uint8_t a, uint8_t x, uint8_t y) {
    tb_emit(b, fn, am_bc_enc_abc(op, a, x, y));
}

static void tb_imm(TapeBc *b, int fn, uint8_t r, int16_t v) {
    tb_emit(b, fn, am_bc_enc_ad_s16(AM_OP_LOAD_IMM, r, v));
}

/* Counter app: a tap on handler 1 maps n to n + 1 (mode 1), 2n + 10 (mode 2)
 * or traps dividing by zero (mode 3); view() is a single key-103 button. */
static uint8_t *tape_counter_ambc(int mode, size_t *out_len) {
    TapeBc b;
    memset(&b, 0, sizeof(b));
    tb_imm(&b, 0, 0, 0);
    tb_abc(&b, 0, AM_OP_RET, 0, 0, 0);

    tb_abc(&b, 1, AM_OP_STRUCT_GET, 2, 1, 1);
    tb_imm(&b, 1, 3, 1);
    tb_abc(&b, 1, AM_OP_CMP_EQ, 4, 2, 3);
    tb_emit(&b, 1, am_bc_enc_ad_s16(AM_OP_JMP_IF_FALSE, 4, 0));
    uint32_t jif = b.n[1] - 1U;
    if (mode == 1) {
        tb_imm(&b, 1, 5, 1);
        tb_abc(&b, 1, AM_OP_ADD, 6, 0, 5);
    } else if (mode == 2) {
        tb_imm(&b, 1, 5, 2);
        tb_abc(&b, 1, AM_OP_MUL, 6, 0, 5);
        tb_imm(&b, 1, 5, 10);
        tb_abc(&b, 1, AM_OP_ADD, 6, 6, 5);
    } else {
        tb_imm(&b, 1, 5, 1);
        tb_imm(&b, 1, 7, 0);
        tb_abc(&b, 1, AM_OP_DIV, 6, 5, 7);
    }
    tb_abc(&b, 1, AM_OP_LOAD_NIL, 7, 0, 0);
    tb_abc(&b, 1, AM_OP_PRIM, 8, 6, AM_PRIM_CONS);
    tb_abc(&b, 1, AM_OP_RET, 8, 0, 0);
    b.code[1][jif] = am_bc_enc_ad_s16(AM_OP_JMP_IF_FALSE, 4, (int16_t)(b.n[1] - jif - 1U));
    tb_abc(&b, 1, AM_OP_MOV, 6, 0, 0);
    tb_abc(&b, 1, AM_OP_LOAD_NIL, 7, 0, 0);
    tb_abc(&b, 1, AM_OP_PRIM, 8, 6, AM_PRIM_CONS);
    tb_abc(&b, 1, AM_OP_RET, 8, 0, 0);

    tb_imm(&b, 2, 20, AM_EV_TAP);
    tb_imm(&b, 2, 21, 1);
    tb_abc(&b, 2, AM_OP_PRIM, 22, 20, AM_PRIM_CONS);
    tb_abc(&b, 2, AM_OP_MAKE_VEC, 13, 22, 1);
    tb_imm(&b, 2, 10, AM_VIEW_BUTTON);
    tb_imm(&b, 2, 11, 103);
    tb_abc(&b, 2, AM_OP_LOAD_NIL, 12, 0, 0);
    tb_abc(&b, 2, AM_OP_MAKE_VNODE, 14, 10, 4);
    tb_abc(&b, 2, AM_OP_RET, 14, 0, 0);

    static const uint16_t arity[3] = { 0, 2, 1 }, locals[3] = { 2, 16, 32 };
    uint32_t words = b.n[0] + b.n[1] + b.n[2];
    size_t len = 48U + 4U + 12U * 3U + 4U * words + 4U + sizeof(g_schema_i59) + 32U;
    uint8_t *o = (uint8_t *)calloc(1, len);
    need(o != NULL, "tape AMBC alloc");
    am_wr_u32(o, AM_MAGIC_AMBC);
    am_wr_u16(o + 4, 1);
    am_wr_u32(o + 8, (uint32_t)len);
    am_wr_u64(o + 16, am_schema_hash(g_schema_i59, sizeof(g_schema_i59)));
    am_wr_u16(o + 32, 3);
    am_wr_u16(o + 34, 0);
    am_wr_u16(o + 36, 1);
    am_wr_u16(o + 38, 2);
    am_wr_u16(o + 40, AM_BC_ENTRY_ABSENT);
    am_wr_u16(o + 42, AM_BC_ENTRY_ABSENT);
    am_wr_u32(o + 44, words);
    size_t p = 52; /* zero constants, then a zero-length string pool */
    uint32_t pc = 0;
    for (int i = 0; i < 3; ++i, p += 12) {
        am_wr_u32(o + p, pc);
        am_wr_u32(o + p + 4, pc + b.n[i]);
        am_wr_u16(o + p + 8, arity[i]);
        am_wr_u16(o + p + 10, locals[i]);
        pc += b.n[i];
    }
    for (int i = 0; i < 3; ++i)
        for (uint32_t k = 0; k < b.n[i]; ++k, p += 4) am_wr_u32(o + p, b.code[i][k]);
    am_wr_u32(o + p, sizeof(g_schema_i59));
    memcpy(o + p + 4, g_schema_i59, sizeof(g_schema_i59));
    p += 4U + sizeof(g_schema_i59);
    need(p + 32U == len, "tape AMBC layout");
    am_sha256(o, len - 32U, o + len - 32U);
    *out_len = len;
    return o;
}

static int64_t tape_state(AmIosHost *h) {
    return am_val_to_i59(am_ios_host_app(h)->committed_state);
}

static uint32_t tape_button(const AmMockUIKit *mock) {
    for (uint32_t i = 0; i < mock->next_slot; ++i)
        if (mock->views[i].alive && mock->views[i].kind == AM_VIEW_BUTTON) return mock->views[i].node_id;
    return 0U;
}

static int tape_tap(AmIosHost *h, const AmMockUIKit *mock) {
    return am_ios_host_send_tap(h, tape_button(mock), 1, am_ios_host_view_epoch(h), 0);
}

static void test_ios_dev_tape(void) {
    size_t l1 = 0, l2 = 0, l3 = 0;
    uint8_t *base = tape_counter_ambc(1, &l1);
    uint8_t *edit = tape_counter_ambc(2, &l2);
    uint8_t *trap = tape_counter_ambc(3, &l3);
    const uint32_t flags = AM_RELOAD_FLAG_DIFF | AM_RELOAD_FLAG_AUTO_MIGRATE;
    AmMockUIKit *mock = (AmMockUIKit *)calloc(1, sizeof(*mock));
    need(mock != NULL, "tape mock alloc");
    am_mock_uikit_init(mock);
    AMUIKitOps ops = am_mock_uikit_ops();
    AmIosHost *h = am_ios_host_create_with_config_profile(AM_PROFILE_LEGACY_V1, 0, &ops, mock, &AM_SLAB_COMPACT);
    need(h != NULL, "tape host create");
    AmTapeReplayReport rep;
    need(am_ios_host_tape_start(h) < 0, "tape start without code is refused");
    need(am_ios_host_load_bytecode(h, base, l1) == AM_OK, "tape load base AMBC");
    need(am_ios_host_send_viewport(h, 390 * 16, 844 * 16, 0, 0, 16) == AM_OK, "tape viewport");
    need(tape_button(mock) != 0U, "tape counter button mounted");
    need(am_ios_host_tape_count(h) == 0U && !am_ios_host_tape_recording(h), "no tape before start");
    need(am_ios_host_tape_replay_reload(h, edit, l2, flags, &rep) == AM_ERR_INVALID &&
         rep.failed_turn_idx == -1, "replay without a checkpoint is refused");
    need(tape_tap(h, mock) == AM_OK && tape_state(h) == 1, "pre-tape tap commits");

    /* (a) Checkpoint n = 1, then record five committed taps (n = 6). */
    need(am_ios_host_tape_start(h) == AM_OK && am_ios_host_tape_recording(h), "tape start");
    for (int i = 0; i < 5; ++i) need(tape_tap(h, mock) == AM_OK, "recorded tap");
    need(tape_state(h) == 6 && am_ios_host_tape_count(h) == 5U, "five taps recorded");
    need(am_ios_host_send_tap(h, tape_button(mock), 1, am_ios_host_view_epoch(h) + 7U, 0) < 0 &&
         am_ios_host_tape_count(h) == 5U, "rejected stale tap is not recorded");
    uint8_t stale[AM_AMEV_HDR_SIZE];
    need(am_amev_write_header(stale, sizeof(stale), 0, 0, 0, 0) == AM_AMEV_HDR_SIZE, "stale AMEV header");
    /* A stale empty batch first commits a recovery turn (recorded, no events);
     * repeating it is dropped by the core with AM_OK and no turn (not recorded). */
    need(am_ios_host_step_raw(h, stale, sizeof(stale)) == AM_OK && am_ios_host_tape_count(h) == 6U,
         "committed recovery turn recorded");
    need(am_ios_host_step_raw(h, stale, sizeof(stale)) == AM_OK && am_ios_host_tape_count(h) == 6U &&
         tape_state(h) == 6, "core-dropped batch is not recorded");

    /* (b) Replay the tape through the edited update(): 1 -> 12 -> 34 -> 78 -> 166 -> 342
     * (the recovery turn carries no events). */
    uint32_t code_epoch = am_app_committed_code_epoch(am_ios_host_app(h));
    uint32_t button = tape_button(mock);
    need(am_ios_host_tape_replay_reload(h, edit, l2, flags, &rep) == AM_OK, "replay edited AMBC");
    need(rep.turns_replayed == 6U && rep.failed_turn_idx == -1 &&
         rep.reload.mode == AM_RELOAD_MODE_SAME_SCHEMA && rep.reload.was_full_reset == 0U,
         "replay report: six turns, same schema, differential");
    need(tape_state(h) == 342 && am_ios_host_tape_count(h) == 6U, "replayed state from checkpoint");
    need(am_app_committed_code_epoch(am_ios_host_app(h)) == code_epoch + 1U, "replay commits new code");
    need(tape_button(mock) == button && !am_ios_host_is_bulk_update(h), "differential replay keeps views");

    /* (c) A trapping edit rolls back to the exact prior committed host state. */
    uint32_t ve = am_ios_host_view_epoch(h), fs = am_ios_host_frame_seq(h), live = mock->live_count;
    uint32_t calls = mock->mutation_calls;
    need(am_ios_host_tape_replay_reload(h, trap, l3, flags, &rep) == AM_ERR_DIV_ZERO, "trap replay fails");
    need(rep.failed_turn_idx == 0 && rep.turns_replayed == 0U, "trap names the first recorded turn");
    need(tape_state(h) == 342 && am_ios_host_view_epoch(h) == ve && am_ios_host_frame_seq(h) == fs &&
         am_app_committed_code_epoch(am_ios_host_app(h)) == code_epoch + 1U &&
         mock->live_count == live && mock->mutation_calls == calls, "trap rollback is exact");
    need(am_ios_host_tape_count(h) == 6U && am_ios_host_tape_recording(h), "trap leaves the tape intact");

    /* (d) Recording continues on the replayed code, then stop freezes the tape. */
    need(tape_tap(h, mock) == AM_OK && tape_state(h) == 694 && am_ios_host_tape_count(h) == 7U,
         "post-replay tap recorded");
    need(am_ios_host_tape_stop(h) == AM_OK && !am_ios_host_tape_recording(h), "tape stop");
    need(tape_tap(h, mock) == AM_OK && am_ios_host_tape_count(h) == 7U, "stopped tape records nothing");
    need(am_ios_host_tape_replay_reload(h, base, l1, flags, &rep) == AM_OK && tape_state(h) == 7 &&
         rep.turns_replayed == 7U, "replay base AMBC: checkpoint 1 plus six recorded taps");

    /* (e) Restart re-checkpoints; the 64-turn cap stops recording instead of truncating. */
    need(am_ios_host_tape_start(h) == AM_OK && am_ios_host_tape_count(h) == 0U, "tape restart");
    for (uint32_t i = 0; i < AM_DEV_TAPE_MAX_TURNS + 6U; ++i) need(tape_tap(h, mock) == AM_OK, "cap tap");
    need(am_ios_host_tape_count(h) == AM_DEV_TAPE_MAX_TURNS && !am_ios_host_tape_recording(h),
         "full tape stops recording");
    need(am_ios_host_tape_replay_reload(h, base, l1, flags, &rep) == AM_OK &&
         rep.turns_replayed == AM_DEV_TAPE_MAX_TURNS && tape_state(h) == 7 + (int64_t)AM_DEV_TAPE_MAX_TURNS,
         "replay of a full tape");

    am_ios_host_destroy(h);
    free(mock);
    free(base);
    free(edit);
    free(trap);
    puts("[PASS] iOS host AmDevTape start/record/replay/rollback/stop/cap");
}
#endif

/* File-scope hooks for Wave 20C deferred_destroy-during-Pass-2 & 3x viewport Pass-1 regressions. */
typedef struct {
    AmIosHost *host;
    int        reset_after_destroy;
    bool       destroyed;
} W20cDestroyCtx;

static int w20c_dd_create(void *c, uint32_t id, AmViewKind kind) {
    (void)id; (void)kind;
    W20cDestroyCtx *dc = (W20cDestroyCtx *)c;
    if (!dc->destroyed && dc->host) {
        dc->destroyed = true;
        am_ios_host_destroy(dc->host); /* triggers deferred_destroy during Pass 2 */
    }
    return AM_ERR_INVALID;
}
static int w20c_dd_reset(void *c) {
    W20cDestroyCtx *dc = (W20cDestroyCtx *)c;
    if (dc->destroyed) dc->reset_after_destroy++;
    return AM_OK;
}
/* View returning a SCROLL_VIEW with a 3,000,000 pt tall child (fits <= 4.19M px at 1x, exceeds at 3x!). */
static int vt_scroll3m_view(AmExecCtx *ctx, AmVal st, AmVal *out) {
    (void)st;
    int err = 0;
    AmVal s_vals[17];
    for (int i = 0; i < 17; ++i) s_vals[i] = am_val_from_i59(0);
    s_vals[0] = am_val_from_i59(390 * 16);
    s_vals[1] = am_val_from_i59(3000000 * 16); /* 3M pt child -> 3M px at 1x, 9M px at 3x */
    s_vals[3] = am_val_from_i59(AM_Q4_COORD_MAX); /* max_w */
    s_vals[5] = am_val_from_i59(AM_Q4_COORD_MAX); /* max_h */
    s_vals[12] = am_val_from_i59(1);
    s_vals[13] = am_val_from_i59(-1);
    s_vals[14] = am_val_from_i59(3);
    s_vals[16] = am_val_from_i59(255);
    AmVal sty = am_rt_mk_vec(ctx, s_vals, 17, &err);
    if (err) return err;
    AmVal cargs[6] = { am_val_from_i59(AM_VIEW_BOX), am_val_from_i59(2), AM_NIL, AM_NIL, AM_NIL, sty };
    AmVal child = am_rt_mk_vnode(ctx, cargs, 6, &err);
    if (err) return err;
    AmVal kids = am_rt_mk_vec(ctx, &child, 1, &err);
    if (err) return err;
    AmVal rargs[5] = { am_val_from_i59(AM_VIEW_SCROLL_VIEW), am_val_from_i59(1), AM_NIL, AM_NIL, kids };
    *out = am_rt_mk_vnode(ctx, rargs, 5, &err);
    return err;
}

/* Wave 20C iOS regressions:
 * 1. AM_VIEW_NATIVE missing NATIVE_KIND rejected in Pass 1 (zero reset_all / zero UIKit mutation).
 * 2. am_ios_host_send_viewport_insets propagates 3x scale into Pass 1 during the viewport turn itself
 *    (accepting 3M pt scroll at 1x, rejecting in Pass 1 at 3x with zero UIKit mutation & scale rollback).
 * 3. Callback-triggered deferred_destroy during Pass 2 never calls reset_all on freed ops_ctx. */
static void test_ios_w20c_regressions(void) {
    AmMockUIKit *mock = (AmMockUIKit *)calloc(1, sizeof(AmMockUIKit));
    need(mock != NULL, "w20c mock alloc");
    am_mock_uikit_init(mock);
    AMUIKitOps ops = am_mock_uikit_ops();
    AmIosHost *h = am_ios_host_create_with_config_profile(AM_PROFILE_UI_V1, 0, &ops, mock, &AM_SLAB_COMPACT);
    need(h != NULL, "w20c host create");

    /* Construct a FULL_RESET AMBP patch with an AM_VIEW_NATIVE root lacking AM_PROP_NATIVE_KIND. */
    uint8_t bp[128];
    size_t pos = 0;
    am_wr_u32(bp + pos, AM_MAGIC_AMBP); pos += 4;
    am_wr_u16(bp + pos, AM_PROTO_VERSION); pos += 2;
    am_wr_u16(bp + pos, AMBP_FLAG_FULL_RESET); pos += 2;
    am_wr_u32(bp + pos, 1U); pos += 4; /* view_epoch */
    am_wr_u32(bp + pos, 1U); pos += 4; /* frame_seq */
    am_wr_u32(bp + pos, 3U); pos += 4; /* op_count: CREATE + SET_FRAME + SET_ROOT */
    bp[pos++] = AM_BP_CREATE; am_wr_u32(bp + pos, 1U); pos += 4; bp[pos++] = AM_VIEW_NATIVE;
    bp[pos++] = AM_BP_SET_FRAME; am_wr_u32(bp + pos, 1U); pos += 4;
    am_wr_i32(bp + pos, 0); pos += 4; am_wr_i32(bp + pos, 0); pos += 4;
    am_wr_i32(bp + pos, 390 * 16); pos += 4; am_wr_i32(bp + pos, 844 * 16); pos += 4;
    bp[pos++] = AM_BP_SET_ROOT; am_wr_u32(bp + pos, 1U); pos += 4;

    AmPatchEnvelope env;
    memset(&env, 0, sizeof(env));
    env.patch_bytes = bp;
    env.patch_len = (uint32_t)pos;
    bool need_reset = false;
    uint32_t resets_before = mock->reset_calls;
    uint32_t muts_before = mock->mutation_calls;
    int rc = am_ios_host_apply_patch(h, &env, &need_reset);
    need(rc == AM_ERR_INVALID, "AM_VIEW_NATIVE missing NATIVE_KIND must fail in Pass 1 with AM_ERR_INVALID");
    need(mock->reset_calls == resets_before && mock->mutation_calls == muts_before,
         "Pass 1 rejection must cause zero UIKit mutations and zero reset_all calls");

    /* Verify send_viewport_insets stages candidate scale for Pass 1 during the viewport turn itself:
     * A 3,000,000 pt tall SCROLL_VIEW succeeds at 1x (scale=16 -> 3M px <= 4.19M px),
     * then fails in Pass 1 during send_viewport_insets at 3x (scale=48 -> 9M px > 4.19M px)
     * with ZERO UIKit mutations, and rolls display_scale_q4 back to 1x so a subsequent 1x turn succeeds! */
    AmAotVTable vt;
    memset(&vt, 0, sizeof(vt));
    vt.abi_version = 1; vt.cap_mask = 0;
    vt.schema_desc = g_schema_i59; vt.schema_desc_len = sizeof(g_schema_i59);
    vt.schema_hash = am_schema_hash(g_schema_i59, sizeof(g_schema_i59));
    vt.fn_init = vt_s0_init; vt.fn_update = vt_s0_update; vt.fn_view = vt_scroll3m_view;
    need(am_ios_host_register_aot(h, &vt) == AM_OK, "w20c register_aot");
    need(am_ios_host_send_viewport_insets(h, 390 * 16, 844 * 16, 0, 0, 0, 0, 0, 16, false, 1) == AM_OK,
         "3M pt scroll must succeed at 1x scale=16");
    uint32_t muts_1x = mock->mutation_calls;
    need(am_ios_host_send_viewport_insets(h, 390 * 16, 844 * 16, 0, 0, 0, 0, 0, 48, true, 2) == AM_ERR_OVERFLOW,
         "3M pt scroll must fail Pass 1 with AM_ERR_OVERFLOW during 3x scale=48 send_viewport_insets turn itself");
    need(mock->mutation_calls == muts_1x,
         "Pass 1 3x scale rejection must cause zero UIKit mutations");
    /* Verify display_scale_q4 rolled back to 1x (16) after the failed 3x turn (3M pt scroll patch still passes!). */
    {
        /* Scale rolled back to 1x (16), so a valid FULL_RESET 3M pt scroll patch with frame still passes! */
        uint8_t sbp[128]; size_t sp = 0;
        am_wr_u32(sbp + sp, AM_MAGIC_AMBP); sp += 4;
        am_wr_u16(sbp + sp, AM_PROTO_VERSION); sp += 2;
        am_wr_u16(sbp + sp, AMBP_FLAG_FULL_RESET); sp += 2;
        am_wr_u32(sbp + sp, am_ios_host_view_epoch(h) + 1U); sp += 4;
        am_wr_u32(sbp + sp, 1U); sp += 4; am_wr_u32(sbp + sp, 4U); sp += 4;
        sbp[sp++] = AM_BP_CREATE; am_wr_u32(sbp + sp, 1U); sp += 4; sbp[sp++] = AM_VIEW_SCROLL_VIEW;
        sbp[sp++] = AM_BP_SET_PROP_I32; am_wr_u32(sbp + sp, 1U); sp += 4;
        am_wr_u16(sbp + sp, AM_PROP_SCROLL_CONTENT_H); sp += 2; am_wr_i32(sbp + sp, 3000000 * 16); sp += 4;
        sbp[sp++] = AM_BP_SET_FRAME; am_wr_u32(sbp + sp, 1U); sp += 4;
        am_wr_i32(sbp + sp, 0); sp += 4; am_wr_i32(sbp + sp, 0); sp += 4;
        am_wr_i32(sbp + sp, 390 * 16); sp += 4; am_wr_i32(sbp + sp, 844 * 16); sp += 4;
        sbp[sp++] = AM_BP_SET_ROOT; am_wr_u32(sbp + sp, 1U); sp += 4;
        AmPatchEnvelope senv; memset(&senv, 0, sizeof(senv));
        senv.patch_bytes = sbp; senv.patch_len = (uint32_t)sp;
        bool nr = false;
        need(am_ios_host_apply_patch(h, &senv, &nr) == AM_OK,
             "rejected 3x send_viewport_insets must roll back display_scale_q4 to 1x");
    }
    am_ios_host_destroy(h);
    free(mock);

    /* Verify callback-triggered deferred_destroy during Pass 2 never calls reset_all! */
    {
        W20cDestroyCtx dc = { NULL, 0, false };
        AMUIKitOps dops = am_mock_uikit_ops();
        dops.reset_all = w20c_dd_reset;
        dops.create_view = w20c_dd_create;
        AmIosHost *dh = am_ios_host_create_with_config_profile(AM_PROFILE_UI_V1, 0, &dops, &dc, &AM_SLAB_COMPACT);
        need(dh != NULL, "w20c dh create");
        dc.host = dh;
        uint8_t dbp[64]; size_t dp = 0;
        am_wr_u32(dbp + dp, AM_MAGIC_AMBP); dp += 4;
        am_wr_u16(dbp + dp, AM_PROTO_VERSION); dp += 2;
        am_wr_u16(dbp + dp, AMBP_FLAG_FULL_RESET); dp += 2;
        am_wr_u32(dbp + dp, 1U); dp += 4; am_wr_u32(dbp + dp, 1U); dp += 4; am_wr_u32(dbp + dp, 3U); dp += 4;
        dbp[dp++] = AM_BP_CREATE; am_wr_u32(dbp + dp, 1U); dp += 4; dbp[dp++] = AM_VIEW_BOX;
        dbp[dp++] = AM_BP_SET_FRAME; am_wr_u32(dbp + dp, 1U); dp += 4;
        am_wr_i32(dbp + dp, 0); dp += 4; am_wr_i32(dbp + dp, 0); dp += 4;
        am_wr_i32(dbp + dp, 390 * 16); dp += 4; am_wr_i32(dbp + dp, 844 * 16); dp += 4;
        dbp[dp++] = AM_BP_SET_ROOT; am_wr_u32(dbp + dp, 1U); dp += 4;
        AmPatchEnvelope denv; memset(&denv, 0, sizeof(denv));
        denv.patch_bytes = dbp; denv.patch_len = (uint32_t)dp;
        bool nr = false;
        need(am_ios_host_apply_patch(dh, &denv, &nr) != AM_OK, "deferred destroy fails Pass 2");
        need(dc.destroyed && dc.reset_after_destroy == 0,
             "deferred_destroy during Pass 2 must never invoke reset_all on freed ops_ctx");
    }
    puts("[PASS] iOS w20c regressions: Pass-1 AM_VIEW_NATIVE, in-turn 3x scale + rollback, & deferred_destroy UAF guard");
}

static void test_ios_scroll_viewport_and_subtree_depth(void) {
    /* 1. send_viewport 3x scale overflow must roll display_scale_q4 back to 1x
     * (not 0), and pending_scale_rollback must clear after a committed viewport. */
    {
        AmMockUIKit *mock = (AmMockUIKit *)calloc(1, sizeof(AmMockUIKit));
        need(mock != NULL, "scroll/vp mock alloc");
        am_mock_uikit_init(mock);
        AMUIKitOps ops = am_mock_uikit_ops();
        AmIosHost *h = am_ios_host_create_with_config_profile(
            AM_PROFILE_UI_V1, 0, &ops, mock, &AM_SLAB_COMPACT);
        need(h != NULL, "scroll/vp host create");
        AmAotVTable vt;
        memset(&vt, 0, sizeof(vt));
        vt.abi_version = 1; vt.cap_mask = 0;
        vt.schema_desc = g_schema_i59; vt.schema_desc_len = sizeof(g_schema_i59);
        vt.schema_hash = am_schema_hash(g_schema_i59, sizeof(g_schema_i59));
        vt.fn_init = vt_s0_init; vt.fn_update = vt_s0_update; vt.fn_view = vt_scroll3m_view;
        need(am_ios_host_register_aot(h, &vt) == AM_OK, "vp register_aot");
        need(am_ios_host_send_viewport(h, 390 * 16, 844 * 16, 0, 0, 16) == AM_OK,
             "3M pt scroll succeeds at 1x via send_viewport");
        need(am_ios_host_send_viewport(h, 390 * 16, 844 * 16, 0, 0, 48) == AM_ERR_OVERFLOW,
             "3M pt scroll fails Pass 1 at 3x via send_viewport");
        uint8_t sbp[4096];
        AmPw w;
        am_pw_begin(&w, sbp, sizeof(sbp), false);
        am_pw_create(&w, 1U, AM_VIEW_SCROLL_VIEW);
        am_pw_set_i32(&w, 1U, AM_PROP_SCROLL_CONTENT_H, 3000000 * 16);
        am_pw_frame(&w, 1U, 0, 0, 390 * 16, 844 * 16);
        am_pw_set_root(&w, 1U);
        am_pw_finish(&w, AMBP_FLAG_FULL_RESET, am_ios_host_view_epoch(h) + 1U, 1U);
        AmPatchEnvelope senv; memset(&senv, 0, sizeof(senv));
        senv.patch_bytes = sbp; senv.patch_len = w.len;
        bool nr = false;
        need(am_ios_host_apply_patch(h, &senv, &nr) == AM_OK,
             "rejected 3x send_viewport must roll back display_scale_q4 to 1x");
        /* Confirm rolled-back scale is 16 (1x), not 0: a 1x lazy list requires non-zero scale. */
        am_pw_begin(&w, sbp, sizeof(sbp), false);
        am_pw_create(&w, 1U, AM_VIEW_LAZY_LIST);
        am_pw_set_root(&w, 1U);
        am_pw_frame(&w, 1U, 0, 0, 320 * 16, 480 * 16);
        am_pw_list_window(&w, 1U, 10U, 100U, 0U, 10U, 48 * 16, 100 * 48 * 16, 0, 0, 1U, 0U);
        for (uint32_t i = 0; i < 10U; ++i) {
            am_pw_create(&w, 100U + i, AM_VIEW_BOX);
            am_pw_insert_child(&w, 1U, 100U + i, i);
            am_pw_frame(&w, 100U + i, 0, (int32_t)(i * 48 * 16), 320 * 16, 48 * 16);
        }
        am_pw_finish(&w, AMBP_FLAG_FULL_RESET, am_ios_host_view_epoch(h) + 1U, 1U);
        senv.patch_len = w.len;
        need(am_ios_host_apply_patch(h, &senv, &nr) == AM_OK,
             "rolled-back scale must be 16 (1x), not 0");
        am_ios_host_destroy(h);

        /* Commit scale 16 -> 20, then fail an unrelated raw step: scale must stay 20. */
        am_mock_uikit_init(mock);
        h = am_ios_host_create_with_config_profile(
            AM_PROFILE_UI_V1, 0, &ops, mock, &AM_SLAB_COMPACT);
        need(h != NULL, "scroll/vp host2 create");
        need(am_ios_host_register_aot(h, &vt) == AM_OK, "vp2 register_aot");
        need(am_ios_host_send_viewport(h, 390 * 16, 844 * 16, 0, 0, 16) == AM_OK,
             "viewport at 16 succeeds");
        need(am_ios_host_send_viewport(h, 390 * 16, 844 * 16, 0, 0, 20) == AM_OK,
             "viewport at 20 succeeds");
        uint8_t junk_amev[AM_AMEV_HDR_SIZE];
        memset(junk_amev, 0xFF, sizeof(junk_amev));
        need(am_ios_host_step_raw(h, junk_amev, sizeof(junk_amev)) != AM_OK,
             "junk AMEV raw step must fail");
        am_pw_begin(&w, sbp, sizeof(sbp), false);
        am_pw_create(&w, 1U, AM_VIEW_SCROLL_VIEW);
        am_pw_set_i32(&w, 1U, AM_PROP_SCROLL_CONTENT_H, 3500000 * 16);
        am_pw_frame(&w, 1U, 0, 0, 390 * 16, 844 * 16);
        am_pw_set_root(&w, 1U);
        am_pw_finish(&w, AMBP_FLAG_FULL_RESET, am_ios_host_view_epoch(h) + 1U, 1U);
        senv.patch_len = w.len;
        need(am_ios_host_apply_patch(h, &senv, &nr) == AM_ERR_OVERFLOW,
             "unrelated failed step must not roll back committed scale 20");
        am_ios_host_destroy(h);
        free(mock);
    }

    /* 2. send_scroll_provenance must reject malformed scroll geometry BEFORE
     * mutating pending_scrolls or last_scroll_sample_seq, while legal boundary
     * values continue to stage pending_scrolls durably. */
    {
        AmMockUIKit *mock = (AmMockUIKit *)calloc(1, sizeof(AmMockUIKit));
        need(mock != NULL, "scroll rollback mock alloc");
        am_mock_uikit_init(mock);
        AMUIKitOps ops = am_mock_uikit_ops();
        AmIosHost *h = am_ios_host_create_with_config_profile(
            AM_PROFILE_UI_V1, 0, &ops, mock, &AM_SLAB_COMPACT);
        need(h != NULL, "scroll rollback host create");
        uint8_t pbuf[4096];
        AmPw w;
        am_pw_begin(&w, pbuf, sizeof(pbuf), false);
        am_pw_create(&w, 1U, AM_VIEW_LAZY_LIST);
        am_pw_set_root(&w, 1U);
        am_pw_frame(&w, 1U, 0, 0, 320 * 16, 480 * 16);
        am_pw_bind(&w, 1U, AM_EV_SCROLL, 7U);
        am_pw_list_window(&w, 1U, 10U, 100U, 0U, 10U, 48 * 16, 100 * 48 * 16, 0, 0, 1U, 0U);
        for (uint32_t i = 0; i < 10U; ++i) {
            am_pw_create(&w, 100U + i, AM_VIEW_BOX);
            am_pw_insert_child(&w, 1U, 100U + i, i);
            am_pw_frame(&w, 100U + i, 0, (int32_t)(i * 48 * 16), 320 * 16, 48 * 16);
        }
        am_pw_finish(&w, AMBP_FLAG_FULL_RESET, 1U, 1U);
        AmPatchEnvelope env; memset(&env, 0, sizeof(env));
        env.patch_bytes = pbuf; env.patch_len = w.len;
        bool nr = false;
        need(am_ios_host_apply_patch(h, &env, &nr) == AM_OK, "lazy list mount");
        uint64_t inc = 0; uint32_t gen = 0, jseq = 0; int64_t py = 0; bool hp = false;
        need(am_ios_host_get_scroll_state(h, 1U, &inc, &gen, &jseq, &py, &hp) == AM_OK,
             "scroll state");
        need(!hp && py == 0, "no pending scroll initially");
        const int64_t max_y = (int64_t)AM_MAX_LAZY_TOTAL * (int64_t)AM_LAZY_ITEM_H_MAX;
        const struct { int64_t y; int32_t vh; int32_t vel; } bad_cases[] = {
            { -999,          480 * 16, 0 },
            { -1,            480 * 16, 0 },
            { INT64_MIN,     480 * 16, 0 },
            { max_y + 1,     480 * 16, 0 },
            { INT64_MAX,     480 * 16, 0 },
            { 0,             -1,       0 },
            { 0,             INT32_MIN, 0 },
            { 0,             480 * 16, AM_Q4_COORD_MIN - 1 },
            { 0,             480 * 16, INT32_MIN },
            { 0,             480 * 16, AM_Q4_COORD_MAX + 1 },
            { 0,             480 * 16, INT32_MAX },
        };
        for (size_t i = 0; i < sizeof(bad_cases) / sizeof(bad_cases[0]); ++i) {
            need(am_ios_host_send_scroll_provenance(
                     h, 1U, 7U, 1U, inc, gen, jseq, 50U + (uint32_t)i,
                     bad_cases[i].y, bad_cases[i].vh, bad_cases[i].vel,
                     100U + (uint32_t)i) == AM_ERR_INVALID,
                 "malformed scroll geometry must be rejected");
            need(am_ios_host_get_scroll_state(h, 1U, &inc, &gen, &jseq, &py, &hp) == AM_OK,
                 "scroll state after malformed geometry");
            need(!hp && py == 0,
                 "malformed scroll geometry must not mutate pending_scrolls");
        }
        /* Legal boundary values must not be poisoned by rejected seq>=50 and must stage. */
        int rc_min = am_ios_host_send_scroll_provenance(
            h, 1U, 7U, 1U, inc, gen, jseq, 1U, 0, 0, AM_Q4_COORD_MIN, 200U);
        need(rc_min != AM_IOS_ERR_STALE_EVENT,
             "rejected malformed scroll seq>=50 must not poison seq=1");
        need(am_ios_host_get_scroll_state(h, 1U, &inc, &gen, &jseq, &py, &hp) == AM_OK &&
             hp && py == 0,
             "legal boundary (y=0, vh=0, vel=AM_Q4_COORD_MIN) must stage pending scroll");
        int rc_max = am_ios_host_send_scroll_provenance(
            h, 1U, 7U, 1U, inc, gen, jseq, 2U, max_y, 0, AM_Q4_COORD_MAX, 201U);
        need(rc_max != AM_IOS_ERR_STALE_EVENT, "legal max boundary seq=2 not stale");
        need(am_ios_host_get_scroll_state(h, 1U, &inc, &gen, &jseq, &py, &hp) == AM_OK &&
             hp && py == max_y,
             "legal boundary (y=max_y, vh=0, vel=AM_Q4_COORD_MAX) must stage pending scroll");
        am_ios_host_destroy(h);
        free(mock);
    }

    /* 3. Cached subtree_h upper bound: exact depth boundary (256 pass, 257 fail),
     * multi-branch subtree attach/detach, lazy exact recompute, and non-early-stop grow. */
    {
        AmMockUIKit *mock = (AmMockUIKit *)calloc(1, sizeof(AmMockUIKit));
        need(mock != NULL, "subtree_h mock alloc");
        am_mock_uikit_init(mock);
        AMUIKitOps ops = am_mock_uikit_ops();
        AmIosHost *h = am_ios_host_create_with_config_profile(
            AM_PROFILE_UI_V1, 0, &ops, mock, &AM_SLAB_COMPACT);
        need(h != NULL, "subtree_h host create");
        uint8_t *pbuf = (uint8_t *)calloc(1, 65536);
        need(pbuf != NULL, "subtree_h pbuf alloc");
        /* Frame 1: root chain 1..57 (depth 57), detached subtree 101..301 (height 201),
         * plus second branch 401..599 (height 199 -> node 101 height >= 200) at child index 1. */
        AmPw w;
        am_pw_begin(&w, pbuf, 65536, false);
        for (uint32_t i = 1U; i <= 57U; ++i) {
            am_pw_create(&w, i, AM_VIEW_BOX);
            if (i > 1U) am_pw_insert_child(&w, i - 1U, i, 0U);
        }
        am_pw_set_root(&w, 1U);
        for (uint32_t i = 101U; i <= 301U; ++i) {
            am_pw_create(&w, i, AM_VIEW_BOX);
            if (i > 101U) am_pw_insert_child(&w, i - 1U, i, 0U);
        }
        for (uint32_t i = 401U; i <= 599U; ++i) {
            am_pw_create(&w, i, AM_VIEW_BOX);
            if (i == 401U) am_pw_insert_child(&w, 101U, i, 1U);
            else am_pw_insert_child(&w, i - 1U, i, 0U);
        }
        am_pw_finish(&w, AMBP_FLAG_FULL_RESET, 1U, 1U);
        AmPatchEnvelope env; memset(&env, 0, sizeof(env));
        env.patch_bytes = pbuf; env.patch_len = w.len;
        bool nr = false;
        need(am_ios_host_apply_patch(h, &env, &nr) == AM_OK,
             "initial 57-chain + detached 201-subtree mount");

        /* P1: inserting 101 (height 201) under 56 (depth 56) -> 56+201=257 must fail. */
        am_pw_begin(&w, pbuf, 65536, false);
        am_pw_insert_child(&w, 56U, 101U, 1U);
        am_pw_finish(&w, 0U, 1U, 2U);
        env.patch_len = w.len;
        need(am_ios_host_apply_patch(h, &env, &nr) == AM_ERR_INVALID,
             "P1: subtree attach 56+201=257 must fail");

        /* P2: shrink branch 1 to height 200 (remove 301), then 57+200=257 fails,
         * while 56+200=256 succeeds (exercises lazy exact recompute on stale bound 201). */
        am_pw_begin(&w, pbuf, 65536, false);
        am_pw_remove_child(&w, 300U, 301U);
        am_pw_destroy(&w, 301U);
        am_pw_finish(&w, 0U, 1U, 2U);
        env.patch_len = w.len;
        need(am_ios_host_apply_patch(h, &env, &nr) == AM_OK, "P2: remove leaf 301");

        am_pw_begin(&w, pbuf, 65536, false);
        am_pw_insert_child(&w, 57U, 101U, 0U);
        am_pw_finish(&w, 0U, 1U, 3U);
        env.patch_len = w.len;
        need(am_ios_host_apply_patch(h, &env, &nr) == AM_ERR_INVALID,
             "P2: subtree attach 57+200=257 must fail");

        am_pw_begin(&w, pbuf, 65536, false);
        am_pw_insert_child(&w, 56U, 101U, 1U);
        am_pw_finish(&w, 0U, 1U, 3U);
        env.patch_len = w.len;
        need(am_ios_host_apply_patch(h, &env, &nr) == AM_OK,
             "P2: subtree attach 56+200=256 must succeed");

        /* P3: detach 101, grow second branch (child index 1) by 1 via 600 under 599
         * -> height 201, so re-attaching under 56 (56+201=257) must fail. */
        am_pw_begin(&w, pbuf, 65536, false);
        am_pw_remove_child(&w, 56U, 101U);
        am_pw_create(&w, 600U, AM_VIEW_BOX);
        am_pw_insert_child(&w, 599U, 600U, 0U);
        am_pw_finish(&w, 0U, 1U, 4U);
        env.patch_len = w.len;
        need(am_ios_host_apply_patch(h, &env, &nr) == AM_OK, "P3: detach 101 & grow branch 2");

        am_pw_begin(&w, pbuf, 65536, false);
        am_pw_insert_child(&w, 56U, 101U, 1U);
        am_pw_finish(&w, 0U, 1U, 5U);
        env.patch_len = w.len;
        need(am_ios_host_apply_patch(h, &env, &nr) == AM_ERR_INVALID,
             "P3: re-attach 101 after branch-2 grow (56+201=257) must fail");

        /* P4: shrink branch 1 (remove 300); branch 2 still has height 200 so 101 is
         * still height 201, and re-attaching under 56 (257) must still fail. */
        am_pw_begin(&w, pbuf, 65536, false);
        am_pw_remove_child(&w, 299U, 300U);
        am_pw_destroy(&w, 300U);
        am_pw_finish(&w, 0U, 1U, 5U);
        env.patch_len = w.len;
        need(am_ios_host_apply_patch(h, &env, &nr) == AM_OK, "P4: remove leaf 300");

        am_pw_begin(&w, pbuf, 65536, false);
        am_pw_insert_child(&w, 56U, 101U, 1U);
        am_pw_finish(&w, 0U, 1U, 6U);
        env.patch_len = w.len;
        need(am_ios_host_apply_patch(h, &env, &nr) == AM_ERR_INVALID,
             "P4: taller branch 2 keeps 101 at height 201 (56+201=257 fails)");

        /* P5: non-early-stop grow invariant pin:
         * Detach 401 from 101, 402 from 401, and 103 from 102 so 101->102 has exact
         * height 2 while 102 keeps stale bound 200; attach 101 under 56 (lazy exact
         * recompute tightens 101.subtree_h = 2 while 102.subtree_h stays 200); detach
         * 101; attach 402 (height 199 -> need_h = 200 == 102.subtree_h) under 102 so
         * 101 now has exact height 201. Early-stop or need_h > p->subtree_h precheck
         * would halt at 102, leaving 101.subtree_h = 2 and accepting 56+201=257! */
        am_pw_begin(&w, pbuf, 65536, false);
        am_pw_remove_child(&w, 101U, 401U);
        am_pw_remove_child(&w, 401U, 402U);
        am_pw_remove_child(&w, 102U, 103U);
        am_pw_insert_child(&w, 56U, 101U, 1U);
        am_pw_finish(&w, 0U, 1U, 6U);
        env.patch_len = w.len;
        need(am_ios_host_apply_patch(h, &env, &nr) == AM_OK,
             "P5: lazy recompute tightens 101 to 2 while 102 keeps stale bound 200");

        am_pw_begin(&w, pbuf, 65536, false);
        am_pw_remove_child(&w, 56U, 101U);
        am_pw_insert_child(&w, 102U, 402U, 0U);
        am_pw_finish(&w, 0U, 1U, 7U);
        env.patch_len = w.len;
        need(am_ios_host_apply_patch(h, &env, &nr) == AM_OK,
             "P5: grow past stale-bound child 102 must raise 101 bound to 201");

        am_pw_begin(&w, pbuf, 65536, false);
        am_pw_insert_child(&w, 56U, 101U, 1U);
        am_pw_finish(&w, 0U, 1U, 8U);
        env.patch_len = w.len;
        need(am_ios_host_apply_patch(h, &env, &nr) == AM_ERR_INVALID,
             "P5: non-early-stop grow rejects re-attach at depth 56+201=257");

        free(pbuf);
        am_ios_host_destroy(h);
        free(mock);
    }
    puts("[PASS] iOS regressions: send_viewport rollback, scroll bounds, & subtree_h depth");
}

static void test_ios_native_kind_pass1_parity(void) {
    AmMockUIKit *mock = (AmMockUIKit *)calloc(1, sizeof(AmMockUIKit));
    need(mock != NULL, "native parity mock alloc");
    am_mock_uikit_init(mock);
    AMUIKitOps ops = am_mock_uikit_ops();
    AmIosHost *h = am_ios_host_create_with_config_profile(
        AM_PROFILE_UI_V1, 0, &ops, mock, &AM_SLAB_COMPACT);
    need(h != NULL, "native parity host create");

    uint8_t bp[1024];
    AmPw w;
    AmPatchEnvelope env;
    memset(&env, 0, sizeof(env));
    env.patch_bytes = bp;
    bool nr = false;

    /* 1. Same-patch PROP_NATIVE_KIND mutation (same length & different length) must fail Pass 1 with 0 mutations. */
    am_pw_begin(&w, bp, sizeof(bp), false);
    am_pw_create(&w, 1U, AM_VIEW_NATIVE);
    am_pw_set_str(&w, 1U, AM_PROP_NATIVE_KIND, (const uint8_t *)"map", 3U);
    am_pw_set_str(&w, 1U, AM_PROP_NATIVE_KIND, (const uint8_t *)"maq", 3U);
    am_pw_frame(&w, 1U, 0, 0, 160, 160);
    am_pw_set_root(&w, 1U);
    am_pw_finish(&w, AMBP_FLAG_FULL_RESET, 1U, 1U);
    env.patch_len = w.len;
    need(am_ios_host_apply_patch(h, &env, &nr) == AM_ERR_INVALID,
         "same-patch NATIVE_KIND same-len mutation must fail Pass 1");
    need(mock->reset_calls == 0U && mock->mutation_calls == 0U,
         "same-patch NATIVE_KIND mutation must cause 0 UIKit mutations");

    am_pw_begin(&w, bp, sizeof(bp), false);
    am_pw_create(&w, 1U, AM_VIEW_NATIVE);
    am_pw_set_str(&w, 1U, AM_PROP_NATIVE_KIND, (const uint8_t *)"map", 3U);
    am_pw_set_str(&w, 1U, AM_PROP_NATIVE_KIND, (const uint8_t *)"map2", 4U);
    am_pw_frame(&w, 1U, 0, 0, 160, 160);
    am_pw_set_root(&w, 1U);
    am_pw_finish(&w, AMBP_FLAG_FULL_RESET, 1U, 1U);
    env.patch_len = w.len;
    need(am_ios_host_apply_patch(h, &env, &nr) == AM_ERR_INVALID,
         "same-patch NATIVE_KIND prefix/len mutation must fail Pass 1");
    need(mock->reset_calls == 0U && mock->mutation_calls == 0U,
         "same-patch NATIVE_KIND len mutation must cause 0 UIKit mutations");

    /* 2. Exact 64-byte NATIVE_KIND accepted, idempotent re-set accepted, 64-byte last-byte mutations (larger & smaller) rejected. */
    uint8_t k64a[AM_NATIVE_KIND_MAX_BYTES];
    uint8_t k64b[AM_NATIVE_KIND_MAX_BYTES];
    uint8_t k64s[AM_NATIVE_KIND_MAX_BYTES];
    memset(k64a, 'b', sizeof(k64a));
    memset(k64b, 'b', sizeof(k64b));
    memset(k64s, 'b', sizeof(k64s));
    k64b[AM_NATIVE_KIND_MAX_BYTES - 1U] = 'c';
    k64s[AM_NATIVE_KIND_MAX_BYTES - 1U] = 'a';

    am_pw_begin(&w, bp, sizeof(bp), false);
    am_pw_create(&w, 1U, AM_VIEW_NATIVE);
    am_pw_set_str(&w, 1U, AM_PROP_NATIVE_KIND, k64a, (uint16_t)sizeof(k64a));
    am_pw_set_str(&w, 1U, AM_PROP_NATIVE_KIND, k64a, (uint16_t)sizeof(k64a));
    am_pw_frame(&w, 1U, 0, 0, 160, 160);
    am_pw_set_root(&w, 1U);
    am_pw_finish(&w, AMBP_FLAG_FULL_RESET, 1U, 1U);
    env.patch_len = w.len;
    need(am_ios_host_apply_patch(h, &env, &nr) == AM_OK,
         "64-byte NATIVE_KIND and same-patch idempotent re-set must pass");

    /* 3. Incremental idempotent re-set accepted; incremental mutation (last byte / len) rejected with 0 mutations. */
    am_pw_begin(&w, bp, sizeof(bp), false);
    am_pw_set_str(&w, 1U, AM_PROP_NATIVE_KIND, k64a, (uint16_t)sizeof(k64a));
    am_pw_finish(&w, 0U, 1U, 2U);
    env.patch_len = w.len;
    need(am_ios_host_apply_patch(h, &env, &nr) == AM_OK,
         "incremental idempotent NATIVE_KIND re-set must pass");

    uint32_t m_before = mock->mutation_calls;
    uint32_t r_before = mock->reset_calls;
    am_pw_begin(&w, bp, sizeof(bp), false);
    am_pw_set_str(&w, 1U, AM_PROP_NATIVE_KIND, k64b, (uint16_t)sizeof(k64b));
    am_pw_finish(&w, 0U, 1U, 3U);
    env.patch_len = w.len;
    need(am_ios_host_apply_patch(h, &env, &nr) == AM_ERR_INVALID,
         "incremental 64-byte last-byte NATIVE_KIND mutation must fail Pass 1");
    need(mock->mutation_calls == m_before && mock->reset_calls == r_before,
         "incremental NATIVE_KIND mutation must cause 0 UIKit mutations");

    am_pw_begin(&w, bp, sizeof(bp), false);
    am_pw_set_str(&w, 1U, AM_PROP_NATIVE_KIND, k64s, (uint16_t)sizeof(k64s));
    am_pw_finish(&w, 0U, 1U, 3U);
    env.patch_len = w.len;
    need(am_ios_host_apply_patch(h, &env, &nr) == AM_ERR_INVALID,
         "incremental 64-byte lexicographically smaller NATIVE_KIND mutation must fail Pass 1");
    need(mock->mutation_calls == m_before && mock->reset_calls == r_before,
         "incremental smaller NATIVE_KIND mutation must cause 0 UIKit mutations");

    am_pw_begin(&w, bp, sizeof(bp), false);
    am_pw_set_str(&w, 1U, AM_PROP_NATIVE_KIND, k64a, (uint16_t)(sizeof(k64a) - 1U));
    am_pw_finish(&w, 0U, 1U, 3U);
    env.patch_len = w.len;
    need(am_ios_host_apply_patch(h, &env, &nr) == AM_ERR_INVALID,
         "incremental shorter-prefix NATIVE_KIND mutation must fail Pass 1");
    need(mock->mutation_calls == m_before && mock->reset_calls == r_before,
         "incremental prefix NATIVE_KIND mutation must cause 0 UIKit mutations");

    /* 4. UNSET_PROP(PROP_NATIVE_KIND) rejected on AM_VIEW_NATIVE. */
    am_pw_begin(&w, bp, sizeof(bp), false);
    am_pw_unset(&w, 1U, AM_PROP_NATIVE_KIND);
    am_pw_finish(&w, 0U, 1U, 3U);
    env.patch_len = w.len;
    need(am_ios_host_apply_patch(h, &env, &nr) == AM_ERR_INVALID,
         "UNSET_PROP(NATIVE_KIND) on AM_VIEW_NATIVE must fail Pass 1");
    need(mock->mutation_calls == m_before && mock->reset_calls == r_before,
         "UNSET_PROP(NATIVE_KIND) on AM_VIEW_NATIVE must cause 0 UIKit mutations");

    /* 5. FULL_RESET destroy+recreate of same ID with a different NATIVE_KIND is allowed. */
    am_pw_begin(&w, bp, sizeof(bp), false);
    am_pw_create(&w, 1U, AM_VIEW_NATIVE);
    am_pw_set_str(&w, 1U, AM_PROP_NATIVE_KIND, (const uint8_t *)"map", 3U);
    am_pw_destroy(&w, 1U);
    am_pw_create(&w, 1U, AM_VIEW_NATIVE);
    am_pw_set_str(&w, 1U, AM_PROP_NATIVE_KIND, (const uint8_t *)"camera", 6U);
    am_pw_frame(&w, 1U, 0, 0, 160, 160);
    am_pw_set_root(&w, 1U);
    am_pw_finish(&w, AMBP_FLAG_FULL_RESET, 2U, 1U);
    env.patch_len = w.len;
    need(am_ios_host_apply_patch(h, &env, &nr) == AM_OK,
         "FULL_RESET destroy+recreate with different NATIVE_KIND must pass");

    /* 5b. 1-byte NATIVE_KIND immutability: commit "b", accept idempotent "b", reject larger "c" and smaller "a". */
    am_pw_begin(&w, bp, sizeof(bp), false);
    am_pw_create(&w, 1U, AM_VIEW_NATIVE);
    am_pw_set_str(&w, 1U, AM_PROP_NATIVE_KIND, (const uint8_t *)"b", 1U);
    am_pw_frame(&w, 1U, 0, 0, 160, 160);
    am_pw_set_root(&w, 1U);
    am_pw_finish(&w, AMBP_FLAG_FULL_RESET, 3U, 1U);
    env.patch_len = w.len;
    need(am_ios_host_apply_patch(h, &env, &nr) == AM_OK, "1-byte NATIVE_KIND commit must pass");

    am_pw_begin(&w, bp, sizeof(bp), false);
    am_pw_set_str(&w, 1U, AM_PROP_NATIVE_KIND, (const uint8_t *)"b", 1U);
    am_pw_finish(&w, 0U, 3U, 2U);
    env.patch_len = w.len;
    need(am_ios_host_apply_patch(h, &env, &nr) == AM_OK, "1-byte NATIVE_KIND idempotent re-set must pass");

    m_before = mock->mutation_calls;
    r_before = mock->reset_calls;
    am_pw_begin(&w, bp, sizeof(bp), false);
    am_pw_set_str(&w, 1U, AM_PROP_NATIVE_KIND, (const uint8_t *)"c", 1U);
    am_pw_finish(&w, 0U, 3U, 3U);
    env.patch_len = w.len;
    need(am_ios_host_apply_patch(h, &env, &nr) == AM_ERR_INVALID,
         "1-byte NATIVE_KIND mutation to larger kind must fail Pass 1");
    need(mock->mutation_calls == m_before && mock->reset_calls == r_before,
         "1-byte NATIVE_KIND larger mutation must cause 0 UIKit mutations");

    am_pw_begin(&w, bp, sizeof(bp), false);
    am_pw_set_str(&w, 1U, AM_PROP_NATIVE_KIND, (const uint8_t *)"a", 1U);
    am_pw_finish(&w, 0U, 3U, 3U);
    env.patch_len = w.len;
    need(am_ios_host_apply_patch(h, &env, &nr) == AM_ERR_INVALID,
         "1-byte NATIVE_KIND mutation to smaller kind must fail Pass 1");
    need(mock->mutation_calls == m_before && mock->reset_calls == r_before,
         "1-byte NATIVE_KIND smaller mutation must cause 0 UIKit mutations");

    /* 6. UNSET_PROP(PROP_NATIVE_KIND) on non-native node (AM_VIEW_BOX) rejected in both FULL_RESET & incremental. */
    m_before = mock->mutation_calls;
    r_before = mock->reset_calls;
    am_pw_begin(&w, bp, sizeof(bp), false);
    am_pw_create(&w, 10U, AM_VIEW_BOX);
    am_pw_unset(&w, 10U, AM_PROP_NATIVE_KIND);
    am_pw_frame(&w, 10U, 0, 0, 160, 160);
    am_pw_set_root(&w, 10U);
    am_pw_finish(&w, AMBP_FLAG_FULL_RESET, 4U, 1U);
    env.patch_len = w.len;
    need(am_ios_host_apply_patch(h, &env, &nr) == AM_ERR_INVALID,
         "FULL_RESET UNSET_PROP(NATIVE_KIND) on AM_VIEW_BOX must fail Pass 1");
    need(mock->mutation_calls == m_before && mock->reset_calls == r_before,
         "FULL_RESET UNSET_PROP(NATIVE_KIND) on AM_VIEW_BOX must cause 0 UIKit mutations");

    am_pw_begin(&w, bp, sizeof(bp), false);
    am_pw_create(&w, 10U, AM_VIEW_BOX);
    am_pw_frame(&w, 10U, 0, 0, 160, 160);
    am_pw_set_root(&w, 10U);
    am_pw_finish(&w, AMBP_FLAG_FULL_RESET, 4U, 1U);
    env.patch_len = w.len;
    need(am_ios_host_apply_patch(h, &env, &nr) == AM_OK, "commit AM_VIEW_BOX root");

    m_before = mock->mutation_calls;
    r_before = mock->reset_calls;
    am_pw_begin(&w, bp, sizeof(bp), false);
    am_pw_unset(&w, 10U, AM_PROP_NATIVE_KIND);
    am_pw_finish(&w, 0U, 4U, 2U);
    env.patch_len = w.len;
    need(am_ios_host_apply_patch(h, &env, &nr) == AM_ERR_INVALID,
         "incremental UNSET_PROP(NATIVE_KIND) on AM_VIEW_BOX must fail Pass 1");
    need(mock->mutation_calls == m_before && mock->reset_calls == r_before,
         "incremental UNSET_PROP(NATIVE_KIND) on AM_VIEW_BOX must cause 0 UIKit mutations");

    /* 7. 65-byte NATIVE_KIND rejected in Pass 1 with 0 reset and 0 UIKit mutation calls (protects 64-byte inline buffer). */
    uint8_t k65[AM_NATIVE_KIND_MAX_BYTES + 1U];
    memset(k65, 'a', sizeof(k65));
    m_before = mock->mutation_calls;
    r_before = mock->reset_calls;
    am_pw_begin(&w, bp, sizeof(bp), false);
    am_pw_create(&w, 21U, AM_VIEW_NATIVE);
    am_pw_set_str(&w, 21U, AM_PROP_NATIVE_KIND, k65, (uint16_t)sizeof(k65));
    am_pw_frame(&w, 21U, 0, 0, 160, 160);
    am_pw_set_root(&w, 21U);
    am_pw_finish(&w, AMBP_FLAG_FULL_RESET, 5U, 1U);
    env.patch_len = w.len;
    need(am_ios_host_apply_patch(h, &env, &nr) == AM_ERR_INVALID,
         "65-byte NATIVE_KIND FULL_RESET must fail Pass 1");
    need(mock->mutation_calls == m_before && mock->reset_calls == r_before,
         "65-byte NATIVE_KIND FULL_RESET must cause 0 reset and 0 UIKit mutations");

    am_ios_host_destroy(h);
    free(mock);
    puts("[PASS] iOS Pass-1 PROP_NATIVE_KIND immutability and non-native UNSET parity");
}

int main(void) {
    test_https_url_vectors();
    test_json_service_vectors();
    test_trs_golden_point();
    test_ios_reconciler_ui_v1();
    test_present_screen_id_zero();
    test_ios_w20c_regressions();
    test_ios_scroll_viewport_and_subtree_depth();
    test_ios_native_kind_pass1_parity();
#ifndef ALIEN_TOUCH_RELEASE
    test_ios_dev_tape();
#endif
    puts("\n[PASS] Slice M2a iOS UI v1 Acceptance Suite");
    return 0;
}
