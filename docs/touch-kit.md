# AlienTouch Kit (`touch_kit`): Opt-In UI and App Services Guide

> **Start here:** **[Core AlienTouch Guide](touch.md)** | **[Quickstart](touch-quickstart.md)** | **[SwiftUI & Compose Codegen](designs/touch/touch-native-codegen.md)** | **[Architecture Spec](designs/touch/alien-touch-kit-design.md)** | **[Technical Internals](internals/touch-internals.md)** | **[22 Lean 4 Proofs](../bench/verify/touch_kit/TouchKitExtractedProof.lean)**

**AlienTouch Kit ([`lib/touch_kit/`](../lib/touch_kit/), [`ext/touch_kit/`](../ext/touch_kit/))** is a strictly opt-in, pay-for-what-you-import batteries-included UI and App Services layer built directly on top of unmodified core AlienTouch ([`lib/touch/`](../lib/touch/), [`ext/touch/`](../ext/touch/)). An app that does not use the Kit carries none of its code. On iOS the UIKit host has a few bytes more for the sheets that it presents (see below).

## Live Dual-Platform Showcase (iOS 26.2 UIKit & Android 15 Material 3)

Every screenshot below renders the exact same single-source pure-Alien
[`examples/touch_kit_showcase/app.aln`](../examples/touch_kit_showcase/app.aln) (composed with all 8
[`lib/touch_kit/mob/tk_*.aln`](../lib/touch_kit/mob/) fragments into one `48 KiB` `AMBC v1` module) on live
**iPhone 17 Pro (iOS 26.2 UIKit + [TouchKit](../ext/touch_kit/ios/touch_kit_attach.als))** and
**Android 15 (Material 3 +
[`TouchKitAndroidAdapter.java`](../ext/touch_kit/android/TouchKitAndroidAdapter.java))**.

### Controls Gallery (Light Mode): Native Sliders, Pickers, Switches, Chips & Badges

<p align="center">
  <img src="assets/screenshots/touch-kit-gallery-ios-light.png" alt="AlienTouch Kit Controls Gallery on iPhone 17 Pro iOS 26.2 UIKit Light Mode" width="250" />
  &nbsp;&nbsp;&nbsp;
  <img src="assets/screenshots/touch-kit-gallery-android-light.png" alt="AlienTouch Kit Controls Gallery on Android 15 Material 3 Light Mode" width="250" /><br>
  <em>Left: iPhone 17 Pro (iOS 26.2 UIKit: <code>UISwitch</code>, <code>UISlider</code>, <code>UIPickerView</code>, <code>UITextField</code>, SF Symbols, and floating pill tab bar). Right: Android 15 (Material 3: native <code>Switch</code>, <code>SeekBar</code>, <code>Spinner</code>, outlined chips, and Material bottom navigation bar).</em>
</p>

### Controls Gallery (Dark Mode): WCAG AA Theme Tokens

<p align="center">
  <img src="assets/screenshots/touch-kit-gallery-ios-dark.png" alt="AlienTouch Kit Controls Gallery on iPhone 17 Pro iOS 26.2 UIKit Dark Mode" width="250" />
  &nbsp;&nbsp;&nbsp;
  <img src="assets/screenshots/touch-kit-gallery-android-dark.png" alt="AlienTouch Kit Controls Gallery on Android 15 Material 3 Dark Mode" width="250" /><br>
  <em>Left: iOS 26.2 Dark theme driven by <a href="../lib/touch_kit/mob/tk_theme.aln#L26"><code>tk-theme-dark</code></a>. Right: Android 15 Dark theme with native Material <code>Switch</code>, <code>SeekBar</code>, and <code>Spinner</code>.</em>
</p>

### 1,000-Item Virtualized Feed & Collapsing Navigation

<p align="center">
  <img src="assets/screenshots/touch-kit-feed-ios-light.png" alt="AlienTouch Kit 1,000-Item Virtualized Feed on iPhone 17 Pro iOS 26.2" width="250" />
  &nbsp;&nbsp;&nbsp;
  <img src="assets/screenshots/touch-kit-feed-android-light.png" alt="AlienTouch Kit 1,000-Item Virtualized Feed on Android 15 Material 3" width="250" /><br>
  <em>2-column virtualized feed (1,000 items / 500 logical rows via <a href="../lib/touch_kit/mob/tk_list.aln#L37"><code>tk-virtual-grid</code></a>) with atomic one-shot pagination and collapsing header state.</em>
</p>

### Live-Executed Interactive Walkthrough (`AMDP v1` Hot Reload & Themes)

<p align="center">
  <img src="assets/touch-kit-showcase.gif" alt="AlienTouch Kit Showcase: Live-Executed Feed, Collapsing Header, Widget Gallery, Sheets, Icons, and AMDP v1 Live Reload" width="640"><br>
  <em>Live-executed 640x480 capture of <a href="../examples/touch_kit_showcase/app.aln"><code>examples/touch_kit_showcase/app.aln</code></a> running on <a href="../ext/touch/core/"><code>ext/touch/core/</code></a> (<code>AM_PROFILE_UI_V1</code>, <code>AM_SLAB_FEED</code>): Light, Dark, and High-Contrast themes, 1,000-item 2-column virtual grid, widget gallery, sheets/alerts/toasts, 27-icon catalog, and digest-verified <code>AMDP v1</code> live reload (247,084 B, 12 frames).</em>
</p>

---

## Headline Budgets, Architecture & Formal Verification

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/touch-kit/size-ladder-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/touch-kit/size-ladder-light.svg">
    <img src="assets/touch-kit/size-ladder-light.svg" alt="AlienTouch Kit Pay-For-What-You-Import Wasm32 Sizes and AMDP v1 Live Reload" width="390">
  </picture>
  &nbsp;
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/touch-kit/arch-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/touch-kit/arch-light.svg">
    <img src="assets/touch-kit/arch-light.svg" alt="AlienTouch Kit Dual-Pipeline Zero-Core-Bloat Architecture" width="390">
  </picture>
</p>

All measurements come from [`bench/touch/results_touch_kit.json`](../bench/touch/results_touch_kit.json) (code + runtime + UI chrome only, excluding demo assets):

- **No Kit Code in Apps That Don't Use It ([`test_zero_bloat.aln`](../tests/touch_kit/test_zero_bloat.aln)):**
  - Zero edits to [`src/`](../src/) or `lib/touch/`. The iOS package script in `ext/touch/` adds the Kit's two objects to its archive, and the
    linker takes them only for an app that calls `am_touch_kit_controller_class`. The UIKit host there marks each native sheet that it presents,
    for a controller with the Kit. An app without the Kit has that code too, 296 bytes on arm64.
  - Non-importing targets ([`examples/hello_pure.aln`](../examples/hello_pure.aln), [`examples/touch/counter.aln`](../examples/touch/counter.aln), [`examples/touch/pulse_feed.aln`](../examples/touch/pulse_feed.aln) across `AMBC`, `aot_wasm32`, `aot_swift`, `aot_kotlin`, `aot_arm64`, plus all 16 stripped `make tools` binaries) stay byte-exact identical with zero transitive `lib/touch_kit/*` inputs.
  - All 19 core Kit `.aln` modules measure **3,430 LOC** total (**2,508** standard + **922** `MIR-Mob`, within the `<= 3,440` / `<= 950` budgets).
  - The opt-in add-on tier has its own caps: [`map_canvas.aln`](../lib/touch_kit/map_canvas.aln) `<= 600` LOC and
    [`tile_cache.aln`](../lib/touch_kit/tile_cache.aln) `<= 170` LOC ([guide](designs/touch/map-canvas.md)). Core
    never imports them, so default and core builds change by `0 B`.
- **Pay-For-What-You-Import Wasm32 AOT Sizes (App Module Only):**
  - Theme-only app ([`tk_theme.aln`](../lib/touch_kit/mob/tk_theme.aln)): **3,233 B** raw (**1,771 B** gz9; budget `<= 8 KiB` / `<= 4 KiB`)
  - Nav + Forms + List app ([`tk_nav.aln`](../lib/touch_kit/mob/tk_nav.aln), [`tk_forms.aln`](../lib/touch_kit/mob/tk_forms.aln), [`tk_list.aln`](../lib/touch_kit/mob/tk_list.aln)): **8,654 B** raw (**4,015 B** gz9; budget `<= 28 KiB` / `<= 12 KiB`)
  - Full 8-fragment [`touch_kit_showcase`](../examples/touch_kit_showcase/app.aln) (`showcase.aot.wasm` via [`build_web.aln`](../examples/touch_kit_showcase/build_web.aln)): **49,118 B** raw (**17,965 B** gz9)
  - Core Web runtime (`alien_touch_core.wasm` + 7 split [`ext/touch/web/`](../ext/touch/web/) modules, reported separately): **66,999 B** raw (**31,035 B** gz9) Wasm + **54,408 B** raw (**23,449 B** gz9) JS
  - Opt-in Web companion core ([`touch_kit_web.mjs`](../ext/touch_kit/web/touch_kit_web.mjs) + [`touch_kit.css`](../ext/touch_kit/web/touch_kit.css), unminified, zero static import of [`touch_kit_scroll.mjs`](../ext/touch_kit/web/touch_kit_scroll.mjs)): **29,320 B** raw (**10,211 B** gz9)
  - Opt-in Mode 2 scroll & single pure gesture arbiter ([`touch_kit_scroll.mjs`](../ext/touch_kit/web/touch_kit_scroll.mjs), reported separately): **12,030 B** raw (**3,353 B** gz9; budget `<= 12 KiB` / `<= 3.5 KiB`)
- **Sub-Millisecond `AMDP v1` Compiler Delta & Host Apply:**
  - Native x86-64 `AMDP v1` compiler delta (`INC-MODE-FAST`, 1 fn): **0.126 ms** median (**337 B** forward / **308 B** reverse patch, **38.2x** faster than `4.807 ms` cold compile; `15/15` fast hits, `0` fallbacks) on the full 9-module showcase (`1,344 LOC`, `49,070 B` `AMBC`).
  - Native C11 host apply + live commit (excluding platform display paint): **0.712 ms** `am_bc_apply_delta` (SHA-256 verify + splice) + **0.569 ms** `am_app_hot_reload_live` + `am_app_commit` = **1.280 ms** combined (host apply and the reverse patch size were not re-measured in the latest refresh).
- **22 Mechanized Lean 4 Proofs (Zero-Drift Extraction):**
  - All 18 scalar roots in [`lib/touch_kit/kernel.aln`](../lib/touch_kit/kernel.aln) extract via
    `alien-lean` into [`TouchKitExtracted.lean`](../bench/verify/touch_kit/TouchKitExtracted.lean) and are
    proved in [`TouchKitExtractedProof.lean`](../bench/verify/touch_kit/TouchKitExtractedProof.lean) (**22**
    public / **101** total theorems, `0 sorry`, `0 axiom`, frozen contract
    [`TouchKitExtractedContract.txt`](../bench/verify/touch_kit/TouchKitExtractedContract.txt), enforced by
    `make verify-touch-kit`).
  - [`tk_ctrl_3_wcag_contrast_exact_formula`](../bench/verify/touch_kit/TouchKitExtractedProof.lean#L1587) certifies all 256 sRGB LUT entries directly from the exact WCAG 2.1 transfer function using Init-only exact integer arithmetic and pure kernel `decide`, proving `< 4 Q8` contrast error.
- **Cross-Platform Security & Fuel Guarantees ([`test_parity.aln`](../tests/touch_kit/test_parity.aln)):**
  - All 4 HTTPS validators ([`kit-https-url-valid?`](../lib/touch_kit/kernel.aln#L303), [`tk-image-uri-ok?`](../lib/touch_kit/mob/tk_media.aln#L67), [`tk_device.aln`](../lib/touch_kit/mob/tk_device.aln), [`isSafeImageHttpsUrl`](../ext/touch_kit/web/touch_kit_web.mjs)) enforce one canonical lowercase ASCII DNS host policy (`>= 2` labels, alphabetic TLD lead, rejecting `xn--` A-labels).
  - All 3 image-URI validators ([`kit-image-uri-valid?`](../lib/touch_kit/kernel.aln#L311), [`tk-image-uri-ok?`](../lib/touch_kit/mob/tk_media.aln#L67), [`isSafeImageHttpsUrl`](../ext/touch_kit/web/touch_kit_web.mjs)) enforce identical URI grammar and decoded-byte rules (`bundle://[a-z0-9_]{1,64}` or query-/fragment-/dot-segment-free `https://`, verified across all 24 parity corpus URIs).
  - **Precompiled Route Tables ([`tk_nav.aln`](../lib/touch_kit/mob/tk_nav.aln)):** Call
    [`tk-compile-routes`](../lib/touch_kit/mob/tk_nav.aln#L134) once in `init` (`<= 32` patterns, `<= 512 B`
    per pattern, `<= ` [`tk-max-route-table-bytes`](../lib/touch_kit/mob/tk_nav.aln#L129) `640 B` total raw
    bytes) and match with [`tk-route-table-match`](../lib/touch_kit/mob/tk_nav.aln#L145) so every legal
    table stays comfortably under the `500,000` shared `update`+`view` per-turn fuel budget without risking
    `AM_ERR_FUEL`.
  - **Per-Turn Device Ceilings ([`tk_media.aln`](../lib/touch_kit/mob/tk_media.aln), [`tk_device.aln`](../lib/touch_kit/mob/tk_device.aln)):** `MIR-Mob` caps keep shared `update`+`view` turns fuel-safe (`<= 512 B` HTTPS image URIs; `title <= 64 B`, `text <= 256 B`, `url <= 256 B`); standard Alien ([`kernel.aln`](../lib/touch_kit/kernel.aln), [`device.aln`](../lib/touch_kit/device.aln)) and Web retain full ceilings (`<= 2,048 B` URLs, `<= 7,800 B` clipboard, `<= 8,192 B` JSON).
- **Verified Across All Three Platforms:**
  - Live C11 [`ext/touch/core`](../ext/touch/core/) execution
    ([`render_showcase_gif.aln`](../examples/touch_kit_showcase/render_showcase_gif.aln) `--check`), durable
    Tier-2 [`data_demo.aln`](../examples/touch_kit_showcase/data_demo.aln) `--self-test`, 28 Pure-Alien Web
    adapter suites ([`test_web_adapter.aln`](../tests/touch_kit/test_web_adapter.aln)), 8 Pure-Alien
    Standing UI Regression Gate suites
    ([`test_ui_regression.aln`](../tests/touch_kit/test_ui_regression.aln): noisy touch traces, single pure
    gesture arbiter, live AOT `390x844` layout/hit-test invariants, and Playwright WebKit runner), real
    **iPhone 17 Pro (iOS 26.2 UIKit + Mobile Safari)** captures, and real **Android 15 (Material 3)**
    captures all pass.

---

## Developer Quickstart: Composing an App with `touch_kit`

Save the example as `kit_app.aln` in the repository root. It uses the theme and forms
fragments from [`lib/touch_kit/mob/`](../lib/touch_kit/mob/).

```lisp
;;; Minimal AlienTouch Kit app using tk_theme + tk_forms.
(caps timer haptic native)

(struct State (dark bool) (alerts bool) (slider i64))

(def init () -> State (make-State nil t 48))

(def update ((s State) (ev Event)) -> State
  (let ((hid (ev-handler-id ev)))
    (cond
      ((= hid 1) (make-State (not (State-dark s)) (State-alerts s) (State-slider s)))
      ((= hid 2) (make-State (State-dark s) (not (State-alerts s)) (State-slider s)))
      (t s))))

(def view ((s State)) -> VNode
  (let* ((th (if (State-dark s) (tk-theme-dark) (tk-theme-light)))
         (btn (tk-button 10 (if (State-dark s) "Switch to Light" "Switch to Dark")
                         (TkTheme-accent th) (TkTheme-accent-fg th) t 1))
         (tog (tk-toggle 11 (State-alerts s) "Alerts" 2)))
    (tk-root-box 1 th (vec (v-vstack 2 (default-style) (vec btn tog))))))
```

Compile the app and its two fragments together to emit checked AMBC v1 bytecode:

```sh
cat kit_app.aln lib/touch_kit/mob/tk_theme.aln lib/touch_kit/mob/tk_forms.aln \
  > /tmp/kit_app_bundle.aln
./build/alien-run --lib-dir lib examples/touch/emit_bytecode.aln \
  /tmp/kit_app_bundle.aln /tmp/kit_app.ambc
```

For a build script that tracks fragments separately, use
[`kit-compose-mob-modules`](../lib/touch_kit/bundle.aln#L160).

Compile and run the full 4-tab showcase (Feed, Controls Gallery, Sheets/Toasts/Nav, and Device/Offline Data):

```bash
# Run all AlienTouch Kit unit, parity, zero-bloat, and Web adapter tests
make test-touch-kit

# Verify all 22 Lean 4 proofs over extracted lib/touch_kit/kernel.aln
make verify-touch-kit

# Build static AOT Wasm32 showcase (<= 48 KiB raw / <= 18 KiB gz9)
./build/alien-run --lib-dir lib examples/touch_kit_showcase/build_web.aln --out build/touch_kit_showcase/aot

# Build Dev AMBC + AMDP v1 live hot-reload showcase
./build/alien-run --lib-dir lib examples/touch_kit_showcase/build_dev_web.aln --out build/touch_kit_showcase/dev

# Run standard-Alien durable outbox self-test (--caps fs,try)
tmp_demo=$(mktemp)
./build/alien --lib-dir lib --strict-types --caps fs,try --file examples/touch_kit_showcase/data_demo.aln --bin "$tmp_demo" && "$tmp_demo" --self-test && rm -f "$tmp_demo"

# Verify reproducible showcase GIF freshness
./build/alien-run --lib-dir lib examples/touch_kit_showcase/render_showcase_gif.aln --check
```

---

## Visual API Reference & Module Catalog

Every standard module under [`lib/touch_kit/`](../lib/touch_kit/) compiles under `--strict-types --caps none`, and every mobile/Wasm `MIR-Mob` fragment under [`lib/touch_kit/mob/`](../lib/touch_kit/mob/) mirrors the same verified semantics. Click any API name below to jump straight to its definition.

### 1. Themes, Native Controls & Built-In Vector Icons

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/touch-kit/themes-widgets-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/touch-kit/themes-widgets-light.svg">
    <img src="assets/touch-kit/themes-widgets-light.svg" alt="AlienTouch Kit WCAG Themes, Native Controls, and 27 Vector Icons" width="390">
  </picture>
</p>

- **[`touch_kit.theme`](../lib/touch_kit/theme.aln) (MIR-Mob: [`tk_theme.aln`](../lib/touch_kit/mob/tk_theme.aln)):**
  - Verified [`ThemeTokens`](../lib/touch_kit/theme.aln#L24) presets:
    [`theme-light`](../lib/touch_kit/theme.aln#L59), [`theme-dark`](../lib/touch_kit/theme.aln#L66),
    [`theme-high-contrast-light`](../lib/touch_kit/theme.aln#L73) (`>= 1808 Q8` AAA),
    [`theme-high-contrast-dark`](../lib/touch_kit/theme.aln#L80) (`>= 1808 Q8` AAA), checked by
    [`theme-contrast-ok?`](../lib/touch_kit/theme.aln#L88) (MIR-Mob:
    [`tk-theme-light`](../lib/touch_kit/mob/tk_theme.aln#L20),
    [`tk-theme-dark`](../lib/touch_kit/mob/tk_theme.aln#L26),
    [`tk-theme-hc-light`](../lib/touch_kit/mob/tk_theme.aln#L32),
    [`tk-theme-hc-dark`](../lib/touch_kit/mob/tk_theme.aln#L38)).
  - Style & layout builders over all 11 validated [`chrome-role-valid?`](../lib/touch_kit/theme.aln#L46)
    roles (`chrome:root` through `chrome:heart_burst`): [`kit-root-box`](../lib/touch_kit/theme.aln#L125),
    [`kit-card`](../lib/touch_kit/theme.aln#L132), [`kit-fab`](../lib/touch_kit/theme.aln#L141),
    [`kit-glass-pill`](../lib/touch_kit/theme.aln#L149), [`kit-divider`](../lib/touch_kit/theme.aln#L155),
    [`kit-badge`](../lib/touch_kit/theme.aln#L160), [`kit-text-title`](../lib/touch_kit/theme.aln#L168),
    [`kit-text-body`](../lib/touch_kit/theme.aln#L170),
    [`kit-text-caption`](../lib/touch_kit/theme.aln#L172).
- **[`touch_kit.icons`](../lib/touch_kit/icons.aln) (MIR-Mob: [`tk_icons.aln`](../lib/touch_kit/mob/tk_icons.aln)):**
  - Typed icon lookup & rendering via [`kit-icon`](../lib/touch_kit/icons.aln#L152), [`kit-icon-by-name`](../lib/touch_kit/icons.aln#L148), [`icon-name`](../lib/touch_kit/icons.aln#L48), [`icon-asset-id`](../lib/touch_kit/icons.aln#L79), [`icon-tier`](../lib/touch_kit/icons.aln#L83), and [`icon-name-valid?`](../lib/touch_kit/icons.aln#L119) (MIR-Mob: [`tk-icon`](../lib/touch_kit/mob/tk_icons.aln#L32), [`tk-icon-asset`](../lib/touch_kit/mob/tk_icons.aln#L29)).
  - Covers all 27 built-in dotted icons: 16 Tier-A icons
    ([`icon-tier-a-names`](../lib/touch_kit/icons.aln#L99)) built into both iOS SF Symbols and Android SDK
    drawables (`albums`, `bookmark`, `camera`, `expand`, `feed`, `heart`, `heart.fill`, `moon`, `pin`,
    `refresh`, `share`, `sparkles`, `studio`, `sun`, `verified`, `worlds`) plus 11 Tier-B icons
    ([`icon-tier-b-names`](../lib/touch_kit/icons.aln#L104): `add`, `albums.fill`, `bell`, `bookmark.fill`,
    `comment`, `home`, `home.fill`, `more`, `search`, `send`, `worlds.fill`).
- **[`touch_kit.forms`](../lib/touch_kit/forms.aln) (MIR-Mob: [`tk_forms.aln`](../lib/touch_kit/mob/tk_forms.aln)):**
  - Controlled [`FormField`](../lib/touch_kit/forms.aln#L26) state ([`form-field-init`](../lib/touch_kit/forms.aln#L31), [`form-field-on-change`](../lib/touch_kit/forms.aln#L38), [`form-field-set-error`](../lib/touch_kit/forms.aln#L43)) and [`kit-text-field`](../lib/touch_kit/forms.aln#L49) / [`kit-field-group`](../lib/touch_kit/forms.aln#L68) (never emits core-managed `AM_PROP_TEXT_REV`).
  - Linear validators: [`validate-required`](../lib/touch_kit/forms.aln#L91), [`validate-min-len`](../lib/touch_kit/forms.aln#L95), [`validate-max-len`](../lib/touch_kit/forms.aln#L99), [`validate-int-range`](../lib/touch_kit/forms.aln#L111), [`validate-email-basic`](../lib/touch_kit/forms.aln#L138), [`validate-first`](../lib/touch_kit/forms.aln#L142).
  - Interactive controls & host capability negotiation: [`kit-button`](../lib/touch_kit/forms.aln#L146),
    [`kit-icon-button`](../lib/touch_kit/forms.aln#L157), [`kit-toggle`](../lib/touch_kit/forms.aln#L165),
    [`kit-chip`](../lib/touch_kit/forms.aln#L173), [`kit-caps-probe`](../lib/touch_kit/forms.aln#L185), and
    `host_native_views_mask`-negotiated [`kit-slider`](../lib/touch_kit/forms.aln#L200) (pure-Alien fallback
    [`kit-slider-stepper`](../lib/touch_kit/forms.aln#L191); MIR-Mob
    [`tk-slider`](../lib/touch_kit/mob/tk_forms.aln#L74)) and
    [`kit-picker`](../lib/touch_kit/forms.aln#L232) (pure-Alien fallback
    [`kit-picker-sheet`](../lib/touch_kit/forms.aln#L228); MIR-Mob
    [`tk-picker`](../lib/touch_kit/mob/tk_forms.aln#L138)).

### 2. Navigation, Single-Consumer Collapsing Header, Sheets & FIFO Toasts

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/touch-kit/collapse-scroll-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/touch-kit/collapse-scroll-light.svg">
    <img src="assets/touch-kit/collapse-scroll-light.svg" alt="Single-Consumer Collapsing Header State Machine (collapse-step)" width="390">
  </picture>
  &nbsp;
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/touch-kit/present-toast-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/touch-kit/present-toast-light.svg">
    <img src="assets/touch-kit/present-toast-light.svg" alt="Unified PresentStack and FIFO ToastQueue Diagram" width="390">
  </picture>
</p>

- **[`touch_kit.nav`](../lib/touch_kit/nav.aln) (MIR-Mob: [`tk_nav.aln`](../lib/touch_kit/mob/tk_nav.aln)):**
  - Unified stock-z-order-safe [`PresentStack`](../lib/touch_kit/nav.aln#L35) (`NAV`, `SHEET`, `ALERT`,
    depth `0..8`, monotonic `u32` screen IDs): [`present-init`](../lib/touch_kit/nav.aln#L42),
    [`present-depth`](../lib/touch_kit/nav.aln#L45), [`present-top`](../lib/touch_kit/nav.aln#L48),
    [`present-push-nav`](../lib/touch_kit/nav.aln#L74),
    [`present-push-sheet`](../lib/touch_kit/nav.aln#L78),
    [`present-push-alert`](../lib/touch_kit/nav.aln#L83),
    [`present-pop-by-id`](../lib/touch_kit/nav.aln#L87),
    [`present-replace-top`](../lib/touch_kit/nav.aln#L95),
    [`present-pop-to-root`](../lib/touch_kit/nav.aln#L103),
    [`present-handle-pop-event`](../lib/touch_kit/nav.aln#L114).
  - Deep-link router & app chrome: [`DeepLinkRouter`](../lib/touch_kit/nav.aln#L134),
    [`deep-link-router-build`](../lib/touch_kit/nav.aln#L216),
    [`deep-link-router-match`](../lib/touch_kit/nav.aln#L245),
    [`match-deep-link`](../lib/touch_kit/nav.aln#L253) (MIR-Mob:
    [`tk-compile-routes`](../lib/touch_kit/mob/tk_nav.aln#L134),
    [`tk-route-table-match`](../lib/touch_kit/mob/tk_nav.aln#L145)),
    [`kit-app-bar`](../lib/touch_kit/nav.aln#L262), [`kit-tab-bar`](../lib/touch_kit/nav.aln#L300),
    [`kit-screen`](../lib/touch_kit/nav.aln#L308).
  - Single-consumer collapsing header controller: [`collapse-header-init`](../lib/touch_kit/nav.aln#L316), [`collapse-header-step`](../lib/touch_kit/nav.aln#L318) (MIR-Mob: [`tk-collapse-step`](../lib/touch_kit/mob/tk_nav.aln#L29)), [`collapse-header-rebound`](../lib/touch_kit/nav.aln#L319), [`collapse-header-sync-jump`](../lib/touch_kit/nav.aln#L321), [`collapse-header-expand`](../lib/touch_kit/nav.aln#L323), [`collapse-header-from-scroll-y`](../lib/touch_kit/nav.aln#L324).
- **[`touch_kit.sheet`](../lib/touch_kit/sheet.aln) (MIR-Mob: [`tk_sheet.aln`](../lib/touch_kit/mob/tk_sheet.aln)):**
  - Modal sheet & alert dialog builders: [`kit-sheet-entry`](../lib/touch_kit/sheet.aln#L32) (detents `{0: LARGE, 1: MEDIUM, 2: MEDIUM_AND_LARGE}`), [`kit-sheet-from-entry`](../lib/touch_kit/sheet.aln#L55), [`kit-dialog-entry`](../lib/touch_kit/sheet.aln#L77), [`DialogAction`](../lib/touch_kit/sheet.aln#L29) (MIR-Mob: [`tk-sheet-entry`](../lib/touch_kit/mob/tk_sheet.aln#L103), [`tk-dialog-entry`](../lib/touch_kit/mob/tk_sheet.aln#L107)).
  - Clock-free FIFO [`ToastQueue`](../lib/touch_kit/sheet.aln#L101)
    ([`toast-queue-init`](../lib/touch_kit/sheet.aln#L124),
    [`toast-enqueue`](../lib/touch_kit/sheet.aln#L129),
    [`toast-dismiss-head`](../lib/touch_kit/sheet.aln#L145),
    [`toast-handle-timer`](../lib/touch_kit/sheet.aln#L159),
    [`toast-handle-tick`](../lib/touch_kit/sheet.aln#L174),
    [`toast-recover-after-reload`](../lib/touch_kit/sheet.aln#L184),
    [`kit-toast-banner`](../lib/touch_kit/sheet.aln#L224)) plus shared `500 ms`
    [`TkTicker`](../lib/touch_kit/sheet.aln#L109) ([`tk-ticker-init`](../lib/touch_kit/sheet.aln#L201),
    [`tk-ticker-sync`](../lib/touch_kit/sheet.aln#L204),
    [`tk-ticker-on-timer`](../lib/touch_kit/sheet.aln#L212),
    [`tk-ticker-recover-after-reload`](../lib/touch_kit/sheet.aln#L218)).

### 3. Virtualized Feeds, Media, Device Capabilities & Offline-First Data

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/touch-kit/data-outbox-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/touch-kit/data-outbox-light.svg">
    <img src="assets/touch-kit/data-outbox-light.svg" alt="Offline-First QueryState and OutboxState Pipeline" width="390">
  </picture>
</p>

- **[`touch_kit.list`](../lib/touch_kit/list.aln) (MIR-Mob: [`tk_list.aln`](../lib/touch_kit/mob/tk_list.aln)):**
  - Virtualized multi-column grid (`1..6` cols up to `AM_MAX_LAZY_TOTAL`): [`kit-virtual-grid`](../lib/touch_kit/list.aln#L60), [`kit-grid-row-bounds`](../lib/touch_kit/list.aln#L75), [`kit-grid-row`](../lib/touch_kit/list.aln#L85) (MIR-Mob: [`tk-virtual-grid`](../lib/touch_kit/mob/tk_list.aln#L37)).
  - One-shot atomic [`FeedState`](../lib/touch_kit/list.aln#L42) pagination:
    [`feed-init`](../lib/touch_kit/list.aln#L91), [`feed-item-count`](../lib/touch_kit/list.aln#L96),
    [`feed-item-at`](../lib/touch_kit/list.aln#L99),
    [`list-begin-refresh`](../lib/touch_kit/list.aln#L104),
    [`list-begin-load-more`](../lib/touch_kit/list.aln#L111),
    [`list-apply-page`](../lib/touch_kit/list.aln#L135) (MIR-Mob ID-validated
    [`tk-feed-apply-page-ids`](../lib/touch_kit/mob/tk_list.aln#L87)),
    [`list-apply-error`](../lib/touch_kit/list.aln#L163),
    [`list-recover-after-reload`](../lib/touch_kit/list.aln#L176).
  - Feed chrome helpers: [`kit-empty-state`](../lib/touch_kit/list.aln#L196), [`kit-error-banner`](../lib/touch_kit/list.aln#L213), [`kit-skeleton-row`](../lib/touch_kit/list.aln#L229), [`kit-section-header`](../lib/touch_kit/list.aln#L236).
- **[`touch_kit.media`](../lib/touch_kit/media.aln) (MIR-Mob: [`tk_media.aln`](../lib/touch_kit/mob/tk_media.aln)):**
  - [`kit-async-image`](../lib/touch_kit/media.aln#L60), [`kit-avatar`](../lib/touch_kit/media.aln#L68),
    [`kit-media-card`](../lib/touch_kit/media.aln#L90), and
    [`kit-zoomable-image`](../lib/touch_kit/media.aln#L100) driven by
    [`ZoomState`](../lib/touch_kit/media.aln#L18) ([`zoom-state-init`](../lib/touch_kit/media.aln#L27),
    [`zoom-state-reset`](../lib/touch_kit/media.aln#L34),
    [`zoom-state-apply-pinch`](../lib/touch_kit/media.aln#L40); MIR-Mob
    [`tk-async-image`](../lib/touch_kit/mob/tk_media.aln#L85),
    [`tk-avatar`](../lib/touch_kit/mob/tk_media.aln#L91),
    [`tk-zoomable-image`](../lib/touch_kit/mob/tk_media.aln#L114)).
- **[`touch_kit.device`](../lib/touch_kit/device.aln) (MIR-Mob: [`tk_device.aln`](../lib/touch_kit/mob/tk_device.aln)):**
  - Cooperative [`KitCapSet`](../lib/touch_kit/device.aln#L34) attenuation
    ([`kit-cap-set`](../lib/touch_kit/device.aln#L48),
    [`kit-cap-attenuate`](../lib/touch_kit/device.aln#L51),
    [`device-cap-allowed?`](../lib/touch_kit/device.aln#L56)) and wire-safe post-escape `<= 8,192 B`
    flat-JSON effect builders: [`device-haptic`](../lib/touch_kit/device.aln#L153),
    [`device-share`](../lib/touch_kit/device.aln#L161),
    [`device-clipboard-write`](../lib/touch_kit/device.aln#L181),
    [`device-open-url`](../lib/touch_kit/device.aln#L194),
    [`device-notify`](../lib/touch_kit/device.aln#L201), write-only opaque-handle
    [`device-secure-set`](../lib/touch_kit/device.aln#L215) /
    [`device-secure-exists`](../lib/touch_kit/device.aln#L235) /
    [`device-secure-delete`](../lib/touch_kit/device.aln#L238), and
    [`device-parse-effect-result`](../lib/touch_kit/device.aln#L241).
- **[`touch_kit.data`](../lib/touch_kit/data.aln):**
  - Pure scoped [`QueryState`](../lib/touch_kit/data.aln#L39) ([`query-init`](../lib/touch_kit/data.aln#L56), [`query-begin`](../lib/touch_kit/data.aln#L58), [`query-bridge-spec`](../lib/touch_kit/data.aln#L61), [`query-apply-result`](../lib/touch_kit/data.aln#L65), [`query-apply-error`](../lib/touch_kit/data.aln#L76), [`query-recover-after-reload`](../lib/touch_kit/data.aln#L81)).
  - `O(1)` amortized indexed [`OutboxState`](../lib/touch_kit/data.aln#L46) (intrusive HAMT doubly-linked
    FIFO via [`PendNode`](../lib/touch_kit/data.aln#L43) + bounded `1,024`-entry acked dedup ring):
    [`outbox-init`](../lib/touch_kit/data.aln#L105), [`outbox-enqueue`](../lib/touch_kit/data.aln#L118),
    [`outbox-ack`](../lib/touch_kit/data.aln#L154), [`outbox-drain`](../lib/touch_kit/data.aln#L166),
    [`outbox-init-tables`](../lib/touch_kit/data.aln#L184),
    [`outbox-stage-txn`](../lib/touch_kit/data.aln#L203),
    [`outbox-stage-ack-txn`](../lib/touch_kit/data.aln#L214), and
    [`outbox-load-from-snap`](../lib/touch_kit/data.aln#L256). Durable `db.storage` `DurableTier2Sync` WAL
    commits live in
    [`examples/touch_kit_showcase/data_demo.aln`](../examples/touch_kit_showcase/data_demo.aln)
    (`--caps fs,try`).

### 4. Verified Leaf Kernel & `MIR-Mob` Fragment Composer

- **[`touch_kit.kernel`](../lib/touch_kit/kernel.aln) (18 Lean-Extracted Roots -> [22 Lean 4 Proofs](../bench/verify/touch_kit/TouchKitExtractedProof.lean)):**
  - Color & WCAG 2.1 exact integer math: [`blend-rgba-over`](../lib/touch_kit/kernel.aln#L62), [`srgb-chan-lin-q16`](../lib/touch_kit/kernel.aln#L71), [`wcag-lum-q16`](../lib/touch_kit/kernel.aln#L93), [`wcag-contrast-q8`](../lib/touch_kit/kernel.aln#L100) ([`tk_ctrl_3_wcag_contrast_exact_formula`](../bench/verify/touch_kit/TouchKitExtractedProof.lean#L1587)).
  - Presentation & routing safety: [`present-id-valid?`](../lib/touch_kit/kernel.aln#L110),
    [`present-can-push?`](../lib/touch_kit/kernel.aln#L113),
    [`present-pop-depth`](../lib/touch_kit/kernel.aln#L119),
    [`present-pop-to-root-depth`](../lib/touch_kit/kernel.aln#L125),
    [`deep-link-parse-pos-id`](../lib/touch_kit/kernel.aln#L206)
    ([`tk_nav_1_depth_bounded`](../bench/verify/touch_kit/TouchKitExtractedProof.lean#L677) ..
    [`tk_nav_6_deep_link_pos_id_no_overflow`](../bench/verify/touch_kit/TouchKitExtractedProof.lean#L847)).
  - Single-consumer scroll conservation: [`collapse-step`](../lib/touch_kit/kernel.aln#L134),
    [`collapse-rebound`](../lib/touch_kit/kernel.aln#L168),
    [`collapse-sync-jump`](../lib/touch_kit/kernel.aln#L179),
    [`collapse-expand-explicit`](../lib/touch_kit/kernel.aln#L187),
    [`collapse-from-scroll-y`](../lib/touch_kit/kernel.aln#L191)
    ([`tk_scroll_1_single_consumer_exclusive`](../bench/verify/touch_kit/TouchKitExtractedProof.lean#L405)
    ..
    [`tk_scroll_8_sign_monotone_and_expand`](../bench/verify/touch_kit/TouchKitExtractedProof.lean#L635)).
  - Capabilities, controls, pagination, & URI guards: [`kit-cap-allowed?`](../lib/touch_kit/kernel.aln#L211)
    ([`tk_cap_1_zero_denies_required`](../bench/verify/touch_kit/TouchKitExtractedProof.lean#L931) ..
    [`tk_cap_3_attenuation_monotone`](../bench/verify/touch_kit/TouchKitExtractedProof.lean#L965)),
    [`slider-snap-q4`](../lib/touch_kit/kernel.aln#L215)
    ([`tk_ctrl_1_slider_bounds_and_endpoints`](../bench/verify/touch_kit/TouchKitExtractedProof.lean#L1110),
    [`tk_ctrl_2_slider_nearest_tick_optimal`](../bench/verify/touch_kit/TouchKitExtractedProof.lean#L1127)),
    [`grid-row-count`](../lib/touch_kit/kernel.aln#L231)
    ([`tk_ctrl_4_grid_row_count_exact`](../bench/verify/touch_kit/TouchKitExtractedProof.lean#L1699)),
    [`list-window-clamp`](../lib/touch_kit/kernel.aln#L236),
    [`page-can-consume?`](../lib/touch_kit/kernel.aln#L242) /
    [`page-consume-terminal`](../lib/touch_kit/kernel.aln#L246)
    ([`tk_ctrl_5_pagination_one_shot_consumption`](../bench/verify/touch_kit/TouchKitExtractedProof.lean#L1720)),
    [`kit-https-url-valid?`](../lib/touch_kit/kernel.aln#L303), and
    [`kit-image-uri-valid?`](../lib/touch_kit/kernel.aln#L311).
- **[`touch_kit.bundle`](../lib/touch_kit/bundle.aln):**
  - One-Reader `MIR-Mob` fragment admission gate ([`kit-compose-mob-modules`](../lib/touch_kit/bundle.aln#L160), [`kit-compose-mob-sources`](../lib/touch_kit/bundle.aln#L183), [`kit-compile-mob-bundle`](../lib/touch_kit/bundle.aln#L188)) returning [`BundleErr`](../lib/touch_kit/bundle.aln#L14) on `(caps ...)` (`AM_ERR_CAP_DENIED = -23`), `#!`, non-`Tk`/`tk-` symbols, or Pass-1 generated helper collisions while placing `app.aln` at module index `0`.
  - Compose only the `MIR-Mob` fragments your mobile/Wasm app uses: [`tk_theme.aln`](../lib/touch_kit/mob/tk_theme.aln), [`tk_icons.aln`](../lib/touch_kit/mob/tk_icons.aln), [`tk_nav.aln`](../lib/touch_kit/mob/tk_nav.aln), [`tk_sheet.aln`](../lib/touch_kit/mob/tk_sheet.aln), [`tk_forms.aln`](../lib/touch_kit/mob/tk_forms.aln), [`tk_list.aln`](../lib/touch_kit/mob/tk_list.aln), [`tk_media.aln`](../lib/touch_kit/mob/tk_media.aln), and [`tk_device.aln`](../lib/touch_kit/mob/tk_device.aln).

---

## Opt-In Companion Host Adapters ([`ext/touch_kit/`](../ext/touch_kit/))

- **Web ([`touch_kit_web.mjs`](../ext/touch_kit/web/touch_kit_web.mjs) + [`touch_kit.css`](../ext/touch_kit/web/touch_kit.css) + [`touch_kit_scroll.mjs`](../ext/touch_kit/web/touch_kit_scroll.mjs)):**
  - Installed via [`installTouchKitWebAdapter`](../ext/touch_kit/web/touch_kit_web.mjs): CSP-safe
    `createElementNS` 27-icon SVG renderer ([`TK_ICONS`](../ext/touch_kit/web/touch_kit_web.mjs)),
    [`TK_CHROME_ROLES`](../ext/touch_kit/web/touch_kit_web.mjs) CSS hook,
    redirect/revocation/retained-node-safe image loader
    ([`isSafeImageHttpsUrl`](../ext/touch_kit/web/touch_kit_web.mjs)), runtime-instance guard, `O(log n)`
    min-heap FIFO timer dispatch ([`makeTimerHeap`](../ext/touch_kit/web/touch_kit_web.mjs)), per-service
    allowlist, ephemeral session vault, live fallback native view sentinel, serialized origin-checked
    `Escape`/scrim/`popstate` dismissal ([`OriginModalHistory`](../ext/touch_kit/web/touch_kit_web.mjs)),
    and opt-in Mode 2 sole-rAF collapsing scroll & single pure gesture arbiter
    ([`createMode2ScrollController`](../ext/touch_kit/web/touch_kit_scroll.mjs),
    [`tkGestureStep`](../ext/touch_kit/web/touch_kit_scroll.mjs),
    [`tkCollapseStepJs`](../ext/touch_kit/web/touch_kit_scroll.mjs)).
- **iOS ([`touch_kit_attach.als`](../ext/touch_kit/ios/touch_kit_attach.als), used from [Swift or Objective-C](#the-kit-in-an-ios-app)):**
  - `AMTouchKitViewController` (`AMUIKitViewController` subclass) with sole-owner
    [`dispatchCommittedEffects`](../ext/touch_kit/ios/touch_kit_controller.als), runtime-instance guard,
    [Keychain vault and native services](../ext/touch_kit/ios/touch_kit_services.als),
    [FIFO timers](../ext/touch_kit/ios/touch_kit_timers.als), haptics, native `UISlider` / `UIPickerView`
    [views](../ext/touch_kit/ios/touch_kit_controls.als), reload gating, and serialized sheet-delegate + `dismissPresentation:`
    [dismissal](../ext/touch_kit/ios/touch_kit_origin.als). The code is Typed Alien-S without a runtime of its own, and it
    [makes the class](../ext/touch_kit/ios/touch_kit_attach.als) when the app first asks for it.
  - **Hot reload:** the Kit has no reload methods of its own and is the same in every build. The host runs them, and tells the Kit of new code
    through `notifyCodeEpochCommitted` before it runs the effects of that code.
  - **Unit tests inside the app:** the test bundle may link the Kit as well. With the app's host it gets the app's class. With a host of its own it gets a
    class of its own, whose name has the host's address behind it. The code that loads first serves both. One of them may still have the older Kit.
  - **Exceptions:** an Objective-C exception raised below a Kit method ends the app, for example in a service handler, a notification
    hook or `valueForKey:`. It can't pass through the Kit's code, so a `@catch` around a Kit call doesn't see it. Catch it where it is raised.
  - **Exceptions of a presentation:** `presentViewController:animated:completion:` ends such an exception itself, whether UIKit raised it or the code of the
    sheet. It writes a line in the log and returns. The sheet isn't on the screen and has no origin tag and no delegate of the Kit. Your own `@catch` around
    the call doesn't run, so look at the sheet's `presentingViewController` if you have to know. A sheet of the module that fails this way is taken back by
    the host, as without the Kit, and a share answers -31. A debugger still stops where the exception is raised.
  - **A sheet that failed is yours as before:** the Kit keeps nothing of it. While a view loads, UIKit has new controllers take their traits from its
    controller, and after an exception it keeps a pointer to the sheet that keeps nothing alive, so that the app ends at a later controller once the sheet
    has gone. Therefore the Kit loads the view of a sheet with an origin while a controller of its own loads, which makes UIKit put everything back. So
    that `viewDidLoad` runs inside another one. A sheet without an origin is loaded by UIKit while it presents it. Code of yours that catches an exception
    of `loadViewIfNeeded` has the same problem, and has to keep that controller.
  - **Origin tags:** `AMTouchKitOriginTag` is made at run time. Use a tag that a method returned, or `NSClassFromString`. An app's own sheet
    may give `screenId`, `resultingDepth` and `viewEpoch` as `uint32_t` or as `NSNumber`. `nil` reads as 0. With any other type
    the sheet gets no tag, so it can't dismiss through the Kit.
  - **Malformed controls:** numeric and boolean config fields that cannot be converted are treated as missing. For example,
    a slider `min` array uses the default minimum, and a picker `disabled` dictionary leaves the picker enabled. These fields
    no longer raise an Objective-C exception, and they do not by themselves trigger a native-view fallback event.
  - **What stays of a vault request:** the Kit makes no string of the text and clears each buffer that held the request or its JSON
    before it frees it. Two copies are out of its reach. The app's own state keeps what the app put there. The engine's effect buffer
    keeps the request, the value included, until a later turn overwrites it. Don't treat process memory as free of the secret.
  - **Differences from the Objective-C Kit:** the share sheet comes up on top of what the controller shows, and fails at once with -31 if it
    does not come up, while another share in the window has no answer yet, or while another sheet is still coming up. One that the app takes
    down answers -30. A keychain error on `exists` answers no detail, where it said `0`. An exception from UIKit while it makes a slider or
    a picker ends the app, where the Kit used to show its placeholder. UIKit documents none for these calls.
  - **Names:** `installTouchKitDefaults` makes the Kit serve its own names, `touch_kit.secure_store` too. Without it, an app's own handler
    may serve them.
- **Android ([`TouchKitAndroidAdapter.java`](../ext/touch_kit/android/TouchKitAndroidAdapter.java)):**
  - An app that shrinks its release build needs [`consumer-rules.pro`](../ext/touch/android/consumer-rules.pro) in
    `proguardFiles`, unless it has the module from `touch_cli.aln pack`. With `shrinkResources`, see the
    [AlienTouch guide](touch.md#build-live-reload--zero-runtime-native-codegen-commands) for pictures that only bytecode names.
  - [`TouchKitAndroidAdapter`](../ext/touch_kit/android/TouchKitAndroidAdapter.java) wraps
    `AndroidViewBackend` via dynamic proxy
    ([`wrapBackend`](../ext/touch_kit/android/TouchKitAndroidAdapter.java) /
    [`createWrappedBackend`](../ext/touch_kit/android/TouchKitAndroidAdapter.java)) with strict `\n`
    (`0x0A`) native payload splitting, runtime-instance guard
    ([`invalidateRuntimeInstance`](../ext/touch_kit/android/TouchKitAndroidAdapter.java)), Kit-owned custom
    view & event bridges ([`registerNativeView`](../ext/touch_kit/android/TouchKitAndroidAdapter.java),
    [`setNativeEventListener`](../ext/touch_kit/android/TouchKitAndroidAdapter.java),
    [`emitBoundNativeEvent`](../ext/touch_kit/android/TouchKitAndroidAdapter.java)), unified reload+ingress
    barrier ([`hotReloadBytecode`](../ext/touch_kit/android/TouchKitAndroidAdapter.java),
    [`applyDeltaAmdp`](../ext/touch_kit/android/TouchKitAndroidAdapter.java),
    [`ensureProbeCurrent`](../ext/touch_kit/android/TouchKitAndroidAdapter.java)) with strict global FIFO
    replay, Keystore AES-GCM vault, Tier-B accessible icon fallback
    ([`applyIconWithFallback`](../ext/touch_kit/android/TouchKitAndroidAdapter.java)), FIFO timers, haptics,
    native `SeekBar` / `Spinner` views, slider mid-drag rebind safety, and presentation-owned serialized
    dismissal ([`attachDialogBackCapture`](../ext/touch_kit/android/TouchKitAndroidAdapter.java),
    [`handleActivityBackPressed`](../ext/touch_kit/android/TouchKitAndroidAdapter.java),
    [`createScrimClickListener`](../ext/touch_kit/android/TouchKitAndroidAdapter.java)).

### The Kit in an iOS App

An app links the Kit's code and `Security.framework`. The code is in the archive `AlienTouchIosLeafS`, which the `AlienTouchUIKit` package brings, and
in the package from `touch_cli.aln pack`, whose `INTEGRATION.md` names the objects. The [SDK guide](../ext/touch/ios/sdk/README.md#touchkit) has builds
without either. No file has to be imported from exactly one place, and an app without the Kit stays as it is.

The class has no header and no symbol. One function returns it, and a protocol of your own gives its methods types. Copy the lines for your language.

**Swift.** Put this into a file of the app, such as `AMTouchKit.swift`:

```swift
import AlienTouchCore  // AlienTouchUIKit for the package of the repository
import UIKit

/// Where a sheet or an overlay came from. A sheet of the app that the Kit should dismiss has these two properties.
@objc(AMTouchKitDismissOrigin) public protocol AMTouchKitDismissOrigin: NSObjectProtocol {
    var screenId: UInt32 { get }
    var resultingDepth: UInt32 { get }
}

/// A tag that a method of the Kit returned. The Kit finds this protocol and the next one by the names in parentheses. The class of a tag is made at run
/// time: NSClassFromString("AMTouchKitOriginTag") as? AMTouchKitOriginTag.Type, after the first use of AMTouchKitBridge.
@objc(AMTouchKitOriginTag) public protocol AMTouchKitOriginTag: AMTouchKitDismissOrigin {
    @objc(initWithScreenId:resultingDepth:viewEpoch:owningView:)
    init(screenId: UInt32, resultingDepth: UInt32, viewEpoch: UInt32, owningView: UIView)
    var viewEpoch: UInt32 { get }
    var owningView: UIView? { get }
    var instanceId: UInt64 { get set }
}

/// What the Kit adds to AMUIKitViewController.
@MainActor @objc(AMTouchKit) public protocol AMTouchKit: NSObjectProtocol {
    var tkNativeViewsMask: UInt32 { get }
    var tkNotifyHandler: ((String, String, Int) -> Void)? { get set }
    var tkCommittedTopScreenProvider: (() -> UInt32)? { get set }
    var tkFlushPendingQueue: (() -> Void)? { get set }
    func installTouchKitDefaults()
    func invalidateRuntimeInstance()
    func setAllowedNativeServices(_ services: Set<String>)
    func setForceFailViewKinds(_ kinds: Set<String>)
    @objc(stampOriginTagOnView:screenId:resultingDepth:viewEpoch:)
    func stampOriginTag(on view: UIView, screenId: UInt32, resultingDepth: UInt32, viewEpoch: UInt32) -> AMTouchKitOriginTag?
    func attachSheetDelegate(_ controller: UIPresentationController?)
    func tkSyncPlainOverlayTags() -> AMTouchKitOriginTag?
    @discardableResult func requestSerializedOriginPop(_ screenId: UInt32, resultingDepth: UInt32) -> Bool
    @discardableResult func requestSerializedOriginPop(_ screenId: UInt32, resultingDepth: UInt32, originViewEpoch: UInt32) -> Bool
    func registerCapsProbeNodeId(_ nodeId: UInt32, handlerId: UInt32)
    func notifyCodeEpochCommitted()
    @objc(stepCapsProbeForCommittedEpoch:handlerId:) func stepCapsProbe(forCommittedEpoch nodeId: UInt32, handlerId: UInt32)
}

@_silgen_name("am_touch_kit_controller_class")
private func kitClass(_ own: UnsafeRawPointer?) -> UnsafeRawPointer?
@MainActor public enum AMTouchKitBridge {
    /// A controller with the Kit. Call installTouchKitDefaults() next.
    public static func makeController(policyMask: UInt32) -> AMUIKitViewController & AMTouchKit {
        controllerClass.init(policyMask: policyMask) as! AMUIKitViewController & AMTouchKit
    }
    /// The class of these controllers, for its other initializers.
    public static var controllerClass: AMUIKitViewController.Type {
        Unmanaged<AnyObject>.fromOpaque(kitClass(nil)!).takeUnretainedValue() as! AMUIKitViewController.Type
    }
    /// Gives a subclass of AMUIKitViewController of the app the Kit's methods that it does not have itself. Call it before the first controller, and only
    /// for the class at the top if several classes of yours are to have the Kit: those below it inherit it.
    public static func add(to kind: AMUIKitViewController.Type) {
        precondition(kitClass(Unmanaged.passUnretained(kind as AnyObject).toOpaque()) != nil, "\(kind) can't have the Kit")
    }
}
```

Then make a controller. `AMTouchKitBridge.controllerClass` is the class itself, for its other initializers.

```swift
let host = AMTouchKitBridge.makeController(policyMask: mask)
host.installTouchKitDefaults()
host.setAllowedNativeServices(["native.share", "touch_kit.secure_store"])
```

**Objective-C.** The same declarations. You can leave out what you don't use:

```objc
FOUNDATION_EXPORT Class am_touch_kit_controller_class(Class own);

@protocol AMTouchKitDismissOrigin <NSObject>
@property(nonatomic, readonly) uint32_t screenId, resultingDepth;
@end

// The class of a tag is made at run time too: NSClassFromString(@"AMTouchKitOriginTag") after the first call above.
@protocol AMTouchKitOriginTag <AMTouchKitDismissOrigin>
- (instancetype)initWithScreenId:(uint32_t)sid resultingDepth:(uint32_t)depth viewEpoch:(uint32_t)ep owningView:(UIView *)view;
@property(nonatomic, readonly) uint32_t viewEpoch;
@property(nonatomic, weak, readonly) UIView *owningView;
@property(nonatomic) uint64_t instanceId;
@end

@protocol AMTouchKit <UISheetPresentationControllerDelegate>
@property(nonatomic, readonly) uint32_t tkNativeViewsMask;
@property(nonatomic, copy) void (^tkNotifyHandler)(NSString *title, NSString *body, NSInteger delaySec);
@property(nonatomic, copy) uint32_t (^tkCommittedTopScreenProvider)(void);
@property(nonatomic, copy) void (^tkFlushPendingQueue)(void);
- (void)installTouchKitDefaults;
- (void)invalidateRuntimeInstance;
- (void)setAllowedNativeServices:(NSSet<NSString *> *)services;
- (void)setForceFailViewKinds:(NSSet<NSString *> *)kinds;
- (id<AMTouchKitOriginTag>)stampOriginTagOnView:(UIView *)view screenId:(uint32_t)sid resultingDepth:(uint32_t)depth viewEpoch:(uint32_t)ep;
- (void)attachSheetDelegate:(UIPresentationController *)pc;
- (id<AMTouchKitOriginTag>)tkSyncPlainOverlayTags;
- (BOOL)requestSerializedOriginPop:(uint32_t)originScreenId resultingDepth:(uint32_t)depth;
- (BOOL)requestSerializedOriginPop:(uint32_t)originScreenId resultingDepth:(uint32_t)depth originViewEpoch:(uint32_t)originViewEpoch;
- (void)registerCapsProbeNodeId:(uint32_t)nodeId handlerId:(uint32_t)handlerId;
- (void)notifyCodeEpochCommitted;
- (void)stepCapsProbeForCommittedEpoch:(uint32_t)nodeId handlerId:(uint32_t)handlerId;
@end

AMUIKitViewController<AMTouchKit> *host =
    [[am_touch_kit_controller_class(Nil) alloc] initWithPolicyMask:mask];
[host installTouchKitDefaults];
```

**A class of your own.** The compiler can't make a subclass or a category of a class that it doesn't know. Write a subclass of `AMUIKitViewController`
instead, and give it the Kit before you make the first controller: `AMTouchKitBridge.add(to: ShopController.self)` in Swift, or in Objective-C:

```objc
@interface ShopController : AMUIKitViewController
@end
@interface ShopController (TouchKit) <AMTouchKit>
@end
@implementation ShopController
+ (void)load { am_touch_kit_controller_class(self); }
@end
```

- It gets each method of the Kit that it doesn't define itself, so your method wins, as one in a category did.
- `super` is `AMUIKitViewController`, not the Kit. If you override `viewDidLayoutSubviews`, call `tkSyncPlainOverlayTags` after `super`. If you override
  `presentViewController:animated:completion:`, call `attachSheetDelegate:` with the sheet's `presentationController`.
- A category with new methods can go on `AMUIKitViewController`. The Kit's class inherits them.
- **Above the class with the Kit,** an override of `presentViewController:animated:completion:`, or a swizzle of it, runs as before and in its order,
  also UIKit's own method. But its `_cmd` is `tkPresentAbove:animated:completion:`, because the Kit has to call it under a name of its own. A call of `super`
  is as usual. Code that reads `_cmd` sees that name. Above the Kit's class, a method that forwards the message (`forwardInvocation:`, aspect libraries) does not present:
  the line in the log is all.
- If several classes of yours are to have the Kit, ask for the one at the top. The classes below it inherit the Kit, and their overrides may call `super`. After a
  class has got the Kit, a class above it can't get it: the function returns `Nil` and says so in the log. In Objective-C a `+load` in the top class is always
  early enough. Classes side by side can each have it.

**From the older Kit.** An app that imported `AMTouchKitAdapter.h` removes the import and uses the lines above. `[AMTouchKitViewController alloc]` becomes
`[am_touch_kit_controller_class(Nil) alloc]`, `AMTouchKitViewController *` becomes `AMUIKitViewController<AMTouchKit> *`, and `AMTouchKitOriginTag *` becomes
`id<AMTouchKitOriginTag>`. A link that fails on `_am_touch_kit_attach` still has the old header.

- A subclass of `AMTouchKitViewController` becomes a class of your own as above, and so does a category that replaces a method of the Kit.
- A `@catch` around `presentViewController:animated:completion:` no longer runs, see [Exceptions of a presentation](#opt-in-companion-host-adapters-exttouch_kit).
- An app and its test bundle can have the older and the newer Kit, in either order. If their hosts differ, the class of the newer one doesn't get
  `viewDidLayoutSubviews` and `presentViewController:animated:completion:` from the older one, whose `super` is the other host. A category of the app that replaces another
  method of the older Kit does serve both, so it must not call `super`.
- **Who learns of a failed presentation when versions are mixed,** in either order of loading. On a controller without the Kit, or of the older Kit's class,
  the caller gets the exception as before. A controller of this Kit ends it, and tells this UIKit host, the share of this Kit and the share of the older Kit.
  Two callers do not learn of it:
  - A UIKit host from before this change. It takes the sheet as shown: a sheet of the module counts as up, and a share of the host's own does not get -31.
    This takes a host and a Kit of different versions, for example a newer test bundle in an older app, so build both from the same sources.
  - The older Kit's share from the class of a second image with the older Kit, **only if a class of the older Kit was the first of the process.** Then that
    share runs the older code, and only the first older class gets the newer method. It takes two images with the older Kit and a third with this one. If
    this Kit is first, every older class that loads later shares by its code, and there is no such limit.

---

## Architecture Reference

See [`docs/designs/touch/alien-touch-kit-design.md`](designs/touch/alien-touch-kit-design.md) for the complete 3-LLM-approved architecture specification, security invariants, formal verification contracts, and host adapter state machines.
