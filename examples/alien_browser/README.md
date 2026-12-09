<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/alien-browser-icon-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="../../docs/assets/alien-browser-icon.svg">
    <img src="../../docs/assets/alien-browser-icon.svg" alt="AlienBrowser icon" width="44">
  </picture>
</p>

# AlienBrowser Examples

Runnable examples demonstrating **AlienBrowser**: the live zero-import Retina HiDPI WebAssembly browser, native CLI, live `--acr` pinned TLS 1.3 / HTTP/2 / HTTP/3 QUIC / WebSocket demos, `AMLP1` live DOM patching, multi-tab AlienOS `BrowserShell`, AlienMVC dual-serve, and bidirectional AlienTouch UI.

## 2. Live Interactive WebAssembly Browser Playground (`web/` + `browser_wasm.aln`)

Try it live at **[https://alienlang.github.io/alien/browser/](https://alienlang.github.io/alien/browser/)**!
Compiled to `wasm32-web` with **0 Wasm imports** (Lean Split Live Web `3.29 MiB` raw / `1.28 MiB` gz9, `-39.6%` gz smaller than Full with 0 cold media fetches, + Lazy On-Demand Media `2.15 MiB` raw / `876 KiB` gz9 for PNG/JPEG/GIF/WebP/BMP/SVG + PDF + FLAC/WAV + Zstd, or Unified Full `5.40 MiB` raw / `2.12 MiB` gz9 with **43 C-ABI exports**; iOS Simulator Mobile Safari localhost smoke run serving `examples/alien_browser/web/` on `http://127.0.0.1` with `?v=12.0`: `17 ms` warm / `129 ms` cold Wasm32 boot and `27 ms` render):
- **Real URL loading & forgiving HTML5/CSS4/JS-DOM engine (`browser.web_engine`):** Enter real `https://` URLs (`example.com`, `info.cern.ch`, `lite.cnn.com`, `text.npr.org`, `en.wikipedia.org/wiki/...`) or `aml://home`, with `sec_url` SSRF auditing, sleek top loading progress indicator, clickable links with hover preview, smooth wheel/touch scroll, and graceful ignore of unknown tags/CSS/ES2024 syntax.
- **Crisp Retina HiDPI TrueType typography:** Pure-Alien `lib/ttf.aln` + `browser.glyph_atlas` rendering SIL OFL 1.1 subsetted `sans.ttf`, `bold.ttf`, and `mono.ttf` (`51 KiB` gz total) at exact `devicePixelRatio` physical pixels (`8.3 ms` 1600x1000 scroll repaint).
- **Live Markup (`</>`) & DevTools (`⚙`) drawers:** Edit HTML, CSS, JS, or AML live with immediate keystroke rerendering, plus read-only DevTools security/DOM inspection (**444** Lean 4 `0 sorry` proofs, **731/731** security assertions, **7.0M** fuzz trials, **66/66** offline corpus pages).

```sh
# 1. Lean Split Live Web + Lazy Media (recommended for web/mobile cold start; 0 Wasm imports each)
build/alien --target wasm32-web -O2 --wasm-strip --lib-dir lib \
  --file examples/alien_browser/browser_wasm_web.aln \
  --out-obj examples/alien_browser/web/alien_browser_web.wasm
build/alien --target wasm32-web -O2 --wasm-strip --lib-dir lib \
  --file examples/alien_browser/browser_wasm_media.aln \
  --out-obj examples/alien_browser/web/alien_browser_media.wasm

# 2. Unified Full Playground (all 43 C-ABI exports in one zero-import module)
build/alien --target wasm32-web -O2 --wasm-strip --lib-dir lib \
  --file examples/alien_browser/browser_wasm.aln \
  --out-obj examples/alien_browser/web/alien_browser.wasm

python3 -m http.server 8088 --directory examples/alien_browser/web
# Open http://localhost:8088/
```

Two additional stripped zero-import Wasm32 profiles are also provided:
- **Slim AML+Paint (`browser_wasm_slim.aln`):** `1.04 MiB` raw (`422 KiB` gz9), 3 exports.
- **Ultra-Slim Binary AML & Security Core (`browser_wasm_core.aln`):** `535 KiB` raw (`221 KiB` gz9, `9.8x` gz / `10.3x` raw smaller than Full), 4 exports.

## 1. Native CLI (`browser_cli.aln`)

```sh
build/alien --lib-dir lib -O2 --file examples/alien_browser/browser_cli.aln --bin /tmp/ab_cli
/tmp/ab_cli --call main
```

## 3. Live Networking, TLS 1.3, HTTP/2, HTTP/3 QUIC, WebSocket & `AMLP1` Demos (`--acr`)

- `examples/alien_browser/dual_serve_demo.aln` -- Loopback AlienWeb dual-serve (`.amlb` / `SafeHtml` + DNS-rebind IP pinning)
- `examples/alien_browser/mvc_browser_demo.aln` -- AlienMVC + AlienWeb + partitioned cache + 1P cookies + SSE
- `examples/alien_browser/h2_pool_demo.aln` -- Live HTTP/2 (`acr_h2`) + site-partitioned pool (`acr_http_pool`)
- `examples/alien_browser/h3_ws_demo.aln` -- Live HTTP/3 QUIC (`acr_h3`) + WebSocket + CSP3 + download quarantine
- `examples/alien_browser/https_cors_sri_demo.aln` -- Live pinned TLS 1.3 pool + zip-bomb + W3C SRI + CORS/CORP + ETag/304
- `examples/alien_browser/amlp1_live_demo.aln` -- Live `30 B` `AMLP1` binary DOM/state patch streaming
- `examples/alien_browser/v8_e2e_demo.aln` -- Live HTTP/3 QUIC + forgiving HTML/CSS/JS + HiDPI TrueType + 2D CSS Grid + `devtools` + zero-import Wasm32 byte-slice sandbox

## 4. AlienOS Multi-Tab Shell & Bidirectional AlienTouch Demos

- `examples/alien_browser/multi_tab_shell_demo.aln` -- 8-slot `BrowserShell` + `DRAIN_SLOT` crash isolation + `ALST1` VFS
- `examples/alien_browser/os_app_browser.aln` & `examples/alien_browser/os_shell_browser_demo.aln` -- Tier-1 AlienOS pure browser app
- `examples/alien_browser/touch_browser_demo.aln` -- Bidirectional `AML <-> AlienTouch` UI bridge + 2D CSS Grid lowering

Run all **17 unified verification gates**:

```sh
./build/alien-run --lib-dir lib tests/browser/run_browser_tests.aln
```
