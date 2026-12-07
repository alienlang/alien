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
| **AML (`.amlb` v2) & Legacy** | `aml_ast.aln`, `aml_sexp.aln`, `aml_parse.aln`, `aml_bin_enc.aln`, `aml_bin.aln`, `aml_style.aln`, `css_parse.aln`, `legacy_html.aln` | Canonical `.amlb` v1/v2 binary slab (LEB128 varint DFS nodes: 6.1x smaller than v1, 3.5x smaller than HTML+CSS; CRC-32 before decode), XSS-sanitized HTML5 lowering, `prefers-color-scheme` dark/light tokens |
| **Sandboxed Execution** | `aml_vm.aln`, `js_vm.aln`, `js_compile.aln`, `wasm_plugin.aln` | O(N) linear-time static bytecode verifier (blocks diamond-CFG DoS), transactional `AMLV1` rollback on trap, flat-register `JBC` JS compiler with verified `OP-LOOP-ADD1` loop fusion (`154x` over AST), `CAP_WASM` zero-import sandbox |
| **Layout, Paint, A11y & Media** | `layout.aln`, `paint.aln`, `paint_band.aln`, `glyph_atlas.aln`, `a11y.aln`, `reader.aln`, `widgets.aln`, `render_rich.aln`, `touch_bridge.aln`, `decode.aln`, `pdf_view.aln` | Deterministic Q4 Flexbox/Grid, single-pass zero-overdraw span-strip band compositor (`#1` vs C11 `-O3` & Rust `-O3`), `256x256` `TileGrid` dirty-tile repaint (`13 us`), ARIA Accessibility Tree + keyboard focus stepper + WCAG 2.1 contrast, O(N) Find-in-Page + Reader Mode, TrueType `GlyphAtlas`, inline `<svg>` + bounded `Canvas2D` + tables/z-index, AML <-> AlienTouch `VNode` bridge, zero-cap PDF viewer |
| **Session, Cache & Network** | `session.aln`, `subresource.aln`, `net.aln`, `net_cache.aln`, `net_live.aln`, `bipc.aln`, `os_browser.aln` | Origin-partitioned HTTP Cache (`ETag`/`304`, `Vary: Accept`), strict First-Party Cookie Jar (zero 3P cookies, `__Host-`/`__Secure-`), HTTP/2 (`acr_h2`) + HTTP/3 QUIC (`acr_h3`) + site-partitioned `acr_http_pool`, O(N) SSE + fail-closed WS, 20-domain AlienOS `DRAIN_SLOT` tab isolation |

All 35 core browser modules compile strictly under `--caps none` (34 under `--caps none --strict-types`, plus `os_browser.aln` over `exp.os_ref`) with zero `!dyn` dynamic closures. Only `net_live.aln` (and the `--acr` demos) opt into live network capabilities, consuming `acr_http`, `acr_h2`, `acr_h3`, `acr_http_pool`, `acr_ws`, and `acr_tls` strictly read-only.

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

| Stage | AML Binary (`.amlb` v2) | AML Text (`.aml`) | Legacy (`HTML5+CSS4+JS`) | AML Speedup |
|---|---:|---:|---:|---|
| **W1 Wire Size (raw)** | **5,748 B** | 18,478 B | 20,041 B | **3.49x smaller than HTML+CSS** |
| **W1 Parse + Security Audit** | **85 us** | 387 us | 902 us | **10.6x faster** |
| **W2 200-Card Q4 Grid Layout** | **86 us** | 86 us | 69 us | `>11,600 FPS` |
| **W3a 720p Full-Fidelity Paint** | **165 us** (`6,061 FPS`) | 165 us | 110 us | **#1: Beats C11 (`214 us`), Rust (`264 us`), Bun (`938 us`), Node (`1,384 us`)** |
| **W3b Dirty-Tile Repaint (1/15)** | **13 us** (`76,923 FPS`) | 13 us | N/A | **#1: Beats C11 (`29 us`), Rust (`34 us`), Bun (`103 us`), Node (`167 us`) full fidelity** |
| **W3c Cold First Frame (E2E)** | **377 us** | ~650 us | 1,130 us | **3.00x faster (sub-0.38 ms cold load)** |
| **W5 Sandboxed Reactive Update** | **151 ns** (`AMLV1`) | 151 ns | 377 ns (`JBC`) / 58 us (AST) | **#1 vs JS VMs (JBC `154x` over AST)** |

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

### 1. Zero-Server `wasm32-web` Interactive Canvas Browser
`examples/alien_browser/browser_wasm.aln` exports 12 functions (core audit, PNG/RGBA render, HTML5/Safe Reader, URL audit, AlienOS topology, interactive click + dirty-tile heatmap, zero-cap PDF viewer, live ARIA A11y tree + WCAG contrast, O(N) Find-in-Page, and CSP Level 3 audit). See [`examples/alien_browser/README.md`](../examples/alien_browser/README.md) for build & browser launch commands.

### 2. Native CLI, AlienTouch Bridge & AlienOS Tier-1 App
- **CLI Renderer (`examples/alien_browser/browser_cli.aln`)**: audit, render `.aml`/`.amlb`/HTML5/PDF to PNG, dump ARIA Accessibility Tree (`--a11y-dump`), run Find-in-Page (`--find QUERY`), extract zero-cap Reader Mode (`--reader`), switch themes (`--theme dark|light`), and verify partitioned caching (`--cache`). For live HTTP/2 + site-partitioned pooling and live HTTP/3 QUIC + WebSocket + CSP3, see `examples/alien_browser/h2_pool_demo.aln` and `examples/alien_browser/h3_ws_demo.aln`.
- **AlienTouch & AlienOS Demos**: `examples/alien_browser/touch_browser_demo.aln` compiles verified reactive AML directly into `exp.touch.ui/VNode` trees, and `examples/alien_browser/os_app_browser.aln` compiles strictly under `--caps none` across 20 isolated AlienOS domains.

---

## Verification & Quality Gates

Run the complete 12-gate AlienBrowser verification suite (132 public Lean 4 `0 sorry` proofs, 217/217 security assertions, 1,500,000-trial differential fuzzing, 12-export Wasm32 E2E, AlienTouch + AlienOS E2E, and `--acr` live HTTP/1.1 + HTTP/2 + HTTP/3 QUIC + WebSocket E2E):

```bash
./build/alien-run --lib-dir lib tests/browser/run_browser_tests.aln
```

Further reading:
- [AlienBrowser Architecture Specification](ALIEN-BROWSER-DESIGN.md)
- [Benchmark Methodology & 5-Engine Baselines](../bench/browser/README.md)
- [Interactive Wasm32 & CLI Examples](../examples/alien_browser/README.md)
