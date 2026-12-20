# Stratified Semi-Naive Datalog Benchmark

Run from the repository root on Linux after building the compiler and tools (`make compiler tools`):

```sh
PATH="$PWD/build:$PATH" ./bench/datalog/run.aln -- --cpu 72 --rounds 5 --reps 3
```

The runner generates deterministic fixtures, verifies that the C reference passes ASan, UBSan, and LSan with zero leaks, checks exact sorted-relation SHA-256 agreement across all six arms (Alien, C, Rust, Go, Node, Python), and reports CPU-pinned medians.

## Workloads

- **`tc` (transitive closure, ~125k tuples):** Semi-naive recursive reachability over a directed graph.
- **`andersen` (points-to analysis, ~136k tuples):** Steensgaard/Andersen-style inclusion constraints with multi-way join rules.
- **`sg` (same-generation + stratified negation, ~82k tuples):** Non-linear recursion with stratified negation filtering.

## Current Results

Latest CPU-84 GCC 15.2.1 medians (`results.json`, 7 rounds x 3 reps, Rust 1.99.1, Go 1.27.3, Node v24.19.0, Python 3.12.15, Clang 21.1.0 C ASan+UBSan+LSan pass, exact 6-language sorted-relation SHA-256 parity, `4.06x` equal-suite geomean vs best native, Alien #1 on 3 of 3 workloads):

- **`tc` (`#1` overall):** Alien **5.12 ms** (**2.93x** vs Rust `15.00 ms`, **3.06x** C `15.66 ms`, **3.53x** Go `18.05 ms`, **6.73x** Node `34.46 ms`, **11.41x** Python `58.44 ms`)
- **`andersen` (`#1` overall):** Alien **10.91 ms** (**9.15x** vs C `99.86 ms`, **9.72x** Rust `106.08 ms`, **12.13x** Go `132.36 ms`, **21.00x** Node `229.09 ms`, **70.67x** Python `771.02 ms`)
- **`sg` (`#1` overall):** Alien **4.23 ms** (**2.49x** vs C `10.53 ms`, **2.53x** Rust `10.69 ms`, **3.07x** Go `12.97 ms`, **8.48x** Node `35.86 ms`, **10.62x** Python `44.94 ms`)
