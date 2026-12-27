# Alien-UI: Unified Cross-Platform Architecture (iOS, Android, Web/Wasm) & AlienPic Reference App

**Status:** Approved v2.14 (Contract v1.0, unanimous 3-way adversarial review: `0C/0H/0M`).
**Owner:** Unified UI Architecture (`examples/alienpic/`, cross-platform integration).
**Companion Specs:** [`docs/touch.md`](../../touch.md), `docs/designs/touch/touch-wave3.md`, [`docs/designs/web/alien-web-design.md`](../web/alien-web-design.md), [`docs/multi-target.md`](../../multi-target.md).

---

## 1. Executive Summary & Three-Engine Lane Split

Combines **AlienTouch** (`ext/touch/` freestanding C11 UI engine over `AMBC`/`AMBP`/`AMEV`/`AMEF`/`AMMQ`/`AMMR`/`AMST v1`) with **AlienWeb** (`lib/web/` pure-Alien HTTP/SSR/`ALNR v1`/live views):

- **Reproducible baselines (`7b9b893c`, LLVM 21 `clang-21 --target=wasm32 -Os`, `gzip -6`) vs v1 release budgets:**
  - Release `alien_touch_vm.wasm` (`-DALIEN_TOUCH_RELEASE`): `84,579 B` raw / `34,727 B` gzip baseline -> budget `<= 115 KiB` raw / **`<= 48 KiB` gzip** (`0` imports).
  - Dev `alien_touch_vm_dev.wasm`: `94,324 B` / `38,711 B` -> `<= 135 KiB` / **`<= 56 KiB` gzip**; 6 JS host ES modules **`<= 24 KiB` gzip**; `alienpic.ambc` `<= 12 KiB` / **`<= 5 KiB` gzip**; shell glue **`<= 5 KiB` gzip**; total cold web shell **`<= 85 KiB` gzip**.
  - Dev hot-reload loopback (30 runs): compile `<= 25 ms`, WS `<= 2 ms`, Wasm `hot_reload <= 3 ms`, watcher-to-commit p95 `<= 35 ms`, watcher-to-paint p95 `<= 55 ms`.
- **Three non-overlapping lanes:** (1) Document/Server Web -> AlienWeb; (2) Cross-Platform Apps & Interactive Islands -> Alien-UI (UIKit / Android Views / Web Wasm+DOM); (3) Heavy Browser Compute & Typed RPC -> Alien `--target wasm32-web`.
- **Hard invariants:** Zero `src/` or core `lib/` edits; zero breaking changes to `LEGACY_V1`/`WAVE3_V1`; 100% `--caps none --strict-types` core; 4-engine parity (`app.aln == am_vm == aot_c11 == aot_arm64`); Wave R0 size caps; zero hot-reload exports in `-DALIEN_TOUCH_RELEASE`. (Deferred to v2: production AOT-to-Wasm and `native.media_pick`.)

---

## 2. Profile & Protocol Extensions (`AM_PROFILE_UI_V1`)

Strictly additive over `LEGACY_V1 (0)` and `WAVE3_V1 (1)`, gated by **`AM_PROFILE_UI_V1 = 2`** (single source of truth `lib/touch/proto_ids.aln` + `gen_proto_ids.aln --check` generating `am_protocol.h`, `AmProtocol.java`, `am_web_protocol.mjs`):

- **Admission matrix (`AM_PROFILE_UI_V1 = 2`):** Views `0..12` (adds leaf-only `AM_VIEW_NATIVE = 12`, disallowed inside `LazyList`, requires `AM_PROP_NATIVE_KIND` ), scalar props `1..29`, string props `100..109`, ingress events `{1..9, 11..18}` (permanent hole `10` never admitted!), bindable `{2..6, 11, 12, 15..18}` (`18` on `AM_VIEW_NATIVE` only), effects `{1..6}`, caps `0x01..0x20` (`AM_CAP_NATIVE = 0x20U`). Fail-closed at all 6
  boundaries (init, verify/AOT, layout, event ingress, effect creation, host patch decode).
- **New scalar props (`23..29`) & string props (`108..109`):**
  - Transforms around layout center `(w/2, h/2)` (`M = T * R * S`, positive = clockwise y-down; 3-host golden vector `(100,40)` on `200x100` -> `(140.000, 12.679)` ): `SCALE_Q8 (23, [16,4096])`, `TRANSLATE_X_Q4 (24)`, `TRANSLATE_Y_Q4 (25)`, `ROTATE_Q4 (26, [-5760,5760])`, `ANIM_DURATION_MS (27, [0,10000])`, `ANIM_CURVE (28, 0..3)`, `SHEET_DETENT (29, 0..2)`. iOS sets `bounds` /`center` (never `frame` ), Android recomputes pivot
    on frame change, Web isolates `left/top/width/height` from `transform`.
  - `NATIVE_KIND (108, [a-z0-9._-]{1,64})` & `NATIVE_CONFIG (109, UTF-8 <= 8,192 B, no NUL)` on `AM_VIEW_NATIVE` only.
  - Exact fixed-point `(pinch-translate-delta ...)` in `lib/touch/runtime_mods/dsl.aln` using frozen 91-entry Q16 quarter-wave cosine table.
- **New `AMEV` events (`15..18`, 44 B wire -> 8-field `AM_EVENT_TYPE_ID = 0x7D00` ):** `AM_EV_PINCH (15)` (`scale_q8`, two's-complement `focal_x/y_q4`, `phase 0..3` ), `AM_EV_PAN (16)` (parent-space `dx/dy_q4`, packed `i16` `vx/vy` ), `AM_EV_DOUBLE_TAP (17)` (local `x/y_q4` ), `AM_EV_NATIVE_EVENT (18)` (`int32_t event_code`, `arg1_u`, `arg2`, UTF-8 `0..4096 B` -> `""` when empty). Enforces `committed_view_epoch` drops, separated
  `(mount_gen, bind_gen)`, immutable copy-on-write `liveActiveGestures` ledger with atomic post-`FULL_RESET` cancel batching, `phase=1` coalescing, TAP-vs-DOUBLE_TAP arbitration, and pattern-only `EvPinch` /`EvPan`/`EvDoubleTap`/`EvNativeEvent`.
- **Effects (`AM_EFF_NATIVE = 6`, `AM_CAP_NATIVE = 0x20U` ):** `<service_id>\n<body>` (`<= 8,192 B`, no NUL); post-commit Phase 2 intake with up to 3 ACK attempts + probe verification (preserved across snapshot recovery); portable flat-JSON & `https_url` validation for `native.share`, `native.clipboard`, `native.open_url`; Web trusted-provenance (`domEvent.isTrusted`) single-use `activationPermit` with strict FIFO flush before direct
  turn.
- **Compositor animations & sheets:** Animates `SCALE/TRANSLATE/ROTATE/OPACITY/BG_RGBA` (`linear`, `ease_in_out`, `spring_snappy`, `spring_bouncy`; reduced-motion clamping). `AM_PRES_SHEET` lays out once at `sheet_large_h_q4 = max(0, vp.h - safe_top - 864)` with scroll reachability on shorter detents, iOS `presentationControllerDidAttemptToDismiss:`, and destination-correlated bfcache-safe Web modal history
  (`amBase`/`amModal`/`hostId`/`markerSeq`/`cleanupPending`).

---

## 3. Memory Tiers & Empirically Verified `AM_SLAB_WIDGET`

- **New `< 1 MiB` preset `AM_SLAB_WIDGET`:** `frame_arena=32 KiB`, `state_nursery=16 KiB`, `old_gen=32 KiB`, `layout_scratch=32 KiB`, `patch_buf=32 KiB`, protected by two pre-commit guards: (1) unconditional aggregate `NATIVE_CONFIG` cap (`8,192 B` on `WIDGET`, `65,536 B` on `COMPACT`/`FEED`), and (2) writer-derived `FULL_RESET` bound falling back to exact `count_only` serialization (`AM_ERR_OOM` before commit).
- **Verified slab & Wasm32 fresh-instance sizes (`256 KiB` stack):** `AM_SLAB_WIDGET` `886.8 KiB` LP64 / `22` Wasm pages (`1.38 MiB`) Rel; `AM_SLAB_COMPACT` `2.94 MiB` / `57` pages; `AM_SLAB_FEED` `6.14 MiB` / `110` pages (AlienPic 10K); `AM_SLAB_MAX` `110.4 MiB` (native only).

---

## 4. WebAssembly Engine & Browser DOM Host (`ext/touch/web/`)

- **4.1 Wasm32 C ABI (`am_wasm_exports.c`, turn and buffer policy in `am_wasm_exports_s.als`, linear-memory growth in `am_wasm_memory_s.als`):** Freestanding `-DAM_NO_HOST_ALLOC`, `0` imports, `--stack-first -z stack-size=262144` (CI whole-program call-graph stack gate `<= 192 KiB` ). Strict 3-order wrapper preflight (turn state -> `unacked_effects` -> args) leaves `AmWasmOut` byte-identical on reject; total turn table over `UNINIT` /`IDLE_NO_CODE`/`IDLE_READY`/`MEASURE`/`PATCH`; any escaping JS exception poisons instance -> terminal
  `FAULTED`.
- **4.2 Atomic 4-phase host transaction & 2-attempt recovery (iOS/Android/Web):** Phase 1 read-only decode + shadow validation -> Phase 2 `commit(tok)` + effect intake -> Phase 3 DOM/native publish -> Phase 4 effect dispatch. Exact 2-attempt recovery via `am_app_emit_recovery_reset()` preserving `committed_code_epoch` & `pending_async[]`; failure enters terminal `FAULTED`.
- **4.3 6-module zero-dep browser host (`<= 24 KiB` gzip):** `am_web_{protocol,measure,native,reconciler,gestures,host}.mjs` (+ dev-only `am_web_dev_client.mjs` ). Pinned font stack + `Intl.Segmenter` grapheme line-wrapping plan with `frame_w` reflow fallback; virtualized `LazyList` with single clipped `<= 4,194,304 px` sentinel track, reachable-range scaled scroll mapping, and post-write echo suppression; explicit `touch-action` table
  (`pan-y` when `PINCH` without `PAN`; `none` when `PAN` bound).

---

## 5. Native Escape Hatches (`AM_VIEW_NATIVE` + `AM_EFF_NATIVE`) & Security Boundary

Trusted host-compiled factories only (default-deny per-instance allowlists):

- **iOS (`ext/touch/ios/`):** `am_ios_register_native_{view,effect}` (zero Swift in lean UIKit); opt-in `AMSwiftUIBridge.swift` with strict `UIHostingController` mount/unmount lifecycle and `(mount_gen, bind_gen)` emission guards.
- **Android (`ext/touch/android/`):** `AlienNative{View,Effect}Registry` (zero Compose/Material in lean builds); opt-in `AlienComposeBridge.kt` (`DisposeOnDetachedFromWindowOrReleasedFromPool` + explicit `disposeComposition()`).
- **Web (`am_web_native.mjs`):** `AlienWebNativeRegistry` using `createElement`/`.textContent`/CSSOM `el.style.*` only (zero `innerHTML`/`eval`) + `AbortController` cleanup.

---

## 6. Ergonomic Declarative UI DSL (`lib/touch/runtime_mods/dsl.aln`)

Pure `--caps none --strict-types` (`<= 600` LOC, fns `<= 80` LOC): `(pt n)`, `(rgba r g b a)` (sign-extended `int32_t`), `(pinch-fx ev)`, `(pinch-translate-delta ...)`, `(pan-vx/vy ev)`, and fluent `st*`/`p-*`/`on-*`/`ui-*` builders with 4-engine parity.

---

## 7. AlienWeb Integration, Dual CSP Profiles & Durable Generation-Pinned PWA

- **Dual CSP profiles:** Profile A opt-in AlienWeb header (`lib/web/mw.aln`, `allow-wasm-eval = t`, nonce + `'strict-dynamic'` + `'wasm-unsafe-eval'`); Profile B static GitHub Pages `<meta>` CSP (`script-src 'self' 'wasm-unsafe-eval'`, zero inline scripts/styles).
- **Static hosting & dev hot-reload (`lib/web/{static_bundle,dev_reload}.aln`):** Loopback-only dev server with strict `Host` + `Origin` allowlists, subprotocol `alien-dev-v1`, max 8 clients, `<= 1 KiB` client frame cap, atomic `(subscribe, snapshot)` catch-up, and session-scoped `highestSeenRev`/`pendingCandidate` client state.
- **Durable multi-generation PWA (`sw.js`, `gh-pages` `/alienpic/` ):** Content-hashed `./v/<bundleSha12>/...` assets with embedded SHA-256 manifest; all shared SW metadata stored in ONE atomic `./__sw_state.json` serialized by `navigator.locks("alienpic-sw-state")`; reservation-scoped crash-atomic install, scoped `caches.match({ cacheName })` guard, locked navigation/subresource CAS pinning + verified passthrough upgrade, manual
  Reload banner (no auto `skipWaiting()` ), and write-before-delete `pruneLocked()` protecting active clients & waiting releases.

---

## 8. Flagship Integration Sample: **AlienPic** (`examples/alienpic/`)

- **Unified app (`alienpic.aln`, `<= 12 KiB` `.ambc` + native AOT):** 10,000-photo virtualized `LazyList` (`AM_SLAB_FEED`), Instagram-style transient pinch-to-zoom (`PINCH`+`DOUBLE_TAP` inside fixed `p-clip`, `260 ms` `spring_snappy` return) + pull-to-refresh, and `medium_and_large` detail sheet hosting `AM_VIEW_NATIVE` (`alienpic.world_card`: SwiftUI / Compose / DOM) + `native.share` /`native.clipboard` fallback + persistent `PAN`
  +`PINCH` zoom lightbox.
- **Physical iPhone signing (`examples/alienpic/ios/`):** Gitignored `LocalSigning.xcconfig`, separated pure-Alien `build_ios_bundle.aln`, `install_iphone.aln`, and `archive_and_export_ipa.aln` (zero committed signing secrets).

---

## 9. Phase 0 Contract Freeze, Dependency Graph & Verification Gates

- **Phase 0 freeze (before implementation):** Converged design, `proto_ids.aln` + `gen_proto_ids.aln --check`, and executable `tests/touch/fixtures/golden_ui_v1_vectors.json`.
- **Parallel slices & independent acceptance gates:**
  - Slice M1+M2 (mobile): 4-engine differential parity on all golden vectors, `AM_SLAB_WIDGET` & `NATIVE_CONFIG`/`FULL_RESET` bounds, ASan/UBSan, Apple Silicon iOS Simulator UIKit/SwiftUI + `(140.000, 12.679)` transform check.
  - Slice W (web): Node 22 wire/stack (`<= 192 KiB`)/size (`<= 48 KiB` Rel / `<= 56 KiB` Dev)/fault-injection suite + Playwright Chromium/WebKit/Firefox real-browser suite (text wrap, 10K scroll, `activationPermit`, detents, `popstate`, PWA).
  - Slice U (UI): Identical `alienpic.ambc` verified across iOS Simulator, Android, and live GitHub Pages (`<= 85 KiB` gzip).

---

## 10. Risks, Failure Modes & Mitigations

Protocol drift (frozen `gen_proto_ids.aln --check` + golden vectors); Wasm stack/trap (`256 KiB` `--stack-first` + call-graph gate + poisoning `FAULTED` ); post-commit effect stranding (ACK probe + 2-attempt recovery); Canvas/CSS wrap mismatch (pinned grapheme plan + `frame_w` reflow); pinch/scroll deadlock (`pan-y` + transient zoom); activation theft & modal history races (`isTrusted` `activationPermit` + reconciled `amBase`
/`amModal`); multi-tab SW pruning (locked `./__sw_state.json` + write-before-delete); XSS/privilege escalation (trusted factories, default-deny, dual CSP); native bridge leaks (`mount_gen`/`bind_gen`); Apple signing leaks (gitignored xcconfig).

---

## Building Multi-Platform Apps with Universal AlienMVC

Alien-UI (`AM_PROFILE_UI_V1`) serves as the interactive UI engine underneath **[Universal AlienMVC](../../mvc.md)** (see [Alien App Builder Guide](../../app-builder.md) , [Universal AlienMVC Design](../web/alien-mvc-universal-design.md) , and [Universal AlienPic (`examples/alienpic/mvc/`)](../../../examples/alienpic/mvc/README.md) ), compiling shared `defschema` /`Changeset`/`UniversalView` apps to AlienTouch `.ambc` (iOS, Android, Web
PWA) and validated display frames on Native Desktop and AlienOS.
