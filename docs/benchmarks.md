# Alien Benchmarks & Performance

Head-to-head benchmark charts and auto-updated tables comparing **6 languages** (**Alien (`-O1` / `-O2`)**, **C11 (`gcc -O0` / `-O2`)**, **Rust (`rustc -O0` / `-O`)**, **Go**, **Erlang/OTP (BEAM)**, and **Python (CPython)**) across the 4-workload **Mini-Alien** core, **Workload 5: Lean 4 Formal Verifiability**, and **Agent Token Efficiency & Code Compactness**, plus extended Linux x86-64 microbenchmarks.

> **Related docs:** [README](../README.md) · [Docs Index](README.md) · [Language Guide](language-guide.md) · [API Reference](api-reference.md) · [CLI & Tooling](cli-and-tooling.md) · [Verification & Security](verification-and-security.md) · [Internals & Known Issues](internals.md) · [Benchmark Methodology](../bench/BENCHMARK.md)

## Table of Contents

1. [Overview & Methodology](#1-overview--methodology)
2. [Compile Time](#2-compile-time)
3. [Runtime Comparison](#3-runtime-comparison)
4. [Workload 5: Lean 4 Formal Verifiability](#4-workload-5-lean-4-formal-verifiability)
5. [Token Efficiency, Code & Binary Footprint](#5-token-efficiency-code--binary-footprint)
   - [5.1 Agent Token Efficiency & Code Compactness](#51-agent-token-efficiency--code-compactness)
   - [5.2 Code & Compiled Binary Footprint](#52-code--compiled-binary-footprint)
6. [Additional Measured Performance (Linux x86-64)](#6-additional-measured-performance-linux-x86-64)
7. [Reproducing & Auto-Updating](#7-reproducing--auto-updating)

---

## 1. Overview & Methodology

> **Note:** Alien's compiler, optimizer, and runtime are undergoing active, ongoing optimization, so the numbers on this page are a point-in-time snapshot and may continue to improve as optimizations land.

All 5 charts and all tables in Sections 2–5 are generated automatically from [`bench/results.json`](../bench/results.json) and [`bench/verify/verif_results.json`](../bench/verify/verif_results.json) by [`scripts/update-bench-docs.aln`](../scripts/update-bench-docs.aln) (pure Alien, zero Python).

- **Bit-for-bit output parity**: Every execution arm (`Alien -O1`, `Alien -O2`, `C -O0`, `C -O2`, `Rust -O0`, `Rust -O`, `Go`, `Erlang`, `Python`) implements the exact same Mini-Alien parser, static auditor, TCO symbolic evaluator with closures and persistent maps, 4-core parallel batch parser, and dynamic codegen workload, asserted to emit **100% identical stdout**.
- **No artificial handicaps**: C uses chunked bump arenas, FNV-1a interning, persistent 32-way HAMT, `pthreads`, and `dlopen`; Rust uses `SymInterner`, rerootable persistent `HashMap`, `std::thread::scope`, and `cdylib` + `dlopen`; Go uses native slices, `sync.WaitGroup` + `GOMAXPROCS=4`, and `go build -buildmode=plugin`; Erlang uses BEAM OTP persistent maps, `spawn_link` with `+S 4:4`, and `compile:forms` + `code:load_binary`; Python uses iterative regex parsing, `ProcessPoolExecutor`, and `exec`; Alien uses 1-token defaults with gradual type hints, 32-way HAMT, [`pmap`](api-reference.md#os-thread-actors--distributed-tcp-nodes), scoped [`with-arena`](language-guide.md#scoped-pure-bump-arenas-with-arena), and static zero-libc ELF64 emission.
- **Full specification & history**: See [`bench/BENCHMARK.md`](../bench/BENCHMARK.md) for hardware notes, honest trade-off analysis, and optimization history, and [`bench/SPEC.md`](../bench/SPEC.md) for the exact workload specification.

---

## 2. Compile Time

Cold build latency across all 6 languages for the full Mini-Alien core (`1,313–3,178 LOC`). Alien emits static, zero-libc x86-64 ELF64 binaries directly with no external assembler or linker.

![Compile Time](assets/bench-compile-time.svg)

---

## 3. Runtime Comparison

Across all 6 languages on the 3 core Mini-Alien workloads, Alien `-O2` beats `rustc -O` on both AST-heavy workloads (`parse-audit` and `parallel-batch`), beats Go on both `eval-symbolic` and `parallel-batch`, and beats Erlang/BEAM and Python across every workload.

![Runtime Comparison](assets/bench-steady-state.svg)

<!-- BENCH:STEADY_TABLE:START -->
| Workload | **Alien `-O2`** | **Alien `-O1`** | C `-O2` | Go (`go1.27.3`) | Rust `-O` | Erlang (BEAM OTP 26) | Python (CPython 3.12) | C `-O0` / Rust `-O0` |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| `parse-audit` (`1,335,616` nodes) | **271.93 ms** | 411.02 ms | 206.01 ms | 334.67 ms | 440.14 ms | 1,868.02 ms | 3,068.86 ms | 407.7 / 1,442.0 ms |
| `eval-symbolic` (`50k` TCO + HAMT) | **43.63 ms** | 43.72 ms | 51.09 ms | 74.72 ms | 39.12 ms | 442.39 ms | 1,316.30 ms | 88.8 / 144.4 ms |
| `parallel-batch` (`56` files, `3,503,884` nodes, 4c) | **199.90 ms** | 379.82 ms | 293.28 ms | 300.22 ms | 276.65 ms | 1,516.92 ms | 2,103.38 ms | 303.8 / 750.4 ms |
| `live-codegen` (`20` fns x `50k`)<sup>1</sup> | — | **90.89 ms** *(1-shot 121.22)* | 7,092.04 ms | 107,785.77 ms | 35,087.34 ms | 876.51 ms | 802.35 ms | 34,469.8 / 18,870.6 ms |

Verified bit-for-bit identical stdout across all 9 execution arms (6 languages):
- `parse-audit`: `AUDIT defuns=8805 forms=8929 nodes=1335616 issues=47687`
- `eval-symbolic`: `EVAL (420999161 1700250 (1500 31497000) 156500)`
- `parallel-batch`: `PAR files=56 defuns=30748 forms=31668 nodes=3503884`
- `live-codegen`: `CODEGEN n=20 checksum=13525010`
<!-- BENCH:STEADY_TABLE:END -->

<!-- BENCH:STEADY_SUMMARY:START -->
In runtime comparison on the `1.34M`-node corpus, Alien `-O2` beats `rustc -O` by **1.62x** on `parse-audit` (`271.9` vs `440.1 ms`) and **1.38x** on `parallel-batch` (`199.9` vs `276.6 ms`, zero-copy `pmap` + `with-arena`), beats Go by **1.71x** on `eval-symbolic` (`43.6` vs `74.7 ms`), beats Erlang/BEAM by **6.9x–10.1x** and Python by **10.5x–30.2x**, and runs alongside `gcc -O2` (`206.0` / `293.3 ms`), while compiling **5.7x–13.8x faster** than C `-O2` / Rust `-O`, **1.8x–3.5x** faster than Go, and **2.4x–4.7x** faster than Erlang `erlc`.
<!-- BENCH:STEADY_SUMMARY:END -->

<sup>1</sup> *`live-codegen` methodology note: `live-codegen` is not a like-for-like compiler comparison. Alien runs an in-process W^X JIT (host binary compile time excluded from steady-state; `1-shot` is the single `--jit-aln` invocation), Erlang compiles forms in-VM (`compile:forms` + `code:load_binary`), Python uses `exec`, and C, Rust, and Go fork `cc`/`rustc`/`go build -buildmode=plugin` + `dlopen` to compile the 20 generated functions. The ratio measures dynamic-codegen latency rather than general compiler throughput. Python has no separate compile step (`n/a`).*

---

## 4. Workload 5: Lean 4 Formal Verifiability

**Why measure formal verifiability?** Unit tests only verify sampled inputs; formal verification in a proof assistant like **Lean 4** mathematically proves that invariants (bounds safety, algebraic laws, security rules, termination) hold across **every possible input**, catching subtle corner cases that tests miss and giving AI-generated code an unforgeable correctness gate. This benchmark measures how much friction each language adds when trying to prove real code correct.

Pure-by-default semantics (no mutable globals, no pointer aliasing, no `unsafe` blocks, no signed-overflow UB, plus managed GC) let [`build/alien-lean`](../tools/xa_lean.aln) mechanically extract unmodified Alien source directly into kernel-checked **Lean 4** (`0 sorry`, `0 sorryAx`), eliminating the manual heap, aliasing, framing, and `int64_t` overflow hypotheses required to verify C11 code and avoiding the static mutation/pointer/unsafe/FFI hazards found in Erlang, Python, Rust, Go, and C11. Browse concrete extracted proofs in [`bench/verify/contracts_demo.lean`](../bench/verify/contracts_demo.lean) (13 auto-proved "freebie" theorems with zero handwritten Lean) and [`bench/verify/alien_proofs.lean`](../bench/verify/alien_proofs.lean) (8 universal theorems over [`bench/verify/alien_extracted.lean`](../bench/verify/alien_extracted.lean)), or see [Why Formal Verification & Example Workflows](verification-and-security.md#why-formal-verification-and-why-lean-4).

![Formal Verifiability with Lean 4: Why Purity, Immutability & GC Matter](assets/bench-verification.svg)

<!-- BENCH:VERIF_TABLE:START -->
#### Static Verification-Surface Audit (`bench/mini_alien.*`, All 6 Languages)

| Verification-Surface Metric | **Alien** | Erlang/OTP | Python | Rust | Go | C11 |
|---|---:|---:|---:|---:|---:|---:|
| Total LOC / Functions | **1,314 / 79** | 1,630 / 83 | 1,637 / 95 | 2,454 / 44 | 3,178 / 73 | 2,835 / 90 |
| Mutable globals | **0** | 0 | 2 | 0 | 6 | 0 *(1 atomic)* |
| Mutating bindings / `RefCell` | **0** | 0 | 103 mut sites | 124 `mut` + 10 `RefCell` | 316 mut sites | unmanaged |
| Raw ptr derefs / `malloc`+`free` | **0 / 0** | 0 / 0 | 0 / 0 | 1 / 0 | 17 / 0 | 716 / 18 |
| `unsafe` blocks / FFI (`dlopen`/plugin) | **0 / 0** | 0 / 0 | 0 / 0 | 2 / 9 | 0 / 1 | ALL* / 4 |
| Signed `int64_t` overflow UB sites | **0** | 0 | 0 | 0 | 0 | 230 |
| Dynamic `exec`/`eval` | **0** | 2 | 1 | 0 | 2 | 0 |
| **Total counted hazards** | **0** | 2 | 106 | 146 | 342 | 968 |
| GC managed | **YES** | YES | YES | no | YES | no |
| Compiler pure enforcement | **YES** | no | no | no | no | no |
| Direct 1-to-1 Lean 4 extraction | **YES (`35.39 ms`)** | no | no | no *(Charon/Aeneas)* | no | no *(CompCert/VST)* |

*\*C11 has no safe/unsafe boundary; raw pointers and undefined behavior apply throughout.*

#### Live Lean 4.36.0 Kernel Proof Comparison (7/7 Universal Theorems)

| Lean 4.36.0 Metric | **Alien** | C11 Machine Model | Ratio (C11 / Alien) |
|---|---:|---:|---:|
| Mechanical AST -> Lean 4 extraction | **35.39 ms** *(1,021 LOC auto)* | manual | automated |
| Handwritten Lean 4 proof/model LOC | **101 LOC** *(76 code LOC)* | 514 LOC *(423 code LOC)* | **5.09x** *(5.57x code)* |
| Total Lean LOC (auto + handwritten) | 1,122 LOC | 514 LOC | 0.46x |
| Side-condition hypotheses (7 thms) | **1** *(`k1 != k2` only)* | 53 *(ptr/alias/frame/UB)* | **53.0x** |
| Kernel result (`#print axioms`) | **7/7 PASS (+1 cor.) (`0 sorry`)** | 7/7 PASS (`0 sorry`) | exact parity |

In addition to the 7 benchmark theorems, `make verify` kernel-checks **512 formal theorems** across 6 compiler/security/GC/actor/macro suites (including **53/53** certified E-graph optimizer laws) with **0 `sorry`** and **0 `sorryAx`**.
<!-- BENCH:VERIF_TABLE:END -->

---

## 5. Token Efficiency, Code & Binary Footprint

### 5.1 Agent Token Efficiency & Code Compactness

Pure S-expressions, 1-token polymorphic defaults, GC (eliminating ownership/lifetime boilerplate), and hygienic macros give Alien the lowest estimated LLM token cost, non-comment LOC, code byte size, and gzip entropy across all 6 implementations of `bench/mini_alien.*` ([`bench/mini_alien.aln`](../bench/mini_alien.aln)).

![Agent Token Efficiency & Code Compactness](assets/bench-tokens.svg)

<!-- BENCH:TOKEN_TABLE:START -->
| Language | Code LOC | Code Bytes | Est. LLM Tokens (`chars/4`) | Lex Tokens | Gzip Entropy | Ratio vs Alien |
|---|---:|---:|---:|---:|---:|---:|
| **Alien (`mini_alien.aln`)** | **1,173** | **47.8 KB** | **11,956** | 12,595 | **9.0 KB** | **1.00x** |
| Python (`mini_alien.py`) | 1,352 | 49.2 KB | 12,300 | 10,375 | 10.4 KB | 1.03x |
| Erlang (`mini_alien.erl`) | 1,484 | 61.1 KB | 15,272 | 17,234 | 11.0 KB | 1.28x |
| Go (`mini_alien.go`) | 2,965 | 72.9 KB | 18,234 | 20,050 | 17.5 KB | 1.53x |
| Rust (`mini_alien.rs`) | 2,323 | 88.2 KB | 22,043 | 17,538 | 14.9 KB | 1.84x |
| C11 (`mini_alien.c`) | 2,554 | 90.0 KB | 22,494 | 20,863 | 17.9 KB | 1.88x |

*Comments are stripped before measuring `Code LOC`, `Code Bytes`, `Est. LLM Tokens`, `Lex Tokens`, and `Gzip Entropy`. Note that S-expression parentheses are counted individually in `Lex Tokens` (where Python (`mini_alien.py`) is lowest) while Alien has the fewest non-comment LOC, code bytes, estimated LLM tokens, and compressed gzip entropy across all 6 languages.*
<!-- BENCH:TOKEN_TABLE:END -->

### 5.2 Code & Compiled Binary Footprint

Total source size and compiled binary/bytecode footprint across all 6 languages. Alien emits standalone, fully static zero-libc ELF64 executables that need only the Linux kernel.

![Code & Compiled Binary Footprint (6 Languages)](assets/bench-code-and-binary.svg)

<!-- BENCH:CODE_TABLE:START -->
| Arm | Compile (med) | Compile (min) | Binary / Bytecode | Deps / Runtime | Source LOC | Source Bytes | Est. LLM Tokens |
|---|---:|---:|---:|---|---:|---:|---:|
| **Alien (`-O1`)** | **596.00 ms** | 515.10 ms | **446.1 KB** | **static (0 libc)** | **1,314** | **51.8 KB** | **~12,961** |
| **Alien (`-O2`)** | **1,145.07 ms** | 542.65 ms | **564.9 KB** | **static (0 libc)** | **1,314** | **51.8 KB** | **~12,961** |
| Go (`go1.27.3`) | 2,112.53 ms | 1,754.74 ms | 5.65 MB | dynamic (1 libs) | 3,178 | 76.0 KB | ~19,002 |
| Erlang (`erlc`, BEAM OTP 26) | 2,788.35 ms | 2,754.00 ms | 38.0 KB | BEAM OTP 26 | 1,630 | 64.3 KB | ~16,070 |
| C11 (`gcc -O0`) | 4,058.85 ms | 3,273.36 ms | 71.9 KB | dynamic (1 libs) | 2,835 | 94.0 KB | ~23,510 |
| C11 (`gcc -O2`) | 8,233.13 ms | 7,214.62 ms | 65.7 KB | dynamic (1 libs) | 2,835 | 94.0 KB | ~23,510 |
| Rust (`rustc -O0`) | 9,494.97 ms | 8,071.36 ms | 11.22 MB | dynamic (2 libs) | 2,454 | 90.2 KB | ~22,560 |
| Rust (`rustc -O`) | 6,536.25 ms | 6,526.58 ms | 10.78 MB | dynamic (2 libs) | 2,454 | 90.2 KB | ~22,560 |
| Python (CPython 3.12.16) | n/a | n/a | n/a | CPython 3.12.16 | 1,637 | 52.7 KB | ~13,171 |
<!-- BENCH:CODE_TABLE:END -->

---

## 6. Additional Measured Performance (Linux x86-64)

Extended measurements covering AVX2+FMA3 SIMD kernels, affine FBIP mutation, persistent HAMT maps, native `clone` actors, the warm `AF_UNIX` compile daemon, and Stage-2 self-hosting (also mirrored in [Internals: Additional Measured Performance](internals.md#additional-measured-performance)):

| Benchmark | Baseline | Alien Native ELF64 | Speedup |
|---|---:|---:|---:|
| Real workloads vs `gcc -O2` (5/5 won) | `0.109`–`37.6 ms` | **`0.043`–`8.90 ms`** | **`2.28x`–`5.65x`** |
| Compile speed vs `gcc -O2` | `2.0`–`15.8 s` | **`24.0`–`45.7 ms`** | **`44x`–`213x`** |
| Live in-process W^X [`(xa-jit-call ...)`](api-reference.md#9-live-wx-jit--hardened-sandboxes-4) | N/A | **`0.605 ms / call`** | strict W^X |
| 2k-key lookup (10k ops) | `89.4 ms` (`assoc`) | **`< 1.9 ms`** (32-way HAMT) | **`47x+`** |
| 130-field update (50k ops) | `84.1 ms` (list) | **`6.555 ms`** ([`vec-set`](api-reference.md#flat-vectors--vec)) | **`12.8x`** |
| 67-way dispatch (2M ops) | `56.8 ms` (`cond`) | **`17.73 ms`** (`case` O(1)) | **`3.20x`** |
| Multicore GC-heavy (4M allocs, `--pure`) | `32.1 ms` (1 core) | **`14.17 ms`** (2 cores) | **`2.26x`** |
| 10,000-msg MPSC+futex ring (64KB GC) | N/A | **`47.1 ms`** (`212k+ msg/s`) | lock-free |
| 2-Proc TCP + Remote `(xa-jit-call)` (pre-hardening; [`remote_jit_tcp.aln`](../examples/remote_jit_tcp.aln) now authenticates and uses [`xa-jit-sandbox`](api-reference.md#9-live-wx-jit--hardened-sandboxes-4)) | N/A | **`13.2 ms`** end-to-end | horizontal JIT |
| 76-Module Warm `.xao` Link (`11.5 MB` ELF) | `1,429–1,885 ms` (Py) | **`220 ms`** ([`alien-link`](../tools/xa_xao_linker.aln)) | **`6.5x`–`8.6x`** |
| Stage-2 Self-Host (`3,204` defuns, `5.2 MB`) | `~450 s` (VM) | **`~500 ms`** | **`~900x`** |
| Full 19-Phase Verification Suite | `~450 s` (Py) | **`~140 s`** ([`alien-test`](../tools/xa_self_test.aln)) | **`~3.2x`** |
| Single-File `parse_audit` (`4.22 MB`, `398k` nodes) | `69.1 ms` C-O2 / `136.4 ms` Rust | **`61.9 ms`** (min `56.2 ms`) | **beats C-O2 & 2.2x Rust** |
| Unboxed `vec3` + LICM + 4x Unroll (`2M`) | `2.80 ms` C-O2 | **`2.97 ms`** (min `2.86 ms`) | **matches C-O2** |
| 256-bit AVX2+FMA [`f64-vec-dot`](api-reference.md#native-scalar-f64--256-bit-avx2fma3-f64-vec-23) (`10k x 2k`) | `28.2 ms` C-O2 / `7.21 ms` C-O3 | **`4.64–5.52 ms`** | **`5.1x` / `1.3x+`** |
| 4x AVX2+FMA FBIP `axpy` (`10k x 2k`) | `13.8 ms` C-O2 / `4.91 ms` C-O3 | **`5.20 ms`** (min `4.76 ms`) | **`2.65x` vs C-O2** |
| Flat-Vector FBIP [`i64-vec`](api-reference.md#packed-i64-vec-7) fill (`5,000`) | `30.90 ms` (`-O1`) | **`0.149 ms`** (`-O2`, 0 GC) | **`207x`** |
| HAMT FBIP [`map-put`](api-reference.md#persistent-32-way-hamt-maps-map) (`50k` updates / `20k` ins) | `30.1 / 11.8 ms` (`-O1`) | **`2.97 / 4.63 ms`** (`-O2`) | **`10.1x` / `2.54x`** |
| Multicore `parallel_batch` (`56` files, 4c) | `86.9 ms` C-O2 / `193.3 ms` Rust | **`79.8 ms`** (min `75.0 ms`) | **beats C-O2 & 2.4x Rust** |
| Pure-Alien `AF_UNIX` Daemon ([`--fast`](cli-and-tooling.md#5-warm-af_unix-compile-daemon---daemon----fast---eval-fast) / [`--eval-fast`](cli-and-tooling.md#5-warm-af_unix-compile-daemon---daemon----fast---eval-fast)) | `~83 ms` cold | **`29.2 ms` / `0.7 ms`** | zero-fork RPC |

---

## 7. Reproducing & Auto-Updating

Running `make bench` or `make verify` automatically refreshes the SVG charts and delimited Markdown tables whenever full results are written:

```bash
make all                  # Build self-hosted compiler + all 14 native tools
make bench                # Workloads 1-4 (writes bench/results.json + updates charts/docs)
make verify               # Workload 5 Lean 4 proofs (writes verif_results.json + updates charts/docs)
make update-bench-docs    # Regenerate docs/assets/bench-*.svg + README.md + docs/benchmarks.md
```

Check whether committed charts and tables match the latest JSON data (pure Alien, zero Python):

```bash
PATH="$PWD/build:$PATH" ./scripts/update-bench-docs.aln --check
```

To run [`./bench/run_bench.aln`](../bench/run_bench.aln) or [`./bench/verify/run_verify.aln`](../bench/verify/run_verify.aln) without modifying documentation files, pass `UPDATE_BENCH_DOCS=0`.
