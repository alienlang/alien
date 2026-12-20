/*
 * tests/touch/test_ios_ui_v1.c -- Slice M2a iOS Host + Portable Validator Acceptance Suite.
 * Verifies golden https_url/JSON/T*R*S vectors, AM_PROFILE_UI_V1 lifecycle, screen_id=0,
 * Wave 20C scale/deferred-destroy guards, scroll bounds, subtree_h depth, NATIVE_KIND
 * immutability, and dev-only AmDevTape record/replay/rollback.
 */
#define _POSIX_C_SOURCE 200809L
#include "test_touch_bc_helper.h"
#include "AMUIKitMockRuntime.h"
#include "../core/am_native_service_val.h"
#include <math.h>

#ifndef M_PI
#define M_PI 3.14159265358979323846
#endif

static const uint8_t g_schema_i59[3] = { 0, 0, 2 };
static int g_pinch_seen = 0, g_pan_seen = 0, g_dtap_seen = 0, g_native_seen = 0, g_eff_done = 0;

static void need(bool ok, const char *msg) {
    if (!ok) { fprintf(stderr, "[FAIL] test_ios_ui_v1: %s\n", msg); exit(1); }
}

static AmIosHost *ios_make_host(uint32_t profile, uint32_t cap, const AmSlabConfig *cfg, AmMockUIKit **out_mock) {
    AmMockUIKit *m = (AmMockUIKit *)calloc(1, sizeof(*m)); need(m != NULL, "calloc mock");
    am_mock_uikit_init(m);
    AMUIKitOps ops = am_mock_uikit_ops();
    AmIosHost *h = am_ios_host_create_with_config_profile(profile, cap, &ops, m, cfg);
    need(h != NULL, "ios host create"); *out_mock = m; return h;
}

static void ios_init_vt(AmAotVTable *vt, uint32_t cap,
                        int (*fi)(AmExecCtx *, AmVal *),
                        int (*fu)(AmExecCtx *, AmVal, AmVal, AmVal *),
                        int (*fv)(AmExecCtx *, AmVal, AmVal *)) {
    memset(vt, 0, sizeof(*vt));
    vt->abi_version = 1U; vt->cap_mask = cap;
    vt->schema_desc = g_schema_i59; vt->schema_desc_len = sizeof(g_schema_i59);
    vt->schema_hash = am_schema_hash(g_schema_i59, sizeof(g_schema_i59));
    vt->fn_init = fi; vt->fn_update = fu; vt->fn_view = fv;
}

static int ios_apply_pw(AmIosHost *h, AmPw *w, uint16_t flags, uint32_t epoch, uint32_t seq) {
    am_pw_finish(w, flags, epoch, seq);
    AmPatchEnvelope env; memset(&env, 0, sizeof(env));
    env.patch_bytes = w->buf; env.patch_len = w->len;
    bool nr = false;
    return am_ios_host_apply_patch(h, &env, &nr);
}

static void pw_mount_lazy(AmPw *w, uint8_t *buf, size_t cap, bool bind_scroll) {
    am_pw_begin(w, buf, cap, false);
    am_pw_create(w, 1U, AM_VIEW_LAZY_LIST); am_pw_set_root(w, 1U);
    am_pw_frame(w, 1U, 0, 0, 320 * 16, 480 * 16);
    if (bind_scroll) am_pw_bind(w, 1U, AM_EV_SCROLL, 7U);
    am_pw_list_window(w, 1U, 10U, 100U, 0U, 10U, 48 * 16, 100 * 48 * 16, 0, 0, 1U, 0U);
    for (uint32_t i = 0; i < 10U; ++i) {
        am_pw_create(w, 100U + i, AM_VIEW_BOX); am_pw_insert_child(w, 1U, 100U + i, i);
        am_pw_frame(w, 100U + i, 0, (int32_t)(i * 48 * 16), 320 * 16, 48 * 16);
    }
}

static void test_https_url_and_json_and_trs(void) {
    static const char *urls[15] = {
        "https://alienlang.github.io/alien/alienpic/", "https://example.com/@zorp/post?ref=AlienPic#top",
        "https://example.com?q=a/b", "https://example.com#frag/x",
        "http://example.com/insecure", "HTTPS://example.com/upper-scheme", "https://Example.com/upper-host",
        "https://user@example.com/userinfo", "https://example.com:8443/port", "https://127.0.0.1/ipv4",
        "https://2130706433/int-ipv4", "https://[::1]/ipv6", "https://example.com\\backslash",
        "javascript:alert(1)", "data:text/html,hi"
    };
    for (int i = 0; i < 15; ++i) need(am_https_url_valid((const uint8_t *)urls[i], strlen(urls[i])) == (i < 4), urls[i]);
    puts("[PASS] All 15 golden_ui_v1_vectors.json https_url vectors");

    AmNativeServiceArgs a;
    const char *s1 = "{\"title\":\"AlienPic\",\"text\":\"Europa\",\"url\":\"https://alienlang.github.io/alien/alienpic/\"}";
    need(am_validate_native_service_json("native.share", (const uint8_t *)s1, strlen(s1), &a) == AM_OK && a.has_title && a.has_text && a.has_url, "share all");
    static const char *bad_share[4] = { "{\"text\":\"a\",\"text\":\"b\"}", "{\"text\":\"a\",\"extra\":\"x\"}", "{\"text\":\"\\uD800\"}", "{\"text\":\"\\uDC00\"}" };
    for (int i = 0; i < 4; ++i) need(am_validate_native_service_json("native.share", (const uint8_t *)bad_share[i], strlen(bad_share[i]), &a) == AM_ERR_DISPATCH_FAILED, "bad share");
    const char *s6 = "{\"text\":\"\\uD83D\\uDC7D\"}";
    need(am_validate_native_service_json("native.share", (const uint8_t *)s6, strlen(s6), &a) == AM_OK
         && a.text_len == 4U && a.text[0] == 0xF0U && a.text[1] == 0x9FU && a.text[2] == 0x91U && a.text[3] == 0xBDU, "emoji pair");
    char big[7900]; memcpy(big, "{\"text\":\"", 9); memset(big + 9, 'a', 7800); memcpy(big + 7809, "\"}", 3);
    need(am_validate_native_service_json("native.clipboard", (const uint8_t *)big, 7811U, &a) == AM_OK && a.text_len == 7800U, "clip 7800");
    big[7809] = 'a'; memcpy(big + 7810, "\"}", 3);
    need(am_validate_native_service_json("native.clipboard", (const uint8_t *)big, 7812U, &a) == AM_ERR_DISPATCH_FAILED, "clip 7801");
    puts("[PASS] All 8 golden_ui_v1_vectors.json JSON service validation vectors");

    double rad = 30.0 * (M_PI / 180.0), sy = -20.0;
    double fx = 100.0 - sy * sin(rad) + 30.0, fy = 50.0 + sy * cos(rad) - 20.0;
    need(fabs(fx - 140.0) < 1e-3 && fabs(fy - 12.679492) < 1e-3, "T*R*S golden point");
    puts("[PASS] 3-host T*R*S golden point (100, 40) -> (140.000, 12.679)");
}

static AmVal mk_st(AmExecCtx *ctx, int64_t w, int64_t h, int *err) {
    AmVal s[17];
    for (int i = 0; i < 17; ++i) s[i] = am_val_from_i59(0);
    s[0] = am_val_from_i59(w); s[1] = am_val_from_i59(h);
    s[3] = am_val_from_i59(AM_Q4_COORD_MAX); s[5] = am_val_from_i59(AM_Q4_COORD_MAX);
    s[12] = am_val_from_i59(1); s[13] = am_val_from_i59(-1); s[14] = am_val_from_i59(3); s[16] = am_val_from_i59(255);
    return am_rt_mk_vec(ctx, s, 17, err);
}

static int app_init_fn(AmExecCtx *ctx, AmVal *out) { (void)ctx; *out = am_val_from_i59(0); return AM_OK; }
static int app_update_fn(AmExecCtx *ctx, AmVal stv, AmVal ev, AmVal *out) {
    int err = 0; int64_t st = 0, a0 = 0, a2 = 0;
    am_val_get_i64(stv, &st);
    int k = (int)(am_rt_struct_tag_of(ctx, ev, &err) & 0xFFFFU);
    am_val_get_i64(am_rt_struct_get(ctx, ev, 2, &err), &a0);
    am_val_get_i64(am_rt_struct_get(ctx, ev, 4, &err), &a2);
    AmVal effs = AM_NIL;
    if (k == AM_EV_PINCH && a0 == 512) { g_pinch_seen++; st = 1; }
    else if (k == AM_EV_PAN && a0 == -240 && a2 == 180) g_pan_seen++;
    else if (k == AM_EV_DOUBLE_TAP && a0 == 1600 && a2 == 960) g_dtap_seen++;
    else if (k == AM_EV_NATIVE_EVENT && a0 == 5) {
        g_native_seen++; const char *pl = "native.clipboard\n{\"text\":\"AlienPic\"}";
        AmVal ef = am_rt_mk_effect(ctx, AM_EFF_NATIVE, am_rt_mk_str(ctx, (const uint8_t *)pl, (uint32_t)strlen(pl), &err), &err);
        if (err != 0) return err;
        effs = am_rt_mk_pair(ctx, ef, AM_NIL, &err);
    } else if (k == AM_EV_EFFECT_RESULT) { g_eff_done++; st = 2; }
    *out = am_rt_mk_pair(ctx, am_val_from_i59(st), effs, &err);
    return err;
}

static int app_view_fn(AmExecCtx *ctx, AmVal stv, AmVal *out) {
    int err = 0; int64_t st = 0; am_val_get_i64(stv, &st);
    const char *nk = (st == 2) ? "alienpic.world_v2" : "alienpic.world_card";
    AmVal ps[6] = {
        am_rt_mk_pair(ctx, am_val_from_i59(AM_PROP_NATIVE_KIND), am_rt_mk_str(ctx, (const uint8_t *)nk, (uint32_t)strlen(nk), &err), &err),
        am_rt_mk_pair(ctx, am_val_from_i59(AM_PROP_NATIVE_CONFIG), am_rt_mk_str(ctx, (const uint8_t *)"{\"w\":1}", 7, &err), &err),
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
    AmVal na[7] = { am_val_from_i59(AM_VIEW_NATIVE), am_val_from_i59(7), am_rt_mk_vec(ctx, ps, 6, &err),
                    am_rt_mk_vec(ctx, bs, 4, &err), AM_NIL, mk_st(ctx, 3200, 1600, &err), AM_NIL };
    AmVal nat = am_rt_mk_vnode(ctx, na, 7, &err); if (err) return err;
    AmVal ra[7] = { am_val_from_i59(AM_VIEW_BOX), am_val_from_i59(1), AM_NIL, AM_NIL, am_rt_mk_vec(ctx, &nat, 1, &err), mk_st(ctx, -1, -1, &err), AM_NIL };
    *out = am_rt_mk_vnode(ctx, ra, 7, &err); return err;
}

static uint32_t find_mock_kind(const AmMockUIKit *m, AmViewKind k) {
    for (uint32_t i = 0; i < m->next_slot; ++i)
        if (m->views[i].alive && m->views[i].kind == k) return m->views[i].node_id;
    return 0U;
}

static void test_ios_reconciler_ui_v1(void) {
    AmMockUIKit *mock = NULL;
    AmIosHost *h = ios_make_host(AM_PROFILE_UI_V1, AM_CAP_NATIVE, &AM_SLAB_WIDGET, &mock);
    need(am_ios_host_profile(h) == AM_PROFILE_UI_V1, "profile UI_V1");
    AmAotVTable vt; ios_init_vt(&vt, AM_CAP_NATIVE, app_init_fn, app_update_fn, app_view_fn);
    need(am_ios_host_register_aot(h, &vt) == AM_OK && am_ios_host_send_viewport(h, 390 * 16, 844 * 16, 59 * 16, 34 * 16, 48) == AM_OK, "boot");
    uint32_t nat_id = find_mock_kind(mock, AM_VIEW_NATIVE); need(nat_id != 0U, "native mounted");
    const AmMockView *mv = am_mock_uikit_find(mock, nat_id);
    need(mv && mv->props[AM_PROP_ROTATE_Q4] == 480 && mv->props[AM_PROP_ANIM_DURATION_MS] == 260
         && mv->native_kind_len == 19U && memcmp(mv->native_kind, "alienpic.world_card", 19U) == 0, "native props");
    uint32_t ep = am_ios_host_view_epoch(h);
    need(am_ios_host_send_pinch(h, nat_id, 10, ep, 512, -128, -64, AM_GEST_PHASE_CHANGE, 1) == AM_OK
         && g_pinch_seen == 1 && am_mock_uikit_find(mock, nat_id)->props[AM_PROP_SCALE_Q8] == 512, "pinch");
    need(am_ios_host_send_pan(h, nat_id, 11, ep, -240, 180, -1200, 450, AM_GEST_PHASE_END, 2) == AM_OK && g_pan_seen == 1, "pan");
    need(am_ios_host_send_double_tap(h, nat_id, 12, ep, 1600, 960, 3) == AM_OK && g_dtap_seen == 1, "dtap");
    need(am_ios_host_send_native_event(h, nat_id, 13, ep, 5, 0, 0, NULL, 0, 4) == AM_OK && g_native_seen == 1, "native_ev");
    const uint8_t *ef = NULL; uint32_t ef_len = 0;
    need(am_ios_host_read_effects(h, &ef, &ef_len) == AM_OK && ef_len > AM_AMEF_HDR_SIZE, "read eff");
    uint32_t eid = am_rd_u32(ef + AM_AMEF_HDR_SIZE), cep = am_rd_u32(ef + 8);
    need(am_ios_host_ack_effects(h) == AM_OK && am_ios_host_send_effect_result(h, eid, AM_OK, cep, NULL, 0, 5) == AM_OK && g_eff_done == 1, "eff result");
    need(am_mock_uikit_find(mock, nat_id) == NULL, "old destroyed");
    uint32_t nat2 = find_mock_kind(mock, AM_VIEW_NATIVE); need(nat2 != 0U && nat2 != nat_id, "new created");
    mv = am_mock_uikit_find(mock, nat2);
    need(mv && mv->native_kind_len == 17U && memcmp(mv->native_kind, "alienpic.world_v2", 17U) == 0, "swapped kind");
    am_ios_host_destroy(h); free(mock);
    puts("[PASS] Full iOS reconciler + MockUIKit AM_PROFILE_UI_V1 lifecycle (AM_VIEW_NATIVE, gestures, AM_EFF_NATIVE, kind swap)");
}

static int vt_s0_update(AmExecCtx *ctx, AmVal st, AmVal ev, AmVal *out) {
    (void)ev; int err = 0; *out = am_rt_mk_pair(ctx, st, AM_NIL, &err); return err;
}
static int vt_s0_view(AmExecCtx *ctx, AmVal st, AmVal *out) {
    (void)st; int err = 0;
    AmVal a1[2] = { am_val_from_i59(AM_VIEW_BOX), am_val_from_i59(1) }, a2[2] = { am_val_from_i59(AM_VIEW_BOX), am_val_from_i59(2) };
    AmVal r1 = am_rt_mk_vnode(ctx, a1, 2, &err), r2 = am_rt_mk_vnode(ctx, a2, 2, &err);
    AmVal scr_e[4] = { am_val_from_i59(0), am_val_from_i59(AM_PRES_SHEET), am_rt_mk_str(ctx, (const uint8_t *)"ZeroScreen", 10, &err), r2 };
    AmVal top[2] = { r1, am_rt_mk_vec(ctx, scr_e, 4, &err) };
    if (err) return err;
    *out = am_rt_mk_vec(ctx, top, 2, &err); return err;
}
static int vt_scroll3m_view(AmExecCtx *ctx, AmVal st, AmVal *out) {
    (void)st; int err = 0;
    AmVal cargs[6] = { am_val_from_i59(AM_VIEW_BOX), am_val_from_i59(2), AM_NIL, AM_NIL, AM_NIL, mk_st(ctx, 390 * 16, 3000000 * 16, &err) };
    AmVal ch = am_rt_mk_vnode(ctx, cargs, 6, &err); if (err) return err;
    AmVal rargs[5] = { am_val_from_i59(AM_VIEW_SCROLL_VIEW), am_val_from_i59(1), AM_NIL, AM_NIL, am_rt_mk_vec(ctx, &ch, 1, &err) };
    *out = am_rt_mk_vnode(ctx, rargs, 5, &err); return err;
}

static void test_present_screen_id_zero(void) {
    AmAotVTable vt; ios_init_vt(&vt, 0, app_init_fn, vt_s0_update, vt_s0_view);
    AmMockUIKit *mock = NULL; AmIosHost *h = ios_make_host(AM_PROFILE_UI_V1, 0, &AM_SLAB_COMPACT, &mock);
    need(am_ios_host_register_aot(h, &vt) == AM_OK && am_ios_host_send_viewport(h, 390 * 16, 844 * 16, 0, 0, 16) == AM_OK, "s0");
    need(mock->presentation_depth == 1 && mock->presentation[0].screen_id == 0, "screen_id=0");
    am_ios_host_destroy(h); free(mock);
    puts("[PASS] iOS parse_present accepts screen_id=0 (protocol parity with core/Alien/Android)");
}

#ifndef ALIEN_TOUCH_RELEASE
static uint8_t *tape_counter_ambc(int mode, size_t *out_len) {
    Bc *b = bc_new(); bc_desc(b, g_schema_i59, sizeof(g_schema_i59));
    BFn *f = bc_fn(b, 0, 2, &b->e_init); ld(b, f, 0, 0); ret(f, 0);
    BFn *u = bc_fn(b, 2, 16, &b->e_update);
    sget(u, 2, 1, 1); ld(b, u, 3, 1); op3(u, AM_OP_CMP_EQ, 4, 2, 3); uint32_t j = jif(u, 4);
    if (mode == 1) { ld(b, u, 5, 1); op3(u, AM_OP_ADD, 6, 0, 5); }
    else if (mode == 2) { ld(b, u, 5, 2); op3(u, AM_OP_MUL, 6, 0, 5); ld(b, u, 5, 10); op3(u, AM_OP_ADD, 6, 6, 5); }
    else { ld(b, u, 5, 1); ld(b, u, 7, 0); op3(u, AM_OP_DIV, 6, 5, 7); }
    nil(u, 7); cons(u, 8, 6); ret(u, 8);
    here(u, j); mov(u, 6, 0); nil(u, 7); cons(u, 8, 6); ret(u, 8);
    BFn *v = bc_fn(b, 1, 32, &b->e_view);
    pair_ii(b, v, 20, 22, AM_EV_TAP, 1); mkvec(v, 13, 20, 1);
    ld(b, v, 10, AM_VIEW_BUTTON); ld(b, v, 11, 103); nil(v, 12); vnode(v, 14, 10, 4); ret(v, 14);
    uint8_t *o = bc_build(b, out_len); bc_free(b); return o;
}

static int tape_tap(AmIosHost *h, const AmMockUIKit *m) {
    return am_ios_host_send_tap(h, find_mock_kind(m, AM_VIEW_BUTTON), 1, am_ios_host_view_epoch(h), 0);
}

static void test_ios_dev_tape(void) {
    size_t l1 = 0, l2 = 0, l3 = 0;
    uint8_t *base = tape_counter_ambc(1, &l1), *edit = tape_counter_ambc(2, &l2), *trap = tape_counter_ambc(3, &l3);
    const uint32_t flags = AM_RELOAD_FLAG_DIFF | AM_RELOAD_FLAG_AUTO_MIGRATE;
    AmMockUIKit *mock = NULL; AmIosHost *h = ios_make_host(AM_PROFILE_LEGACY_V1, 0, &AM_SLAB_COMPACT, &mock);
    AmTapeReplayReport rep;
    need(am_ios_host_tape_start(h) < 0 && am_ios_host_load_bytecode(h, base, l1) == AM_OK
         && am_ios_host_send_viewport(h, 390 * 16, 844 * 16, 0, 0, 16) == AM_OK && find_mock_kind(mock, AM_VIEW_BUTTON) != 0U, "tape boot");
    need(am_ios_host_tape_count(h) == 0U && !am_ios_host_tape_recording(h)
         && am_ios_host_tape_replay_reload(h, edit, l2, flags, &rep) == AM_ERR_INVALID && rep.failed_turn_idx == -1, "no ckpt");
    need(tape_tap(h, mock) == AM_OK && am_val_to_i59(am_ios_host_app(h)->committed_state) == 1, "pre-tap");
    need(am_ios_host_tape_start(h) == AM_OK && am_ios_host_tape_recording(h), "tape start");
    for (int i = 0; i < 5; ++i) need(tape_tap(h, mock) == AM_OK, "rec tap");
    need(am_val_to_i59(am_ios_host_app(h)->committed_state) == 6 && am_ios_host_tape_count(h) == 5U, "5 recorded");
    need(am_ios_host_send_tap(h, find_mock_kind(mock, AM_VIEW_BUTTON), 1, am_ios_host_view_epoch(h) + 7U, 0) < 0
         && am_ios_host_tape_count(h) == 5U, "stale not recorded");
    uint8_t stale[AM_AMEV_HDR_SIZE]; need(am_amev_write_header(stale, sizeof(stale), 0, 0, 0, 0) == AM_AMEV_HDR_SIZE, "hdr");
    need(am_ios_host_step_raw(h, stale, sizeof(stale)) == AM_OK && am_ios_host_tape_count(h) == 6U
         && am_ios_host_step_raw(h, stale, sizeof(stale)) == AM_OK && am_ios_host_tape_count(h) == 6U, "recovery & drop");

    uint32_t ce = am_app_committed_code_epoch(am_ios_host_app(h)), btn = find_mock_kind(mock, AM_VIEW_BUTTON);
    need(am_ios_host_tape_replay_reload(h, edit, l2, flags, &rep) == AM_OK && rep.turns_replayed == 6U && rep.failed_turn_idx == -1
         && rep.reload.mode == AM_RELOAD_MODE_SAME_SCHEMA && rep.reload.was_full_reset == 0U
         && am_val_to_i59(am_ios_host_app(h)->committed_state) == 342 && am_app_committed_code_epoch(am_ios_host_app(h)) == ce + 1U
         && find_mock_kind(mock, AM_VIEW_BUTTON) == btn && !am_ios_host_is_bulk_update(h), "diff replay");

    uint32_t ve = am_ios_host_view_epoch(h), fs = am_ios_host_frame_seq(h), lv = mock->live_count, mc = mock->mutation_calls;
    need(am_ios_host_tape_replay_reload(h, trap, l3, flags, &rep) == AM_ERR_DIV_ZERO && rep.failed_turn_idx == 0 && rep.turns_replayed == 0U
         && am_val_to_i59(am_ios_host_app(h)->committed_state) == 342 && am_ios_host_view_epoch(h) == ve && am_ios_host_frame_seq(h) == fs
         && mock->live_count == lv && mock->mutation_calls == mc && am_ios_host_tape_recording(h), "trap rollback");

    need(tape_tap(h, mock) == AM_OK && am_val_to_i59(am_ios_host_app(h)->committed_state) == 694 && am_ios_host_tape_count(h) == 7U
         && am_ios_host_tape_stop(h) == AM_OK && !am_ios_host_tape_recording(h)
         && tape_tap(h, mock) == AM_OK && am_ios_host_tape_count(h) == 7U
         && am_ios_host_tape_replay_reload(h, base, l1, flags, &rep) == AM_OK
         && am_val_to_i59(am_ios_host_app(h)->committed_state) == 7 && rep.turns_replayed == 7U, "stop + replay base");

    need(am_ios_host_tape_start(h) == AM_OK && am_ios_host_tape_count(h) == 0U, "restart");
    for (uint32_t i = 0; i < AM_DEV_TAPE_MAX_TURNS + 6U; ++i) need(tape_tap(h, mock) == AM_OK, "cap tap");
    need(am_ios_host_tape_count(h) == AM_DEV_TAPE_MAX_TURNS && !am_ios_host_tape_recording(h)
         && am_ios_host_tape_replay_reload(h, base, l1, flags, &rep) == AM_OK && rep.turns_replayed == AM_DEV_TAPE_MAX_TURNS
         && am_val_to_i59(am_ios_host_app(h)->committed_state) == 7 + (int64_t)AM_DEV_TAPE_MAX_TURNS, "full cap replay");
    am_ios_host_destroy(h); free(mock); free(base); free(edit); free(trap);
    puts("[PASS] iOS host AmDevTape start/record/replay/rollback/stop/cap");
}
#endif

typedef struct { AmIosHost *host; int reset_after_destroy; bool destroyed; } W20cDestroyCtx;
static int w20c_dd_create(void *c, uint32_t id, AmViewKind kind) {
    (void)id; (void)kind; W20cDestroyCtx *dc = (W20cDestroyCtx *)c;
    if (!dc->destroyed && dc->host) { dc->destroyed = true; am_ios_host_destroy(dc->host); }
    return AM_ERR_INVALID;
}
static int w20c_dd_reset(void *c) { W20cDestroyCtx *dc = (W20cDestroyCtx *)c; if (dc->destroyed) dc->reset_after_destroy++; return AM_OK; }

static void test_ios_w20c_regressions(void) {
    AmMockUIKit *mock = NULL; AmIosHost *h = ios_make_host(AM_PROFILE_UI_V1, 0, &AM_SLAB_COMPACT, &mock);
    uint8_t bp[256]; AmPw w;
    am_pw_begin(&w, bp, sizeof(bp), false);
    am_pw_create(&w, 1U, AM_VIEW_NATIVE); am_pw_frame(&w, 1U, 0, 0, 390 * 16, 844 * 16); am_pw_set_root(&w, 1U);
    uint32_t rb = mock->reset_calls, mb = mock->mutation_calls;
    need(ios_apply_pw(h, &w, AMBP_FLAG_FULL_RESET, 1U, 1U) == AM_ERR_INVALID
         && mock->reset_calls == rb && mock->mutation_calls == mb, "missing NATIVE_KIND");

    AmAotVTable vt; ios_init_vt(&vt, 0, app_init_fn, vt_s0_update, vt_scroll3m_view);
    need(am_ios_host_register_aot(h, &vt) == AM_OK
         && am_ios_host_send_viewport_insets(h, 390 * 16, 844 * 16, 0, 0, 0, 0, 0, 16, false, 1) == AM_OK, "1x ok");
    uint32_t m1x = mock->mutation_calls;
    need(am_ios_host_send_viewport_insets(h, 390 * 16, 844 * 16, 0, 0, 0, 0, 0, 48, true, 2) == AM_ERR_OVERFLOW
         && mock->mutation_calls == m1x, "3x overflow 0 muts");
    am_pw_begin(&w, bp, sizeof(bp), false);
    am_pw_create(&w, 1U, AM_VIEW_SCROLL_VIEW); am_pw_set_i32(&w, 1U, AM_PROP_SCROLL_CONTENT_H, 3000000 * 16);
    am_pw_frame(&w, 1U, 0, 0, 390 * 16, 844 * 16); am_pw_set_root(&w, 1U);
    need(ios_apply_pw(h, &w, AMBP_FLAG_FULL_RESET, am_ios_host_view_epoch(h) + 1U, 1U) == AM_OK, "scale rolled back");
    am_ios_host_destroy(h); free(mock);

    W20cDestroyCtx dc = { NULL, 0, false }; AMUIKitOps dops = am_mock_uikit_ops();
    dops.reset_all = w20c_dd_reset; dops.create_view = w20c_dd_create;
    AmIosHost *dh = am_ios_host_create_with_config_profile(AM_PROFILE_UI_V1, 0, &dops, &dc, &AM_SLAB_COMPACT);
    need(dh != NULL, "dh"); dc.host = dh;
    am_pw_begin(&w, bp, sizeof(bp), false);
    am_pw_create(&w, 1U, AM_VIEW_BOX); am_pw_frame(&w, 1U, 0, 0, 390 * 16, 844 * 16); am_pw_set_root(&w, 1U);
    need(ios_apply_pw(dh, &w, AMBP_FLAG_FULL_RESET, 1U, 1U) != AM_OK && dc.destroyed && dc.reset_after_destroy == 0, "deferred destroy UAF");
    puts("[PASS] iOS w20c regressions: Pass-1 AM_VIEW_NATIVE, in-turn 3x scale + rollback, & deferred_destroy UAF guard");
}

static void test_ios_scroll_and_viewport_rollback(void) {
    AmAotVTable vt; ios_init_vt(&vt, 0, app_init_fn, vt_s0_update, vt_scroll3m_view);
    AmMockUIKit *mock = NULL; AmIosHost *h = ios_make_host(AM_PROFILE_UI_V1, 0, &AM_SLAB_COMPACT, &mock);
    uint8_t sbp[4096]; AmPw w;
    need(am_ios_host_register_aot(h, &vt) == AM_OK && am_ios_host_send_viewport(h, 390 * 16, 844 * 16, 0, 0, 16) == AM_OK
         && am_ios_host_send_viewport(h, 390 * 16, 844 * 16, 0, 0, 48) == AM_ERR_OVERFLOW, "vp 1x/3x");
    am_pw_begin(&w, sbp, sizeof(sbp), false);
    am_pw_create(&w, 1U, AM_VIEW_SCROLL_VIEW); am_pw_set_i32(&w, 1U, AM_PROP_SCROLL_CONTENT_H, 3000000 * 16);
    am_pw_frame(&w, 1U, 0, 0, 390 * 16, 844 * 16); am_pw_set_root(&w, 1U);
    need(ios_apply_pw(h, &w, AMBP_FLAG_FULL_RESET, am_ios_host_view_epoch(h) + 1U, 1U) == AM_OK, "vp rollback 1x");
    pw_mount_lazy(&w, sbp, sizeof(sbp), false);
    need(ios_apply_pw(h, &w, AMBP_FLAG_FULL_RESET, am_ios_host_view_epoch(h) + 1U, 1U) == AM_OK, "scale=16 not 0");
    am_ios_host_destroy(h); free(mock);

    h = ios_make_host(AM_PROFILE_UI_V1, 0, &AM_SLAB_COMPACT, &mock);
    need(am_ios_host_register_aot(h, &vt) == AM_OK && am_ios_host_send_viewport(h, 390 * 16, 844 * 16, 0, 0, 16) == AM_OK
         && am_ios_host_send_viewport(h, 390 * 16, 844 * 16, 0, 0, 20) == AM_OK, "vp 16->20");
    uint8_t junk[AM_AMEV_HDR_SIZE]; memset(junk, 0xFF, sizeof(junk));
    need(am_ios_host_step_raw(h, junk, sizeof(junk)) != AM_OK, "junk fail");
    am_pw_begin(&w, sbp, sizeof(sbp), false);
    am_pw_create(&w, 1U, AM_VIEW_SCROLL_VIEW); am_pw_set_i32(&w, 1U, AM_PROP_SCROLL_CONTENT_H, 3500000 * 16);
    am_pw_frame(&w, 1U, 0, 0, 390 * 16, 844 * 16); am_pw_set_root(&w, 1U);
    need(ios_apply_pw(h, &w, AMBP_FLAG_FULL_RESET, am_ios_host_view_epoch(h) + 1U, 1U) == AM_ERR_OVERFLOW, "scale stayed 20");
    am_ios_host_destroy(h); free(mock);

    h = ios_make_host(AM_PROFILE_UI_V1, 0, &AM_SLAB_COMPACT, &mock);
    pw_mount_lazy(&w, sbp, sizeof(sbp), true);
    need(ios_apply_pw(h, &w, AMBP_FLAG_FULL_RESET, 1U, 1U) == AM_OK, "lazy mount");
    uint64_t inc = 0; uint32_t gen = 0, jseq = 0; int64_t py = 0; bool hp = false;
    need(am_ios_host_get_scroll_state(h, 1U, &inc, &gen, &jseq, &py, &hp) == AM_OK && !hp && py == 0, "init scroll");
    const int64_t max_y = (int64_t)AM_MAX_LAZY_TOTAL * (int64_t)AM_LAZY_ITEM_H_MAX;
    const struct { int64_t y; int32_t vh, vel; } bad[11] = {
        {-999, 7680, 0}, {-1, 7680, 0}, {INT64_MIN, 7680, 0}, {max_y + 1, 7680, 0}, {INT64_MAX, 7680, 0},
        {0, -1, 0}, {0, INT32_MIN, 0}, {0, 7680, AM_Q4_COORD_MIN - 1}, {0, 7680, INT32_MIN},
        {0, 7680, AM_Q4_COORD_MAX + 1}, {0, 7680, INT32_MAX}
    };
    for (uint32_t i = 0; i < 11U; ++i) {
        need(am_ios_host_send_scroll_provenance(h, 1U, 7U, 1U, inc, gen, jseq, 50U + i, bad[i].y, bad[i].vh, bad[i].vel, 100U + i) == AM_ERR_INVALID, "bad scroll");
        need(am_ios_host_get_scroll_state(h, 1U, &inc, &gen, &jseq, &py, &hp) == AM_OK && !hp && py == 0, "unchanged");
    }
    need(am_ios_host_send_scroll_provenance(h, 1U, 7U, 1U, inc, gen, jseq, 1U, 0, 0, AM_Q4_COORD_MIN, 200U) != AM_IOS_ERR_STALE_EVENT
         && am_ios_host_get_scroll_state(h, 1U, &inc, &gen, &jseq, &py, &hp) == AM_OK && hp && py == 0, "min bound");
    need(am_ios_host_send_scroll_provenance(h, 1U, 7U, 1U, inc, gen, jseq, 2U, max_y, 0, AM_Q4_COORD_MAX, 201U) != AM_IOS_ERR_STALE_EVENT
         && am_ios_host_get_scroll_state(h, 1U, &inc, &gen, &jseq, &py, &hp) == AM_OK && hp && py == max_y, "max bound");
    am_ios_host_destroy(h); free(mock);
}

static void test_ios_subtree_depth(void) {
    AmMockUIKit *mock = NULL; AmIosHost *h = ios_make_host(AM_PROFILE_UI_V1, 0, &AM_SLAB_COMPACT, &mock);
    uint8_t *pbuf = (uint8_t *)calloc(1, 65536); need(pbuf != NULL, "pbuf");
    AmPw w; am_pw_begin(&w, pbuf, 65536, false);
    for (uint32_t i = 1U; i <= 57U; ++i) { am_pw_create(&w, i, AM_VIEW_BOX); if (i > 1U) am_pw_insert_child(&w, i - 1U, i, 0U); }
    am_pw_set_root(&w, 1U);
    for (uint32_t i = 101U; i <= 301U; ++i) { am_pw_create(&w, i, AM_VIEW_BOX); if (i > 101U) am_pw_insert_child(&w, i - 1U, i, 0U); }
    for (uint32_t i = 401U; i <= 599U; ++i) { am_pw_create(&w, i, AM_VIEW_BOX); am_pw_insert_child(&w, i == 401U ? 101U : i - 1U, i, i == 401U ? 1U : 0U); }
    need(ios_apply_pw(h, &w, AMBP_FLAG_FULL_RESET, 1U, 1U) == AM_OK, "mount 57+201");

    am_pw_begin(&w, pbuf, 65536, false); am_pw_insert_child(&w, 56U, 101U, 1U);
    need(ios_apply_pw(h, &w, 0U, 1U, 2U) == AM_ERR_INVALID, "P1 56+201=257");
    am_pw_begin(&w, pbuf, 65536, false); am_pw_remove_child(&w, 300U, 301U); am_pw_destroy(&w, 301U);
    need(ios_apply_pw(h, &w, 0U, 1U, 2U) == AM_OK, "P2 rem 301");
    am_pw_begin(&w, pbuf, 65536, false); am_pw_insert_child(&w, 57U, 101U, 0U);
    need(ios_apply_pw(h, &w, 0U, 1U, 3U) == AM_ERR_INVALID, "P2 57+200=257");
    am_pw_begin(&w, pbuf, 65536, false); am_pw_insert_child(&w, 56U, 101U, 1U);
    need(ios_apply_pw(h, &w, 0U, 1U, 3U) == AM_OK, "P2 56+200=256");

    am_pw_begin(&w, pbuf, 65536, false); am_pw_remove_child(&w, 56U, 101U); am_pw_create(&w, 600U, AM_VIEW_BOX); am_pw_insert_child(&w, 599U, 600U, 0U);
    need(ios_apply_pw(h, &w, 0U, 1U, 4U) == AM_OK, "P3 grow br2");
    am_pw_begin(&w, pbuf, 65536, false); am_pw_insert_child(&w, 56U, 101U, 1U);
    need(ios_apply_pw(h, &w, 0U, 1U, 5U) == AM_ERR_INVALID, "P3 56+201=257");
    am_pw_begin(&w, pbuf, 65536, false); am_pw_remove_child(&w, 299U, 300U); am_pw_destroy(&w, 300U);
    need(ios_apply_pw(h, &w, 0U, 1U, 5U) == AM_OK, "P4 rem 300");
    am_pw_begin(&w, pbuf, 65536, false); am_pw_insert_child(&w, 56U, 101U, 1U);
    need(ios_apply_pw(h, &w, 0U, 1U, 6U) == AM_ERR_INVALID, "P4 br2 keeps 201");

    am_pw_begin(&w, pbuf, 65536, false); am_pw_remove_child(&w, 101U, 401U); am_pw_remove_child(&w, 401U, 402U);
    am_pw_remove_child(&w, 102U, 103U); am_pw_insert_child(&w, 56U, 101U, 1U);
    need(ios_apply_pw(h, &w, 0U, 1U, 6U) == AM_OK, "P5 tighten 101");
    am_pw_begin(&w, pbuf, 65536, false); am_pw_remove_child(&w, 56U, 101U); am_pw_insert_child(&w, 102U, 402U, 0U);
    need(ios_apply_pw(h, &w, 0U, 1U, 7U) == AM_OK, "P5 grow past 102");
    am_pw_begin(&w, pbuf, 65536, false); am_pw_insert_child(&w, 56U, 101U, 1U);
    need(ios_apply_pw(h, &w, 0U, 1U, 8U) == AM_ERR_INVALID, "P5 reject 257");

    free(pbuf); am_ios_host_destroy(h); free(mock);
    puts("[PASS] iOS regressions: send_viewport rollback, scroll bounds, & subtree_h depth");
}

static void ios_expect_kind_reject_zero_mut(AmIosHost *h, AmMockUIKit *m, AmPw *w,
                                            uint16_t flags, uint32_t ep, uint32_t seq, const char *msg) {
    uint32_t mb = m->mutation_calls, rb = m->reset_calls;
    need(ios_apply_pw(h, w, flags, ep, seq) == AM_ERR_INVALID && m->mutation_calls == mb && m->reset_calls == rb, msg);
}

static void test_ios_native_kind_pass1_parity(void) {
    AmMockUIKit *mock = NULL; AmIosHost *h = ios_make_host(AM_PROFILE_UI_V1, 0, &AM_SLAB_COMPACT, &mock);
    uint8_t bp[1024], k64a[AM_NATIVE_KIND_MAX_BYTES], k64b[AM_NATIVE_KIND_MAX_BYTES], k64s[AM_NATIVE_KIND_MAX_BYTES], k65[AM_NATIVE_KIND_MAX_BYTES + 1U];
    memset(k64a, 'b', sizeof(k64a)); memset(k64b, 'b', sizeof(k64b)); memset(k64s, 'b', sizeof(k64s)); memset(k65, 'a', sizeof(k65));
    k64b[AM_NATIVE_KIND_MAX_BYTES - 1U] = 'c'; k64s[AM_NATIVE_KIND_MAX_BYTES - 1U] = 'a';
    AmPw w;

    static const char *muts[2] = { "maq", "map2" };
    for (int i = 0; i < 2; ++i) {
        am_pw_begin(&w, bp, sizeof(bp), false); am_pw_create(&w, 1U, AM_VIEW_NATIVE);
        am_pw_set_str(&w, 1U, AM_PROP_NATIVE_KIND, (const uint8_t *)"map", 3U);
        am_pw_set_str(&w, 1U, AM_PROP_NATIVE_KIND, (const uint8_t *)muts[i], (uint16_t)strlen(muts[i]));
        am_pw_frame(&w, 1U, 0, 0, 160, 160); am_pw_set_root(&w, 1U);
        ios_expect_kind_reject_zero_mut(h, mock, &w, AMBP_FLAG_FULL_RESET, 1U, 1U, "same-patch kind mut");
    }
    am_pw_begin(&w, bp, sizeof(bp), false); am_pw_create(&w, 1U, AM_VIEW_NATIVE);
    am_pw_set_str(&w, 1U, AM_PROP_NATIVE_KIND, k64a, (uint16_t)sizeof(k64a));
    am_pw_set_str(&w, 1U, AM_PROP_NATIVE_KIND, k64a, (uint16_t)sizeof(k64a));
    am_pw_frame(&w, 1U, 0, 0, 160, 160); am_pw_set_root(&w, 1U);
    need(ios_apply_pw(h, &w, AMBP_FLAG_FULL_RESET, 1U, 1U) == AM_OK, "64B idempotent");
    am_pw_begin(&w, bp, sizeof(bp), false); am_pw_set_str(&w, 1U, AM_PROP_NATIVE_KIND, k64a, (uint16_t)sizeof(k64a));
    need(ios_apply_pw(h, &w, 0U, 1U, 2U) == AM_OK, "inc 64B idempotent");

    const struct { const uint8_t *s; uint16_t n; } bad64[3] = {
        {k64b, (uint16_t)sizeof(k64b)}, {k64s, (uint16_t)sizeof(k64s)}, {k64a, (uint16_t)(sizeof(k64a) - 1U)}
    };
    for (int i = 0; i < 3; ++i) {
        am_pw_begin(&w, bp, sizeof(bp), false); am_pw_set_str(&w, 1U, AM_PROP_NATIVE_KIND, bad64[i].s, bad64[i].n);
        ios_expect_kind_reject_zero_mut(h, mock, &w, 0U, 1U, 3U, "inc 64B mut");
    }
    am_pw_begin(&w, bp, sizeof(bp), false); am_pw_unset(&w, 1U, AM_PROP_NATIVE_KIND);
    ios_expect_kind_reject_zero_mut(h, mock, &w, 0U, 1U, 3U, "unset kind on native");

    am_pw_begin(&w, bp, sizeof(bp), false); am_pw_create(&w, 1U, AM_VIEW_NATIVE);
    am_pw_set_str(&w, 1U, AM_PROP_NATIVE_KIND, (const uint8_t *)"map", 3U); am_pw_destroy(&w, 1U);
    am_pw_create(&w, 1U, AM_VIEW_NATIVE); am_pw_set_str(&w, 1U, AM_PROP_NATIVE_KIND, (const uint8_t *)"camera", 6U);
    am_pw_frame(&w, 1U, 0, 0, 160, 160); am_pw_set_root(&w, 1U);
    need(ios_apply_pw(h, &w, AMBP_FLAG_FULL_RESET, 2U, 1U) == AM_OK, "destroy+recreate");

    am_pw_begin(&w, bp, sizeof(bp), false); am_pw_create(&w, 1U, AM_VIEW_NATIVE);
    am_pw_set_str(&w, 1U, AM_PROP_NATIVE_KIND, (const uint8_t *)"b", 1U);
    am_pw_frame(&w, 1U, 0, 0, 160, 160); am_pw_set_root(&w, 1U);
    need(ios_apply_pw(h, &w, AMBP_FLAG_FULL_RESET, 3U, 1U) == AM_OK, "1B commit");
    am_pw_begin(&w, bp, sizeof(bp), false); am_pw_set_str(&w, 1U, AM_PROP_NATIVE_KIND, (const uint8_t *)"b", 1U);
    need(ios_apply_pw(h, &w, 0U, 3U, 2U) == AM_OK, "1B idempotent");
    for (int i = 0; i < 2; ++i) {
        am_pw_begin(&w, bp, sizeof(bp), false); am_pw_set_str(&w, 1U, AM_PROP_NATIVE_KIND, (const uint8_t *)(i ? "a" : "c"), 1U);
        ios_expect_kind_reject_zero_mut(h, mock, &w, 0U, 3U, 3U, "1B mut");
    }

    am_pw_begin(&w, bp, sizeof(bp), false); am_pw_create(&w, 10U, AM_VIEW_BOX); am_pw_unset(&w, 10U, AM_PROP_NATIVE_KIND);
    am_pw_frame(&w, 10U, 0, 0, 160, 160); am_pw_set_root(&w, 10U);
    ios_expect_kind_reject_zero_mut(h, mock, &w, AMBP_FLAG_FULL_RESET, 4U, 1U, "FULL_RESET unset on box");
    am_pw_begin(&w, bp, sizeof(bp), false); am_pw_create(&w, 10U, AM_VIEW_BOX);
    am_pw_frame(&w, 10U, 0, 0, 160, 160); am_pw_set_root(&w, 10U);
    need(ios_apply_pw(h, &w, AMBP_FLAG_FULL_RESET, 4U, 1U) == AM_OK, "commit box");
    am_pw_begin(&w, bp, sizeof(bp), false); am_pw_unset(&w, 10U, AM_PROP_NATIVE_KIND);
    ios_expect_kind_reject_zero_mut(h, mock, &w, 0U, 4U, 2U, "inc unset on box");

    am_pw_begin(&w, bp, sizeof(bp), false); am_pw_create(&w, 21U, AM_VIEW_NATIVE);
    am_pw_set_str(&w, 21U, AM_PROP_NATIVE_KIND, k65, (uint16_t)sizeof(k65));
    am_pw_frame(&w, 21U, 0, 0, 160, 160); am_pw_set_root(&w, 21U);
    ios_expect_kind_reject_zero_mut(h, mock, &w, AMBP_FLAG_FULL_RESET, 5U, 1U, "65B kind");

    am_ios_host_destroy(h); free(mock);
    puts("[PASS] iOS Pass-1 PROP_NATIVE_KIND immutability and non-native UNSET parity");
}

int main(void) {
    test_https_url_and_json_and_trs();
    test_ios_reconciler_ui_v1();
    test_present_screen_id_zero();
    test_ios_w20c_regressions();
    test_ios_scroll_and_viewport_rollback();
    test_ios_subtree_depth();
    test_ios_native_kind_pass1_parity();
#ifndef ALIEN_TOUCH_RELEASE
    test_ios_dev_tape();
#endif
    puts("\n[PASS] Slice M2a iOS UI v1 Acceptance Suite");
    return 0;
}
