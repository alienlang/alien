# Alien Mobile Media Studio (Wasm32)

Zero-dependency browser studio powered directly by Alien's zero-import `wasm32-web` full media SDK (`alien_media_full.wasm` + `ext/media_mobile/web/index.mjs`). No external CDNs, no JavaScript frameworks, and no `SharedArrayBuffer` requirement.

## Features

- **Built-in samples and drag-and-drop:** Boots with three live Wasm32-encoded samples (Portrait EXIF-6 JPEG, Alpha Sticker PNG, Gradient Photo WebP) and accepts PNG, WebP (lossless and VP8 lossy), JPEG, GIF, and BMP files.
- **EXIF D4 auto-orient toggle:** Toggles lossless dihedral orientation correction on decode and displays detected EXIF orientation (`1..8`) and live dimension swap.
- **Live camera presets and 3D LUT:** Runs pure-Alien NV21 + BT.601 + 3D tetrahedral LUT grading (`Original`, `Warm Film`, `Crisp Mono`, `Vivid`, `Vignette`, `3D LUT Cinema`) in Wasm32 with per-frame latency telemetry.
- **Multi-format Wasm32 re-encoder:** Re-encodes the graded image in browser memory to Baseline JPEG, WebP Lossy (VP8), WebP Lossless (VP8L), or PNG with configurable quality (`10..95`), compression ratio, and one-click download.

## Build and Run

```bash
# 1. Build alien_media_full.wasm and copy index.mjs into examples/media/studio/dist/
./build/alien-run --lib-dir lib examples/media/studio/build_studio.aln

# 2. Run automated E2E tests on Node and Bun
node examples/media/studio/e2e_test.mjs
bun examples/media/studio/e2e_test.mjs

# 3. Serve locally over HTTP
python3 -m http.server 8080 --directory examples/media/studio
```

Open `http://localhost:8080` in any modern desktop or mobile browser (including Mobile Safari on iOS Simulator).
