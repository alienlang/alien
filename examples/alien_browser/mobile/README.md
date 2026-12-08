# AlienBrowser on AlienTouch

This native, zero-WebView example has Home, Reader, and Shield tabs. Bookmarks open four bundled fixtures, not live websites. The dashboard's counter, browser history, and stars stay in memory. Safe Reader enlarges article text and hides the star control. Find counts case-sensitive, non-overlapping matches in the active content heading and body, not in the browser chrome.

The standalone app uses the checked AlienTouch DSL and requires no capabilities. Separately, [`browser-shell-to-touch-vnode`](../../../lib/browser/touch_bridge.aln) projects a live `BrowserShell` into native nodes. It preserves the active document's reactive values and uses the existing AML widget subset, not full BrowserShell layout parity. Its chrome is display-only. Callers dispatch `EvToggleReader` via `shell-step` to extract an article; the bridge's `reader-mode` flag only enables the badge for an already committed reader document.

The Shield's proof count refers to the [350 public AlienBrowser Lean theorems](../../../docs/verification-and-security.md#complete-lean-4-verification-inventory), not to proofs of the native hosts or this demo.

## Build all four targets

From the repository root, with the Alien toolchain already built. For inspection, use `file`, `llvm-nm` (or macOS `nm` for Mach-O), and `readelf` (or `llvm-readelf` for ELF).

```sh
app=examples/alien_browser/mobile/alien_browser_mobile.aln
scratch=$(mktemp -d "${TMPDIR:-/tmp}/alien-browser-touch.XXXXXX")
export TMPDIR="$scratch"
export ALIEN_DERIVED_CACHE="$scratch/cache"

build/alien-run -O2 examples/touch/touch_cli.aln build "$app" --target ambc --out "$scratch/out-ambc"
build/alien-run -O2 examples/touch/touch_cli.aln build "$app" --target aot-c11 --out "$scratch/out-c11"
build/alien-run --lib-dir lib examples/touch/emit_arm64.aln "$app" "$scratch/browser_ios_arm64.o" alien_browser ios
build/alien-run --lib-dir lib examples/touch/emit_arm64.aln "$app" "$scratch/browser_android_arm64.o" alien_browser android

file "$scratch/browser_ios_arm64.o" "$scratch/browser_android_arm64.o"
llvm-nm -g "$scratch/browser_ios_arm64.o"
readelf -h "$scratch/browser_android_arm64.o"
readelf -Ws "$scratch/browser_android_arm64.o" | grep 'GLOBAL.*alien_browser_'
wc -c "$scratch/out-ambc/app.ambc" "$scratch/out-c11/app.c" "$scratch"/browser_*_arm64.o
```

Observed on Linux:

- AMBC bytecode: **7,585 bytes**.
- Generated C11 source: **113,706 bytes**.
- iOS arm64 Mach-O relocatable: **22,898 bytes**.
- Android AArch64 ELF64 relocatable: **26,088 bytes**.

Both objects expose the `alien_browser_vtable`, `alien_browser_get_vtable`, and `alien_browser_surface_profile` symbols (leading `_` on Mach-O). These are link inputs for the native hosts, not standalone executables or signed device apps.

## Android APK

Set `JAVA_HOME` to a JDK 17 installation, `ANDROID_HOME` to an SDK with platform `android-35` and build-tools `35.0.0`, and `ANDROID_NDK_HOME` to a Linux x86-64 NDK containing `aarch64-linux-android29-clang`. Then build a local debug APK with the generic AlienTouch SDK activity and this app's AMBC payload:

```sh
build/alien-run -O2 examples/touch/touch_cli.aln build "$app" --target android-apk --out "$scratch/out-apk"
"$ANDROID_HOME/build-tools/35.0.0/apksigner" verify --min-sdk-version 29 "$scratch/out-apk/app.apk"
adb install -r "$scratch/out-apk/app.apk"
adb shell am start -n com.alien.touch.sdk/.AlienPulseFeedActivity
```

The CLI also supports `--release` to embed C11 AOT instead of loading AMBC; see the [AlienTouch packaging guide](../../touch/README.md) for signing variables. APK packaging and device launch were not run because the SDK and NDK were not configured on the verification host.

## Headless native smoke test

Paste this into `"$scratch/smoke.c"`. It sends events through the repository's mock UIKit adapter and checks the mounted tree. It needs neither Xcode nor Android tools.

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
    const AmMockView *star = bound(AM_EV_TAP, 63);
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
                  .handler_id = 63, .timestamp_ms = ++tick, .arg3 = (int32_t)epoch};
    n = am_amev_write_record(packet + pos, sizeof(packet) - (size_t)pos, &r);
    assert(n > 0 && am_ios_host_step_raw(host, packet, (size_t)(pos + n)) == AM_OK);
    assert(bound(AM_EV_TOGGLE, 21)->props[AM_PROP_CHECKED] == 1);
    assert(!bound(AM_EV_TAP, 63));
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
    assert(am_ios_host_send_viewport(host, 320 * 16, 360 * 16, 0, 0, 16) == AM_OK);
    uint32_t home = bound(AM_EV_TAP, 1)->node_id;
    int32_t light = am_mock_uikit_find(&ui, ui.root_id)->bg_rgba;
    text("aml://home"); text("[Home]"); text("0 WebView | 350 Lean 4 Proofs | Pure Alien");
    tap(30); text("AML counter: 1");
    tap(2); text("[Reader]"); text("AML Field Notes");
    tap(3); text("[Shield]"); text("Security / DevTools");
    tap(11); text("https://example.com"); text("Example Domain");
    tap(12); text("https://news.ycombinator.com");
    tap(13); text("https://en.wikipedia.org");
    tap(4); text("Hacker News Reader");
    tap(5); text("Wikipedia Reader");
    tap(6); text("Fixture reloads: 1");
    toggle(20, true); assert(am_mock_uikit_find(&ui, ui.root_id)->bg_rgba != light);
    tap(63); text("Unstar bookmark");
    reader_then_stale_star();
    toggle(21, false); text("Unstar bookmark");
    tap(22); text("Matches: 0");
    const AmMockView *field = bound(AM_EV_TEXT_CHANGE, 23);
    assert(field && am_ios_host_send_text_change(host, field->node_id, 23,
           field->handler_epoch[AM_EV_TEXT_CHANGE], 2, (const uint8_t *)"offline", 7, ++tick) == AM_OK);
    text("Matches: 1");
    tap(67); text("Matches: 0");
    tap(3); tap(6); text("[Shield]"); text("Fixture reloads: 2");
    tap(1); text("AML counter: 1");
    assert(bound(AM_EV_TAP, 1)->node_id == home);
    am_ios_host_destroy(host);
    printf("[PASS] %s native mock: mount and %u committed inputs\n", mode, tick);
}
```

```sh
clang -std=c11 -O2 -Wall -Wextra -Werror -Iext/touch/core -Iext/touch/ios \
  "$scratch/smoke.c" "$scratch/out-c11/app.c" \
  ext/touch/core/am_codec.c ext/touch/core/am_layout.c ext/touch/core/am_reconcile.c \
  ext/touch/core/am_reload.c ext/touch/core/am_runtime.c ext/touch/core/am_vm.c \
  ext/touch/ios/am_ios_reconciler.c ext/touch/ios/AMUIKitMockRuntime.c -o "$scratch/smoke"
"$scratch/smoke"
"$scratch/smoke" "$scratch/out-ambc/app.ambc"
```

C11 AOT and AMBC each passed mount and **20 replayed inputs**. The test verifies tab switches, history, reload, preferences, Find results, and stable widget identity. It also checks that enabling Safe Reader blocks a stale star tap in the same batch. It does not certify on-device layout or performance.

## Bridge regression checks

```sh
build/alien --caps none --strict-types --check-only --lib-dir lib --file lib/browser/touch_bridge.aln
build/alien --lib-dir lib -O2 --file examples/alien_browser/touch_browser_demo.aln --bin "$scratch/touch_browser_demo"
"$scratch/touch_browser_demo" --call main
build/alien --lib-dir lib -O1 --file tests/browser/test_browser_security.aln --bin "$scratch/browser_security"
"$scratch/browser_security" --call main
```

Expect `[PASS]` and a printed return value of `0` for each native test. The security suite passed **567/567 assertions**.
