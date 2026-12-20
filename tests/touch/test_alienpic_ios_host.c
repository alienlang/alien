/* tests/touch/test_alienpic_ios_host.c -- Slice U AlienPic iOS native host certification. */
#define _POSIX_C_SOURCE 200809L
#include "AMUIKitMockRuntime.h"
#include "am_native_service_val.h"
#include "test_touch_bc_helper.h"

static const AmMockView *find_by_text(const AmMockUIKit *m, const char *needle) {
    size_t nl = strlen(needle);
    for (uint32_t i = 0; i < AM_MOCK_MAX_VIEWS; ++i) {
        const AmMockView *v = &m->views[i];
        if (!v->alive || v->text_len < nl) continue;
        for (size_t j = 0; j + nl <= v->text_len; ++j)
            if (memcmp(v->text + j, needle, nl) == 0) return v;
    }
    return NULL;
}

static const AmMockView *find_by_handler(const AmMockUIKit *m, uint32_t ev, uint32_t hid) {
    for (uint32_t i = 0; i < AM_MOCK_MAX_VIEWS; ++i)
        if (m->views[i].alive && m->views[i].handlers[ev] == hid) return &m->views[i];
    return NULL;
}

static const AmMockView *find_native(const AmMockUIKit *m, const char *kind) {
    size_t kl = strlen(kind);
    for (uint32_t i = 0; i < AM_MOCK_MAX_VIEWS; ++i) {
        const AmMockView *v = &m->views[i];
        if (v->alive && v->kind == AM_VIEW_NATIVE && v->native_kind_len == kl && !memcmp(v->native_kind, kind, kl))
            return v;
    }
    return NULL;
}

static void drain_effects(AmIosHost *host, uint32_t *out_id, char *out_p, size_t cap) {
    const uint8_t *buf = NULL; uint32_t len = 0;
    REQUIRE(am_ios_host_read_effects(host, &buf, &len) == AM_OK);
    if (len >= 16U && out_id) {
        uint32_t cnt = am_rd_u32(buf + 12U);
        for (size_t pos = 16U, i = 0; i < cnt && pos + 8U <= len; ++i) {
            uint32_t eid = am_rd_u32(buf + pos); uint8_t k = buf[pos + 4U];
            uint16_t pl = am_rd_u16(buf + pos + 6U); pos += 8U;
            REQUIRE(pos + pl <= len);
            if (k == AM_EFF_NATIVE) {
                *out_id = eid; size_t cp = pl < cap - 1 ? pl : cap - 1;
                memcpy(out_p, buf + pos, cp); out_p[cp] = '\0';
            }
            pos += pl;
        }
    }
    REQUIRE(am_ios_host_ack_effects(host) == AM_OK);
}

static void tap_hid(AmIosHost *host, const AmMockUIKit *m, uint32_t hid, uint64_t ts) {
    const AmMockView *v = find_by_handler(m, AM_EV_TAP, hid);
    REQUIRE(v && am_ios_host_send_tap(host, v->node_id, hid, am_ios_host_view_epoch(host), ts) == AM_OK);
    drain_effects(host, NULL, NULL, 0);
}

static void check_native_svc_tap(AmIosHost *host, const AmMockUIKit *m, uint32_t hid,
                                 const char *svc, uint64_t ts1, uint64_t ts2) {
    const AmMockView *v = find_by_handler(m, AM_EV_TAP, hid);
    REQUIRE(v && am_ios_host_send_tap(host, v->node_id, hid, am_ios_host_view_epoch(host), ts1) == AM_OK);
    uint32_t eid = 0; char payload[512] = "";
    drain_effects(host, &eid, payload, sizeof(payload));
    size_t sl = strlen(svc);
    REQUIRE(eid > 0 && strncmp(payload, svc, sl) == 0 && payload[sl] == '\n');
    const char *json = payload + sl + 1; AmNativeServiceArgs sa;
    REQUIRE(am_validate_native_service_json(svc, (const uint8_t *)json, strlen(json), &sa) == AM_OK);
    REQUIRE(am_ios_host_send_effect_result(host, eid, AM_OK, 1, (const uint8_t *)"ok", 2, ts2) == AM_OK);
    drain_effects(host, NULL, NULL, 0);
}

int main(int argc, char **argv) {
    if (argc < 2) { fprintf(stderr, "usage: %s <path/to/alienpic.ambc>\n", argv[0]); return 2; }
    size_t bc_len = 0; uint8_t *bc = am_test_slurp(argv[1], AM_BC_MAX_BYTES - 1U, &bc_len);
    REQUIRE(bc && bc_len > 0);

    AmMockUIKit mock; am_mock_uikit_init(&mock); AMUIKitOps ops = am_mock_uikit_ops();
    AmIosHost *host = am_ios_host_create_with_config_profile(
        AM_PROFILE_UI_V1, AM_CAP_TIMER | AM_CAP_HAPTIC | AM_CAP_NATIVE, &ops, &mock, &AM_SLAB_FEED);
    REQUIRE(host && am_ios_host_load_bytecode(host, bc, bc_len) == AM_OK &&
            am_ios_host_send_viewport(host, 390 * 16, 844 * 16, 47 * 16, 34 * 16, 32) == AM_OK);
    drain_effects(host, NULL, NULL, 0);
    REQUIRE(find_by_text(&mock, "AlienPic") && find_by_text(&mock, "Europa"));

    tap_hid(host, &mock, 1, 20); REQUIRE(find_by_text(&mock, "Dark") != NULL);
    tap_hid(host, &mock, 5, 30); REQUIRE(find_by_text(&mock, "Xen") != NULL);

    const AmMockView *photo = find_by_handler(&mock, AM_EV_TAP, 400001);
    REQUIRE(photo && photo->handlers[AM_EV_DOUBLE_TAP] == 0 && photo->handlers[AM_EV_PINCH] == 300001 && photo->handlers[AM_EV_PAN] == 0);
    tap_hid(host, &mock, 100001, 40); REQUIRE(find_by_text(&mock, "LIKED! +1") != NULL);
    const struct { int32_t sc; uint32_t ph; uint64_t ts; } k_pinch[3] = { {256, 0, 50}, {512, 1, 55}, {512, 2, 60} };
    for (int i = 0; i < 3; ++i) {
        REQUIRE(am_ios_host_send_pinch(host, photo->node_id, 300001, am_ios_host_view_epoch(host),
                                       k_pinch[i].sc, 2400, 1200, k_pinch[i].ph, k_pinch[i].ts) == AM_OK);
        drain_effects(host, NULL, NULL, 0);
    }

    tap_hid(host, &mock, 400001, 70);
    REQUIRE(mock.presentation_depth == 1 && mock.presentation[0].pres_kind == AM_PRES_NAV && find_by_text(&mock, "Comments (4)"));
    tap_hid(host, &mock, 30, 72);
    const AmMockView *tf = find_by_handler(&mock, AM_EV_TEXT_CHANGE, 28);
    const uint8_t cmsg[] = "Awesome Mars shot!";
    REQUIRE(tf && am_ios_host_send_text_change(host, tf->node_id, 28, am_ios_host_view_epoch(host), 2, cmsg, (uint16_t)(sizeof(cmsg) - 1U), 74) == AM_OK);
    drain_effects(host, NULL, NULL, 0);
    tap_hid(host, &mock, 29, 76);
    REQUIRE(find_by_text(&mock, "Comments (5)") && find_by_text(&mock, "Awesome Mars shot!"));

    const AmMockView *wc = find_native(&mock, "alienpic.world_card");
    const uint8_t ev_body[] = "{\"bookmarked\":\"1\"}";
    REQUIRE(wc && wc->handlers[AM_EV_NATIVE_EVENT] == 23 && wc->native_config_len > 0 && !memcmp(wc->native_config, "{\"world\":\"Mars\"", 15));
    REQUIRE(am_ios_host_send_native_event(host, wc->node_id, 23, am_ios_host_view_epoch(host), 1, 1, 0, ev_body, (uint16_t)(sizeof(ev_body) - 1U), 80) == AM_OK);
    drain_effects(host, NULL, NULL, 0); REQUIRE(find_by_text(&mock, "Saved!") != NULL);

    check_native_svc_tap(host, &mock, 21, "native.share", 90, 95); REQUIRE(find_by_text(&mock, "Done!") != NULL);
    check_native_svc_tap(host, &mock, 22, "native.clipboard", 100, 105);

    tap_hid(host, &mock, 51, 108); REQUIRE(mock.presentation_depth == 2 && find_by_text(&mock, "Canyon rover captain"));
    tap_hid(host, &mock, 40, 109); REQUIRE(find_by_text(&mock, "Following") != NULL);
    REQUIRE(am_ios_host_send_dismiss_modal(host, am_ios_host_view_epoch(host), 0, 110) == AM_OK);
    drain_effects(host, NULL, NULL, 0); REQUIRE(mock.presentation_depth == 1);
    REQUIRE(am_ios_host_send_dismiss_modal(host, am_ios_host_view_epoch(host), 0, 112) == AM_OK);
    drain_effects(host, NULL, NULL, 0); REQUIRE(mock.presentation_depth == 0);

    am_ios_host_destroy(host); free(bc);
    puts("[PASS] ALL iOS NATIVE HOST ALIENPIC FLOWS PASSED ON REAL alienpic.ambc!");
    return 0;
}
