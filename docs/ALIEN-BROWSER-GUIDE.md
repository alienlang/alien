<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/alien-browser-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/alien-browser-banner-light.svg">
    <img src="assets/alien-browser-banner-light.svg" alt="AlienBrowser: Capability-Isolated AML and Web Browser" width="440">
  </picture>
</p>

# AlienBrowser User Guide

**AlienBrowser** (`lib/exp/browser/`) is a pure-Alien, capability-isolated web & AML browser engine designed for **AlienOS** (`lib/exp/os*.aln`), native CLI/desktop hosts, and zero-server `wasm32-web` embedding.

It runs **two document tiers** over one shared, formally verified security core (`verify_sec.aln` + `verify_sec_theorems.lean`):

1. **Tier 1 (AML-Native, primary):** S-expression **Alien Markup Language** (`.aml` text and `.amlb` binary slab) with explicit capability manifests (`(caps none)` by default), deterministic Q4 (`1/16 px`) Flexbox/Grid layout, and a bounded, non-Turing-complete transactional reactive VM (`AMLV1`).
2. **Tier 2 (Bounded Legacy Web):** Fail-closed WHATWG HTML5 (`exp.html5`), CSS Selectors Level 4 (`exp.css_selector`), and a fuel-metered Legacy JS engine compiled to flat-register `JBC` bytecode (`js_compile.aln`) with transparent AST fallback (`js_vm.aln`). Legacy pages are automatically lowered to the exact same `AmlDoc` AST, audited, laid out, and painted through the same capability-enforced compositor.

---

## Architecture & Security Invariants

| Layer | Pure Modules (`--caps none --strict-types`) | Formal & Runtime Guarantees |
|---|---|---|
| **URL, Origin, CSP3 & Audit** | `verify_sec.aln`, `sec_url.aln`, `sec_validate.aln`, `csp.aln`, `limits.aln` | Fail-closed URL/origin parser, IPv4/IPv6 SSRF + DNS-rebind IP pinning, monotonic CSP Level 3 + `nosniff` + downgrade-safe `Referrer-Policy`, one-shot `CAP_DOWNLOAD` quarantine, zero ambient authority (`(caps none)` = zero network, zero cookies, zero storage) |
| **AML (`.amlb` v2 / `AMLP1`) & Legacy** | `aml_ast.aln`, `aml_sexp.aln`, `aml_parse.aln`, `aml_bin_enc.aln`, `aml_bin.aln`, `aml_patch.aln`, `aml_style.aln`, `css_parse.aln`, `legacy_html.aln` | Canonical `.amlb` v1/v2 binary slab (fused decode+audit `74 us`), `30 B` `AMLP1` live-patch streaming with strict capability non-escalation, XSS-sanitized HTML5 + CSS4 (`flex-wrap`, `sticky`/`fixed`, `@media`, GET/POST forms) |
| **Sandboxed Execution** | `aml_vm.aln`, `js_vm.aln`, `js_compile.aln`, `wasm_plugin.aln` | O(N) static bytecode verifier, transactional `AMLV1` rollback, flat-register `JBC` JS compiler with verified `OP-LOOP-ADD1` fusion, bounded JS Array methods + `CAP_STORAGE`-mediated `localStorage`, `CAP_WASM` zero-import sandbox |
| **Layout, Text, Paint, A11y & Media** | `layout.aln`, `text_engine.aln`, `paint.aln`, `paint_band.aln`, `glyph_atlas.aln`, `a11y.aln`, `reader.aln`, `widgets.aln`, `render_rich.aln`, `touch_bridge.aln`, `decode.aln`, `pdf_view.aln` | Deterministic Q4 Flexbox/Grid + O(1) incremental subtree relayout (`6 us`), Unicode 16.0.0 UAX #14 line break + UAX #29 grapheme caret/word select + UAX #9 BiDi (`text_engine.aln`), zero-overdraw band compositor (`#1` vs C11/Rust) + viewport-culled DL + `TileGrid` (`13 us`), ARIA A11y + WCAG 2.1, Find/Reader, inline `<svg>` + `Canvas2D` + AlienTouch bridge + PDF |
| **Shell, Storage, Cache & Network** | `browser_shell.aln`, `storage.aln`, `session.aln`, `subresource.aln`, `net.aln`, `net_cache.aln`, `net_live.aln`, `bipc.aln`, `os_browser.aln` | Pure multi-tab `BrowserShell` with chrome/omnibox + isolated crash `DRAIN_SLOT`, strict `(top-site, origin)`-partitioned persistent `storage.aln` + `ALST1` CRC-32 snapshots over `exp.os_vfs`, origin-partitioned HTTP Cache, 1P Cookie Jar, HTTP/2 + HTTP/3 QUIC + site-partitioned pool, SSE + WS, 20-domain AlienOS isolation |

All 39 core browser modules compile strictly under `--caps none` (38 under `--caps none --strict-types`, plus `os_browser.aln` over `exp.os_ref`) with zero `!dyn` dynamic closures. Only `net_live.aln` (and the `--acr` demos) opt into live network capabilities, consuming `acr_http`, `acr_h2`, `acr_h3`, `acr_http_pool`, `acr_ws`, and `acr_tls` strictly read-only.

---

## Benchmarks: AML vs Legacy & 5-Engine Scorecard

Measured across 3 interleaved rounds on a 192-vCPU AMD EPYC Genoa host (200-card / ~1,000-node interactive page, `1280x720` RGBA):

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/browser/browser-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/browser/browser-1-light.svg"><img src="assets/browser/browser-1-light.svg" alt="AlienBrowser: 720p Full-Fidelity Paint" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/browser/browser-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/browser/browser-2-light.svg"><img src="assets/browser/browser-2-light.svg" alt="AlienBrowser: AML vs Legacy Pipeline" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/browser/browser-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/browser/browser-3-light.svg"><img src="assets/browser/browser-3-light.svg" alt="AlienBrowser: Tab Isolation Recycle" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/browser/browser-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/browser/browser-4-light.svg"><img src="assets/browser/browser-4-light.svg" alt="AlienBrowser: Sandboxed Reactive Update" width="390"></picture>
</p>

### AML-Native vs Legacy Web (Same 200-Card Interactive Page)

| Stage | AML Binary (`.amlb` v2 / `AMLP1`) | AML Text (`.aml`) | Legacy (`HTML5+CSS4+JS`) | AML Speedup |
|---|---:|---:|---:|---|
| **W1 Wire Size (raw)** | **5,748 B** (`AMLP1`: **30 B**) | 18,478 B | 20,041 B | **3.49x smaller than HTML+CSS** |
| **W1 Parse + Security Audit** | **74 us** | 389 us | 916 us | **12.4x faster** |
| **W2 200-Card Q4 Grid Layout** | **83 us** | 83 us | 72 us | `>12,000 FPS` |
| **W3a 720p Full-Fidelity Paint** | **168 us** (`5,952 FPS`) | 168 us | 117 us | **#1: Beats C11 (`229 us`), Rust (`290 us`), Bun (`1,372 us`), Node (`1,684 us`)** |
| **W3b Dirty-Tile Repaint (1/15)** | **13 us** (`76,923 FPS`) | 13 us | N/A | **#1: Beats C11 (`29 us`), Rust (`37 us`), Bun (`106 us`), Node (`211 us`) full fidelity** |
| **W3c Cold First Frame (E2E)** | **354 us** | ~660 us | 1,177 us | **3.32x faster (sub-0.36 ms cold load)** |
| **W3d `AMLP1` Live Patch + Incr Layout** | **6 us** (`19 us` E2E w/ dirty tile) | N/A | N/A | **>52,000 FPS live-patch streaming** |
| **W5 Sandboxed Reactive Update** | **155 ns** (`AMLV1`) | 155 ns | 446 ns (`JBC`) / 57 us (AST) | **#1 vs JS VMs (JBC `128x` over AST)** |

Full raw methodology and 5-engine baselines (Alien, C11 `-O3`, Rust `-O3`, Node.js V8, Bun JSC) live in [`bench/browser/README.md`](../bench/browser/README.md).

---

## Dual-Serve with AlienWeb & AlienMVC

`lib/exp/web/aml.aln` provides content negotiation (`Accept: application/vnd.alien.aml+bin, application/vnd.alien.aml, text/html`) so an **AlienWeb** or **AlienMVC** server serves `.amlb` / `.aml` to AlienBrowser clients and safe SSR HTML5 to standard browsers from a single handler:

```lisp
(import exp.web.aml :as waml)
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

### 1. Zero-Server `wasm32-web` Interactive Canvas Browser (Full + Slim Core)
- **Full Playground (`examples/alien_browser/browser_wasm.aln`):** exports **15 functions** (core audit, PNG/RGBA render, HTML5/Safe Reader, URL audit, AlienOS topology, interactive click + dirty-tile heatmap, zero-cap PDF viewer, ARIA A11y tree + WCAG contrast, Find-in-Page, CSP3 audit, Multi-Tab `BrowserShell`, `AMLP1` live patch, and Partitioned Storage `ALST1` round-trip).
- **Opt-In Slim Core (`examples/alien_browser/browser_wasm_slim.aln`):** **`1.04 MB` raw (`410 KB` gz, `2.45x` smaller!)** shipping strictly the pure AML + `.amlb` v2 + `AMLP1` + incremental layout + RGBA paint + A11y + Find + CSP3 core with zero Legacy HTML5/CSS4/JS/PDF/SVG bloat. See [`examples/alien_browser/README.md`](../examples/alien_browser/README.md) for build & browser launch commands.

### 2. Native CLI, Multi-Tab Shell, `AMLP1` Streaming & AlienTouch Bridge
- **CLI Renderer (`examples/alien_browser/browser_cli.aln`)**: audit, render `.aml`/`.amlb`/HTML5/PDF to PNG, dump ARIA Accessibility Tree (`--a11y-dump`), run Find-in-Page (`--find QUERY`), extract zero-cap Reader Mode (`--reader`), switch themes (`--theme dark|light`), and verify partitioned caching (`--cache`).
- **Live Protocol & Shell Demos**: `h2_pool_demo.aln` (HTTP/2 + site-partitioned pooling), `h3_ws_demo.aln` (HTTP/3 QUIC + WS + CSP3), `amlp1_live_demo.aln` (live WebSocket `AMLP1` binary patch streaming + escalation denial), `multi_tab_shell_demo.aln` (3-tab `BrowserShell` + AlienOS `DRAIN_SLOT` + `exp.os_vfs` persistence), `touch_browser_demo.aln` (`exp.touch.ui/VNode` bridge), and `os_app_browser.aln` (20-domain AlienOS Tier-1 app).

---

## Verification & Quality Gates

Run the complete **14-gate** AlienBrowser verification suite (**167** public Lean 4 `0 sorry` proofs, **247/247** security assertions, **2,000,000**-trial differential fuzzing, **20-page** offline corpus, **15-export** Full + **1.04 MB** Slim Wasm32 E2E, AlienTouch + AlienOS + Multi-Tab Shell/VFS E2E, and `--acr` live HTTP/1.1 + HTTP/2 + HTTP/3 QUIC + WS `AMLP1` E2E):

```bash
./build/alien-run --lib-dir lib tests/browser/run_browser_tests.aln
```

Further reading:
- [AlienBrowser Architecture Specification](ALIEN-BROWSER-DESIGN.md)
- [Benchmark Methodology & 5-Engine Baselines](../bench/browser/README.md)
- [Interactive Wasm32 & CLI Examples](../examples/alien_browser/README.md)
