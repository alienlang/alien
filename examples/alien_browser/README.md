<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/alien-browser-icon-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="../../docs/assets/alien-browser-icon.svg">
    <img src="../../docs/assets/alien-browser-icon.svg" alt="AlienBrowser icon" width="44">
  </picture>
</p>

# AlienBrowser Examples

Runnable examples demonstrating **AlienBrowser V3** (native CLI, interactive zero-server `wasm32-web` Canvas Playground + Dirty-Tile Heatmap, live `--acr` AlienWeb & AlienMVC dual-serve with origin-partitioned HTTP cache/cookies/SSE, and Tier-1 AlienOS user-space app).

## 1. Native CLI (`browser_cli.aln`)

Audits `.aml`, `.amlb`, or legacy HTML documents and renders deterministic RGBA/PNG frames:

```sh
build/alien --lib-dir lib -O2 --file examples/alien_browser/browser_cli.aln --bin /tmp/ab_cli
/tmp/ab_cli --call main
```

## 2. Live Interactive WebAssembly Browser Playground (`web/` + `browser_wasm.aln`)

Zero-server browser-in-a-browser powered by **9 Wasm exports** (`browser_audit_aml_json`, `browser_render_aml_png`, `browser_render_aml_rgba`, `browser_render_html_png`, `browser_audit_url_json`, `browser_os_status_json`, `browser_interactive_click_json`, `browser_interactive_render_rgba`, `browser_render_pdf_png`):
- Live `<canvas>` clicks dispatched through `HitIndex` -> transactional `AMLV1` bytecode -> exact `256x256` **Dirty-Tile Heatmap overlay**
- Back/Forward history, mouse-wheel scroll, Dark/Light `prefers-color-scheme` toggle, Safe Reader Mode (Tier 0), zero-cap PDF viewer, and live 20-domain AlienOS capability inspector (`74` Lean 4 `0 sorry` proofs).

```sh
build/alien --target wasm32-web -O2 --lib-dir lib \
  --file examples/alien_browser/browser_wasm.aln \
  --out-obj examples/alien_browser/web/alien_browser.wasm
python3 -m http.server 8088 --directory examples/alien_browser/web
# Open http://localhost:8088/
```

## 3. Live Dual-Serve HTTP/1.1 + DNS-Rebind IP-Pinned Transport (`dual_serve_demo.aln`)

Boots a loopback `acr_http` + `exp.web.aml` server serving both `.amlb` v1 and legacy `SafeHtml` over `Vary: Accept`, verifying 302 redirect validation, IP pinning, and hardened loopback SSRF blocking:

```sh
build/alien --acr --lib-dir lib -O2 --file examples/alien_browser/dual_serve_demo.aln --bin /tmp/ab_dual
/tmp/ab_dual --call main
```

## 4. Live AlienMVC + AlienWeb + Partitioned Cache + 1P Cookies + SSE (`mvc_browser_demo.aln`)

Demonstrates an interactive AlienMVC-rendered AML/HTML dual-serve app over loopback HTTP with `ETag`, `Cache-Control: max-age=60`, first-party `Set-Cookie`, origin-partitioned 0-RTT cache hit vs cross-origin miss, capability-gated SSE (`CAP_NET_SSE`), and live `AMLV1` handler execution:

```sh
build/alien --acr --lib-dir lib -O2 --file examples/alien_browser/mvc_browser_demo.aln --bin /tmp/ab_mvc
/tmp/ab_mvc --call main
```

## 5. Tier-1 AlienOS User-Space App (`os_app_browser.aln`)

100% pure (`--caps none`) AlienOS browser app written strictly against `exp.os` and compatible with Alien Touch (`exp.touch`) layout conventions, proving attenuated read-only `DirCap` auditing, `.amlb` encoding, and write/`../` traversal denial on `exp.os_host`:

```sh
build/alien --lib-dir lib --caps none --strict-types --file examples/alien_browser/os_app_browser.aln --bin /tmp/ab_os_app
```
