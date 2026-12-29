# AlienBrowser V16 on AlienTouch

This native, zero-WebView AlienTouch example targets **AlienTouch Wave 19E** (`--release --aot-only --a11y-strict`) with canonical Android/iOS accessibility roles (`"header"`, `"button"`, `"text"`), Layout Engine v2 flex-wrap toolbars with live LTR/RTL mirroring (`pack-layout-flags`), `prefers-color-scheme` Dark/Light theme toggling, a Find-in-Page bar (toggle, `Match cur/total` counter, `Next`, and `Close` actions), an Omnibox instant bookmark/history prefix filter, a multi-line quick-note textarea with live preview (`max-lines = 4`), a simulated offline ADMC v1 sync fixture (`Sim Sync ADMC` button + `Standby (0 B / 256 KiB)` / `Simulated sync OK` pill), and four tabs: **Article**, **Reader**, **Media** (consolidated PDF page fixture and WAV track fixture controls), and **Shield** (`AOSN1 + AOSD1`, TLS 1.3, 0 WebView). Bookmarks and simulated sync taps operate strictly on bundled offline fixtures, never live network requests.

The standalone zero-VM Pure Profile DSL demo packs UI flags (including ADMC v1 sync passes) into a compact 2-struct (`Ui` + `State`) model with zero ambient capabilities and passes `touch_cli.aln a11y-lint --strict` with **0 accessibility issues**. Separately, [`browser-shell-to-touch-vnode`](../../../lib/browser/touch_bridge.aln), [`browser-shell-to-touch-vnode-v10`](../../../lib/browser/touch_bridge.aln), [`browser-shell-to-touch-vnode-v11`](../../../lib/browser/touch_bridge.aln), [`browser-shell-to-touch-vnode-v12`](../../../lib/browser/touch_bridge.aln), and [`browser-shell-to-touch-vnode-v13`](../../../lib/browser/touch_bridge.aln) project a live `BrowserShell` into native AlienTouch nodes (`--caps none --strict-types`, zero `!dyn`). `lib/browser/touch_bridge.aln` reuses [`browser.storage_wal`](../../../lib/browser/storage_mods/storage_wal.aln) (`lib/db_mobile/log.aln`) for ADML v1 WAL bookmark persistence and Omnibox prefix filtering (`touch-omnibox-filter`, `touch-wal-bookmarks-filter`), adds [`touch-admc-sync-pill`](../../../lib/browser/touch_bridge.aln) and a multi-line quick-note textarea + preview, and [`touch-browser-a11y-audit`](../../../lib/browser/touch_bridge.aln) verifies **0 accessibility issues** via `lib/touch/runtime_mods/primitives.aln` (`lint-a11y` and `focus-order`) across both Dark/LTR and Light/RTL layouts.

## Lean Mobile Consolidation & 5-Artifact Wave 19E Size Audit

Bit-packing UI toggles, media counters, and ADMC v1 sync passes into `Ui-flags` and sharing `box-style`, `ctrl-style`, `a11y-btn`, `a11y-field`, and `label` keeps all five mobile artifacts compact while adding the multi-line quick-note textarea preview and ADMC v1 sync status pill:

- AMBC bytecode (`app.ambc`): **11,659 bytes** raw / **5,740 bytes** gzip9 (target: `< 12 KiB` raw / `< 6 KiB` gzip9).
- Generated `--aot-only` C11 source (`app.c`): **179,571 bytes** raw / **17,750 bytes** gzip9; Apple Clang `-O2` object **46,464 bytes** (`18,417 bytes` gzip9; target: `< 180 KiB` raw C11 / `< 20 KiB` gzip9, `< 48 KiB` `-O2` object; compiles cleanly with `cc -std=c11 -O2 -Wall -Wextra -Werror -DALIEN_TOUCH_AOT_ONLY -DAM_AOT_ONLY=1` and passes fail-closed `nm -g` audit with **0 VM/reload/tape symbols**).
- Direct Native iOS `arm64` Mach-O relocatable (`ios-arm64.o`, `emit_arm64.aln ... ios`): **37,454 bytes** raw / **14,390 bytes** gzip9 (target: `< 40 KiB` raw / `< 16 KiB` gzip9).
- Direct Native Android `AArch64` ELF64 relocatable (`android-arm64.o`, `emit_arm64.aln ... android`): **43,320 bytes** raw / **14,913 bytes** gzip9 (target: `< 44 KiB` raw / `< 16 KiB` gzip9).
- Direct Wasm32 AOT (`app.aot.wasm`, `emit_wasm.aln`): **14,386 bytes** raw / **6,306 bytes** gzip9 (target: `< 24 KiB` raw / `< 8 KiB` gzip9; 0 WASI/JS/DOM imports; imports only the AlienTouch `env` runtime ABI).

Both direct ARM64 objects expose `alien_browser_vtable`, `alien_browser_get_vtable`, and `alien_browser_surface_profile` (leading `_` on Mach-O). These are link inputs for native iOS/Android hosts, not standalone signed executables.

## Build all 5 targets (`--release --aot-only --a11y-strict`)

From the repository root, with the Alien toolchain built:

```sh
app=examples/alien_browser/mobile/alien_browser_mobile.aln
scratch=$(mktemp -d "${TMPDIR:-/tmp}/alien-browser-touch.XXXXXX")

# Strict accessibility lint (0 findings required)
./build/alien-run --lib-dir lib examples/touch/touch_cli.aln a11y-lint --strict "$app"

# CLI release AOT-only + a11y-strict builds (C11 + Wasm32)
./build/alien-run --lib-dir lib examples/touch/touch_cli.aln build "$app" --target aot-c11 --out "$scratch/cli_c11" --release --aot-only --a11y-strict
./build/alien-run --lib-dir lib examples/touch/touch_cli.aln build "$app" --target wasm --out "$scratch/cli_wasm" --release --aot-only --a11y-strict

# Direct 5-artifact emission
./build/alien-run --lib-dir lib examples/touch/emit_bytecode.aln "$app" "$scratch/app.ambc"
./build/alien-run --lib-dir lib examples/touch/emit_aot.aln "$app" "$scratch/app.c" alien_browser
./build/alien-run --lib-dir lib examples/touch/emit_arm64.aln "$app" "$scratch/ios_arm64.o" alien_browser ios
./build/alien-run --lib-dir lib examples/touch/emit_arm64.aln "$app" "$scratch/android_arm64.o" alien_browser android
./build/alien-run --lib-dir lib examples/touch/emit_wasm.aln "$app" "$scratch/app.wasm"

for f in "$scratch"/app.ambc "$scratch"/app.c "$scratch"/ios_arm64.o "$scratch"/android_arm64.o "$scratch"/app.wasm; do
  printf "%-20s raw=%7d B  gzip9=%6d B\n" "$(basename "$f")" "$(wc -c < "$f")" "$(gzip -9 -c "$f" | wc -c)"
done
```

## Headless native C-ABI smoke tests (`--aot-only` + AMBC)

[`smoke_v17.aln`](smoke_v17.aln) (Gate 18) replays 36 committed inputs through the mock UIKit adapter covering all four tabs (`Article`, `Reader` + Reader AI toggle, `Media`, `Shield`), ADMC v2 sync passes, multi-line quick-note textarea input and preview, ADML v1 WAL bookmark LSN increments, Omnibox instant prefix filtering, LTR/RTL toggling, PDF paging, WAV playback and track switching, history Back/Forward/Reload, `prefers-color-scheme` Dark/Light theme toggling, Find-in-Page (`Next` match cycling + `Close`), and direct native AOT calls into the shared `browser.web_v17` engine (`mobile_v17_engine.aln`). [`smoke_v18.aln`](smoke_v18.aln) (Gate 23) validates the V18 native AOT engine (`mobile_v18_engine.aln`, 16/16 checks).

Run the [native smoke runner](../../../tests/browser/run_mobile_smokes.aln) from the repository root with `cc` and `nm` on `PATH`. Append `v17` or `v18` to run just that version. No Node or device is required.

```sh
./build/alien-run --lib-dir lib --lib-dir tests/touch tests/browser/run_mobile_smokes.aln
```

At both `-O1` and `-O2`, the Alien callers use `extern-c` against separately compiled `--lib --caps none --strict-types` engines. V17 reuses the Touch test ABI for mock UIKit access, audits the AOT-only binary with `nm -g` for the app vtable and zero VM/reload/tape symbols, then runs the same replay in AMBC mode.

## Bridge & A11y regression checks

```sh
build/alien --caps none --strict-types --check-only --lib-dir lib --file lib/browser/touch_bridge.aln
./build/alien-run --lib-dir lib examples/alien_browser/touch_browser_demo.aln
```

Expect `[PASS]` and exit code `0`, verifying AML-to-AlienTouch lowering, 2x2 grid rows, bidirectional `TouchTap` + `TouchScroll`, `touch.primitives` `lint-a11y` = **0 issues**, `focus-order`, Find-in-Page `1/2 -> 2/2` + `Next`/`Close`, Omnibox instant prefix filtering over ADML v1 WAL bookmarks, multi-line quick-note textarea preview, ADMC v1 sync status pill, Dark/Light `prefers-color-scheme`, and LTR/RTL projection.
