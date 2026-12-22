# Alien-UI: Unified Cross-Platform Architecture (iOS, Android, Web/Wasm) & AlienPic Reference App

**Status:** Approved v2.14 (Contract v1.0, unanimously converged across 3 independent adversarial reviews: 0 Critical, 0 High, 0 Medium)  
**Owner:** Unified UI Architecture (`docs/designs/touch/alien-ui-design.md`, `examples/alienpic/`, cross-platform integration)  
**Companion Specifications:**
- [`docs/touch.md`](../../touch.md) (AlienTouch Wave 1-2 frozen wire contracts)
- `docs/designs/touch/touch-wave3.md` (Wave 3 widgets, platform services, direct ARM64 AOT; companion draft)
- [`docs/designs/web/alien-web-design.md`](../web/alien-web-design.md) (AlienWeb pure-Alien HTTP/SSR/RPC/live-views server)
- [`docs/multi-target.md`](../../multi-target.md) (Multi-target `wasm32-web` compilation)

---

## 1. Executive Summary & Three-Engine Lane Split

Alien has two complementary UI/Web subsystems:
1. **AlienTouch (`lib/touch/`, `ext/touch/`)**: a deterministic, freestanding C11 UI engine (`am_vm`, `am_layout`, `am_reconcile`, `am_codec`, `am_runtime`, `am_reload`) plus AOT C11 and direct ARM64 backends driving real native **UIKit** (iOS) and **Android Views** over frozen binary wire protocols (`AMBC v1`, `AMBP v1`, `AMEV v1`, `AMEF v1`, `AMMQ/AMMR v1`, `AMST v1`).
2. **AlienWeb (`lib/web/`)**: a pure-Alien HTTP/1.1 + TLS 1.3 + `ALNR v1` RPC + SSR HTML + `web.live` server with strict CSP/CSRF/cookie hardening and `--target wasm32-web` typed browser RPC clients (see `docs/designs/web/alien-web-design.md` for server benchmarks).

### 1.1 Reproducible Measured Baselines vs. v1 Release Budgets

**Baseline Provenance:** Measured against repository commit `041fd439` (`origin/main`) using LLVM 21.1.0 `clang-21 --target=wasm32 -Os -ffreestanding -fno-builtin -DAM_NO_HOST_ALLOC` + `wasm-ld --no-entry --gc-sections --stack-first`, compressed individually with `gzip -6` (`gzip -c`), and validated in Node 22 via `WebAssembly.validate` + `WebAssembly.Module.{imports,exports}`. Measured baselines are explicitly separated from v1 release budgets:

- **Release `alien_touch_vm.wasm` (`-DALIEN_TOUCH_RELEASE`):**
  - **Measured Baseline (`041fd439`, Wave 1-2):** 84,579 B raw / 34,727 B gzip (0 imports)
  - **v1 Release Gate / Budget:** `<= 115 KiB` raw / **`<= 48 KiB` gzip**, 0 imports, exact export allowlist
  - **Measurement Procedure / Scope:** 5 core C files + `am_wasm_exports.c`, `gzip -6`
- **Dev `alien_touch_vm_dev.wasm` (with `am_reload.c`):**
  - **Measured Baseline (`041fd439`, Wave 1-2):** 94,324 B raw / 38,711 B gzip (0 imports)
  - **v1 Release Gate / Budget:** `<= 135 KiB` raw / **`<= 56 KiB` gzip**, 0 imports
  - **Measurement Procedure / Scope:** 6 core C files + `am_wasm_exports.c`, `gzip -6`
- **JS Web Host (6 unminified ES modules):**
  - **Measured Baseline (`041fd439`, Wave 1-2):** Not yet built
  - **v1 Release Gate / Budget:** **`<= 24 KiB` gzip** (sum of independently `gzip -6` modules)
  - **Measurement Procedure / Scope:** Zero npm/bundler deps
- **`alienpic.ambc` bytecode:**
  - **Measured Baseline (`041fd439`, Wave 1-2):** 5,080 B raw (`alienpic_v2.aln`, ~2.3 KiB gzip)
  - **v1 Release Gate / Budget:** `<= 12 KiB` raw / **`<= 5 KiB` gzip**
  - **Measurement Procedure / Scope:** Full `AM_PROFILE_UI_V1` AlienPic app
- **Shell glue (`index.html`, `manifest.webmanifest`, `sw.js`):**
  - **Measured Baseline (`041fd439`, Wave 1-2):** Not yet built
  - **v1 Release Gate / Budget:** **`<= 5 KiB` gzip** (sum of independently `gzip -6` files)
  - **Measurement Procedure / Scope:** Static release shell
- **Total cold web shell (sum of individually gzipped assets, excl. photo artwork):**
  - **Measured Baseline (`041fd439`, Wave 1-2):** N/A
  - **v1 Release Gate / Budget:** **`<= 85 KiB` gzip** (`48 + 24 + 5 + 5 = 82 KiB` + margin); actual cold HTTP transfer recorded separately
  - **Measurement Procedure / Scope:** Measured via `gzip -6` per asset + recorded live HTTP transfer
- **Dev hot-reload latency (loopback, 30 runs):**
  - **Measured Baseline (`041fd439`, Wave 1-2):** Compile only: `7-18 ms` (`alienpic_v2.aln`)
  - **v1 Release Gate / Budget:** Compile `<= 25 ms`, WS binary transfer `<= 2 ms`, Wasm `hot_reload` `<= 3 ms`, **watcher-event-to-commit p95 `<= 35 ms`**, **watcher-event-to-rAF-callback (presentation proxy) p95 `<= 55 ms`**
  - **Measurement Procedure / Scope:** Timed from dev-server watcher event timestamp to Wasm commit and post-commit `requestAnimationFrame` callback on Chromium loopback

### 1.2 Explicit Three-Engine Lane Split (Non-Overlapping)

- **Lane 1: Document & Server Web:**
  - **Engine:** **AlienWeb** (`lib/web/`: SSR HTML, `web.live`, `ALNR v1`/JSON RPC)
  - **Primary Use Cases:** Content sites, SEO pages, docs, auth/cookies/CSRF, CRUD dashboards, APIs
  - **Why This Lane:** Native HTML/CSS layout (Grid/media queries/RTL/text selection) + high-throughput Alien HTTP/RPC server (`docs/designs/web/alien-web-design.md`). Never force document sites through fixed-frame `q4` layout.
- **Lane 2: Cross-Platform Apps & Interactive Islands:**
  - **Engine:** **Alien-UI** (`ext/touch/core/` on iOS UIKit, Android Views, and Web `alien_touch_vm.wasm` + thin JS `AMBP v1` DOM host)
  - **Primary Use Cases:** Single-source iOS + Android + Web apps (**AlienPic**), 10K-photo virtualized feeds, offline-first PWAs, zero-device browser playground, sandboxed SDUI widgets
  - **Why This Lane:** One `.aln` app (`<= 12 KiB` `.ambc`), identical integer Flexbox/LazyList layout algorithm with host-supplied font metrics, `<= 85 KiB` gzipped web shell, 100% static GitHub Pages compatible, `<= 35 ms` p95 watcher-event-to-commit dev WS reload.
- **Lane 3: Heavy Browser Compute & Typed RPC:**
  - **Engine:** **Alien `--target wasm32-web`** (`lib/web/wasm_rpc.aln`, parsers, codecs)
  - **Primary Use Cases:** Typed `ALNR v1` browser clients, Markdown/crypto/ML compute modules
  - **Why This Lane:** Full Alien language (floats, closures, maps) without UI reconciler overhead.

**Explicit Scope Deferrals (v2):** Production AOT-to-Wasm (`-DALIEN_TOUCH_EMBED_AOT` targeting `wasm32`) and `native.media_pick` (handle-based binary media transfer) are deferred to v2. v1 standardizes on `alien_touch_vm.wasm` for Web alongside VM + AOT C11 + Direct ARM64 on iOS/Android.

### 1.3 Hard Repository Invariants

- **Zero core compiler (`src/`) or core stdlib (`lib/*.aln` outside `lib/`) modifications.**
- **Zero breaking changes** to `AM_PROFILE_LEGACY_V1` (Wave 1-2) or `AM_PROFILE_WAVE3_V1` (Wave 3).
- **100% pure `--caps none --strict-types`** for all new `lib/touch/*.aln` and `lib/web/` core modules (zero `!dyn`).
- **Four-engine differential parity** (`app.aln` pure reference, `am_vm.c`, `aot_c11.aln`, `aot_arm64.aln`) given identical `AMEV` and `AMMR` wire inputs.
- **Wave R0 module hygiene:** new `lib/**/*.aln <= 2,000 LOC`, new functions `<= 150 LOC`, `alien-fmt --check` and `./build/alien-test --only 0` clean.
- **Release strip invariant:** `-DALIEN_TOUCH_RELEASE` builds (iOS, Android, and Release `.wasm`) contain zero hot-reload symbols or exports, and static web bundles exclude dev hot-reload modules completely.

---

## 2. Profile & Protocol Extensions (`AM_PROFILE_UI_V1`)

All Alien-UI protocol additions are strictly additive over Wave 1-2 (`ext/touch/core/am_protocol.h`) and Wave 3 (`docs/designs/touch/touch-wave3.md` §A), gated behind a new immutable profile enum **`AM_PROFILE_UI_V1 = 2`**.

### 2.1 Profile Admission & Bindability Matrix (Enforced at Every Boundary)

- **`AM_PROFILE_LEGACY_V1`:**
  - **ID:** `0`
  - **Views (`0..N-1`):** `12` (`0..11`)
  - **Scalar Props:** `1..17`
  - **String Props:** `100..105`
  - Admitted Wire Events (Ingress; **NEVER `<= max`**): `{1..9}`
  - **Bindable Events (`AM_BP_BIND_EVENT` / VNode):** `{2, 3, 4, 5, 6}` (per Wave 1-2)
  - **Admitted Effects / Caps:** `{1..5}` / `0x01..0x10`
- **`AM_PROFILE_WAVE3_V1`:**
  - **ID:** `1`
  - **Views (`0..N-1`):** `12` (`0..11`)
  - **Scalar Props:** `1..22`
  - **String Props:** `100..107`
  - Admitted Wire Events (Ingress; **NEVER `<= max`**): `{1..9, 11..14}`
  - **Bindable Events (`AM_BP_BIND_EVENT` / VNode):** `{2, 3, 4, 5, 6, 11, 12}` (per Wave 3 §A.4)
  - **Admitted Effects / Caps:** `{1..5}` / `0x01..0x10`
- **`AM_PROFILE_UI_V1`:**
  - **ID:** **`2`**
  - **Views (`0..N-1`):** **`13` (`0..12`)**
  - **Scalar Props:** **`1..29`**
  - **String Props:** **`100..109`**
  - Admitted Wire Events (Ingress; **NEVER `<= max`**): **`{1..9, 11..18}`**
  - **Bindable Events (`AM_BP_BIND_EVENT` / VNode):** **`{2, 3, 4, 5, 6, 11, 12, 15, 16, 17, 18}`** (`18` on `AM_VIEW_NATIVE` ONLY)
  - **Admitted Effects / Caps:** **`{1..6}` / `0x01..0x20`**

**Normative Admission Boundaries (Fail-Closed, Zero State Mutation on Reject):**
1. **Instance creation:** `am_app_init_with_config_profile(profile, host_policy_mask, slab, slab_bytes, cfg)` / `app-init-profile(...)`. Unknown `profile` (`∉ {0, 1, 2}`) returns `NULL` / `Err(AM_ERR_INVALID)` before allocation. `profile` is immutable for the instance's lifetime.
2. **Bytecode verification & AOT registration:** `am_bc_verify_profile(profile, ...)` and `am_app_register_aot` MUST reject any `cap_mask` bit outside the profile's admitted mask (`AM_CAP_NATIVE = 0x20U` rejected with `AM_ERR_VERIFY` under `LEGACY_V1` and `WAVE3_V1`).
3. **VNode tree & layout validation (`am_layout.c` / `layout.aln`):** Enforces view kind `< effective_view_count(profile)`, prop ID membership, prop target-kind restrictions, prop value bounds, bindable event set membership (`AM_EV_NATIVE_EVENT` restricted to `AM_VIEW_NATIVE`), `AM_VIEW_NATIVE` leaf & non-`LazyList` invariants, mandatory `AM_PROP_NATIVE_KIND`, unconditional aggregate `NATIVE_CONFIG` cap, and `FULL_RESET` size fit (§3.1). Violations roll back the turn with `AM_ERR_INVALID` / `AM_ERR_CAP_DENIED` / `AM_ERR_OOM`.
4. **Event ingress (`am_amev_decode_profile` + `process_event` + `run_update`):** Enforces explicit ingress event-kind set membership for `app->profile` at decode AND defense-in-depth in `run_update`. **Event ID `10` is permanently unoccupied across ALL profiles** (`AmProtocol.EV_TEXT_SUBMIT=10` legacy Java-only token) and unconditionally rejected in `AMEV`, `AM_BP_BIND_EVENT`, and VNode bindings.
5. **Effect creation (`add_effect` / `app.aln`):** Enforces profile membership of effect kind, dual capability gate (`slot->cap_mask & host_policy_mask & cap`), and strict payload framing.
6. **Host patch decode (`iOS`/`Android`/`Web`):** Each host binds its negotiated `profile` at `AmApp` creation and rejects any view kind, prop ID, or bound event kind outside that negotiated profile during Phase 1 validation (§4.2).

**Single Source of Truth Codegen (Delivered in Phase 0 Freeze):**
`lib/touch/proto_ids.aln` is the single authoritative registry (including all status codes: `AM_OK=0`, `AM_STATUS_MEASURE_PENDING=1`, `AM_STATUS_PATCH_PENDING=2`, `AM_ERR_INVALID=-1`, `AM_ERR_OOM=-7`, `AM_ERR_PENDING=-16`, `AM_ERR_EFFECTS_PENDING=-17`, `AM_ERR_EFFECT_CAP=-19`, `AM_ERR_BUSY=-21`, `AM_ERR_VERIFY=-22`, `AM_ERR_CAP_DENIED=-23`, `AM_ERR_UTF8=-24`, `AM_ERR_POLICY_DENIED=-25`, `AM_ERR_DISPATCH_FAILED=-26`, `AM_ERR_CANCELLED=-30`, `AM_ERR_UNAVAILABLE=-31`). `lib/touch/gen_proto_ids.aln` (`--check` CI gate) generates/verifies the synchronized constant blocks and explicit profile-admission predicates in `ext/touch/core/am_protocol.h`, `ext/touch/android/.../AmProtocol.java`, and `ext/touch/web/am_web_protocol.mjs`.

### 2.2 Complete Non-Colliding Protocol Registry (`AM_PROFILE_UI_V1`)

#### A. View Kinds (`AM_VIEW_*`)

- **`AM_VIEW_BOX .. AM_VIEW_SPACER`:**
  - **ID:** `0..11`
  - **Profile Floor:** `LEGACY_V1`
  - **Tree & Layout Invariants:** Unchanged
- **`AM_VIEW_NATIVE`:**
  - **ID:** **`12`**
  - **Profile Floor:** **`UI_V1`**
  - **Tree & Layout Invariants:** **Leaf node ONLY** (`children` MUST be empty; non-empty -> `AM_ERR_INVALID`). **Disallowed inside `AM_VIEW_LAZY_LIST` row subtrees in v1** (`AM_ERR_INVALID`). **Mandatory non-empty `AM_PROP_NATIVE_KIND`** (`AM_ERR_INVALID` if absent/empty). **Intrinsic layout size is `(0, 0)`**: sized strictly by `Style` constraints in `am_layout.c`, **zero `AMMQ`/`AMMR` queries**. In `am_reconcile.c`, `AM_PROP_NATIVE_KIND` is part of node match identity: changing `NATIVE_KIND` on the same key MUST emit `AM_BP_DESTROY` + `AM_BP_CREATE` (hosts never perform in-place kind swaps).

Keep `AM_VIEW_KIND_COUNT = 12` for legacy callers; add `AM_VIEW_KIND_COUNT_UI = 13`.

#### B. Scalar i32 Properties (`AM_PROP_*`, Open Slot `23..99`)

Wave 1-2 owns `1..17`. Wave 3 owns `18..22`. Alien-UI v1 allocates **`23..29`**:

- **`AM_PROP_SCALE_Q8`:**
  - **ID:** `23`
  - **Default:** `256` (1.0×)
  - **Valid Range & Target:** `[16, 4096]` (0.0625×..16.0×); any node
  - **Semantics:** Compositor uniform scale around layout center `(w/2, h/2)`. Visual-only.
- **`AM_PROP_TRANSLATE_X_Q4`:**
  - **ID:** `24`
  - **Default:** `0`
  - **Valid Range & Target:** `[AM_Q4_COORD_MIN, AM_Q4_COORD_MAX]`; any node
  - **Semantics:** Compositor horizontal translation in logical Q4 points. Visual-only.
- **`AM_PROP_TRANSLATE_Y_Q4`:**
  - **ID:** `25`
  - **Default:** `0`
  - **Valid Range & Target:** `[AM_Q4_COORD_MIN, AM_Q4_COORD_MAX]`; any node
  - **Semantics:** Compositor vertical translation in logical Q4 points. Visual-only.
- **`AM_PROP_ROTATE_Q4`:**
  - **ID:** `26`
  - **Default:** `0`
  - **Valid Range & Target:** `[-5760, 5760]` (±360° in 1/16°); any node
  - **Semantics:** Compositor 2D rotation around layout center `(w/2, h/2)`. **Positive = clockwise in y-down coordinates** (identical across UIKit, Android, CSS `rotate()`). Visual-only.
- **`AM_PROP_ANIM_DURATION_MS`:**
  - **ID:** `27`
  - **Default:** `0` (instant)
  - **Valid Range & Target:** `[0, 10000]`; any node
  - **Semantics:** Compositor transition duration (ms) for visual property diffs (§2.2.F).
- **`AM_PROP_ANIM_CURVE`:**
  - **ID:** `28`
  - **Default:** `0`
  - **Valid Range & Target:** `{0=linear, 1=ease_in_out, 2=spring_snappy, 3=spring_bouncy}`; any node
  - **Semantics:** Easing/spring curve paired with `AM_PROP_ANIM_DURATION_MS`.
- **`AM_PROP_SHEET_DETENT`:**
  - **ID:** `29`
  - **Default:** `0`
  - **Valid Range & Target:** `{0=large, 1=medium, 2=medium_and_large}`; valid on any node, **effective only on `AM_PRES_SHEET` roots**
  - **Semantics:** Controls sheet detent (§2.2.G). Out-of-range fails with `AM_ERR_INVALID`; valid values on non-sheet roots are harmlessly ignored.

**Canonical Transform Order, Host Units, Frame Isolation & Exact Pinch Mathematics (Normative):**
1. **Matrix composition:** Around layout-box center `(w/2, h/2)`:
   `M = Translate(tx_q4 / 16, ty_q4 / 16) * Rotate(rot_q4 / 16 deg) * Scale(scale_q8 / 256)`.
   - **iOS (`CGAffineTransform` exact construction):** CoreGraphics `CGAffineTransformTranslate`/`Rotate`/`Scale` post-multiply onto the receiver, so hosts **MUST** construct `M` as:
     ```objc
     CGAffineTransform t = CGAffineTransformIdentity;
     t = CGAffineTransformTranslate(t, txPt, tyPt);
     t = CGAffineTransformRotate(t, rotRad);
     t = CGAffineTransformScale(t, scale, scale);
     ```
     **3-Host Golden Point Vector:** Mapping local point `(100, 40)` on a `200 × 100` node (center `(100, 50)`) under `T(30, -20) * R(+30°) * S(2.0)` MUST produce **`(140.000, 12.679)` relative to the node's layout frame origin** within `epsilon = 1e-3 pt` on iOS, Android, and Web!
   - **iOS frame safety:** `AMUIKitHost.m` **MUST** apply `AM_BP_SET_FRAME` exclusively via `view.bounds = CGRectMake(0, 0, w_pt, h_pt)` and `view.center = CGPointMake(x_pt + w_pt * 0.5, y_pt + h_pt * 0.5)` (with `layer.anchorPoint = (0.5, 0.5)`), NEVER `view.frame`.
   - **Android units & pivot:** `px = (q4 / 16.0f) * density` for frames and `TRANSLATE_X/Y_Q4`; recompute `view.setPivotX(w_px * 0.5f)` and `view.setPivotY(h_px * 0.5f)` on EVERY `AM_BP_SET_FRAME` and view reuse.
   - **Web frame isolation:** `1 CSS px = 16 Q4`. Position layout frames strictly via CSS `left`, `top`, `width`, `height` (NEVER `transform`), reserving CSS `transform` (`transform-origin: 50% 50%`; `translate3d(tx px, ty px, 0) rotate(rot deg) scale(s)`) exclusively for app visual transforms and WAAPI animations.
2. **Clipping container:** Transformed content that scales outside bounds (e.g., AlienPic zoomed photos) MUST sit inside a **fixed, untransformed outer clipping container** (`AM_PROP_CLIP = 1`) so the clip boundary remains pinned to the card slot.
3. **Exact coordinate spaces & fixed-point pinch anchor mathematics:**
   - Hit-testing uses OS/browser presented hit-testing.
   - **`AM_EV_DOUBLE_TAP.(x_q4, y_q4)`:** Captured at the tap event instant by inverting the target node's current committed (model) transform chain into the target's untransformed layout box.
   - **`AM_EV_PINCH.(focal_x_q4, focal_y_q4)`:** Captured in the target node's untransformed layout box by inverting the committed transform chain **captured at `phase = 0 (begin)`** (`s0`, `rot0`, frozen for the gesture session). Both coordinates are **signed Q4**.
   - **Normative Fixed-Point Pinch-Anchor Calculation (`lib/touch/dsl.aln`):**
     Helper `(pinch-translate-delta t0x t0y s0 rot0 scale_q8 min_s_q8 max_s_q8 f0x f0y dfx dfy w_q4 h_q4)` takes begin translation `(t0x, t0y)`, begin scale `s0` (Q8), begin rotation `rot0` (Q4 deg), relative `AM_EV_PINCH.arg0` `scale_q8` (Q8, `256 = 1.0x`), **effective app scale clamp bounds `[min_s_q8, max_s_q8]`** (clamped within `[16, 4096]`; e.g., `[256, 1024]` for AlienPic feed cards so translation ALWAYS solves for the exact rendered scale!), begin focal `(f0x, f0y)`, focal drift `(dfx, dfy)`, and node layout dimensions `(w_q4, h_q4)`, returning **`(s_eff, tx_q4, ty_q4)`** using exact 59-bit signed integers (preserving half-Q4 centers for odd `w_q4`/`h_q4` via Q5 doubling):
     1. Clamp bounds safely into `[16, 4096]`: `lo = clamp(min_s_q8, 16, 4096)`, `hi = clamp(max_s_q8, 16, 4096)`; if `lo > hi`, swap `(lo, hi) = (hi, lo)` (total, trap-free). Compute effective rendered scale `s_eff = clamp(trunc_div(s0 * scale_q8, 256), lo, hi)`.
     2. Unrotated Q5 displacement (exact for odd `w_q4`/`h_q4` since `2 * center = w_q4`):
        `ux_q5 = trunc_div(2 * s0 * dfx + (s0 - s_eff) * (2 * f0x - w_q4), 256)`
        `uy_q5 = trunc_div(2 * s0 * dfy + (s0 - s_eff) * (2 * f0y - h_q4), 256)`
     3. Reduce `rot0` (`[-5760, 5760]`) to `a = ((rot0 % 5760) + 5760) % 5760` (`0..5759`), split `d = a / 16` (`0..359`), `f = a % 16` (`0..15`), and define `cos_deg(k)` from the frozen 91-entry Q16 quarter-wave cosine table (`cos_q16[k] = round(cos(k * pi / 180) * 65536)` for `k = 0..90`; symmetry: `91..180 -> -cos_q16[180 - k]`, `181..270 -> -cos_q16[k - 180]`, `271..359 -> cos_q16[360 - k]`; `sin_deg(k) = cos_deg((k + 270) % 360)`). Interpolate between `a_val = cos_deg(d)` and `b_val = cos_deg((d + 1) % 360)` (and identically for `sin_deg`) via the **exact frozen expression** `interp_q16(a_val, b_val, f) = a_val + trunc_div((b_val - a_val) * f, 16)`. Rotate `(ux_q5, uy_q5)`: `rx = ux_q5 * cos_q16 - uy_q5 * sin_q16`, `ry = ux_q5 * sin_q16 + uy_q5 * cos_q16`, then `dtx = trunc_div(rx, 131072)`, `dty = trunc_div(ry, 131072)`.
     4. Add to `t0` and clamp **final** `(t0x + dtx, t0y + dty)` to `[AM_Q4_COORD_MIN, AM_Q4_COORD_MAX]`.
     Golden vectors verify `s0 ∈ {256, 512} × rot0 ∈ {0°, 30°, 90°, -37.5°, 135.25°, 359.5°, -360°}` (including wraparound `d = 359` and descending fractional-degree rounding), moving focal points, odd `w_q4`/`h_q4`, nonzero `t0` saturation, inverted clamp bounds, AND off-center AlienPic scale clamp limits (`[256, 1024]`)!
   - **`AM_EV_PAN.(dx_q4, dy_q4)` and `vel_packed` (`vx, vy` in logical pt/CSS px per sec):** Measured in the **target node's PARENT (untransformed) coordinate space** (inverting **ancestors' committed transforms captured at `phase = 0 (begin)`**, never dividing by the target's own scale/rotation).

#### C. UTF-8 String Properties (`AM_PROP_*`, Open Slot `108+`)

Wave 1-2 owns `100..105`. Wave 3 owns `106..107`. Alien-UI v1 allocates **`108..109`**:

- **`AM_PROP_NATIVE_KIND`:**
  - **ID:** `108`
  - **Default:** **Required on `AM_VIEW_NATIVE`**
  - **Grammar & Target:** `AM_VIEW_NATIVE` only; ASCII `[a-z0-9._-]{1,64}`
  - **Semantics:** Immutable identity selecting a pre-registered trusted host factory. Absent/empty or invalid grammar on `AM_VIEW_NATIVE`, or present on any other view kind, fails with `AM_ERR_INVALID`.
- **`AM_PROP_NATIVE_CONFIG`:**
  - **ID:** `109`
  - **Default:** absent (`""`)
  - **Grammar & Target:** `AM_VIEW_NATIVE` only; valid UTF-8, `0..8,192` bytes, no NUL (`0x00`)
  - **Semantics:** Structured config forwarded to `updateConfig(str)`. `AM_BP_UNSET_PROP 109` invokes `updateConfig("")`. Subject to unconditional aggregate cap (§3.1). Factory MUST validate schema strictly and NEVER pass bytes to `eval`, `innerHTML`, shell, or raw paths.

#### D. Exact `AMEV` 44-Byte Wire Layout & 8-Field `AM_EVENT_TYPE_ID = 0x7D00` ABI

All events share the frozen 44-byte `AMEV` record header (`am_codec.c`) and the exact 8-field `AM_EVENT_TYPE_ID = 0x7D00` `AmVal` struct (`am_runtime.c:run_update`), with ZERO VM/AOT ABI changes:

- **`0`:**
  - **Wire Type:** `u8`
  - **Field Name:** `kind`
  - **Mapping in `AM_EVENT_TYPE_ID = 0x7D00`:** Out-of-band struct tag `(0x7D00 << 16) | kind`
  - **Signedness / Accessor:** `ev-kind` (NOT in `f[0..7]`)
- **`1`:**
  - **Wire Type:** `u8`
  - **Field Name:** `_pad`
  - **Mapping in `AM_EVENT_TYPE_ID = 0x7D00`:** Wire-only (MUST be `0`)
  - **Signedness / Accessor:** n/a
- **`2..3`:**
  - **Wire Type:** `u16`
  - **Field Name:** `str_len`
  - **Mapping in `AM_EVENT_TYPE_ID = 0x7D00`:** Trailing UTF-8 byte length (`0..4096` for UI v1)
  - **Signedness / Accessor:** n/a
- **`4..7`:**
  - **Wire Type:** `u32`
  - **Field Name:** `target_node_id`
  - **Mapping in `AM_EVENT_TYPE_ID = 0x7D00`:** **`f[0]`** (`i59`, non-negative `u32`)
  - **Signedness / Accessor:** `ev-target-node-id`
- **`8..11`:**
  - **Wire Type:** `u32`
  - **Field Name:** `handler_id`
  - **Mapping in `AM_EVENT_TYPE_ID = 0x7D00`:** **`f[1]`** (`i59`, non-negative `u32`)
  - **Signedness / Accessor:** `ev-handler-id`
- **`12..15`:**
  - **Wire Type:** `u32`
  - **Field Name:** `timestamp_ms`
  - **Mapping in `AM_EVENT_TYPE_ID = 0x7D00`:** Wire-only metadata (NOT in `f[0..7]`)
  - **Signedness / Accessor:** n/a
- **`16..23`:**
  - **Wire Type:** `i64`
  - **Field Name:** `arg0`
  - **Mapping in `AM_EVENT_TYPE_ID = 0x7D00`:** **`f[2]`** (**SIGNED `i59`**; checked `am_i_mob_in_range`)
  - **Signedness / Accessor:** `ev-arg0`
- **`24..27`:**
  - **Wire Type:** `u32`
  - **Field Name:** `arg1_u`
  - **Mapping in `AM_EVENT_TYPE_ID = 0x7D00`:** **`f[3]`** (**UNSIGNED `u32`**, zero-extended to `i59`)
  - **Signedness / Accessor:** `ev-arg1` (signed values packed as two's-complement `u32` bits & unpacked via DSL helper)
- **`28..31`:**
  - **Wire Type:** `i32`
  - **Field Name:** `arg2`
  - **Mapping in `AM_EVENT_TYPE_ID = 0x7D00`:** **`f[4]`** (**SIGNED `i32`**, sign-extended to `i59`)
  - **Signedness / Accessor:** `ev-arg2`
- **`32..35`:**
  - **Wire Type:** `u32`
  - **Field Name:** `arg3_u`
  - **Mapping in `AM_EVENT_TYPE_ID = 0x7D00`:** **`f[5]`** (**UNSIGNED `u32`**, zero-extended to `i59`)
  - **Signedness / Accessor:** `ev-arg3` (`origin_view_epoch` / `origin_code_epoch`)
- **`36..39`:**
  - **Wire Type:** `u32`
  - **Field Name:** `arg4_u`
  - **Mapping in `AM_EVENT_TYPE_ID = 0x7D00`:** **`f[6]`** (**UNSIGNED `u32`**, zero-extended to `i59`)
  - **Signedness / Accessor:** `ev-arg4`
- **`40..43`:**
  - **Wire Type:** `u32`
  - **Field Name:** `aux_seq`
  - **Mapping in `AM_EVENT_TYPE_ID = 0x7D00`:** Wire-only metadata (**MUST be `0`** for events `15..18`)
  - **Signedness / Accessor:** n/a
- **`44..44+str_len`:**
  - **Wire Type:** `utf8`
  - **Field Name:** `str`
  - **Mapping in `AM_EVENT_TYPE_ID = 0x7D00`:** **`f[7]`** (`AM_NIL` for non-string events; **ALWAYS a UTF-8 string including `""` when `str_len == 0`** for `{TEXT_CHANGE, EFFECT_RESULT, DEEP_LINK, NATIVE_EVENT}`)
  - **Signedness / Accessor:** `ev-text`

**New Events (`15..18`, Permanent Hole `10` Never Admitted, `AM_EV_KIND_MAX_UI = 18`):**

- **`AM_EV_PINCH`:**
  - **ID:** `15`
  - **Bindable Target:** Any node (nonzero target+handler)
  - **`f[2]` (`arg0`, signed):** `scale_q8` in `[16, 4096]` (**cumulative relative to `begin`**; hosts divide out initial OS scale so `begin` ALWAYS emits `256`)
  - **`f[3]` (`arg1_u`, unsigned u32):** `focal_x_q4` as two's-complement `u32` bits of **signed `i32`** in `[AM_Q4_COORD_MIN, AM_Q4_COORD_MAX]` (decoded via `(pinch-fx ev)`)
  - **`f[4]` (`arg2`, signed i32):** `focal_y_q4` signed `i32` in `[AM_Q4_COORD_MIN, AM_Q4_COORD_MAX]`
  - **`f[5]` (`arg3_u`, u32):** `origin_view_epoch`
  - **`f[6]` (`arg4_u`, u32):** `phase` in `{0=begin, 1=change, 2=end, 3=cancel}`
  - **`f[7]` (`str`):** `AM_NIL` (`str_len=0`)
- **`AM_EV_PAN`:**
  - **ID:** `16`
  - **Bindable Target:** Any node (nonzero target+handler)
  - **`f[2]` (`arg0`, signed):** `dx_q4` in `[MIN, MAX]` (**cumulative** since `begin` in **parent space**; `begin` emits `0`)
  - **`f[3]` (`arg1_u`, unsigned u32):** `vel_packed`: `(((uint32_t)(uint16_t)(int16_t)vx_pt_s) << 16) | (uint32_t)(uint16_t)(int16_t)vy_pt_s` (**logical pt/CSS px per sec**, clamped `[-32767, 32767]`, `0` on `begin`/`cancel`)
  - **`f[4]` (`arg2`, signed i32):** `dy_q4` in `[MIN, MAX]` (**cumulative** since `begin` in **parent space**; `begin` emits `0`)
  - **`f[5]` (`arg3_u`, u32):** `origin_view_epoch`
  - **`f[6]` (`arg4_u`, u32):** `phase` in `{0=begin, 1=change, 2=end, 3=cancel}`
  - **`f[7]` (`str`):** `AM_NIL` (`str_len=0`)
- **`AM_EV_DOUBLE_TAP`:**
  - **ID:** `17`
  - **Bindable Target:** Any node (nonzero target+handler)
  - **`f[2]` (`arg0`, signed):** `x_q4` in `[AM_Q4_COORD_MIN, AM_Q4_COORD_MAX]` (target untransformed layout box at tap instant)
  - **`f[3]` (`arg1_u`, unsigned u32):** `0` (MUST be `0`)
  - **`f[4]` (`arg2`, signed i32):** `y_q4` in `[AM_Q4_COORD_MIN, AM_Q4_COORD_MAX]` (target untransformed layout box at tap instant)
  - **`f[5]` (`arg3_u`, u32):** `origin_view_epoch`
  - **`f[6]` (`arg4_u`, u32):** `0` (MUST be `0`)
  - **`f[7]` (`str`):** `AM_NIL` (`str_len=0`)
- **`AM_EV_NATIVE_EVENT`:**
  - **ID:** `18`
  - **Bindable Target:** **`AM_VIEW_NATIVE` ONLY** (binding on non-native node rejected with `AM_ERR_INVALID` at view validation)
  - **`f[2]` (`arg0`, signed):** `event_code` pinned to **signed `int32_t`** (`[-2147483648, 2147483647]`, lossless across C/Alien/Java/JS `Number`)
  - **`f[3]` (`arg1_u`, unsigned u32):** `arg1_u` (`0..4294967295`)
  - **`f[4]` (`arg2`, signed i32):** `arg2` (`[-2147483648, 2147483647]`)
  - **`f[5]` (`arg3_u`, u32):** `origin_view_epoch`
  - **`f[6]` (`arg4_u`, u32):** `0` (MUST be `0`)
  - **`f[7]` (`str`):** Valid UTF-8 string `0..4,096` B, no NUL (`0x00`); **`""` when `str_len == 0`**

**Normative Gesture, Pre-Publication Ledger & Ordering Rules:**
1. **`committed_view_epoch` & per-event silent ingress drops:** `committed_view_epoch` advances **only on `AMBP_FLAG_FULL_RESET`**. Inside `process_event`, stale `arg3_u != committed_view_epoch`, missing `target_node_id`, wrong target kind for `NATIVE_EVENT`, or mismatched `(kind, handler_id)` binding is **silently dropped per-event (`AM_OK` from `process_event`, zero `update` call, zero state mutation)** identically across all 4 engines; the enclosing `am_app_step` batch still finishes normally via `am_turn_view_and_pipeline` returning `1` (`AM_STATUS_MEASURE_PENDING`) or `2` (`AM_STATUS_PATCH_PENDING`), never `0` (whereas `am_app_step == 0` occurs exclusively on `step_inner`'s damped stale-mismatch no-op, §4.1). Structural/wire violations fail the batch with `AM_ERR_INVALID` / `AM_ERR_UTF8`.
2. **Separated `mount_gen` vs. `bind_gen`:** `mount_gen` increments on create/destroy/replace/`FULL_RESET`; `bind_gen` increments whenever `AM_EV_NATIVE_EVENT` is added, unbound, or rebound to a different `handler_id` (preserving `mount_gen` on surviving widgets). `emitEvent` captures `mount_gen` and snapshots live `(mount_gen, bind_gen)` on invocation (queueing non-reentrantly if raised during Phase 3 publication), revalidating BOTH generations before encoding `AMEV`.
3. **Immutable Non-Failing Active Gesture Ledger & Failure-Atomic Cancel Handoff:**
   - The host continuously maintains an **immutable active-gesture ledger `liveActiveGestures = [(node_id, kind)]`** updated copy-on-write whenever a gesture session begins, ends, or cancels outside Phase 3 (if a copy-on-write allocation outside Phase 3 fails with OOM, transition directly to `FAULTED`). During Phase 1 validation of an ordinary patch, the host pre-computes `nextLiveActiveGestures` (retaining ONLY sessions whose `(node_id, kind)` recognizers survive the patch); for `FULL_RESET`, `nextLiveActiveGestures = EMPTY_LEDGER`.
   - Because `liveActiveGestures` and `nextLiveActiveGestures` are materialized BEFORE Phase 3 begins, capturing `prePublishActiveGestures = liveActiveGestures` at Phase 3 entry, promoting on exception, and swapping `liveActiveGestures = nextLiveActiveGestures` upon successful Phase 3 publication are all **non-throwing O(1) reference assignments** (retiring destroyed/unbound/reset sessions immediately so a second consecutive reset without an intervening `begin` never replays stale cancels!).
   - On `FULL_RESET`, **OR unconditionally on ANY Phase 3 infrastructure exception** (matching §4.2!), the host promotes `prePublishActiveGestures` into `preResetActiveGestures` via O(1) reference assignment (ONLY if `preResetActiveGestures` is currently empty, never overwriting a saved snapshot across recovery retries!).
   - ONLY AFTER `FULL_RESET` Phase 3 publication succeeds at the NEW `committed_view_epoch`, the host builds the complete `cancelBatch` array in memory FIRST (one valid synthesized `phase = 3 (cancel)` record per `(node_id, kind)` in `preResetActiveGestures` whose `node_id` still exists **AND still binds that exact `kind`** in the rebuilt tree, using the rebuilt `handler_id`; `PINCH`: `arg0 = 256, arg1_u = 0, arg2 = 0, arg3_u = new_view_epoch, arg4_u = 3, aux_seq = 0, str_len = 0`; `PAN`: `arg0 = 0, arg1_u = 0, arg2 = 0, arg3_u = new_view_epoch, arg4_u = 3, aux_seq = 0, str_len = 0`), **atomically commits the complete `cancelBatch` into the non-reentrant cancel queue BEFORE clearing `preResetActiveGestures`** (so if building or enqueueing throws, `preResetActiveGestures` stays intact and the cancel queue stays unmodified!). Both `preResetActiveGestures` and the non-reentrant cancel queue are cleared explicitly on terminal `FAULTED` and `destroy`.
   - **Exact post-`FULL_RESET` execution order (applies to EVERY successful `FULL_RESET` publication: both clean non-recovery reload/reset AND recovery reset!):** (1) Phase 4 dispatches committed Phase 2 FIFO effects (`permit = null` on recovery), (2) the host executes all enqueued post-reset cancel turn(s), (3) fresh user input resumes! Apps MUST ALSO treat `phase = 0 (begin)` as a full reset of prior gesture state.
4. **Coalescing & Sync Event Ordering:** Coalesce **only `phase = 1 (change)`** to at most 1 per vsync frame. Before executing any direct synchronous DOM event inside its handler, the Web host synchronously flushes any pending rAF-coalesced continuous events (`SCROLL`/`PINCH`/`PAN`) as their own preceding turn (with `activationPermit = null`, §2.2.E.5), then **revalidates** that the direct event's target node and binding are still live after the flush before running the direct turn.
5. **TAP vs. DOUBLE_TAP Arbitration:** When a node binds BOTH `AM_EV_TAP` and `AM_EV_DOUBLE_TAP`, `AM_EV_TAP` is deferred until double-tap recognition fails (`require(toFail:)` on iOS, `OnDoubleTapListener.onSingleTapConfirmed` on Android, `300 ms` / `24 px` window on Web; OS double-tap timeouts are a permitted platform variation). When a node binds only `AM_EV_TAP`, `TAP` fires immediately (`0 ms`). **Activation-sensitive controls (Share, Copy Link, Open URL) MUST bind `TAP` only.**
6. **Frontend ADT Lowering (`lib/touch/fe*.aln`):** Read-only pattern-match ADT constructors `EvPinch`, `EvPan`, `EvDoubleTap`, `EvNativeEvent` under `AM_EVENT_TYPE_ID = 0x7D00` per Wave 3 §A.6 (`MEMkStruct(32000, ...)` stays unconditionally rejected).

#### E. Effects (`AM_EFF_NATIVE = 6`), Capability (`AM_CAP_NATIVE = 0x20U`) & Delivery Contract

1. **UTF-8 Framing (Independent Validation; Core Runs First):**
   ```text
   payload_str := <service_id> 0x0A <body>
     Split on the FIRST 0x0A (LF) byte.
     - service_id: bytes [0, lf), length 1..64, ASCII matching [a-z0-9._-]+
     - body:       bytes [lf+1, len), byte length 0..8,192 (validated independently FIRST!),
                   valid UTF-8, NUL (0x00) FORBIDDEN; subsequent 0x0A bytes permitted.
   ```
   Violations reject the turn in `add_effect` / `app.aln` with `AM_ERR_INVALID` / `AM_ERR_UTF8`, leaving zero effects or pending slots.
2. **Core Dual-Gate & `pending_async` Tracking:** Requires `(slot->cap_mask & AM_CAP_NATIVE) != 0 && (app->host_policy_mask & AM_CAP_NATIVE) != 0` (`AM_ERR_CAP_DENIED = -23`); sets `tracks = true` (`AM_PENDING_ASYNC_MAX = 256`, overflow -> `AM_ERR_EFFECT_CAP = -19`; `AMEF` buffer overflow -> `AM_ERR_OOM = -7`).
3. **Post-Commit Effect Intake, Clean ACK Sufficiency & Preservation Across Recovery (Normative):**
   - Effect intake executes in **Phase 2 immediately after proven `am_app_commit`** (§4.2):
     1. **Initial Read:** Call `rc = am_app_read_effects()`. The host MUST validate **`rc === AM_OK (0)` AND `out.status === AM_OK` AND valid bounds (`ptr + len <= mem.byteLength`)** before interpreting `AmWasmOut`. If `rc !== AM_OK` or `AmWasmOut` is invalid -> **terminal `FAULTED` immediately**. If valid `flags === NONE && len === 0`, intake succeeds immediately and **skips `am_app_ack_effects()`** (no effects to copy or ACK).
     2. **Idempotent Copy:** When `flags === HAS_EFFECTS`, copy `AMEF` bytes into a single staged host FIFO entry keyed by `(instance_gen, committed_code_epoch, committed_frame_seq)` (duplicate copy for same key is a no-op; host allocation failure -> `FAULTED` immediately).
     3. **ACK & Verification Probes:** Call `arc = am_app_ack_effects()` (allow **1 initial attempt + up to 2 retries** = `3` total attempts). **A direct clean return `arc === AM_OK (0)` proves ACK completion immediately (no probe needed).** On a non-`AM_OK` or uncertain return, before each retry (AND in **one final verification probe after attempt 3 if its return was non-`AM_OK`/uncertain**), call `prc = am_app_read_effects()`; a probe proves ACK complete **ONLY** when **`prc === AM_OK (0) && out.status === AM_OK && out.flags === NONE && out.len === 0`**. If any probe returns `prc !== AM_OK` or invalid `AmWasmOut`, OR if the final probe cannot prove ACK, **discard the staged FIFO entry without dispatch and transition immediately to terminal `FAULTED` (explicitly overriding the recovery retry budget; NEVER enters Recovery!)**.
   - **Preservation across recovery vs. retirement:** Snapshot recovery (`am_app_emit_recovery_reset`) preserves `committed_code_epoch` and `pending_async[]`, so the Phase 2 staged FIFO dispatches cleanly in Phase 4 after recovery succeeds (with **`activationPermit = null`** so recovered turns never borrow activation!). Code-changing `hot_reload` advances `committed_code_epoch` (core silently retires old completions). Terminal `FAULTED` / `destroy` cancels and retires all queued/in-flight effects without emitting completions.
   - **Live accepted work:** Each accepted tracked effect executes at most once and queues at most one non-reentrant `AM_EV_EFFECT_RESULT` (`arg1_u = effect_id`, `arg2 = AmStatus`, `arg3_u = origin_code_epoch`, `f[7] = utf8 detail`) guarded by an idempotent per-`effect_id` completion latch.
   - **Per-instance allowlist (default-deny):** Embedded widgets default to `AM_CAP_NONE` and empty service allowlist.
4. **Normative v1 Standard Service Schemas (`AM_EFF_NATIVE`):**
   - **Portable JSON Validation (all 3 hosts, shared accept/reject vectors):** All 3 v1 schemas are flat 1-level JSON objects with `<= 3` string keys. Before invoking `JSON.parse` / `NSJSONSerialization` / `org.json`, each host runs a ~30-line raw-text pre-parse scanner rejecting: (a) lone UTF-16 surrogate escapes (`\uD800..\uDBFF` not followed by `\uDC00..\uDFFF`, or unpaired `\uDC00..\uDFFF`); (b) duplicate decoded top-level keys; (c) non-object roots, unknown keys, non-string values, or decoded UTF-8 byte lengths exceeding per-field caps -> `AM_ERR_DISPATCH_FAILED (-26)` with zero OS side effects.
   - **Common `https_url` Component Grammar (golden accept/reject vectors across all 3 hosts):**
     1. Total `<= 2,048` UTF-8 bytes; zero ASCII control/whitespace (`<= 0x20` or `0x7F`); zero `\` backslash.
     2. Exact lowercase prefix `https://`.
     3. Split remainder at the **first occurrence of ANY of `/`, `?`, or `#`** (`https://example.com?q=a/b` splits authority `example.com` cleanly!): **authority** precedes it, **path/query/fragment** follow.
     4. **Authority:** MUST NOT contain `@`, `:`, `[`, or `]`; MUST be a lowercase ASCII LDH DNS host (`<= 253` B, `>= 2` `.`-separated labels of `1..63` chars `[a-z0-9-]`, no leading/trailing hyphen, **final TLD label MUST start with ASCII `[a-z]`**, rejecting all IPv4/IPv6 literals!).
     5. **Path/Query/Fragment:** Case-sensitive; `@` permitted (`https://example.com/@zorp` ACCEPT, `https://user@example.com/` REJECT); characters restricted to RFC 3986 unreserved/sub-delim/`/`/`:`/`@`/`?`/`=`/`&`/`#`/`%HH` (valid hex only).
   - **`native.share` (`activationSensitive: true`):** `{"title"?: utf8(<=120 B), "text"?: utf8(<=1024 B), "url"?: https_url}` (at least one of `text` or `url` required). Web error map: `AbortError -> -30`, `NotAllowedError -> -31`, `InvalidStateError -> -26`. **No silent clipboard fallback.**
   - **`native.clipboard` (`activationSensitive: true`):** `{"text": utf8(1..7800 B)}` (core checks `body <= 8,192 B` first; service checks decoded `text <= 7,800 B` second). Returns `0`, `-25`, `-26`, `-31`.
   - **`native.open_url` (`activationSensitive: true`):** `{"url": https_url}`. iOS: `UIApplication.open(_:options:completionHandler:)`; Android: `Intent.ACTION_VIEW`; Web: detached `<a href={validatedUrl} target="_blank" rel="noopener noreferrer">` + `.click()`, returning `0 (OK)` (strict `noopener` isolation preserved; verified across Chromium, WebKit, and Firefox; popup outcomes are non-observable without weakening opener isolation).
5. **Web Trusted-Provenance Single-Use `activationPermit` & Strict FIFO Order:**
   - `registerEffect(serviceId, handler, { activationSensitive = false })` marks activation-sensitive services (the 3 standard services set `activationSensitive: true`).
   - **Trusted issuance:** A host-owned single-use `activationPermit` is created **ONLY** inside a native browser `Event` listener where: (a) **`domEvent.isTrusted === true`** (scripted `el.click()` gets NO permit even if browser activation is live!), (b) `domEvent.type ∈ {"click", "pointerup", "touchend", "keydown"}`, AND (c) `navigator.userActivation?.isActive !== false`. Native widgets inherit activation ONLY by passing `domEvent` synchronously into `emitEvent(..., domEvent)` while the host verifies `domEvent.isTrusted === true` and `domEvent.eventPhase !== Event.NONE`.
   - **Strict FIFO ordering without stealing activation:**
     1. Flushed rAF turns execute Phases 1-4 **in strict FIFO order** with **`activationPermit = null`** (non-activation effects run in exact FIFO order; any `activationSensitive` effect returns `-31` without touching any browser API).
     2. Host revalidates that the direct event's target node and binding are still live after the flush.
     3. Host runs the direct turn with its single-use `activationPermit`, and unconditionally calls **`permit.revoke()` in a `finally` block** when synchronous Phase 4 returns (or before entering Recovery if Phase 3 throws!).
   - **Enforcement boundary:** Before invoking ANY `activationSensitive: true` effect handler, Phase 4 checks `permit?.tryConsume() === true && navigator.userActivation?.isActive !== false`; otherwise immediately queues `AM_ERR_UNAVAILABLE (-31)` WITHOUT invoking the handler or any browser API.

#### F. Compositor Animations (`AM_PROP_ANIM_DURATION_MS`, `AM_PROP_ANIM_CURVE`)

1. **v1 Animatable Property Set (Compositor-Only; `FRAME` Excluded in v1):**
   `AM_PROP_SCALE_Q8`, `AM_PROP_TRANSLATE_X_Q4`, `AM_PROP_TRANSLATE_Y_Q4`, `AM_PROP_ROTATE_Q4`, `AM_PROP_OPACITY_Q8`, `AM_PROP_BG_RGBA`.
2. **One-Shot Resolution, Suppression, Interruption & Overshoot Clamping:**
   - Resolve one final visual target per node from the complete Phase 1 descriptor; never animate `AM_BP_CREATE`, `AMBP_FLAG_FULL_RESET`, reparenting across parents, or `LazyList` row recycling (cancel & snap immediately).
   - Mid-flight updates on the same surviving node retarget from the current **presented** value toward the new committed value, terminating strictly at the exact committed model value.
   - For `OPACITY_Q8` and `BG_RGBA`, spring curves (`2`/`3`) clamp interpolated channels to `[0, 1]` / `[0, 255]` (or fall back to `ease_in_out` `1`). Apps emit `ANIM_DURATION_MS = 0` during active `PINCH`/`PAN` `begin|change` and `> 0` on `end|cancel`.
3. **Curve Definitions:** `0 = linear`, `1 = ease_in_out` (`cubic-bezier(0.42, 0, 0.58, 1)`), `2 = spring_snappy` (`zeta = 0.86`, `T = duration_ms / 1000`, `omega = 2*pi / T`), `3 = spring_bouncy` (`zeta = 0.62`, `T = duration_ms / 1000`, `omega = 2*pi / T`). iOS: `UISpringTimingParameters(mass: 1.0, stiffness: omega*omega, damping: 2*zeta*omega, initialVelocity: .zero)` in `UIViewPropertyAnimator`; Android: `SpringAnimation` (or `ValueAnimator` damped-oscillator interpolator in lean builds); Web: WAAPI `element.animate()` with 16-point `linear(...)` curve committing exact final styles. Reduced motion (`UIAccessibilityIsReduceMotionEnabled`, `!ValueAnimator.areAnimatorsEnabled()`, `prefers-reduced-motion: reduce`) clamps transform/spring durations to `0 ms` and color/opacity cross-fades to `<= 150 ms`.

#### G. Sheet Detents, Logical vs. Presented Height & Reconciled Web Modal History (`AM_PROP_SHEET_DETENT`)

- **Logical Content Height vs. Presented Detent Reachability:**
  `am_layout.c` / `layout.aln` lays out every `AM_PRES_SHEET` root node ONCE at deterministic **logical large content height** `sheet_large_h_q4 = max(0, vp.h - vp.safe_top - AM_SHEET_TOP_MARGIN_Q4)` (`AM_SHEET_TOP_MARGIN_Q4 = 864` = `54 pt`). Cross-host equality applies to this logical content height; presented detent heights behave as follows with **zero per-frame `AM_EV_VIEWPORT` events**:
  - **Web:** `large` drawer top gap is exactly `safe_top + 54px` (`bottom: 0; height: ${sheet_large_h}px`), `medium` shows ~50% height.
  - **iOS (iOS 15+ detents, app target iOS 17+):** Uses `UISheetPresentationControllerDetent.customDetentWithIdentifier:` sized to `sheet_large_h` for `large` (falling back to system `.largeDetent` if OS constrains height; if presented height exceeds `sheet_large_h`, harmless background slack is permitted below content).
  - **Android (lean zero-Material View build):** Pure Android-View bottom-sheet `Dialog` (`50%`/`100%` of `sheet_large_h`), intercepting Back/scrim tap without pre-dismissing.
  - **Universal scroll reachability:** On ALL three hosts, whenever the actual presented detent height is shorter than `sheet_large_h`, the host mounts the sheet root inside an internal vertical scroll container (`overflow-y: auto` / `UIScrollView` / `ScrollView`) sized to the presented detent so **100% of bottom content stays reachable at both `medium` and `large` detents**!
- **iOS Dismissal Delegate:** Sets `vc.isModalInPresentation = YES` and emits `AM_EV_NAV_POP` strictly from **`UIAdaptivePresentationControllerDelegate.presentationControllerDidAttemptToDismiss:`**.
- **Web Modal History State Machine (Destination-Correlated, bfcache-Safe, Zero Watchdog Race!):**
  - Host generates a unique per-tab `hostId` and monotonic `markerSeq`, tracking `activeMarkerSeq = 0` (`0` = no live marker) and `cleanupPending = false`. Before pushing the first modal marker, ensure the current base entry carries `{ ...(history.state || {}), amBase: true, hostId, amModal: false }` via `history.replaceState`. Owned modal markers carry `{ amModal: true, amBase: false, hostId, markerSeq }`.
  - **Init & `pageshow` (`event.persisted === true`, bfcache restore):**
    - First reset `cleanupPending = false` (a page frozen mid-`history.back()` may never receive that `popstate`), then branch on **current `modalCount`** AND **`history.state`**:
    - If **`modalCount === 0`**: set **`activeMarkerSeq = 0`**; if `history.state?.amModal === true`, clear in place via `history.replaceState({ ...history.state, amModal: false, amBase: true, hostId, markerSeq: 0 }, "")` (zero cross-document traversal!).
    - If **`modalCount >= 1`** (bfcache restored live JS heap with open modal(s)!): preserve open modal(s); if `history.state?.amModal === true` (whether stale or mismatched `hostId`/`markerSeq`), **reclaim in place** via `activeMarkerSeq = ++markerSeq; history.replaceState({ amModal: true, amBase: false, hostId, markerSeq: activeMarkerSeq }, "")` (**NEVER push on top of a stale modal marker!**); else (`!history.state?.amModal`, known non-modal base!), ensure base tagged `amBase` via `history.replaceState({ ...(history.state || {}), amBase: true, hostId, amModal: false }, "")`, then **`activeMarkerSeq = ++markerSeq; history.pushState({ amModal: true, amBase: false, hostId, markerSeq: activeMarkerSeq }, "")`**!
  - **Modal count transition `0 -> >=1` (opened):**
    - If `cleanupPending === true`: do NOT push yet (reconciled automatically when the in-flight cleanup `popstate` lands!).
    - Else if `activeMarkerSeq === 0`: ensure base tagged `amBase`, then `activeMarkerSeq = ++markerSeq`; `history.pushState({ amModal: true, amBase: false, hostId, markerSeq: activeMarkerSeq }, "")`.
  - **App/Escape/backdrop close `>=1 -> 0`:**
    - If `cleanupPending === true`: do nothing (in-flight `history.back()` reconciles against current `modalCount === 0`, handling open -> close -> open -> close within one `popstate` latency with ZERO dead marker!).
    - Else if `activeMarkerSeq > 0`: `activeMarkerSeq = 0`; `cleanupPending = true`; `history.back()`.
  - **On `popstate(event)` (Correlated Against Destination `event.state` AND Current `modalCount`):**
    1. If `cleanupPending === true`: clear `cleanupPending = false`. Inspect **destination `event.state`** AND **current `modalCount`**:
       - **If `event.state?.amModal === true` (racing traversal landed on a stale AlienPic marker instead of `amBase`!):** NEVER push a marker on top of a stale marker! If `modalCount === 0`, set `cleanupPending = true` and call `history.back()`; if `modalCount >= 1`, **reclaim the stale marker in place** via `activeMarkerSeq = ++markerSeq; history.replaceState({ amModal: true, amBase: false, hostId, markerSeq: activeMarkerSeq }, "")`!
       - **Else (landed on `amBase` or unrelated base entry):** if `modalCount >= 1`, ensure base tagged `amBase` if same-host, then `activeMarkerSeq = ++markerSeq; history.pushState({ amModal: true, amBase: false, hostId, markerSeq: activeMarkerSeq }, "")`; if `modalCount === 0`, remain settled (`activeMarkerSeq = 0`). Return.
    2. If `modalCount === 0`: **emit NO `AM_EV_NAV_POP`!** If `event.state?.amModal === true` (Forward onto a dead AlienPic marker), set `cleanupPending = true` and call `history.back()`; if unrelated/foreign entry (`!event.state?.amModal`), do nothing (normal browser Back/Forward!).
    3. If `modalCount >= 1`: if `activeMarkerSeq > 0` AND `!(event.state?.amModal === true && event.state?.hostId === hostId && event.state?.markerSeq === activeMarkerSeq)`, set `activeMarkerSeq = 0` and emit `AM_EV_NAV_POP`. After that turn settles, re-check **current `modalCount`**: if `modalCount >= 1` (declined pop OR stacked `2 -> 1`), push `{ amModal: true, amBase: false, hostId, markerSeq: ++markerSeq }` and set `activeMarkerSeq = markerSeq` (or `replaceState` if `history.state?.amModal === true`); if `modalCount === 0`, stay settled (`activeMarkerSeq = 0`, NO second `history.back()`!).

---

## 3. Memory Tiers & Empirically Verified `AM_SLAB_WIDGET`

All slab byte counts are verified directly by compiling and running `am_app_required_bytes_for()` against commit `041fd439` (LP64 `cc -std=c11` and Wasm32 `clang-21 --target=wasm32 -Os`). Without altering `struct AmApp`'s inline arrays (`197,904 B` LP64 / `197,568 B` wasm32) or `vm_regs` (`131,584 B`), the fixed per-instance floor is `~329 KiB`.

### 3.1 New Preset: `AM_SLAB_WIDGET` (Strictly `< 1 MiB` Arena + Two Independent Pre-Commit Guards)

```c
const AmSlabConfig AM_SLAB_WIDGET = {
    .frame_arena_bytes       = 32U  * 1024U,
    .state_nursery_bytes     = 16U  * 1024U,
    .old_gen_bytes           = 32U  * 1024U,
    .layout_scratch_bytes    = 32U  * 1024U,
    .patch_buf_bytes         = 32U  * 1024U,
    .effect_buf_bytes        = 12U  * 1024U,
    .tree_snapshot_bytes     = 24U  * 1024U, /* 8-byte aligned */
    .mmq_buf_bytes           = 16U  * 1024U,
    .mcache_slots            = 128U,         /* power of two */
    .mcache_max_entries      = 64U,          /* < mcache_slots */
    .mcache_pool_bytes       = 16U  * 1024U,
    .reload_amst_bytes       = 32U  * 1024U, /* ignored in RELEASE */
    .bc_max_bytes            = 32U  * 1024U,
    .bc_max_consts           = 512U,
    .bc_max_strs             = 512U,
    .code_str_arena_bytes    = 32U  * 1024U,
    .bc_verify_scratch_bytes = 4U   * 1024U,
};
```

**Two Independent Pre-Commit Capacity Guards (Enforced in `am_layout.c` / `am_reconcile.c`):**
1. **Unconditional Aggregate `AM_PROP_NATIVE_CONFIG` Cap:** If total `AM_PROP_NATIVE_CONFIG` UTF-8 bytes across the staged tree exceeds **`8,192 B`** on `AM_SLAB_WIDGET` (or **`65,536 B`** on `COMPACT`/`FEED`), **unconditionally reject the turn with `AM_ERR_OOM (-7)`** regardless of whether the serialized patch would fit in `patch_buf_bytes`! (CI fixture: `WIDGET` tree with `8,193 B` aggregate `NATIVE_CONFIG` whose exact `FULL_RESET` fits in `32 KiB` MUST still reject with `AM_ERR_OOM`!)
2. **Writer-Derived `FULL_RESET` Patch Budget Check:** Independently compute the conservative wire-record upper bound:
   ```c
   size_t reset_bound = AM_AMBP_HDR_SIZE + 8U
       + (size_t)node_count * (6U + 13U + 21U)
       + (size_t)total_i32_props * 11U
       + (size_t)total_str_props * 9U + total_str_bytes
       + (size_t)total_binds * 10U
       + (size_t)total_lazy_nodes * 57U
       + (size_t)total_scroll_views * 17U   /* AM_BP_SCROLL_RESTORE per AM_VIEW_SCROLL_VIEW */
       + (size_t)present_count * 12U + total_present_title_bytes;
   ```
   Whenever `reset_bound > app->cfg.patch_buf_bytes`, run exact `count_only` serialization (`am_pw_begin(..., true)`); if exact `FULL_RESET` size `> app->cfg.patch_buf_bytes`, reject with `AM_ERR_OOM (-7)` **before commit**! A `FULL_RESET` over `AM_MAX_PATCH_OPS` stays `AM_ERR_FRAME_LIMIT` even when its bytes overflow too (the `count_only` writer measures exact totals past an overflow, and the pure engine applies the same rule). CI verifies `reset_bound >= exact_count_only` on adversarial trees plus exact-fit, `+1 B` overflow, `widget_140_nodes_reset`, and `widget_pool_overflow_recovery`.

### 3.2 Exact Measured Arena Bytes & Fresh-Instance Wasm32 Pages (With `256 KiB` Stack)

- **`AM_SLAB_WIDGET`:**
  - **LP64 Release Slab:** **908,096 B** (886.8 KiB)
  - **LP64 Dev Slab:** **940,864 B** (918.8 KiB)
  - **Wasm32 Release Slab:** **907,712 B** (886.4 KiB)
  - **Wasm32 Dev Slab:** **940,480 B** (918.4 KiB)
  - **Fresh-Instance Wasm32 Release Pages:** **22 pages** (1.38 MiB)
  - **Fresh-Instance Wasm32 Dev Pages:** **23 pages** (1.44 MiB)
  - **Target Workload:** Embedded web islands, cards, SDUI widgets
- **`AM_SLAB_COMPACT`:**
  - **LP64 Release Slab:** 3,086,144 B (2.94 MiB)
  - **LP64 Dev Slab:** 3,217,216 B (3.07 MiB)
  - **Wasm32 Release Slab:** 3,085,760 B (2.94 MiB)
  - **Wasm32 Dev Slab:** 3,216,832 B (3.07 MiB)
  - **Fresh-Instance Wasm32 Release Pages:** **57 pages** (3.56 MiB)
  - **Fresh-Instance Wasm32 Dev Pages:** **59 pages** (3.69 MiB)
  - **Target Workload:** Forms, counters, settings
- **`AM_SLAB_FEED`:**
  - **LP64 Release Slab:** 6,440,768 B (6.14 MiB)
  - **LP64 Dev Slab:** 6,833,984 B (6.52 MiB)
  - **Wasm32 Release Slab:** 6,440,384 B (6.14 MiB)
  - **Wasm32 Dev Slab:** 6,833,600 B (6.52 MiB)
  - **Fresh-Instance Wasm32 Release Pages:** **110 pages** (6.88 MiB)
  - **Fresh-Instance Wasm32 Dev Pages:** **116 pages** (7.25 MiB)
  - **Target Workload:** **AlienPic** 10K-photo feed
- **`AM_SLAB_MAX`:**
  - **LP64 Release Slab:** 115,803,968 B (110.4 MiB)
  - **LP64 Dev Slab:** 119,998,272 B (114.4 MiB)
  - **Wasm32 Release Slab:** N/A (native only)
  - **Wasm32 Dev Slab:** N/A
  - **Fresh-Instance Wasm32 Release Pages:** N/A
  - **Fresh-Instance Wasm32 Dev Pages:** N/A
  - **Target Workload:** Worst-case native ceiling

*(Page counts apply to first initialization of a fresh `WebAssembly.Instance`; destroy/reinit retains high-water pages cleanly without shrinking. Multi-widget pages compile `alien_touch_vm.wasm` once and share one `WebAssembly.Module`.)*

---

## 4. WebAssembly Engine & Browser DOM Host (`ext/touch/web/`)

### 4.1 Normative Wasm32 Export C ABI & Total Preflight-Ordered Turn Table (`ext/touch/web/am_wasm_exports.c`)

Freestanding C11 (`-DAM_NO_HOST_ALLOC`), zero `malloc`/`free`, zero Wasm imports, linked with `--stack-first -z stack-size=262144` (**256 KiB stack**).

```c
typedef enum { AM_WASM_BUF_BC = 0, AM_WASM_BUF_AMEV = 1, AM_WASM_BUF_AMMR = 2 } AmWasmBufKind;
typedef enum { AM_WASM_TIER_WIDGET = 0, AM_WASM_TIER_COMPACT = 1, AM_WASM_TIER_FEED = 2 } AmWasmTier;
typedef enum {
    AM_WASM_STATE_UNINIT       = 0,
    AM_WASM_STATE_IDLE_NO_CODE = 1,
    AM_WASM_STATE_IDLE_READY   = 2,
    AM_WASM_STATE_MEASURE      = 3,
    AM_WASM_STATE_PATCH        = 4
} AmWasmTurnState;

#define AM_WASM_OUT_NONE        0x0000U
#define AM_WASM_OUT_HAS_PATCH   0x0001U
#define AM_WASM_OUT_HAS_MEASURE 0x0002U
#define AM_WASM_OUT_HAS_EFFECTS 0x0004U

typedef struct {
    int32_t  status;           /* offset  0: AmStatus */
    uint32_t flags;            /* offset  4: AM_WASM_OUT_* (at most one bit set) */
    uint64_t pending_token;    /* offset  8: token (JS DataView.getBigUint64(8, true)) */
    uint32_t ptr;              /* offset 16: borrowed linear-memory offset (0 if len==0) */
    uint32_t len;              /* offset 20: byte length */
    uint32_t meta0;            /* offset 24: measure_env_gen (PATCH/MEASURE) or code_epoch (EFFECTS) */
    uint32_t meta1;            /* offset 28: round (MEASURE) or code_epoch (PATCH) or 0 */
} AmWasmOut;
_Static_assert(sizeof(AmWasmOut) == 32, "AmWasmOut must be 32 bytes");
_Static_assert(offsetof(AmWasmOut, pending_token) == 8, "pending_token offset");
_Static_assert(offsetof(AmWasmOut, ptr) == 16, "ptr offset");

/* Exact Release Export Allowlist (18 functions + `memory`): */
int32_t  am_wasm_init(uint32_t profile, uint32_t policy_mask, uint32_t slab_tier);
void     am_wasm_destroy(void);
uint32_t am_wasm_turn_state(void);            /* PURE GETTER -> AmWasmTurnState */
uint32_t am_wasm_instance_gen(void);          /* PURE GETTER */
uint32_t am_wasm_out_ptr(void);               /* PURE GETTER (constant static address) */
uint32_t am_wasm_buf_ptr(uint32_t buf_kind);  /* PURE GETTER */
uint32_t am_wasm_buf_cap(uint32_t buf_kind);  /* PURE GETTER */
int32_t  am_wasm_load_bytecode(uint32_t bc_len);
int32_t  am_wasm_step(uint32_t amev_len);
int32_t  am_wasm_provide_measures(uint64_t token, uint32_t ammr_len);
int32_t  am_wasm_commit(uint64_t token);
int32_t  am_wasm_abort(uint64_t token, uint32_t abort_reason);
int32_t  am_wasm_emit_recovery_reset(void);
int32_t  am_wasm_read_effects(void);
int32_t  am_wasm_ack_effects(void);
uint32_t am_wasm_committed_view_epoch(void);  /* PURE GETTER */
uint32_t am_wasm_committed_code_epoch(void);  /* PURE GETTER */
uint32_t am_wasm_committed_frame_seq(void);   /* PURE GETTER */
#ifndef ALIEN_TOUCH_RELEASE
int32_t  am_wasm_hot_reload(uint32_t bc_len, uint32_t opt_vp_amev_len);
#endif
```

**Ordered Wrapper Preflight & Exact `AmWasmOut` Admission Point (Total & Unambiguous):**
Every mutating export executes wrapper preflight checks in **strict fixed order 1 -> 2 -> 3** BEFORE touching `AmWasmOut`:
1. **Order 1 (Turn-State Check):** Reject wrong state (`AM_ERR_BUSY=-21`, `AM_ERR_PENDING=-16`, or `AM_ERR_INVALID=-1` per table below).
2. **Order 2 (`unacked_effects` Check)** (`step`, `emit_recovery_reset`, `hot_reload` in `IDLE_READY`): Reject with `AM_ERR_EFFECTS_PENDING (-17)`.
3. **Order 3 (Precondition & Wrapper Argument Check):** Reject `!has_tree` on `emit_recovery_reset`, `tok != active`, `len > cap`, bad `profile`/`tier >= 3`, or bad `abort_reason` with `AM_ERR_INVALID (-1)`.
- **Preflight rejection invariant:** Any failure in Orders 1-3 leaves core state, token, `instance_gen`, `AmWasmOut`, and active borrowed spans **byte-identical**!
- **Admission point:** Once Orders 1-3 pass, the call is **ADMITTED**: `AmWasmOut` is cleared to `{status: 0, flags: NONE, ...}` (invalidating prior borrowed spans), core executes, and `AmWasmOut` is populated with the outcome (malformed wire data decoded after admission returns `< 0` with cleared `AmWasmOut`). Pure getters NEVER modify `AmWasmOut` or invalidate borrowed spans.

- **`am_wasm_init(prof, pol, tier)`:**
  - **Legal State:** `UNINIT`
  - **Ordered Preflight Rejects (`AmWasmOut` UNCHANGED):** (1) `!=UNINIT` -> `-21`; (3) bad `prof`/`tier>=3` -> `-1`
  - **Admitted Outcome (`AmWasmOut` updated) & Next State:** `0`: `NONE` -> `IDLE_NO_CODE`; memory grow fail -> `-7 (OOM)`, stays `UNINIT` (`instance_gen` unchanged!)
- **`am_wasm_load_bytecode(bc_len)`:**
  - **Legal State:** `IDLE_NO_CODE`
  - **Ordered Preflight Rejects (`AmWasmOut` UNCHANGED):** (1) `UNINIT` -> `-1`, `IDLE_READY|MEASURE|PATCH` -> `-21`; (3) `bc_len > cap` -> `-1`
  - **Admitted Outcome (`AmWasmOut` updated) & Next State:** `0`: `NONE` (runs `init()`, commits `State`, `has_tree=false`) -> `IDLE_READY`; verify/init error `<0` -> `NONE`, stays `IDLE_NO_CODE`
- **`am_wasm_step(amev_len)`:**
  - **Legal State:** `IDLE_READY`
  - **Ordered Preflight Rejects (`AmWasmOut` UNCHANGED):** (1) `UNINIT|IDLE_NO_CODE` -> `-1`, `MEASURE|PATCH` -> `-16`; (2) `unacked_effects` -> `-17`; (3) `amev_len > cap` -> `-1`
  - **Admitted Outcome (`AmWasmOut` updated) & Next State:** `1`: `HAS_MEASURE`, `tok!=0`, `AMMQ` -> `MEASURE`; `2`: `HAS_PATCH`, `tok!=0`, `AMBP` -> `PATCH` (every normal admitted batch, including silent per-event ingress drops, structurally unchanged state, or 0-op patch, returns `1` or `2`, never `0`, and advances `frame_seq` on patch); **`0`**: EXCLUSIVELY `step_inner` damped stale-mismatch no-op (`0` state change, `0` effects, `0` epoch/seq change) -> `IDLE_READY`; `<0`: `NONE` -> `IDLE_READY`
- **`am_wasm_provide_measures(tok, len)`:**
  - **Legal State:** `MEASURE`
  - **Ordered Preflight Rejects (`AmWasmOut` UNCHANGED):** (1) `!=MEASURE` -> `-1`; (3) `tok!=active` or `len>cap` -> `-1`
  - **Admitted Outcome (`AmWasmOut` updated) & Next State:** `1` -> `MEASURE`; `2` -> `PATCH`; `<0`: query `am_wasm_turn_state()` -> `MEASURE` (AMMR validation error, token still live) vs `IDLE_READY` (pipeline rollback, token consumed)
- **`am_wasm_emit_recovery_reset()`:**
  - **Legal State:** `IDLE_READY`
  - **Ordered Preflight Rejects (`AmWasmOut` UNCHANGED):** (1) `UNINIT|IDLE_NO_CODE` -> `-1`, `MEASURE|PATCH` -> `-16`; (2) `unacked_effects` -> `-17`; (3) `!has_tree` -> `-1`
  - **Admitted Outcome (`AmWasmOut` updated) & Next State:** `2`: `HAS_PATCH`, `tok!=0` (MUST commit/abort!), `FULL_RESET AMBP` -> `PATCH`; `<0`: `NONE` -> `IDLE_READY`
- **`am_wasm_commit(tok)`:**
  - **Legal State:** `PATCH`
  - **Ordered Preflight Rejects (`AmWasmOut` UNCHANGED):** (1) `!=PATCH` -> `-1`; (3) `tok!=active` -> `-1`
  - **Admitted Outcome (`AmWasmOut` updated) & Next State:** `0`: `NONE`, commits tree/state/epochs, sets `unacked_effects` if effects emitted -> `IDLE_READY`
- **`am_wasm_abort(tok, reason)`:**
  - **Legal State:** `MEASURE|PATCH`
  - **Ordered Preflight Rejects (`AmWasmOut` UNCHANGED):** (1) `!(MEASURE|PATCH)` -> `-1`; (3) `tok!=active` or bad `reason` -> `-1`
  - **Admitted Outcome (`AmWasmOut` updated) & Next State:** `0`: `NONE`, rolls back staged turn -> `IDLE_READY`
- **`am_wasm_read_effects()`:**
  - **Legal State:** `IDLE_READY`
  - **Ordered Preflight Rejects (`AmWasmOut` UNCHANGED):** (1) `UNINIT|IDLE_NO_CODE` -> `-1`, `MEASURE|PATCH` -> `-16`
  - **Admitted Outcome (`AmWasmOut` updated) & Next State:** `0`: if `unacked_effects`, `HAS_EFFECTS`, `AMEF`, `meta0=code_epoch`; else `NONE, ptr=0, len=0` -> `IDLE_READY`
- **`am_wasm_ack_effects()`:**
  - **Legal State:** `IDLE_READY`
  - **Ordered Preflight Rejects (`AmWasmOut` UNCHANGED):** (1) `UNINIT|IDLE_NO_CODE` -> `-1`, `MEASURE|PATCH` -> `-16`
  - **Admitted Outcome (`AmWasmOut` updated) & Next State:** `0`: clears `unacked_effects` -> `IDLE_READY`
- **`am_wasm_hot_reload(bc, vp)` *(Dev)*:**
  - **Legal State:** `IDLE_READY`
  - **Ordered Preflight Rejects (`AmWasmOut` UNCHANGED):** (1) `UNINIT|IDLE_NO_CODE` -> `-1`, `MEASURE|PATCH` -> `-16`; (2) `unacked_effects` -> `-17`; (3) `bc>cap|vp>cap` -> `-1`
  - **Admitted Outcome (`AmWasmOut` updated) & Next State:** `1` -> `MEASURE`; `2` (`tok!=0`) -> `PATCH`; `<0`: `NONE` -> `IDLE_READY` (last-good state untouched)
- **`am_wasm_destroy()`:**
  - **Legal State:** Any
  - **Ordered Preflight Rejects (`AmWasmOut` UNCHANGED):** Never fails
  - **Admitted Outcome (`AmWasmOut` updated) & Next State:** Zeroes `AmApp`, increments `instance_gen`, clears `AmWasmOut` -> `UNINIT`

**Memory, Poisoning-Trap & Stack Safety Rules:**
1. JS NEVER calls `memory.grow` (not even `grow(0)`), refreshes typed-array views whenever `u8.buffer !== wasm.memory.buffer`, validates `(ptr >>> 0) + (len >>> 0) <= memory.buffer.byteLength`, copies retained spans via `.slice()`, and marshals `uint64_t` tokens via `BigInt` (`DataView.getBigUint64(outPtr + 8, true)`).
2. **Fail-Closed Stack Gate (`256 KiB` stack):** Linked with `--stack-first -z stack-size=262144`. CI runs BOTH: (a) whole-program linked call-graph stack analysis across simultaneously live frames from every public export on Release & Dev `.wasm` (resolving `call_indirect` over all functions matching the indirect type signature, tied to the enforced `AM_MAX_TREE_DEPTH = 256` and `AM_MAX_CALL_DEPTH = 256` runtime guards, failing closed on unbounded recursion) gated at **`<= 192 KiB`**; AND (b) an executable Node 22 boundary test driving a **256-level deep VNode tree** and **256-frame deep VM call chain** through `alien_touch_vm.wasm`!
3. **Poisoning Trap Definition (All JS Engines):** **ANY JS exception escaping a Wasm export call** (`WebAssembly.RuntimeError`, V8 `RangeError`, SpiderMonkey `InternalError`, etc.) poisons the `WebAssembly.Instance` permanently: the host MUST discard the instance immediately, invoke **ZERO further Wasm exports** on it, and transition to `FAULTED`. Normal non-trap `FAULTED` teardown invokes `am_wasm_destroy()`.

### 4.2 Atomic 4-Phase Transaction, Separated Phase 2 Outcomes & Bounded Recovery Protocol (iOS, Android, Web)

```text
Phase 1: DECODE & SEMANTICALLY VALIDATE (read-only)
  - Verify AMBP header and negotiated profile.
  - Simulate ops against private shadow copy (normal patches: copy of committed shadow;
    FULL_RESET patches: fresh empty shadow copy). Verify AM_VIEW_NATIVE leafness &
    mandatory non-empty NATIVE_KIND, final-tree acyclicity, and resolved final descriptors.
  - On failure:
      * Call am_app_abort(token, AM_ABORT_VALIDATION) [live UI untouched].
      * Sliding-window breaker: >= 3 validation aborts within 10 s -> FAULTED.
      * If !has_tree (first tree never committed) -> FAULTED (do NOT call emit_recovery_reset).
      * Otherwise -> enter Bounded Recovery Protocol.

Phase 2: CORE COMMIT & BOUNDED EFFECT INTAKE (5 Explicitly Separated Outcomes)
  - Call am_app_commit(token):
      (a) Any exception escaping a Wasm export call (Web poisoning trap) -> discard instance
          with ZERO further Wasm exports -> FAULTED.
      (b) Known-uncommitted failure (rc < 0 AND am_app_turn_state == PATCH) ->
          am_app_abort(token, AM_ABORT_HOST_RESET) -> enter Bounded Recovery Protocol.
          (If rc < 0 AND am_app_turn_state == IDLE_READY on a native bridge -> FAULTED.)
      (c) Uncertain bridge outcome (native JNI/ObjC bridge failure losing return without
          faulting C core; NOT applicable to synchronous Wasm calls where any throw is (a)) ->
          query turn state: if PATCH -> (b); if IDLE_READY & committed_frame_seq advanced -> (d);
          else -> FAULTED.
      (d) Proven commit success (rc == AM_OK) -> run INTAKE:
          1) Call rc = am_app_read_effects(); require rc == AM_OK && valid AmWasmOut (else FAULTED).
          2) If flags == NONE && len == 0: INTAKE succeeds immediately (SKIP am_app_ack_effects!).
          3) Else (flags == HAS_EFFECTS): idempotently copy AMEF bytes into host FIFO keyed by
             (instance_gen, committed_code_epoch, committed_frame_seq) (host OOM -> FAULTED),
             then call arc = am_app_ack_effects() (1 initial + up to 2 retries):
               * Direct arc == AM_OK proves ACK completion immediately (no probe needed).
               * On non-AM_OK / uncertain return: before each retry AND one final probe after
                 attempt 3, call prc = am_app_read_effects(); ONLY prc == AM_OK &&
                 out.status == AM_OK && flags == NONE && len == 0 proves ACK!
      (e) Exhausted or unproven INTAKE (any read/probe error, invalid AmWasmOut, or final probe
          still HAS_EFFECTS / unproven) -> discard staged FIFO without dispatch -> IMMEDIATELY
          TERMINAL FAULTED (explicitly overrides recovery budget; NEVER enters Recovery!).

Phase 3: PUBLISH TO LIVE UI (from Phase 1 validated descriptors)
  - FIRST (non-throwing O(1) reference copy before ANY destructive op, recycle, or recognizer
    removal!): capture prePublishActiveGestures = liveActiveGestures (already maintained
    immutably copy-on-write outside Phase 3: zero allocation, cannot fail!).
  - If FULL_RESET and preResetActiveGestures is empty: promote prePublishActiveGestures into
    preResetActiveGestures.
  - Apply structural ops, props, frames, LazyList virtual window + scrollTop restore, and
    one-shot resolved compositor animations (snapping on CREATE / FULL_RESET / recycle).
  - Native widgets (AM_VIEW_NATIVE):
      * Created:   allocate host cleanupScope -> factory.create(kind) -> updateConfig(cfg)
                   -> setFrame(w, h). On throw: dispose cleanupScope, invalidate (mount_gen,
                   bind_gen), mount inert empty placeholder (contained failure).
      * Retained:  if config changed (or UNSET_PROP 109 -> ""), call updateConfig(cfg) +
                   setFrame(w, h); bump bind_gen on unbind/rebind (preserving mount_gen).
                   On updateConfig throw: invalidate (mount_gen, bind_gen) FIRST, call destroy()
                   in try/catch, remove broken view, mount inert placeholder.
      * Destroyed: invalidate (mount_gen, bind_gen) -> idempotent teardown.
  - Swap private shadow into authoritative committed shadow tree AND atomically swap
    liveActiveGestures = nextLiveActiveGestures (non-throwing O(1) swap pre-computed in
    Phase 1: retains only surviving recognizers on ordinary patches, EMPTY_LEDGER on
    FULL_RESET, retiring invalidated sessions so a second reset never replays stale cancels!).
  - If FULL_RESET just published cleanly: build complete cancelBatch in memory first for each
    (node_id, kind) in preResetActiveGestures that still exists AND still binds that exact kind
    in the rebuilt tree (PINCH arg0=256; PAN arg0=0; new view_epoch & rebuilt handler_id),
    atomically commit cancelBatch into the non-reentrant cancel queue BEFORE clearing
    preResetActiveGestures (failure-atomic handoff)!
  - On ANY unexpected host infrastructure exception during Phase 3: revoke any active
    activationPermit, DO NOT call am_app_abort (token consumed!), DO NOT re-run update,
    quarantine UI input, unconditionally promote prePublishActiveGestures into
    preResetActiveGestures (if empty), tear down all live/partial views, and enter Bounded
    Recovery Protocol.

Phase 4: EFFECT DISPATCH & UNIVERSAL POST-FULL_RESET ORDERING
  - Dispatch Phase 2 FIFO effects in strict FIFO order (passing single-use activationPermit
    ONLY for a revalidated direct qualifying Web turn; flushed rAF turns and recovered turns
    pass permit = null!).
  - After EVERY successful FULL_RESET publication (both clean non-recovery reset/reload AND
    recovery reset): (1) dispatch Phase 2 FIFO effects (`permit = null` on recovery), (2) run
    all enqueued post-reset cancel turn(s), (3) resume fresh user input!
```

**Bounded Recovery Protocol (Exact 2-Attempt Bound):**
- Requires `has_tree == true` (else `FAULTED`). Allows exact attempts `1` and `2` (failure at Phase 1, Phase 2 uncommitted commit, or Phase 3 on attempt 2 aborts any unconsumed recovery token and enters terminal `FAULTED`; Phase 2 intake failure is immediately terminal on any attempt):
  1. Call `am_app_emit_recovery_reset()` -> returns `2` with NEW nonzero `recovery_token` and `FULL_RESET` `AMBP` from committed snapshot (zero `update` rerun, zero new effects, preserving `committed_code_epoch` and `pending_async[]`).
  2. Run Phase 1 (against empty shadow) -> Phase 2 (`commit(recovery_token)`) -> Phase 3 (teardown + fresh rebuild + non-reentrant cancel enqueue) -> reset recovery counter to `0`, run Phase 4 post-recovery ordering!
- **Terminal `FAULTED` state:** Tear down live UI + native widgets, clear `preResetActiveGestures` & pending cancel queue, cancel/retire undelivered effects, display static fallback error notice; call `am_wasm_destroy()` on normal fault (or discard `WebAssembly.Instance` with ZERO Wasm calls on any Wasm trap).

### 4.3 Modular Zero-Dependency ES Module Browser Host (`ext/touch/web/`)

Six focused ES modules (`<= 24 KiB` gzip combined, zero npm/bundler deps, zero inline JS, zero `innerHTML`/`eval`):
`am_web_protocol.mjs`, `am_web_measure.mjs`, `am_web_native.mjs`, `am_web_reconciler.mjs`, `am_web_gestures.mjs`, `am_web_host.mjs`, plus dev-only `am_web_dev_client.mjs` (omitted from static GitHub Pages builds) and `index.html` + `manifest.webmanifest` + `sw.js`.

#### Critical Browser Host Contracts

1. **Host-Owned Text Wrapping & Explicit Reflow Fallback (`am_web_measure.mjs`):**
   - Pinned `AM_WEB_FONT_STACK = '-apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif'` across Canvas and CSS.
   - Mounted `TEXT` nodes retain their exact measured `AmMKey` (including `max_w_q4`) and line plan pinned by `node_id` while mounted. On a cache miss for a brand-new node hitting a shared core `mcache` entry without an `AMMQ` round, the host **explicitly reflows text deterministically at the final committed `frame_w_q4`** with CSS `overflow: hidden` clipping (documented & tested via a cache-miss `frame_w != max_w` fixture); on cold remount with an empty host cache, the initial `AM_EV_VIEWPORT` bumps `measure_env_gen` to refresh core `mcache`.
   - Wrapping: split on explicit `\n`; skip width wrap when `max_w_q4 <= 0 || max_w_q4 >= AM_Q4_COORD_MAX`; wrap whole runs at whitespace via `ctx.measureText(run).width`, splitting overlong tokens via **`Intl.Segmenter(undefined, { granularity: "grapheme" })`** (browsers lacking `Intl.Segmenter` are explicitly excluded from the ZWJ/combining-mark non-split guarantee and fall back safely to code-point splitting). Round measured widths UP to Q4 (`Math.ceil(px * 16)`); `line_h_q4 = Math.ceil(font_size_px * 1.25 * 16)`.
   - Rendering: map empty lines to `"\u200B"`, join with `"\n"`, write via `.textContent`, style `white-space: pre; overflow: hidden; line-height: ${line_h_q4 / 16}px`.
   - Invalidation: `document.fonts.ready`, `document.fonts.addEventListener("loadingdone", ...)`, and re-armed `matchMedia("(resolution: " + devicePixelRatio + "dppx)")` bump `measure_env_gen` and send `AM_EV_VIEWPORT` (queued post-commit if measuring).

2. **Virtualized `LazyList`, Clipped Sentinel Track & Reachable-Range Scaled Scroll Mapping:**
   - Set `overscroll-behavior-y: contain` on BOTH `html, body` and the `LazyList` outer `<div role="list">`.
   - **Sole scroll-extent contributor:** Outer `<div role="list">` contains ONE clipped track wrapper `<div style="position: relative; width: 100%; height: ${sentinelPx}px; overflow: hidden">` holding the virtual window container `<div>` at `transform: translate3d(0, ${mappedWindowOriginPx}px, 0)` (rows via `left/top/width/height`) so the transformed window container NEVER expands `scrollHeight` past `sentinelPx`.
   - **Reachable-range scaled scroll mapping:** `sentinelPx = Math.min(content_h / 16, AM_WEB_MAX_SENTINEL_PX)` (`AM_WEB_MAX_SENTINEL_PX = 4,194,304 px`; 10,000 AlienPic rows = `3,400,000 px` run 1:1 unscaled). Above `AM_WEB_MAX_SENTINEL_PX`, compute the **actual browser-reachable physical scroll range** directly from DOM layout: `maxPhys = Math.max(0, outer.scrollHeight - outer.clientHeight)` and `maxLogQ4 = Math.max(0, content_h - vpQ4)`, with bottom quantization tolerance `eps = Math.max(1.0, 1.0 / (window.devicePixelRatio || 1))`:
     - Collapsed/zero range (`maxPhys <= 0 || maxLogQ4 <= 0`) maps both directions to `0`.
     - Forward (logical Q4 -> physical px): `logQ4 <= 0 ? 0 : (logQ4 >= maxLogQ4 ? maxPhys : clamp((logQ4 / maxLogQ4) * maxPhys, 0, maxPhys))`.
     - Inverse (observed `scrollTop` -> logical Q4): `phys <= 0 ? 0 : (phys >= maxPhys - eps ? maxLogQ4 : clamp(Math.round((phys / maxPhys) * maxLogQ4), 0, maxLogQ4))`.
     - Window transform uses the **observed** `outer.scrollTop`: `mappedWindowOriginPx = observedScrollTop - (logQ4 - window_origin_q4) / 16`, updated BOTH on patch publish AND immediately inside the host scroll handler even on damped no-op / no-patch turns!
   - **Post-write echo classifier:** After setting `outer.scrollTop = targetPhysPx`, read back `observedTop = outer.scrollTop` and store `expectedProgrammaticScroll = { scrollGen, observedTop, expiresAt: performance.now() + 100 }`; suppress ONLY a scroll notification matching `Math.abs(outer.scrollTop - observedTop) <= 1.0 && now <= expiresAt && currentScrollGen === scrollGen`; clear immediately on match, expiry, or any user input (`pointerdown`, `touchstart`, `wheel`, `keydown`).
   - **Pull-to-Refresh (`AM_EV_REFRESH`):** Touch-tracked downward pull delta at `scrollTop === 0` (`>= 64 px` / `1024` Q4); AlienPic also exposes a header Refresh button for desktop mouse users.

3. **Touch-Action & Gesture Ownership Table:**

- **Neither `PINCH` nor `PAN`:**
  - **Web `touch-action`:** `pan-y`
  - **Web Behavior & Handoff Rule:** 100% native vertical momentum scroll
  - **iOS / Android Native Behavior:** Native `UIScrollView` / `AlienScrollView`
- `PINCH` bound, `PAN` **NOT** bound (AlienPic feed cards: Instagram-style transient zoom + 2-finger pan):
  - **Web `touch-action`:** **`pan-y`**
  - **Web Behavior & Handoff Rule:** `{ passive: false }` `touchmove` calls `preventDefault()` ONLY when `e.touches.length >= 2`; `{ passive: false }` `wheel` calls `preventDefault()` ONLY when `e.ctrlKey`. If 1-finger scroll already claimed the stream before finger 2 arrives, the browser owns that scroll until fingers lift; a clean 2-finger pinch enters `AM_EV_PINCH` without ever binding `AM_EV_PAN` mid-gesture! AlienPic also provides a 1-tap **Inspect** button.
  - **iOS / Android Native Behavior:** `UIPinchGestureRecognizer` / `ScaleGestureDetector` recognizes 2-finger pinch+focal-pan while 1-finger drag scrolls vertically.
- `PAN` bound (with or without `PINCH`: dedicated zoom lightbox, sliders, canvases; bound **before** `touchstart`):
  - **Web `touch-action`:** **`none`**
  - **Web Behavior & Handoff Rule:** Active pointer capture handles 1-finger pan + optional 2-finger pinch from contact start; `pointercancel`/`lostpointercapture` emits `phase = 3 (cancel)`.
  - **iOS / Android Native Behavior:** Dedicated pan recognizer owns contacts from `began`.

---

## 5. Native Escape Hatches (`AM_VIEW_NATIVE` + `AM_EFF_NATIVE`) & Security Boundary

**Trust Model:** Native view factories and effect handlers are **trusted host-compiled code** registered explicitly at host startup, never dynamically loaded from app data. Each `AmApp` host instance holds its own **per-instance** view-kind allowlist and effect-service allowlist (both default-deny for embedded widgets). Lifecycle hooks (`create`/`updateConfig`/`destroy`) MUST NOT perform privileged OS/network actions on unvalidated app strings; privileged actions go strictly through capability-gated `AM_EFF_NATIVE`.

### 5.1 iOS Bridge (`ext/touch/ios/`)
- Per-instance Objective-C registry (`AMUIKitHost.h/.m`): `am_ios_register_native_view` and `am_ios_register_native_effect`. Lean UIKit builds link zero Swift/SwiftUI frameworks unless opted in. Unregistered `kind` mounts an inert empty `UIView` placeholder.
- **Opt-in SwiftUI bridge (`ext/touch/ios/swiftui/AMSwiftUIBridge.swift`):** Mount order `addChild` -> insert view -> `didMove(toParent:)`; update mutates observable config box on main thread (`UNSET_PROP 109` sets `""`); teardown invalidates `(mount_gen, bind_gen)` -> `willMove(toParent: nil)` -> `removeFromSuperview()` -> `removeFromParent()`. `emitEvent` captures `[weak hostVC]` + `mount_gen`, snapshots live `bind_gen`, dispatches on main thread, revalidates both generations, and stamps `committed_view_epoch`.

### 5.2 Android Bridge (`ext/touch/android/`)
- Per-instance `AlienNativeViewRegistry` / `AlienNativeEffectRegistry` (lean View builds keep zero Compose/Material dependency).
- **Opt-in Compose adapter (`ext/touch/android/compose/AlienComposeBridge.kt`):** `ViewCompositionStrategy.DisposeOnDetachedFromWindowOrReleasedFromPool` + explicit `composeView.disposeComposition()` in `destroy()`, asserting `ViewTreeLifecycleOwner` and `ViewTreeSavedStateRegistryOwner` attachment on the host root before mounting.

### 5.3 Web Bridge (`ext/touch/web/am_web_native.mjs`)
- Per-instance `AlienWebNativeRegistry` with `registerView(kind, factory)` and `registerEffect(serviceId, handler, { activationSensitive = false })`.
- Factories create DOM exclusively via `document.createElement` + `.textContent` + CSSOM `el.style.*` (zero `innerHTML`/`setAttribute("style", ...)`/`eval`), clean up via host-owned `AbortController` / `cleanupScope`, and follow the contained failure cleanup rules in §4.2.

---

## 6. Ergonomic Declarative UI DSL (`lib/touch/dsl.aln`)

Pure `--caps none --strict-types` helper module (`<= 600 LOC`, every function `<= 80 LOC`) emitting exact `VNode`/`Prop`/`Style`/`Bind` structs:
- `(pt n)` -> `(* n 16)`.
- `(rgba r g b a)` -> masks `[0..255]`, sign-extends bit-31-set values into signed `int32_t` (`r = 255` 4-engine parity tested).
- `(pinch-fx ev)` -> sign-extends two's-complement `u32` `AM_EV_PINCH.arg1_u` into signed `i59` Q4.
- `(pinch-translate-delta t0x t0y s0 rot0 scale_q8 min_s_q8 max_s_q8 f0x f0y dfx dfy w_q4 h_q4)` -> returns `(s_eff, tx_q4, ty_q4)` per §2.2.B.3 (swapping inverted bounds safely within `[16, 4096]`, preserving half-Q4 center via Q5 doubling, rotating via the frozen 91-entry Q16 cos/sin table with exact `a + trunc_div((b - a) * f, 16)` Q4 interpolation, clamping final `t0 + delta`; golden-tested across `s0 ∈ {256, 512} × rot0 ∈ {0°, 30°, 90°, -37.5°, 135.25°, 359.5°, -360°}`, moving focal, odd dimensions, `t0` saturation, inverted clamp bounds, and AlienPic `[256, 1024]` clamp limits).
- `(pan-vx ev)` / `(pan-vy ev)` -> unpacks the two signed `int16_t` logical velocities from `AM_EV_PAN.arg1_u`.
- Fluent style, prop, bind, and view constructors (`st*`, `p-*`, `on-*`, `ui-*`) compiling identically across `app.aln`, `am_vm.c`, `aot_c11.aln`, and `aot_arm64.aln`.

---

## 7. AlienWeb Integration, Dual CSP Profiles & Durable Generation-Pinned PWA

### 7.1 Two Explicit, Tested CSP Deployment Profiles

1. **Profile A (AlienWeb HTTP Response Header CSP; `lib/web/mw.aln`, explicit opt-in `allow-wasm-eval = t`):**
   - Default AlienWeb CSP (`allow-wasm-eval = nil`) is **completely unchanged**.
   - Opt-in (`allow-wasm-eval = t`) emits:
     ```http
     Content-Security-Policy: default-src 'none'; script-src 'nonce-<N>' 'strict-dynamic' 'wasm-unsafe-eval'; connect-src 'self' [ws://127.0.0.1:<P> ws://localhost:<P> ws://[::1]:<P> in dev-only]; img-src 'self' https:; style-src 'self'; worker-src 'self'; manifest-src 'self'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'
     X-Content-Type-Options: nosniff
     ```
2. **Profile B (Static GitHub Pages `<meta>` CSP; `index.html`, placed BEFORE all `<script>`/`<link>` tags):**
   ```html
   <meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src 'self' 'wasm-unsafe-eval'; connect-src 'self'; img-src 'self'; style-src 'self'; worker-src 'self'; manifest-src 'self'; base-uri 'none'; form-action 'none'">
   ```
   - Omits `'strict-dynamic'` and nonces; header-only `frame-ancestors` is ignored in `<meta>`. Zero inline `<script>`/`<style>`, CSSOM `el.style.*` only.

### 7.2 AlienWeb Static Hosting & Hardened Dev Hot-Reload (`lib/web/`)

- **`lib/web/static_bundle.aln`:** Serves verified static bundles via `AssetManifest` / `RespAsset` with exact MIME + `nosniff`, zero COOP/COEP requirement.
- **`lib/web/dev_reload.aln` (Dev-Mode ONLY; never registered in production binaries):**
  - Loopback-only (`127.0.0.1:<P>`, optional `[::1]:<P>`), zero proxy forwarding.
  - Enforces BOTH strict `Host` allowlist (`localhost:<P>`, `127.0.0.1:<P>`, `[::1]:<P>`) on all dev HTTP/WS routes AND strict `Origin` allowlist on `GET /__alien_dev/ws` (rejects missing, `null`, or mismatched `Origin`).
  - Subprotocol `alien-dev-v1`; max concurrent clients `8`; rejects all client application messages and caps cumulative fragmented client message bytes at `<= 1 KiB` (closing with WS `1009`).
  - **Atomic Subscription + Session-Scoped Latest-Wins Catch-Up:**
    - Server serializes `(register_socket, snapshot_hello_and_current_candidate)` atomically on its single broadcast actor loop so zero compiles can land between snapshot capture and broadcast registration.
    - `hello` carries random per-server-start `sessionId` and current authoritative compile watermark `rev` (`0` if none): `{"type":"hello","protocol":"alien-dev-v1","sessionId":"<hex>","app":"alienpic","rev":N}`. If `rev > 0`, the server immediately sends the current candidate (`[rev:u32 LE][ambc_bytes]` or `error` frame) on that socket before processing subsequent broadcasts.
    - Client (`am_web_dev_client.mjs`, omitted from static GitHub Pages builds) enforces loopback `location.hostname`, same-origin relative path starting with `/` (not `//`), and `typeof wasm.am_wasm_hot_reload === "function"` in **both** `<script id="aw-dev-cfg">` and `?dev=1`; tags each WebSocket instance with a monotonic local `socketId` and ignores events from superseded sockets.
    - Client tracks `highestSeenRev`, `lastAppliedRev`, and a single latest-wins `pendingCandidate` slot per `sessionId` (resetting all three on `sessionId` change). Newer `error` frames advance `highestSeenRev` and clear `pendingCandidate`; newer binary frames advance `highestSeenRev` and overwrite `pendingCandidate`. At `AM_TURN_IDLE` application time, recheck `(pendingCandidate.sessionId === activeSessionId && pendingCandidate.rev === highestSeenRev && pendingCandidate.rev > lastAppliedRev)` before calling `am_wasm_hot_reload(bc_len, 0)`.

### 7.3 Static GitHub Pages Deployment & Durable Multi-Generation PWA (`sw.js`)

- Deployed to a dedicated **`gh-pages`** branch under `/alienpic/` (zero `.github/workflows/*` required). **SW is NEVER registered in dev mode.**
- **Content-Addressed Assets + Immutable Document Pin & `activated_gens` Pruning (`sw.js`):**
  - `examples/alienpic/build_web.aln` emits **content-hashed URLs** (`./v/<bundleSha12>/alien_touch_vm.wasm`, `./v/<bundleSha12>/alienpic.ambc`, `./v/<bundleSha12>/am_web_*.mjs`, `./v/<bundleSha12>/assets/photo_*.png`), embeds `<meta name="alien-gen" content="<bundleSha12>">` in `./index.html`, and embeds per-file SHA-256 digests in `sw.js`'s `RELEASE_MANIFEST` (`gen = "<bundleSha12>"`, omitting `am_web_dev_client.mjs`; runtime caches are named `"alienpic-rel-<gen>-<installNonce>"` where `installNonce` is 16 lowercase hex characters from `crypto.getRandomValues(new Uint8Array(8))`).
  - **Cross-Worker Serialization (`navigator.locks`) & Single-Blob Crash-Atomic Metadata (`./__sw_state.json`):**
    - Meta-cache `alienpic-pins` stores ALL shared SW state (`{ gen_cache, activated_gens, pending_gen, client_pin }`) inside **ONE single JSON document `./__sw_state.json`** committed via **ONE single atomic `metaCache.put("./__sw_state.json", ...)`**! Readiness is strictly **reservation-scoped inside `pending_gen[g].ready`** (no separate top-level `ready` map that could linger stale across reinstalls!).
    - ALL `./__sw_state.json` transitions, cached navigation lookup+pin, subresource compare-and-set pin, re-hydration puts, `activate`, and `pruneLocked()` execute inside **`navigator.locks.request("alienpic-sw-state", ...)`** (non-reentrant: `pruneLocked()` MUST be called ONLY with the lock ALREADY held). Uniquely-owned private staging cache writes (`"alienpic-rel-<gen>-<installNonce>"`) during install step 2 are explicitly exempt from the lock while fetching over the network.
    - **Mandatory Scoped-Lookup Guard (Prevents Global Cache Search):** Before EVERY `caches.match(req, { cacheName })` for generation `g`, validate `typeof cacheName === "string" && cacheName.startsWith("alienpic-rel-" + g + "-") && /^alienpic-rel-[0-9a-f]{12}-[0-9a-f]{16}$/.test(cacheName)`. If `gen_cache[g]` is absent or invalid, **treat immediately as a cache miss WITHOUT calling `caches.match()`**.
  - **Install (Reservation-Scoped Readiness, Crash-Atomic Single-Put Publication & Rollback-Safe):**
    1. Under `"alienpic-sw-state"` lock: read `./__sw_state.json`; compute `wasActive = (pending_gen[g]?.wasActive === true) || (g ∈ activated_gens)`; remove `<g>` from `activated_gens`; initialize **`pending_gen[g] = { ts: Date.now(), wasActive, stageName: "alienpic-rel-" + g + "-" + installNonce, ready: false }`**; check if existing valid `gen_cache[g]` already has **EVERY** `RELEASE_MANIFEST` URL present AND matching its SHA-256 digest (if complete, set **`pending_gen[g].ready = true`** in the same atomic `state` put and return immediately without refetching); otherwise atomically `metaCache.put("./__sw_state.json", ...)` in one write!
    2. Outside the lock (network I/O into uniquely-owned `stageName`): fetch every entry (`cache: "no-store"`), verify `crypto.subtle.digest("SHA-256", buf) === RELEASE_MANIFEST[url]`, and write into `stageName` (never touching any existing live `gen_cache[g]`).
    3. Under `"alienpic-sw-state"` lock (reservation-verified atomic publication point): re-read `./__sw_state.json`. **Require `pending_gen[g]?.stageName === stageName` BEFORE mutating shared state!**
       - If reservation matches AND verification succeeded: set `gen_cache[g] = stageName` and **`pending_gen[g].ready = true`** in **ONE single atomic `metaCache.put("./__sw_state.json", ...)`**!
       - If reservation was lost/expired: best-effort `caches.delete(stageName)` and abort install WITHOUT mutating `./__sw_state.json` (never publishes a pointer to a deleted cache!).
       - On verification/fetch failure while reservation still matches: delete ONLY `stageName`, remove `pending_gen[g]`, restore `<g>` into `activated_gens` if `wasActive`, and commit `./__sw_state.json` atomically, leaving any existing live cache untouched!
  - **Activate:** Under `"alienpic-sw-state"` lock: remove `activeGen` from `pending_gen`, add `activeGen` to `activated_gens`, check `gen_cache[activeGen]` completeness (logging and relying on lazy SHA-verified active-gen re-hydration if incomplete, never failing `activate`), commit `./__sw_state.json`, and call **`pruneLocked()`** (lock already held).
  - **Fetch (Locked Lookup+Pin, Locked Subresource CAS, Scoped Guard & Safe Re-Hydration):**
    - **Navigation (`./`, `./?...`, `./index.html`):**
      1. **Under `"alienpic-sw-state"` lock (lookup + pin in ONE critical section):** read `./__sw_state.json`; validate `activeCache = gen_cache[activeGen]` via the Scoped-Lookup Guard; if valid and `caches.match(normalizedReq, { cacheName: activeCache })` hits, set `client_pin[event.resultingClientId] = { gen: activeGen, ts: Date.now(), mode: "cached" }`, atomically commit `./__sw_state.json`, and return cached response!
      2. **Eviction defense-in-depth (unexpected active-cache miss, outside lock):** Fetch `./index.html` (`cache: "no-store"`). If offline/error, return `503`. Otherwise extract `<meta name="alien-gen" content="<servedGen>">` (must match `/^[0-9a-f]{12}$/`, else `503`):
         - If **`servedGen === activeGen`**: verify SHA-256 against `RELEASE_MANIFEST["./index.html"]` (else `503`), then under `"alienpic-sw-state"` lock re-read `./__sw_state.json`, re-`put` into the **current** `gen_cache[activeGen]` ONLY if valid (never recreating a retired cache; still serve verified bytes even if pointer is absent), record `client_pin[resultingClientId] = { gen: activeGen, ts: Date.now(), mode: "cached" }`, commit `./__sw_state.json`, and serve!
         - If **`servedGen !== activeGen`** (e.g., network already serves newly deployed `N+1` while worker `N`'s cache was evicted): under `"alienpic-sw-state"` lock record `client_pin[resultingClientId] = { gen: servedGen, ts: Date.now(), mode: "passthrough" }`, commit `./__sw_state.json`, call `self.registration.update()`, and serve the fetched `servedGen` document cleanly!
    - **Versioned subresources (`./v/<gen>/...`):**
      1. Validate `gen` strictly against `/^[0-9a-f]{12}$/` (else `503`).
      2. **Empty `clientId` branch (`event.clientId === ""`):** Allow ONLY `gen === activeGen` (else `503`, including any client-less request from a passthrough tab, deliberate fail-closed); skip step 3 CAS without reading or writing `client_pin`, read `targetCache = gen_cache[activeGen]` AND probe `hit = caches.match(req, { cacheName: targetCache })` (guarded by Scoped-Lookup Guard) inside ONE `"alienpic-sw-state"` lock, and continue directly at step 5 (`mode = "cached"`).
      3. **Locked compare-and-set pin + scoped lookup (ONE `"alienpic-sw-state"` critical section for non-empty `clientId`):** re-read `./__sw_state.json`; if `client_pin[event.clientId]` is absent, create `client_pin[event.clientId] = { gen, ts: Date.now(), mode: "cached" }` and commit `./__sw_state.json`; read `pin = client_pin[event.clientId]`. **If `gen !== pin.gen`, immediately return `503 Service Unavailable`** (losing concurrent requests observe the winning pin and return `503` without serving bytes or overwriting). Still inside the same lock, read `targetCache = gen_cache[gen]` and, if `targetCache` passes the Scoped-Lookup Guard, probe **`hit = await caches.match(req, { cacheName: targetCache })`** (eliminating any race where a reinstall+orphan-delete removes `targetCache` between pointer read and lookup!).
      4. **Verified passthrough upgrade vs. network forward (`pin.mode === "passthrough"`):**
         - If **`hit` exists AND `pin.gen === activeGen`** (the new worker for `pin.gen` is now active AND its verified cache exists): upgrade `pin.mode = "cached"` (preserving `pin.gen` unchanged, committing `./__sw_state.json` under `"alienpic-sw-state"` lock) and serve `hit`!
         - If **`hit` exists AND `pin.gen !== activeGen`** (old worker still active): serve `hit` without persisting `mode = "cached"`.
         - If **`hit` missing AND `pin.gen === activeGen`**: route through step 5's SHA-256-verified active-gen network fetch (returning `503` on tamper, without changing `pin.mode` on miss!).
         - Otherwise (`hit` missing AND `pin.gen !== activeGen`, old worker still active): retain `pin.mode = "passthrough"` and forward the matching `./v/<pin.gen>/...` request to `fetch(req)`.
      5. **Cached serving & active-gen re-hydration (`mode === "cached"`, or active-gen passthrough miss):** If `hit` exists (from step 2/3), return `hit`. On miss: if `gen === activeGen`, fetch `no-store`, verify SHA-256 against `RELEASE_MANIFEST[url]` (else `503`), then under `"alienpic-sw-state"` lock re-read `curCache = gen_cache[activeGen]` and re-`put` ONLY if `curCache` passes the Scoped-Lookup Guard (never recreating a retired cache; serve verified bytes directly even if `curCache` is absent); for older generations (`gen !== activeGen`), return **`503 Service Unavailable`** (strictly cache-only!).
  - **Safe Non-Reentrant `pruneLocked()` (Protects Rollbacks >24h, Waiting Releases, Crash Orphans & Reserved Navigation Clients!):**
    - No automatic `skipWaiting()`/`clients.claim()`. On `registration.waiting`, tabs show an **"Update available: Reload"** banner; clicking Reload posts `{ type: "ALIEN_ACTIVATE_UPDATE" }` -> waiting SW calls `self.skipWaiting()` and the clicking tab reloads on `controllerchange`. Each client ALSO posts `{ type: "ALIEN_PIN_GEN", gen }` on boot (acquires `"alienpic-sw-state"` lock; if `client_pin[clientId]` is absent, writes **`{ gen, ts: Date.now(), mode: "cached" }`** and commits `./__sw_state.json`, leaving any existing `"cached"` or `"passthrough"` pin untouched, then invokes `pruneLocked()`).
    - **`pruneLocked()` (MUST be invoked with `"alienpic-sw-state"` lock ALREADY held):**
      1. Enumerate `liveIds = (await self.clients.matchAll({ includeUncontrolled: true })).map(c => c.id)` and `now = Date.now()`. Re-read `./__sw_state.json`. Retain any `client_pin[id]` where `id ∈ liveIds` **OR `now - pin.ts < 30_000`** (30 s reserved-navigation grace window); drop older dead entries.
      2. **Crash/orphan recovery (reservation-scoped readiness protects completed waiting releases past 24 h!):** Retire `pending_gen[g]` ONLY if: (a) neither `self.registration.installing` nor `self.registration.waiting` exists, **OR** (b) **`pending_gen[g].ready !== true` AND `now - pending_gen[g].ts > 86_400_000`** (24 h TTL applies ONLY to incomplete crashed installs, NEVER retiring a completed `pending_gen[g].ready === true` waiting release while `self.registration.waiting` exists!). For retired `pending_gen[g]`: delete `pending_gen[g]` and restore `g` into `activated_gens` if `wasActive`.
      3. **Candidate set = ONLY superseded previously-active generations not pending/waiting:** `candidates = { g ∈ activated_gens | g !== activeGen && !pending_gen[g] }`.
      4. **Write-before-delete order:** If **EVERY** `id ∈ liveIds` has a known `client_pin[id]`, identify `toDelete = [g ∈ candidates | g not in retained client_pin]`, collect cache names to remove (both `gen_cache[g]` for `g ∈ toDelete` AND any orphaned `"alienpic-rel-*"` cache not referenced by remaining `gen_cache` or active `pending_gen.stageName`), **remove `toDelete` from `activated_gens` & `gen_cache` and atomically commit `./__sw_state.json` FIRST, THEN call `caches.delete(...)`** (a crash between commit and delete leaves only a harmless orphan cleaned up next prune, never a dangling pointer!). **If ANY live client has an unknown pin, delete ZERO release caches (fail closed)!**
  - Uncontrolled first cold load relies on atomic single-commit GitHub Pages deployment (explicitly outside SW hash-pinning). `manifest.webmanifest` pins `"start_url": "./"` and `"scope": "./"`.

---

## 8. Flagship Integration Sample: **AlienPic** (`examples/alienpic/`)

### 8.1 Unified Cross-Platform App (`examples/alienpic/alienpic.aln`)

Single Alien source written with `lib/touch/dsl.aln` targeting `AM_PROFILE_UI_V1` (`<= 12 KiB` `.ambc` + native AOT C11/ARM64):
1. **10,000-Photo Virtualized Feed (`LazyList` on `AM_SLAB_FEED`):** 6 curated alien-world artworks (`photo_0..5`, generated from `alien-logo.svg` via `gen_alien_photos.c`) cycled across 10,000 posts.
2. **Instagram-Style Transient Pinch-to-Zoom + 120 Hz Spring Animations:**
   - Each card wraps its inner transformed `AM_VIEW_IMAGE` inside a **fixed, untransformed clipping container (`p-clip`)**.
   - Feed photo cards bind **`AM_EV_PINCH` + `AM_EV_DOUBLE_TAP` ONLY** (never binding `AM_EV_PAN` mid-gesture, keeping 1-finger vertical scrolling 100% native).
   - During `AM_EV_PINCH` (`ANIM_DURATION_MS = 0` on `begin|change`), the inner photo computes `(s_eff, tx, ty)` via `(pinch-translate-delta ... 256 1024 ...)` so both rendered scale and anchor translation share the exact `[256, 1024]` clamp bounds; on `end|cancel`, it springs back to `1.0x / (0, 0)` (`ANIM_DURATION_MS = 260, ANIM_CURVE = spring_snappy`).
   - Card header provides a 1-tap `TAP`-only **`Inspect`** button opening the detail sheet; double-tap triggers like + `spring_bouncy` heart burst + `AM_EFF_HAPTIC` on iPhone; pull-to-refresh (`AM_EV_REFRESH` + header Refresh button); filter chips + live theme toggle.
3. **Native Photo Detail Sheet (`AM_PRES_SHEET` + `AM_PROP_SHEET_DETENT = medium_and_large`):**
   - Upper half (visible at `medium` detent): **`AM_VIEW_NATIVE`** (`kind = "alienpic.world_card"`, outside `LazyList`: real **SwiftUI** `UIHostingController` on iPhone, **Compose**/View on Android, native DOM widget on Web) emitting `AM_EV_NATIVE_EVENT` for Bookmark toggle, plus two independent **`TAP`-only buttons**: **`Share`** (`AM_EFF_NATIVE`, `native.share` -> on `-31 UNAVAILABLE`, displays inline hint `"Share unavailable here; tap Copy Link"`) and **`Copy Link`** (`AM_EFF_NATIVE`, `native.clipboard`).
   - Lower half (reachable via sheet scroll at `medium` or expanded at `large`): dedicated **Persistent Zoom/Pan Lightbox Preview** where `AM_EV_PAN` + `AM_EV_PINCH` are bound from mount before `touchstart` (`touch-action: none`).

### 8.2 Installing Native AlienPic onto Physical iPhone (Paid Personal Apple Developer Account)

`examples/alienpic/ios/` separates build, sign, install, archive, export, and optional TestFlight upload with **zero hardcoded Team IDs, bundle IDs, UDIDs, certificates, or provisioning profiles in Git**:
- `LocalSigning.xcconfig.example` -> copy to gitignored `LocalSigning.xcconfig` (`DEVELOPMENT_TEAM`, `PRODUCT_BUNDLE_IDENTIFIER`).
- Prerequisites (macOS): Xcode 16+, personal Apple Developer account signed in to Xcode, iPhone paired via USB/Wi-Fi with Developer Mode enabled (validity governed by active signing cert/profile).
- Separated pure-Alien scripts: `build_ios_bundle.aln` (emits `.ambc`/AOT + AppIcon), `install_iphone.aln` (`xcodebuild` + `xcrun devicectl device install app` with log redaction), `archive_and_export_ipa.aln` (`xcodebuild archive` + `-exportArchive` via local `ExportOptions.plist`, `--upload-testflight` using `destination=upload` or Transporter).
- Remote Apple Silicon iOS Simulator verifies UIKit + SwiftUI builds; physical iPhone signing/install runs locally on the developer's Mac; pre-push scanner audits all staged public files for secrets/IP.

---

## 9. Phase 0 Contract Freeze, Dependency Graph & Verification Gates

### 9.1 Phase 0 Freeze Package & Dependency Graph

**Phase 0 (Contract Freeze, completed and verified BEFORE Slice M1/M2/W implementation starts):**
1. Converged `docs/designs/touch/alien-ui-design.md` (Contract v1.0).
2. `lib/touch/proto_ids.aln` + `lib/touch/gen_proto_ids.aln --check` generating synchronized constants, status codes, and profile-admission predicates for `am_protocol.h`, `AmProtocol.java`, and `am_web_protocol.mjs`.
3. Executable golden fixture file `tests/touch/golden_ui_v1_vectors.json` covering profiles `0/1/2`, hole `10`, `AMEV` `15..18` (including negative `PINCH` focal points, `str_len==0 -> ""`, and all silent per-event ingress drops returning `step == 1` or `2`, never `0`), `T*R*S` 3-host golden point `(100, 40) -> (140.000, 12.679)` relative to frame origin, `pinch-translate-delta` (`s0 ∈ {256, 512} × rot0 ∈ {0°, 30°, 90°, -37.5°, 135.25°, 359.5°, -360°}`, moving focal, odd dimensions, nonzero `t0` saturation, inverted clamp bounds, and AlienPic `[256, 1024]` clamp limits), no-op-state & effect-only turns returning `1` or `2`, `AM_EFF_NATIVE` framing, flat JSON duplicate/raw-surrogate rejection, and `https_url` vectors (`https://example.com?q=a/b`, `https://example.com/@zorp` ACCEPT vs `https://user@example.com/` & IPv4/IPv6 REJECT).

```text
Phase 0 (Contract Freeze: Slice U + Slice M review):
  docs/ALIEN-UI-DESIGN.md + proto_ids.aln + gen_proto_ids.aln + golden_ui_v1_vectors.json
       │
       ├──► [Slice M1: Core Engine & DSL] (mobile owner)
       │      AM_PROFILE_UI_V1 core, AM_SLAB_WIDGET, unconditional aggregate NATIVE_CONFIG cap,
       │      writer-derived FULL_RESET bound, AM_SHEET_TOP_MARGIN_Q4=864, wasm32 guard, dsl.aln
       │         │
       │         ├──► [Slice M2: Native Hosts] (mobile owner)
       │         │      iOS UIKit+SwiftUI bridge (didAttemptToDismiss, customDetent, T*R*S, bounds+center),
       │         │      Android View+Compose bridge (density+pivot, pure-View sheet)
       │         │
       │         └──► [Slice W: Web/Wasm & AlienWeb] (web owner)
       │                ext/touch/web/ (am_wasm_exports.c + 6 JS modules + dev client + sw.js),
       │                lib/web/ (mw.aln allow-wasm-eval, static_bundle.aln, dev_reload.aln)
       │
       └──────────────► [Slice U: AlienPic E2E Integration] (ui owner)
                        Consumes BOTH Slice M2 AND Slice W:
                        examples/alienpic/ (alienpic.aln + build_web.aln + ios/)
                        + live GitHub Pages deploy + iOS Sim + Web/Touch E2E
```

### 9.2 Independent Acceptance Gates

1. **Slice M1 + M2 (mobile owner: `ext/touch/core/`, `lib/touch/`, `ext/touch/ios/`, `ext/touch/android/`, `tests/touch/`):**
   - Four-engine differential parity (`app.aln == am_vm == aot_c11 == aot_arm64`) under fixed `AMMR` inputs on all `golden_ui_v1_vectors.json` cases (including silent per-event ingress drops, identical-state turns, and effect-only turns returning `2`).
   - `AM_SLAB_WIDGET` exact byte gate (`< 1 MiB`), unconditional `8,193 B` aggregate `NATIVE_CONFIG` rejection (even when exact reset `< 32 KiB`), property test `reset_bound >= exact_count_only` + exact-fit / `+1 B` overflow, `widget_140_nodes_reset`, `widget_pool_overflow_recovery`, and `dsl.aln` golden tests (`rgba(255,...)`, negative `pinch-fx`, `pinch-translate-delta` with `[256, 1024]` clamp & `30°` Q16 rotation, `pan-vx`/`pan-vy`).
   - ASan/UBSan + `wasm32` freestanding guard + remote Apple Silicon iOS Simulator UIKit/SwiftUI containment, `didAttemptToDismiss`, `T*R*S` golden point `(140.000, 12.679)`, medium/large sheet reachability at actual native detents & leak test + Wave R0 `./build/alien-test --only 0` + cross-model review.

2. **Slice W (web owner: `ext/touch/web/`, `lib/web/{mw.aln,static_bundle.aln,dev_reload.aln}`, `tests/web/`):**
   - **Node 22 Wire, Stack & Fault-Injection Suite:** Byte-identical `AMBP` vs LP64 C11 on fixed `AMMR` stubs; Release 0-import / exact 18-fn+`memory` / `<= 48 KiB` gzip & Dev `<= 56 KiB` gzip audits; fresh-instance `memory.size` (`22/57/110` Rel, `23/59/116` Dev) + destroy/reinit high-water + `init` OOM unchanged-`instance_gen` tests; snapshot 32-byte `AmWasmOut` invariance across every illegal `(export × state)` pair AND overlapping-invalid-condition & malformed-payload vectors; fail-closed linked call-graph stack gate (`<= 192 KiB` on `256 KiB` stack) + live **256-level deep tree & 256-deep VM recursion** test; fault injection at `!has_tree` -> `FAULTED`, Phase 2 empty-read skip-ACK / clean-ACK / initial read error / probe error / unproven final ACK -> `FAULTED` without dispatching staged FIFO or entering recovery, Phase 3 throw (before & after clearing an active recognizer) + cancel-enqueue failure preserving `preResetActiveGestures` atomically + **clean non-recovery `FULL_RESET` with active gesture and fresh input already queued (drains cancels before fresh input)** + **two consecutive `FULL_RESET`s without an intervening `begin` (no duplicate cancel)** + exact 2-attempt recovery -> `FAULTED`, 3-in-10s validation breaker -> `FAULTED`, ANY escaping Wasm exception (`RuntimeError`/`RangeError`) zero-export discard, partial factory create & retained `updateConfig` throw cleanup; loopback WS binary reload (`<= 35 ms` p95 watcher-event-to-commit, atomic subscribe+snapshot race, `sessionId`/`socketId` isolation, `> 1 KiB` cumulative frame close `1009`).
   - **Real Browser Headless Suite (Playwright Chromium + WebKit + Firefox for `<a>.click()`):** Live DOM rendering; grapheme text wrapping + cache-miss `frame_w != max_w` reflow + `"\u200B"` + `document.fonts`/DPR re-arm; `LazyList` 10K unscaled + `> 5M px` scaled fractional-extent exact-bottom + no-patch scroll transform update + keyboard scroll echo test; real touch pinch/pan vs vertical scroll; FIFO flushed rAF turns (`permit = null`) + scripted `el.click()` rejection under active browser activation + single-use `activationPermit` multi-effect exhaustion; `T*R*S` golden point `(140.000, 12.679)`; Web sheet exact `safe_top + 54px` geometry + bottom reachability at `medium`/`large` + modal history tests (**declined pop, stacked `2 -> 1`, Back-driven final close without double-Back, Escape close, open -> close -> open -> close within one `popstate` latency, racing traversal landing on stale marker during cleanup while modal reopened, Forward onto stale marker, reload/bfcache `pageshow.persisted` with `modalCount == 0`, `modalCount > 0` reclaiming stale marker in place + Back close, AND `modalCount > 0` on non-modal base + Back close**); loopback watcher-event-to-rAF-callback `<= 55 ms` p95; both CSP profiles zero violations; XSS/URL/JSON raw-surrogate fuzz; static zero-WS-attempt check; **multi-generation `sw.js` tests** (Tab 1 on `N` receives exact `<N>` bytes after BOTH `N+1` AND `N+2` activate; `ALIEN_PIN_GEN` while `N+1` is waiting does NOT prune `N+1`; **rollback `N -> N+1 -> redeploy N` with concurrent prune contending on `"alienpic-sw-state"` Web Lock, rollback waiting `> 24 h` before prune/activate/offline launch, AND incomplete reinstall of a previously-ready generation expiring cleanly after `24 h`**; **install paused after last staging write while reservation expires & prunes before step 3** aborts cleanly without publishing deleted pointer; **concurrent unpinned first subresource requests for `N` and `N+1`** serve only winning generation and return `503` for loser; **eviction of cache resolved via `gen_cache[N]` while network already serves newer `N+1`** pins to `N+1` in passthrough mode, triggers `registration.update()`, loads `./v/N+1/...` with zero `503` (including when `gen_cache[N+1]` points to an evicted cache while old worker `N` is still active!), **verifies SHA-256 and rejects tampered responses on a post-activation passthrough miss**, and once `N+1` activates with a verified cache hit upgrades to `mode = "cached"` for full offline serving on the same tab; **same-generation cache replacement + orphan-delete interleaving during pinned older-gen lookup** succeeds with zero false `503`; **boot-message-first `ALIEN_PIN_GEN`** creates `{gen, ts, mode: "cached"}` without overwriting an existing passthrough pin; **empty-`clientId` requests** (allowed `activeGen` routed through `gen_cache[activeGen]` vs foreign `503`, both asserting zero `client_pin` writes); **missing `gen_cache[g]` pointer while URL exists in a private staging cache** returns `503` (zero global cache leak); **pointer swap/retirement during active-gen re-hydration** serves verified bytes without recreating a retired cache; **crash-interruption tests at install step 1/2/3 boundaries** preserve single-blob `./__sw_state.json` consistency; **navigation paused between lookup and pin write** serialized under `"alienpic-sw-state"` + paused before client enumeration preserves `N` via 30 s grace window; failed reinstall cleans up orphaned `stageName` & `pending_gen` without touching live cache; cross-generation `./v/<N+1>/...` request from tab pinned to `N` returns `503` without overwriting `N` pin; bogus `<gen>` returns `503` without creating cache; SHA-256 tamper rejection; offline cold launch)!
   - Wave R0 `./build/alien-test --only 0` + cross-model review.

3. **Slice U (ui owner: `docs/designs/touch/alien-ui-design.md`, `examples/alienpic/`, `gh-pages`):**
   - Integrates unified `examples/alienpic/alienpic.aln` + `build_web.aln` + `examples/alienpic/ios/` (consuming M2 + W).
   - Verifies identical `alienpic.ambc` on iOS Simulator (UIKit+SwiftUI `alienpic.world_card` + `native.share`), Android, and live GitHub Pages (`https://alienlang.github.io/alien/alienpic/`, confirming `.mjs` JS MIME, `.wasm` gzip transfer, `<= 85 KiB` shell budget, PWA offline launch, zero console errors, and 0/0 OSS IP/secret hygiene hits).

---

## 10. Risks, Failure Modes & Mitigations

- **Protocol ID or semantic admission drift:** Phase 0 frozen `proto_ids.aln` + `gen_proto_ids.aln --check` + `golden_ui_v1_vectors.json` across C11 native, C11 wasm32, Alien `app.aln`, Java, and JS.
- **Wasm stack overflow, trap, or ambiguous preflight error:** `--stack-first -z stack-size=262144` (`256 KiB`) + linked call-graph gate (`<= 192 KiB`) + live 256-depth test + ordered preflight checks leaving `AmWasmOut` byte-identical + `am_wasm_turn_state()`; ANY escaping Wasm exception discards instance with 0 Wasm calls.
- **Post-commit UI failure stranding effects or looping recovery:** Strict `read_effects()` ACK proof (`FAULTED` overrides recovery) + unconditional pre-publish gesture ledger + exact 2-attempt recovery + 3-in-10s abort breaker + `!has_tree` direct fault.
- **Canvas vs CSS text wrapping mismatch:** Host-owned grapheme (`Intl.Segmenter`) line plan pinned on mounted nodes + explicit `frame_w` reflow fallback with `overflow: hidden` + `"\u200B"` empty lines + cold-reset `measure_env_gen` bump.
- **Pinch/pan deadlocking `LazyList` vertical scrolling:** Instagram-style transient pinch-to-zoom on feed cards (fixed outer `p-clip`, signed focal points, exact Q5/Q16 `pinch-translate-delta` solving for app-clamped scale & clamping final `t0 + delta`, never binding `PAN` mid-gesture); `PAN` pre-bound only in dedicated lightbox (`touch-action: none`).
- **Browser activation theft or modal history races:** Trusted-provenance (`isTrusted`) single-use `activationPermit` + `registerEffect({ activationSensitive })` + strict FIFO flushed dispatch (`permit = null`); reconciled `{hostId, markerSeq}` modal history (`activeMarkerSeq`/`cleanupPending`, in-place `replaceState` on init/bfcache, zero watchdog push race).
- **Multi-tab PWA update pruning waiting cache or mixing versions:** Content-addressed `./v/<bundleSha12>/...` URLs + SHA-256 verified install + `caches.match(..., {cacheName})` + immutable document `client_pin` + `activated_gens`-only pruning (never prunes `installing`/`waiting` caches, fails closed on unknown pins); SW disabled in dev.
- **Native extension privilege escalation / XSS:** Trusted host-compiled factories, per-instance default-deny view & service allowlists, dual CSP profiles, zero `innerHTML`/`eval`, raw-text surrogate/duplicate-key JSON checks, component `https_url` validation, `<a rel="noopener noreferrer">`.
- **Leaked `UIHostingController` / `ComposeView` / stuck gestures:** Separated `mount_gen` + `bind_gen`, unconditional pre-publish gesture ledger + non-reentrant valid synthetic cancels (`PINCH arg0=256`, matching live `(node_id, kind)`), exception-safe cleanup scope, exact UIKit VC containment & Compose disposal.
- **Personal Apple signing secrets leaked to OSS git:** Gitignored `LocalSigning.xcconfig`, separated build/install/archive scripts (`ExportOptions.plist`), log redaction, and pre-push staged-content secret/IP scanner.

---

## Building Multi-Platform Apps with Universal AlienMVC

Alien-UI (`AM_PROFILE_UI_V1`) serves as the interactive UI engine underneath **[Universal AlienMVC](../../mvc.md)**: shared `defschema` / `Changeset` / `UniversalRoute` / `SyncDelta` domain logic and `defui-view` views compile directly to AlienTouch `VNode`s on iOS, Android, and Web PWA, and to validated `DisplayList` frames on Native Desktop (`mvc.desktop`) and AlienOS (`mvc.os`). See the **[Alien App Builder Guide](../../app-builder.md)**, **[Universal AlienMVC Design](../web/alien-mvc-universal-design.md)**, and **[Universal AlienPic (`examples/alienpic/mvc/`)](../../../examples/alienpic/mvc/README.md)**.
