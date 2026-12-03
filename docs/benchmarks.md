# Alien Benchmarks & Performance

Head-to-head benchmark charts and auto-updated tables comparing **Alien (`-O1` / `-O2`)**, **C11 (`gcc -O0` / `-O2`)**, **Rust (`rustc -O0` / `-O`)**, and **Python (CPython)** across the 4-workload **Mini-Alien** core and **Workload 5: Lean 4 Formal Verifiability**, plus extended Linux x86-64 microbenchmarks.

> **Related docs:** [README](../README.md) · [Docs Index](README.md) · [Language Guide](language-guide.md) · [API Reference](api-reference.md) · [CLI & Tooling](cli-and-tooling.md) · [Verification & Security](verification-and-security.md) · [Internals & Known Issues](internals.md) · [Benchmark Methodology](../bench/BENCHMARK.md)

## Table of Contents

1. [Overview & Methodology](#1-overview--methodology)
2. [Pure Compile Time (Cold Build Only)](#2-pure-compile-time-cold-build-only)
3. [Pure Runtime — Steady-State Execution Only](#3-pure-runtime--steady-state-execution-only)
4. [End-to-End Agent Loop: Cold Compile + Single Run (Small Programs)](#4-end-to-end-agent-loop-cold-compile--single-run-small-programs)
5. [Workload 5: Lean 4 Formal Verifiability](#5-workload-5-lean-4-formal-verifiability)
6. [Code & Compiled Binary Footprint](#6-code--compiled-binary-footprint)
7. [Additional Measured Performance (Linux x86-64)](#7-additional-measured-performance-linux-x86-64)
8. [Reproducing & Auto-Updating](#8-reproducing--auto-updating)

---

## 1. Overview & Methodology

All charts and tables in Sections 2–6 are generated automatically from [`bench/results.json`](../bench/results.json) and [`bench/verify/verif_results.json`](../bench/verify/verif_results.json) by [`scripts/update-bench-docs.py`](../scripts/update-bench-docs.py).

- **Bit-for-bit output parity**: Every execution arm (`Alien -O1`, `Alien -O2`, `C -O0`, `C -O2`, `Rust -O0`, `Rust -O`, `Python`) implements the exact same Mini-Alien parser, static auditor, TCO symbolic evaluator with closures and persistent maps, 4-core parallel batch parser, and dynamic codegen workload, asserted to emit **100% identical stdout**.
- **No artificial handicaps**: C uses chunked bump arenas, FNV-1a interning, persistent 32-way HAMT, `pthreads`, and `dlopen`; Rust uses `SymInterner`, rerootable persistent `HashMap`, `std::thread::scope`, and `cdylib` + `dlopen`; Python uses iterative regex parsing, `ProcessPoolExecutor`, and `exec`; Alien uses 1-token defaults with gradual type hints, 32-way HAMT, `pmap`, scoped `with-arena`, and static zero-libc ELF64 emission.
- **Full specification & history**: See [`bench/BENCHMARK.md`](../bench/BENCHMARK.md) for hardware notes, honest trade-off analysis, and optimization history, and [`bench/SPEC.md`](../bench/SPEC.md) for the exact workload specification.

---

## 2. Pure Compile Time (Cold Build Only)

Cold build latency for the full Mini-Alien core (`1,313–2,835 LOC`), excluding execution time. Alien emits static, zero-libc x86-64 ELF64 binaries directly with no external assembler or linker.

![Pure Compile Time — Cold Build Only](assets/bench-compile-time.svg)

---

## 3. Pure Runtime — Steady-State Execution Only

Excluding all compile time, Alien `-O2` beats `rustc -O` on both AST-heavy workloads (`parse-audit` and `parallel-batch`) via zero-copy `slice`/`sym` scanning, `with-arena` bump allocation, and borrowed fork-join `pmap`, while trailing `gcc -O2` by ~9–30% on the Mini-Alien suite (Python steady-state times are listed in the chart footer and full table so native bars remain uncompressed).

![Pure Runtime — Steady-State Execution Only (Compile Time Excluded)](assets/bench-steady-state.svg)

<!-- BENCH:STEADY_TABLE:START -->
| Workload | **Alien `-O2`** | **Alien `-O1`** | C `-O2` | C `-O0` | Rust `-O` | Rust `-O0` | Python (CPython 3.12) | Alien vs Rust `-O` |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| `parse-audit` (`576,275` nodes) | **109.97 ms** | 214.01 ms | 100.88 ms | 211.00 ms | 200.99 ms | 925.95 ms | 2,009.55 ms | **1.83x** |
| `eval-symbolic` (`50k` TCO + HAMT) | **74.35 ms** | 102.82 ms | 56.99 ms | 91.38 ms | 55.88 ms | 251.56 ms | 1,295.97 ms | 0.75x |
| `parallel-batch` (`56` files, `2,799,384` nodes, 4c) | **147.70 ms** | 232.65 ms | 127.81 ms | 344.61 ms | 339.96 ms | 963.90 ms | 2,454.90 ms | **2.30x** |
| `live-codegen` (`20` fns x `50k`)<sup>1</sup> | — | **30.73 ms** *(1-shot 107.37)* | 1,629.29 ms | 1,650.70 ms | 2,973.53 ms | 2,825.50 ms | 452.91 ms | **96.8x** *(JIT vs fork)* |

Verified bit-for-bit identical stdout across all arms:
- `parse-audit`: `AUDIT defuns=3332 forms=3332 nodes=576275 issues=46`
- `eval-symbolic`: `EVAL (420999161 1700250 (1500 31497000) 156500)`
- `parallel-batch`: `PAR files=56 defuns=18928 forms=18928 nodes=2799384`
- `live-codegen`: `CODEGEN n=20 checksum=13525010`
<!-- BENCH:STEADY_TABLE:END -->

---

## 4. End-to-End Agent Loop: Cold Compile + Single Run (Small Programs)

For AI agents iterating in tight edit -> compile -> run -> verify loops on small programs, wall-clock latency is the sum of cold compile time and a single run (`compile_med + run_med`). Because these workloads run in ~60–340 ms, **compile time dominates** the C `-O2` and Rust `-O` bars — use Sections 2 and 3 above to compare pure compile speed and pure execution speed independently.

![End-to-End Agent Loop: Cold Compile + Single Run (Small Programs)](assets/bench-edit-compile-run.svg)

<!-- BENCH:HEADLINE_TABLE:START -->
| Metric (`Edit -> Compile -> Run`) | **Alien `-O1` / `-O2`** | C `-O0` / `-O2` | Rust `-O0` / `-O` | Python (CPython 3.12) |
|---|---:|---:|---:|---:|
| Cold Compile | **152.8 / 241.6 ms** | 603.3 / 2,328.7 ms | 1,011.2 / 3,887.0 ms | n/a |
| `parse-audit` (`5.40 MB`, `576k` nodes) | **366.8 / 351.6 ms** | 814.3 / 2,429.6 ms | 1,937.2 / 4,088.0 ms | 2,009.5 ms |
| `eval-symbolic` (`50k` TCO + HAMT) | **255.6 / 316.0 ms** | 694.7 / 2,385.7 ms | 1,262.8 / 3,942.8 ms | 1,296.0 ms |
| `parallel-batch` (`56` files, `2.80M` nodes) | **385.4 / 389.3 ms** | 948.0 / 2,456.5 ms | 1,975.1 / 4,226.9 ms | 2,454.9 ms |
| `live-codegen` (`20` fns x `50k`)<sup>1</sup> | **107.4 ms** *(30.7 s/s)* | 2,254.0 / 3,958.0 ms | 3,836.7 / 6,860.5 ms | 452.9 ms |
| Lean 4 Verify (7 thms / hyps / hazards) | **101 LOC / 1 / 0** | 514 LOC / 53 / 967 | manual / 145 | no verifier / 106 |
| Code Size / Binary | **1,313 LOC / 326–351 KB** | 2,835 LOC / 72 KB | 2,452 LOC / 4.82 MB | 1,637 LOC |
<!-- BENCH:HEADLINE_TABLE:END -->

<!-- BENCH:STEADY_SUMMARY:START -->
In pure steady-state runtime (compile time excluded) on the `5.40 MB` corpus, Alien `-O2` beats `rustc -O` by **1.83x** on `parse-audit` (`110.0` vs `201.0 ms`) and **2.30x** on `parallel-batch` (`147.7` vs `340.0 ms`, zero-copy `pmap` + `with-arena`), and trails `gcc -O2` by 9–16% (`100.9` / `127.8 ms`), while compiling **9.6x–25.4x faster** than C `-O2` / Rust `-O`.
<!-- BENCH:STEADY_SUMMARY:END -->

<sup>1</sup> *`live-codegen` methodology note: `live-codegen` is not a like-for-like compiler comparison. Alien runs an in-process W^X JIT (host binary compile time excluded from steady-state; `1-shot` is the single `--jit-aln` invocation), whereas the C and Rust arms fork `cc`/`rustc` + `dlopen` to compile the 20 generated functions. The ratio measures dynamic-codegen latency rather than general compiler throughput. Python has no separate compile step (`n/a`).*

---

## 5. Workload 5: Lean 4 Formal Verifiability

Pure-by-default semantics (no mutable globals, no pointer aliasing, no `unsafe` blocks, no signed-overflow UB) let `build/alien-lean` mechanically extract unmodified Alien source directly into kernel-checked **Lean 4** (`0 sorry`, `0 sorryAx`), eliminating the manual heap, aliasing, framing, and `int64_t` overflow hypotheses required to verify C11 code.

![Workload 5: Lean 4 Formal Verifiability](assets/bench-verification.svg)

<!-- BENCH:VERIF_TABLE:START -->
#### Static Verification-Surface Audit (`bench/mini_alien.*`)

| Verification-Surface Metric | **Alien `--pure`** | Rust | C11 | Python |
|---|---:|---:|---:|---:|
| Total LOC / Functions | **1,313 / 79** | 2,452 / 44 | 2,835 / 90 | 1,637 / 95 |
| Mutable globals | **0** | 0 | 0 *(1 atomic)* | 2 |
| Mutating bindings / `RefCell` | **0** | 123 `mut` + 10 `RefCell` | unmanaged | 103 mut sites |
| Raw ptr derefs / `malloc`+`free` | **0 / 0** | 1 / 0 | 715 / 18 | 0 / 0 |
| `unsafe` blocks / FFI (`dlopen`) | **0 / 0** | 2 / 9 | ALL* / 4 | 0 / 0 |
| Signed `int64_t` overflow UB sites | **0** | 0 | 230 | 0 |
| Dynamic `exec`/`eval` | **0** | 0 | 0 | 1 |
| **Total counted hazards** | **0** | 145 | 967 | 106 |
| Compiler pure enforcement | **YES** | no | no | no |
| Direct 1-to-1 Lean 4 extraction | **YES (`3.47 ms`)** | no *(Charon/Aeneas)* | no *(CompCert/VST)* | no |

*\*C11 has no safe/unsafe boundary; raw pointers and undefined behavior apply throughout.*

#### Live Lean 4.36.0 Kernel Proof Comparison (7/7 Universal Theorems)

| Lean 4.36.0 Metric | **Alien `--pure`** | C11 Machine Model | Ratio (C11 / Alien) |
|---|---:|---:|---:|
| Mechanical AST -> Lean 4 extraction | **3.47 ms** *(924 LOC auto)* | manual | automated |
| Handwritten Lean 4 proof/model LOC | **101 LOC** *(76 code LOC)* | 514 LOC *(423 code LOC)* | **5.09x** *(5.57x code)* |
| Total Lean LOC (auto + handwritten) | 1,025 LOC | 514 LOC | 0.50x |
| Side-condition hypotheses (7 thms) | **1** *(`k1 != k2` only)* | 53 *(ptr/alias/frame/UB)* | **53.0x** |
| Kernel result (`#print axioms`) | **7/7 PASS (+1 cor.) (`0 sorry`)** | 7/7 PASS (`0 sorry`) | exact parity |

In addition to the 7 benchmark theorems, `make verify` kernel-checks **504 formal theorems** across 6 compiler/security/GC/actor/macro suites (including **53/53** certified E-graph optimizer laws) with **0 `sorry`** and **0 `sorryAx`**.
<!-- BENCH:VERIF_TABLE:END -->

---

## 6. Code & Compiled Binary Footprint

Alien's 1-token polymorphic defaults and pure S-expression ASTs produce the most compact source implementation (minimizing agent context/token cost) while emitting standalone, fully static zero-libc ELF64 executables that need only the Linux kernel.

![Alien vs C, Rust, and Python Code and Binary Footprint](assets/bench-code-and-binary.svg)

<!-- BENCH:CODE_TABLE:START -->
| Arm | Compile (med) | Compile (min) | Binary Size | Deps (`ldd`) | Source LOC | Source Bytes | Est. LLM Tokens |
|---|---:|---:|---:|---|---:|---:|---:|
| **Alien (`-O1`)** | **152.78 ms** | 128.05 ms | **326.5 KB** | **static (0 libc)** | **1,313** | **52.2 KB** | **~13,046** |
| **Alien (`-O2`)** | **241.63 ms** | 238.37 ms | **351.1 KB** | **static (0 libc)** | **1,313** | **52.2 KB** | **~13,046** |
| Python (CPython 3.12) | n/a | n/a | n/a | CPython 3.12 | 1,637 | 52.7 KB | ~13,174 |
| C11 (`gcc -O0`) | 603.34 ms | 585.75 ms | 82.5 KB | dynamic (1 libs) | 2,835 | 94.0 KB | ~23,505 |
| C11 (`gcc -O2`) | 2,328.71 ms | 2,239.53 ms | 72.2 KB | dynamic (1 libs) | 2,835 | 94.0 KB | ~23,505 |
| Rust (`rustc -O0`) | 1,011.21 ms | 1,009.39 ms | 5.26 MB | dynamic (2 libs) | 2,452 | 90.2 KB | ~22,540 |
| Rust (`rustc -O`) | 3,886.97 ms | 3,649.82 ms | 4.82 MB | dynamic (2 libs) | 2,452 | 90.2 KB | ~22,540 |
<!-- BENCH:CODE_TABLE:END -->

---

## 7. Additional Measured Performance (Linux x86-64)

Extended measurements covering AVX2+FMA3 SIMD kernels, affine FBIP mutation, persistent HAMT maps, native `clone` actors, the warm `AF_UNIX` compile daemon, and Stage-2 self-hosting (also mirrored in [Internals — Additional Measured Performance](internals.md#additional-measured-performance)):

| Benchmark | Baseline | Alien Native ELF64 | Speedup |
|---|---:|---:|---:|
| Real workloads vs `gcc -O2` (5/5 won) | `0.109`–`37.6 ms` | **`0.043`–`8.90 ms`** | **`2.28x`–`5.65x`** |
| Compile speed vs `gcc -O2` | `2.0`–`15.8 s` | **`24.0`–`45.7 ms`** | **`44x`–`213x`** |
| Live in-process W^X `(xa-jit-call ...)` | N/A | **`0.605 ms / call`** | strict W^X |
| 2k-key lookup (10k ops) | `89.4 ms` (`assoc`) | **`< 1.9 ms`** (32-way HAMT) | **`47x+`** |
| 130-field update (50k ops) | `84.1 ms` (list) | **`6.555 ms`** (`vec-set`) | **`12.8x`** |
| 67-way dispatch (2M ops) | `56.8 ms` (`cond`) | **`17.73 ms`** (`case` O(1)) | **`3.20x`** |
| Multicore GC-heavy (4M allocs, `--pure`) | `32.1 ms` (1 core) | **`14.17 ms`** (2 cores) | **`2.26x`** |
| 10,000-msg MPSC+futex ring (64KB GC) | N/A | **`47.1 ms`** (`212k+ msg/s`) | lock-free |
| 2-Proc TCP + Remote `(xa-jit-call)` (pre-hardening; the example now authenticates and uses `xa-jit-sandbox`) | N/A | **`13.2 ms`** end-to-end | horizontal JIT |
| 76-Module Warm `.xao` Link (`11.5 MB` ELF) | `1,429–1,885 ms` (Py) | **`220 ms`** (`alien-link`) | **`6.5x`–`8.6x`** |
| Stage-2 Self-Host (`3,204` defuns, `5.2 MB`) | `~450 s` (VM) | **`~500 ms`** | **`~900x`** |
| Full 19-Phase Verification Suite | `~450 s` (Py) | **`~140 s`** (`alien-test`) | **`~3.2x`** |
| Single-File `parse_audit` (`4.22 MB`, `398k` nodes) | `69.1 ms` C-O2 / `136.4 ms` Rust | **`61.9 ms`** (min `56.2 ms`) | **beats C-O2 & 2.2x Rust** |
| Unboxed `vec3` + LICM + 4x Unroll (`2M`) | `2.80 ms` C-O2 | **`2.97 ms`** (min `2.86 ms`) | **matches C-O2** |
| 256-bit AVX2+FMA `f64-vec-dot` (`10k x 2k`) | `28.2 ms` C-O2 / `7.21 ms` C-O3 | **`4.64–5.52 ms`** | **`5.1x` / `1.3x+`** |
| 4x AVX2+FMA FBIP `axpy` (`10k x 2k`) | `13.8 ms` C-O2 / `4.91 ms` C-O3 | **`5.20 ms`** (min `4.76 ms`) | **`2.65x` vs C-O2** |
| Flat-Vector FBIP `i64-vec` fill (`5,000`) | `30.90 ms` (`-O1`) | **`0.149 ms`** (`-O2`, 0 GC) | **`207x`** |
| HAMT FBIP `map-put` (`50k` updates / `20k` ins) | `30.1 / 11.8 ms` (`-O1`) | **`2.97 / 4.63 ms`** (`-O2`) | **`10.1x` / `2.54x`** |
| Multicore `parallel_batch` (`56` files, 4c) | `86.9 ms` C-O2 / `193.3 ms` Rust | **`79.8 ms`** (min `75.0 ms`) | **beats C-O2 & 2.4x Rust** |
| Pure-Alien `AF_UNIX` Daemon (`--fast` / `--eval-fast`) | `~83 ms` cold | **`29.2 ms` / `0.7 ms`** | zero-fork RPC |

---

## 8. Reproducing & Auto-Updating

Running `make bench` or `make verify` automatically refreshes the SVG charts and delimited Markdown tables whenever full results are written:

```bash
make all                  # Build self-hosted compiler + all 12 native tools
make bench                # Workloads 1-4 (writes bench/results.json + updates charts/docs)
make verify               # Workload 5 Lean 4 proofs (writes verif_results.json + updates charts/docs)
make update-bench-docs    # Regenerate docs/assets/bench-*.svg + README.md + docs/benchmarks.md
```

Check whether committed charts and tables match the latest JSON data (zero external dependencies; stdlib-only Python 3):

```bash
python3 scripts/update-bench-docs.py --check
```

To run `bench/run_bench.sh` or `bench/verify/run_verify.sh` without modifying documentation files, pass `UPDATE_BENCH_DOCS=0`.
