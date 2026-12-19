# AlienTouch Kit (`touch_kit`): Opt-In UI and App Services Guide

**AlienTouch Kit (`lib/touch_kit/`, `ext/touch_kit/`)** is a strictly opt-in, pay-for-what-you-import batteries-included UI and App Services layer built directly on top of unmodified core AlienTouch (`lib/touch/`, `ext/touch/`).

<p align="center">
  <img src="assets/touch-kit-showcase.gif" alt="AlienTouch Kit Showcase: Live-Executed Feed, Collapsing Header, Widget Gallery, Sheets, Icons, and AMDP v1 Live Reload" width="640"><br>
  <em>Live-executed 640x480 capture of <code>examples/touch_kit_showcase/</code> running on <code>ext/touch/core</code> (<code>AM_PROFILE_UI_V1</code>, <code>AM_SLAB_FEED</code>): Light, Dark, and High-Contrast themes, 1,000-item 2-column virtual grid, widget gallery, sheets/alerts/toasts, 27-icon catalog, and digest-verified <code>AMDP v1</code> live reload (246,217 B, 12 frames).</em>
</p>

## Key Guarantees

- **Zero Core Bloat (`0 B` Impact on Non-Users):** Zero edits to `src/`, `lib/touch/`, or `ext/touch/`. Non-importing targets (`examples/hello_pure.aln`, `examples/touch/counter.aln`, `examples/touch/pulse_feed.aln` across `AMBC`, `aot_wasm32`, `aot_swift`, `aot_kotlin`, `aot_arm64`, plus all 16 stripped `make tools` native binaries compared against `origin/main`) have zero `lib/touch_kit/*` compile inputs in pre-strip transitive macro expansions and byte-exact identical stripped outputs. All 19 Kit `.aln` modules measure **3,428 LOC** total (**2,506** standard + **922** `MIR-Mob`, within the `<= 3,440` / `<= 950` budgets).
- **Pay-For-What-You-Import Wasm32 AOT Sizes (App Module Only, Excluding Demo Assets; [results_touch_kit.json](../bench/touch/results_touch_kit.json)):**
  - Theme-only app (`tk_theme`): **3,233 B** raw (**1,771 B** gz9; budget `<= 8 KiB` / `<= 4 KiB`)
  - Nav + Forms + List app: **8,654 B** raw (**4,015 B** gz9; budget `<= 28 KiB` / `<= 12 KiB`)
  - Full 8-fragment `touch_kit_showcase` (`showcase.aot.wasm`): **49,092 B** raw (**17,957 B** gz9; within `<= 48 KiB` / `<= 18 KiB` budget)
  - Core Web runtime (`alien_touch_core.wasm` + 7 split `touch/web/*.mjs`, reported separately): **68,014 B** raw (**31,288 B** gz9) Wasm + **54,840 B** raw (**23,489 B** gz9) JS
  - Opt-in Web companion core (`ext/touch_kit/web/touch_kit_web.mjs` + `touch_kit.css`, readable unminified source with zero static import of `touch_kit_scroll.mjs`, reported separately): **29,320 B** raw (**10,211 B** gz9; budget `<= 30 KiB` / `<= 10 KiB`)
  - Opt-in Mode 2 scroll module (`ext/touch_kit/web/touch_kit_scroll.mjs`, reported separately): **10,183 B** raw (**2,773 B** gz9; budget `<= 12 KiB` / `<= 3.5 KiB`)
- **Sub-Millisecond `AMDP v1` Compiler Delta & Live Host Apply ([results_touch_kit.json](../bench/touch/results_touch_kit.json)):**
  - Native x86-64 `AMDP v1` compiler delta (`INC-MODE-FAST`, 1 fn): **0.130 ms** median (**337 B** forward patch / **308 B** reverse patch, **39.9x** faster than `5.210 ms` cold compile; `15/15` fast hits, `0` fallbacks) on the full 9-module showcase (`app.aln` + all 8 `lib/touch_kit/mob/tk_*.aln` fragments, `1,337 LOC`, `48,862 B` full `AMBC`)
  - Native C11 host apply + live commit (reported separately, excluding platform display paint): **0.712 ms** `am_bc_apply_delta` (SHA-256 verify + splice) + **0.569 ms** `am_app_hot_reload_live` + `am_app_commit` = **1.280 ms** combined host apply
- **22 Mechanized Lean 4 Proofs (Zero-Drift Extraction):** All 18 scalar roots in `lib/touch_kit/kernel.aln` are extracted directly via `alien-lean` into `bench/verify/touch_kit/TouchKitExtracted.lean`, proved in `bench/verify/touch_kit/TouchKitExtractedProof.lean` (22 public / 96 total theorems, `0 sorry`, `0 axiom`, frozen contract `TouchKitExtractedContract.txt`), and enforced by `make verify-touch-kit`. Inside `tk_ctrl_3_wcag_contrast_exact_formula`, all 256 sRGB LUT entries are certified in Init-only Lean 4 via exact integer arithmetic (`c <= 10` linear `6425*c/323`, `c >= 11` 5th/12th-power integer inequality `((40*c+561)/10761)^(12/5)`) using pure kernel `decide` (zero reals, zero `Lean.ofReduceBool`), non-vacuousness (`wcagChanFloor`) is proved via discrete IVT, and the `±1.5 Q16` luminance premise is discharged inside the public contract to prove `< 4 Q8` contrast error directly from the exact WCAG 2.1 transfer function.
- **Canonical Host Policy, Image-URI Parity, & Fuel-Bounded `MIR-Mob` Ceilings:** All four HTTPS validators (`lib/touch_kit/kernel.aln`, `lib/touch_kit/mob/tk_media.aln`, `lib/touch_kit/mob/tk_device.aln`, and `ext/touch_kit/web/touch_kit_web.mjs`) enforce one shared canonical lowercase ASCII DNS host policy (`[a-z0-9]([a-z0-9-]*[a-z0-9])?`, `>= 2` labels, alphabetic TLD lead, rejecting `xn--` A-labels). All three image-URI validators (`kernel.aln/kit-image-uri-valid?`, `tk_media.aln/tk-image-uri-ok?`, and `touch_kit_web.mjs/isSafeImageHttpsUrl`) enforce identical URI grammar and decoded-byte rules (`bundle://[a-z0-9_]{1,64}` or query-free, fragment-free, dot-segment-free `https://`; `%20` allowed; `%00..%1F`, `%7F`, `%80..%FF`, `%2E`, `%2F`, and `%5C` rejected identically across all 24 shared parity corpus URIs).
  - **Precompiled `MIR-Mob` Route Tables (`tk_nav.aln`):** `tk-compile-routes` enforces `<= 32` patterns, `<= 512 B` per pattern, and `<= tk-max-route-table-bytes` (`640 B`) total raw pattern bytes checked in `O(m)` before scanning any pattern characters. Every legal table up to `640 B` combined with any legal `<= 512 B` path fits comfortably under `500,000` fuel (`<= 460,000` even on mathematical 0%-cache worst-case raw `tk-match-routes`), and any over-cap table (`641 B`, `2 x 512 B = 1,024 B`, or `32 x 502-503 B = 16,064 B`) returns `(make-TkRouteTable false (vec))` cleanly without an `AM_ERR_FUEL` trap. `tk-match-routes` recompiles patterns on every call and is intended for small or one-off route sets only: production apps should compile once via `tk-compile-routes` (in `init`/state) and call `tk-route-table-match`, never pairing raw `tk-match-routes` with max-cap device builds in the same turn.
  - **Shared `update` + `view` Turn Fuel Budget & Device Caps (`tk_media.aln`, `tk_device.aln`):** Because `am_runtime.c` applies the single `500,000` per-turn fuel budget across BOTH `update` and `view`, max-cap `MIR-Mob` device builds (`tk_media.aln` HTTPS image URIs `<= 512 B`; `tk_device.aln` ASCII caps `title <= 64 B`, `text <= 256 B`, `url <= 256 B`, `escaped <= 256 B`) should run in turns with lightweight views or keep payloads well below the caps. Standard Alien (`kernel.aln`, `device.aln`) and Web retain full ceilings (`<= 2,048 B` URLs, `<= 120 B` share title, `<= 1,024 B` share text, `<= 7,800 B` clipboard, `<= 8,192 B` post-escape JSON).
- **Presentation Verification Status:** Live C11 `ext/touch/core` showcase execution (`render_showcase_gif.aln --check`), durable Tier-2 `data_demo.aln --self-test`, Node Web adapter tests (26 suites), AND real iPhone 17 Pro iOS 26.2 Simulator Mobile Safari portrait verification (`xcrun simctl`, `1206x2622`, all Wasm/ESM/PNG assets `200 OK`, visually inspected with zero overflow or clipping) all PASS.

## Module Catalog

### Standard Alien Pipeline (`lib/touch_kit/*.aln`, all 11 modules `--strict-types --caps none`)

- **`touch_kit.kernel` (`lib/touch_kit/kernel.aln`):** Single-source verified leaf kernels imported by all standard modules and extracted to Lean 4 (`blend-rgba-over`, `srgb-chan-lin-q16`, `wcag-lum-q16`, `wcag-contrast-q8`, `present-id-valid?`, `present-can-push?`, `present-pop-depth`, `present-pop-to-root-depth`, `collapse-step`, `collapse-rebound`, `collapse-sync-jump`, `collapse-expand-explicit`, `collapse-from-scroll-y`, `deep-link-parse-pos-id`, `kit-cap-allowed?`, `slider-snap-q4`, `grid-row-count`, `list-window-clamp`, `page-can-consume?`, `page-consume-terminal`, `kit-https-url-valid?`, `kit-image-uri-valid?`).
- **`touch_kit.theme` (`lib/touch_kit/theme.aln`):** Light, Dark, High-Contrast Light (`>= 1808 Q8`), and High-Contrast Dark (`>= 1808 Q8`) `ThemeTokens` plus style builders over the 11 verified `chrome:*` roles (`chrome:root`, `chrome:nav`, `chrome:tabbar`, `chrome:tab_active`, `chrome:card`, `chrome:chip`, `chrome:chip_active`, `chrome:action_btn`, `chrome:fab`, `chrome:glass_pill`, `chrome:heart_burst`).
- **`touch_kit.icons` (`lib/touch_kit/icons.aln`):** Typed `IconId` catalog covering all 27 built-in dotted icons: 16 Tier-A icons built into both iOS SF Symbols and Android SDK drawables (`albums`, `bookmark`, `camera`, `expand`, `feed`, `heart`, `heart.fill`, `moon`, `pin`, `refresh`, `share`, `sparkles`, `studio`, `sun`, `verified`, `worlds`) plus 11 Tier-B icons (`add`, `albums.fill`, `bell`, `bookmark.fill`, `comment`, `home`, `home.fill`, `more`, `search`, `send`, `worlds.fill`).
- **`touch_kit.nav` (`lib/touch_kit/nav.aln`):** Unified stock-z-order-safe `PresentStack` (`NAV`, `SHEET`, `ALERT`, depth `0..8`, monotonic `u32` screen IDs, `pop-to-root` -> depth `0`, `present-pop-by-id` via `AM_EV_TAP`), single-pass `match-deep-link` router, `kit-app-bar`, `kit-tab-bar`, `kit-screen`, and single-consumer `CollapseHeaderState` controller.
- **`touch_kit.sheet` (`lib/touch_kit/sheet.aln`):** `kit-sheet-entry` (detents `{0: LARGE, 1: MEDIUM, 2: MEDIUM_AND_LARGE}`), `kit-dialog-entry`, and clock-free `ToastQueue` supporting both Mode A (sole timer consumer, fixed duration `D`) and Mode B (`500 ms` `tk-ticker` with `ceil(D/500) + 1` tick lower bound).
- **`touch_kit.forms` (`lib/touch_kit/forms.aln`):** Controlled `FormField` and `kit-text-field` (never emits core-managed `AM_PROP_TEXT_REV`), linear validators, `kit-button`, `kit-toggle` (`AM_PROP_CHECKED` + `AM_PROP_A11Y_TRAITS`), `kit-chip`, `kit-caps-probe`, and `host_native_views_mask`-negotiated `kit-slider` / `kit-picker` (with pure-Alien fallbacks).
- **`touch_kit.list` (`lib/touch_kit/list.aln`):** `kit-virtual-grid` (`1..6` cols up to `AM_MAX_LAZY_TOTAL`), one-shot atomic `FeedState` pagination (`req_active` consumed via `kernel/page-consume-terminal`, `sort_dir`, internal `next_cursor`, `PageOrderViolation`), empty/error/skeleton/section-header helpers.
- **`touch_kit.media` (`lib/touch_kit/media.aln`):** `kit-async-image`, `kit-avatar`, `kit-media-card`, and `kit-zoomable-image` (wrapping `touch.dsl/pinch-translate-delta`).
- **`touch_kit.device` (`lib/touch_kit/device.aln`):** Cooperative `KitCapSet` attenuation plus wire-safe post-escape `<= 8,192 B` flat-JSON effect builders for `AM_EFF_HAPTIC`, `native.share`, `native.clipboard`, `native.open_url`, `touch_kit.notify`, and write-only opaque-handle `touch_kit.secure_store`.
- **`touch_kit.data` (`lib/touch_kit/data.aln`):** Pure scoped `QueryState` + `O(1)` amortized indexed `OutboxState` (intrusive HAMT doubly-linked FIFO + bounded `1,024`-entry acked dedup ring) staging atomically into `db.store/DbTxn`. Durable `db.storage` `DurableTier2Sync` WAL commits live in the imperative shell `examples/touch_kit_showcase/data_demo.aln` (`--caps fs,try`).
- **`touch_kit.bundle` (`lib/touch_kit/bundle.aln`):** One-Reader `MIR-Mob` fragment admission gate (`touch.fe_sexpr/parse-source-forms`), rejecting `(caps ...)` (`AM_ERR_CAP_DENIED = -23`), `#!`, non-`Tk`/`tk-` symbols, and Pass-1 generated helper collisions (`make-<T>`, `<T>-p`, `<T>-<field>`, `<Ctor>`, `<Ctor>-p`) while placing `app.aln` at module index `0`.

### `MIR-Mob` Fragments (`lib/touch_kit/mob/tk_*.aln`)

Compose only the fragments your mobile/Wasm app uses via `touch_kit.bundle/kit-compose-mob-modules`: `tk_theme`, `tk_icons`, `tk_nav`, `tk_sheet`, `tk_forms`, `tk_list`, `tk_media`, `tk_device`.

### Opt-In Companion Host Adapters (`ext/touch_kit/`)

- **Web (`ext/touch_kit/web/touch_kit_web.mjs` + `touch_kit.css` + opt-in `touch_kit_scroll.mjs`):** CSP-safe `createElementNS` 27-icon SVG renderer, `chrome:*` CSS hook, redirect/revocation/retained-node-safe image loader, runtime-instance guard, FIFO `AM_EFF_TIMER` -> `AM_EV_TIMER (8)`, per-service allowlist, ephemeral in-memory session vault, live fallback native view sentinel, serialized origin-checked `Escape`/scrim/`popstate` dismissal with `ModalHistory.settle()`, and opt-in Mode 2 sole-rAF collapsing scroll controller (`touch_kit_scroll.mjs`).
- **iOS (`ext/touch_kit/ios/AMTouchKitAdapter.h`):** `AMUIKitViewController` subclass with sole-owner `dispatchCommittedEffects`, runtime-instance guard, Keychain vault, FIFO timers, haptics, native views, and serialized sheet-delegate + `dismissPresentation:` dismissal.
- **Android (`ext/touch_kit/android/TouchKitAndroidAdapter.java`):** Companion adapter with strict `\n` (`0x0A`) native payload splitting, runtime-instance guard, unified reload+ingress barrier (`adapter.hotReloadLive` / `adapter.hotReloadBytecode` / `adapter.ensureProbeCurrent()`) holding reload effects and gating queued input until the `"touch_kit.caps"` epoch probe commits (with closed-host checks preventing post-close throws), Keystore AES-GCM vault, Tier-B accessible icon fallback, FIFO timers, haptics, native views, and presentation-owned serialized `DialogInterface.OnKeyListener` + Activity Back + scrim dismissal.

## Quick Commands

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
./build/alien --lib-dir lib --strict-types --caps fs,try --file examples/touch_kit_showcase/data_demo.aln --bin /tmp/tk_data_demo && /tmp/tk_data_demo --self-test

# Verify reproducible showcase GIF freshness
./build/alien-run --lib-dir lib examples/touch_kit_showcase/render_showcase_gif.aln --check
```

## Architecture Reference

See [ALIEN-TOUCH-KIT-DESIGN.md](ALIEN-TOUCH-KIT-DESIGN.md) for the complete 3-LLM-approved architecture specification, security invariants, formal verification contracts, and host adapter state machines.
