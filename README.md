<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-lockup-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-lockup-light.svg">
    <img alt="Alien (Agent Language: Immutable, Effect-safe, Native)" src="docs/assets/alien-lockup-light.svg" width="520">
  </picture>
</p>

# Alien (**A**gent **L**anguage: **I**mmutable, **E**ffect-safe, **N**ative)

**A minimalist, speed-obsessed, memory-safe, formally verifiable native language designed for AI agents, with zero human syntax overhead.**

Alien compiles pure S-expression ASTs through one portable SSA compiler (**AIR**) to **10 targets** across **x86-64**, **AArch64**, and **WebAssembly (`wasm32`)** with no external assembler: standalone, static, zero-libc Linux ELF64 executables by default, relocatable ELF64 / Apple Silicon Mach-O 64 / Win64 COFF64 objects for Linux, macOS, iOS, Android, and Windows (with C-ABI FFI), final `.wasm` / WASI modules, strict W^X in-process JIT machine code, and kernel-checked **Lean 4** proofs. The day-to-day toolchain (compiler, linker, optimizer, evaluator, renderer, formatter, native verifier, fuzzer, LSP, profiler, property tester, test suite) is self-hosted in Alien and needs **no `gcc`, no `as`/`ld`, no `libc`, and no Python**.

For updates follow [@yarivs](http://x.com/yarivs).

---

## Highlights

<!-- BENCH:HIGHLIGHTS_SPEED:START -->
- **Fast Compilation & Native Speed**: Compiles **19.3x–60.9x faster** than C `-O2` / Rust `-O` (~34 ms cold); in steady-state runtime, `-O2` beats `rustc -O` by up to **5.61x**, Node.js by up to **8.61x**, Go by up to **2.95x**, and `gcc -O2` by up to **2.50x** ([compile & runtime benchmarks](#compile-time--runtime)).
<!-- BENCH:HIGHLIGHTS_SPEED:END -->
<!-- BENCH:HIGHLIGHTS_TOKENS:START -->
- **Zero Syntax Overhead & Lowest Token Cost**: Pure S-expression ASTs eliminate parser ceremony and ownership boilerplate, using **1.5x–1.9x fewer LLM tokens** than Node.js, Go, Rust, and C11 (fewest of all 7 benchmarked languages, including Python) and keeping cold compiles around **~34 ms** ([token charts](#verifiability--token-efficiency), [compile benchmarks](#compile-time--runtime)).
<!-- BENCH:HIGHLIGHTS_TOKENS:END -->
<!-- BENCH:HIGHLIGHTS_CONC:START -->
- **Lock-Free Parallelism & Green Actors (`--acr`)**: Wins **5/5** concurrency benchmarks across 6 languages (**71.0 ns/hop** ping-pong, **633.0k req/s** HTTP/1.1 keep-alive, **50,000** live actors at **1.54 KB/actor**), unifying zero-copy fork-join (`par-let`/`pmap`/`pfold`), distributed actors, and opt-in ACR networking (TLS 1.3, HTTP/1.1/2/3, QUIC, WebSocket, gRPC, Raft, CRDTs; [Concurrency Guide](docs/concurrency-guide.md), [concurrency benchmarks](#concurrency---acr-vs-go-erlang-nodejs-c--rust)).
<!-- BENCH:HIGHLIGHTS_CONC:END -->
- **Built-In Formal Verification (`0` Static Hazards, `0 sorry`)**: Inline refinement contracts and pure-by-default semantics eliminate mutation and aliasing hazards (`0` static verification hazards, 1-to-1 Lean 4 extraction with `0 sorry`, plus zero-dependency `--verify-native` and proof-carrying E-graph `--opt`; see [verifiability benchmarks](#verifiability--token-efficiency) for proof LOC and hazard counts).
- **One Portable Compiler, 10 Targets, Zero External Assembler**: Lowers user code and the runtime through **AIR** to **10 targets** across **x86-64**, **AArch64**, and **WebAssembly (`wasm32`)** (`0 libc` static Linux ELF64 executables, relocatable ELF64 / Apple Silicon Mach-O 64 / Win64 COFF64 objects for Linux, macOS, iOS, Android, and Windows, plus final `.wasm` / WASI modules) with C-ABI FFI (`export-c`/`extern-c`), C99 headers, and mobile XCFramework/AAR builders ([Multi-Target Guide](docs/MULTI-TARGET.md), [AIR spec](docs/AIR.md)).
- **Pure & Immutable by Default (Zero Data Races, Static Containment)**: Strictly immutable values and [transitive capability tags](docs/verification-and-security.md#5-static-effect--capability-system-caps--dyn) (`!io`, `!fs-ro`, `!fs`, `!net`, `!exec`, `!actors`, `!jit`, `!try`, `!ffi`) eliminate hidden-state and data-race bugs, enforce `--caps none` compile-time containment, and unlock GVN/BCE/FBIP optimizations ([why purity matters](#4-pure-by-default--static-capability-checking)).
- **Zero-Allocation Speed via Gradual-to-Strict Types & Affine `!T`**: Dial checking per command from [`--no-typecheck`](docs/cli-and-tooling.md#--no-typecheck-reference--compatibility) through gradual typing (generic ADTs, `(? T)` narrowing, closed `(or ...)`, `(tuple ...)`, `(future T)`, `(pid M)`, [`(vec T N)`](docs/language-guide.md#length-indexed-vectors-vec-t-n), effect-polymorphic [`!e`](docs/language-guide.md#effect-parameterized-struct-data--type-e)) to [`--strict-types`](docs/cli-and-tooling.md#--strict-types-reference--compatibility), catching type bugs statically while unlocking unboxed `f64`, AVX2/NEON SIMD, and zero-allocation FBIP in-place updates via affine [`!T`](docs/language-guide.md#explicit-affine-unique-types-t) ([Language Guide](docs/language-guide.md#data-types-generics-struct-data-and-match)).
- **Zero-Overhead Traits & Exact Numeric Types**: Monomorphized `trait`/`impl` interfaces (`:super` supertraits, default methods, parameterized constructor impls) add zero vtables or runtime dispatch overhead, while `i64` (61-bit fixnum), `int` (arbitrary-precision exact integer), and `num` (exact + `f64`) eliminate silent integer overflow bugs ([Traits](docs/language-guide.md#lightweight-traits--constrained-generics-trait-impl), [Exact Numbers](docs/language-guide.md#exact-numeric-types-int-num)).
- **Explicit 3-Layer Error Handling (Zero Unchecked Exceptions)**: Replaces hidden exception paths with pure default lookups, typed [`Option`](lib/result.aln#L19)/[`Result`](lib/result.aln#L22) propagation, and isolated [`!try`](docs/language-guide.md#layer-3-nestable-try-fault-boundaries-xa-try--actor-supervision) / actor supervision so expected errors stay statically checked and unexpected faults stay contained ([Error Handling Model](docs/language-guide.md#error-handling-model-rusterlang-3-layer-split)).
- **Human Code Review Views (7 Languages, Zero Dual-Source Drift)**: Keep the repo 100% pure S-expressions for agents while rendering readable **Python**, **TypeScript**, **JavaScript**, **Rust**, **Go**, **Erlang**, or **C++20** (plus `compact` Alien) on demand, in `git diff`, or under [`docs/rendered/`](docs/rendered/), with zero duplicate source files to maintain.
- **Hardened Sandboxing (2 Isolation Tiers, Bounded Fuel & Memory)**: Run untrusted or agent-generated code with zero ambient authority via [Tier-1 in-process W^X, fuel, and memory limits](docs/verification-and-security.md#tier-1-hardened-in-process-sandbox-xa-jit-sandbox--xa-jit-sandbox-stats----sandbox) (`--sandbox`) or [Tier-2 OS-isolated `seccomp-bpf` subprocesses](docs/verification-and-security.md#tier-2-os-isolated-subprocess-sandbox-xa-jit-sandbox-isolated----safe-jit) (`--safe-jit`).
- **Self-Hosted, Zero-Dependency & Deterministic (`0 libc`, 14 Native Tools)**: The entire 136-module compiler (`122` core + `14` opt-in ACR), all 14 native tools, and Alien-native dev tooling (LSP, flamegraph profiler, shrinking property tester, fuzzer, formatter, warm daemon) run with zero external runtime dependencies, and every build certifies a **Stage-2 == Stage-3 fixed point**: the compiler compiles itself twice and both outputs are byte-identical ([what this means](#quickstart)).
- **Opt-In Full-Stack ML (`exp.ml`, `0` Core Bytes Added)**: Unifies pure model authoring, higher-order autodiff, certifying Triton-like `deftile` PTX 7.x GPU kernels, distributed training, and quantized LLM inference while adding zero bytes to core Alien ([Alien-ML Guide](docs/ML-GUIDE.md), [ML benchmarks](#alien-ml-vs-pytorch)).

---

## Execution & Checking Tradeoff Continuum

Alien spans the full latency-vs-assurance spectrum in one language and runtime, from fast scripting ([`alien-run`](tools/xa_run.aln), [`--eval-fast`](docs/cli-and-tooling.md#5-warm-af_unix-compile-daemon---daemon----fast---eval-fast), [`--jit-aln`](docs/cli-and-tooling.md#execution-flags---run----call----jit-aln), optional [`--no-typecheck`](docs/cli-and-tooling.md#--no-typecheck-reference--compatibility)) and warm daemon builds ([`--fast`](docs/cli-and-tooling.md#5-warm-af_unix-compile-daemon---daemon----fast---eval-fast)) through `-O1`/`-O2` and [`--strict-types`](docs/cli-and-tooling.md#--strict-types-reference--compatibility) AOT binaries up to [`--opt`](docs/verification-and-security.md#4-proof-carrying-parallel-e-graph-optimizer---opt--alien-opt), `--check-contracts`, [`--verify-native`](docs/verification-and-security.md#3-zero-dependency-native-certifying-verifier---verify-native--alien-verify), and `0 sorry` [Lean 4 proofs](docs/verification-and-security.md#2-mechanized-lean-4-extraction--alien---verify). See the **[Language Guide](docs/language-guide.md#execution--checking-tradeoff-continuum)** (and [CLI & Tooling](docs/cli-and-tooling.md#execution--checking-tradeoff-continuum)) for the full tier breakdown, and [Benchmarks at a Glance](#benchmarks-at-a-glance) for measured compile and run times.

---

## How Alien Compiles

```text
.aln source ─► reader + hygienic macros ─► typechecker, !T uniqueness, static caps
            ─► AIR-H (typed SSA, facts, FBIP reuse, unboxed f64)
            ─► AIR-L (GC/layout SSA, GVN, DCE) ─► hole-aware linear-scan RA
            ─► x86-64 (AVX2/SSE2/FMA), AArch64 (128-bit NEON), or WebAssembly (wasm32)
            ─► static ELF64 · ELF64/Mach-O/COFF .o · .wasm/WASI · XAO7 · W^X JIT
```

One compiler (136 Stage-0 Alien modules under [`src/`](src/): 122 core + 14 opt-in ACR), 10 targets across 3 architectures, and no external assembler, linker, or libc for default Linux ELF64 executables or `.o`/`.obj`/`.wasm` emission. The runtime is written in Alien-S and lowers through the same pipeline, and `--acr` swaps in the opt-in [ACR](docs/ACR.md) green-actor runtime (epoll on Linux/Android, kqueue on Apple Silicon). See the [Multi-Target Guide](docs/MULTI-TARGET.md), [AIR spec](docs/AIR.md), [Compiler Internals](docs/internals.md), and [compile & runtime benchmarks](#compile-time--runtime).

---

## Alien by Example

### 1. Generic ADTs, Exhaustive `match` & Verified Refinements

Define generic algebraic data types, guard patterns with `:when`, and attach inline refinement contracts that are checked statically by the [native verifier](docs/verification-and-security.md#3-zero-dependency-native-certifying-verifier---verify-native--alien-verify) or discharged automatically in [Lean 4](docs/verification-and-security.md#2-mechanized-lean-4-extraction--alien---verify):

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
# => {"ok":true,"stage":"verify-native",...,"contracts":2,"specs":2,"vcs":18,"kernel_certs":12,...}

# Auto-extract to Lean 4 and prove every contract (0 sorry; requires lean4)
build/alien --file unwrap.aln --lean --out unwrap.lean
build/alien --file unwrap.aln --verify --json
```

[`--lean`](docs/verification-and-security.md#2-mechanized-lean-4-extraction--alien---verify) automatically generates self-contained, zero-`partial`, zero-Mathlib Lean 4 definitions and auto-discharged contract theorems directly from unmodified pure Alien functions:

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

**Why this beats unit tests alone (and goes beyond Rust):** Once you write a function with a contract, you get free mathematical guarantees against regressions across **every possible input**, catching bad refactors that unit tests and borrow checkers miss. No mainstream language provides this out of the box. For example, if a refactor drops the overdraft guard below:

```lisp
(def debit-safe ((balance i64 (>= balance 0)) (spend i64 (>= spend 0)))
    -> (i64 (and (>= result 0) (<= result balance)))
  (if (> spend balance) 0 (- balance spend)))  ; dropping the `if` fails --verify / --verify-native
```

If a refactor drops the guard, unit tests with `spend <= balance` still pass, but both `alien --verify-native` and `alien --verify` reject the changed implementation. See the 13 auto-extracted freebie theorems in [`bench/verify/contracts_demo.lean`](bench/verify/contracts_demo.lean), 8 compiler/evaluator theorems in [`bench/verify/alien_proofs.lean`](bench/verify/alien_proofs.lean), [Empirical Proof: Real Bugs Caught by Verification](docs/verification-and-security.md#empirical-proof-real-bugs-caught-by-verification), [Why Formal Verification & Workflows](docs/verification-and-security.md#why-formal-verification-and-why-lean-4), and [verifiability benchmarks](#verifiability--token-efficiency).

### 2. Parameterized Containers, Polymorphic Functions & Typed `Result`

Combine zero-cost [`(type ...)`](docs/language-guide.md#type-aliases-type) aliases, statically unified containers like `(map str i64)` and `(pair a b)`, explicit function-level type parameters `(def (swap a b) ...)`, and pure [`Option`](lib/result.aln#L19)/[`Result`](lib/result.aln#L22) propagation with [`let-result`](lib/macros.aln#L421):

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

If you are coming from TypeScript, the declarations above look like this with simplified names. Run `build/alien --lib-dir lib --file scores.aln --render ts` to see the full module and its generated names.

```ts
export type Scores = ReadonlyMap<string, bigint>;
export function swap<A, B>(p: [A, B]): [B, A] { ... }
export function totalPair(scores: Scores, k1: string, k2: string): Result<bigint, string> { ... }
```

Notice that `(def (swap a b) ((p (pair a b))) ...)` attaches the **type parameters** `<A, B>` to the function name and places the value parameters in the next list. See [Reading Alien Types: TypeScript, Rust & Lean 4 Mental Translation](docs/language-guide.md#reading-alien-types-typescript-rust--lean-4-mental-translation) for the full mapping (including Rust ownership for `!T` unique handles and Lean 4 for verified refinements).

Generic type parameters can also carry lightweight trait bounds (`trait` / `impl`), resolved statically by monomorphization with zero runtime overhead. A trait may require supertraits with `:super`, ship default methods its impls inherit, and be implemented for a whole type constructor at once ([Language Guide](docs/language-guide.md#lightweight-traits--constrained-generics-trait-impl)):

```lisp
(trait (Ord a)
  (cmp ((x a) (y a)) -> i64)
  (eqv ((x a) (y a)) -> bool))
(impl (Ord i64)
  (def cmp ((x i64) (y i64)) -> i64 (if (fx< x y) -1 (if (fx> x y) 1 0)))
  (def eqv ((x i64) (y i64)) -> bool (fx= x y)))
(def (max-of (a Ord)) ((x a) (y a)) -> a
  (if (fx> (cmp x y) 0) x y))
```

### 3. Human-Readable Code Review (`--render`)

Agents write pure S-expressions; humans review familiar typed **Python**, **TypeScript**, **JavaScript**, **Rust**, **Go**, **Erlang**, or **C++20** (plus `compact` Alien, with `;;` docblocks preserved automatically) without maintaining a second source of truth. The same `unwrap.aln` above renders cleanly across paradigms:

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
            Option::None => {
                fallback
            }
            Option::Some(v) if (v > 0) => {
                v
            }
            Option::Some(_) => {
                fallback
            }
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

type Option[A any] interface {
	isOption()
}

type None[A any] struct{}
type Some[A any] struct {
	Val A
}

// Extracts a positive payload, falling back to a non-negative default.
func unwrapPositive(opt Option[int64], fallback int64) int64 {
	alAssert((fallback >= 0), "requires")
	result := func() int64 {
		__xar_m := opt
		if _, ok := __xar_m.(None); ok {
			return fallback
		}
		if __xar_v, ok := __xar_m.(Some); ok {
			v := __xar_v.Val
			if (v > 0) {
				return v
			}
		}
		if _, ok := __xar_m.(Some); ok {
			return fallback
		}
		return nil
	}()
	alAssert((result >= 0), "ensures")
	return result
}
// ... (semantics helpers & demo() omitted for brevity)
```

**Python (`build/alien --file unwrap.aln --render py`):**

```python
# [Alien pure view (python) | 2 fns, 1 structs | 0 effectful]
from __future__ import annotations
from dataclasses import dataclass
from typing import Generic, TypeVar
A = TypeVar("A")

@dataclass(frozen=True)
class None_(Generic[A]):
    pass

@dataclass(frozen=True)
class Some(Generic[A]):
    val: A

Option = None_[A] | Some[A]

# Extracts a positive payload, falling back to a non-negative default.
def unwrap_positive(opt: Option[int], fallback: int) -> int:
    assert (fallback >= 0), "requires"
    match opt:
        case None_():
            result = fallback
        case Some(v) if (v > 0):
            result = v
        case Some(_):
            result = fallback
    assert (result >= 0), "ensures"
    return result
# ... (demo() omitted for brevity)
```

Configure Git ([`--setup-git-diff`](docs/cli-and-tooling.md#git-human-readable-diffs---setup-git-diff)) so `git diff` automatically renders `.aln` files in your preferred language:

```bash
build/alien --setup-git-diff py   # or js | ts | rust | go | erl
```

### 4. Pure by Default & Static Capability Checking

Functions with no capability annotation are pure. Any side effect must be declared and propagates transitively, so you can lock down a module with [`--caps`](docs/verification-and-security.md#5-static-effect--capability-system-caps--dyn):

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

**Why pure by default matters:**

1. **Deterministic testing & zero hidden-state bugs**: pure functions depend only on their arguments (and immutable constants), eliminating mutable global state, hidden mutation, and order-dependent state bugs.
2. **Fearless pure parallelism**: immutable values and statically checked pure workers (`par-let`, `pmap-vec`, `pfold`, all valid under `--caps none`) borrow read-only inputs across cores with no user-level locks, no defensive input copies, and no data races.
3. **Stronger compiler optimization**: purity lets the compiler safely apply GVN/CSE, DCE, bounds-check elimination (BCE), read-only PRE on non-loop joins, and in-place FBIP reuse ([compile & runtime benchmarks](#compile-time--runtime)).
4. **Static capability containment**: side effects (`!io`, `!fs-ro`, `!fs`, `!net`, `!exec`, `!actors`, `!jit`, `!try`, `!ffi`) are explicit and transitive, so AI-generated code or third-party modules can be locked down to `--caps none` at compile time.
5. **Direct formal verification**: pure functions in the modeled verification subset have no aliasing or mutation hazards, letting `alien --lean` / `--verify` extract them 1-to-1 into `0 sorry` Lean 4 proofs ([verifiability benchmarks](#verifiability--token-efficiency)).

### 5. Pure Parallelism & Erlang-Style Actors

Because values are strictly immutable, fork-join parallelism ([`par-let`](docs/api-reference.md#zero-capability-pure-concurrency), [`pmap-vec`](docs/api-reference.md#zero-capability-pure-concurrency), deterministic [`pfold`](docs/api-reference.md#zero-capability-pure-concurrency)) needs zero locks and even passes `--caps none`:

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

For message-passing concurrency, spawn lean OS-thread actors with private heaps and selective [`recv-match`](docs/api-reference.md#os-thread-actors--distributed-tcp-nodes). Like Erlang, strict immutability lets Alien unify local multicore concurrency and distributed multi-node messaging ([`node-listen`](docs/api-reference.md#os-thread-actors--distributed-tcp-nodes), [`node-connect`](docs/api-reference.md#os-thread-actors--distributed-tcp-nodes), [`make-pid`](docs/api-reference.md#os-thread-actors--distributed-tcp-nodes)) under the exact same `send` / `recv-match` paradigm. Languages like Go and Rust cannot provide this location-transparent model natively because of mutable shared memory and ownership constraints:

**Alien (`actors.aln`):**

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

**Rendered Erlang (`build/alien --file actors.aln --render erl`):**

```erlang
% [Alien pure view (erlang) | 2 fns, 1 structs | 2 effectful]
% effects: spawn=2
-module(alien_mod).
-export([main/0]).

%% -type msg() :: {result, integer(), integer()}.

% local
% !caps: !actors
% -spec worker(pid(), integer(), integer()) -> any().
worker(Parent, Id, N) ->
    (Parent ! {result, Id, (N * N)}).

% !caps: !actors
main() ->
    Me = self(),
    _W1 = spawn(fun() -> worker(Me, 1, 12) end),
    _W2 = spawn(fun() -> worker(Me, 2, 15) end),
    A = receive
        {result, _, V} -> V
    after 2000 ->
        0
    end,
    B = receive
        {result, _, V_1} -> V_1
    after 2000 ->
        0
    end,
    (A + B).
```

```bash
build/alien --file actors.aln --run main
# => 369

# Or run the same actors on the opt-in ACR M:N preemptive green-actor runtime
build/alien --acr --file actors.aln --run main
# => 369
```

For massive concurrency (hundreds to 100k+ live actors), supervision trees ([`lib/acr_supervisor.aln`](lib/acr_supervisor.aln)), non-blocking TCP/UDP/Unix/DNS networking ([`lib/acr_net.aln`](lib/acr_net.aln)), and pure-Alien protocol/distributed libraries (HTTP/1.1/2/3, TLS 1.3, QUIC, WebSocket, gRPC, Raft, CRDTs, SWIM, OTP/ETS; see [ACR Reference](docs/ACR.md)), pass `--acr` (zero overhead on default stock builds). See the **[Concurrency Guide](docs/concurrency-guide.md)** for full examples and guidance on when to pick pure fork-join, stock OS threads, or ACR, and compare head-to-head results in the [6-language concurrency benchmarks](#concurrency---acr-vs-go-erlang-nodejs-c--rust).

> **Shorter with hygienic macros (token efficiency):** Because Alien compiles pure S-expressions with staged hygienic [`defmacro`](docs/language-guide.md#staged-hygienic-macros-defmacro) (`var#` auto-gensyms prevent variable capture), recurring concurrency patterns collapse into reusable one-liners with zero runtime overhead. A single 2-worker example does not save many tokens on its own, but `await-sum` is a generic macro that scales to arbitrarily many workers or repetitive spawn/receive patterns across a codebase without repeating `spawn` or `recv-match`:
>
> ```lisp
> (defmacro await-sum (fn ms &rest jobs)
>   (if (null jobs)
>     0
>     `(progn
>        (spawn ,fn (list (self) ,@(car jobs)))
>        (+ (await-sum ,fn ,ms ,@(cdr jobs))
>           (recv-match ((Result _ v#) v#) ((:after ,ms) 0))))))
>
> (def main () !actors
>   (await-sum worker 2000 (1 12) (2 15)))  ; => 369 (scales to N workers)
> ```

See [`examples/`](examples/) for full runnable demos covering modules/[arenas](docs/language-guide.md#scoped-pure-bump-arenas-with-arena)/SIMD ([`hello_pure.aln`](examples/hello_pure.aln)), hygienic macros ([`macros_demo.aln`](examples/macros_demo.aln)), zero-copy multicore actors ([`multicore_actors.aln`](examples/multicore_actors.aln) / [rendered Erlang](docs/rendered/erlang/examples/multicore_actors.erl)), authenticated TCP actors ([`tcp_actors.aln`](examples/tcp_actors.aln) / [rendered Erlang](docs/rendered/erlang/examples/tcp_actors.erl)), and sandboxed remote JIT ([`remote_jit_tcp.aln`](examples/remote_jit_tcp.aln)).

### 6. Fast Edit-Eval Loop & Hardened Sandboxes

Run untrusted code under W^X + fuel + memory caps ([`--sandbox`](docs/verification-and-security.md#tier-1-hardened-in-process-sandbox-xa-jit-sandbox--xa-jit-sandbox-stats----sandbox)) or inside an OS-isolated `seccomp-bpf` subprocess ([`--safe-jit`](docs/verification-and-security.md#tier-2-os-isolated-subprocess-sandbox-xa-jit-sandbox-isolated----safe-jit)), or keep a [warm `AF_UNIX` daemon](docs/cli-and-tooling.md#5-warm-af_unix-compile-daemon---daemon----fast---eval-fast) running ([`--daemon-start`](docs/cli-and-tooling.md#5-warm-af_unix-compile-daemon---daemon----fast---eval-fast) / [`--eval-fast`](docs/cli-and-tooling.md#5-warm-af_unix-compile-daemon---daemon----fast---eval-fast)) for sub-millisecond snippet evaluation:

```bash
# Tier-1 in-process W^X sandbox and Tier-2 fork + seccomp-bpf sandbox
build/alien --jit-aln sum.aln --sandbox --run main
build/alien --jit-aln sum.aln --safe-jit --run main

# Warm AF_UNIX daemon (--fast compiles and --eval-fast snippet RPC)
build/alien --daemon-start
build/alien --eval-fast '(def sq (x) (* x x))' --run sq --args '(9)' --json
build/alien --daemon-stop
```

---

## Quickstart

### Build & Test

On a machine with a prebuilt `build/alien-compiler` (or `BOOTSTRAP_BIN=/path/to/compiler`):

```bash
make all          # Build self-hosted alien-compiler (Stage-2 == Stage-3 fixed point) + all 14 native tools
make examples     # Compile & run the 6 core examples (Alien-ML and Alien-Mobile run separately)
make test         # Run all 24 test phases + tool self-tests (zero Python)
make test-acr     # Run the strict x86-64 ACR suite, including WebSockets and distributed actors
make test-acr-a64 # Run the AArch64 ACR suite under QEMU
make check        # Full gate: test + examples + verify (Lean 4 proofs)
```

On a brand-new host with **no prebuilt compiler binary** (Linux x86-64 or macOS Apple Silicon), run the one-time cold bootstrap first:

```bash
make bootstrap    # Stage-0 C VM -> Stage-1 -> Stage-2 == Stage-3 fixed point, then builds tools
make test
```

*What "Stage-2 == Stage-3 fixed point" means: Stage 1 is compiled from Alien source by the one-time C Stage-0 VM, Stage 2 is compiled by Stage 1, and Stage 3 is compiled by Stage 2. Stage 2 and Stage 3 are byte-identical, proving deterministic, self-consistent self-hosting.*

### Everyday Commands

```bash
# Instant JIT dev loop (optional --no-typecheck defers offline static typechecking)
build/alien --jit-aln app.aln --no-typecheck --run main

# Strict static typing (rejects unannotated user defs, explicit any, and bare containers)
build/alien --file app.aln --strict-types --run main

# Fast -O1 compile & run, or release -O2 binary (static ELF64, 0 libc)
build/alien --file examples/hello_pure.aln --opt --opt-stats --run demo
build/alien --file bench/mini_alien.aln -O2 --out-elf build/mini_alien_o2

# Format, render for code review, verify, or run Alien-native dev tools
build/alien --file app.aln --fmt-in-place
build/alien --file examples/hello_pure.aln --render py --annotate   # py|js|ts|rust|go|erl|cpp|compact
build/alien --file app.aln --verify-native --json
build/alien --file app.aln --verify --opt --json
build/alien-run --lib-dir lib tools/scripts/alien-lsp.aln --help
build/alien-run --lib-dir lib tools/scripts/alien-flamegraph.aln --help
build/alien-run --lib-dir lib tools/scripts/alien-prop.aln --help

# Multi-file incremental build (.xao2 cache, 4 workers)
build/alien-link --manifest app.manifest --out-elf build/app \
  --compiler build/alien-compiler --cache-dir .xao_cache --workers 4

# Cross-compile with zero external assembler (10 targets across ELF64, Mach-O, COFF, WebAssembly)
build/alien --target aarch64-linux --file app.aln --out-elf build/app_arm64
build/alien --target aarch64-apple-darwin --lib --file lib_app.aln --out-obj build/app_macos.o --emit-header build/app.h
build/alien --target aarch64-linux-android --lib --file lib_app.aln --out-obj build/app_android.o
build/alien --target x86-64-pc-windows-msvc --lib --file lib_app.aln --out-obj build/app_win64.obj
build/alien --target wasm32-wasi --file app.aln --out-obj build/app.wasm

# Run the loopback TCP echo example from docs/concurrency-guide.md (save as tcp_echo.aln)
build/alien --acr -O2 --lib-dir lib --acr-workers 4 --file tcp_echo.aln --run main
# => "hello-acr"
```

> **Dependencies**: Default static Linux ELF64 binaries, relocatable `.o`/`.obj`/`.wasm` emission, and the compiler itself need only the OS kernel (zero `gcc`/`as`/`ld`/`libc`/Python); the day-to-day toolchain also assumes a POSIX shell and standard coreutils/findutils. External tools are only needed for: the one-time cold `make bootstrap` (C11 compiler + `libm`), `make verify` (`lean` only, zero `python3`), and optional host linking (`--link-*`, macOS `clang`, Android NDK, or Win64 `lld-link`/`link.exe`). Run [`./tools/scripts/setup-deps.sh`](tools/scripts/setup-deps.sh) `--check` to inspect optional cross-check tools (`as`/`ld`, `objdump`, `node`, `gcc`, `rustc`, `lean`, `qemu-aarch64`). See [CLI & Tooling: Dependencies](docs/cli-and-tooling.md#2-dependencies--optional-tools) and [Multi-Target Guide](docs/MULTI-TARGET.md) for the full matrix.

---

## Ecosystem Pillars

<table align="center">
  <tr>
    <td align="center" width="170">
      <a href="#alienweb-native-web-safe-html--typed-rpc-expweb">
        <picture>
          <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-web-icon-dark.svg">
          <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-web-icon.svg">
          <img src="docs/assets/alien-web-icon.svg" alt="AlienWeb icon" width="48">
        </picture><br>
        <strong>AlienWeb</strong>
      </a><br>
      <sub><code>exp.web</code> · Native Web &amp; RPC</sub>
    </td>
    <td align="center" width="170">
      <a href="#aliendb-embedded-distributed-acr--unified-entity-link-graph-database-expdb">
        <picture>
          <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-db-icon-dark.svg">
          <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-db-icon.svg">
          <img src="docs/assets/alien-db-icon.svg" alt="AlienDB icon" width="48">
        </picture><br>
        <strong>AlienDB</strong>
      </a><br>
      <sub><code>exp.db</code> · Database &amp; Graph</sub>
    </td>
    <td align="center" width="170">
      <a href="docs/ALIEN-DW-DESIGN.md">
        <picture>
          <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-warehouse-icon-dark.svg">
          <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-warehouse-icon.svg">
          <img src="docs/assets/alien-warehouse-icon.svg" alt="AlienDW warehouse icon" width="48">
        </picture><br>
        <strong>AlienDW</strong>
      </a><br>
      <sub><code>exp.dw</code> · Columnar Warehouse</sub>
    </td>
    <td align="center" width="170">
      <a href="#alien-mobile-cross-platform-native-ios--android-ui-expmobile">
        <picture>
          <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-mobile-icon-dark.svg">
          <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-mobile-icon.svg">
          <img src="docs/assets/alien-mobile-icon.svg" alt="Alien-Mobile icon" width="48">
        </picture><br>
        <strong>Alien-Mobile</strong>
      </a><br>
      <sub><code>exp.mobile</code> · iOS &amp; Android UI</sub>
    </td>
  </tr>
</table>

---

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-db-icon-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-db-icon.svg">
    <img src="docs/assets/alien-db-icon.svg" alt="AlienDB icon" width="40">
  </picture>
</p>

## AlienDB: Embedded, Distributed ACR & Unified Entity-Link Graph Database (`exp.db`)

**AlienDB (`exp.db`)** is an opt-in, pure-by-default, formally verified database ([`lib/exp/db/`](lib/exp/db/), 19 modules) built directly on Alien's type system, hygienic macros, Lean 4 verifier, and ACR green-actor runtime. One immutable core (`DbSnap`) serves embedded mobile/desktop `--lib` workloads, multi-shard distributed ACR clusters, 3-process TCP Raft & cross-shard 2PC with Tier 2 `fdatasync` WAL, Tier 2.5 mmap cold segments & LZ4/delta checkpoints, PostgreSQL v3.0 Extended Query + relational SQL wire clients, Zero-ETL AlienDW HTAP analytics, and a unified **AlienGraph typed entity-link graph + 2-tier Leader/Follower cache** ([AlienDB User Guide](docs/ALIEN-DB-GUIDE.md) · [Design Spec](docs/ALIEN-DB-DESIGN.md)).

- **Native performance across 7 databases + HTAP & multi-shard ACR:** Beats SQLite3, LMDB, DuckDB, RocksDB, LevelDB, and Valkey/Redis across PK lookups (**8.3x vs LMDB, 12.9x vs SQLite3**), secondary indexes (**5.7x–12.8x**), 1M-row SIMD columnar scans (**7.7x vs DuckDB, 31.1x vs SQLite3**), 50k bulk ingest (**2.4x–4.7x**), buffered group-commit WAL (**2.30–2.34 ms** vs LevelDB 3.47 ms & RocksDB 4.37 ms), and all 5 AlienGraph entity-link workloads (**4.7x–13.6x vs LMDB, 9.2x–48.4x vs SQLite3**). Zero-copy `ColSegment` → AlienDW HTAP handoff runs **71.8x–82.7x faster** than row ingest (`1.48–1.63 ms` for 50k rows), sustaining **178,312 tx/s** OLTP writes + **1,099 rollups/s** OLAP reads concurrently on the same snapshot; multi-shard ACR reaches **214M reads/s** and **11.4M writes/s** across 4 shards.
- **Verified & crash-hardened:** **78 formally proved Lean 4 theorems** (**10** mechanically extracted `--verify` contracts, 215 VCs + **68** Wave-56 sealed theorems in `bench/verify/db/AlienDbSafety.lean`, `0 sorry`), **100** deterministic `ChaosDisk` crash seeds, **2,000+** differential/wire/mmap/uring fuzz seeds (`tests/db/fuzz_db_test.aln`, `tests/db/fuzz_storage_wire_test.aln`), live **3-process `SIGKILL` TCP Raft failover** (~327 ms election, ~78 ms catch-up), and a **7-scenario Jepsen 2PC chaos suite** (`tests/db/jepsen_2pc_test.aln`: `SIGKILL` coordinator crashes, asymmetric partition + heal, delayed/dropping relay, linearizability verification, and participant log replay).
- **Zero-ETL, Tier 2.5 & PostgreSQL v3.0 interop:** Compiles schemas and queries to native HAMT/B+Tree/SIMD loops *and* renders parameterized PostgreSQL/SQLite SQL (`sql_render.aln`); executes `INNER`/`LEFT` hash `JOIN`, `GROUP BY`/`HAVING`/aggregates, `ORDER BY`/`LIMIT`/`OFFSET`/`DISTINCT`, `INSERT ... RETURNING`, and `CREATE [UNIQUE] INDEX` (`sql_exec.aln`, `sql_compat.aln`) over PostgreSQL v3.0 wire (`SSLRequest`, `ParameterStatus`, `pg_catalog`, Extended Query `$1..$N`, SI `40001` conflict detection); adds Tier 2.5 `ACOL` mmap cold segments, >5x `ACZ4` LZ4 checkpoints, `ADLT` delta checkpoints, and an async ACR compactor (`tier25.aln`); and cross-compiles to Linux, macOS, iOS, and Android via `--lib`.

**Typed Schema, Verified Transaction, SIMD Query, AlienGraph & SQL Rendering** (one pure `--caps none` source):

```lisp
(import exp.db.dsl :as dsl)
(import exp.db.sql_render :as sr)
(import exp.db.graph :as gr)

;; Compile-time typed table + PK lookup + 4x-unrolled SIMD filtered-SUM scan + SQL ASTs
(dsl/deftable Account 1 "account"
  (:pk id i64) (:col name str)
  (:col balance i64 (:check (>= balance 0)))
  (:col tier i64) (:index idx_tier tier) (:sync raft))

(dsl/defquery-pk q-get-account Account "id")
(dsl/defquery-sum-ge q-sum-rich Account "balance")

;; Pure transaction verified mechanically by --verify-native and Lean 4 --verify (0 sorry)
(dsl/deftxn transfer-balance ((src i64) (dst i64) (amt i64)) -> (tuple i64 i64)
  :requires (and (>= src 0) (>= dst 0) (>= amt 0) (<= amt src))
  :ensures (and (>= (tuple-get result 0) 0)
                (= (+ (tuple-get result 0) (tuple-get result 1)) (+ src dst)))
  (tuple (- src amt) (+ dst amt)))

;; Unified AlienGraph (packed cache-line B+Tree: O(1) count, fast time-ordered range, atomic inverses)
(let* ((g0 (gr/graph-register-inverse (gr/graph-empty) 'peer 'peer))
       (g1 (gr/graph-edge-add (gr/graph-obj-add (gr/graph-obj-add g0 1 'service "gateway") 2 'service "router")
                              1 'peer 2 1700000001 "primary"))
       (sql-pg (sr/db-render-query (sr/DialectPostgres) (q-sum-rich-ast 500))))
  (tuple (gr/graph-edge-count g1 1 'peer) (gr/graph-edge-range g1 1 'peer 0 10) sql-pg))
```

**Head-to-Head Benchmarks (3-run median, ms; bit-exact verified checksums across all engines):**

| Engine | W1: 500k PK | W2: 50k Idx | W3: 1M Agg | W4a: 50k Bulk | W4b: 2k Tx (`:mem` / WAL) | Graph Load / `obj` / `rng` / `cnt` / 2-hop |
|---|---:|---:|---:|---:|---:|---:|
| **AlienDB `-O2`** | **17.48** | **5.55** | **1.03** col | **10.98** | **0.55** / **4.16** (**2.30** gc100) | **21.8 / 3.24 / 6.03 / 4.96 / 2.42** |
| **LMDB 0.9.33** | 145.14 | 31.86 | 5.53 | 29.02 | -- / 12.67 (`NOSYNC`) | 56.7 / 44.2 / 28.5 / 42.2 / 13.9 |
| **SQLite3 3.46.1** | 225.45 (`:mem`) | 43.18 | 32.07 | 43.61 | 2.02 / 12.85 (`OFF`) · 32.3 (`NORM`) | 200.8 / 82.9 / 66.7 / 239.9 / 29.4 |
| **LevelDB 1.23** | 258.52 | 55.59 | 28.74 | 37.20 | -- / 3.47 (`off`) · 642 (`on`) | -- |
| **RocksDB 9.7.3** | 300.74 | 70.88 | 54.78 | 51.77 | -- / 4.37 (`off`) · 514 (`on`) | 105.4 / 103.0 / 74.0 / 104.3 / 34.6 |
| **Valkey 8.0.1 (pipe)** | 283.45 | -- | -- | 38.78 | 1.60 / 43.8 (1-RTT) | 145.2 / 109.5 / 67.8 / 87.1 / 30.1 |
| **DuckDB 1.1.3** | 65,937.55 | 6,606.99 | 7.96 | 26.15 | 523.15 | 48.8 / 26,362 / 21,762 / 59,557 / 13,139 |

- **Tier 2 real `fdatasync` group-commit (`W4b`, batch=50):** **30.0 ms** (66,500 power-loss-durable txns/s). **8-shard ACR (`W5`, 160k reads):** **0.36 ms** (~180x vs 8-file SQLite3 pthreads).
- **Real mobile hardware (`--lib` / static AArch64):** On **Apple M4 Pro** (same-process C-ABI vs Apple `-lsqlite3`), AlienDB runs `W1` in **13.01 ms** vs 158.26 ms (**12.2x**), `W2` in **11.13 ms** vs 29.73 ms (**2.7x**), `W3` in **0.62 ms** vs 20.23 ms (**32.6x**), and `W7` AlienGraph in **16.95 ms**. On **Android 15 AArch64**, AlienDB runs `W3` in **0.98 ms**, Tier 2 `fdatasync` `W4b` in **6.01 ms** (**4.40 ms** gc50), and AlienGraph `obj_get` / `edge_range` / 2-hop in **3.53 / 13.60 / 3.79 ms**.

**Start here:** **[AlienDB User Guide](docs/ALIEN-DB-GUIDE.md)** ([60-Second Quickstart](docs/ALIEN-DB-GUIDE.md#1-60-second-quickstart) · [DSL & SI](docs/ALIEN-DB-GUIDE.md#3-schema--query-dsl-expdbdsl) · [Tier 2 WAL](docs/ALIEN-DB-GUIDE.md#5-durability-tiers-wal-checkpoints--crash-recovery-expdbstorage-expdbwal) · [AlienGraph](docs/ALIEN-DB-GUIDE.md#6-unified-aliengraph--2-tier-acr-cache-expdbgraph-expdbgraph_acr) · [3-Process TCP Raft](docs/ALIEN-DB-GUIDE.md#7-distributed-acr-shards-cdc-3-process-tcp-raft--crdts-expdbacr_shard-expdbacr_raft_tcp) · [PG v3 Wire](docs/ALIEN-DB-GUIDE.md#8-sql-rendering-sql-compatibility--postgresql-v30-wire-server) · [Mobile `--lib`](docs/ALIEN-DB-GUIDE.md#9-embedded-mobile--c-abi---lib-for-ios-macos-android-linux) · [Benchmarks](docs/ALIEN-DB-GUIDE.md#11-head-to-head-benchmarks-7-databases--mobile-hardware)) and **[AlienDB Design Specification](docs/ALIEN-DB-DESIGN.md)**.

---

## Alien-ML: Experimental Unified, Verified & Fast ML Stack

**Alien-ML (`exp.ml`)** is an opt-in, experimental ML stack ([`lib/exp/ml/`](lib/exp/ml/), [`ext/ml/`](ext/ml/)) that covers models, autodiff, GPU kernels, distributed training, and quantized inference in one pure S-expression language, adding zero bytes to core Alien ([Alien-ML User Guide](docs/ML-GUIDE.md)).

<!-- BENCH:ML_HEADLINE:START -->
**vs PyTorch 2.5.1 (CPU):** 1.36x faster single GEMM, 1.17x faster batch-8 GEMM, 2.67x faster eager RMSNorm+GELU block, 3.50x faster fused block, 1.50x faster GPT-2 KV decode, 1.80x faster MiniGPT train step, 708x faster cold graph-plan compile ([details](#alien-ml-vs-pytorch)).
<!-- BENCH:ML_HEADLINE:END -->

- **One pure AST, models to PTX:** `nn`, higher-order `autograd`, GPT-2/Llama-3/Qwen, LoRA, and direct PTX 7.x kernels with no LLVM or compile-time CUDA SDK ([PyTorch track](docs/ML-GUIDE.md#track-1-for-pytorch-developers), [GPU kernels](docs/ML-GUIDE.md#track-2-for-gpu-kernel-hackers)).
- **Distributed & quantized:** DDP, ZeRO-1, FSDP, tensor parallelism, and `q8`/`q4` PagedAttention serving ([Distributed track](docs/ML-GUIDE.md#track-3-for-distributed-systems-engineers)).
- **Verified & fail-closed:** 158 Lean 4 theorems (`0 sorry`), static barrier, bank-conflict, and race checks, and linear buffer ownership ([Verification](docs/ML-GUIDE.md#m8-full-stack-verifiability-and-turnkey-proof-certificates)).
- **Fast kernels, readable views:** AVX-512 CPU and 100%-occupancy `sm_80`/`sm_90` Tensor Core kernels (0 register spills), with Python/C++ review views via `alien-render`.

**Pure Functional Model Block & Higher-Order Autograd** ([`block-loss`](examples/ml/guide/guide_02_autograd.aln#L20) in [`guide_02_autograd.aln`](examples/ml/guide/guide_02_autograd.aln), `--caps none`, zero `.grad` mutation; see [Track 1: PyTorch Developers](docs/ML-GUIDE.md#track-1-for-pytorch-developers) and the full MiniGPT + AdamW + `:donate` loop in [`guide_01_minigpt.aln`](examples/ml/guide/guide_01_minigpt.aln)):

```lisp
;; Pure forward pass: RMSNorm -> SwiGLU -> residual -> MSE loss (immutable PyTrees)
(def block-loss (params x target)
  (let* ((mlp (get params "mlp"))
         (h (nn/rmsnorm-fwd (get params "norm") 1e-5 x))
         (out (F/t-add x (nn/swiglu-fwd (get mlp "w_gate") (get mlp "w_up") (get mlp "w_down") h)))
         (diff (F/t-sub out target)))
    (F/t-mean (F/t-mul diff diff) nil nil)))

;; 1st-order PyTree reverse-mode AD and 2nd-order grad(grad(f)) without perturbation confusion
(let* ((vg  (ag/value-and-grad (lambda (p) (block-loss p x target)) params))
       (d2x (ag/grad-tagged
              (lambda (z) (ag/grad-tagged (lambda (u) (F/t-mul (F/t-mul u u) u)) z "d1"))
              (ten/tensor-full nil 'f64 2.5) "d2")))  ; => 15.0 (d^2/dx^2 x^3 at x=2.5)
  ...)
```

**Certifying Triton-Like Tile GPU Kernel -> Direct PTX 7.x** ([`tile-fused-rmsnorm-silu`](lib/exp/ml/triton.aln#L1129) in [`lib/exp/ml/triton.aln`](lib/exp/ml/triton.aln), `--caps none`, zero LLVM / `nvcc`; see [Track 2: GPU Kernel Hackers](docs/ML-GUIDE.md#track-2-for-gpu-kernel-hackers), [Certifying Tile GPU DSL](docs/ML-GUIDE.md#certifying-triton-like-tile-gpu-dsl-expmltriton--deftile), and the explicit warp-shuffle + SMEM barrier kernel [`swish-gate-row-kernel`](examples/ml/guide/guide_03_custom_kernel.aln#L17) in [`guide_03_custom_kernel.aln`](examples/ml/guide/guide_03_custom_kernel.aln)):

```lisp
;; Fused row RMSNorm + SiLU gate lowered through 5 pure passes (SMEM bank-conflict padding,
;; cp.async pipelining, warp shuffles, register epilogue fusion) straight to verified PTX 7.x
(def tile-fused-rmsnorm-silu () -> TileSpec
  (make-tile-spec-from-ast
    'tile-fused-rmsnorm-silu
    '((x (slice f32 global)) (w (slice f32 global)) (gate (slice f32 global))
      (out (slice f32 global mut)) (rows i32) (cols i32) (eps f32))
    '(BLOCK_N)
    '((tl-let ((row (tl-program-id 0))
               (offs (tl-arange 0 BLOCK_N))
               (x-tile (tl-load x (row offs) :mask (< offs cols) :other 0.0))
               (w-tile (tl-load w (offs) :mask (< offs cols) :other 0.0))
               (g-tile (tl-load gate (row offs) :mask (< offs cols) :other 0.0))
               (sq (tl-mul x-tile x-tile))
               (sum-sq (tl-sum sq :axis 0))
               (mean-sq (tl-div sum-sq cols))
               (inv-rms (tl-rsqrt (tl-add mean-sq eps)))
               (normed (tl-mul (tl-mul x-tile inv-rms) w-tile))
               (gated (tl-mul (tl-silu normed) g-tile)))
        (tl-store out (row offs) gated :mask (< offs cols))))))
```

```bash
# Run pure --caps none higher-order autograd, 2-layer MiniGPT, or custom SIMT+PTX kernel (no GPU required)
./build/alien -O1 --caps none --lib-dir lib --file examples/ml/guide/guide_02_autograd.aln --run main
# => "loss=0.7584502100944519 d2(x^3)=15.0 nested_tag=2.0 GUIDE_02_OK"
./build/alien -O1 --lib-dir lib --file examples/ml/guide/guide_01_minigpt.aln --run main
./build/alien -O1 --caps none --lib-dir lib --file examples/ml/guide/guide_03_custom_kernel.aln --run main
./build/alien-render --lang cpp --file examples/ml/guide/guide_03_custom_kernel.aln
```

**Start here:** **[Alien-ML User Guide](docs/ML-GUIDE.md)** ([60-Second Quickstart](docs/ML-GUIDE.md#60-second-quickstart) · [PyTorch Developers](docs/ML-GUIDE.md#track-1-for-pytorch-developers) · [GPU Kernel Hackers](docs/ML-GUIDE.md#track-2-for-gpu-kernel-hackers) · [Distributed Systems](docs/ML-GUIDE.md#track-3-for-distributed-systems-engineers) · [158 Lean 4 Theorems](docs/ML-GUIDE.md#m8-full-stack-verifiability-and-turnkey-proof-certificates) · [Alien-ML Benchmarks](#alien-ml-vs-pytorch) · [Live `sm_80+` GPU Runbook](docs/ML-GUIDE.md#turnkey-nvidia-gpu-runbook-sm_80)), **[EXP-ML Architecture Spec](docs/EXP-ML.md)**, and **[M9 Inference & RLVR Spec](docs/EXP-ML-INFER.md)**.

---

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-web-icon-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-web-icon.svg">
    <img src="docs/assets/alien-web-icon.svg" alt="AlienWeb icon" width="40">
  </picture>
</p>

## AlienWeb: Native Web, Safe HTML & Typed RPC (`exp.web`)

**AlienWeb (`exp.web`)** is an opt-in, pure-Alien web stack on ACR. One typed `WebReq` to `WebResp` handler serves multi-acceptor **HTTP/1.1**, native **TLS 1.3 + HTTP/2**, and **HTTP/3 over QUIC** (RFC 9114 with a fail-closed RFC 8470 replay gate), with no C libraries or reverse proxy.

- **Safe by construction:** typed **`SafeHtml`** with a zero-tree streaming **`SafeHtmlBuilder`**, RFC 9112 anti-smuggling, CORS/CSP/cookie middleware, and pure **HS256 JWT, CSRF, OAuth2 PKCE and token-bucket rate limiting** (`exp.web.auth`).
- **Production batteries:** bounded **streaming multipart uploads** (`exp.web.upload`), verified **static bundles** with **Range `206`/`416`** and precompressed **br/gzip** variants, and **W3C Trace Context, Prometheus `/metrics` and health probes** (`exp.web.otel`).
- **Typed RPC and live data:** **`ALNR` v1** binary RPC with JSON, JSON-RPC, gRPC and GraphQL projections, a **`wasm32-web`** browser codec and JS bridge, pure RFC 6455 **WebSocket** and **SSE**, sharded commit-atomic **live CDC**, and fenced **MVCC leases**.
- **Checked:** **121 Lean 4 theorems across 12 models** (escaping, HTTP/1.1 framing, TLS, RPC credits, CDC, leases, WebSocket framing, static-bundle CSP, hot reload, byte ranges and rate limits), a 173-case Autobahn-style WebSocket suite, a 551-case differential HTTP/1.1 fuzzer against Go `net/http`, and 100 rounds of deterministic fault injection.

**Popular web stacks** (`./bench/web/run_stacks_bench.sh`, four workers per arm, same load generator and checksums, median of 3; frameworks are HTTP-only, so W3 is blank):

| Stack | W1 JSON API (req/s) | W3 `ALNR` RPC (RPC/s) | W4 SSR HTML (pages/s) | W8a HTTP + KV (req/s) | W1 peak RSS |
|---|---:|---:|---:|---:|---:|
| **AlienWeb-O2** | **490.4k** | **585.9k** | **84.1k** | **509.3k** | **4.5 MiB** |
| C `-O3` (epoll) | 513.9k | 554.2k | 79.3k | 577.9k | 2.7 MiB |
| Rust `-O3` (epoll) | 414.8k | 592.6k | 98.1k | 596.4k | 3.6 MiB |
| Bun 1.3.11 | 247.3k | 385.3k | 28.4k | 292.7k | 245 MiB |
| Go 1.27 `net/http` | 136.6k | 503.0k | 6.4k | 233.6k | 22.5 MiB |
| Node.js v24 raw | 110.1k | 257.4k | 19.1k | 102.0k | 395 MiB |
| Node.js v24 + Fastify 5 | 132.0k | | 16.5k | 121.0k | 436 MiB |
| Node.js v24 + Express 5 | 80.0k | | 16.6k | 107.1k | 398 MiB |
| Python aiohttp | 75.9k | | 5.2k | 91.9k | 165 MiB |
| Python FastAPI + Uvicorn | 12.4k | | 2.5k | 16.2k | 228 MiB |
| Python Flask + Gunicorn | 2.8k | | 1.1k | 3.3k | 139 MiB |
| Python Django + Gunicorn | 2.2k | | 0.3k | 2.1k | 159 MiB |
| Ruby 3.4 + YJIT, Puma + Rack | 39.1k | | 10.3k | 42.0k | 141 MiB |
| Ruby 3.4 + YJIT, Puma + Sinatra | 15.9k | | 7.3k | 20.9k | 187 MiB |

AlienWeb beats every managed-runtime and framework arm on every workload (W1: **1.98x** Bun, **3.59x** Go, **3.71x** Fastify, **6.46x** aiohttp, **12.5x** Puma + Rack), beats C on W3 and W4 and Rust on W1, and stays within 0.85x to 0.99x of C and Rust elsewhere. The C and Rust arms are minimal hard-coded-route baselines; pre-forked stacks report summed multi-process RSS.

**Extended suite** (median of 3): **W7** `wasm32-web` browser RPC runs at **35.6k req/s**, **2.20x** a Node JSON client and server with 31.8x less server memory; **W2b** HTTP/3 + QUIC JSON serves 14.5k req/s; **W6** HTTP + AlienDB MVCC reaches 0.91x Go with 1.47x less memory; **W5** live CDC to 1,000 and 5,000 one-actor subscribers reaches 0.86x and 0.69x Go with a lower p99; **W2** TLS 1.3 + HTTP/2 reaches 0.46x Go. The W2 and W5 gaps are runtime-level and documented, with exact rates, latency, memory, checksums and the core C/Go/Node suite, in the [benchmark suite](bench/web/README.md).

**Try it:** save as `web-demo.aln`. It starts four `SO_REUSEPORT` acceptors on one loopback port, serves escaped HTML at `/`, and exposes a digit-checked JSON route at `/api/users/42`.

```lisp
(import result :as res)
(import exp.web.types :as web)
(import exp.web.router :as route)
(import exp.web.html :as html)
(import exp.web.server :as server)

;; Compile routes once, then serve escaped HTML and a JSON endpoint.
(def xa-cli-main () -> i64 (!io !fs-ro !actors)
  (match (route/router-build
           (list (route/make-routespec "GET" "/" 1)
                 (route/make-routespec "GET" "/api/users/:id<i64>" 2)))
    ((res/Err e) (print (web/web-err-msg e)) 1)
    ((res/Ok routes)
     (match (server/web-server-start 0
              (lambda ((req web/WebReq) (env web/ReqEnv)) -> web/WebResp
                (match (route/router-match-with-head routes (web/webreq-method req) (web/webreq-path req))
                  ((route/RouteHit m)
                   (if (fx= (route/routematch-id m) 1)
                     (web/resp-html-safe 200 nil (html/html-render-safe
                       (html/h-el 'h1 nil (list (html/h-text "Hello <AlienWeb>")))))
                     (web/resp-json 200 (cat "{\"id\":\"" (cdr (at (route/routematch-params m) 0)) "\"}"))))
                  ((route/RouteMethodNotAllowed allow)
                   (web/resp-with-header (web/resp-text 405 "Method Not Allowed") "allow" allow))
                  ((route/RouteNotFound) (web/resp-text 404 "Not Found")))))
       ((res/Err e) (print e) 1)
       ((res/Ok srv)
        (print (cat "Listening on port " (str (server/web-server-port srv))))
        (recv-match ('stop 0)))))))
```

```bash
./build/alien --acr --strict-types --lib-dir lib --file web-demo.aln --out-elf web-demo
ALIEN_ACR_WORKERS=4 ./web-demo
```

**Start here:** **[AlienWeb User Guide](docs/ALIEN-WEB-GUIDE.md)** · **[Architecture & Design](docs/ALIEN-WEB-DESIGN.md)** · **[Benchmarks](bench/web/README.md)** · **[Lean 4 Safety Models](bench/verify/web/AlienWebSafety.lean)**.

---

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/alien-mobile-icon-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/alien-mobile-icon.svg">
    <img src="docs/assets/alien-mobile-icon.svg" alt="Alien-Mobile icon" width="40">
  </picture>
</p>

## Alien-Mobile: Cross-Platform Native iOS & Android UI (`exp.mobile`)

**Alien-Mobile (`exp.mobile`)** is an opt-in experimental mobile UI engine ([`lib/exp/mobile/`](lib/exp/mobile/), [`ext/mobile/`](ext/mobile/), [`examples/mobile/`](examples/mobile/)) that compiles one checked pure S-expression app (`--strict-types --caps none`) to both a verified hot-reload register bytecode VM (`AMBC v1`, zero W^X JIT) and freestanding native AOT C11 (`arm64-apple-ios17.0` / `aarch64-linux-android29` / `wasm32-unknown-unknown`) driving native **UIKit** and **Android View** widgets via a single binary patch buffer per frame (`AMBP v1`), adding zero bytes to core Alien (`src/xa_*.aln`).

Below are real **50 FPS** live-device captures (transcoded from 60 FPS Apple Silicon **iPhone 17 Pro / iOS 26.2** and **Android 15 Cuttlefish** recordings) running the 10,000-photo **[`AlienPic`](examples/mobile/alienpic.aln)** feed: fast scroll, hardware GPU pinch-to-zoom (`1.0x -> 2.4x`), pan, double-tap heart burst, and a 1-line live theme hot reload mid-zoom vs. native SwiftUI and native Android SDK rebuilds:

![AlienPic vs Native SwiftUI (iOS 26.2): 50 FPS Live Capture](docs/assets/mobile-iteration-ios.gif)

![AlienPic vs Native Android 15: 50 FPS Live Capture](docs/assets/mobile-iteration-android.gif)

| Live Device Capture (`AlienPic`, 10K Photo Feed) | Touch->Frame (Pinch/Pan/Heart) | Fast 10K Scroll | 1-Line Live Edit Mid-Zoom vs. Native | State After Edit |
|---|---:|---:|---:|---|
| **iOS (`iPhone 17 Pro / iOS 26.2`, UIKit)** | **0.11 ms** p50 (`0.64 ms` max, 74x under 120Hz) | **0.23 ms** p50 | **21.9 ms** vs. **2.61 s** warm `swiftc` (**119x faster**) | **2.4x zoom & likes kept** (SwiftUI wiped) |
| **Android (`Android 15 Cuttlefish`, View+JNI)** | **0.46 ms** p50 (`4.31 ms` max, 18x under 120Hz) | **0.69 ms** p50 | **12.4 ms** (`245 ms` adb) vs. **12.12 s** SDK (**978x faster**) | **2.4x zoom & likes kept** (Android wiped) |

**Start here:** **[Alien-Mobile Architecture & Showcase](docs/EXP-MOBILE.md)** · **[Runnable Examples & Unified CLI (`mobile_cli.aln`)](examples/mobile/README.md)** · **[`AlienPic` 10K-Photo App Source](examples/mobile/alienpic.aln)** (raw JSON timings in [`bench/mobile/iteration_timings_ios.json`](bench/mobile/iteration_timings_ios.json) and [`bench/mobile/iteration_timings_android.json`](bench/mobile/iteration_timings_android.json)).

---

## Benchmarks at a Glance

> **Note:** Alien's compiler, optimizer, and runtime are undergoing active, ongoing optimization, so the numbers below reflect a point-in-time snapshot and may continue to improve (re-run `make bench` to refresh locally).
>
> **Macros:** compile times are measured after macro expansion, which Alien caches by content hash, so the benchmark never rewards hand-unrolled or bloated code; no Mini-Alien implementation defines macros (Alien and every baseline; C keeps only the standard `_POSIX_C_SOURCE` feature-test define and Rust calls only standard-library macros such as `println!`).

### Compile Time & Runtime

Head-to-head across **7 languages** (**Alien `-O1`/`-O2`**, **C11 `gcc -O0`/`-O2`**, **Rust `rustc -O0`/`-O`**, **Go**, **Node.js**, **Erlang/OTP**, and **Python**) on the 4-workload **Mini-Alien** core + **Workload 5: Lean 4 Formal Verifiability** (100% bit-for-bit identical stdout across all 10 execution arms and `0 sorry` Lean `4.36.0` proofs; raw data in [`bench/results.json`](bench/results.json) and [`bench/verify/verif_results.json`](bench/verify/verif_results.json); reproduce with `make bench` and `make verify`). **Compile time** and **runtime** are shown separately:

![Compile Time](docs/assets/bench-compile-time.svg)

![Runtime Comparison](docs/assets/bench-steady-state.svg)

<!-- BENCH:HEADLINE_TABLE:START -->
| Metric (Compile & Runtime Separate) | **Alien `-O1` / `-O2`** | C `-O0` / `-O2` | Rust `-O0` / `-O` | Go (`go1.27.3`) | Node.js (v24) | Erlang (BEAM OTP 26) | Python (CPython 3.12) |
|---|---:|---:|---:|---:|---:|---:|---:|
| **Cold Compile** | **34.3 / 42.4 ms** | 171.3 / 816.5 ms | 544.1 / 2,090.3 ms | 69.2 ms | n/a | 929.5 ms | n/a |
| **Runtime:** `parse-audit` (`1.83M` nodes) | **152.8 / 101.0 ms** | 318.1 / 131.7 ms | 1,130.7 / 265.9 ms | 128.9 ms | 282.1 ms | 743.2 ms | 2,298.7 ms |
| **Runtime:** `eval-symbolic` (`50k` TCO + HAMT) | **12.4 / 12.1 ms** | 28.5 / 16.9 ms | 83.8 / 23.1 ms | 25.9 ms | 95.7 ms | 178.0 ms | 448.2 ms |
| **Runtime:** `parallel-batch` (`72` files, `6.13M` nodes) | **33.0 / 30.2 ms** | 233.1 / 75.5 ms | 613.8 / 169.5 ms | 89.2 ms | 260.2 ms | 482.2 ms | 1,306.5 ms |
| **Runtime:** `live-codegen` (`20` fns x `50k`)<sup>1</sup> | **20.1 ms** *(1-shot 29.6)* | 707.6 / 716.9 ms | 3,311.9 / 3,266.8 ms | 14,587.8 ms | 47.8 ms | 320.9 ms | 169.3 ms |
| **Lean 4 Verify** (7 thms / hyps / hazards) | **103 LOC / 1 / 0** | 514 LOC / 53 / 968 | manual / 146 | no verifier / 342 | no verifier / 526 | no verifier / 2 | no verifier / 106 |
| **Code Tokens / LOC / Binary** | **12.0k tok / 1,177 LOC / 367–372 KB** | 22.5k tok / 2,558 LOC / 66 KB | 22.1k tok / 2,327 LOC / 10.78 MB | 18.3k tok / 2,969 LOC / 5.65 MB | 17.5k tok / 1,754 LOC | 15.5k tok / 1,498 LOC / 38 KB | 12.3k tok / 1,356 LOC |
<!-- BENCH:HEADLINE_TABLE:END -->

<!-- BENCH:STEADY_SUMMARY:START -->
In runtime comparison on the `1.83M`-node corpus, Alien `-O2` beats `rustc -O` by **2.63x** on `parse-audit` (`101.0` vs `265.9 ms`) and **5.61x** on `parallel-batch` (`30.2` vs `169.5 ms`, zero-copy `pmap` + `with-arena`), beats Go by **2.15x** on `eval-symbolic` (`12.1` vs `25.9 ms`), beats Node.js by **2.8x–8.6x**, Erlang/BEAM by **7.4x–16.0x**, and Python by **22.8x–43.2x**, and beats `gcc -O2` (`131.7` / `75.5 ms`), while compiling **19.3x–60.9x faster** than C `-O2` / Rust `-O`, **1.6x–2.0x** faster than Go, and **21.9x–27.1x** faster than Erlang `erlc`.
<!-- BENCH:STEADY_SUMMARY:END -->

<sup>1</sup> *`live-codegen` is not a like-for-like compiler comparison: Alien uses its in-process W^X JIT (compile time of the host binary excluded from steady-state), Erlang compiles forms in-VM (`compile:forms` + `code:load_binary`), Node.js uses `new Function`, Python uses `exec`, and C/Rust/Go fork `cc`/`rustc`/`go build -buildmode=plugin`; it measures dynamic-codegen latency rather than general compiler throughput.*

### Concurrency (`--acr` vs. Go, Erlang, Node.js, C & Rust)

Head-to-head across **6 languages** comparing Alien's opt-in [`--acr`](docs/ACR.md) M:N green-actor runtime (`-O2`, 4 workers) against **Go**, **Erlang/BEAM**, **Node.js**, **C (`pthreads`/`epoll`)**, and **Rust (`std`)**, all stdlib-only with zero external packages and verified identical checksums ([raw data](bench/acr/conc_bench/results.json), [methodology](bench/acr/conc_bench/README.md), [Concurrency Guide](docs/concurrency-guide.md)):

![Concurrency Comparison: Alien ACR vs. Go, Erlang, Node.js, C & Rust](docs/assets/bench-concurrency.svg)

<!-- BENCH:CONCURRENCY_SUMMARY:START -->
On `W=4` workers (median of 5 runs, zero external packages, verified identical checksums), Alien ACR (`--acr -O2`) leads `pingpong` at **71.0 ns/hop** (**2.28x** faster than Go, **1.98x** faster than Node.js, **5.24x** faster than Erlang, **92x** faster than C pthreads, and **99x** faster than Rust `std`, at `1.54 MB` VmHWM), delivers **633.0k req/s** on HTTP/1.1 keep-alive (**4.90x** Node.js, **3.06x** Go `net/http`, and **2.69x** Erlang with full actor-per-connection isolation), beats Erlang on both `ring` (`121.7` vs `536.0 ns/hop`, **2.16x** faster than Node.js, **1.52x** faster than Go) and `churn` (`0.46` vs `3.37 us/actor`, **43.5x–45.1x** faster than C/Rust), and scales to `50,000` simultaneously live actors on 4 workers (where C/Rust hit OS-thread limits at `1,000`, while Go, Node.js, and Erlang use `2.74`, `3.61`, and `4.03 KB/actor` vs Alien's `1.54 KB/actor` guarded stacks).
<!-- BENCH:CONCURRENCY_SUMMARY:END -->

### Alien-ML vs. PyTorch

Head-to-head CPU op, fusion, graph-compile, and training benchmarks comparing Alien-ML against PyTorch MKL ([raw data](bench/ml/results.json), [runner](bench/ml/run_bench.aln), [Alien-ML User Guide](docs/ML-GUIDE.md#measured-cpu-benchmarks-amd-epyc-genoa-avx-512f) for quantized inference charts and tables):

![Alien-ML vs. PyTorch (CPU)](docs/assets/bench-ml.svg)

<!-- BENCH:ML_BENCH_SUMMARY:START -->
On `AMD EPYC-Genoa Processor` (`8` threads, median of `20` runs, `0` leaked handles), Alien-ML compiles graph plans **708x–42,900x faster** than PyTorch `2.5.1+cpu` (`0.044`–`0.124 ms` vs `80.3`–`5,329 ms`), runs the MiniGPT training step **1.80x faster** (`4.40` vs `7.92 ms`), runs fused RMSNorm+GELU **3.50x faster** (`0.024` vs `0.083 ms`), and runs `256x256` single GEMM **1.36x faster** (`488` vs `358 GF/s`).
<!-- BENCH:ML_BENCH_SUMMARY:END -->

### Verifiability & Token Efficiency

Strict immutability, purity by default, and GC let Alien extract unmodified functions straight into **Lean 4** with **0 static hazards** (vs `146` in Rust, `526` in Node.js, and `968` in C11), giving free regression-proof guarantees ([`contracts_demo.lean`](bench/verify/contracts_demo.lean), [`alien_proofs.lean`](bench/verify/alien_proofs.lean), [real bugs caught by verification](docs/verification-and-security.md#empirical-proof-real-bugs-caught-by-verification), [full guide](docs/verification-and-security.md#why-formal-verification-and-why-lean-4)) alongside the lowest LLM token and LOC count across all 7 languages (including Node.js):

![Formal Verifiability with Lean 4: Why Purity, Immutability & GC Matter](docs/assets/bench-verification.svg)

![Agent Token Efficiency & Code Compactness](docs/assets/bench-tokens.svg)

For full 7-language steady-state, 6-language concurrency, Alien-ML, verification-surface, token, and binary-footprint tables, see **[Full Benchmarks & Charts](docs/benchmarks.md)** (methodology in [`bench/BENCHMARK.md`](bench/BENCHMARK.md), [`bench/acr/conc_bench/README.md`](bench/acr/conc_bench/README.md), and [`docs/ML-GUIDE.md`](docs/ML-GUIDE.md)).

---

## Documentation

| Guide | What's Inside |
|---|---|
| **[Documentation Index](docs/README.md)** | Overview and navigation map for all Alien docs |
| **[Language Guide](docs/language-guide.md)** | Syntax, reader rules, [Execution & Checking Tradeoff Continuum](docs/language-guide.md#execution--checking-tradeoff-continuum), gradual & strict typing (`(? T)` narrowing, `(tuple ...)`, `(future T)`, `(values ...)` & typed `lambda`/`bind`, effect-polymorphic `(fn ... !e)`, `(vec T)`, `(def (swap a b) ...)`, `trait`/`impl`, `int`/`num`, `type`, `newtype`, `do-with`), ADTs & `match`, 3-layer error handling, `!unique` & [`with-arena`](docs/language-guide.md#scoped-pure-bump-arenas-with-arena), modules, hygienic macros, concurrency/actors, exact parity semantics (floats, tail calls, `map-keys`), and **[Coding Best Practices](docs/language-guide.md#coding-best-practices)** |
| **[AlienWeb User Guide](docs/ALIEN-WEB-GUIDE.md)** | Opt-in pure-Alien web stack on ACR (`lib/exp/web/`): multi-acceptor HTTP/1.1, native TLS 1.3 + HTTP/2, `ALNR` v1 typed RPC, `SafeHtml` streaming builder, WebSocket/SSE, live CDC, and 67 Lean 4 safety theorems ([Design Spec](docs/ALIEN-WEB-DESIGN.md)) |
| **[AlienDB User Guide](docs/ALIEN-DB-GUIDE.md)** | Opt-in verified embedded, distributed ACR, and unified AlienGraph entity-link database (`lib/exp/db/`): DSL macros, MVCC/FCW SI, packed B+Tree, SIMD `ColSegment`, Tier 2 `fdatasync` WAL, 3-process TCP Raft, PG v3 Extended Query server, `--lib` mobile C-ABI, 48 Lean 4 theorems, and 7-DB benchmarks ([Design Spec](docs/ALIEN-DB-DESIGN.md)) |
| **[AlienDW Design Spec (`exp.dw`)](docs/ALIEN-DW-DESIGN.md)** | Opt-in native verified columnar data warehouse & lakehouse (`lib/exp/dw/`): `ALNDW1` columnar format, staged & vectorized OLAP execution, SQL/DSL bridges, and zero-ETL AlienDB HTAP & Alien-ML integration |
| **[Alien-ML User Guide](docs/ML-GUIDE.md)** | Opt-in experimental unified ML stack (`lib/exp/ml/`, `ext/ml/`): pure `nn`/`autograd`, `Alien-S-GPU` & `deftile` PTX 7.x kernels, `DDP`/`FSDP`/`TP`, 158 Lean 4 theorems, M9 inference/PagedAttention ([EXP-ML](docs/EXP-ML.md), [EXP-ML-INFER](docs/EXP-ML-INFER.md), [CPU ANN](docs/ML-ANN.md)) |
| **[Alien-Mobile (`exp.mobile`)](docs/EXP-MOBILE.md)** | Opt-in cross-platform native iOS UIKit & Android View UI engine (`lib/exp/mobile/`, `ext/mobile/`): checked pure frontend, verified `AMBC v1` hot-reload VM & freestanding AOT C11 (`ios-arm64`, `android-arm64`, `wasm32`), `<1 MiB` widget slab, and 50 FPS live-device [`AlienPic`](examples/mobile/alienpic.aln) showcase ([Examples & CLI](examples/mobile/README.md)) |
| **[Concurrency Guide](docs/concurrency-guide.md)** | Practical guide (for humans & coding agents) to pure fork-join (`par-let`, `pmap`, `pfold`, `future`), stock OS-thread actors, and opt-in **ACR (`--acr`)** M:N green actors (`acr_supervisor`, `acr_net`, non-blocking `unix-*`, dirty I/O, head-to-head benchmarks, and when to use or skip ACR) |
| **[ACR Runtime Reference](docs/ACR.md)** | Architecture and tuning for `--acr` (Linux/Android `epoll`, Apple `kqueue`), pure-Alien protocol & distributed libs (HTTP/1.1/2/3, TLS 1.3, QUIC, WebSocket, gRPC, Raft, CRDTs, SWIM, OTP/ETS, hot reload), and x86-64 and AArch64 verification |
| **[API & Builtins Reference](docs/api-reference.md)** | Complete reference for canonical builtins, 12 embedded stdlib functions (6 `pvec-*` + 6 safe lookup/parse helpers), 1-token polymorphic ops, HAMT/`pvec`/SIMD vectors, crypto, JIT/sandbox, Linux syscalls, [`lib/macros.aln`](lib/macros.aln) (`16` macros), [`lib/result.aln`](lib/result.aln) / [`lib/result_io.aln`](lib/result_io.aln), and [`lib/exp/`](lib/exp/SCRIPTING.md) |
| **[CLI & Tooling](docs/cli-and-tooling.md)** | Execution & Checking Tradeoff Continuum, `--no-typecheck` & `--strict-types`, `alien` CLI modes, compiled-binary runtime flags, warm `AF_UNIX` daemon, `alien-link` `.xao` builds, `--render` (`py`/`js`/`ts`/`rust`/`go`/`erl`/`cpp`/`compact`) & Git diffs, `alien-fmt`, LSP (`alien-lsp.aln`), flamegraph profiler (`alien-flamegraph.aln`), property testing (`alien-prop.aln`), build targets & dependencies |
| **[Multi-Target & C-ABI Guide](docs/MULTI-TARGET.md)** | All 10 targets across `ELF64`, Apple Silicon `Mach-O 64`, Win64 `COFF64`, and WebAssembly/WASI (`.wasm`), `--lib` / `--emit-header` / `--emit-modulemap` / `--link-*`, FFI v2 (`export-c`, `extern-c`, callbacks, `!ffi`), Apple XCFramework & Android AAR builders, and [Alien-Mobile](docs/EXP-MOBILE.md) |
| **[Verification & Security](docs/verification-and-security.md)** | Contracts & refinements, Lean 4 extraction & model-fidelity policy, native certifying verifier (`--verify-native`), proof-carrying E-graph optimizer, capabilities, W^X + `seccomp-bpf` sandboxing & authenticated TCP actors |
| **[Compiler Internals & Known Issues](docs/internals.md)** | 137-module compiler layout (122 core + 15 opt-in ACR modules), AIR pipeline & native/Wasm backends, typechecker & frontend pipeline, `-O1`/`-O2` pass inventory, adaptive GC & symtab, nestable [`xa-try`](docs/api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15) runtime internals, Alien-S runtime authoring, and current known issues |
| **[AIR Spec](docs/AIR.md)** | The compiler's typed two-level SSA IR: pipeline, value model, operations, GC and calling-convention contracts, and the x86-64, AArch64, and `wasm32` backend kits |
| **[Benchmarks & Charts](docs/benchmarks.md)** | Auto-updated SVG benchmark charts, 7-language, 6-language concurrency, Alien-ML & Lean 4 tables, token efficiency, binary footprint, and reproduction commands (full methodology in [`bench/BENCHMARK.md`](bench/BENCHMARK.md)) |

---

## Repository Layout

- [`src/`](src/): 136 modular Stage-0 Alien compiler sources (`122` core + `14` opt-in ACR `xa_acr_*.aln` modules: frontend, AIR core/lowering/optimizer/register allocator, portable Alien-S runtime & OS PAL, `ELF64`/`Mach-O`/`COFF`/`Wasm` object writers, x86-64, AArch64 & `wasm32` backend kits, and embedded stdlib) + assembled [`xa_compiler_all.aln`](src/xa_compiler_all.aln).
- [`tools/`](tools/): 14 self-hosted native tools ([`alien`](tools/xa_cli.aln), [`alien-link`](tools/xa_xao_linker.aln), [`alien-opt`](tools/xa_opt.aln), [`alien-lean`](tools/xa_lean.aln), [`alien-verify`](tools/xa_verify.aln), [`alien-fmt`](tools/xa_fmt.aln), [`alien-ir-verify`](tools/xa_ir_verify.aln), [`alien-render`](tools/xa_render.aln), [`alien-eval`](tools/eval/), [`alien-air-eval`](tools/xa_air_eval.aln), [`alien-fuzz`](tools/xa_fuzz.aln), [`alien-test`](tools/xa_self_test.aln), [`alien-run`](tools/xa_run.aln), [`alien-runner`](tools/xa_run_tests.aln)), executable Alien tooling scripts under [`tools/scripts/`](tools/scripts/) ([`alien-lsp.aln`](tools/scripts/alien-lsp.aln), [`alien-flamegraph.aln`](tools/scripts/alien-flamegraph.aln), [`alien-prop.aln`](tools/scripts/alien-prop.aln), [`build-xcframework.aln`](tools/scripts/build-xcframework.aln), [`build-android-aar.aln`](tools/scripts/build-android-aar.aln), [`render-src.aln`](tools/scripts/render-src.aln), [`update-bench-docs.aln`](tools/scripts/update-bench-docs.aln), [`sync-doc-links.aln`](tools/scripts/sync-doc-links.aln), and fresh-host [`setup-deps.sh`](tools/scripts/setup-deps.sh)), sharded tool sources under `tools/{air_eval,alien_cli,cli,eval,fmt,ir_verify,lean,link,opt,render,run,self_test,verify,xao_linker}/`, CI workflows under [`tools/ci/`](tools/ci/), and the one-time Stage-0 C11 bootstrapper under [`tools/bootstrap/`](tools/bootstrap/).
- [`lib/`](lib/): Standard libraries: pure hygienic [`macros.aln`](lib/macros.aln) (`16` macros: [`when`](lib/macros.aln#L326), [`unless`](lib/macros.aln#L330), [`if-let`](lib/macros.aln#L335), [`when-let`](lib/macros.aln#L346), [`->`](lib/macros.aln#L353), [`doto`](lib/macros.aln#L357), [`let-ok`](lib/macros.aln#L365), [`cond-let`](lib/macros.aln#L372), [`some->`](lib/macros.aln#L376), [`as->`](lib/macros.aln#L382), [`cond->`](lib/macros.aln#L394), [`and-let*`](lib/macros.aln#L411), [`let-result`](lib/macros.aln#L421), [`let-some`](lib/macros.aln#L427), [`newtype`](lib/macros.aln#L433), [`do-with`](lib/macros.aln#L454)), pure [`result.aln`](lib/result.aln) ([`Option`](lib/result.aln#L19)/[`Result`](lib/result.aln#L22) + combinators & safe lookups), effectful [`result_io.aln`](lib/result_io.aln) (`!try`/`!fs`/`!exec` wrappers), 33 ACR green-actor standard library modules (`lib/acr_*.aln`: [`acr_supervisor.aln`](lib/acr_supervisor.aln), [`acr_net.aln`](lib/acr_net.aln), [`acr_http.aln`](lib/acr_http.aln), [`acr_h2.aln`](lib/acr_h2.aln), [`acr_h3.aln`](lib/acr_h3.aln), [`acr_quic.aln`](lib/acr_quic.aln), [`acr_tls.aln`](lib/acr_tls.aln), [`acr_ws.aln`](lib/acr_ws.aln), [`acr_grpc.aln`](lib/acr_grpc.aln), [`acr_raft.aln`](lib/acr_raft.aln), [`acr_crdt.aln`](lib/acr_crdt.aln), [`acr_swim.aln`](lib/acr_swim.aln), [`acr_cluster.aln`](lib/acr_cluster.aln), [`acr_otp.aln`](lib/acr_otp.aln), [`acr_ets.aln`](lib/acr_ets.aln), [`acr_pg.aln`](lib/acr_pg.aln), [`acr_redis.aln`](lib/acr_redis.aln), [`acr_proto.aln`](lib/acr_proto.aln), [`acr_reload.aln`](lib/acr_reload.aln), [`acr_observer.aln`](lib/acr_observer.aln), [`acr_qos.aln`](lib/acr_qos.aln), [`acr_chaos.aln`](lib/acr_chaos.aln)), and opt-in experimental modules under [`lib/exp/`](lib/exp/README.md) (`85` top-level `.aln` modules covering JSON/YAML/TOML/XML/CBOR/MsgPack/Protobuf/Markdown/SQL/GraphQL/regex/crypto/Wasm/LSP/profiling/property-testing plus scripting extensions [`exp.str`](lib/exp/str.aln), [`exp.sjson`](lib/exp/sjson.aln), [`exp.cli`](lib/exp/cli.aln), [`exp.sh`](lib/exp/sh.aln), [`exp.bench`](lib/exp/bench.aln), [`exp.testkit`](lib/exp/testkit.aln), and the [`lib/exp/db/`](lib/exp/db/), [`lib/exp/ml/`](lib/exp/ml/), and [`lib/exp/mobile/`](lib/exp/mobile/) subpackages; see [`lib/exp/SCRIPTING.md`](lib/exp/SCRIPTING.md)).
- [`examples/`](examples/): 6 core demos ([`hello_pure.aln`](examples/hello_pure.aln), [`macros_demo.aln`](examples/macros_demo.aln), [`traits_demo.aln`](examples/traits_demo.aln), [`multicore_actors.aln`](examples/multicore_actors.aln), [`tcp_actors.aln`](examples/tcp_actors.aln), [`remote_jit_tcp.aln`](examples/remote_jit_tcp.aln)), 15 opt-in [Alien-ML examples](docs/ML-GUIDE.md#60-second-quickstart) (`examples/ml/`), and 7 opt-in [Alien-Mobile examples](examples/mobile/README.md) (`examples/mobile/`). `make examples` runs the 6 core demos, with `--strict-types` for `hello_pure` and `multicore_actors`.
- [`docs/`](docs/): User guides, Concurrency Guide, Multi-Target & C-ABI Guide, API reference, verification & security specs, compiler internals, AIR specification, ACR runtime reference, and brand/benchmark assets ([`docs/assets/`](docs/assets/)), plus auto-generated multi-language source views under [`docs/rendered/`](docs/rendered/) ([`py/`](docs/rendered/py/), [`js/`](docs/rendered/js/), [`ts/`](docs/rendered/ts/), [`rust/`](docs/rendered/rust/), [`go/`](docs/rendered/go/), [`erlang/`](docs/rendered/erlang/)), kept up to date by `make all` / `make render-src`.
- [`bench/`](bench/): 7-language Mini-Alien benchmark suite (`make bench`), ACR vs. stock & 6-language concurrency benchmarks ([`bench/acr/`](bench/acr/), `make bench-acr`), Alien-ML CPU & quantized inference benchmarks ([`bench/ml/`](bench/ml/)), the Workload 5 Lean 4 verification suite ([`bench/verify/`](bench/verify/), `make verify`), the ACR protocol, Raft, CRDT, and session-safety Lean 4 proofs ([`bench/verify/acr/`](bench/verify/acr/), `make verify-acr`), and the Alien-ML arena, speculative-decode and quantization Lean 4 proofs ([`bench/verify/ml/`](bench/verify/ml/), `make verify-ml`).
- [`tests/regress/`](tests/regress/README): Regression test corpus executed by the 24-phase `alien-test` suite.
- [`AGENTS.md`](AGENTS.md): Compiler invariants, branch/worktree workflow, coding best practices, documentation routing, and adversarial review policy.
