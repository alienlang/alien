<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-lockup-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-lockup-light.svg">
    <img alt="Alien — Agent Language: Immutable, Effect-safe, Native" src="docs/assets/alien-lockup-light.svg" width="520">
  </picture>
</p>

# Alien — **A**gent **L**anguage: **I**mmutable, **E**ffect-safe, **N**ative

**A minimalist, speed-obsessed, memory-safe, formally verifiable native language designed for AI agents — with zero human syntax overhead.**

Alien compiles pure S-expression ASTs directly into standalone, static, zero-libc Linux ELF64 executables, strict W^X in-process JIT machine code, and kernel-checked **Lean 4** proofs. The day-to-day toolchain (compiler, linker, optimizer, evaluator, renderer, formatter, native verifier, fuzzer, test suite) is self-hosted in Alien and needs **no `gcc`, no `as`/`ld`, no `libc`, and no Python**.

---

## Highlights

- **Zero Surface Syntax Overhead**: Pure S-expression ASTs (`def`, `struct`, `data`, `match`, `module`, `import`) plus concise 1-token polymorphic defaults (`len`, `at`, `put`, `get`, `has`, `del`, `str`, `sym`, `int`, `cat`, `sub`, `byte`) compile directly to native x86-64 machine code (plus portable AIR / Linux AArch64 cross-compilation).
- **Strictly Immutable & Pure by Default**: No mutable globals, no `setq`, no `while`, no heap write barriers. Every function with zero tags is pure by default; side effects require explicit transitive capability tags (`!io`, `!fs`, `!net`, `!exec`, `!actors`, `!jit`, `!try`), enforced statically across modules and at runtime.
- **Parameterized Containers & Haskell-Style Gradual Typing**: Optional gradual hints with statically unified `(vec T)`, `(list T)`, `(pvec T)`, `(map K V)`, `(pair A B)`, and unique `(!vec T)` / `(!map K V)` (zero runtime element-check overhead), explicit function-level type parameters `(def (swap a b) ...)`, statically checked function types `(fn (A ...) R)`, zero-cost `(type ...)` aliases, nominal `(newtype ...)` & generic `(do-with ...)` macros, generic `(data ...)` / `(struct ...)` with exhaustive O(1) `match`, scoped `(with-arena ...)` bump arenas, and affine uniqueness (`!T`) unlocking zero-allocation FBIP mutation and AVX2+FMA3 SIMD kernels ([Language Guide](docs/language-guide.md#data-types-generics-struct-data-and-match)).
- **Rust/Erlang 3-Layer Error Handling (No Pervasive Unchecked Exceptions)**: Pure embedded safe lookups (`map-get-or`/`get-or`, `vec-get-or`, `pvec-get-or`, `list-head-or`) and pure `try-parse-lisp`; standard pure [`lib/result.aln`](lib/result.aln) (`Option`/`Result` + combinators) + [`lib/result_io.aln`](lib/result_io.aln) + hygienic `let-result`/`let-some`/`let-ok` macros; and **nestable** `!try` fault boundaries (`xa-try`) paired with Erlang-style `spawn`/`monitor` supervision ([Error Handling Model](docs/language-guide.md#error-handling-model-rusterlang-3-layer-split)).
- **Built-In Formal Verification & Proof-Carrying Optimization**: Write inline refinements `(x i64 (> x 0)) -> (i64 (>= result 0))` or `requires`/`ensures`/`decreases` clauses and verify them with one command — either zero-dependency native (`--verify-native`) or mechanized **Lean 4** (`--verify`, `0 sorry`), paired with a proof-carrying parallel E-graph optimizer (`--opt`).
<!-- BENCH:HIGHLIGHTS_SPEED:START -->
- **Fast Agent Loop & Native Speed**: Compiles **7.8x–25.8x faster** than C `-O2` / Rust `-O` (and **1.2x** faster than Go (`-O1`), **13.3x–21.4x** faster than Erlang `erlc`; `~149 ms` cold `-O1`, `~240 ms` `-O2`, `~29 ms` warm daemon `--fast`, `0.7 ms` `--eval-fast`). In **pure steady-state runtime (compile time excluded)**, `-O2` beats `rustc -O` by **1.49x** on `parse-audit` (`296` vs `441 ms`) and **1.87x** on `parallel-batch` (`111` vs `207 ms`), beats Go by **1.94x** on `eval-symbolic` (`38.6` vs `75.0 ms`), beats Erlang/BEAM by **4.4x–11.1x** and Python by **10.7x–24.8x**, splits workloads with `gcc -O2` on the Mini-Alien suite, and hits **5.1x** faster than `gcc -O2` on 256-bit AVX2+FMA3 `f64-vec-dot` ([full benchmarks](#benchmarks-at-a-glance)).
<!-- BENCH:HIGHLIGHTS_SPEED:END -->
- **Unified Concurrent & Distributed Programming**: Like Erlang, Alien unifies local multicore concurrency and distributed multi-node programming under the same actor message-passing paradigm (`spawn`, `send`, `recv-match`, `monitor` across local and authenticated remote TCP PIDs) alongside zero-copy pure parallelism (`par-let`, `pmap`, `pmap-vec`, deterministic `pfold`). Strict immutability makes location-transparent messaging safe by construction — something languages with mutable state or ownership boundaries like Go and Rust cannot unify under one model without separate concurrency and RPC layers.
<!-- BENCH:HIGHLIGHTS_TOKENS:START -->
- **Lowest Agent Token & LOC Cost**: Pure S-expressions, 1-token polymorphic defaults, GC (zero ownership/lifetime boilerplate), and hygienic macros make Alien the most compact of all 6 languages on `mini_alien` (comments stripped): **`11,947` est. LLM tokens** (`1,172` code LOC, `9.0 KB` gzip entropy) — **1.03x** fewer than Python, **1.28x** fewer than Erlang, **1.53x** fewer than Go (`2.53x` less LOC), **1.84x** fewer than Rust (`1.98x` less LOC), and **1.88x** fewer than C11 (`2.18x` less LOC) ([token & verifiability charts](#verifiability--token-efficiency)).
<!-- BENCH:HIGHLIGHTS_TOKENS:END -->
- **Human Code Review Views**: Keep the repo 100% pure S-expressions while rendering readable, semantics-preserving **Python**, **TypeScript**, **JavaScript**, **Rust**, **Go**, or **Erlang** views (preserving Alien `;;` docblocks) on demand (`--render`), automatically in `git diff` (`--setup-git-diff`), or incrementally across the codebase in [`src_rendered/`](src_rendered/).
- **Hardened W^X Sandboxing**: Run untrusted code in-process with W^X, fuel, and memory caps (`--sandbox` / `xa-jit-sandbox`), or in a Tier-2 OS-isolated `fork` + `RLIMIT_*` + `seccomp-bpf` subprocess (`--safe-jit` / `xa-jit-sandbox-isolated`).
- **Self-Hosted Fixed Point**: All 22 compiler modules and 13 native CLI tools are written in pure Alien and verified to a byte-identical **Stage-2 == Stage-3** fixed point, backed by 504 kernel-checked Lean 4 theorems.

---

## Execution & Checking Tradeoff Continuum

Alien spans the full latency-vs-assurance spectrum in **one language and runtime** — dial static checking and optimization intensity per command without rewriting code ([full continuum & `--no-typecheck` rules](docs/cli-and-tooling.md#execution--checking-tradeoff-continuum)):

| Tier | Mode / Flags | Typical Latency | Checking & Safety |
|---|---|---:|---|
| **1. Fast scripting / dev loop** | `alien-run` · `--eval-fast` · `--jit-aln` *(optional `--no-typecheck`)* | `~0.7 ms` warm RPC | Optional `--no-typecheck` defers offline static typing; syntax, arity, runtime type/memory guards, `!T` uniqueness & `--caps` stay active |
| **2. Warm daemon AOT** | `--fast` *(`-O1`/`-O2`, optional `--no-typecheck`)* | `~29 ms` warm RPC | Full static typing by default (or per-request `--no-typecheck`), emitting zero-fork static ELF64 |
| **3. Default `-O1` AOT** | `alien --file app.aln` | `~149 ms` cold | Full static unification typing (parameterized containers, generic fns/ADTs, checked `(fn ...)`) + fast native code |
| **4. Release `-O2` AOT** | `alien --file app.aln -O2` | `~240 ms` cold | Full static typing enabling unboxed `$f64` ABI, BCE/SRA, FBIP & 256-bit AVX2+FMA3 SIMD |
| **5. Proof-carrying & verified** | `--opt` + `--verify-native` / `--verify` | `~3.3 ms` extract + prover | Always statically checked (rejects `--no-typecheck`); E-graph laws + `0 sorry` Lean 4 proofs |

---

## Alien by Example

### 1. Generic ADTs, Exhaustive `match` & Verified Refinements

Define generic algebraic data types, guard patterns with `:when`, and attach inline refinement contracts that are checked statically by the native verifier or discharged automatically in Lean 4:

```lisp
(data (Option a)
  (None)
  (Some (val a)))

;; Extracts a positive payload, falling back to a non-negative default.
(def unwrap-positive ((opt (Option i64)) (fallback i64 (>= fallback 0))) -> (i64 (>= result 0))
  (match opt
    (None fallback)
    ((Some v) :when (> v 0) v)
    ((Some _) fallback)))

(def demo () -> (i64 (>= result 0))
  (+ (unwrap-positive (Some 42) 0)
     (unwrap-positive (None) 7)))
```

Compile, run, and verify it:

```bash
build/alien --file unwrap.aln --run demo
# => 49

# Zero-dependency native certifying verifier (no Lean or Python required)
build/alien --file unwrap.aln --verify-native --json
# => {"ok":true,"stage":"verify-native",...,"contracts":2,"specs":2,"vcs":20,"kernel_certs":14,...}

# Auto-extract to Lean 4 and prove every contract (0 sorry; requires lean4)
build/alien --file unwrap.aln --lean --out unwrap.lean
build/alien --file unwrap.aln --verify --json
```

`--lean` automatically generates self-contained, zero-`partial`, zero-Mathlib Lean 4 definitions and auto-discharged contract theorems directly from unmodified pure Alien functions:

```lean
inductive OptionVal (a : Type) where
  | none : OptionVal a
  | some (val : a) : OptionVal a
  deriving Repr, DecidableEq

def unwrap_positive_typed (__xal_var_opt : OptionVal Int) (__xal_var_fallback : Int)
    (_h_req0 : __xal_var_fallback ≥ 0 := by ...) : Int :=
  match __xal_var_opt with
  | .none => __xal_var_fallback
  | .some __xal_var_v => if _h_wg : __xal_var_v > 0 then __xal_var_v else ...

theorem unwrap_positive_spec (__xal_var_opt : OptionVal Int) (__xal_var_fallback : Int)
    (_h_req0 : __xal_var_fallback ≥ 0) :
    let __xal_result := unwrap_positive_typed __xal_var_opt __xal_var_fallback _h_req0
    __xal_result ≥ 0 := by
  dsimp only [unwrap_positive_typed]; repeat (first | rfl | split | omega | ...)
#print axioms unwrap_positive_spec
```

### 2. Parameterized Containers, Polymorphic Functions & Typed `Result`

Combine zero-cost `(type ...)` aliases, statically unified containers like `(map str i64)` and `(pair a b)`, explicit function-level type parameters `(def (swap a b) ...)`, and pure `Option`/`Result` propagation with `let-result`:

```lisp
(import result)
(import macros)

(type Scores (map str i64))

(def (swap a b) ((p (pair a b))) -> (pair b a)
  (cons (cdr p) (car p)))

(def total-pair ((scores Scores) (k1 str) (k2 str)) -> (Result i64 str)
  (let-result ((a (option-to-result (map-get-opt scores k1) "missing k1"))
               (b (option-to-result (map-get-opt scores k2) "missing k2")))
    (Ok (+ a b))))

(def demo ()
  (let ((scores (put (put (make-map) "alice" 19) "bob" 23)))
    (list (swap (cons "ok" 42))
          (result-unwrap-or (total-pair scores "alice" "bob") -1)
          (result-unwrap-or (total-pair scores "alice" "carol") -1))))
```

```bash
build/alien --lib-dir lib --file scores.aln --caps none --run demo
# => ((42 . "ok") 42 -1)
```

### 3. Human-Readable Code Review (`--render`)

Agents write pure S-expressions; humans review familiar typed **Python**, **TypeScript**, **JavaScript**, **Rust**, **Go**, or **Erlang** (with `;;` docblocks preserved automatically) without maintaining a second source of truth. The same `unwrap.aln` above renders cleanly across paradigms:

**Rust (`build/alien --file unwrap.aln --render rust`):**

```rust
// [Alien pure view (rust) | 2 fns, 1 structs | 0 effectful]

#[derive(Debug, Clone, PartialEq)]
pub enum Option<A> {
    None,
    Some(A),
}

/// Extracts a positive payload, falling back to a non-negative default.
pub fn unwrap_positive(opt: Option<i64>, fallback: i64) -> i64 {
    debug_assert!((fallback >= 0));
    let result = {
        match opt {
            Option::None => { fallback }
            Option::Some(v) if (v > 0) => { v }
            Option::Some(_) => { fallback }
        }
    };
    debug_assert!((result >= 0));
    result
}
// ... (pub fn demo() -> i64 omitted for brevity)
```

**Go (`build/alien --file unwrap.aln --render go`):**

```go
// [Alien pure view (go) | 2 fns, 1 structs | 0 effectful]
package alien

type Option[A any] interface { isOption() }
type None[A any] struct{}
type Some[A any] struct { Val A }

// Extracts a positive payload, falling back to a non-negative default.
func unwrapPositive(opt Option[int64], fallback int64) int64 {
	alAssert((fallback >= 0), "requires")
	result := func() int64 {
		__xar_m := opt
		if func() bool { _, ok := __xar_m.(None); return ok }() {
			return fallback
		} else if func() bool { _, ok := __xar_m.(Some); return ok }() && func(v any) bool { return (v > 0) }(__xar_m.(Some).Val) {
			v := __xar_m.(Some).Val
			return v
		} else if func() bool { _, ok := __xar_m.(Some); return ok }() {
			return fallback
		} else {
			return nil
		}
	}()
	alAssert((result >= 0), "ensures")
	return result
}
// ... (semantics helpers & demo() omitted for brevity)
```

**Erlang (`build/alien --file unwrap.aln --render erl`):**

```erlang
% [Alien pure view (erlang) | 2 fns, 1 structs | 0 effectful]
-module(alien_mod).
-export([unwrap_positive/2, demo/0]).

%% -type option(A) :: {none} | {some, A}.

%% Extracts a positive payload, falling back to a non-negative default.
% -spec unwrap_positive(option(integer()), integer()) -> integer().
unwrap_positive(Opt, Fallback) ->
    al_assert((Fallback >= 0), "requires"),
    Result_1 = case Opt of
        {none} -> Fallback;
        {some, V} when (V > 0) -> V;
        {some, _} -> Fallback;
        _ -> nil
    end,
    al_assert((Result_1 >= 0), "ensures"),
    Result_1.
%% ... (demo/0 & semantics helpers omitted for brevity)
```

Configure Git so `git diff` automatically renders `.aln` files in your preferred language:

```bash
build/alien --setup-git-diff py   # or js | ts | rust | go | erl
```

### 4. Pure by Default & Static Capability Checking

Functions with no capability annotation are pure. Any side effect must be declared and propagates transitively, so you can lock down a module with `--caps`:

```lisp
;; Zero capability tags -> guaranteed pure
(def- double-all ((xs list)) -> list
  (if (null xs) nil (cons (* 2 (car xs)) (double-all (cdr xs)))))

;; Side effects require an explicit capability tag
(def main () !io
  (progn
    (print (double-all '(1 2 3 4)))
    'ok))
```

```bash
build/alien --file effects.aln --run main
# (2 4 6 8)
# ok

build/alien --file effects.aln --caps none --out-elf /tmp/effects
# => LispError: Capability error in main: declared !io not allowed by module --caps
```

### 5. Pure Parallelism & Erlang-Style Actors

Because values are strictly immutable, fork-join parallelism (`par-let`, `pmap-vec`, deterministic `pfold`) needs zero locks and even passes `--caps none`:

```lisp
(def- fib ((n i64) (a i64) (b i64)) -> i64
  (if (<= n 0) a (fib (- n 1) b (+ a b))))

(def main ()
  (par-let ((x (fib 35 0 1))
            (y (fib 36 0 1)))
    (let ((squares (pfold (lambda (n) (* n n)) + 0 '(1 2 3 4 5))))
      (list x y squares))))
```

```bash
build/alien --file parallel.aln --caps none --run main
# => (9227465 14930352 55)
```

For message-passing concurrency, spawn lean OS-thread actors with private heaps and selective `recv-match`. Like Erlang, strict immutability lets Alien unify local multicore concurrency and distributed multi-node messaging (`node-listen`, `node-connect`, `make-pid`) under the exact same `send` / `recv-match` paradigm — a location-transparent model that languages like Go and Rust cannot provide natively because of mutable shared memory and ownership constraints:

```lisp
(data Msg
  (Result (id i64) (val i64)))

(def- worker ((parent pid) (id i64) (n i64)) !actors
  (send parent (Result id (* n n))))

(def main () !actors
  (let* ((me (self))
         (_w1 (spawn worker (list me 1 12)))
         (_w2 (spawn worker (list me 2 15))))
    (let ((a (recv-match ((Result _ v) v) ((:after 2000) 0)))
          (b (recv-match ((Result _ v) v) ((:after 2000) 0))))
      (+ a b))))
```

```bash
build/alien --file actors.aln --run main
# => 369
```

See [`examples/`](examples/) for full runnable demos covering modules/arenas/SIMD ([`hello_pure.aln`](examples/hello_pure.aln)), hygienic macros ([`macros_demo.aln`](examples/macros_demo.aln)), zero-copy multicore actors ([`multicore_actors.aln`](examples/multicore_actors.aln)), authenticated TCP actors ([`tcp_actors.aln`](examples/tcp_actors.aln)), and sandboxed remote JIT ([`remote_jit_tcp.aln`](examples/remote_jit_tcp.aln)).

### 6. Fast Edit-Eval Loop & Hardened Sandboxes

Run untrusted code under W^X + fuel + memory caps (`--sandbox`) or inside an OS-isolated `seccomp-bpf` subprocess (`--safe-jit`), or keep a warm `AF_UNIX` daemon running for sub-millisecond snippet evaluation:

```bash
# Tier-1 in-process W^X sandbox and Tier-2 fork + seccomp-bpf sandbox
build/alien --jit-aln sum.aln --sandbox --run main
build/alien --jit-aln sum.aln --safe-jit --run main

# Warm AF_UNIX daemon (~29 ms --fast compiles, ~0.7 ms --eval-fast RPC)
build/alien --daemon-start
build/alien --eval-fast '(def sq (x) (* x x))' --run sq --args '(9)' --json
build/alien --daemon-stop
```

---

## Quickstart (Linux x86-64)

### Build & Test

On a machine with a prebuilt `build/alien-compiler` (or `BOOTSTRAP_BIN=/path/to/compiler`):

```bash
make all          # Build self-hosted alien-compiler (Stage-2 == Stage-3) + all 13 native tools
make examples     # Compile & run all runnable examples
make test         # Run all 24 test phases + tool self-tests (zero Python)
make check        # Full gate: test + examples + verify (Lean 4 proofs)
```

On a brand-new host with **no prebuilt compiler binary**, run the one-time cold bootstrap first:

```bash
make bootstrap    # Stage-0 C VM -> Stage-1 -> Stage-2 == Stage-3 fixed point, then builds tools
make test
```

### Everyday Commands

```bash
# Instant JIT dev loop (optional --no-typecheck defers offline static typechecking)
build/alien --jit-aln app.aln --no-typecheck --run main

# Fast -O1 compile & run, or release -O2 binary (static ELF64, 0 libc)
build/alien --file examples/hello_pure.aln --opt --opt-stats --run demo
build/alien --file bench/mini_alien.aln -O2 --out-elf build/mini_alien_o2

# Format, render for code review, or verify
build/alien --file app.aln --fmt-in-place
build/alien --file examples/hello_pure.aln --render py --annotate
build/alien --file app.aln --verify-native --json
build/alien --file app.aln --verify --opt --json

# Multi-file incremental build (.xao2 cache, 4 workers)
build/alien-link --manifest app.manifest --out-elf build/app \
  --compiler build/alien-compiler --cache-dir .xao_cache --workers 4

# Cross-compile to Linux AArch64 via portable AIR
build/alien --target aarch64-linux --file app.aln --out-elf build/app_arm64
```

> **Dependencies**: Compiled binaries and the compiler itself need only the Linux kernel; the day-to-day toolchain also assumes a POSIX shell and standard coreutils/findutils. Exactly two tasks need external tools: the one-time cold `make bootstrap` needs a C11 compiler + `libm`, and `make verify` needs `python3` + `lean` (failing closed without them). Run `./scripts/setup-deps.sh --check` to inspect optional cross-check tools (`as`/`ld`, `objdump`, `node`, `gcc`, `rustc`, `lean`). See [CLI & Tooling — Dependencies](docs/cli-and-tooling.md#2-dependencies--optional-tools) for the full matrix.

---

## Benchmarks at a Glance

Head-to-head across **6 languages** (**Alien `-O1`/`-O2`**, **C11 `gcc -O0`/`-O2`**, **Rust `rustc -O0`/`-O`**, **Go**, **Erlang/OTP**, and **Python**) on the 4-workload **Mini-Alien** core + **Workload 5: Lean 4 Formal Verifiability** (100% bit-for-bit identical stdout across all 9 execution arms and `0 sorry` Lean `4.36.0` proofs; raw data in [`bench/results.json`](bench/results.json) and [`bench/verify/verif_results.json`](bench/verify/verif_results.json); reproduce with `make bench` and `make verify`). Below we separate **pure compile time**, **pure steady-state runtime** (compile time excluded), and **combined end-to-end latency on small programs** (where compile time is a large share of total time):

![Pure Compile Time — Cold Build Only](docs/assets/bench-compile-time.svg)

![Pure Runtime — Steady-State Execution Only (Compile Time Excluded)](docs/assets/bench-steady-state.svg)

![End-to-End Agent Loop: Cold Compile + Single Run (Small Programs)](docs/assets/bench-edit-compile-run.svg)

<!-- BENCH:HEADLINE_TABLE:START -->
| Metric (`Edit -> Compile -> Run`) | **Alien `-O1` / `-O2`** | C `-O0` / `-O2` | Rust `-O0` / `-O` | Go (`go1.27.3`) | Erlang (BEAM OTP 26) | Python (CPython 3.12) |
|---|---:|---:|---:|---:|---:|---:|
| Cold Compile | **148.8 / 239.8 ms** | 430.3 / 1,882.0 ms | 1,357.5 / 3,845.9 ms | 178.3 ms | 3,186.3 ms | n/a |
| `parse-audit` (`1.05M` nodes) | **542.6 / 536.0 ms** | 815.0 / 2,072.5 ms | 2,764.6 / 4,286.6 ms | 398.3 ms | 4,493.0 ms | 3,160.3 ms |
| `eval-symbolic` (`50k` TCO + HAMT) | **203.2 / 278.4 ms** | 482.6 / 1,920.7 ms | 1,484.5 / 3,882.5 ms | 253.3 ms | 3,616.3 ms | 959.4 ms |
| `parallel-batch` (`56` files, `2.89M` nodes) | **302.2 / 350.7 ms** | 673.1 / 1,966.1 ms | 2,062.7 / 4,052.9 ms | 337.3 ms | 4,065.4 ms | 1,765.4 ms |
| `live-codegen` (`20` fns x `50k`)<sup>1</sup> | **108.5 ms** *(61.6 s/s)* | 2,547.7 / 4,022.6 ms | 8,780.3 / 9,159.2 ms | 21,444.9 ms | 3,943.8 ms | 385.3 ms |
| Lean 4 Verify (7 thms / hyps / hazards) | **101 LOC / 1 / 0** | 514 LOC / 53 / 967 | manual / 145 | no verifier / 342 | no verifier / 2 | no verifier / 106 |
| Code Tokens / LOC / Binary | **11.9k tok / 1,172 LOC / 405–462 KB** | 22.5k tok / 2,554 LOC / 66 KB | 22.0k tok / 2,321 LOC / 4.82 MB | 18.2k tok / 2,965 LOC / 5.65 MB | 15.3k tok / 1,484 LOC / 38 KB | 12.3k tok / 1,352 LOC |
<!-- BENCH:HEADLINE_TABLE:END -->

<!-- BENCH:STEADY_SUMMARY:START -->
In pure steady-state runtime (compile time excluded) on the `1.05M`-node corpus, Alien `-O2` beats `rustc -O` by **1.49x** on `parse-audit` (`296.2` vs `440.8 ms`) and **1.87x** on `parallel-batch` (`110.9` vs `207.1 ms`, zero-copy `pmap` + `with-arena`), beats Go by **1.94x** on `eval-symbolic` (`38.6` vs `75.0 ms`), beats Erlang/BEAM by **4.4x–11.1x** and Python by **10.7x–24.8x**, and trails `gcc -O2` (`190.6` / `84.2 ms`), while compiling **7.8x–25.8x faster** than C `-O2` / Rust `-O`, **1.2x** faster than Go (`-O1`), and **13.3x–21.4x** faster than Erlang `erlc`.
<!-- BENCH:STEADY_SUMMARY:END -->

<sup>1</sup> *`live-codegen` is not a like-for-like compiler comparison: Alien uses its in-process W^X JIT (compile time of the host binary excluded from steady-state), Erlang compiles forms in-VM (`compile:forms` + `code:load_binary`), Python uses `exec`, and C/Rust/Go fork `cc`/`rustc`/`go build -buildmode=plugin`; it measures dynamic-codegen latency rather than general compiler throughput.*

### Verifiability & Token Efficiency

Pure-by-default semantics, immutability, GC, and 1-token S-expression defaults let Alien mechanically extract unmodified functions to kernel-checked **Lean 4** with zero static safety hazards while using the fewest LLM tokens and lines of code across all 6 languages:

![Formal Verifiability with Lean 4: Why Purity, Immutability & GC Matter](docs/assets/bench-verification.svg)

![Agent Token Efficiency & Code Compactness](docs/assets/bench-tokens.svg)

For full 6-language steady-state, verification-surface, token, and binary-footprint tables plus SIMD/FBIP/daemon microbenchmarks, see **[Full Benchmarks & Charts](docs/benchmarks.md)** (methodology in [`bench/BENCHMARK.md`](bench/BENCHMARK.md) and [Internals — Additional Measured Performance](docs/internals.md#additional-measured-performance)).

---

## Documentation

| Guide | What's Inside |
|---|---|
| **[Documentation Index](docs/README.md)** | Overview and navigation map for all Alien docs |
| **[Language Guide](docs/language-guide.md)** | Syntax, reader rules, parameterized containers & Haskell-style gradual typing (`(vec T)`, `(def (swap a b) ...)`, `(fn ...)`, `type`, `newtype`, `do-with`), ADTs & `match`, 3-layer error handling, `!unique` & arenas, modules, hygienic macros, concurrency/actors, and exact parity semantics |
| **[API & Builtins Reference](docs/api-reference.md)** | Complete reference for all 222 builtins, 12 embedded stdlib functions (6 `pvec-*` + 6 safe lookup/parse helpers), 1-token polymorphic ops, HAMT/`pvec`/SIMD vectors, syscalls, [`lib/macros.aln`](lib/macros.aln) (`16` macros), [`lib/result.aln`](lib/result.aln) / [`lib/result_io.aln`](lib/result_io.aln), and [`lib/exp/`](lib/exp/README.md) |
| **[CLI & Tooling](docs/cli-and-tooling.md)** | Execution & Checking Tradeoff Continuum, `--no-typecheck`, `alien` CLI modes, compiled-binary runtime flags, warm `AF_UNIX` daemon, `alien-link` `.xao` builds, `--render` & Git diffs, `alien-fmt` macro discovery, build targets & dependencies |
| **[Verification & Security](docs/verification-and-security.md)** | Contracts & refinements, Lean 4 extraction & model-fidelity policy, native certifying verifier (`--verify-native`), proof-carrying E-graph optimizer, capabilities, W^X + `seccomp-bpf` sandboxing & authenticated TCP actors |
| **[Compiler Internals & Known Issues](docs/internals.md)** | 22-module compiler layout, typechecker & frontend pipeline, `-O1`/`-O2` pass inventory, adaptive GC & symtab, nestable `xa-try` runtime internals, extended performance table, **Alien-S** unsafe runtime dialect, and current known issues / AIR roadmap |
| **[AIR Design Spec](docs/AIR.md)** | Target-neutral Alien Intermediate Representation (`x86-64` & `aarch64`) design document |
| **[Benchmarks & Charts](docs/benchmarks.md)** | Auto-updated SVG benchmark charts, 6-language & Lean 4 tables, token efficiency, SIMD/FBIP/daemon numbers, and reproduction commands (full methodology in [`bench/BENCHMARK.md`](bench/BENCHMARK.md)) |

---

## Repository Layout

- [`src/`](src/) — 22 modular Alien compiler sources (legacy x86-64 IR/runtime, stdlib, portable AIR IR/runtime/optimizer/regalloc, x86-64 & AArch64 backends, frontend) + assembled `xa_compiler_all.aln`.
- [`tools/`](tools/) — 13 self-hosted native tools (`alien`, `alien-link`, `alien-opt`, `alien-lean`, `alien-verify`, `alien-fmt`, `alien-ir-verify`, `alien-render`, `alien-eval`, `alien-air-eval`, `alien-fuzz`, `alien-test`, `alien-run`) + POSIX-sh runner [`run_tests.sh`](tools/run_tests.sh).
- [`lib/`](lib/) — Standard pure, hygienic libraries: [`macros.aln`](lib/macros.aln) (`16` macros: `when`, `unless`, `if-let`, `when-let`, `->`, `doto`, `let-ok`, `cond-let`, `some->`, `as->`, `cond->`, `and-let*`, `let-result`, `let-some`, `newtype`, `do-with`), pure [`result.aln`](lib/result.aln) (`Option`/`Result` + combinators & safe lookups), effectful [`result_io.aln`](lib/result_io.aln) (`!try`/`!fs`/`!exec` wrappers), and opt-in experimental/scripting packages in [`exp/`](lib/exp/README.md).
- [`examples/`](examples/) — 5 runnable demos (`hello_pure.aln`, `macros_demo.aln`, `multicore_actors.aln`, `tcp_actors.aln`, `remote_jit_tcp.aln`).
- [`src_rendered/`](src_rendered/) — Auto-generated multi-language views (`py/`, `js/`, `ts/`, `rust/`, `go/`, `erlang/`) of all modular Alien sources, incrementally kept up to date by `make all` / `make render-src`.
- [`docs/`](docs/) — User guides, API reference, verification & security specs, compiler internals, AIR design, and brand/benchmark assets ([`docs/assets/`](docs/assets/)).
- [`bench/`](bench/) — 6-language Mini-Alien benchmark suite (`make bench`) and Workload 5 Lean 4 verification suite (`bench/verify/`, `make verify`).
- [`tests/regress/`](tests/regress/README) — Regression test corpus executed by the 24-phase `alien-test` suite.
- [`bootstrap/`](bootstrap/) — Minimal Stage-0 C11 bootstrapper used once on a host with no prebuilt compiler binary.
- [`AGENTS.md`](AGENTS.md) — Compiler invariants, branch/worktree workflow, documentation routing, and adversarial review policy.
