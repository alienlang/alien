<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/alien-touch-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/alien-touch-banner-light.svg">
    <img src="assets/alien-touch-banner-light.svg" alt="AlienTouch: Native Cross-Platform UI Framework" width="440">
  </picture>
</p>

# AlienTouch: Cross-Platform Native Mobile UI (`touch`)

> **Start here:** **[Quickstart](touch-quickstart.md)** | **[Mobile FAQ](touch-faq.md)** | **[SwiftUI & Compose Native Codegen](designs/touch/touch-native-codegen.md)** | **[AlienTouch Kit (`touch_kit`)](touch-kit.md)** | **[Technical Internals & Binary Protocols](internals/touch-internals.md)**

AlienTouch compiles one pure `--strict-types` `.aln` UI codebase onto authentic native widgets across **iOS (`UIKit` + `SwiftUI`)**, **Android (`Views` + `Material 3` + `Compose`)**, and **Web/PWA (`wasm32`)** with **0 B** core Alien compiler overhead ([`lib/touch/`](../lib/touch/), [`ext/touch/`](../ext/touch/)). Develop with sub-2 ms authenticated live hot reload (`AMDP v1`), then ship as zero-VM native ARM64 AOT objects or standalone ejected Swift 6 / Kotlin Compose source.

---

## Headline Benchmarks & Live Capture

- **120 Hz real-device responsiveness (iOS 26.2 & Android 15):**
  - **iOS 26 (`iPhone 17 Pro` M4 Pro Simulator):** **0.024 ms** touch-to-frame p50, **0.21 ms** 10K scroll p50 (**0.00%** 120 Hz jank), and **5.58 ms** live 1-line edit reload (**266x** faster than warm SwiftUI rebuild + launch `1.48 s`, preserving zoom and scroll state).
  - **Android 15 (`SDK 35` Emulator, Material 3):** **0.28 ms** touch-to-frame p50, **0.45 ms** 10K scroll p50, and **1.28 ms** live 1-line edit reload (**4,613x** faster than `5.91 s` SDK rebuild, preserving live state).
- **Engine latency vs V8 JIT (`5/5 #1`, [`head_to_head_report.json`](../bench/touch/head_to_head_report.json)):**
  - `flex-layout-500`: **98.2 us** AOT / **107.0 us** pure Alien (**2.36x / 2.17x** faster than V8 boundary proxy `232.2 us`).
  - `tree-diff-1000`: **110.4 us** AOT / **110.1 us** pure Alien (**2.22x** faster than V8 `244.8 us`).
  - `lazy-list-10k-scroll`: **8.12 us** AOT (**5.05x** V8 boundary proxy `40.97 us`, **1.13x** reference pure-JS VDOM `9.20 us`).
  - `single-row-bump-10k`: **3.27 us** AOT (**4.73x** V8 boundary proxy `15.48 us`) and `streaming-chat-60fps` **13.21 us** pure Alien (**2.65x** V8).
- **Clean AOT builds & zero-VM release footprint ([`bench/touch/README.md`](../bench/touch/README.md)):**
  - **AlienPic iOS:** **6.26 ms** ARM64 object emit, **109.8 ms** linked build against prebuilt UIKit engine, **409.6 KiB** stripped executable (excluding demo assets), **119.5 ms** cold-start TTFF (**1.49x** faster than SwiftUI `178.1 ms`), and **19.38 MiB** peak RAM (**-60.6%** vs SwiftUI `49.23 MiB`).
  - **Android 15 Release:** **87.6 KiB** native runtime `.so` (**167.3 KiB** with all 42 `AlienPic` AOT functions) and **203 ms** cold-start TTFF (**3.64x** faster than native SDK `738 ms`).
  - **Web/PWA (`wasm32`):** **64.80 KiB** gzipped cold UI shell (**11.41 KiB** gz9 `alienpic.aot.wasm`).
  - **Standalone SwiftUI / Compose codegen:** Android `PulseFeed` R8 ships at **754.2 KiB** APK (`772,299`
    vs `772,303 B`, `1.000x`), **1,255,764 B** `classes.dex` (`608,131 B` gz9, **-6,616 B / `0.995x`** vs
    idiomatic Material3 Compose `1,262,380 B`, and **`+2,848 B` / `1.002x`** vs a bare checked-in Foundation
    `BasicText` control omitting SDK 35 insets, LTR, and viewport guards; exact `0 B` APK tie, **`-49 B`
    (`#1`)** gz9, and **`+96 B` (`+0.008%`)** raw 2-file vs 1-file `ComposableSingletons` layout artifact vs
    the 1-file guard-matched `BasicText` control, or **`-20 B` smaller** raw DEX on matched 2-file layout)
    via unified Foundation `BasicText` + direct-native `MIR-Mob -> Compose` lowering; iOS linked `PulseFeed`
    builds in **108.7 ms** vs **747.7 ms** SwiftUI `-Osize` (stripped executable currently **3.19x** raw,
    `Active WIP (optimization in progress)`).
- **Formal verification:** **510** public machine-checked Lean 4 UI proofs (`0 sorry`, zero skipped proof steps inside Lean: **35** compiler-extracted from `.aln` + **475** hand-written core/host abstract models; `make verify-touch`).

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/touch/touch-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/touch/touch-1-light.svg"><img src="assets/bench/touch/touch-1-light.svg" alt="AlienTouch Live Device Hot Reload (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/touch/touch-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/touch/touch-2-light.svg"><img src="assets/bench/touch/touch-2-light.svg" alt="AlienTouch Live 10K Feed Latency (us p50)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/touch/touch-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/touch/touch-3-light.svg"><img src="assets/bench/touch/touch-3-light.svg" alt="Direct ARM64 AOT on Apple Silicon (us)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/touch/touch-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/touch/touch-4-light.svg"><img src="assets/bench/touch/touch-4-light.svg" alt="AlienTouch W1-W5 Engine Latency vs V8 JIT" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/touch/touch-clean-aot-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/touch/touch-clean-aot-light.svg"><img src="assets/bench/touch/touch-clean-aot-light.svg" alt="AlienTouch Clean AOT Compile Time and Binary Size" width="390"></picture>
</p>

![AlienPic vs Native iOS & Android: Combined 1:1 Real-Time Capture](https://github.com/alienlang/alien/releases/download/docs-assets/touch-iteration-combined.gif)

*50 FPS side-by-side live captures (`AlienPic` vs `SwiftPic` on iOS 26.2 and `NativePic` on Android 15); see [Live Capture Pipeline](#10-live-60-fps-alienpic-showcase--high-fps-capture-pipeline) below for full per-platform breakdowns and reproduction commands.*

---

## Dual-Platform Widget Gallery (Real iOS 26.2 & Android 15 Captures)

One pure `.aln` source file ([`examples/touch/widget_gallery.aln`](../examples/touch/widget_gallery.aln)) compiles to a single `7.7 KiB` `AMBC v1` module (or native AOT object) and projects onto authentic native widgets on **both platforms**: UIKit (`UISwitch`, `UITextField`, `UIButton`, floating iOS 26 glass tab bar) on iOS and Material 3 (`Switch`, `EditText`, tonal chips, elevated cards, bottom navigation pill) on Android.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/screenshots/touch-widgets-ios-dark.png">
    <source media="(prefers-color-scheme: light)" srcset="assets/screenshots/touch-widgets-ios-light.png">
    <img src="assets/screenshots/touch-widgets-ios-light.png" alt="AlienTouch Core Widget Gallery running natively on iPhone 17 Pro (iOS 26.2 UIKit)" width="300">
  </picture>
  &nbsp;&nbsp;
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/screenshots/touch-widgets-android-dark.png">
    <source media="(prefers-color-scheme: light)" srcset="assets/screenshots/touch-widgets-android-light.png">
    <img src="assets/screenshots/touch-widgets-android-light.png" alt="AlienTouch Core Widget Gallery running natively on Android 15 (Material 3)" width="300">
  </picture>
  <br>
  <em><strong>Same single-source <code>examples/touch/widget_gallery.aln</code>:</strong> real iPhone 17 Pro (iOS 26.2 UIKit, left) and Android 15 (Material 3, right), adapting automatically to your GitHub Light or Dark theme.</em>
</p>

<details>
<summary>View both Light and Dark captures side-by-side (iOS 26.2 &amp; Android 15)</summary>

<p align="center">
  <img src="assets/screenshots/touch-widgets-ios-light.png" alt="AlienTouch Widget Gallery on iOS 26.2 (Light Mode)" width="260">
  &nbsp;
  <img src="assets/screenshots/touch-widgets-android-light.png" alt="AlienTouch Widget Gallery on Android 15 (Light Mode)" width="260">
  <br>
  <em><strong>Light Mode:</strong> iOS 26.2 UIKit (left) and Android 15 Material 3 (right).</em>
</p>

<p align="center">
  <img src="assets/screenshots/touch-widgets-ios-dark.png" alt="AlienTouch Widget Gallery on iOS 26.2 (Dark Mode)" width="260">
  &nbsp;
  <img src="assets/screenshots/touch-widgets-android-dark.png" alt="AlienTouch Widget Gallery on Android 15 (Dark Mode)" width="260">
  <br>
  <em><strong>Dark Mode:</strong> iOS 26.2 UIKit (left) and Android 15 Material 3 (right).</em>
</p>

</details>

### Full-App Dual-Platform Showcase (`AlienPic`)

The same engine scales from small widget galleries to multi-screen media apps. Below is [`examples/alienpic/alienpic.aln`](../examples/alienpic/alienpic.aln) running identical bytecode across iOS 26.2 (`AMUIKitHost` + `AMSwiftUIBridge`) and Android 15 (`AndroidViewBackend` + Material 3) with real decoded photos, creator avatars, filter chips, `AlienDB Mobile` (`touch.bridge.db.v1`) hydration, and platform-native tab bars:

<p align="center">
  <img src="assets/screenshots/touch-alienpic-ios.png" alt="AlienPic running natively on iPhone 17 Pro (iOS 26.2 UIKit + SwiftUI)" width="300">
  &nbsp;&nbsp;
  <img src="assets/screenshots/touch-alienpic-android.png" alt="AlienPic running natively on Android 15 (Material 3)" width="300">
  <br>
  <em><strong>Single-source <code>AlienPic</code> feed:</strong> iPhone 17 Pro iOS 26.2 (left) and Android 15 Material 3 (right) rendering identical photo artwork, creator cards, and native bottom bars.</em>
</p>

---

## AlienTouch Developer API Reference

AlienTouch separates app development into two layers: the lean core engine under `lib/touch/` documented
below (zero overhead for minimal apps), and the opt-in batteries-included UI & app-services kit
([`lib/touch_kit/`](../lib/touch_kit/), see **[AlienTouch Kit (`touch_kit`)](touch-kit.md)** with live iOS
26.2 & Android 15 screenshots and
[`docs/designs/touch/alien-touch-kit-design.md`](designs/touch/alien-touch-kit-design.md)). For a
step-by-step first-app tutorial, see [`docs/touch-quickstart.md`](touch-quickstart.md).

### App Structure & Pure Event Loop

Every checked `AM_PROFILE_UI_V1` AlienTouch app defines a state `struct` plus three pure entry functions (`init`, `update`, `view`), and optionally `render-row` when using virtualized `v-lazy-list` feeds. Declare only the host capabilities your app needs with `(caps ...)` (`timer`, `haptic`, `native`):

```lisp
(caps haptic)

(struct State (count i64) (spring-on bool) (note str))

(def init () -> State
  (make-State 0 t ""))

(def update ((s State) (ev Event))
  (let ((hid (ev-handler-id ev)))
    (case hid
      (1 (cons (make-State (+ (State-count s) 1) (State-spring-on s) (State-note s))
               (vec (make-effect 3 "light"))))
      (2 (cons (make-State (State-count s) (not (State-spring-on s)) (State-note s)) nil))
      (3 (cons (make-State (State-count s) (State-spring-on s) (ev-text ev)) nil))
      (t (cons s nil)))))

(def view ((s State))
  (v-vstack 1 (make-style -1 -1 0 536870911 0 536870911 256 256 256 256 160 1 1 0 3 0 255)
    (vec
      (v-text 2 (default-style) (str-cat "Count: " (int->str (State-count s))))
      (v-button 3 (default-style) "Increment" 1)
      (v-toggle 4 (default-style) (State-spring-on s) 2))))
```

- **Event accessors inside `update`:**
  - `(ev-handler-id ev)` returns the `i64` handler ID bound via `v-button`, `v-toggle`, `make-bind`, or `on-*`.
  - `(ev-text ev)` returns UTF-8 text payloads (for `AM_EV_TEXT_CHANGE`, `AM_EV_TEXT_SUBMIT`, deep links, and native events).
  - `(ev-arg0 ev)` through `(ev-arg4 ev)` carry typed integer gesture/scroll/lifecycle payloads (pinch scale/anchor, pan velocity, scroll offset, swipe direction, phase `0..3`, and IME keyboard insets).
- **Ordered host effects:** Return `(cons next-state effects)` where `effects` is `nil` or a `(vec Effect)` created
  with `(make-effect kind payload)` (e.g. kind `3` haptic feedback `"light"` / `"medium"`, kind `6` native service
  dispatch such as `touch.bridge.db.v1`, `native.share`, `native.clipboard`, or `native.open_url`).
  - The payload of kind `6` is `<service>\n<body>`: a service id of 1 to 64 bytes from `a-z 0-9 . _ -`, a newline, and
    a body of at most 8,192 bytes of UTF-8 without NUL. The core refuses anything else, so a host splits at the first
    newline. An app can't escape text of the user for JSON, because it can't tell where a character starts. Send such
    text on the lines after the JSON, as [AlienPic](../examples/alienpic/alienpic.aln) does with `db-text`, and let the
    host read only the first line as JSON. A host also answers every effect except log (`2`) and haptic (`3`): the core
    keeps at most 256 open, and then refuses each event that would start another.
- **Headless runtime API ([`lib/touch/runtime_mods/app.aln`](../lib/touch/runtime_mods/app.aln)):**
  - `app-init` / `app-init-profile` initialize an `(AppRuntime s)` from an `(AppSpec s)`.
  - `app-step` ingests `AMEV v1` event bytes and produces a staged `(pair (AppRuntime s) PatchEnvelope)` carrying the `AMBP v1` patch buffer.
  - `app-commit` / `app-abort` finalize or roll back the dual-epoch transaction; `app-read-effects` / `app-ack-effects` drain committed host effects.

### Strings: Search and Deep Links

`(str-starts-with? text prefix)` tells whether `text` begins with `prefix`. It compares bytes, so case matters, and
for two strings it never fails: an empty prefix always matches, and a prefix longer than the text never does. Don't
cut the text to compare its beginning. `(str-slice-bytes title 0 n)` fails when `n` is past the end or inside a
character, such as an accented letter, and then the whole turn is lost.

`(str-slice-floor text start end)` is the cut for a position that you did not take from the text itself, such as the
first 80 bytes of a message for its preview. It moves both ends down to the start of the character they fall in, so
`(str-slice-floor body 0 80)` returns 77 to 80 bytes and never half a character. A `start` below 0, an `end` past the
end or an `end` before `start` is still an error, so check `(str-byte-len body)` first.

This app filters a list while the user types and opens a photo from a deep link:

```lisp
(struct State (query str) (photo str) (titles (vec str)))

(def init () -> State
  (make-State "" "none" (vec "Paris" "Parma" "Oslo")))

;; The titles from index i on that start with the typed text.
(def- matches ((titles (vec str)) (query str) (i i64) (found (vec str))) -> (vec str)
  (cond
    ((= i (vec-len titles)) found)
    ((str-starts-with? (vec-get titles i) query)
     (matches titles query (+ i 1) (vec-push found (vec-get titles i))))
    (t (matches titles query (+ i 1) found))))

;; The photo that a link such as "/photo/12" names. The prefix matched, so byte 7 begins a character.
(def- link-photo ((url str)) -> str
  (if (str-starts-with? url "/photo/") (str-slice-bytes url 7 (str-byte-len url)) "none"))

(def update ((s State) (ev Event)) -> (pair State (list Effect))
  (match ev
    ((EvTextChange _ _ _ _ _ _ _ text) (cons (make-State text (State-photo s) (State-titles s)) nil))
    ((EvDeepLink _ _ _ _ _ _ _ url) (cons (make-State (State-query s) (link-photo url) (State-titles s)) nil))
    (_ (cons s nil))))

(def- rows ((found (vec str)) (i i64) (out (vec VNode))) -> (vec VNode)
  (if (= i (vec-len found)) out
    (rows found (+ i 1) (vec-push out (v-text (+ i 10) (default-style) (vec-get found i))))))

(def view ((s State)) -> VNode
  (v-vstack 1 (default-style)
    (vec
      (v-text-field 2 (default-style) 1 (State-query s) 1)
      (v-text 3 (default-style) (str-cat "Photo: " (State-photo s)))
      (v-vstack 4 (default-style) (rows (matches (State-titles s) (State-query s) 0 (vec)) 0 (vec))))))
```

- **Types:** the compiler reports an argument that it knows is of the wrong type, such as `argument 2 (prefix) must be
  str, got i64`. A wrong value that only shows at run time ends the turn with `AM_ERR_INVALID`.
- **Your own names win:** an app that already defines a function, a constructor or a field accessor called
  `str-starts-with?` or `str-slice-floor` keeps it, and that operator is not available there.
- **Cost:** `str-starts-with?` takes 1 work unit, plus 1 for every full 16 bytes of the prefix unless it is longer than
  the text. Where the two differ does not matter. `str-slice-floor` costs the same as `str-slice-bytes`: 1, plus 1 for
  every full 16 bytes of the result.
- **Older hosts:** bytecode that uses either needs a host built from this version or later. An older one refuses the
  whole app when it loads, with `AM_ERR_VERIFY` (`-22`), and keeps running the app it has.

### Core View & Widget Primitives (`lib/touch/runtime_mods/ui.aln`, `AM_VIEW_*`)

Every widget takes a stable integer `key` (preserving native view identity and animations across frames) and a fixed-point `Style`. Lengths use **Q4 points (`16 = 1 pt`)**, and colors use packed signed 32-bit `RGBA` integers (`(dsl/rgba r g b a)`):

- **Layout Containers:**
  - `v-box` (`AM_VIEW_BOX = 0`): Generic positioned/styled container box (backgrounds, rounded cards, borders, progress tracks, clipping).
  - `v-vstack` (`AM_VIEW_VSTACK = 1`): Vertical flexbox column container (`gap`, `align-items`, `justify-content`, `padding`).
  - `v-hstack` (`AM_VIEW_HSTACK = 2`): Horizontal flexbox row container (nav bars, chip rows, button bars, switch rows, tab bars).
  - `v-zstack` (`AM_VIEW_ZSTACK = 3`): Layered overlay stack (photo lightboxes with floating badges, FABs, custom overlays).
  - `v-spacer` (`AM_VIEW_SPACER = 11`): Flexible empty space (`flex-grow = 1`) pushing sibling controls apart cleanly.
  - `v-scroll-view` (`AM_VIEW_SCROLL_VIEW = 8`): Native inertia scroll container (`UIScrollView` on iOS, `ScrollView` on Android) supporting `on-scroll` and `on-refresh` pull-to-refresh.
  - `v-lazy-list` (`AM_VIEW_LAZY_LIST = 9`): Window-virtualized feed (`10,000+` logical rows in `O(visible)` memory) calling `(render-row s list-id idx)` only for the active viewport plus overscan.
- **Interactive Controls & Content:**
  - `v-text` (`AM_VIEW_TEXT = 4`): Native OS typography (`UILabel` / `TextView` via `StaticLayout`) with full font size, weight, color, `max-lines`, and alignment.
  - `v-button` (`AM_VIEW_BUTTON = 5`): Native pressable button (`UIButton` / Material `Button`) with tap binding, spring press feedback, and optional `chrome:*` role.
  - `v-text-field` (`AM_VIEW_TEXT_FIELD = 6`): Native IME text input (`UITextField` / `EditText`) with `PROP_TEXT_REV` echo suppression, placeholder, input type (`p-input-type`), return key action (`p-return-key`), focus control (`p-focused`), and `on-text-change` binding.
  - `v-toggle` (`AM_VIEW_TOGGLE = 10`): Native boolean switch (`UISwitch` on iOS, Material 3 `Switch` on Android) controlled by `AM_PROP_CHECKED` (`10`) and `AM_EV_TOGGLE` (`5`).
  - `v-image` (`AM_VIEW_IMAGE = 7`): Native cached image view (`UIImageView` / `ImageView`) supporting bundled assets (`AM_PROP_ASSET_ID = 102`), remote/file URIs (`p-image-uri`), aspect/fit modes (`p-image-fit`, `p-image-aspect`), clipping, and live pinch/pan transforms.
  - `v-native` (`AM_VIEW_NATIVE = 12`): Embedded platform-native view escape hatch (such as SwiftUI views via `AMSwiftUIBridge.register` on iOS or custom Android/Compose views via `registerNativeViewFactory`) configured with `kind` (`108`), JSON `config` (`109`), and bidirectional `on-native` callbacks (`18`).
    On Android, `AlienViewBackend.setNativeEventListener` defaults to a no-op, so a custom wrapper around
    `AndroidViewBackend` must forward that call to receive native view events.
    On iOS, VoiceOver speaks the node's accessibility label only if the hosted root `UIView` is itself an
    accessibility element (`isAccessibilityElement = YES`).
    For a custom `UIView` subclass that overrides both `accessibilityLabel` and `setAccessibilityLabel:` without
    storing in `super`, an explicit value equal to its computed default cannot be told apart from that default, and
    a decorated getter's reading is what gets restored (public UIKit limitation).
- **Low-level `v-node` constructor:** For checked-frontend `.aln` files (`AM_PROFILE_UI_V1`), `(v-node kind key props binds children style extra)` builds any of the 13 `AM_VIEW_*` kinds directly with packed `(make-prop id val)` and `(make-bind ev-kind handler-id)` vectors (see [`examples/touch/widget_gallery.aln`](../examples/touch/widget_gallery.aln) for a complete, runnable template).
  The [wire protocol reference](internals/touch-internals.md#31-ambp-v1-alientouch-binary-patch-format-core---host), section 3.1,
  lists the numeric property IDs.
- **Positional `make-style`:** Checked-frontend files pass 17 arguments in this order: `w`, `h`, `min-w`, `max-w`,
  `min-h`, `max-h`, `pad-top`, `pad-right`, `pad-bottom`, `pad-left`, `gap`, `flex-grow`, `flex-shrink`,
  `flex-basis`, `align-items`, `justify-content`, `align-self`. Lengths are Q4 (`16` = 1 pt). `-1` means auto for
  `w`, `h` and `flex-basis`, and `255` means auto for `align-self`.

### Native Platform Chrome Delegation (`chrome:*` Roles)

Setting `AM_PROP_A11Y_ROLE` (`104`, or `dsl/p-a11y-role`) to a `chrome:*` token delegates authentic platform surface styling to the host ([`host_chrome.als`](../ext/touch/ios/host/host_chrome.als) on iOS, [`AndroidViewChromeStyle.java`](../ext/touch/android/sdk/java/com/alien/touch/sdk/AndroidViewChromeStyle.java) on Android) without branching your `.aln` code per OS:

- **Screen & Navigation Chrome:**
  - `chrome:root`: Root page surface and system-bar background coordination.
  - `chrome:nav`: Native top navigation bar (subtle hairline separator, translucent iOS chrome, Material 3 top bar styling).
  - `chrome:tabbar` and `chrome:tab_active`: Native bottom tab bar (floating rounded glass pill on iOS 26, Material 3 tonal indicator pill on Android 15).
- **Cards, Chips & Action Controls:**
  - `chrome:card`: Elevated rounded surface card with platform-appropriate shadow/outline.
  - `chrome:chip` and `chrome:chip_active`: Native filter/selection chips (capsule pills on iOS, outlined/tonal Material 3 chips on Android).
  - `chrome:action_btn`: Secondary tinted action button matching platform control chrome (omit `chrome:action_btn` on high-emphasis filled primary CTA buttons so your accent fill and white label render at full contrast).
  - `chrome:fab`: Floating action button with native elevation and touch feedback.
  - `chrome:glass_pill` and `chrome:heart_burst`: Translucent floating overlay pill (`UIVisualEffectView` blur on iOS) and spring reaction burst accent.

### Styling, Q4 Layout & Layout Engine v2 (`lib/touch/runtime_mods/{dsl,layout,primitives}.aln`, `lib/touch/layout_v2.aln`)

- **Fluent Style & Prop Builders ([`lib/touch/runtime_mods/dsl.aln`](../lib/touch/runtime_mods/dsl.aln)):**
  - Unit & color helpers: `pt` (converts integer points to Q4), `rgba` (packs 8-bit `r g b a` into signed `i64`).
  - Style combinators: `st-default`, `st-size`, `st-min`, `st-max`, `st-flex`, `st-pad`, `st-pad-xy`, `st-gap`, `st-align`, `st-justify`, `st-align-self`.
  - Visual & layout props: `p-bg`, `p-fg`, `p-font`, `p-radius`, `p-border`, `p-opacity`, `p-z`, `p-clip`, `p-max-lines`, `p-text-align`.
  - Control, form & media props: `p-checked`, `p-enabled`, `p-text`, `p-placeholder`, `p-input-type`, `p-return-key`, `p-focused`, `p-asset`, `p-image-fit`, `p-image-aspect`, `p-image-uri`, `p-image-placeholder`, `p-refreshing`.
  - Accessibility & testing props: `p-a11y-label`, `p-a11y-role`, `p-a11y-traits`, `p-test-id`.
  - Transform, transition & sheet props: `p-scale`, `p-translate`, `p-rotate`, `p-anim`, `p-nav-transition`, `p-sheet-detent`, `p-native-kind`, `p-native-config`.
- **Layout Engine v2 & Virtualized Primitives (`lib/touch/layout_v2.aln`, `lib/touch/runtime_mods/primitives.aln`):**
  - `VarList` (`varlist-build`, `varlist-set-height`, `varlist-prefix`, `varlist-find-offset`, `varlist-window`, `varlist-anchor-scroll`): `O(log N)` Fenwick-tree variable-height lists with scroll-anchor preservation during dynamic row updates.
  - Multi-column collections: `grid` / `grid-item` / `grid-window`, `masonry` / `masonry-item` / `masonry-window` / `masonry-column-window`, and `sticky-header` for pinned section headers.
  - Wrapping & RTL: `FlexWrapCfg` (`AM-WRAP-NOWRAP`, `AM-WRAP-WRAP`, `AM-WRAP-WRAP-REVERSE`), `AM-ALIGN-CONTENT-*`, `AM-JUSTIFY-*`, and `AM-DIR-LTR` / `AM-DIR-RTL` logical-to-physical inset resolution.
  - Rich text measurement: `TextSpan`, `text-clusters`, `measure-text`, and `text-cache` for deterministic multi-span line breaking and truncation.

### Gestures, Events & 120 Hz Animation Physics (`lib/touch/runtime_mods/{dsl,anim,primitives}.aln`)

- **Event & Gesture Bindings (`lib/touch/runtime_mods/dsl.aln`):**
  - `on-tap`, `on-double-tap`, `on-long-press`, `on-text-change`, `on-toggle`, `on-scroll`, `on-swipe`, `on-refresh`, `on-pinch`, `on-pan`, `on-native`.
  - Pure gesture state machines ([`lib/touch/runtime_mods/primitives.aln`](../lib/touch/runtime_mods/primitives.aln)): `pull-step` (pull-to-refresh), `sheet-anchor` / `sheet-step` (multi-detent bottom sheets with keyboard avoidance), and `swipe-step` (swipeable list row actions).
- **120 Hz Analytical Physics ([`lib/touch/runtime_mods/anim.aln`](../lib/touch/runtime_mods/anim.aln)):**
  - Spring presets: `spring-snappy`, `spring-bouncy`, `spring-gentle`, `spring-stiff`, or `(spring-preset name)`.
  - Continuous retargeting without momentum discontinuity: `spring-start`, `spring-retarget`, `spring-step` (analytical sub-microsecond stepping over `dt-us`).
  - Scroll inertia, detents & hero transitions: `decay-default`, `decay-start`, `decay-step`, `rubber-band`, `project-resting`, `pick-detent`, `snap-detent`, `hero-eval` (shared-element rect interpolation), and `keyframe-table-new` / `interp-piecewise` for scroll-linked animations.

### Native Bridges, MVC Routing & Offline Sync (`lib/touch/runtime_mods/{bridges,mvc}.aln`, `lib/touch/host_mods/offline_sync.aln`)

- **Opt-In 120 Hz Subsystem Bridges ([`lib/touch/runtime_mods/bridges.aln`](../lib/touch/runtime_mods/bridges.aln)):**
  - `bridge-ml-spec` (`touch.bridge.ml.v1`), `bridge-audio-spec` (`touch.bridge.audio.v1`), `bridge-media-spec` (`touch.bridge.media.v1`), and `bridge-db-spec` (`touch.bridge.db.v1`) validate bridge configs and check `bridge-fits-120hz?` before registering off-UI-thread workers.
- **Typed Changesets & Trie Routing ([`lib/touch/runtime_mods/mvc.aln`](../lib/touch/runtime_mods/mvc.aln)):**
  - Form validation: `cs-new`, `cs-for-create`, `cs-for-update`, `validate-required`, `validate-length`, `validate-utf8-length`, `validate-range-i64`, `validate-inclusion`, `validate-format`, `validate-custom`, `cs-valid-p`, `cs-errors-for`.
  - Deep-link & screen routing: `compile-touch-routes`, `match-touch-route-table`, `route-param-str`, `route-param-i64`, `build-route-path`.
- **Offline-First Sync ([`lib/touch/host_mods/offline_sync.aln`](../lib/touch/host_mods/offline_sync.aln)):**
  - Backed by `AlienDB Mobile`: `offline-init-tables`, `offline-enqueue-op`, `offline-pending-ops`, `offline-mark-acked`, `offline-advance-cursor`, `offline-export-json`, and `offline-hydrate-json`.
  - If the users of the app sign in, queue with `offline-enqueue-op-for` and send only what `offline-sendable-ops` returns, also when only one person uses the device: a restored server can give the same user id to another account.
    `offline-pending-ops` returns only changes that were queued without an account. After a reload use `offline-save-place`, at a sign-out `offline-clear-owner`, and for changes of an unknown account `offline-held-ops`, `offline-claim-op` and
    `offline-discard-op`. Owners are values of [`touch.account`](../lib/touch/host_mods/account.aln) ([rules](mvc.md#92-authenticated-multi-platform-live-sync-mvcsync--mvcsync_broker)).

### Build, Live Reload & Zero-Runtime Native Codegen Commands

Run from the repository root. Stop the dev process with Ctrl-C before
running the emitter commands. See the
[`examples/touch/` README](../examples/touch/README.md) for host requirements.

```sh
# 1. Start the authenticated hot-reload loop with the headless counter app
build/alien-run -O2 examples/touch/touch_cli.aln dev examples/touch/counter.aln

# 2. Emit checked AMBC v1 bytecode (dev / shared cross-platform bundle)
build/alien-run --lib-dir lib examples/touch/emit_bytecode.aln \
  examples/touch/widget_gallery.aln /tmp/widget_gallery.ambc

# 3. Emit zero-Clang Direct Native ARM64 AOT objects (iOS Mach-O / Android ELF64)
build/alien-run --lib-dir lib examples/touch/emit_arm64.aln \
  examples/touch/widget_gallery.aln /tmp/widget_gallery_ios.o widget_gallery ios
build/alien-run --lib-dir lib examples/touch/emit_arm64.aln \
  examples/touch/widget_gallery.aln /tmp/widget_gallery_android.o widget_gallery android

# 4. Emit standalone zero-Alien-runtime Swift 6 + SwiftUI or Kotlin + Jetpack Compose
build/alien-run --lib-dir lib examples/touch/emit_swift.aln \
  examples/touch/widget_gallery.aln --out /tmp/WidgetGallery.swift --app-name WidgetGallery --profile ui-v1
build/alien-run --lib-dir lib examples/touch/emit_kotlin.aln \
  examples/touch/widget_gallery.aln --out /tmp/widget_gallery_kt --app-name WidgetGallery --profile ui-v1

# 5. Emit freestanding Wasm32 module for Web/PWA deployment
build/alien-run --lib-dir lib examples/touch/emit_wasm.aln \
  examples/touch/widget_gallery.aln /tmp/widget_gallery.wasm
```

Android apps that shrink their release build need no R8 rules of their own with the module from `touch_cli.aln pack`; an app that compiles the SDK sources itself must list [`consumer-rules.pro`](../ext/touch/android/consumer-rules.pro) in `proguardFiles`, or R8 changes the parameters of native methods and the app stops at start. With `shrinkResources`, keep your own pictures that only bytecode or a server names in a `res/raw/keep.xml` with `tools:keep="@drawable/photo_*"`; our `ic_*` icons are kept by [`alien_touch_keep.xml`](../ext/touch/android/sdk/res/raw/alien_touch_keep.xml), which the packed module has too.

- **Related Guides:** [AlienTouch Quickstart](touch-quickstart.md) | [Mobile FAQ](touch-faq.md) | [SwiftUI & Compose Native Codegen](designs/touch/touch-native-codegen.md) | [Direct ARM64 AOT](designs/touch/touch-wave3.md) | [AlienTouch Kit (`touch_kit`)](touch-kit.md) | [Kit Design Spec](designs/touch/alien-touch-kit-design.md)

---

## Using AlienMVC with AlienTouch (`mvc` + `touch`)

AlienTouch pairs directly with **[Universal AlienMVC](mvc.md)** so iOS, Android, and Web PWA clients share the same domain models, `Changeset` validators, canonical deep-link routes, and live `mvc-delta-v1` sync protocol as AlienWeb servers, Native Desktop apps, and AlienOS domains:

1. **AOT (`--out-obj`) and `wasm32-web` builds**:
   - Import `mvc.{core,changeset,schema,universal,sync}` (and shared [`db.store`](../lib/db/store.aln) modules) directly alongside [`touch.ui`](../lib/touch/runtime_mods/ui.aln) / [`touch.layout`](../lib/touch/runtime_mods/layout.aln).
   - Use `mvc.universal/defui-view` to author flat `:keyword` UI trees targeting `AM_PROFILE_UI_V1 = 2`, `mvc-caps->touch-mask` for explicit capability translation (keeping `CAP-DB-READ` strictly separate from `AM-CAP-STORAGE`), and `mvc.sync/SyncCursor` for gap-free delta sync.
2. **Standalone `.ambc` Pure Profile builds**: because [`lib/touch/fe.aln`](../lib/touch/fe.aln) disallows modules, imports, generics, maps, and user macros, generate a self-contained monomorphic projection with:
   ```sh
   ./build/alien-mvc gen touch-schema Photo title:str caption:str likes:i64 --table-id 10 > photo_touch.aln
   ```
3. **Native Desktop reuse**: [`lib/touch/host_mods/desktop_host.aln`](../lib/touch/host_mods/desktop_host.aln) drives the exact same `AM_PROFILE_UI_V1` app contract on desktop in pure Alien with the full 4-phase commit/recovery protocol and deterministic RGBA/PPM rasterizer.

See the **[AlienMVC User Guide (§9)](mvc.md#9-universal-alienmvc-alientouch-web-pwa-native-desktop--alienos)**, **[Alien App Builder Guide](app-builder.md)**, and the runnable **[Universal AlienPic Touch App](../examples/alienpic/mvc/touch_app.aln)**.

---

## 10. Live 60 FPS `AlienPic` Showcase & High-FPS Capture Pipeline

The [`examples/alienpic/alienpic.aln`](../examples/alienpic/alienpic.aln) editorial 10,000-photo journal runs end-to-end on real Apple Silicon **iPhone 17 Pro** (`iOS 26.2`, SF Symbols + `UIVisualEffectView` glass) and **Android 15** (`SDK 35`, Material 3 bars + VectorDrawables), demonstrating three stages:

1. Virtualized 10K scroll across 240 bespoke alien photos (`40` per world across 6 alien locations) and 12 dedicated creator portraits in [`examples/alienpic/assets/`](../examples/alienpic/assets/).
2. GPU pinch-to-zoom (`1.0x -> 2.4x`), pan, and double-tap heart burst animation.
3. A 1-line live Native Light -> Native Dark hot reload mid-zoom preserving scroll, zoom, and like state.

![AlienPic vs Native SwiftUI (iOS 26.2): 50 FPS Live Capture](https://github.com/alienlang/alien/releases/download/docs-assets/touch-iteration-ios.gif)

*Matched 50 FPS live capture (`AlienPic` vs `SwiftPic` on Apple Silicon M1 iOS 26.2: `9.1 ms` vs `3.02 s` SwiftUI); newer M4 Pro runs below measure `5.58 ms` reload (`0.21 ms` scroll, `0.024 ms` touch).*

![AlienPic vs Native Android 15: 50 FPS Live Capture](https://github.com/alienlang/alien/releases/download/docs-assets/touch-iteration-android.gif)

**Headline live-capture results (60 FPS continuous capture):**

- **iOS 26 (`iPhone 17 Pro` Apple Silicon M4 Pro Simulator, SF Symbols):**
  - **Touch->frame:** **0.024 ms** (`24.3 us`) p50 (`0.24 ms` / `242.8 us` max, 194 frames).
  - **10K scroll:** **0.21 ms** (`208.6 us`) p50 / **2.72 ms** (`2,723.2 us`) max (128 frames, **0.00%** 120 Hz jank).
  - **1-line live reload:** **5.58 ms** (`0.06 ms` inc compile + `0.02 ms` TCP push of `176 B` `AMDP v1` + `5.50 ms` synchronous `hotReloadDeltaAmdp` including full UIKit theme trait cascade) vs **1.48 s** (`1,481.6 ms`: `765.2 ms` warm `swiftc` + `296.9 ms` install + `419.4 ms` launch, **266x** faster, zero polling), preserving state (`2.4x` pinch zoom + likes).
- **Android 15 (`SDK 35` Emulator, Material 3):**
  - **Touch->frame:** **0.28 ms** (`277.0 us`) p50.
  - **10K scroll:** **0.45 ms** (`452.5 us`) p50.
  - **1-line live reload:** **1.28 ms** (`0.03 ms` inc compile + `0.32 ms` TCP push of `104 B` `AMDP v1` + `0.93 ms` `applyDeltaAmdp` + `hotReloadLive`) vs **5.91 s** SDK (**4,613x** faster), preserving state (`#13`, `2.4x`, `1285`).

<details>
<summary>Full 60 FPS AlienPic live capture breakdown (iOS 26 & Android 15)</summary>

- **iOS 26 (`iPhone 17 Pro` Apple Silicon M4 Pro Simulator, SF Symbols):**
  - **Touch->Frame (Pinch/Pan/Heart):** **0.024 ms** (`24.3 us`) p50 (`0.24 ms` max, 194 frames)
  - **Fast 10K Scroll:** **0.21 ms** (`208.6 us`) p50 / **2.72 ms** max (128 frames, **0.00%** 120 Hz jank)
  - **1-Line Live Reload vs. Native:** **5.58 ms** (`176 B` `AMDP` TCP push) vs. **1.48 s** warm SwiftUI rebuild + install + launch (**266x**)
  - **State After Edit:** **Preserved** (`2.4x` zoom + likes)
- **Android 15 (`SDK 35` Emulator, Material 3):**
  - **Touch->Frame (Pinch/Pan/Heart):** **0.28 ms** p50 (171 frames)
  - **Fast 10K Scroll:** **0.45 ms** p50 (106 frames)
  - **1-Line Live Reload vs. Native:** **1.28 ms** (`104 B` `AMDP` TCP push) vs. **5.91 s** SDK (**4,613x**)
  - **State After Edit:** **Preserved** (`#13`, `2.4x`, `1285`)

</details>

Reproduce and verify the committed 50 FPS GIFs, 60 FPS Full-HD compositor ([`bench/touch/render_iteration_video.aln`](../bench/touch/render_iteration_video.aln)), and JSON timings ([`iteration_timings_ios.json`](../bench/touch/iteration_timings_ios.json), [`iteration_timings_android.json`](../bench/touch/iteration_timings_android.json)):

```sh
build/alien-run bench/touch/render_iteration_gif.aln --check
build/alien-run bench/touch/render_iteration_gif.aln \
  --mp4-ios /path/to/alienpic_ios_60fps.mp4 \
  --mp4-android /path/to/alienpic_android_60fps.mp4
build/alien-run bench/touch/render_iteration_gif.aln --combine
```

---

---

## Roadmap & Technical Specifications

### Remaining Roadmap

- Physical iPhone / Pixel 120 Hz head-to-head device measurements against matched release SwiftUI, Jetpack Compose, Flutter, and React Native Fabric/Hermes builds.
- Core [`src/be/a64/xa_be_a64.aln`](../src/be/a64/xa_be_a64.aln) `libSystem`/`bionic` runtime backend integration for full standalone shared-library emission and full DWARF/dSYM unwinding integration.

---

### Deep-Dive Technical Appendix ([`docs/internals/touch-internals.md`](internals/touch-internals.md))

All low-level engine internals, wire framing, memory ownership invariants, host adapter C/ObjC/JNI contracts, and exhaustive proof lists live in **[`docs/internals/touch-internals.md`](internals/touch-internals.md)**:

- **[Architecture, Execution Modes & Certification Tiers](internals/touch-internals.md#1-executive-summary-architecture--honest-certification-boundaries):** Frozen thin native hosts, 3-way differential parity (`native_alien == am_vm == aot_c11`), and host vs device certification boundaries.
- **[Checked Mobile Profile & Numeric Contract (`fe.aln`)](internals/touch-internals.md#2-touch-pure-profile-checked-frontend--numeric-contract-fealn):** Exact `MIR-Mob` subset, fixed-point `i59` arithmetic, and `AmVal` representation.
- **[Frozen Binary Wire Protocols (`AMBP v1`, `AMEV v1`, `AMBC v1`)](internals/touch-internals.md#3-frozen-contracts--binary-protocols):** Patch opcodes, 44-byte event records, effect packets, and the 48-byte aligned register VM specification ([`am_vm_leaf_s.als`](../ext/touch/core/am_vm_leaf_s.als)).
- **[Layout, Keyed Reconciler & Dual-Epoch Ownership FSM](internals/touch-internals.md#4-layout-reconciler-commit-state-machine--memory-ownership):** Integer Flexbox algorithm, LIS keyed diffing, window-relative `LazyList`, and transitive two-space GC compaction.
- **[Native Host Adapters & Authenticated Hot-Reload Security](internals/touch-internals.md#5-frozen-native-host-adapters--hot-reload-security-exttouch):** iOS `AMUIKitHost` / Android `AndroidViewBackend` contracts, mutual-HMAC `AMDV v2` reload protocol, and `-DALIEN_TOUCH_RELEASE` exclusion.
- **[Formal Verification, Benchmark Methodology & Production Engine Details](internals/touch-internals.md#6-formal-verification-libtouchruntime_modsverify_touchaln):** Lean 4 proof inventory (`510` public theorems), [`bench/touch/`](../bench/touch/) arm definitions, incremental compiler ([`inc_compile.aln`](../lib/touch/inc_compile.aln)), `AmDevTape` replay, DevTools inspector, and `AlienPic Studio`.
