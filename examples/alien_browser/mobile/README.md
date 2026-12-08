# AlienBrowser V10 on AlienTouch

This native, zero-WebView AlienTouch example adopts Wave 13B/13D Layout Engine v2 flex-wrap toolbars (`pack-layout-flags`) across four tabs: an offline HTML Article reader, a built-in pure-Alien PDF viewer, a pure-Alien WAV Audio player, and an AlienOS Shield inspector (`AOSN1 + AOSD1`, TLS 1.3, Zstd/Brotli). Bookmarks open four bundled fixtures, not live websites. Browser history, stars, PDF page state, and WAV playback stay in memory. Safe Reader enlarges article text and hides the star control. Find counts case-sensitive, non-overlapping matches in the active content heading and body, not in the browser chrome.

The standalone app uses the checked AlienTouch DSL and requires no capabilities. Separately, [`browser-shell-to-touch-vnode`](../../../lib/browser/touch_bridge.aln) and [`browser-shell-to-touch-vnode-v10`](../../../lib/browser/touch_bridge.aln) project a live `BrowserShell` into native AlienTouch nodes (`--caps none --strict-types`). The V10 bridge renders the multi-tab strip, URL/omni bar, AlienOS Shield badge (`AOSN1 + AOSD1`, TLS 1.3 + Zstd/Brotli), audio/PDF indicator pill, Find bar, and clamped scrollable page body, enforcing fail-closed tab bounds (`vs/sec-tab-slot-ok`) and `os_ui_access` sub-surface confinement (`KIND-SUB`, `LAYER-APP`, `c_in_mask = 0`) before any active-tab access.

The Shield's verification badges refer to the V10 AlienBrowser formal verification and security target (**386** public Lean 4 theorems and **603** security assertions across the V10 suite; see [Lean 4 verification inventory](../../../docs/verification-and-security.md#complete-lean-4-verification-inventory)), not to proofs of the native hosts or this standalone demo.

## Build all targets (AMBC, AOT C11, `--aot-only`, Direct ARM64)

From the repository root, with the Alien toolchain already built. For inspection, use `file`, `llvm-nm` (or macOS `nm` for Mach-O), and `readelf` (or `llvm-readelf` for ELF).

```sh
app=examples/alien_browser/mobile/alien_browser_mobile.aln
scratch=$(mktemp -d "${TMPDIR:-/tmp}/alien-browser-touch.XXXXXX")
export TMPDIR="$scratch"
export ALIEN_DERIVED_CACHE="$scratch/cache"

build/alien-run -O2 examples/touch/touch_cli.aln build "$app" --target ambc --out "$scratch/out-ambc"
build/alien-run -O2 examples/touch/touch_cli.aln build "$app" --target aot-c11 --out "$scratch/out-c11"
build/alien-run -O2 examples/touch/touch_cli.aln build "$app" --target aot-c11 --aot-only --out "$scratch/out-c11-aot-only"
build/alien-run -O2 examples/touch/touch_cli.aln build "$app" --target android-arm64 --aot-only --out "$scratch/out-android-aot-only"
build/alien-run --lib-dir lib examples/touch/emit_arm64.aln "$app" "$scratch/browser_ios_arm64.o" alien_browser ios
build/alien-run --lib-dir lib examples/touch/emit_arm64.aln "$app" "$scratch/browser_android_arm64.o" alien_browser android

file "$scratch/browser_ios_arm64.o" "$scratch/browser_android_arm64.o"
readelf -h "$scratch/browser_android_arm64.o"
readelf -Ws "$scratch/browser_android_arm64.o" | grep 'GLOBAL.*alien_browser_'
wc -c "$scratch/out-ambc/app.ambc" "$scratch/out-c11/app.c" "$scratch/out-android-aot-only/android-arm64.o" "$scratch"/browser_*_arm64.o
```

Observed on Linux:

- AMBC bytecode (`app.ambc`): **10,294 bytes**.
- Generated C11 source (`app.c`, standard and `--aot-only`): **149,060 bytes** (passes release AOT-only symbol audit with **0 VM/reload/tape symbols**).
- Clang AOT-only Android AArch64 ELF64 (`--target android-arm64 --aot-only`): **69,816 bytes** (**0 VM/reload/tape symbols**).
- Direct Native iOS arm64 Mach-O relocatable (`emit_arm64.aln` / `--direct-arm64`): **28,729 bytes**.
- Direct Native Android AArch64 ELF64 relocatable (`emit_arm64.aln` / `--direct-arm64`): **32,904 bytes**.

Both direct ARM64 objects expose the `alien_browser_vtable`, `alien_browser_get_vtable`, and `alien_browser_surface_profile` symbols (leading `_` on Mach-O). These are link inputs for the native hosts, not standalone executables or signed device apps.

## Android APK

Set `JAVA_HOME` to a JDK 17 installation, `ANDROID_HOME` to an SDK with platform `android-35` and build-tools `35.0.0`, and `ANDROID_NDK_HOME` to a Linux x86-64 NDK containing `aarch64-linux-android29-clang`. Then build a local debug APK with the generic AlienTouch SDK activity and this app's AMBC payload:

```sh
build/alien-run -O2 examples/touch/touch_cli.aln build "$app" --target android-apk --out "$scratch/out-apk"
"$ANDROID_HOME/build-tools/35.0.0/apksigner" verify --min-sdk-version 29 "$scratch/out-apk/app.apk"
adb install -r "$scratch/out-apk/app.apk"
adb shell am start -n com.alien.touch.sdk/.AlienPulseFeedActivity
```

The CLI also supports `--release` and `--aot-only` to embed C11 AOT instead of loading AMBC; see the [AlienTouch packaging guide](../../touch/README.md) for signing variables. APK packaging and device launch were not run because the SDK and NDK were not configured on the verification host.

## Headless native 25-event smoke test

Paste this into `"$scratch/smoke.c"`. It replays 25 committed events through the repository's mock UIKit adapter (covering all 4 tabs, PDF paging, WAV playback and track cycling, history Back/Forward/Reload, Dark Mode, Safe Reader stale-tap rejection, and Find-in-Page) and checks the mounted tree. It needs neither Xcode nor Android tools.

```c
#include "AMUIKitMockRuntime.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>

extern const AmAotVTable am_aot_vtable;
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

static void toggle(unsigned handler, bool on) {
    const AmMockView *v = bound(AM_EV_TOGGLE, handler);
    assert(v && am_ios_host_send_toggle(host, v->node_id, handler,
                                        v->handler_epoch[AM_EV_TOGGLE], on, ++tick) == AM_OK);
    v = bound(AM_EV_TOGGLE, handler);
    assert(v && v->props[AM_PROP_CHECKED] == on);
}

static void reader_then_stale_star(void) {
    const AmMockView *reader = bound(AM_EV_TOGGLE, 21);
    const AmMockView *star = bound(AM_EV_TAP, 61);
    assert(reader && star);
    AmApp *app = am_ios_host_app(host);
    uint32_t epoch = am_app_committed_view_epoch(app);
    uint8_t packet[AM_AMEV_HDR_SIZE + 2 * AM_AMEV_REC_HDR_SIZE];
    int pos = am_amev_write_header(packet, sizeof(packet), 0, epoch,
                                  am_app_committed_frame_seq(app), 2);
    assert(pos > 0);
    AmEvRec r = {.kind = AM_EV_TOGGLE, .target_node_id = reader->node_id,
                 .handler_id = 21, .timestamp_ms = ++tick, .arg1 = 1, .arg3 = (int32_t)epoch};
    int n = am_amev_write_record(packet + pos, sizeof(packet) - (size_t)pos, &r);
    assert(n > 0);
    pos += n;
    r = (AmEvRec){.kind = AM_EV_TAP, .target_node_id = star->node_id,
                  .handler_id = 61, .timestamp_ms = ++tick, .arg3 = (int32_t)epoch};
    n = am_amev_write_record(packet + pos, sizeof(packet) - (size_t)pos, &r);
    assert(n > 0 && am_ios_host_step_raw(host, packet, (size_t)(pos + n)) == AM_OK);
    assert(bound(AM_EV_TOGGLE, 21)->props[AM_PROP_CHECKED] == 1);
    assert(!bound(AM_EV_TAP, 61));
}

int main(int argc, char **argv) {
    const char *mode = argc == 2 ? "AMBC" : "C11 AOT";
    assert(argc == 1 || argc == 2);
    am_mock_uikit_init(&ui);
    AMUIKitOps ops = am_mock_uikit_ops();
    host = am_ios_host_create(0, &ops, &ui);
    assert(host);
    if (argc == 2) {
        uint8_t bytes[32768];
        FILE *f = fopen(argv[1], "rb");
        assert(f);
        size_t n = fread(bytes, 1, sizeof(bytes), f);
        assert(n > 0 && feof(f) && !ferror(f));
        assert(fclose(f) == 0 && am_ios_host_load_bytecode(host, bytes, n) == AM_OK);
    } else {
        assert(am_ios_host_register_aot(host, &am_aot_vtable) == AM_OK);
    }
    assert(am_ios_host_send_viewport(host, 390 * 16, 844 * 16, 0, 0, 16) == AM_OK);
    uint32_t art_btn = bound(AM_EV_TAP, 1)->node_id;
    int32_t light = am_mock_uikit_find(&ui, ui.root_id)->bg_rgba;
    text("https://alienbrowser.dev/v10/article");
    text("[Article]");
    text("AOSN1+AOSD1 | TLS 1.3 | Zstd/Brotli | 0 WebView | 386 Lean 4");
    text("Media: Standby (PDF / WAV ready)");
    tap(60); text("Unstar bookmark");
    tap(64); text("About this snapshot: pure-Alien HTML/CSS layout with zero WebView and no remote requests.");
    tap(2); text("[PDF]"); text("file:///builtin/alienbrowser-v10.pdf"); text("PDF Viewer: Page 1/3"); text("PDF: Page 1/3 (Pure Alien)");
    tap(71); text("PDF Viewer: Page 2/3"); text("PDF: Page 2/3 (Pure Alien)");
    tap(71); text("PDF Viewer: Page 3/3");
    tap(70); text("PDF Viewer: Page 2/3");
    tap(3); text("[Audio]"); text("file:///builtin/alien-synth-44k.wav"); text("Pure-Alien WAV Audio");
    tap(80); text("Pause WAV"); text("Audio: Playing (Track 1: Alien Synth 440Hz (PCM 44.1 kHz))");
    tap(81); text("Playing | Track 2: Chord Progression (PCM 44.1 kHz)");
    tap(80); text("Play WAV"); text("Media: Standby (PDF / WAV ready)");
    tap(4); text("[Shield]"); text("alien://shield/aosn1-aosd1"); text("AlienOS Shield Inspector");
    tap(11); text("https://example.com"); text("Example Domain");
    tap(12); text("[PDF]");
    tap(13); text("[Audio]");
    tap(5); text("[PDF]");
    tap(6); text("[Audio]");
    tap(7); text("Fixture reloads: 1");
    toggle(20, true); assert(am_mock_uikit_find(&ui, ui.root_id)->bg_rgba != light);
    tap(11); text("Example Domain");
    tap(61); text("Unstar bookmark");
    reader_then_stale_star();
    toggle(21, false); text("Unstar bookmark");
    tap(22); text("Matches: 0");
    const AmMockView *field = bound(AM_EV_TEXT_CHANGE, 23);
    assert(field && am_ios_host_send_text_change(host, field->node_id, 23,
           field->handler_epoch[AM_EV_TEXT_CHANGE], 2, (const uint8_t *)"Example", 7, ++tick) == AM_OK);
    text("Matches: 2");
    assert(tick == 25);
    assert(bound(AM_EV_TAP, 1)->node_id == art_btn);
    am_ios_host_destroy(host);
    printf("[PASS] %s native mock: mount and %u committed inputs\n", mode, tick);
}
```

```sh
clang -std=c11 -O2 -Wall -Wextra -Werror -Iext/touch/core -Iext/touch/ios \
  "$scratch/smoke.c" "$scratch/out-c11/app.c" \
  ext/touch/core/am_ambp_stream.c ext/touch/core/am_codec.c ext/touch/core/am_layout.c \
  ext/touch/core/am_layout_v2.c ext/touch/core/am_reconcile.c \
  ext/touch/core/am_reload.c ext/touch/core/am_runtime.c ext/touch/core/am_vm.c \
  ext/touch/ios/am_ios_reconciler.c ext/touch/ios/AMUIKitMockRuntime.c -o "$scratch/smoke"
"$scratch/smoke"
"$scratch/smoke" "$scratch/out-ambc/app.ambc"
```

C11 AOT and AMBC each passed mount and **25 replayed inputs** (`[PASS] C11 AOT native mock: mount and 25 committed inputs`, `[PASS] AMBC native mock: mount and 25 committed inputs`). The test verifies all four tabs, PDF pagination, WAV playback and track switching, history navigation, reload, Dark Mode, Find results, and stable widget identity, and checks that enabling Safe Reader blocks a stale star tap in the same batch.

## Bridge regression checks

```sh
build/alien --caps none --strict-types --check-only --lib-dir lib --file lib/browser/touch_bridge.aln
build/alien --lib-dir lib -O2 --file examples/alien_browser/touch_browser_demo.aln --bin "$scratch/touch_browser_demo"
"$scratch/touch_browser_demo" --call main
build/alien --lib-dir lib -O1 --file tests/browser/test_browser_security.aln --bin "$scratch/browser_security"
"$scratch/browser_security" --call main
```

Expect `[PASS]` and a printed return value of `0` for each native test. The full V10 security suite passes **603/603 assertions**, and `touch_browser_demo` passed all AML-to-AlienTouch lowering, grid, dispatch, and A11y checks.
