# AlienTouch Kit (`touch_kit`): Opt-In Batteries-Included UI and App Services Architecture

- **Status:** Approved (unanimous 3/3 design review gate at Round 15, all `APPROVE 0C/0H/0M/0L`; ready for Wave 1).
- **Target Repository:** `github.com/alienlang/alien` (pure OSS, zero proprietary references).
- **Primary Modules:** `lib/touch_kit/*.aln` (standard Alien), `lib/touch_kit/mob/*.aln` (`MIR-Mob` fragments), `ext/touch_kit/{web,ios,android}/` (opt-in companion host adapters), `examples/touch_kit_showcase/`.
- **Related Docs:** [TOUCH.md](../../touch.md), [TOUCH-QUICKSTART.md](../../touch-quickstart.md), [TOUCH-NATIVE-CODEGEN.md](touch-native-codegen.md), [ALIEN-TOUCH-NATIVE-CODEGEN-DESIGN.md](alien-touch-native-codegen-design.md), [DESIGN-REVIEW.md](../../design-review.md)

## 1. Executive Summary and Non-Negotiable Principles

### 1.1 Problem Statement

Core AlienTouch (`lib/touch/`, `ext/touch/`) ships raw protocol primitives (`v-box`, `v-text`, `v-button`, `v-lazy-list`, `v-text-field`, `v-native`, `make-effect`): 13 `AM_VIEW_*` kinds, 15 `AMBP v1` opcodes (`0x01..0x0F`), 3 `AM_PRES_*` kinds (`AM_PRES_NAV = 1`, `AM_PRES_SHEET = 2`, `AM_PRES_ALERT = 3`), 6 `AM_EFF_*` kinds (`1..6`: `TIMER`, `LOG`, `HAPTIC`, `HTTP`, `STORAGE`, `NATIVE`), `Q4` flexbox, `AMST v1` snapshots, `AMDP v1` hot reload, and Swift/Kotlin codegen.

**AlienTouch Kit (`touch_kit`)** adds opt-in, pay-for-what-you-import building blocks on unmodified core: design tokens (light/dark, spacing, typography, WCAG contrast), vector icons, a navigation/sheet/dialog stack, a single-consumer collapsing header, form controls, virtualized lists/grids, media containers, capability-gated device services, and local storage / indexed outbox helpers.

### 1.2 Hard Architectural Guarantees

1. **Zero Core Bloat (`0 B` on the gated non-importing matrix):**
   - `0` edits to `src/`, `lib/touch/`, `ext/touch/` (only `Makefile` and `bench/verify/run_verify.aln` get test/proof wiring).
   - On the Section 8.1 matrix (`examples/hello_pure.aln`, `examples/touch/counter.aln`, `examples/touch/pulse_feed.aln` across `AMBC`, `aot_wasm32`, `aot_swift`, `aot_kotlin`, `aot_arm64`, plus all 16 `make tools` binaries), `touch_kit` adds **0** `lib/touch_kit/*` inputs to pre-strip manifests and **byte-identical stripped outputs** (`before_sha256 == after_sha256`, `delta == 0 B`).
   - Zero `make check-perf-guard` budget raises: `bench/perf_guard/budgets.json` `size.lib.loc` = `1,674,024`, `tolerance_bp.size = 200` (ceiling `1,707,504`); `lib/**/*.aln` measures `1,694,458` LOC (~1.22% over baseline; `13,046` LOC of shared band left).
   - The 19 core `lib/touch_kit/**/*.aln` files are capped at `<= 3,440 LOC` (`<= 3,500 LOC` hard ceiling, ~26% of the remaining band), `<= 600 LOC/file`, `<= 120 LOC/function`, enforced by a kit gate plus `make check-perf-guard`. The two modules of the opt-in add-on tier have their own caps (Section 2.4).
2. **Pay-For-What-You-Import Modularity (Per Pipeline):** the standard pipeline (`lib/touch_kit/*.aln`, all 11 modules `--strict-types --caps none`) is leaf/near-leaf packages over `touch.proto_ids` and `touch_kit.kernel`, no umbrella import, no file/network I/O.
   - `MIR-Mob` apps compose only the `tk_*.aln` fragments they need via `touch_kit.bundle` into `inc-compile-modules`, `touch.aot_wasm32`, `touch.aot_swift`, or `touch.aot_kotlin`; unused fragments never reach parsing, bytecode, `.aot.wasm`, Swift, or Kotlin.
3. **True Native Widget Projection with Separate Companion Host Adapters:** zero custom canvas drawing; everything projects through `AM_VIEW_*`, `AM_PRES_*`, the 11 verified `chrome:*` roles, and `AM_VIEW_NATIVE`. Host capabilities missing from stock `ext/touch/` live in the opt-in, separately budgeted **Companion Host Adapter Layer** `ext/touch_kit/{web,ios,android}/` (`0 B` for non-importers).
4. **Two Explicit Web Targets (AOT Release vs Dev `AMDP v1`):** releases use `touch.aot_wasm32` (`-DAM_WASM_AOT_ONLY`, no VM/compiler); live reload uses the Dev `AMBC` VM (`alien_touch_vm_dev.wasm` on Web, `am_reload` native).
5. **Zero-Drift Mechanized Lean 4 Verification (Registered in `run_verify.aln`):** all 18 verified scalar roots live in `lib/touch_kit/kernel.aln`, imported directly by shipped modules (no shadow model). `alien-lean` extracts `lib/touch/proto_ids.aln,lib/touch_kit/kernel.aln` to Lean 4 (Lean 4.36.0 verifier grammar, verified on host `Lean 4.37.1`).
   - Registered in `bench/verify/run_verify.aln` for fresh-extraction comparison, frozen statement contracts, and axiom audits; `lib/touch_kit/mob/*.aln` mirrors the kernels, locked by cross-pipeline differential + boundary fuzz tests (differential testing, not a separate Lean extraction).

### 1.3 Non-Goals

- No edits to `src/`, `lib/touch/`, `ext/touch/`; no canvas/Skia/WebGL widget kit or CSS engine; no icon fonts, raster packs, or third-party runtime deps in `lib/touch_kit/`; no photo/camera picker (`touch_kit.media_picker`) in v1.
- No host subscription daemon in `touch_kit.data` and no `!fs`/`!try` in `lib/touch_kit/*.aln` (WAL durability lives only in the Linux/desktop shell `examples/touch_kit_showcase/data_demo.aln`).

## 2. Module Topology, Pipeline Matrix, and LOC Budget

### 2.1 Strict Dependency DAG

Acyclic, no umbrella module:

- **Layer 0:** `touch.proto_ids` (all protocol constants, referenced symbolically, never hand-numbered); `touch_kit.kernel` (`lib/touch_kit/kernel.aln`, imports ONLY `touch.proto_ids`, no macros, sole source of the 18 Lean roots).
- **Layer 1:** `touch_kit.theme` (`touch.proto_ids`, `touch.ui`, `touch_kit.kernel`); `touch_kit.icons` (`touch.proto_ids`, `touch.ui`).
- **Layer 2:** `touch_kit.nav` (`touch.proto_ids`, `touch.ui`, `touch_kit.kernel`, `touch_kit.theme`, `touch_kit.icons`); `touch_kit.sheet` (same + `touch_kit.nav`); `touch_kit.forms` (same as nav); `touch_kit.list` (`touch.proto_ids`, `touch.ui`, `touch_kit.kernel`, `touch_kit.theme`); `touch_kit.media` (same as nav).
- **Layer 2 (cont.):** `touch_kit.device` (`touch.proto_ids`, `touch.ui`, `touch_kit.kernel`; no `touch_kit.media`); `touch_kit.data` (standard pipeline only, pure `--caps none`; `touch.proto_ids`, `touch.bridges`, `touch_kit.kernel`, `db.types`, `db.store`, NO `db.storage`).
- **Layer 3:** `touch_kit.bundle` (standard pipeline only, `--caps none`; `touch.proto_ids`, `touch.fe_sexpr`, `touch.inc_compile`).

### 2.2 Per-Pipeline Surface Inventory

- **Standard Alien Pipeline (`lib/touch_kit/*.aln`, ALL 11 modules strictly `--strict-types --caps none`):** `kernel`, `theme`, `icons`, `nav`, `sheet`, `forms`, `list`, `media`, `device`, `data`, `bundle`.
  - Full multi-byte UTF-8 JSON escaping up to `AM_NATIVE_EFF_BODY_MAX (8,192 B)` via `!strbuf` and `byte`; pure `db.store` `DbTxn` staging and `O(1)` outbox in `touch_kit.data`; the `--caps fs,try` shell `examples/touch_kit_showcase/data_demo.aln` commits WAL via `db.storage` (`DurableTier2Sync`).
- **`MIR-Mob` Pipeline (`lib/touch_kit/mob/*.aln`, composed via `touch_kit.bundle`):** 8 fragments `tk_theme`, `tk_icons`, `tk_nav`, `tk_sheet`, `tk_forms`, `tk_list`, `tk_media`, `tk_device` (no `touch_kit.data` / `touch_kit.bundle`); 6-op string ISA (`str-byte-len`, `str-codepoints`, `str-eq`, `str-cat`, `str-slice-bytes`, `int->str`), `AM_MAX_FUEL_INSTR (500,000)`, `AM_MAX_WORK_UNITS (1,000,000)`, pinned `AM_SLAB_FEED` (`256 KiB`) arena (Section 3.2.3).

### 2.3 Detailed Module Specifications

- **`touch_kit.kernel` (`lib/touch_kit/kernel.aln`)**, home of all 18 extracted roots:
  - `tk-lazy-scroll-max-q4 = (* p/AM-MAX-LAZY-TOTAL p/AM-LAZY-ITEM-H-MAX)` (`= 2^40`, matching the SCROLL rule in `am_codec_leaf_s.als`).
  - `blend-rgba-over(fg, bg)`: Porter-Duff source-over of translucent fg over opaque bg. `srgb-chan-lin-q16(c)`: 256-entry LUT `round(lin(c / 255.0) * 65535)` (`lut[0] = 0`, `lut[255] = 65535`, error `< 1e-5`). `wcag-lum-q16(rgb)`: `(2126 * lin_r + 7152 * lin_g + 722 * lin_b) / 10000` (`[0, 65535]`, `L(black) = 0`, `L(white) = 65535`).
  - `wcag-contrast-q8(rgba_a, rgba_b)`: opaque only (`alpha == 255`, else `0`; composite via `blend-rgba-over` first); `contrast_q8 = (256 * (20 * max(L_a, L_b) + 65535)) / (20 * min(L_a, L_b) + 65535)`: exact `256` (`1.0x`) for identical colors, `5376` (`21.0x`) for `(0x000000FF, 0xFFFFFFFF)`, absolute error `<= 4 Q8` (`< 3.58 Q8` analytic worst case vs IEEE-754 WCAG 2.1). Theme pairs require `>= 1168 Q8` (AA `4.5:1`) / `>= 1808 Q8` (AAA `7.0:1`).
  - `present-id-valid?(sid)` (`1 <= sid <= 4294967295`); `present-can-push?(depth, top_kind, new_kind, has_dup)`: `depth < 8`, `!has_dup`, and z-order (`top_kind == 0` or `top_kind == AM_PRES_NAV` admits `NAV`/`SHEET`/`ALERT`; `top_kind == AM_PRES_SHEET` or `top_kind == AM_PRES_ALERT` rejects any push, so `ALERT`/`NAV` never render under a UIKit `UISheetPresentationController` or Android `Dialog`).
  - `present-pop-depth(depth, host_resulting_depth)` = `min(depth, clamp(host_resulting_depth, 0, 7))`; `present-pop-to-root-depth(depth)` = `0` (`ViewTree.root`). Collapsing header: `collapse-step`, `collapse-rebound`, `collapse-sync-jump`, `collapse-expand-explicit`, `collapse-from-scroll-y` (Section 4.3).
  - `deep-link-parse-pos-id`: `1..18` ASCII digits, no leading zero, checked `acc <= (AM_I_MOB_MAX - d) / 10`, so `1 <= id <= AM_I_MOB_MAX`.
  - `kit-https-url-valid?` (`am_native_service.als`) and `kit-image-uri-valid?` (lowercase `bundle://[a-z0-9_]{1,64}` OR query-free, fragment-free, dot-segment-free `https://`).
  - All four HTTPS validators (`lib/touch_kit/kernel.aln`, `lib/touch_kit/mob/tk_media.aln`, `lib/touch_kit/mob/tk_device.aln`, `ext/touch_kit/web/touch_kit_web.mjs`) share one lowercase ASCII DNS policy: LDH labels `[a-z0-9]([a-z0-9-]*[a-z0-9])?` (`<= 63 B/label`, `<= 253 B` host), `>= 2` labels, TLD starting `[a-z]`, Punycode `xn--` A-labels rejected (non-`xn--` labels like `a--b.example` allowed).
  - Image-URI rules are identical across `kernel.aln/kit-image-uri-valid?`, `tk_media.aln/tk-image-uri-ok?`, `touch_kit_web.mjs/isSafeImageHttpsUrl`: printable `%XX` (e.g. `%20`) allowed; `%00..%1F`, `%7F`, `%80..%FF`, `%2E`, `%2F`, `%5C` (any case) rejected across all 24 shared parity URIs.
  - Length ceilings are tier-specific: `<= 512 B` in `MIR-Mob` `tk_media.aln` (`<= 256 B` in `tk_device.aln`), `<= 2,048 B` in Standard Alien (`kernel.aln`, `device.aln`) and Web (`touch_kit_web.mjs`, subject to transport limits).
  - `kit-cap-allowed?(am_mask, kit_mask, req_am, req_kit)` (cooperative guard).
  - `slider-snap-q4(val, lo, hi, step)`: checks `-AM_Q4_COORD_MAX <= lo <= hi <= AM_Q4_COORD_MAX` and `1 <= step <= AM_Q4_COORD_MAX` BEFORE `hi - lo`; clamps `val` to `[lo, hi]`; `last_tick = lo + ((hi - lo) / step) * step`.
  - If `clamped <= last_tick`: `rem = (clamped - lo) % step`, `base = clamped - rem`, return `(if (>= (* rem 2) step) (+ base step) base)`; else (`last_tick < clamped <= hi`) return `(if (>= (- clamped last_tick) (- hi clamped)) hi last_tick)`.
  - `grid-row-count(total_items, cols)`, `list-window-clamp(total_rows, max_window)`, `page-can-consume?`, `page-consume-terminal` (returns `(accepted: bool, next_req_active: bool)`, clearing `req_active` on terminal acceptance).
- **`touch_kit.theme` (`lib/touch_kit/theme.aln`) & `touch_kit.icons` (`lib/touch_kit/icons.aln`):** `ThemeTokens` `theme-light` and `theme-dark` (`>= 1168 Q8`), `theme-high-contrast-light` and `theme-high-contrast-dark` (`>= 1808 Q8`), using ONLY the 11 `chrome:*` roles (`kit-divider`, `kit-badge` are plain `AM_VIEW_BOX`). `IconId`: 27 icons per `l_sf_symbol` of the UIKit host and `ext/touch/android/sdk/res/drawable/`:
  - Tier A (iOS and Android SDK, 16): `albums`, `bookmark`, `camera`, `expand`, `feed`, `heart`, `heart.fill`, `moon`, `pin`, `refresh`, `share`, `sparkles`, `studio`, `sun`, `verified`, `worlds`.
  - Tier B (iOS; backed by `ext/touch_kit/{android,web}`, 11): `add`, `albums.fill`, `bell`, `bookmark.fill`, `comment`, `home`, `home.fill`, `more`, `search`, `send`, `worlds.fill`.
- **`touch_kit.nav` (`lib/touch_kit/nav.aln`):**
  - `PresentEntry`: `screen_id` (`1..4294967295`), `pres_kind` (`p/AM-PRES-NAV = 1`, `p/AM-PRES-SHEET = 2`, `p/AM-PRES-ALERT = 3`), `route_tag`, `param_id`, `title`, `sheet_detent` (`p/AM-SHEET-DETENT-LARGE = 0`, `p/AM-SHEET-DETENT-MEDIUM = 1`, `p/AM-SHEET-DETENT-MEDIUM-AND-LARGE = 2`). `PresentStack`: `entries` (depth `0..8`), `next_screen_id` (fails closed `PresentIdExhausted` above `4294967295`), `stack_rev`.
  - Ops: `present-init`, `present-push-nav`, `present-push-sheet`, `present-push-alert`, `present-pop-by-id(stack, expected_screen_id)` (all kit back/close/dismiss buttons, bound via **`p/AM-EV-TAP` (`AM_EV_TAP = 2`)**; pops ONLY if top matches `expected_screen_id`), `present-replace-top` (fresh `screen_id`; supports `SHEET -> ALERT`), `present-pop-to-root` (**depth `0`**), `present-handle-pop-event(stack, host_resulting_depth)` (`depth' = min(depth, clamp(host_resulting_depth, 0, 7))`).
  - **Serialized native pops:** adapters intercept EVERY stock dismissal route (Web `Escape`, scrims, Back/`window.popstate`; iOS sheet delegate and `dismissPresentation:`; Android key listener, Activity Back, scrims; Section 4.2) before stock origin-less handlers.
  - They capture `originScreenId` BEFORE flushing earlier queued events, revalidate `originScreenId === committedTopScreenId` after earlier commits settle, and dispatch `AM_EV_NAV_POP` in its own singleton turn.
  - v1 limitation: stock sheets live in a separate controller/dialog window, so nothing (`NAV`, `SHEET`, `ALERT`) pushes above an active `SHEET` or `ALERT` (`present-replace-top` dismisses the sheet for `SHEET -> ALERT`); multi-step flows and "discard changes?" confirmations inside a sheet are in-sheet view state.
  - `match-deep-link`: host-validated raw paths (`am_deep_link_route_valid` in `am_codec_leaf_s.als`, `<= 1,024 B` std / `<= 512 B` `MIR-Mob`), single `/` split, whole-segment `str-eq` literals, core `:slug`, `deep-link-parse-pos-id` (`<= 18` digits), `<= 32` patterns, precedence literal > `:id` > `:slug` (overlapping equal-signature patterns rejected), separate from host ingress and destination authorization.
  - Chrome: `kit-app-bar` (`chrome:nav`), `kit-tab-bar` (`chrome:tabbar`, `chrome:tab_active`), `kit-screen` (`AM_PROP_NAV_TRANSITION`), `CollapseHeaderState` (Section 4.3).
- **`touch_kit.sheet` (`lib/touch_kit/sheet.aln`):** `kit-sheet-entry` (`p/AM-PRES-SHEET = 2`, `AM_PROP_SHEET_DETENT` in `{0, 1, 2}`, no `AM_EV_SWIPE` dismiss); `kit-dialog-entry` (`p/AM-PRES-ALERT = 3`, `1..3` buttons). Clock-free `ToastQueue` + optional `tk-ticker` (no `effect_id` prediction, no `timestamp_ms`; requires `p/AM-CAP-TIMER (1)`):
  - **Mode A (default):** `ToastQueue` is the app's sole `AM_EFF_TIMER` consumer with one clamped duration `D` (`1500..10000 ms`, default `3000 ms`). With the adapters' equal-duration FIFO firing, the head's timer is always the `(stale_timers_pending + 1)`-th `AM_EV_TIMER`; `toast-handle-timer(q)` decrements `stale_timers_pending` if `> 0`, else ALWAYS pops the head and arms ONE `D`-ms timer for the next head (never stranding a retired timer).
  - **Mode B (shared timers):** apps never predict core `effect_id`s; one `tk-ticker` (`500 ms` fixed-period, single in-flight `AM_EFF_TIMER`, `tick_count += 1` per `AM_EV_TIMER`, re-armed while any subscriber is active). To absorb a partial first tick (`0..500 ms`) and non-multiples of `500 ms`, `ToastQueue` sets `ticks_needed = ((duration_ms + 499) / 500) + 1` and `head_expire_tick = tick_count + ticks_needed`.
  - Mode B ideal visible duration is in `[ceil(duration_ms / 500) * 500, ceil(duration_ms / 500) * 500 + 500] ms` (always `>= duration_ms`, e.g. `[2000, 2500] ms` for `D = 1750 ms`; host jitter may exceed the upper bound); at most ONE timer in flight app-wide. Wave 2 tests insertion just before/after a tick with `1500 ms` and `1750 ms`.
  - **Probe-first reload recovery:** after EVERY committed `AMDP v1` reload (`FULL_RESET` and schema-preserving differential reloads that keep the `"touch_kit.caps"` node), the Dev host synchronously intercepts the post-commit `drain()` (never a microtask: `am_web_dev_client.mjs:149-162` drains synchronously), holds user/timer/native input, and first steps ONE `AM_EV_NATIVE_EVENT` to `"touch_kit.caps"` with `(arg0 = host_native_views_mask, arg1_u = committed_code_epoch)`.
  - So neither mode can double-arm; Wave 2/4 test a queued tap across reload asserting committed `AM_EFF_TIMER` count `== 1` (never `2`) (`settle by spike or test in wave 4` for input-queue holding).
- **`touch_kit.forms`, `touch_kit.list`, `touch_kit.media`, `touch_kit.device`, `touch_kit.data`, `touch_kit.bundle`:**
  - `touch_kit.forms`: `FormField` (`field_id` in `1..4294967295`, unique, immutable; `last_host_rev` diagnostic only, NEVER on `VNode`); `kit-text-field` emits only core-accepted props; `kit-button` (`p/AM-EV-TAP`, `>= 704 Q4`, icon `chrome:action_btn`), `kit-toggle` (`p/AM-PROP-CHECKED = 10`, `p/AM-PROP-A11Y-TRAITS = 22`), `kit-chip` (`chrome:chip`/`chrome:chip_active`), `kit-slider`/`kit-picker` (Section 4.4; forbidden in `AM_VIEW_LAZY_LIST` rows).
  - `touch_kit.list`: rows `<= AM_MAX_LAZY_TOTAL (16,777,216)`, window `am-lazy-max-rows(display_scale_q4, item_h_q4) <= AM_MAX_LAZY_ROWS (256)`; `kit-virtual-grid` (`1..6` cols); one-shot `FeedState` (`list.aln` checks `kernel/page-can-consume?` and clears `req_active` itself on every accepted terminal reply, `sort_dir`, internal `next_cursor`, `list-begin-refresh` from any phase, `PageOrderViolation` on non-monotonic IDs, `list-recover-after-reload` ONLY on `touch_kit.caps` epoch change).
  - `touch_kit.media`: `kit-https-url-valid?`, `kit-image-uri-valid?` (`bundle://[a-z0-9_]{1,64}`), host fetch policy; `kit-async-image`, `kit-avatar`, `kit-media-card` (`chrome:card`), `kit-zoomable-image` (`lib/touch/runtime_mods/dsl.aln/pinch-translate-delta`). `touch_kit.device`: Section 5. `touch_kit.data`: Section 6. `touch_kit.bundle`: Section 3.1 (both pure `--caps none`, standard pipeline only).

### 2.4 Reconciled File and LOC Budget (`<= 3,440 LOC < 3,500 LOC`)

- Standard modules (11): `kernel` (`<= 325`), `theme` (`<= 180`), `icons` (`<= 160`), `nav` (`<= 335`), `sheet` (`<= 260`), `forms` (`<= 280`), `list` (`<= 255`), `media` (`<= 160`), `device` (`<= 260`), `data` (`<= 280`), `bundle` (`<= 210`). `MIR-Mob` (8, `<= 950 LOC` subtotal, `<= 155 LOC/file`): `lib/touch_kit/mob/tk_{theme,icons,nav,sheet,forms,list,media,device}.aln`.
- **Core total (19 files, add-ons excluded): `<= 3,440 LOC` (`<= 3,500` hard, `<= 600 LOC/file`, `<= 120 LOC/fn`)**; measured `3,428 / 3,440` and `922 / 950` `MIR-Mob`, each cap enforced in `tests/touch_kit/test_zero_bloat.aln`.
- **Opt-in add-on tier (2 files, `<= 770 LOC`):** [`map_canvas.aln`](map-canvas.md) (`<= 600`) and [`tile_cache.aln`](map-canvas.md#bound-the-persistent-store) (`<= 170`), standard Alien under `--strict-types --caps none`.
  - Never charged to core headroom, and core never imports them: `0 B` delta on every default and core build. The per-file and per-function caps apply. `tests/touch_kit/test_zero_bloat.aln` checks both inventories and rejects any unlisted file.
- Companion adapters (separate budgets): `ext/touch_kit/web/touch_kit_web.mjs` + `touch_kit.css` (readable core, no static import of `touch_kit_scroll.mjs`) `<= 30 KiB` (`30,720 B`) raw / `<= 10 KiB` (`10,240 B`) gz9.
  - `ext/touch_kit/web/touch_kit_scroll.mjs` (opt-in Mode 2, loaded only via `scrollFactory: createMode2ScrollController`) `<= 12 KiB` (`12,288 B`) raw / `<= 3.5 KiB` (`3,584 B`) gz9; `ext/touch_kit/ios/AMTouchKitAdapter.h` `<= 80 LOC`, a shell over the Typed Alien-S in `ext/touch_kit/ios/touch_kit_*.als` (`<= 80 KB` of linked arm64 code); `ext/touch_kit/android/TouchKitAndroidAdapter.java` `<= 400 LOC`.

## 3. Dual-Pipeline Composition, `MIR-Mob` Resource Bounds, and Reload Recovery

### 3.1 Hardened `touch_kit.bundle` Admission Gate

1. Full parse via `touch.fe_sexpr/parse-source-forms` (never `inc-split-forms`); empty/malformed/truncated fragments fail `p/AM-ERR-INVALID (-1)`.
2. `app.aln` is module index `0`; sorted kit fragments at `1..k` forbid `#!`.
3. Heads lowercased via `sx/ascii-lower`: `"caps"` -> `p/AM-ERR-CAP-DENIED (-23)`; anything outside `struct`, `data`, `def`, `def-` rejected.
4. `Tk`/`tk-` prefixes on all kit `struct`, `data`, constructors, `def`/`def-`; the full Pass-1 inventory (`make-<T>`, `<T>-p`, `<T>-<field>`, `<Ctor>`, `<Ctor>-p`, lowercased) is re-checked against `app_src` on every edit, even on fragment cache hits.

### 3.2.3 `MIR-Mob` String ISA, Fuel, Work-Unit, and Tier Arena Discipline

- **Tier and fuel:** full kit apps target **`AM_SLAB_FEED`** (`256 KiB` frame arena, `am_runtime.c:206-218`; small fixtures fit `AM_SLAB_COMPACT` `128 KiB`) within `AM_MAX_FUEL_INSTR = 500,000` and `AM_MAX_WORK_UNITS = 1,000,000`. The single `500,000` per-turn fuel covers BOTH `update` and `view`, so max-cap `MIR-Mob` device builds (`64 B` title, `256 B` text, `256 B` URL) use lightweight views or stay well below caps (`AUD-OPUS-R5-2`).
- **Length-first ASCII guard:** `(<= (str-byte-len s) cap)` FIRST (`O(1)`), then `(= (str-byte-len s) (str-codepoints s))`.
- **Routes:** `MIR-Mob` deep-link paths `<= 512 B` (single `/` split). `tk-compile-routes` enforces `<= 32` patterns, `<= 512 B`/pattern, and an `O(m)` pre-scan total ceiling `tk-max-route-table-bytes = 640 B` (used directly by `tk-nv-bytes-ok?`) BEFORE scanning pattern characters.
  - Every legal `<= 640 B` table with any legal `<= 512 B` path fits under `500,000` fuel even in raw `tk-match-routes` on 0%-cache worst cases: `640 B` `"X+Z*"` + `512 B` `"X+Z*"` path `455,400` fuel, `640 B` `"X+QZJ*"` + `512 B` `"X+QZJ*"` path `449,087` fuel (both `< 460,000`); `32 x 20 B = 640 B` nonperiodic LCG compile `149,644`; precompiled `tk-route-table-match` `10,649`.
  - Over-cap tables (`641 B`, `2 x 512 B = 1,024 B`, `32 x 502-503 B = 16,064 B` nonperiodic LCG) are rejected as `(make-TkRouteTable false (vec))` in `O(m)` (`4,348` fuel), zero `AM_ERR_FUEL` traps (`AUD-SOL-R1-12`).
  - `tk-match-routes` recompiles every call (small/one-off sets only); production compiles once via `tk-compile-routes` (in `init`/state) and calls `tk-route-table-match`, never pairing raw `tk-match-routes` with max-cap device builds in one turn (`AUD-OPUS-R5-1`).
- **Device caps:** `MIR-Mob` `tk_device.aln` ASCII caps `title <= 64 B`, `text <= 256 B`, `url <= 256 B`, `escaped <= 256 B` (`TkDevTooLarge` above raw caps, `TkDevNeedsStdEscaper` for multi-byte UTF-8 or `> 256 B` escaped), keeping 0%-cache composed turns under `AM_MAX_FUEL_INSTR (500,000)`; Standard `device.aln` keeps `title <= 120 B`, `share text <= 1,024 B`, `clipboard <= 7,800 B`, `url <= 2,048 B`, `post-escape <= 8,192 B`.
- `tests/touch_kit/test_device_caps.aln` verifies `SOL-R1-12` (raw `tk-match-routes` on `640 B` 0%-cache `Z`/`QZJ` tables + `512 B` paths `< 460,000` fuel; `640 B` LCG compile `< 300,000`; `tk-route-table-match` `< 80,000`; `O(m)` `valid=false` for `641 B`, `1,024 B`, `16,064 B` in `< 50,000` with zero `AM_ERR_FUEL`), `OPUS-LCG-SHARE`, `OPUS-LCG-CLIP`, `OPUS-ZERO-CACHE` on real C11 `am_vm` + `AM_SLAB_FEED` (fuel `< 500,000`, work `< 1,000,000`, arena `< 256 KiB`).

### 3.2.4 Split Parity Matrices

1. **`tests/touch_kit/test_parity.aln`:** Standard `lib/touch_kit/*.aln` vs `MIR-Mob` `lib/touch_kit/mob/*.aln` (and the Mode 2 JS mirror of `collapse-step`) on the pure/validated substrate + Swift/Kotlin reducer oracle fixtures.
2. **`tests/touch_kit/test_device_caps.aln` + Wave 4 host suites:** real C11 `am_runtime.c` `-23` cap denial and host `-25` per-service denial on Web, iOS, Android.

### 3.3 `AMST v1` State Preservation, Runtime-Instance Isolation, and Epoch-Keyed Reload Recovery

- Maxima `AM_AMST_MAX_DEPTH = 64`, `AM_AMST_MAX_NODES = 100,000`, `AM_AMST_MAX_BYTES = 4 MiB` (subject to tier limits); snapshot overflow rejects the swap and falls back to a clean host cold restart.
- **Runtime-instance binding:** a fresh runtime restarts at `code_epoch = 1`, `effect_id = 1` (`app_init_in` in `am_runtime.c`), so every adapter assigns a monotonic **`host_runtime_instance_id`** (`1, 2, 3, ...`).
  - It invalidates the old instance (`active_instance_id` incremented) BEFORE cold restart, and binds every pending timer/native callback to `(origin_instance_id, origin_code_epoch, kind, effect_id)`; callbacks with `origin_instance_id !== active_instance_id` are dropped (Wave 4 tests a delayed callback after a restart reissued effect ID `1`).
- **Probe-first epoch commit via `touch_kit.caps`:** `AM_EV_LIFECYCLE(FOREGROUND)` never triggers recovery. Dev hosts step `"touch_kit.caps"` `AM_EV_NATIVE_EVENT(arg0 = host_native_views_mask, arg1_u = committed_code_epoch)` on initial mount and on EVERY `code_epoch` commit (`FULL_RESET` and differential reloads keeping the probe node) BEFORE draining queued input.
  - Boot (`last_caps_epoch == 0`) records mask and epoch without recovery; a reload (`ev_epoch > last_caps_epoch`) updates `last_caps_epoch` and runs `toast-recover-after-reload` and `list-recover-after-reload` ONCE before any new-epoch input.

## 4. Native Widget Projection, Companion Adapters, Single-Consumer Scroll, and Controls

### 4.1 Verified Platform Projection Matrix

- **iOS (stock):** `AM_PRES_NAV (1)` -> `UIViewPropertyAnimator` overlay (`0.92`/`0.94`, `0.34s`/`0.30s`, `-24%` parallax, `AM_PROP_NAV_TRANSITION`, no edge-pan); `AM_PRES_SHEET (2)` -> `UISheetPresentationController` (`AM_PROFILE_UI_V1`, iOS 16+, attached window, detents `{0,1,2}`, else overlay fallback); `AM_PRES_ALERT (3)` -> dimmed overlay + 240pt `UIView` card.
- **Android Views SDK:** `AM_PRES_NAV (1)` -> `AlienNavTransition.java`; `AM_PRES_SHEET (2)` -> `android.app.Dialog` + `ScrollView` (`{0,1,2}`); `AM_PRES_ALERT (3)` -> `FrameLayout` scrim + card. Generated SwiftUI / Material 3 Compose: zero-C-runtime with `nativeSlot`.
- **Exact 11 verified `chrome:*` roles:** `chrome:root`, `chrome:nav`, `chrome:tabbar`, `chrome:tab_active`, `chrome:card`, `chrome:chip`, `chrome:chip_active`, `chrome:action_btn`, `chrome:fab`, `chrome:glass_pill`, `chrome:heart_burst`.

### 4.2 Companion Host Adapter Layer (`ext/touch_kit/{web,ios,android}/`)

Every non-core host item has a stated invariant and a named Wave 4 test (`settle by spike or test in wave 4`).

- **Web (`ext/touch_kit/web/touch_kit_web.mjs` + `touch_kit.css`, opt-in `touch_kit_scroll.mjs`; budgets in Section 2.4):**
  - CSP-safe `mount.amHook` renders all 27 `icon:<name>` IDs via `createElementNS("http://www.w3.org/2000/svg", "svg")` + accessible fallback glyph; syncs `chrome:root` -> `dataset.amSurface`; maps the 11 `chrome:*` roles to `data-am-chrome` CSS (no invalid ARIA roles).
  - Image loader: bundled-only default (`connect-src 'self'; img-src 'self'`). With non-empty `allowedImageHosts`, applies the shared DNS host policy (Section 2.3; `new URL` parsing kept as defense in depth), requires `connect-src 'self' <allowlisted-origins>; img-src 'self' blob:` + CORS on allowlisted hosts, and fetches with `fetch(url, { redirect: "error", credentials: "omit", referrerPolicy: "no-referrer" })`.
  - A per-`<img>` **`srcGen`** advances on EVERY `AM_PROP_IMAGE_URI` update (incl. retained-node `A -> B` swaps); `fetchPolicyGen === policyGen && fetchSrcGen === el.srcGen && el.isConnected && allowedImageHosts.has(host)` is checked right before caching or `img.src = blobUrl`.
  - Effects: tracks `active_instance_id` (invalidated before cold restart); FIFO `AM_EFF_TIMER (1)` -> `AM_EV_TIMER (8)` (`instance_id + code_epoch` guard); `AM_EFF_HAPTIC (3)` -> `navigator.vibrate`; `AlienWebNativeRegistry` wrapped in one default-deny allowlist + string-valued flat-JSON validator.
  - Opt-in **in-memory ephemeral session vault** for `touch_kit.secure_store`: `Map` private to the adapter closure, zero `localStorage`/`sessionStorage`/`IndexedDB`, cleared on reload/unload, opaque `tkv_<hex>` handles `<= 64 B`.
  - Pops: intercepts stock `Escape` (`am_web_reconciler.mjs:215-221`) and scrim clicks in capture phase on the mounted root (reading `data-am-screen-id` from `mount.amHook`), and replaces stock `ModalHistory` / `window.popstate` (`am_web_host.mjs:17,209-211`) with an origin-tagged subclass (`OriginModalHistory`) carrying `originScreenId` BEFORE stock origin-less `navPop()`.
  - It flushes earlier queued events FIRST, revalidates `originScreenId === hostCommittedTopScreenId`, then dispatches a singleton `AM_EV_NAV_POP`, or on stale rejection runs stock-equivalent `settle()` (`am_web_reconciler.mjs:75-81`) to restore the Back marker so the next Back dismisses the surviving presentation instead of leaving the page. It synchronously intercepts `hotReloadLive`'s post-commit `drain()` so the `"touch_kit.caps"` probe steps BEFORE queued input.
  - Native views use the stock API (`AlienWebNativeRegistry.registerView`: `f.create(kind, { signal, emitEvent })` -> `{ el, updateConfig(cfg), setFrame(w, h), destroy() }`, `am_web_reconciler.mjs:183-190`). `create` gets no `cfg`, `updateConfig(cfg)` runs BEFORE `rec.committed` is published (`am_web_reconciler.mjs:106-118,181-198`), and an escaping throw invalidates `emitEvent`.
  - So the wrapper catches construction errors **inside `create`** and returns a **live lightweight fallback sentinel** keeping `emitEvent` valid. Every `kit-slider`/`kit-picker` embeds `"bind_id": handler_id` + monotonic incarnation in `AM_PROP_NATIVE_CONFIG`, so any binding change (`41 -> 42`, even with identical min/max/val) triggers `updateConfig(cfg)`.
  - The sentinel never emits synchronously inside `updateConfig(cfg)`: it records `failedBindId = cfg.bind_id`, emits only after `rec.committed` publication (via `queueMicrotask`), and rechecks `failedBindId === currentBindId && alive` at emission (delayed failures and interactions after a rebind are dropped).
  - Wave 4 Web tests: all-27 icon + mounted swap; CSP/CORS allowlist, redirect block, in-flight revocation, retained-node out-of-order `A -> B` swap; real user-activation `share`/`clipboard`/`open_url`; vault `set`/`exists`/`delete` + policy denial; Back (`popstate`) + `Escape` + scrim with an earlier queued replacement (a second Back dismisses surviving `B` via `settle()` without leaving the page).
  - More Wave 4 Web tests: delayed callback after cold restart `(epoch=1, id=1)` rejected; equal-duration FIFO `AM_EV_TIMER (8)` + synchronous probe-first reload recovery (committed timer count `== 1` with queued tap and differential retained-node reload) vs foreground non-interference; slider/picker echo suppression, `41 -> 42` rebind stale-callback drop, post-publication sentinel failure delivery, delayed failure dropped after rebind.
  - Mode 2 Web tests: sole-rAF downward and symmetric upward (`-2` then `-1`); single upward `-3 px` from `2 px` with DOM `scroll` before next flush; `remainder -> committed jump -> same-direction input -> flush` invalidation; echo-window-suppressed `100 -> 100.5 px` passive-move cancellation and DOM/core/window convergence; scaled-list fallback.
- **iOS (`ext/touch_kit/ios/touch_kit_*.als` behind the shell `AMTouchKitAdapter.h`, tested by [`tests/touch_kit/ios/`](../../../tests/touch_kit/ios/test_touch_kit_ios.aln)):**
  - Subclasses `AMUIKitViewController`; `dispatchCommittedEffects` is the **SOLE owner** of `am_ios_host_read_effects`, `am_ios_host_ack_effects`, and dispatch (NEVER `[super dispatchCommittedEffects]`).
  - Binds completions to `(active_instance_id, code_epoch, kind, effect_id)`; one per-service allowlist (queued revocation -> zero side effects + single `-25`); FIFO `AM_EFF_TIMER` (`am_ios_host_step_raw`), `AM_EFF_HAPTIC`, `touch_kit.caps`/`slider`/`picker` (sentinel + `"bind_id"` check), Keychain `touch_kit.secure_store`.
  - Intercepts BOTH `UISheetPresentationController` dismissal (`presentationController.delegate`, `presentationControllerDidAttemptToDismiss:`) and stock overlay backdrop dismissal (override `dismissPresentation:` of the host), with the Section 2.3 origin capture/revalidate/singleton `AM_EV_NAV_POP` protocol.
  - Wave 4 iOS tests: sole-owner drain + queued-revocation single `-25` + post-restart callback drop; FIFO `AM_EV_TIMER` + probe-first reload; delegate and `dismissPresentation:` singleton pops, native back, detents `{0,1,2}`, `SHEET -> ALERT` replace, reduced motion.
- **Android (`ext/touch_kit/android/TouchKitAndroidAdapter.java`, `<= 400 LOC`):**
  - Registers `native.share`, `native.clipboard`, `native.open_url`, FIFO `AM_EFF_TIMER`, `AM_EFF_HAPTIC`, `touch_kit.caps`/`slider`/`picker` (sentinel + `"bind_id"`), EncryptedSharedPreferences/Keystore `touch_kit.secure_store`, `active_instance_id` guard, default-deny allowlist + flat-JSON validation, Tier-B accessible icon fallback, strict `\n` (0x0A) payload splitting (`am_eff_native_validate_payload`).
  - Unified reload+ingress barrier (`adapter.hotReloadLive` / `adapter.hotReloadBytecode` / `adapter.ensureProbeCurrent()`) holds reload effects and gates queued input (`drainDeepLinks`, `sendDeepLink`, `sendTap`) until the `"touch_kit.caps"` probe commits (closed-host checks: no `IllegalStateException` after `host.close()`).
  - Serialized origin-checked `AM_EV_NAV_POP` on all three stock routes (`DialogInterface.OnKeyListener` [`AndroidViewModalPresenter.java:318-336`], Activity Back [`AndroidViewModalPresenter.java:104-117`], scrim `OnClickListener`), binding presentation-owned capture identity, top, depth, and epoch before flushing.
  - Wave 4 Android tests: core-encoded `AM_EFF_NATIVE` `\n` framing + dispatch + queued revocation + post-restart drop; all-27 icon + mounted-swap fallback; `DialogInterface.OnKeyListener` + Activity Back + scrim pops, detents, reduced motion.

### 4.3 Single-Consumer Collapsing Scroll and Header Controller

- **Mathematical kernel (`touch_kit.kernel` + `touch_kit.nav`):** `0 <= collapsed_h_q4 <= expanded_h_q4 <= AM_Q4_COORD_MAX (2^29 - 1)`, `span_q4 = expanded_h_q4 - collapsed_h_q4`, `0 <= header_offset_q4 <= span_q4`, `0 <= feed_scroll_q4 <= max_feed_scroll_q4 <= tk-lazy-scroll-max-q4 (2^40)`.
  - **`collapse-step(st, delta_q4)`** returns `CollapseStepResult(next_state, consumer, header_delta_q4, feed_delta_q4, deferred_remainder_q4, discarded_q4)`, overflow-free for ALL `delta_q4` in `I_MOB` (incl. `AM_I_MOB_MIN = -2^58`): never negates `delta_q4`; compares against `-avail` (`0 <= avail <= 2^40 << I_MOB_MAX`).
  - Downward (`delta_q4 > 0`): header first (`CONSUME_HEADER`, `feed_delta = 0`, `deferred = delta - h_step`), then feed (`CONSUME_FEED`, `header_delta = 0`, `discarded = delta - f_step`), else `CONSUME_NONE`.
  - Upward (`delta_q4 < 0`): feed first while `feed_scroll_q4 > 0` (`CONSUME_FEED`; normal upward scroll NEVER resurfaces the header; `deferred = delta - f_step`), then header at `feed_scroll_q4 == 0` (`CONSUME_HEADER`, `feed_delta = 0`, `discarded = delta - h_step`), else `CONSUME_NONE`.
  - Conservation: `header_delta_q4 + feed_delta_q4 + deferred_remainder_q4 + discarded_q4 == delta_q4` and `header_delta_q4 == 0 || feed_delta_q4 == 0`. Also **`collapse-rebound`**, **`collapse-sync-jump`**, **`collapse-expand-explicit`**, **`collapse-from-scroll-y`**.
- **Mode 1 (stock hosts and scaled Web lists):** host-authoritative `collapse-from-scroll-y` + `Expand` button (no competing offset, no mid-drag `AM_BP_SCROLL_TO`), or `AM_EV_PAN` on a header handle + `AM_EV_REFRESH`.
- **Mode 2 (opt-in sole-frame-scheduler, `ext/touch_kit/web/touch_kit_scroll.mjs`):** engages ONLY for **unscaled** lists (`contentHeightPx <= AM_WEB_MAX_SENTINEL_PX`, `1:1` px where `scrollTop` == logical CSS px); scaled lists use Mode 1. Guarantee: **one consumer per owned scheduler flush (`frameFlush`)** (stock `OP_SCROLL_TO` jumps and passive writes outside `frameFlush` are not claimed to serialize with user paints).
  - `wheel` and cancelable non-passive `touchmove` call `ev.preventDefault()`, FIRST compare any `pendingDeltaQ4` tag `(pendingListId, pendingGeomGen, pendingJumpGen)` with live `(listId, geomGen, jumpGen)` (updated synchronously in `mount.amHook` on `OP_SCROLL_TO`, resize, remount) and **discard a mismatched accumulator BEFORE adding the new input**; cancel opposite-direction remainders on reversal; schedule ONE `requestAnimationFrame(frameFlush)`.
  - `frameFlush`: (1) revalidates `(listId, geomGen, jumpGen)`, discarding `pendingDeltaQ4 = 0` on change; (2) else runs ONE parity-tested `collapse-step(state, pendingDeltaQ4)` and applies ONLY the chosen consumer (`CONSUME_HEADER` -> `--tk-header-offset`; `CONSUME_FEED` -> `el.scrollTop += feed_delta_px`), keeping `deferred_remainder_q4` tagged for the next frame.
  - `am_web_reconciler.mjs` stays the SOLE `AM_EV_SCROLL` emitter (the adapter never mints `EV_SCROLL`, preserving `sample_seq`/`capture_seq`/`origin_scroll_gen`). DOM `scroll` has no writer ID, so any ambiguous DOM `scroll` (incl. from an adapter `scrollTop` write or a passive move in the stock echo window) cancels `pendingDeltaQ4 = 0`; a queued upward remainder may then need a follow-up input (no double-scroll, no stale continuation).
  - Verification: on `scrollend` (when supported) and via debounced `scroll` -> idle-rAF fallback (e.g. older Safari/WebKit), the adapter never repairs synchronously; it sets sticky `needsVerify = true` and schedules a post-settle callback tagged `(scrollWriteGen, observedTop)` (live `el.scrollTop` at notification; `scrollWriteGen` advances on every owned input, every `frameFlush` write, every observed `scroll`).
  - Advancing `scrollWriteGen` cancels only the stale callback, NOT `needsVerify` (re-arming once owned work settles, even for a clamped zero-movement input; it waits for a DOM `scroll` only after an effective change `after !== before`). The verifier runs only when the host queue is empty and idle and any coalescer scroll sample for that `list_id` (`am_web_gestures.mjs:12-20`) reached **terminal processing** (commit, `live()` drop on rebind, or core rejection).
  - **Exact readback freshness:** if `el.scrollTop !== observedTop` (e.g. un-notified passive `100 -> 101 -> 101.5 px`), it MUST NOT write; it sets `observedTop = el.scrollTop` and re-arms. If `el.scrollTop === observedTop` (an ABA such as `101 -> 102 -> 101 px` is indistinguishable, so the **committed core offset wins**), it compares with stock tolerance `eps = Math.max(1, 1 / (devicePixelRatio || 1))` (`am_web_reconciler.mjs:238`) against the browser-representable committed offset.
  - `Math.abs(observedTop - committedPx) < eps` (e.g. `0.5 px` at DPR >= 1) is converged (`needsVerify = false`, no write).
  - `Math.abs(observedTop - committedPx) >= eps` (core-rejected, `live()`-dropped, or echo-suppressed `100 -> 101 px`) gets at most ONE `el.scrollTop = committedPx` (or a nudge so the reconciler re-emits), re-syncs `--tk-header-offset`, and accepts the quantized readback (fractional DPR `100.0625 px` at `1.5`; float32 `ScrollOffset` `2,097,152.0625 -> 2,097,152 px`) as converged (no retry livelock).
  - A post-write checkpoint wrapping `Reconciler.publish` (`am_web_reconciler.mjs:105-118`) reads `el.scrollTop` right before and after `setScroll` (same list and jump generation): ONLY if the jump is an isolated no-op (`afterSetScroll === beforeSetScroll`) AND `publish` ran no queued `focus()` or other scroller-moving work (`am_web_reconciler.mjs:115-118`) does it re-sync `--tk-header-offset` and clear `needsVerify`.
  - Otherwise (e.g. jump `100 -> 104 px` then `focus()` back to `100 px`) `needsVerify` stays `true`.
  - Wave 4 Mode 2 tests: `remainder -> committed jump -> same-direction input -> flush`; final `-3 px` from `2 px` with DOM `scroll` before flush; `scrollend` before a valid `100 -> 101 px` sample (no snap-back); `frameFlush` before an older verifier with later DOM `scroll`; `live()`-dropped sample after rebind; echo-suppressed `100 -> 100.5 px` (settled) and `100 -> 101 px` (repaired) with `scrollend` disabled.
  - More Mode 2 tests: clamped zero-movement wheel before verification; passive `100 -> 101 -> 101.5 px` focus/scroll reveal (freshness defers); ABA `101 -> 102 -> 101 px` (committed `100 px` wins); DPR `1.5` `100.0625 px` termination; isolated float32 jump `2,097,152 -> 2,097,152.0625 px` settled at `Reconciler.publish`; same-patch jump + `focus()` (`100 -> 104 -> 100 px`) keeping `needsVerify`.

### 4.4 Native Control Projection (`AM_VIEW_NATIVE`) and Per-Pipeline Scope

- Adapters register `"touch_kit.caps"` (emitting `(host_native_views_mask, host_code_epoch)` after binding publication), `"touch_kit.slider"` (`<= 256 B` JSON, `"bind_id"` + `"seq"`), `"touch_kit.picker"` (`<= 1,024 B` JSON, `<= 32` opts, `"bind_id"` + `"seq"`).
- Unregistered stock hosts keep `host_native_views_mask = 0` (pure fallbacks); mount exceptions emit `arg0 = -1, arg1_u = kindBit` to clear the bit. Forbidden in `AM_VIEW_LAZY_LIST` `render-row` (`am_layout_leaf_s.als`, aggregate cap `AM_NATIVE_CONFIG_AGG_WIDGET = 8,192 B`).
- Generated SwiftUI (`touch.aot_swift`) and Compose (`touch.aot_kotlin`): `lib/touch/aot_swift_ui.aln:1092` hardcodes `arg1_u = 0` (no `host_code_epoch` or `failed_kind_bit`), so v1 uses pure fallbacks (`kit-slider-stepper` / `kit-picker-sheet`); custom native slots go through the generated `nativeSlot` closure.

## 5. Security and Three-Layer Capability Architecture

### 5.1 Three-Layer Capability Model (Symbolic Constants)

- **Layer 1 (core gate, `am_runtime.c:693-721`):** `p/AM-CAP-TIMER (1)`, `p/AM-CAP-HAPTIC (4)`, `p/AM-CAP-NATIVE (32)`; denial `p/AM-ERR-CAP-DENIED (-23)`.
- **Layer 2 (per-service host allowlist):** default-deny, enforced by the sole dispatcher in `ext/touch_kit/{web,ios,android}` (raw `make-effect 6 ...` -> `p/AM-ERR-POLICY-DENIED (-25)`; queued revocation -> zero side effects + single `-25`; post-restart callbacks dropped via `active_instance_id`).
- **Layer 3 (advisory `KitCapSet`):** `KIT_CAP_NONE = 0`, `KIT_CAP_HAPTIC = 1` [req `4`], `KIT_CAP_SHARE = 2`, `KIT_CAP_CLIPBOARD = 4`, `KIT_CAP_OPEN_URL = 8`, `KIT_CAP_SECURE_STORE = 16`, `KIT_CAP_NOTIFY = 32` [all req `32`], `KIT_CAP_DEEP_LINK = 128` [req `0`].

### 5.2 Exact Core-Compatible Wire Schemas and Secret Boundaries

Every `device-*` builder checks post-escape JSON `<= AM_NATIVE_EFF_BODY_MAX (8,192 B)`, returning `DeviceErr(PayloadTooLarge)` BEFORE emitting. NUL rejected everywhere; single-line fields reject `< 0x20` and `0x7F`; multiline fields escape `\n`, `\r`, `\t`, `"`, `\` and reject other `< 0x20`; absent optional fields are omitted.

- **`native.share`** (`am_native_service.als`): optional `"title"` (`<= 120 B` std / `<= 64 B` `MIR-Mob`), `"text"` (`<= 1,024 B` / `<= 256 B`), `"url"` (omitted if empty; `<= 2,048 B` / `<= 256 B`, `kit-https-url-valid?`); at least one of `"text"`/`"url"`.
- **`native.clipboard`** (`am_native_service.als`): **ONLY** `"text"` (`{"text":"..."}`, NO `"action"`), `1..7800 B` std / `1..256 B` `MIR-Mob`, post-escape `<= 8,192 B` / `<= 256 B`. **`native.open_url`** (`am_native_service.als`): **ONLY** `"url"` (`<= 2,048 B` / `<= 256 B`, `kit-https-url-valid?`).
- **`touch_kit.notify`**: `{"title":"...","body":"...","delay_s":"..."}` (`title <= 96 B` std / `<= 64 B` `MIR-Mob`, `body <= 256 B`, `delay_s` ASCII `"0".."86400"`).
- **`touch_kit.secure_store`** (v1 write-only / existence-checked opaque-handle vault): `{"op":"set|exists|delete","key":"[A-Za-z0-9._-]{1,64}","val":"<= 2048 B std / <= 256 B MIR-Mob"}`; Keychain (iOS), EncryptedSharedPreferences/Keystore (Android), ephemeral in-memory `Map` (Web). Zero secret plaintext in vault replies or `AMST v1` snapshots derived from them; disclosed: `kit-text-field` input transits `State`/`DevTape`, and `"set"` transits AMEF + host copies until freed.

## 6. Local Data and `O(1)` Indexed Outbox (`touch_kit.data` Pure Core + Effectful Shell)

1. **Pure core (`lib/touch_kit/data.aln`, `--strict-types --caps none`, imports only `db.types` and `db.store`):**
   - `QueryState` tracks `(store_id, query_id, req_seq, req_active, last_applied_tx_seq, status, data, error)` with one-shot terminal consumption and reload recovery (no subscription daemon).
   - `OutboxState`: `pending_by_id` map (`O(1)` lookup and keyed removal on ack), `pending_order` queue (`O(k)` drain, `max_pending = 256`), `acked_dedup` map + FIFO `acked_order` (`max_dedup_history = 1,024`, `O(1)` eviction). Dedups pending ops + last `1,024` acked `client_op_id`s; older retries rely on server idempotency on `client_op_id`. Outbox + sync-cursor writes stage into one pure `db.store/DbTxn`.
2. **Effectful shell (`examples/touch_kit_showcase/data_demo.aln`, Linux/desktop, `--caps fs,try`):** imports `touch_kit.data` + `db.storage` and commits via `disk-db-exec-txn-checked` / `disk-db-commit-si-checked` in **`DurableTier2Sync`** (`lib/db/storage.aln:25-29,567-622,685-725`; WAL append + `fdatasync` cost is separate from `O(1)` lookup).
   - Publishes the new `OutboxState` and acks the mutation ONLY on **`DiskTxnOk`** (after `fdatasync`). On **`DiskTxnErr`** it ALWAYS adopts the returned handle: an uncertain WAL sync failure (`dtx-fence-err`, `lib/db/storage.aln:100-104,616-622`) returns a **fenced** `fenced-ddb`, so later writes fail closed before recovery without overwriting the uncertain WAL offset (`storage.aln:651-664`); an ordinary rejection (`dtx-err`, `storage.aln:685-699,713-721`) returns a usable unfenced handle.
   - Wave 3 tests the pure `--caps none` boundary separately from the `--caps fs,try` shell, incl. an ordinary rejection and a post-WAL-write sync failure followed by a second write that must produce zero WAL writes before recovery.

## 7. Formal Verification Plan (Zero-Drift `alien-lean`, Registered in `run_verify.aln`)

### 7.1 Zero-Drift Registration in `bench/verify/run_verify.aln` and `Makefile`

- Extraction input `lib/touch/proto_ids.aln,lib/touch_kit/kernel.aln` -> `bench/verify/touch_kit/TouchKitExtracted.lean`, proved in `bench/verify/touch_kit/TouchKitExtractedProof.lean` (22 public / 101 total theorems, `0 sorry`, `0 axiom`), frozen contract `bench/verify/touch_kit/TouchKitExtractedContract.txt`.
- **18 roots:** `blend-rgba-over`, `srgb-chan-lin-q16`, `wcag-lum-q16`, `wcag-contrast-q8`, `present-id-valid?`, `present-can-push?`, `present-pop-depth`, `present-pop-to-root-depth`, `collapse-step`, `collapse-rebound`, `collapse-sync-jump`, `collapse-expand-explicit`, `deep-link-parse-pos-id`, `kit-cap-allowed?`, `slider-snap-q4`, `grid-row-count`, `page-can-consume?`, `page-consume-terminal`.
- **Wave 1 registration in `bench/verify/run_verify.aln`:**
  1. Add `rv-touch-kit-extraction` with the 18 roots so `TouchKitExtracted.lean` is regenerated via `./build/alien-lean` and any byte drift fails closed.
  2. Register `"TouchKitExtractedProof.lean"` -> `"bench/verify/touch_kit/TouchKitExtractedContract.txt"` in the frozen statement-contract table (`run_verify.aln:10698-10712`), the import `TouchKitExtracted` in `--verify-acr-file` preparation (`run_verify.aln:12240-12283`), and all 22 theorem names for `#print axioms`.
  3. Wire `verify-touch-kit` into `Makefile` under BOTH `verify-touch` and `verify-domains`, with negative checks that the gate fails closed on (a) stale extraction, (b) a removed theorem, (c) a weakened statement.

### 7.2 Mandatory Theorem Suites (22 Mechanized Theorems)

- **`TK-SCROLL-1..8`:** `collapse_single_consumer_exclusive`, `collapse_exact_conservation` (`AM_I_MOB_MIN` and `2^40`), `collapse_bounds_preserved`, `collapse_downward_header_first`, `collapse_downward_feed_after_collapsed`, `collapse_upward_never_resurfaces_mid_feed`, `collapse_upward_top_resurfaces_header`, `collapse_sign_monotone`.
- **`TK-NAV-1..6`:** `present_depth_bounded` (`[0, 8]`), `present_screen_id_u32_valid` (`1..4294967295`), `present_no_dup_and_z_order_safe` (no duplicates, nothing above `SHEET`/`ALERT`), `present_pop_event_converges` (`min(depth, clamp(host, 0, 7))`), `present_pop_to_root_depth_zero` (`== 0`), `deep_link_pos_id_no_overflow`.
- **`TK-CAP-1..3`:** `kit_cap_zero_denies_required`, `kit_cap_exact_subset`, `kit_cap_attenuation_monotone`.
- **`TK-CTRL-1..5`:** `slider_snap_bounds_and_endpoints`; `slider_snap_nearest_tick_optimal` (all intervals incl. `(last_tick, hi]`, round-half-up ties, idempotent, monotone); `wcag_contrast_exact_formula`; `grid_row_count_exact`; `pagination_one_shot_consumption` (`page-consume-terminal` sets `next_req_active = false` on acceptance).
- `tk_ctrl_3_wcag_contrast_exact_formula` certifies all 256 sRGB LUT entries in Init-only Lean 4 with exact integers (`c <= 10` linear `6425*c/323`; `c >= 11` 5th/12th-power inequality `((40*c+561)/10761)^(12/5)`) via kernel `decide` (zero reals, zero `Lean.ofReduceBool`).
  - It proves `wcagChanFloor` non-vacuous via discrete IVT, discharges the `+/-1.5 Q16` luminance premise inside the public contract, and proves `< 4 Q8` error from the exact WCAG 2.1 transfer function, plus range `[256, 5376]`, symmetry, `contrast(c,c)==256`, `contrast(black,white)==5376` (`AUD-SOL-R1-15`).

## 8. Zero-Bloat Verification and Performance Methodology

### 8.1 Automated Zero-Bloat Gate (`tests/touch_kit/test_zero_bloat.aln`)

- Before/after matrix (pre-strip manifests + stripped SHA-256): `examples/hello_pure.aln`, `examples/touch/counter.aln` and `examples/touch/pulse_feed.aln` (`AMBC`, `aot_wasm32`, `aot_swift`, `aot_kotlin`, `aot_arm64`), all 16 `make tools` binaries (`Makefile:475`); asserts `0` `lib/touch_kit/*` inputs and `before_sha256 == after_sha256` (`delta == 0 B`).
- Kit LOC gate: `<= 3,440 LOC` over the 19 core files, separate caps for the 2 add-on files (`<= 600` and `<= 170`), `<= 600 LOC/file`, `<= 120 LOC/fn`, plus `make check-perf-guard` and `./build/alien-test --only 0`.
- Web sizes reported separately (demo assets excluded): app `.aot.wasm` ladder (theme-only `<= 8 KiB`/`4 KiB`, nav+forms+list `<= 28 KiB`/`12 KiB`, showcase `<= 48 KiB`/`18 KiB`); core runtime/loader (`boot.mjs`, split `touch/web/*.mjs`, `alien_touch_core.wasm`); opt-in `ext/touch_kit/web/` (Section 2.4 budgets; measured core **29,320 B** raw (**28,064 B** JS + **1,256 B** CSS) / **10,211 B** gz9 (**9,688 B** + **523 B**), scroll **10,183 B** raw / **2,773 B** gz9).

### 8.2 Pinned Performance and Hot-Reload Methodology

- **`AMDP v1` fixture (`bench/touch/bench_inc_iteration.aln`):** `examples/touch_kit_showcase/app.aln` + all 8 `lib/touch_kit/mob/tk_*.aln` on **`AM_SLAB_FEED`**; pinned edit of the header literal in `showcase-header-view` (`"TouchKit"` -> `"TouchKit Live"`), preserving `AM_MOD_SCHEMA_HASH` and signatures (`INC-MODE-FAST`).
  - Reports sample counts for `INC-MODE-NOOP`, `INC-MODE-FAST`, `INC-MODE-FULL`, `INC-MODE-SCHEMA` (`inc_compile.aln:13-27`), rejected applies, cold restarts (target `0`). Native x86-64 `INC-MODE-FAST` compiler median `< 2.0 ms`; host apply, save-to-visible, and in-browser Wasm32 compiler (~28 ms baseline) reported separately.
- Linux x86-64: `< 0.1 ms` p99 pure kernel turn; `< 1.0 ms` p99 1,000-item virtualized frame turn. Portrait Mobile Safari on a macOS / Apple Silicon iOS Simulator via `xcrun simctl` (`[SKIP]` when no runtime is reachable).

## 9. Pure-Alien Dogfood Showcase (`examples/touch_kit_showcase/`)

- **`MIR-Mob` showcase (all 8 modules):** Tab 1: 1,000-item 2-col `kit-virtual-grid`, Mode 1 + Mode 2 `CollapseHeaderState` + `Expand`, one-shot pagination, `kit-avatar`/`kit-async-image`/`kit-zoomable-image`, `ThemeTokens`. Tab 2: `kit-text-field`, `kit-toggle`, `kit-chip`, `touch_kit.caps`-negotiated `kit-slider`/`kit-picker`, `kit-sheet-entry` `{0,1,2}`, `kit-dialog-entry`, `ToastQueue` / `tk-ticker` + reload recovery.
  - Tab 3: `KitCapSet` + host `-25` denial, `device-haptic`, `device-clipboard-write`, `device-share`, `device-open-url`, Web vault `touch_kit.secure_store` `set`/`exists`/`delete`, `match-deep-link`. Web targets: `build_web.aln` (`aot_wasm32` -> `dist/aot/`) and `build_dev_web.aln` (Dev `AMBC` + `AMDP v1` -> `dist/dev/`).
- **Persistence shell (`examples/touch_kit_showcase/data_demo.aln`, `--caps fs,try`):** pure `touch_kit.data` (`--caps none`) + `db.storage` `DurableTier2Sync` `DiskTxnOk` commit and crash recovery.
- **Showcase GIF (`settle by spike or test in wave 4`, per `AGENTS.md:140`):** `docs/assets/touch-kit-showcase.gif` from `examples/touch_kit_showcase/render_showcase_gif.aln --check` (GIF89a magic, frame count, size cap, dimensions, freshness signature, visual inspection), embedded in the `README.md` overview link, the `README.md` AlienTouch section, and `docs/touch-kit.md`, plus `xcrun simctl` portrait capture.
  - `render_showcase_gif.aln` uses one-reader import discovery (`touch.fe_sexpr/parse-source-forms`, tracking inline `(module <name> ...)` and nested imports; `AUD-SOL-R1-20`, `AUD-SOL-R6-2`); Web Dev double-cold-mount recovers via `"Retry Base Boot"` (`AUD-SOL-R5-2`).

## 10. Phased Implementation Wave Plan and Test Wiring

- **Wave 0:** unanimous 3-LLM review (`0C/0H/0M` core); land `docs/designs/touch/alien-touch-kit-design.md` + `docs/README.md` link on `origin/main`.
- **Wave 1:** `lib/touch_kit/{kernel,theme,icons}.aln`, `lib/touch_kit/mob/tk_{theme,icons}.aln` (`--strict-types --caps none`); Section 7.1 registration (18 roots, 22 theorems, contract) and `verify-touch-kit` wiring with negative checks; cross-check constants vs `touch.proto_ids` + `am_protocol.h`, 27 `IconId`s, 11 `chrome:*` roles, slider counterexamples, WCAG `< 4 Q8`.
- **Wave 2:** `lib/touch_kit/{nav,sheet,forms,list,media,bundle}.aln`, `lib/touch_kit/mob/tk_{nav,sheet,forms,list,media}.aln` (`--caps none`).
  - Tests: `test_nav_collapse.aln` (`I_MOB_MIN`, `2^40` rebase, z-order, `SHEET -> ALERT`, `pop-to-root == 0`, push-then-stale-pop, allocator exhaustion); `test_forms_list.aln` (`vnode-shape-bad?` on `kit-text-field`, 1,000-item 2-col grid, one-shot pagination, Mode A + Mode B `tk-ticker` reload + queued-tap-before-probe); `test_bundle_admission.aln` (`CAPS`, `#!`, `<Ctor>`/`<Ctor>-p`/`make-<T>` re-checked on app edit).
- **Wave 3:** `lib/touch_kit/{device,data}.aln` (`--caps none`), `lib/touch_kit/mob/tk_device.aln`, `examples/touch_kit_showcase/data_demo.aln` (`--caps fs,try`).
  - Tests: `test_device_caps.aln` (shared raw-effect corpus, real `am_runtime.c` `-23`, `AM_SLAB_FEED` `< 256 KiB` composed-turn fuel/work/arena); `test_data_outbox.aln` (pure transitions vs `--caps fs,try` `DurableTier2Sync` `DiskTxnOk` + sync-failure-after-WAL-write, `n = 100/1000/5000` `O(1)` scaling, retry after 1,024-eviction); `test_parity.aln` (incl. the 24 shared host-policy URIs).
- **Wave 4:** `ext/touch_kit/{web,ios,android}/`, `examples/touch_kit_showcase/` (AOT Web, Dev `AMDP v1` Web, `render_showcase_gif.aln`), `tests/touch_kit/test_zero_bloat.aln`, `tests/touch_kit/run_touch_kit_tests.aln` in `Makefile` (`test-touch-kit` + `test-touch`).
  - Run all Section 4.2 Wave 4 tests, Mode 2 JS mirror parity, `xcrun simctl` Mobile Safari verification, `render_showcase_gif.aln --check`, `docs/touch-kit.md` and dual `README.md` embeds.
  - Gates: `alien-fmt --check`, `sync-doc-links --check`, `check-test-hygiene`, `make check-perf-guard`, `examples/web/starter_api.aln --acr`, `STRICT_IP_HITS=0`, unanimous 3-LLM code audit (`0C/0H/0M`), land on `origin/main`.

## 11. Design Review Changelog (Round 14 Dispositions and Post-Implementation Reviewed Amendments)

- `TK-SOL-R14-1` (last Round 14 MEDIUM, resolved in Draft v15): the per-`setScroll` readback and same-patch `focus()` guard in `Reconciler.publish` (Section 4.3), with its Wave 4 test.
- Post-implementation audit amendments, folded into the sections above:
  - `AUD-OPUS-R2-5`, `AUD-SOL-R1-17`: the Web adapter budget moved from a combined `14 KiB` raw / `4.5 KiB` gz9 target to the split readable-ESM budgets of Section 2.4 (measurements in Section 8.1), keeping Mode 2 opt-in (`0 B` for non-users) and avoiding hand-minification.
  - `AUD-OPUS-R2-3`: per-module caps rebalanced within the unchanged `<= 3,440 LOC` kit cap (Section 2.4) for the precompiled `DeepLinkRouter` / `TkRouteTable`, `pvec`-backed `FeedState`, zero-allocation `MIR-Mob` classifiers, `O(n log k)` pairwise JSON chunk joiners, and docblocks.
  - `AUD-OPUS-R3-1`, `AUD-OPUS-R5-1`, `AUD-OPUS-R5-2`, `AUD-SOL-R1-12`, `AUD-SOL-R1-13`, `AUD-SOL-R6-2`: tightened `tk_device.aln` caps, precompiled `TkRouteTable` (`640 B` ceiling, parity with `nav.aln/DeepLinkRouter`), fuel rules (Section 3.2.3), Android reload+ingress barrier (Section 4.2), shared DNS host policy (Section 2.3).
  - `AUD-SOL-R1-15`: exact-integer WCAG LUT certification of `TK-CTRL-3` (Section 7.2).

### Post-Implementation Reviewed Amendments (3-LLM Audit Dispositions)

Recorded in the list above; normative values live in Sections 2.4, 3.2.3, 4.2, 7.2, and 8.1.
