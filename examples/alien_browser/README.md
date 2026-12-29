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
Compiled to `wasm32-web` with **0 Wasm imports** (universal `--wasm-strip --wasm-compact --wasm-no-eh --wasm-no-tail-call`):
- [Recorded Wasm sizes](../../bench/browser/results.json), gzip level 9, excluding fonts and demo content:
  - Lean Web (`alien_browser_web.wasm`): `308.3 KiB` (`690.0 KiB` raw).
  - Cold shell logic (`alien_browser_shell.wasm`, loaded beside Lean Web): `94.7 KiB` (`237.5 KiB` raw), measured separately (`403.0 KiB` combined cold Wasm32). Pages,
    chrome views, tab/history/omnibox/find/drawer/form/subresource state machines, routing, geometry and planning run here, so a deployment without this file cannot boot.
  - Separate image decoder (`alien_browser_imgdec.wasm`, 64 MiB sandbox): `274.5 KiB`.
  - Lazy JS worker (`alien_browser_js.wasm`): `274.7 KiB`.
  - Lazy media and tools (`alien_browser_media.wasm`): `517.5 KiB`.
  - Unified full build (`alien_browser.wasm`): `1,069.7 KiB`.
- **Real URL loading & forgiving HTML5/CSS4/JS-DOM engine (`browser.web_engine`):** Enter real `https://` URLs (`example.com`, `info.cern.ch`, `lite.cnn.com`, `text.npr.org`, `en.wikipedia.org/wiki/...`) or `aml://home`, with `sec_url` SSRF auditing, sleek top loading progress indicator, clickable links with hover preview, smooth wheel/touch scroll, and graceful ignore of unknown tags/CSS/ES2024 syntax.
- **Crisp Retina HiDPI TrueType typography:** Pure-Alien `lib/graphics_mods/ttf.aln` + `browser.glyph_atlas` rendering SIL OFL 1.1 subsetted `sans.ttf`, `bold.ttf`, and `mono.ttf` (`51 KiB` gz total) at exact `devicePixelRatio` physical pixels (`8.3 ms` 1600x1000 scroll repaint), plus opt-in slot 3 fallback chaining via `ttf/ttf-with-fallback`.
- **Live Markup (`</>`) & DevTools (`⚙`) drawers:** Edit HTML, CSS, JS, or AML live with immediate keystroke rerendering, plus read-only DevTools security/DOM inspection (**850** public / **871** total Lean 4.36.0 `0 sorry` proofs, **1,729/1,729** security assertions, **25.0M** fuzz trials, **180** offline corpus pages covering authored fixtures and real-world layouts, **285/285** Gate 25 WPT/html5lib/Acid2/layout-snapshot checks).

```sh
# 1. Lean 4-Tier Split Live Web + Shell Logic + 64 MiB ImgDec Sandbox + Lazy JS + Lazy Media (recommended for web/mobile cold start; 0 Wasm imports each)
build/alien --target wasm32-web -O1 --wasm-strip --wasm-compact --wasm-no-eh --wasm-no-tail-call --lib-dir lib \
  --file examples/alien_browser/browser_wasm_web.aln \
  --out-obj examples/alien_browser/web/alien_browser_web.wasm
build/alien --target wasm32-web -O1 --wasm-strip --wasm-compact --wasm-no-eh --wasm-no-tail-call --lib-dir lib \
  --file examples/alien_browser/browser_wasm_shell.aln \
  --out-obj examples/alien_browser/web/alien_browser_shell.wasm
build/alien --target wasm32-web -O1 --wasm-strip --wasm-compact --wasm-no-eh --wasm-no-tail-call --wasm-max-pages 1024 --lib-dir lib \
  --file examples/alien_browser/browser_wasm_imgdec.aln \
  --out-obj examples/alien_browser/web/alien_browser_imgdec.wasm
build/alien --target wasm32-web -O1 --wasm-strip --wasm-compact --gc-size 4194304 --wasm-no-eh --wasm-no-tail-call --lib-dir lib \
  --file examples/alien_browser/browser_wasm_js.aln \
  --out-obj examples/alien_browser/web/alien_browser_js.wasm
build/alien --target wasm32-web -O1 --wasm-strip --wasm-compact --wasm-no-eh --wasm-no-tail-call --lib-dir lib \
  --file examples/alien_browser/browser_wasm_media.aln \
  --out-obj examples/alien_browser/web/alien_browser_media.wasm

# 2. Unified Full Playground (66 Wasm fn exports (+ memory): 50 browser_* C-ABI + 16 runtime functions, plus memory in one zero-import module)
build/alien --target wasm32-web -O1 --wasm-strip --wasm-compact --gc-size 4194304 --wasm-no-eh --wasm-no-tail-call --lib-dir lib \
  --file examples/alien_browser/browser_wasm.aln \
  --out-obj examples/alien_browser/web/alien_browser.wasm

python3 -m http.server 8088 --directory examples/alien_browser/web
# Open http://localhost:8088/
```

Two additional stripped zero-import Wasm32 profiles are also provided (8 modules total):
- **Slim AML+Paint (`browser_wasm_slim.aln`):** `356.1 KiB` raw (`144.9 KiB` gz9).
- **Ultra-Slim Binary AML & Security Core (`browser_wasm_core.aln`):** `180.7 KiB` raw (`73.2 KiB` gz9, `14.4x` gz / `15.1x` raw smaller than Full).

Native mobile AOT (`examples/alien_browser/mobile/`, `--release --aot-only --a11y-strict`, `lint-a11y = 0`, shared `web_v17` AOT engine in [`smoke_v17.aln`](mobile/smoke_v17.aln)): direct iOS `arm64` Mach-O `ios-arm64.o` `37,454 B` (`14,390 B` gz9, `-19.4%` raw / `-21.9%` gz9 vs `46,464 B` / `18,417 B` gz9 Apple Clang `-O2`), Android `AArch64` `android-arm64.o` `43,320 B` (`14,913 B` gz9), Wasm32 AOT `app.aot.wasm` `14,386 B` (`6,306 B` gz9), `app.ambc` `11,659 B` (`5,740 B` gz9), `app.c` `179,571 B` (`17,750 B` gz9).

## 1. Native CLI (`browser_cli.aln`)

```sh
build/alien --lib-dir lib --lib-dir examples/alien_browser -O2 --file examples/alien_browser/browser_cli.aln --bin /tmp/ab_cli
/tmp/ab_cli --call main
/tmp/ab_cli --call main -- --file page.html --allow-tier2-preview --a11y-dump
```

HTML needs `--allow-tier2-preview`. The preview fetches nothing, runs no JavaScript, and removes image references and links that are not HTTPS.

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

Run all **25 unified verification gates**:

```sh
./build/alien-run --lib-dir lib tests/browser/run_browser_tests.aln
```

## 5. Read-Only MCP Server (`browser_mcp.aln`)

```sh
build/alien --lib-dir lib --lib-dir examples/alien_browser -O2 --strict-types --caps io,fs-ro,try --file examples/alien_browser/browser_mcp.aln --bin /tmp/ab_mcp
/tmp/ab_mcp --root /path/to/documents
```

The server speaks MCP 2026-07-28 and 2025-11-25. It reads JSON-RPC lines from stdin and offers `browser_render`, `browser_a11y`, `browser_reader`, `browser_find` and `browser_devtools`. It opens only files inside `--root`, writes no files and uses no network. A tool takes HTML only with `allowTier2Preview: true`. The path checks do not protect against another process that swaps files at the same time.
