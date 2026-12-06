/*
 * tests/mobile/test_alienpic_ios_host.c -- Cross-platform Slice U certification
 * driving the exact compiled examples/alienpic/alienpic.ambc binary through
 * ext/mobile/ios/am_ios_reconciler.c + AMUIKitMockRuntime under ASan/UBSan.
 */
#define _POSIX_C_SOURCE 200809L
#include "AMUIKitMockRuntime.h"
#include "am_native_service_val.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static void need(bool ok, const char *msg) {
    if (!ok) {
        fprintf(stderr, "[FAIL] test_alienpic_ios_host: %s\n", msg);
        exit(1);
    }
}

static uint8_t *read_all(const char *path, size_t *out_len) {
    FILE *f = fopen(path, "rb");
    need(f != NULL, "open alienpic.ambc");
    need(fseek(f, 0, SEEK_END) == 0, "fseek end");
    long sz = ftell(f);
    need(sz > 0 && sz < 4 * 1024 * 1024, "ambc size");
    need(fseek(f, 0, SEEK_SET) == 0, "fseek set");
    uint8_t *buf = (uint8_t *)malloc((size_t)sz);
    need(buf != NULL, "malloc");
    need(fread(buf, 1, (size_t)sz, f) == (size_t)sz, "fread");
    fclose(f);
    *out_len = (size_t)sz;
    return buf;
}

static const AmMockView *find_by_text(const AmMockUIKit *m, const char *needle) {
    size_t nl = strlen(needle);
    for (uint32_t i = 0; i < AM_MOCK_MAX_VIEWS; ++i) {
        const AmMockView *v = &m->views[i];
        if (!v->alive || v->text_len < nl) continue;
        for (size_t j = 0; j + nl <= v->text_len; ++j) {
            if (memcmp(v->text + j, needle, nl) == 0) return v;
        }
    }
    return NULL;
}

static const AmMockView *find_by_handler(const AmMockUIKit *m, uint32_t ev_kind, uint32_t hid) {
    for (uint32_t i = 0; i < AM_MOCK_MAX_VIEWS; ++i) {
        const AmMockView *v = &m->views[i];
        if (v->alive && v->handlers[ev_kind] == hid) return v;
    }
    return NULL;
}

static const AmMockView *find_native(const AmMockUIKit *m, const char *kind) {
    size_t kl = strlen(kind);
    for (uint32_t i = 0; i < AM_MOCK_MAX_VIEWS; ++i) {
        const AmMockView *v = &m->views[i];
        if (v->alive && v->kind == AM_VIEW_NATIVE && v->native_kind_len == kl &&
            memcmp(v->native_kind, kind, kl) == 0) {
            return v;
        }
    }
    return NULL;
}

static uint32_t rd_u32_le(const uint8_t *p) {
    return (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
}
static uint16_t rd_u16_le(const uint8_t *p) {
    return (uint16_t)p[0] | ((uint16_t)p[1] << 8);
}

static void drain_effects(AmIosHost *host, uint32_t *out_native_id, char *out_payload, size_t cap) {
    const uint8_t *buf = NULL;
    uint32_t len = 0;
    need(am_ios_host_read_effects(host, &buf, &len) == AM_OK, "read_effects");
    if (len >= 16U && out_native_id != NULL) {
        uint32_t count = rd_u32_le(buf + 12U);
        size_t pos = 16U;
        for (uint32_t i = 0; i < count && pos + 8U <= len; ++i) {
            uint32_t eff_id = rd_u32_le(buf + pos);
            uint8_t kind = buf[pos + 4U];
            uint16_t plen = rd_u16_le(buf + pos + 6U);
            pos += 8U;
            need(pos + plen <= len, "amef record bounds");
            if (kind == AM_EFF_NATIVE) {
                *out_native_id = eff_id;
                size_t cp = plen < cap - 1 ? plen : cap - 1;
                memcpy(out_payload, buf + pos, cp);
                out_payload[cp] = '\0';
            }
            pos += plen;
        }
    }
    need(am_ios_host_ack_effects(host) == AM_OK, "ack_effects");
}

int main(int argc, char **argv) {
    if (argc < 2) {
        fprintf(stderr, "usage: %s <path/to/alienpic.ambc>\n", argv[0]);
        return 2;
    }
    const char *path = argv[1];
    size_t bc_len = 0;
    uint8_t *bc = read_all(path, &bc_len);

    AmMockUIKit mock;
    am_mock_uikit_init(&mock);
    AMUIKitOps ops = am_mock_uikit_ops();
    AmIosHost *host = am_ios_host_create_with_config_profile(
        AM_PROFILE_UI_V1, AM_CAP_TIMER | AM_CAP_HAPTIC | AM_CAP_NATIVE, &ops, &mock, &AM_SLAB_FEED);
    need(host != NULL, "create iOS host on AM_PROFILE_UI_V1 + AM_SLAB_FEED");
    need(am_ios_host_load_bytecode(host, bc, bc_len) == AM_OK, "load alienpic.ambc");
    need(am_ios_host_send_viewport(host, 390 * 16, 844 * 16, 47 * 16, 34 * 16, 32) == AM_OK,
         "send initial iPhone viewport");
    drain_effects(host, NULL, NULL, 0);

    need(find_by_text(&mock, "AlienPic") != NULL, "AlienPic brand header mounted");
    need(find_by_text(&mock, "Europa") != NULL, "Europa chip mounted");

    /* 1. Theme switch Dark -> Light */
    const AmMockView *theme_btn = find_by_handler(&mock, AM_EV_TAP, 1);
    need(theme_btn != NULL, "theme toggle button found");
    need(am_ios_host_send_tap(host, theme_btn->node_id, 1, am_ios_host_view_epoch(host), 20) == AM_OK, "theme tap");
    drain_effects(host, NULL, NULL, 0);
    need(find_by_text(&mock, "Dark") != NULL, "switched to Light theme");

    /* 2. Mars filter chip (hid 5) */
    const AmMockView *mars_btn = find_by_handler(&mock, AM_EV_TAP, 5);
    need(mars_btn != NULL, "Mars filter chip found");
    need(am_ios_host_send_tap(host, mars_btn->node_id, 5, am_ios_host_view_epoch(host), 30) == AM_OK, "Mars tap");
    drain_effects(host, NULL, NULL, 0);
    need(find_by_text(&mock, "Xen") != NULL, "Xen · Mars row rendered");

    /* 3. Feed photo instant TAP + transient Pinch, plus Like pill heart burst (pid = 1) */
    const AmMockView *photo = find_by_handler(&mock, AM_EV_TAP, 400001);
    need(photo != NULL && photo->handlers[AM_EV_DOUBLE_TAP] == 0 &&
         photo->handlers[AM_EV_PINCH] == 300001 && photo->handlers[AM_EV_PAN] == 0,
         "feed photo binds TAP + PINCH without DOUBLE_TAP or PAN (0 ms tap latency)");
    const AmMockView *like_btn = find_by_handler(&mock, AM_EV_TAP, 100001);
    need(like_btn != NULL, "feed like button found");
    need(am_ios_host_send_tap(host, like_btn->node_id, 100001, am_ios_host_view_epoch(host), 40) == AM_OK,
         "like tap");
    drain_effects(host, NULL, NULL, 0);
    need(find_by_text(&mock, "LIKED! +1") != NULL, "heart burst badge active");

    need(am_ios_host_send_pinch(host, photo->node_id, 300001, am_ios_host_view_epoch(host),
                                256, 2400, 1200, 0, 50) == AM_OK, "pinch begin");
    drain_effects(host, NULL, NULL, 0);
    need(am_ios_host_send_pinch(host, photo->node_id, 300001, am_ios_host_view_epoch(host),
                                512, 2400, 1200, 1, 55) == AM_OK, "pinch change");
    drain_effects(host, NULL, NULL, 0);
    need(am_ios_host_send_pinch(host, photo->node_id, 300001, am_ios_host_view_epoch(host),
                                512, 2400, 1200, 2, 60) == AM_OK, "pinch end");
    drain_effects(host, NULL, NULL, 0);

    /* 4. Tap Feed Photo (hid=400001) -> Full Photo Page (AM_PRES_NAV) with comments, reactions & world_card */
    need(am_ios_host_send_tap(host, photo->node_id, 400001, am_ios_host_view_epoch(host), 70) == AM_OK,
         "open photo page");
    drain_effects(host, NULL, NULL, 0);
    need(mock.presentation_depth == 1 && mock.presentation[0].pres_kind == AM_PRES_NAV,
         "AM_PRES_NAV Photo Page presented");
    need(find_by_text(&mock, "Comments (4)") != NULL, "Photo Page comments rendered");

    /* 4b. Toggle Alien reaction (hid 30) & post live comment (hid 28 + 29) */
    const AmMockView *rx_btn = find_by_handler(&mock, AM_EV_TAP, 30);
    need(rx_btn != NULL, "reaction button found");
    need(am_ios_host_send_tap(host, rx_btn->node_id, 30, am_ios_host_view_epoch(host), 72) == AM_OK, "reaction tap");
    drain_effects(host, NULL, NULL, 0);

    const AmMockView *tf = find_by_handler(&mock, AM_EV_TEXT_CHANGE, 28);
    need(tf != NULL, "comment text field found");
    const uint8_t cmsg[] = "Awesome Mars shot!";
    need(am_ios_host_send_text_change(host, tf->node_id, 28, am_ios_host_view_epoch(host),
                                      2, cmsg, (uint16_t)(sizeof(cmsg) - 1U), 74) == AM_OK, "comment draft");
    drain_effects(host, NULL, NULL, 0);
    const AmMockView *post_btn = find_by_handler(&mock, AM_EV_TAP, 29);
    need(post_btn != NULL, "Post comment button found");
    need(am_ios_host_send_tap(host, post_btn->node_id, 29, am_ios_host_view_epoch(host), 76) == AM_OK, "post comment");
    drain_effects(host, NULL, NULL, 0);
    need(find_by_text(&mock, "Comments (5)") != NULL && find_by_text(&mock, "Awesome Mars shot!") != NULL,
         "posted comment rendered live on Photo Page");

    const AmMockView *wc = find_native(&mock, "alienpic.world_card");
    need(wc != NULL && wc->handlers[AM_EV_NATIVE_EVENT] == 23, "AM_VIEW_NATIVE world_card mounted");
    need(wc->native_config_len > 0 && memcmp(wc->native_config, "{\"world\":\"Mars\"", 15) == 0,
         "world_card received Mars JSON");

    /* 5. Native SwiftUI Save button -> AM_EV_NATIVE_EVENT */
    const uint8_t ev_body[] = "{\"bookmarked\":\"1\"}";
    need(am_ios_host_send_native_event(host, wc->node_id, 23, am_ios_host_view_epoch(host),
                                       1, 1, 0, ev_body, (uint16_t)(sizeof(ev_body) - 1U), 80) == AM_OK,
         "native event bookmark");
    drain_effects(host, NULL, NULL, 0);
    need(find_by_text(&mock, "Saved!") != NULL, "native event updated Alien State");

    /* 6. Share (native.share) & Copy Link (native.clipboard) validated via am_native_service_val.h */
    const AmMockView *share_btn = find_by_handler(&mock, AM_EV_TAP, 21);
    need(share_btn != NULL, "Share button found");
    need(am_ios_host_send_tap(host, share_btn->node_id, 21, am_ios_host_view_epoch(host), 90) == AM_OK, "share tap");
    uint32_t eff_id = 0;
    char payload[512];
    payload[0] = '\0';
    drain_effects(host, &eff_id, payload, sizeof(payload));
    need(eff_id > 0 && strncmp(payload, "native.share\n", 13) == 0, "AM_EFF_NATIVE native.share emitted");
    const char *json = payload + 13;
    AmNativeServiceArgs sargs;
    need(am_validate_native_service_json("native.share", (const uint8_t *)json, strlen(json), &sargs) == AM_OK,
         "native.share payload passes strict RFC 8259 + https_url validator");
    need(am_ios_host_send_effect_result(host, eff_id, AM_OK, 1, (const uint8_t *)"ok", 2, 95) == AM_OK,
         "effect result ok");
    drain_effects(host, NULL, NULL, 0);
    need(find_by_text(&mock, "Done!") != NULL, "toast updated from AM_EV_EFFECT_RESULT");

    const AmMockView *copy_btn = find_by_handler(&mock, AM_EV_TAP, 22);
    need(copy_btn != NULL, "Copy Link button found");
    need(am_ios_host_send_tap(host, copy_btn->node_id, 22, am_ios_host_view_epoch(host), 100) == AM_OK, "copy tap");
    eff_id = 0;
    payload[0] = '\0';
    drain_effects(host, &eff_id, payload, sizeof(payload));
    need(eff_id > 0 && strncmp(payload, "native.clipboard\n", 17) == 0, "AM_EFF_NATIVE native.clipboard emitted");
    const char *cjson = payload + 17;
    need(am_validate_native_service_json("native.clipboard", (const uint8_t *)cjson, strlen(cjson), &sargs) == AM_OK,
         "native.clipboard payload passes strict validator");
    need(am_ios_host_send_effect_result(host, eff_id, AM_OK, 1, (const uint8_t *)"ok", 2, 105) == AM_OK,
         "copy effect result ok");
    drain_effects(host, NULL, NULL, 0);

    /* 7. Open Creator Profile Page (@xen, hid 51) + toggle Follow (hid 40), then pop back to Feed */
    const AmMockView *prof_btn = find_by_handler(&mock, AM_EV_TAP, 51);
    need(prof_btn != NULL, "Profile @xen button found");
    need(am_ios_host_send_tap(host, prof_btn->node_id, 51, am_ios_host_view_epoch(host), 108) == AM_OK,
         "open profile page");
    drain_effects(host, NULL, NULL, 0);
    need(mock.presentation_depth == 2 && find_by_text(&mock, "Canyon rover captain") != NULL,
         "Profile Page stacked at depth 2 with @xen bio");
    const AmMockView *fol_btn = find_by_handler(&mock, AM_EV_TAP, 40);
    need(fol_btn != NULL, "Follow button found");
    need(am_ios_host_send_tap(host, fol_btn->node_id, 40, am_ios_host_view_epoch(host), 109) == AM_OK, "follow tap");
    drain_effects(host, NULL, NULL, 0);
    need(find_by_text(&mock, "Following") != NULL, "Follow toggled to Following");

    need(am_ios_host_send_dismiss_modal(host, am_ios_host_view_epoch(host), 0, 110) == AM_OK, "nav pop 1");
    drain_effects(host, NULL, NULL, 0);
    need(mock.presentation_depth == 1, "First nav pop returned to Photo Page");
    need(am_ios_host_send_dismiss_modal(host, am_ios_host_view_epoch(host), 0, 112) == AM_OK, "nav pop 2");
    drain_effects(host, NULL, NULL, 0);
    need(mock.presentation_depth == 0, "Second nav pop returned cleanly to Feed");

    am_ios_host_destroy(host);
    free(bc);
    puts("[PASS] ALL iOS NATIVE HOST ALIENPIC FLOWS PASSED ON REAL alienpic.ambc!");
    return 0;
}
