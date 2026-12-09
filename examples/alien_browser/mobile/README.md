# AlienBrowser V12 on AlienTouch

This native, zero-WebView AlienTouch example targets **AlienTouch Wave 17E** (`--release --aot-only --a11y-strict`) with canonical Android/iOS accessibility roles (`"header"`, `"button"`, `"text"`), Layout Engine v2 flex-wrap toolbars with live LTR/RTL mirroring (`pack-layout-flags`), `prefers-color-scheme` Dark/Light theme toggling, a Find-in-Page bar (toggle, `Match cur/total` counter, `Next`, and `Close` actions), an Omnibox instant bookmark/history prefix filter, and four tabs: **Article**, **Reader**, **Media** (consolidated PDF page fixture and WAV track fixture controls), and **Shield** (`AOSN1 + AOSD1`, TLS 1.3, 0 WebView). Bookmarks open bundled offline fixtures, never live network requests.

The standalone zero-VM Pure Profile DSL demo packs UI flags into a compact 2-struct (`Ui` + `State`) model with zero ambient capabilities and passes `touch_cli.aln a11y-lint --strict` with **0 accessibility issues**. Separately, [`browser-shell-to-touch-vnode`](../../../lib/browser/touch_bridge.aln), [`browser-shell-to-touch-vnode-v10`](../../../lib/browser/touch_bridge.aln), [`browser-shell-to-touch-vnode-v11`](../../../lib/browser/touch_bridge.aln), and [`browser-shell-to-touch-vnode-v12`](../../../lib/browser/touch_bridge.aln) project a live `BrowserShell` into native AlienTouch nodes (`--caps none --strict-types`, zero `!dyn`, `<= 650 LOC`). `lib/browser/touch_bridge.aln` reuses [`browser.storage_wal`](../../../lib/browser/storage_wal.aln) (`lib/db_mobile/log.aln`) for ADML v1 WAL bookmark persistence and Omnibox prefix filtering (`touch-omnibox-filter`, `touch-wal-bookmarks-filter`), and [`touch-browser-a11y-audit`](../../../lib/browser/touch_bridge.aln) verifies **0 accessibility issues** via `lib/touch/primitives.aln` (`lint-a11y` and `focus-order`) across both Dark/LTR and Light/RTL layouts.

## Lean Mobile Consolidation & 5-Artifact Wave 17E Size Audit

Bit-packing UI toggles and media counters into `Ui-flags` and sharing `box-style`, `ctrl-style`, `a11y-btn`, `a11y-field`, and `label` keeps all five mobile artifacts under their Wave 17E ceilings while adding Find-in-Page `Next`/`Close`, Omnibox instant prefix filtering, and `prefers-color-scheme` Dark/Light toggling:

- AMBC bytecode (`app.ambc`): **10,380 bytes** raw / **5,151 bytes** gzip9 (target `<= 10.5 KiB` raw).
- Generated `--aot-only` C11 source (`app.c`): **158,371 bytes** raw / **15,919 bytes** gzip9 (target `<= 160 KiB` raw; compiles cleanly with `cc -std=c11 -O2 -Wall -Wextra -Werror -DALIEN_TOUCH_AOT_ONLY -DAM_AOT_ONLY=1` and passes fail-closed `nm -g` audit with **0 VM/reload/tape symbols**).
- Direct Native iOS `arm64` Mach-O relocatable (`emit_arm64.aln ... ios`): **33,102 bytes** raw / **12,944 bytes** gzip9 (target `<= 34 KiB` raw).
- Direct Native Android `AArch64` ELF64 relocatable (`emit_arm64.aln ... android`): **38,320 bytes** raw / **13,317 bytes** gzip9 (target `<= 39 KiB` raw).
- Direct Wasm32 AOT (`emit_wasm.aln`): **22,677 bytes** raw / **7,350 bytes** gzip9 (target `<= 24 KiB` raw; 0 WASI/JS/DOM imports; imports only the AlienTouch `env` runtime ABI).

Both direct ARM64 objects expose `alien_browser_vtable`, `alien_browser_get_vtable`, and `alien_browser_surface_profile` (leading `_` on Mach-O). These are link inputs for native iOS/Android hosts, not standalone signed executables.

## Build all 5 targets (Wave 17E `--release --aot-only --a11y-strict`)

From the repository root, with the Alien toolchain built:

```sh
app=examples/alien_browser/mobile/alien_browser_mobile.aln
scratch=$(mktemp -d "${TMPDIR:-/tmp}/alien-browser-touch.XXXXXX")

# Strict accessibility lint (0 findings required)
./build/alien-run --lib-dir lib examples/touch/touch_cli.aln a11y-lint --strict "$app"

# Wave 17E CLI release AOT-only + a11y-strict builds (AMBC + Wasm32)
./build/alien-run --lib-dir lib examples/touch/touch_cli.aln build "$app" --target ambc --out "$scratch/cli" --release --aot-only --a11y-strict
./build/alien-run --lib-dir lib examples/touch/touch_cli.aln build "$app" --target wasm --out "$scratch/cli" --release --aot-only --a11y-strict

# Direct 5-artifact emission
./build/alien-run --lib-dir lib examples/touch/emit_bytecode.aln "$app" "$scratch/app.ambc"
./build/alien-run --lib-dir lib examples/touch/emit_aot.aln "$app" "$scratch/app.c" alien_browser
./build/alien-run --lib-dir lib examples/touch/emit_arm64.aln "$app" "$scratch/ios_arm64.o" alien_browser ios
./build/alien-run --lib-dir lib examples/touch/emit_arm64.aln "$app" "$scratch/android_arm64.o" alien_browser android
./build/alien-run --lib-dir lib examples/touch/emit_wasm.aln "$app" "$scratch/app.wasm"

file "$scratch/ios_arm64.o" "$scratch/android_arm64.o" "$scratch/app.wasm"
readelf -Ws "$scratch/android_arm64.o" | grep 'GLOBAL.*alien_browser_'
for f in "$scratch"/app.ambc "$scratch"/app.c "$scratch"/ios_arm64.o "$scratch"/android_arm64.o "$scratch"/app.wasm; do
  printf "%-20s raw=%7d B  gzip9=%6d B\n" "$(basename "$f")" "$(wc -c < "$f")" "$(gzip -9 -c "$f" | wc -c)"
done
```

## Headless native 29-event smoke test (`--aot-only` + AMBC)

Save this into `"$scratch/smoke_v12.c"`. It replays 29 committed events through the mock UIKit adapter covering all four tabs (`Article`, `Reader`, `Media`, `Shield`), ADML v1 WAL bookmark LSN increments, Omnibox instant prefix filtering, LTR/RTL toggling, PDF paging, WAV playback and track switching, history Back/Forward/Reload, `prefers-color-scheme` Dark/Light theme toggling, and Find-in-Page (`Next` match cycling + `Close`):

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
    text("AlienBrowser V12");
    text("Article (active)");
    text("https://alienbrowser.dev/v12/article");
    text("Theme: Light");
    text("Dir: LTR");
    text("Omnibox: Search bookmarks/history");
    text("ADML v1 WAL: LSN 0 | Bookmarks: 0");

    tap(60); text("Unbookmark"); text("ADML v1 WAL: LSN 1 | Bookmarks: 1");
    tap(64); text("Pure-Alien HTML/CSS layout with Wave 17E a11y, RTL support, and zero WebView.");

    type_text(26, 2, "ex"); text("Omnibox (1): example.com");
    type_text(26, 4, "e"); text("Omnibox (2): example.com");
    type_text(26, 6, "zzz"); text("Omnibox (0): no match");
    type_text(26, 8, ""); text("Omnibox: Search bookmarks/history");

    tap(21); text("Dir: RTL");
    tap(2); text("Reader (active)"); text("alien://reader/safe-mode"); text("Reader: AlienBrowser V12 Article");
    tap(3); text("Media (active)"); text("file:///builtin/alien-media-v12.pdf"); text("Pure-Alien Media (PDF + WAV)");
    tap(71); text("PDF Page 2/3 | Audio: Paused Alien Synth 440Hz");
    tap(80); text("PDF Page 2/3 | Audio: Playing Alien Synth 440Hz");
    tap(81); text("PDF Page 2/3 | Audio: Playing Chord Progression");
    tap(70); text("PDF Page 1/3 | Audio: Playing Chord Progression");
    tap(4); text("Shield (active)"); text("alien://shield/aosn1-aosd1"); text("AlienOS Shield Inspector");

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
    assert(tick == 29);
    assert(bound(AM_EV_TAP, 1)->node_id == art_btn);
    am_ios_host_destroy(host);
    printf("[PASS] %s native mock: mount and %u committed inputs\n", mode, tick);
}
```

Compile and audit `--aot-only` (fail-closed `nm -g` check for zero VM/reload/tape symbols) and run BOTH `--aot-only` and AMBC modes:

```sh
# 1. --aot-only C11 binary + fail-closed nm -g symbol audit
cc -std=c11 -O2 -Wall -Wextra -Werror -DALIEN_TOUCH_AOT_ONLY -DAM_AOT_ONLY=1 \
  -Iext/touch/core -Iext/touch/ios "$scratch/smoke_v12.c" "$scratch/app.c" \
  ext/touch/core/am_ambp_stream.c ext/touch/core/am_codec.c ext/touch/core/am_layout.c \
  ext/touch/core/am_layout_v2.c ext/touch/core/am_primitives.c ext/touch/core/am_reconcile.c \
  ext/touch/core/am_runtime.c ext/touch/core/am_vm.c \
  ext/touch/ios/am_ios_reconciler.c ext/touch/ios/AMUIKitMockRuntime.c -o "$scratch/smoke_v12_aot_only"
syms=$(nm -g "$scratch/smoke_v12_aot_only") || exit 1
if printf '%s\n' "$syms" | grep -qE 'am_vm_|am_reload_|am_dev_tape_|am_app_hot_reload'; then echo "FAIL: forbidden VM/reload/tape symbol" >&2; exit 1; fi
"$scratch/smoke_v12_aot_only"

# 2. AMBC bytecode VM binary
cc -std=c11 -O2 -Wall -Wextra -Werror \
  -Iext/touch/core -Iext/touch/ios "$scratch/smoke_v12.c" "$scratch/app.c" \
  ext/touch/core/am_ambp_stream.c ext/touch/core/am_codec.c ext/touch/core/am_layout.c \
  ext/touch/core/am_layout_v2.c ext/touch/core/am_primitives.c ext/touch/core/am_reconcile.c \
  ext/touch/core/am_reload.c ext/touch/core/am_runtime.c ext/touch/core/am_vm.c \
  ext/touch/ios/am_ios_reconciler.c ext/touch/ios/AMUIKitMockRuntime.c -o "$scratch/smoke_v12_ambc"
"$scratch/smoke_v12_ambc" "$scratch/app.ambc"
```

## Bridge & Wave 17E A11y regression checks

```sh
build/alien --caps none --strict-types --check-only --lib-dir lib --file lib/browser/touch_bridge.aln
./build/alien-run --lib-dir lib examples/alien_browser/touch_browser_demo.aln
```

Expect `[PASS]` and exit code `0`, verifying AML-to-AlienTouch lowering, 2x2 grid rows, bidirectional `TouchTap` + `TouchScroll`, `touch.primitives` `lint-a11y` = **0 issues**, `focus-order`, Find-in-Page `1/2 -> 2/2` + `Next`/`Close`, Omnibox instant prefix filtering over ADML v1 WAL bookmarks, Dark/Light `prefers-color-scheme`, and LTR/RTL projection.
