# Alien Benchmarks & Performance

Head-to-head benchmark charts and auto-updated tables comparing **7 languages** (**Alien (`-O1` / `-O2`)**, **C11 (`gcc -O0` / `-O2`)**, **Rust (`rustc -O0` / `-O`)**, **Go**, **Node.js**, **Erlang/OTP (BEAM)**, and **Python (CPython)**) across the 4-workload **Mini-Alien** core, **6-Language ACR Concurrency & HTTP/1.1**, **Alien-ML vs. PyTorch & Quantized Inference**, **Workload 5: Lean 4 Formal Verifiability**, and **Agent Token Efficiency & Code Compactness**.

> **Related docs:** [README](../README.md) · [Docs Index](README.md) · [Language Guide](language-guide.md) · [Alien-ML Guide](ML-GUIDE.md) · [Concurrency Guide](concurrency-guide.md) · [ACR Runtime](ACR.md) · [API Reference](api-reference.md) · [CLI & Tooling](cli-and-tooling.md) · [Verification & Security](verification-and-security.md) · [Internals & Known Issues](internals.md) · [Benchmark Methodology](../bench/BENCHMARK.md)

## Table of Contents

1. [Overview & Methodology](#1-overview--methodology)
2. [Compile Time](#2-compile-time)
3. [Runtime Comparison](#3-runtime-comparison)
4. [Concurrency Comparison (`--acr`, 6 Languages)](#4-concurrency-comparison---acr-6-languages)
5. [Alien-ML Benchmarks (vs. PyTorch & Quantized Inference)](#5-alien-ml-benchmarks-vs-pytorch--quantized-inference)
6. [Workload 5: Lean 4 Formal Verifiability](#6-workload-5-lean-4-formal-verifiability)
7. [Token Efficiency, Code & Binary Footprint](#7-token-efficiency-code--binary-footprint)
   - [7.1 Agent Token Efficiency & Code Compactness](#71-agent-token-efficiency--code-compactness)
   - [7.2 Code & Compiled Binary Footprint](#72-code--compiled-binary-footprint)
8. [Additional A/B Harnesses](#8-additional-ab-harnesses)
9. [Reproducing & Auto-Updating](#9-reproducing--auto-updating)

---

## 1. Overview & Methodology

> **Note:** Alien's compiler, optimizer, and runtime are undergoing active, ongoing optimization, so the numbers on this page are a point-in-time snapshot and may continue to improve as optimizations land.

All 7 charts and all tables in Sections 2–7 are generated automatically from [`bench/results.json`](../bench/results.json), [`bench/acr/conc_bench/results.json`](../bench/acr/conc_bench/results.json), [`bench/ml/results.json`](../bench/ml/results.json), and [`bench/verify/verif_results.json`](../bench/verify/verif_results.json) by [`tools/scripts/update-bench-docs.aln`](../tools/scripts/update-bench-docs.aln) (pure Alien, zero Python).

- **Bit-for-bit output parity**: Every execution arm (`Alien -O1`, `Alien -O2`, `C -O0`, `C -O2`, `Rust -O0`, `Rust -O`, `Go`, `Node.js`, `Erlang`, `Python`) implements the exact same Mini-Alien parser, static auditor, TCO symbolic evaluator with closures and persistent maps, 4-core parallel batch parser, and dynamic codegen workload, asserted to emit **100% identical stdout**.
- **No artificial handicaps**: C uses chunked bump arenas, FNV-1a interning, persistent 32-way HAMT, `pthreads`, and `dlopen`; Rust uses `SymInterner`, rerootable persistent `HashMap`, `std::thread::scope`, and `cdylib` + `dlopen`; Go uses native slices, `sync.WaitGroup` + `GOMAXPROCS=4`, and `go build -buildmode=plugin`; Node.js uses a persistent 32-way HAMT, `node:worker_threads`, and `new Function`; Erlang uses BEAM OTP persistent maps, `spawn_link` with `+S 4:4`, and `compile:forms` + `code:load_binary`; Python uses iterative regex parsing, `ProcessPoolExecutor`, and `exec`; Alien uses 1-token defaults with gradual type hints, 32-way HAMT, [`pmap`](api-reference.md#os-thread-actors--distributed-tcp-nodes), scoped [`with-arena`](language-guide.md#scoped-pure-bump-arenas-with-arena), and static zero-libc ELF64 emission.
- **Full methodology**: See [`bench/BENCHMARK.md`](../bench/BENCHMARK.md) for the measurement protocol and an honest trade-off analysis, and [`bench/SPEC.md`](../bench/SPEC.md) for the exact workload specification.

---

## 2. Compile Time

Cold build latency across all 7 languages for the full macro-free Mini-Alien core (`1,314–3,178 LOC`). Alien emits static, zero-libc x86-64 ELF64 binaries directly with no external assembler or linker.

> **Macro expansion caching policy:** For code that uses pure `defmacro`s, `build/alien` caches expansions automatically by content hash across two tiers (per-module private-macro caching for libraries plus whole-program caching for local or exported macros; bypass with `--no-macro-cache` or `ALIEN_NO_MACRO_CACHE=1`, see [CLI & Tooling](cli-and-tooling.md)). Across this repository, compile times for macro-using code are measured after macro expansion caching (with cold expansion reported separately when relevant) rather than hand-unrolling source code to avoid macros.

![Compile Time](assets/bench-compile-time.svg)

---

## 3. Runtime Comparison

Steady-state runtime across all 7 languages on the Mini-Alien workloads. The table and summary below are regenerated from the latest full `make bench` run.

![Runtime Comparison](assets/bench-steady-state.svg)

<!-- BENCH:STEADY_TABLE:START -->
| Workload | **Alien `-O2`** | **Alien `-O1`** | C `-O2` | Go (`go1.27.3`) | Rust `-O` | Node.js (v24) | Erlang (BEAM OTP 26) | Python (CPython 3.12) | C `-O0` / Rust `-O0` |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `parse-audit` (`1,473,686` nodes) | **108.10 ms** | 154.49 ms | 109.67 ms | 101.16 ms | 217.73 ms | 237.20 ms | 613.56 ms | 2,410.57 ms | 272.5 / 920.4 ms |
| `eval-symbolic` (`50k` TCO + HAMT) | **15.27 ms** | 17.58 ms | 20.31 ms | 37.99 ms | 28.86 ms | 117.69 ms | 218.13 ms | 476.57 ms | 33.7 / 107.9 ms |
| `parallel-batch` (`56` files, `5,243,916` nodes, 4c) | **74.79 ms** | 108.82 ms | 80.14 ms | 101.16 ms | 206.22 ms | 334.54 ms | 630.96 ms | 1,631.41 ms | 220.6 / 625.5 ms |
| `live-codegen` (`20` fns x `50k`)<sup>1</sup> | — | **39.67 ms** *(1-shot 282.91)* | 1,011.74 ms | 7,359.89 ms | 4,119.91 ms | 59.26 ms | 334.66 ms | 180.26 ms | 957.1 / 4,280.0 ms |

Verified bit-for-bit identical stdout across all 10 execution arms (7 languages):
- `parse-audit`: `AUDIT defuns=9016 forms=9126 nodes=1473686 issues=11896`
- `eval-symbolic`: `EVAL (420999161 1700250 (1500 31497000) 156500)`
- `parallel-batch`: `PAR files=56 defuns=39028 forms=39968 nodes=5243916`
- `live-codegen`: `CODEGEN n=20 checksum=13525010`
<!-- BENCH:STEADY_TABLE:END -->

<!-- BENCH:STEADY_SUMMARY:START -->
In runtime comparison on the `1.47M`-node corpus, Alien `-O2` beats `rustc -O` by **2.01x** on `parse-audit` (`108.1` vs `217.7 ms`) and **2.76x** on `parallel-batch` (`74.8` vs `206.2 ms`, zero-copy `pmap` + `with-arena`), beats Go by **2.49x** on `eval-symbolic` (`15.3` vs `38.0 ms`), beats Node.js by **2.2x–7.7x**, Erlang/BEAM by **5.7x–14.3x**, and Python by **21.8x–31.2x**, and beats `gcc -O2` (`109.7` / `80.1 ms`), while compiling **16.0x–48.7x faster** than C `-O2` / Rust `-O`, **1.2x–1.4x** faster than Go, and **18.7x–21.9x** faster than Erlang `erlc`.
<!-- BENCH:STEADY_SUMMARY:END -->

<sup>1</sup> *`live-codegen` methodology note: `live-codegen` is not a like-for-like compiler comparison. Alien runs an in-process W^X JIT (host binary compile time excluded from steady-state; `1-shot` is the single `--jit-aln` invocation), Erlang compiles forms in-VM (`compile:forms` + `code:load_binary`), Node.js uses `new Function`, Python uses `exec`, and C, Rust, and Go fork `cc`/`rustc`/`go build -buildmode=plugin` + `dlopen` to compile the 20 generated functions. The ratio measures dynamic-codegen latency rather than general compiler throughput. Node.js and Python have no separate ahead-of-time compile step (`n/a`).*

---

## 4. Concurrency Comparison (`--acr`, 6 Languages)

Head-to-head comparison of Alien's opt-in [`--acr`](ACR.md) M:N green-actor runtime (`-O2`, 4 workers) against **Go**, **Erlang/BEAM**, **Node.js**, **C (`pthreads`/`epoll`)**, and **Rust (`std`)**, using standard libraries only with zero external packages and bit-for-bit verified checksums. See the [Concurrency Guide](concurrency-guide.md), [ACR Runtime Reference](ACR.md), [methodology](../bench/acr/conc_bench/README.md), and [raw JSON results](../bench/acr/conc_bench/results.json).

![Concurrency Comparison: Alien ACR vs. Go, Erlang, Node.js, C & Rust](assets/bench-concurrency.svg)

<!-- BENCH:CONCURRENCY_TABLE:START -->
| Workload | Metric | **Alien ACR** | Go (`go1.27.3`) | Erlang (`OTP-26`) | Node.js (`v24.19.0`) | C (`pthreads`/`epoll`) | Rust (`std`) |
|---|---|---:|---:|---:|---:|---:|---:|
| `pingpong` (`100k` rounds / `200k` hops) | ns/hop (wall ms) | **94.79** (18.95 ms) | 162.18 (32.44 ms) | 212.75 (42.55 ms) | 206.47 (41.29 ms) | 7,756.30 (1,551.26 ms) | 8,320.13 (1,664.03 ms) |
| `ring` (`N=1,000`, `M=100` / `100k` hops) | ns/hop (wall ms) | **207.10** (20.71 ms) | 218.75 (21.88 ms) | 453.79 (45.38 ms) | 388.17 (38.82 ms) | 15,255.66 (1,525.57 ms) | 18,537.66 (1,853.77 ms) |
| `fanout` (live barrier + sum `1..N`) | wall ms / VmHWM (`KB/actor`) | 1,655.50 ms / 1,391,744 KB (27.83 KB/act, N=50k) | 142.63 ms / 138,260 KB (2.77 KB/act, N=50k) | 272.68 ms / 203,652 KB (4.07 KB/act, N=50k) | **112.45 ms / 182,588 KB** (3.65 KB/act, N=50k) | 54.24 ms / 3,988 KB (3.99 KB/act, N=1k OS-limit) | 70.65 ms / 5,356 KB (5.36 KB/act, N=1k OS-limit) |
| `churn` (`N=10,000`, `batch=64`) | us/actor (wall ms) | 3.50 (35.04 ms) | 0.91 (9.06 ms) | 3.32 (33.23 ms) | **0.65** (6.50 ms) | 24.20 (241.97 ms) | 34.72 (347.18 ms) |
| `http_ka` (`64x200` = `12,800` reqs) | req/s (`p50` / `p99` us, server VmHWM) | 380,465.1 (152.5 / 265.2 us, 7,940 KB) | 173,975.7 (274.9 / 1,416.2 us, 13,956 KB) | 200,156.1 (248.9 / 611.2 us, 71,656 KB) | 98,137.0 (392.2 / 2,215.5 us, 349,820 KB) | 418,656.3 (113.2 / 298.7 us, 2,228 KB) | **529,023.5** (105.2 / 300.4 us, 3,488 KB) |

Verified bit-for-bit identical checksums across all 6 languages (`W=4` workers, median of 3 runs, stdlib-only with zero external packages, commit `5b9876b`): `pingpong=100000`, `ring=100000`, `fanout=1250025000` (`N=50,000`) / `500500` (`N=1,000` OS-limit), `churn=150055000`, `http_ka=39129600`.
<!-- BENCH:CONCURRENCY_TABLE:END -->

<!-- BENCH:CONCURRENCY_SUMMARY:START -->
On `W=4` workers (median of 3 runs, zero external packages, verified identical checksums), Alien ACR (`--acr -O2`) leads `pingpong` at **94.8 ns/hop** (**1.71x** faster than Go, **2.18x** faster than Node.js, **2.24x** faster than Erlang, **82x** faster than C pthreads, and **88x** faster than Rust `std`, at `1.35 MB` VmHWM), delivers **380.5k req/s** on HTTP/1.1 keep-alive (**3.88x** Node.js, **2.19x** Go `net/http`, and **1.90x** Erlang with full actor-per-connection isolation), runs `ring` (`207.1` vs Erlang `453.8 ns/hop`, **1.87x** faster than Node.js, **1.06x** faster than Go) and `churn` (`3.50 us/actor`, **6.9x–9.9x** faster than C/Rust), and scales to `50,000` simultaneously live actors on 4 workers (where C/Rust hit OS-thread limits at `1,000`, while Go, Node.js, and Erlang use `2.77`, `3.65`, and `4.07 KB/actor` vs Alien's `27.83 KB/actor` guarded stacks).
<!-- BENCH:CONCURRENCY_SUMMARY:END -->

---

## 5. Alien-ML Benchmarks (vs. PyTorch & Quantized Inference)

Measured CPU training, fused kernel, and quantized LLM inference benchmarks for Alien-ML (`exp.ml`) compared against PyTorch MKL and across `FP32`/`Q8_0`/`Q8_VNNI`/`Q4_G32` decode modes. Memory figures report two different metrics: Alien-ML `peak_bytes` is the daemon tensor-pool peak, whereas PyTorch reports full-process RSS. See the [Alien-ML User Guide](ML-GUIDE.md), raw results in [`bench/ml/results.json`](../bench/ml/results.json), and runners [`bench/ml/run_bench.aln`](../bench/ml/run_bench.aln) and [`bench/ml/bench_infer.aln`](../bench/ml/bench_infer.aln).

![Alien-ML Benchmarks: vs. PyTorch & Quantized Inference](assets/bench-ml.svg)

<!-- BENCH:ML_BENCH_TABLE:START -->
#### Alien-ML vs. PyTorch (`2.5.1+cpu`) (CPU Training, Fusion & Graph Compilation)

| Workload | **Alien-ML** | PyTorch (`2.5.1+cpu`) | Comparison | Alien-ML tensor-pool peak | PyTorch process RSS |
|---|---:|---:|---:|---:|---:|
| `gemm_f32_256` (single) | **0.069 ms (488 GF/s)** | 0.094 ms (358 GF/s) | **1.36x faster single** | 6.00 MiB | 213.8 MiB |
| `gemm_f32_256` (batch-8) | **0.477 ms (563 GF/s)** | 0.558 ms (481 GF/s) | **1.17x faster batch-8** | 6.00 MiB | 213.8 MiB |
| `fused_rmsnorm_gelu_block` (eager, unfused) | **0.093 ms** | 0.248 ms | **2.67x faster eager** | 0.44 MiB | 310.7 MiB |
| `fused_rmsnorm_gelu_block` (fused) | **0.024 ms** (29 -> 1 launches) | 0.083 ms | **3.50x faster fused** | 0.44 MiB | 310.7 MiB |
| `fused_rmsnorm_gelu_block` (graph compile) | **0.124 ms** | 5,329 ms | **42,900x faster** | 0.44 MiB | 310.7 MiB |
| `cold_compile_plan` (1st) | **0.119 ms** | 84.4 ms | **708x faster** | 0 B | 312.0 MiB |
| `cold_compile_plan` (median) | **0.044 ms** | 80.3 ms | **1,835x faster** | 0 B | 312.0 MiB |
| `gpt2_kv_decode` (16 tok) | **0.312 ms/tok (3,203 tok/s)** | 0.468 ms/tok (2,139 tok/s) | **1.50x faster** (1.36x vs recompute) | 0.54 MiB | 310.7 MiB |
| `minigpt_step_small` (64 tok/step) | **4.40 ms (14,551 tok/s)** | 7.92 ms (8,076 tok/s) | **1.80x faster** | 2.82 MiB | 269.1 MiB |

*Memory note: `Alien-ML tensor-pool peak` measures the daemon tensor-pool allocator peak, while `PyTorch process RSS` measures full-process `ru_maxrss`; they measure different quantities and are not a like-for-like comparison.*

#### Alien-ML Quantized Inference, Radix Prefix Cache & CoW Fork (`llama`, 2L / `d=128`)

| Inference Mode / Feature | Metric | Storage / Speedup | Notes |
|---|---|---:|---|
| FP32 | 0.33 ms TTFT / 0.09 ms TPOT (10,742 tok/s) | 1,152 KiB (1.00x) | Baseline weights |
| Q8_0 | 0.28 ms TTFT / 0.09 ms TPOT (10,780 tok/s) | 296 KiB (3.89x) | 74% smaller linear weights |
| Q8_VNNI | 0.27 ms TTFT / 0.08 ms TPOT (**12,960 tok/s**) | 296 KiB (3.89x) | AVX-512 VNNI int8 path |
| **Q4_G32** | 0.31 ms TTFT / 0.09 ms TPOT (11,011 tok/s) | **180 KiB (6.40x)** | 84% smaller linear weights |
| **Radix Prefix Cache** (32-tok prefix) | 1.59 ms cold -> **0.12 ms** warm TTFT | **14x faster** | 93% lower warm TTFT |
| **CoW Fork Rollouts** (4x8 tok, 23 shared) | 3.59 ms indep -> **2.34 ms** fork | **1.53x faster** | Copy-on-write KV sharing |
| Speculative Decode (Q4 draft `k=4` -> FP32) | 2.80 ms vs **2.04 ms** FP32 ref (12 tok) | 0.73x | Exact speculative-decode parity verified |

*Host: `AMD EPYC-Genoa Processor` (`8` threads, median of `20` runs, commit `3fc64913`); peak inference tensor pool: `6.94 MiB`; active handles after all benchmarks: `0` (0 leaks).*
<!-- BENCH:ML_BENCH_TABLE:END -->

<!-- BENCH:ML_BENCH_SUMMARY:START -->
On `AMD EPYC-Genoa Processor` (`8` threads, median of `20` runs, `0` leaked handles), Alien-ML compiles graph plans **708x–42,900x faster** than PyTorch `2.5.1+cpu` (`0.044`–`0.124 ms` vs `80.3`–`5,329 ms`) and runs unfused eager RMSNorm+GELU **2.67x faster** (`0.093` vs `0.248 ms`) and runs `256x256` single GEMM **1.36x faster** (`488` vs `358 GF/s`); in quantized inference, it shrinks linear weights by **6.4x** with `Q4_G32` (`180 KiB` vs `1,152 KiB`), accelerates warm TTFT by **14x** with radix prefix caching (`0.12` vs `1.59 ms`), and speeds up CoW fork rollouts by **1.53x** (`2.34` vs `3.59 ms`).
<!-- BENCH:ML_BENCH_SUMMARY:END -->

---

## 6. Workload 5: Lean 4 Formal Verifiability

**Why measure formal verifiability?** Unit tests only verify sampled inputs; formal verification in a proof assistant like **Lean 4** mathematically proves that invariants (bounds safety, algebraic laws, security rules, termination) hold across **every possible input**, catching subtle corner cases that tests miss and giving AI-generated code an unforgeable correctness gate. This benchmark measures how much friction each language adds when trying to prove real code correct.

Pure-by-default semantics (no mutable globals, no pointer aliasing, no `unsafe` blocks, no signed-overflow UB, plus managed GC) let [`build/alien-lean`](../tools/xa_lean.aln) mechanically extract unmodified Alien source directly into kernel-checked **Lean 4** (`0 sorry`, `0 sorryAx`), eliminating the manual heap, aliasing, framing, and `int64_t` overflow hypotheses required to verify C11 code and avoiding the static mutation/pointer/unsafe/FFI hazards found in Erlang, Node.js, Python, Rust, Go, and C11. Browse concrete extracted proofs in [`bench/verify/contracts_demo.lean`](../bench/verify/contracts_demo.lean) (13 auto-proved "freebie" theorems with zero handwritten Lean) and [`bench/verify/alien_proofs.lean`](../bench/verify/alien_proofs.lean) (8 universal theorems over [`bench/verify/alien_extracted.lean`](../bench/verify/alien_extracted.lean)), or see [Why Formal Verification & Example Workflows](verification-and-security.md#why-formal-verification-and-why-lean-4).

![Formal Verifiability with Lean 4: Why Purity, Immutability & GC Matter](assets/bench-verification.svg)

<!-- BENCH:VERIF_TABLE:START -->
#### Static Verification-Surface Audit (`bench/mini_alien.*`, All 7 Languages)

| Verification-Surface Metric | **Alien** | Erlang/OTP | Python | Rust | Go | Node.js | C11 |
|---|---:|---:|---:|---:|---:|---:|---:|
| Total LOC / Functions | **1,314 / 79** | 1,630 / 83 | 1,637 / 95 | 2,454 / 44 | 3,178 / 73 | 1,897 / 71 | 2,835 / 90 |
| Mutable globals | **0** | 0 | 2 | 0 | 6 | 2 | 0 *(1 atomic)* |
| Mutating bindings / `RefCell` | **0** | 0 | 103 mut sites | 124 `mut` + 10 `RefCell` | 316 mut sites | 523 mut sites | unmanaged |
| Raw ptr derefs / `malloc`+`free` | **0 / 0** | 0 / 0 | 0 / 0 | 1 / 0 | 17 / 0 | 0 / 0 | 716 / 18 |
| `unsafe` blocks / FFI (`dlopen`/plugin) | **0 / 0** | 0 / 0 | 0 / 0 | 2 / 9 | 0 / 1 | 0 / 0 | ALL* / 4 |
| Signed `int64_t` overflow UB sites | **0** | 0 | 0 | 0 | 0 | 0 | 230 |
| Dynamic `exec`/`eval` | **0** | 2 | 1 | 0 | 2 | 1 | 0 |
| **Total counted hazards** | **0** | 2 | 106 | 146 | 342 | 526 | 968 |
| GC managed | **YES** | YES | YES | no | YES | YES | no |
| Compiler pure enforcement | **YES** | no | no | no | no | no | no |
| Direct 1-to-1 Lean 4 extraction | **YES (`3.28 ms`)** | no | no | no *(Charon/Aeneas)* | no | no | no *(CompCert/VST)* |

*\*C11 has no safe/unsafe boundary; raw pointers and undefined behavior apply throughout.*

#### Live Lean 4.36.0 Kernel Proof Comparison (7/7 Universal Theorems)

| Lean 4.36.0 Metric | **Alien** | C11 Machine Model | Ratio (C11 / Alien) |
|---|---:|---:|---:|
| Mechanical AST -> Lean 4 extraction | **3.28 ms** *(1,236 LOC auto)* | manual | automated |
| Handwritten Lean 4 proof/model LOC | **103 LOC** *(77 code LOC)* | 514 LOC *(423 code LOC)* | **4.99x** *(5.49x code)* |
| Total Lean LOC (auto + handwritten) | 1,339 LOC | 514 LOC | 0.38x |
| Side-condition hypotheses (7 thms) | **1** *(`k1 != k2` only)* | 53 *(ptr/alias/frame/UB)* | **53.0x** |
| Kernel result (`#print axioms`) | **7/7 PASS (+1 cor.) (`0 sorry`)** | 7/7 PASS (`0 sorry`) | exact parity |

In addition to the 7 benchmark theorems, `make verify` kernel-checks **512 formal theorems** across 6 compiler/security/GC/actor/macro suites (including **53/53** certified E-graph optimizer laws) with **0 `sorry`** and **0 `sorryAx`**.
<!-- BENCH:VERIF_TABLE:END -->

---

## 7. Token Efficiency, Code & Binary Footprint

### 7.1 Agent Token Efficiency & Code Compactness

Pure S-expressions, 1-token polymorphic defaults, GC (eliminating ownership/lifetime boilerplate), and hygienic macros give Alien the lowest estimated LLM token cost, non-comment LOC, code byte size, and gzip entropy across all 7 implementations of `bench/mini_alien.*` ([`bench/mini_alien.aln`](../bench/mini_alien.aln)).

![Agent Token Efficiency & Code Compactness](assets/bench-tokens.svg)

<!-- BENCH:TOKEN_TABLE:START -->
| Language | Code LOC | Code Bytes | Est. LLM Tokens (`chars/4`) | Lex Tokens | Gzip Entropy | Ratio vs Alien |
|---|---:|---:|---:|---:|---:|---:|
| **Alien (`mini_alien.aln`)** | **1,173** | **47.8 KB** | **11,956** | 12,595 | **9.0 KB** | **1.00x** |
| Python (`mini_alien.py`) | 1,352 | 49.2 KB | 12,299 | 10,375 | 10.4 KB | 1.03x |
| Erlang (`mini_alien.erl`) | 1,484 | 61.1 KB | 15,271 | 17,234 | 11.1 KB | 1.28x |
| Node.js (`mini_alien.js`) | 1,752 | 70.1 KB | 17,524 | 18,892 | 15.6 KB | 1.47x |
| Go (`mini_alien.go`) | 2,965 | 72.9 KB | 18,234 | 20,050 | 17.5 KB | 1.53x |
| Rust (`mini_alien.rs`) | 2,323 | 88.2 KB | 22,042 | 17,538 | 14.9 KB | 1.84x |
| C11 (`mini_alien.c`) | 2,554 | 90.0 KB | 22,494 | 20,863 | 17.9 KB | 1.88x |

*Comments are stripped before measuring `Code LOC`, `Code Bytes`, `Est. LLM Tokens`, `Lex Tokens`, and `Gzip Entropy`. Note that S-expression parentheses are counted individually in `Lex Tokens` (where Python (`mini_alien.py`) is lowest) while Alien has the fewest non-comment LOC, code bytes, estimated LLM tokens, and compressed gzip entropy across all 7 languages.*
<!-- BENCH:TOKEN_TABLE:END -->

### 7.2 Code & Compiled Binary Footprint

Total source size and compiled binary/bytecode footprint across all 7 languages. Alien emits standalone, fully static zero-libc ELF64 executables that need only the Linux kernel.

![Code & Compiled Binary Footprint (7 Languages)](assets/bench-code-and-binary.svg)

<!-- BENCH:CODE_TABLE:START -->
| Arm | Compile (med) | Compile (min) | Binary / Bytecode | Deps / Runtime | Source LOC | Source Bytes | Est. LLM Tokens |
|---|---:|---:|---:|---|---:|---:|---:|
| **Alien (`-O1`)** | **51.08 ms** | 44.38 ms | **689.4 KB** | **static (0 libc)** | **1,314** | **51.8 KB** | **~12,960** |
| **Alien (`-O2`)** | **59.79 ms** | 58.18 ms | **693.6 KB** | **static (0 libc)** | **1,314** | **51.8 KB** | **~12,960** |
| Go (`go1.27.3`) | 71.63 ms | 66.67 ms | 5.65 MB | dynamic (1 libs) | 3,178 | 76.0 KB | ~19,001 |
| Erlang (`erlc`, BEAM OTP 26) | 1,118.49 ms | 1,087.52 ms | 38.0 KB | BEAM OTP 26 | 1,630 | 64.3 KB | ~16,070 |
| C11 (`gcc -O0`) | 177.28 ms | 176.59 ms | 71.9 KB | dynamic (1 libs) | 2,835 | 94.0 KB | ~23,510 |
| C11 (`gcc -O2`) | 959.07 ms | 865.78 ms | 65.7 KB | dynamic (1 libs) | 2,835 | 94.0 KB | ~23,510 |
| Rust (`rustc -O0`) | 992.05 ms | 781.99 ms | 11.22 MB | dynamic (2 libs) | 2,454 | 90.2 KB | ~22,560 |
| Rust (`rustc -O`) | 2,489.26 ms | 2,481.26 ms | 10.78 MB | dynamic (2 libs) | 2,454 | 90.2 KB | ~22,560 |
| Node.js (v24.19.0) | n/a | n/a | n/a | Node.js v24.19.0 | 1,897 | 72.6 KB | ~18,143 |
| Python (CPython 3.12.16) | n/a | n/a | n/a | CPython 3.12.16 | 1,637 | 52.7 KB | ~13,170 |
<!-- BENCH:CODE_TABLE:END -->

---

## 8. Additional A/B Harnesses

Interleaved A/B harnesses compare two compiler builds on focused runtime routines; each benchmark prints a checksum or digest prefix so the two builds' results can be compared:

| Harness | Measures | Usage |
|---|---|---|
| [`bench/f64_bench_run.aln`](../bench/f64_bench_run.aln) | Ryu `f64` printing, Eisel-Lemire parsing, and shortest round-trips ([`bench/f64_bench.aln`](../bench/f64_bench.aln)) | `bench/f64_bench_run.aln OLD_COMPILER NEW_COMPILER [RUNS=9]` |
| [`bench/hmac_bench_run.aln`](../bench/hmac_bench_run.aln) | SHA-256/HMAC-SHA256 on 64 MiB bulk data and 300,000 small messages ([`bench/hmac_bench.aln`](../bench/hmac_bench.aln)) | `bench/hmac_bench_run.aln OLD_COMPILER NEW_COMPILER [RUNS=9]` |
| [`bench/map_key_prepare.aln`](../bench/map_key_prepare.aln) | One `map-keys` call over keys that share an `n`-node graph | compile it, then run `--call bench-deep --args '(8192)'` |

---

## 9. Reproducing & Auto-Updating

Running `make bench`, `./bench/acr/conc_bench/run_conc_bench.sh`, or `make verify` automatically refreshes all 7 SVG charts and delimited Markdown tables whenever full results are written (unless `UPDATE_BENCH_DOCS=0`). For Alien-ML, after `./bench/ml/run_bench.aln` successfully writes `--out-json`, if that path resolves to `<repo>/bench/ml/results.json` and `UPDATE_BENCH_DOCS` is not `0`, it runs `tools/scripts/update-bench-docs.aln --root <repo>`; otherwise it prints a skip message:

```bash
make all                                                               # Build self-hosted compiler + all 14 native tools
make bench                                                             # Workloads 1-4 across 7 languages (writes bench/results.json + updates charts/docs)
./bench/acr/conc_bench/run_conc_bench.sh                               # 6-language ACR concurrency suite (writes bench/acr/conc_bench/results.json + updates charts/docs)
./bench/ml/run_bench.aln --out-json bench/ml/results.json --with-infer # Alien-ML CPU + quantized inference (writes bench/ml/results.json; updates docs if path resolves to <repo>/bench/ml/results.json)
make verify                                                            # Workload 5 Lean 4 proofs (writes verif_results.json + updates charts/docs)
make update-bench-docs                                                 # Regenerate all 7 docs/assets/bench-*.svg charts + 4 Markdown docs
```

Check whether committed charts and tables match the latest JSON data (pure Alien, zero Python):

```bash
PATH="$PWD/build:$PATH" ./tools/scripts/update-bench-docs.aln --check
```

To run [`./bench/run_bench.aln`](../bench/run_bench.aln), [`./bench/acr/conc_bench/run_conc_bench.sh`](../bench/acr/conc_bench/run_conc_bench.sh), [`./bench/ml/run_bench.aln`](../bench/ml/run_bench.aln), or [`./bench/verify/run_verify.aln`](../bench/verify/run_verify.aln) without modifying documentation files, pass `UPDATE_BENCH_DOCS=0`.
