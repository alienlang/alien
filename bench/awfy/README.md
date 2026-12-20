# Alien Are We Fast Yet (AWFY 11-Benchmark Suite)

Self-contained, reproducible implementation of **11 of the 14** canonical **Are We Fast Yet** (`smarr/are-we-fast-yet`) workloads across 8 native and JIT runtimes (plus all **14 of 14** checked in under `bench/awfy/aln/` and `bench/awfy/c/awfy.c`, where Alien `-O2` leads **13 of 14** against Clang 23.1.3 `-O3` [**1.705x** geomean, **11/11** classic **1.976x**] and **12 of 14** against GCC 15.2.1 `-O3` [**1.612x** geomean, **11/11** classic **1.850x**], including `#1` across all 4 C arms on `Queens`, `Richards`, `Bounce`, and `CD`, while only `Havlak` [`0.785x`/`0.895x`] remains `> 3%` `Active WIP`): **Alien (`-O2`, portable static zero-libc ELF64 with full bounds, overflow, and stack safety plus runtime CPUID-gated AVX2 dispatch)**, **C (`clang -O3 -ffp-contract=off -std=c11`)**, **C++ (`clang++ -O3 -ffp-contract=off -std=c++17`)**, **Rust (`rustc -O`, bounds-checked slices/Vecs, zero `unsafe`)**, **OCaml (`ocamlopt 5.5.2 +flambda -O3`)**, **Go (`go build`)**, **Node.js (V8 JIT)**, and **Bun (JavaScriptCore JIT)**.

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

Reproducible via `./build/alien-run bench/awfy/run_fairness.aln --rounds 15 --pin <CPU> --gcc <GCC>` (`bench/awfy/c/awfy.c` + `bench/awfy/fairness/*.aln`), measured across 3 warmup + 15 measured rounds pinned to a quiet physical x86-64 AMD EPYC-Genoa core (CPU 51, commit `65d157a08b`, rotated execution order, 100% checksum verified) with `clang 23.1.3 -O3` and `gcc 15.2.1 -O3` (`-ffp-contract=off -std=c11`, plus `-march=native`):

- **Portable x86-64 binaries vs `-march=native`:** Every AOT baseline in `run.aln` (`Alien -O2`, `clang -O3`, `clang++ -O3`, `rustc -O`, `ocamlopt -O3`, `go build`) emits a portable x86-64 executable; Alien uses runtime CPUID-gated AVX2 dispatch while keeping a single portable binary. On Genoa, Alien `-O2` beats both `clang 23 -O3 -march=native` (**13/14**) and `gcc 15 -O3 -march=native` (**13/14**), sweeping `Queens` across all 4 C arms (`4.045 ms`: **1.271x** Clang `-O3` `5.143 ms`, **1.160x** GCC `-O3` `4.691 ms`, **1.372x** Clang-nat `5.550 ms`, and **1.197x** GCC-nat `4.840 ms`), `Bounce` (`4.281 ms`: **1.969x** Clang `-O3` `8.431 ms`, **2.562x** GCC `-O3` `10.970 ms`, **5.745x** Clang-nat `24.595 ms`, and **1.189x** GCC-nat `5.090 ms`), and `Richards` (`2.970 ms`: **1.091x** Clang, **1.072x** GCC, **1.049x** Clang-nat, **1.069x** GCC-nat), trailing `-march=native` only on `Havlak` (`0.766x` Clang-nat / `0.919x` GCC-nat).
- **Alternative C compilers (`clang 23.1.3 -O3` & `gcc 15.2.1 -O3`):**
  - On the reproducible 14/14 harness (`65d157a08b`, where `PermuteNoFold` provides a non-constant caller to `permute_rec`), Alien `-O2` achieves **1.976x** vs `clang 23.1.3 -O3` (`11/11` wins) and **1.850x** vs `gcc 15.2.1 -O3` (`11/11` wins; **1.896x** vs Clang / **1.802x** vs GCC on 10 kernels excluding `Permute`, and **1.528x** vs Clang [`7/7`] / **1.434x** vs GCC [`7/7`] across the 7 scalar non-SIMD non-allocating kernels `Richards`, `DeltaBlue`, `Sieve`, `Queens`, `Towers`, `Bounce`, `List`).
  - On `PermuteNoFold` (`inner=1000`), Alien `-O2` runs **5.501 ms** (**#1 overall**: **2.96x** faster than Clang `16.293 ms` and **1.34x** faster than GCC `7.370 ms`).
- **Allocator fairness (`Storage`, `inner=1000`, depth-7 quadtree, verifies `5461` nodes):**
  - **Alien (`-O2`, scoped `with-arena` via `bench/awfy/fairness/StorageArena.aln`):** **11.890 ms** (**#1 overall**, beating all 4 C allocators: **1.23x** faster than unzeroed C bump-arena Clang `14.682 ms`, **1.28x** faster than unzeroed GCC `15.178 ms`, **1.54x** faster than zeroed C bump-arena Clang `18.315 ms`, **3.65x** faster than zeroed GCC `43.454 ms`, and **7.25x** faster than upstream `malloc` Clang `86.159 ms` / **7.62x** GCC `90.617 ms`).
  - **Alien (`-O2`, default bump-pointer nursery):** **14.220 ms** (**6.06x** faster than `malloc` Clang `86.159 ms`, **6.37x** faster than `malloc` GCC `90.617 ms`, and **1.29x** faster than zeroed C bump-arena Clang `18.315 ms`).
- **Full 14/14 AWFY Baseline (`CD`, `Havlak`, `Json` vs Matched Flat-Arena C11):**
  - All 14 canonical AWFY programs are checked into `bench/awfy/aln/` and `bench/awfy/c/awfy.c` with 100% checksum verification:
    - **`CD`** (`inner=250`, 200 frames, verifies `10830` collisions): Alien **15.307 ms** (**#1 vs all 4 C arms**: **1.135x** Clang `-O3` `17.372 ms`, **1.040x** GCC `-O3` `15.924 ms`, **1.109x** Clang-nat `16.983 ms`, **1.069x** GCC-nat `16.357 ms`).
    - **`Json`** (`inner=100`, 25,820-byte RAP payload, full DOM + 32-slot `HashIndexTable`, verifies `156` ops): Alien **5.004 ms** (**1.100x** Clang `-O3` `5.504 ms`, **1.118x** Clang-nat `5.593 ms`, **1.013x** GCC-nat `5.070 ms`, within `+1.0%` near-tie of GCC `-O3` `4.953 ms`).
    - **`Richards`** (`inner=10`, OS task scheduler): Alien **2.970 ms** (**#1 vs all 4 C arms**: **1.091x** Clang `-O3` `3.241 ms`, **1.072x** GCC `-O3` `3.185 ms`, **1.049x** Clang-nat `3.116 ms`, **1.069x** GCC-nat `3.174 ms`).
    - **`Havlak`** (`inner=1500`, 5,213-node CFG, verifies `6102` loops and `chk=80100`, `Active WIP`): Alien **6.106 ms** vs Clang 23 **4.792 ms** (`0.785x`), GCC 15 **5.463 ms** (`0.895x`), Clang-nat **4.680 ms** (`0.766x`), and GCC-nat **5.609 ms** (`0.919x`).
  - **14/14 geomean summary:** **1.705x** vs Clang 23 (`13/14` wins) and **1.612x** vs GCC 15 (`12/14` wins) with upstream `malloc` `Storage`; **1.633x** (`12/13`) / **1.563x** (`11/13`) on 13/14 excluding `Permute`; **1.450x** (`12/13`) vs Clang 23 and **1.382x** (`11/13`) vs GCC 15 on 13/14 with zeroed bump-arena C `Storage`.
- **Idiomatic Microbenchmarks (`bench/awfy/fairness/Micro*.aln` vs `bench/awfy/c/awfy.c`):**
  - **Tight integer loop (`50M` steps, checksum `26842625133000448`):** Alien explicit 61-bit `fx+`/`fx*` runs **34.585 ms** (**#1 overall**: **2.21x** faster than Clang 23 `76.298 ms` and **2.45x** faster than GCC 15 `84.763 ms`); Alien default arbitrary-precision checked `+`/`*` runs **84.982 ms** (matching GCC 15 `84.763 ms`).
  - **Array transform (`1M` `i32` elements x `100` reps, checksum `536238367997536`):** Alien auto-vectorized FBIP `!i32-vec` loop runs **3.585 ms** (**#1 vs all 4 C arms**, **23.8x** faster than pre-vectorization `85.377 ms`: **4.84x** faster than Clang `-O3` `17.345 ms`, **6.12x** faster than GCC `-O3` `21.939 ms`, **1.61x** faster than Clang `-march=native` `5.766 ms`, and **1.45x** faster than GCC `-march=native` `5.182 ms`).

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
