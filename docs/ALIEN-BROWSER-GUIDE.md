# AlienBrowser User Guide

**AlienBrowser** (`lib/exp/browser/`) is a pure-Alien, capability-isolated web & AML browser engine designed for **AlienOS** (`lib/exp/os*.aln`), native CLI/desktop hosts, and zero-server `wasm32-web` embedding.

It runs **two document tiers** over one shared, formally verified security core (`verify_sec.aln` + `verify_sec_theorems.lean`):

1. **Tier 1 (AML-Native, primary):** S-expression **Alien Markup Language** (`.aml` text and `.amlb` binary slab) with explicit capability manifests (`(caps none)` by default), deterministic Q4 (`1/16 px`) Flexbox/Grid layout, and a bounded, non-Turing-complete transactional reactive VM (`AMLV1`).
2. **Tier 2 (Bounded Legacy Web):** Fail-closed WHATWG HTML5 (`exp.html5`), CSS Selectors Level 4 (`exp.css_selector`), and a fuel-metered Legacy JS engine compiled to flat-register `JBC` bytecode (`js_compile.aln`) with transparent AST fallback (`js_vm.aln`). Legacy pages are automatically lowered to the exact same `AmlDoc` AST, audited, laid out, and painted through the same capability-enforced compositor.

---

## Architecture & Security Invariants

| Layer | Pure Modules (`--caps none --strict-types`) | Formal & Runtime Guarantees |
|---|---|---|
| **URL, Origin & Audit** | `verify_sec.aln`, `sec_url.aln`, `sec_validate.aln`, `limits.aln` | Fail-closed URL/origin parser, IPv4/IPv6 SSRF + DNS-rebind IP pinning, mixed-content denial, zero ambient authority (`(caps none)` = zero network, zero cookies, zero storage) |
| **AML & Legacy Frontends** | `aml_ast.aln`, `aml_sexp.aln`, `aml_parse.aln`, `aml_bin_enc.aln`, `aml_bin.aln`, `aml_style.aln`, `css_parse.aln`, `legacy_html.aln` | Canonical `.amlb` binary slab (CRC-32 before decode, O(N) tree/prop partitions), XSS-sanitized HTML5 lowering, `prefers-color-scheme` dark/light tokens |
| **Sandboxed Execution** | `aml_vm.aln`, `js_vm.aln`, `js_compile.aln`, `wasm_plugin.aln` | O(N) linear-time static bytecode verifier (blocks diamond-CFG DoS), transactional `AMLV1` rollback on trap, flat-register `JBC` JS compiler (30x over AST), `CAP_WASM` zero-host-import sandbox |
| **Layout, Paint & Media** | `layout.aln`, `paint.aln`, `glyph_atlas.aln`, `widgets.aln`, `render_rich.aln`, `touch_bridge.aln`, `decode.aln`, `pdf_view.aln` | Deterministic Q4 Flexbox/Grid, `256x256` dirty-tile hashes + spatial `TileGrid` buckets, anti-aliased TrueType `GlyphAtlas` (`exp.ttf`), inline `<svg>` + bounded `Canvas2D` + inline runs/tables/z-index, AML <-> AlienTouch `VNode` bridge, native form widgets + one-shot `CAP_CLIPBOARD_W`, zero-cap `exp.pdf` viewer |
| **Session, Cache & Network** | `session.aln`, `subresource.aln`, `net.aln`, `net_cache.aln`, `net_live.aln`, `bipc.aln`, `os_browser.aln` | Origin-partitioned HTTP Cache (`ETag`/`304`, `Vary: Accept`), strict First-Party Cookie Jar (zero 3P cookies, `__Host-`/`__Secure-`), HTTP/2 (`acr_h2`) + HTTP/3 (`acr_h3`) + site-partitioned `acr_http_pool`, O(N) SSE + fail-closed WS, 20-domain AlienOS `DRAIN_SLOT` tab isolation |

All 31 core browser modules compile strictly under `--caps none` (30 under `--caps none --strict-types`, plus `os_browser.aln` over `exp.os_ref`) with zero `!dyn` dynamic closures. Only `net_live.aln` (and the `--acr` demos) opt into live network capabilities, consuming `acr_http`, `acr_h2`, `acr_h3`, `acr_http_pool`, `acr_ws`, and `acr_tls` strictly read-only.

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

| Stage | AML Binary (`.amlb`) | AML Text (`.aml`) | Legacy (`HTML5+CSS4+JS`) | AML Speedup |
|---|---:|---:|---:|---|
| **W1 Parse + Security Audit** | **118 us** | 365 us | 932 us | **7.9x faster** |
| **W2 200-Card Q4 Grid Layout** | **83 us** | 83 us | 70 us | `>12,000 FPS` |
| **W3a 720p Full-Fidelity Paint** | **268 us** (`3,731 FPS`) | 268 us | 149 us | Beats Rust `-O3` (`276 us`), 4.5x Node V8, 3.4x Bun JSC |
| **W3b Dirty-Tile Repaint (1/15)** | **24 us** (`41,667 FPS`) | 24 us | N/A | Beats Node (`36 us`) & Bun (`26 us`) |
| **W3c Cold First Frame (E2E)** | **536 us** | ~850 us | 1,207 us | **2.25x faster (sub-0.55 ms cold load)** |
| **W5 Sandboxed Reactive Update** | **148 ns** (`AMLV1`) | 148 ns | 1,900 ns (`JBC`) / 56 us (AST) | **12.8x over JBC, 378x over AST** |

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
`examples/alien_browser/browser_wasm.aln` exports 9 functions (`browser_audit_json`, `browser_render_aml_png`, `browser_render_legacy_png`, `browser_render_aml_rgba`, `browser_hit_test_json`, `browser_click_aml_png`, `browser_interactive_click_json`, `browser_interactive_render_rgba`, `browser_render_pdf_png`). See [`examples/alien_browser/README.md`](../examples/alien_browser/README.md) for build & browser launch commands.

### 2. Native CLI & AlienOS Tier-1 App
- **CLI Renderer (`examples/alien_browser/browser_cli.aln`)**: audit, render `.aml`/`.amlb`/HTML5/PDF to PNG, inspect capability tiers, switch themes, and verify partitioned caching (`--file`, `--mode`, `--theme dark|light`, `--dump-png`, `--dump-metrics`, `--cache`). For live HTTP/2 + site-partitioned pooling, see `examples/alien_browser/h2_pool_demo.aln`.
- **AlienOS Tier-1 App (`examples/alien_browser/os_app_browser.aln`)**: compiles strictly under `--caps none`, opens AML documents via attenuated read-only `DirCap`, and renders across 20 isolated AlienOS domains.

---

## Verification & Quality Gates

Run the complete AlienBrowser verification suite (Lean 4 proofs, security assertions, 1,000,000-trial differential fuzzing, Wasm32 E2E, and `--acr` live dual-serve E2E):

```bash
./build/alien-run --lib-dir lib tests/browser/run_browser_tests.aln
```

Further reading:
- [AlienBrowser Architecture Specification](ALIEN-BROWSER-DESIGN.md)
- [Benchmark Methodology & 5-Engine Baselines](../bench/browser/README.md)
- [Interactive Wasm32 & CLI Examples](../examples/alien_browser/README.md)
