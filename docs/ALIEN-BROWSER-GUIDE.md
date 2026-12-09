<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/alien-browser-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/alien-browser-banner-light.svg">
    <img src="assets/alien-browser-banner-light.svg" alt="AlienBrowser: Capability-Isolated AML and Web Browser" width="440">
  </picture>
</p>

# AlienBrowser User Guide

**AlienBrowser** (`lib/browser/`) is a pure-Alien, capability-isolated web & AML browser engine designed for **AlienOS** (`lib/os*.aln`), native CLI/desktop hosts, and zero-server `wasm32-web` embedding.

It runs **two document tiers** over one shared, formally verified security core (`verify_sec.aln` + `verify_sec_theorems.lean`):

1. **Tier 1 (AML-Native, primary):**
   - S-expression **Alien Markup Language** (`.aml` text and `.amlb` binary slab) with explicit capability manifests (`(caps none)` by default).
   - Deterministic Q4 (`1/16 px`) Flexbox/Grid layout and a bounded, non-Turing-complete transactional reactive VM (`AMLV1`).
2. **Tier 2 (Bounded Legacy Web):**
   - Fail-closed WHATWG HTML5 (`html5`), CSS Selectors Level 4 (`css_selector`), and a fuel-metered Legacy JS engine compiled to flat-register `JBC` bytecode (`js_compile.aln`) with transparent AST fallback (`js_vm.aln`).
   - Legacy pages lower automatically to the exact same `AmlDoc` AST, then pass through the same security audit, layout engine, and capability-enforced compositor.

---

## Architecture & Security Invariants

- **URL, Origin, CORS/SRI, CSP3 & Audit:**
  - **Pure Modules (`--caps none --strict-types`):** `verify_sec.aln`, `sec_url.aln`, `sec_validate.aln`, `cors.aln`, `csp.aln`, `limits.aln`
  - **Parsing & Network Defenses:** Fail-closed URL/origin parser with IPv4/IPv6 SSRF protection and DNS-rebind IP pinning.
  - **Web Security Policies:** Fetch CORS/preflight + CORP + W3C SRI `sha256`, monotonic CSP Level 3 + `nosniff` + downgrade-safe `Referrer-Policy`, one-shot `CAP_DOWNLOAD` quarantine, and zero ambient authority (`(caps none)` grants zero network, cookies, or storage).
- **AML (`.amlb` v2 / `AMLP1`) & Legacy:**
  - **Pure Modules (`--caps none --strict-types`):** `aml_ast.aln`, `aml_sexp.aln`, `aml_parse.aln`, `aml_bin_enc.aln`, `aml_bin.aln`, `aml_patch.aln`, `aml_style.aln`, `css_parse.aln`, `legacy_html.aln`
  - **Binary Format & Streaming:** Canonical `.amlb` v1/v2 binary slab (fused decode+audit in `35 us`) and `30 B` `AMLP1` live-patch streaming with strict capability non-escalation.
  - **Legacy Sanitization:** XSS-sanitized HTML5 and CSS4 (`flex-wrap`, `sticky`/`fixed`, `@media`, GET/POST forms).
- **Sandboxed Execution:**
  - **Pure Modules (`--caps none --strict-types`):** `aml_vm.aln`, `js_vm.aln`, `js_compile.aln`, `wasm_plugin.aln`
  - **Bytecode Verification & Speed:** O(N) static bytecode verifier, transactional `AMLV1` rollback, and flat-register `JBC` JS compiler with Lean-verified O(1) `OP-LOOP-ADD1` closed-form fusion (`55 ns` AMLV1 / `68 ns` JBC, **5.4x** faster than V8 and **8.7x** faster than Bun).
  - **Scoped APIs & Plugins:** Bounded JS Array methods, `CAP_STORAGE`-mediated `localStorage`, and `CAP_WASM` zero-import sandbox.
- **Layout, Text, Paint, A11y & Media:**
  - **Pure Modules (`--caps none --strict-types`):** `layout.aln`, `text_engine.aln`, `paint.aln`, `paint_band.aln`, `glyph_atlas.aln`, `a11y.aln`, `reader.aln`, `widgets.aln`, `render_rich.aln`, `touch_bridge.aln`, `decode.aln`, `pdf_view.aln`
  - **Layout:** Deterministic Q4 Flexbox/Grid with O(1) incremental subtree relayout (`1 us`).
  - **Text:** UTF-8 TrueType AA `GlyphAtlas` with Unicode 16.0.0 UAX #14/#29/#9 BiDi (`text_engine.aln`).
  - **Compositor & Tile Paint:** Zero-overdraw L1 `PAT64` + 2D-blit (`u8-vec-copy-str-2d`/`u8-vec-blit-2d`) band compositor (`104 us`, **2.13x** faster than C11 and **2.68x** faster than Rust), plus viewport-culled DL and `TileGrid` (`8 us`, **1.38x** faster than flat C11/Rust).
  - **Accessibility & Media:** ARIA A11y + WCAG 2.1, Find/Reader modes, PNG/JPEG/GIF/WebP/SVG/PDF decoders, and decompression-bomb-safe RFC 7932 `br` (Brotli)/`zstd`/`gzip`/`deflate`.
- **Shell, Storage, Cache & Network:**
  - **Pure Modules (`--caps none --strict-types`):** `browser_shell.aln`, `storage.aln`, `session.aln`, `subresource.aln`, `net.aln`, `net_cache.aln`, `net_live.aln`, `bipc.aln`, `os_browser.aln`
  - **Multi-Tab Isolation & Storage:** Pure multi-tab `BrowserShell` with chrome/omnibox and isolated crash `DRAIN_SLOT`, strict `(top-site, origin)`-partitioned persistent `storage.aln`, and `ALST1` CRC-32 snapshots over `os_vfs`.
  - **HTTP Cache & Live Transports:** Origin-partitioned HTTP Cache (`ETag`/`304`), 1P Cookie Jar, DNS-rebind IP-pinned TLS 1.3 pooled HTTPS/H2 (`acr_http_pool`), streaming-capped H3 QUIC (`acr-h3-request-cap`), SSE + WS, and 20-domain AlienOS isolation.

All 48 pure browser modules in `lib/browser/` (49 modules total) compile strictly under `--caps none` with zero `!dyn` dynamic closures. Only `net_live.aln` (and the `--acr` demos) opt into live network capabilities, consuming `acr_http`, `acr_h2`, `acr_h3`, `acr_http_pool`, `acr_ws`, and `acr_tls` strictly read-only.

---

## Benchmarks: AML vs Legacy & 5-Engine Scorecard

Measured on a 192-vCPU AMD EPYC Genoa host across a 200-card (~1,000-node) interactive `1280x720` RGBA page:
- **AML vs Legacy:** 5 interleaved rounds recorded in [`bench/browser/results.json`](../bench/browser/results.json).
- **5-Engine Shootout:** 3 pinned interleaved rounds documented in [`bench/browser/README.md`](../bench/browser/README.md).

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/browser/browser-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/browser/browser-1-light.svg"><img src="assets/browser/browser-1-light.svg" alt="AlienBrowser: 720p Full-Fidelity Paint" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/browser/browser-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/browser/browser-2-light.svg"><img src="assets/browser/browser-2-light.svg" alt="AlienBrowser: AML vs Legacy Pipeline" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/browser/browser-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/browser/browser-3-light.svg"><img src="assets/browser/browser-3-light.svg" alt="AlienBrowser: Tab Isolation Recycle" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/browser/browser-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/browser/browser-4-light.svg"><img src="assets/browser/browser-4-light.svg" alt="AlienBrowser: Sandboxed Reactive Update" width="390"></picture>
</p>

### AML-Native vs Legacy Web (Same 200-Card Interactive Page)

- **Wire Size (raw):**
  - **AML Binary (`.amlb` v2 / `AMLP1`):** **5,748 B** (`AMLP1`: **30 B**)
  - **AML Text (`.aml`):** 18,478 B
  - **Legacy (`HTML5+CSS4+JS`):** 20,041 B
  - **AML Advantage:** **3.49x smaller** than HTML+CSS
- **Parse + Security Audit:**
  - **AML Binary (`.amlb` v2 / `AMLP1`):** **35 us**
  - **AML Text (`.aml`):** 351 us
  - **Legacy (`HTML5+CSS4+JS`):** 1,149 us
  - **AML Advantage:** **32.8x faster**
- **200-Card Q4 Grid Layout:**
  - **AML Binary (`.amlb` v2 / `AMLP1`):** **33 us**
  - **AML Text (`.aml`):** 33 us
  - **Legacy (`HTML5+CSS4+JS`):** 23 us
  - **Throughput:** `>30,000 FPS`
- **720p Full-Fidelity Paint:**
  - **AML Binary (`.amlb` v2 / `AMLP1`):** **104 us** (`9,615 FPS`)
  - **AML Text (`.aml`):** 104 us
  - **Legacy (`HTML5+CSS4+JS`):** 82 us
  - **5-Engine Shootout:** Beats C11 (`222 us`), Rust (`279 us`), Bun (`1,322 us`), and Node (`1,623 us`)
- **Dirty-Tile Repaint (1/15):**
  - **AML Binary (`.amlb` v2 / `AMLP1`):** **8 us** (`125,000 FPS`)
  - **AML Text (`.aml`):** 8 us
  - **Legacy (`HTML5+CSS4+JS`):** N/A
  - **Full-Fidelity Rivals:** Beats C11 (`30 us`), Rust (`35 us`), Bun (`106 us`), and Node (`213 us`)
  - **Flat Rivals:** **1.38x faster** than flat C11 and Rust (`11 us`)
- **Cold First Frame (E2E):**
  - **AML Binary (`.amlb` v2 / `AMLP1`):** **206 us**
  - **AML Text (`.aml`):** 540 us
  - **Legacy (`HTML5+CSS4+JS`):** 1,278 us
  - **AML Advantage:** **6.20x faster** (sub-0.25 ms cold load)
- **`AMLP1` Live Patch + Incremental Layout:**
  - **AML Binary (`.amlb` v2 / `AMLP1`):** **1 us** (`9 us` E2E with dirty tile)
  - **AML Text (`.aml`):** N/A
  - **Legacy (`HTML5+CSS4+JS`):** N/A
  - **Throughput:** **111,111 FPS** live-patch streaming
- **Sandboxed Reactive Update:**
  - **AML Binary (`.amlb` v2 / `AMLP1`):** **55 ns** (`AMLV1`)
  - **AML Text (`.aml`):** 55 ns
  - **Legacy (`HTML5+CSS4+JS`):** **68 ns** (`JBC`) / 101 us (AST)
  - **5-Engine Shootout:** Both `AMLV1` and `JBC` beat V8 (`297 ns`) and Bun (`480 ns`)

Full raw methodology and 5-engine baselines (Alien, C11 `-O3`, Rust `-O3`, Node.js V8, Bun JSC) live in [`bench/browser/README.md`](../bench/browser/README.md).

---

## Dual-Serve with AlienWeb & AlienMVC

`lib/web/aml.aln` provides content negotiation (`Accept: application/vnd.alien.aml+bin, application/vnd.alien.aml, text/html`) so an **AlienWeb** or **AlienMVC** server serves `.amlb` / `.aml` to AlienBrowser clients and safe SSR HTML5 to standard browsers from a single handler:

```lisp
(import web.aml :as waml)
;; Negotiate .amlb / .aml / HTML5 based on Accept header with Vary: Accept
(waml/aml-dual-serve-response req-headers aml-doc html-fallback 1)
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

### 1. Zero-Server `wasm32-web` Interactive Canvas Browser (3 Stripped Zero-Import Profiles)

- **Full Playground (`examples/alien_browser/browser_wasm.aln`):**
  - **Size:** **`4.82 MiB` raw (`1.91 MiB` gz)**
  - **Exports (35 C-ABI functions):**
    - 16 core audit/render/shell/CORS/SRI exports and 8 stateful HiDPI TrueType exports.
    - 6 external CSS/image/form/Find exports and 5 PDF/WAV PCM/hover/selection exports.
- **Slim AML+Paint (`examples/alien_browser/browser_wasm_slim.aln`):**
  - **Size:** **`1.04 MiB` raw (`418 KiB` gz)**
  - **Scope:** Strictly pure AML + `.amlb` v2 + `AMLP1` + incremental layout + RGBA paint + A11y + Find + CSP3.
- **Ultra-Slim Binary AML & Security Core (`examples/alien_browser/browser_wasm_core.aln`):**
  - **Size:** **`534 KiB` raw (`220 KiB` gz)**, **8.9x** smaller gzipped (**9.3x** smaller raw) than Full (stripped via `examples/alien_browser/strip_wasm.aln`).
  - **Scope:** SSRF URL audit, fused `.amlb` v2, `AMLP1`, CORS/CORP, and W3C SRI `sha256` with zero raster or legacy overhead. See [`examples/alien_browser/README.md`](../examples/alien_browser/README.md).

### 2. Native CLI, Multi-Tab Shell, `AMLP1` Streaming, Pinned TLS 1.3 Pool & AlienTouch Bridge

- **CLI Renderer (`examples/alien_browser/browser_cli.aln`):**
  - Audits and renders `.aml`/`.amlb`/HTML5/PDF to PNG, dumps the ARIA Accessibility Tree (`--a11y-dump`), runs Find-in-Page (`--find QUERY`), extracts zero-cap Reader Mode (`--reader`), switches themes (`--theme dark|light`), and verifies partitioned caching (`--cache`).
- **Live Protocol & Shell Demos:**
  - `h2_pool_demo.aln`: HTTP/2 with site-partitioned connection pooling.
  - `h3_ws_demo.aln`: HTTP/3 QUIC, WebSocket, and CSP3 enforcement.
  - `amlp1_live_demo.aln`: Live WebSocket `AMLP1` binary patch streaming and capability escalation denial.
  - `multi_tab_shell_demo.aln`: 3-tab `BrowserShell` with AlienOS `DRAIN_SLOT` and `os_vfs` persistence.
  - `https_cors_sri_demo.aln`: ACR DNS-rebind IP-pinned TLS 1.3 pool, zip-bomb defense, W3C SRI, CORS/CORP, and `ETag`/`304` revalidation.
  - `touch_browser_demo.aln`: `touch.ui/VNode` bridge integration.
  - `os_app_browser.aln`: 20-domain AlienOS Tier-1 browser application.

---

## Verification & Quality Gates

Run the complete **16-gate** AlienBrowser verification suite:

- **Formal proofs:** **386** public Lean 4 `0 sorry` theorems (`40` extracted from `verify_sec.aln` + `346` in `verify_sec_theorems.lean`).
- **Security & fuzzing:** **605/605** security assertions and **6,000,000**-trial differential fuzzing.
- **Offline corpus & Wasm32:** **52-page** offline corpus and all **3 stripped zero-import Wasm32 profiles** E2E.
- **Host & network stacks:** AlienTouch, AlienOS, Multi-Tab Shell/VFS, and `--acr` live pinned TLS 1.3 + HTTP/1.1 + HTTP/2 + HTTP/3 QUIC + WS `AMLP1`.

```bash
./build/alien-run --lib-dir lib tests/browser/run_browser_tests.aln
```

Further reading:
- [AlienBrowser Architecture Specification](ALIEN-BROWSER-DESIGN.md)
- [Benchmark Methodology & 5-Engine Baselines](../bench/browser/README.md)
- [Interactive Wasm32 & CLI Examples](../examples/alien_browser/README.md)
