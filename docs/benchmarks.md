# Alien Benchmarks & Performance

Head-to-head benchmark charts and auto-updated tables comparing **6 languages** (**Alien (`-O1` / `-O2`)**, **C11 (`gcc -O0` / `-O2`)**, **Rust (`rustc -O0` / `-O`)**, **Go**, **Erlang/OTP (BEAM)**, and **Python (CPython)**) across the 4-workload **Mini-Alien** core, **5-Language ACR Concurrency & HTTP/1.1**, **Workload 5: Lean 4 Formal Verifiability**, and **Agent Token Efficiency & Code Compactness**.

> **Related docs:** [README](../README.md) · [Docs Index](README.md) · [Language Guide](language-guide.md) · [Concurrency Guide](concurrency-guide.md) · [ACR Runtime](ACR.md) · [API Reference](api-reference.md) · [CLI & Tooling](cli-and-tooling.md) · [Verification & Security](verification-and-security.md) · [Internals & Known Issues](internals.md) · [Benchmark Methodology](../bench/BENCHMARK.md)

## Table of Contents

1. [Overview & Methodology](#1-overview--methodology)
2. [Compile Time](#2-compile-time)
3. [Runtime Comparison](#3-runtime-comparison)
4. [Concurrency Comparison (`--acr`, 5 Languages)](#4-concurrency-comparison---acr-5-languages)
5. [Workload 5: Lean 4 Formal Verifiability](#5-workload-5-lean-4-formal-verifiability)
6. [Token Efficiency, Code & Binary Footprint](#6-token-efficiency-code--binary-footprint)
   - [6.1 Agent Token Efficiency & Code Compactness](#61-agent-token-efficiency--code-compactness)
   - [6.2 Code & Compiled Binary Footprint](#62-code--compiled-binary-footprint)
7. [Additional A/B Harnesses](#7-additional-ab-harnesses)
8. [Reproducing & Auto-Updating](#8-reproducing--auto-updating)

---

## 1. Overview & Methodology

> **Note:** Alien's compiler, optimizer, and runtime are undergoing active, ongoing optimization, so the numbers on this page are a point-in-time snapshot and may continue to improve as optimizations land.

All 6 charts and all tables in Sections 2–6 are generated automatically from [`bench/results.json`](../bench/results.json), [`bench/acr/conc_bench/results.json`](../bench/acr/conc_bench/results.json), and [`bench/verify/verif_results.json`](../bench/verify/verif_results.json) by [`scripts/update-bench-docs.aln`](../scripts/update-bench-docs.aln) (pure Alien, zero Python).

- **Bit-for-bit output parity**: Every execution arm (`Alien -O1`, `Alien -O2`, `C -O0`, `C -O2`, `Rust -O0`, `Rust -O`, `Go`, `Erlang`, `Python`) implements the exact same Mini-Alien parser, static auditor, TCO symbolic evaluator with closures and persistent maps, 4-core parallel batch parser, and dynamic codegen workload, asserted to emit **100% identical stdout**.
- **No artificial handicaps**: C uses chunked bump arenas, FNV-1a interning, persistent 32-way HAMT, `pthreads`, and `dlopen`; Rust uses `SymInterner`, rerootable persistent `HashMap`, `std::thread::scope`, and `cdylib` + `dlopen`; Go uses native slices, `sync.WaitGroup` + `GOMAXPROCS=4`, and `go build -buildmode=plugin`; Erlang uses BEAM OTP persistent maps, `spawn_link` with `+S 4:4`, and `compile:forms` + `code:load_binary`; Python uses iterative regex parsing, `ProcessPoolExecutor`, and `exec`; Alien uses 1-token defaults with gradual type hints, 32-way HAMT, [`pmap`](api-reference.md#os-thread-actors--distributed-tcp-nodes), scoped [`with-arena`](language-guide.md#scoped-pure-bump-arenas-with-arena), and static zero-libc ELF64 emission.
- **Full methodology**: See [`bench/BENCHMARK.md`](../bench/BENCHMARK.md) for the measurement protocol and an honest trade-off analysis, and [`bench/SPEC.md`](../bench/SPEC.md) for the exact workload specification.

---

## 2. Compile Time

Cold build latency across all 6 languages for the full Mini-Alien core (`1,313–3,178 LOC`). Alien emits static, zero-libc x86-64 ELF64 binaries directly with no external assembler or linker.

![Compile Time](assets/bench-compile-time.svg)

---

## 3. Runtime Comparison

Steady-state runtime across all 6 languages on the Mini-Alien workloads. The table and summary below are regenerated from the latest full `make bench` run.

![Runtime Comparison](assets/bench-steady-state.svg)

<!-- BENCH:STEADY_TABLE:START -->
| Workload | **Alien `-O2`** | **Alien `-O1`** | C `-O2` | Go (`go1.27.3`) | Rust `-O` | Erlang (BEAM OTP 26) | Python (CPython 3.12) | C `-O0` / Rust `-O0` |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| `parse-audit` (`1,356,251` nodes) | **105.18 ms** | 170.46 ms | 121.16 ms | 120.53 ms | 251.45 ms | 651.57 ms | 1,869.82 ms | 259.7 / 898.8 ms |
| `eval-symbolic` (`50k` TCO + HAMT) | **17.58 ms** | 18.65 ms | 20.81 ms | 32.52 ms | 26.05 ms | 224.32 ms | 594.29 ms | 37.0 / 90.8 ms |
| `parallel-batch` (`56` files, `4,900,136` nodes, 4c) | **89.57 ms** | 111.28 ms | 84.72 ms | 84.42 ms | 196.14 ms | 560.89 ms | 1,432.53 ms | 213.3 / 585.4 ms |
| `live-codegen` (`20` fns x `50k`)<sup>1</sup> | — | **61.07 ms** *(1-shot 224.89)* | 1,037.28 ms | 9,308.76 ms | 4,756.49 ms | 377.93 ms | 285.73 ms | 1,068.9 / 5,203.6 ms |

Verified bit-for-bit identical stdout across all 9 execution arms (6 languages):
- `parse-audit`: `AUDIT defuns=8169 forms=8279 nodes=1356251 issues=11138`
- `eval-symbolic`: `EVAL (420999161 1700250 (1500 31497000) 156500)`
- `parallel-batch`: `PAR files=56 defuns=36264 forms=37204 nodes=4900136`
- `live-codegen`: `CODEGEN n=20 checksum=13525010`
<!-- BENCH:STEADY_TABLE:END -->

<!-- BENCH:STEADY_SUMMARY:START -->
In runtime comparison on the `1.36M`-node corpus, Alien `-O2` beats `rustc -O` by **2.39x** on `parse-audit` (`105.2` vs `251.4 ms`) and **2.19x** on `parallel-batch` (`89.6` vs `196.1 ms`, zero-copy `pmap` + `with-arena`), beats Go by **1.85x** on `eval-symbolic` (`17.6` vs `32.5 ms`), beats Erlang/BEAM by **6.2x–12.8x** and Python by **16.0x–33.8x**, and runs alongside `gcc -O2` (`121.2` / `84.7 ms`), while compiling **6.7x–23.1x faster** than C `-O2` / Rust `-O`, and **8.8x–10.7x** faster than Erlang `erlc`.
<!-- BENCH:STEADY_SUMMARY:END -->

<sup>1</sup> *`live-codegen` methodology note: `live-codegen` is not a like-for-like compiler comparison. Alien runs an in-process W^X JIT (host binary compile time excluded from steady-state; `1-shot` is the single `--jit-aln` invocation), Erlang compiles forms in-VM (`compile:forms` + `code:load_binary`), Python uses `exec`, and C, Rust, and Go fork `cc`/`rustc`/`go build -buildmode=plugin` + `dlopen` to compile the 20 generated functions. The ratio measures dynamic-codegen latency rather than general compiler throughput. Python has no separate compile step (`n/a`).*

---

## 4. Concurrency Comparison (`--acr`, 5 Languages)

Head-to-head comparison of Alien's opt-in [`--acr`](ACR.md) M:N green-actor runtime (`-O2`, 4 workers) against **Go**, **Erlang/BEAM**, **C (`pthreads`/`epoll`)**, and **Rust (`std`)**, using standard libraries only with zero external packages and bit-for-bit verified checksums. See the [Concurrency Guide](concurrency-guide.md), [ACR Runtime Reference](ACR.md), [methodology](../bench/acr/conc_bench/README.md), and [raw JSON results](../bench/acr/conc_bench/results.json).

![Concurrency Comparison: Alien ACR vs. Go, Erlang, C & Rust](assets/bench-concurrency.svg)

<!-- BENCH:CONCURRENCY_TABLE:START -->
| Workload | Metric | **Alien ACR** | Go (`go1.27.3`) | Erlang (`OTP-26`) | C (`pthreads`/`epoll`) | Rust (`std`) |
|---|---|---:|---:|---:|---:|---:|
| `pingpong` (`100k` rounds / `200k` hops) | ns/hop (wall ms) | **111.53** (22.30 ms) | 275.43 (55.09 ms) | 384.75 (76.95 ms) | 9,451.48 (1,890.30 ms) | 10,525.66 (2,105.13 ms) |
| `ring` (`N=1,000`, `M=100` / `100k` hops) | ns/hop (wall ms) | 462.56 (46.25 ms) | **418.17** (41.82 ms) | 538.99 (53.90 ms) | 26,693.73 (2,669.37 ms) | 30,140.33 (3,014.03 ms) |
| `fanout` (live barrier + sum `1..N`) | wall ms / VmHWM (`KB/actor`) | 3,913.99 ms / 1,366,512 KB (27.33 KB/act, N=50k) | **161.36 ms / 135,604 KB** (2.71 KB/act, N=50k) | 401.33 ms / 194,108 KB (3.88 KB/act, N=50k) | 77.46 ms / 5,316 KB (5.32 KB/act, N=1k OS-limit) | 108.43 ms / 5,356 KB (5.36 KB/act, N=1k OS-limit) |
| `churn` (`N=10,000`, `batch=64`) | us/actor (wall ms) | 4.37 (43.77 ms) | **1.29** (12.85 ms) | 4.89 (48.92 ms) | 36.15 (361.53 ms) | 37.73 (377.31 ms) |
| `http_ka` (`64x200` = `12,800` reqs) | req/s (`p50` / `p99` us, server VmHWM) | 195,799.7 (257.9 / 1,943.0 us, 7,500 KB) | 96,380.2 (487.0 / 2,836.2 us, 14,272 KB) | 138,212.8 (332.9 / 1,072.2 us, 67,648 KB) | **334,548.9** (151.1 / 503.2 us, 2,220 KB) | 260,157.7 (127.8 / 459.7 us, 3,476 KB) |

Verified bit-for-bit identical checksums across all 5 languages (`W=4` workers, median of 3 runs, stdlib-only with zero external packages, commit `7f516d9`): `pingpong=100000`, `ring=100000`, `fanout=1250025000` (`N=50,000`) / `500500` (`N=1,000` OS-limit), `churn=150055000`, `http_ka=39129600`.
<!-- BENCH:CONCURRENCY_TABLE:END -->

<!-- BENCH:CONCURRENCY_SUMMARY:START -->
On `W=4` workers (median of 3 runs, zero external packages, verified identical checksums), Alien ACR (`--acr -O2`) leads `pingpong` at **111.5 ns/hop** (**2.47x** faster than Go, **3.45x** faster than Erlang, **85x** faster than C pthreads, and **94x** faster than Rust `std`, at `1.35 MB` VmHWM), delivers **195.8k req/s** on HTTP/1.1 keep-alive (**2.03x** Go `net/http` and **1.42x** Erlang with full actor-per-connection isolation), beats Erlang on both `ring` (`462.6` vs `539.0 ns/hop`, within 11% of Go) and `churn` (`4.37` vs `4.89 us/actor`, **8.3x–8.6x** faster than C/Rust), and scales to `50,000` simultaneously live actors on 4 workers (where C/Rust hit OS-thread limits at `1,000`, while Go and Erlang use `2.71` and `3.88 KB/actor` vs Alien's `27.33 KB/actor` guarded stacks).
<!-- BENCH:CONCURRENCY_SUMMARY:END -->

---

## 5. Workload 5: Lean 4 Formal Verifiability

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
| Direct 1-to-1 Lean 4 extraction | **YES (`12.18 ms`)** | no | no | no *(Charon/Aeneas)* | no | no *(CompCert/VST)* |

*\*C11 has no safe/unsafe boundary; raw pointers and undefined behavior apply throughout.*

#### Live Lean 4.36.0 Kernel Proof Comparison (7/7 Universal Theorems)

| Lean 4.36.0 Metric | **Alien** | C11 Machine Model | Ratio (C11 / Alien) |
|---|---:|---:|---:|
| Mechanical AST -> Lean 4 extraction | **12.18 ms** *(1,185 LOC auto)* | manual | automated |
| Handwritten Lean 4 proof/model LOC | **101 LOC** *(76 code LOC)* | 514 LOC *(423 code LOC)* | **5.09x** *(5.57x code)* |
| Total Lean LOC (auto + handwritten) | 1,286 LOC | 514 LOC | 0.40x |
| Side-condition hypotheses (7 thms) | **1** *(`k1 != k2` only)* | 53 *(ptr/alias/frame/UB)* | **53.0x** |
| Kernel result (`#print axioms`) | **7/7 PASS (+1 cor.) (`0 sorry`)** | 7/7 PASS (`0 sorry`) | exact parity |

In addition to the 7 benchmark theorems, `make verify` kernel-checks **512 formal theorems** across 6 compiler/security/GC/actor/macro suites (including **53/53** certified E-graph optimizer laws) with **0 `sorry`** and **0 `sorryAx`**.
<!-- BENCH:VERIF_TABLE:END -->

---

## 6. Token Efficiency, Code & Binary Footprint

### 6.1 Agent Token Efficiency & Code Compactness

Pure S-expressions, 1-token polymorphic defaults, GC (eliminating ownership/lifetime boilerplate), and hygienic macros give Alien the lowest estimated LLM token cost, non-comment LOC, code byte size, and gzip entropy across all 6 implementations of `bench/mini_alien.*` ([`bench/mini_alien.aln`](../bench/mini_alien.aln)).

![Agent Token Efficiency & Code Compactness](assets/bench-tokens.svg)

<!-- BENCH:TOKEN_TABLE:START -->
| Language | Code LOC | Code Bytes | Est. LLM Tokens (`chars/4`) | Lex Tokens | Gzip Entropy | Ratio vs Alien |
|---|---:|---:|---:|---:|---:|---:|
| **Alien (`mini_alien.aln`)** | **1,173** | **47.8 KB** | **11,956** | 12,595 | **9.0 KB** | **1.00x** |
| Python (`mini_alien.py`) | 1,352 | 49.2 KB | 12,299 | 10,375 | 10.4 KB | 1.03x |
| Erlang (`mini_alien.erl`) | 1,484 | 61.1 KB | 15,271 | 17,234 | 11.1 KB | 1.28x |
| Go (`mini_alien.go`) | 2,965 | 72.9 KB | 18,234 | 20,050 | 17.5 KB | 1.53x |
| Rust (`mini_alien.rs`) | 2,323 | 88.2 KB | 22,042 | 17,538 | 14.9 KB | 1.84x |
| C11 (`mini_alien.c`) | 2,554 | 90.0 KB | 22,494 | 20,863 | 17.9 KB | 1.88x |

*Comments are stripped before measuring `Code LOC`, `Code Bytes`, `Est. LLM Tokens`, `Lex Tokens`, and `Gzip Entropy`. Note that S-expression parentheses are counted individually in `Lex Tokens` (where Python (`mini_alien.py`) is lowest) while Alien has the fewest non-comment LOC, code bytes, estimated LLM tokens, and compressed gzip entropy across all 6 languages.*
<!-- BENCH:TOKEN_TABLE:END -->

### 6.2 Code & Compiled Binary Footprint

Total source size and compiled binary/bytecode footprint across all 6 languages. Alien emits standalone, fully static zero-libc ELF64 executables that need only the Linux kernel.

![Code & Compiled Binary Footprint (6 Languages)](assets/bench-code-and-binary.svg)

<!-- BENCH:CODE_TABLE:START -->
| Arm | Compile (med) | Compile (min) | Binary / Bytecode | Deps / Runtime | Source LOC | Source Bytes | Est. LLM Tokens |
|---|---:|---:|---:|---|---:|---:|---:|
| **Alien (`-O1`)** | **110.42 ms** | 109.76 ms | **712.3 KB** | **static (0 libc)** | **1,314** | **51.8 KB** | **~12,960** |
| **Alien (`-O2`)** | **135.05 ms** | 128.72 ms | **720.6 KB** | **static (0 libc)** | **1,314** | **51.8 KB** | **~12,960** |
| Go (`go1.27.3`) | 98.98 ms | 97.87 ms | 5.65 MB | dynamic (1 libs) | 3,178 | 76.0 KB | ~19,001 |
| Erlang (`erlc`, BEAM OTP 26) | 1,182.25 ms | 1,048.40 ms | 38.0 KB | BEAM OTP 26 | 1,630 | 64.3 KB | ~16,070 |
| C11 (`gcc -O0`) | 205.13 ms | 194.40 ms | 71.9 KB | dynamic (1 libs) | 2,835 | 94.0 KB | ~23,510 |
| C11 (`gcc -O2`) | 898.43 ms | 863.23 ms | 65.7 KB | dynamic (1 libs) | 2,835 | 94.0 KB | ~23,510 |
| Rust (`rustc -O0`) | 793.30 ms | 721.75 ms | 11.22 MB | dynamic (2 libs) | 2,454 | 90.2 KB | ~22,560 |
| Rust (`rustc -O`) | 2,546.84 ms | 2,544.39 ms | 10.78 MB | dynamic (2 libs) | 2,454 | 90.2 KB | ~22,560 |
| Python (CPython 3.12.16) | n/a | n/a | n/a | CPython 3.12.16 | 1,637 | 52.7 KB | ~13,170 |
<!-- BENCH:CODE_TABLE:END -->

---

## 7. Additional A/B Harnesses

Interleaved A/B harnesses compare two compiler builds on focused runtime routines; each benchmark prints a checksum or digest prefix so the two builds' results can be compared:

| Harness | Measures | Usage |
|---|---|---|
| [`bench/f64_bench_run.aln`](../bench/f64_bench_run.aln) | Ryu `f64` printing, Eisel-Lemire parsing, and shortest round-trips ([`bench/f64_bench.aln`](../bench/f64_bench.aln)) | `bench/f64_bench_run.aln OLD_COMPILER NEW_COMPILER [RUNS=9]` |
| [`bench/hmac_bench_run.aln`](../bench/hmac_bench_run.aln) | SHA-256/HMAC-SHA256 on 64 MiB bulk data and 300,000 small messages ([`bench/hmac_bench.aln`](../bench/hmac_bench.aln)) | `bench/hmac_bench_run.aln OLD_COMPILER NEW_COMPILER [RUNS=9]` |
| [`bench/map_key_prepare.aln`](../bench/map_key_prepare.aln) | One `map-keys` call over keys that share an `n`-node graph | compile it, then run `--call bench-deep --args '(8192)'` |

---

## 8. Reproducing & Auto-Updating

Running `make bench`, `./bench/acr/conc_bench/run_conc_bench.sh`, or `make verify` automatically refreshes the SVG charts and delimited Markdown tables whenever full results are written:

```bash
make all                                   # Build self-hosted compiler + all 14 native tools
make bench                                 # Workloads 1-4 (writes bench/results.json + updates charts/docs)
./bench/acr/conc_bench/run_conc_bench.sh   # 5-language ACR concurrency suite (writes bench/acr/conc_bench/results.json + updates charts/docs)
make verify                                # Workload 5 Lean 4 proofs (writes verif_results.json + updates charts/docs)
make update-bench-docs                     # Regenerate docs/assets/bench-*.svg + README.md + docs/benchmarks.md
```

Check whether committed charts and tables match the latest JSON data (pure Alien, zero Python):

```bash
PATH="$PWD/build:$PATH" ./scripts/update-bench-docs.aln --check
```

To run [`./bench/run_bench.aln`](../bench/run_bench.aln), [`./bench/acr/conc_bench/run_conc_bench.sh`](../bench/acr/conc_bench/run_conc_bench.sh), or [`./bench/verify/run_verify.aln`](../bench/verify/run_verify.aln) without modifying documentation files, pass `UPDATE_BENCH_DOCS=0`.
