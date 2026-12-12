# Alien Are We Fast Yet (AWFY 11-Benchmark Suite)

Self-contained, reproducible implementation of the 11 canonical **Are We Fast Yet** (`smarr/are-we-fast-yet`) workloads across 6 native and JIT runtimes: **Alien (`-O2`, static zero-libc ELF64 with full bounds, overflow, and stack safety)**, **C++ (`clang++ -O3 -ffp-contract=off -std=c++17`)**, **Rust (`rustc -O`, bounds-checked slices/Vecs, zero `unsafe`)**, **Go (`go build`)**, **Node.js (V8 JIT)**, and **Bun (JavaScriptCore JIT)**.

All 6 runtimes implement matched algorithms (including matched switch-dispatched `Richards` and `DeltaBlue` so no competing baseline is handicapped by extra virtual-dispatch indirection) and verify exact AWFY checksums on every warmup and measured iteration.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/bench/awfy-geomean-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/bench/awfy-geomean-light.svg"><img src="../../docs/assets/bench/awfy-geomean-light.svg" alt="Are We Fast Yet 11-Benchmark 6-Language Geomean" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/bench/awfy-kernels-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/bench/awfy-kernels-light.svg"><img src="../../docs/assets/bench/awfy-kernels-light.svg" alt="Are We Fast Yet Highlight Kernels" width="390"></picture>
</p>

## Overall 11-Benchmark Geometric Mean (`bench/awfy/results.json`)

Measured across 3 warmup + 9 measured rounds per benchmark on x86-64 Linux (`clang++ 23.1.3`, `rustc 1.99.1`, `go 1.27.3`, `Node.js v24.19.0`, `Bun 1.3.11`):

- **Alien (`-O2`) vs Bun 1.3 (JSC JIT):** **1.96x faster** overall geometric mean.
- **Alien (`-O2`) vs Node.js v24 (V8 JIT):** **1.72x faster** overall geometric mean.
- **Alien (`-O2`) vs Go 1.27:** **1.26x faster** overall geometric mean.
- **Alien (`-O2`) vs Rust 1.99 (`rustc -O`):** **0.97x** overall geometric mean (within **3.5%** of LLVM 20 while compiling in ~40 ms with zero external toolchain).
- **Alien (`-O2`) vs C++ (`clang++ 23.1.3 -O3`):** **0.83x** overall geometric mean against hand-devirtualized unchecked C++ (`Storage`, `List`, `NBody`, and `Mandelbrot` match or beat C++; against the official OO `smarr/are-we-fast-yet/benchmarks/C++` harness with virtual `Task`/`Constraint` dispatch, Alien runs **1.07x faster** overall geomean).

## Per-Benchmark Breakdown (Lower Is Better)

- **`Storage`** (`inner=1000`, depth-7 quadtree allocation & GC stress, verifies `5461` nodes):
  - **Alien (`-O2`): 39.5 ms** (**#1 overall**: **4.88x** C++ `192.6 ms`, **9.02x** Rust `356.0 ms`, **16.40x** Go `647.0 ms`, **1.89x** Node/V8 `74.4 ms`, **3.02x** Bun/JSC `119.2 ms`).
- **`List`** (`inner=1500`, recursive cons-cell Tak, verifies `length=10`):
  - **Alien (`-O2`): 20.2 ms** (**#1 overall**: **1.06x** C++ `21.5 ms`, **1.67x** Rust `33.8 ms`, **1.20x** Go `24.3 ms`, **2.32x** Node/V8 `47.0 ms`, **2.32x** Bun/JSC `46.9 ms`).
- **`NBody`** (`inner=250000`, 5-body `f64` orbital physics, exact IEEE-754 energy):
  - **Alien (`-O2`): 19.3 ms** (**1.02x** faster than C++ `19.7 ms`, **1.21x** Go `23.4 ms`, **1.23x** Node/V8 `23.8 ms`, **1.75x** Bun/JSC `33.6 ms`; Rust `-O` `13.3 ms` via full 5-body constant-trip unrolling, `Active WIP (optimization in progress)`).
- **`Mandelbrot`** (`inner=500`, bit-packed `f64` escape loop, verifies `3233055`):
  - **Alien (`-O2`): 47.5 ms** (tied at the hardware FP latency ceiling with C++ `47.6 ms`, Rust `47.2 ms`, Go `46.9 ms`, Node/V8 `46.6 ms`, Bun/JSC `46.5 ms`).
- **`Sieve`** (`inner=3000`, 5,000-element prime sieve, verifies `669` primes):
  - **Alien (`-O2`): 25.9 ms** (**1.41x** Go `36.6 ms`, **2.55x** Node/V8 `66.1 ms`, **2.24x** Bun/JSC `57.9 ms`; C++ `23.9 ms` / Rust `20.7 ms`, `Active WIP (optimization in progress)`).
- **`DeltaBlue`** (`inner=12000`, incremental constraint solver, `chainTest` + `projectionTest`):
  - **Alien (`-O2`): 12.5 ms** (**1.28x** Go `15.9 ms`, **1.17x** Node/V8 `14.6 ms`, **1.31x** Bun/JSC `16.3 ms`; matched switch-dispatched C++ `7.6 ms` / Rust `9.9 ms`, `Active WIP (optimization in progress)`).
- **`Bounce`** (`inner=1500`, 100-ball physics x 50 steps, verifies `1331` bounces):
  - **Alien (`-O2`): 22.0 ms** (**1.15x** Go `25.4 ms`, **1.67x** Node/V8 `36.8 ms`, **1.93x** Bun/JSC `42.5 ms`; C++ `13.6 ms` / Rust `14.9 ms`, `Active WIP (optimization in progress)`).
- **`Permute`** (`inner=1000`, recursive 6-element permutation, verifies `8660` calls):
  - **Alien (`-O2`): 24.2 ms** (**2.69x** Node/V8 `65.2 ms`, **2.74x** Bun/JSC `66.4 ms`; Go `22.5 ms`, C++ `16.9 ms`, Rust `16.9 ms`; retains full `i32` overflow and stack guards, `Active WIP (optimization in progress)`).
- **`Queens`** (`inner=1000`, 8-queens recursive backtracking x 10):
  - **Alien (`-O2`): 14.6 ms** (**2.57x** Node/V8 `37.5 ms`, **2.35x** Bun/JSC `34.3 ms`; Go `13.6 ms`, C++ `7.4 ms`, Rust `6.5 ms`, `Active WIP (optimization in progress)`).
- **`Richards`** (`inner=10`, OS task-scheduler simulation, verifies `23246` packets and `9297` holds):
  - **Alien (`-O2`): 8.1 ms** (**1.49x** Bun/JSC `12.1 ms`; matched switch-dispatched Node/V8 `7.5 ms`, Rust `5.2 ms`, Go `4.6 ms`, C++ `3.7 ms`, `Active WIP (optimization in progress)`).
- **`Towers`** (`inner=600`, 13-disk linked-list Towers of Hanoi, verifies `8191` moves):
  - **Alien (`-O2`): 32.5 ms** (**2.29x** Node/V8 `74.3 ms`, **2.51x** Bun/JSC `81.4 ms`; Rust `24.7 ms`, Go `16.4 ms`, C++ `14.2 ms`, `Active WIP (optimization in progress)`).

## Reproduce

- Run all 11 benchmarks across all 6 runtimes and regenerate `bench/awfy/results.json` and the four Light/Dark SVGs:
  `./build/alien-run bench/awfy/run.aln --rounds 9`
- Verify the four SVG cards match `bench/awfy/results.json` with zero drift:
  `./build/alien-run bench/awfy/gen_charts.aln --root . --check`
- Verify all repository benchmark SVGs including the AWFY cards:
  `./build/alien-run tools/scripts/update-bench-docs.aln --check`
