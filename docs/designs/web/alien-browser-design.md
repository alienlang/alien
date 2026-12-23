<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="../../assets/alien-browser-icon-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="../../assets/alien-browser-icon.svg">
    <img src="../../assets/alien-browser-icon.svg" alt="AlienBrowser icon" width="44">
  </picture>
</p>

# AlienBrowser: Capability-Isolated, Formally-Validated Browser for AlienOS

- **Status:** Shipped / Archived Historical Design Record (v18.15; Sections 1-12 unanimously approved and Section 13 V18 Addendum converged across 15 three-provider adversarial review rounds; live user documentation lives in [`docs/browser.md`](../../browser.md)).
- **Scope:** Multi-domain capability-isolated browser on **AlienOS** ([`docs/designs/os/alien-os-design.md`](../os/alien-os-design.md), [`docs/os.md`](../../os.md)), flagship Tier-1 **Alien Markup Language (AML / `.amlb`)**, layered 4-gate security validation + Lean 4.36.0 `0 sorry` proofs, **AlienWeb** dual-serve (`lib/web/aml.aln`), Tier-2 bounded legacy HTML5/CSS/JS-DOM engine, and V15-V18 diet, performance, rendering, BiDi, `<canvas>`, WebAuthn, and Desktop V2 addenda.
- **Hard Invariants:** Zero edits to `src/`, frozen `lib/os*.aln`, frozen AlienTouch wire profiles, or crypto/TLS internals; pure `--caps none --strict-types` core modules; Wave R0 size caps (`lib/**/*.aln <= 2,000` LOC, fn `<= 150` LOC, `max-waivers 0`); zero external runtime dependencies.

---

## 1. Motivation, Architectural Thesis, Isolation Reality & Non-Goals

### 1.1 Architectural Thesis

AlienBrowser composes Alien's pure-Alien stack (`os*`, `acr_net`/`acr_tls`/`x509`/`acr_quic`/`acr_h2`/`acr_h3`/`acr_ws`/`dns`/`uri`/`deflate`, `png`/`jpeg`/`gif`/`webp_lossless`/`bmp`/`svg`/`ttf`/`raster`/`unicode`, `touch`, `lib/db/*`) around two core principles:

1. **Pure S-expressions everywhere (Tier-1 AML):** unambiguous `.aml` syntax and canonical O(N)-validated binary `.amlb` slabs with O(1) lexical styling and a bounded typed reactive bytecode VM (`AMLV1`).
2. **Defense-in-depth validation + authoritative runtime enforcement:** untrusted parsing runs in a zero-capability crashable `validator` domain, while `chrome`, `net`, `storage`, `decode`, and `compositor` enforce authenticated `TabPolicy` capabilities at runtime.

### 1.2 Honest Isolation Model Across Execution Hosts & TCB

- **Single-process pure model (`os_ref`):** enforces deterministic kernel authorization, per-slot channels, trusted boundary ledger, per-principal frame quotas, `--caps none` zero ambient I/O, and synchronous drain/scrubbing across tab recycling. Does not preempt infinite loops natively (requires hardware MMU or Web Workers).
- **Wasm32 browser playground:** `alien_os.wasm` stateful kernel + main-thread `chrome`/`compositor` + dedicated Web Workers (`validator`, `decode`, `tab-*`) with `0`-import Wasm isolation and staged transferable buffers.
- **Native AlienOS / Layer-1 MMU domains:** hardware address-space isolation and preemptive scheduling per domain.

### 1.3 Explicit Non-Goals

No JIT compiler in v1, no arbitrary WebGL/WebGPU/WebRTC/Service Workers/extensions, no silent ambient cookies/network access on untrusted pages, and no unverified C/Rust/JS browser engine dependencies.

---

## 2. Multi-Domain AlienOS Browser Architecture

### 2.1 Pre-Provisioned Domain Pool & Manifest Topology (20 Domains, 47 Objects)

Pre-provisioned domain pool separating TCB (`kernel`, `init`, `chrome`, `net`, `storage`, `compositor`) from crashable untrusted workers (`validator`, `decode`, and bounded `tab-0..tab-N` / `embed-*` slots). Recycling a tab destroys its state, advances `(slot, gen, nav_token)`, and scrubs all backing buffers before reuse.

### 2.2 Flow-Controlled Chunked IPC (`BIPC v1`), Per-Principal Quotas & Staged Worker Transfers

- **Full SHA-256 stream verification:** non-`END` chunks carry `0..4,056` bytes; the final `END` chunk (`seq == total_chunks - 1`, `flags == 1`) verifies full stream SHA-256 against `canonical_sha256` before publication, discarding fail-closed on mismatch.
- **Per-principal frame quotas & `DRAIN_SLOT(u)` barrier:** checked before `os-alloc-frame`; on slot recycle, `chrome`, `net`, `storage`, `decode`, and `compositor` synchronously drain and release every pending outbound frame addressed to slot `u` so stale cross-origin IPC can never replay into a recycled slot.
- **Staged external worker transfers:** commits detach (`ipc_commit_detach`) strictly after confirming buffer detachment (`buf.byteLength == 0`).

### 2.3 Navigation Policy, Authenticated Admission, Capability Mapping & Trusted Path

- **Top-level `NavigationPolicy` vs `TabPolicy`:** `chrome` never trusts `validator` for `final_origin`; it matches `CapRequest(nav_id, raw_sha256, canonical_sha256)` against `net`'s authenticated `NavResult(nav_id, final_url, final_origin, content_type, raw_sha256)` before binding `TabPolicy` and admitting canonical `.amlb` delivery directly from `validator` over `ch-<slot>-in`.
- **Capability mapping:** maps browser rights (`CAP_NET_SAME_ORIGIN`, `CAP_IMG`, `CAP_EMBED`, `CAP_STORAGE`, `CAP_CANVAS`, one-shot gesture-gated `CAP_CLIPBOARD_*`, `CAP_FILE_OPEN` with `G`+`K` stripped `rights & ~96`, `CAP_EXTERNAL_NAV`) onto attenuated AlienOS handles.

---

## 3. Tier 1: Alien Markup Language (AML): Pure S-Expressions Everywhere

### 3.1 Pure Zero-Interning `.aml` Surface Reader & Grammar (v1)

- Case-sensitive ASCII identifiers (`[a-z][a-z0-9_-]{0,63}`), UTF-8 strings (zero NULs), 59-bit safe integers, hex `#RGB`/`#RRGGBB`/`#RRGGBBAA` colors, and a closed vocabulary of 51 node kinds (`0..50`).
- Inline SVG decodes strictly inside `decode` with `SvgLimits` clamped to `BrowserLimits`.
- Tier 0 (`PURE_STATIC`) and Tier 1 (`PURE_INTERACTIVE`) require static URL literal slots (`link :to`, `img :src`, `embed :src`).

### 3.2 O(1) Lexical Styling (Zero CSS Cascade)

Named lexical style tables resolved in O(1) per node without selector matching or cascade backtracking.

### 3.3 Typed Reactive Bytecode VM (`AMLV1`, `lib/browser/aml_vm.aln`)

- Fixed state schema (`<= 64` typed fields, `<= 64 KiB` per string, `<= 512 KiB` total state) and typed event payloads (`:on-tap`, `:on-input <= 4,096 B`, `:on-toggle`, `:on-select`).
- 25 fixed opcodes (`0x01..0x19`) verified statically before execution with clamped fuel budgets and atomic transactional staging of updated `State` + `AmlEffect`s (discarded on fault).

### 3.4 Byte-Exact Canonical Binary Wire Format: `.amlb` (`AMLB` v1)

Flat canonical slab sections (`CAPS`, `META`, `STRS`, `STYLES`, `NODES`, `PROPS`, `CODE`) with dual O(N) partition verification eliminating tree-DAG cycles and property-overlap DoS; closed `PROPS` schema (`val_kind` in `0..2`, `key_id` in `0..13`).

---

## 4. Security Validation, Network Policy & Formal Verification

### 4.1 Gate 1: Canonical URL, IDNA, Origin, SSRF, TLS & Network Policy (`sec_url.aln`, `net.aln`)

- `sec-url-parse` enforces RFC 1123 ASCII DNS labels (`1..63` B/label, `<= 253` B total), IDNA/Punycode anti-spoofing, closed scheme allowlist (`https:`, `aml:`, controlled `http:` test flag), and SSRF / private-CIDR / DNS-rebinding blocks.
- Enforces TLS 1.3 verification, bounded redirects, and pre-decode compressed-size caps before `deflate`/`zlib`/`gzip` decompression.

### 4.2 Gate 2: Hierarchical Overflow-Safe Resource Budgets (`lib/browser/limits.aln`)

Default / hard-ceiling bounds enforced via overflow-safe arithmetic: `max_doc_bytes` (`4 MiB` / `16 MiB`), `max_response_bytes` (`16 MiB`, `50x` decompression ratio cap), node/depth/string/style/prop/bytecode/fuel/image/display-list/tile caps.

### 4.3 Gate 3: Static Security Auditor (`lib/browser/sec_validate.aln`)

- Assigns risk tiers: Tier 0 `PURE_STATIC` (`no_auto_fetch = t`, zero bytecode/fetches), Tier 1 `PURE_INTERACTIVE` (`no_auto_fetch = t`, pure `AMLV1` without `EMIT_EFFECT`), Tier 2 `SCOPED_ORIGIN` (declared `net`/`img`/`embed`/`storage` origins), Tier 3 `PRIVILEGED` (user-gesture one-shot grants only).
- Enforces structured embed attenuation: child `cap_mask` and per-class concrete origin sets (`net`, `img`, `embed`) must be subsets of parent's resolved sets.

### 4.4 Gate 4: Build-Time Formal Verification Kernel (`verify_sec.aln` & `verify_sec_theorems.lean`)

Two-layer formal proof architecture:
1. `lib/browser/verify_sec.aln` (extracted scalar decision contracts checked by `--verify-native` and Lean 4 `--verify`, `0 sorry`).
2. `lib/browser/verify_sec_theorems.lean` (Init-only Lean 4.36.0 structural theorems checked via `run_verify.aln --verify-acr-file` with `-DwarningAsError=true` and `#print axioms` audits).

---

## 5. Unified Layout, Text, Paint & Compositor Pipeline

### 5.1 Deterministic Q4 Geometry & Layout (`lib/browser/layout*.aln`)

All geometry uses clamped Q4 fixed-point units (`1 px = 16 Q4`, `[-2^29, 2^29 - 1]`) with deterministic `f64 -> Q4` text measurement across Block/Inline flow (`layout_flow.aln`), Flexbox (`layout.aln`), and Grid (`layout_grid.aln`).

### 5.2 Validated DisplayList, Committed HitIndex & Tiled Paint (`lib/browser/paint.aln`)

- Closed `DisplayList` commands (`FillRect`, `FillRoundedRect`, `StrokeRect`, `BlitGlyphRun`, `BlitBitmap`, `PushClip`, `PopClip`, `HitRegion`) validated by compositor before commit.
- `256x256` tiled RGBA rasterizer with glyph cache and pluggable `DisplaySink`s (headless RGBA/PNG, `wasm32-web` `<canvas>` + Security HUD, native window / AlienOS compositor).

---

## 6. Phase 2: AlienWeb Dual-Serve Integration (`lib/web/aml.aln`)

- Opaque `SafeAml` minted strictly after `aml-sec-audit` passes (sealing canonical `.aml`, `.amlb`, `risk_tier`, and digest).
- RFC 9110 `Accept` negotiation (`web-negotiate-aml`) serving `application/vnd.alien.aml+bin`, `application/vnd.alien.aml+sexp`, or `SafeHtml` fallback with `Vary: Accept`.

---

## 7. Phase 3: Tier-2 Bounded Legacy Web Engine

### 7.1 Zero-Duplication Reuse of `html5` & `css_selector`

Reuses `lib/html5*.aln` and `lib/css_selector.aln` directly under `--caps none`.

### 7.2 CSS Stylesheet Parser & Cascade (`css_parse.aln`, `css_cascade.aln`)

Bounded pure CSS parser, specificity resolver, and computed-style cascade feeding the shared Q4 layout and paint pipeline.

### 7.3 Legacy Security Boundary, ES Subset VM & Mediated DOM (`js_parse.aln`, `js_vm.aln`, `js_dom.aln`)

- Admits legacy pages as Tier 2 `SCOPED_ORIGIN` (or Tier 0 `PURE_STATIC` in Safe Reader Mode).
- Mediates every active sink: `<script src>` (same-origin HTTPS + fuel-bounded VM), `<form action>` (user-submit gesture + `sec-url-parse` + mixed-content check), `<meta http-equiv="refresh">` (blocked), `<base href>` (same-origin only).

---

## 8. Module Plan, Acceptance Criteria & Benchmarks

### 8.1 Planned Module Layout (Wave R0: every `lib/**/*.aln <= 2,000 LOC`, every fn `<= 150 LOC`, `max-waivers 0`)

- Pure core (`lib/browser/{limits,sec_url,aml_parse,amlb,aml_vm,sec_validate,verify_sec,layout*,paint*,legacy_html,css_*,js_*,web_v15,web_v16*,web_canvas2d,web_media_cold,storage*}.aln`).
- Adapters, demos, tests, and benchmarks (`examples/alien_browser/`, `lib/web/aml.aln`, `tests/browser/`, `bench/browser/`).

### 8.2 Executable Acceptance Criteria & Security Test Gates

Static Phase 0 size/format/link gates, Lean 4 formal verification gate (`0 sorry`), adversarial `test_browser_security.aln` (forged handles `ERR_PERM`, one-shot double-spend `ERR_REVOKED`, `CAP_FILE_OPEN` rights strip, cross-origin drain, sibling-tab crash survival), and multi-million-trial fuzzing.

### 8.3 Competitive Benchmarks & Optional Comparators (`bench/browser/`)

Workloads `W1` (parse/validate/style), `W2` (flow/Grid/lazy-list layout), `W3` (1280x720 tiled RGBA paint + single-tile repaint), `W4` (AlienOS multi-domain tab recycle & `BIPC v1` handoff), and `W5` (Tier-2 ES VM + mediated DOM).

---

## 9. Phased Execution Roadmap

Landed across Phases 0-3 and V15-V18 waves on `main` (see [`docs/browser.md`](../../browser.md) for current shipped capabilities and benchmarks).

---

## Runnable Implementation & Verification

Run `make test-browser` (`tests/browser/run_browser_tests.aln`), `make verify-browser` (`tests/browser/verify_browser_proofs.aln`), and `make bench-browser` (`bench/browser/results.json`).

---

## Using Universal AlienMVC with AlienBrowser & the Compositor

1. **Web dual-serve:** AlienMVC controllers pair `defview` `SafeHtml` with `web.aml/safe-aml-seal` + `web-negotiate-aml`.
2. **Compositor `DisplayList` presentation:** [`lib/mvc/display.aln`](../../../lib/mvc/display.aln) lowers `defui-view` `VNode` trees into `browser.paint/DisplayList` frames.

---

## 10. AlienBrowser V15 Architecture Addendum

### 10.1 Sub-750 KiB Cold Wasm32 Diet Wave 5, Per-Profile ABI & State Handoff

- Split Wasm32 profiles (0 Wasm imports across all profiles): Unified Full (`alien_browser.wasm`), Cold Lean Web (`alien_browser_web.wasm`, Gate 20 ratchet `<= 768,000 B` gz9 / `<= 1,992,294 B` raw), Lazy Tools & Media (`alien_browser_media.wasm`), and Lazy JS (`alien_browser_js.wasm`, activated only when a page admits live script).

### 10.2 CSS V15 Deterministic Rendering, Selectors & Anti-Spoofing (`lib/browser/web_v15.aln`)

- Linear/radial CSS gradients (`2..8` stops, zero-width hard stops, inscribed ellipse geometry), `box-shadow` (`<= 4` shadows, CSS-px pre-DPR clamps), `opacity`, aggregate per-frame effect-pixel and stream budgets, exact straight-alpha division-by-255, and two-phase candidate-relative occlusion anti-spoofing.

### 10.3 Sandboxed JS-DOM V15 (`lib/browser/js_dom_v15.aln` & `lib/browser/js_regex.aln`)

- Two-phase capability-gated `fetch(url, init)` (`GET`/`HEAD`/`POST`, `credentials: "omit"` mandatory, strict CORS-safelisted request header allowlist, CSP `connect-src`, opaque-origin denial, `redirect: "error"`, `<= 256 KiB` response cap) backed by a 5-tuple VM-minted invocation ledger `(realm_incarnation, nav_token, realm_gen, orig_turn_id, fetch_id)`.
- Stateful live-realm exports (`init`/`exec`/`event`/`settle_fetch`/`timer`/`read_last_out`) with monotonic `nav_seq`, settlement headroom invariant `in_flight_fetches <= rem_ids - 1`, lossless serialized `last_out` completion queue, identity-preserving DOM projection (`browser_render_web_dom_v15`), and linear-time Thompson-NFA `js_regex` with shared `/g` fuel budget and `<= 64 KiB` output cap.

### 10.4 Ecosystem Consolidation (`db_mobile` ADMC, `audio_rt` `<audio>`, Live Inspector)

- `lib/browser/storage_sync.aln`: bridges `lib/db_mobile/` ADMC sync with atomic `4,096`-row replica caps and transport-attested `(peer_id, peer_group_authorized)` binding.
- `lib/browser/web_audio_rt.aln`: bridges `lib/audio_rt/` bounded PCM decode/playback with separate encoded-input vs decoded-output ABI limits.

### 10.5 Perf Wave 9 Optimization Strategy & Benchmark Methodology

Cursor-indexed byte parsers (eliminating intermediate substring slices), O(cmds + tiles) 256px band-bucketed rasterization, exact straight-alpha fast path, and mandatory AST/RGBA/hit-test equivalence gates before timing claims.

### 10.6 Formal Verification Plan (611 Public / 632 Total Lean 4 `0 sorry` Proofs & Gate 20)

Expanded `verify_sec.aln` to 65 extracted contracts (`#58..#65`) and `verify_sec_theorems.lean` to 546 public / 567 total theorems (611 public / 632 total combined, covering `fetch()` ledger safety, straight-alpha exactness, occlusion safety, and Gate 20 Wasm32 size/corpus checks).

---

## 11. AlienBrowser V16 Design Addendum (`?v=16.0`)

### 11.1 Track 1: Diet Wave 6 (Sub-512 KiB Cold Wasm32) & Import Isolation

Cut over 1.0 MB of cold transitive source from `alien_browser_web.wasm` by factoring `BitmapAsset` into `lib/browser/bitmap_types.aln`, importing `raster_scan`/`raster_path` instead of umbrella `raster` (keeping PNG/deflate/image codecs in lazy `alien_browser_media.wasm`), and importing `lib/unicode_data_prop.aln` directly in `sec_url.aln`.

### 11.2 Track 2: CSS V16 (`lib/browser/web_v16.aln` + `lib/browser/web_v16_fx.aln`)

#### 11.2.1 Unified Presented-Frame Coverage Model (Paint, Hit-Test, Scroll & Section 10.2 Occlusion)

Single CSS-space Q16 transform + `<= 16`-entry clip chain with exact raw-determinant inverse (`M_inv_exact`, zero double-rounding drift), conservative forward-corner AABBs, discrete rounded-rect mask, and atomic paint-only pixel + stream-op (`MAX-STREAM-OPS = 65,536`) reservation before emitting any pixel or hit marker.

#### 11.2.2 2D CSS Grid & Explicit Placement

Supports `grid-template-{columns,rows}` (`px`, `%`, `fr`, `auto`, `minmax`, `repeat`, `auto-fit`/`auto-fill` with empty-track collapse), explicit `grid-{column,row}` spans, gaps, and `#66 sec-css-grid-v16-ok` hard bounds (`cols <= 64`, `rows <= 256`, `cols * rows <= 2,048`, `<= 4,096` probes).

#### 11.2.3 Bounded Inner Scroll Containers (`overflow: auto | scroll`) & Scrollport `position: sticky`

`scroll_map` keyed by monotonic `node_uid` (`#67 sec-scroll-container-ok`), CSS-pixel scroll deltas routed strictly against the committed complete `PresentedFrame`, and scrollport-clamped sticky offsets.

#### 11.2.4 Checked-Step Q16 2D Affine Transforms & Isolated Offscreen CSS Filters

Checked Q16 `mat_mul_checked` transforms plus isolated offscreen CSS filter layers with cumulative top-down `anc_blur_pad` (`<= 96` device px reach, failing closed with `frame_complete = 0` above 96 px), `MAX-V16-FILTER-LAYER-PX = 524,288` px reservation, and ordered `dest_clips` compositing.

#### 11.2.5 Complete `@media`, `@supports` & Nested `var()` Fallback Cascade

Full bounded evaluation of `@media`, `@supports`, and nested CSS custom property `var()` fallbacks with cycle rejection.

### 11.3 Track 3: Sandboxed Async JS-DOM V16 (`lib/browser/js_dom_v16.aln`) & Capability-Isolated `<canvas>` 2D (`lib/browser/web_canvas2d.aln`)

#### 11.3.1 Opt-In Live `fetch()` -> `Promise` Continuation, Uniform Transactional Staging & Strict-Whitelist `async`/`await`

Opt-in `v16_promises` turn execution with bounded microtask waves, transitive graph-tracing reclamation at end of turn, and all-or-nothing rollback of `r_work` (DOM, canvas, timers, pending fetches) on microtask/fuel/output-cap failure.

#### 11.3.2 Closed 41-Tag DOM Surface, Positive Per-Tag Attribute Allowlist, Universal Activation Eligibility & VM Prototype Invariant

Closed 41-tag HTML DOM API with per-tag positive attribute allowlist, frozen VM prototype invariant, and unified activation eligibility (including `<label for>` forwarding and button-less form rules).

#### 11.3.3 Capability-Isolated `<canvas>` 2D (`CAP_CANVAS`, `lib/browser/web_canvas2d.aln`)

Per-canvas (`w * h * 4 <= 1,048,576`) and aggregate (`total_canvas_px * 4 <= 8,388,608`) bounds, irreversible cross-origin taint non-exfiltration, and 6-field generation-bound `(uid, gen, content_turn_id, w, h, ...)` snapshot reconciliation into cold `alien_browser_web.wasm`.

### 11.4 Track 4: Perf Wave 10 & Pre-Registered Side-by-Side Safari TTFR Benchmark

Native ARM64 and hosted benchmark harness measuring apples-to-apples Time-to-First-Render with strict identical-observer and interval-censoring rules.

### 11.5 Track 5: Live Web Audio Playback (`?v=16.0`), Native Mobile V16 & Proof/Gate Plan

Adds live Web Audio playback wiring, mobile V16 parity, and Lean 4 proofs `#561..#610` covering Q16 transforms/filters, JS V16 promises/rollback, and `<canvas>` 2D bounds/taint safety.

---

## 12. AlienBrowser V17 Design Addendum (Live V16 Engine-to-Pixel Wiring, Diet Wave 7 Cold Wasm32, Unified CSS Math & Forms, Perf Wave 11, Rule 14 Showcase GIF & 751 Lean 4 Proofs)

### 12.1 Scope, Architecture & Non-Negotiable Constraints

Wires V16 layout/paint/canvas/JS end-to-end into authoritative `PresentedFrame` pixels while shrinking cold Wasm32 further and adding canonical CSS math, isolated form/password handling, and Find-in-Page.

### 12.2 Track 1: Authoritative `PresentedFrame` & End-to-End Live V16 Wiring

- Exact ceiling backing store (`backing_w <= 2560`, `backing_h <= 1600`, effective `eff_dpr_q4` in `[8, req_dpr_q4]`) with trailing partial-pixel non-interactivity.
- Single host publication gate with positive-dispatch-ack one-shot action tokens, output-only `#scroller` mirror, monotonic host epoch `[1, 2147483646]` + terminal sentinel `2147483647` with single `retireJsRealm()` barrier, durable `BwRealmFence`, ordered DOM mutations, all 6 committing turn exports wired to `web_canvas2d`, and per-node `img_req_id` image provenance ingress (`#73`).

### 12.3 Track 2: Diet Wave 7 (Cold Wasm32 Size Reduction & Complete Pre-Strip Closure Audit)

Pre-strip module closure audit reducing cold Wasm32 footprint; separate hosted `WKWebView` cold-boot methodology reporting first-paint vs fidelity-complete font-relayout (`font_gen` invalidation) honestly.

### 12.4 Track 3: Canonical CSS Math, Image Fitting, Chrome/Modal Boundary, Input/Password & Find Isolation

- Unified two-phase `calc()`/`min()`/`max()`/`clamp()` (`#74`, `<= 512` B, depth `<= 8`, `<= 32` ops) with shorthand expansion before unit resolution.
- Isolated form inputs (`#78`), tuple-bound ephemeral password shadow (`S.pwdShadow`) with pre-`fetch` same-origin barrier and zero-redirect direct HTTPS POST, and stream-revision-bound Find-in-Page (`#79`, `committed_content_rev`).

### 12.5 Track 4: Perf Wave 11, Expanded Apple Silicon Shootout & Rule 14 Showcase GIF Policy

Inherits Section 11.4 native ARM64 observer/censoring methodology and adds deterministic Rule 14 visual showcase GIF verification (12/12 finite pairs, visual showcase only, never timing evidence).

### 12.6 Track 5: Formal Verification (`751` Public / `772` Total Lean 4.36.0 `0 sorry` Proofs), Mobile V17 & Gate 22

Expands `verify_sec.aln` (`#73..#79`) and `verify_sec_theorems.lean` (`#659..#670` and V17 contracts) to **751 public / 772 total** Lean 4.36.0 `0 sorry` theorems plus Gate 22 end-to-end V17 tests.

---

## 13. AlienBrowser V18 Design Addendum (Perf Wave 12, Diet Wave 8, CSS/BiDi/JS-DOM V18, WebAuthn UV=0/UV=1 & Desktop V2 Adapters, 850 Lean 4 Proofs & Gate 23)

### 13.1 Scope, Architecture, Module Caps & Non-Negotiable Constraints

Five V18 tracks preserving `lib/browser/js_vm.aln` (`JsVal`/`JsRealm`/`JsStep` untouched) and `0 B` cold Wasm32 growth from cross-pillar adapters: Perf Wave 12, Diet Wave 8, V18 CSS/BiDi/JS-DOM/`wss://`/SSE/`64 MiB` image-decode sandbox, WebAuthn + Desktop V2 adapters, and 850 Lean 4 proofs.

### 13.2 Track 1: Perf Wave 12 (Off-Heap A/B Backing Store, Dependency-Checked Integral-Row Scroll + Tile Diffing, Context-Aware Atomic Publication & In-Render Document-Preparation Form Replay, Symmetric Benchmarks & Hosted FCP)

- Eliminates redundant pixel copies via off-heap A/B backing store, admits integral-row vertical scroll shifts + `256x256` tile diffing (`#89`), maintains dual `staged-pf` vs `committed-pf` frames inside `BwState`, performs atomic in-render fenced form replay (`browser_web_stage_form_restore_json`) before commit, and fails closed to hidden/fenced canvas on blit or context-loss failure.
- Cross-engine cold and warm wins use one external `CGDisplayStream` endpoint (`displayTime - t0`) with internal CPU render time reported separately.

### 13.3 Track 2: Diet Wave 8 (Per-Module Budget, Tree-Revision-Scoped Media Identity, Never-Relaxed Fallback Ladder & 51-Module Linked Audit)

Deletes dead `write-out-px`, isolates `web-h5-enum-inline-media` (`lib/browser/web_media_cold.aln <= 70` LOC) with tree-revision-scoped media identity across detector, extractor, and paint (preventing delayed old decodes from painting onto a new tree), and audits all 51 linked modules.

### 13.4 Track 3: Real-World Web Fidelity (Unified V18 CSS Extensions, Bounded BiDi, Realm-Threaded JS-DOM V18, Dual-Scrubbed `wss://`/SSE & Dedicated `64 MiB` `alien_browser_imgdec.wasm`)

- Multi-shadow / gradient V18 CSS extensions (`#85`), fixed-timestep `@keyframes`/`transition` ticker (`#90`, honoring `prefers-reduced-motion`), bounded Unicode 15.1 BiDi with child-local scoped overflow counters (`#86`, depth `<= 125`), and `js_es6_desugar.aln` / `js_dom_v18.aln` with explicit `8 MiB` heap cutoff `V18Fatal` (`#83`, `#84`).
- Dual-scrubbed native `wss://`/SSE over `acr-tls-connect-opts` (`#87`, deterministic `tls-abort-conn!` on error/stall) and dedicated `64 MiB` `alien_browser_imgdec.wasm` with unified magic-byte GIF/WebP routing across all profiles (zero host `createImageBitmap` fallback).

### 13.5 Track 4: Cross-Pillar Adapters -- Two-Domain WebAuthn (`dom=5 <-> dom=19`) & AlienOS Desktop V2 (`0 B` Cold Delta)

- Native/AlienOS `navigator.credentials.get()` composing read-only with `lib/os_vault_browser_v17.aln` (`#82`: `dom=5` exact-host RP-ID + `expected_cdj` verification -> `dom=19` vault assertion; `UV=1` stays fail-closed `ERR_NOSYS` until OS-Vault hardware prerequisite lands).
- AlienOS Desktop V2 adapter (`#88`, `chrome_dom == 5`, `tab_dom in [100, 103]`, incarnation-bound non-interchangeable clipboard modes, `0 B` cold Wasm32 delta).

### 13.6 Track 5: Formal Verification (`850` Public / `871` Total Lean 4.36.0 `0 sorry` Proofs), Make-Independent Proof Runner, Mobile V18 & Gate 23

- Shared make-independent runner `tests/browser/verify_browser_proofs.aln` verifying all extracted contracts (`#82..#90`) and Lean 4.36.0 structural theorems (`#751..#760`, grand unified V18 master theorem `#760`, totaling **850 public / 871 total** `0 sorry` theorems) alongside Gate 23 and Waves V18-1..V18-4 integration tests.

### 13.7 Design-Gate Approval Record (Round 15, `docs/design-review.md`)

Archived: Section 13 V18 Addendum closed after 15 three-provider adversarial review rounds (`v18.15`, `docs/design-review.md` Review-Outcome Authority) and landed across Waves V18-1..V18-4 on `main`.
