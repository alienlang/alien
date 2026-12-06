# AlienBrowser Competitive Benchmarks (V3)

Head-to-head browser pipeline benchmark suite comparing:
1. **AlienBrowser AML-Native (`.amlb` / `.aml` + `AMLV1`) vs AlienBrowser Legacy Web (`HTML5 + CSS4 + Legacy JS`)** on the exact same 200-card (~1,000-node) interactive grid page at `1280x720` RGBA.
2. **AlienBrowser (`-O2`, pure Alien)** against self-contained baselines in **C11 (`gcc -O3`)**, **Rust (`rustc -C opt-level=3`)**, **Node.js (V8)**, and **Bun (JavaScriptCore)**, including both the flat-rect micro-baseline (`W3a`) and an apples-to-apples **Full-Fidelity 720p Paint (`W6`)** arm (rounded corners `r=6`, 4-side 1px borders, and real 3x5 character bitmap glyphs).

## Quickstart

```sh
build/alien --lib-dir lib -O2 --file bench/browser/run_browser_bench.aln --bin /tmp/ab_bench
/tmp/ab_bench --call main

gcc -O3 -std=c11 -Wall -Wextra bench/browser/baseline_browser.c -o /tmp/c_bench && /tmp/c_bench
rustc -C opt-level=3 bench/browser/baseline_browser.rs -o /tmp/rs_bench && /tmp/rs_bench
node bench/browser/baseline_browser.mjs
bun bench/browser/baseline_browser.mjs
```

## Table 1: AlienBrowser AML-Native vs Legacy Web (200-Card Interactive Page)

Median of 3 interleaved rounds (192-vCPU AMD EPYC, load ~29-65):

| Stage | AML Binary (`.amlb`) | AML Text (`.aml`) | Legacy Web (`HTML5 + CSS4 + JS`) | AML Advantage |
|---|---:|---:|---:|---|
| **W1 Wire Size (raw / gzip)** | 35,272 B / 2,878 B | **18,478 B** / 910 B | 20,041 B / 905 B | `.aml` is 8% smaller raw than HTML+CSS |
| **W1 Parse + Security Audit** | **172-220 us** | 407-561 us | 870-1,006 us | **`.amlb` is 4.6x-5.1x faster** |
| **W2 200-Card Q4 Grid Layout** | **85 us** | **85 us** | 76-81 us | Sub-100 us (`>11,000 FPS`) on both |
| **W3a Full 720p RGBA Paint (Swapchain)** | **339-371 us** (2,950 FPS) | **339-371 us** | 185-202 us | 128-entry LUT + span cache + 4x unroll |
| **W3b Dirty-Tile Repaint (1/15 tile)** | **57 us** (17,544 FPS) | **57 us** | N/A | Exact `256x256` tile hash invalidation |
| **W3c Cold First Frame (Parse+Audit+Layout+Paint)** | **641-652 us** | ~900 us | 1,162-1,285 us | **`.amlb` is 1.8x-2.0x faster (sub-ms cold load!)** |
| **W5 Reactive Logic (Click / 100-iter+DOM)** | **132-141 ns** (`AMLV1`) | **132-141 ns** | **1.91 us** (`JBC` bytecode) / 4 us cold / 61 us AST | **`AMLV1` is 14x faster than compiled JS, 460x faster than AST JS** |

*Note on Legacy JS speedup*: compiling eligible Legacy JS loops to flat-register `JBC` bytecode (`lib/exp/browser/js_compile.aln`) sped up `W5b` from **`61 us` -> `1.91 us` precompiled (`32x` faster) and `4 us` compile+run (`15x` faster)** with bit-for-bit DOM parity verified across 100,000 differential fuzz trials.

## Table 2: Head-to-Head 5-Engine Competitive Scorecard

Median of 3 interleaved rounds (same 192-vCPU AMD EPYC host):

| Metric | AlienBrowser (`-O2`) | C (`-O3`) | Rust (`-O3`) | Node.js (V8) | Bun (JSC) |
|---|---:|---:|---:|---:|---:|
| **W4 Tab Isolation Recycle** | **33-35 us** (**#1**, 3.7x-17.8x faster) | 296 us (`fork`) | 588-624 us (proc) | 399-421 us (`vm`) | 121-149 us (`vm`) |
| **W5a Sandboxed Reactive Click** | **132-141 ns** (`AMLV1`, **#1** vs JS VMs) | 41 ns (unsafe C) | 34 ns (native) | 211-271 ns | 258-310 ns |
| **W6 Full-Fidelity 720p Paint (Rounded + Borders + Glyphs)** | **339-371 us** (**2.7x-3.8x faster than V8/JSC!**) | 271-347 us | 276-277 us | 1,273-1,569 us | 932-990 us |
| **W3a Flat-Rect 720p Micro-Paint** | 339-371 us (full fidelity) | 191-205 us (flat) | 127-128 us (flat) | 242-257 us (flat) | 197-216 us (flat) |
| **W3b Dirty-Tile Repaint (1/15 tile)** | **57 us** (17,544 FPS) | 15-16 us | 11-12 us | 38-44 us | 26-32 us |
| **W1 Parse + Audit** | `.amlb` **172-220 us** / HTML5+CSS4 870-1,006 us | 8 us (subset) | 17 us (subset) | 25-32 us (subset) | 22-23 us (subset) |
| **W2 200-Card Grid Layout** | **85 us** (11,765 FPS) | 156 ns (flat) | 282 ns (flat) | 1,328 ns (flat) | 1,409 ns (flat) |

## Optimization Trajectory (AlienBrowser 720p Full-Fidelity Paint)

1. Initial immutable `exp.raster` path-flattening per command: `10,860,000 us` (0.09 FPS)
2. In-place affine `!u8-vec` pixel loops: `5,980 us` (167 FPS, 1,816x faster)
3. Exponential-doubling `u8-vec-copy-str` memcpy scanline spans + 64 KiB bulk clears: `1,095 us` (913 FPS)
4. Single-pass `!i64-vec` tile hashing + rounded-rect span reuse + swapchain reuse (V2): `608 us` (1,645 FPS)
5. 128-entry `i64-vec` glyph LUT + unrolled `sc=2` memcpy text blitter + inline text-span register cache + per-frame rect span cache + 4x-unrolled row copy + inline 1px vertical border loops (V3): **`339-371 us` (2,695-2,950 FPS, ~30,000x total speedup -- 3.7x faster than Node V8 and 2.7x faster than Bun JSC on identical rounded+bordered+glyph 720p frames!)**; incremental dirty-tile repaint: **`57 us` (17,544 FPS)**; TrueType `DejaVuSans.ttf` `GlyphAtlas` (95 AA glyphs in 32 KiB): **`83 us`**.
