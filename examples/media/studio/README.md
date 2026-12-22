# Alien Mobile Media Studio (Wasm32)

Zero-dependency browser studio powered directly by two zero-import Alien `wasm32-web` modules: the full media SDK (`alien_media_full.wasm` + `ext/media_mobile/web/index.mjs`) and `studio_core.wasm`, compiled from [`studio_core_wasm.aln`](studio_core_wasm.aln). No external CDNs, no JavaScript frameworks, and no `SharedArrayBuffer` requirement.

`studio_core.wasm` owns every pure studio decision: EXIF/XMP JPEG segment injection, pixel-format conversion (GRAY8/RGB8/RGBA8, RGB8, BT.601 NV21, alpha preservation), built-in sample synthesis, thumbnail and crop geometry, probe/EXIF/byte/encode formatting, XMP preview sanitizing (up to 1 MiB, Unicode trim, scalar-safe truncation), and E2E assertion checks. `studio.mjs` is a thin DOM/Canvas/File mount shim that validates every i32 argument and linear-memory span before calling into Wasm.

## Features

- **Header-only container probe (`probe`):** Immediately displays detected format (`JPEG`, `PNG`, `WebP`, `GIF`, `BMP`), stored dimensions, channel count, alpha/animated/progressive flags, and EXIF orientation without decoding full rasters.
- **Fast thumbnail mode (`decodeThumbnail`):** Segmented `Full` | `1/2` | `1/4` | `1/8` toggle decodes aspect-preserving thumbnails live and reports scaled dimensions plus decode latency in milliseconds.
- **Interactive region crop (`decodeRegion`):** Crop presets (`Full Frame`, `Center 50%`, `Top-Left 50%`, `Bottom-Right 50%`) decode bounded-memory regions of interest for JPEG and PNG inputs.
- **Metadata inspector (`extractMeta`):** Collapsible drawer displaying live EXIF, ICC, and XMP byte counts along with a sanitized UTF-8 XMP preview.
- **Built-in samples and drag-and-drop:** Boots with three live Wasm32-encoded samples (Portrait EXIF-6+XMP JPEG, Alpha Sticker PNG, Gradient Photo WebP) and accepts PNG, WebP (lossless and VP8 lossy), JPEG, GIF, and BMP files.
- **EXIF D4 auto-orient toggle:** Toggles lossless dihedral orientation correction on decode and displays detected EXIF orientation (`1..8`) and live dimension swap.
- **Live camera presets and 3D LUT:** Runs pure-Alien NV21 + BT.601 + 3D tetrahedral LUT grading (`Original`, `Warm Film`, `Crisp Mono`, `Vivid`, `Vignette`, `3D LUT Cinema`) in Wasm32 with per-frame latency telemetry.
- **Multi-format Wasm32 re-encoder:** Re-encodes the graded image in browser memory to Baseline JPEG, WebP Lossy (VP8), WebP Lossless (VP8L), or PNG with configurable quality (`10..95`), compression ratio, and one-click download.

## Build and Run

```bash
# 1. Build alien_media_full.wasm and studio_core.wasm, and copy index.mjs into examples/media/studio/dist/
./build/alien-run --lib-dir lib examples/media/studio/build_studio.aln

# 2. Run automated E2E tests on Node and Bun
node examples/media/studio/e2e_test.mjs
bun examples/media/studio/e2e_test.mjs

# 3. Serve locally over HTTP
python3 -m http.server 8080 --directory examples/media/studio
```

Open `http://localhost:8080` in any modern desktop or mobile browser (including Mobile Safari on iOS Simulator).
