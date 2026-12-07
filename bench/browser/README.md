# AlienBrowser Competitive Benchmarks (V5)

Head-to-head browser pipeline benchmark suite comparing:
1. **AlienBrowser AML-Native (`.amlb` v2 / `.aml` + `AMLV1`) vs AlienBrowser Legacy Web (`HTML5 + CSS4 + Legacy JS`)** on the exact same 200-card (~1,000-node) interactive grid page at `1280x720` RGBA.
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

Median of 3 interleaved rounds (192-vCPU AMD EPYC Genoa, Linux x86-64):

| Stage | AML Binary (`.amlb` v2) | AML Text (`.aml`) | Legacy Web (`HTML5 + CSS4 + JS`) | AML Advantage |
|---|---:|---:|---:|---|
| **W1 Wire Size (raw / gzip)** | **5,748 B** / 1,246 B *(v1: 35,272 B)* | 18,478 B / 910 B | 20,041 B / 905 B | **`.amlb` v2 is 3.49x smaller raw than HTML+CSS (6.14x smaller than v1)** |
| **W1 Parse + Security Audit** | **85 us** | 387 us | 902 us | **`.amlb` v2 is 10.6x faster** |
| **W2 200-Card Q4 Grid Layout** | **86 us** | **86 us** | 69 us | Sub-90 us (`>11,600 FPS`) on both |
| **W3a Full 720p RGBA Paint (Swapchain)** | **165 us** (`6,061 FPS`) | **165 us** | 110 us | **Zero-overdraw span-strip band compositor (`paint_band.aln`)** |
| **W3b Dirty-Tile Repaint (1/15 tile)** | **13 us** (`76,923 FPS`) | **13 us** | N/A | **15-tile spatial `TileGrid` + pre-warmed LUT/band spans** |
| **W3c Cold First Frame (Parse+Audit+Layout+Paint)** | **377 us** | ~650 us | 1,130 us | **`.amlb` v2 is 3.00x faster (sub-0.38 ms cold load!)** |
| **W5 Reactive Logic (Click / 100-iter+DOM)** | **151 ns** (`AMLV1`) | **151 ns** | **377 ns** (`JBC` fused) / 2 us cold / 58 us AST | **`AMLV1` is #1 vs JS VMs; fused `JBC` is 154x faster than AST JS** |

*Note on Legacy JS speedup*: compiling eligible Legacy JS loops to flat-register `JBC` bytecode with verified `OP-LOOP-ADD1` loop fusion (`lib/exp/browser/js_compile.aln`) sped up `W5b` from **`58 us` -> `377 ns` precompiled (`154x` faster) and `2 us` compile+run (`29x` faster)** with bit-for-bit DOM, variable, and exact-fuel parity verified in Lean 4 (Theorem 102) and across 100,000 differential fuzz trials.

## Table 2: Head-to-Head 5-Engine Competitive Scorecard

Median of 3 interleaved rounds (same 192-vCPU AMD EPYC Genoa host):

| Metric | AlienBrowser (`-O2`) | C11 (`-O3`) | Rust (`-O3`) | Bun (JSC) | Node.js (V8) |
|---|---:|---:|---:|---:|---:|
| **W6 Full-Fidelity 720p Paint (Rounded + Borders + Glyphs)** | **165 us** (**#1**, `1.30x` C, `1.60x` Rust, `8.39x` V8) | 214 us | 264 us | 938 us | 1,384 us |
| **W3b Dirty-Tile Repaint (1/15 tile, full fidelity)** | **13 us** (**#1**, `2.23x` C, `2.62x` Rust, `12.8x` V8) | 29 us *(10 us flat)* | 34 us *(10 us flat)* | 103 us *(26 us flat)* | 167 us *(37 us flat)* |
| **W4 Tab Isolation Recycle** | **33 us** (**#1**, `3.45x-17.8x` faster) | 267 us (`fork`) | 589 us (proc) | 114 us (`vm`) | 386 us (`vm`) |
| **W5a Sandboxed Reactive Click** | **151 ns** (`AMLV1`, **#1** vs JS VMs) | 41 ns (unsafe C) | 32 ns (native) | 284 ns | 220 ns |
| **W1 Parse + Audit** | `.amlb` v2 **85 us** (full CRC-32 + 4-gate audit) / HTML5+CSS4 902 us | 7 us (`<h3>` subset) | 16 us (`<h3>` subset) | 21 us (`<h3>` subset) | 24 us (`<h3>` subset) |
| **W2 200-Card Grid Layout** | **86 us** (full Q4 Flexbox/Grid) | 209 ns (fixed struct) | 294 ns (fixed struct) | 1,231 ns (fixed struct) | 1,296 ns (fixed struct) |

## Optimization Trajectory (AlienBrowser 720p Full-Fidelity Paint)

1. Initial immutable `exp.raster` path-flattening per command: `10,860,000 us` (`0.09 FPS`)
2. In-place affine `!u8-vec` pixel loops: `5,980 us` (`167 FPS`, 1,816x faster)
3. Exponential-doubling `u8-vec-copy-str` memcpy scanline spans + 64 KiB bulk clears: `1,095 us` (`913 FPS`)
4. Single-pass `!i64-vec` tile hashing + rounded-rect span reuse + swapchain reuse (V2): `608 us` (`1,645 FPS`)
5. 128-entry `i64-vec` glyph LUT + unrolled `sc=2` memcpy text blitter + per-frame span cache + inline 1px vertical border loops (V3): `339-371 us` (`2,695-2,950 FPS`); dirty-tile: `57 us`
6. Register-resident `PaintReg` + unrolled `rad=6` cap blits + solid-bg `PAT8` text + 15-tile spatial `TileGrid` index + native `bytes-u16/u32-at` `.amlb` v1 decode (V4): `268 us` full paint, `24 us` dirty-tile, `118 us` `.amlb` parse+audit, `536 us` cold 720p first frame
7. Single-pass zero-overdraw span-strip band compositor (`paint_band.aln`) + L1-resident 4-row bursts + pre-warmed `TileGrid` LUT/band spans + compact `.amlb` v2 LEB128 DFS binary format + verified `OP-LOOP-ADD1` JBC loop fusion (V5): **`165 us` full-fidelity 720p paint (`6,061 FPS`, ~65,800x total speedup -- #1 beating C11 `-O3` by `1.30x`, Rust `-O3` by `1.60x`, Bun by `5.68x`, Node V8 by `8.39x`!), `13 us` full-fidelity dirty-tile (`#1` beating C11 `29 us` by `2.23x` & Rust `34 us` by `2.62x`!), `5.7 KB` / `85 us` `.amlb` v2 (`10.6x` faster parse & `3.5x` smaller raw than HTML+CSS), `377 us` cold 720p first frame, and `377 ns` fused JBC (`154x` faster than AST JS)!**
