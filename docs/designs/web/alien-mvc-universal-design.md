# Universal AlienMVC: Compile-Time Multi-Platform MVC Across Web, Mobile, Native Desktop, and AlienOS

> **Status:** Design Specification (Approved v4.2, Unanimous 3/3 Convergence: Opus 5.5 + GPT-6.2-Sol + Gemini-4-Neon)
> **Related docs:** [AlienMVC Design](alien-mvc-design.md) · [AlienWeb Guide](../../web.md) · [AlienDB Guide](../../db.md) · [Alien-UI Design](../touch/alien-ui-design.md) · [AlienTouch UI Engine](../../touch.md) · [AlienOS Design](../os/alien-os-design.md) · [AlienOS App API](../../os.md) · [AlienBrowser Design](alien-browser-design.md)

---

## 1. Motivation, Architectural Thesis, and Non-Goals

### 1.1 Unifying Four Overlapping Application Stacks Without Abstraction Tax

Alien ships four strong, independent vertical stacks on `origin/main`:

1. **Web MVC (`lib/mvc/*`, 18 modules + `lib/web/*` + `lib/db/*`)**: compile-time `defschema`, `defmodel`, `defview` (`SafeHtmlBuilder`), `defroutes`, `defcontroller`, `MvcRepo` (`DiskDb` MVCC + delta-replicated readers), `StreamBroker` (SSE `event: mvc-op` HTML DOM patches), `defjob`, and `defapp`, accompanied by 128 public abstract-model theorems in `bench/verify/mvc/AlienMvcSafety.lean` (Lean 4.36.0, `0 sorry`).
2. **AlienTouch (iOS/Android) and Web PWA (`lib/touch/*` + `ext/touch/{core,ios,android,web}/`)**: freestanding C11 UI engine (`am_vm`, `am_layout`, `am_reconcile`, `am_codec`, `am_runtime`) plus AOT C11, direct ARM64, and `alien_mobile_vm.wasm` driving native UIKit/SwiftUI, Android Views/Compose, and Web/Wasm PWAs under frozen `AM_PROFILE_UI_V1 = 2`. `lib/touch/mvc.aln` already shares `mvc.{core,changeset,schema}` and mirrors the flat `:keyword` view macro (`deftouch-view`).
3. **AlienOS (`lib/os*.aln`, `examples/alien_os/`)**: three-layer capability-actor microkernel with `--caps none` pure `OsProg` apps receiving injected `DirCap`, `FileCap`, `TxCap`, `RxCap`, `ClockCap`, and `ConsoleCap` handles and transferring linear frames via zero-copy `os-send-move` (`ERR_MOVED`).
4. **AlienBrowser and Compositor (`lib/browser/*`, `lib/web/aml.aln`)**: 20-domain capability-isolated browser on AlienOS with explicit dual-serve AML (`web-negotiate-aml` over sealed `SafeAml` plus `SafeHtml` fallback) and a pure `--caps none` validated `DisplayList` + `HitEntry` + software rasterizer (`lib/browser/paint.aln` over `raster` and `ttf`).

Building one application spanning **Web**, **iOS/Android/Web PWA**, **Native Desktop**, and **AlienOS** currently lacks: (a) a unified capability/effect and route contract across targets, (b) an authenticated model-delta sync protocol and broker decoupled from HTML DOM patches, (c) a pure-Alien `VNode` -> `DisplayList` presenter plus native desktop C11 host, (d) an isolated multi-domain AlienOS MVC runner, and (e) a flagship multi-platform sample sharing one `defschema` and `db` store across platforms.

### 1.2 Architectural Thesis: Universal Core + Target-Specialized Compile-Time Backends

Universal AlienMVC draws the cross-platform seam at the **compile-time application architecture boundary**, never at a lowest-common-denominator runtime widget tree:

- **Universal Pure Core (`--caps none --strict-types`, shared across Native, Server, Desktop, AlienOS, AOT AlienTouch, and `--target wasm32-web`):**
  1. **Model & Validation (`M`)**: `defschema`, `Changeset`, strong parameters (`RawParams`/`PermittedParams`), `:expose` JSON codecs, and a single checked `db.store` mutation layer (`TableSchema`, MVCC transactions, uniqueness, FK existence, and `row-ver` CAS).
  2. **Canonical Routing (`R`)**: one canonical route AST (`LitSeg`, `ParamStr`, `ParamI64`) with explicit per-target lowerings and a single decode boundary for Web (`RouteDoc` + `BearerScopeTable`), Mobile (`AM_EV_DEEP_LINK`), Native Desktop, and AlienOS (`app://<expected-app>/...`).
  3. **Controller Guards & Capability-Explicit Effects (`C`)**: fail-closed `BeforeOutcome` guard chains plus declarative `AppCapSet` / `MvcEffect` ADTs translated explicitly (never bit-punned) onto each platform host authority boundary.
  4. **Authenticated Model Sync (`S`)**: dedicated `mvc-delta-v1` model-sync feed served by an additive `!actors` `SyncBroker` (`lib/mvc/sync_broker.aln`, separate from existing HTML `mvc-op` `StreamBroker`), authenticated upstream mutation endpoint (`POST /api/v1/sync/mutations`), authoritative set-state deltas, 3-state generation-qualified client cursor (`SyncLive | SyncNeedsResync(target-gen, min-seq) | SyncRevoked`), and principal-bound, target-budgeted offline mutation outbox (`SyncOutbox`).
- **Two Honest Compile-Time View Languages (Zero Runtime Polymorphic Widget Overhead):**
  1. **Document View (`mvc.view/defview`)**: semantic HTML + forms + CSRF compiling directly to single-pass `SafeHtmlBuilder` (preserving AlienMVC's `>= 0.95x` matched-workload Raw AlienWeb target, SEO, CSS Grid, RTL; optional AlienBrowser AML dual-serve uses explicit `web.aml/safe-aml-seal` + `web-negotiate-aml` alongside `SafeHtml`, not implicit `defview -> AML` translation).
  2. **Interactive App View (`mvc.universal/defui-view`)**: unified flat `:keyword` layout DSL compiling at macro time to `touch.ui/VNode` (`AM_PROFILE_UI_V1 = 2`), consumed by:
     - **iOS, Android, and Web PWA (AMBC/AOT/Wasm)** via existing `ext/touch/{core,ios,android,web}/` (`AMBP v1` / `AMBC v1`),
     - **AlienOS isolated GUI domains** via `mvc.display` -> compact renderable `CompactDisplayFrame` (`<= 3,900 B` inside AlienOS's `4,096 B` linear frame ceiling) -> separate `compositor` `os-run` domain validating and rasterizing via unmodified `browser.paint/compositor-validate-display-list` + `compositor-paint-rgba`,
     - **Native Desktop** via `mvc.desktop` (single authoritative `DiskDb` + `mvc.display` full-frame software rasterizer) and an independent pure-Alien `AMBP v1` desktop host (`lib/touch/desktop_host.aln` over `touch.app` + `touch.codec`).
- **Honest AlienTouch Pure Profile (`.ambc`) Boundary:**
  - `lib/touch/fe.aln` rejects `(module ...)`, `(import ...)`, generic structs/ADTs, user `defmacro`, unordered `map`, closures, floats, and `!strbuf`, and constrains integers to `I_MOB` (`[-2^58, 2^58 - 1]`).
  - Therefore, **AOT AlienTouch / Native / Wasm32** builds import `examples/alienpic/mvc/schema.aln` and `store.aln` directly verbatim, while **`.ambc` AlienTouch Pure Profile** builds consume a checked standalone monomorphic projection emitted by `tools/mvc/alien_mvc.aln gen touch-schema` (using bounded integer fields and list-backed local state synchronized over `mvc-delta-v1`). The design never claims `db.store` compiles through `lib/touch/fe.aln`.

```text
                +-------------------------------------------------------+
                |     UNIVERSAL ALIENMVC CORE (--caps none, pure)       |
                |  mvc.{core,changeset,schema,universal,sync}       |
                |  defschema | Changeset | Canonical Routes | Effects   |
                |  Authenticated SyncDelta (v1) | SyncCursor | db   |
                +-----------+-------------------------------+-----------+
                            | compile-time macro lowering   |
          +-----------------+                               +-------------------+
          |                                                                     |
          v                                                                     v
+-------------------------------+                             +----------------------------------+
| Document View (`defview`)     |                             | App UI View (`defui-view`)       |
| SafeHtmlBuilder (HTML/Forms)  |                             | touch.ui/VNode (UI_V1 = 2)  |
| + optional explicit SafeAml   |                             +--------+-----------------+-------+
+---------------+---------------+                                      |                 |
                |                                                      v                 v
                v                                             +----------------+ +-----------------------+
+-------------------------------+                             | Mobile & PWA   | | Desktop & AlienOS     |
| AlienWeb Server               |                             | AOT/Wasm:      | | mvc.display       |
| mvc.app + DiskDb/ACR      |                             |  direct schema | |  -> paint.aln Display |
| HTML SSE (`mvc-op`)           |                             | AMBC Pure:     | | AlienOS: 2 disjoint   |
| + SyncBroker (`mvc-delta-v1`) |                             |  gen mobile-   | |  os-run domains (app  |
| + POST /api/v1/sync/mutations |                             |  schema proj.  | |  -> IPC -> compositor)|
+-------------------------------+                             | ext/touch/*   | | Desktop: DiskDb +     |
                                                              +----------------+ |  display + C11 host   |
                                                                                 +-----------------------+
```

### 1.3 Hard Invariants and Explicit Non-Goals

- **Zero `src/` edits and zero crypto edits**: all cryptography remains exclusively in `crypto`, `web.{mw,auth}`, `webauth`, and `acr_tls*`. Non-secret content fingerprints and body hashes use Alien's built-in `sha256` stdlib primitive (`docs/api-reference.md`; already called directly in `lib/web/aml.aln:44`).
- **Zero breaking changes to existing contracts**: all 18 existing `lib/mvc/*.aln` modules, `AM_PROFILE_{LEGACY,WAVE3,UI}_V1`, `ext/touch/web/` size gates (`<= 24 KiB` gz-6 and gz-9 in `tests/web/slice_w_host_test.aln`; `<= 24.5 KiB` JS gz-9 and `<= 85 KiB` cold shell in `examples/alienpic/build_web.aln`), `lib/browser/paint.aln`, `lib/os*.aln`, `examples/alienpic/alienpic.aln`, and `examples/alienpic/playground/*` remain untouched and backward-compatible.
- **Unified Cross-Platform Integer Ceiling (`SYNC-MAX-SEQ = 4503599627370495`, i.e., `2^52 - 1`)**: EVERY synced sequence number, database generation, primary key (`pk`), `actor-id`, and cross-platform `ParamI64` uses `[0, 4503599627370495]` (for `seq`/`db-gen`, `[1, 4503599627370495]`). This bound fits losslessly inside AlienOS `os_sys/os-ctr-max` (`2^52 - 1`), JavaScript `Number.MAX_SAFE_INTEGER` (`2^53 - 1`), Mobile `I_MOB` (`2^58 - 1`), and Web `i64`.
- **Wave R0 and purity discipline**: every new `lib/mvc/*.aln` module `<= 2,000` LOC, every function `<= 150` LOC, `--strict-types`, zero `!dyn`, zero global mutable state, tail-recursive hot loops.
- **Explicit Non-Goals**:
  - No replacing `SafeHtmlBuilder` web pages with fixed-frame Q4 canvas rendering.
  - No implicit `defview -> AML` compiler or MVC WebSocket server rewrite in this phase (WS serving remains staged per `docs/designs/web/alien-mvc-design.md` Phase 4).
  - No X11/Wayland/AppKit build-time link dependencies in CI; `lib/touch/desktop_host.aln` (`touch.desktop_host`) is a pure-Alien (`--caps none --strict-types`) pluggable-callback host plus a headless RGBA/PPM fixture (explicitly distinct from a windowed OS backend).
  - No modifying `examples/alienpic/alienpic.aln`, `examples/alienpic/assets/*`, or `examples/alienpic/playground/*`.

---

## 2. Module Architecture and Normative Contracts

All new library modules are strictly additive under `lib/mvc/` and `lib/touch/desktop_host.aln`:

- **`lib/mvc/universal.aln`:**
  - **Target LOC (Cap):** ~480 (2,000)
  - **Purity / Caps:** `--caps none`
  - **Responsibility:** `MvcTarget`, `AppCapSet` + explicit `mvc-caps->touch-mask`, `MvcEffect` + strict URL/path gating, canonical `RouteSeg` AST + single-decode per-target route lowerings (`RouteDoc` + `BearerScopeTable`, Mobile deep links, AlienOS `app://<expected-app>/...`), `mvc-run-guards`, compile-time `defui-view`/`ui-node` macro
- **`lib/mvc/sync.aln`:**
  - **Target LOC (Cap):** ~520 (2,000)
  - **Purity / Caps:** `--caps none`
  - **Responsibility:** `SyncDelta` (authoritative set-state ops, `0..2^52-1` IDs, depth `<= 16` pre-scan + `parse-unique`, exact JSON envelopes), `SyncState` (`SyncLive | SyncNeedsResync(target-gen, min-seq) | SyncRevoked`), `SyncCursor` (generation-qualified progress-safe resync & monotonic reauth), `mvc-delta-v1` SSE codec, principal-bound target-budgeted `SyncOutbox` with permanent-4xx quarantine
- **`lib/mvc/sync_broker.aln`:**
  - **Target LOC (Cap):** ~400 (2,000)
  - **Purity / Caps:** `!io !actors`
  - **Responsibility:** Additive `!actors` pub/sub broker for `mvc-delta-v1`: generation-qualified `SyncAttachGrant` (`after-gen`, `after-seq`, `auth-exp-unix`, cookie `sid` or Bearer `"jwt:" + jti`), generation-first `sync-broker-sweep-watermark`, periodic credential-expiry disconnection, synchronous `sync-broker-revoke`, and SSE framing over `web.sse`
- **`lib/mvc/display.aln`:**
  - **Target LOC (Cap):** ~520 (2,000)
  - **Purity / Caps:** `--caps none`
  - **Responsibility:** `VNode` -> `AM_PROFILE_UI_V1` `ViewTree` admission (`view-admit-err`) -> `layout-admitted-tree` -> `browser.paint/DisplayCmd` (exact `proto_ids.aln` constants, `HIT-ACTION` for all hit regions), scroll-offset & virtual-window coordinates, frame-scoped `(frame-seq, hit-bindings)`, SHA-256 content-sensitive frame fingerprint, RGBA/PNG rasterizer wrapper, compact renderable `CompactDisplayFrame` (`<= 3,900 B`, `<= 48` cmds) with strict untrusted decoder admission
- **`lib/mvc/os.aln`:**
  - **Target LOC (Cap):** ~450 (2,000)
  - **Purity / Caps:** `--caps none`
  - **Responsibility:** AlienOS capability-isolated MVC runner using **two disjoint `os-run` invocations** (`app` domain vs separate `compositor` domain), least-privilege 4-domain manifest (`rights = 3` R|W on `/app`, zero `K` revoke right), `FileCap` CAS (`ERR_CAS`, `lib/os.aln:320`) persistence with whole-snapshot `<= 65,536 B` budget, 2-phase interactive turn (`os-mvc-step` passing `(frame-seq, hit-idx)` to `app`'s persisted bindings + `ref-drain`), renderable `CompactDisplayFrame` `os-send-move` + `os-release-frame`, and separate `G`-fixture isolation proofs
- **`lib/mvc/desktop.aln`:**
  - **Target LOC (Cap):** ~380 (2,000)
  - **Purity / Caps:** `!fs !fs-ro !io !try`
  - **Responsibility:** Offline-first native desktop MVC host with **one authoritative `DiskDb` root** (`disk-db-open-mode` 4-arg + `disk-db-create` only on a genuinely empty/uninitialized dir), single-txn atomic commits via `disk-db-exec-txn-checked` adopting the replacement handle on BOTH outcomes (reserved sync table `65500`), explicit `disk-db-checkpoint` + fence check + checked `disk-db-close`, `mvc.display` rendering (always refreshing `(frame-seq, hit-bindings)`), and `mvc.sync` delta import/export
- **`lib/touch/desktop_host.aln`:**
  - **Target LOC (Cap):** ~650 (2,000)
  - **Purity / Caps:** `--caps none`
  - **Responsibility:** Standalone pure-Alien `AMBP v1` desktop host (`touch.desktop_host`) over `touch.app` and `touch.codec` (`AM_PROFILE_UI_V1 = 2`): full 4-phase commit protocol (Phase-1 shadow validation + `app-abort` / `app-emit-recovery-reset`; Phase-2 pre-reserved effect staging + `app-commit` / `app-read-effects` / `app-ack-effects`; Phase-3 shadow swap + `present-frame`; Phase-4 best-effort `handle-effect`) + headless RGBA/PPM software fixture (`tests/touch/test_desktop_host.aln`)

---

### 2.1 Universal Capabilities, Effects, Canonical Routing, and `defui-view` (`lib/mvc/universal.aln`)

#### A. Target, Capability Attenuation, and Explicit Per-Platform Translation

```lisp
(data MvcTarget
  (TargetWeb) (TargetTouch) (TargetDesktop) (TargetAlienOs))

;; Logical MVC capability bits (internal policy vocabulary; NEVER bit-punned onto AM_CAP_*!):
;; CAP-DB-READ=1, CAP-DB-WRITE=2, CAP-NET-SYNC=4, CAP-DISPLAY=8,
;; CAP-HAPTIC=16, CAP-SHARE=32, CAP-CLIPBOARD=64, CAP-OPEN-URL=128,
;; CAP-TIMER=256, CAP-CONSOLE=512  (CAP-ALL-MASK = 1023)
(struct AppCapSet (mask i64))
```

- **Defense-in-depth policy value vs host enforcement**: `AppCapSet` is a pure policy filter, not an unforgeable kernel token. Authoritative enforcement ALWAYS happens at each host boundary:
  - **Web**: authenticated `MvcCtx` principal, CSRF/Origin/Bearer gates, and `MvcRepo` write preconditions.
  - **AlienTouch / Web PWA**: `am_runtime.c` `slot->cap_mask & app->host_policy_mask`, per-instance native service allowlist (`am_web_native.mjs` / iOS / Android), and trusted-provenance `activationPermit`.
  - **AlienOS**: kernel `CapTable` slot ownership/rights/epoch for `DirCap`, `FileCap`, `TxCap`, and `RxCap`; SDK launcher grant policy for `ClockCap` and `ConsoleCap` (which are SDK-issued tokens, not kernel `CapTable` slots).
- **Explicit Mobile Mask Translation (`mvc-caps->touch-mask`, ZERO raw bitmask pass-through)**:
  Maps each logical bit individually to `touch.proto_ids` constants (`AM-CAP-TIMER=1`, `AM-CAP-LOG=2`, `AM-CAP-HAPTIC=4`, `AM-CAP-NET=8`, `AM-CAP-STORAGE=16`, `AM-CAP-NATIVE=32`), then intersects with the host's trusted `host-policy-mask` via `fxand`:
  - `CAP-TIMER` -> `AM-CAP-TIMER` (1)
  - `CAP-CONSOLE` -> `AM-CAP-LOG` (2)
  - `CAP-HAPTIC` -> `AM-CAP-HAPTIC` (4)
  - `CAP-NET-SYNC` -> `AM-CAP-NET` (8)
  - **`CAP-DB-WRITE` ONLY** -> `AM-CAP-STORAGE` (16) (a read-only `CAP-DB-READ` set NEVER grants host storage write authority; read-only queries run over in-memory/snapshot state)
  - `CAP-SHARE | CAP-CLIPBOARD | CAP-OPEN-URL` -> `AM-CAP-NATIVE` (32), PLUS separate per-service allowlist check (`native.share`, `native.clipboard`, `native.open_url`), payload byte caps (`title <= 120 B`, `text <= 1024 B` for share / `1..7800 B` for clipboard, `url <= 2048 B`), strict `https://` LDH-host URL validation (no userinfo `@`, no IPv4/IPv6 literals, no `\`, no control/whitespace), and activation requirement (`activationSensitive: true`).
- **Monotonic attenuation**: `(cap-attenuate parent mask)` returns `(make-appcapset (fxand (appcapset-mask parent) (fxand mask 1023)))`.
- **Fail-closed effect gating (`mvc-gate-effects`)**: evaluates every `MvcEffect` against `caps` + payload/URL/path validators, returning `(pair allowed denied)` and denying any unknown/malformed effect fail-closed.

#### B. Canonical Route Segment AST, Single-Decode Web Boundary & Per-Target Lowerings

```lisp
(data RouteSeg
  (LitSeg (lit str))       ;; non-empty ASCII [A-Za-z0-9._-]+; "."/".." forbidden; if TARGET-TOUCH is set, [A-Za-z0-9_-]+ only (no ".")
  (ParamStr (name str))    ;; string capture (1..128 B; if TARGET-TOUCH is set, [A-Za-z0-9_-]+ only)
  (ParamI64 (name str)))   ;; strict non-negative decimal integer in [0, 4503599627370495] (2^52 - 1), no "+", no leading zero except "0"

(struct UniversalRoute
  (name str)
  (method str)             ;; "GET" | "POST" | "PUT" | "PATCH" | "DELETE" | "NAV"
  (segs (list RouteSeg))
  (handler-name str)
  (auth-mode sym)          ;; 'session | 'bearer
  (format sym)             ;; 'html | 'json
  (screen-id i64)
  (pres-kind i64)          ;; 0 = root screen, 1 = AM-PRES-NAV, 2 = AM-PRES-SHEET, 3 = AM-PRES-ALERT
  (title str)
  (target-mask i64))       ;; TARGET-WEB=1, TARGET-TOUCH=2, TARGET-DESKTOP=4, TARGET-ALIENOS=8
```

- **Single-Decode Web Auth Classification & Dispatch Boundary (Zero Double-Decoding, Zero Prefix Mismatch)**:
  - Callers strip `?query` / `#fragment` BEFORE passing a path to routing (`universal-normalize-target-path` rejects `?` and `#` fail-closed).
  - For **Web (`TargetWeb`)**, `mvc.router/BearerScopeTable` (`lib/mvc/router.aln:30`) classifies the raw request path by literal ASCII prefix, and `mvc.router/mvc-route-match` (`:83-90`) matches the raw path and runs **exactly one** `uri/uri-decode-component` per captured parameter segment (never pre-decoding the full path, which would double-decode `%252e%252e`!).
  - To guarantee pre-body `BearerScopeTable` classification and final `mvc-route-match` ALWAYS agree, `universal-web-preflight-path(raw-path)` runs **once before BOTH stages**: rejects `?`, `#`, NUL, `\`, C0/DEL, empty `//`, raw `.`/`..` segments, AND rejects ANY `%` escape inside static literal prefix segments (e.g., `/%61pi/...` fails closed with `400 Bad Request` instead of bypassing `/api` bearer classification!) and rejects `%2f`/`%2F`/`%5c`/`%5C`/`%00` anywhere in raw path! The exact same validated raw path then feeds BOTH `bearer-scope-lookup` AND `mvc-route-match`.
  - For `ParamI64` on Web routes, `universal-routes->web-docs` lowers to `:id<i64>` AND generated/shared Web handlers MUST parse captured IDs via `universal-parse-id` (`mvc.core/parse-i64-strict` + `0 <= v <= 4503599627370495`, rejecting `+`, leading zeros beyond `"0"`, negatives, and `>= 2^52`) so Web enforces the exact same `[0, 2^52 - 1]` ceiling as Mobile/Desktop/AlienOS!
- **Explicit per-target lowering**:
  - `universal-routes->web-docs`: excludes `"NAV"`-only routes and routes without `TARGET-WEB`, rejects duplicate/ambiguous `(method, pattern)` collisions.
  - `universal-routes->bearer-scopes`: extracts the leading static literal prefix of every `'bearer` Web route (`[A-Za-z0-9_-]+` segments only) and fails closed with `Err(...)` if ANY `'session` Web route matches a `'bearer` prefix.
  - `universal-route->touch-pattern`: lowers `ParamI64(id)` -> `:id:i64` and `ParamStr(slug)` -> `:slug`, rejecting `.` in `LitSeg` and enforcing `touch.codec/deep-link-route-valid?` (`[A-Za-z0-9_-]+` segments, `<= 2,048 B`).
- **Mobile / Desktop / AlienOS path canonicalization (`universal-normalize-target-path(target, expected-app, raw)`)**:
  - Callers strip any query/fragment first (`?`/`#` rejected fail-closed).
  - Rejects raw `%` directly on Mobile/Desktop/AlienOS, plus NUL, `\`, C0/DEL, `.`, `..`, and `//`.
  - On `TargetAlienOs`, accepts `/...` or `app://<app-name>/...` and **requires `<app-name> == expected-app`** (`[a-z0-9_-]{1,32}`; mismatched authority fails closed).
  - On `TargetTouch`, enforces `touch.codec/deep-link-route-valid?` (`[A-Za-z0-9_-]+` segments, `<= 2,048 B`).
- **Round-trip-verified path building (`universal-build-path-for(target, expected-app, route, params)`)**: substitutes every `ParamStr` / `ParamI64` (`[0, 4503599627370495]` strict decimal for `ParamI64`), builds the path, and validates the output against `universal-normalize-target-path` (or `universal-web-preflight-path` for `TargetWeb`) before returning `Ok(path)`.

#### C. Unified Compile-Time App View DSL (`defui-view` / `ui-node`)

Compiles flat `:keyword` S-expressions directly into `touch.ui/VNode` with full `--strict-types` annotations, rejecting unknown or duplicate `:keyword` attributes at macro time:

- **Tags**: `:box`, `:vstack`/`:column`, `:hstack`/`:row`, `:zstack`, `:text`, `:button`, `:input`/`:text-field`, `:image`, `:scroll`/`:scroll-view`, `:lazy-list`, `:toggle`, `:spacer`, `:native`.
- **Attributes (exact symbolic constants from `lib/touch/proto_ids.aln`)**:
  - Layout: `:key`, `:w`, `:h`, `:min-w`, `:min-h`, `:max-w`, `:max-h`, `:grow`, `:shrink`, `:gap`, `:pad`, `:align`, `:justify`, `:align-self`, `:lazy-spec` (`ui/LazySpec`), `:scroll-spec` (`ui/ScrollSpec`).
  - Scalar props: `:bg` (`AM-PROP-BG-RGBA=1`), `:fg` (`AM-PROP-FG-RGBA=2`), `:size` (`AM-PROP-FONT-SIZE-Q4=3`), `:weight` (`AM-PROP-FONT-WEIGHT=4`), `:radius` (`AM-PROP-RADIUS-Q4=5`), `:border-w` (`AM-PROP-BORDER-W-Q4=6`), `:border-rgba` (`AM-PROP-BORDER-RGBA=7`), `:opacity` (`AM-PROP-OPACITY-Q8=8`), `:z` (`AM-PROP-Z-INDEX=9`), `:checked` (`AM-PROP-CHECKED=10`), `:enabled` (`AM-PROP-ENABLED=11`), `:clip` (`AM-PROP-CLIP=12`), `:max-lines` (`AM-PROP-MAX-LINES=14`), `:text-align` (`AM-PROP-TEXT-ALIGN=15`), `:field-id` (`AM-PROP-FIELD-ID=16`, required nonzero for `:input`/`:text-field`), `:fit` (`AM-PROP-IMAGE-FIT=18`), `:anim-ms` (`AM-PROP-ANIM-DURATION-MS=27`), `:anim-curve` (`AM-PROP-ANIM-CURVE=28`).
  - String props: `:text` (`AM-PROP-TEXT=100`), `:placeholder` (`AM-PROP-PLACEHOLDER=101`), `:asset` (`AM-PROP-ASSET-ID=102`), `:label` (`AM-PROP-A11Y-LABEL=103`), `:role` (`AM-PROP-A11Y-ROLE=104`), `:test-id` (`AM-PROP-TEST-ID=105`), `:native-kind` (`AM-PROP-NATIVE-KIND=108`), `:native-config` (`AM-PROP-NATIVE-CONFIG=109`).
  - Events: `:on-tap` (`AM-EV-TAP=2`), `:on-long-press` (`AM-EV-LONG-PRESS=3`), `:on-change` (`AM-EV-TEXT-CHANGE=4`), `:on-toggle` (`AM-EV-TOGGLE=5`), `:on-scroll` (`AM-EV-SCROLL=6`), `:on-swipe` (`AM-EV-SWIPE=11`), `:on-refresh` (`AM-EV-REFRESH=12`), `:on-pinch` (`AM-EV-PINCH=15`), `:on-pan` (`AM-EV-PAN=16`), `:on-double-tap` (`AM-EV-DOUBLE-TAP=17`), `:on-native` (`AM-EV-NATIVE-EVENT=18`).
- **Control forms & layout-neutral `:when`**: `:if`, `:let`, `:let*`, and **`:when`** inside child lists compiles via conditional list splicing (`(append (if cond (list child) nil) rest)`) so a false `:when` **omits the child completely** (zero empty nodes, zero flex `:gap` shift, never calling `ui/v-spacer` which adds `flex-grow=1`!). If used as a standalone root expression, `:when` emits an explicit zero-size non-growing `(ui/v-box 0 (ui/style-with-flex (ui/style-with-size (ui/default-style) 0 0) 0 0 0) nil)`.
- **Presentation stack**: aligns with `proto_ids.aln` (`AM-PRES-NAV=1`, `AM-PRES-SHEET=2`, `AM-PRES-ALERT=3`); root screen sits outside `present-stack` in `ViewTree`.

---

### 2.2 Authenticated Model Sync Protocol, `SyncBroker`, and Offline Outbox (`lib/mvc/{sync,sync_broker}.aln`)

#### A. Separation From HTML `mvc-op`, Uniform Visibility, Authorization & Dedicated `SyncBroker`

- **Zero edits to `lib/mvc/stream.aln`**: existing `StreamBroker` continues serving HTML DOM patches (`event: mvc-op`, `{ch,seq,gen,a,t,h}`, snapshot `{snap_seq,html}`).
- **Structurally disjoint watermark namespace**: model-sync watermarks use key `"v1/sync/" + channel` (containing `/`, which HTML `stream-channel-valid-p` `^[a-z0-9:_-]{1,64}$` unconditionally rejects), guaranteeing zero sequence collision between HTML and model-sync streams.
- **Uniform channel visibility contract**: every `mvc-delta-v1` channel defines ONE uniform visibility class (all authorized subscribers of a channel are entitled to every record and `:expose t` field published to that channel; private/per-user data MUST use principal-scoped channels such as `user:<uid>`). Deltas NEVER contain non-`:expose` fields, and `actor-id` is `0` when the channel hides actor identity.
- **Additive `!actors` `SyncBroker` (`lib/mvc/sync_broker.aln`)**:
  - Serialized actor managing per-channel `(broker-gen, broker-seq, 256-delta ring, subscribers)`, single-use **`SyncAttachGrant(id, uid, auth-epoch, principal-key, channel, after-gen, after-seq, auth-exp-unix, grant-exp-unix)`** where `principal-key` is cookie `sid` for session auth OR `"jwt:" + jti` for Bearer JWT auth!
  - **Live credential verification & expiry fencing**:
    - `GET /api/v1/sync/stream?grant=...&channel=...` verifies the live request credential (session cookie `sid`/`uid`/`epoch` OR Bearer JWT `uid`/`exp`/`jti`) matches the grant's `(uid, auth-epoch, principal-key)` AND checks `now-unix < auth-exp-unix` before attaching!
    - On every keepalive tick (`15 s`) and before delivering each delta, `SyncBroker` disconnects any subscriber whose `now-unix >= sub.auth-exp-unix` with `event: mvc-revoked-v1`!
  - **Generation-qualified serialized attach & replay (`(after-gen, after-seq)`)**: executed atomically inside `SyncBroker`'s single mailbox turn (zero gap between replay and live subscriber registration):
    - If `after-gen != broker-gen` (e.g., client at `(gen=1, seq=100)` attaching to `(gen=2, seq=3)`): immediately emits `event: mvc-resync-v1` carrying `(broker-gen, broker-seq)` and marks `gap-pending = t` (NEVER treating `seq=100` from an old generation as ahead of `seq=3` in a new generation).
    - If `after-gen == broker-gen`:
      - **Case A (`after-seq == broker-seq`)**: register subscriber (`last-sent-seq = after-seq`, `gap-pending = nil`); deliver future `broker-seq + 1, ...` in order.
      - **Case B (`after-seq > broker-seq`, snapshot raced ahead of lagging broker)**: register subscriber (`last-sent-seq = after-seq`, `gap-pending = nil`); skip catch-up ops `<= after-seq` for this subscriber while delivering `> after-seq` in order (if a watermark jump passes `after-seq + 1`, emit `mvc-resync-v1(broker-gen, broker-seq)` and mark `gap-pending = t`).
      - **Case C (`after-seq < broker-seq` AND ring covers the entire contiguous range `[after-seq + 1 .. broker-seq]`)**: replay exact ring ops `after-seq + 1 .. broker-seq` AND register subscriber (`last-sent-seq = broker-seq`, `gap-pending = nil`) in ONE serialized mailbox step.
      - **Case D (`after-seq < broker-seq` AND ring does NOT cover the entire contiguous range `[after-seq + 1 .. broker-seq]`, exact complement of Case C)**: emit `mvc-resync-v1(broker-gen, broker-seq)` and mark `gap-pending = t` (zero incremental deltas sent until resync).
  - **Generation-first lost-publish recovery (`sync-broker-sweep-watermark(broker, channel, db-gen, db-watermark)`)**: compares `db-gen` FIRST: if `db-gen < broker-gen`, fail closed (no-op + error/log; never roll back `broker-gen`); if `db-gen > broker-gen`, re-anchor `(broker-gen = db-gen, broker-seq = db-watermark)`, clear stale ring, and emit `mvc-resync-v1(db-gen, db-watermark)`; if `db-gen == broker-gen && db-watermark > broker-seq`, clear stale ring (invalidating incomplete replay coverage), re-anchor `broker-seq = db-watermark`, and emit `mvc-resync-v1(db-gen, db-watermark)`. (If a client attaches with `after-gen > broker-gen` against a lagging broker, the broker emits `mvc-resync-v1`, the client's monotonic max rule retains `after-gen`, and retries converge once the sweep advances `broker-gen`.)
  - **Synchronous revocation**: `sync-broker-revoke(broker, uid, min-epoch, principal-key)` fences in-flight attaches and disconnects active subscribers before replying; `GET /api/v1/sync/snapshot` rechecks authorization and revocation **after** waiting for `min_gen`/`min_seq` and **before** returning JSON bytes (matching `app.aln:437-459`).
- **Normative Sync Endpoints & Exact JSON Envelopes**:
  1. `POST /api/v1/sync/grant` (session+CSRF or Bearer JWT): request `{"channel":"...","after_gen":G,"after_seq":N}` -> response `{"grant":"<b64url>","channel":"...","expires_at":T}`.
  2. `GET /api/v1/sync/stream?grant=...&channel=...` (matching live credential required): streams SSE frames using `web.sse` framing (wire field `gen` maps to `SyncDelta.db-gen`, and snapshot/receipt field `db_gen` maps to `SyncCursor.db-gen`):
     - Delta: `event: mvc-delta-v1`, `id: <gen>-<seq>`, `data: {"channel":"...","gen":G,"seq":N,"model":"...","op":"put|delete|set-state","pk":K,"actor":A,"payload":{...}}`
     - Resync: `event: mvc-resync-v1`, `data: {"channel":"...","min_gen":G,"min_seq":N}`
     - Revoked: `event: mvc-revoked-v1`, `data: {"reason":"revoked|expired"}`
     - Keepalive: `: keepalive`
  3. `GET /api/v1/sync/snapshot?channel=...&min_gen=...&min_seq=...`: rechecks auth + `stream-authz` after watermark wait, returns `{"channel":"...","db_gen":G,"snap_seq":N,"schema_ver":1,"records":{...}}` containing ONLY `:expose t` fields for that channel.
  4. `POST /api/v1/sync/mutations` (session+CSRF+Origin or Bearer JWT):
     - Request: `{"idem_key":"^[A-Za-z0-9._-]{8,64}$","model":"...","op":"put|delete|set-state","pk":K,"expected_ver":V,"payload":{...}}`.
     - Server derives `actor-id` from `ctx-user-id`, computes server-side `body-hash = (sha256 canonical-request-tuple)` over `(model, op, pk, expected_ver, canonical-payload-json)`, and executes ALL authorization, idempotency, and mutation checks **atomically inside ONE `MvcRepo` write transaction (`disk-db-exec-txn-checked`)**:
       1. Reload authoritative `AuthUser` (`role`, `epoch`, non-revoked `principal-key`: cookie `sid` or Bearer `"jwt:" + jti`) and target row ownership inside the transaction, and run **`can-mutate?(live-user, model, op, pk, live-row)` FIRST** (blocking concurrent role demotion, revocation, or ownership transfer before BOTH writes AND cached idempotency receipts).
       2. Look up `(actor-id, idem-key)` in the idempotency ledger (`tbl 14`, retained `>= 7 days` by server wall clock):
          - Hit + same `body-hash` -> return cached `200 OK` receipt `{"status":"ok","idem_key":"...","pk":K,"row_ver":V1,"db_gen":G,"seq":N}`.
          - Hit + different `body-hash` -> return `409 Conflict` (`{"error":"idempotency_conflict"}`).
          - Miss -> validate strong params + `Changeset`, check FK/uniqueness/`row-ver == expected_ver` CAS (returning `409` on CAS conflict, `422` on validation error), commit row + ledger entry + watermark `"v1/sync/" + channel`, and return `200 OK` receipt! (Safety beyond the `7-day` ledger retention window rests on mandatory `row-ver` CAS and idempotent authoritative `set-state` ops; never trusting client-asserted timestamps.)

#### B. Authoritative Set-State `SyncDelta` & Wire Validation (`lib/mvc/sync.aln`)

```lisp
;; SYNC-MAX-SEQ = 4503599627370495 (2^52 - 1)
(struct SyncDelta
  (channel str)       ;; ^[a-z0-9:_-]{1,64}$
  (seq i64)           ;; 1 .. SYNC-MAX-SEQ
  (db-gen i64)        ;; 1 .. SYNC-MAX-SEQ
  (model str)         ;; ^[a-z][a-z0-9_-]{0,31}$
  (op sym)            ;; 'put | 'delete | 'set-state  (authoritative, replay-idempotent; NEVER 'toggle)
  (pk i64)            ;; 0 .. SYNC-MAX-SEQ
  (actor-id i64)      ;; 0 .. SYNC-MAX-SEQ
  (payload-json str)) ;; compacted single-line JSON object, <= 65,536 B, depth <= 16, zero raw/escaped NUL
```

- **Strict wire validation (`sync-delta-make`, `sync-parse-sse-frame`)**:
  - Caps total SSE frame at `<= 73,728 B` (72 KiB), runs explicit nesting-depth pre-scan `depth <= 16` BEFORE calling `json/parse-unique`, rejects raw `0x00` AND escaped `\u0000`, compacts JSON to single-line (no unescaped `\r`/`\n`), validates strict non-negative integer grammar (`0..4503599627370495`, no floats/strings), binds SSE `id: <gen>-<seq>` strictly to JSON `gen`/`seq` (mismatch -> `SyncWireInvalid`), and rejects duplicate `event:`/`id:` headers or trailing garbage.
  - Distinct legacy helper `sync-parse-legacy-touch-op` stays strictly separate from `mvc-delta-v1`.

#### C. Three-State Generation-Qualified Client Cursor & Lossless Snapshot-to-Stream Handoff (Planned Lean M8)

```lisp
(data SyncState
  (SyncLive)
  (SyncNeedsResync (target-gen i64) (min-seq i64))
  (SyncRevoked))

(struct SyncCursor
  (channel str)
  (last-seq i64)      ;; 0 .. SYNC-MAX-SEQ
  (db-gen i64)        ;; 0 .. SYNC-MAX-SEQ
  (state SyncState))
```

- **Initial states**:
  - `sync-cursor-unhydrated(channel)` initializes to `(last-seq = 0, db-gen = 0, state = SyncNeedsResync(0, 0))` (must install a snapshot before accepting live deltas).
  - `sync-cursor-init(channel, snap-gen, snap-seq)` initializes from an authenticated snapshot to `(last-seq = snap-seq, db-gen = snap-gen, state = SyncLive)` (requiring `1 <= snap-gen <= SYNC-MAX-SEQ` and `0 <= snap-seq <= SYNC-MAX-SEQ`).
- **Complete transition table (`sync-cursor-advance`)**:
  - `SyncWireKeepalive`: unchanged, `apply = nil`.
  - `SyncWireRevoked`: unconditionally transitions to **`SyncRevoked`** (`apply = nil`).
  - `SyncWireInvalid`:
    - From `SyncLive`: transitions to **`SyncNeedsResync(cur.db-gen, cur.last-seq)`** (NEVER `last-seq + 1` -> idle tail recovers without stalling or overflowing at `SYNC-MAX-SEQ`).
    - From `SyncNeedsResync(tg, ts)` or `SyncRevoked`: state unchanged (`apply = nil`).
  - `SyncWireResync(ch, min-gen, min-seq)` (matching channel):
    - From `SyncRevoked`: stays `SyncRevoked` (`apply = nil`).
    - From `SyncLive`: initializes baseline `(base-gen = cur.db-gen, base-seq = cur.last-seq)` and ALWAYS transitions to **`SyncNeedsResync(req-gen, req-seq)`** where `if min-gen > base-gen -> (min-gen, min-seq); if == -> (base-gen, max(base-seq, min-seq)); if < -> (base-gen, base-seq)` (server resync is ALWAYS honored monotonically!).
    - From `SyncNeedsResync(tg, ts)`: raises `(tg, ts)` monotonically by the exact same lexicographic max rule.
  - `SyncWireDelta(d)` (matching channel):
    - From `SyncRevoked` or `SyncNeedsResync`: ignored (`apply = nil`; note lossless handoff below!).
    - From `SyncLive`:
      - `d.db-gen < cur.db-gen`: enters `SyncNeedsResync(cur.db-gen, cur.last-seq)` (`apply = nil`).
      - `d.db-gen > cur.db-gen`: enters `SyncNeedsResync(d.db-gen, d.seq)` (`apply = nil`).
      - `d.db-gen == cur.db-gen`:
        - `d.seq <= cur.last-seq`: idempotent duplicate drop (`apply = nil`).
        - `cur.last-seq < SYNC-MAX-SEQ && d.seq == cur.last-seq + 1`: advances `last-seq = d.seq`, returns **`apply = t`**.
        - Otherwise: enters `SyncNeedsResync(cur.db-gen, d.seq)` (`apply = nil`).
- **Lossless Snapshot-to-Stream Handoff**:
  - Upon entering `SyncNeedsResync(tg, ts)` (or initial boot), the client **closes any stale stream**, fetches `GET /api/v1/sync/snapshot?channel=...&min_gen=tg&min_seq=ts`, installs `(db_gen, snap_seq, records)` atomically via `sync-cursor-apply-snapshot(cur, channel, db_gen, snap_seq)` (entering `SyncLive`), and **THEN** calls `POST /api/v1/sync/grant` with `(after_gen = db_gen, after_seq = snap_seq)` and opens `GET /api/v1/sync/stream`. Any commits `snap_seq + 1 .. broker_seq` that landed concurrently during snapshot fetch are replayed cleanly from `SyncBroker`'s ring (Case C) with zero lost commits!
- **Two recovery transitions**:
  1. `sync-cursor-apply-snapshot(cur, snap-channel, db-gen, snap-seq)`:
     - Rejects if `cur.state == SyncRevoked`, `snap-channel != cur.channel`, `db-gen < 1`, `db-gen > SYNC-MAX-SEQ`, `snap-seq < 0`, or `snap-seq > SYNC-MAX-SEQ`.
     - Effective target baseline: `(tg, ts) = (match cur.state ((SyncNeedsResync g s) (cons g s)) (_ (cons cur.db-gen cur.last-seq)))`.
     - Computes `req-gen = max(cur.db-gen, tg)` and requires `db-gen >= req-gen`.
     - If `db-gen == req-gen`: requires `snap-seq >= (if (= db-gen cur.db-gen) (max cur.last-seq ts) ts)`.
     - If `db-gen > req-gen`: accepts `snap-seq >= 0`.
     - Atomically **replaces the entire local partition for `cur.channel`** (evicting server-deleted rows) and transitions to `(SyncLive, last-seq = snap-seq, db-gen = db-gen)`.
  2. `sync-cursor-reauthorize(cur, snap-channel, db-gen, snap-seq)`:
     - Valid ONLY from `SyncRevoked` after obtaining fresh auth + fresh snapshot; checks `snap-channel == cur.channel`, `1 <= db-gen <= SYNC-MAX-SEQ`, `0 <= snap-seq <= SYNC-MAX-SEQ`, `db-gen >= cur.db-gen`, and when `db-gen == cur.db-gen` enforces `snap-seq >= cur.last-seq`; atomically **replaces the channel partition** and transitions to `SyncLive`.
- **Principal-Bound Outbox, Monotonic `client-session-gen` Fencing & Target Budgets (`SyncOutbox`)**:
  - `PendingMutation(principal-id i64, client-session-gen i64, idem-key str, body-hash str, model str, op sym, pk i64, expected-ver i64, payload-json str, created-at i64)` persists **`expected-ver`** at enqueue time so retries send the exact original CAS precondition matching `body-hash`!
  - **Target-specific budgets**:
    - Desktop / Mobile: `SYNC-OUTBOX-MAX-COUNT = 256`, `SYNC-OUTBOX-MAX-BYTES = 262,144` (256 KiB).
    - AlienOS (sharing one `65,536 B` `FileCap` snapshot with catalog + cursor + bindings): `OS-OUTBOX-MAX-COUNT = 16`, `OS-OUTBOX-MAX-BYTES = 8,192` (8 KiB), PLUS hard whole-snapshot admission check `encoded_snapshot_bytes <= 65,536` BEFORE committing state.
  - **Shared-device revocation, reconnect auth failure & universal `client-session-gen` callback fencing**: the client maintains a strictly monotonic local `client-session-gen` (`i64`). **EVERY** sync callback (snapshot completions, mutation completions, grant completions, stream-open completions, AND queued SSE frames) captures `client-session-gen` at issue/open time and MUST check `captured-gen == live-client-session-gen` BEFORE applying data OR acting on a revocation or `401`/`403` error (so stale queued frames from a closed stream cannot corrupt or revoke a newer session!). On a current-generation `SyncRevoked` SSE event, explicit logout, principal switch, OR authoritative session/token expiry or revocation error (`401`, or `403` with `{"error":"revoked"}` / `{"error":"expired"}` on grant/stream/snapshot/mutation reconnect), the client performs ONE atomic local transition: (1) increments `client-session-gen`, (2) purges `SyncOutbox`, (3) **clears/locks all cached local rows for principal-scoped channels**, and (4) transitions `SyncCursor` to **`SyncRevoked`** (requiring fresh authorization + fresh snapshot via `sync-cursor-reauthorize` before resuming).
  - **Permanent 4xx quarantine**: a current-generation per-mutation `400`/`409`/`410`/`422` or resource-level `403` (`{"error":"forbidden"}`, distinct from session-wide `revoked`/`expired`) removes ONLY that entry from `pending` into a bounded `rejected` list (`<= 32` entries) surfaced to the app UI (preventing head-of-line blocking without wiping unrelated pending mutations).

---

### 2.3 Universal `DisplayList` Presenter (`lib/mvc/display.aln`)

Bridges `touch.ui/VNode` onto **unmodified `lib/browser/paint.aln`** using exact frozen `touch.proto_ids` constants:

1. **Admission, Layout & Scroll Coordinates**:
   - Wraps root `VNode` into `ui/make-view-tree(root, nil)`, runs `touch.layout/view-admit-err(p/AM-PROFILE-UI-V1, vt)`, enforces tree depth `<= 126` (so root clip depth `1` + nested `DPushClip` NEVER exceeds `paint.aln`'s `128` clip cap), and runs `touch.layout/layout-admitted-tree(root, w-q4, h-q4, ui-ctx)` with `layoutctx-profile = AM-PROFILE-UI-V1`.
   - Computes child viewport offsets accurately from `ScrollViewState.effective-scroll-y-q4` (or `ScrollViewInfo.restore-scroll-y-q4` on reset) and `ListWindowInfo.window-origin-y-q4` minus `ListScrollState.effective-scroll-y-q4` for `LazyList` rows.
2. **Exact `proto_ids.aln` Property & `HIT-ACTION` Mapping**:
   - `AM-PROP-BG-RGBA` (1) -> `DFillRoundedRect` (when `AM-PROP-RADIUS-Q4` (5) `> 0`) else `DFillRect`, masked `(fxand c 4294967295)`.
   - `AM-PROP-FG-RGBA` (2), `AM-PROP-FONT-SIZE-Q4` (3), `AM-PROP-TEXT` (100) / `AM-PROP-PLACEHOLDER` (101) -> `DDrawText`.
   - `AM-PROP-BORDER-W-Q4` (6) & `AM-PROP-BORDER-RGBA` (7) -> `DStrokeRect`.
   - `AM-PROP-CLIP` (12) != 0 or `AM-VIEW-SCROLL-VIEW` / `AM-VIEW-LAZY-LIST` -> balanced `DPushClip(rect)` ... `DPopClip`.
   - **Honest v1 Image & Font Behavior (Unmodified `paint.aln`)**: Unmodified `paint/compositor-paint-rgba` passes an empty bitmap map `(map)` and draws a styled rect for `DDrawText` when `font == nil`. `mvc.display` v1 therefore renders `AM-VIEW-IMAGE` and `AM-VIEW-NATIVE` as deterministic styled placeholder cards (`DFillRoundedRect` + `DStrokeRect` + `DDrawText` asset label) and takes an explicit `(? ttf/TtfFont)` for TrueType glyph rendering (with placeholder-rect fallback when `font == nil`).
   - **`HIT-ACTION` Everywhere & Frame-Scoped Hit Bindings**: `mvc.display` emits **`HIT-ACTION` (`0`) for EVERY `DHitRegion`**, assigning each interactive node a unique monotonic `frame-node-id` (`1..N`) and index `hit-idx` (`0..K-1`) into `DisplayFrame.hit-bindings = [(frame-node-id, vnode-key, ev-kind, handler-id)]`. `compositor-validate-display-list` validates `0 <= hit-idx <= K - 1` for EVERY hit region.
   - **Checked Pixel-to-Q4 Hit-Testing**: `mvc-display-hit-test(dframe, x-px, y-px)` checks `0 <= x-px < w-px && 0 <= y-px < h-px`, converts via checked `x-q4 = x-px * 16`, `y-q4 = y-px * 16`, calls `paint/compositor-hit-test(validated-frame, x-q4, y-q4)`, bounds-checks `0 <= hit-idx < len(hit-bindings)`, and returns `(? DisplayHitBinding)` tagged with `dframe.frame-seq`.
   - **Supported Visual Subset Disclosure**: Q4 Flexbox, ScrollView, LazyList, backgrounds, rounded borders, clips, text, toggles, styled image/native placeholders, and hit regions. Affine transforms (`SCALE`/`ROTATE`/`TRANSLATE`), sibling `z-index` reordering, and spring animations remain native to iOS/Android/Web `AMBP v1` hosts.
3. **Content-Sensitive SHA-256 Frame Fingerprint (`mvc-display-frame-fingerprint`)**:
   - Uses Alien built-in `sha256` over canonical serialized commands (including full `DDrawText` strings, rects, colors, viewport, and font digest). `compositor-tile-hashes` is exposed strictly as an advisory tile diagnostic.
   - **Hit-binding freshness rule**: even when `mvc-display-frame-fingerprint` matches (skipping full-frame pixel rasterization), the host MUST unconditionally swap in the new `(frame-seq, hit-bindings)` so handler-only changes take effect immediately!
4. **Compact Renderable `CompactDisplayFrame` Wire Codec & Untrusted Compositor Admission (`<= 3,900 B`)**:
   - Wire fields: `(ver=1, frame-seq, w-px, h-px, bg-rgba, max-hit-idx, cmds)` capped at `<= 48` commands and `<= 3,900 B` (oversize fails closed with `Err("ERR_FRAME_TOO_LARGE")`). Note that `CompactDisplayFrame` carries `max-hit-idx` (`0..47`) and `DHitRegion(..., HIT-ACTION, hit-idx)`, NEVER internal app `hit-bindings`.
   - **Untrusted IPC Admission Gate (`mvc-display-decode-frame(bytes, trusted-limits, trusted-max-w, trusted-max-h)`)**:
     1. Rejects payload `> 3,900 B`, wrong `ver`, or `len(cmds) > 48`.
     2. Enforces compositor-configured trusted viewport bounds (`1 <= w-px <= trusted-max-w`, `1 <= h-px <= trusted-max-h`, `w-px * h-px <= max_viewport_pixels`), NEVER letting untrusted bytes request an unbounded canvas!
     3. Rejects invalid/negative geometry (`w < 0`, `h < 0`, `rad < 0`, `bw < 0`, coords outside `[-2^29, 2^29 - 1]`), caps per-`DDrawText` string `<= 128 B` and cumulative text bytes `<= 1,024 B`, and rejects `DDrawBitmap` (placeholder-only in v1).
     4. Rejects ANY `DHitRegion` whose `hit-kind != HIT-ACTION (0)` AND enforces `0 <= max-hit-idx <= 47` and `0 <= tid <= max-hit-idx` BEFORE passing `max-action-id = max-hit-idx` into `compositor-validate-display-list`!
   - **Viewport windowing for AlienPic**: on AlienOS (e.g., 360x640), AlienPic renders a viewport-windowed slice (header + 3 visible photo cards = ~28-36 commands, ~1.8-2.6 KiB, comfortably inside `<= 48` cmds and `<= 3,900 B`), with page/scroll controls covering all 24 seeded photos.

---

### 2.4 AlienOS Capability-Isolated MVC Adapter (`lib/mvc/os.aln`)

Enforces genuine SDK capability isolation over unmodified `os` + `os_ref` + `os_ref_life`:

1. **Disjoint `os-run` Execution & Honest Isolation Boundary**:
   - `app` and `compositor` NEVER share an `os-run` launch map!
   - `os-mvc-run-app`: launches `os-run` with ONLY role `"app"` (`/app` `DirCap` with `rights = 3`, send-only `o2` `TxCap` with `dst = "compositor"`, `ClockCap`, `ConsoleCap`). Calling `(os-switch-role "compositor")` fails deterministically with `ERR_ARG: unknown role` (`lib/os.aln:496`). Returns `RunOut` (`runout-kst` carries `kst1`).
   - `os-mvc-run-compositor`: launches a **separate `os-run`** on `kst1` with ONLY role `"compositor"` (`o2` recv-only `RxCap`, `ConsoleCap`, ZERO VFS caps). `compositor` calls `os-recv` -> `os-read-frame` -> `os-release-frame` -> returns the raw payload via `RunOut`; the trusted compositor host step runs `mvc-display-decode-frame` (untrusted admission!) -> `compositor-validate-display-list` -> `compositor-paint-rgba`, yielding `(ValidatedFrame, Canvas, RunOut)`.
   - **Honest security & resource disclosures**:
     - `os-recv` returns only `FrameCap` (no kernel sender metadata); `(owner-dom = "app", owner-gen)` passed to `compositor-validate-display-list` (with `frame-seq` as `nav-token`) is established by **manifest channel exclusivity** (ONLY `app` holds `S` on `o2`), NOT kernel per-message sender attestation.
     - `os-run` fuel counts Tier-1 requests (not native CPU inside a continuation), so single-process `os_ref` enforces **authority, capability attenuation, VFS confinement, and linear IPC ownership**; availability / infinite-loop preemption requires Layer-1 hardware MMU domains or Wasm Web Workers (`docs/designs/web/alien-browser-design.md` §1.2).
     - Between turns, `os-mvc-step` calls `os_ref_life/ref-drain` (`lib/os_ref_life.aln:167-168`) to clear the kernel's 64-entry `effects` queue; each disjoint `os-run` invocation starts with its own fresh 1,024-entry SDK run log.
2. **Two-Phase Interactive Turn & Clean Click Handoff (`os-mvc-step`)**:
   - **No missing bindings**: `compositor` holds ONLY the committed `(committed-frame-seq, ValidatedFrame)` (never app internals!).
   - On pointer click `(x-px, y-px)`, the host calls `paint/compositor-hit-test(committed-frame, x-px * 16, y-px * 16)` -> extracts **`(committed-frame-seq, hit-idx)`** (`hitentry-target-idx`) -> passes `(committed-frame-seq, hit-idx)` as launch args to the next `os-mvc-run-app` turn!
   - Inside `app`, `app` loads its persisted `(last-frame-seq, hit-bindings)` from its `/app/` `FileCap` state, verifies **`click-frame-seq == last-frame-seq` AND `0 <= hit-idx < len(hit-bindings)`** against its OWN persisted list (never trusting `max-hit-idx` or stale frames!), resolves `(vnode-key, ev-kind, handler-id)`, mutates state + saves via `FileCap` CAS (persisting the new `(frame-seq', hit-bindings')` atomically in the same `/app/` state file!), and sends the new `CompactDisplayFrame` via `os-send-move`.
   - **State-vs-Frame failure rule**: if `app`'s `FileCap` CAS write succeeds but `os-send-move` or `compositor` decode/validate/paint fails, the host retains the previous committed `(committed-frame-seq, ValidatedFrame)` on screen and marks `needs-repaint = t` so the next turn re-renders from persisted `/app/` state without data loss!
3. **Exact Manifest & Rights (`os-mvc-manifest`, Verified Against `lib/os_sys.aln:30-45`)**:
   - Exact rights bits (`lib/os_sys.aln`): `R=1`, `W=2`, `X=4`, `S=8`, `V=16`, `G=32`, `K=64` (Revoke!), `I=128`. (No `C` bit exists; `create-at` requires `W`!)
   - **4 domains (`<= 64`)**: `kernel` (`microkernel`), `init` (`supervisor`, sup=`kernel`), `app` (`untrusted`, sup=`init`), `compositor` (`service`, sup=`init`).
   - **4 objects (`<= 64`)**: `o1` (`vfs`), `o2` (`ipc-chan`, `allowed_dst = ["compositor"]`), `o3` (`clock`), `o4` (`sysinfo`).
   - **Top-level fields**: `immutable_prefixes = ["/etc"]`, `quota_file = 65536`, `quota_total = 4194304`, `max_files = 256`.
   - **Default caps**:
     - `app` on `o1`: `prefix = "/app"`, **`rights = 3` (`R|W`, ZERO `G` grant and ZERO `K` revoke right)**. (The separate isolation-proof fixture grants `rights = 35` `R|W|G` ONLY to test `os-attenuate-ro`.)
     - `app` on `o2`: `rights = 8` (`S` send-only); launch grant specifies `dst = "compositor"`.
     - `compositor` on `o2`: `rights = 16` (`V` recv-only); ZERO `o1` VFS grant.
4. **CAS `FileCap` Persistence & Error Handling**:
   - `os-mvc-save-state` validates relative filename `[a-z0-9._-]{1,48}` and **whole-snapshot encoded size `<= 65,536 B`**, opens/creates `FileCap` via `DirCap`, calls `os-write(file-cap, bytes)` which returns the CAS-updated `FileCap` (`lib/os.aln:320`), and surfaces exact registry codes (`ERR_CAS`, `ERR_QUOTA`, `ERR_RIGHTS`, `ERR_PATH`, `ERR_RO`).
   - `os-mvc-submit-frame` handles `ERR_SIZE`, `ERR_DST`, and `ERR_LIMIT` by calling `os-release-frame` on send failure so frames never leak.
   - Reference `os_vfs` lives in kernel state (capability-confined sandbox persistence; host disk persistence uses `os_host/os-host-run` or `mvc.desktop`).

---

### 2.5 Native Desktop Adapter (`lib/mvc/desktop.aln` & `lib/touch/desktop_host.aln`)

1. **Single Authoritative `DiskDb` Desktop Host (`lib/mvc/desktop.aln`)**:
   - Holds **ONE authoritative `stg/DiskDb` root** (never a separate unsynced `DbEngine`).
   - **Exact open / first-run creation contract (`lib/db/storage.aln:482`, `!fs !fs-ro !try`)**:
     - Default constants: `DESKTOP-DB-MAX-ROWS = 1000000`, `DESKTOP-DB-CKPT-THRESH = 4194304` (4 MiB).
     - `desktop-open-or-create(dir, mode, db-uuid)`:
       1. Inspects `dir` via a checked directory listing (`sys-readdir`, failing closed on any inspection error): if a manifest file exists, calls **`(stg/disk-db-open-mode dir max-rows ckpt-thresh mode)`** with the explicit `DurabilityMode` (`DurableTier2Sync`, `DurableWalBuffered`, or test-only `DurableMemory`), failing closed on ANY corruption/lock/IO error.
       2. ONLY if the checked directory listing succeeds AND proves **zero non-dot entries** (excluding `.` and `..`, i.e., a genuinely empty directory), calls **`(stg/disk-db-create dir db-uuid mode max-rows ckpt-thresh)`** with the exact same explicit `mode` (`db-uuid` from CSPRNG `sys-random-bytes` in production or an explicit test UUID in deterministic tests); if a concurrent creator races directory initialization (`disk-db-create` fails because a manifest now exists), retries `disk-db-open-mode` once.
       3. Any non-empty directory lacking a manifest (or any inspection error) fails closed unconditionally rather than re-initializing.
   - **Atomic multi-table commits (`disk-db-exec-txn-checked`)**:
     - Executes app writes (e.g. tables `10..14`) AND local desktop sync metadata (`cursor`, `outbox` in reserved table ID **`65500`**, disjoint from user tables `10..65499`) inside **one `stg/disk-db-exec-txn-checked` transaction**.
     - **ALWAYS adopts the returned replacement `DiskDb` handle on BOTH `DiskTxnOk(ddb1, val)` AND `DiskTxnErr(ddb1, err)`** (`lib/db/storage.aln:45-48, 662-667`), checks `(stg/diskdb-fenced-p ddb1)`, and distinguishes an uncertain fenced write (`RepoErrFenced`, MUST NOT blind-retry!) from an ordinary domain rejection!
   - **Safe shutdown (`desktop-close`)**:
     - Calls `(stg/disk-db-checkpoint ddb)`:
       - On `Ok(ddb1)`: records `fenced = (stg/diskdb-fenced-p ddb1)`, calls `closed = (stg/disk-db-close ddb1)` unconditionally, and fails closed if `fenced` OR `(not closed)` (surfacing close failures cleanly!).
       - On `Err(e)`: calls `closed = (stg/disk-db-close ddb)` unconditionally to avoid leaking `lock-fd`/`wal-fd`, and returns `Err(e)` (annotating close failure if `not closed`).
   - **Render & Hit-Test**: `desktop-render` lays out `VNode` via `mvc.display`, checks `mvc-display-frame-fingerprint` to skip pixel rasterization when pixels are unchanged, AND **unconditionally swaps in the new `(frame-seq, hit-bindings)`** so handler-only updates take effect immediately.
2. **Standalone Pure-Alien `AMBP v1` Desktop Host (`lib/touch/desktop_host.aln`, `touch.desktop_host`)**:
   - Independent pure-Alien desktop host for `touch.app` and `touch.codec` (`AM_PROFILE_UI_V1 = 2`, distinct from the `mvc.display` presenter), implementing the complete 4-phase transaction protocol aligned with `docs/designs/touch/alien-ui-design.md` §4.2:
     - **Init**: `am_app_init_with_config_profile(AM_PROFILE_UI_V1, host_policy_mask, slab, slab_bytes, &cfg)` (`am_runtime.h`), pre-reserving the host's `AMEF` staging buffer (`AM_AMEF_MAX` capacity) at init so post-commit effect staging cannot OOM!
     - **Turn & Measure**: encode `AMEV` bound to `am_app_committed_view_epoch` and committed node IDs -> `am_app_step` -> on `AM_STATUS_MEASURE_PENDING`, decode `AMMQ` -> invoke `measure_text` callback -> encode `AMMR` -> call `am_app_provide_measures` (`am_aot_rt.h`).
     - **Phase 1 (Decode & Shadow-Validate BEFORE Commit)**: verify `AMBP` header/profile, check `am_profile_prop_i32_admitted(AM_PROFILE_UI_V1, ...)` / `am_profile_prop_str_admitted(AM_PROFILE_UI_V1, ...)` (`am_protocol.h`), simulate every op against a private shadow node table checking `AM_VIEW_NATIVE` leafness, tree acyclicity, valid parent/child IDs, and bounds; on failure call `am_app_abort(app, token, AM_ABORT_VALIDATION)` and enter bounded recovery (`am_app_emit_recovery_reset`, max 2 attempts -> `FAULTED`).
     - **Phase 2 (Commit + Pre-Reserved Effect Intake)**: call `rc = am_app_commit(app, token)`:
       - On `rc < 0`: if `am_app_guard_turn` / host turn state confirms the turn is still uncommitted (`PATCH`), call `am_app_abort(app, token, AM_ABORT_HOST_RESET)` and trigger bounded `am_app_emit_recovery_reset` (max 2 attempts -> `FAULTED`); otherwise transition immediately to terminal `FAULTED`.
       - On `rc == AM_OK`: call `am_app_read_effects`, copy into the pre-reserved FIFO, and call `am_app_ack_effects` (retrying + probing via `am_app_read_effects` on non-OK; unproven intake discards staged FIFO without dispatch and enters terminal `FAULTED`, NEVER calling `am_app_abort` post-commit).
     - **Phase 3 (Publish)**: hold the input quarantine gate **BEFORE** swapping the shadow tree into the committed tree and throughout `present_frame` (blocking any reentrant input callbacks against an unpublished frame); release the input gate ONLY after `present_frame` returns cleanly. On unexpected host presentation failure, keep input quarantined, do NOT call `am_app_abort` (token consumed), preserve the already-ACKed Phase 2 staged FIFO without re-running `update`, and trigger `am_app_emit_recovery_reset` (max 2 attempts -> `FAULTED`, discarding staged FIFO on terminal `FAULTED`). During recovery turns, Phase 2 emits zero new effects and MUST NOT overwrite the preserved staged FIFO.
     - **Phase 4 (Effects)**: ONLY after the **first** successful Phase 3 (or recovery Phase 3) publication, drain and dispatch the staged FIFO effects **at most once** in strict FIFO order to `handle_effect` callback (logging/surfacing callback errors without corrupting committed core state; matching `docs/designs/touch/alien-ui-design.md` §4.2).
     - Enforces single-turn reentrancy quarantine and ships a deterministic headless RGBA/PPM software fixture (`tests/touch/test_desktop_host.aln`, compiled and verified under `--strict-types` at both `-O1` and `-O2`; explicitly distinguished from a future windowed Cocoa/Wayland/Win32 backend).

---

## 3. Planned Multi-Platform Flagship Sample: Universal AlienPic (`examples/alienpic/mvc/`)

Planned deliverable turning AlienPic into a runnable multi-platform reference app sharing **one pure schema (`schema.aln`)** and **one checked AlienDB store (`store.aln`)** across all four targets (leaving `examples/alienpic/alienpic.aln`, `examples/alienpic/assets/*`, and `examples/alienpic/playground/*` 100% untouched):

- **`examples/alienpic/mvc/schema.aln`:**
  - **Target / Purity:** `--caps none` (Native, Web, AOT AlienTouch, Wasm32, Desktop, AlienOS)
  - **Role:** Shared `defschema` (`Photo` tbl `10`, `Comment` tbl `11`, `LikeRecord` tbl `12`, `FollowRecord` tbl `13`, plus app idempotency ledger `IdemEntry` tbl `14`, disjoint from Desktop's reserved sync table `65500`), `Changeset` validators, strong params, `:expose` JSON codecs, shared canonical `UniversalRoute` table, authoritative set-state `SyncDelta` codecs, and shared `defui-view` screens (Feed, Photo Detail + Comments, Creator Profile) over the 6 Alien Worlds & 12 Creators
- **`examples/alienpic/mvc/store.aln`:**
  - **Target / Purity:** `--caps none` (Shared AlienDB core)
  - **Role:** Single checked mutation & query layer over `db.store`: schema migration (`tbl 10..14`, startup check confirming zero table-ID collisions), seeded 24-photo working catalog (referencing `examples/alienpic/assets/photos/photo_0..23.jpg` & `examples/alienpic/assets/avatars/avatar_0..11.jpg` read-only so AlienOS `65,536 B` VFS snapshots fit easily), single checked write path enforcing model/row auth + `Changeset` + FK + unique `(photo-id, user-id)` / `(creator-id, follower-id)` + `row-ver` CAS + atomic `(actor-id, idem-key, body-hash)` dedup, idempotent `ap-apply-sync-delta!` (`'put | 'delete | 'set-state`), and versioned JSON snapshot/hydrate (`schema_ver = 1`, replacing full channel partition on install)
- **`examples/alienpic/mvc/web_app.aln`:**
  - **Target / Purity:** `--acr` (Web SSR + REST + `SyncBroker` `mvc-delta-v1`)
  - **Role:** Full AlienMVC web server (`mvc.app` + `DiskDb` `MvcRepo` + `SyncBroker`) with `defview` `SafeHtmlBuilder` SSR + CSRF-bound forms + authenticated `POST /api/v1/sync/mutations`, `POST /api/v1/sync/grant`, `GET /api/v1/sync/snapshot`, `GET /api/v1/sync/stream` (`mvc-delta-v1`), and `--self-test`
- **`examples/alienpic/mvc/touch_app.aln`:**
  - **Target / Purity:** `--caps none` (AOT/Wasm Mobile client + `.ambc` generator alignment)
  - **Role:** Imports `schema.aln` + `store.aln`, renders `defui-view` -> `AM_PROFILE_UI_V1` `VNode`/`LayoutNode`, syncs via `SyncCursor` (`mvc-delta-v1`), and verifies `alien-mvc gen touch-schema` `.ambc` projection compatibility
- **`examples/alienpic/mvc/desktop_app.aln`:**
  - **Target / Purity:** `!fs !fs-ro !io !try` (Native Desktop)
  - **Role:** Single authoritative `DiskDb` (`store.aln` tbl `10..14` + Desktop sync tbl `65500` via 4-arg `disk-db-open-mode` / `disk-db-create` + `disk-db-exec-txn-checked`) + `mvc.desktop` (`mvc.display` RGBA/PNG rendering + click hit-testing + checkpoint/close/reopen + `SyncDelta` sync)
- **`examples/alienpic/mvc/alienos_app.aln`:**
  - **Target / Purity:** `--caps none` (AlienOS 2-domain app)
  - **Role:** Runs via `mvc.os` in two disjoint `os-run` domains (`app` with `rights = 3` R|W + `compositor` with `V` only): persists active 24-photo `store.aln` catalog + `(last-frame-seq, hit-bindings)` + `<= 8 KiB` outbox (`<= 65,536 B` total) via `FileCap` CAS under `/app/alienpic.json`, submits viewport-windowed renderable `CompactDisplayFrame` (`<= 48` cmds, `<= 3,900 B`) via `os-send-move`, paints real RGBA canvas in `compositor`, drives `(frame-seq, hit-idx)` click round-trip, and proves `ERR_ARG` / `ERR_PATH` / `ERR_RIGHTS` / `ERR_MOVED` isolation

---

## 4. Security Architecture, Threat Model, and Acceptance Gates

- **AlienOS role/capability escalation & malicious frames:** Untrusted `app` and `compositor` run in **disjoint `os-run` invocations** (blocking `os-switch-role`); `app` gets `rights = 3` (`R|W`, zero `K` revoke, zero `G` grant) on `/app` + send-only `TxCap(dst="compositor")`; `compositor` gets zero VFS caps; `mvc-display-decode-frame` enforces trusted viewport/geometry/text/command/`HIT-ACTION` bounds BEFORE `compositor-validate-display-list`; click handoff passes only `(frame-seq, hit-idx)` verified against `app`'s persisted bindings; SDK authority boundary explicitly distinguished from hardware preemption
- **Forged / replayed / cross-user / expired / post-revocation sync:** Uniform channel visibility; upstream `POST /api/v1/sync/mutations` enforces live `can-mutate?` authorization **atomically inside the write transaction** BEFORE both writes AND cached receipts, server-derived `actor-id`, and atomic `(actor-id, idem-key, body-hash)` dedup; downstream `SyncBroker` enforces generation-qualified `SyncAttachGrant` (`after-gen`, `after-seq`, `auth-exp-unix`, live credential match on attach, cookie `sid` or `"jwt:" + jti`), serialized Cases A-D replay+register, periodic expiry disconnect, generation-first watermark sweep, and sync revocation; `SyncWireRevoked` and reconnect `401` / `403` (`revoked`/`expired`) bump monotonic `client-session-gen`, purging outbox + principal-scoped cached rows + in-flight callbacks; lossless snapshot-then-grant handoff prevents concurrent-delta loss
- **Mobile capability bit confusion:** Explicit `mvc-caps->touch-mask` mapping (`CAP-DB-WRITE` ONLY -> `AM-CAP-STORAGE`), trusted `host_policy_mask` intersection, per-service native allowlist, strict `https://` LDH-host URL grammar, payload caps, and `activationSensitive` check
- **Path traversal / double-decode / bearer bypass:** Single-decode Web boundary (`universal-web-preflight-path` rejects `%` in literal prefixes and `%2f`/`%5c`/`%00` before BOTH `BearerScopeTable` and `mvc-route-match`); `universal-routes->bearer-scopes` rejects session/bearer overlap; Mobile/Desktop/AlienOS reject raw `%`; AlienOS enforces `app://<expected-app>`; unified `[0, 2^52 - 1]` integer bounds everywhere
- **Cross-platform write invariant drift & XSS:** Single checked mutation path enforcing auth, `Changeset`, uniqueness, FK checks, `row-ver` CAS, and authoritative set-state deltas; Web SSR escapes via `SafeHtmlBuilder`, while Mobile/Desktop/AlienOS render text literally without HTML parsing
- **Compositor clip escape / stale hit or redraw:** `mvc.display` caps depth `<= 126`, emits `HIT-ACTION` for all hits, validates via `compositor-validate-display-list`, uses SHA-256 content-sensitive `mvc-display-frame-fingerprint` for pixel caching, and unconditionally refreshes `(frame-seq, hit-bindings)`
- **Crypto boundary:** Zero hand-rolled crypto; built-in `sha256` for non-secret fingerprints/body-hashes; all auth/TLS/AEAD/CSRF stays in `crypto`, `web.{mw,auth}`, `webauth`, and `acr_tls*`

### Acceptance Gates (All Required Before Merging Implementation)

1. **Universal MVC & 4-Platform AlienPic Test Suite (`tests/mvc/mvc_universal_alienpic_test.aln`, wired into `make test-mvc`)**:
   - Unit + adversarial tests for `universal.aln` (capability monotonicity, `mvc-caps->touch-mask` read-only separation, single-decode `%252e%252e` & `/%61pi` prefix rejection, `expected-app` authority mismatch, acceptance at `2^52 - 1` and rejection at `2^52` including Web handler `universal-parse-id` check, `BearerScopeTable` overlap rejection, `defui-view` `:field-id` / false-`:when` zero-gap layout / unknown-attr & duplicate-attr rejection), `sync.aln` + `sync_broker.aln` (`mvc-delta-v1` SSE round-trip, generation-qualified attach `(gen=1,seq=100)` vs `(gen=2,seq=3)`, serialized Cases A-D attach replay, Bearer `"jwt:" + jti` grant, credential-expiry disconnect, generation-first lost-publish sweep + `db-gen < broker-gen` fail-closed, in-transaction `can-mutate?` authorization before cached receipt, `id`/`seq`/`gen` mismatch, duplicate JSON keys, depth `> 16`, `\u0000` rejection, gap/gen-change/corrupt-tail/revoked terminal state, stale same-gen & new-gen snapshot rejection, `expected_ver` persistence in `PendingMutation`, 256 KiB Desktop vs 8 KiB AlienOS outbox caps, `client-session-gen` callback fencing + `401`/`403` (`revoked`/`expired`) reconnect purge vs `403` (`forbidden`) per-entry quarantine + partition lock), `display.aln` (exact `proto_ids` mapping, scroll-offset hit-testing, `HIT-ACTION` bounds check, untrusted viewport/geometry/non-`HIT-ACTION` decoder refusal, depth `> 126` refusal, SHA-256 fingerprint pixel-change test on same-length text edit, handler-only hit refresh on fingerprint hit, valid PNG output, `CompactDisplayFrame` encode/decode/oversize refusal), `os.aln` (disjoint `os-run` `ERR_ARG` switch-role denial, `ERR_PATH`, `ERR_RIGHTS`, `ERR_MOVED`, `ERR_CAS`, `ref-drain`, real `compositor` decode+validate+paint+release, `(frame-seq, hit-idx)` 2-phase click round-trip + state-committed/frame-failed repaint recovery), and `desktop.aln` (4-arg `disk-db-open-mode` + empty-dir-only `disk-db-create` + partial-dir fail-closed + `disk-db-exec-txn-checked` both-branch handle adoption + table `65500` atomic commit + fenced-handle/close-failure test).
   - **4-Platform AlienPic Parity & Sync E2E**: authenticated comment + like committed on Web SSR AlienDB (`web_app.aln`) emits `mvc-delta-v1` SSE via `SyncBroker` -> applied via `SyncCursor` into Mobile (`touch_app.aln`), Native Desktop (`desktop_app.aln`), and AlienOS (`alienos_app.aln`) -> verifies identical AlienDB rows, idempotent crash-replay of `set-state` deltas, rejected XSS/invalid/unauthorized/duplicate-key/idempotency-conflict writes, and verified Web HTML, Mobile `LayoutNode`, Desktop RGBA/PNG pixels (pixel diff verified when like count changes), and AlienOS compositor-painted RGBA canvas.
2. **Pure-Alien Desktop Host Gate**:
   - `--strict-types` `-O1`/`-O2` parity and `alien-run` verification on `tests/touch/test_desktop_host.aln` over `lib/touch/desktop_host.aln`, driving real `AM_PROFILE_UI_V1` 4-phase loops (`app-step` -> live `cb.measure-text` / canonical `AMMQ`/`AMMR` -> shadow validate/`app-abort`/`app-emit-recovery-reset` -> capability gating + `app-commit`/`app-read-effects`/`app-ack-effects` + Phase-2 commit-error fault injection for BOTH provably uncommitted `PATCH_PENDING` and uncertain commit states + Phase-3 presentation-failure recovery verifying pre-swap input gating, preserved FIFO non-overwrite, single effect dispatch, and zero input against unpublished frames -> RGBA/PPM pixel goldens).
3. **Wasm32 & AlienTouch Pure Profile Gates**:
   - Pure `lib/mvc/{universal,sync}.aln` and `examples/alienpic/mvc/schema.aln` compile cleanly under `--target wasm32-web --strict-types`; `alien-mvc gen touch-schema` output compiles cleanly through `lib/touch/fe.aln`.
4. **Planned Formal Proof Extension (`bench/verify/mvc/AlienMvcSafety.lean`)**:
   - Additive Lean 4.36.0 (`0 sorry`, `0 admit`, Init-only) abstract model theorems: **M7 `UniversalCapRouteSafety`** (attenuation monotonicity, mobile read-only mask separation, path hygiene) and **M8 `UniversalSyncCursorSafety`** (contiguous monotonicity, duplicate idempotency, terminal `SyncRevoked` preservation under `apply-snapshot`, generation-qualified non-rollback snapshot floor, corrupt-tail liveness, `SyncLive` resync honoring), verified with `make verify-mvc` (explicitly labeled as abstract kernel/cursor model proofs, not full runtime certification).
5. **Repo Hygiene Gates**:
   - `./build/alien-test --only 0` (Phase 0 Wave R0 size caps, 0 waivers), `alien-fmt --check`, `tools/scripts/sync-doc-links.aln --check` (0 orphan docs, 0 prose em dashes, 0 OSS IP hits), and cross-model adversarial code review (`Opus <-> Neon`).

---

## 5. Planned Documentation, App Builder Guide, and Cross-Linking

All planned documentation deliverables (indexed in `docs/README.md` in the same commits they land):

1. **`docs/app-builder.md` (Planned Top-Level App Builder Guide)**: practical starting point for building applications in Alien across Web, Mobile (iOS/Android), Web PWA, Native Desktop, and AlienOS, featuring a target-selection matrix, Universal AlienMVC (`docs/mvc.md`) + AlienDB (`docs/db.md`) architecture walkthrough, `alien-mvc` scaffolding, the 4-platform AlienPic reference (`examples/alienpic/mvc/`), and links to every engine guide (`ALIEN-WEB-GUIDE.md`, `TOUCH.md`, `ALIEN-UI-DESIGN.md`, `ALIEN-OS-API.md`, `ALIEN-DW-GUIDE.md`, `ML-GUIDE.md`).
2. **`docs/mvc.md` (Planned Comprehensive MVC Guide)**: extends the Web MVC guide and M1-M4 benchmarks with full chapters on Universal Core (`defschema`, `Changeset`, canonical routes, authenticated `mvc-delta-v1` sync + `SyncBroker`), AlienTouch/PWA (`defui-view`, AOT vs `.ambc` projection), Native Desktop (`DiskDb` + `DisplayList` + C11 host), AlienOS (2-domain `os` runner), the 4-platform AlienPic walkthrough, CLI, testing, and Lean 4 formal models.
3. **Cross-Doc Explanations and Links** ("Using AlienMVC with ..."):
   - `README.md` and `docs/README.md` (linking `ALIEN-APP-BUILDER-GUIDE.md`, `ALIEN-MVC-GUIDE.md`, and `ALIEN-MVC-UNIVERSAL-DESIGN.md`)
   - `docs/web.md` and `docs/designs/web/alien-web-design.md`
   - `docs/touch.md` and `docs/designs/touch/alien-ui-design.md`
   - `docs/os.md` and `docs/designs/os/alien-os-design.md`
   - `docs/designs/web/alien-browser-design.md`
   - `docs/db.md`
   - `docs/designs/web/alien-mvc-design.md`
   - `examples/alienpic/README.md`
