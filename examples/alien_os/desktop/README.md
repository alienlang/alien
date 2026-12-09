# AlienOS Shell: Zero-Server `T3-Wasm` Bundle

Pure-Alien WebAssembly microkernel desktop shell (`examples/alien_os/desktop/`) running entirely in the browser with zero backend server, zero ambient Wasm imports, digest-pinned Workers (`--wasm-import-memory`), credit-driven `AudioWorklet` capture, and form-factor-agnostic mobile (`390x844`) and desktop (`1280x800`) layout support.

## Architecture & Security Model

- **Kernel Wasm instance (`alien_os_desktop.wasm`):** built from `desktop_wasm.aln` with `--target wasm32-web --lib -O1 --wasm-compact --wasm-strip --wasm-max-pages 4096` (`918,514 B` raw / `339,042 B` gzip). Has **zero Wasm imports** and exposes only the three stateful service entry points `os_k_boot`, `os_k_exec`, and `os_k_read` over `os_ui_service`, `os_ui_svc`, `os_display_paint`, `os_consent`, `os_media`, and `os_keystore_fixture`, with 52-bit MAC-authenticated disjoint host/app handles, honest two-step presentation handoffs, live `UiDisplay` composition, TCB-only blanked lock/quarantine/`framed_ro` frames, and fixture keystore lock barriers.
- **Isolated App & Decoder Workers (`desktop_worker.mjs`):** each flagship app (`alien_files`, `alien_browser`, `alien_pic`, `sec_inspector`) and the `dom=17` decoder (`ui_decode`) compiles with `TC1` (`--wasm-import-memory --wasm-min-pages 16 --wasm-max-pages 512 --wasm-compact --wasm-strip --wasm-no-eh`), defines zero Section 5 memory, and passes the strict binary import certificate (`env.port_exec`, `env.port_read`, `env.port_wait`, one non-shared `env.memory`) plus SHA-256 module CID pinning and bounded replay tracking before instantiation.
- **Credit-driven AudioWorklet (`desktop_worklet.mjs`):** digest-pinned processor bounded to `UI_PCM_WORKLET_CREDITS = 8` blocks with ordered retirement acknowledgment and strict `AudioContext.close()` settlement before any replacement acquisition.
- **Dedicated origin requirement (disclosed):** serve `dist/alien-os-desktop/` from a dedicated origin that hosts no other pages. On any shared origin, same-origin documents share script/storage/canvas authority and are part of the TCB. Embedded framing (`window.self !== window.top` or `window.opener !== null`) latches sticky `framed_ro` view-only mode.
- **Disclosed fixture keystore:** the `T3-Wasm` demo uses the non-confidential `os_keystore_fixture` (`alien-demo-unlock`) in `dom=1`; production hardware profiles (`T3-HW`) exclude `os_keystore_fixture` from every non-test import closure.

## Build & Verify

```bash
# 1. Build static zero-server bundle in dist/alien-os-desktop/
build/alien-run --lib-dir lib examples/alien_os/desktop/build_desktop.aln

# 2. Run Node v24 E2E + W1/W6 deferred tests + real headless Chromium gate
node tests/web/desktop_e2e_test.mjs

# 3. Run native & Wasm32 performance benchmarks vs C11 -O3 and V8 JS
build/alien-run -O2 --lib-dir lib bench/alien_os/desktop_bench.aln
```
