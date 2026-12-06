# AlienBrowser Competitive Benchmarks

Head-to-head browser pipeline benchmark suite comparing **AlienBrowser (`-O2`, pure Alien)** against self-contained baselines in **C11 (`gcc -O3`)**, **Rust (`rustc -C opt-level=3`)**, **Node.js (V8)**, and **Bun (JavaScriptCore)** on a 200-card (~1,000-node) responsive grid page at `1280x720` RGBA.

## Quickstart

```sh
build/alien --lib-dir lib -O2 --file bench/browser/run_browser_bench.aln --bin /tmp/ab_bench
/tmp/ab_bench --call main

gcc -O3 -std=c11 -Wall -Wextra bench/browser/baseline_browser.c -o /tmp/c_bench && /tmp/c_bench
rustc -C opt-level=3 bench/browser/baseline_browser.rs -o /tmp/rs_bench && /tmp/rs_bench
node bench/browser/baseline_browser.mjs
bun bench/browser/baseline_browser.mjs
```

## Workloads (200-Card / ~1,000-Node Responsive Grid)

| Workload | What AlienBrowser Executes | What C / Rust / Node / Bun Baselines Execute |
|---|---|---|
| **W1 Parse + Audit** | Full `.amlb` CRC-32 + dual-partition decode + 4-gate security audit, `.aml` S-expr parse + audit, or full WHATWG `exp.html5` + `exp.css_selector` cascade | Minimal `<h3>` scanner into flat card array (no full WHATWG tree builder, CSS cascade, or security validator) |
| **W2 Grid Layout** | Full Q4 fixed-point Flow + responsive Grid + text line wrapping across AST | Flat array `cols/cw/x/y` loop |
| **W3a Paint 720p** | DisplayList security validation + single-pass 15-tile FNV-1a hashes + rounded rects + borders + 3x5 bitmap text glyphs on `1280x720` RGBA (`!u8-vec` swapchain & fresh alloc) | Flat rect fills + placeholder text bar on `1280x720` RGBA |
| **W3b Dirty Tile** | Incremental repaint skipping 14/15 unchanged `256x256` tiles on 1 reactive counter click | Same 1/15 dirty-tile skip repaint |
| **W4 Tab Isolation Recycle** | Real 20-domain AlienOS `DRAIN_SLOT` + crash/recover/respawn + `nav_token` rotation | C: POSIX `fork()+_exit()+waitpid()`; Rust: `/bin/true` process spawn; Node/Bun: `vm.createContext` |
| **W5 Reactive Update** | `W5a`: Transactional fuel-metered `AMLV1` bytecode click handler; `W5b`: Sandboxed JS 100-iter loop + mediated DOM update | Native/JIT 100-iter loop + string format |

## Results (3 Interleaved Rounds, 192-vCPU AMD EPYC, Load ~28-31)

Median of 3 interleaved rounds:

| Metric | AlienBrowser (`-O2`) | C (`-O3`) | Rust (`-O3`) | Node.js (V8) | Bun (JSC) |
|---|---:|---:|---:|---:|---:|
| **W4 Tab Isolation Recycle** | **32 us** (**#1**, 5.2x-18.0x faster) | 276 us (`fork`) | 576 us (proc) | 383 us (`vm`) | 166 us (`vm`) |
| **W5a Sandboxed Reactive Click** | **131 ns** (`AMLV1`, **#1** vs JS VMs) | 40 ns (unsafe C) | 33 ns (native) | 203 ns | 305 ns |
| **W3a Full 720p RGBA Paint (Swapchain)** | **608 us** (1,645 FPS; fresh: 723 us) | 183 us | 130 us | 243 us | 259 us |
| **W3b Dirty-Tile Repaint (1/15 tile)** | **87 us** (11,494 FPS) | 24 us | 11 us | 37 us | 40 us |
| **W1 Parse + Audit** | `.amlb` **178 us** / `.aml` 425 us / HTML5+CSS4 892 us | 7 us (subset) | 16 us (subset) | 22 us (subset) | 21 us (subset) |
| **W2 200-Card Grid Layout** | **119 us** (8,403 FPS) | 160 ns (flat) | 280 ns (flat) | 1,320 ns (flat) | 1,203 ns (flat) |
| **W5b Sandboxed Legacy JS (100-iter + DOM)** | **63 us** (fuel+heap metered interpreter) | N/A | N/A | N/A | N/A |

## Optimization Trajectory (AlienBrowser 720p Full-Frame Paint)

1. Initial immutable `exp.raster` path-flattening per command: `10,860,000 us` (0.09 FPS)
2. In-place affine `!u8-vec` pixel loops: `5,980 us` (167 FPS, 1,816x faster)
3. Exponential-doubling `u8-vec-copy-str` memcpy scanline spans + 64 KiB bulk clears: `1,095 us` (913 FPS)
4. Single-pass `!i64-vec` 15-tile hashing + prebuilt rounded-rect span slicing + root-cover clear skip + swapchain reuse: **`598-608 us` (1,645+ FPS, 18,000x+ total speedup)**; incremental dirty-tile repaint: **`87 us` (11,494 FPS)**.
