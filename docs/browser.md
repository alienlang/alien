<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/alien-browser-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/alien-browser-banner-light.svg">
    <img src="assets/alien-browser-banner-light.svg" alt="AlienBrowser: Capability-Isolated AML and Web Browser" width="440">
  </picture>
</p>

# AlienBrowser User Guide

**AlienBrowser** ([`lib/browser/`](../lib/browser/)) is a pure-Alien, capability-isolated web & AML browser engine designed for **AlienOS** (`lib/os*.aln`), native CLI/desktop hosts, and zero-server `wasm32-web` embedding.

<p align="center">
  <img src="assets/alien-browser-showcase.gif" alt="AlienBrowser Obsidian Bioluminescence and Glacial Porcelain live-rendered showcase GIF" width="640"><br>
  <em>Live-rendered AlienBrowser showcase (Obsidian Bioluminescence dark &amp; Glacial Porcelain light themes, smooth scrolling, real JS-DOM click execution, and Shield Inspector; rendered natively via AlienBrowser's engine with measured render timings and verified via <code>examples/alien_browser/render_showcase_gif.aln --check</code>).</em>
</p>

It runs **two document tiers** over one shared, formally verified security core ([`verify_sec.aln`](../lib/browser/verify_sec.aln) + [`verify_sec_theorems.lean`](../bench/verify/browser/verify_sec_theorems.lean)):

1. **Tier 1 (AML-Native, primary):**
   - S-expression **Alien Markup Language** (`.aml` text and `.amlb` binary slab) with explicit capability manifests (`(caps none)` by default).
   - Deterministic Q4 (`1/16 px`) Flexbox/Grid layout and a bounded, non-Turing-complete transactional reactive VM (`AMLV1`).
2. **Tier 2 (Bounded Legacy Web):**
   - Fail-closed WHATWG HTML5 (`html5`), CSS Selectors Level 4 (`css_selector`), and a fuel-metered Legacy JS engine compiled to flat-register `JBC` bytecode ([`js_compile.aln`](../lib/browser/js_mods/js_compile.aln)) with transparent AST fallback ([`js_vm.aln`](../lib/browser/js_mods/js_vm.aln)).
   - Legacy pages lower automatically to the exact same `AmlDoc` AST, then pass through the same security audit, layout engine, and capability-enforced compositor.

---

## Benchmarks: AML vs Legacy & 5-Engine Scorecard

The [Linux results](../bench/browser/results.json) separate the 12-round five-engine scorecard from a later 60-run comparison of AML and HTML on AMD EPYC Genoa. See the [benchmark guide](../bench/browser/README.md) for the protocols and separate device tests.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/browser/browser-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/browser/browser-1-light.svg"><img src="assets/browser/browser-1-light.svg" alt="AlienBrowser: 720p Full-Fidelity Paint" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/browser/browser-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/browser/browser-2-light.svg"><img src="assets/browser/browser-2-light.svg" alt="AlienBrowser: AML vs Legacy Pipeline" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/browser/browser-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/browser/browser-3-light.svg"><img src="assets/browser/browser-3-light.svg" alt="AlienBrowser: Tab Isolation Recycle" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/browser/browser-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/browser/browser-4-light.svg"><img src="assets/browser/browser-4-light.svg" alt="AlienBrowser: Sandboxed Reactive Update" width="390"></picture>
</p>

### AML-Native vs Legacy Web (Same 200-Card Interactive Page)

The runner checks that both paths produce identical drawing commands and `1280x720` RGBA pixels. The timed HTML adapter restores the five-column grid. HTML starts with a static click count; AML evaluates a binding.

- **First visible frame:** Binary AML takes **139 us** vs `155 us` for HTML (**1.12x faster**). It won 59 of 60 paired runs.
  - Each load starts with a fresh document in memory and a warm process. It draws only the viewport, not a full `BrowserSession` load.
  - The runner times the frame directly, not by adding the stage medians.
- **Separate stages (binary AML vs HTML):**
  - Decode or parse and audit: `20 us` vs `34 us`.
  - Grid layout: `17 us` vs `16 us` in the same layout engine.
  - Reused-buffer paint: `87 us` vs `90 us` (parity).
  - Text AML parse and audit: `75 us` vs `34 us` for HTML (slower in all 60 pairs) (**Active WIP (optimization in progress)**).
- **Wire size:**
  - Raw `.amlb` v3: **5,472 B** vs `20,097 B` for HTML and CSS (**3.67x smaller**).
  - Gzipped `.amlb` v3: `796 B` vs `929 B` for HTML and CSS (**14.3% smaller** on this repeated-card page).
  - The v3 decoder verifies unique strings. On this page the first frame took `139 us` with v3 vs `137 us` with v2, in exchange for smaller wire size. [Mixed-page results](../bench/browser/README.md) are separate.
  - Text `.aml`: `18,478 B` raw, `910 B` gzipped.
- **Live updates:** The **7 us** estimate combines separate operations, not a timed end-to-end update.
  - Applying a `30 B` `AMLP1` heading patch and updating layout takes `1 us`.
  - Repainting one dirty tile after a click takes `6 us`.
- **Reactive handlers (unpaired):**
  - `AMLV1`: `58 ns` vs `86 ns` for `JBC`.
  - The AST interpreter takes `45 us` on the same loop.
- **Tab recycling ([earlier five-engine scorecard](benchmarks.md#8-alienbrowser-benchmarks-aml-vs-legacy--5-engine-scorecard)):** The `os.ref` model took `9 us` to recycle an idle slot and `15 us` to drain and recycle a slot with two queued frames. The other engines measure process or VM teardown, not slot recycling.

---

## Architecture & Security Invariants

- **URL, Origin, CORS/SRI, CSP3 & Audit:**
  - **Pure Modules (`--caps none --strict-types`):** `verify_sec.aln`, [`sec_url.aln`](../lib/browser/sec_url.aln), [`sec_validate.aln`](../lib/browser/sec_validate.aln), [`cors.aln`](../lib/browser/cors.aln), [`csp.aln`](../lib/browser/csp.aln), [`limits.aln`](../lib/browser/limits.aln)
  - **Parsing & Network Defenses:** Fail-closed URL/origin parser with IPv4/IPv6 SSRF protection and DNS-rebind IP pinning.
  - **Web Security Policies:** Fetch CORS/preflight + CORP + W3C SRI `sha256`, monotonic CSP Level 3 + `nosniff` + downgrade-safe `Referrer-Policy`, one-shot `CAP_DOWNLOAD` quarantine, and zero ambient authority (`(caps none)` grants zero network, cookies, or storage).
- **Passkeys ([`webauthn_v18.aln`](../lib/browser/webauthn_v18.aln)):**
  - **Failed `get()`:** A missing entry, another site's passkey, a stored secret of another kind and a wrong credential ID all
    return the same error, and each spends the user-verification evidence if it was valid. A locked vault or a store that needs
    recovery is reported before the lookup and spends nothing.
  - **Timing:** Failures do not all take the same time. A wrong ID for the site's own passkey is slower, because that record is
    decrypted. This is accepted: it only tells a site about its own credentials, which it already knows.
- **AML (`.amlb` / `AMLP1`) & Legacy:**
  - **Pure Modules (`--caps none --strict-types`):** [`aml_ast.aln`](../lib/browser/aml_mods/aml_ast.aln), [`aml_sexp.aln`](../lib/browser/aml_mods/aml_sexp.aln), [`aml_parse.aln`](../lib/browser/aml_mods/aml_parse.aln), [`aml_bin_enc.aln`](../lib/browser/aml_mods/aml_bin_enc.aln), [`aml_bin.aln`](../lib/browser/aml_mods/aml_bin.aln), [`aml_patch.aln`](../lib/browser/aml_mods/aml_patch.aln), [`aml_style.aln`](../lib/browser/aml_mods/aml_style.aln), [`css_parse.aln`](../lib/browser/css_mods/css_parse.aln), [`legacy_html.aln`](../lib/browser/legacy_mods/legacy_html.aln)
  - **Binary Format & Streaming:** Canonical `.amlb` v3 binary format (the decoder also reads v1 and v2) and `30 B` `AMLP1` live-patch streaming with strict capability non-escalation.
  - **Legacy Sanitization:** XSS-sanitized HTML5 and CSS4 (`flex-wrap`, `sticky`/`fixed`, `@media`, GET/POST forms).
- **Sandboxed Execution:**
  - **Pure Modules (`--caps none --strict-types`):** [`aml_vm.aln`](../lib/browser/aml_mods/aml_vm.aln), `js_vm.aln`, `js_compile.aln`, [`wasm_plugin.aln`](../lib/browser/wasm_plugin.aln)
  - **Formal & Runtime Guarantees:** O(N) static bytecode verifier, transactional `AMLV1` rollback, flat-register `JBC` JS compiler with Lean-verified O(1) `OP-LOOP-ADD1` closed-form fusion (`86 ns` JBC vs `54 ns` AMLV1 in the earlier five-engine scorecard), bounded JS Array methods + `CAP_STORAGE`-mediated `localStorage`, `CAP_WASM` zero-import sandbox
- **Layout, Text, Paint, A11y & Media:**
  - **Pure Modules (`--caps none --strict-types`):** `layout.aln`,
    [`text_engine.aln`](../lib/browser/text_engine.aln), [`paint.aln`](../lib/browser/paint_mods/paint.aln),
    [`paint_band.aln`](../lib/browser/paint_mods/paint_band.aln), [`glyph_atlas.aln`](../lib/browser/glyph_atlas.aln),
    [`a11y.aln`](../lib/browser/a11y.aln), [`reader.aln`](../lib/browser/reader.aln),
    [`widgets.aln`](../lib/browser/widgets.aln), [`render_rich.aln`](../lib/browser/render_mods/render_rich.aln),
    [`touch_bridge.aln`](../lib/browser/touch_bridge.aln), [`decode.aln`](../lib/browser/decode.aln),
    [`media_strict.aln`](../lib/browser/media_strict.aln), [`pdf_view.aln`](../lib/browser/pdf_view.aln)
  - **Formal & Runtime Guarantees:** Deterministic Q4 Flexbox/Grid + O(1) incremental subtree relayout
    (`1 us`), UTF-8 TrueType AA `GlyphAtlas` + Unicode 16.0.0 UAX #14/#29/#9 BiDi (`text_engine.aln`),
    zero-overdraw L1 `PAT64` + 2D-blit (`u8-vec-copy-str-2d`/`u8-vec-blit-2d`) band compositor (`108 us`),
    viewport-culled display list and `TileGrid` (`7 us`), ARIA
    A11y + WCAG 2.1, Find/Reader, PNG/JPEG/GIF/WebP/SVG/PDF + decompression-bomb-safe RFC 7932 `br`
    (Brotli)/`zstd`/`gzip`/`deflate`
- **Shell, Storage, Cache & Network:**
  - **Pure Modules (`--caps none --strict-types`):**
    [`browser_shell.aln`](../lib/browser/browser_shell.aln),
    [`omnibox_search.aln`](../lib/browser/omnibox_search.aln), `storage.aln`,
    [`storage_wal.aln`](../lib/browser/storage_mods/storage_wal.aln),
    [`storage_sync.aln`](../lib/browser/storage_mods/storage_sync.aln), `session.aln`,
    [`subresource.aln`](../lib/browser/subresource.aln), [`net.aln`](../lib/browser/net_mods/net.aln),
    [`net_cache.aln`](../lib/browser/net_mods/net_cache.aln), [`net_live.aln`](../lib/browser/net_live.aln),
    [`bipc.aln`](../lib/browser/bipc.aln), [`os_browser.aln`](../lib/browser/os_browser.aln)
  - **Multi-Tab Isolation & Storage:** Pure multi-tab `BrowserShell` with chrome, BM25 Omnibox, and isolated crash `DRAIN_SLOT`, strict `(top-site, origin)`-partitioned persistent `storage.aln`, `ADML` v1 WAL + 4-peer Merkle sync, and `ALST1` CRC-32 snapshots over `os.vfs`.
  - **HTTP Cache & Live Transports:** Origin-partitioned HTTP Cache (`ETag`/`304`), 1P Cookie Jar, DNS-rebind IP-pinned TLS 1.3 pooled HTTPS/H2 (`acr_http_pool`), streaming-capped H3 QUIC (`acr-h3-request-cap`), SSE + WS, and 20-domain AlienOS isolation.

All 105 pure browser modules in `lib/browser/` (108 modules total) compile strictly under `--caps none` with zero `!dyn` dynamic closures. Only `net_live.aln`, [`net_svc.aln`](../lib/browser/net_mods/net_svc.aln), and [`net_ws_sse.aln`](../lib/browser/net_mods/net_ws_sse.aln) (and the `--acr` demos) opt into live network capabilities, consuming `acr_http`, `acr_h2`, `acr_h3`, `acr_http_pool`, `acr_ws`, and `acr_tls` strictly read-only.

---

---

## Dual-Serve with AlienWeb & AlienMVC

[`lib/web/aml.aln`](../lib/web/aml.aln) provides content negotiation (`Accept: application/vnd.alien.aml+bin, application/vnd.alien.aml+sexp, text/html`) so an **AlienWeb** or **AlienMVC** server serves `.amlb` / `.aml` to AlienBrowser clients and safe SSR HTML5 to standard browsers from a single handler:

```lisp
(import web.aml :as waml)
;; Negotiate .amlb / .aml / HTML5 based on Accept header with Vary: Accept
(waml/web-negotiate-aml req 200 nil safe-aml safe-html)
```

Try the live loopback dual-serve demos (compiled with `--acr`):

```bash
# Live AlienWeb dual-serve + DNS-rebind IP-pinned net_live client
build/alien --acr --lib-dir lib -O2 --file examples/alien_browser/dual_serve_demo.aln --bin /tmp/ab_dual
/tmp/ab_dual --call main

# Live AlienMVC + AlienWeb dual-serve + 0-RTT Partitioned Cache + 1P Cookies + CAP_NET_SSE
build/alien --acr --lib-dir lib -O2 --file examples/alien_browser/mvc_browser_demo.aln --bin /tmp/ab_mvc
/tmp/ab_mvc --call main
```

---

## Interactive Wasm32 Playground & CLI

### 1. Zero-Server `wasm32-web` Interactive Canvas Browser (8 Stripped Zero-Import Modules)
- **Lean Split Live Web ([`examples/alien_browser/browser_wasm_web.aln`](../examples/alien_browser/browser_wasm_web.aln) + dedicated 64 MiB [`browser_wasm_imgdec.aln`](../examples/alien_browser/browser_wasm_imgdec.aln) + lazy [`browser_wasm_js.aln`](../examples/alien_browser/browser_wasm_js.aln) + lazy [`browser_wasm_media.aln`](../examples/alien_browser/browser_wasm_media.aln)):**
  - Primary cold boot module (`alien_browser_web.wasm`): **`690.0 KiB` raw (`308.3 KiB` gz9)** with **0**
    Wasm imports, **0** polymorphic runtime fns, **`0/52`** banned cold modules, CSS Color Level 4 (148
    named + system colors, `hwb`/`oklab`/`oklch`/`lab`/`lch`/`color()`), CSS Flexbox/Grid named lines &
    `display: contents`, atomic `PresentedFrame`, live CSS LUT-DDA gradients/1-pass hollow
    multi-shadows/circular SDF, live Unicode 15.1 BiDi visual reordering & chrome `Bidi_Control` stripping,
    and zero cold lazy-shard fetches in an earlier iPhone 17 Pro iOS 26.5 Simulator Mobile Safari test (`?v=18.1`). The [module sizes](../bench/browser/results.json) are from the Linux build, not that smoke test.
  - Cold shell logic module (`alien_browser_shell.wasm`, [`browser_wasm_shell.aln`](../examples/alien_browser/browser_wasm_shell.aln)):
    **`237.5 KiB` raw (`94.7 KiB` gz9)**, `0` imports, fetched beside the primary module (`403.0 KiB` combined cold Wasm32). It holds the built-in pages,
    chrome view trees, unified tab/history/omnibox/find/drawer/form/subresource state machines, keyboard routing, geometry, form decisions, omnibox corpus and Wasm admission checks that were JavaScript.
  - Dedicated **64 MiB (`--wasm-max-pages 1024 --wasm-no-eh`)** zero-HTML5 stateless image/SVG/animated-GIF decode sandbox (`alien_browser_imgdec.wasm`): **`679.7 KiB` raw (`274.5 KiB` gz9)**, `0` imports.
  - Lazy on-demand JS worker (`alien_browser_js.wasm`): **`689.2 KiB` raw (`274.7 KiB` gz9)** covering ES6 desugaring across `<script>` & REPL, fuel-bounded Event Loop, `MutationObserver`, `URL`/`Headers`/`FormData`, origin-isolated Storage (1 MiB partition / 4 MiB global), `CAP_CANVAS` 2D, and Pike VM RegExp.
  - Lazy on-demand Media & Tools module (`alien_browser_media.wasm`): **`1.33 MiB` raw (`517.5 KiB` gz9)** covering PDF, FLAC/WAV, Zstd, ADML WAL, AlienOS 60-object status, BM25 Omnibox, Safe Reader Mode, AML Studio, AlienAudio PCM, and ADMC v2 3-table sync.
- **Unified Full Playground
  ([`examples/alien_browser/browser_wasm.aln`](../examples/alien_browser/browser_wasm.aln)):** **`2.64 MiB`
  (`2,764,525 B`) raw (`1.04 MiB` / `1,095,409 B` gz9)** exporting **66 Wasm fn exports (+ memory)** (`50`
  `browser_*` C-ABI functions + `16` runtime exports) (core/audit/render/shell/CORS/SRI, HiDPI TrueType,
  media/CSS/forms/Find, PDF/WAV/FLAC/hover/selection, Reader Mode/focus/ADML v1 WAL, and BM25 Omnibox;
  4-peer Merkle sync is a pure library capability in `lib/browser/storage_sync.aln`, not a Full Wasm
  export).
- **Slim AML+Paint ([`examples/alien_browser/browser_wasm_slim.aln`](../examples/alien_browser/browser_wasm_slim.aln)):** **`322.9 KiB` (`330,659 B`) raw (`134.3 KiB` / `137,571 B` gz9)** shipping strictly pure AML + `.amlb` v2 + `AMLP1` + incremental layout + RGBA paint + A11y + Find + CSP3.
- **Ultra-Slim Binary AML & Security Core ([`examples/alien_browser/browser_wasm_core.aln`](../examples/alien_browser/browser_wasm_core.aln)):** **`161.0 KiB` (`164,847 B`) raw (`68.5 KiB` / `70,151 B` gz9, `15.6x` gz / `16.8x` raw smaller than Full)** shipping SSRF URL audit + fused `.amlb` v2 + `AMLP1` + CORS/CORP + W3C SRI `sha256` with zero raster/legacy bloat (stripped via `--wasm-strip --wasm-compact`). See [`examples/alien_browser/README.md`](../examples/alien_browser/README.md).
- **Lean Native Mobile AOT (`--release --aot-only --a11y-strict`, `lint-a11y = 0`, 0 VM/reload/tape symbols):** Direct native iOS `arm64` Mach-O **`37,454 B`** (`14,390 B` gz9, `-19.4%` raw / `-21.9%` gz9 smaller than `46,464 B` / `18,417 B` gz9 Apple Clang `-O2` (iPhoneOS/iPhoneSimulator SDK)), Android `AArch64` ELF64 **`43,320 B`** (`14,913 B` gz9), Wasm32 AOT **`14,386 B`** (`6,306 B` gz9), `app.c` **`179,571 B`** (`17,750 B` gz9); portable bytecode `app.ambc` (`--release --a11y-strict`) **`11,659 B`** (`5,740 B` gz9).

### 2. Native CLI, Multi-Tab Shell, `AMLP1` Streaming, Pinned TLS 1.3 Pool & AlienTouch Bridge

- **CLI Renderer ([`examples/alien_browser/browser_cli.aln`](../examples/alien_browser/browser_cli.aln)):**
  - Audits and renders `.aml`/`.amlb`/HTML5/PDF to PNG, dumps the ARIA Accessibility Tree (`--a11y-dump`), runs Find-in-Page (`--find QUERY`), extracts zero-cap Reader Mode (`--reader`), switches themes (`--theme dark|light`), and verifies partitioned caching (`--cache`).
- **Live Protocol & Shell Demos:**
  - [`h2_pool_demo.aln`](../examples/alien_browser/h2_pool_demo.aln): HTTP/2 with site-partitioned connection pooling.
  - [`h3_ws_demo.aln`](../examples/alien_browser/h3_ws_demo.aln): HTTP/3 QUIC, WebSocket, and CSP3 enforcement.
  - [`amlp1_live_demo.aln`](../examples/alien_browser/amlp1_live_demo.aln): Live WebSocket `AMLP1` binary patch streaming and capability escalation denial.
  - [`multi_tab_shell_demo.aln`](../examples/alien_browser/multi_tab_shell_demo.aln): 3-tab `BrowserShell` with AlienOS `DRAIN_SLOT` and `os.vfs` persistence.
  - [`https_cors_sri_demo.aln`](../examples/alien_browser/https_cors_sri_demo.aln): ACR DNS-rebind IP-pinned TLS 1.3 pool, zip-bomb defense, W3C SRI, CORS/CORP, and `ETag`/`304` revalidation.
  - [`touch_browser_demo.aln`](../examples/alien_browser/touch_browser_demo.aln): `touch.ui/VNode` bridge integration.
  - [`os_app_browser.aln`](../examples/alien_browser/os_app_browser.aln): 20-domain AlienOS Tier-1 browser application.

---

## Verification & Quality Gates

Run the complete **25-gate** AlienBrowser verification suite:
- **850** public / **871** total Lean 4.36.0 machine-checked proofs (`81` extracted from `verify_sec.aln`, `9` from [`verify_sec_v18.aln`](../lib/browser/verify_sec_v18.aln), and `760` public / `781` total in `verify_sec_theorems.lean` pinned by Gate 24 zero-drift SHA-256 manifest & `9/9` production caller checks).
- **1,729/1,729** adversarial security assertions across [`test_browser_security.aln`](../tests/browser/test_browser_security.aln) (`1,375`) and [`test_browser_security_v18.aln`](../tests/browser/test_browser_security_v18.aln) (`354`) under `-O2` and `-O1 --check-contracts` (historical physical Android 17 `arm64-v8a` snapshot verified at `328/328` V18 assertions).
- **Gate 25 spec conformance & monotonic layout ratchet
  ([`test_browser_wpt_reftests.aln`](../tests/browser/test_browser_wpt_reftests.aln), `285/285`):** `69`
  official WPT CSS reftests across all `14` core CSS suites (`800x600` RGBA, `0`-pixel diff and `>= 100`
  non-white pixels), `24` official `html5lib-tests` tokenizer/entity/quirks conformance vectors, WPT Acid2
  parse/layout/paint smoke & non-regression check, and `191` Ladybird/Blink-style serialized layout-tree
  box-dump snapshots and CSS/security/codec invariants under `-O2` and `-O1 --check-contracts`.
- **25,000,000**-trial hostile + differential fuzzing, **180-page** offline corpus, **4-tier zero-import
  Wasm32 profiles** (`308.3 KiB` cold web gz + `94.7 KiB` cold shell gz with `0` polymorphic runtime fns + `0/52` banned cold modules +
  `64 MiB` `274.5 KiB` `alien_browser_imgdec.wasm` sandbox), live CSS/BiDi/ES6/WS-SSE/WebAuthn/Desktop V2
  suites, native Apple Silicon (`72/72` cold & `72/72` warm vs WebKit) and Android (`0.37-0.93 ms` 720p on
  Galaxy S23) checks, and `--acr` live pinned TLS 1.3 + HTTP/1.1 + HTTP/2 + HTTP/3 QUIC + WS `AMLP1` E2E:

```bash
./build/alien-run --lib-dir lib tests/browser/run_browser_tests.aln
```

Further reading:
- [AlienBrowser Architecture Specification](designs/web/alien-browser-design.md)
- [Benchmark Methodology & 5-Engine Baselines](../bench/browser/README.md)
- [Interactive Wasm32 & CLI Examples](../examples/alien_browser/README.md)
