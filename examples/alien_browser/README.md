<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/alien-browser-icon-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="../../docs/assets/alien-browser-icon.svg">
    <img src="../../docs/assets/alien-browser-icon.svg" alt="AlienBrowser icon" width="44">
  </picture>
</p>

# AlienBrowser Examples

Pure-Alien demonstrations of **AlienBrowser on AlienOS** (`docs/ALIEN-BROWSER-DESIGN.md`):

- `browser_cli.aln` - Headless native showcase: parses `.aml`, runs 4-gate security audit + canonical `.amlb` encoding + PNG rendering, and upgrades hostile legacy HTML to Tier 0 `PURE_STATIC` via Safe Reader Mode.
- `dual_serve_demo.aln` - Live loopback `--acr` AlienWeb dual-serve showcase: runs an `acr_http` server using `lib/exp/web/aml.aln` (`web-negotiate-aml` + `Vary: Accept`) and fetches via `lib/exp/browser/net_live.aln` with DNS-rebind IP pinning, 302 redirect validation, and `.amlb` vs `SafeHtml` negotiation.
- `browser_wasm.aln` + `web/` (`index.html`, `browser_demo.css`, `browser_demo.mjs`) - Interactive zero-server `wasm32-web` HTML5 Canvas Playground + live Security Inspector with 6 Wasm exports (`.aml` audit, PNG & 640x360 RGBA render, Legacy HTML5+CSS4 / Safe Reader Mode render, URL SSRF/IPv6/Punycode audit, and live 20-domain AlienOS boot + `DRAIN_SLOT` recycle).
- `os_app_browser.aln` - Pure Tier-1 AlienOS user-space app (`app-browser`, `--caps none`, written against `exp.os`) demonstrating attenuated read-only `DirCap` AML auditing with RO write and `../` traversal denial.

## Run

```sh
# 1. Unified 7-gate verification (12 verify-native + 44 Lean 4 0-sorry proofs + 120 security assertions + 100k fuzz + Wasm + live dual-serve)
./build/alien-run --lib-dir lib tests/browser/run_browser_tests.aln

# 2. Headless native CLI showcase
build/alien --lib-dir lib -O2 --file examples/alien_browser/browser_cli.aln --bin /tmp/ab_cli && /tmp/ab_cli --call main

# 3. Live loopback AlienWeb Dual-Serve + DNS-rebind IP-pinned fetch
build/alien --acr --lib-dir lib -O2 --file examples/alien_browser/dual_serve_demo.aln --bin /tmp/ab_dual && /tmp/ab_dual --call main

# 4. Build interactive wasm32-web playground bundle
build/alien --target wasm32-web -O2 --lib-dir lib \
  --file examples/alien_browser/browser_wasm.aln --out-obj examples/alien_browser/web/alien_browser.wasm
```
