# Alien Benchmarks & Performance

Head-to-head benchmark charts and auto-updated tables comparing **6 languages** — **Alien (`-O1` / `-O2`)**, **C11 (`gcc -O0` / `-O2`)**, **Rust (`rustc -O0` / `-O`)**, **Go**, **Erlang/OTP (BEAM)**, and **Python (CPython)** — across the 4-workload **Mini-Alien** core, **Workload 5: Lean 4 Formal Verifiability**, and **Agent Token Efficiency & Code Compactness**, plus extended Linux x86-64 microbenchmarks.

> **Related docs:** [README](../README.md) · [Docs Index](README.md) · [Language Guide](language-guide.md) · [API Reference](api-reference.md) · [CLI & Tooling](cli-and-tooling.md) · [Verification & Security](verification-and-security.md) · [Internals & Known Issues](internals.md) · [Benchmark Methodology](../bench/BENCHMARK.md)

## Table of Contents

1. [Overview & Methodology](#1-overview--methodology)
2. [Pure Compile Time (Cold Build Only)](#2-pure-compile-time-cold-build-only)
3. [Pure Runtime — Steady-State Execution Only](#3-pure-runtime--steady-state-execution-only)
4. [End-to-End Agent Loop: Cold Compile + Single Run (Small Programs)](#4-end-to-end-agent-loop-cold-compile--single-run-small-programs)
5. [Workload 5: Lean 4 Formal Verifiability](#5-workload-5-lean-4-formal-verifiability)
6. [Token Efficiency, Code & Binary Footprint](#6-token-efficiency-code--binary-footprint)
   - [6.1 Agent Token Efficiency & Code Compactness](#61-agent-token-efficiency--code-compactness)
   - [6.2 Code & Compiled Binary Footprint](#62-code--compiled-binary-footprint)
7. [Additional Measured Performance (Linux x86-64)](#7-additional-measured-performance-linux-x86-64)
8. [Reproducing & Auto-Updating](#8-reproducing--auto-updating)

---

## 1. Overview & Methodology

All 6 charts and all tables in Sections 2–6 are generated automatically from [`bench/results.json`](../bench/results.json) and [`bench/verify/verif_results.json`](../bench/verify/verif_results.json) by [`scripts/update-bench-docs.py`](../scripts/update-bench-docs.py).

- **Bit-for-bit output parity**: Every execution arm (`Alien -O1`, `Alien -O2`, `C -O0`, `C -O2`, `Rust -O0`, `Rust -O`, `Go`, `Erlang`, `Python`) implements the exact same Mini-Alien parser, static auditor, TCO symbolic evaluator with closures and persistent maps, 4-core parallel batch parser, and dynamic codegen workload, asserted to emit **100% identical stdout**.
- **No artificial handicaps**: C uses chunked bump arenas, FNV-1a interning, persistent 32-way HAMT, `pthreads`, and `dlopen`; Rust uses `SymInterner`, rerootable persistent `HashMap`, `std::thread::scope`, and `cdylib` + `dlopen`; Go uses native slices, `sync.WaitGroup` + `GOMAXPROCS=4`, and `go build -buildmode=plugin`; Erlang uses BEAM OTP persistent maps, `spawn_link` with `+S 4:4`, and `compile:forms` + `code:load_binary`; Python uses iterative regex parsing, `ProcessPoolExecutor`, and `exec`; Alien uses 1-token defaults with gradual type hints, 32-way HAMT, `pmap`, scoped `with-arena`, and static zero-libc ELF64 emission.
- **Full specification & history**: See [`bench/BENCHMARK.md`](../bench/BENCHMARK.md) for hardware notes, honest trade-off analysis, and optimization history, and [`bench/SPEC.md`](../bench/SPEC.md) for the exact workload specification.

---

## 2. Pure Compile Time (Cold Build Only)

Cold build latency across all 8 compiled arms for the full Mini-Alien core (`1,313–3,178 LOC`), excluding execution time. Alien emits static, zero-libc x86-64 ELF64 binaries directly with no external assembler or linker.

![Pure Compile Time — Cold Build Only](assets/bench-compile-time.svg)

---

## 3. Pure Runtime — Steady-State Execution Only

Excluding all compile time, Alien `-O2` beats `rustc -O` on both AST-heavy workloads (`parse-audit` and `parallel-batch`), beats Go on `eval-symbolic` while matching Go on `parallel-batch`, and beats Erlang/BEAM and Python across every workload (Erlang and Python off-scale medians are listed in the chart footer and full table below so native bars remain uncompressed).

![Pure Runtime — Steady-State Execution Only (Compile Time Excluded)](assets/bench-steady-state.svg)

<!-- BENCH:STEADY_TABLE:START -->
| Workload | **Alien `-O2`** | **Alien `-O1`** | C `-O2` | Go (`go1.27.3`) | Rust `-O` | Erlang (BEAM OTP 26) | Python (CPython 3.12) | C `-O0` / Rust `-O0` |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| `parse-audit` (`1,036,471` nodes) | **342.64 ms** | 550.65 ms | 189.88 ms | 134.00 ms | 481.20 ms | 929.13 ms | 2,151.03 ms | 330.7 / 1,163.7 ms |
| `eval-symbolic` (`50k` TCO + HAMT) | **33.89 ms** | 34.25 ms | 27.53 ms | 44.97 ms | 30.72 ms | 327.88 ms | 860.72 ms | 40.2 / 109.7 ms |
| `parallel-batch` (`56` files, `2,872,480` nodes, 4c) | **99.48 ms** | 157.24 ms | 75.71 ms | 97.47 ms | 201.38 ms | 874.16 ms | 1,824.59 ms | 198.8 / 559.6 ms |
| `live-codegen` (`20` fns x `50k`)<sup>1</sup> | — | **41.59 ms** *(1-shot 81.91)* | 2,486.72 ms | 27,154.05 ms | 9,976.71 ms | 707.44 ms | 695.15 ms | 2,069.8 / 9,678.6 ms |

Verified bit-for-bit identical stdout across all 9 execution arms (6 languages):
- `parse-audit`: `AUDIT defuns=7188 forms=7206 nodes=1036471 issues=38285`
- `eval-symbolic`: `EVAL (420999161 1700250 (1500 31497000) 156500)`
- `parallel-batch`: `PAR files=56 defuns=26512 forms=27164 nodes=2872480`
- `live-codegen`: `CODEGEN n=20 checksum=13525010`
<!-- BENCH:STEADY_TABLE:END -->

---

## 4. End-to-End Agent Loop: Cold Compile + Single Run (Small Programs)

For AI agents iterating in tight edit -> compile -> run -> verify loops on small programs, wall-clock latency is the sum of cold compile time and a single run (`compile_med + run_med`). Because these workloads run in tens to hundreds of milliseconds, **compile time dominates** the C `-O2`, Rust `-O`, and Erlang bars — use Sections 2 and 3 above to compare pure compile speed and pure execution speed independently.

![End-to-End Agent Loop: Cold Compile + Single Run (Small Programs)](assets/bench-edit-compile-run.svg)

<!-- BENCH:HEADLINE_TABLE:START -->
| Metric (`Edit -> Compile -> Run`) | **Alien `-O1` / `-O2`** | C `-O0` / `-O2` | Rust `-O0` / `-O` | Go (`go1.27.3`) | Erlang (BEAM OTP 26) | Python (CPython 3.12) |
|---|---:|---:|---:|---:|---:|---:|
| Cold Compile | **322.9 / 721.4 ms** | 629.2 / 2,858.1 ms | 1,986.6 / 4,912.4 ms | 895.3 ms | 2,501.7 ms | n/a |
| `parse-audit` (`1.04M` nodes) | **873.5 / 1,064.1 ms** | 960.0 / 3,048.0 ms | 3,150.3 / 5,393.6 ms | 1,029.3 ms | 3,430.8 ms | 2,151.0 ms |
| `eval-symbolic` (`50k` TCO + HAMT) | **357.1 / 755.3 ms** | 669.5 / 2,885.7 ms | 2,096.3 / 4,943.1 ms | 940.3 ms | 2,829.6 ms | 860.7 ms |
| `parallel-batch` (`56` files, `2.87M` nodes) | **480.1 / 820.9 ms** | 828.1 / 2,933.8 ms | 2,546.2 / 5,113.8 ms | 992.8 ms | 3,375.8 ms | 1,824.6 ms |
| `live-codegen` (`20` fns x `50k`)<sup>1</sup> | **81.9 ms** *(41.6 s/s)* | 2,699.0 / 5,344.9 ms | 11,665.2 / 14,889.1 ms | 28,049.4 ms | 3,209.1 ms | 695.1 ms |
| Lean 4 Verify (7 thms / hyps / hazards) | **101 LOC / 1 / 0** | 514 LOC / 53 / 967 | manual / 145 | no verifier / 342 | no verifier / 2 | no verifier / 106 |
| Code Tokens / LOC / Binary | **11.9k tok / 1,172 LOC / 404–462 KB** | 22.5k tok / 2,554 LOC / 66 KB | 22.0k tok / 2,321 LOC / 10.78 MB | 18.2k tok / 2,965 LOC / 5.65 MB | 15.3k tok / 1,484 LOC / 38 KB | 12.3k tok / 1,352 LOC |
<!-- BENCH:HEADLINE_TABLE:END -->

<!-- BENCH:STEADY_SUMMARY:START -->
In pure steady-state runtime (compile time excluded) on the `1.04M`-node corpus, Alien `-O2` beats `rustc -O` by **1.40x** on `parse-audit` (`342.6` vs `481.2 ms`) and **2.02x** on `parallel-batch` (`99.5` vs `201.4 ms`, zero-copy `pmap` + `with-arena`), beats Go by **1.33x** on `eval-symbolic` (`33.9` vs `45.0 ms`) (matching Go on `parallel-batch` at `99.5` vs `97.5 ms`, while Go leads `parse-audit` at `134.0 ms`), beats Erlang/BEAM by **2.7x–9.7x** and Python by **6.3x–25.4x**, and trails `gcc -O2` (`189.9` / `75.7 ms`), while compiling **4.0x–15.2x faster** than C `-O2` / Rust `-O`, **1.2x–2.8x** faster than Go, and **3.5x–7.7x** faster than Erlang `erlc`.
<!-- BENCH:STEADY_SUMMARY:END -->

<sup>1</sup> *`live-codegen` methodology note: `live-codegen` is not a like-for-like compiler comparison. Alien runs an in-process W^X JIT (host binary compile time excluded from steady-state; `1-shot` is the single `--jit-aln` invocation), Erlang compiles forms in-VM (`compile:forms` + `code:load_binary`), Python uses `exec`, and C, Rust, and Go fork `cc`/`rustc`/`go build -buildmode=plugin` + `dlopen` to compile the 20 generated functions. The ratio measures dynamic-codegen latency rather than general compiler throughput. Python has no separate compile step (`n/a`).*

---

## 5. Workload 5: Lean 4 Formal Verifiability

Pure-by-default semantics (no mutable globals, no pointer aliasing, no `unsafe` blocks, no signed-overflow UB, plus managed GC) let `build/alien-lean` mechanically extract unmodified Alien source directly into kernel-checked **Lean 4** (`0 sorry`, `0 sorryAx`), eliminating the manual heap, aliasing, framing, and `int64_t` overflow hypotheses required to verify C11 code and avoiding the static mutation/pointer/unsafe/FFI hazards found in Erlang, Python, Rust, Go, and C11.

![Formal Verifiability with Lean 4: Why Purity, Immutability & GC Matter](assets/bench-verification.svg)

<!-- BENCH:VERIF_TABLE:START -->
#### Static Verification-Surface Audit (`bench/mini_alien.*` — All 6 Languages)

| Verification-Surface Metric | **Alien `--pure`** | Erlang/OTP | Python | Rust | Go | C11 |
|---|---:|---:|---:|---:|---:|---:|
| Total LOC / Functions | **1,313 / 79** | 1,630 / 83 | 1,637 / 95 | 2,452 / 44 | 3,178 / 73 | 2,835 / 90 |
| Mutable globals | **0** | 0 | 2 | 0 | 6 | 0 *(1 atomic)* |
| Mutating bindings / `RefCell` | **0** | 0 | 103 mut sites | 123 `mut` + 10 `RefCell` | 316 mut sites | unmanaged |
| Raw ptr derefs / `malloc`+`free` | **0 / 0** | 0 / 0 | 0 / 0 | 1 / 0 | 17 / 0 | 715 / 18 |
| `unsafe` blocks / FFI (`dlopen`/plugin) | **0 / 0** | 0 / 0 | 0 / 0 | 2 / 9 | 0 / 1 | ALL* / 4 |
| Signed `int64_t` overflow UB sites | **0** | 0 | 0 | 0 | 0 | 230 |
| Dynamic `exec`/`eval` | **0** | 2 | 1 | 0 | 2 | 0 |
| **Total counted hazards** | **0** | 2 | 106 | 145 | 342 | 967 |
| GC managed | **YES** | YES | YES | no | YES | no |
| Compiler pure enforcement | **YES** | no | no | no | no | no |
| Direct 1-to-1 Lean 4 extraction | **YES (`3.47 ms`)** | no | no | no *(Charon/Aeneas)* | no | no *(CompCert/VST)* |

*\*C11 has no safe/unsafe boundary; raw pointers and undefined behavior apply throughout.*

#### Live Lean 4.36.0 Kernel Proof Comparison (7/7 Universal Theorems)

| Lean 4.36.0 Metric | **Alien `--pure`** | C11 Machine Model | Ratio (C11 / Alien) |
|---|---:|---:|---:|
| Mechanical AST -> Lean 4 extraction | **3.47 ms** *(968 LOC auto)* | manual | automated |
| Handwritten Lean 4 proof/model LOC | **101 LOC** *(76 code LOC)* | 514 LOC *(423 code LOC)* | **5.09x** *(5.57x code)* |
| Total Lean LOC (auto + handwritten) | 1,069 LOC | 514 LOC | 0.48x |
| Side-condition hypotheses (7 thms) | **1** *(`k1 != k2` only)* | 53 *(ptr/alias/frame/UB)* | **53.0x** |
| Kernel result (`#print axioms`) | **7/7 PASS (+1 cor.) (`0 sorry`)** | 7/7 PASS (`0 sorry`) | exact parity |

In addition to the 7 benchmark theorems, `make verify` kernel-checks **504 formal theorems** across 6 compiler/security/GC/actor/macro suites (including **53/53** certified E-graph optimizer laws) with **0 `sorry`** and **0 `sorryAx`**.
<!-- BENCH:VERIF_TABLE:END -->

---

## 6. Token Efficiency, Code & Binary Footprint

### 6.1 Agent Token Efficiency & Code Compactness

Pure S-expressions, 1-token polymorphic defaults, GC (eliminating ownership/lifetime boilerplate), and hygienic macros give Alien the lowest estimated LLM token cost, non-comment LOC, code byte size, and gzip entropy across all 6 implementations of `bench/mini_alien.*`.

![Agent Token Efficiency & Code Compactness](assets/bench-tokens.svg)

<!-- BENCH:TOKEN_TABLE:START -->
| Language | Code LOC | Code Bytes | Est. LLM Tokens (`chars/4`) | Lex Tokens | Gzip Entropy | Ratio vs Alien |
|---|---:|---:|---:|---:|---:|---:|
| **Alien (`mini_alien.aln`)** | **1,172** | **47.8 KB** | **11,947** | 12,588 | **9.0 KB** | **1.00x** |
| Python (`mini_alien.py`) | 1,352 | 49.2 KB | 12,300 | 10,375 | 10.4 KB | 1.03x |
| Erlang (`mini_alien.erl`) | 1,484 | 61.1 KB | 15,272 | 17,234 | 11.1 KB | 1.28x |
| Go (`mini_alien.go`) | 2,965 | 72.9 KB | 18,234 | 20,050 | 17.6 KB | 1.53x |
| Rust (`mini_alien.rs`) | 2,321 | 88.1 KB | 22,019 | 17,146 | 14.9 KB | 1.84x |
| C11 (`mini_alien.c`) | 2,554 | 89.9 KB | 22,486 | 20,851 | 18.0 KB | 1.88x |

*Comments are stripped before measuring `Code LOC`, `Code Bytes`, `Est. LLM Tokens`, `Lex Tokens`, and `Gzip Entropy`. Note that S-expression parentheses are counted individually in `Lex Tokens` (where Python (`mini_alien.py`) is lowest) while Alien has the fewest non-comment LOC, code bytes, estimated LLM tokens, and compressed gzip entropy across all 6 languages.*
<!-- BENCH:TOKEN_TABLE:END -->

### 6.2 Code & Compiled Binary Footprint

Total source size and compiled binary/bytecode footprint across all 6 languages. Alien emits standalone, fully static zero-libc ELF64 executables that need only the Linux kernel.

![Code & Compiled Binary Footprint (6 Languages)](assets/bench-code-and-binary.svg)

<!-- BENCH:CODE_TABLE:START -->
| Arm | Compile (med) | Compile (min) | Binary / Bytecode | Deps / Runtime | Source LOC | Source Bytes | Est. LLM Tokens |
|---|---:|---:|---:|---|---:|---:|---:|
| **Alien (`-O1`)** | **322.88 ms** | 272.28 ms | **404.5 KB** | **static (0 libc)** | **1,313** | **51.8 KB** | **~12,952** |
| **Alien (`-O2`)** | **721.44 ms** | 452.00 ms | **461.8 KB** | **static (0 libc)** | **1,313** | **51.8 KB** | **~12,952** |
| Go (`go1.27.3`) | 895.34 ms | 316.65 ms | 5.65 MB | dynamic (1 libs) | 3,178 | 76.0 KB | ~19,002 |
| Erlang (`erlc`, BEAM OTP 26) | 2,501.69 ms | 2,272.70 ms | 38.0 KB | BEAM OTP 26 | 1,630 | 64.3 KB | ~16,070 |
| C11 (`gcc -O0`) | 629.24 ms | 576.37 ms | 71.9 KB | dynamic (1 libs) | 2,835 | 94.0 KB | ~23,502 |
| C11 (`gcc -O2`) | 2,858.13 ms | 2,673.09 ms | 65.7 KB | dynamic (1 libs) | 2,835 | 94.0 KB | ~23,502 |
| Rust (`rustc -O0`) | 1,986.60 ms | 1,671.58 ms | 11.22 MB | dynamic (2 libs) | 2,452 | 90.1 KB | ~22,536 |
| Rust (`rustc -O`) | 4,912.40 ms | 4,499.58 ms | 10.78 MB | dynamic (2 libs) | 2,452 | 90.1 KB | ~22,536 |
| Python (CPython 3.12.16) | n/a | n/a | n/a | CPython 3.12.16 | 1,637 | 52.7 KB | ~13,171 |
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
