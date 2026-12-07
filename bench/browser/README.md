# AlienBrowser Competitive Benchmarks (V7)

Head-to-head browser pipeline benchmark suite comparing:
1. **AlienBrowser AML-Native (`.amlb` v2 / `.aml` / `AMLP1` + `AMLV1`) vs AlienBrowser Legacy Web (`HTML5 + CSS4 + Legacy JS`)** on the exact same 200-card (~1,000-node) interactive grid page at `1280x720` RGBA.
2. **AlienBrowser (`-O2`, pure Alien)** against self-contained baselines in **C11 (`gcc -O3 -march=native`)**, **Rust (`rustc -O -C target-cpu=native`)**, **Node.js (V8)**, and **Bun (JavaScriptCore)**, including both apples-to-apples **Full-Fidelity 720p Paint (`W6`)** and **Full-Fidelity Dirty-Tile Repaint (`W3b`, 1/15 tile)** arms (rounded corners `r=6`, 4-side 1px borders, and real 3x5 character bitmap glyphs) alongside the legacy flat-rect reference.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/browser/browser-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/browser/browser-1-light.svg"><img src="../../docs/assets/browser/browser-1-light.svg" alt="AlienBrowser: 720p Full-Fidelity Paint" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/browser/browser-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/browser/browser-2-light.svg"><img src="../../docs/assets/browser/browser-2-light.svg" alt="AlienBrowser: AML vs Legacy Pipeline" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/browser/browser-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/browser/browser-3-light.svg"><img src="../../docs/assets/browser/browser-3-light.svg" alt="AlienBrowser: Tab Isolation Recycle" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/browser/browser-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/browser/browser-4-light.svg"><img src="../../docs/assets/browser/browser-4-light.svg" alt="AlienBrowser: Sandboxed Reactive Update" width="390"></picture>
</p>

## Quickstart

```sh
build/alien --lib-dir lib -O2 --file bench/browser/run_browser_bench.aln --bin /tmp/ab_bench
/tmp/ab_bench --call main

gcc -O3 -march=native -std=c11 -Wall -Wextra bench/browser/baseline_browser.c -o /tmp/c_bench && /tmp/c_bench
rustc -O bench/browser/baseline_browser.rs -o /tmp/rs_bench && /tmp/rs_bench
node bench/browser/baseline_browser.mjs
bun bench/browser/baseline_browser.mjs

# Refresh / verify responsive Light/Dark SVGs from bench/browser/results.json
./build/alien-run --lib-dir lib bench/browser/gen_browser_svgs.aln --check
```

## Table 1: AlienBrowser AML-Native vs Legacy Web (200-Card Interactive Page)

Median of 3 pinned interleaved rounds (192-vCPU AMD EPYC Genoa, Linux x86-64):

| Stage | AML Binary (`.amlb` v2 / `AMLP1`) | AML Text (`.aml`) | Legacy Web (`HTML5 + CSS4 + JS`) | AML Advantage |
|---|---:|---:|---:|---|
| **W1 Wire Size (raw / gzip)** | **5,748 B** / 1,246 B *(v1: 35,272 B; `AMLP1` patch: **30 B**)* | 18,478 B / 910 B | 20,041 B / 905 B | **`.amlb` v2 is 3.49x smaller raw than HTML+CSS (6.14x smaller than v1)** |
| **W1 Parse + Security Audit** | **75 us** *(fused decode+audit)* | 459 us | 929 us | **`.amlb` v2 is 12.4x faster** |
| **W2 200-Card Q4 Grid Layout** | **84 us** | **84 us** | 70 us | Sub-85 us (`>11,900 FPS`) on both |
| **W3a Full 720p RGBA Paint (Swapchain)** | **153 us** (`6,536 FPS`) | **153 us** | 113 us | **Zero-overdraw L1 `PAT64` 2-char band compositor (`paint_band.aln`)** |
| **W3b Dirty-Tile Repaint (1/15 tile)** | **11 us** (`90,909 FPS`) | **11 us** | N/A | **15-tile spatial `TileGrid` + pre-warmed `PAT64`/band spans** |
| **W3c Cold First Frame (Parse+Audit+Layout+Paint)** | **349 us** *(viewport-culled DL)* | ~690 us | 1,181 us | **`.amlb` v2 is 3.38x faster (sub-0.35 ms cold load!)** |
| **W3d `AMLP1` Live Patch + Incremental Relayout** | **10 us** (`30 B` wire) / **21 us** E2E w/ dirty tile | N/A | N/A | **>47,000 FPS live-patch-to-pixel streaming (`aml_patch.aln`)** |
| **W5 Reactive Logic (Click / 100-iter+DOM)** | **152 ns** (`AMLV1`) | **152 ns** | **225 ns** (`JBC` O(1) fused) / 2 us cold / 61 us AST | **Both `AMLV1` & `JBC` beat Node V8 & Bun JSC (`JBC` is 271x over AST)** |

*Stripped zero-import Wasm32 binary profiles (`--target wasm32-web -O2` + `strip_wasm.aln`):* Full 16-export playground `2.45 MB` raw (`983 KiB` gz), Slim AML+Paint (`browser_wasm_slim.aln`) **`1.02 MB` raw (`410 KiB` gz)**, and Ultra-Slim Binary AML + Security Core (`browser_wasm_core.aln`: URL/SSRF + `.amlb` v2 + `AMLP1` + CORS/CORP + W3C SRI) **`555 KiB` raw (`218 KiB` gz, `4.5x` smaller than Full!)**.

## Table 2: Head-to-Head 5-Engine Competitive Scorecard

Median of 3 pinned interleaved rounds (same 192-vCPU AMD EPYC Genoa host):

| Metric | AlienBrowser (`-O2`) | C11 (`-O3`) | Rust (`-O3`) | Bun (JSC) | Node.js (V8) |
|---|---:|---:|---:|---:|---:|
| **W6 Full-Fidelity 720p Paint (Rounded + Borders + Glyphs)** | **153 us** (**#1**, `1.73x` C, `1.93x` Rust, `10.7x` V8) | 265 us | 295 us | 1,330 us | 1,632 us |
| **W3b Dirty-Tile Repaint (1/15 tile, full fidelity)** | **11 us** (**#1**, `3.45x` C, `3.18x` Rust, `18.5x` V8; beats flat too!) | 38 us *(15 us flat)* | 35 us *(17 us flat)* | 113 us *(27 us flat)* | 204 us *(89 us flat)* |
| **W4 Tab Isolation Recycle** | **35 us** (**#1**, `3.49x-14.6x` faster) | 139 us (`fork`) | 462 us (proc) | 122 us (`vm`) | 512 us (`vm`) |
| **W5a Sandboxed Reactive Update** | **152 ns** `AMLV1` / **225 ns** `JBC` (**#1** vs JS VMs) | 41 ns (unsafe C) | 33 ns (native) | 477 ns | 276 ns |
| **W1 Parse + Audit** | `.amlb` v2 **75 us** (full CRC-32 + 4-gate audit) / HTML5+CSS4 929 us | 8 us (`<h3>` subset) | 17 us (`<h3>` subset) | 42 us (`<h3>` subset) | 31 us (`<h3>` subset) |
| **W2 200-Card Grid Layout** | **84 us** (full Q4 Flexbox/Grid) | 158 ns (fixed struct) | 278 ns (fixed struct) | 3,970 ns (fixed struct) | 2,685 ns (fixed struct) |

## Optimization Trajectory (AlienBrowser 720p Full-Fidelity Paint)

1. Initial immutable `raster` path-flattening per command: `10,860,000 us` (`0.09 FPS`)
2. In-place affine `!u8-vec` pixel loops: `5,980 us` (`167 FPS`, 1,816x faster)
3. Exponential-doubling `u8-vec-copy-str` memcpy scanline spans + 64 KiB bulk clears: `1,095 us` (`913 FPS`)
4. Single-pass `!i64-vec` tile hashing + rounded-rect span reuse + swapchain reuse (V2): `608 us` (`1,645 FPS`)
5. 128-entry `i64-vec` glyph LUT + unrolled `sc=2` memcpy text blitter + per-frame span cache + inline 1px vertical border loops (V3): `339-371 us` (`2,695-2,950 FPS`); dirty-tile: `57 us`
6. Register-resident `PaintReg` + unrolled `rad=6` cap blits + solid-bg `PAT8` text + 15-tile spatial `TileGrid` index + native `bytes-u16/u32-at` `.amlb` v1 decode (V4): `268 us` full paint, `24 us` dirty-tile, `118 us` `.amlb` parse+audit, `536 us` cold 720p first frame
7. Single-pass zero-overdraw span-strip band compositor (`paint_band.aln`) + L1-resident 4-row bursts + pre-warmed `TileGrid` + compact `.amlb` v2 LEB128 DFS + verified `OP-LOOP-ADD1` JBC loop fusion (V5): `165 us` paint, `13 us` dirty-tile, `85 us` parse+audit, `377 us` cold first frame
8. Fused single-pass `.amlb` v2 decode+audit (`aml-decode-bin-audited`), viewport-culled `build-display-list-visible`, O(1) pointer-eq incremental subtree relayout (`layout-aml-doc-incremental`), and `30 B` `AMLP1` binary live-patch streaming (V6): `74 us` parse+audit, `354 us` cold 720p, `6 us` live-patch relayout, `1.04 MB` Slim Wasm32
9. L1-resident 72-entry 2-character-pair `PAT64` text blitter + zero-alloc `strbuf-push-slice!` cap-dedup `paint_band` + 16x unrolled bursts + Lean-verified O(1) `OP-LOOP-ADD1` closed-form JBC superinstruction + Wasm custom-section stripper & Ultra-Slim Core profile (V7): **`153 us` 720p full-fidelity paint (`6,536 FPS`, `1.73x` C11, `1.93x` Rust), `11 us` dirty-tile (`#1` beating C11/Rust even vs flat fill!), `225 ns` Legacy JS `JBC` (beating Node V8 `276 ns` & Bun `477 ns`), `349 us` cold 720p, and `555 KiB` (`218 KiB` gz) zero-import Ultra-Slim Wasm32 Core!**
