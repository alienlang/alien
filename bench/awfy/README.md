# Alien Are We Fast Yet (AWFY 11-Benchmark Suite)

Self-contained, reproducible implementation of **11 of the 14** canonical **Are We Fast Yet** (`smarr/are-we-fast-yet`) workloads (`CD`, `Havlak`, and `Json` `.aln` implementations are checked in under `bench/awfy/aln/` and currently trail matched flat-arena C by **1.7x**, **4.0x**, and **1.9x-2.4x**; `Active WIP` before promoting to 14/14) across 8 native and JIT runtimes: **Alien (`-O2`, portable static zero-libc ELF64 with full bounds, overflow, and stack safety plus runtime CPUID-gated AVX2 dispatch)**, **C (`clang -O3 -ffp-contract=off -std=c11`)**, **C++ (`clang++ -O3 -ffp-contract=off -std=c++17`)**, **Rust (`rustc -O`, bounds-checked slices/Vecs, zero `unsafe`)**, **OCaml (`ocamlopt 5.5.2 +flambda -O3`)**, **Go (`go build`)**, **Node.js (V8 JIT)**, and **Bun (JavaScriptCore JIT)**.

All 8 runtimes implement matched algorithms (including matched switch-dispatched `Richards` and `DeltaBlue`, unboxed local float refs in OCaml `Mandelbrot`, closure-free recursive backtracking in OCaml `Queens`, and functional pile lists in OCaml `Towers`, so no competing baseline is handicapped by extra virtual-dispatch indirection ) and verify exact AWFY checksums on every warmup and measured iteration.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/bench/awfy-geomean-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/bench/awfy-geomean-light.svg"><img src="../../docs/assets/bench/awfy-geomean-light.svg" alt="Are We Fast Yet 11-Benchmark 8-Language Geomean" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/bench/awfy-kernels-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/bench/awfy-kernels-light.svg"><img src="../../docs/assets/bench/awfy-kernels-light.svg" alt="Are We Fast Yet Highlight Kernels" width="390"></picture>
</p>

## Overall 11-Benchmark Geometric Mean (`bench/awfy/results.json`)

Measured across 3 warmup + 9 measured rounds per benchmark pinned to quiet idle physical x86-64 Linux core 44 (`dirty: false`, commit `136f3d5da`, rotated per-kernel runtime execution order; `clang/clang++ 23.1.3`, `rustc 1.100.1`, `ocamlopt 5.5.2 (+flambda)`, `go 1.27.3`, `Node.js v24.19.0`, `Bun 1.3.11`; schema stores per-benchmark medians only without raw per-round sample arrays):

**11 of 11 `#1` across the checked-in 8-runtime Clang matrix (`clang 23.1 -O3`; see GCC and custom-arena C comparisons below):**

- **Alien (`-O2`) vs Bun 1.3 (JSC JIT):** **3.39x faster** overall geometric mean (`3.387x`), sweeping **11 of 11** benchmarks (every margin `>= 1.79x`).
- **Alien (`-O2`) vs Node.js v24 (V8 JIT):** **3.11x faster** overall geometric mean (`3.113x`), sweeping **11 of 11** benchmarks (every margin `>= 1.90x`).
- **Alien (`-O2`) vs OCaml 5.5.2 (`ocamlopt +flambda -O3`):** **2.54x faster** overall geometric mean (`2.542x`), sweeping **11 of 11** benchmarks with every margin `>= 1.71x` (`Storage` **4.73x**, `Mandelbrot` **3.32x**, `DeltaBlue` **3.18x**, `Sieve` **3.12x**, `Towers` **2.75x**, `Queens` **2.57x**, `Richards` **2.09x**, `Permute` **2.08x**, `Bounce` **1.88x**, `List` **1.87x**, `NBody` **1.71x**).
- **Alien (`-O2`) vs Go 1.27:** **2.21x faster** overall geometric mean (`2.210x`), sweeping **11 of 11** benchmarks with every margin `>= 1.19x`.
- **Alien (`-O2`) vs Rust 1.100 (`rustc -O`):** **1.86x faster** overall geometric mean (`1.862x`), sweeping **11 of 11** benchmarks with every margin `>= 1.14x` (`Storage` **9.87x**, `Mandelbrot` **3.34x**, `Towers` **2.36x**, `List` **1.80x**, `DeltaBlue` **1.64x**, `Richards` **1.41x**, `Queens` **1.37x**, `Permute` **1.30x**, `NBody` **1.21x**, `Sieve` **1.17x**, `Bounce` **1.15x**).
- **Alien (`-O2`) vs C++ (`clang++ 23.1.3 -O3`):** **1.53x faster** overall geometric mean (`1.527x`) against hand-devirtualized unchecked C++, sweeping **11 of 11** benchmarks with every margin `>= 1.04x` (`Storage` **5.39x**, `Mandelbrot` **3.37x**, `NBody` **1.63x**, `Permute` **1.30x**, `Queens` **1.24x**, `DeltaBlue` **1.22x**, `Towers` **1.19x**, `Sieve` **1.15x**, `List` **1.14x**, `Bounce` **1.12x**, `Richards` **1.04x**).
- **Alien (`-O2`) vs C (`clang 23.1.3 -O3`):** **1.46x faster** overall geometric mean (`1.459x`) against portable unchecked C11, leading all **11 of 11** checked-in `clang 23.1 -O3` rows (`Mandelbrot` **3.33x**, `Storage` **2.90x**, `Sieve` **1.80x**, `NBody` **1.64x**, `Permute` **1.28x**, `Towers` **1.19x**, `List` **1.13x**, `Bounce` **1.12x**, `Queens` **1.09x**, `DeltaBlue` **1.04x**, `Richards` **1.02x**).

### Compiler-Flag, Allocator & 14/14 Fairness Audit (`bench/awfy/fairness_results.json`)

Reproducible via `./build/alien-run bench/awfy/run_fairness.aln --rounds 9 --pin <CPU> --gcc <GCC>` (`bench/awfy/c/awfy.c` + `bench/awfy/fairness/*.aln`), measured across 3 warmup + 9 measured rounds pinned to a quiet physical x86-64 AMD EPYC-Genoa core (CPU 180, commit `70fb1325`, rotated execution order, 100% checksum verified) with `clang 23.1.3 -O3` and `gcc 15.2.1 -O3` (`-ffp-contract=off -std=c11`, plus `-march=native`):

- **Portable x86-64 binaries vs `-march=native`:** Every AOT baseline in `run.aln` (`Alien -O2`, `clang -O3`, `clang++ -O3`, `rustc -O`, `ocamlopt -O3`, `go build`) emits a portable x86-64 executable; Alien uses runtime CPUID-gated AVX2 dispatch on `Mandelbrot` and `NBody` while keeping a single portable binary. On Genoa, `clang 23 -O3 -march=native` speeds up `NBody` (`16.54 -> 15.05 ms`) while regressing `Bounce` (`8.37 -> 24.35 ms`); `gcc 15 -O3 -march=native` auto-vectorizes `Bounce` to **`4.868 ms`** (**2.18x** faster than Alien `10.598 ms`, Active WIP).
- **Alternative C compilers (`gcc 11 -O3` & `gcc 15 -O3`):**
  - On the reproducible 14/14 harness (`70fb1325`, where `PermuteNoFold` provides a non-constant caller to `permute_rec`), Alien `-O2` achieves **1.385x** vs `clang 23.1.3 -O3` (`9/11` wins on Genoa) and **1.286x** vs `gcc 15.2.1 -O3` (`7/11` wins; **1.294x** on 10 kernels excluding `Permute`, and **0.995x** virtual tie on the 7 scalar non-SIMD non-allocating kernels `Richards`, `DeltaBlue`, `Sieve`, `Queens`, `Towers`, `Bounce`, `List`).
  - In standalone 11-kernel `awfy.c` without a non-constant caller to `permute_rec` (`9a218085`), GCC 15's IPA-CP specializes `permute_rec(6)` (`permute_rec.constprop.3`) and constant-folds depths 3/4/5 into `0.039 ms` (`0.773x` all-11 geomean; `1.322x` on the remaining 10 kernels; `1.206x` vs `gcc 11.5 -O3`).
- **Allocator fairness (`Storage`, `inner=1000`, depth-7 quadtree, verifies `5461` nodes):**
  - **C (`clang 23 -O3`, upstream `malloc`/`calloc` + `free`):** **81.961 ms** (`gcc 15`: **83.299 ms**).
  - **Alien (`-O2`, default bump-pointer nursery):** **27.098 ms** (**3.03x** faster than `malloc` C).
  - **C (`clang 23 -O3`, bump-pointer arena with zeroed leaves matching `calloc`):** **18.355 ms** (**1.48x faster** than Alien default nursery; `gcc 15` emits a PLT `memset` per small leaf at `43.387 ms`).
  - **C (`clang 23 -O3`, bump-pointer arena without leaf zeroing):** **14.672 ms** (`gcc 15`: **15.147 ms**; **1.85x faster** than Alien default nursery).
  - **Alien (`-O2`, scoped `with-arena` via `bench/awfy/fairness/StorageArena.aln`):** **35.910 ms** (**32.5% slower** than Alien default nursery, Active WIP: `rt_b_vec_make` in `src/xa_air_rt_w1_data_str.aln` currently bails out to `rt_w1d_vec_make_slow` whenever `arena-depth != 0` even for non-pointer `nil` init, plus `(vec-make n nil)` lacks inline AIR-L lowering and mixed `(values any i64 i64)` keeps `build-tree` recursion tagged; 16-byte GC headers add `+23%` memory traffic as the true language-design floor).
- **Full 14/14 AWFY Baseline (`CD`, `Havlak`, `Json` vs Matched Flat-Arena C11, Active WIP):**
  - All 14 canonical AWFY programs are checked into `bench/awfy/aln/` and `bench/awfy/c/awfy.c` with 100% checksum verification (expanding C++/Rust/Go/OCaml/JS to 14/14 and closing Alien's trailing compiler gaps are Active WIP):
    - **`CD`** (`inner=250`, 200 frames, verifies `10830` collisions): Alien **28.010 ms** vs Clang 23 **17.199 ms** (`0.614x`) and GCC 15 **15.895 ms** (`0.567x`).
    - **`Havlak`** (`inner=1500`, 5,213-node CFG, verifies `6102` loops and `chk=80100`): Alien **17.681 ms** vs Clang 23 **4.739 ms** (`0.268x`) and GCC 15 **5.362 ms** (`0.303x`).
    - **`Json`** (`inner=100`, 25,820-byte RAP payload, full DOM + 32-slot `HashIndexTable`, verifies `156` ops): Alien **10.580 ms** vs Clang 23 **5.422 ms** (`0.512x`) and GCC 15 **4.852 ms** (`0.459x`).
  - **14/14 geomean sensitivity:** **1.083x** vs Clang 23 (`9/14` wins) and **1.016x** vs GCC 15 (`7/14`) with upstream `malloc` `Storage`; **1.056x** / **1.003x** on 13/14 excluding `Permute`; **0.941x** (`7/13`) vs Clang 23 and **0.893x** (`5/13`) vs GCC 15 on 13/14 with zeroed bump-arena C `Storage`.
- **Idiomatic Microbenchmarks (`bench/awfy/fairness/Micro*.aln` vs `bench/awfy/c/awfy.c`):**
  - **Tight integer loop (`50M` steps, checksum `26842625133000448`):** Alien default arbitrary-precision checked `+`/`*` runs **104.306 ms** (**1.37x slower** than Clang 23 `76.170 ms`, **1.24x slower** than GCC 15 `84.423 ms`); explicit 61-bit `fx+`/`fx*` closes to **84.254 ms** (matching GCC 15 `84.423 ms` at `1.002x`, `1.11x` behind Clang 23).
  - **Array transform (`1M` `i32` elements x `100` reps, checksum `536238367997536`):** Alien scalar FBIP `!i32-vec` loop runs **85.377 ms**, vs auto-vectorized portable SSE2 C (`17.243 ms` Clang 23 [`4.95x`], `21.764 ms` GCC 15 [`3.92x`]) and `-march=native` C (`5.705 ms` Clang 23 [`14.97x`], `5.153 ms` GCC 15 [`16.57x`]).

## Per-Benchmark Breakdown (Lower Is Better)

- **`Storage`** (`inner=1000`, depth-7 quadtree allocation & GC stress, verifies `5461` nodes):
  - **Alien (`-O2`): 36.05 ms** (**#1 overall**: **2.90x** C `104.42 ms`, **5.39x** C++ `194.38 ms`, **9.87x** Rust `356.00 ms`, **4.73x** OCaml `170.37 ms`, **11.63x** Go `419.13 ms`, **1.92x** Node/V8 `69.19 ms`, **2.91x** Bun/JSC `105.07 ms`).
- **`Mandelbrot`** (`inner=500`, bit-packed `f64` escape loop, verifies `3233055`):
  - **Alien (`-O2`): 14.04 ms** (**#1 overall** via runtime-CPUID-gated 4-wide AVX2 lockstep early-exit `f64` SIMD: **3.33x** C `46.70 ms`, **3.37x** C++ `47.24 ms`, **3.34x** Rust `46.89 ms`, **3.32x** OCaml `46.60 ms`, **3.34x** Go `46.90 ms`, **3.32x** Node/V8 `46.55 ms`, **3.31x** Bun/JSC `46.38 ms`).
- **`NBody`** (`inner=250000`, 5-body `f64` orbital physics, exact IEEE-754 energy):
  - **Alien (`-O2`): 11.92 ms** (**#1 overall** via dual-dispatch AVX2 4-wide `vsqrtpd`/`vdivpd` SLP: **1.64x** C `19.61 ms`, **1.63x** C++ `19.39 ms`, **1.21x** Rust `14.43 ms`, **1.71x** OCaml `20.42 ms`, **1.72x** Go `20.56 ms`, **1.97x** Node/V8 `23.49 ms`, **2.83x** Bun/JSC `33.79 ms`).
- **`Sieve`** (`inner=3000`, 5,000-element prime sieve, verifies `669` primes):
  - **Alien (`-O2`): 17.91 ms** (**#1 overall**: **1.80x** C `32.23 ms`, **1.15x** C++ `20.61 ms`, **1.17x** Rust `20.88 ms`, **3.12x** OCaml `55.78 ms`, **2.08x** Go `37.32 ms`, **3.51x** Node/V8 `62.92 ms`, **2.95x** Bun/JSC `52.82 ms`).
- **`Permute`** (`inner=1000`, recursive 6-element permutation, verifies `8660` calls):
  - **Alien (`-O2`): 12.85 ms** (**#1 overall**: **1.28x** C `16.39 ms`, **1.30x** C++ `16.64 ms`, **1.30x** Rust `16.75 ms`, **2.08x** OCaml `26.71 ms`, **1.72x** Go `22.07 ms`, **4.67x** Node/V8 `59.96 ms`, **4.90x** Bun/JSC `62.99 ms`).
- **`Towers`** (`inner=600`, 13-disk linked-list Towers of Hanoi, verifies `8191` moves):
  - **Alien (`-O2`): 10.45 ms** (**#1 overall**: **1.19x** C `12.46 ms`, **1.19x** C++ `12.45 ms`, **2.36x** Rust `24.63 ms`, **2.75x** OCaml `28.70 ms`, **1.50x** Go `15.65 ms`, **7.25x** Node/V8 `75.71 ms`, **7.67x** Bun/JSC `80.10 ms`).
- **`List`** (`inner=1500`, recursive cons-cell Tak, verifies `length=10`):
  - **Alien (`-O2`): 18.66 ms** (**#1 overall**: **1.13x** C `21.11 ms`, **1.14x** C++ `21.23 ms`, **1.80x** Rust `33.49 ms`, **1.87x** OCaml `34.92 ms`, **1.21x** Go `22.53 ms`, **2.50x** Node/V8 `46.63 ms`, **2.36x** Bun/JSC `44.02 ms`).
- **`Bounce`** (`inner=1500`, 100-ball physics x 50 steps, verifies `1331` bounces):
  - **Alien (`-O2`): 12.28 ms** (**#1 overall**: **1.12x** C `13.80 ms`, **1.12x** C++ `13.69 ms`, **1.15x** Rust `14.07 ms`, **1.88x** OCaml `23.10 ms`, **2.04x** Go `25.04 ms`, **2.29x** Node/V8 `28.12 ms`, **3.43x** Bun/JSC `42.08 ms`).
- **`Queens`** (`inner=1000`, 8-queens recursive backtracking x 10):
  - **Alien (`-O2`): 6.08 ms** (**#1 overall**: **1.09x** C `6.65 ms`, **1.24x** C++ `7.56 ms`, **1.37x** Rust `8.35 ms`, **2.57x** OCaml `15.59 ms`, **2.12x** Go `12.90 ms`, **6.27x** Node/V8 `38.12 ms`, **5.27x** Bun/JSC `32.03 ms`).
- **`DeltaBlue`** (`inner=12000`, incremental constraint solver, `chainTest` + `projectionTest`):
  - **Alien (`-O2`): 6.12 ms** (**#1 overall**: **1.04x** C `6.37 ms`, **1.22x** C++ `7.48 ms`, **1.64x** Rust `10.05 ms`, **3.18x** OCaml `19.46 ms`, **2.74x** Go `16.79 ms`, **2.62x** Node/V8 `16.06 ms`, **2.92x** Bun/JSC `17.86 ms`; closed to outright `#1` via exact-CFG `sext32`/dead-`mov` elimination, loop-carried STLF 4x unrolling, and loop-carried affine-FMA repeated-index caching).
- **`Richards`** (`inner=10`, OS task-scheduler simulation, verifies `23246` packets and `9297` holds):
  - **Alien (`-O2`): 3.58 ms** (**#1 overall**: **1.02x** C `3.64 ms`, **1.04x** C++ `3.74 ms`, **1.41x** Rust `5.04 ms`, **2.09x** OCaml `7.49 ms`, **1.19x** Go `4.27 ms`, **1.90x** Node/V8 `6.80 ms`, **1.79x** Bun/JSC `6.42 ms`).

## Reproduce

- Run the 11-of-14 8-runtime benchmark suite pinned to an idle physical core (requires `ocamlopt` 5.5+ with Flambda on `PATH`, or pass `--allow-no-flambda`) and regenerate `bench/awfy/results.json` and the four Light/Dark SVGs:
  `./build/alien-run bench/awfy/run.aln --rounds 9 --pin 44`
- Run the full **14-of-14 GCC-vs-Clang, `Storage`-arena, and microbenchmark fairness audit** and regenerate `bench/awfy/fairness_results.json`:
  `./build/alien-run bench/awfy/run_fairness.aln --rounds 9 --pin 12 --gcc gcc`
- Verify the four SVG cards match `bench/awfy/results.json` with zero drift:
  `./build/alien-run bench/awfy/gen_charts.aln --root . --check`
- Verify all repository benchmark SVGs including the AWFY cards:
  `./build/alien-run tools/scripts/update-bench-docs.aln --check`
