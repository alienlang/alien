# AlienTouch Kit (`touch_kit`): Opt-In UI and App Services Guide

> **Start here:** **[Core AlienTouch Guide](TOUCH.md)** | **[Quickstart](TOUCH-QUICKSTART.md)** | **[SwiftUI & Compose Codegen](TOUCH-NATIVE-CODEGEN.md)** | **[Architecture Spec](ALIEN-TOUCH-KIT-DESIGN.md)** | **[Technical Internals](TOUCH-INTERNALS.md)**

**AlienTouch Kit ([`lib/touch_kit/`](../lib/touch_kit/), [`ext/touch_kit/`](../ext/touch_kit/))** is a strictly opt-in, pay-for-what-you-import batteries-included UI and App Services layer built directly on top of unmodified core AlienTouch ([`lib/touch/`](../lib/touch/), [`ext/touch/`](../ext/touch/)). Non-importing apps pay **0 B** of binary or compile overhead.

## Live Dual-Platform Showcase (iOS 26.2 UIKit & Android 15 Material 3)

Every screenshot below renders the exact same single-source pure-Alien [`examples/touch_kit_showcase/app.aln`](../examples/touch_kit_showcase/app.aln) (composed with all 8 [`lib/touch_kit/mob/tk_*.aln`](../lib/touch_kit/mob/) fragments into one `48 KiB` `AMBC v1` module) on live **iPhone 17 Pro (iOS 26.2 UIKit + `AMTouchKitAdapter.h`)** and **Android 15 (Material 3 + `TouchKitAndroidAdapter.java`)**.

### Controls Gallery (Light Mode): Native Sliders, Pickers, Switches, Chips & Badges

<p align="center">
  <img src="assets/touch-kit-gallery-ios-light.png" alt="AlienTouch Kit Controls Gallery on iPhone 17 Pro iOS 26.2 UIKit Light Mode" width="250" />
  &nbsp;&nbsp;&nbsp;
  <img src="assets/touch-kit-gallery-android-light.png" alt="AlienTouch Kit Controls Gallery on Android 15 Material 3 Light Mode" width="250" /><br>
  <em>Left: iPhone 17 Pro (iOS 26.2 UIKit: <code>UISwitch</code>, <code>UISlider</code>, <code>UITextField</code>, SF Symbols, and floating pill tab bar). Right: Android 15 (Material 3: native <code>Switch</code>, <code>SeekBar</code>, <code>Spinner</code>, outlined chips, and Material bottom navigation bar).</em>
</p>

### Controls Gallery (Dark Mode): WCAG AA Theme Tokens

<p align="center">
  <img src="assets/touch-kit-gallery-ios-dark.png" alt="AlienTouch Kit Controls Gallery on iPhone 17 Pro iOS 26.2 UIKit Dark Mode" width="250" />
  &nbsp;&nbsp;&nbsp;
  <img src="assets/touch-kit-gallery-android-dark.png" alt="AlienTouch Kit Controls Gallery on Android 15 Material 3 Dark Mode" width="250" /><br>
  <em>Left: iOS 26.2 Dark theme driven by <code>tk-theme-dark</code>. Right: Android 15 Dark theme with native Material <code>Switch</code>, <code>SeekBar</code>, and <code>Spinner</code>.</em>
</p>

### 1,000-Item Virtualized Feed & Collapsing Navigation

<p align="center">
  <img src="assets/touch-kit-feed-ios-light.png" alt="AlienTouch Kit 1,000-Item Virtualized Feed on iPhone 17 Pro iOS 26.2" width="250" />
  &nbsp;&nbsp;&nbsp;
  <img src="assets/touch-kit-feed-android-light.png" alt="AlienTouch Kit 1,000-Item Virtualized Feed on Android 15 Material 3" width="250" /><br>
  <em>2-column virtualized feed (1,000 items / 500 logical rows via <code>tk_list.aln</code>) with atomic one-shot pagination and collapsing header state.</em>
</p>

### Live-Executed Interactive Walkthrough (`AMDP v1` Hot Reload & Themes)

<p align="center">
  <img src="assets/touch-kit-showcase.gif" alt="AlienTouch Kit Showcase: Live-Executed Feed, Collapsing Header, Widget Gallery, Sheets, Icons, and AMDP v1 Live Reload" width="640"><br>
  <em>Live-executed 640x480 capture of <code>examples/touch_kit_showcase/</code> running on <code>ext/touch/core</code> (<code>AM_PROFILE_UI_V1</code>, <code>AM_SLAB_FEED</code>): Light, Dark, and High-Contrast themes, 1,000-item 2-column virtual grid, widget gallery, sheets/alerts/toasts, 27-icon catalog, and digest-verified <code>AMDP v1</code> live reload (246,217 B, 12 frames).</em>
</p>

---

## Headline Budgets, Hot-Reload Latency & Formal Verification

All measurements come from [`bench/touch/results_touch_kit.json`](../bench/touch/results_touch_kit.json) (code + runtime + UI chrome only, excluding demo assets):

- **Zero Core Bloat (`0 B` Impact on Non-Users):**
  - Zero edits to `src/`, `lib/touch/`, or `ext/touch/`.
  - Non-importing targets (`examples/hello_pure.aln`, `examples/touch/counter.aln`, `examples/touch/pulse_feed.aln` across `AMBC`, `aot_wasm32`, `aot_swift`, `aot_kotlin`, `aot_arm64`, plus all 16 stripped `make tools` binaries) stay byte-exact identical with zero transitive `lib/touch_kit/*` inputs.
  - All 19 Kit `.aln` modules measure **3,428 LOC** total (**2,506** standard + **922** `MIR-Mob`, within the `<= 3,440` / `<= 950` budgets).
- **Pay-For-What-You-Import Wasm32 AOT Sizes (App Module Only):**
  - Theme-only app (`tk_theme`): **3,233 B** raw (**1,771 B** gz9; budget `<= 8 KiB` / `<= 4 KiB`)
  - Nav + Forms + List app: **8,654 B** raw (**4,015 B** gz9; budget `<= 28 KiB` / `<= 12 KiB`)
  - Full 8-fragment `touch_kit_showcase` (`showcase.aot.wasm`): **49,092 B** raw (**17,957 B** gz9)
  - Core Web runtime (`alien_touch_core.wasm` + 7 split `touch/web/*.mjs`, reported separately): **68,014 B** raw (**31,288 B** gz9) Wasm + **54,840 B** raw (**23,489 B** gz9) JS
  - Opt-in Web companion core ([`touch_kit_web.mjs`](../ext/touch_kit/web/touch_kit_web.mjs) + [`touch_kit.css`](../ext/touch_kit/web/touch_kit.css), unminified, zero static import of scroll module): **29,320 B** raw (**10,211 B** gz9)
  - Opt-in Mode 2 scroll controller ([`touch_kit_scroll.mjs`](../ext/touch_kit/web/touch_kit_scroll.mjs), reported separately): **10,183 B** raw (**2,773 B** gz9)
- **Sub-Millisecond `AMDP v1` Compiler Delta & Host Apply:**
  - Native x86-64 `AMDP v1` compiler delta (`INC-MODE-FAST`, 1 fn): **0.130 ms** median (**337 B** forward / **308 B** reverse patch, **39.9x** faster than `5.210 ms` cold compile; `15/15` fast hits, `0` fallbacks) on the full 9-module showcase (`1,337 LOC`, `48,862 B` `AMBC`).
  - Native C11 host apply + live commit (excluding platform display paint): **0.712 ms** `am_bc_apply_delta` (SHA-256 verify + splice) + **0.569 ms** `am_app_hot_reload_live` + `am_app_commit` = **1.280 ms** combined.
- **22 Mechanized Lean 4 Proofs (Zero-Drift Extraction):**
  - All 18 scalar roots in [`lib/touch_kit/kernel.aln`](../lib/touch_kit/kernel.aln) extract via `alien-lean` into [`bench/verify/touch_kit/TouchKitExtracted.lean`](../bench/verify/touch_kit/TouchKitExtracted.lean) and are proved in [`bench/verify/touch_kit/TouchKitExtractedProof.lean`](../bench/verify/touch_kit/TouchKitExtractedProof.lean) (**22** public / **96** total theorems, `0 sorry` = zero skipped proof steps inside Lean, `0 axiom`, enforced by `make verify-touch-kit`).
  - `tk_ctrl_3_wcag_contrast_exact_formula` certifies all 256 sRGB LUT entries directly from the exact WCAG 2.1 transfer function using Init-only exact integer arithmetic and kernel `decide`, proving `< 4 Q8` contrast error.
- **Cross-Platform Security & Fuel Guarantees:**
  - All 4 HTTPS validators (`kernel.aln`, `tk_media.aln`, `tk_device.aln`, `touch_kit_web.mjs`) enforce one canonical lowercase ASCII DNS host policy (`>= 2` labels, alphabetic TLD lead, rejecting `xn--` A-labels).
  - All 3 image-URI validators enforce identical URI grammar and decoded-byte rules (`bundle://[a-z0-9_]{1,64}` or query-/fragment-/dot-segment-free `https://`, verified across all 24 parity corpus URIs).
  - **Precompiled Route Tables (`tk_nav.aln`):** Call `tk-compile-routes` once in `init` (`<= 32` patterns, `<= 512 B` per pattern, `<= 640 B` total raw bytes) and match with `tk-route-table-match` so every legal table stays comfortably under the `500,000` shared `update`+`view` per-turn fuel budget without risking `AM_ERR_FUEL`.
  - **Per-Turn Device Ceilings (`tk_media.aln`, `tk_device.aln`):** `MIR-Mob` caps keep shared `update`+`view` turns fuel-safe (`<= 512 B` HTTPS image URIs; `title <= 64 B`, `text <= 256 B`, `url <= 256 B`); standard Alien (`kernel.aln`, `device.aln`) and Web retain full ceilings (`<= 2,048 B` URLs, `<= 7,800 B` clipboard, `<= 8,192 B` JSON).
- **Verified Across All Three Platforms:**
  - Live C11 `ext/touch/core` execution (`render_showcase_gif.aln --check`), durable Tier-2 `data_demo.aln --self-test`, 26 Node Web adapter suites, real **iPhone 17 Pro (iOS 26.2 UIKit + Mobile Safari)** captures, and real **Android 15 (Material 3)** captures all pass.

---

## Developer Quickstart: Composing an App with `touch_kit`

Pick only the [`lib/touch_kit/mob/tk_*.aln`](../lib/touch_kit/mob/) fragments your screens need, compose them with [`touch_kit.bundle`](../lib/touch_kit/bundle.aln), and emit either a `AMBC v1` mobile bytecode or a static AOT Wasm32 bundle:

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
         (tog (tk-toggle 11 "Alerts" (State-alerts s) (TkTheme-fg th) 2)))
    (tk-screen 1 th (vec btn tog))))
```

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

## Module & Adapter Reference

### Standard Alien Pipeline ([`lib/touch_kit/`](../lib/touch_kit/), all 11 modules `--strict-types --caps none`)

- **[`touch_kit.kernel`](../lib/touch_kit/kernel.aln):** Single-source verified leaf kernels extracted to Lean 4 (`blend-rgba-over`, `srgb-chan-lin-q16`, `wcag-lum-q16`, `wcag-contrast-q8`, `present-id-valid?`, `present-can-push?`, `present-pop-depth`, `present-pop-to-root-depth`, `collapse-step`, `collapse-rebound`, `collapse-sync-jump`, `collapse-expand-explicit`, `collapse-from-scroll-y`, `deep-link-parse-pos-id`, `kit-cap-allowed?`, `slider-snap-q4`, `grid-row-count`, `list-window-clamp`, `page-can-consume?`, `page-consume-terminal`, `kit-https-url-valid?`, `kit-image-uri-valid?`).
- **[`touch_kit.theme`](../lib/touch_kit/theme.aln):** Light, Dark, High-Contrast Light (`>= 1808 Q8`), and High-Contrast Dark (`>= 1808 Q8`) `ThemeTokens` plus style builders over the 11 verified `chrome:*` roles (`chrome:root`, `chrome:nav`, `chrome:tabbar`, `chrome:tab_active`, `chrome:card`, `chrome:chip`, `chrome:chip_active`, `chrome:action_btn`, `chrome:fab`, `chrome:glass_pill`, `chrome:heart_burst`).
- **[`touch_kit.icons`](../lib/touch_kit/icons.aln):** Typed `IconId` catalog covering all 27 built-in dotted icons: 16 Tier-A icons built into both iOS SF Symbols and Android SDK drawables (`albums`, `bookmark`, `camera`, `expand`, `feed`, `heart`, `heart.fill`, `moon`, `pin`, `refresh`, `share`, `sparkles`, `studio`, `sun`, `verified`, `worlds`) plus 11 Tier-B icons (`add`, `albums.fill`, `bell`, `bookmark.fill`, `comment`, `home`, `home.fill`, `more`, `search`, `send`, `worlds.fill`).
- **[`touch_kit.nav`](../lib/touch_kit/nav.aln):** Unified stock-z-order-safe `PresentStack` (`NAV`, `SHEET`, `ALERT`, depth `0..8`, monotonic `u32` screen IDs, `pop-to-root` -> depth `0`, `present-pop-by-id` via `AM_EV_TAP`), single-pass `match-deep-link` router, `kit-app-bar`, `kit-tab-bar`, `kit-screen`, and single-consumer `CollapseHeaderState`.
- **[`touch_kit.sheet`](../lib/touch_kit/sheet.aln):** `kit-sheet-entry` (detents `{0: LARGE, 1: MEDIUM, 2: MEDIUM_AND_LARGE}`), `kit-dialog-entry`, and clock-free `ToastQueue` supporting Mode A (sole timer consumer) and Mode B (`500 ms` `tk-ticker`).
- **[`touch_kit.forms`](../lib/touch_kit/forms.aln):** Controlled `FormField` and `kit-text-field` (never emits core-managed `AM_PROP_TEXT_REV`), linear validators, `kit-button`, `kit-toggle` (`AM_PROP_CHECKED` + `AM_PROP_A11Y_TRAITS`), `kit-chip`, `kit-caps-probe`, and `host_native_views_mask`-negotiated `kit-slider` / `kit-picker` (with pure-Alien fallbacks).
- **[`touch_kit.list`](../lib/touch_kit/list.aln):** `kit-virtual-grid` (`1..6` cols up to `AM_MAX_LAZY_TOTAL`), one-shot atomic `FeedState` pagination (`req_active` consumed via `kernel/page-consume-terminal`, `sort_dir`, internal `next_cursor`, `PageOrderViolation`), plus empty, error, skeleton, and section-header helpers.
- **[`touch_kit.media`](../lib/touch_kit/media.aln):** `kit-async-image`, `kit-avatar`, `kit-media-card`, and `kit-zoomable-image` (wrapping `touch.dsl/pinch-translate-delta`).
- **[`touch_kit.device`](../lib/touch_kit/device.aln):** Cooperative `KitCapSet` attenuation plus wire-safe post-escape `<= 8,192 B` flat-JSON effect builders for `AM_EFF_HAPTIC`, `native.share`, `native.clipboard`, `native.open_url`, `touch_kit.notify`, and write-only opaque-handle `touch_kit.secure_store`.
- **[`touch_kit.data`](../lib/touch_kit/data.aln):** Pure scoped `QueryState` + `O(1)` amortized indexed `OutboxState` (intrusive HAMT doubly-linked FIFO + bounded `1,024`-entry acked dedup ring) staging atomically into `db.store/DbTxn`; durable `db.storage` `DurableTier2Sync` WAL commits live in [`examples/touch_kit_showcase/data_demo.aln`](../examples/touch_kit_showcase/data_demo.aln) (`--caps fs,try`).
- **[`touch_kit.bundle`](../lib/touch_kit/bundle.aln):** One-Reader `MIR-Mob` fragment admission gate (`touch.fe_sexpr/parse-source-forms`), rejecting `(caps ...)` (`AM_ERR_CAP_DENIED = -23`), `#!`, non-`Tk`/`tk-` symbols, and Pass-1 generated helper collisions while placing `app.aln` at module index `0`.

### `MIR-Mob` Fragments ([`lib/touch_kit/mob/`](../lib/touch_kit/mob/))

Compose only the fragments your mobile/Wasm app uses via `touch_kit.bundle/kit-compose-mob-modules`: [`tk_theme.aln`](../lib/touch_kit/mob/tk_theme.aln), [`tk_icons.aln`](../lib/touch_kit/mob/tk_icons.aln), [`tk_nav.aln`](../lib/touch_kit/mob/tk_nav.aln), [`tk_sheet.aln`](../lib/touch_kit/mob/tk_sheet.aln), [`tk_forms.aln`](../lib/touch_kit/mob/tk_forms.aln), [`tk_list.aln`](../lib/touch_kit/mob/tk_list.aln), [`tk_media.aln`](../lib/touch_kit/mob/tk_media.aln), and [`tk_device.aln`](../lib/touch_kit/mob/tk_device.aln).

### Opt-In Companion Host Adapters ([`ext/touch_kit/`](../ext/touch_kit/))

- **Web ([`touch_kit_web.mjs`](../ext/touch_kit/web/touch_kit_web.mjs) + [`touch_kit.css`](../ext/touch_kit/web/touch_kit.css) + [`touch_kit_scroll.mjs`](../ext/touch_kit/web/touch_kit_scroll.mjs)):** CSP-safe `createElementNS` 27-icon SVG renderer, `chrome:*` CSS hook, redirect/revocation/retained-node-safe image loader, runtime-instance guard, FIFO `AM_EFF_TIMER` -> `AM_EV_TIMER (8)`, per-service allowlist, ephemeral session vault, live fallback native view sentinel, serialized origin-checked `Escape`/scrim/`popstate` dismissal with `ModalHistory.settle()`, and opt-in Mode 2 sole-rAF collapsing scroll controller.
- **iOS ([`AMTouchKitAdapter.h`](../ext/touch_kit/ios/AMTouchKitAdapter.h)):** `AMUIKitViewController` subclass (`AMTouchKitViewController`) with sole-owner `dispatchCommittedEffects`, runtime-instance guard, Keychain vault, FIFO timers, haptics, native `UISlider` / `UIPickerView` views, and serialized sheet-delegate + `dismissPresentation:` dismissal.
- **Android ([`TouchKitAndroidAdapter.java`](../ext/touch_kit/android/TouchKitAndroidAdapter.java)):** Companion adapter with strict `\n` (`0x0A`) native payload splitting, runtime-instance guard, unified reload+ingress barrier (`hotReloadLive` / `hotReloadBytecode` / `ensureProbeCurrent()`), Keystore AES-GCM vault, Tier-B accessible icon fallback, FIFO timers, haptics, native `SeekBar` / `Spinner` views, and presentation-owned serialized Back + scrim dismissal.

---

## Architecture Reference

See [`docs/ALIEN-TOUCH-KIT-DESIGN.md`](ALIEN-TOUCH-KIT-DESIGN.md) for the complete 3-LLM-approved architecture specification, security invariants, formal verification contracts, and host adapter state machines.
