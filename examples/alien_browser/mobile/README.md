# AlienBrowser V11 on AlienTouch

This native, zero-WebView AlienTouch example integrates **AlienTouch Wave 14C/14D** accessibility annotations (`AM-PROP-A11Y-LABEL`, `AM-PROP-A11Y-ROLE`, `AM-PROP-TEST-ID`), Layout Engine v2 flex-wrap toolbars with live LTR/RTL mirroring (`pack-layout-flags`), and compact UI state across four tabs: **Article**, **Reader**, **Media** (consolidated PDF page fixture and WAV track fixture controls), and **Shield** (`AOSN1 + AOSD1`, TLS 1.3, 0 WebView). Bookmarks open bundled offline fixtures, never live network requests.

The standalone zero-VM Pure Profile DSL demo tracks a simulated `wal-lsn` bookmark counter and bundled PDF/WAV fixture labels with zero ambient capabilities. Separately, [`browser-shell-to-touch-vnode`](../../../lib/browser/touch_bridge.aln), [`browser-shell-to-touch-vnode-v10`](../../../lib/browser/touch_bridge.aln), and [`browser-shell-to-touch-vnode-v11`](../../../lib/browser/touch_bridge.aln) project a live `BrowserShell` into native AlienTouch nodes (`--caps none --strict-types`, zero `!dyn`), and `lib/browser/touch_bridge.aln` exercises real [`lib/db_mobile/log.aln`](../../../lib/db_mobile/log.aln) ADML v1 WAL encoding and decoding (zero custom WAL code) alongside Wave 14C/14D accessibility metadata (`p-a11y-role`, `p-a11y-label`, `p-test-id`, `p-a11y-traits`), LTR/RTL direction badges, and a Reader Mode badge. [`touch-browser-a11y-audit`](../../../lib/browser/touch_bridge.aln) audits the projected tree with `lib/touch/primitives.aln` (`lint-a11y` and `focus-order`) and verifies **0 accessibility issues** across both LTR and RTL layouts.

## Lean Mobile Consolidation & 5-Artifact Size Audit

Consolidating PDF and WAV controls into the single `Media` tab and factoring shared `a11y-btn` / `label` builders keeps all five mobile build targets well under their V11 size ceilings while adding Wave 14C/14D accessibility, RTL layout mirroring, and WAL bookmark tracking:

- AMBC bytecode (`app.ambc`): **9,857 bytes** raw / **4,720 bytes** gzip9 (ceiling `<= 14 KiB`; 437 bytes smaller than V10).
- Generated `--aot-only` C11 source (`app.c`): **143,765 bytes** raw / **13,893 bytes** gzip9 (compiles cleanly with Clang and GCC `-std=c11 -O2 -Wall -Wextra -Werror -DALIEN_TOUCH_AOT_ONLY` and passes `nm` audit with **0 VM/reload/tape symbols**).
- Direct Native iOS `arm64` Mach-O relocatable (`emit_arm64.aln ... ios`): **29,523 bytes** raw / **11,372 bytes** gzip9 (ceiling `<= 35 KiB`).
- Direct Native Android `AArch64` ELF64 relocatable (`emit_arm64.aln ... android`): **34,992 bytes** raw / **11,836 bytes** gzip9 (ceiling `<= 38 KiB`).
- Direct Wasm32 AOT (`emit_wasm.aln`): **21,659 bytes** raw / **6,809 bytes** gzip9 (0 WASI/JS/DOM imports; imports only the AlienTouch `env` runtime ABI).

Both direct ARM64 objects expose `alien_browser_vtable`, `alien_browser_get_vtable`, and `alien_browser_surface_profile` (leading `_` on Mach-O). These are link inputs for the native iOS/Android hosts, not standalone signed executables.

## Build all 5 targets

From the repository root, with the Alien toolchain built:

```sh
app=examples/alien_browser/mobile/alien_browser_mobile.aln
scratch=$(mktemp -d "${TMPDIR:-/tmp}/alien-browser-touch.XXXXXX")

build/alien-run --lib-dir lib examples/touch/emit_bytecode.aln "$app" "$scratch/app.ambc"
build/alien-run --lib-dir lib examples/touch/emit_aot.aln "$app" "$scratch/app.c" alien_browser
build/alien-run --lib-dir lib examples/touch/emit_arm64.aln "$app" "$scratch/ios_arm64.o" alien_browser ios
build/alien-run --lib-dir lib examples/touch/emit_arm64.aln "$app" "$scratch/android_arm64.o" alien_browser android
build/alien-run --lib-dir lib examples/touch/emit_wasm.aln "$app" "$scratch/app.wasm"

file "$scratch/ios_arm64.o" "$scratch/android_arm64.o" "$scratch/app.wasm"
readelf -Ws "$scratch/android_arm64.o" | grep 'GLOBAL.*alien_browser_'
for f in "$scratch"/*; do
  printf "%-20s raw=%7d B  gzip9=%6d B\n" "$(basename "$f")" "$(wc -c < "$f")" "$(gzip -9 -c "$f" | wc -c)"
done
```

## Headless native 21-event smoke test (`--aot-only` + AMBC)

Save this into `"$scratch/smoke_v11.c"`. It replays 21 committed events through the mock UIKit adapter covering all four tabs (`Article`, `Reader`, `Media`, `Shield`), ADML v1 WAL bookmark LSN increments, LTR/RTL toggling, PDF paging, WAV playback and track switching, history Back/Forward/Reload, Dark Mode, and Find-in-Page:

```c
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

static void toggle(unsigned handler, bool on) {
    const AmMockView *v = bound(AM_EV_TOGGLE, handler);
    assert(v && am_ios_host_send_toggle(host, v->node_id, handler,
                                        v->handler_epoch[AM_EV_TOGGLE], on, ++tick) == AM_OK);
    v = bound(AM_EV_TOGGLE, handler);
    assert(v && v->props[AM_PROP_CHECKED] == on);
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
    text("AlienBrowser V11");
    text("[Article]");
    text("https://alienbrowser.dev/v11/article");
    text("Dir: LTR");
    text("ADML v1 WAL: LSN 0 | Bookmarks: 0");
    tap(60); text("Unbookmark"); text("ADML v1 WAL: LSN 1 | Bookmarks: 1");
    tap(64); text("Pure-Alien HTML/CSS layout with Wave 14C/14D a11y, RTL support, and zero WebView.");
    toggle(21, true); text("Dir: RTL");
    tap(2); text("[Reader]"); text("alien://reader/safe-mode"); text("Reader: AlienBrowser V11 Article");
    tap(3); text("[Media]"); text("file:///builtin/alien-media-v11.pdf"); text("Pure-Alien Media (PDF + WAV)");
    tap(71); text("PDF Page 2/3 | Audio: Paused Alien Synth 440Hz");
    tap(80); text("PDF Page 2/3 | Audio: Playing Alien Synth 440Hz");
    tap(81); text("PDF Page 2/3 | Audio: Playing Chord Progression");
    tap(70); text("PDF Page 1/3 | Audio: Playing Chord Progression");
    tap(4); text("[Shield]"); text("alien://shield/aosn1-aosd1"); text("AlienOS Shield Inspector");
    tap(11); text("https://example.com"); text("Example Domain");
    tap(61); text("ADML v1 WAL: LSN 2 | Bookmarks: 2");
    tap(12); text("[Media]");
    tap(5); text("[Article]"); text("Example Domain");
    tap(6); text("[Media]");
    tap(7); text("Fixture reloads: 1");
    toggle(20, true); assert(am_mock_uikit_find(&ui, ui.root_id)->bg_rgba != light);
    toggle(21, false); text("Dir: LTR");
    tap(11); text("Example Domain");
    tap(22); text("Matches: 0");
    const AmMockView *field = bound(AM_EV_TEXT_CHANGE, 23);
    assert(field && am_ios_host_send_text_change(host, field->node_id, 23,
           field->handler_epoch[AM_EV_TEXT_CHANGE], 2, (const uint8_t *)"Example", 7, ++tick) == AM_OK);
    text("Matches: 2");
    assert(tick == 21);
    assert(bound(AM_EV_TAP, 1)->node_id == art_btn);
    am_ios_host_destroy(host);
    printf("[PASS] %s native mock: mount and %u committed inputs\n", mode, tick);
}
```

Compile and audit `--aot-only` (fail-closed check for zero VM/reload/tape symbols) and run BOTH `--aot-only` and AMBC modes:

```sh
# 1. --aot-only C11 binary + fail-closed symbol audit
clang -std=c11 -O2 -Wall -Wextra -Werror -DALIEN_TOUCH_AOT_ONLY -DAM_AOT_ONLY=1 \
  -Iext/touch/core -Iext/touch/ios "$scratch/smoke_v11.c" "$scratch/app.c" \
  ext/touch/core/am_ambp_stream.c ext/touch/core/am_codec.c ext/touch/core/am_layout.c \
  ext/touch/core/am_layout_v2.c ext/touch/core/am_primitives.c ext/touch/core/am_reconcile.c \
  ext/touch/core/am_runtime.c ext/touch/core/am_vm.c \
  ext/touch/ios/am_ios_reconciler.c ext/touch/ios/AMUIKitMockRuntime.c -o "$scratch/smoke_v11_aot_only"
syms=$(nm "$scratch/smoke_v11_aot_only") || exit 1
if printf '%s\n' "$syms" | grep -qE 'am_vm_|am_reload_|am_dev_tape_|am_app_hot_reload'; then echo "FAIL: forbidden VM/reload/tape symbol" >&2; exit 1; fi
"$scratch/smoke_v11_aot_only"

# 2. AMBC bytecode VM binary
clang -std=c11 -O2 -Wall -Wextra -Werror \
  -Iext/touch/core -Iext/touch/ios "$scratch/smoke_v11.c" "$scratch/app.c" \
  ext/touch/core/am_ambp_stream.c ext/touch/core/am_codec.c ext/touch/core/am_layout.c \
  ext/touch/core/am_layout_v2.c ext/touch/core/am_primitives.c ext/touch/core/am_reconcile.c \
  ext/touch/core/am_reload.c ext/touch/core/am_runtime.c ext/touch/core/am_vm.c \
  ext/touch/ios/am_ios_reconciler.c ext/touch/ios/AMUIKitMockRuntime.c -o "$scratch/smoke_v11_ambc"
"$scratch/smoke_v11_ambc" "$scratch/app.ambc"
```

## Bridge & Wave 14C/14D A11y regression checks

```sh
build/alien --caps none --strict-types --check-only --lib-dir lib --file lib/browser/touch_bridge.aln
build/alien --lib-dir lib --file examples/alien_browser/touch_browser_demo.aln --bin "$scratch/touch_browser_demo"
"$scratch/touch_browser_demo" --call main
```

Expect `[PASS]` and return value `0`, verifying AML-to-AlienTouch lowering, 2x2 grid rows, bidirectional `TouchTap` + `TouchScroll`, `touch.primitives` `lint-a11y` = **0 issues**, `focus-order`, LTR/RTL projection, and ADML v1 WAL bookmark summaries.
