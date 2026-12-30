# Mobile, Embedded, Wasm32 & Interactive Demos Playbook

Read [`AGENTS.md`](../../AGENTS.md) for universal invariants and [`docs/agents/docs.md`](docs.md) for SVG rules, then follow this playbook for AlienTouch, `db_mobile`, `ml_mobile`, Mobile Media, freestanding/MCU Wasm32, iOS/Android builds, and live web/Wasm demos.

## 1. Binary Size & Consolidation Policy (Mobile & Wasm32 Lean Rule)

- **Consolidate & Reuse First:** Before adding a codec, parser, validator, storage engine, transport helper, or UI primitive, search `lib/` and reuse the shared pure module instead of writing a parallel copy; merge duplicated helpers across sibling modules whenever spotted.
- **Keep Entry Bundles Lean:** Keep heavy optional capabilities (secondary media codecs, PDF/FLAC/Zstd, vector/graph/FTS/SQL extensions, devtools, debug symbol tables) strictly opt-in or lazy-loaded off cold mobile and Wasm32 entry bundles. Mark internal helpers `def-` for dead-code elimination.
- **Measure, Trim Before Landing & Ratchet:** Whenever adding a transitive import to a mobile or Wasm32 entrypoint, measure stripped raw + gzip byte deltas and top per-module size contributors, trim unnecessary transitive dependencies **before landing**, and ratchet stripped binary sizes in subsystem benchmarks and gates. When reporting APK/IPA/Wasm32 binary sizes, report code + runtime + UI chrome/icons only (listing bundled demo media assets separately if relevant).

## 2. Lean Multi-Target & 1-Page MCU Wasm32 Flags

- **Release Size Flags ([`docs/multi-target.md`](../multi-target.md)):**
  - **Wasm32 release bundles:** `-Os`, `--wasm-strip`, `--wasm-compact`, `--wasm-no-eh` (where appropriate).
  - **Native shared-runtime libraries (iOS/Android/desktop):** `--lib --out-obj <out.o> --lib-shared-rt` paired with a separately emitted shared runtime object.
  - **AlienTouch zero-VM release bundles:** `examples/touch/touch_cli.aln build <APP.aln> --target <ios-arm64|ios-sim|android-arm64> --out <dir> --release --aot-only` for native mobile builds (use `--target wasm` without `--aot-only` for WebAssembly builds; `ios`/`android`/`web` are targets for `touch_cli.aln pack`).
- **1-Page 64 KiB MCU & Embedded Wasm32:** `--wasm-embedded` (`--wasm-no-eh --wasm-no-simd --wasm-no-tail-call --wasm-compact --wasm-strip`) does not set a page cap on its own; pass `--wasm-max-pages 1` explicitly for strict 1-page MCU builds:
  - `build/alien -Os --target wasm32-unknown-unknown --lib --out-obj <out.wasm> --wasm-minimal-abi --wasm-embedded --wasm-max-pages 1 --file <entry.aln>` (test against `bench/embedded/`).
- **Mobile & Sanitizer Verification Gates:** Keep downward-only budgets green (`*_a64`, `*_wasm32`,
  `size.ext_touch.loc`, `size.ext_db_mobile.loc`, `size.ext_ml_mobile.loc`) via
  `make check-perf-guard-quick`. Run `make test-sanitizers` (C11 `-Wall -Wextra -Werror` plus ASan/UBSan
  across `tools/bootstrap/stage0_vm.c`, AlienTouch core, `ext/ml_mobile/`, and `ext/db_mobile/core/`, with
  optional Valgrind checks on the Stage-0 and `ml_mobile` tiers), plus domain gates `make test-touch`,
  `make test-touch-kit`, `make test-touch-native-codegen`, `make test-db-mobile`, `make test-ml-mobile`,
  `make test-media`, `make verify-touch`, `make verify-touch-kit`, `make verify-db-mobile`,
  `make verify-ml-mobile`, `make verify-media`, and `make test-mt`.

## 3. Mandatory Mobile Safari on iOS Simulator Demo Verification

Whenever building, updating, or deploying any interactive web or GitHub Pages Wasm32 demo (`/os/`, `/desktop/`, `/db/`, `/browser/`, `/games/`, `/audio/`, `/touch/`, `/play/`, or any standalone HTML/Wasm32 demo):

- **Run Live Mobile Safari in iOS Simulator** (`xcrun simctl boot <device>`, `xcrun simctl openurl booted <http-or-https-url>`, `xcrun simctl io booted screenshot <file>` on macOS/Apple Silicon) over HTTP(S) before declaring it ready.
- **Verify Three Things Visually & Functionally:**
  1. **Clean boot & Wasm/JS load over HTTP(S):** Zero blank screens, uncaught runtime exceptions, Wasm instantiation failures, or broken asset fetches (verify WebKit/Mobile Safari behaviors: `SharedArrayBuffer`/COOP fallbacks, `viewport` meta scaling, `100dvh` safe-area layout, touch event handling).
  2. **Responsive portrait phone layout:** Visually inspect captured screenshots for zero horizontal page overflow, zero clipped/overlapping controls, readable font sizes, and usable touch targets.
  3. **Real interactive flow:** Trigger and verify at least one live tap/command/state transition visibly on screen, not just static initial HTML.
- **Honest `[SKIP]` Without Simulator:** If no macOS/iOS Simulator runtime is reachable on the host/CI, never claim Mobile Safari passed; report `[SKIP]` with the missing runtime reason and still pass all local Node/Chromium/Wasm E2E tests.

## 4. Mobile Iteration GIFs, Showcase GIFs & Mobile-Readable SVGs

- **Mandatory Re-Render & Artifact Publish on Every Mobile Capture Update:** Whenever mobile perf
  optimizations land, `bench/touch/*` benchmarks update, or new AlienTouch iteration GIFs are rendered,
  ALWAYS: (1) re-capture live Android 15 / iOS Simulator timings & screenshots (`AM_PROFILE_UI_V1` with live
  `AM_EV_PINCH` zoom, updating `bench/touch/iteration_timings_{ios,android}.json`), (2) re-render ALL THREE
  published GIFs (`touch-iteration-ios.gif`, `touch-iteration-android.gif`, and stacked
  `touch-iteration-combined.gif`, which live on the non-latest
  [`docs-assets`](https://github.com/alienlang/alien/releases/tag/docs-assets) release rather than in the git
  tree) via `./bench/touch/render_iteration_gif.aln` (default `--gap 16`), upload the rendered files from
  `${TMPDIR:-/tmp}/alien-docs-assets-<uid>/` to that release, update the SHA-256 pins in
  `bench/touch/render_iteration_gif.aln` and `bench/gif_webp/run.aln`, and confirm `--check` passes, (3) visually inspect extracted keyframes (clean panel alignment,
  zero header/footer overlap, visible `2.4x` pinch-zoom parity on AlienPic), (4) sync live headline timings
  in `docs/touch.md` and `README.md` (routing `README.md` prose through the documentation maintainer) in the
  same commit before pushing, and (5) publish the updated combined GIF as a shareable review artifact in
  remote agent sessions. Never fabricate timings.
- **Interactive Showcase GIFs (`docs/assets/<project>-showcase.gif`):** Every interactive UI/Wasm showcase
  (AlienTouch/AlienPic, AlienGames, AlienOS Desktop, AlienBrowser) must ship a pure-Alien generator
  (`lib/image_mods/gif_encode.aln` + `lib/image_mods/png.aln`) with a fail-closed `--check` gate verifying GIF89a magic,
  dimensions (`640x400` default or clean `640x360`-`800x500` UI aspect ratio), frame count, and size cap
  (`<= 1.5 MiB` / `1,572,864 B` single-panel default; explicit cap for stacked multi-device captures).
  Visually inspect real keyframes and embed in BOTH `README.md` (icon-table row AND pillar section with a
  concise caption) and the owning Pillar Guide.
- **Mobile SVG Readability Floor (`358px` Phone Viewport):** Author SVGs targeting `effective_px >= 12.0px` for badges/captions, `>= 13.0px` for bar labels, and `>= 15.0px` for headings (with `tools/scripts/bench_docs/xml.aln` mechanically enforcing the `11.5px` floor via `./tools/scripts/update-bench-docs.aln --check`; full rules in [`docs/agents/docs.md`](docs.md)).
