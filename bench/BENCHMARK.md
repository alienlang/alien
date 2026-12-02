# Alien vs Python vs C vs Rust — 5-Workload Mini-Alien & Formal Verifiability Benchmark

Head-to-head benchmark implementing the **exact same 4-workload Mini-Alien core** (S-expression parser, static auditor, TCO symbolic evaluator with closures & persistent maps, 4-core parallel batch parser, and 20-function dynamic live codegen) plus **Workload 5: Formal Verifiability with Lean 4** across **Alien (`--pure` `-O1` / `-O2`)**, **Python 3.12**, **C11 (`gcc -O0`/`-O2`)**, and **Rust (`rustc 1.100.0 -O0`/`-O`)**.

- **Host**: Linux x86-64, 4 vCPUs, `Python 3.12.3`, `gcc 13.3.0`, `rustc 1.100.0`, `Lean 4.36.0`, `Alien` (`build/alien-compiler`, zero `gcc`/`as`/`ld`/`libc`).
- **Verification**: All 7 execution arms verified **100% bit-for-bit identical stdout** on all 4 execution workloads (`bench/run_bench.sh`, raw data in `bench/results.json`), and all Lean 4 theorems verified live with **0 `sorry`** and **0 `sorryAx`** (`bench/verify/run_verify.sh`, raw data in `bench/verify/verif_results.json`). Zero artificial handicaps: C uses chunked bump arenas, FNV-1a interning, persistent 32-way HAMT, `pthreads`, and `dlopen`; Rust uses `SymInterner`, rerootable persistent `HashMap`, `std::thread::scope`, and `cdylib` + `dlopen`; Python uses iterative regex parsing, `ProcessPoolExecutor`, and `exec`; Alien uses 1-token defaults + gradual type hints, flow-sensitive type narrowing, SSE2 scanners, zero-copy `slice`/`sym`, 32-way HAMT, `pmap` (lock-free `rt_intern_buf` + adaptive nursery), inline bump-allocated `vec`/`struct`, unboxed SSE2 `f64` trees, `xa-jit-call`, and optional `-O2` (zero-frame leaf loops, 1-level peel inlining, escape-eliminated slices, FBIP linear spine reuse, zero-TLS exact `bind`/`mv-let`, AST copy-prop/dead-pure-`let`/SRA/`if`-flip, weighted/reclaimed regalloc, batched 2-cons, and 2-pass IR peephole/jump-threading).

---

## Headline: The AI-Agent Inner Loop (`Edit -> Compile -> Run`)

AI agents constantly edit, compile, run, and verify. Total wall time for a single edit-compile-run cycle (`cold_compile_med + run_med`):

| Workload (`Edit->Compile->Run`) | **Alien `-O1`** | **Alien `-O2`** | C `-O0` | Python | Rust `-O0` | C `-O2` | Rust `-O` | Alien vs Best Other |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| `parse-audit` (`3.26 MB`, `1,398` fns) | **185.0 ms** | 217.1 ms | 532.2 ms | 718.5 ms | 1,063.5 ms | 2,076.8 ms | 3,223.8 ms | **2.88x** (17.4x vs Rust `-O`) |
| `eval-symbolic` (`50k` TCO + HAMT) | **106.5 ms** | 136.2 ms | 520.8 ms | 1,077.1 ms | 962.3 ms | 2,074.3 ms | 3,199.6 ms | **4.89x** (30.0x vs Rust `-O`) |
| `parallel-batch` (`56` files, 4c) | **158.3 ms** | 191.2 ms | 536.1 ms | 803.2 ms | 1,016.4 ms | 2,072.6 ms | 3,217.6 ms | **3.39x** (20.3x vs Rust `-O`) |
| `live-codegen` (`20` unseen fns) | **47.5 ms** *(1-shot JIT)* | — | 1,760.2 ms | 504.7 ms | 3,781.3 ms | 3,366.5 ms | 5,616.0 ms | **10.6x** (118.1x vs Rust `-O`) |

> **`live-codegen` methodology (read before quoting the speedup):** the Alien arm is an in-process W^X JIT: the 20 generated functions are compiled and executed inside one already-running Alien process, and the figure excludes Alien's own compiler start-up/compile time (`1-shot` = the single `--jit-aln` invocation). The C and Rust arms instead fork a C/Rust compiler (`cc`/`rustc`) for the generated functions and then run the result. The ratio therefore measures *dynamic code generation latency* (JIT vs. fork+exec of an AOT compiler), not compiler speed or generated-code quality, and should not be read as "Alien is Nx faster than C/Rust" in general. The Python arm has no compile step; its `0.0 ms` compile entry means "not applicable". The interpreter label is derived at run time (`results.json` -> `compile.python.ldd`).
>
> Figures in this file come from earlier host runs and may differ from the current `bench/results.json` (the machine-readable record of the latest `make bench`); `Python 3.12` labels in older tables are historical.

**Alien `--pure` wins #1 on 4/4 agent inner-loop workloads** (`2.9x–10.6x` faster than the best alternative on each task, `11.2x–70.8x` faster than `gcc -O2`, and `17.4x–118.1x` faster than `rustc -O`).

---

## Detailed Breakdown

### 1. Cold Compile Time, Binary Size & Code/Token Footprint

| Arm | Compile (med) | Binary Size | Deps (`ldd`) | LOC | Bytes | Est. LLM Tokens |
|---|---:|---:|---|---:|---:|---:|
| **Alien (`--pure -O1`)** | **64.5 ms** | **194.9 KB** | **static (0 libc)** | **1,187** | **46.6 KB** | **~11,652** |
| **Alien (`--pure -O2`)** | **102.8 ms** | **231.0 KB** | **static (0 libc)** | **1,187** | **46.6 KB** | **~11,652** |
| Python 3.12 | 0.0 ms | N/A | CPython 3.12 | 1,627 | 52.3 KB | ~13,073 |
| C11 (`gcc -O0`) | 441.9 ms | 80.5 KB | dynamic (libc) | 2,826 | 93.6 KB | ~23,398 |
| C11 (`gcc -O2`) | 2,034.5 ms | 70.5 KB | dynamic (libc) | 2,826 | 93.6 KB | ~23,398 |
| Rust (`rustc -O0`) | 762.7 ms | 5,131.4 KB | dynamic (2 libs) | 2,445 | 89.7 KB | ~22,433 |
| Rust (`rustc -O`) | 3,135.1 ms | 4,704.8 KB | dynamic (2 libs) | 2,445 | 89.7 KB | ~22,433 |

- **Compile speed**: Alien `--pure -O1` compiles **`6.9x` faster than `gcc -O0`**, **`31.5x` faster than `gcc -O2`**, and **`48.6x` faster than `rustc -O`**. Opt-in **Alien `-O2`** compiles in **`102.8 ms`** — **`19.8x` faster than `gcc -O2`** and **`30.5x` faster than `rustc -O`** while preserving 100% `--pure` + Lean 4 verifiability!
- **Agent authoring / token cost**: Even *with* gradual type annotations across all 73 functions, Alien's 1-token defaults make it the **most compact implementation** (`1,187` LOC / `46.6 KB` / `~11.65k` est. tokens) — **`2.01x` fewer tokens than C** and **`1.93x` fewer tokens than Rust**, while enforcing `--pure` memory + race safety with zero borrow-checker annotations.
- **Binary footprint**: Alien produces a **`194.9 KB` (`-O1`) / `231.0 KB` (`-O2`) fully static zero-libc ELF64** (`20.4x–24.1x` smaller than Rust `-O`'s `4.70 MB`).

### 2. Steady-State Execution Time (Median of 5 Runs, Bit-for-Bit Identical Output)

| Workload | **Alien `-O2`** | **Alien `-O1`** | C `-O2` | C `-O0` | Rust `-O` | Rust `-O0` | Python 3.12 |
|---|---:|---:|---:|---:|---:|---:|---:|
| `parse-audit` (`269,371` nodes) | 114.30 ms | 120.54 ms | **42.28 ms** | 90.27 ms | 88.70 ms | 300.78 ms | 718.53 ms |
| `eval-symbolic` (`50k` TCO + HAMT) | **33.44 ms** | 41.95 ms | 39.82 ms | 78.85 ms | 64.45 ms | 199.60 ms | 1,077.10 ms |
| `parallel-batch` (`1,297,260` nodes, 4c) | 88.35 ms | 93.80 ms | **38.13 ms** | 94.22 ms | 82.49 ms | 253.66 ms | 803.21 ms |
| `live-codegen` (`20` fns x `50k`) | — | **16.77 ms** *(1-shot 47.5)* | 1,332.02 ms | 1,318.30 ms | 2,480.86 ms | 3,018.61 ms | 504.73 ms |
| *Micro: typed `vec3` `f64` dot (`2M`)* | **22.19 ms** *(min 20.1)* | — | — | — | — | — | *(untyped Alien: 194.41 ms -> **8.8x–9.6x**)* |

Exact verified outputs across all 7 arms:
- `parse-audit`: `AUDIT defuns=1398 forms=1398 nodes=269371 issues=0`
- `eval-symbolic`: `EVAL (420999161 1700250 (1500 31497000) 156500)`
- `parallel-batch`: `PAR files=56 defuns=8516 forms=8516 nodes=1297260`
- `live-codegen`: `CODEGEN n=20 checksum=13525010`

---

### 3. Workload 5: Formal Verifiability with Lean 4 (`bench/verify/`)

AI-generated code is increasingly verified formally in **Lean 4**. Because Alien `--pure` statically bans mutable globals, heap mutation, pointer aliasing, `unsafe` blocks, FFI, and signed-overflow UB — and uses pure S-expression ASTs over exact integers — `build/alien-lean` (`tools/xa_lean.aln`) **mechanically translates unmodified `--pure` Alien source directly into kernel-checked Lean 4** (zero `partial`, zero Mathlib, zero `sorry`, zero `sorryAx`).

#### A. Static Verification-Surface Audit of `bench/mini_alien.*`

| Verification-Surface Metric | **Alien `--pure`** | Rust | C11 | Python 3.12 |
|---|---:|---:|---:|---:|
| Total LOC / Functions | **1,187 / 73** | 2,445 / 44 | 2,826 / 90 | 1,627 / 95 |
| Mutable globals | **0** | 0 | 0 *(1 atomic)* | 2 |
| Mutating bindings / `RefCell` | **0** | 123 `mut` + 10 `RefCell` | unmanaged | 103 mut sites |
| Raw ptr derefs / `malloc`+`free` | **0 / 0** | 1 / 0 | 715 / 18 | 0 / 0 |
| `unsafe` blocks / FFI (`dlopen`) | **0 / 0** | 2 / 9 | ALL* / 4 | 0 / 0 |
| Signed `int64_t` overflow UB sites | **0** | 0 | 230 | 0 |
| Dynamic `exec`/`eval` | **0** | 0 | 0 | 1 |
| Compiler `--pure` enforcement | **YES** | no | no | no |
| Direct 1-to-1 Lean 4 extraction | **YES (`2.0 ms`)** | no *(Charon/Aeneas)* | no *(CompCert/VST)* | no |

*\*C11 has no safe/unsafe boundary; raw pointers and undefined behavior apply throughout.*

#### B. Live Lean `4.36.0` Kernel Proof Comparison (7/7 Universal Theorems)

Proving the exact same **7 universally quantified (`∀`) theorems** (`opt_factor_sound`, `opt_cancel_sound`, `env_get_put_same`, `env_get_put_other`, `pure_audit_rejects_defvar`, `pure_audit_rejects_setq`, `list_rev_acc_spec` + corollary `list_rev_involutive`) live in Lean `4.36.0` — comparing **mechanically extracted Alien `--pure`** (`bench/verify/alien_extracted.lean` + `alien_proofs.lean`) against an apples-to-apples **C11 machine model** (`bench/verify/c_model_proofs.lean` with heap state, `validPtr`, `nonAliasing`, `MemFrame`, and signed `int64_t` `i64Ok` overflow guards):

| Lean 4.36.0 Metric | **Alien `--pure`** | C11 Machine Model | Ratio (C11 / Alien) |
|---|---:|---:|---:|
| Mechanical AST -> Lean 4 extraction | **1.68 ms** *(248 LOC auto)* | manual | automated |
| Handwritten Lean 4 proof/model LOC | **97 LOC** *(70 code LOC)* | 514 LOC *(423 code LOC)* | **5.30x** *(6.04x code)* |
| Total Lean LOC (auto + handwritten) | **345 LOC** | 514 LOC | **1.49x** |
| Side-condition hypotheses (7 thms) | **1** *(`k1 != k2` only)* | 53 *(ptr/alias/frame/UB)* | **53.0x** |
| Kernel result (`#print axioms`) | **7/7 PASS (`0 sorry`)** | 7/7 PASS (`0 sorry`) | exact parity |

---

## Honest Trade-Off Analysis

- **Where C (`gcc -O2`) wins**: Steady-state byte-scanning & manual-arena loops (`parse-audit` `2.70x` and `parallel-batch` `2.32x` faster than Alien `-O2`), thanks to flat unboxed arena layout and GCC SSA global register allocation — at the cost of `19.8x–31.5x` slower compilation, `2.01x` more tokens/LOC, `715` raw pointer derefs, `230` signed-overflow UB sites, and `53x` more formal proof hypotheses.
- **Where Alien (`--pure -O2`) beats `gcc -O2` & `rustc -O`**:
  - **Steady-state `eval-symbolic` (`33.44 ms` vs `gcc -O2` `39.82 ms` [`1.19x` faster!] and `rustc -O` `64.45 ms` [`1.93x` faster!])** — driven by flow-sensitive `pairp`/`vecp` narrowing, 1-instruction typed `car`/`cdr` & `mov rax, [rbx+off]` peepholes, inline nursery bump-alloc `vec`, and zero-TLS TCO — while compiling **`19.8x–30.5x` faster**, producing **`20.4x` smaller static zero-libc binaries (`231 KB` vs `4.70 MB`)**, using **`~2.0x` fewer tokens**, and exporting directly to Lean 4 with `0` `unsafe`/`RefCell`/FFI hazards!
  - **Typed unboxed SSE2 `f64` math (`vec3` 3D dot-product loop)**: **`22.19 ms`** (`min 20.14 ms`) vs untyped Alien `194.41 ms` (**`8.8x–9.6x` speedup**) via 1-instruction struct field loads and unboxed `xmm0..xmm7` SSE2 trees.
- **Where Alien (`--pure -O1` / `-O2`) dominates**:
  - **Every single edit->compile->run agent inner loop (`2.9x–118.1x` faster)**
  - **Live runtime codegen (`xa-jit-call`)**: **`16.8 ms`** standalone (`47.5 ms` 1-shot from cold source) — **`30.1x` faster than Python `exec`**, **`79.4x` faster than C `gcc+dlopen`**, and **`147.9x` faster than Rust `rustc+dlopen`**!
  - **Formal Verifiability (Lean 4)**: **`1.68 ms` mechanical AST -> Lean 4 extraction** (now supporting typed `struct` -> Lean `structure` and typed scalar `def`), **`5.3x` less handwritten proof LOC**, **`53x` fewer proof hypotheses**, **`0` `unsafe`/FFI/UB/aliasing hazards**, and **7/7 live kernel-checked theorems (`0 sorry`)** — 100% preserved by gradual typing and opt-in `-O2`!
- **Where Python wins**: Zero compile step on throwaway scripts whose runtime is `< 50 ms` and where third-party ecosystem libraries matter more than throughput or formal verifiability.

---

## Reproduce

```bash
make all
make bench    # Workloads 1-4 (Alien vs Python vs C vs Rust)
make verify   # Workload 5 (alien-lean extraction + Lean 4.36.0 kernel proofs + audit)
```
