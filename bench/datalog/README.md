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

Latest CPU-140 GCC 15.2.1 medians (`results.json`, C ASan+UBSan+LSan pass, Alien #1 on 3 of 3 workloads):

- **`tc`:** Alien **3.98 ms** (#1 vs Rust 15.31 ms, C 15.81 ms, Go 18.08 ms, Node 33.96 ms, Python 55.04 ms)
- **`andersen`:** Alien **10.47 ms** (#1 vs C 101.31 ms, Rust 109.79 ms, Go 132.14 ms, Node 232.64 ms, Python 804.81 ms)
- **`sg`:** Alien **4.28 ms** (#1 vs C 10.58 ms, Rust 10.87 ms, Go 13.22 ms, Node 35.21 ms, Python 48.21 ms)
