# AlienBrowser Competitive Benchmarks (V4)

Head-to-head browser pipeline benchmark suite comparing:
1. **AlienBrowser AML-Native (`.amlb` / `.aml` + `AMLV1`) vs AlienBrowser Legacy Web (`HTML5 + CSS4 + Legacy JS`)** on the exact same 200-card (~1,000-node) interactive grid page at `1280x720` RGBA.
2. **AlienBrowser (`-O2`, pure Alien)** against self-contained baselines in **C11 (`gcc -O3 -march=native`)**, **Rust (`rustc -O`)**, **Node.js (V8)**, and **Bun (JavaScriptCore)**, including both the flat-rect micro-baseline (`W3a`) and an apples-to-apples **Full-Fidelity 720p Paint (`W6`)** arm (rounded corners `r=6`, 4-side 1px borders, and real 3x5 character bitmap glyphs).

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

| Stage | AML Binary (`.amlb`) | AML Text (`.aml`) | Legacy Web (`HTML5 + CSS4 + JS`) | AML Advantage |
|---|---:|---:|---:|---|
| **W1 Wire Size (raw / gzip)** | 35,272 B / 2,878 B | **18,478 B** / 910 B | 20,041 B / 905 B | `.aml` is 8% smaller raw than HTML+CSS |
| **W1 Parse + Security Audit** | **118 us** | 365 us | 932 us | **`.amlb` is 7.9x faster** |
| **W2 200-Card Q4 Grid Layout** | **83 us** | **83 us** | 70 us | Sub-100 us (`>12,000 FPS`) on both |
| **W3a Full 720p RGBA Paint (Swapchain)** | **268 us** (`3,731 FPS`) | **268 us** | 149 us | Register-cached rrect/span + PAT8 sc=2 text |
| **W3b Dirty-Tile Repaint (1/15 tile)** | **24 us** (`41,667 FPS`) | **24 us** | N/A | 15-tile spatial `TileGrid` command index |
| **W3c Cold First Frame (Parse+Audit+Layout+Paint)** | **536 us** | ~850 us | 1,207 us | **`.amlb` is 2.25x faster (sub-0.55 ms cold load!)** |
| **W5 Reactive Logic (Click / 100-iter+DOM)** | **148 ns** (`AMLV1`) | **148 ns** | **1.90 us** (`JBC` bytecode) / 4 us cold / 56 us AST | **`AMLV1` is 12.8x faster than compiled JS, 378x faster than AST JS** |

*Note on Legacy JS speedup*: compiling eligible Legacy JS loops to flat-register `JBC` bytecode (`lib/exp/browser/js_compile.aln`) sped up `W5b` from **`56 us` -> `1.90 us` precompiled (`30x` faster) and `4 us` compile+run (`14x` faster)** with bit-for-bit DOM & variable parity verified across 100,000 differential fuzz trials.

## Table 2: Head-to-Head 5-Engine Competitive Scorecard

Median of 3 interleaved rounds (same 192-vCPU AMD EPYC Genoa host):

| Metric | AlienBrowser (`-O2`) | C11 (`-O3`) | Rust (`-O3`) | Node.js (V8) | Bun (JSC) |
|---|---:|---:|---:|---:|---:|
| **W4 Tab Isolation Recycle** | **34 us** (**#1**, 3.4x-15.4x faster) | 301 us (`fork`) | 523 us (proc) | 390 us (`vm`) | 114 us (`vm`) |
| **W5a Sandboxed Reactive Click** | **148 ns** (`AMLV1`, **#1** vs JS VMs) | 40 ns (unsafe C) | 32 ns (native) | 190 ns | 247 ns |
| **W6 Full-Fidelity 720p Paint (Rounded + Borders + Glyphs)** | **268 us** (**beats Rust -O3; 4.5x V8, 3.4x JSC**) | 224 us | 276 us | 1,212 us | 922 us |
| **W3b Dirty-Tile Repaint (1/15 tile)** | **24 us** (full fidelity, **beats Bun & Node**) | 11 us (flat) | 12 us (flat) | 36 us (flat) | 26 us (flat) |
| **W1 Parse + Audit** | `.amlb` **118 us** / HTML5+CSS4 932 us | 8 us (subset) | 17 us (subset) | 24 us (subset) | 22 us (subset) |
| **W2 200-Card Grid Layout** | **83 us** (`12,048 FPS`) | 207 ns (flat) | 283 ns (flat) | 1,301 ns (flat) | 1,234 ns (flat) |

## Optimization Trajectory (AlienBrowser 720p Full-Fidelity Paint)

1. Initial immutable `exp.raster` path-flattening per command: `10,860,000 us` (`0.09 FPS`)
2. In-place affine `!u8-vec` pixel loops: `5,980 us` (`167 FPS`, 1,816x faster)
3. Exponential-doubling `u8-vec-copy-str` memcpy scanline spans + 64 KiB bulk clears: `1,095 us` (`913 FPS`)
4. Single-pass `!i64-vec` tile hashing + rounded-rect span reuse + swapchain reuse (V2): `608 us` (`1,645 FPS`)
5. 128-entry `i64-vec` glyph LUT + unrolled `sc=2` memcpy text blitter + per-frame span cache + inline 1px vertical border loops (V3): `339-371 us` (`2,695-2,950 FPS`); dirty-tile: `57 us`
6. Register-resident `PaintReg` (eliminating `prewarm` & hash-map lookups) + unrolled `rad=6` cap blits + solid-bg `PAT8` text + 15-tile spatial `TileGrid` index + native `bytes-u16/u32-at` & flat `!u8-vec` `.amlb` decode + hoisted `sec_validate` audit (V4): **`268 us` full-fidelity 720p paint (`3,731 FPS`, ~40,500x total speedup -- beating Rust `-O3`, 4.5x faster than Node V8, 3.4x faster than Bun JSC!), `24 us` dirty-tile repaint (beating Bun & Node!), `118 us` `.amlb` parse+audit (7.9x faster than Legacy!), and `536 us` cold 720p first frame!**
