/* Headless native C11 smoke test for AlienBrowser V16 on AlienTouch Wave 21C.
 * Replays 36 committed inputs through the mock UIKit adapter covering all 4 tabs
 * (Article, Reader + Opt-In Reader AI Summarize toggle, Media, Shield), AlienFS OPFS A/B
 * + ADML v1 WAL bookmarks, ADMC v1 sync status pill, multi-line quick-note textarea preview,
 * Omnibox prefix filtering, LTR/RTL mirroring, PDF paging, WAV playback/track cycling,
 * history Back/Forward/Reload, Dark/Light theme toggling, and Find-in-Page (Next + Close).
 */
#include "AMUIKitMockRuntime.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>

extern const AmAotVTable alien_browser_vtable;
static AmMockUIKit ui;
static AmIosHost *host;
static uint32_t tick;

static const AmMockView *bound(unsigned kind, unsigned handler) {
    for (unsigned i = 0; i < ui.next_slot; ++i)
        if (ui.views[i].alive && ui.views[i].handlers[kind] == handler)
            return &ui.views[i];
    return NULL;
}

static void text(const char *want) {
    for (unsigned i = 0; i < ui.next_slot; ++i)
        if (ui.views[i].alive && ui.views[i].text_len == strlen(want) &&
            !memcmp(ui.views[i].text, want, strlen(want))) return;
    fprintf(stderr, "missing text after input %u: %s\n", tick, want);
    assert(0);
}

static void tap(unsigned handler) {
    const AmMockView *v = bound(AM_EV_TAP, handler);
    assert(v && am_ios_host_send_tap(host, v->node_id, handler, v->tap_view_epoch, ++tick) == AM_OK);
}

static void type_text(unsigned handler, uint32_t rev, const char *s) {
    const AmMockView *field = bound(AM_EV_TEXT_CHANGE, handler);
    assert(field && am_ios_host_send_text_change(host, field->node_id, handler,
           field->handler_epoch[AM_EV_TEXT_CHANGE], rev, (const uint8_t *)s,
           (uint16_t)strlen(s), ++tick) == AM_OK);
}

int main(int argc, char **argv) {
    const char *mode = argc == 2 ? "AMBC" : "C11 AOT-ONLY";
    assert(argc == 1 || argc == 2);
    am_mock_uikit_init(&ui);
    AMUIKitOps ops = am_mock_uikit_ops();
    host = am_ios_host_create(0, &ops, &ui);
    assert(host);
    if (argc == 2) {
#ifdef AM_AOT_ONLY
        (void)argv;
        assert(0);
#else
        uint8_t bytes[32768];
        FILE *f = fopen(argv[1], "rb");
        assert(f);
        size_t n = fread(bytes, 1, sizeof(bytes), f);
        assert(n > 0 && feof(f) && !ferror(f));
        assert(fclose(f) == 0 && am_ios_host_load_bytecode(host, bytes, n) == AM_OK);
#endif
    } else {
        assert(am_ios_host_register_aot(host, &alien_browser_vtable) == AM_OK);
    }
    assert(am_ios_host_send_viewport(host, 390 * 16, 844 * 16, 0, 0, 16) == AM_OK);
    uint32_t art_btn = bound(AM_EV_TAP, 1)->node_id;
    int32_t light = am_mock_uikit_find(&ui, ui.root_id)->bg_rgba;

    text("AlienBrowser V16");
    text("Article (active)");
    text("https://alienbrowser.dev/v16/article");
    text("Theme: Light");
    text("Dir: LTR");
    text("Omnibox: Search bookmarks/history");
    text("ADML v1 WAL: LSN 0 | Bookmarks: 0");
    text("ADMC v2 Sync: Standby (0 B / 256 KiB)");
    text("Quick Note: (empty)");

    tap(28); text("ADMC v2 Sync: Simulated sync OK (1 pass, 256 KiB cap)");
    tap(28); text("ADMC v2 Sync: Simulated sync OK (2 pass, 256 KiB cap)");
    type_text(27, 2, "Line 1\nLine 2"); text("Quick Note: Line 1\nLine 2");
    type_text(27, 4, "Review AlienFS A/B"); text("Quick Note: Review AlienFS A/B");
    type_text(27, 6, ""); text("Quick Note: (empty)");

    tap(60); text("Unbookmark"); text("ADML v1 WAL: LSN 1 | Bookmarks: 1");
    tap(64); text("Pure-Alien CSS V16 Grid/Transforms/Filters, CAP_CANVAS 2D, RTL support, and zero WebView.");

    type_text(26, 2, "ex"); text("Omnibox (1): example.com");
    type_text(26, 4, "e"); text("Omnibox (2): example.com");
    type_text(26, 6, "zzz"); text("Omnibox (0): no match");
    type_text(26, 8, ""); text("Omnibox: Search bookmarks/history");

    tap(21); text("Dir: RTL");
    tap(2); text("Reader (active)"); text("alien://reader/safe-mode"); text("Reader: AlienBrowser V16 Article");
    /* V14 Opt-In Reader AI Summarize toggle */
    tap(29); text("Hide AI Summary"); text("AI Summary (Offline Extractive): Confined AlienOS tabs with AlienFS A/B CRC32C and sub-512 KiB Wasm32.");
    tap(29); text("AI Summarize");

    tap(3); text("Media (active)"); text("file:///builtin/alien-media-v16.pdf"); text("Pure-Alien Media (PDF + Audio)");
    tap(71); text("PDF Page 2/3 | Audio: Paused Alien Synth 440Hz");
    tap(80); text("PDF Page 2/3 | Audio: Playing Alien Synth 440Hz");
    tap(81); text("PDF Page 2/3 | Audio: Playing Chord Progression");
    tap(70); text("PDF Page 1/3 | Audio: Playing Chord Progression");
    tap(4); text("Shield (active)"); text("alien://shield/aosn1-aosd1"); text("AlienOS Shield Inspector");
    text("AOSN1+AOSD1 | 683 Lean 4 Proofs | CAP_CANVAS Taint | AlienFS A/B | 0 WebView.");

    tap(11); text("https://example.com"); text("Example Domain");
    tap(61); text("ADML v1 WAL: LSN 2 | Bookmarks: 2");
    tap(12); text("Media (active)");
    tap(5); text("Article (active)"); text("Example Domain");
    tap(6); text("Media (active)");
    tap(7); text("Fixture reloads: 1");
    tap(20); text("Theme: Dark"); assert(am_mock_uikit_find(&ui, ui.root_id)->bg_rgba != light);
    tap(21); text("Dir: LTR");

    tap(11); text("Example Domain");
    tap(22); text("Hide Find"); text("Matches: 0");
    type_text(23, 2, "Example"); text("Match 1/2");
    tap(24); text("Match 2/2");
    tap(24); text("Match 1/2");
    tap(25); text("Find");
    assert(bound(AM_EV_TEXT_CHANGE, 23) == NULL);

    tap(20); text("Theme: Light"); assert(am_mock_uikit_find(&ui, ui.root_id)->bg_rgba == light);
    assert(tick == 36);
    assert(bound(AM_EV_TAP, 1)->node_id == art_btn);
    am_ios_host_destroy(host);
    printf("[PASS] %s native mock V16: mount and %u committed inputs\n", mode, tick);
    return 0;
}
