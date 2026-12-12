# Alien Are We Fast Yet (AWFY 11-Benchmark Suite)

Self-contained, reproducible implementation of the 11 canonical **Are We Fast Yet** (`smarr/are-we-fast-yet`) workloads across 6 native and JIT runtimes: **Alien (`-O2`, static zero-libc ELF64 with full bounds, overflow, and stack safety)**, **C++ (`clang++ -O3 -ffp-contract=off -std=c++17`)**, **Rust (`rustc -O`, bounds-checked slices/Vecs, zero `unsafe`)**, **Go (`go build`)**, **Node.js (V8 JIT)**, and **Bun (JavaScriptCore JIT)**.

All 6 runtimes implement matched algorithms (including matched switch-dispatched `Richards` and `DeltaBlue` so no competing baseline is handicapped by extra virtual-dispatch indirection) and verify exact AWFY checksums on every warmup and measured iteration.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/bench/awfy-geomean-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/bench/awfy-geomean-light.svg"><img src="../../docs/assets/bench/awfy-geomean-light.svg" alt="Are We Fast Yet 11-Benchmark 6-Language Geomean" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/bench/awfy-kernels-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/bench/awfy-kernels-light.svg"><img src="../../docs/assets/bench/awfy-kernels-light.svg" alt="Are We Fast Yet Highlight Kernels" width="390"></picture>
</p>

## Overall 11-Benchmark Geometric Mean (`bench/awfy/results.json`)

Measured across 3 warmup + 9 measured rounds per benchmark on x86-64 Linux (`clang++ 23.1.3`, `rustc 1.99.1`, `go 1.27.3`, `Node.js v24.19.0`, `Bun 1.3.11`):

- **Alien (`-O2`) vs Bun 1.3 (JSC JIT):** **2.52x faster** overall geometric mean (`2.515x`).
- **Alien (`-O2`) vs Node.js v24 (V8 JIT):** **2.32x faster** overall geometric mean (`2.320x`).
- **Alien (`-O2`) vs Go 1.27:** **1.62x faster** overall geometric mean (`1.622x`).
- **Alien (`-O2`) vs Rust 1.99 (`rustc -O`):** **1.26x faster** overall geometric mean (`1.264x`), beating Rust on 6 of 11 benchmarks (`Storage`, `List`, `DeltaBlue`, `Permute`, `Towers`, `Sieve`) and tying `Mandelbrot`.
- **Alien (`-O2`) vs C++ (`clang++ 23.1.3 -O3`):** **1.08x faster** overall geometric mean (`1.082x`) against hand-devirtualized unchecked C++, beating C++ on 7 of 11 benchmarks (`Storage`, `NBody`, `Permute`, `List`, `Sieve`, `Queens`, `Mandelbrot`) while retaining full bounds, overflow, and stack safety.

## Per-Benchmark Breakdown (Lower Is Better)

- **`Storage`** (`inner=1000`, depth-7 quadtree allocation & GC stress, verifies `5461` nodes):
  - **Alien (`-O2`): 35.4 ms** (**#1 overall**: **5.49x** C++ `194.2 ms`, **10.16x** Rust `359.2 ms`, **17.79x** Go `629.1 ms`, **2.01x** Node/V8 `70.9 ms`, **3.19x** Bun/JSC `113.0 ms`).
- **`List`** (`inner=1500`, recursive cons-cell Tak, verifies `length=10`):
  - **Alien (`-O2`): 19.4 ms** (**#1 overall**: **1.10x** C++ `21.4 ms`, **1.72x** Rust `33.4 ms`, **1.25x** Go `24.3 ms`, **2.44x** Node/V8 `47.3 ms`, **2.11x** Bun/JSC `41.0 ms`).
- **`Permute`** (`inner=1000`, recursive 6-element permutation, verifies `8660` calls):
  - **Alien (`-O2`): 15.5 ms** (**#1 overall**: **1.13x** C++ `17.5 ms`, **1.07x** Rust `16.6 ms`, **1.44x** Go `22.4 ms`, **3.85x** Node/V8 `59.7 ms`, **4.10x** Bun/JSC `63.6 ms`).
- **`Sieve`** (`inner=3000`, 5,000-element prime sieve, verifies `669` primes):
  - **Alien (`-O2`): 20.4 ms** (**#1 overall**: **1.01x** C++ `20.7 ms`, **1.05x** Rust `21.4 ms`, **1.83x** Go `37.5 ms`, **3.44x** Node/V8 `70.4 ms`, **2.83x** Bun/JSC `57.8 ms`).
- **`NBody`** (`inner=250000`, 5-body `f64` orbital physics, exact IEEE-754 energy):
  - **Alien (`-O2`): 16.3 ms** (**1.20x** faster than C++ `19.6 ms`, **1.35x** Go `22.0 ms`, **2.19x** Node/V8 `35.7 ms`, **2.07x** Bun/JSC `33.7 ms`; Rust `-O` `13.9 ms` via packed 2-way `sqrtpd`/`divpd`, `Active WIP (optimization in progress)`).
- **`Queens`** (`inner=1000`, 8-queens recursive backtracking x 10):
  - **Alien (`-O2`): 7.60 ms** (**1.01x** faster than C++ `7.66 ms`, **1.82x** Go `13.8 ms`, **5.56x** Node/V8 `42.3 ms`, **4.46x** Bun/JSC `33.9 ms`; Rust `-O` `6.49 ms`, `Active WIP (optimization in progress)`).
- **`Mandelbrot`** (`inner=500`, bit-packed `f64` escape loop, verifies `3233055`):
  - **Alien (`-O2`): 46.9 ms** (tied at the hardware FP latency floor with C++ `46.9 ms`, Rust `46.7 ms`, Go `47.5 ms`, Node/V8 `47.6 ms`, Bun/JSC `46.4 ms`).
- **`DeltaBlue`** (`inner=12000`, incremental constraint solver, `chainTest` + `projectionTest`):
  - **Alien (`-O2`): 9.73 ms** (**1.07x** faster than Rust `10.45 ms`, **1.70x** Go `16.6 ms`, **1.66x** Node/V8 `16.2 ms`, **1.60x** Bun/JSC `15.6 ms`; matched switch-dispatched unchecked C++ `7.83 ms`, `Active WIP (optimization in progress)`).
- **`Towers`** (`inner=600`, 13-disk linked-list Towers of Hanoi, verifies `8191` moves):
  - **Alien (`-O2`): 23.6 ms** (**1.06x** faster than Rust `25.1 ms`, **3.24x** Node/V8 `76.5 ms`, **3.42x** Bun/JSC `80.9 ms`; Go `15.5 ms`, C++ `12.6 ms`, `Active WIP (optimization in progress)`).
- **`Bounce`** (`inner=1500`, 100-ball physics x 50 steps, verifies `1331` bounces):
  - **Alien (`-O2`): 15.8 ms** (**1.57x** Go `24.8 ms`, **1.75x** Node/V8 `27.5 ms`, **2.91x** Bun/JSC `45.9 ms`; C++ `15.1 ms`, Rust `13.9 ms`, `Active WIP (optimization in progress)`).
- **`Richards`** (`inner=10`, OS task-scheduler simulation, verifies `23246` packets and `9297` holds):
  - **Alien (`-O2`): 5.47 ms** (**1.39x** Node/V8 `7.60 ms`, **2.24x** Bun/JSC `12.2 ms`; Rust `5.01 ms`, Go `4.36 ms`, matched switch-dispatched unchecked C++ `3.75 ms`, `Active WIP (optimization in progress)`).

## Reproduce

- Run all 11 benchmarks across all 6 runtimes and regenerate `bench/awfy/results.json` and the four Light/Dark SVGs:
  `./build/alien-run bench/awfy/run.aln --rounds 9`
- Verify the four SVG cards match `bench/awfy/results.json` with zero drift:
  `./build/alien-run bench/awfy/gen_charts.aln --root . --check`
- Verify all repository benchmark SVGs including the AWFY cards:
  `./build/alien-run tools/scripts/update-bench-docs.aln --check`
