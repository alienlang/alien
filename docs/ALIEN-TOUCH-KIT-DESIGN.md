# AlienTouch Kit (`touch_kit`): Opt-In Batteries-Included UI and App Services Architecture

- **Status:** Approved (Unanimous 3/3 Frontier-LLM Design Review Gate passed at Round 15: Gemini 4 Neon `APPROVE 0C/0H/0M/0L`, Claude Opus 5.5 `APPROVE 0C/0H/0M/0L`, GPT-6.2 Sol `APPROVE 0C/0H/0M/0L`; ready for Wave 1 implementation)
- **Target Repository:** `github.com/alienlang/alien` (Pure-OSS, zero proprietary references)
- **Primary Modules:** `lib/touch_kit/*.aln` (standard Alien), `lib/touch_kit/mob/*.aln` (`MIR-Mob` fragments), `ext/touch_kit/{web,ios,android}/` (opt-in companion host adapters), `examples/touch_kit_showcase/`
- **Related Docs:** [TOUCH.md](TOUCH.md), [TOUCH-QUICKSTART.md](TOUCH-QUICKSTART.md), [TOUCH-NATIVE-CODEGEN.md](TOUCH-NATIVE-CODEGEN.md), [ALIEN-TOUCH-NATIVE-CODEGEN-DESIGN.md](ALIEN-TOUCH-NATIVE-CODEGEN-DESIGN.md), [DESIGN-REVIEW.md](DESIGN-REVIEW.md)

---

## 1. Executive Summary and Non-Negotiable Principles

### 1.1 Problem Statement

Core AlienTouch (`lib/touch/`, `ext/touch/`) ships a lean, verified mobile runtime: 13 `AM_VIEW_*` view kinds, 15 `AMBP v1` patch opcodes (`0x01..0x0F`), 3 `AM_PRES_*` presentation kinds (`AM_PRES_NAV = 1`, `AM_PRES_SHEET = 2`, `AM_PRES_ALERT = 3`), 6 `AM_EFF_*` effect kinds (`1..6`: `TIMER`, `LOG`, `HAPTIC`, `HTTP`, `STORAGE`, `NATIVE`), deterministic `Q4` flexbox layout, `AMST v1` state snapshots, `AMDP v1` incremental bytecode hot reload, and zero-runtime Swift/Kotlin native codegen. That core intentionally provides raw protocol primitives (`v-box`, `v-text`, `v-button`, `v-lazy-list`, `v-text-field`, `v-native`, `make-effect`) rather than higher-level application UI patterns.

Every real mobile application still needs recurring UI and service building blocks: semantic design tokens (light/dark surfaces, spacing, typography, WCAG contrast), cross-platform vector iconography, a unified navigation/sheet/dialog presentation stack, a single-consumer collapsing header/scroll controller, validated form controls, virtualized paginated lists/grids, safe media containers, capability-gated device services, and reactive local storage / indexed offline-outbox helpers.

**AlienTouch Kit (`touch_kit`)** provides these building blocks as a strictly opt-in, pay-for-what-you-import layer built completely on top of unmodified core AlienTouch.

### 1.2 Hard Architectural Guarantees

1. **Zero Core Bloat (Byte-Exact `0 B` Impact on Gated Non-Importing Matrix):**
   - Strictly `0` edits to `src/`, `lib/touch/`, and `ext/touch/` (only `Makefile` and `bench/verify/run_verify.aln` receive test/proof-gate registration wiring).
   - Across the exact non-importing target matrix gated in Section 8.1 (`examples/hello_pure.aln`, `examples/touch/counter.aln`, `examples/touch/pulse_feed.aln` across `AMBC`, `aot_wasm32`, `aot_swift`, `aot_kotlin`, and `aot_arm64`, plus all 16 `make tools` binaries), adding `touch_kit` produces **0** `lib/touch_kit/*` compile inputs in pre-strip manifests and **byte-exact identical stripped outputs** (`before_sha256 == after_sha256`, `delta == 0 B`).
   - Zero `make check-perf-guard` budget raises. `bench/perf_guard/budgets.json` sets `size.lib.loc` to `1,674,024` with `tolerance_bp.size = 200` (2% ceiling `1,707,504`); current `lib/**/*.aln` measures `1,694,458` LOC (~1.22% over baseline, leaving `13,046` LOC of shared repository tolerance band). All 19 files under `lib/touch_kit/**/*.aln` combined are strictly capped at `<= 3,440 LOC` (`<= 3,500 LOC` hard kit ceiling, ~26% of the remaining shared band), `<= 600 LOC/file`, and `<= 120 LOC/function`, enforced by an automated kit gate in addition to `make check-perf-guard`.

2. **Pay-For-What-You-Import Modularity (Per Pipeline):**
   - **Standard Alien pipeline** (`lib/touch_kit/*.aln`, ALL 11 modules strictly `--strict-types --caps none`): independent leaf/near-leaf packages over `touch.proto_ids` and `touch_kit.kernel` with no umbrella import and zero file/network I/O capabilities.
   - **`MIR-Mob` pipeline** (`lib/touch_kit/mob/*.aln`): apps compose ONLY the specific `tk_*.aln` fragments they need via `touch_kit.bundle` into `inc-compile-modules`, `touch.aot_wasm32`, `touch.aot_swift`, or `touch.aot_kotlin`. Unused fragments never enter parsing, bytecode emission, `.aot.wasm`, Swift, or Kotlin outputs.

3. **True Native Widget Projection with Separate Companion Host Adapters:**
   - Zero custom canvas widget drawing. Every component projects through existing `AM_VIEW_*` kinds, `AM_PRES_*` presentation stacks, the 11 verified `chrome:*` role tokens, and `AM_VIEW_NATIVE` slots.
   - Host capabilities not shipped by unmodified stock `ext/touch/` live in a strictly opt-in, separately budgeted **Companion Host Adapter Layer** under **`ext/touch_kit/{web,ios,android}/`**. Apps that do not import `ext/touch_kit/` pay `0 B` of host adapter code.

4. **Two Explicit Web Targets (AOT Release vs Dev `AMDP v1`):**
   - Production Wasm32 releases use `touch.aot_wasm32` (`-DAM_WASM_AOT_ONLY`, zero VM/compiler code).
   - Live `AMDP v1` hot reload uses the Dev `AMBC` VM (`alien_touch_vm_dev.wasm` on Web or `am_reload` on native hosts).

5. **Zero-Drift Mechanized Lean 4 Verification (Registered in `run_verify.aln`):**
   - All 18 verified scalar roots live in one pure leaf module `lib/touch_kit/kernel.aln` imported directly by shipped `lib/touch_kit/*.aln` modules (zero shadow model). `alien-lean` extracts `lib/touch/proto_ids.aln,lib/touch_kit/kernel.aln` directly to Lean 4 (compatible with `run_verify.aln`'s Lean 4.36.0 verifier grammar and verified on the active host `Lean 4.37.1` toolchain), registered directly inside `bench/verify/run_verify.aln` for mandatory fresh extraction comparison, frozen statement-contract checking, and axiom auditing. `lib/touch_kit/mob/*.aln` mirrors the exact same kernels locked by normalized cross-pipeline differential + boundary fuzz tests (explicitly documented as differential testing, not a separate Lean extraction of `mob/*.aln`).

### 1.3 Non-Goals

- No edits to `src/`, `lib/touch/`, or `ext/touch/`.
- No custom canvas/Skia/WebGL widget kit or CSS-engine re-implementation.
- No bundled icon fonts, raster asset packs, or third-party runtime dependencies in `lib/touch_kit/`.
- No photo/camera picker (`touch_kit.media_picker`) in v1 (deferred to post-v1).
- No host-side subscription daemon in `touch_kit.data`, and no `!fs`/`!try` effects inside `lib/touch_kit/*.aln` (file WAL durability lives strictly in the imperative Linux/desktop shell `examples/touch_kit_showcase/data_demo.aln`).

---

## 2. Module Topology, Pipeline Matrix, and LOC Budget

### 2.1 Strict Dependency DAG

`lib/touch_kit/` forms an acyclic DAG with zero circular imports and zero umbrella module:

- **Layer 0 (Protocol & Verified Kernel):**
  - `touch.proto_ids` (all protocol constants referenced symbolically; never hand-numbered in kit code)
  - `touch_kit.kernel` (`lib/touch_kit/kernel.aln`, imports ONLY `touch.proto_ids`; zero macros; single source of truth for all 18 Lean 4 extracted roots)
- **Layer 1 (Pure Style and Icon Leaf Modules):**
  - `touch_kit.theme` (imports `touch.proto_ids`, `touch.ui`, `touch_kit.kernel`)
  - `touch_kit.icons` (imports `touch.proto_ids`, `touch.ui`)
- **Layer 2 (Independent Component and Service Modules):**
  - `touch_kit.nav` (imports `touch.proto_ids`, `touch.ui`, `touch_kit.kernel`, `touch_kit.theme`, `touch_kit.icons`)
  - `touch_kit.sheet` (imports `touch.proto_ids`, `touch.ui`, `touch_kit.kernel`, `touch_kit.theme`, `touch_kit.icons`, `touch_kit.nav`)
  - `touch_kit.forms` (imports `touch.proto_ids`, `touch.ui`, `touch_kit.kernel`, `touch_kit.theme`, `touch_kit.icons`)
  - `touch_kit.list` (imports `touch.proto_ids`, `touch.ui`, `touch_kit.kernel`, `touch_kit.theme`)
  - `touch_kit.media` (imports `touch.proto_ids`, `touch.ui`, `touch_kit.kernel`, `touch_kit.theme`, `touch_kit.icons`)
  - `touch_kit.device` (imports `touch.proto_ids`, `touch.ui`, `touch_kit.kernel`; zero dependency on `touch_kit.media`)
  - `touch_kit.data` (standard-pipeline-only, strictly pure `--caps none`; imports `touch.proto_ids`, `touch.bridges`, `touch_kit.kernel`, `db.types`, `db.store` with NO `db.storage` import!)
- **Layer 3 (Build/Composition Helper):**
  - `touch_kit.bundle` (standard-pipeline-only, `--caps none`; imports `touch.proto_ids`, `touch.fe_sexpr`, `touch.inc_compile`)

### 2.2 Per-Pipeline Surface Inventory

- **Standard Alien Pipeline (`lib/touch_kit/*.aln`, ALL 11 modules strictly `--strict-types --caps none`):**
  - Ships all 11 pure modules (`kernel`, `theme`, `icons`, `nav`, `sheet`, `forms`, `list`, `media`, `device`, `data`, `bundle`).
  - Full arbitrary multi-byte UTF-8 JSON escaping up to `AM_NATIVE_EFF_BODY_MAX (8,192 B)` via `!strbuf` and `byte`, plus pure `db.store` `DbTxn` staging and `O(1)` indexed outbox transitions in `touch_kit.data`.
  - Thin effectful persistence shell (`examples/touch_kit_showcase/data_demo.aln`, explicitly declaring `--caps fs,try` for the Linux/desktop target) drives durable WAL commits via `db.storage` (`DurableTier2Sync`).
- **`MIR-Mob` Pipeline (`lib/touch_kit/mob/*.aln`, composed via `touch_kit.bundle`):**
  - Ships 8 opt-in fragments: `tk_theme`, `tk_icons`, `tk_nav`, `tk_sheet`, `tk_forms`, `tk_list`, `tk_media`, `tk_device`.
  - Excludes `touch_kit.data` and `touch_kit.bundle`.
  - Obeys `MIR-Mob`'s 6-op string ISA (`str-byte-len`, `str-codepoints`, `str-eq`, `str-cat`, `str-slice-bytes`, `int->str`), `AM_MAX_FUEL_INSTR (500,000)`, `AM_MAX_WORK_UNITS (1,000,000)`, and the pinned `AM_SLAB_FEED` (`256 KiB`) frame arena tier (Section 3.2.3).

### 2.3 Detailed Module Specifications

#### `touch_kit.kernel` (`lib/touch_kit/kernel.aln`)
All 18 extracted Lean 4 roots live directly here and are called by shipped `lib/touch_kit/*.aln` modules:

- **Derived Kernel Bounds:** `tk-lazy-scroll-max-q4 = (* p/AM-MAX-LAZY-TOTAL p/AM-LAZY-ITEM-H-MAX)` (`= 2^40`, matching `am_codec.c:168` directly from `touch.proto_ids`).
- **Color and WCAG Contrast (Exact Integer Specification + Proved Error Bound):**
  - `blend-rgba-over(fg, bg)`: Porter-Duff source-over compositing for translucent foregrounds over opaque backgrounds.
  - `srgb-chan-lin-q16(c)`: 256-entry integer LUT `round(lin(c / 255.0) * 65535)` (`lut[0] = 0`, `lut[255] = 65535`, max error `< 1e-5`).
  - `wcag-lum-q16(rgb)`: `(2126 * lin_r + 7152 * lin_g + 722 * lin_b) / 10000` (range `[0, 65535]`, `L(black) = 0`, `L(white) = 65535`).
  - `wcag-contrast-q8(rgba_a, rgba_b)`: opaque RGB channels only (`alpha == 255`; returns `0` on non-opaque inputs; composite translucent colors via `blend-rgba-over` first). Computes:
    `contrast_q8 = (256 * (20 * max(L_a, L_b) + 65535)) / (20 * min(L_a, L_b) + 65535)`
    yielding exact `256` (`1.0x`) for identical colors, exact `5376` (`21.0x`) for `(0x000000FF, 0xFFFFFFFF)`, and guaranteed absolute error `<= 4 Q8` (`< 3.58 Q8` analytical worst case against IEEE-754 WCAG 2.1). Shipped theme pairs enforce `>= 1168 Q8` (AA `4.5:1`) and `>= 1808 Q8` (AAA `7.0:1`).
- **Unified Presentation Stack (Canonical Z-Order Safe Across Stock Renderers):**
  - `present-id-valid?(sid)` (`1 <= sid <= 4294967295`).
  - `present-can-push?(depth, top_kind, new_kind, has_dup)`: enforces `depth < 8`, `!has_dup`, AND canonical z-order (`top_kind == 0` or `top_kind == AM_PRES_NAV` -> admits `NAV`, `SHEET`, or `ALERT`; if `top_kind == AM_PRES_SHEET` or `top_kind == AM_PRES_ALERT`, rejects pushing another entry above it so an `ALERT` or `NAV` never renders underneath a UIKit `UISheetPresentationController` or Android `Dialog`).
  - `present-pop-depth(depth, host_resulting_depth)` (`min(depth, clamp(host_resulting_depth, 0, 7))`), and `present-pop-to-root-depth(depth)` (returns `0`, matching `ViewTree.root`).
- **Single-Consumer Collapsing Header:** `collapse-step`, `collapse-rebound`, `collapse-sync-jump`, `collapse-expand-explicit`, `collapse-from-scroll-y` (Section 4.3).
- **Deep-Link Checked Decimal Parser:** `deep-link-parse-pos-id` (`1..18` ASCII digits, no leading zero, checked `acc <= (AM_I_MOB_MAX - d) / 10`, guaranteed `1 <= id <= AM_I_MOB_MAX`).
- **Shared URL/URI Syntax Validators:** `kit-https-url-valid?` (`am_native_service_val.h:45-98`) and `kit-image-uri-valid?` (lowercase `bundle://[a-z0-9_]{1,64}` OR query-free, fragment-free, dot-segment-free `https://`).
- **Cooperative Capability Guard:** `kit-cap-allowed?(am_mask, kit_mask, req_am, req_kit)`.
- **Exact Nearest-Tick Slider Quantization (`slider-snap-q4(val, lo, hi, step)`):**
  - Checks `-AM_Q4_COORD_MAX <= lo <= hi <= AM_Q4_COORD_MAX` and `1 <= step <= AM_Q4_COORD_MAX` BEFORE computing `hi - lo`.
  - Clamps `val` into `[lo, hi]`. Let `last_tick = lo + ((hi - lo) / step) * step`.
  - If `clamped <= last_tick`: `rem = (clamped - lo) % step`, `base = clamped - rem`; return `(if (>= (* rem 2) step) (+ base step) base)`.
  - Else (`last_tick < clamped <= hi`): return `(if (>= (- clamped last_tick) (- hi clamped)) hi last_tick)`.
- **Virtualization and One-Shot Pagination:** `grid-row-count(total_items, cols)`, `list-window-clamp(total_rows, max_window)`, `page-can-consume?`, and `page-consume-terminal` (returns `(accepted: bool, next_req_active: bool)` clearing `req_active` to `false` on terminal acceptance).

#### `touch_kit.theme` (`lib/touch_kit/theme.aln`) & `touch_kit.icons` (`lib/touch_kit/icons.aln`)
- `ThemeTokens`: `theme-light` (`>= 1168 Q8`), `theme-dark` (`>= 1168 Q8`), `theme-high-contrast-light` (`>= 1808 Q8`), `theme-high-contrast-dark` (`>= 1808 Q8`), using ONLY the 11 verified `chrome:*` roles (`kit-divider` and `kit-badge` are plain styled `AM_VIEW_BOX` with no `chrome:*` role).
- `IconId`: exact 27 icons in `AMUIKitHostChrome.h:33-67` and `ext/touch/android/sdk/res/drawable/`:
  - **Tier A (16 icons on BOTH iOS & Android SDK):** `albums`, `bookmark`, `camera`, `expand`, `feed`, `heart`, `heart.fill`, `moon`, `pin`, `refresh`, `share`, `sparkles`, `studio`, `sun`, `verified`, `worlds`.
  - **Tier B (11 icons on iOS; backed by `ext/touch_kit/{android,web}`):** `add`, `albums.fill`, `bell`, `bookmark.fill`, `comment`, `home`, `home.fill`, `more`, `search`, `send`, `worlds.fill`.

#### `touch_kit.nav` (`lib/touch_kit/nav.aln`)
- **Unified `PresentStack` (Symbolic Constants + Stock-Safe Z-Order + Serialized Pops):**
  - `PresentEntry`: `screen_id` (`1..4294967295`), `pres_kind` (`p/AM-PRES-NAV = 1`, `p/AM-PRES-SHEET = 2`, `p/AM-PRES-ALERT = 3`), `route_tag`, `param_id`, `title`, `sheet_detent` (`p/AM-SHEET-DETENT-LARGE = 0`, `p/AM-SHEET-DETENT-MEDIUM = 1`, `p/AM-SHEET-DETENT-MEDIUM-AND-LARGE = 2`).
  - `PresentStack`: `entries` (combined depth `0..8`), `next_screen_id` (monotonic allocator failing closed with `PresentIdExhausted` above `4294967295`), `stack_rev`.
  - Operations: `present-init`, `present-push-nav`, `present-push-sheet`, `present-push-alert`, `present-pop-by-id(stack, expected_screen_id)` (for ALL kit-owned back/close/dismiss buttons bound via **`p/AM-EV-TAP` (`AM_EV_TAP = 2`)**; pops ONLY when top matches `expected_screen_id`), `present-replace-top` (atomically replaces top entry with a fresh `screen_id`, supporting `SHEET -> ALERT` replacement), `present-pop-to-root` (empties stack to **depth `0`**, returning to `ViewTree.root`), and `present-handle-pop-event(stack, host_resulting_depth)` (`depth' = min(depth, clamp(host_resulting_depth, 0, 7))`).
  - **Serialized Native Pop Invariant (All Real Stock Ingress Points Covered):** Companion host adapters intercept EVERY actual stock native dismissal route BEFORE stock origin-less handlers run (Section 4.2: Web capture-phase `Escape` [`am_web_reconciler.mjs:215-221`], scrim clicks using `data-am-screen-id`, AND browser Back / `window.popstate` [`am_web_host.mjs:17,209-211`, `ModalHistory`]; iOS `presentationController.delegate` AND `dismissPresentation:` [`AMUIKitHost.m:2242-2251`]; Android `DialogInterface.OnKeyListener` [`AndroidViewModalPresenter.java:318-336`], Activity Back [`AndroidViewModalPresenter.java:104-117`], AND scrim clicks), capture the dismissing layer's `originScreenId` BEFORE flushing prior queued events, revalidate `originScreenId === committedTopScreenId` after earlier commits settle, and dispatch `AM_EV_NAV_POP` in its own singleton single-event turn!
  - **Explicit v1 Presentation Limitations:** Because stock iOS/Android sheets present in a separate controller/dialog window, v1 forbids pushing `NAV`, `SHEET`, or `ALERT` above an active `SHEET` or `ALERT` (`present-replace-top` dismisses the sheet when transitioning `SHEET -> ALERT`). Multi-step flows inside a sheet and "discard changes?" confirmations inside a sheet are authored as in-sheet view state / in-sheet confirmation controls.
- **Deep-Link Router (`match-deep-link`):** Host-validated raw route paths (`am_codec.c:33-66`, `<= 1,024 B` std / `<= 512 B` `MIR-Mob`), single `/` split, whole-segment `str-eq` literals, core `:slug`, `deep-link-parse-pos-id` (`<= 18` digits), bounded `<= 32` patterns, deterministic precedence (literal > `:id` > `:slug`, rejecting overlapping equal-signature patterns), strictly separated from host ingress and destination authorization.
- **Navigation Chrome & Collapsing Header:** `kit-app-bar` (`chrome:nav`), `kit-tab-bar` (`chrome:tabbar`, `chrome:tab_active`), `kit-screen` (`AM_PROP_NAV_TRANSITION`), and `CollapseHeaderState` (Section 4.3).

#### `touch_kit.sheet` (`lib/touch_kit/sheet.aln`)
- `kit-sheet-entry` (`p/AM-PRES-SHEET = 2`, `AM_PROP_SHEET_DETENT` in `{0, 1, 2}`, zero `AM_EV_SWIPE` dismiss) and `kit-dialog-entry` (`p/AM-PRES-ALERT = 3`, `1..3` buttons).
- **Clock-Free `ToastQueue` + Optional `tk-ticker` (Zero `effect_id` Prediction, Zero `timestamp_ms`!):**
  - Requires `p/AM-CAP-TIMER (1)`.
  - **Mode A (Sole Timer Consumer, Default):** `ToastQueue` is the sole `AM_EFF_TIMER` consumer in the app, configured with ONE fixed clamped duration `D` (`1500..10000 ms`, default `3000 ms`). Under the companion adapters' equal-duration FIFO firing invariant, the head toast's timer is ALWAYS the `(stale_timers_pending + 1)`-th `AM_EV_TIMER` to arrive. `toast-handle-timer(q)` decrements `stale_timers_pending` if `> 0` (live timer is still queued behind the stale one), else ALWAYS pops head and arms ONE `D`-ms timer for the next head (never returning a no-op that strands a retired timer).
  - **Mode B (Shared Timer Apps via `tk-ticker`, Quantized Duration Lower Bound):** Apps that also need non-toast timers NEVER predict core `effect_id`s. Instead, they run ONE shared `tk-ticker` (`500 ms` fixed-period single-in-flight `AM_EFF_TIMER`, incrementing `tick_count += 1` on every `AM_EV_TIMER` and re-arming one `500 ms` timer while any subscriber is active). To absorb a partial first tick (`0..500 ms`) and non-multiples of `500 ms`, `ToastQueue` computes `ticks_needed = ((duration_ms + 499) / 500) + 1` (ceiling division plus 1 full tick) and sets `head_expire_tick = tick_count + ticks_needed`, guaranteeing an ideal-timer visible duration in `[ceil(duration_ms / 500) * 500, ceil(duration_ms / 500) * 500 + 500] ms` (strictly `>= duration_ms`, e.g. `[2000, 2500] ms` for `D = 1750 ms`; real wall-clock duration may exceed the ideal upper bound under host timer jitter). At most ONE timer is ever in flight across the entire app. Wave 2 tests insertion just before and just after a tick with aligned (`1500 ms`) and non-aligned (`1750 ms`) durations.
  - **Probe-First Reload Recovery (Synchronous Drain Interception, Idempotent Single-Timer Guarantee):** After EVERY committed `AMDP v1` reload (both `FULL_RESET` and schema-preserving differential reloads that retain the `"touch_kit.caps"` node without remounting), the companion Dev host synchronously intercepts the post-commit `drain()` (NEVER relying on a post-commit microtask, since `am_web_dev_client.mjs:149-162` drains synchronously!), holds its user/timer/native input queue, and IMMEDIATELY steps ONE singleton `AM_EV_NATIVE_EVENT` targeting `"touch_kit.caps"` with `(arg0 = host_native_views_mask, arg1_u = committed_code_epoch)` BEFORE draining any queued or newly arriving user tap/timer/native event! Because recovery always runs before any new-epoch input, neither Mode A nor Mode B can double-arm a timer. Wave 2/4 tests a queued tap across reload and asserts committed `AM_EFF_TIMER` count `== 1` (never `2`)! (`settle by spike or test in wave 4` for host input-queue holding.)

#### `touch_kit.forms`, `touch_kit.list`, `touch_kit.media`, `touch_kit.device`, `touch_kit.data`, `touch_kit.bundle`
- `touch_kit.forms`: `FormField` (`field_id` in `1..4294967295`, unique, immutable; `last_host_rev` diagnostic only, NEVER on `VNode`); `kit-text-field` emits only core-accepted props; `kit-button` (`p/AM-EV-TAP`, `>= 704 Q4`, icon `chrome:action_btn`), `kit-toggle` (`p/AM-PROP-CHECKED = 10`, `p/AM-PROP-A11Y-TRAITS = 22`), `kit-chip` (`chrome:chip`/`chrome:chip_active`), `kit-slider`/`kit-picker` (Section 4.4; forbidden inside `AM_VIEW_LAZY_LIST` rows).
- `touch_kit.list`: logical rows `<= AM_MAX_LAZY_TOTAL (16,777,216)`, viewport window `am-lazy-max-rows(display_scale_q4, item_h_q4) <= AM_MAX_LAZY_ROWS (256)`; `kit-virtual-grid` (`1..6` cols); one-shot atomic `FeedState` (`req_active` cleared by `kernel/page-consume-terminal`, `sort_dir`, internal `next_cursor`, `list-begin-refresh` allowed from any phase, `PageOrderViolation` on non-monotonic provider IDs, `list-recover-after-reload` triggered ONLY on `touch_kit.caps` epoch change).
- `touch_kit.media`: three URI/fetch layers (`kit-https-url-valid?`, `kit-image-uri-valid?` with `bundle://[a-z0-9_]{1,64}`, host fetch policy); `kit-async-image`, `kit-avatar`, `kit-media-card` (`chrome:card`), `kit-zoomable-image` (`lib/touch/dsl.aln/pinch-translate-delta`).
- `touch_kit.device`: Section 5.
- `touch_kit.data` (standard pipeline only, strictly pure `--caps none`): Section 6.
- `touch_kit.bundle` (standard pipeline only, strictly pure `--caps none`): Section 3.1.

### 2.4 Reconciled File and LOC Budget (`<= 3,440 LOC < 3,500 LOC`)

- **Standard Alien Modules (11 pure `--caps none` files, `<= 2,640 LOC`):** `kernel` (`<= 280`), `theme` (`<= 220`), `icons` (`<= 160`), `nav` (`<= 300`), `sheet` (`<= 240`), `forms` (`<= 280`), `list` (`<= 240`), `media` (`<= 200`), `device` (`<= 260`), `data` (`<= 260`), `bundle` (`<= 200`).
- **`MIR-Mob` Fragments (8 files, `<= 800 LOC`, `<= 120 LOC/file`):** `lib/touch_kit/mob/tk_{theme,icons,nav,sheet,forms,list,media,device}.aln`.
- **Grand Total (`lib/touch_kit/**/*.aln`, 19 files): `<= 3,440 LOC` (`<= 3,500 LOC` hard ceiling, `<= 600 LOC/file`, `<= 120 LOC/fn`).**
- **Companion Host Adapters (`ext/touch_kit/`, budgeted separately):**
  - `ext/touch_kit/web/touch_kit_web.mjs` + `touch_kit.css`: `<= 14 KiB` raw / `<= 4.5 KiB` gz9
  - `ext/touch_kit/ios/AMTouchKitAdapter.h`: `<= 400 LOC`
  - `ext/touch_kit/android/TouchKitAndroidAdapter.java`: `<= 400 LOC`

---

## 3. Dual-Pipeline Composition, `MIR-Mob` Resource Bounds, and Reload Recovery

### 3.1 Hardened `touch_kit.bundle` Admission Gate

1. Full parse via `touch.fe_sexpr/parse-source-forms` (never `inc-split-forms`); empty/malformed/truncated fragments fail with `p/AM-ERR-INVALID (-1)`.
2. `app.aln` always at module index `0`; sorted kit fragments at `1..k` forbid `#!`.
3. Lowercased heads via `sx/ascii-lower`: rejects `"caps"` with `p/AM-ERR-CAP-DENIED (-23)` and any head outside `struct`, `data`, `def`, `def-`.
4. `Tk`/`tk-` prefixes required on all kit `struct`, `data`, ADT constructors, and `def`/`def-`; full Pass-1 generated inventory (`make-<T>`, `<T>-p`, `<T>-<field>`, `<Ctor>`, `<Ctor>-p`, lowercased) re-checked against `app_src` on every edit even on fragment cache hits.

### 3.2.3 `MIR-Mob` String ISA, Fuel, Work-Unit, and Tier Arena Discipline

- **Pinned Runtime Tier:** Full `touch_kit` apps target **`AM_SLAB_FEED`** (`256 KiB` frame arena per `am_runtime.c:206-218`; small fixtures fit `AM_SLAB_COMPACT` `128 KiB`), strictly inside `AM_MAX_FUEL_INSTR = 500,000` and `AM_MAX_WORK_UNITS = 1,000,000`.
- **Length-First ASCII Guard:** `(<= (str-byte-len s) cap)` checked FIRST (`O(1)`), then `(= (str-byte-len s) (str-codepoints s))`.
- **Per-Pipeline Caps & Admitted Composed-Turn Stress Test:** `MIR-Mob` deep-link paths `<= 512 B` (single `/` split), `tk_device.aln` ASCII caps (`title <= 120 B`, `text <= 512 B`, `url <= 512 B`, escaped `<= 256 B`, returning `DeviceErr(NeedsStdEscaper)` for multi-byte UTF-8 or `> 256 B` escaped text). Wave 3 runs a composed-turn stress test (`1` 512 B deep-link match across 32 patterns + `1` `collapse-step` + `1` max-cap `device-*` build) against the real C11 `am_vm` on `AM_SLAB_FEED` asserting fuel `< 500,000`, work `< 1,000,000`, and arena `< 256 KiB`.

### 3.2.4 Split Parity Matrices

1. **Pure Kernel, VNode, and Effect-Byte Parity (`tests/touch_kit/test_parity.aln`):** Standard Alien `lib/touch_kit/*.aln` vs `MIR-Mob` `lib/touch_kit/mob/*.aln` (and Mode 2 JS mirror for `collapse-step`) on the shared pure/validated substrate + Swift/Kotlin behavioral reducer oracle fixtures.
2. **Authoritative Capability & Host-Policy Matrix (`tests/touch_kit/test_device_caps.aln` + Wave 4 host suites):** Real C11 `am_runtime.c` `-23` cap denial and companion host `-25` per-service policy denial across Web, iOS, and Android.

### 3.3 `AMST v1` State Preservation, Runtime-Instance Isolation, and Epoch-Keyed Reload Recovery

- Protocol maxima: `AM_AMST_MAX_DEPTH = 64`, `AM_AMST_MAX_NODES = 100,000`, `AM_AMST_MAX_BYTES = 4 MiB` (subject to runtime tier limits). Host snapshot overflow rejects the swap and triggers a clean host cold-restart fallback.
- **Runtime-Instance Binding Across Cold Restarts (Prevents Post-Restart `(epoch=1, id=1)` Collision!):** Because a fresh runtime restarts at `code_epoch = 1` and `effect_id = 1` (`am_rt_slab.h:192-195`), every companion adapter assigns a monotonic **`host_runtime_instance_id`** (`1, 2, 3, ...`) to each runtime instance, marks the old instance invalid (`active_instance_id` incremented) BEFORE cold-restarting a replacement runtime, and binds EVERY pending timer and native-service callback to `(origin_instance_id, origin_code_epoch, kind, effect_id)`. Any callback whose `origin_instance_id !== active_instance_id` is silently dropped! Wave 4 tests a delayed native/timer callback arriving after a cold restart has issued the same effect ID `1`!
- **Probe-First Epoch-Commit Delivery via `touch_kit.caps`:** Ordinary `AM_EV_LIFECYCLE(FOREGROUND)` never triggers reload recovery. Companion Dev hosts trigger `"touch_kit.caps"` `AM_EV_NATIVE_EVENT(arg0 = host_native_views_mask, arg1_u = committed_code_epoch)` on initial mount AND immediately on EVERY successful `code_epoch` commit (covering both `FULL_RESET` and schema-preserving differential reloads that retain the probe node!), stepping that probe event BEFORE draining any queued user/timer/native input! Initial boot (`last_caps_epoch == 0`) records the mask and epoch without recovery; genuine reload (`ev_epoch > last_caps_epoch`) updates `last_caps_epoch` and runs `toast-recover-after-reload` and `list-recover-after-reload` ONCE before any new-epoch input runs.

---

## 4. Native Widget Projection, Companion Adapters, Single-Consumer Scroll, and Controls

### 4.1 Verified Platform Projection Matrix

- **Stock Unmodified `ext/touch/` Hosts:**
  - **iOS:** `AM_PRES_NAV (1)` -> `UIViewPropertyAnimator` overlay (`0.92`/`0.94`, `0.34s`/`0.30s`, `-24%` parallax, `AM_PROP_NAV_TRANSITION`, no edge-pan); `AM_PRES_SHEET (2)` -> `UISheetPresentationController` (`AM_PROFILE_UI_V1`, iOS 16+, attached window, detents `{0,1,2}`, overlay fallback otherwise); `AM_PRES_ALERT (3)` -> dimmed overlay + 240pt `UIView` card.
  - **Android Views SDK:** `AM_PRES_NAV (1)` -> `AlienNavTransition.java`; `AM_PRES_SHEET (2)` -> `android.app.Dialog` + `ScrollView` (`{0,1,2}`); `AM_PRES_ALERT (3)` -> `FrameLayout` scrim + card.
  - **Generated SwiftUI / Compose:** zero-C-runtime SwiftUI and Material 3 Compose with `nativeSlot`.
  - **Exact 11 Verified `chrome:*` Roles:** `chrome:root`, `chrome:nav`, `chrome:tabbar`, `chrome:tab_active`, `chrome:card`, `chrome:chip`, `chrome:chip_active`, `chrome:action_btn`, `chrome:fab`, `chrome:glass_pill`, `chrome:heart_burst`.

### 4.2 Companion Host Adapter Layer (`ext/touch_kit/{web,ios,android}/`)

All non-core host integration items carry stated invariants and named Wave 4 tests (`settle by spike or test in wave 4`):

- **`ext/touch_kit/web/touch_kit_web.mjs` + `touch_kit.css` (`<= 14 KiB` raw / `<= 4.5 KiB` gz9):**
  - CSP-safe `mount.amHook`: renders all 27 `icon:<name>` IDs via `createElementNS("http://www.w3.org/2000/svg", "svg")` + accessible fallback glyph; syncs `chrome:root` -> `dataset.amSurface` and maps the 11 `chrome:*` roles to `data-am-chrome` CSS without invalid ARIA roles.
  - **Redirect-Safe, Revocation-Safe, Retained-Node-Safe Image Loader + Explicit CSP/CORS:** Bundled-only default (`connect-src 'self'; img-src 'self'`). With non-empty `allowedImageHosts`, requires `connect-src 'self' <allowlisted-origins>; img-src 'self' blob:` + CORS headers on allowlisted hosts, uses `fetch(url, { redirect: "error", credentials: "omit", referrerPolicy: "no-referrer" })`, advances a per-`<img>` **`srcGen`** on EVERY `AM_PROP_IMAGE_URI` update (including retained-node `A -> B` source swaps without unmount!), and checks `fetchPolicyGen === policyGen && fetchSrcGen === el.srcGen && el.isConnected && allowedImageHosts.has(host)` immediately before caching or setting `img.src = blobUrl`!
  - **Effects, Runtime-Instance Guard, FIFO Timers, Policy Allowlist, Serialized Pops, & Ephemeral Session Vault:** Tracks `active_instance_id` (invalidated before cold restart); wires FIFO `AM_EFF_TIMER (1)` -> `AM_EV_TIMER (8)` (`instance_id + code_epoch` guard); `AM_EFF_HAPTIC (3)` -> `navigator.vibrate`; wraps `AlienWebNativeRegistry` in a single default-deny allowlist + string-valued flat-JSON validator; registers an opt-in **in-memory ephemeral session vault** (`Map` private to the adapter closure, zero `localStorage`/`sessionStorage`/`IndexedDB`, cleared on reload/unload, opaque `tkv_<hex>` handles `<= 64 B`) for `touch_kit.secure_store`; intercepts stock `Escape` (`am_web_reconciler.mjs:215-221`) and modal scrim clicks in capture phase on the mounted root (reading `data-am-screen-id` stamped by `mount.amHook`) AND replaces stock `ModalHistory` / `window.popstate` (`am_web_host.mjs:17,209-211`) with an origin-tagged subclass carrying `originScreenId` BEFORE stock origin-less `navPop()` runs, flushing prior queued events FIRST, revalidating `originScreenId === hostCommittedTopScreenId`, dispatching `AM_EV_NAV_POP` in a singleton step on match, OR invoking stock-equivalent `settle()` (`am_web_reconciler.mjs:75-81`) on stale rejection to restore the Back history marker for the surviving top presentation so a subsequent Back dismisses the surviving presentation instead of leaving the page; synchronously intercepts `hotReloadLive`'s post-commit `drain()` so the `"touch_kit.caps"` epoch probe steps BEFORE queued input!
  - **Native View Factories (`AlienWebNativeRegistry.registerView` Real API + Post-Publication Live Fallback Sentinel):** Uses the exact stock API (`f.create(kind, { signal, emitEvent })` returning `{ el, updateConfig(cfg), setFrame(w, h), destroy() }`, `am_web_reconciler.mjs:183-190`). Because `create` does NOT receive `cfg`, `updateConfig(cfg)` runs BEFORE `rec.committed` is published (`am_web_reconciler.mjs:106-118,181-198`), and an escaping throw invalidates `emitEvent`, our wrapper catches inner construction errors **inside `create`** and returns a **live lightweight fallback sentinel instance** keeping `emitEvent` valid. Every `kit-slider`/`kit-picker` embeds `"bind_id": handler_id` + monotonic incarnation in `AM_PROP_NATIVE_CONFIG`, so ANY binding change (`41 -> 42` even with identical min/max/val!) triggers `updateConfig(cfg)`. The sentinel NEVER calls `emitEvent` synchronously inside `updateConfig(cfg)`; instead, it captures `failedBindId = cfg.bind_id`, schedules emission strictly AFTER `rec.committed` binding publication (via `queueMicrotask`), and rechecks `failedBindId === currentBindId && alive` at actual emission time (delivering current mount failure to the newly published handler and dropping any delayed failure or interaction callback after a rebind!).
  - *Wave 4 Tests (`settle by spike or test in wave 4`):* all-27 icon + mounted-swap test; CSP/CORS allowlisted + redirect-blocked + in-flight-revocation + retained-node out-of-order `A -> B` image swap test; real user-activation `share`/`clipboard`/`open_url` test; Web ephemeral vault `set`/`exists`/`delete` + policy-denial test; browser Back (`popstate`) + `Escape` + scrim test with an earlier queued replacement (including pressing Back a second time to assert the surviving replacement `B` is dismissed cleanly via `settle()` without leaving the page); delayed-callback-after-cold-restart `(epoch=1, id=1)` rejection test; equal-duration FIFO `AM_EV_TIMER (8)` + synchronous-intercept probe-first reload recovery (asserting committed timer count `== 1` with queued tap AND differential retained-node reload) vs ordinary foreground non-interference test; slider/picker echo suppression + handler `41 -> 42` rebind stale-callback drop + post-publication sentinel failure delivery AND delayed-failure-dropped-after-rebind test; Mode 2 sole-rAF-scheduler downward & symmetric upward (`-2` then `-1`) test + single-delta upward `-3 px` from `2 px` with DOM `scroll` before next flush + `remainder -> committed jump -> same-direction input -> flush` invalidation test + echo-window-suppressed `100 -> 100.5 px` passive-move cancellation & DOM/core/window convergence test + scaled-list fallback test.
- **`ext/touch_kit/ios/AMTouchKitAdapter.h` (`<= 400 LOC`):**
  - **Sole-Owner Effect Drain + Runtime-Instance Guard:** Subclasses `AMUIKitViewController`, overrides `dispatchCommittedEffects` as the **SOLE owner** of `am_ios_host_read_effects`, `am_ios_host_ack_effects`, and dispatch (NEVER calling `[super dispatchCommittedEffects]`), binds every timer/service completion to `(active_instance_id, code_epoch, kind, effect_id)`, enforces the single per-service allowlist (queued revocation -> zero side effects + single `-25` completion), runs FIFO `AM_EFF_TIMER` (`am_ios_host_step_raw`), `AM_EFF_HAPTIC`, `touch_kit.caps`/`slider`/`picker` (live sentinel + `"bind_id"` check on every rebind), and Keychain `touch_kit.secure_store`.
  - **Complete Dismissal Interception (Sheet Delegate + `dismissPresentation:`):** Intercepts BOTH (a) `UISheetPresentationController` via `presentationController.delegate` (`presentationControllerDidAttemptToDismiss:`) AND (b) stock overlay backdrop dismissal by overriding `dismissPresentation:` (`AMUIKitHost.m:2242-2251`), capturing `originScreenId` before flushing earlier work, revalidating `originScreenId === committedTopScreenId`, and issuing `AM_EV_NAV_POP` in a singleton step!
  - *Wave 4 Tests (`settle by spike or test in wave 4`):* sole-owner drain + queued-revocation single-`-25` + post-cold-restart callback drop test; FIFO `AM_EV_TIMER` + probe-first `touch_kit.caps` reload test; sheet delegate AND `dismissPresentation:` origin-checked singleton pop, native back, detents `{0,1,2}`, `SHEET -> ALERT` replace, and reduced-motion test.
- **`ext/touch_kit/android/TouchKitAndroidAdapter.java` (`<= 400 LOC`):**
  - Registers `native.share`, `native.clipboard`, `native.open_url`, FIFO `AM_EFF_TIMER`, `AM_EFF_HAPTIC`, `touch_kit.caps`/`slider`/`picker` (live sentinel + `"bind_id"` check), EncryptedSharedPreferences/Keystore `touch_kit.secure_store`, `active_instance_id` guard, single default-deny allowlist + flat-JSON validation, Tier-B accessible icon fallback, serialized origin-checked `AM_EV_NAV_POP` intercepting ALL three stock Android dismissal routes (`DialogInterface.OnKeyListener` [`AndroidViewModalPresenter.java:318-336`], Activity Back [`AndroidViewModalPresenter.java:104-117`], AND scrim `OnClickListener`, capturing `originScreenId` before flushing), and strict `\n` (0x0A) payload splitting (`am_codec.c:87-96`).
  - *Wave 4 Tests (`settle by spike or test in wave 4`):* core-encoded `AM_EFF_NATIVE` `\n` framing + dispatch + queued-revocation + post-restart callback drop test; all-27 icon + mounted-swap fallback test; `DialogInterface.OnKeyListener` + Activity Back + scrim serialized origin-checked pop, detents, and reduced-motion test.

### 4.3 Single-Consumer Collapsing Scroll and Header Controller

#### Mathematical Kernel (`touch_kit.kernel` + `touch_kit.nav`)

Bounds: `0 <= collapsed_h_q4 <= expanded_h_q4 <= AM_Q4_COORD_MAX (2^29 - 1)`, `span_q4 = expanded_h_q4 - collapsed_h_q4`, `0 <= header_offset_q4 <= span_q4`, `0 <= feed_scroll_q4 <= max_feed_scroll_q4 <= tk-lazy-scroll-max-q4 (2^40)`.

- **`collapse-step(st, delta_q4)`** returns `CollapseStepResult(next_state, consumer, header_delta_q4, feed_delta_q4, deferred_remainder_q4, discarded_q4)`:
  - Overflow-free for ALL `delta_q4` in `I_MOB` (including `AM_I_MOB_MIN = -2^58`): never negates `delta_q4`; compares against `-avail` (`0 <= avail <= 2^40 << I_MOB_MAX`).
  - Downward (`delta_q4 > 0`): header first (`CONSUME_HEADER`, `feed_delta = 0`, `deferred = delta - h_step`), then feed (`CONSUME_FEED`, `header_delta = 0`, `discarded = delta - f_step`), else `CONSUME_NONE`.
  - Upward (`delta_q4 < 0`): feed first while `feed_scroll_q4 > 0` (`CONSUME_FEED`, normal upward scroll NEVER resurfaces header!, `deferred = delta - f_step`), then header at `feed_scroll_q4 == 0` (`CONSUME_HEADER`, `feed_delta = 0`, `discarded = delta - h_step`), else `CONSUME_NONE`.
  - Exact conservation: `header_delta_q4 + feed_delta_q4 + deferred_remainder_q4 + discarded_q4 == delta_q4` and `header_delta_q4 == 0 || feed_delta_q4 == 0`.
- **`collapse-rebound`**, **`collapse-sync-jump`**, **`collapse-expand-explicit`**, and **`collapse-from-scroll-y`**.

#### Two-Mode Host Binding Contract (Unscaled 1:1 Mode 2, Async Echo Ledger, Frame-Boundary Queue)

- **Mode 1 (Unmodified Stock Hosts & Scaled Web Lists):** Pure host-authoritative `collapse-from-scroll-y` + `Expand` button (zero competing scroll offset, zero mid-drag `AM_BP_SCROLL_TO`) or `AM_EV_PAN` on a header handle + `AM_EV_REFRESH`.
- **Mode 2 (Opt-In Sole-Frame-Scheduler Web Adapter in `ext/touch_kit/web/touch_kit_web.mjs`):**
  - **Unscaled-Only Engagement Invariant:** Mode 2 engages ONLY when the Web lazy list is **unscaled** (`contentHeightPx <= AM_WEB_MAX_SENTINEL_PX`, exact `1:1` physical-to-logical pixels where `scrollTop` == logical CSS px). Scaled lists automatically fall back to Mode 1 (`collapse-from-scroll-y`).
  - **Scoped One-Consumer-Per-Owned-Flush Guarantee + Ingress & Flush Generation Tagging:** Explicitly scoped to **one consumer per owned scheduler flush (`frameFlush`)** (stock programmatic `OP_SCROLL_TO` jumps and passive recovery writes outside `frameFlush` are not claimed to serialize with user paints). `wheel` and cancelable non-passive `touchmove` handlers call `ev.preventDefault()`, FIRST compare any existing `pendingDeltaQ4` tag `(pendingListId, pendingGeomGen, pendingJumpGen)` against live `(listId, geomGen, jumpGen)` (updated synchronously in `mount.amHook` on any `OP_SCROLL_TO`, layout resize, or list remount) and **immediately discard any generation-mismatched accumulator BEFORE adding or tagging the new input** (preventing `remainder -> committed jump -> same-direction input -> flush` contamination!), cancel opposite-direction remainders on reversal, and schedule ONE `requestAnimationFrame(frameFlush)`. Inside `frameFlush`:
    1. Revalidates `(listId, geomGen, jumpGen)` again; if changed since ingress, discards `pendingDeltaQ4 = 0` and exits.
    2. Otherwise executes ONE single parity-tested `collapse-step(state, pendingDeltaQ4)` and applies ONLY the single chosen consumer (`CONSUME_HEADER` -> `--tk-header-offset` only; OR `CONSUME_FEED` -> `el.scrollTop += feed_delta_px` only), keeping `deferred_remainder_q4` tagged for the next `requestAnimationFrame`.
  - **Single `EV_SCROLL` Emitter (`am_web_reconciler.mjs`), Narrowed Ambiguous-Scroll Cancellation, & Universal Idle-Mismatch Convergence:** `am_web_reconciler.mjs` remains the SOLE emitter of `AM_EV_SCROLL` (the adapter NEVER mints raw `EV_SCROLL` records, preserving `sample_seq`/`capture_seq`/`origin_scroll_gen` provenance). Because DOM `scroll` notifications carry no writer ID, any ambiguous DOM `scroll` notification (including one triggered by an adapter `scrollTop` write or a passive move inside the stock echo window) conservatively cancels `pendingDeltaQ4 = 0`: we explicitly narrow the Mode 2 handoff contract so an ambiguous DOM `scroll` delivered before the next rAF may discard a queued upward remainder and require a follow-up input (guaranteeing zero double-scroll and zero stale continuation after passive movement!). On `scrollend` (when supported) AND via a debounced `scroll` -> idle-rAF fallback (for browsers without `scrollend`, such as older Safari/WebKit), the adapter NEVER repairs synchronously; instead it sets a sticky `needsVerify = true` flag and schedules a post-settle verification callback tagged with `(scrollWriteGen, observedTop)` (capturing live `el.scrollTop` at notification time; `scrollWriteGen` advances on every owned input, every `frameFlush` `scrollTop` write, and every observed `scroll` event). Advancing `scrollWriteGen` cancels only the stale callback (NOT `needsVerify`, rearming verification once owned work settles even if a clamped input produced zero DOM movement, and waiting for a DOM `scroll` notification ONLY after an effective `el.scrollTop` change where `after !== before`!). The verifier runs strictly AFTER the host queue is empty, the host is idle, and any coalescer animation-frame scroll sample for that `list_id` (`am_web_gestures.mjs:12-20`) has reached **terminal processing** (commit, `live()` drop on rebind, OR core rejection). At execution time, the freshness check uses **exact readback equality**: if `el.scrollTop !== observedTop` (e.g., an un-notified passive move shifted `100 -> 101 -> 101.5 px` before its DOM `scroll` fired), the verifier MUST NOT overwrite `el.scrollTop` and instead updates `observedTop = el.scrollTop` and rearms for another settlement cycle! When `el.scrollTop === observedTop` (explicitly defining that if an un-notified ABA passive sequence such as `101 -> 102 -> 101 px` returns to the exact `observedTop` and is therefore indistinguishable at the DOM checkpoint, the **committed core offset wins** deterministically), the verifier applies the stock reconciler's convergence tolerance `eps = Math.max(1, 1 / (devicePixelRatio || 1))` (`am_web_reconciler.mjs:238`) against the **browser-representable projection** of the reconciler's latest committed offset: offsets with `Math.abs(observedTop - committedPx) < eps` (such as a `0.5 px` sub-`eps` move at DPR >= 1) are already converged within stock tolerance (clearing `needsVerify = false` without writing); whenever `Math.abs(observedTop - committedPx) >= eps` (covering core-rejected samples, `live()`-dropped samples, AND echo-window-suppressed `>= eps` moves like `100 -> 101 px`), it executes at most ONE restore write `el.scrollTop = committedPx` (or nudges so the reconciler's own listener re-emits), re-syncs `--tk-header-offset`, and treats the post-write browser-quantized readback (handling both fractional-DPR rounding like `100.0625 px` at DPR `1.5` and float32 `ScrollOffset` rounding like `2,097,152.0625 -> 2,097,152 px`) as converged, clearing `needsVerify = false` immediately with zero retry livelock! Similarly, an adapter-owned **post-write checkpoint wrapping `Reconciler.publish`** (`am_web_reconciler.mjs:105-118`) measures `el.scrollTop` immediately before and immediately after `setScroll` (tied to the same live list and jump generation): ONLY when that jump write is an isolated no-op (`afterSetScroll === beforeSetScroll`) AND `publish` executed no queued `focus()` calls or other scroller-moving work (`am_web_reconciler.mjs:115-118`) does the checkpoint synchronously re-sync `--tk-header-offset` and clear `needsVerify = false`; whenever `focus()` or another write ran in the same `publish` (e.g., jump `100 -> 104 px` followed by `focus()` reveal back to `100 px`), the adapter retains `needsVerify = true` and lets normal post-settle verification handle the pending DOM `scroll` notification! Wave 4 tests `remainder -> committed jump -> same-direction input -> flush`, single final `-3 px` delta from `2 px` with DOM `scroll` before next flush, `scrollend` before a valid `100 -> 101 px` sample flushes (zero snap-back), `frameFlush` before an older verifier with DOM `scroll` after, a `live()`-dropped sample after rebind, the echo-window-suppressed `100 -> 100.5 px` (sub-`eps` settled) and `100 -> 101 px` (repaired) cases with `scrollend` disabled, a clamped zero-movement wheel input arriving before verification, passive `100 -> 101 -> 101.5 px` focus/scroll reveal before the verifier (exact freshness defers), ABA `101 -> 102 -> 101 px` passive move before the verifier (asserting committed offset `100 px` wins deterministically!), fractional-DPR (`1.5`, `100.0625 px`) termination, an isolated float32-quantized committed jump (`2,097,152 -> 2,097,152.0625 px`) settled at `Reconciler.publish`, AND a same-patch jump-plus-`focus()` (`100 -> 104 -> 100 px`) retaining `needsVerify`!

### 4.4 Native Control Projection (`AM_VIEW_NATIVE`) and Per-Pipeline Scope

- **Web, iOS, and Android Companion Adapters:** Register `"touch_kit.caps"` (emitting `(host_native_views_mask, host_code_epoch)` after binding publication), `"touch_kit.slider"` (`<= 256 B` JSON with `"bind_id"` + `"seq"`), and `"touch_kit.picker"` (`<= 1,024 B` JSON, `<= 32` opts, `"bind_id"` + `"seq"`). Unregistered stock hosts keep `host_native_views_mask = 0` (pure fallbacks); mount exceptions emit `arg0 = -1, arg1_u = kindBit` to clear the bit and restore pure fallbacks. Forbidden inside `AM_VIEW_LAZY_LIST` `render-row` (`am_layout.c:654`, aggregate cap `AM_NATIVE_CONFIG_AGG_WIDGET = 8,192 B`).
- **Generated SwiftUI (`touch.aot_swift`) & Compose (`touch.aot_kotlin`) Scope:** Because `lib/touch/aot_swift_ui.aln:1092` hardcodes `arg1_u = 0` (unable to transport `host_code_epoch` or `failed_kind_bit`), generated SwiftUI apps default cleanly to pure-Alien fallback controls (`kit-slider-stepper` / `kit-picker-sheet`) in v1; apps wanting custom SwiftUI/Compose native slots wire them explicitly through the generated `nativeSlot` closure.

---

## 5. Security and Three-Layer Capability Architecture

### 5.1 Three-Layer Capability Model (Symbolic Constants)

- **Layer 1 (Authoritative Core Runtime Gate, `am_runtime.c:693-721`):** `p/AM-CAP-TIMER (1)`, `p/AM-CAP-HAPTIC (4)`, `p/AM-CAP-NATIVE (32)`; denied with `p/AM-ERR-CAP-DENIED (-23)`.
- **Layer 2 (Authoritative Per-Service Host Allowlist):** Default-deny per-service allowlist enforced by the sole effect dispatcher in `ext/touch_kit/{web,ios,android}` (raw `make-effect 6 ...` denied with `p/AM-ERR-POLICY-DENIED (-25)`; queued revocation -> zero side effects + single `-25` completion; post-cold-restart callbacks dropped via `active_instance_id`).
- **Layer 3 (Cooperative App-Internal API Guard `KitCapSet`):** Advisory object-capability attenuation inside Alien app code (`KIT_CAP_NONE = 0`, `KIT_CAP_HAPTIC = 1` [req `4`], `KIT_CAP_SHARE = 2`, `KIT_CAP_CLIPBOARD = 4`, `KIT_CAP_OPEN_URL = 8`, `KIT_CAP_SECURE_STORE = 16`, `KIT_CAP_NOTIFY = 32` [all req `32`], `KIT_CAP_DEEP_LINK = 128` [req `0`]).

### 5.2 Exact Core-Compatible Wire Schemas and Secret Boundaries

Every `device-*` builder checks exact post-escape JSON byte length `<= AM_NATIVE_EFF_BODY_MAX (8,192 B)` and returns `DeviceErr(PayloadTooLarge)` BEFORE emitting any effect. Control policy: NUL rejected everywhere; single-line fields reject `< 0x20` and `0x7F`; multiline fields escape `\n`, `\r`, `\t`, `"`, `\` and reject all other `< 0x20`. Absent optional fields are omitted.

- **`native.share`** (`am_native_service_val.h:260-285`): optional `"title"` (`<= 120 B`), optional `"text"` (`<= 1,024 B` std / `<= 512 B` `MIR-Mob`), optional `"url"` (omitted if empty; `<= 2,048 B` std / `<= 512 B` `MIR-Mob`, `kit-https-url-valid?`); at least one of `"text"`/`"url"` required.
- **`native.clipboard`** (`am_native_service_val.h:269-277`): **ONLY** `"text"` (`{"text":"..."}`, NO `"action"` key), `1..7800 B` std / `1..512 B` `MIR-Mob`, post-escape `<= 8,192 B`.
- **`native.open_url`** (`am_native_service_val.h:278-285`): **ONLY** `"url"` (`<= 2,048 B` std / `<= 512 B` `MIR-Mob`, `kit-https-url-valid?`).
- **`touch_kit.notify`**: string-valued flat JSON `{"title":"...","body":"...","delay_s":"..."}` (`title <= 96 B`, `body <= 256 B`, `delay_s` ASCII `"0".."86400"`).
- **`touch_kit.secure_store`** (**v1 Write-Only / Existence-Checked Opaque-Handle Vault**): string-valued flat JSON `{"op":"set|exists|delete","key":"[A-Za-z0-9._-]{1,64}","val":"<= 2048 B std / <= 256 B MIR-Mob"}`; Keychain (iOS), EncryptedSharedPreferences/Keystore (Android), ephemeral in-memory session `Map` (Web, zero persistent browser storage). Guarantees zero secret plaintext in vault replies or `AMST v1` snapshots derived from vault replies; explicitly discloses that controlled `kit-text-field` input transits `State`/`DevTape` and `"set"` transits AMEF + host copies until freed.

---

## 6. Local Data and `O(1)` Indexed Outbox (`touch_kit.data` Pure Core + Effectful Shell)

1. **Pure Core (`lib/touch_kit/data.aln`, strictly `--strict-types --caps none`, imports `db.types` & `db.store` ONLY):**
   - **Scoped Query Helpers (`QueryState`):** Tracks `(store_id, query_id, req_seq, req_active, last_applied_tx_seq, status, data, error)` with one-shot terminal consumption and reload recovery (no host subscription daemon).
   - **`O(1)` Indexed Outbox (`OutboxState` + pure `db.store/DbTxn` staging):** `pending_by_id` map (`O(1)` lookup & keyed removal on ack), `pending_order` queue (`O(k)` drain of `k` pending ops, `max_pending = 256`), and separate `acked_dedup` map + FIFO `acked_order` (`max_dedup_history = 1,024`, `O(1)` eviction). Deduplicates all pending ops + last `1,024` acknowledged `client_op_id`s locally; older retries rely on server-side idempotency on `client_op_id`. Stages outbox + sync-cursor writes into a single pure `db.store/DbTxn`.
2. **Effectful Persistence Shell (`examples/touch_kit_showcase/data_demo.aln`, Linux/Desktop Standard Target, explicit `--caps fs,try`):**
   - Imports `touch_kit.data` + `db.storage`, committing the staged `DbTxn` via `disk-db-exec-txn-checked` / `disk-db-commit-si-checked` in **`DurableTier2Sync`** mode (`lib/db/storage.aln:25-29,567-622,685-725`; WAL append + `fdatasync` cost explicitly distinguished from `O(1)` indexed lookup).
   - **Explicit Publication, Ack, & Handle-Adoption Contract (`DiskTxnOk` / `DiskTxnErr`):** The shell publishes the new `OutboxState` and acknowledges the local mutation ONLY upon receiving **`DiskTxnOk`** (returned AFTER `fdatasync` succeeds!). On **`DiskTxnErr`**, the shell ALWAYS adopts the returned handle from `DiskTxnErr`: on an uncertain WAL sync failure (`dtx-fence-err`, `lib/db/storage.aln:100-104,616-622`), the returned handle is **fenced** (`fenced-ddb`), so any subsequent write attempt before explicit recovery fails closed without overwriting the uncertain WAL offset (`storage.aln:651-664`); on an ordinary transaction rejection (`dtx-err`, `storage.aln:685-699,713-721`), the returned handle remains unfenced and usable without recovery (unless the shell chose to close it). Wave 3 tests the pure `--caps none` boundary separately from the effectful `--caps fs,try` shell, including BOTH an ordinary transaction rejection test AND a simulated post-WAL-write sync failure followed by a second write attempt verifying zero WAL writes occur before recovery!

---

## 7. Formal Verification Plan (Zero-Drift `alien-lean`, Registered in `run_verify.aln`)

### 7.1 Zero-Drift Registration in `bench/verify/run_verify.aln` and `Makefile`

- **Exact Closed Extraction Input:** `lib/touch/proto_ids.aln,lib/touch_kit/kernel.aln` -> `bench/verify/touch_kit/TouchKitExtracted.lean`, proved in `bench/verify/touch_kit/TouchKitExtractedProof.lean`, frozen contract `bench/verify/touch_kit/TouchKitExtractedContract.txt`.
- **18 Pinned Extracted Roots in `touch_kit.kernel`:** `blend-rgba-over`, `srgb-chan-lin-q16`, `wcag-lum-q16`, `wcag-contrast-q8`, `present-id-valid?`, `present-can-push?`, `present-pop-depth`, `present-pop-to-root-depth`, `collapse-step`, `collapse-rebound`, `collapse-sync-jump`, `collapse-expand-explicit`, `deep-link-parse-pos-id`, `kit-cap-allowed?`, `slider-snap-q4`, `grid-row-count`, `page-can-consume?`, `page-consume-terminal`.
- **Mandatory `run_verify.aln` Registration (Fixes Unregistered-Contract Skip!):** In Wave 1, we register `TouchKitExtracted` directly inside `bench/verify/run_verify.aln`:
  1. Add `rv-touch-kit-extraction` with the 18 exact roots so `run_verify.aln` freshly regenerates `TouchKitExtracted.lean` via `./build/alien-lean` and fails closed on ANY byte drift.
  2. Register `"TouchKitExtractedProof.lean"` -> `"bench/verify/touch_kit/TouchKitExtractedContract.txt"` in `run_verify.aln`'s frozen statement-contract table (`run_verify.aln:10698-10712`), register the mandatory import `TouchKitExtracted` in `--verify-acr-file` module preparation (`run_verify.aln:12240-12283`), and register all 22 theorem names so `#print axioms` audits the exact Lean-built module.
  3. Wire `verify-touch-kit` into `Makefile` invoked by BOTH `verify-touch` and `verify-domains`, AND execute Wave 1 negative checks proving the gate fails closed on (a) a stale extraction, (b) a removed theorem, and (c) a weakened theorem statement!

### 7.2 Mandatory Theorem Suites (22 Mechanized Theorems)

- **Suite 1 (`TK-SCROLL-1..8`):** `collapse_single_consumer_exclusive`, `collapse_exact_conservation` (`AM_I_MOB_MIN` & `2^40`), `collapse_bounds_preserved`, `collapse_downward_header_first`, `collapse_downward_feed_after_collapsed`, `collapse_upward_never_resurfaces_mid_feed`, `collapse_upward_top_resurfaces_header`, `collapse_sign_monotone`.
- **Suite 2 (`TK-NAV-1..6`):** `present_depth_bounded` (`[0, 8]`), `present_screen_id_u32_valid` (`1..4294967295`), `present_no_dup_and_z_order_safe` (forbids duplicates and pushing above `SHEET`/`ALERT`), `present_pop_event_converges` (`min(depth, clamp(host, 0, 7))`), `present_pop_to_root_depth_zero` (`== 0`), `deep_link_pos_id_no_overflow`.
- **Suite 3 (`TK-CAP-1..3`):** `kit_cap_zero_denies_required`, `kit_cap_exact_subset`, `kit_cap_attenuation_monotone`.
- **Suite 4 (`TK-CTRL-1..5`):** `slider_snap_bounds_and_endpoints`, `slider_snap_nearest_tick_optimal` (all intervals including `(last_tick, hi]`, exact round-half-up ties, idempotent, monotone), `wcag_contrast_exact_formula` (opaque, symmetric, `[256, 5376]`, `contrast(c,c)==256`, `contrast(black,white)==5376`, `< 4 Q8` vs IEEE-754 WCAG 2.1), `grid_row_count_exact`, `pagination_one_shot_consumption` (`page-consume-terminal` sets `next_req_active = false` on acceptance).

---

## 8. Zero-Bloat Verification and Performance Methodology

### 8.1 Automated Zero-Bloat Gate (`tests/touch_kit/test_zero_bloat.aln`)

- **Exact Before/After Non-Importing Matrix (Pre-Strip Manifests + Byte-Exact Stripped SHA-256):** `examples/hello_pure.aln`, `examples/touch/counter.aln` & `examples/touch/pulse_feed.aln` (`AMBC`, `aot_wasm32`, `aot_swift`, `aot_kotlin`, `aot_arm64`), and all 16 `make tools` binaries (`Makefile:475`). Asserts `0` `lib/touch_kit/*` compile inputs and `before_sha256 == after_sha256` (`delta == 0 B`).
- **Kit-Local LOC Gate:** `<= 3,440 LOC` across all 19 files in `lib/touch_kit/**/*.aln`, `<= 600 LOC/file`, `<= 120 LOC/fn`, plus `make check-perf-guard` and `./build/alien-test --only 0`.
- **Deployed Web Size Reporting (Demo Assets Excluded):** App `.aot.wasm` ladder (theme-only `<= 8 KiB`/`4 KiB`, nav+forms+list `<= 28 KiB`/`12 KiB`, showcase `<= 48 KiB`/`18 KiB`), core Web runtime/loader (`boot.mjs`, `alien_touch_web.mjs`, `alien_touch_core.wasm`), and opt-in `ext/touch_kit/web/` (`<= 14 KiB` raw / `<= 4.5 KiB` gz9) reported separately.

### 8.2 Pinned Performance and Hot-Reload Methodology

- **Pinned `AMDP v1` Fixture (`bench/touch/bench_inc_iteration.aln`):** Dedicated 8-fragment fixture (`examples/touch_kit_showcase/app.aln` + all 8 `lib/touch_kit/mob/tk_*.aln`) on **`AM_SLAB_FEED`**. Exact pinned before/after edit: changing the header title string literal inside `showcase-header-view` in `examples/touch_kit_showcase/app.aln` (`"TouchKit"` -> `"TouchKit Live"`), preserving `AM_MOD_SCHEMA_HASH` and function signatures (`INC-MODE-FAST`). Reports exact sample counts for all four exported compiler modes (`INC-MODE-NOOP`, `INC-MODE-FAST`, `INC-MODE-FULL`, `INC-MODE-SCHEMA` per `inc_compile.aln:13-27`), rejected host applies, and cold restarts separately (target `0` fallbacks/rejections). Native x86-64 `INC-MODE-FAST` compiler median `< 2.0 ms`; host apply, save-to-visible, and in-browser Wasm32 compiler (~28 ms baseline) reported separately.
- **Linux x86-64 Pure Reducer & Layout:** `< 0.1 ms` p99 pure kernel turn; `< 1.0 ms` p99 1,000-item virtualized showcase frame turn.
- **Real Presentation Verification:** Interactive portrait Mobile Safari verification on a macOS / Apple Silicon iOS Simulator host via `xcrun simctl` (reporting `[SKIP]` when no iOS Simulator runtime is reachable).

---

## 9. Pure-Alien Dogfood Showcase (`examples/touch_kit_showcase/`)

- **Shared `MIR-Mob` Interactive Showcase (All 8 `MIR-Mob` Modules):** Tab 1 (1,000-item 2-col `kit-virtual-grid`, Mode 1 + Mode 2 `CollapseHeaderState` + `Expand`, one-shot pagination, `kit-avatar`/`kit-async-image`/`kit-zoomable-image`, `ThemeTokens`), Tab 2 (`kit-text-field`, `kit-toggle`, `kit-chip`, `touch_kit.caps`-negotiated `kit-slider`/`kit-picker`, `kit-sheet-entry` `{0,1,2}`, `kit-dialog-entry`, fixed-duration `ToastQueue` / `tk-ticker` + reload recovery), Tab 3 (`KitCapSet` + host `-25` policy denial, `device-haptic`, `device-clipboard-write`, `device-share`, `device-open-url`, Web ephemeral-vault `touch_kit.secure_store` `set`/`exists`/`delete`, `match-deep-link`). Two Web targets: `build_web.aln` (`aot_wasm32` -> `dist/aot/`) and `build_dev_web.aln` (Dev `AMBC` + `AMDP v1` -> `dist/dev/`).
- **Standard-Alien Persistence Shell (`examples/touch_kit_showcase/data_demo.aln`, Linux/Desktop, `--caps fs,try`):** Exercises pure `touch_kit.data` (`--caps none`) + `db.storage` `DurableTier2Sync` `DiskTxnOk` commit & crash recovery.
- **Canonical Showcase GIF, Fail-Closed Check & Dual `README.md` Placements (`settle by spike or test in wave 4`, per `AGENTS.md:140`):** `docs/assets/touch-kit-showcase.gif`, reproducible pure-Alien `examples/touch_kit_showcase/render_showcase_gif.aln --check` (verifying GIF89a magic, frame count, size cap, dimensions, freshness signature, and visual inspection), embedded in `README.md` overview link + `README.md` AlienTouch pillar section + `docs/TOUCH-KIT.md`, alongside `xcrun simctl` Mobile Safari portrait capture.

---

## 10. Phased Implementation Wave Plan and Test Wiring

- **Wave 0 (Gate to Merge Before Code):** Unanimous 3-LLM adversarial design review (`0C/0H/0M` on core) and land `docs/ALIEN-TOUCH-KIT-DESIGN.md` + `docs/README.md` link on `origin/main`.
- **Wave 1 (Kernel + Theme/Icons + Registered Lean 4 Gate + Cross-Checks):**
  - Implement `lib/touch_kit/{kernel,theme,icons}.aln` and `lib/touch_kit/mob/tk_{theme,icons}.aln` (all `--strict-types --caps none`).
  - Register `TouchKitExtracted` (18 roots), `TouchKitExtractedProof.lean` (22 theorems), and `TouchKitExtractedContract.txt` directly in `bench/verify/run_verify.aln`, wire `verify-touch-kit` into `Makefile` (`verify-touch` + `verify-domains`), prove all 22 theorems, and verify negative checks (stale extraction, removed theorem, weakened statement all fail closed!).
  - Cross-check all protocol constants against `touch.proto_ids` + `am_protocol.h`, all 27 `IconId`s, all 11 `chrome:*` roles, slider counterexamples, and WCAG `< 4 Q8` error bound.
- **Wave 2 (Nav, Sheets/Toasts/`tk-ticker`, Forms, Lists, Media, Bundle):**
  - Implement `lib/touch_kit/{nav,sheet,forms,list,media,bundle}.aln` and `lib/touch_kit/mob/tk_{nav,sheet,forms,list,media}.aln` (`--caps none`).
  - Tests: `test_nav_collapse.aln` (`I_MOB_MIN`, `2^40` rebase, z-order, `SHEET -> ALERT` replace, `pop-to-root == 0`, push-then-stale-pop, allocator exhaustion), `test_forms_list.aln` (`vnode-shape-bad?` on `kit-text-field`, 1,000-item 2-col grid, one-shot pagination, Mode A + Mode B `tk-ticker` hot-reload + queued-tap-before-probe test), `test_bundle_admission.aln` (`CAPS`, `#!`, `<Ctor>`/`<Ctor>-p`/`make-<T>` re-checked on app edit).
- **Wave 3 (Device Services + Pure `data.aln` + Effectful `data_demo.aln` + Composed-Turn Stress + Parity):**
  - Implement `lib/touch_kit/{device,data}.aln` (`--caps none`), `lib/touch_kit/mob/tk_device.aln`, and `examples/touch_kit_showcase/data_demo.aln` (`--caps fs,try`).
  - Tests: `test_device_caps.aln` (shared raw-effect corpus, real `am_runtime.c` `-23`, `AM_SLAB_FEED` `< 256 KiB` composed-turn fuel/work/arena test), `test_data_outbox.aln` (pure `--caps none` transitions tested separately from `--caps fs,try` `db.storage` `DurableTier2Sync` `DiskTxnOk` + sync-failure-after-WAL-write test, `n = 100/1000/5000` `O(1)` scaling, retry-after-1,024-eviction), and `test_parity.aln`.
- **Wave 4 (Companion Host Adapters + Showcase + Mobile Safari + Zero-Bloat + GIF + 3-LLM Audit):**
  - Implement `ext/touch_kit/{web,ios,android}/`, `examples/touch_kit_showcase/` (AOT Web, Dev `AMDP v1` Web, `render_showcase_gif.aln`), `tests/touch_kit/test_zero_bloat.aln`, and `tests/touch_kit/run_touch_kit_tests.aln` wired into `Makefile` (`test-touch-kit` + `test-touch`).
  - Run ALL named Wave 4 non-core host integration tests (Section 4.2) + Mode 2 JS mirror parity + `xcrun simctl` Mobile Safari portrait verification + `render_showcase_gif.aln --check` + `docs/TOUCH-KIT.md` & dual `README.md` embeds.
  - Run all hygiene gates (`alien-fmt --check`, `sync-doc-links --check`, `check-test-hygiene`, `make check-perf-guard`, `examples/web/starter_api.aln --acr`, `STRICT_IP_HITS=0`), pass unanimous 3-LLM adversarial code audit (`0C/0H/0M`), and land on `origin/main`.

---

## 11. Design Review Changelog (Round 14 Dispositions)

The sole remaining Round 14 MEDIUM finding from GPT-6.2 Sol (`TK-SOL-R14-1`) was resolved in Draft v15 (both Gemini 4 Neon and Claude Opus 5.5 approved Draft v14 `0C/0H/0M/0L`):

- **Per-`setScroll` Readback & Same-Patch `focus()` Guard (`TK-SOL-R14-1`):** Measured `el.scrollTop` immediately before and after `setScroll` inside `Reconciler.publish` and cleared `needsVerify` synchronously ONLY for an isolated no-op jump with zero queued `focus()` calls, retaining `needsVerify` whenever `focus()` or other scroller-moving work ran in the same `publish`, with the same-patch jump-plus-`focus()` test added to Wave 4.
