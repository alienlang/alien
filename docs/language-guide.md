<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/alien-lang-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/alien-lang-banner-light.svg">
    <img src="assets/alien-lang-banner-light.svg" alt="Alien Language: Pure Native S-Expression Compiler" width="440">
  </picture>
</p>

# Alien Language Guide

[Docs Index](README.md) · [Concurrency Guide](concurrency-guide.md) · [API Reference](api-reference.md) · [CLI & Tooling](cli-and-tooling.md) · [Verification & Security](verification-and-security.md) · [Compiler Internals](internals.md)

This guide covers the complete syntax, type system, uniqueness and arena model, module system, hygienic macros, concurrency primitives, and exact runtime semantics of **Alien**. For per-function signatures and capability tags, see the [API & Builtins Reference](api-reference.md).

## Table of Contents

1. [Overview & Core Principles](#overview--core-principles)
   - [Execution & Checking Tradeoff Continuum](#execution--checking-tradeoff-continuum)
2. [Syntax & Reader Rules](#syntax--reader-rules)
   - [Lists & Dotted Pairs](#lists--dotted-pairs)
   - [Vector Literals (`#(...)`)](#vector-literals)
   - [IEEE-754 `f64` Literals](#ieee-754-f64-literals)
   - [Exact `f64` Text Round-Tripping (Ryu & Eisel-Lemire)](#exact-f64-text-round-tripping-ryu--eisel-lemire)
   - [Escaped Symbols (`|...|`)](#escaped-symbols)
   - [One-Reader Parity Across the Toolchain](#one-reader-parity-across-the-toolchain)
3. [Definitions, Bindings & Control Flow](#definitions-bindings--control-flow)
   - [Functions, Local Bindings & Pipelines](#functions-local-bindings--pipelines)
   - [Conditionals, Branching & Non-Local Return (`catch-return`)](#conditionals-branching--non-local-return-catch-return)
   - [Static Binding & Well-Formedness Checks](#static-binding--well-formedness-checks)
4. [Data Types, Generics, `struct`, `data`, and `match`](#data-types-generics-struct-data-and-match)
   - [Optional Gradual & Generic Type Hints](#optional-gradual--generic-type-hints)
   - [Exact Numeric Types (`int`, `num`)](#exact-numeric-types-int-num)
   - [Reading Alien Types: TypeScript, Rust & Lean 4 Mental Translation](#reading-alien-types-typescript-rust--lean-4-mental-translation)
   - [Live Rendered Examples (`alien-render`)](#live-rendered-examples-alien-render)
   - [Parameterized Built-In Containers](#parameterized-built-in-containers)
   - [Fixed-Arity Heterogeneous Tuples (`tuple`)](#fixed-arity-heterogeneous-tuples-tuple)
   - [Nullable Types (`(? T)`) & Flow-Sensitive Narrowing](#nullable-types--t--flow-sensitive-narrowing)
   - [Closed Unions (`or`)](#closed-unions-or)
   - [Singleton Symbol Types (`'ok`) & Exhaustive `case`](#singleton-symbol-types-ok--exhaustive-case)
   - [Statically Checked Multiple Values (`values`) & Typed `bind`/`mv-let`](#statically-checked-multiple-values-values--typed-bindmv-let)
   - [Optional Typed `lambda` Parameters & Return Types](#optional-typed-lambda-parameters--return-types)
   - [Explicit Function-Level Type Parameters](#explicit-function-level-type-parameters)
   - [Statically Checked, Effect-Annotated & Effect-Polymorphic Function Types](#statically-checked-effect-annotated--effect-polymorphic-function-types)
   - [Parameterized Futures (`(future T)`)](#parameterized-futures-future-t)
   - [Typed Actors (`(pid M)`)](#typed-actors-pid-m)
   - [Typed Variadic Rest Parameters (`&rest`)](#typed-variadic-rest-parameters-rest)
   - [Effect-Parameterized `struct`, `data` & `type` (`!e`)](#effect-parameterized-struct-data--type-e)
   - [Length-Indexed Vectors (`(vec T N)`)](#length-indexed-vectors-vec-t-n)
   - [Polymorphic Length Parameters (`(f64-vec N)`)](#polymorphic-length-parameters-f64-vec-n)
   - [Lightweight Traits & Constrained Generics (`trait`, `impl`)](#lightweight-traits--constrained-generics-trait-impl)
   - [Multi-Parameter Traits and `:where` Constraints](#multi-parameter-traits-and-where-constraints)
   - [Associated Types and Projections](#associated-types-and-projections)
   - [Typed Structural Records (`record`)](#typed-structural-records-record)
   - [Renderer and Formatter Mapping (`alien-render`, `alien-fmt`)](#renderer-and-formatter-mapping-alien-render-alien-fmt)
   - [Opt-In Strict Typing (`--strict-types`)](#opt-in-strict-typing---strict-types)
   - [Type Aliases (`type`)](#type-aliases-type)
   - [Refinement Type Aliases (`type` with a binder)](#refinement-type-aliases-type-with-a-binder)
   - [Struct and ADT Field Invariants](#struct-and-adt-field-invariants)
   - [Static Struct Encapsulation](#static-struct-encapsulation)
   - [Immutable Records (`struct`)](#immutable-records-struct)
   - [Algebraic Data Types (`data`) & Exhaustive `match`](#algebraic-data-types-data--exhaustive-match)
   - [Record and Type Patterns](#record-and-type-patterns)
   - [Exhaustive Typed `match`](#exhaustive-typed-match)
   - [`if-some`, `when-some`, `if-match`, `when-match`](#if-some-when-some-if-match-when-match)
   - [Non-Generic `struct`/`data` with Generic, Parameterized, or `fn` Fields](#non-generic-structdata-with-generic-parameterized-or-fn-fields)
   - [Nominal `newtype`](#nominal-newtype)
   - [Generic `do-with` Macro](#generic-do-with-macro)
5. [Affine Uniqueness (`!T`) & Scoped Arenas (`with-arena`)](#affine-uniqueness-t--scoped-arenas-with-arena)
   - [Explicit Affine Unique Types (`!T`)](#explicit-affine-unique-types-t)
   - [Scoped Pure Bump Arenas (`with-arena`)](#scoped-pure-bump-arenas-with-arena)
6. [Modules & Imports](#modules--imports)
7. [Effects & Capabilities](#effects--capabilities)
8. [Error Handling Model (Rust/Erlang 3-Layer Split)](#error-handling-model-rusterlang-3-layer-split)
   - [Why Alien Omits Pervasive Unchecked Exceptions](#why-alien-omits-pervasive-unchecked-exceptions)
   - [Layer 1: Pure Safe Container Lookups & `try-parse-lisp`](#layer-1-pure-safe-container-lookups--try-parse-lisp)
   - [Layer 2: First-Class `Option` / `Result` & Hygienic Propagation](#layer-2-first-class-option--result--hygienic-propagation)
   - [Layer 3: Nestable `!try` Fault Boundaries (`xa-try`) & Actor Supervision](#layer-3-nestable-try-fault-boundaries-xa-try--actor-supervision)
9. [Staged Hygienic Macros (`defmacro`)](#staged-hygienic-macros-defmacro)
   - [Macro Syntax & Native Sandbox Execution](#macro-syntax--native-sandbox-execution)
   - [Hygiene & `var#` Auto-Gensym Rules](#hygiene--var-auto-gensym-rules)
   - [Free Names & Template-Time Qualification](#free-names--template-time-qualification)
   - [Runtime Splicing, Name Clashes & Expansion Budgets](#runtime-splicing-name-clashes--expansion-budgets)
   - [Post-Expansion Pruning & Cross-Unit `.xao` Macros](#post-expansion-pruning--cross-unit-xao-macros)
10. [Pure Concurrency & Actors](#pure-concurrency--actors)
    - [Zero-Capability Pure Fork-Join (`par-let`, `pmap-vec`, `pfold`, `par-run`, `future`)](#zero-capability-pure-fork-join-par-let-pmap-vec-pfold-par-run-future)
    - [Zero-Copy Borrowed `pmap`](#zero-copy-borrowed-pmap)
    - [`catch-return` Barrier in Concurrent Tasks](#catch-return-barrier-in-concurrent-tasks)
    - [Actor Message-Passing Primitives (`!actors`)](#actor-message-passing-primitives-actors)
    - [Fault Tolerance & Supervision (`lib/acr_supervisor.aln`)](#fault-tolerance--supervision-libacr_supervisoraln)
    - [Non-Blocking Socket & File I/O under ACR](#non-blocking-socket--file-io-under-acr)
    - [Futures & Closures in Actor Messages](#futures--closures-in-actor-messages)
    - [Opt-In M:N Green Actors (ACR: `--acr`)](#opt-in-mn-green-actors-acr---acr)
11. [Coding Best Practices](#coding-best-practices)
12. [Detailed Runtime & Parity Semantics](#detailed-runtime--parity-semantics)
    - [Embedded Stdlib Everywhere](#embedded-stdlib-everywhere)
    - [Numeric & Vector Semantics](#numeric--vector-semantics)
    - [Equality (`eq` vs `equal`)](#equality-eq-vs-equal)
    - [Tail Calls](#tail-calls)
    - [Canonical `map-keys` Order](#canonical-map-keys-order)

---

## Overview & Core Principles

Alien compiles pure S-expression ASTs directly across 10 targets spanning x86-64, AArch64, and WebAssembly (`wasm32`): standalone, static, zero-libc Linux ELF64 executables by default, relocatable ELF64 / Apple Silicon Mach-O 64 / Win64 COFF64 objects (with C-ABI FFI), final `.wasm` / WASI modules, strict W^X in-process JIT code, and kernel-checked Lean 4 proofs ([Multi-Target Guide](MULTI-TARGET.md)).

- **Pure S-expression ASTs & 1-token defaults**: Surface forms use short 1-token names (`def`, `def-`, `struct`, `data`, `module`, `import`, `with-arena`, `par-let`, `future`, `recv-match`, `bind`, `map`, `match`, `case`) paired with [12 type-directed polymorphic defaults](api-reference.md#1-1-token-type-directed-polymorphic-operations) (`len`, `at`, `put`, `str`, `sym`, `int`, `cat`, `sub`, `byte`, `get`, `has`, `del`).
- **Strictly immutable**: Alien has no mutable variables, no mutable globals, and no heap write barriers. Persistent collections (32-way HAMT maps, 32-way [`pvec`](api-reference.md#persistent-32-way-vectors-pvec-embedded-stdlib) vectors, flat `#(...)` vectors, packed SIMD vectors, zero-copy slices, and immutable [`bytes-*`](api-reference.md#5-byte-scanners--immutable-binary-operations)) replace mutation, while explicit affine uniqueness (`!T`) and compiler-proven FBIP recover in-place speed safely.
- **Pure by default**: Every `def` and `def-` with no capability annotations is statically pure. Side effects must be declared explicitly and transitively (`!io`, `!fs-ro`, `!fs`, `!net`, `!exec`, `!actors`, `!jit`, `!try`, `!dyn`).
- **Boolean truthiness**: Only `nil` is false; every other value (`t`, `0`, `""`, empty vectors, maps, etc.) is truthy.

### Execution & Checking Tradeoff Continuum

Alien spans the full latency-vs-assurance spectrum in **one language and runtime**, from `--eval-fast` / `--no-typecheck` through default gradual typing and `--strict-types` to `--check-contracts`, `--verify-native`, and Lean 4 proofs, without rewriting code (see [CLI & Tooling](cli-and-tooling.md#execution--checking-tradeoff-continuum) for full `--no-typecheck` and `--strict-types` flag rules):

- **1. Fast scripting / dev loop:**
  - **Mode / Flags:** [`alien-run`](../tools/xa_run.aln) · [`--eval-fast`](cli-and-tooling.md#5-warm-af_unix-compile-daemon---daemon----fast---eval-fast) · [`--jit-aln`](cli-and-tooling.md#execution-flags---run----call----jit-aln) *(optional [`--no-typecheck`](cli-and-tooling.md#--no-typecheck-reference--compatibility))*
  - **Typical Latency:** Warm RPC, in-process JIT, or cached script binary
  - **Checking & Safety:** Optional `--no-typecheck` defers offline static typing; syntax, arity, runtime type/memory guards, `!T` uniqueness & `--caps` stay active
- **2. Warm daemon AOT:**
  - **Mode / Flags:** [`--fast`](cli-and-tooling.md#5-warm-af_unix-compile-daemon---daemon----fast---eval-fast) *(`-O1`/`-O2`, optional [`--no-typecheck`](cli-and-tooling.md#--no-typecheck-reference--compatibility) or [`--strict-types`](cli-and-tooling.md#--strict-types-reference--compatibility))*
  - **Typical Latency:** Warm daemon, no compiler start-up
  - **Checking & Safety:** Full static typing by default (or per-request `--no-typecheck` / `--strict-types`), emitting zero-fork static ELF64
- **3. Default `-O1` AOT:**
  - **Mode / Flags:** `alien --file app.aln`
  - **Typical Latency:** Sub-second cold compile
  - **Checking & Safety:** Full gradual unification typing (`(? T)`, `(tuple ...)`, `(future T)`, `(values ...)`, typed `lambda`/`bind`, effect-polymorphic `(fn ... !e)`, parameterized containers, generic fns/ADTs) + the full AIR optimizer
- **4. Release `-O2` & `--strict-types`:**
  - **Mode / Flags:** `alien --file app.aln -O2 --strict-types`
  - **Typical Latency:** Sub-second cold compile
  - **Checking & Safety:** [`--strict-types`](cli-and-tooling.md#--strict-types-reference--compatibility) requires explicit annotations on all user defs (forbidding implicit/explicit `any` and bare containers); `-O2` adds AST rewrites (CSE, SRA, BCE, inlining), FBIP in-place reuse & known-closure specialization
- **5. Proof-carrying & verified:**
  - **Mode / Flags:** [`--opt`](verification-and-security.md#4-proof-carrying-parallel-e-graph-optimizer---opt--alien-opt) + `--check-contracts` / [`--verify-native`](verification-and-security.md#3-zero-dependency-native-certifying-verifier---verify-native--alien-verify) / [`--verify`](verification-and-security.md#2-mechanized-lean-4-extraction--alien---verify) *(composable with `--strict-types`)*
  - **Typical Latency:** `~4–6 ms` extract + prover
  - **Checking & Safety:** Always statically checked (rejects `--no-typecheck`); E-graph laws + `0 sorry` Lean 4 proofs

Measured compile and run times live in the auto-updated [benchmark tables](benchmarks.md).

---

## Syntax & Reader Rules

Alien source consists of S-expressions separated by ASCII whitespace (space, tab, `\n`, `\r`). Line comments start with `;` and run to `\n`. Strings are double-quoted `"..."` supporting `\n`, `\t`, `\r`, `\"`, `\\` (any other `\x` unescapes to `x`).

### Lists & Dotted Pairs

Parenthesized lists `(a b c)` form proper lists terminated by `nil`. A **bare, unescaped `.`** in the penultimate position forms a dotted pair `(a . b)` (or an improper list `(a b . c)`).

- **Only a bare unescaped `.` token** is the dotted-pair marker.
- The bar-escaped symbol `|.|` and quoted `'.` are ordinary symbol elements:
  ```lisp
  (parse-lisp "(a . b)")     ; => ((a . b))
  (parse-lisp "(a |.| b)")   ; => ((a |.| b))  -- 3-element proper list
  (format-sexp (list 'a (sym ".") 'b))
  ; => "(a |.| b)"           -- reads back unchanged in every reader
  ```
- Dotted-pair syntax is rejected inside `#(...)` vector literals (`Dotted pair syntax not allowed inside vector literal`). Improper lists can be quoted as data, but cannot supply the argument list of a call or `recv-match` form.

### Vector Literals

`#(...)` constructs a flat immutable vector literal.

- `#(...)`, `'#(...)`, and `(quote #(...))` are equivalent and evaluate to a flat vector in every pipeline (AOT, `--jit-aln`, `xa-jit-sandbox`, `--eval-fast`, and daemon compiles).
- Elements are quoted data, never evaluated: `#(a (+ 1 2) 'b)` holds the symbol `a`, the list `(+ 1 2)`, and the list `(quote b)` in every backend (x86-64, AArch64) and `alien-eval`. Build a vector from evaluated expressions with `(vec e1 e2 ...)` or quasiquote (`` `#(a ,x) ``).
- Code passed as data (for example, the output of [`parse-lisp`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15)) carries vector literals as real vectors and is normalized to the same `(__xa_vec_lit ...)` form that the file reader produces.
- Vector literals of any width are supported, on every heap size (`--gc-size 65536` included): a literal wider than 2,048 elements is built in place at startup instead of being staged in the init frame.

```lisp
(def demo-vec ()
  (let ((v #(10 20 30)))
    (list (len v) (at v 1) (equal v '#(10 20 30)))))
; => (3 20 t)
```

### IEEE-754 `f64` Literals

An atom token is parsed as an IEEE-754 binary64 (`f64`) literal **if and only if** the entire token matches:

```text
[+-]? DIGITS ( "." DIGITS )? ( [eE] [+-]? DIGITS )?
```

**and** contains at least a fractional part (`.` followed by digits) or an exponent (`e`/`E` followed by optional sign and digits). Digits are required on **both** sides of `.`. Values are correctly rounded (nearest, ties to even); literals with hundreds of digits are supported.

- **`1.5`, `-0.5`, `+1.25`, `1e5`, `2E-3`, `1.0e+22`, `-0.0`:**
  - **Parsed as:** `f64` literal
  - **Notes:** Constant built once at startup, statically typed `f64`
- **`12`, `-7`, `0`:**
  - **Parsed as:** Exact integer
  - **Notes:** Arbitrary precision
- **`+7`:**
  - **Parsed as:** Symbol `+7`
  - **Notes:** Leading `+` without `.` or `e`/`E` stays a symbol
- **`1.`, `.5`, `-.5`, `1e`, `e5`, `1e+`, `1.5e`, `1.e5`, `1.2.3`, `1/2`, `0x1f`, `a.b`, `.`, `..`, `-`, `+`:**
  - **Parsed as:** Symbol
  - **Notes:** Does not match the `f64` literal grammar
- **`|1.5|`:**
  - **Parsed as:** Symbol `1.5`
  - **Notes:** Use bar-escaping for a symbol whose name looks like a float

Key rules for `f64` literals:

- **Typing & data**: In code, a float literal is built once at startup and statically typed `f64` (so `(f64+ 1.5 x)` and `(+ 1.5 x)` with `x : f64` take the unboxed native `f64` path just like a typed variable). Inside quoted data `'...` and vector literals `#(...)`, it is an `f64` element. `match` patterns compare float literals with `equal`. `(f64 "1.5")` also builds an `f64` from a string.
- **Printing float-like symbols**: [`format-sexp`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15) prints any symbol whose name matches the float literal grammar as `|name|`.
- **No `case` float keys**: Using a float literal as a `case` key (alone or inside a key list) is a **compile error** (`Float literal not allowed as a case key ...`; `alien-eval` raises the same message when it reaches the `case`). Because `eq`/`equal` on floats has edge cases (`0.0 = -0.0`, `NaN != NaN`), compare floats with `f64=` in an `if` or `cond`.
- **Tooling behavior**:
  - `alien-opt` never rewrites `f64` expressions (all arithmetic laws require a proven integer/fixnum operand and constant folding only folds integers), preserves `0.0` vs `-0.0` as distinct, and prints float literals back as literals.
  - `alien-lean` fails closed: a float literal anywhere in a program is a parse error (`not modelled`), and the Lean [`aPrint`](../tools/lean/xa_lean_prelude.aln#L2373) model bars float-like symbols identically to the runtime.
  - `alien-render` emits plain host float literals in Python/JS/TS/Rust/Go/Erlang/C++20/Swift/Kotlin and keeps them verbatim in `compact`.

### Exact `f64` Text Round-Tripping (Ryu & Eisel-Lemire)

[`f64->str`](api-reference.md#native-scalar-f64--256-bit-avx2fma3-f64-vec-24), `str`, `print`, and `format-sexp` print the **shortest decimal** that parses back to the exact same IEEE-754 double (for example `0.1234567891`, `0.30000000000000004`, `5.0e-324`, `1.7976931348623157e+308`), so `(f64= x (f64 (f64->str x)))` holds for every finite `x`.

- **Formatting style**:
  - Positional with at least one fractional digit (`123.5`, `100.0`, `0.0001`) when `1e-4 <= |x| < 1e15`.
  - Scientific `d.ddde+X` / `d.ddde-X` (`1.0e+22`, `1.234e-5`) outside that range.
  - Special values: `-0.0` prints `-0.0`, NaN prints `nan`, infinities print `inf` and `-inf`.
  - `(parse-lisp (format-sexp x))` returns a bit-identical `f64` for every finite `x`. There are no reader literals for `inf`, `-inf`, or `nan` (they print as those names and read back as symbols); construct them with `(f64 "inf")`, `(f64 "-inf")`, and `(f64 "nan")`.
- **Printer implementation ([`rt_ryu`](../src/xa_air_rt_w1_num.aln#L2344))**: Native, allocation-free implementation of Ulf Adams' Ryu using 64×64→128-bit multiplications against 125-bit `5^k` tables rebuilt per use from 26-spaced base entries plus 2-bit corrections. Bounded work, zero bignums (`(f64->str 1.5)` needs ~1 KB of sandbox memory), and identical across `-O1`, `-O2`, GC64K, JIT, sandbox, and `alien-eval`.
- **Parser implementation (`(f64 "...")`)**: Correctly rounded (nearest, ties to even) across three tiers:
  1. Native fast path ([`rt_f64_parse_fast_raw`](../src/xa_air_rt_w1_num.aln#L1464)) for plain spellings of at most 32 bytes with at most 19 significant digits and an exponent of at most 4 digits: one exact rounding when the mantissa is at most `2^53` and `|exponent| <= 22`, otherwise the Eisel-Lemire core ([`rt_el_core`](../src/xa_air_rt_w1_num.aln#L1097), sharing the `5^k` tables).
  2. Full native scanner ([`rt_w1n_f64_parse_general`](../src/xa_air_rt_w1_num.aln#L1586)) for every other spelling (leading whitespace, ignored trailing text, `nan`/`inf`, longer inputs, more than 19 significant digits kept as a sticky tail): the same exact rounding for `<= 15` digits and `|exponent| <= 22`, else Eisel-Lemire.
  3. Exact big-integer fallback ([`rt_f64_parse_exact`](../src/xa_air_rt_w1_num.aln#L1306)) only for rare undecided cases (within 16 units of a 128-bit rounding boundary, exact halfway ties, subnormal results, or a sticky tail that changes the Eisel-Lemire result).

- **Malformed signs & negative zero**: A sign with no digits (`"-"`, `"-x"`, `"-.e5"`) is malformed input and parses as `0.0`. `"-0"`, `"-0.0"`, and `"-1e-400"` parse as `-0.0`.

### Escaped Symbols

Symbols are interned with **ASCII-only case folding** (e.g., `Foo` and `foo` are the same symbol; `|A b|` becomes `a b`).

- **Reading `|...|`**: When `|` appears at the **start** of a token, the reader parses `|...|` as `(sym "...")` using the same escape sequences as string literals (`\n`, `\t`, `\r`, `\"`, `\\`, and `\|`; any other `\x` yields `x`). An unclosed bar raises `Unterminated |symbol|`.
- **Mid-token `|`**: A `|` in the *middle* of a token is an ordinary character (`a|b` reads as the symbol `a|b`, which prints back as `|a\|b|`).
- **Printing & round-tripping**: A symbol prints as its plain name unless that name would not read back as the same symbol, in which case it prints as `|name|` with only `|` and `\` escaped (`\|`, `\\`; every other byte, including newlines, stays raw). Bars are added for:
  - the empty name (`||`),
  - the symbol named `nil` (`|nil|`, distinguishing the symbol from the value `nil`),
  - `.` (`|.|`),
  - names starting with `#`,
  - integer-like names (`|12|`, `|-3|`) and float-like names (`|1.5|`), whereas `-`, `+5`, and `a.b` stay plain,
  - names containing whitespace or any of `( ) ; ' " ` , | \`.
- **`str` vs `format-sexp`**: `(str 'sym)` on a bare symbol returns its raw, unescaped name. Escaping applies to `format-sexp`, `print`, and symbols nested inside compound values (Lean model: [`aPrint`](../tools/lean/xa_lean_prelude.aln#L2373) / [`aSymRepr`](../tools/lean/xa_lean_prelude.aln#L2357)).

### One-Reader Parity Across the Toolchain

Every reader in the Alien ecosystem implements the exact same lexical and grammar rules (`|...|` symbols, bare-`.` dotted pairs, `#(...)` vectors, `f64` literals, and `->>` expansion):

- Native [`rt_parse_lisp`](../src/xa_air_rt_w1_sys_gc_b.aln#L2503) (compiler source files and `--aln-file-arg`)
- Embedded stdlib [`parse-lisp`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15) (runtime `parse-lisp` builtin)
- `alien-eval` (reference interpreter)
- `alien-opt` (E-graph optimizer)
- `alien-render` (code-review & compact renderer)
- `alien-fmt` (source formatter)
- `alien-verify` (native certifying formal verifier)
- `alien-link` (incremental XAO linker & CLI pre-scanner)
- `alien-lean` (agrees on all constructs except float literals, which fail closed as unmodeled)

---

## Definitions, Bindings & Control Flow

### Functions, Local Bindings & Pipelines

- **`(def name (params...) [-> ret] [!caps...] [contracts...] body...)`:** Top-level public function (pure by default). Direct calls of one with `f64` parameters or an `f64` return pass raw `f64` values through a dual entry, while external and first-class calls keep its guarded boxed entry ([AIR §7.2](AIR.md#72-entries-and-representations)).
- **`(def- name (params...) [-> ret] [!caps...] [contracts...] body...)`:** Module-private / internal helper function; enables closed-world guard elision and the unboxed `f64` internal calling convention, plus inter-procedural BCE in `-O2`.
- **`(let ((x e1) (y e2)) body...)`:** Parallel lexical bindings; duplicate names in one `let` are a compile error.
- **`(let* ((x e1) (y e2)) body...)`:** Sequential lexical bindings; rebinding an earlier name in `let*` is legal.
- **`(bind (a b ...) producer body...)`:** Destructure multiple return values produced by `(values v1 v2 ...)`; binders may be bare `a` or typed `(a T)`.
- **`(values v1 v2 ...)`:** Return multiple values (statically checked via `-> (values T1 T2 ...)`, passed in result registers, overflowing into the thread context).
- **`(lambda (params...) [-> RetType] body...)`:** First-class lexical closure; parameters may be bare `x` or typed `(x T)`, with optional `-> RetType`.
- **`(progn e1 e2 ...)`:** Evaluate expressions in sequence and return the last value.
- **`(->> x form1 form2 ...)`:** Tail-preserving hygienic thread-last pipeline (inserts the running value as the last argument of each step).
- **`(map k1 v1 ...)`:** Construct an immutable 32-way HAMT map (`(map)` for empty).

```lisp
(def- stats ((m map) (key str))
  (let (((v vec) (get m key)))
    (values (len m) (at v 0) (at v 1))))

(def summary ((m map))
  (bind (cnt id sq) (stats m "agent-42")
    (->> (list cnt id sq)
         (reverse))))
```

### Conditionals, Branching & Non-Local Return (`catch-return`)

- **`(if test then [else])`**: Evaluates `then` if `test` is non-`nil`, otherwise `else` (or `nil` if omitted). Drives flow-sensitive type narrowing (e.g., `symbolp`/`stringp` checks) and bounds-check elimination (BCE).
- **`(cond (test1 body1...) ... (t default...))`**: Multi-branch conditional evaluated top to bottom. A clause without a body returns its test value, and falling through every clause returns `nil`.
  - **Catch-alls**: `t`, `else`, and `otherwise` are interchangeable catch-all tests. `t` is a catch-all unless a local named `t` is in scope, and `else`/`otherwise` unless bound as a local or a function; a bound name is tested like any other expression. This holds in every backend and `alien-eval` (the `alien-verify` and `alien-lean` subsets accept only an unbound `t` catch-all).
  - **Typed exhaustiveness**: Under a declared return type, a `cond` that reaches a catch-all, or a test on a local whose static type can never be `nil` (such as a shadowed `t` typed `i64`, or a `(? T)` local already narrowed by `(null x)`), has no implicit `nil` fallthrough. A `bool`, `list`, untyped, or unnarrowed `(? T)` final test keeps the fallthrough, which must fit the declared type. Clauses after a never-`nil` local test are still compiled and typechecked, and a test-only clause must fit the declared type with its truthy (non-`nil`) test value.
- **`(and e1 e2 ...)` / `(or e1 e2 ...)`**: Short-circuiting logical connectives returning the deciding value.
- **`(case expr (key1 body1...) ((k2 k3) body2...) (else default...))`**: Multi-way dispatch compiled to **O(1) jump tables** for integers and 3-byte symbols. Keys may be integers, symbols, strings, or lists of keys. Float literals are forbidden as `case` keys (compile error), and duplicate keys or multiple `else` clauses are compile errors.
- **`(catch-return body...)` & `(return-val expr)`**: Structured early exit from an enclosing `catch-return` block.
  - `return-val` unwinds to the dynamically nearest `catch-return` (one in a caller included), so a `catch-return` is typed `any`, and the value its body or a `return-val` hands over must not owe an obligation, such as a function taking a refined newtype (a static error, as at an `any` parameter).
  - Maximum nesting depth is **1,709** levels.
  - Concurrent task bodies (`pmap`, `pmap-vec`, `pfold`, `par-let`, `future`) install a task barrier: calling `return-val` inside a task body cannot escape to an outer `catch-return` and raises `return-val outside catch-return` in every mode. See [`catch-return` Barrier in Concurrent Tasks](#catch-return-barrier-in-concurrent-tasks).

### Static Binding & Well-Formedness Checks

The compiler enforces the following checks statically across every compilation mode (AOT, `--jit-aln`, `xa-jit-sandbox` returning `#(err ...)`, and `--eval-fast`), matching the diagnostics of `alien-eval`:

- **Duplicate parameters**: Duplicate parameter names in `def`, `def-`, or `lambda` (typed or untyped) are compile errors (`Duplicate parameter x in f`).
- **Duplicate bindings**: Duplicate variables in `bind` or within a single `let` are compile errors (`Duplicate binding a in let`). Sequential rebinding in `let*` remains valid.
- **Duplicate `case` keys**: Duplicate keys across clauses or inside key lists (numbers, symbols, strings) are compile errors (`Duplicate case key 1`).
- **Reserved prefixes**:
  - User programs may **not** define `xa-std-*` names (reserved for the embedded stdlib) unless compiling the compiler itself with the complete stdlib.
  - User `def` names starting with `__xam_*` are rejected (reserved for macro expansion).
  - Macro-generated `__mg_<id>_<name>` symbols are reserved (see [Hygiene & `var#` Auto-Gensym Rules](#hygiene--var-auto-gensym-rules)).
- **Malformed special forms**: Malformed shapes such as `(if)`, `(if a)`, `(let)`, `(let ((x 1)))`, `(let ((x 1 2)) x)`, `(quote 1 2)`, `(lambda (x))`, `(cond ())`, `(case ...)` with two `else` clauses, `(bind (a b) e)` without a body, `(match)`, and improper argument lists are compile errors on every path.
- **Malformed parameter, binder and field specs**: `((x))`, `((x i64 . 3))`, `((x i64 pred extra))`, typed `let` binders such as `((x) init)` and field specs with extra elements fail with the same diagnostic whether or not the program uses `module`, `defmacro` or `(type ...)` aliases, in whole-program, XAO (`alien-link`, `--xao-cache`) and `alien-eval` builds: module, macro-prelude and alias expansion keep malformed shapes verbatim for the checks that follow them.

---

## Data Types, Generics, `struct`, `data`, and `match`

### Optional Gradual & Generic Type Hints

Type annotations are optional on `def`/`def-` parameters and return types (`-> T`), `let`/`let*` bindings, `bind`/`mv-let` binders, `lambda` parameters and return types, `struct` fields, and `data` constructor fields. Unannotated positions default to `any` in standard gradual mode, or become compile errors when opt-in `--strict-types` is enabled.

- **Scalars & atoms:** `i64` (alias `fixnum`), `int` (exact, arbitrary precision), `num` (alias `number`, any number), `f64`, `bool`, `str`, `sym`, `pid`, `any`
- **Nullable & closed union types:** `(? T)` (`T | nil`; nested `(? (? T))` collapses to `(? T)`), `(or T1 T2 ...)` (closed union of alternative types)
- **Persistent / boxed collections (bare & parameterized):** `vec` / `(vec T)`, `list` / `(list T)`, `pvec` / `(pvec T)`, `map` / `(map K V)`, `pair` / `(pair A B)`, `slice`
- **Typed structural records:** `(record (:k T) (:k :opt T) [&open [r]])`, unique `(!record ...)` (backed by persistent HAMT maps with static field typing and boundary guards)
- **Fixed-arity heterogeneous tuples:** `(tuple T1 T2 ...)` (erased to `vec` with runtime length-`N` guard)
- **Multiple return values:** `(values T1 T2 ...)` (return-type position; 1-arg `(values T)` unifies with `T`)
- **Parameterized futures & typed actors:** `future` (gradual), `(future T)`, `pid` (gradual), `(pid M)`
- **Packed SIMD vectors:** [`i64-vec`](api-reference.md#packed-i64-vec-7), [`f64-vec`](api-reference.md#native-scalar-f64--256-bit-avx2fma3-f64-vec-24), [`f32-vec`](api-reference.md#packed-8-wide-avx2-f32-vec-10), [`i32-vec`](api-reference.md#packed-8-wide-avx2-i32-vec-9), [`u8-vec`](api-reference.md#packed-32-wide-avx2-u8-vec-11)
- **Length-indexed vectors:** `(vec T N)`, `(f64-vec N)`, `(i64-vec N)`, `(f32-vec N)`, `(i32-vec N)`, `(u8-vec N)` (statically known element count `N`)
- **Effect-parameterized declarations:** `(struct (Name tp ... !e) ...)`, `(data (Name tp ... !e) ...)`, `(type (Name tp ... !e) Target)`, applied as `(Name arg ... !io)`
- **Traits & constrained generics:** `(trait (Name a ...) [:super ...] [(:type Assoc ...)] ...)`, `(impl (Name T1 ...) ...)`, `(impl ((a Trait) ...) (Name P1 ...) ...)`, constrained headers `(def (f (a Trait) ... [:where (Convert a b) (= (Elem c) i64)]) ...)`
- **Affine unique handles:** `!vec`, `(!vec T)`, `!map`, `(!map K V)`, `(!record ...)`, `!i64-vec`, `!f64-vec`, `!f32-vec`, `!i32-vec`, `!u8-vec`
- **Function types (gradual, pure, concrete, effect-poly):** `fn` (gradual), `(fn (A ...) R)` (2-argument, gradual effect), `(fn (A ...) R ())` / `(fn (A ...) R !pure)` (pure), `(fn (A ...) R !io)` / `(fn (A ...) R (!io !fs))` (concrete cap bound), `(fn (A ...) R !e)` (effect-polymorphic)
- **User-defined, generic & alias types:** Any `struct`/`data` name (including parametric `(Option a)`, `(Result ok err)`, `(Box a)`), nominal `(newtype ...)`, and `(type ...)` aliases

Parameters and return types may also carry **inline refinements** `(x i64 (> x 0)) -> (i64 (>= result 0))` alongside block contract clauses (`requires`, `ensures`, `decreases`). Unlike unit tests that check individual example inputs, verified contracts mathematically guarantee an invariant holds for **all valid inputs** (verified in Lean 4 via `alien --verify` or natively via `alien --verify-native`) with zero runtime overhead unless `--check-contracts` is enabled. See [Verification & Security](verification-and-security.md#why-formal-verification-and-why-lean-4) for why this matters and how it works.

**Execution & checking tradeoff continuum**: Static type checking runs on every compilation by default. Dial it down with `--no-typecheck` for exploratory scripting (keeping runtime type guards intact), or dial it up with `--strict-types` to forbid implicit or explicit `any` and unparameterized containers across all user definitions; see [CLI & Tooling](cli-and-tooling.md#execution--checking-tradeoff-continuum) for the full continuum (`alien-run`, `--eval-fast`, `--jit-aln`, `--fast`, `--no-typecheck`, `-O1`/`-O2`, `--strict-types`, `--check-contracts`, `--verify-native`, and `--verify`).

### Exact Numeric Types (`int`, `num`)

Alien has three integer-or-number annotations. They share one runtime representation and differ only in which values they admit:

- **`i64` (alias `fixnum`):**
  - **Admits:** exact integers in `-1152921504606846976 .. 1152921504606846975`
  - **Rejects:** exact integers outside that range, `f64`, non-numbers
- **`int`:**
  - **Admits:** every exact integer: a fixnum **and** an arbitrary-precision BigInt
  - **Rejects:** `f64`, non-numbers
- **`num`:**
  - **Admits:** every number: fixnum, BigInt, or `f64`
  - **Rejects:** non-numbers

```lisp
(def fact ((n int)) -> int
  (if (<= n 1) 1 (* n (fact (- n 1)))))

(def scale ((x num) (k num)) -> num (* x k))

(def total ((xs (list int))) -> int (apply + xs))
```

- **Guards are enforced, not inferred away**: all three checks run unconditionally at run time on both native targets and in `alien-eval`. `i64` tests the 61-bit fixnum range, `int` tests exact integerhood (the [`numberp`](api-reference.md#predicates--equality) builtin, which is `nil` for an `f64`), and `num` tests `numberp` or [`f64p`](api-reference.md#predicates--equality). Only closed-world `def-` guard elision may drop one, and only when every call site provably satisfies it.
- **`int` is exact, not machine-sized**: Alien integer arithmetic promotes to BigInt on overflow instead of wrapping or trapping, so `(fact 30)` produces the exact value and `-> int` accepts it. The same function annotated `-> i64` raises `i64 overflow: value is outside the 61-bit i64 range ...` on the first result that leaves fixnum range. Annotate `i64` when the 61-bit bound is a wanted invariant (indices, lengths, counters, anything feeding `fx*` operations), `int` when the value is a mathematical integer that may grow.
- **`num` is the join of exact and floating point**: `num` is the one annotation that accepts an exact integer and an IEEE-754 `f64`, which is what mixed-arithmetic helpers should declare. It converts nothing: a `num` parameter receives the value exactly as written, and `f64p` / `numberp` still tell the two representations apart inside the body (`numberp` is `nil` for an `f64`, so it narrows a `num` to the exact-integer case). Arithmetic and comparisons need all-exact or all-`f64` operands, so a helper narrows a `num` before computing with it, and either branch of the test narrows: a failed `f64p` leaves an exact integer and a failed `integerp` or `numberp` leaves an `f64`, as in `(if (f64p x) (* x 2.0) (* x 2))`. A nullable `(? num)` local and a `num` member of a closed union such as `(or num str)` narrow the same way.
- **Valid in every type position**: `def`/`def-`/`defun` parameters and `-> T` returns, typed `lambda` parameters and returns, typed `let`/`let*`/`bind`/`mv-let` binders, `struct` fields, `data` variant fields, `(? int)`, closed unions `(or int str)`, containers `(list int)` / `(vec num)` / `(map str int)` / `(pvec int)`, function types `(fn (int) num)`, `(tuple int num)`, `(values int num)`, `(type ...)` aliases, typed `&rest`, and `impl` targets such as `(impl (Ord int) ...)`.
- **Dispatch picks the most specific impl**: with `(impl (Ord i64) ...)`, `(impl (Ord int) ...)` and `(impl (Ord num) ...)` all in scope, a fixnum selects the `i64` impl, a BigInt the `int` impl, and an `f64` the `num` impl. Dropping a narrower impl widens dispatch to the next one that admits the value, and a value no impl admits is rejected exactly like any other missing `impl`.
- **`int` vs `i64` compatibility**: `int` is the arbitrary-precision exact integer and `i64` (alias `fixnum`) is the signed 61-bit tagged fixnum, so every `i64` value is an `int` and widening `i64 -> int` always succeeds. `int` used to be a plain alias of `i64`; its guard now accepts every value the old one did plus BigInts, so existing `int` annotations keep compiling and keep passing. Write `i64` or `fixnum` where the old narrow meaning was intended. An integer literal outside the signed 64-bit range `[-9223372036854775808, 9223372036854775807]` can only be an `int`: it never infers `i64`, so `(sq 1000000000000000000000000)` dispatches to `(impl (Dbl int) ...)` and an `i64` annotation on it is rejected. Narrowing the other way is never free: use [`fixnump`](api-reference.md#predicates--equality) to prove the 61-bit range before any `fx` operation, as in `(if (fixnump x) (fx+ x 1) 0)`.
- **`fixnump` narrows `int` and `num` to `i64`**: `(fixnump x)` is `t` exactly when `x` is an exact integer inside `-1152921504606846976 .. 1152921504606846975`, and `nil` for a wider BigInt, an `f64` and every non-number. In the true branch of a `fixnump` test the compiler, `alien-eval`, `alien-verify` and `alien-lean` all narrow an `int` or `num` value to `i64`, which is what makes the `fx` operators available on it. The false branch, an unrelated boolean guard and a shadowed `fixnump` narrow nothing.
- **Shadowing `num` and `number`**: both are builtin type names, and an explicit user declaration may shadow either cleanly: `(type Num i64)`, `(struct Num ...)`, `(data Num ...)` and `(trait (Num a) ...)` all take the name, and from that point the annotation `num` means the declaration. Neither name may be a trait or generic type PARAMETER, where it would silently capture the builtin: `(trait (Ord num) ...)`, `(def (pick (num Ord)) ...)` and `(impl ((num Show)) ...)` are rejected. A declaration inside a `(module ...)` takes the module-qualified identity as usual.

### Reading Alien Types: TypeScript, Rust & Lean 4 Mental Translation

If you are coming from TypeScript, Rust, or another mainstream typed language, Alien's type syntax follows one uniform rule: **generic type and effect parameters attach directly to the declared name as `(Name tp1 tp2 ... !e)`**, while value parameters (for `def`/`def-`) or fields (for `struct`/`data`) come immediately after. In particular, `(def (swap a b) ((p (pair a b))) -> (pair b a) ...)` is **not** a two-argument untyped function: `(swap a b)` corresponds to `swap<A, B>`, and `((p (pair a b)))` is its single typed value parameter `(p: [A, B])`. Similarly, `(def (option-map a b !e) ...)` declares two type parameters `a`, `b` and one effect variable `!e`.

Use this table as a mental translation (run `build/alien --file app.aln --render ts` or `--render rust` on any Alien file to view it in familiar syntax live):

- **`int`, `num`:**
  - **TypeScript Equivalent (`--render ts`):** `bigint`, `(bigint | number)`
  - **Rust Equivalent (`--render rust`):** `AlienInt` (`i128` alias), `AlienNum` (integer-or-`f64` enum)
  - **Lean 4 Model (`--lean` / `--verify`):** Exact `Int`-valued `AVal`; `num` admits the float case
- **`(vec T)`, `(list T)`, `(pvec T)`:**
  - **TypeScript Equivalent (`--render ts`):** `readonly T[]`
  - **Rust Equivalent (`--render rust`):** `Vec<T>`
  - **Lean 4 Model (`--lean` / `--verify`):** `List AVal` / `AVal` (`pvec` guarded)
- **`(map K V)`, `(pair A B)`:**
  - **TypeScript Equivalent (`--render ts`):** `ReadonlyMap<K, V>`, `[A, B]`
  - **Rust Equivalent (`--render rust`):** `HashMap<K, V>`, `(A, B)`
  - **Lean 4 Model (`--lean` / `--verify`):** Pure finite map / pair in `AVal`
- **`(? T)`:**
  - **TypeScript Equivalent (`--render ts`):** `T | null` (flow-narrowed in `if`/`cond`/`and`/`or`)
  - **Rust Equivalent (`--render rust`):** `Option<T>` (extract with `if let Some(value) = s`)
  - **Lean 4 Model (`--lean` / `--verify`):** Nullable `AVal` (`nil` or guarded `T`)
- **`(or T1 T2 ...)`:**
  - **TypeScript Equivalent (`--render ts`):** `T1 | T2 | ...`
  - **Rust Equivalent (`--render rust`):** `AlienVal<(T1, T2, ...)>`
  - **Lean 4 Model (`--lean` / `--verify`):** Guarded `AVal` disjunction across alternatives
- **`(tuple T1 T2 ...)`:**
  - **TypeScript Equivalent (`--render ts`):** `[T1, T2, ...]`
  - **Rust Equivalent (`--render rust`):** `(T1, T2, ...)` (erased to `vec` of len `N`)
  - **Lean 4 Model (`--lean` / `--verify`):** `AVal.vec` with exact length `N` guard
- **`(values T1 T2 ...)` + `(bind ((a T1) (b T2)) ...)`:**
  - **TypeScript Equivalent (`--render ts`):** `[T1, T2, ...]`, `const [a, b]: [T1, T2] = ...`
  - **Rust Equivalent (`--render rust`):** `(T1, T2, ...)`, `let (a, b): (T1, T2) = ...`
  - **Lean 4 Model (`--lean` / `--verify`):** Direct `bind` destructuring with `AVal` guards
- **`(lambda ((x T1)) -> T2 ...)`:**
  - **TypeScript Equivalent (`--render ts`):** `(x: T1): T2 => { ... }`
  - **Rust Equivalent (`--render rust`):** `|x: T1| -> T2 { ... }`
  - **Lean 4 Model (`--lean` / `--verify`):** Pure closure with `AVal` param/return guards
- **`(future T)` / `(force f)`:**
  - **TypeScript Equivalent (`--render ts`):** `Promise<T>` / `force(f)`
  - **Rust Equivalent (`--render rust`):** `Future<T>` / `force(f)`
  - **Lean 4 Model (`--lean` / `--verify`):** Fail-closed (impure concurrency rejected in pure Lean)
- **`(pid M)`:**
  - **TypeScript Equivalent (`--render ts`):** `Pid<M>`
  - **Rust Equivalent (`--render rust`):** `Pid<M>`
  - **Lean 4 Model (`--lean` / `--verify`):** Fail-closed / unmodelled (pure Lean model has no actors)
- **`&rest (xs (list T))`:**
  - **TypeScript Equivalent (`--render ts`):** `...xs: readonly T[]`
  - **Rust Equivalent (`--render rust`):** `xs: Vec<T>`
  - **Lean 4 Model (`--lean` / `--verify`):** `List AVal` tail argument
- **`(vec T N)`, `(f64-vec N)`:**
  - **TypeScript Equivalent (`--render ts`):** `readonly T[] /* len=N */`, `Float64Array /* len=N */`
  - **Rust Equivalent (`--render rust`):** `[T; N]`, `[f64; N]`
  - **Lean 4 Model (`--lean` / `--verify`):** `List AVal` (the length index is a static fact, not a value)
- **`(struct (Router !e) ...)` applied as `(Router !io)`:**
  - **TypeScript Equivalent (`--render ts`):** `interface Router { ... }`, used as `Router`
  - **Rust Equivalent (`--render rust`):** `struct Router { ... }`, used as `Router`
  - **Lean 4 Model (`--lean` / `--verify`):** Effect argument erased (it has no value representation)
- **`(def (swap a b) ((p (pair a b))) -> (pair b a) ...)`:**
  - **TypeScript Equivalent (`--render ts`):** `function swap<A, B>(p: [A, B]): [B, A]`
  - **Rust Equivalent (`--render rust`):** `fn swap<A, B>(p: (A, B)) -> (B, A)`
  - **Lean 4 Model (`--lean` / `--verify`):** Polymorphic extracted `def` over `AVal`
- **`(trait (Ord a) ...)`, `(impl (Ord i64) ...)`, `(def (max-of (a Ord)) ...)`:**
  - **TypeScript Equivalent (`--render ts`):** `export interface Ord<A = unknown>`, `const Ord_i64: Ord<bigint>`, `function maxOf<A extends Ord>(...)`
  - **Rust Equivalent (`--render rust`):** `pub trait Ord { ... }`, `impl Ord for i64 { ... }`, `pub fn max_of<A: Ord + Clone>(...)`
  - **Lean 4 Model (`--lean` / `--verify`):** Monomorphized concrete instances extracted directly (no dictionaries)
- **`(trait (Ord a) :super (Eq a) ...)`:**
  - **TypeScript Equivalent (`--render ts`):** `interface Ord<A> extends Eq<A>`
  - **Rust Equivalent (`--render rust`):** `pub trait Ord: Eq`
  - **Lean 4 Model (`--lean` / `--verify`):** Structural: the supertrait's own instances are extracted
- **`(def m ...)` default inside a `trait`:**
  - **TypeScript Equivalent (`--render ts`):** `export const OrdDefaults = { ... }`
  - **Rust Equivalent (`--render rust`):** Default method body inside the `trait`
  - **Lean 4 Model (`--lean` / `--verify`):** Verified once per instantiation that inherits it
- **`(impl ((a Ord)) (Ord (list a)) ...)`:**
  - **TypeScript Equivalent (`--render ts`):** generic factory `<A extends Ord>(): Ord<readonly A[]>`
  - **Rust Equivalent (`--render rust`):** `impl<A: Ord + Clone> Ord for Vec<A>`
  - **Lean 4 Model (`--lean` / `--verify`):** One theorem per element instantiation
- **`(fn (A B) R)` / `(fn (A) R !pure)` / `(fn (A) R !io)`:**
  - **TypeScript Equivalent (`--render ts`):** `(a0: A, a1: B) => R` (`/** @caps ... */`)
  - **Rust Equivalent (`--render rust`):** `impl Fn(A, B) -> R` (`// !caps: ...`)
  - **Lean 4 Model (`--lean` / `--verify`):** Pure `fn` admitted; concrete impure `fn` fail-closed
- **`(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) !e ...)`:**
  - **TypeScript Equivalent (`--render ts`):** `/** @caps !e */ function optionMap<A, B>(o: Option<A>, f: ((a0: A) => B)): Option<B>`
  - **Rust Equivalent (`--render rust`):** `// !caps: !e fn option_map<A, B>(o: Option<A>, f: impl Fn(A) -> B) -> Option<B>`
  - **Lean 4 Model (`--lean` / `--verify`):** Pure instantiation (`!e = ()`) validated cleanly
- **`(type (Table v) (map str v))`:**
  - **TypeScript Equivalent (`--render ts`):** `type Table<V> = ReadonlyMap<string, V>`
  - **Rust Equivalent (`--render rust`):** `type Table<V> = HashMap<String, V>;`
  - **Lean 4 Model (`--lean` / `--verify`):** Expanded capture-avoidingly before extraction
- **`(struct (Box a) (val a))`:**
  - **TypeScript Equivalent (`--render ts`):** `interface Box<A> { readonly val: A }`
  - **Rust Equivalent (`--render rust`):** `struct Box<A> { pub val: A }`
  - **Lean 4 Model (`--lean` / `--verify`):** `structure Box (a : Type) where val : a`
- **`(data (Option a) (None) (Some (val a)))`:**
  - **TypeScript Equivalent (`--render ts`):** `type Option<A> = { tag: "None" } | { tag: "Some"; val: A }`
  - **Rust Equivalent (`--render rust`):** `enum Option<A> { None, Some(A) }`
  - **Lean 4 Model (`--lean` / `--verify`):** `inductive OptionVal (a : Type)`
- **`(newtype UserId i64)`:**
  - **TypeScript Equivalent (`--render ts`):** Branded wrapper (TS is structural)
  - **Rust Equivalent (`--render rust`):** `struct UserId(i64);` (nominal, unboxed 64-bit)
  - **Lean 4 Model (`--lean` / `--verify`):** Single-field nominal `structure`
- **`(!vec T)`, `(!map K V)`:**
  - **TypeScript Equivalent (`--render ts`):** `/** @unique ... */ readonly T[]`
  - **Rust Equivalent (`--render rust`):** Move-only `mut v: Vec<T>` (vs `&Vec<T>` borrows)
  - **Lean 4 Model (`--lean` / `--verify`):** Pure value semantics (uniqueness is representation-only)
- **`(x i64 (> x 0)) -> (i64 (>= result 0))`:**
  - **TypeScript Equivalent (`--render ts`):** Runtime guards (`if (!(x > 0)) throw ...`)
  - **Rust Equivalent (`--render rust`):** `debug_assert!(x > 0)` / `debug_assert!(result >= 0)`
  - **Lean 4 Model (`--lean` / `--verify`):** Proved propositions (`(_h_req : x > 0) ... result >= 0`)

Note that `alien-render --lang ts` uses `bigint` for Alien integers and `number` for `f64`. This representation does not widen a compiled Alien `i64` guard: guarded `i64` values must fit a signed 61-bit fixnum. Annotate a genuinely arbitrary-precision payload `int` (or leave it gradual) rather than adding an `i64` annotation that would reject it.

### Live Rendered Examples (`alien-render`)

The following single `.aln` module exercises `(? T)`, `(tuple ...)`, `(future T)`, `(values ...)`, typed `lambda`/`bind`, and effect-polymorphic `(def (option-map a b !e) ... !e)`, compiles and runs cleanly under `--strict-types` (`37`), and renders directly to TypeScript and Rust:

```lisp
(data (Option a)
  (None)
  (Some (val a)))

;; Effect-polymorphic map over Option (pure or effectful without !dyn).
(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) !e
  (match o
    (None (None))
    ((Some v) (Some (f v)))))

;; Statically checked multiple return values.
(def divmod ((a i64) (b i64)) -> (values i64 i64)
  (values (/ a b) (mod a b)))

;; Nullable return (? T) with flow-sensitive narrowing.
(def find-label ((id i64)) -> (? str)
  (if (> id 0) "ok" nil))

(def label-len ((s (? str))) -> i64
  (if (not (null s)) (string-length s) 0))

;; Fixed-arity heterogeneous tuple + parameterized (future T).
(def build-summary ((n i64)) -> (tuple i64 str (future i64))
  (vec n "sum" (future (+ n 10))))

(def main () -> i64
  (bind ((q i64) (r i64)) (divmod 23 5)
    (let* ((dbl (lambda ((x i64)) -> i64 (* x 2)))
           (mapped (option-map (Some q) dbl))
           (v (match mapped (None 0) ((Some n) n)))
           (rec (build-summary (+ v r)))
           (fut (at rec -1)))
      (+ (at rec 0)
         (+ (string-length (at rec 1))
            (+ (force fut) (label-len (find-label 1))))))))
```

```bash
build/alien --file t7_showcase.aln --strict-types --run main
# => 37
```

`alien-render` produces source views for code review, not interchangeable runnable programs. To inspect the live views, run:

```bash
build/alien-render --file t7_showcase.aln --lang ts
build/alien-render --file t7_showcase.aln --lang rust
```

These runnable translations implement the same example without relying on renderer helper functions. Neither TypeScript nor Rust checks Alien's callback capability sets.

**TypeScript** (save as `t7_showcase.mts` and run `node t7_showcase.mts` with Node.js 24):

```ts
type Option<A> = { tag: "None" } | { tag: "Some"; val: A };

function optionMap<A, B>(o: Option<A>, f: (x: A) => B): Option<B> {
  return o.tag === "Some" ? { tag: "Some", val: f(o.val) } : o;
}

function divmod(a: bigint, b: bigint): [bigint, bigint] {
  return [a / b, a % b];
}

function findLabel(id: bigint): string | null {
  return id > 0n ? "ok" : null;
}

function labelLen(s: string | null): bigint {
  return s === null ? 0n : BigInt(new TextEncoder().encode(s).length);
}

function buildSummary(n: bigint): [bigint, string, Promise<bigint>] {
  return [n, "sum", Promise.resolve().then(() => n + 10n)];
}

const [q, r] = divmod(23n, 5n);
const mapped = optionMap({ tag: "Some", val: q }, (x: bigint): bigint => x * 2n);
const [n, label, future] = buildSummary((mapped.tag === "Some" ? mapped.val : 0n) + r);
console.log(String(n + labelLen(label) + (await future) + labelLen(findLabel(1n))));
// 37
```

**Rust** (save as `t7_showcase.rs`, then compile with `rustc t7_showcase.rs` and run `./t7_showcase`):

```rust
use std::thread::{self, JoinHandle};

fn divmod(a: i64, b: i64) -> (i64, i64) {
    (a / b, a % b)
}

fn find_label(id: i64) -> Option<&'static str> {
    if id > 0 { Some("ok") } else { None }
}

fn label_len(s: Option<&str>) -> i64 {
    s.map_or(0, |text| text.len() as i64)
}

fn build_summary(n: i64) -> (i64, &'static str, JoinHandle<i64>) {
    (n, "sum", thread::spawn(move || n + 10))
}

fn main() {
    let (q, r) = divmod(23, 5);
    let mapped = Some(q).map(|x: i64| -> i64 { x * 2 });
    let (n, label, future) = build_summary(mapped.unwrap_or(0) + r);
    println!("{}", n + label_len(Some(label)) + future.join().unwrap() + label_len(find_label(1)));
}
```

`--lean` does not extract this full showcase: the pure verification model does not model futures or calls through function parameters via `(f x)`. The tuple and nullable examples below can be extracted separately.

### Parameterized Built-In Containers

Built-in containers support static type parameters:

```text
(vec T)    (list T)    (pvec T)    (map K V)    (pair A B)    (!vec T)    (!map K V)
```

- **Zero-cost erased runtime representation**: Container element, key, and value types are checked and unified purely statically at compile time with **zero O(N) runtime element scans**. Packed SIMD types (`i64-vec`, `f64-vec`, `f32-vec`, `i32-vec`, `u8-vec`) remain the unboxed representation for numeric arrays.
- **Gradual interop & heterogeneous literals**: Every parameterized container interoperates gradually with its bare counterpart (`vec`, `list`, `pvec`, `map`, `pair`, `!vec`, `!map`, whose type arguments default to `any`) and with `any`. Statically known heterogeneous literals such as `#(1 "a")` or `'(1 "a")` are accepted at `vec`, `list`, or `any` positions and statically rejected against concrete homogeneous types such as `(vec i64)` or `(list i64)`. Constant-index reads (`vec-ref`, `at`, `elt`) on a direct heterogeneous `(vec ...)` literal preserve that slot's static element type rather than erasing to `any`: under `--strict-types` this enforces concrete and generic slot types alike, while in default gradual mode it prevents rigid generic type parameters and typed `(pid M)` handles from erasing while leaving concrete non-generic mismatches to runtime guards. When intentional gradual erasure is needed after a runtime predicate check (for example in a raw-JSON or dynamic-wire adapter), bind a non-constant index such as `(let ((k 1)) (vec-ref (vec 0 x) k))` so the read types to bare `any`.
- **First-class `pvec` type**: `pvec` and `(pvec T)` are distinct from `vec` and `(vec T)`. Runtime parameter/return guards check for the 5-element `'__pvec` tag, and flat-vector operations (`vec-ref`, `at`, `vec-set`, `put`) are statically rejected on `(pvec T)`; use [`pvec-ref`](api-reference.md#persistent-32-way-vectors-pvec-embedded-stdlib), `pvec-set`, `pvec-push`, `pvec-len`, and [`pvec-get-or`](api-reference.md#safe-container-lookups--pure-parse-embedded-stdlib-6) instead.
- **Top-level-only uniqueness `!`**: Uniqueness annotations are permitted only on the outermost container type (`(!vec T)`, `(!map K V)`). Nested `!` types such as `(!vec (!map str i64))` or `(vec !vec)` are a compile error (`Type error: uniqueness annotation ! is only allowed at top level`).

```lisp
(def sum-vec ((v (vec i64))) -> i64
  (+ (vec-ref v 0) (at v 1)))

(def bump-first ((v (!vec i64))) -> (!vec i64)
  (let ((x (vec-get-or v 0 0)))
    (vec-set v 0 (+ x 1))))
```

TypeScript rendering (`--render ts`, with Rust move-ownership equivalent for `!vec`):

```ts
export function sumVec(v: readonly bigint[]): bigint {
  return (al_vec_ref(v, 0n) + al_at(v, 1n));
}

/** @unique v: (!vec i64), -> (!vec i64) */
// In Rust (which expresses affine ownership natively):
//   pub fn bump_first(mut v: Vec<i64>) -> Vec<i64> { ... }
export function bumpFirst(v: readonly bigint[]): readonly bigint[] {
  const x = al_vec_get_or(v, 0n, 0n);
  return vecSet(v, 0n, (x + 1n));
}
```

### Fixed-Arity Heterogeneous Tuples (`tuple`)

`(tuple T1 T2 ...)` types a fixed-arity heterogeneous vector of exact length `N` (`N >= 1`; bare `tuple`, empty `(tuple)`, and nested `!` uniqueness annotations are rejected statically).

- **Erased runtime representation with length-`N` guard**: At runtime, `(tuple T1 T2 ...)` is erased to an ordinary flat `vec` and guarded on both compiled targets (x86-64 and AArch64) and in `alien-eval` by a `tup:N` runtime check (`vecp` plus `vec-len == N`), with zero O(N) element scans.
- **Exact positional construction**: `(vec e1 e2 ...)` and `#(e1 e2 ...)` check each slot against `T1`, `T2`, ... and reject length mismatches or dynamic non-tuple vectors where a concrete `(tuple ...)` is expected.
- **Constant-index typing & compile-time bounds rejection**: Indexing a `(tuple T1 ... TN)` with an integer constant `k` (including negative indices such as `-1` for the last slot) types `(vec-ref t k)` and `(at t k)` precisely as `Tk`, rejects out-of-bounds constant indices (`k < -N` or `k >= N`) at compile time, types `(vec-get-or t k default)` to exactly `Tk` when in-bounds (or `default`'s type when statically out of bounds), and checks `(vec-set t k val)` / `(put t k val)` against `Tk` while preserving the tuple type. An in-bounds `vec-get-or` never returns its default (the length is exactly `N`), so a `nil` default still types to `Tk` (not `(? Tk)`), but any other default must be compatible with `Tk`: `(vec-get-or t 0 "wrong")` on an `i64` slot is a type error.
- **Gradual & homogeneous `vec` interop**: A homogeneous `(tuple T T ...)` passes cleanly into `(vec T)`, and any `(tuple ...)` passes into bare `vec` (for example `(vec-len r)`).

```lisp
(def make-record () -> (tuple i64 str bool)
  (vec 40 "ok" t))

(def demo-tuple () -> (list i64)
  (let* ((r (make-record))
         (r2 (vec-set r 0 42)))
    (list (vec-ref r2 0)
          (string-length (at r2 1))
          (if (at r2 -1) 1 0)
          (vec-get-or r2 9 99))))
; => (42 2 1 99)
```

### Nullable Types (`(? T)`) & Flow-Sensitive Narrowing

`(? T)` represents a nullable value (`T | nil`). Nested nullables `(? (? T))` automatically collapse to `(? T)` (including through `(type ...)` aliases). Bare `?` and nested `!` unique annotations inside `(? ...)` are rejected statically.

- **Subtyping & null safety**: Passing a value of type `T` or `nil` where `(? T)` is expected succeeds. Passing a `(? T)` where non-nullable `T` is expected is a static type error until the variable is narrowed.
- **Flow-sensitive narrowing**: The typechecker narrows local variables across `if`, `cond`, `and`, and `or` branches based on:
  - `(null x)` and `(not (null x))` (narrowing `(? T)` to `nil` in one branch and `T` in the other),
  - bare truthy/falsy tests `x` (such as `(if x ...)` or `(or s "fallback")`, narrowing `(? T)` to `T` when truthy and `nil` when falsy),
  - unshadowed built-in type predicates: `stringp`, `f64p`, `numberp`, `symbolp`, `vecp`, `pvecp`, `mapp`, `pairp`, `pidp`, `functionp`, `futurep`, `slicep`, packed vector predicates (`i64-vecp`, `f64-vecp`, `f32-vecp`, `i32-vecp`, `u8-vecp`), and unmodified compiler-generated `<struct>-p` / `<data>-p` predicates (redefining a predicate disables narrowing for it). `numberp` is `nil` for an `f64` at runtime, so it narrows `(? i64)` but never `(? f64)`; test floats with `f64p`.
- **Runtime `opt:*` guards**: Compiled parameter and return guards accept `nil` and validate non-`nil` values against `T` consistently on x86-64, on AArch64, and in `alien-eval`.

```lisp
(def find-name ((id i64)) -> (? str)
  (if (= id 1) "alice" nil))

(def or-default ((s (? str))) -> str
  (or s "fallback"))

(def name-len ((s (? str))) -> i64
  (cond
    ((null s) 0)
    ((and s (> (string-length s) 3)) (string-length s))
    (t (string-length s))))

(def demo-nullable () -> (list i64)
  (list (name-len (find-name 1))
        (name-len (find-name 2))
        (string-length (or-default nil))))
; => (5 0 8)
```

### Closed Unions (`or`)

`(or T1 T2 ...)` in type position declares a closed set of alternative types, for example `(type IntOrStr (or i64 str))` or `(def classify ((x (or i64 str))) -> str ...)`.

- **Tagged runtime guards**: Membership is enforced at parameter and return boundaries by a tagged runtime guard over the union's alternatives.
- **Flow-sensitive narrowing**: Narrowing works like `(? T)` narrowing in `if`, `cond`, `and`, and `or` branches via unshadowed type predicates (`numberp`, `stringp`, `f64p`, `symbolp`, `pidp`, `<struct>-p`, `<data>-p`, and other built-in predicates), refining the binding to the matching alternative in the true branch and excluding it in the false branch.
- **`match` narrowing**: In a `match` arm whose pattern names an ADT variant, a closed-union or nullable scrutinee such as `(or (Opt i64) str)` or `(? Shape)` narrows to that ADT member, so the arm's binders get the variant's field types. A union that also holds a plain vector or tuple is not narrowed (such a value may carry the variant tag in slot 0), and its binders stay unchecked. A union that also holds a `pvec` is rejected by the variant test's flat-vector reads (`vec-len` and `vec-ref` do not accept a `pvec`), so narrow it away with `pvecp` before the `match`.
- **Nullable members**: A `nil` member makes the union nullable, so `(or nil T ...)` is exactly `(? (or T ...))` and `(or nil T)` is `(? T)`. A union of nothing but `nil`, such as `(or nil nil)`, is rejected.
- **Heterogeneous literals**: A `(list ...)`, `(vec ...)`, quoted list or `#(...)` literal whose elements are all union members fits `(list (or ...))` or `(vec (or ...))` where it is returned, passed as an argument (to a named function, through `funcall`, or to a local function or lambda), or bound by a typed `let`. A typed `bind`/`mv-let` slot does not apply this rule, and a variable bound to such a literal by an untyped `let` keeps the plain heterogeneous type, so bind it with a typed `let`.
- **Container arguments & per-position variance**: A union or subtype inside a parameterized container follows per-position variance. Builtin `(list T)`, `(vec T)`, `(pvec T)`, and the value position of `(map K V)` are covariant (`(list i64)` passes as `(list (or i64 str))`, `(map str i64)` as `(map str (or i64 str))`); `(pid M)` is strictly invariant; and `(map K V)` keys, `pair`, `tuple`, and `future` keep closed unions invariant (`(map i64 V)` never passes as `(map (or i64 str) V)`). Generic `struct` and `data` declarations infer each parameter's variance (covariant, contravariant, or invariant) from its field uses via a cycle-safe fixpoint: covariant parameters widen into closed unions and `(? T)`, contravariant parameters (used only in function-parameter positions) narrow instead of widening, and invariant parameters (used in `(pid ...)`, mutable containers, or both covariant and contravariant positions, including polarity-flipping cycles) require exact matches and split differing branch joins into closed unions `(or (S A) (S B))` (1-argument generic accessors and functions distribute over such unions, returning `(or ...)`). In effect-polymorphic calls, invariant and contravariant type-argument positions (and function parameter positions) require exact effect equality so one `!e` never unifies differing effect instantiations. Gradual `any` is consistent with an effect-free union in both directions, exactly as with a single type: `(pair sym (or i64 str))` passes as `(pair sym any)` and `(list (or i64 str))` as `(list any)`. A union holding a function type (including bare `fn`), an effect argument, a type variable, or a `struct`/`data` type whose fields transitively reach one keeps the guard against `any`, independent of member order, so an effect cannot be relabeled through an untyped container slot.

### Singleton Symbol Types (`'ok`) & Exhaustive `case`

A quoted symbol in type position is a **singleton type**: `'ok` is inhabited by the symbol `ok` and by nothing else. `(or 'get 'post 'put 'delete)` is the closed union of four such singletons, which is how Alien spells a string-free enumeration without declaring a `data` type.

```lisp
(type Method (or 'get 'post 'put 'delete))

(def idempotent ((m Method)) -> bool
  (case m
    ((get) t)
    ((put) t)
    ((post) nil)
    ((delete) t)))

(struct Request (method Method) (path str))

(def ack () -> 'ok 'ok)
```

- **Every type position**: a singleton (or a union of them) is legal wherever a type is, including `def`/`def-`/`defun`/`defun-local` parameters and `-> R`, typed `lambda` and `bind` binders, `struct` fields, `data` variant fields, a `type` alias target, and nested inside `(? 'ok)`, `(list (or 'a 'b))`, `(vec T)`, `(pvec T)`, `(map K V)`, `(tuple ...)`, `(future T)`, `(fn (A ...) R)` and `(values ...)`.
- **Verification coverage**: `alien-verify` and `alien-lean` prove membership only where the singleton or closed union is written **directly** as a parameter type, as a return type, or as a `struct` / `data` field type (which the generated accessor then carries into a proof). A singleton nested inside a container, as in `(? 'ok)`, `(list (or 'a 'b))` or `(map str 'ok)`, offers no boundary at which the membership fact could be discharged, so both tools **fail closed** on that definition (`Invalid type in f: (? 'ok)`, `invalid type annotation in defun f`) instead of verifying it vacuously. Compilation, the runtime guard and the type checker accept the nested spelling exactly as the bullet above describes; only the two proof tools decline it.
- **Runtime guard**: membership is the symbol-equality test `(and (symbolp x) (eq x 'ok))`, applied at exactly the parameter, return, struct-field and accessor boundaries where every other type guard is applied. Symbols are interned, so `eq` is the right comparison and the test is O(1).
- **Case-insensitive, like every symbol**: `'OK` and `'ok` name the same singleton, since the reader downcases symbols.
- **Subtyping**: `'get <: (or 'get 'post) <: sym`. A singleton widens into any union that lists it and into `sym`; `sym` never narrows back to a singleton, and a union never narrows to one of its members without a test.
- **Mixed unions**: members may be mixed, as in `(or 'ok str)`, and all the [closed union](#closed-unions-or) rules (flow-sensitive narrowing, nullable `nil` members, per-position variance) apply unchanged.
- **Only plain symbols**: `'nil` and `'t` are rejected, because `nil` and `bool` already name those values, and so are `'(a b)`, `'"s"` and `'3`.
- **Exhaustive `case`**: `case` clause keys are unevaluated datums, so a singleton union is dispatched with **bare symbol keys**, `((get) t)` and the multi-key `((get post) t)`, never the quoted `(('get) t)`, which would compare against the two-element list `(quote get)` and match nothing. A quoted key on a singleton-union scrutinee is rejected with a diagnostic naming the bare spelling. When a `case` scrutinee's static type is a singleton or a union of nothing but singletons, the arms are checked against the union:
  - a key that is not a member is rejected as unreachable, so the typo `((geet) 1)` fails instead of silently never matching;
  - a key repeated across arms (or inside one arm's key list) is rejected as a duplicate;
  - with no `t` or `else` arm, the keys must cover every member, and a missing member is rejected.

  A `t` or `else` arm satisfies coverage and is never reported as redundant, so a catch-all stays a legal way to write a partial dispatch. Coverage checking applies only to a **closed** union of nothing but singletons: a mixed union such as `(or 'ok str)`, and a plain `sym`, still need a `t` or `else` arm.

  A `case` with a `t` or `else` arm is an **open dispatch** for inferred closed symbol types. The checker distinguishes **declared** closed unions (`("or" ms)`) from **inferred** branch joins and narrowed unions (`("or" ms 'inf)`): a declared closed union of two or more members keeps the unreachable-arm typo check under a catch-all everywhere (`def` parameters, typed `let`/`let*`, typed `lambda`, typed `bind`/`mv-let`, container elements such as `(list (or 'get 'post))`, generic calls such as `(id m)`, narrowed `(? (or 'get 'post))`, and `struct` or `data` fields read through an accessor or bound by a `match` pattern, including a generic ADT field instantiated by a typed scrutinee parameter such as `(r (Result (or 'get 'post) str))`), while inferred branch joins `(if c 'get 'post)`, narrowed unions, and lone singletons stay open under a catch-all so macro-generated dispatch tables and narrowed scrutinees compile cleanly. Quoted keys (`'get`, `'nil`) and repeated keys are rejected with or without a catch-all, and without one full coverage is enforced everywhere. False-branch singleton narrowing subtracts the tested symbol on `(eq x 'get)`, `(eq 'get x)`, `(equal x 'get)`, `(not (eq x 'get))`, and `cond` chains (narrowing `(or 'get 'post 'put)` to `(or 'post 'put)`, and to `'post` when one member remains), so an inner `case` covering the remaining members is recognized as exhaustive across the compiler, `alien-eval`, `alien-verify`, and `alien-lean`.

### Statically Checked Multiple Values (`values`) & Typed `bind`/`mv-let`

Functions returning multiple values can declare `-> (values T1 T2 ...)`, and callers can optionally annotate binders in `(bind ...)` (or `(mv-let ...)`):

- **Exact slot-count & element-wise checking**: Every `(values e1 e2 ...)` return path is checked slot-by-slot against `-> (values T1 T2 ...)`, and mismatched arities across `if`/`cond` branches or between a producer and `(bind ((a T1) (b T2)) producer body...)` are static type errors.
- **Single-value unification & mixed binders**: 1-argument `(values T)` unifies with `T`. `bind` accepts mixed bare and typed binders such as `(bind ((v i64) lbl) (pick-pair t) ...)`.
- **Zero-argument `(values)`**: `(values)` produces `nil` (typed `nil`), so it cannot satisfy a non-nullable return such as `-> i64`.
- **No runtime return guard on `def -> (values ...)`**: A `def` declared `-> (values ...)` is checked statically, but unlike a single-value `-> T` it emits no runtime return guard. [`alien-verify`](verification-and-security.md#architecture--checks) therefore rejects returning unvalidated values, such as container elements, in its non-`bool` slots, even in a function with no contracts. A typed `lambda` with an explicit `-> (values ...)` does guard every slot.
- **No `!` uniqueness on `bind` binders**: Affine unique `!` annotations are rejected in `bind`/`mv-let` binder positions.

```lisp
(def divmod ((a i64) (b i64)) -> (values i64 i64)
  (values (/ a b) (mod a b)))

(def (swap-vals a b) ((x a) (y b)) -> (values b a)
  (values y x))

(def demo-values () -> i64
  (bind ((q i64) (r i64)) (divmod 23 5)
    (bind ((s str) (n i64)) (swap-vals q "ok")
      (+ (+ q r) (+ n (string-length s))))))
; => 13
```

### Optional Typed `lambda` Parameters & Return Types

Closures accept optional per-parameter type annotations and an optional `-> RetType` annotation:

```text
(lambda ((x T1) (y T2)) -> RetType body...)
(lambda ((x T1) y) body...)
```

- **Static checking & variance**: Typed lambdas check parameter types contravariantly and return types covariantly against expected `(fn ...)` types, and support `-> (values ...)` multi-value returns.
- **Shadow-proof runtime guards**: Parameter and return annotations on `lambda` emit inline shadow-proof runtime checks (calling unshadowable `__xa_b_*` internal predicates) on both compiled targets and in `alien-eval`, so even dynamic callers (`(funcall f "bad")`) or local shadowing of `numberp`/`error` cannot bypass a lambda's contract.
- **Unannotated means unguarded**: An unannotated parameter, or a missing `-> RetType`, emits no runtime check, even when the lambda is passed where an `(fn (A ...) R)` is expected. [`alien-verify`](verification-and-security.md#architecture--checks) therefore treats such a parameter as unvalidated and rejects returning an unvalidated value from a lambda without `-> RetType`; annotate both to make the lambda verifiable.
- **No `!` uniqueness on `lambda`**: Affine unique `!` annotations are rejected on `lambda` parameters and returns to preserve closure FBIP soundness.

```lisp
(def apply-i64 ((f (fn (i64) i64)) (x i64)) -> i64
  (f x))

(def demo-lambda () -> i64
  (let ((add1 (lambda ((x i64)) -> i64 (+ x 1)))
        (mk-mv (lambda ((x i64) (s str)) -> (values i64 str)
                 (values (+ x 10) s))))
    (bind ((n i64) (lbl str)) (mk-mv (apply-i64 add1 4) "ok")
      (+ n (string-length lbl)))))
; => 17
```

### Explicit Function-Level Type Parameters

`def`, `def-`, `defun`, and `defun-local` accept explicit function-level type parameters (and effect parameters `!e`) by writing the header name as `(name tp1 tp2 ... [!e])` (just like `name<Tp1, Tp2, ...>` in TypeScript or Rust, followed by the value parameter list):

```lisp
(def (id a) ((x a)) -> a x)

(def (swap a b) ((p (pair a b))) -> (pair b a)
  (cons (cdr p) (car p)))

(def- (const-fn a b) ((x a) (y b)) -> a x)
```

TypeScript rendering (`--render ts`):

```ts
export function id<A>(x: A): A {
  return x;
}

export function swap<A, B>(p: [A, B]): [B, A] {
  return cons(tail(p), head(p));
}

// local (def-)
function constFn<A, B>(x: A, y: B): A {
  return x;
}
```

- **Strict function scoping**: Inside the function body, each declared type parameter behaves as a **rigid skolem** (for example, `(def (bad a b) ((x a)) -> b x)` is a compile error: `return expected b, got a`), and declared type parameters never leak into sibling definitions.
- **Call-site instantiation**: Every call site instantiates each type parameter with fresh unification variables, so `(id 41)` and `(id "ok")` unify independently to `i64` and `str`.
- **Full toolchain parity**: Supported across modules, exports, `XIF1` cross-unit interfaces, the Stage-0 VM, and every standalone tool (`alien-eval`, `alien-opt`, `alien-verify`, `alien-lean`, `alien-render`, `alien-fmt`).
- **Implicit `struct`/`data` parameters**: a generic `struct` or `data` header parameter (`a` of `(struct (Box a) ((v a)))`) is also a type variable in a signature that has no header of its own, so `(def unbox ((b (Box a))) -> a (Box-v b))` is generic. A struct, ADT or newtype declared with no type parameters keeps its name, though: next to `(struct (Bx foo) ...)`, the constructor, accessors, `Foo` annotations and `match` domain of `(struct Foo ...)` stay the struct outside `Bx`'s own header, in the compiler and in `alien-eval` alike. An explicit header such as `(def (ident foo) ((x foo)) -> foo x)` still makes `foo` a type parameter inside that definition, and so does a generic declaration's own header inside its generated helpers (`make-Wrap`, `Wrap-val` and `Wrap-with-val` of `(newtype (Wrap a) a)` next to `(struct A ...)`). Only type-name positions are shadowed: where no type can stand, as a vector length (`(vec i64 n)` next to `(newtype N i64)`), a record row variable (`(record (:a i64) &open r)` next to `(struct R ...)`) or the type argument a length-indexed struct uses as its length (`n` of `(Sized n)` for `(struct (Sized n) ((v (vec i64 n))))`, also when the length reaches its vector only through other declared types, as in `(struct (Outer n) ((s (Sized n))))` or the self-recursive `(data (Chain n) (Leaf (v (vec i64 n))) (Link (next (Chain n))))`), the implicit parameter keeps its meaning and every call instantiates it.

### Statically Checked, Effect-Annotated & Effect-Polymorphic Function Types

Function values can be annotated with parameter types, return type, and an optional third **effect specification**:

- **`fn`:** Bare gradual function type (compatible with any `(fn ...)` in non-strict mode; rejected by `--strict-types`).
- **`(fn (A B ...) R)`:** 2-argument form: statically checked parameter/return types with gradual (unchecked) effects.
- **`(fn (A B ...) R ())` or `(fn (A B ...) R !pure)`:** **Guaranteed pure** function value (zero capabilities; rejects any effectful callback statically).
- **`(fn (A B ...) R !io)` or `(fn (A B ...) R (!io !fs))`:** **Concrete capability bound**: accepts pure functions or functions whose effects are a subset of the declared capability set.
- **`(fn (A B ...) R !e)` or `(fn (A B ...) R (!io !e))`:** **Effect-polymorphic**: binds `!e` in the enclosing polymorphic header `(def (name a b !e) ... !e)` and propagates the callback's concrete effects directly to each caller **without requiring `!dyn`**.

- **No `!dyn` required for effect-polymorphic HOFs**: Higher-order helpers like `(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) !e ...)` stay pure when called with a pure callback (passing `--caps none`) and statically require `!io` (or whatever capability `f` uses) when called with an effectful callback, across single-file builds and separate `.xao` modules (`XIF1`).
- **Checked call & value sites**: Checked across top-level function references, fixed-arity builtins, lambdas (with bidirectional parameter checking and contravariant effect subtyping), `funcall`, Lisp-1 local function calls `(f x)`, `pmap-vec`, `pmap`, and `pfold`.
- **Effect variable rules**: Effect variables (`!e`, `!eff`, etc.) are declared on `def`/`def-`/`defun`/`defun-local` headers and, as effect parameters, on `struct`, `data`, and `type` headers ([Effect-Parameterized `struct`, `data` & `type`](#effect-parameterized-struct-data--type-e)); they must not collide with built-in capability names (`!io`, `!fs`, ..., `!dyn`), `!pure`, or unique container bases, and any undeclared `!e` is a compile error.

```lisp
(data (Option a)
  (None)
  (Some (val a)))

(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) !e
  (match o
    (None (None))
    ((Some v) (Some (f v)))))

(def run-pure ((f (fn (i64) i64 !pure)) (x i64)) -> i64
  (f x))

(def pure-inc ((x i64)) -> i64 (+ x 1))

(def pure-demo () -> i64
  (match (option-map (Some (run-pure pure-inc 4)) pure-inc)
    (None 0)
    ((Some v) v)))
```

Save this as `effects.aln` and run the pure instantiation first:

```bash
build/alien --file effects.aln --strict-types --caps none --run pure-demo
# => 6
```

Then append the following definitions to the same file. Declaring `!io` anywhere in the module requires `io` in its cap mask, even when the chosen entry point is pure.

```lisp
(def run-io ((f (fn (i64) i64 !io)) (x i64)) -> i64 !io
  (f x))

(def log-inc ((x i64)) -> i64 !io
  (progn (print x) (+ x 10)))

(def io-demo () -> i64 !io
  (match (option-map (Some (run-io log-inc 4)) log-inc)
    (None 0)
    ((Some v) v)))
```

```bash
build/alien --file effects.aln --strict-types --caps io --run io-demo
# => 4, 14, 24 (one value per line)
```

### Parameterized Futures (`(future T)`)

Asynchronous pure computations carry their result type directly in `(future T)`:

- **Inference & unwrapping**: `(future expr)` infers `(future T)` from `expr : T`. `(force f)` unwraps `(future T)` to `T` and statically rejects non-future arguments (while accepting gradual bare `future` as `any`).
- **Narrowing & runtime guard**: `(futurep x)` narrows `(? (future T))` to `(future T)` (and `any` to `future`). Compiled parameter and return guards verify the runtime future header (`tag 5`, subtag `176`, i.e., `futurep`) on both compiled targets and in `alien-eval`.
- **Pure verification fail-closed**: `alien-verify` and `alien-lean` validate `(future T)` syntax and reject `future`/`force` fail-closed as impure concurrency outside pure sequential verification.

```lisp
(def make-fut ((n i64)) -> (future i64)
  (future (+ n 10)))

(def await-opt ((f (? (future i64)))) -> i64
  (if (futurep f) (force f) -1))

(def demo-future () -> (list i64)
  (list (force (make-fut 32))
        (await-opt (make-fut 5))
        (await-opt nil)))
; => (42 15 -1)
```

### Typed Actors (`(pid M)`)

`(pid M)` types an actor handle that accepts messages of type `M`, for example `(def notify ((p (pid Msg)) (m Msg)) !actors (send p m))`.

- **Checked sends**: `(send p msg)` requires `msg` to match `M` when `p` is typed `(pid M)`.
- **Strict invariance & joins**: `(pid M)` is strictly invariant in `M` (`(pid i64)` never widens to `(pid (? i64))` or `(pid (or i64 str))`; only the gradual `(pid any)` meets every protocol). A branch or container-literal join of two typed pids with different protocols yields their closed union `(or (pid A) (pid B))`, and `(send p msg)` checks `msg` against every member.
- **Predicate & narrowing**: `(pidp x)` is the runtime predicate for both `pid` and `(pid M)`, narrowing `(? (pid M))`, closed unions `(or ...)`, and `any`. Non-`pid` predicates (`fixnump` narrowing to `i64`, `numberp`/`integerp` narrowing to `int`, `f64p`, `stringp`, `symbolp`, `slicep`, `strbufp`, `null`, packed-vector predicates, compiler-generated `<struct>-p` for concrete unboxed all-`i64`/all-`f64` structs under `--strict-types` or concrete pid-free/function-free/effect-free nominals in gradual mode, and container/callable predicates `pairp`, `vecp`, `mapp`, `pvecp`, `futurep`, `functionp`) also narrow rigid type parameters inside generic bodies: scalar and unboxed-struct refinements upcast directionally (boxed tagged-vector `<struct>-p` is a tag-and-length check only and does not narrow rigid parameters under `--strict-types`), while under `--strict-types` elements and results read or called out of narrowed container/callable parameters (`car`/`cdr`/`at`/`vec-ref`/`elt`/`nth`/`get`/`pvec-ref`/`force`/zero-arg calls/`funcall`/`apply`, container updaters, and generic container callees) stay structurally unforgeable opaque rigid types derived from the parameter (disjoint from every user type-parameter name; their branch joins, plus joins of rigid parameters with `pid`, `(pid M)`, or another type parameter, stay closed unions under `--strict-types`), calls (`(f y)`, `funcall`, `apply`, `spawn`) passing arguments to a `functionp`-refined type parameter (or passing typed `(pid M)` / pid-carrying containers to an untyped callable) are rejected under `--strict-types`, and using `funcall`, `apply`, or `spawn` as a first-class value (such as `(funcall funcall ...)`, `(funcall apply ...)`, `(apply funcall ...)`, `(apply apply ...)`, `(funcall spawn ...)`, or `(let ((g funcall)) ...)`) is rejected under `--strict-types`, keeping `pidp` and `send` closed so a generic body cannot erase a `(pid M)` protocol through flow refinement while plain gradual mode keeps `any` reads for box-idiom parity (except from a parameter whose instance owes an effect obligation or takes a refined newtype, which is neither called nor read as `any` in any mode).
- **Gradual interop**: Bare `pid` (the type of `(self)`, `spawn`, and `make-pid` results) remains the untyped gradual actor handle type (rejected as an annotation under `--strict-types`: write `(pid M)`, or a type parameter for a lifecycle-only handle such as `(def (watch m) ((p (pid m))) -> i64 !actors (progn (monitor p) 0))`). Joining a `(pid M)` whose protocol makes a definite effect claim with bare `pid` keeps `(or (pid M) pid)` instead of dropping `M`, and a bare `pid` annotation on `let` preserves the initializer's definite protocol; explicit gradual boundaries (bare `pid` parameters, `(list pid)`, `any` containers, or untyped helpers) accept `(pid M)` without checking the erased protocol in non-strict mode. Under `--strict-types` a typed pid joined with a bare one (or with another type in a branch), in a branch, a nested or flat `(list ...)`/`(vec ...)` literal, `cons` (when the head fits the tail element type; incompatible heads keep `(pair H (list E))`), `append`, `pvec-push`/`pvec-set`, `vec-set`, `put`, `map-merge`, or `*-get-or`, keeps its protocol recursively, and so does a type variable that a generic function (including constrained generics), a generic `struct`/`data` constructor, or a `-with-` updater binds to both across containers, `fn`, `tuple`/`vec`, `or`, `values`, and `(? ...)`: with `(def (pick a) ((c bool) (x a) (y a)) -> a (if c x y))` and `p : (pid i64)`, `(pick c (self) p)` is a `(pid i64)` whichever argument comes first (as are `(make-two (self) p)` and `(box-with-val (make-box (self)) p)`), and two different protocols meeting through `(self)` are a type error at the call. Passing a typed `(pid M)` (or a container or closure carrying one) to a non-builtin closure parameter of bare `pid` (such as `(mk-id (self))`, via direct call, `funcall`, `apply`, `spawn`, `pmap`, or contravariant higher-order passing) is also rejected under `--strict-types`, and `(apply f ...)` and `(spawn f args)` when an argument or callee parameter carries a typed `(pid M)` (directly or transitively inside generic `struct`/`data` fields), a rigid type parameter, or a `fn`-typed parameter reject rigid, opaque, unknown, or incompatible arguments (including non-list rigid spread tails); non-`(pid M)` `(apply f xs)` and strict `(spawn f xs)` calls also bind generic callee type variables (binding mismatches and unknown elements to fresh unforgeable opaque rigid types under `--strict-types` rather than `any`) and check effect claims while leaving gradual non-claiming mismatches to runtime guards. Constant-index `vec-ref`/`at`/`elt` reads of heterogeneous `(vec ...)` literals preserve each slot's element and protocol type: under `--strict-types` concrete and generic slot mismatches are rejected statically, while in default gradual mode rigid type parameters and typed `(pid M)` protocols stay preserved without turning non-generic concrete mismatches into static errors (bind a non-constant index such as `(let ((k 1)) (vec-ref (vec 0 x) k))` when intentional dynamic erasure is needed). Five dynamic paths stay untyped and are not checked against `(pid M)` protocols: a `get`/`map-get` lookup in a `(map K (pid M))` registry (read it with `get-or`/`map-get-or` and a typed default to keep the protocol), the value of the `#(ok val)` vector `xa-try` / `result/from-try` returns (keep a typed handle outside the `xa-try` thunk rather than returning it through one), traversing or indexing a mixed heterogeneous `(list ...)` literal (`car`/`cdr`/`nth`/`at`, which erase to `any`), non-constant-index reads (`vec-ref`/`at`/`elt` with a non-literal index) or functional-update results (`vec-set`/`put`) of heterogeneous `(vec ...)` literals (use a `(tuple ...)` when fixed slots differ), and actor mailbox reads (`recv`, `recv-timeout`, and `recv-match` payloads from the untyped `(self)` mailbox).

### Typed Variadic Rest Parameters (`&rest`)

Variadic functions accept a trailing `&rest` parameter that collects all remaining arguments into a proper list, either typed or untyped:

- **Typed form**: `(def sum-all ((a i64) &rest (xs (list i64))) -> i64 ...)` declares a variadic tail whose collected arguments have type `(list T)`, checking each trailing argument at call sites against `T`.
- **Untyped form**: `&rest xs` remains valid for gradual variadic functions, collecting trailing arguments as an untyped `list`.
- **Placement**: `&rest` must introduce the single final parameter of the parameter list.

### Effect-Parameterized `struct`, `data` & `type` (`!e`)

A declaration header may end with one or more `!`-prefixed **effect parameters**, exactly as [`(def (option-map a b !e) ...)`](#statically-checked-effect-annotated--effect-polymorphic-function-types) already does for functions. The effect parameter names the capability set a container's stored callbacks may use, so one declaration serves pure and effectful instantiations:

```lisp
(struct (Router !e) (handle (fn (str) i64 !e)))
(struct (Route v w !e) (k v) (val w))
(data (Res a !e) (Ok (v a)) (Err (m str)))
(type (RouteOf a !e) (Route a i64 !e))

(def pure-router ((r (Router !pure))) -> i64 (funcall (Router-handle r) "ping"))
(def io-router ((r (Router !io))) -> i64 !io (funcall (Router-handle r) "ping"))
(def route-key ((r (Route str i64 !io))) -> str (Route-k r))
```

- **Application**: An effect parameter is filled positionally by a capability symbol (`!io`, `!fs`, `!fs-ro`, `!net`, `!exec`, `!actors`, `!try`, `!dyn`, or `!pure` for the pure set), a declared effect variable (`(Route a i64 !e)` inside an `!e`-parameterized alias), or a non-empty capability/effect-variable list (`(Router (!io !fs))`, `(ChildSpec (!io !actors))`). The empty spec `(Router ())` is rejected (use `!pure`).
- **Effects travel with stored callbacks**: Reading a field is pure, so `(Route-k r)` on a `(Route str i64 !io)` needs no capability. A callback read out of an effect-parameterized value keeps that instantiation in its type, so calling `(Router-handle r)` on a `(Router !io)`, directly or through a polymorphic getter, needs `!io` on its caller. Instantiate with `!pure` for callbacks that pure code may call.
- **Erasure**: Effect arguments carry no value representation. `(Router !io)` and `(Router !pure)` share one runtime layout, one set of runtime guards, and one rendered target type (`Router`), so adding `!e` to a declaration never changes its data.
- **Covariant effect arguments, invariant value arguments**: An effect parameter is **covariant when every one of its occurrences in the declaration's field types is positive**. A value whose effect argument is a subset of what the position expects then flows into it, so a `(Router !pure)` is accepted where a `(Router !io)` is expected, and joining two branches that yield `(Router !io)` and `(Router !fs)` gives `(Router (!io !fs))`. The widening only ever runs in that direction: a `(Router !io)` is rejected where `(Router !pure)` is expected, which is exactly what keeps pure code from reaching an effectful stored callback. An effect parameter that occurs even once in a **negative** position (a `fn` parameter, a `vec` or `map` element, or a non-covariant slot of another type) requires an exact match instead, since widening it would let an effectful callback be supplied where a pure one was promised. Value type parameters stay **invariant**: `(Route str i64 !io)` is not a `(Route any i64 !io)`.
- **No casts into effect claims**: Because nothing checks an erased effect at runtime, a value of unknown type (`any`, an untyped binder, a bare `list`/`vec`/`map`/`fn`, an element of an `any` collection) is never accepted where a type makes a definite effect claim: an effect argument such as `(Router !pure)`, a strict `(fn (i64) i64 !pure)`, a user `struct`/`data` whose declared fields make one (`(struct Holder2 (r (Router !pure)))` claims even with no `!e` of its own), or a type parameter a call instantiates with such a type (the generic body is re-checked for casts of unknown values into that parameter, also when the generic declares no result type). `apply` binds a generic callee's type variables to the arguments it passes, so `(apply id (list r))` has `r`'s type. In the other direction, a value that owes a definite effect obligation (a function taking a `!pure` callback, or a `struct`/`data` whose declared fields owe one, such as `(struct Box (f (fn ((fn (i64) i64 !pure)) i64)))`) never escapes into `any`, a bare `fn` or a bare container: an `any` parameter or result rejects it on a direct call, through `apply`, through an untyped or bare-`fn` callee and through a generic whose type parameter it instantiates (the body is re-checked with that parameter owing the obligation, and the parameter, refined by `functionp`, `vecp`, `mapp`, `pvecp`, `pairp` or `futurep`, is then neither called through `funcall`, `apply` or `spawn`, nor read as `any` through `vec-sub` and the other vector builtins, `get`, the `-or` readers, `pvec-ref`, `force`, `assoc`, `member`, `map-keys`, `pmap` or an `apply` spread, nor passed whole where a bare `fn`, a bare container or a container of `any` is expected, in every mode); a `Box` is not a bare `vec`, nor `(list pure-g)` a bare `list`; a branch join with an unrelated type keeps the closed union instead of widening, and so does the join `map-fold` and `pfold` make of their initial value and step result, which a predicate then narrows member by member (`functionp` keeps the function type, never a bare `fn`); a join with `any` keeps the obligation, and is refused by message 18 when the unknown side would then be read as a refined newtype (`(if c x use2)` with `use2` taking and returning a `Port`), and refused outright when the kept type also makes an effect claim, which would cast the unknown side into it (a `(Router !pure)` field beside a `Port`-taking one, or a def's own definite effect: `(if c x use)` with `use` a def taking a `Port` is refused, while the same join through a `(fn (Port) i64)` parameter, which claims no effect, keeps the parameter type); a typed map lookup and a literal-index read of a struct or ADT field keep the declared type; and a read whose type would be `any`, such as a dynamic index into a `Box` or `(at (vec 1 pure-g) 1)`, is refused. A generated `(Box-p x)` predicate still accepts such a value, since it only tests the tag. `(Holder2-p x)` does not narrow an `any` `x` into such a struct, and a type variable that met an unknown value stays `any`. A lookup in a typed map, `(get m k)` on a `(map str (Router !pure))`, keeps the value type, since a missing key yields `nil`, through which no handler can run.
- **Value type parameters are unaffected**: `(Route v w !e)` still has exactly two value type parameters, so `(Route str i64 !io)` renders as `Route<String, i64>`.
- **Capabilities are still checked**: `!e` describes the effects a stored function may perform; the caller's own `!caps` tag and [`--caps`](verification-and-security.md#5-static-effect--capability-system-caps--dyn) isolation continue to govern what actually runs.

### Length-Indexed Vectors (`(vec T N)`)

A vector annotation may carry a literal, non-negative **length index** `N` after its element type: `(vec T N)` for flat vectors and `(f64-vec N)`, `(i64-vec N)`, `(f32-vec N)`, `(i32-vec N)`, `(u8-vec N)` for the packed SIMD vectors.

```lisp
(type Cells (f64-vec 4))
(type Tags (vec str 3))
(type Grid (vec (vec i64 2) 3))
(struct Board (cells (f64-vec 4)) (tags (vec str 3)))

(def cell-count ((cs (f64-vec 4))) -> i64 (len cs))
```

- **Representation**: A length index is an annotation, not a new value kind. `(f64-vec 4)` is the same packed `f64-vec` at runtime as a bare `f64-vec`, so no conversion, copy, or extra header is involved.
- **Redundant-check elimination**: the declared length is checked once in the function's entry block, and the backend's own guard chain is what removes the repeated kind test on later uses of the same parameter. Once that entry check ran, the length is proven and the bounds-check elimination of the AIR lowering uses it (facts a function proves itself apply from `-O1`, imported `def-` facts at `-O2`): constant indices below a literal length load with no bounds check (index `4` of an `(f64-vec 4)` still traps), `len` and `f64-vec-len` fold to the literal, and a loop bounded by `(fx< i (len a))` with `i` proven non-negative indexes every parameter sharing `a`'s length with no bounds check. A `def-` loop helper imports the same facts (`i >= 0`, an exact length, equal lengths) when every one of its calls passes values that prove them, for example the parameters of a `(def (dot N) ((a (f64-vec N)) (b (f64-vec N))) ...)` that calls it; see [Internals](internals.md). A nullable `(? (f64-vec N))` parameter, a rebound name and any index not proven inside `[0, len)` keep their checks, and `-O1`, `-O2`, GC64K and AArch64 return the same values and raise the same errors.
- **Unindexed forms stay valid**: Bare `vec`, `(vec T)`, and the packed vector names keep their gradual meanings; only a literal natural number in the length position turns an annotation into a length-indexed one.
- **Literal or polymorphic lengths**: The length position accepts a literal natural number or a length parameter declared in a generic header (see [Polymorphic Lengths](#polymorphic-length-parameters-f64-vec-n) below). A symbolic name that no header declares is rejected (`undeclared length parameter n`).
- **Verification**: `alien-verify` reads a parameter length index as an implicit `requires` and a `def` return length index as an implicit `ensures`, so `(def third ((v (vec i64 3))) -> i64 (vec-ref v 2))` discharges its bound with no handwritten contract. Float lanes carry no modelled length, so `(f64-vec N)` and `(f32-vec N)` fail closed under `alien-verify` (`Unmodelled float-lane length index`) even though the compiler accepts them; see [Verification & Security](verification-and-security.md#model-fidelity-policy).
- **Nesting**: Length indexes compose, so `(vec (vec i64 2) 3)` is a 3-element vector of 2-element vectors.

### Polymorphic Length Parameters (`(f64-vec N)`)

A length does not have to be known when the function is written. Declare a name in the generic header and use it in any length position, and the function becomes polymorphic in the length the same way it is polymorphic in a type variable:

```lisp
(def (dot N) ((a (f64-vec N)) (b (f64-vec N))) -> f64 (f64-vec-dot a b))

(def (scale N) ((v (f64-vec N)) (k f64)) -> (f64-vec N) (f64-vec-scale v k))

;; Type variables, a length variable and an effect variable compose in one header.
(def (appn a b N !e) ((xs (vec a N)) (f (fn (a) b !e))) -> b !e (funcall f (vec-ref xs 0)))
```

- **Where a length parameter may appear**: in the length slot of all six vector families (`(vec T N)`, `(f64-vec N)`, `(i64-vec N)`, `(f32-vec N)`, `(i32-vec N)`, `(u8-vec N)`, and their `!T` unique forms), in return types, and inside container types such as `(pair (f64-vec N) (f64-vec N))`, `(list (f64-vec N))` and `(fn ((f64-vec N)) f64)`.
- **Verification coverage**: `alien-verify` and `alien-lean` carry a length parameter into their proofs when it is written **directly** at the top level of a parameter type, in every family including the `!T` unique forms, and in a return type for all four modelled vector families: `(vec T N)`, `(i64-vec N)`, `(i32-vec N)` and `(u8-vec N)` (emitting the return length obligation `(= (len result) (len anchor))` in both `alien-verify` and `alien-lean`). Two spellings have no modelled obligation and both tools **fail closed** on them rather than assume a length they cannot justify: a length parameter nested inside a container type, as in `(pair (i64-vec N) (i64-vec N))` or `(list (i64-vec N))` (`Unchecked vector length index in k`, `a length index is only allowed at the top level of a parameter or return type`); and a float-lane return `(f64-vec N)` or `(f32-vec N)`, whose element model carries no provable length obligation. The type checker, the runtime entry guard and the `.xao` linker accept all of these, as the bullets above and below describe.
- **Call-site unification**: each call solves `N` from its arguments. `(dot v4 v4)` fixes `N = 4` and a `-> (f64-vec N)` return then reads as `(f64-vec 4)` at that call site, while `(dot v4 v8)` is a compile-time `vector length mismatch: expected 4, got 8`.
- **Rigid inside the body**: while a generic body is checked, its own `N` is rigid, so `(dot a b)` inside `(def (outer N) ((a (f64-vec N)) (b (f64-vec N))) ...)` type-checks with no concrete length, and `(def (bad M N) ((a (f64-vec M)) (b (f64-vec N))) ...)` calling `(dot a b)` is rejected with `length mismatch: m vs n`. Returning a fixed `(f64-vec 4)` where the declared return is a rigid `(f64-vec N)` is rejected for the same reason.
- **One role per parameter**: a declared parameter is either a value type variable or a length variable, never both; `(def (bad A) ((a (f64-vec A)) (b A)) ...)` is rejected.
- **Unindexed arguments are rejected**: an unindexed `f64-vec` claims no length, and it is rejected against a `(f64-vec N)` parameter exactly as it already is against a literal `(f64-vec 4)`. Accepting it while leaving `N` open would let a later call in the same expression fix `N` to any literal, so the checker would statically believe a length-1 vector were `(f64-vec 4)`.
- **Runtime entry guard**: when a `def` declares two or more vector parameters sharing one length parameter, the entry block checks `(len b) == (len a)` against the first such parameter and raises `Runtime type error` on a mismatch. The guard is part of the function's entry checks, so it holds under `-O1`, `-O2`, GC64K, `--no-typecheck`, `--sandbox`, `--safe-jit` and on AArch64. The exact count is not known until the call, so a symbolic-length parameter checks only its vector kind plus this equality, where a literal length checks the count directly.
- **Across compilation units**: a length parameter survives the XIF1 interface signature and the XSG8 interface hash, so an exported `(def (dotn N) ...)` keeps its length polymorphism (and its mismatch rejections) through the incremental `.xao` linker.

### Linear Vector Lengths

A length slot in any of the six vector families can use a sum, a difference, or multiplication by a non-negative integer literal. For example, `(vec i64 (+ M N))` describes a vector of the combined length of two parameters. The compiler canonicalizes the expression and solves all indexed arguments together, independently of their order. Only indexed arguments can establish a caller-side length; an expected return type cannot supply a missing length. In a linear-length call, a gradual or unindexed argument therefore leaves an otherwise unbound result length unindexed.

Every variable used in a compound length needs a guaranteed-present anchor, typically a parameter whose length is just that variable. A required direct record field can also supply an atomic anchor. A sole parameter of length `(+ C (* K N))` can anchor `N` when `K` is positive; the entry guard checks that the length determines an exact, non-negative quotient. The entry guard checks non-negativity even if the difference occurs only in the return type. Record field length slots themselves remain atomic.

`vec-append`, `vec-push`, `vec-sub`, `vec-take`, `vec-drop`, and `vec-tail` return fresh vectors of the input family. The checker preserves a result length only when the inputs and slice bounds justify it. See [the vector API](api-reference.md#family-preserving-vector-operations) for runtime behavior and [`examples/linear_vecn_par_demo.aln`](../examples/linear_vecn_par_demo.aln) for a runnable, formally verified showcase.

### Lightweight Traits & Constrained Generics (`trait`, `impl`)

Alien supports lightweight compile-time traits (`trait`), concrete implementations (`impl`), and bounded generic function headers so generic code can call shared operations without runtime dispatch overhead:

```lisp
(trait (Ord a)
  (cmp ((x a) (y a)) -> i64)
  (eqv ((x a) (y a)) -> bool))

(trait (Show b)
  (shw ((v b)) -> str))

(impl (Ord i64)
  (def cmp ((x i64) (y i64)) -> i64 (if (fx< x y) -1 (if (fx> x y) 1 0)))
  (def eqv ((x i64) (y i64)) -> bool (fx= x y)))

(impl (Show str)
  (def shw ((v str)) -> str v))

(def (max-of (a Ord) (b Show) !e) ((x a) (y a) (tag b)) -> a !e
  (if (fx> (cmp x y) 0) x y))
```

Supertraits, default methods, and parameterized impls build on that core:

```lisp
(trait (Eq a)
  (eqv ((x a) (y a)) -> bool)
  ;; Default method: inherited by every impl that does not define its own.
  (def neq ((x a) (y a)) -> bool (not (eqv x y))))

(trait (Ord a) :super (Eq a)
  (cmp ((x a) (y a)) -> i64))

(impl (Eq int)
  (def eqv ((x int) (y int)) -> bool (= x y)))

(impl (Ord int)
  (def cmp ((x int) (y int)) -> i64 (cond ((< x y) -1) ((> x y) 1) (t 0))))

;; Parameterized impls: lists are comparable whenever their elements are.
(impl ((a Eq)) (Eq (list a))
  (def eqv ((x (list a)) (y (list a))) -> bool
    (cond
      ((and (null x) (null y)) t)
      ((or (null x) (null y)) nil)
      (t (and (eqv (car x) (car y)) (eqv (cdr x) (cdr y)))))))

(impl ((a Ord)) (Ord (list a))
  (def cmp ((x (list a)) (y (list a))) -> i64
    (cond
      ((and (null x) (null y)) 0)
      ((null x) -1)
      ((null y) 1)
      (t (let ((c (cmp (car x) (car y))))
           (if (fx= c 0) (cmp (cdr x) (cdr y)) c))))))
```

- **`trait` declarations**: `(trait (Name a) (method ((p T) ...) -> R) ...)` declares a named set of method headers over **one** type variable `a`. Each method header specifies its parameter list and return type and carries **no body**.
- **`impl` blocks**: `(impl (Name ConcreteType) (def method ((p ConcreteType) ...) -> R body...) ...)` supplies implementations of the trait's methods for **one concrete type**. Members inside `impl` are ordinary `def` forms whose signatures match the trait's headers with the trait's type variable instantiated to `ConcreteType`.
- **Constrained generic headers & composition with generics and effects**:
  - Inside a generic function header `(def (name ...) ...)` or `(def- (name ...) ...)`, a list element `(tyvar Constraint ...)` constrains `tyvar` to satisfy every listed trait.
  - Multiple constraints on one type variable are written together, such as `(a Eq Ord)`.
  - Multiple constrained type variables, plain unconstrained type variables (`a`), and effect variables (`!e`) combine freely in the same header, as in `(def (max-of (a Ord) (b Show) !e) ((x a) (y a) (tag b)) -> a !e ...)`.
  - Plain unconstrained generic parameters (`(def (id a) ((x a)) -> a x)`) and existing effect polymorphism (`!e`) remain unchanged.
- **Static monomorphization & zero runtime overhead**:
  - Trait dispatch is resolved completely at compile time by monomorphization.
  - Each concrete instantiation of a constrained generic calls the matching `impl`'s function directly: there is no runtime dictionary, no vtable, and zero runtime dispatch overhead.
  - A bare trait name is a compile-time constraint, not a value type. A runtime trait object is written explicitly as an object-safe existential `(dyn Trait)` built with `pack-dyn` (see [`dyn` Existentials](#dyn-existentials-dyn-pack-dyn)); every other trait call stays a direct, monomorphized call.
- **Constraint rules & what is rejected**:
  - **Missing `impl`**: Calling a constrained generic at a concrete type with no `impl` for a required trait is a compile error.
  - **Unknown trait**: Naming an undeclared trait in an `impl` header or a constraint list `(a Unknown)` is rejected statically.
  - **Incomplete or mismatched `impl`**: Omitting a method the trait declares without a default, defining a method the trait does not declare, or mismatching the trait's method arity or parameter/return types for that concrete type is rejected.
  - **Duplicate declarations**: Declaring the same `trait` name twice or providing two `impl` blocks for the same `(Trait ConcreteType)` pair is rejected.
  - **Malformed forms**: A `trait` header with zero or more than one type variable, a bodyless `trait` method header written in `def` form, an `impl` member that is not a `def` form, a `:super` naming an undeclared trait or forming a cycle, and a non-concrete type in a non-parameterized `impl` header are rejected. (A `trait` member that carries a body is a default method, not an error; see **Default trait methods** above.)
  - **Bare trait names as value types**: Writing a trait name in a value-type position (parameter type, return type, `struct`/`data` field, or container element) instead of a constraint on a type variable is rejected; write `(dyn Trait)` for a trait object.
  - **Unconstrained method use**: Calling a trait method on a type variable that does not carry that trait constraint is rejected.
- **Supertraits (`:super`)**: A trait header may require other traits ahead of its own methods: `(trait (Ord a) :super (Eq a) ...)` for one supertrait and `(trait (Ord a) :super ((Eq a) (Show a)) ...)` for several. Every named supertrait must already be declared, supertrait cycles are rejected, and registering `(impl (Ord Point) ...)` requires the supertrait impls (`(impl (Eq Point) ...)`) to exist first. Supertrait constraints are granted **transitively** on a constrained generic, so `(def (dedup (a Ord)) ...)` may call `Eq` and `Show` methods on `a` without naming those traits, while methods of unrelated traits stay rejected.
- **Default trait methods**: A `(trait ...)` body may hold a full `(def m (params) -> R body...)` instead of a bodyless header. An `impl` that omits `m` inherits the default; one that defines `m` overrides it; and completeness checking counts a defaulted method as satisfied. A default body may call the trait's other methods and its supertraits' methods on the same type variable, so `(def neq ((x a) (y a)) -> bool (not (eqv x y)))` is written once and inherited by every impl. A default is still subject to the ordinary signature, arity, and effect checks.
- **Parameterized impls**: An `impl` may be generic over constrained type variables: `(impl ((a Ord)) (Ord (list a)) ...)`, `(impl ((a Ord) (b Ord)) (Ord (pair a b)) ...)`, and the same shape over a generic `struct` or `data` type, `(impl ((a Show)) (Show (Box a)) ...)`. The leading constraint list binds the impl's own type variables, and the trait application that follows names the type constructor the impl covers. Dispatch recurses on the element's runtime type, so `cmp` on a `(list Point)` selects the `(list a)` impl and compares elements through `(impl (Ord Point) ...)`. Each dispatch to a parameterized impl checks the values in directly typed positions in full and only the first element of each list, vector, `pvec` or map-valued position (recursively through nested parameterized impls), so the check is O(1) in container length; any later element of the wrong type is rejected when a trait method is dispatched on it. A `(fn ...)` field carries no inspectable element and is skipped. An empty container satisfies the constraint vacuously, the supertraits' impls must satisfy their own constraints for the same value, and coherence is enforced exactly as for concrete impls: two impls covering the same `(Trait TypeConstructor)` pair are rejected.
- **Dispatch reads every trait-typed argument**: a trait method's impl is chosen from all arguments whose declared type is the trait's type variable, joined to the most specific impl that admits them all, so `(cmp x y)` and `(cmp y x)` select the same impl.
- **Module-scoped `trait` and `impl`**: `(trait ...)` and `(impl ...)` may appear inside `(module m ...)`. A module trait takes the canonical identity `m/Name` (and methods `m/method`), exported via `(export Name ...)` and imported with `(import m)` or `(import m :as alias)`. Unexported traits remain private to `m`, and so do the mangled `__xat_impl_*` helpers of their impls. Impls written inside `m` or in an importing caller register under the same canonical `(m/Name Type)` key, preserving whole-program coherence across modules and `.xao` units.
- **Toolchain & verification support**: The compiler, `alien-eval`, `alien-link` (`XIF1`/XAO coherence), `alien-fmt`, and `alien-render` across all 10 targets (Python, JavaScript, TypeScript, Rust, Go, Erlang, C++20, Swift, Kotlin, Compact) handle `trait`, `impl`, and constrained generic headers (see [Compiler Internals: Toolchain Support for Traits & Constrained Generics](internals.md#toolchain-support-traits--constrained-generics-alien-render-alien-fmt)). Native verification (`alien-verify`) and Lean 4 extraction (`alien-lean`) verify monomorphized `trait`/`impl` instances (including pure structs/ADTs), module-scoped `(trait ...)` and `(impl ...)` declarations included: a module's trait is flattened to its canonical `m/Name` identity and verified like a top-level one (see [Verification & Security](verification-and-security.md#2-mechanized-lean-4-extraction--alien---verify)).

### Multi-Parameter Traits and `:where` Constraints

Traits generalize to `N >= 1` distinct type parameters (`(trait (Convert a b) (convert ((x a)) -> b))`), with concrete N-ary impls (`(impl (Convert i64 str) ...)`), anchored linear parameterized impls (`(impl ((a Show) (b Show)) (Convert (pair a b) str) ...)`), index-mapped supertraits (`:super ((Convert a b) (Convert b a))`), and non-empty `:where` constraint tails on generic headers:

```lisp
(trait (Convert a b)
  (convert ((x a)) -> b))

(impl (Convert i64 str)
  (def convert ((x i64)) -> str (number-to-string x)))

(def (to-pair a b :where (Convert a b)) ((x a)) -> (pair a b)
  (cons x (convert x)))
```

- **Coherence & anchoring**: No two impls of the same trait may have target tuples that unify position-wise (checked locally and manifest-wide in `alien-link`). Parameterized impl variables must be linear (each appears once) and at least one position must be concrete or a constructor pattern (fully unanchored blanket impls are rejected).
- **Return-only parameters**: A trait parameter appearing only in the return type (`b` in `convert`) is resolved from the expected type threaded through declared returns, typed `let`/`let*`/`bind` binders, typed callee parameters, annotated `lambda` returns, and constructors (`cons`, `list`, `vec`, `values`, `map`, `?`, struct/ADT constructors), or from the unique matching in-scope constraint inside a template or default method. There is no unique-impl fallback: an undetermined call reports a compile error asking for an explicit expected type.
- **Header hygiene**: `:where` requires at least one constraint; other keywords are rejected as type parameters. In a constrained generic, every header type variable must appear in a parameter or return type outside projection arguments.

### Associated Types and Projections

A trait may declare associated types with `(:type Elem)` or `(:type Elem Show ...)` (single-parameter bounds), and each impl binds every associated type once with `(:type Elem T)`. Inside the trait or impl, bare `Elem` means `(Elem tp1 ... tpN)`; in constrained generics and `:where` clauses, write the explicit projection `(Elem c)` and optional equality constraints `(= (Elem c) i64)`:

```lisp
(trait (Seq c)
  (:type Elem)
  (seq-head ((xs c)) -> (? Elem))
  (seq-len ((xs c)) -> i64))

(impl (a) (Seq (list a))
  (:type Elem a)
  (def seq-head ((xs (list a))) -> (? a) (if (null xs) nil (car xs)))
  (def seq-len ((xs (list a))) -> i64 (len xs)))

(def (first-or c :where (Seq c)) ((xs c) (d (Elem c))) -> (Elem c)
  (let ((h (seq-head xs))) (if (null h) d h)))
```

- **Member namespace**: Associated type names share the program-wide trait member namespace with method names, so collisions with methods, builtin types, `record`, structs, ADTs, aliases, or macros are rejected. In modules, `(:type Elem)` exports and qualifies as `m/Elem`.
- **Binding rules**: An associated type binding must be a closed type over the impl's own variables with no uniqueness `!` annotation (concrete function effects such as `!io` and `!pure` remain valid), no undeclared effect/length/row variable, and no refined type alias.
- **Zero runtime cost**: Projections normalize statically during monomorphization under a shared work budget and active cycle detector before typechecking.

### Effect-Polymorphic Traits

A trait header may declare **effect parameters** after its type parameters, `(trait (Store s !e) ...)`, and its method clauses (and the effect slot of any `fn` type in a method signature) may name them. Each impl binds them positionally after its type targets: `(impl (Store Mem) ...)` binds every effect parameter to `!pure`, `(impl (Store Disk !fs) ...)` to `!fs`, and `(impl (Store Db (!io !fs)) ...)` to a capability set. A parameterized impl may keep an effect parameter open when a `:where` constraint determines it.

```lisp
(trait (Store s !e)
  (store-get ((x s) (k str)) -> (? str) !e)
  (store-put ((x s) (k str) (v str)) -> s !e))

(struct Mem (m (map str str)))
(struct Disk (dir str))
(struct (Cached s) (inner s) (hot (map str str)))

(impl (Store Mem)
  (def store-get ((x Mem) (k str)) -> (? str) (get (Mem-m x) k))
  (def store-put ((x Mem) (k str) (v str)) -> Mem (make-Mem (put (Mem-m x) k v))))

(impl (Store Disk !fs)
  (def store-get ((x Disk) (k str)) -> (? str) !fs (read-file (cat (Disk-dir x) "/" k)))
  (def store-put ((x Disk) (k str) (v str)) -> Disk !fs (progn (write-file (cat (Disk-dir x) "/" k) v) x)))

(impl (s !e :where (Store s !e)) (Store (Cached s) !e)
  (def store-get ((x (Cached s)) (k str)) -> (? str) !e
    (let ((h (get (Cached-hot x) k))) (if h h (store-get (Cached-inner x) k))))
  (def store-put ((x (Cached s)) (k str) (v str)) -> (Cached s) !e
    (make-Cached (store-put (Cached-inner x) k v) (put (Cached-hot x) k v))))

(def (lookup a !e :where (Store a !e)) ((st a) (k str)) -> str !e
  (let ((v (store-get st k))) (if v v "")))

(def main () -> str (lookup (store-put (make-Mem (map)) "k" "v1") "k"))
```

- **Declarations**: effect parameters follow the type parameters (at least one type parameter is required), carry no trait constraints and are declared once. A method clause may name only capabilities, `!pure` and the trait's declared effect parameters (`Trait error: undeclared effect variable !x in method m of trait t`), and an effect parameter no method uses is rejected.
- **Normal form**: effect clauses compare as sorted, de-duplicated capability sets with `!pure` dropped, so `(!e !io)` with `!e := !pure` is `!io`. Each impl method must declare the trait's clause under the impl's effect substitution.
- **Variance**: each effect parameter is covariant when it occurs only in method clauses, returned `fn` types and builtin containers of them, contravariant when only in `fn` parameter types, and invariant when both, when it is an argument of a user `struct`, `data` or `dyn` type (whose own parameter may be contravariant), or when it is passed to a supertrait.
- **Supertraits**: a `:super` entry may pass effect arguments after its type arguments, `(trait (Sub s !e) :super (Base s !e) ...)`, naming capabilities or the declaring trait's own effect parameters. A template constrained by `:where (Sub a !e)` then calls `Base` methods at the mapped effects.
- **Coherence**: effect arguments never take part in overlap, so one `(Trait, Types)` instance has exactly one effect set. A concrete impl may not use an effect variable, a parameterized impl's effect parameters must each be determined by a `:where` constraint, and the shorthand `(a Store)` on an effect-parameterized trait is rejected in favor of `:where (Store a !e)`.
- **Constraints and specialization**: `:where (Store a E)` with a concrete `E` is checked against the instance's effects by the parameter's variance (subset, superset or equality). A header effect parameter named in a constraint is **determined**: each specialization substitutes the instance's effects for it, so `(lookup (make-Mem ...) k)` calls a pure `lookup__xat_mem` and `(lookup (make-Disk ...) k)` an `!fs` `lookup__xat_disk` that a pure caller cannot call. Specialization names stay type-only; the template's abstract check copy keeps the parameter symbolic.

### `dyn` Existentials (`dyn`, `pack-dyn`)

`(dyn Trait)`, `(dyn (Trait E ...))` and `(dyn (Seq (= (Elem) i64)))` are types of runtime trait objects over an **object-safe** trait: exactly one type parameter, every method taking `Self` as its first parameter and mentioning it nowhere else, every associated type a method uses bound in the `dyn` type, and object-safe supertraits (whose methods the object answers too). Missing effect arguments are `!pure`; `!dyn` is never one. Values are built only by the explicit coercion `(pack-dyn spec expr)`, checked against the receiver's impl by effect variance and associated-type equality; a value of the impl type is never coerced implicitly, and `any` never casts into a `dyn` type.

```lisp
(trait (Source s !e)
  (read-key ((x s) (k str)) -> (? str) !e))

(struct Mem (m (map str str)))
(struct Disk (dir str))

(impl (Source Mem)
  (def read-key ((x Mem) (k str)) -> (? str) (get (Mem-m x) k)))

(impl (Source Disk !fs)
  (def read-key ((x Disk) (k str)) -> (? str) !fs (read-file (cat (Disk-dir x) "/" k))))

(def total ((xs (list (dyn (Source !fs)))) (k str) (acc i64)) -> i64 !fs
  (if (null xs) acc
      (total (cdr xs) k (+ acc (len (or (read-key (car xs) k) ""))))))

(def main () -> i64 (!io !fs)
  (progn (write-file "/tmp/dyn_demo_k" "hello")
    (total (list (pack-dyn (Source !fs) (make-Mem (map "dyn_demo_k" "abc")))
                 (pack-dyn (Source !fs) (make-Disk "/tmp")))
           "dyn_demo_k" 0)))
```

- **Representation**: one immutable vector per pack, `#(tag self thunk ...)`, slot 0 the tag of an unnameable metadata-only struct, slot 1 the receiver and one statically allocated thunk per method in depth-first pre-order over the supertraits (first visit wins). Zero new runtime tags; a forged value reaching a `dyn`-typed boundary fails the struct header guard.
- **Effects**: each `dyn` call is charged its method's effects at the `dyn` type's effect arguments (each thunk declares only its own method's effects), packing never needs `!dyn`, and a module that packs an effectful instance publishes its escape flag (`EFF_ESCAPE`) so an untyped dynamic call elsewhere still needs `!dyn` (or fails to link across units). `(dyn (Source !pure))` flows into `(dyn (Source !fs))` exactly when the effect parameter is covariant.
- **Opacity**: a `dyn` value supports only trait method calls, passing, storing and returning (as a list or vector element or a map value). Structural readers and comparisons (`at`, `vec-ref`, `elt`, `nth`, `len`, `vec-len`, `equal`, `eq`, `hash`, ...), keyed operations with it as the target or key (`put`, `get`, `has`, `del`, `vec-set`, a `map` literal key) and the same uses through a union or optional are rejected (`dyn values are opaque; call a trait method of t`). Inside a function generic in the value's type the value is simply abstract.
- **Packing in lambdas and templates**: `pack-dyn` inside a `lambda` still needs no `!dyn`; inside a constrained template the operand's type variable must carry the trait.
- **Packing from macros**: a quasiquote template is data, so a `defmacro` (top level or module-scoped, imported with or without `:as`) may emit `` `(pack-dyn Get ,e) `` or take the trait as an argument, `` `(pack-dyn ,tr ,e) ``. The trait is resolved and checked where the expansion lands, so an unknown trait still fails there (`unknown trait nope in a dyn type`), and a quasiquoted `pack-dyn` in ordinary code is plain list data. A forged dyn tag (`|__struct_ dyn:...|`) is rejected inside a template exactly as in quoted data.
- **Proof tools**: `--verify` and `--verify-native` verify pure code over `dyn` values by closing the world over every `pack-dyn` in the program, failing closed where that set is not determined (see [Verification & Security: Closed-world `(dyn Trait)`](verification-and-security.md#1-contracts--inline-refinements)).

### Typed Structural Records (`record`)

`(record (:host str) (:port Port) (:timeout :opt i64))` types a persistent 32-way HAMT map with interned keyword keys and per-field static types, with zero new runtime tags. `record` is a reserved builtin type name (it remains legal as a function name).

```lisp
(type Port (i64 p (and (>= p 1) (<= p 65535))))
(type Config (record (:host str) (:port Port) (:tls (? bool)) (:timeout :opt i64)))

(def (with-host r) ((cfg (record (:host str) &open r)) (h str)) -> (record (:host str) &open r)
  (put cfg ':host h))
```

- **Required, optional, and open fields**: `(:k T)` requires key `:k` with value type `T`. `(:k :opt T)` allows `:k` to be absent or present with value `T` (distinct from `(:k (? T))`, which requires `:k` to be present with `T` or `nil`). Records are closed (exact key set) by default; trailing `&open` admits extra keys, and `&open r` binds a header row variable with lacks checks so `with-host` returns the caller's exact record shape. Field order is irrelevant; duplicate keys and nesting deeper than 16 levels are rejected.
- **Literal vs declared records**: A non-empty `(map ':k1 v1 ...)` literal with all-distinct quoted keyword keys infers a growable closed literal record (`put` extends or replaces keys functionally; `del` removes keys functionally). A record type from an annotation is rigid: unknown-key `get`/`put`, wrong value types, and deleting a required key are static errors. `(has r ':k)` narrows an optional field to required in the true branch (dropped on `setq` or unique consumption).
- **Gradual boundaries and runtime guards**: Untyped values (`any`, bare `map`) may cast into a record only at guarded boundaries (function and lambda parameters/returns, struct/ADT fields), never at unguarded `let`/`let*`/`bind`/`match` binders or `setq`, never into a container holding a record, never into a named row `&open r`, and never when any field makes a definite effect claim. Guards check `mapp`, required keys, present optional field values, and exact map length for closed records; under `--check-contracts`, refined field aliases generate parameter `requires` and return `ensures` (skipping absent optional keys). The same holds for an inline field refinement such as `(:port (i64 p (> p 0)))`, for refined fields of a parameterized record alias `(type (Cfg a) (record (:port Port) (:val a)))`, and for refined fields nested inside nullable `(? ...)` or optional record fields (each field read is bound once, so presence narrowing applies to the predicate).
- **Unique FBIP records (`!record`)**: `(!record ...)` is a top-level affine unique record backed by `!map`. `put` updates in place (`rt_fbip_map_put`), while `del` uses persistent `rt_b_map_del` and transfers ownership of the unique handle.

### Renderer and Formatter Mapping (`alien-render`, `alien-fmt`)

`alien-render` maps closed unions, singleton symbol types and their exhaustive `case`, typed actor handles, typed `&rest` parameters, effect-parameterized declarations, length-indexed vectors (literal and length-variable), refinement types and refined `struct`/`data` fields, the exact numeric types `int` and `num`, the `trait` extensions (`:super` supertraits, default methods, parameterized impls), multi-parameter `trait` / `:where` / associated types, and structural `record` / `!record` types across all 10 targets (Python, JS, TypeScript, Rust, Go, Erlang, C++20, Swift, Kotlin, and `compact`) as follows:

- **`(or T1 T2)`:**
  - **Python:** `T1 | T2`
  - **JS (JSDoc):** `(T1 | T2)`
  - **TypeScript:** `T1 | T2`
  - **Rust:** `AlienVal<(T1, T2)>`
  - **Go:** `any /* T1 | T2 */`
  - **Erlang:** `T1 | T2`
  - **C++20:** `AlVal /* T1 | T2 */`
  - **Swift:** `Any /* T1 | T2 */`
  - **Kotlin:** `Any? /* T1 | T2 */`
  - **compact:** `(or T1 T2)` preserved
- **`(pid M)`:**
  - **Python:** `Pid[M]`
  - **JS (JSDoc):** `Pid<M>`
  - **TypeScript:** `Pid<M>`
  - **Rust:** `Pid<M>`
  - **Go:** `AlPid[M]`
  - **Erlang:** `pid()` (message type erased)
  - **C++20:** `AlPid<M>`
  - **Swift:** `Any /* pid<M> */`
  - **Kotlin:** `Any? /* pid<M> */`
  - **compact:** `(pid M)` preserved
- **`&rest (xs (list T))`:**
  - **Python:** `*xs: T`
  - **JS (JSDoc):** `...xs`
  - **TypeScript:** `...xs: readonly T[]`
  - **Rust:** `xs: Vec<T>`
  - **Go:** `xs ...T`
  - **Erlang:** `Xs` (callers pack the tail into one list)
  - **C++20:** `const std::vector<T>& xs`
  - **Swift:** `_ xs: T...`
  - **Kotlin:** `vararg xs: T`
  - **compact:** preserved verbatim
- **`(Router !io)` (from `(struct (Router !e) ...)`):**
  - **Python:** `Router`
  - **JS (JSDoc):** `Router`
  - **TypeScript:** `Router`
  - **Rust:** `Router`
  - **Go:** `Router`
  - **Erlang:** `router()`
  - **C++20:** `Router`
  - **Swift:** `Router`
  - **Kotlin:** `Router`
  - **compact:** `(Router !io)` preserved
- **`(Route str i64 !io)`:**
  - **Python:** `Route[str, int]`
  - **JS (JSDoc):** `Route<string, bigint>`
  - **TypeScript:** `Route<string, bigint>`
  - **Rust:** `Route<String, i64>`
  - **Go:** `Route[string, int64]`
  - **Erlang:** `route(string(), integer())`
  - **C++20:** `Route<std::string, int64_t>`
  - **Swift:** `Route<String, Int64>`
  - **Kotlin:** `Route<String, Long>`
  - **compact:** `(Route str i64 !io)` preserved
- **`(vec T N)`:**
  - **Python:** `Annotated[list[T], N]`
  - **JS (JSDoc):** `Array<T>`
  - **TypeScript:** `readonly T[] /* len=N */`
  - **Rust:** `[T; N]`
  - **Go:** `[]T /* len=N */`
  - **Erlang:** `list(T)` (lists carry no length)
  - **C++20:** `std::vector<T> /* len=N */`
  - **Swift:** `[T] /* len=N */`
  - **Kotlin:** `List<T> /* len=N */`
  - **compact:** `(vec T N)` preserved
- **`(f64-vec N)`:**
  - **Python:** `Annotated[list[float], N]`
  - **JS (JSDoc):** `Float64Array`
  - **TypeScript:** `Float64Array /* len=N */`
  - **Rust:** `[f64; N]`
  - **Go:** `[]float64 /* len=N */`
  - **Erlang:** `list(float())`
  - **C++20:** `std::vector<double> /* len=N */`
  - **Swift:** `[Double] /* len=N */`
  - **Kotlin:** `DoubleArray /* len=N */`
  - **compact:** `(f64-vec N)` preserved
- **`'ok`:**
  - **Python:** `Literal["ok"]`
  - **JS (JSDoc):** `"ok"`
  - **TypeScript:** `"ok"`
  - **Rust:** `Symbol /* 'ok */`
  - **Go:** `AlSym /* 'ok */`
  - **Erlang:** `ok`
  - **C++20:** `AlSym /* 'ok */`
  - **Swift:** `String /* 'ok */`
  - **Kotlin:** `String /* 'ok */`
  - **compact:** `'ok` preserved
- **`(or 'get 'post 'put 'delete)`:**
  - **Python:** `Literal["get", "post", "put", "delete"]`
  - **JS (JSDoc):** `("get" | "post" | "put" | "delete")`
  - **TypeScript:** `"get" | "post" | "put" | "delete"`
  - **Rust:** `Symbol /* 'get | 'post | 'put | 'delete */`
  - **Go:** `AlSym /* 'get | ... */`
  - **Erlang:** `get | post | put | delete`
  - **C++20:** `AlSym /* 'get | ... */`
  - **Swift:** `String /* 'get | 'post | 'put | 'delete */`
  - **Kotlin:** `String /* 'get | 'post | 'put | 'delete */`
  - **compact:** preserved verbatim
- **`(f64-vec N)` with a header length variable:**
  - **Python:** `Annotated[list[float], "N"]`
  - **JS (JSDoc):** `Float64Array`
  - **TypeScript:** `Float64Array /* len=N */`
  - **Rust:** `Vec<f64> /* len=N */`
  - **Go:** `[]float64 /* len=N */`
  - **Erlang:** `list(float())`
  - **C++20:** `std::vector<double> /* len=N */`
  - **Swift:** `[Double] /* len=N */`
  - **Kotlin:** `DoubleArray /* len=N */`
  - **compact:** `(f64-vec N)` preserved
- **`(type Port (i64 p (and (>= p 1) (<= p 65535))))`:**
  - **Python:** `type Port = Annotated[int, "refine p: ..."]`
  - **JS (JSDoc):** `/** @typedef {bigint} Port */`
  - **TypeScript:** `export type Port = bigint /* refine p: ... */;`
  - **Rust:** `pub type Port = i64 /* refine p: ... */;`
  - **Go:** `type Port = int64 /* refine p: ... */`
  - **Erlang:** `% refine p: ...` line above `%% -type port() :: integer().`
  - **C++20:** `using Port = int64_t /* refine p: ... */;`
  - **Swift:** `typealias Port = Int64 /* refine p: ... */`
  - **Kotlin:** `typealias Port = Long /* refine p: ... */`
  - **compact:** preserved verbatim
- **`int`:**
  - **Python:** `int`
  - **JS (JSDoc):** `bigint`
  - **TypeScript:** `bigint`
  - **Rust:** `AlienInt` (`i128` alias)
  - **Go:** `AlInt` (`int64` alias)
  - **Erlang:** `integer()`
  - **C++20:** `AlInt` (`int64_t` alias)
  - **Swift:** `Int`
  - **Kotlin:** `Long`
  - **compact:** `int` preserved
- **`num`:**
  - **Python:** `int | float`
  - **JS (JSDoc):** `(bigint | number)`
  - **TypeScript:** `(bigint | number)`
  - **Rust:** `AlienNum` (enum)
  - **Go:** `any`
  - **Erlang:** `number()`
  - **C++20:** `AlVal`
  - **Swift:** `Any`
  - **Kotlin:** `Any?`
  - **compact:** `num` preserved
- **`(trait (Ord a) :super (Eq a) ...)`:**
  - **Python:** `class Ord[A](Eq[A], Protocol)`
  - **JS (JSDoc):** `@see Eq` supertrait lines
  - **TypeScript:** `interface Ord<A> extends Eq<A>`
  - **Rust:** `pub trait Ord: Eq`
  - **Go:** supertrait impls embedded with type arguments
  - **Erlang:** `% Supertraits:` note
  - **C++20:** `concept Ord = Eq<A> && requires ...`
  - **Swift:** `protocol Ord`
  - **Kotlin:** `interface Ord<A>`
  - **compact:** `:super` preserved
- **`(def m ...)` default in a `trait`:**
  - **Python:** concrete `Protocol` method
  - **JS (JSDoc):** frozen `OrdDefaults` object
  - **TypeScript:** `export const OrdDefaults`
  - **Rust:** default method in the trait
  - **Go:** `OrdDefaults[A]` struct embedded by each impl
  - **Erlang:** `% -optional_callbacks` plus default function
  - **C++20:** constrained template default
  - **Swift:** private `ordDefaultM` helper + forwarding method
  - **Kotlin:** private `ordDefaultM` helper + forwarding method
  - **compact:** preserved verbatim
- **`(impl ((a Ord)) (Ord (list a)) ...)`:**
  - **Python:** `class Ord_list_a[A: Ord]`
  - **JS (JSDoc):** `@template` on the frozen impl object
  - **TypeScript:** generic factory returning `Ord<readonly A[]>`
  - **Rust:** `impl<A: Ord + Clone> Ord for Vec<A>`
  - **Go:** explicitly instantiated generic impl struct
  - **Erlang:** guard-based dispatch plus `% requires:` notes
  - **C++20:** constrained template overloads
  - **Swift:** top-level `func` methods over `[A]`
  - **Kotlin:** top-level `fun` methods over `List<A>`
  - **compact:** preserved verbatim
- **`(trait (Convert a b) (:type Elem) ...)`:**
  - **Python:** `class Convert(Protocol[A, B, Elem])`
  - **JS (JSDoc):** `@template A, B, Elem` frozen witness
  - **TypeScript:** `interface Convert<A, B, Elem>`
  - **Rust:** `pub trait Convert<B> { type Elem; ... }`
  - **Go:** `type Convert[A any, B any, Elem any] interface`
  - **Erlang:** `% trait Convert(A, B)` + `% type Elem`
  - **C++20:** `template <typename A, typename B> struct Convert;`
  - **Swift:** `protocol Convert { associatedtype A; associatedtype B; associatedtype Elem }`; witness `enum Convert_i64_str: Convert`
  - **Kotlin:** `interface Convert<A, B, Elem>`; `object ConvertI64Str : Convert<Long, String>`
  - **compact:** preserved verbatim
- **`(record (:host str) (:timeout :opt i64) &open r)`:**
  - **Python:** `Annotated[dict[Any, Any], "record ... open"]`
  - **JS (JSDoc):** `Map<symbol, *>`
  - **TypeScript:** `ReadonlyMap<unknown, unknown>` (closed: `AlRecord<{...}>`) with typed accessors
  - **Rust:** `HashMap<Val, Val> /* record ... */`
  - **Go:** `map[any]any /* record ... */`
  - **Erlang:** `#{':host' := string(), ':timeout' => integer(), _ => term()}`
  - **C++20:** `AlMap /* record ... */`
  - **Swift:** `[AnyHashable: Any] /* record ... */`
  - **Kotlin:** `Map<Any, Any?> /* record ... */`
  - **compact:** preserved verbatim

Swift and Kotlin (the remaining two of the 10 targets) map multi-parameter traits and records to `protocol Convert { associatedtype A; associatedtype B; associatedtype Elem; ... }` / witness `enum Convert_i64_str: Convert` / `[AnyHashable: Any] /* record ... */` (Swift) and `interface Convert<A, B, Elem>` / `object ConvertI64Str : Convert<Long, String>` / `Map<Any, Any?> /* record ... */` (Kotlin).

**Range limits of the `int` views.** Python, JS, TS and Erlang represent an exact integer exactly. Rust spells `int` as `AlienInt` (`i128`): `int` arithmetic is checked and panics past the `i128` range, and an integer literal outside it is a compile error. C++20 spells it as a 64-bit `AlInt` (`int64_t`): arithmetic is checked and throws `std::overflow_error` past the `int64_t` range, as does evaluating a larger literal. Go spells it as a 64-bit `AlInt` (`int64`): arithmetic is checked and panics past the `int64` range, and a larger literal is a compile error. Each target's rendered preamble states its own limit, so a view can never silently return a truncated answer.

**Mixing exact and floating point in a `num`.** A `num` holds either an exact integer or an `f64`, and mixing the two in arithmetic is a type error in Alien itself (`(+ 1 2.5)` fails with `Expected integer`). Each view reproduces that failure rather than silently coercing: a `TypeError` in JS, TS and Python, `badarith` in Erlang, a panic in Rust and Go, and `std::domain_error` in C++20. Only `+`, `-` and `*` route through the checked helpers; `/` and `mod` are unchanged. The exact-integer side of a `num` carries the same range limits as `int` in Rust, C++20 and Go.

The Rust `AlienInt` alias and `AlienNum` enum, and the C++20 and Go `AlInt` aliases, are emitted only in files whose types or calls actually use them, never because the name appears in a comment or a string literal.

Rust and Erlang have no variadic calls, so a call to a variadic function packs its trailing arguments into the single tail argument those views declare (`sum_all(1, vec![2, 3])`, `sum_all(1, [2, 3])`); Python, JS, TS, and Go call such functions natively.

Effect arguments are erased in every target view because they have no value representation, while the `compact` view preserves the source spelling. Targets whose type system cannot carry a length (TypeScript, Go, C++20) keep it in a `/* len=N */` comment, Python uses `Annotated`, and Rust lowers a **literal** length-indexed vector to a native fixed-size array.

**Wave-T18 Pillar A forms.** Record patterns render as a map-kind test plus key-presence tests (a default is computed only when its key is absent), type patterns as the target's runtime type test (`(: n i64)` keeps the 61-bit range: Python `type(v) is int and -(1 << 60) <= v < (1 << 60)`, so `bool` is excluded; JS/TS a `bigint` range test; Erlang `is_integer(V) andalso V >= -(1 bsl 60) andalso V < (1 bsl 60)`), a typed match falls through to the target's `Match failure` error, and `if-some` / `if-match` become the target's optional binding (`if let`, `?.let`, `case ... of nil`). A construct a view cannot express reports `render: <construct> is not supported in <target>` instead of emitting wrong code (Erlang string type patterns, erased universal-value arithmetic in Rust, Go, Swift and Kotlin). `alien-fmt` keeps a record pattern on one line when it fits (else one field per line) and `(: p T)` on one line.

**Wave-T12 forms.** Three details are worth knowing when reading these views:

- **A length variable is erased from the generic parameter list, not merely commented.** `(def (dot N) ((a (f64-vec N)) (b (f64-vec N))) -> f64 ...)` renders with `N` gone from the target's own type parameters, because leaving it would break every call site (Rust `E0282 type annotations needed`, Go `cannot infer N`); the length survives as `/* len=N */` or as Python's `Annotated[..., "N"]`. A header parameter counts as a length variable only when the signature uses it solely in length slots, so `(def (pick a N) ((xs (vec a N))) -> (vec a N) xs)` renders `func pick[A any](xs []A /* len=N */) []A /* len=N */` with the element parameter kept and `N` erased. Because an Alien `f64-vec` value renders as `Vec<f64>`, a symbolic length in Rust stays `Vec<f64> /* len=N */` rather than a `const N: usize` array, which no call site could satisfy.
- **JavaScript carries no `/* len=N */` and no refinement comment.** JS types live only inside `/** ... */` JSDoc, where a nested `*/` would close the comment, so the JS view drops them exactly as it already drops a literal `len=4`.
- **Erlang carries a refinement only above a `type` alias.** Erlang has no block comment and no inline comment, so a nested type position cannot hold one; an alias gets a `% refine ...` line, and a `struct` or `data` field refinement renders as the bare base type. Erlang is the one target whose own type language expresses singleton unions natively, as the atom union `get | post | put | delete`.

Python, JS and TypeScript spell a singleton union as a string literal union because those views already spell the `sym` type as `str` / `string`, while symbol values are `_AlSym` and `Symbol.for(...)`. Rust, Go and C++20 keep `Symbol` / `AlSym` and carry the member list in a comment.

`alien-fmt` formats all of these constructs idempotently and never folds or discovers macros out of them, including `:super` clauses, default trait methods, parameterized and N-ary `impl` headers, `(:type ...)` entries, `:where` constraints (wrapped one per line under the first when over budget), and `(record ...)` / `(!record ...)` types (wrapped one field per line with `&open [r]` last). For the 10-target `alien-render` mapping and `alien-fmt` guarantees covering `trait`, `impl`, associated types, records, and constrained generic headers, see [Compiler Internals: Toolchain Support for Traits & Constrained Generics](internals.md#toolchain-support-traits--constrained-generics-alien-render-alien-fmt).

### Opt-In Strict Typing (`--strict-types`)

`--strict-types` sits at the opposite end of Alien's checking continuum from `--no-typecheck`:

```text
--eval-fast / --fast  <->  --no-typecheck  <->  default gradual typing  <->  --strict-types  <->  --check-contracts / --verify / Lean 4
```

When `--strict-types` is passed, the compiler enforces complete static annotations across all user code:

- **Explicit user signatures**: Rejects any unannotated parameter or missing `-> RetType` on user `def`/`def-`/`defun`/`defun-local` definitions.
- **Macro expansion**: Macro bodies and helpers used only at expansion time run in a capability-free scratch compile without `--strict-types`. Definitions that remain in the expanded program, including definitions emitted by macros, still have to pass strict typing. Source names cannot opt a program out of strict checking.
- **No `any` escape hatch**: Rejects explicit `any` or `t` in user signatures, `struct`/`data` fields, `(type ...)` targets, and inline `let`/`bind`/`lambda` annotations.
- **No unparameterized containers or generics**: Rejects bare `vec`, `vector`, `list`, `map`, `pair`, `pvec`, `fn`, `function`, `future`, `tuple`, `pid`, and unparameterized generic user types (requiring e.g. `(vec i64)`, `(map str i64)`, `(fn (i64) i64 !pure)`, `(future i64)`, `(pid Msg)`, `(Option i64)`).
- **No unconstrained untyped lambdas**: Requires explicit parameter types on `lambda` unless every parameter type is constrained by a concrete expected `(fn (E ...) R)` context.
- **No bare `fn` joins**: Rejects a branch join of two functions whose parameter types admit no common argument (`(if c f1 f2)` of `f1 ((x i64))` and `f2 ((x str))`): the gradual result, a bare `fn`, would check no argument of its calls.
- **CLI compatibility**: Conflicts with `--no-typecheck`. Supported across `alien` (`-O1`, `-O2`, both targets), `alien-run` (separate `strict` cache key), warm daemon RPC (`--fast`, `--eval-fast`), `--jit-aln`, `--sandbox`, `--safe-jit`, `--emit-air`/`--emit-air-l`, `--verify`, and `--verify-native`. See [CLI & Tooling: `--strict-types` Reference & Compatibility](cli-and-tooling.md#--strict-types-reference--compatibility).

### Type Aliases (`type`)

`(type Alias Target)` and parameterized `(type (Alias tp1 ...) Target)` define zero-cost type synonyms:

```lisp
(type Score i64)
(type Env (map str i64))
(type (Table v) (map str v))
(type (Predicate a) (fn (a) bool))

(struct Player (s Score))   ; still unboxed RAW_I64_STRUCT!
```

TypeScript rendering (`--render ts`):

```ts
export type Score = bigint;
export type Env = ReadonlyMap<string, bigint>;
export type Table<V> = ReadonlyMap<string, V>;
export type Predicate<A> = ((a0: A) => boolean);

export interface Player {
  readonly s: Score;
}
```

- **Zero runtime cost & raw-struct preservation**: Aliases expand before `struct` and `data` lowering, so numeric aliases like `(type Score i64)` or `(type Coord f64)` preserve unboxed `RAW_I64_STRUCT` and `RAW_F64_STRUCT` storage.
- **Static validation**: Expansion is capture-avoiding and statically rejects cyclic aliases, arity mismatches, and collisions with existing types or builtins.
- **Modules & interfaces**: Type aliases can be defined in `(module ...)` blocks, listed in `(export ...)`, imported qualified or unqualified (e.g., `(mt/MTable mt/MScore)`), and serialized through `XIF1` interfaces.

### Refinement Type Aliases (`type` with a binder)

A type alias may carry a predicate over a binder, which makes it a **refinement alias**: the alias still compiles
to its base type, and every binder annotated with it gains the predicate as a contract.

```lisp
(type Port (i64 p (and (>= p 1) (<= p 65535))))
(type Port2 (i64 p (>= p 1) (<= p 65535)))   ; several predicates mean their conjunction
(type NonNeg (i64 n (>= n 0)))
(type NonEmptyStr (str s (> (len s) 0)))
(type PrivPort (Port p (<= p 1023)))         ; chained: conjoins Port's predicate with its own
```

- **Desugaring**: `(def f ((x Port)) -> Port body)` keeps the base type `i64` on both sides and synthesizes
  `(requires (and (>= x 1) (<= x 65535)))` for the parameter and `(ensures (and (>= result 1) (<= result 65535)))`
  for the return, by capture-avoiding substitution of the binder. It runs before type-alias expansion, and so
  before contract lowering, on `def`, `def-`, `defun`, `defun-local` and `lambda`.
- **Stacking**: an inline refinement written on a refined alias conjoins both predicates, so
  `(def f ((x Port (> x 1023))) ...)` requires the port range **and** the extra bound. A two-element return over a
  refined type checks both as well: `-> (Port (< result 100))`, `-> ((i64 q (> q 0)) (< result 10))` and a nullable
  `-> ((? Port) pred)` head conjoin the head's predicate ahead of `pred`, on trait methods too. Its predicate slot
  holds a call form or the bare `result`: any other atom leaves the annotation the type application it spells, so
  `-> (Port i64)`, `-> (Port "hello")`, `-> (Port x)` and `-> ((i64 q (> q 0)) b)` are rejected in every build and
  tool, on a `lambda` and a trait method too. A quoted datum is a singleton type, never a predicate, so
  `-> (Port 'foo)` and `-> (i64 'foo)` are rejected as well. Only a 0-arity type named `result` makes `result` a
  type argument: beside a parameterized `(Result a e)`, as `lib/result.aln` declares, `-> (Port result)` is the
  refinement.
- **Grammar**: `(Base binder pred ...)`, at least one predicate, each predicate a call form. `Base` is a symbol
  naming an atomic type, a 0-arity declared type or another alias, never a type that takes arguments, so
  `(map k (vec k))` and `(fn (a) bool)` stay ordinary type applications. The binder is a plain variable symbol
  scoped per declaration (not a nominal `struct`/`data` name, builtin, or type parameter, so sibling and
  chained aliases such as `(type P (i64 p (>= p 1)))` and `(type Q (i64 p (<= p 10)))` coexist cleanly across
  the compiler, `alien-verify`, `alien-lean`, and `alien-opt`).
- **Generic scopes**: a type parameter of the enclosing generic `def`, `struct` or `data`, `trait` or parameterized
  `impl` always names that parameter, even where a refined alias shares its spelling: beside
  `(type E (i64 p (even-p p)))`, `(def (id E) ((x E)) -> E x)` gets no `even-p` contract, and a type parameter is
  never a refinement `Base` or binder. Under `(def (f E) ...)` the spec `(i64 E (> E 0))` is the type application it
  spells and is rejected for its arity wherever it is written: a return, a `list` / `fn` / `?` / `values` argument,
  a field, an alias body or a typed `let` / `bind` binder alike, inside an inline spec's predicate too. A generic
  struct's parameter is no type parameter of a plain `def`, where the same spec is a refinement. A generic alias
  `(type (W a) ...)` carries no refinement, so `(W i64)` is its plain expansion. Only a declaration opens type
  parameters: a top-level form or a member of an `impl` / `trait` body. In an expression, `(data (+ 0 E) ...)` or
  `(type ...)` calls a local of that name, and its arguments are ordinary code with every guard and check.
- **Validation**: a cyclic refined alias, a non-variable binder, and a predicate that names a refined, record,
  container or plain alias (it would re-enter the alias being expanded, or its own check would go unlowered) are all
  rejected. The field specs of a record alias `(type E (record ...))`, its container fields included, may name a
  refined alias, as in `(:k (i64 p (let (((z Even) p)) t)))`, or a container alias, whose check then runs wherever `E`
  is checked (a `let`, `bind` or `lambda` binder included), but no record alias, `E` itself included, and no container
  alias that reaches one; the element specs of a container alias may name a refined alias but no container or record
  alias. An alias whose types reach it again (`(:next :opt (? L))` in `L`, `(type A (map str A))`) is the cyclic alias
  it spells, while one an alias reaches twice (`X` in `(type A (map X X))`) is no cycle.
  Predicates are ordinary pure expressions, so an effectful call inside one fails the capability check instead of
  smuggling an effect into a contract. A predicate reads only its binder, the names it binds itself and function
  names: any other free value name would read whatever the use site binds under it, so it is rejected, inside a
  container, nullable or record alias target too, inside the spec of a nested `lambda` parameter or return (through any
  `(? ...)`, the fields of a `(record ...)`, the elements of a container, an inline `(x T pred)` slot and the predicate
  of a two-element `-> (Port (= result y))` return) and of a typed `let` / `let*` / `par-let` / `bind` / `mv-let`
  binder too. The capture check reads the binders of `let`, `let*`, `par-let`, `lambda`, `bind`, `mv-let`, `case`,
  `match` and `recv-match` (a pattern variable is a binder, a literal or constructor is not); a form it does not model,
  such as `for`, has all of its arguments read as expressions, so its binder is a free name and fails closed. The
  field specs of a record alias take the same check, since the alias is expanded at every use site, and a generic
  record alias's field specs are checked against its type parameters at the declaration: a nested binder `a` under
  `(type (R a) ...)` is rejected for its arity there, whether or not `R` is used.
- **Use-site hygiene**: an alias predicate runs where its contract is checked, so no local binding there may share
  the name of a function it calls: a parameter, a field, a `lambda` binder, or a typed `let` / `let*` / `par-let` /
  `bind` / `mv-let` binder named `even-p` beside an `Even` annotation is rejected ("rename that local"). Each binder is
  checked under the names its check sees: a parallel `let` binder under the outer scope and itself, a `let*` binder
  under the binders before it, and a `bind` variable under all of the variables. An inline spec's predicate is code
  checked the same way, through any `(? ...)`, the fields of a `(record ...)`, the elements and keys of a container,
  and both halves of a two-element `(T pred)` return: a refined `lambda` or typed binder nested in it may not call a
  local of the enclosing scope either. A record field typed with a refined alias,
  `(r (record (:port Even)))`, is checked as `(x Even)` is, and so are a container whose element or key type is one,
  `(v (vec Even))`, every element check of a container alias, `(v Evens)`, and a refined `lambda` or typed binder
  nested in a record alias's field specs or a container alias's element specs wherever a binder is typed with the
  alias; the calls a record alias's field
  specs make directly, and an element check a write into a refined container runs at the write, are not yet (see
  [Known Issues](internals.md#known-issues--open-work)).
- **Where a refinement is carried**: `def` / `def-` / `defun` / `defun-local` parameters and returns (including
  nullable `(? Port)` and multi-value returns `-> (values Port Port)`), `impl` method parameters and returns, `trait`
  required and default method parameters and returns, `lambda` parameters and returns, typed `let` / `let*` / `bind` /
  `mv-let` binders, and `struct` / `data` fields. Nullable `(? Port)` is also proved in `alien-verify` and
  `alien-lean`.
- **Container elements**: a refined element (or map key) type in `(list Port)`, `(vec Port)`, `(pvec Port)`,
  `(map K Port)`, `(map Port V)`, a length-indexed `(vec Port 4)`, a nested or nullable container
  (`(vec (list Port))`, `(? (list (? Port)))`), an inline element spec (`(list (i64 q (> q 10)))`) or a container
  alias, chained or nullable (`(type Ports (vec Port))`, `(type MorePorts Ports)`, `(type OptPorts (? (vec Port)))`),
  checks every element in each of the positions above, through a tail-recursive all-elements loop the desugaring
  appends (`__xa_ref_all_list`, `__xa_ref_all_vec`, `__xa_ref_all_pvec`, `__xa_ref_all_map`). A write into a binder
  whose declared type is such a container (`vec-set`, `put`, `map-put`, `pvec-set`, `pvec-push`, `map-merge`, also
  through `funcall`, on a parameter, a typed `let` / `lambda` binder or an untyped `let` alias of one, named
  directly or through `progn`) checks the written element and key the same way; a value written through any
  other receiver expression is checked at the next refined boundary it reaches. The check runs on
  every call, self-recursive calls included, so a recursive walk over a refined list costs quadratic time under
  `--check-contracts`. A refined element inside a unique `(!vec Port)` / `(!map K Port)` is rejected.
- **Trait methods**: a refinement on a required `(m ((x T) ...) -> R)` or default `(def m ...)` trait method
  becomes a `requires` / `ensures` clause the trait carries onto every impl of the method, written or inherited,
  whose signature is compared with the base types. The clause runs inside the impl, so an impl parameter may not
  share the name of a function a carried clause calls (`(even-p i64)` beside a trait parameter typed `Even` is
  rejected) or of any other free name it reads, a function passed by value as in `(funcall even-p y)` included; a
  trait parameter's own name may, since the clause rebinds it to the impl argument in its slot. A nullary ADT variant
  in a carried `match` is a constructor, so the call `(F1)` in its arm is a name an impl parameter `F1` would
  capture. A plain two-element `-> (T pred)` return is part of the signature, so an impl restates it exactly and may
  not add one.
- **Data is not code**: quoted data, vector literals and the template part of a `quasiquote` are data inside a
  predicate and inside the code a refinement guards, never a reference, a call or a `lambda`; only a quasiquote's
  `,` / `,@` holes are code, the holes of a vector template `` `#(a ,x) `` included.
- **Cost**: predicates are contracts, so they are erased unless `--check-contracts` is passed; the alias itself is
  always zero cost, and the generated element loops are pruned from a build without contracts. A `lambda` binder
  is the one exception: its refinement rides the lambda's always-on parameter type guard, so it is checked in every
  build. An inline predicate may also be written directly on a `lambda` binder (`(lambda ((x Port (> x 1023)))
  ...)` or `(lambda ((x i64 (> x 0))) ...)`), with the same always-on check.
- **Modules and separate compilation**: a refined alias may be declared and exported inside a `(module ...)` block
  and used across separately compiled units. The predicate crosses the unit boundary in slot 5 of the alias's
  `__xa_type_meta` interface record (`(refine (p pred ...) ...)` for a refined, chained or plain alias of a refined
  one, `(ctr T)` for a container, nullable or record alias whose target carries a refinement), which the importing
  unit and `alien-link` both validate strictly (binder, predicate grammar, free variables, reserved names), so an
  importing unit keeps the predicate on every position above. A helper function a predicate calls travels with the
  alias (the linker adds its signature stub and extern), and an alias a middle unit writes over a first unit's
  refined alias resolves in the importer through the interface targets.
  An exported refined or record alias whose predicates or field specs call a helper the
  module keeps private is rejected at module load. Inside a module, a private helper a predicate calls names the
  module's helper wherever the spec is written, behind `(? ...)`, in a `(values ...)` slot, in a `(record ...)` field,
  in a container's element types (a `def` or `lambda` return `-> (vec E)`, `(list E)` or `(pvec E)` too)
  and in the head of a two-element `(T pred)` return included (a required trait method's return too, and every spec a
  module macro's template emits, beside an unquoted predicate as in `-> ((i64 p (pos-p p)) ,pred)` and under an
  unquoted parameter or binder name `(,v T)`), and a parameter, local or typed `let` binder of the same name stays that
  local; a typed binder is in scope for its own spec. A call form behind an unquoted return head, `-> (,ty (pos-p x))`, is a
  refinement predicate unless its head names a type, `record` or a record key, whether or not it mentions `result`:
  `-> (,ty (Box Result))` stays a type application and `-> (,ty (:port T))` a record field. Every type after an
  unquoted head, in a return, a parameter, a typed `let` or a record field, is read as a type, so the spec in
  `-> (,ty (i64 p (pos-p p)) i64)` names the module's helper once `,ty` makes it `(? spec)`, `(values ...)` or
  `(record ...)`. Beside a 0-arity type named `Result`, a compound-head `((? Port) result)` return is the invalid type
  it spells in a module as at top level. Likewise a container return whose element types reach a spec reading
  `result`, `-> (vec (i64 p (> p (len result))))`, is the container type it spells there, in both tools (its binder
  `p` is never a module helper of that name), while `-> (vec (non-empty result))` stays a `(T pred)` return.

### Struct and ADT Field Invariants

A `struct` or `data` field may name a refined alias or carry an inline refinement, which turns the field
predicate into contracts on the generated helpers:

```lisp
(struct Endpoint (host NonEmptyStr) (port Port))
(struct Interval (lo i64) (hi (i64 h (>= h 0))))
(data Bounds (Range (lo NonNeg) (hi NonNeg)) (Empty))
```

- The constructor (`make-endpoint`, `make-interval`, `Range`) gets a `requires` for every refined field.
- The functional updater (`endpoint-with-port`, `interval-with-hi`) gets a `requires` for the updated field.
- The accessor (`endpoint-port`, `interval-hi`) gets an `ensures` on its result, so a forged value is caught at
  the read.
- A field invariant is ordinary code: a typed `let`, `bind`, `match` or `->>` in it is expanded in every generated
  helper exactly as in a `def`'s contracts.
- **Both accessors and ADT `match` binders carry field invariants in verification (Wave-T14-1)**: `alien-verify` and `alien-lean` propagate declared `struct` and `data` field invariants (refined aliases, inline refinements, and closed-symbol unions, including generic instantiations such as `(Result Port str)`) through both generated accessors and ADT **`match` pattern binders**:

  ```lisp
  (type Port (i64 p (and (>= p 1) (<= p 65535))))
  (struct Endpoint (host str) (port Port))
  (data Span (Range (lo Port) (hi Port)))

  (def pget ((e Endpoint)) -> i64 (ensures (>= result 1)) (endpoint-port e))          ; proved
  (def mk ((a Port) (b Port)) -> Span (Range a b))                                    ; proved
  (def plo ((s Span)) -> i64 (ensures (>= result 1)) (match s ((Range lo hi) lo)))    ; proved
  ```

  In `alien --verify`, a refined `data` field lowers to a Lean subtype so `match` binders automatically carry its predicate and every typed constructor call must prove its argument. Both verifiers still fail closed on unextracted or untyped paths that could forge an invariant-carrying record (top-level expressions, effectful or untyped functions invoking proof-carrying constructors, or raw `vec-set`/`put`; see [Verification & Security](verification-and-security.md#1-contracts--inline-refinements)).

Under `--check-contracts`, `(make-endpoint "" 80)`, `(make-endpoint "ok" 0)` and
`(endpoint-with-port ep 70000)` all trap with `Contract violation: requires in <helper>` at `-O1`, `-O2`, GC64K
and on AArch64.

### Static Struct Encapsulation

`vec-set` and `put` may no longer write into a value whose static type is a declared `struct` or `data` type:

```lisp
(struct Pt (x i64) (y str))
(def bump ((p Pt)) -> Pt (vec-set p 1 42))
;; Type error: vec-set cannot mutate or forge struct/ADT value of type pt; use constructor or pt-with-<field>
```

Use the constructor or the generated `<T>-with-<field>` updater instead (the updater rebuilds the value with the
type's constructor, so it needs no exemption). This closes the statically visible forgery route, where a raw
store produced a tagged value that no constructor could build (a wrong field type, an out-of-range or dynamic
index, an overwritten tag, or an ADT whose variant is not statically known) and, with field invariants, a value
that skips the updater's `requires`. Real `vec` and `(vec T)` values are unaffected. A value first laundered
through an `any`-typed or `vec`-typed parameter, a higher-order `(funcall vec-set ...)`, and `--no-typecheck`
are outside the check; see [Known Issues](internals.md#known-issues--open-work).

### Immutable Records (`struct`)

`(struct Name (field1 Type1) ...)` defines an immutable typed record, optionally parametric as `(struct (Box a) (val a))` (TypeScript: `export interface Point { readonly x: number; readonly y: number }` and `export interface Box<A> { readonly val: A }`).

Defining `(struct Point (x f64) (y f64))` generates:

- Constructor: `(make-point x y)`
- Predicate: `(point-p v)`
- Field accessors: `(point-x p)`, `(point-y p)`
- Functional updaters: `(point-with-x p nx)`, `(point-with-y p ny)`

**Field-spec validation**: every field must be a bare name or a 2-element `(name Type)` list, and field names must be unique (case-insensitively); `data` variants also reject the reserved names `nil`, `t` and `_`. The checks apply identically at top level, inside `(module ...)` blocks (module expansion keeps malformed specs verbatim instead of truncating them) and to macro-generated declarations. A struct or data type name may be declared only once, and a struct and a data type cannot share a name. `alien-eval` reports the compiler's exact errors for all of these (e.g. `Struct error: duplicate field name a in foo`, `Data error: invalid field specification in m/foo/m/a`, `Struct error: duplicate struct type foo`).

**Unboxed numeric structs**:
- Structs whose fields are all `f64` compile to unboxed **`RAW_F64_STRUCT`** storage.
- Structs whose fields are all `i64` compile to unboxed **`RAW_I64_STRUCT`** storage.
  - Raw all-`i64` structs accept the full signed 64-bit integer range (`-2^63 .. 2^63 - 1`).
  - Passing a non-integer raises `Type error: expected i64, got <type>`.
  - Passing an integer outside the signed 64-bit range raises `i64 overflow: value is outside the 64-bit raw i64 range (...)` from both the constructor and every `-with-` updater.
- **Subtag-exact predicates & `match`**: The generated `<struct>-p` predicate and every struct `match` arm check the exact storage layout: a raw struct must carry its raw header subtag (`120` for `RAW_F64_STRUCT`, `152` for `RAW_I64_STRUCT`), and a boxed struct must be a plain vector (subtag `104`) of the right length and tag. A forged `(vec '__struct_point 1.0 2.0)` is therefore not a `point`: `point-p` returns `nil` and `match` falls through to the next arm. Likewise, a raw struct never satisfies a boxed struct's predicate. The checks are identical on x86-64, AArch64, `alien-eval`, and in the Lean 4 model.

### Algebraic Data Types (`data`) & Exhaustive `match`

`(data ...)` defines concrete or parametric algebraic data types with unification type checking, extracting directly to native Lean 4 `inductive` types. A type name may be declared only once and cannot name both a `struct` and a `data` type in the same module:

```lisp
(data (Option a)
  (None)
  (Some (val a)))

(data (Result ok err)
  (Ok (val ok))
  (Err (msg err)))

(def score-result ((opt (Option (Result i64 str)))) -> (i64 (>= result 0))
  (match opt
    (None 0)
    ((Some (Ok n)) :when (and (> n 10) (<= n 1000)) (* n 2))
    ((Some (Ok n)) :when (> n 0) n)
    ((Some (Ok _)) 0)
    ((Some (Err _msg)) 0)))
```

TypeScript rendering (`--render ts`, using tagged unions) and Rust mental model (native `enum` + guarded `match`, plus Lean 4 for the `>= 0` refinement):

```ts
export type Option<A> = { tag: "None" } | { tag: "Some"; val: A };
export type Result<Ok, Err> = { tag: "Ok"; val: Ok } | { tag: "Err"; msg: Err };
```

```rust
// Rust expresses ADTs and `:when` guards directly (refinement `result >= 0` is verified in Lean 4):
pub enum Option<A> { None, Some(A) }
pub enum Result<Ok, Err> { Ok(Ok), Err(Err) }

pub fn score_result(opt: Option<Result<i64, String>>) -> i64 {
    match opt {
        Option::None => 0,
        Option::Some(Result::Ok(n)) if n > 10 && n <= 1000 => n * 2,
        Option::Some(Result::Ok(n)) if n > 0 => n,
        Option::Some(Result::Ok(_)) => 0,
        Option::Some(Result::Err(_msg)) => 0,
    }
}
```

`match` supports:
- **Deep nested patterns** over ADTs, `cons` pairs, `vec` structures, wildcard `_`, variable binders, and literals (including `f64` literals compared with `equal`).
- **`:when` guards** for conditional arms (guarded arms do not satisfy exhaustiveness on their own, so a fallback arm is required).
- **Non-duplicating `or`-patterns** such as `(or (cons 'err _) (cons nil _) (vec 'err _))` (capped at `64` `or`-branches in sandboxed compilations).
- **Static exhaustiveness checking** across nested ADT patterns and **O(1) grouped ADT jump tables** in codegen.
- **Validated before anything runs**: duplicate arms, constructor field counts, binder and `or`-pattern rules, unreachable arms and exhaustiveness are checked statically in every mode, including functions and branches that never execute; `alien-eval` runs the same checks (for `recv-match` too) before evaluating, with identical diagnostics. A nested ADT field is a closed domain only through its declared field type or a typed, never-rebound scrutinee parameter; a type parameter, an untyped scrutinee, or a data name inside an alias body (which the alias pass wraps as `(struct Name)`) leaves it open, so such a match needs a wildcard arm.
- **Proper-list patterns only**: a dotted compound pattern such as `(cons a . b)` or `(Some . x)` is a compile error (`match: invalid pattern list`, or `match: invalid or pattern` for a dotted `or`).
- **Typed ADT binders**: a variable bound by an ADT variant pattern takes the field's declared type, exactly as the generated accessor `(<Variant>-<field> v)` would type it: a monomorphic field type, a generic field instantiated by the matched value's type arguments (`(Ok v)` on a `(Result (or 'get 'post) str)` binds `v : (or 'get 'post)`, also when the scrutinee is a call or a nested field), and an effect-parameterized field keeps its effect (a callback bound out of a `(Box !io)` charges `!io` when called). So an exhaustive `case` on a closed-union binder needs no catch-all, and misusing a binder (`(string-length n)` for `n : i64`) is a static type error. For a generic ADT, the catch-all can be dropped only when the instantiation is visible to the mono pass too: the scrutinee is a typed, never-rebound parameter (or a nested field of one); a call result such as `(match (parse x) ...)` still types its binders, but a `case` on its union payload keeps a `t` arm. Binders cost nothing at run time: the type rides a marker that the checker reads and strips before code generation, so the generated code is byte-identical to an untyped binder. An untyped field, an `or`-pattern binder and a scrutinee of unknown type bind as before (the accessor's own erased typing).
- **Lexically scoped binders**: every variable a pattern binds, at any nesting depth (for example `n` in `((Some (cons n _)) ...)`), shadows same-named functions and macros in its `:when` guard and arm body. Only a bare top-level `else` clause head is a catch-all; an `else` nested inside a pattern is an ordinary binder.

### Record and Type Patterns

Two pattern heads match structure and runtime type in any pattern position, nested inside `cons`, `list`, `vec`, struct, variant and `or` patterns and inside each other:

```lisp
(type Req (record (:method str) (:path str) (:timeout :opt i64)))

(def route ((q Req)) -> i64
  (match q
    ((record (:method "GET") (:path p) (:timeout :opt tmo 5000)) (+ (len p) tmo))
    ((record (:method m) (:path _) (:timeout :opt _)) (len m))))

(def describe ((v (or i64 str (? Req)))) -> i64
  (match v
    (nil 0)
    ((: n i64) n)
    ((: s str) (len s))
    ((record (:path p) &open) (len p))))
```

- **`(record fpat ... [&open])`** matches a map. A field `(:k p)` requires key `:k` and matches its value against `p`; `(:k)` is a pun for `(:k k)`; `(:k :opt p)` matches `p` against the value when present and against `nil` when absent; `(:k :opt x default)` binds `x` (a binder or `_`) to the value, or to `default` when the key is absent. A record pattern is closed unless it ends with `&open`: a closed pattern also requires the map to hold no keys beyond the listed ones. Keys are keyword symbols written bare; `(:t)` and `(:nil)` cannot be punned, `t` / `nil` never bind, and a pun or defaulted binder may not name a variant (as a pattern symbol it would test the variant), so write `(:none n)` instead of `(:none)` when a variant `None` exists.
- **Two phases per arm**: every structural test of every record pattern in an arm (one map lookup per field, plus a `map-has` only for a `nil` value) runs before any default; then the defaults of absent keys run in written order, each at most once. A default is evaluated in the scope enclosing the `match` (pattern binders are not visible to it), a failing `:when` guard does not undo it, and a default may not appear inside an `or` pattern or on a refutable sub-pattern.
- **`(: p T)`** tests the runtime type of the value and then matches `p`: `i64` is the 61-bit fixnum range (a BigInt is an `int` but never an `i64`), `bool` is strict (`t` or `nil`), records check every field type, unions and `(? T)` test each member, structs and ADTs test their header (`(struct S)` is the same test as `S`), and a container type such as `(vec i64)` tests the container kind only. A type parameter or an unknown name is `Match error: type pattern cannot test <T>`.

### Exhaustive Typed `match`

A `match` is **typed** when a top-level arm (or a top-level `or` alternative) is a record or type pattern, when a `nil` arm sits beside variant arms, or when its variant arms belong to two or more data types. A typed match raises `Match failure` when no arm matches, and the checker analyzes it over the scrutinee's static type (every other `match` is unchanged: an untyped non-ADT match still yields `nil`):

- **Exhaustiveness**: every member of the scrutinee type must be covered, or the error names the missing case (`non-exhaustive match on <S>: missing int outside i64`, `missing nil`, `missing variant sq of sh`). A scrutinee typed `any` needs no exhaustiveness.
- **Reachability**: an arm whose values are all matched by earlier unguarded arms is an error; a guarded arm covers nothing.
- **Admissibility**: a type pattern is rejected when a value of another remaining member passes the same runtime test and the type is not exact: `(: v (vec i64))` against `(or Pt (vec i64))` needs a `Pt` arm first (a struct is a plain vector), and `(: m (map str i64))` against `(or Cfg (map str i64))` needs a `Cfg` arm first. Parameterized nominals, element-typed containers, signature-typed functions, refined aliases (also inside a record alias), row-variable records and every type carrying an effect claim are inexact and never admissible against `any`. A member is a subtype of such a type only when it is fully known: a bare `vec`, `list`, `map` or `fn` member, or one with an `any` element (`(vec any)`), is no subtype of `(vec str)`, and a `(vec i64)` member may hold an ADT tag, so it blocks an inexact ADT pattern. Every type pattern is checked at its own position, including a wildcard `(: _ T)` nested in a record field or an `or` alternative. A struct or variant arm follows the same rule for its nominal, since its binders read the fields at their declared types: it is refused against a plain, tuple or heterogeneous vector member that may hold its header (an element 0 that may be an integer for an ADT's variant tag or a symbol for a struct's tag, or is unknown, an erased newtype such as `(newtype Tag0 i64)` read through its base) unless the nominal is exact and the member's other slots fill the declared fields, since the header test checks the tag and the length but no field (no plain vector passes the test of a struct whose one to six fields are all `i64` or all `f64`, which is stored unboxed); against a type parameter or a length-indexed vector, whose values may have any representation; and against `any` when an unknown value may not be cast to the nominal (a refined newtype or an effect claim in its fields) or, under `--strict-types`, when the pattern binds a declared field (an `any` value may be a vector forging the header): `(MkP p)` of `(data DP (MkP (p Port)) (EP))` against `(or (vec i64) DP str)`, `(or (tuple Tag0 i64) DP str)` or `any` is `pattern (mkp p) cannot be decided against ...: (vec i64) passes the same runtime test`, and so is `(MkO o)` of `(data DO (MkO (o OrderId)) (EO))` against `(or (tuple i64 UserId) DO str)` or `(or a DO)`, while `(H3 q)` of `(data Hold3 (H3 (p i64)) (Nothing3))` against `(or (vec i64) Hold3 str)` is admitted (a forged `H3` holds an `i64`). A type pattern of an exact nominal is refused against the same members, and an exact record type pattern reads each field under the same rule against the type the member gives that key (a key an open record does not declare may hold anything): `(: r (record (:d DO)))` against `(record (:d (tuple i64 UserId)))`, `(map sym (tuple i64 UserId))`, `(record (:d a))` or `(record (:a i64) &open)` is refused, as `(record (:d (: d DO)))` is. A variant or struct pattern nested in a record, type, list or vector pattern is checked the same way against the type of the value it reads (a struct's fields then read the value it narrows), and under `--strict-types` a plain (untyped) `match` over a vector or another non-ADT scrutinee binds a variant's fields to fresh opaque types rather than `any`.
- **Record rules**: a closed pattern that omits a required key, or lists a key a closed record lacks, can never match it; `(:k :opt nil)` covers a key an open record does not declare only when the record is closed; a single rigid record scrutinee reports `record pattern key <k> is not a key of <R>` and `key <k> is required in <R>; drop :opt`; a default must have the field's type. A binder or nested pattern on a key that an open record (`&open` or `&open r`) does not declare is refused in every mode, as `get` refuses that key, since its value could be anything: declare the key, with `:opt` when it may be absent (a wildcard `(:k _)` still tests presence).
- **Binder types**: `(: x T)` binds the join of the remaining members that pass `T`, each clipped to `T` (`(: n num)` against `(or i64 str)` binds `n : i64`). Clipping never drops an obligation: `(: g fn)`, `(: v vec)`, `(: m map)` or `(: r (record (:f any)))` over a member holding a function that takes a refined newtype (`(fn (Port) i64)`, `(vec (fn (Port) i64))`, a struct with such a field) or trusts a pure callback is a static error in `match`, `if-match` and nested patterns alike, since the binder would accept any argument; match such a member at its own type (`(: g (fn (Port) i64))`); a final binder arm binds the remaining members; a binder whose members the gradual join would lose (a join that is `any`, or that gives an `any` slot or field, a bare container or an open record tail to a member without one) binds their closed union instead, for a final binder arm, for the value `(: p vec)`, `(: p map)` or `(: p any)` narrows for `p`, for a record field binder and for a binder of `or` alternatives that hold record or type patterns alike (after `((: s str) 0)`, a final `v` over `(or (tuple i64 UserId) DO str)` binds `(or (tuple i64 UserId) DO)`, so `(match v ((MkO o) ...) ...)` is refused as the top-level arm is, and over `(or UserId i64 str)` it binds `(or UserId i64)`, against which `(: n i64)` is refused); a record field binder takes the field type of every record, `(map K V)` (an inferred map included) or `any` member the pattern can match, both sides of a fold's two-sided union included, joined with effect claims kept (a type parameter gives `any`, refused when its instance owes an effect obligation, and under `--strict-types` the opaque element `get` reads; a newtype erased to a map or record is refused, at the top level or nested) (an `:opt` binder over a closed record lacking the key adds `nil`, so `(:b :opt b)` over `(or R1 R2)` binds `b : (? str)`); variant field binders keep their declared types under `(? D)` and `(or D ...)` scrutinees. `nil` arms and variants of several data types mix freely in a typed match.

### `if-some`, `when-some`, `if-match`, `when-match`

Four compiler builtins bind optional values without `(import macros)`:

```lisp
(if-some (s (lookup k)) (len s) 0)                 ; s is the non-nil value
(if-some ((x a) ((y i64) (+ x b))) (list x y) 'none) ; later initializers see earlier binders, one else
(if-match (record (:a (: x i64)) &open) v (* x 2) -1)
(when-some (x e) body ...)                          ; else nil
(when-match (cons a _) e body ...)                  ; else nil
```

`if-some` tests for non-`nil` (Alien's one false value, so this is the truthiness test of `lib/macros.aln` `if-let`, which is unchanged), narrows each binder to the non-`nil` part of its type, accepts typed binders `((x T) e)` checked at every placement, and keeps a single `else`. `if-match` is `(match e (pat then) (_ else))` with the binders scoped over `then` only and no reachability error on the fallback arm. The four names are reserved: they cannot be redefined as macros and are bad heads for `->>`.

### Non-Generic `struct`/`data` with Generic, Parameterized, or `fn` Fields

Concrete (non-generic) `struct` and `data` declarations may hold instantiated generic ADTs, parameterized containers, and statically checked function types directly:

```lisp
(struct MaybeId (val (Option i64)))
(struct Scores (xs (vec i64)))
(struct NamedFn (f (fn (i64) i64)))
(data MyData (Nums (xs (list i64))) EmptyData)
```

TypeScript rendering (`--render ts`):

```ts
export interface MaybeId { readonly val: Option<bigint>; }
export interface Scores  { readonly xs: readonly bigint[]; }
export interface NamedFn { readonly f: ((a0: bigint) => bigint); }
export type MyData = { tag: "Nums"; xs: readonly bigint[] } | { tag: "EmptyData" };
```

Field types are checked statically across constructors (`make-maybeid`, `Nums`), accessors (`scores-xs`, `namedfn-f`), functional `-with-` updaters (`maybeid-with-val`, `scores-with-xs`), and `match` destructuring.

### Nominal `newtype`

`newtype` is a compiler declaration (no import needed). It declares a distinct nominal type that is **erased to its base representation**, so a newtype costs nothing at run time: no wrapper object, no allocation, no extra guard when the operand's kind is statically known, and the unboxed `f64` calling convention wherever the base gets it. It is legal at top level and directly inside `(module ...)`:

```lisp
(newtype UserId i64)                          ; make-userid / userid-val / userid-with-val / userid-p
(newtype Price f64 amount)                    ; custom field: make-price / price-amount
(newtype (Id a) i64)                          ; phantom parameter: (Id User) and (Id Order) are distinct
(newtype (Tagged a) a)                        ; generic: erases to the boxed universal value
(newtype (Handler !e) (fn (i64) i64 !e))      ; effect-parameterized
(newtype Port (i64 p (and (>= p 1) (<= p 65535))))  ; refined: make-port requires the predicate
(newtype Buf (!vec i64))                      ; affine: consumed like !vec, borrowed as &Buf
(newtype Scores f64-vec)                      ; plain container: shared, borrowed as &Scores
(module acct (export UserId make-userid userid-val) (newtype UserId i64))
```

- **Nominal typing**: both checkers give a newtype its own identity, so `UserId` is compatible only with itself and `any`; passing an `OrderId` (or a plain `i64`) where a `UserId` is expected, `(+ (make-userid 1) 1)`, or `(equal user-id order-id)` is a static error. Impls for a newtype and for its base coexist (`(impl (Show UserId) ...)` and `(impl (Show i64) ...)`), with zero runtime dispatch.
- **`<n>-p` and type patterns**: newtypes share their base's runtime representation, so `(userid-p x)` and `(: x UserId)` test the base representation only, and are admitted only when every other member of `x`'s static type is representation-disjoint from the base (`(or UserId str)` is fine; `any`, `i64` or `(or UserId OrderId)` is rejected). The rule holds the other way round too: a pattern on the base (`(: p Pt)`, `(Pt a b)`, `(Circle r)`, `(: n i64)`, `(record (:f p))`) passes a newtype's values as its own, so it is refused against a union holding a newtype over that base (`(or P2 Pt)`, `(or Sh Shape)`, `(or P2 str)`, `(or UserId i64)`, `(or FakeRec (record (:f Port)))`, and a newtype over `(? Pt)`, over `(or Pt str)` or over a type parameter, such as `(newtype (OptWrap a) (? (GData a)))`, beside `Pt` or `(GData OrderId)`) instead of sending the newtype to the base arm or stripping its identity. A newtype whose base has no runtime test of its own (a record, a tuple or length-indexed vector, `bool`, a nullable, union or parametric base) passes every value through `(: x N)` and `<n>-p`, so both are admitted only against `N` itself. `<n>-p` never checks a refinement and cannot be used as a first-class value.
- **Builtin predicates on a newtype**: a 1-argument builtin predicate (`fixnump`, `integerp`, `numberp`, `f64p`, `stringp`, `symbolp`, the packed-vector predicates, `functionp`, `pairp`, `vecp`, `mapp`, `pvecp`, `futurep`) tests a newtype value's erased base (a newtype over a record is a map, one over a tuple or length-indexed vector a vector), so in both checkers the branch where it holds keeps the newtype (dropping the `nil` of a `(? N)`) and is dead only when no value of the base can pass it, and a failed test leaves the `nil` of a `(? N)` only when every base value passes it. The newtype is never narrowed to the predicate's bare kind: `(if (fixnump uid) (+ uid 1) 0)`, `(if (fixnump uid) (take-order uid) 0)` and `(if (functionp h) (funcall h -5) 0)` on a `(newtype H (fn (Port) i64))` stay static errors (unwrap with the accessor first).
- **Refined newtypes**: `make-<n>` and `<n>-with-<field>` carry the predicate as a constructor contract, and a value of static type `any` can never flow into a refined newtype (construct it with `make-<n>`), whether directly (an argument, a return, a typed `let` or `bind` binder, a `cond` test-only clause, a record pattern default) or at any position the flow shares with one: an element, record field, map value, union member, option or function result (`(vec Port)`, `(map str Port)`, `(or Port str)`, `(fn () Port)`), including from map and vector literals and bare `vec`/`map`/`fn` values. Function parameters are contravariant, so a function taking a refined newtype is refused where its parameter would become unknown (an `(fn (any) R)` slot, a bare `fn`, `any`, an untyped parameter, a type pattern binder such as `(: g fn)`, the `#(ok val)` vector of `xa-try`, the result of `catch-return`), and `apply` and `spawn` check a refined parameter of the function they call. A refined newtype also claims like an effect-carrying type in the generic checker: a generic instantiated with one re-checks its body (`(def (sneak a) ((x a) (y any)) -> a y)` is refused at `(sneak (make-port 1) x)`), and a struct or ADT with a refined field is never cast from `any`.
- **Helper names are reserved**: `make-<n>`, `<n>-<field>`, `<n>-with-<field>` and (except for an affine newtype) `<n>-p` belong to the newtype, because compiled code rewrites every call of them in place (to the argument, or to the base representation test for `<n>-p`). A second definition of one of these names in the same unit, before or after the declaration, is a static error in both the compiler and `alien-eval` (`newtype: helper userid-val of newtype userid collides with another definition of userid-val in this unit`): a `def`, a struct or ADT helper (accessor, constructor, predicate or updater), another newtype's helper, or another helper of the same newtype (`(newtype Make i64 make)` names both its constructor and its accessor `make-make`). A separately compiled unit (`alien-link`) reserves the helpers of every newtype it sees from its sibling units the same way, `def-` included. An `extern-c` binding cannot take a helper name either (`FFI error: extern-c binding userid-val collides with a defined function`). A local binder may still shadow a helper, and a helper may shadow a standard library function, as `get-or` of `(newtype Get i64 or)` does.
- **Affine and borrowed newtypes**: a newtype over an FBIP base (`!vec`, `!map`, the packed vectors, `!strbuf`) is affine; `!N` / `&N` parameters work like `!vec` / `&vec`, and in-place updates stay in place. `&N` also works for a newtype over any plain base that has a borrowed form (`vec`, `map`, `record`, `strbuf`, the packed vectors, or a newtype chain ending in one), such as `(newtype Scores f64-vec)` borrowed as `&Scores`; `!Scores` stays rejected because a plain base is shared, not unique. In a borrow position (a read-only builtin operand) `(<n>-<field> b)`, or a chain of such accessors, projects `b` without consuming it, so the base can be read, re-lent and read from pure `par-let` branches, while returning, storing or capturing `b` or its projection is a borrow error, in one unit or across XIF1/XAO units. `!UserId` and `&UserId` are rejected because `i64` has neither a unique nor a borrowed form.
- **Observable behavior**: a newtype value prints as its base value, `vecp` and other runtime class tests answer for the base, `equal` through `any` compares base values, and a struct whose fields are all `f64`-based newtypes gets the raw `f64` layout. Programs that `(import macros)` keep working unchanged; `macros/newtype` and `m/newtype` (with `(import macros :as m)`) are accepted too. See [`examples/newtypes_demo.aln`](../examples/newtypes_demo.aln) for a runnable showcase covering nominal `UserId`, unboxed `Meters`, refined `Port`, coexisting trait/dyn dispatch, and affine `Buf` borrows.
- **Type aliases and linked units**: `(type U UserId)` names the newtype itself, so `U` stays nominal in parameters, returns, struct and ADT fields and module exports, and an alias of an affine newtype stays affine: over `(newtype Inner !i64-vec)` and `(type Al Inner)`, `(newtype Buf Al)` is affine and has no `buf-p`. A helper that shadows a standard library function does so in every unit linked with its unit (`alien-link`), and struct and ADT helpers do too, so in a sibling unit `(get-or m k d)` next to `(newtype Get i64 or)` is the arity error it is in one unit.

### Generic `do-with` Macro

[`lib/macros.aln`](../lib/macros.aln) provides a monadic-composition helper (import via `(import macros)` with `--lib-dir lib`):

- **Generic [`do-with`](api-reference.md#11-standard-pure-macro-library-libmacrosaln-15-macros) notation**: Haskell-style `do`-notation parameterized by any binary bind function (`option-and-then`, `result-and-then`, or custom monads):
  ```lisp
  (def add-opts ((a (Option i64)) (b (Option i64))) -> (Option i64)
    (do-with option-and-then
      ((x a)
       (_ (Some 'ignored))
       (y b))
      (Some (+ x y))))
  ```
  `do-with` binds `_` discards to hygienic fresh gensyms, calls unshadowed symbol `bind-fn` directly, and hoists non-symbol or shadowed `bind-fn` expressions into a single-evaluation temp (including when the binding list is empty).

---

## Affine Uniqueness (`!T`) & Scoped Arenas (`with-arena`)

### Explicit Affine Unique Types (`!T`)

Prefixing a supported collection type with `!` marks a value as **affinely unique** (used at most once along any control-flow path):

```text
!vec   (!vec T)   !map   (!map K V)   !i64-vec   !f64-vec   !f32-vec   !i32-vec   !u8-vec
```

When the compiler proves a value is unique, functional updates such as `(put v i x)` or `(del m k)` lower directly to **zero-branch [`rt_fbip_*`](../src/xa_air_rt_w1_data_pvec.aln#L216) in-place mutation** while preserving pure value semantics:

```lisp
;; Increments each slot in the supplied range while retaining the unique handle.
(def- bump-i32 ((iv !i32-vec) (i i64) (n i64)) -> !i32-vec
  (if (>= i n)
    iv
    (bump-i32 (put iv i (+ (at iv i) 1)) (+ i 1) n)))

;; Uses a fresh packed vector as a unique input and reads back one updated slot.
(def bump-demo () -> i64
  (at (bump-i32 (i32-vec-make 3 2) 0 3) 1))
; => 3
```

Save the snippet as `unique_i32.aln` and run `build/alien --file unique_i32.aln --strict-types --run bump-demo`.

Enforcement rules:
- Checked statically at compile time within a module (`XIF1` interface metadata) and across `.xao2` object boundaries at link time (`UNIQ_EXPORT` / `UNIQ_CHECKED`).
- **Top-level only**: `!` is allowed only on the outermost container (`(!vec T)`, `(!map K V)`). Nested uniqueness such as `(!vec (!map str i64))` or `(vec !vec)` is rejected statically.
- **Read-only borrows**: Read-only queries (`len`, `at`, `vec-ref`, `map-get`, `map-has`, `vec-get-or`, `map-get-or`, `get-or`, predicates, sums, dots) borrow a `!T` argument without consuming ownership (for `*-get-or`, only arg 0 is borrowed; arg 2 `default` is consumed since it may be returned).
- Works inside `let`/`let*`, recursive loops, and `par-let` branches.
- **Conditional containers**: an update whose container argument is an `if`, `cond`, `case`, `progn`, `let`, `let*` or `mv-let` expression (or an ADT `match`, whose expansion is such a join with a diverging `Match failure` fallthrough) also writes in place when every arm that returns yields a uniquely owned container of the same kind (a `!T` variable or binder, a fresh container including any `map` literal, a `!T`-returning call, or an update chain on one; `error` and `return-val` arms never return), as in `(strbuf-push-str! (if first out (strbuf-push-byte! out 44)) item)` or `(put (if c (map ':a 1) (map ':z 2)) ':b i)`. A `cond` needs a final `t`/`else`/`otherwise` clause and a `case` a final `t`/`else` clause; a two-armed `if` or `when` (a `nil` fallthrough), a shared arm, a plain (non-`!T`) binding of the joined value (an `mv-let` binder included), or an owner bound outside an enclosing `with-arena` keeps the copying update. At `-O2` the linear-ownership inference also accepts such a join of an unannotated `map-put` / `cons` accumulator passed to a self-recursive call, as long as no test, key, value or binder right-hand side mentions it.
- **JIT / Sandbox entry restriction**: Host-callable JIT and sandbox entry functions (`xa-jit-call`, `xa-jit-sandbox*`) **reject** unique (`!`) parameters, because the host caller cannot statically prove uniqueness of runtime-supplied arguments. Functions of imported modules (qualified `mod/name`, for example the `crypto_mlkem_ntt` kit) that take unique parameters are instead left out of the host-resolvable export table, so programs importing them still run under `--jit-aln` while the host cannot call those helpers by name.

### Read-Only Borrows (`&T`)

A `def` / `def-` parameter typed with `&` instead of `!` takes a **read-only borrow** of a container: the caller lends its `!T` value without giving up ownership, so it can keep updating it in place after the call.

```text
&vec   (&vec T)   (&vec T N)   &map   (&map K V)   (&record ...)   &strbuf   &i64-vec   &f64-vec   (&f64-vec N)   &f32-vec   &i32-vec   &u8-vec
```

```lisp
;; Sums a lent vector by tail recursion.
(def- vsum ((v (&vec i64)) (i i64) (acc i64)) -> i64
  (if (fx>= i (len v)) acc (vsum v (fx+ i 1) (fx+ acc (at v i)))))

;; Lends a unique vector, then updates it in place and lends it again.
(def borrow-demo () -> (list i64)
  (let* (((v (!vec i64)) (vec 1 2 3))
         (s1 (vsum v 0 0))
         ((w (!vec i64)) (vec-set v 0 10)))
    (list s1 (vsum w 0 0))))
; => (6 15)
```

The qualifier is static and erased before lowering: it costs nothing at run time and adds no runtime tag. Rules:
- **Position**: only the top-level type of a top-level or module `def` / `def-` parameter. Returns, `let` binders, struct, ADT and record fields, container elements, unions and `&rest` parameters are rejected (`Type error: borrow annotation & is only allowed at the top level of a def parameter`), as are `lambda` / `bind` parameters and trait method signatures. Type names may not begin with `&`.
- **Callee**: a borrowed parameter may be read by the read-only builtins that already borrow a `!T` argument (`len`, `at`, `get`, `has`, `map-get-or`, `vec-get-or`, `map-keys`, `strbuf-to-str`, sums, dots, predicates and the fresh-allocating SIMD readers), re-lent to another `&` parameter, or read as a statement. It may not be returned (directly, through a join, `and` / `or`, `return-val` or `values`), stored in a constructor, captured by a closure (even for a read inside the closure), updated, bound to a `!` binder or passed to any other parameter: `Borrow error: borrowed parameter <b> of <fn> cannot <verb>`. A `let` or `mv-let` binder of a borrowed value is a borrowed alias under the same rules. Element reads are unrestricted. Zero-copy views such as `slice` are not borrow reads.
- **Caller**: a `!T` variable passed to a `&` slot stays owned and live (also inside a loop); a sibling argument of the same call may not consume, update or pass it to a `!` slot (`Uniqueness error: cannot consume borrowed unique variable <v> in sibling argument`). Two `&` slots may lend the same variable, a shared value of the base type passes as is, and a fresh expression in a `&` slot is a temporary.
- **First-class and host use**: a function with `&` parameters stays first-class and host-callable (an unknown caller consumes its argument, which is sound because the callee never retains it).
- **Separate compilation**: XIF1 stubs carry the `&` types, objects publish `UNIQ_BORROW` / `UNIQ_BORROW_CHECKED` masks (binary `XAO8`), and the linker rejects a caller that relied on a borrow its callee no longer publishes (`Link error: cross-unit &borrow contract mismatch for <fn>`). A `&` parameter at index 60 or above is checked in its unit but not published, so a cross-unit caller consumes its argument.
- **Pure `par-let` borrows**: top-level pure `par-let` branches may read outer `!T` owners and `&T` parameters in borrow positions (including concurrent sibling reads, re-lending to `&T` helpers, and dynamically nested `par-let` inside a `&T` callee on the L1 pool path), while keeping the outer `!T` owned for in-place FBIP updates after `par-let` joins (see [`examples/linear_vecn_par_demo.aln`](../examples/linear_vecn_par_demo.aln)). Returning an outer `!T`/`&T` from a branch (`Borrow error: par-let branch <i> cannot return the borrowed variable <v>`), consuming/updating/storing an outer `!T` (`Borrow error: par-let branch <i> cannot consume or update the outer unique variable <v>; par-let branches may only read it`), assigning a global or outer local (`Borrow error: par-let branch <i> cannot assign the outer variable <v>`), or capturing it in a nested `lambda`, `future`, `spawn`, `pmap-vec`, `pfold`, or lexically nested `par-let` is rejected statically. The same rules and results hold under `--acr`, where each spawned branch reads a private copy of the borrowed values (see [ACR structured parallelism](ACR.md#structured-parallelism-on-green-actors)).
- **Tools**: `alien-eval`, `alien-verify`, and `alien-lean` treat `(&T)` as its base type `T` (exact for value semantics); `alien-render` projects `&T` into idiomatic read-only views per target (Python `Sequence[T]`/`Mapping[K, V]`, TypeScript `readonly T[]`/`ReadonlyMap<K, V>`/`Readonly<...>`, Rust `&[T]`/`&HashMap<K, V>`/`&T` with call-site `&arg` and bare re-lending, C++20 `const T&`, Go/Erlang `&borrow` comments, Swift/Kotlin base types), while `compact` and `alien-fmt` keep `&` spellings verbatim.

### Scoped Pure Bump Arenas (`with-arena`)

`(with-arena body...)` executes `body...` on a scoped, pure, thread-local bump-allocation arena and automatically evacuates the returned value out of the arena on exit (see [Compiler Internals: Scoped `(with-arena ...)`](internals.md#scoped-with-arena--shared-binaries--persistent-collections) for allocator layout):

```lisp
(with-arena
  (let* (((m0 !map) (map))
         ((m1 !map) (build-unique-index 0 100 m0)))
    (len m1)))
```

Runtime guarantees:
- **64-deep bump stack per thread and per task**: Arenas may nest up to 64 levels deep; the 65th raises `with-arena nesting depth exceeded`. Every concurrent task body starts with a fresh 64-level budget (see [Fresh `with-arena` Budget per Task](#fresh-with-arena-budget-per-task)).
- **Cheney evacuation**: On normal exit, only the live return value graph is evacuated to the enclosing arena/nursery; all temporary allocations inside `with-arena` are reclaimed in O(1) without a GC cycle.
- **Region growth**: On the main thread, a scope that outgrows the 32 MiB nursery keeps bump-allocating into a demand-paged reservation of up to 4x the nursery (128 MiB) instead of copying its live temporaries in a minor GC, so the O(1) exit reset still applies. Past that budget, inside `xa-jit-sandbox`, on actors and pool workers, or under a finite `RLIMIT_AS`/`RLIMIT_DATA`, the normal GC runs; the outermost scope's exit (or the next GC) shrinks the nursery back.
- **Permanent symbol interning**: Symbols interned inside an arena remain safely allocated in permanent symbol storage.
- **Safety guards**: Protected by a dirty-write guard, unwind-safe on `catch-return` / errors, and fully accounted against the cumulative `max_bytes` limit (nursery + oldgen + `with-arena`) inside `xa-jit-sandbox`.

---

## Modules & Imports

Alien organizes multi-file programs using `(module ...)` / `(export ...)` / `(import ...)`:

```lisp
(module adt.core
  (export Option None Some option-p none-p some-p some-val
          Box make-box box-p box-val box-with-val
          unwrap-or)
  (data (Option a) (None) (Some (val a)))
  (struct (Box a) (val a))
  (def unwrap-or ((opt (Option i64)) (fallback i64)) -> i64
    (match opt
      (None fallback)
      ((Some v) v))))

(import adt.core :as adt)          ; qualified access: (adt/Some 42)
(import macros)                    ; unqualified access to all exported names
(import macros :only (when ->))    ; selective unqualified import
```

Module compilation and linking guarantees:
- **Search & caching**: `--lib-dir <dir>` locates imported modules on disk; `--auto-xao` compiles and links changed modules incrementally via HMAC-SHA256-authenticated `XSG8`/`XAO7`/`XPL2`/`XIF1` caches. See [CLI & Tooling](cli-and-tooling.md) for cache directory permissions and `alien-link` flags.
- **Path & export safety**: Strict symlink, path-traversal, and export-visibility checks prevent importing unexported or out-of-tree definitions.
- **Unqualified import clashes**: An unqualified import (plain or `:only`) of a name that the importing scope also defines is a compile error, at top level exactly as inside a module. Clashing definitions include `def`/`def-`/`defmacro` names and every name a `struct`/`data`/`type` declaration introduces (type name, constructor, predicate, accessors, updaters, variants); two unqualified imports of the same name from different modules are rejected too. Disambiguate with `(import m :as alias)` or a narrower `:only (...)` list.
- **Compiler-derived cross-module interfaces**: Each module's interface (`struct`/`data` definitions, `type` aliases, `!` uniqueness, and explicitly typed or polymorphic signatures) is emitted by the compiler itself, so cross-module `struct`/ADT/`match` use, uniqueness (`UNIQ_EXPORT`/`UNIQ_CHECKED`), and static type/arity checks behave identically to whole-program builds. Inferred-only (unannotated) types are not exported.
- **Cross-module capability soundness**: Capabilities are enforced across `.xao2` boundaries (`CAP_EXPORT`/`CAP_CHECKED`); for example, a pure function in module A calling an `!io` function in module B is rejected at link time with `Capability error ... requires !io`.

---

## Effects & Capabilities

Every function without capability tags is **pure**. Functions performing side effects must annotate the required capabilities in their header, and callers must transitively include any capabilities of functions they call:

- ***(none)*:**
  - **`--caps` Token:** -
  - **Covers:** Pure computation (zero side effects; eligible for `par-let`/`pmap-vec`/`pfold`/`par-run`/`future`, `-O2` CSE/DCE, and Lean 4 extraction)
- **`!io`:**
  - **`--caps` Token:** `io`
  - **Covers:** `print`, `print-err`, `write-stdout`, `read-line`, `cli-args`, `sys-argv`, `sys-time-ns`, `sys-wall-seconds`
- **`!fs-ro`:**
  - **`--caps` Token:** `fs-ro`
  - **Covers:** Read-only filesystem & OS CSPRNG: `read-file`, `mmap-file`, `sys-stat`, `sys-lstat`, `sys-readlink`, `sys-getcwd`, `sys-readdir`, `sys-random-bytes`, read-only `fd-*` / `fd-mmap-*` / `uring-*`
- **`!fs` *(or `!fs-rw`)*:**
  - **`--caps` Token:** `fs`, `fs-rw`
  - **Covers:** Filesystem writes (`write-file`, `append-file`, `bytes-write-file`, `xa-write-elf-raw`, `sys-mkdir`, `sys-rename`, `sys-unlink`). Note: `!fs` grants both `fs-ro` and `fs-rw`, and `fs-rw` implies `fs-ro`.
- **`!net`:**
  - **`--caps` Token:** `net`
  - **Covers:** TCP actor nodes (`node-listen`, `node-connect`, `make-pid`) and `AF_UNIX` sockets (`unix-*`)
- **`!exec`:**
  - **`--caps` Token:** `exec`
  - **Covers:** Subprocess execution (`sys-exec`, `proc-spawn`, `proc-write`, `proc-read-line`, `proc-wait`)
- **`!actors`:**
  - **`--caps` Token:** `actors`
  - **Covers:** OS-thread or ACR (`--acr`) green actors & mailboxes (`spawn`, `pmap`, `self`, `send`, `recv`, `recv-timeout`, `recv-match`, `monitor`, plus `lib/acr_supervisor.aln`)
- **`!jit`:**
  - **`--caps` Token:** `jit`
  - **Covers:** Live W^X JIT and sandboxes (`xa-jit-call`, `xa-jit-sandbox`, `xa-jit-sandbox-stats`, `xa-jit-sandbox-isolated`)
- **`!try`:**
  - **`--caps` Token:** `try`
  - **Covers:** Nestable error trapping (`xa-try`; independent of `!jit`; disallowed inside `xa-jit-sandbox*`)
- **`!ffi`:**
  - **`--caps` Token:** `ffi`
  - **Covers:** Foreign C-ABI calls (`extern-c`) and foreign memory builtins (`ffi-*`); requires `--out-obj` and is unconditionally rejected inside sandboxes
- **`!dyn`:**
  - **`--caps` Token:** *(fn-level)*
  - **Covers:** First-class effectful closures and indirect calls (`funcall`/`apply`) whose target effects are not tracked statically by an effect-annotated or effect-polymorphic `(fn (A ...) R !e)` signature

Higher-order functions that thread a callback's effects cleanly can declare an effect variable `!e` on the header, e.g. `(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) !e ...)`, avoiding `!dyn` completely while tracking the callback's exact capabilities statically across callers and `.xao` modules (`XIF1`). See [Statically Checked, Effect-Annotated & Effect-Polymorphic Function Types](#statically-checked-effect-annotated--effect-polymorphic-function-types).

```lisp
;; Pure core: zero capability tags
(def- fib ((n i64) (a i64) (b i64)) -> i64
  (if (<= n 0) a (fib (- n 1) b (+ a b))))

;; Effectful shell: explicitly annotated
(def main () !io
  (print (fib 30 0 1)))
```

Capabilities are checked both statically (within modules and across `.xao2` via `CAP_EXPORT`/`CAP_CHECKED`/`EFF_ESCAPE`/`PURE_IND_CALL`, plus pure-worker gates on `pmap`/`pmap-vec`/`pfold`/`par-let`/`future`) and at runtime via the capability bitmask in the thread context (`TC+496`), integrated with module-level `--caps none|all|<comma-list>`. For full security semantics, W^X/seccomp sandboxing, and Lean 4 proofs of capability isolation, see [Verification & Security](verification-and-security.md).

### C-ABI Foreign Interop (`export-c`, `extern-c`, `!ffi`)

When compiling to relocatable object files (`--out-obj`) or libraries (`--lib`), top-level `(export-c ...)` and `(extern-c ...)` forms bridge Alien and C-ABI hosts (C, C++, Rust, Swift):

```lisp
(extern-c c-hypot "hypot" ((x f64) (y f64)) -> f64)

(def compute ((a i64) (b f64)) -> f64 !ffi
  (+ (int->f64 a) (c-hypot b 3.0)))

(export-c "alien_compute" compute ((a i64) (b f64)) -> f64)
```

- Calling an `extern-c` binding or any `ffi-*` foreign-memory builtin (other than pure `ffi-null-ptr` / `ffi-ptr-null?`) requires the `!ffi` capability (bit 9 = `512`).
- An `extern-c` binding cannot take the name of a function the unit defines, before or after it: a `def`, a struct, ADT or newtype helper, or a public standard library function such as `get-or` (`FFI error: extern-c binding get-or collides with a defined function`, raised by `--out-obj` builds and by `alien-eval`).
- Exporting a pure `def` via `export-c` does not taint the target function with `!ffi`; Lean 4 (`--verify`) and native (`--verify-native`) contract proofs still apply to the pure Alien function.
- Moving Alien heap values never cross the C boundary; v1 supports a closed scalar/pointer/string subset (`i64`, `u64`, `i32`, `u32`, `f64`, `f32`, `bool`, `c-ptr`, param-only `c-str`, and return-only `void`). See the **[Multi-Target & C-ABI Embedding Guide](MULTI-TARGET.md)** for full marshaling rules, lifecycle exports, and Linux/macOS/iOS workflows.

---

## Error Handling Model (Rust/Erlang 3-Layer Split)

Alien separates **recoverable domain errors** (returned as pure values) from **exceptional fault boundaries** (isolated with `!try` or Erlang-style actors) across three layers.

### Why Alien Omits Pervasive Unchecked Exceptions

Pure Alien functions intentionally do not have implicit `throw`/`try` exception edges:

- **`-O2` purity optimizations**: CSE, DCE, and inlining can freely reorder, share, and eliminate pure expressions without hidden unwind control-flow edges.
- **Affine `!T` & FBIP linearity**: In-place reuse of `!vec`/`!map`/packed vectors relies on deterministic ownership transfer without mid-expression unwinding leaving partially updated structures behind.
- **Deterministic `with-arena` scoping**: Arena allocation and Cheney evacuation stay simple and predictable in pure code.
- **Zero-monad Lean 4 extraction**: Pure functions extract directly to total/plain Lean 4 definitions rather than wrapping every expression in an exception monad.

### Layer 1: Pure Safe Container Lookups & `try-parse-lisp`

Six embedded public stdlib helpers are available everywhere (AOT, `--jit-aln`, and `xa-jit-sandbox`) with **zero imports** and `--caps none`:

- **[`map-get-or`](api-reference.md#safe-container-lookups--pure-parse-embedded-stdlib-6) / `get-or`:**
  - **Signature:** `(map-get-or m k default)`
  - **Semantics:** Returns the bound value when `(map-has m k)` is true (preserving present `nil` values), else `default`. Borrows `!map` arg 0 (arg 2 `default` is consumed).
- **[`vec-get-or`](api-reference.md#safe-container-lookups--pure-parse-embedded-stdlib-6):**
  - **Signature:** `(vec-get-or v i default)`
  - **Semantics:** Safe flat-vector lookup accepting negative and arbitrary-precision BigInt indices; returns `default` when out of bounds. Borrows `!vec` arg 0 (arg 2 `default` is consumed).
- **[`pvec-get-or`](api-reference.md#safe-container-lookups--pure-parse-embedded-stdlib-6):**
  - **Signature:** `(pvec-get-or pv i default)`
  - **Semantics:** Safe `pvec` lookup accepting negative and arbitrary-precision BigInt indices; returns `default` when out of bounds.
- **[`list-head-or`](api-reference.md#safe-container-lookups--pure-parse-embedded-stdlib-6):**
  - **Signature:** `(list-head-or xs default)`
  - **Semantics:** Returns `(car xs)` on pairs (preserving `nil` cars), `default` on `nil`, and errors on non-lists.
- **[`try-parse-lisp`](api-reference.md#safe-container-lookups--pure-parse-embedded-stdlib-6):**
  - **Signature:** `(try-parse-lisp src)`
  - **Semantics:** Pure non-trapping S-expression parser returning `#(ok forms)` or `#(err msg)` with **byte-identical error text** to `parse-lisp` (raises `Expected string` on non-string input).

### Layer 2: First-Class `Option` / `Result` & Hygienic Propagation

For typed, composable error handling, import the standard modules with `--lib-dir lib`:

- **Pure [`lib/result.aln`](../lib/result.aln)** (`--caps none`; see [API Reference: `result`](api-reference.md#result-libresultaln-pure---caps-none)):
  - ADTs: `(data (Option a) (None) (Some (val a)))` and `(data (Result ok err) (Ok (val ok)) (Err (err err)))`.
  - Combinators: `option-unwrap-or`, `option-map`, `option-and-then`, `option-or`, `result-unwrap-or`, `result-map`, `result-map-err`, `result-and-then`, `result-or-else`, `result-to-option`, `option-to-result`. `result-or-else` calls its recovery function only for `Err`, so `Ok nil` is still a success.
  - Safe container lookups & wrappers: `map-get-opt`, `vec-get-opt`, `pvec-get-opt`, `list-head-opt`, `from-try` (adapts `#(ok v)` / `#(err msg)` into `Result`), and `parse-lisp-result`.
- **Effectful [`lib/result_io.aln`](../lib/result_io.aln)** (separated so pure callers of [`lib/result.aln`](../lib/result.aln) stay `--caps none`; see [API Reference: `result_io`](api-reference.md#result_io-libresult_ioaln-effectful-try--fs--exec-macros)):
  - `try-result` is an effect-polymorphic function. Importing its module requires `--caps try` or a superset. A direct call propagates the thunk's effects without `!dyn`; storing the wrapper itself as a function value requires `!dyn`.
  - `try-read-file` and `try-mmap-file` (`!fs-ro !try`), `try-write-file` (`!fs-rw !try`), and `try-sys-exec` (`!exec !try`) are macros with typed bindings. Their filesystem and execution capabilities are checked at the expansion site, not on import.
- **Hygienic propagation macros ([`lib/macros.aln`](../lib/macros.aln))**:
  - [`let-result`](api-reference.md#11-standard-pure-macro-library-libmacrosaln-15-macros) and [`let-some`](api-reference.md#11-standard-pure-macro-library-libmacrosaln-15-macros) short-circuit on `Err` / `None` using `result/Ok`/`result/Err` and `result/Some`/`result/None` by default, or accept an explicit leading constructor pair `(let-result (MyOk MyErr) ...)` / `(let-some (MySome MyNone) ...)` for custom or module-local ADTs.
  - [`let-ok`](api-reference.md#11-standard-pure-macro-library-libmacrosaln-15-macros) propagates tuple/vector pairs `(cons 'ok v)` / `(cons t v)` / `#(ok v)` vs. `(cons 'err e)` / `(cons nil e)` / `#(err e)`.
  - [`do-with`](api-reference.md#11-standard-pure-macro-library-libmacrosaln-15-macros) provides generic Haskell-style `do`-notation over any binary bind function (`option-and-then`, `result-and-then`, or custom monads).

```lisp
(import result)
(import macros)

;; Parse exactly one small integer and keep syntax and value errors in Result.
(def- parse-small-int ((text str)) -> (Result i64 str)
  (let-result ((forms (parse-lisp-result text)))
    (match forms
      ((list n) :when (and (numberp n) (not (f64p n)) (<= -1000000 n) (<= n 1000000))
       (Ok n))
      (_ (Err "expected one integer between -1000000 and 1000000")))))

;; Add two validated fields, defaulting missing keys to zero.
(def parse-and-add ((m (map str str)) (k1 str) (k2 str)) -> (Result i64 str)
  (let-result ((a (parse-small-int (map-get-or m k1 "0")))
               (b (parse-small-int (map-get-or m k2 "0"))))
    (Ok (+ a b))))

;; Add two present scores, or return None if either key is missing.
(def lookup-pair ((m (map str i64)) (k1 str) (k2 str)) -> (Option i64)
  (let-some ((a (map-get-opt m k1))
             (b (map-get-opt m k2)))
    (Some (+ a b))))
```

See [API Reference: Standard Option & Result Libraries](api-reference.md#12-standard-option--result-libraries-libresultaln-libresult_ioaln) for every function signature.

### Layer 3: Nestable `!try` Fault Boundaries (`xa-try`) & Actor Supervision

For coarse-grained fault isolation (unexpected traps, I/O failures, or untrusted sub-tasks):

- **Nestable [`xa-try`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15)** (runtime entry [`rt_b_xa_try`](../src/xa_comp_mod_tramp.aln#L1496); see [Compiler Internals](internals.md#nestable-xa-try-runtime-internals)): `(xa-try thunk)` (`!try`) invokes a 0-arg thunk and returns `#(ok val)` or `#(err msg)`. `xa-try` is **nestable** on both compiled targets (x86-64 and AArch64) and in `alien-eval`:
  - Isolates `catch-return` barriers at every level (so `return-val` inside a `xa-try` thunk cannot escape to an outer `catch-return`).
  - Unwinds inner `with-arena` frames and `xa-jit-call` arenas cleanly while keeping enclosing arenas intact.
  - Preserves actor selective-receive stashes (`recv-match`) across unwinds without losing or duplicating stashed messages.
- **Capability & sandbox gating**: `xa-try` requires `!try` (independent of `!jit`) and is unconditionally disallowed inside `xa-jit-sandbox*` (`"xa-try is not available inside a sandbox"`).
- **Actor supervision**: Pair `xa-try` with Erlang-style [`spawn`](api-reference.md#os-thread-actors--distributed-tcp-nodes) + [`monitor`](api-reference.md#os-thread-actors--distributed-tcp-nodes) (`!actors`): an unhandled error or actor heap exhaustion terminates only that actor and delivers `(down pid error)` (or `(down pid normal)` on clean exit) to its monitor's mailbox while the rest of the process continues unaffected.

---

## Staged Hygienic Macros (`defmacro`)

### Macro Syntax & Native Sandbox Execution

`(defmacro name (params...) body...)` defines a compile-time syntax transformer supporting fixed parameters, `&rest args`, and dotted rest `(a . rest)` parameters, along with quasiquote `` ` ``, unquote `,`, unquote-splicing `,@`, and Clojure-style hygienic `var#` auto-gensyms:

```lisp
(defmacro when-let (bnd &rest body)
  `(let ((val# ,(nth 1 bnd)))
     (if val#
       (let ((,(car bnd) val#)) (progn ,@body))
       nil)))
```

- **100% native execution**: Macro bodies compile and run natively inside `xa-jit-sandbox` with `--caps none`, with no VM or interpreter involved during native compilation.
- **Inspection**: View expanded code with `alien --expand-macros --file <path>` (or its alias `--macroexpand`).
- **Standard library**: Import the 15 pure hygienic macros in [`lib/macros.aln`](../lib/macros.aln) via `(import macros)` with `--lib-dir lib` (demonstrated in [`examples/macros_demo.aln`](../examples/macros_demo.aln) and documented in [API Reference: Standard Pure Macro Library](api-reference.md#11-standard-pure-macro-library-libmacrosaln-15-macros)).

### Hygiene & `var#` Auto-Gensym Rules

Only `var#` bindings are hygienic. Each `var#` in a macro expansion is rewritten to a unique reserved symbol of the form `__mg_<id>_<name>`.

A macro expansion is permitted to emit a `__mg_<id>_<name>` symbol **only** if it satisfies one of:
1. It carries the expansion's **own** `<id>`.
2. It is **exact-match identical** to a gensym symbol present in the call's arguments or written literally in the macro's own definition (for instance, a macro-generated `defmacro` referencing its parent macro's `helper#`).
3. It is one of those permitted names followed by a suffix whose **first character is not alphanumeric** (for example, receiving `v#` and deriving `..._v-len`).
   > **Residual caveat**: If a caller simultaneously introduces both `v#` and `v-len#` in the same expansion id, a derived `..._v-len` name can collide with `v-len#`.

Emitting any other `__mg_*` symbol (such as synthesizing a sibling binding name from a received gensym) is a **compile error**.

### Free Names & Template-Time Qualification

- **Other free names**: Free names in a template that do not resolve to a definition-site module binding or import (including builtins and special forms) resolve at the **expansion site**. A call-site local variable such as `car` will shadow the template's `car`, so templates must not rely on names that call sites may locally rebind.
- **Definition-site qualification**: Top-level macro templates resolve names from top-level `:as` and unqualified imports at the definition site. Macros defined inside `(module ...)` resolve the defining module's own functions and macros as well as its imports.
  - **Flow analysis**: A quasiquote in a macro body is walked as code with per-scope binders and qualified **unless** it is provably consumed only as data (comparisons, predicates, arithmetic, string builders, conditions, or lookup tables probed with quoted keys).
  - **What gets qualified**: Quasiquotes returned directly or flowing through `let`/`let*`/`car`/`nth`/`list`/helper arguments are qualified, as are quoted symbol literals in such code positions (`(list 'f1 a)`, `,(quote f1)`).
  - **What stays data**: A hole directly under a quote in a template (`',x`) is data and never qualified. A lookup table computed by a call and probed with a quoted key (`(assoc 'f1 (tbl))`) is data, so neither the table's keys nor its helper are rewritten.
  - **Macro-time helper copies**: Module helper functions whose return value reaches a macro result are qualified only in a dedicated **macro-time copy** (`<module>/__xa_mh_<name>`), called exclusively by the macro program at flowing call sites (of macro bodies and other macro-time copies) and stripped from the expanded output. The helper's runtime definition is never altered, so ordinary runtime callers see the exact unqualified values.
  - **Unmodified shapes & spliced-binder hygiene**: Call arguments (`(,fn ,a)`), dynamically computed symbols (`sym`/`cat`), quoted lists, `case` keys, and shapes the walker does not recognize are never rewritten. A free module symbol sitting next to a binder spliced in through an unquote hole is **not** captured by that binder (for example, `(let ,bnds (+ f1 ,a))` still resolves `f1` to the defining module's `f1`).
  - **Private helpers**: Referencing a module's private `def-` helper from a macro template is a `Module error` at the use site.
  - **Expansion-site resolution in modules**: When a macro defined in a `(module ...)` is expanded inside that same module, its output (expression output and generated top-level `def`s alike) resolves its free names where it lands, before any macro call in it expands: a free name that names one of that module's own functions (its `def`s and the helpers its `struct`/`data` declarations generate) becomes that function, exactly as in code written there, whatever the importing program defines at top level (so a cached Tier-1 expansion of a library module and the whole-program expansion agree). The walk is scope-aware: binders at the expansion site, parameters, `let`/`let*`/`par-let`/`bind`/`mv-let`/`lambda` binders and `match`/`recv-match` pattern variables shadow module names, and `result` is bound only inside a leading `ensures`. It keeps special-form heads (`if`, `and`, `or`, `progn`, `values`, `with-arena`, `catch-return`, `return-val`, `future`, `->>`), leading `requires`/`ensures`/`decreases` clauses, `-> T` return types and capability annotations as written, and leaves quoted data, quasiquote templates and `case` keys alone while resolving evaluated `,x`/`,@x` holes and parameter and return refinement predicates. Hand-written module code and the output of top-level macros, of macros imported from other modules and of any other macro called inside the expansion are never rewritten, so their builtins keep their meaning even where the module defines functions of the same names. So a template built from quoted lists or computed symbols, such as the `flac_frame` dispatch `(list '((fx= k 0) (helper out 0)) ...)`, calls the module's `helper` and keeps the uniqueness of its `-> !T` result instead of reaching an unbound global `helper`. Generated definition names stay global. Because of that, the compiler and `alien-eval` reject a global name that two scopes (modules, or top-level code) define differently (`Module error: generated definition ... conflicts with ...`) rather than let one copy silently rebind the other scope's calls. Every `/`-free `def`/`def-`/`defun`/`defun-local` name counts, and so does every helper a `/`-free `struct`/`defstruct`/`data` declaration generates (`make-S`, `S-p`, `S-f`, `S-with-f`, variant constructors, predicates and accessors). One scope may repeat a name (last wins) until a second scope defines it; from then on every definition of the name, from any scope, must be equivalent: equal up to a consistent renaming of the expansion ids of local `var#` gensyms (so identical expansions of a hygienic macro match), reading `defun` as `def` and `defun-local` as `def-`. Visibility must match, and a gensym that names a global (such as a hidden `tmp#` helper each expansion defines) or sits in a data position (quoted, in a vector literal, among `case` keys, or as a `record`/`!record` field key) must be identical, so copies that call their own expansion's hidden helper, or test for their own expansion's tag or record key, conflict. Struct helper names follow the struct reader: a lone spec `(v T)` (natively also `(v T (pred ...))`) is the single field `v` when `T` is a type to the reader (a builtin or `!` type, a type application, a qualified name, a header type parameter, or a type the program declares outside a `progn` body); otherwise the old-syntax helpers count too. In a program with modules, a declaration written at top level or generated by any macro may not put a `/` in a variant or field name (`Module error: identifier cannot contain '/'`), since its constructor, predicate or accessor would name another module's function.
  - **Residual limits**: Helper functions belonging to *another* module, data-derived symbols (`(sym "f1")`), and tables of quoted lists or function names probed with quoted keys (where the table's *values* are later used as code) are not tracked by the flow analysis; expanded inside the defining module they resolve at the expansion site (above), and anywhere else they silently resolve to the caller's function of the same name.

### Runtime Splicing, Name Clashes & Expansion Budgets

- **Proper-list check for `,@`**: `unquote-splicing` (`@`) requires a proper list at runtime in **every** pipeline, including ordinary non-macro code (`unquote-splicing: expected proper list, got X`).
- **Name clashes**: A `def`/`defmacro` collision, a `defmacro`/`defmacro` collision, or a local definition sharing the name of an imported macro is a **compile error** (as is a top-level definition sharing the name of any unqualified import; see [Modules & Imports](#modules--imports)). (A local *variable* binding with the same name as a macro, including a `match`/`recv-match` pattern variable bound at any nesting depth, simply shadows/suppresses expansion in its scope.)
- **Reserved user names**: Defining a user `def` named `__xam_*` is rejected.
- **Macro-time helpers named like builtins**: a helper such as `(def string-find ...)`, `(def not ...)` or `(def nth ...)` is what macro bodies call, but the expander's own code (the privacy check of macro output, expansion-site resolution, and each macro's argument-count check and argument bindings) always calls the real builtins, so such a helper can neither hide a private symbol from the privacy check nor change how output resolves or how arguments bind.
- **Macro output is source syntax**: symbols, numbers, strings, lists (dotted pairs included) and plain vectors. A map, packed vector, closure or future anywhere in an expansion, even under `quote`, is a compile error (`Macro output cannot contain a value with no source syntax: #<map:1>`) in every pipeline, `alien-eval` included.
- **Declarations resolved before expansion**: a macro cannot emit `(module ...)` or `(import ...)` (`Macro expansion cannot emit (import ...) declarations`).
- **`defmacro` placement**: a `defmacro` must be a top-level form or sit directly in a module body; one inside a user-written `(progn ...)` is rejected (`defmacro must be a top-level form, not inside (progn ...): m`). A macro may still emit a `(progn ...)` holding a `defmacro`, which the next expansion wave collects. A user-written top-level or module-level `(progn ...)` is spliced into separate top-level forms only when it mentions a macro (the expander walks only such forms, and splices every `progn` it reaches, macro output included); any other `progn` stays one expression, so a `def`, `struct`, `data`, `type`, `export` or `extern-c` written inside it is a call of an unbound name in the compiler and in `alien-eval` alike (`Unbound variable: def`).
- **Types are never expanded**: `(type ...)` aliases, parameter, binder and field types, `lambda` `-> RetType` annotations and `def` return types stay untouched, so a user macro named `vec` cannot retype `(vec i64)`. Only the predicate of a return refinement `-> (T pred)` (one that mentions `result` or starts with a comparison or type predicate) expands as code, exactly as in `alien-eval`.
- **No nesting limit**: an expanded top-level form may nest deeper than the 256 levels the sandbox result copy accepts; such a batch is rerun with a flat postfix encoding of its result.
- **Expansion limits**:

  - **Maximum expansion depth:**
    - **Value:** `256`
    - **Notes:** Enforced in native expander and `alien-eval`
  - **Maximum total expansions:**
    - **Value:** `200,000`
    - **Notes:** Enforced in native expander and `alien-eval`
  - **Native step budget per sandbox batch:**
    - **Value:** `5 × 10^7` base + `10^6` / macro call site
    - **Notes:** Call site = macro name in head position outside quoted data; bonus capped at `3 × 10^4` steps per code pair of the batch so it stays bounded by source size
  - **Native per-compilation step pool:**
    - **Value:** Starts at `2 × 10^8`, gains same per-batch bonus, hard cap `10^9`
    - **Notes:** Runaway-expansion guard across batches
  - **Native memory per sandbox batch:**
    - **Value:** `64 MiB`
    - **Notes:** `alien-eval` enforces depth and count only (no step meter)
  - **Sandbox AST node budgets (`xa-jit-sandbox`):**
    - **Value:** `<= 10,000` pre-macro, `<= 20,000` post-macro
    - **Notes:** Plus `<= 64` `or`-branches in `match`

### Post-Expansion Pruning & Cross-Unit `.xao` Macros

- **Macro-only helper pruning**: After macro expansion finishes, compile-time-only private helpers (`def-`) pulled into a macro program and unreferenced by surviving runtime code are automatically pruned from the output.
  - Helpers carrying contracts (`requires`/`ensures`/`decreases`) or inline refinements are **never** pruned.
  - A helper whose only remaining reference is through its macro-time copy (`__xa_mh_<name>`, which is always stripped) is pruned like any other macro-only helper.
- **`.xao` multi-unit builds**:
  - Only **exported** macros are generated across compilation units.
  - Helper aliases use the exact prefix `__xam_p<digits>_` with separate private/public helper maps and a dedicated type map.
  - Every unit is parsed in isolation, and macro-cache keys are full SHA-256 digests.

---

<a id="pure-concurrency--erlang-style-actors"></a>
## Pure Concurrency & Actors

Alien separates **zero-capability deterministic data parallelism** from **explicit `!actors` message-passing concurrency**, and ships two actor execution models behind the same core message-passing API: stock OS-thread actors by default, and opt-in **ACR (`--acr`)** M:N preemptive green actors. For an end-to-end engineering guide, runnable examples, benchmarks, and guidance on when to pick each model, see the dedicated **[Concurrency Guide](concurrency-guide.md)**.

### Zero-Capability Pure Fork-Join (`par-let`, `pmap-vec`, `pfold`, `par-run`, `future`)

These constructs require **no capability tags**; the compiler statically verifies that their worker expressions/functions are pure. With `--acr`, the same operations use [green actors](ACR.md#structured-parallelism-on-green-actors) instead of stock worker threads:

- **[`(par-let ((x e1) (y e2) ...) body...)`](api-reference.md#zero-capability-pure-concurrency)**: Pure structured fork-join supporting 2-level nested divide-and-conquer, affine `!T` unique bindings, and direct Lean 4 extraction (modeled as pure sequential `let` bindings).
- **[`(pmap-vec f v)`](api-reference.md#zero-capability-pure-concurrency)**: Chunked pure parallel map over a vector `v`, returning a new vector.
- **[`(pfold f c e xs)`](api-reference.md#zero-capability-pure-concurrency)**: Deterministic parallel map-reduce with a fixed reduction tree that depends **only** on `n = (len xs)`, never on CPU count or thread scheduling:
  - If `n = 0`, returns `e`.
  - Otherwise, splits `xs` into `K = clamp(floor(n / 32), 1, 4096)` chunks `[floor(j*n/K), floor((j+1)*n/K))` for `j = 0 .. K-1`.
  - Each chunk is folded left starting from `e` via `(c acc (f x))`.
  - The `K` chunk results are then folded left with `c`.
  - **Determinism guarantee**: The result is bit-for-bit identical across 1 core, 4+ cores, and `alien-eval` for *any* combiner `c`, and equals the plain left fold `c(...c(c(e, f(x0)), f(x1))..., f(xn-1))` whenever `n < 64` or whenever `c` is associative with identity `e`.
- **`(par-run thunks)`**: Evaluates a vector of zero-argument pure thunks in parallel and returns a vector of their results in input order.
- **[`(future expr)`](api-reference.md#zero-capability-pure-concurrency) / `(force fut)` / `(futurep v)`**: Lazy/async worker-pool computation typed as `(future T)` (with `(force fut) -> T`, `(futurep v)` flow-sensitive narrowing, runtime `futurep` guard on tag 5 / subtag 176, and inline fallback inside sandboxes). See [Parameterized Futures (`(future T)`)](#parameterized-futures-future-t). Futures are reclaimed whether or not they are forced.

### Zero-Copy Borrowed `pmap`

[`(pmap f xs)`](api-reference.md#os-thread-actors--distributed-tcp-nodes) (`!actors`, with a statically verified pure worker `f`) provides zero-copy borrowed fork-join parallelism over a list:

- Shares read-only inputs directly across pool workers with **zero `mmap`/`munmap` for `<= 126` items**.
- Uses caller scratch-heap swap and `with-arena` frame isolation.
- Captures traps deterministically at the **lowest failing index**.

### `catch-return` Barrier in Concurrent Tasks

Every concurrent task body (`pmap`, `pmap-vec`, `pfold`, `par-let`, and `future`) establishes a `catch-return` barrier:

- Executing `(return-val ...)` inside a task body **cannot** exit an enclosing `catch-return` outside the task and raises `return-val outside catch-return` in every mode (AOT, JIT, sandbox, and `alien-eval`).
- The task barrier does **not** count toward the 1,709-level `catch-return` nesting limit.

### Actor Message-Passing Primitives (`!actors`)

Functions tagged `!actors` spawn and communicate with isolated, share-nothing actors ([`examples/multicore_actors.aln`](../examples/multicore_actors.aln)) using the same core primitives on both stock OS-thread actors and ACR `--acr` green actors:

- **Lifecycle & identity**: [`(spawn fn args)`](api-reference.md#os-thread-actors--distributed-tcp-nodes) creates an isolated actor with a private heap and guarded stack; `(self)` returns the calling actor's `pid` (see [Typed Actors (`(pid M)`)](#typed-actors-pid-m) for typed actor handles).
- **Mailboxes & receives**: [`(send pid msg)`](api-reference.md#os-thread-actors--distributed-tcp-nodes) enqueues asynchronously into `pid`'s lock-free MPSC mailbox (checking `msg` against `M` when the target handle has type `(pid M)`); [`(recv)`](api-reference.md#os-thread-actors--distributed-tcp-nodes) blocks for the next message; `(recv-timeout ms)` returns `(cons 'ok msg)` or `nil` on timeout.
- **Selective [`recv-match`](api-reference.md#os-thread-actors--distributed-tcp-nodes)**: Matches messages out of order while preserving unmatched messages in a GC-rooted FIFO stash, supporting ADT/structural patterns, `:when` guards, and monotonic `(:after ms ...)` timeouts:

  **Alien:**

  ```lisp
  (def- collect-results ((k i64) (acc i64)) -> i64 !actors
    (if (<= k 0)
      acc
      (recv-match
        ((WorkResult id val) :when (> id 0)
         (collect-results (- k 1) (+ acc val)))
        ((:after 5000)
         (error "Timed out waiting for actor worker result")))))
  ```

  **Rendered Erlang (`build/alien --render erl`):**

  ```erlang
  % local
  % !caps: !actors
  % -spec collect_results(integer(), integer()) -> integer().
  collect_results(K, Acc) ->
      case (K =< 0) of
          true -> Acc;
          false ->
              receive
                  {workresult, Id, Val} when (Id > 0) -> collect_results((K - 1), (Acc + Val))
              after 5000 ->
                  error("Timed out waiting for actor worker result")
              end
      end.
  ```

  See full rendered Erlang views of the runnable actor demos in [`docs/rendered/erlang/examples/multicore_actors.erl`](rendered/erlang/examples/multicore_actors.erl) and [`docs/rendered/erlang/examples/tcp_actors.erl`](rendered/erlang/examples/tcp_actors.erl).

  A `:when` guard may receive too (`recv`, `recv-timeout`, a nested `recv-match`, inside `xa-try` or not). It sees the whole mailbox in arrival order, including the message under test. Messages are tracked by identity rather than value, so duplicates such as two `'a` messages are never confused. If the guard consumes the message under test, a truthy guard still runs its arm, while a falsy one skips that message's remaining arms. Messages already tested are not tested again; the rest, including any the guard moved into the stash, are tested next.
- **Monitoring**: [`(monitor pid)`](api-reference.md#os-thread-actors--distributed-tcp-nodes) delivers a unidirectional `(down pid normal)` or `(down pid error)` notification to the calling actor when `pid` exits.
- **Zero-copy large binaries**: Immutable strings/binaries `>= 4 KB` sent between actors are promoted once to off-heap atomic ref-counted `SHARED_BIN` buffers and shared across threads with zero copies (`eq` preserves pointer identity across fan-out).
- **Stock OS-thread actors & distributed TCP nodes (`!net`)**: On stock Alien (default), each actor runs on its own Linux `clone` OS thread with a private `2 MiB` nursery (zero global STW GC pauses) and a `2 MiB` stack guarded by a `PROT_NONE` red-zone page (`gs:[504]`, raising `LispError: Stack overflow` rather than `SIGSEGV`; the main thread limit comes from `RLIMIT_STACK`, capped at `1 GiB`). Stock builds also support distributed [`node-listen`](api-reference.md#os-thread-actors--distributed-tcp-nodes) / [`node-connect`](api-reference.md#os-thread-actors--distributed-tcp-nodes) routing to remote PIDs (`make-pid`) over loopback-by-default (`127.0.0.1`) TCP with mandatory `ALIEN_NODE_COOKIE` mutual HMAC-SHA256 authentication and bounded back-pressure (see [Verification & Security](verification-and-security.md#7-authenticated-loopback-tcp-actor-transport-node-listen--node-connect)).

### Fault Tolerance & Supervision ([`lib/acr_supervisor.aln`](../lib/acr_supervisor.aln))

When compiling with `--acr --lib-dir lib`, import `(import acr_supervisor)` (or `(import acr_supervisor :as sup)`) for Erlang/OTP-style bidirectional links, exit trapping, explicit exit signals, and restart supervisors:

- **`(link pid)` / `(unlink pid)`**: Establish or remove a bidirectional link; an abnormal exit propagates to linked peers unless they trap exits.
- **`(trap-exit flag)`**: Enables (`t`) or disables (`nil`) exit trapping on the current actor, delivering exit signals as `(exit from-pid reason)` mailbox messages instead of terminating the actor.
- **`(exit-actor pid reason)`**: Sends an exit signal (including untrappable `'kill`) to `pid`.
- **`(start-supervisor strategy child-specs max-restarts)`** and **`(start-supervisor-opts strategy child-specs max-restarts max-seconds)`**: Starts a supervisor actor managing `(list id fn args)` child specs under `'one-for-one`, `'one-for-all`, or `'rest-for-one` restart strategies with a sliding restart-intensity window (`max-restarts` within `max-seconds`; `start-supervisor` defaults to 60 seconds). See [Concurrency Guide: Links, Trapping Exits & Supervision Trees](concurrency-guide.md#5-links-trapping-exits--supervision-trees) for protocol messages and full examples.

### Non-Blocking Socket & File I/O under ACR

Under `--acr`, blocking sockets and filesystem builtins never stall scheduler worker threads:

- **IPv4/IPv6 TCP & UDP ([`lib/acr_net.aln`](../lib/acr_net.aln))**: `(import acr_net)` exposes `acr-tcp-*`, `acr-udp-*`, DNS, and zero-copy `sendfile`/`splice` transfers, backed by an owned 4,096-slot handle table, `MSG_NOSIGNAL`, and per-worker Linux `epoll` shards (with dedicated fallback reactors, opt-in `io_uring` via `ALIEN_ACR_IO_URING=1`, and `kqueue` on Apple targets; dual-arch x86-64 and AArch64).
- **Unix domain sockets (`unix-*`)**: All 8 `AF_UNIX` builtins (`unix-listen`, `unix-connect`, `unix-accept`, `unix-read-line`, `unix-read-line-bounded`, `unix-write`, `unix-write-bounded`, `unix-close`) are multiplexed non-blockingly through the same reactor.
- **Dirty I/O file operations**: `read-file`, `write-file`, `append-file`, `bytes-write-file`, `sys-stat`, `sys-mkdir`, `sys-rename`, and `sys-unlink` park the calling green actor in `ST_WAITING_IO` (state 5) and offload syscalls to a bounded dirty I/O OS thread pool (`ALIEN_ACR_DIRTY_WORKERS`, default 2, range 1..16).

### Futures & Closures in Actor Messages

- **Futures**: Sending a `future` to a local actor via `send` or as a `spawn` argument (bare or nested inside a list, vector, or map) is supported. Sending a future to a remote (TCP) PID raises `Unserializable message value`.
- **Closures**: Closures are rejected in both local and remote actor messages (including under `--acr`).

### Opt-In M:N Green Actors (ACR: `--acr`)

Alien ships with lean native OS-thread (`clone`) actors by default so CLI tools, scripts, and pure fork-join workloads pay zero scheduler or preemption overhead. For high-fanout servers, supervision trees, rapid actor churn, and preemptive fairness across tens to hundreds of thousands of actors, opt into **ACR (Alien Concurrent Runtime)** via `build/alien --acr` (or `--runtime=acr`, supporting both `--target x86-64-linux` and `--target aarch64-linux`):

- **Zero stock cost**: Default builds without `--acr` never invoke ACR codegen or runtime code, and [eligible actor-free x86-64 files](ACR.md#1-zero-stock-cost--repository-layout) passed to `--acr` can delegate to stock compilation unless `--no-actor-fastpath` is specified.
- **Lightweight green actors**: Each ACR actor uses a `16 KiB` initial nursery (`ALIEN_ACR_NURSERY_KB`) and a `256 KiB` guarded stack (`ALIEN_ACR_STACK_KB`), scheduled preemptively by reduction count (`ALIEN_ACR_BUDGET`, default 2000) with zero-syscall context switches (x86-64 `wrgsbase` / AArch64 `x28`), work-stealing with Dekker idle-worker wakeups, slab slot recycling, and pooled TC detachment.
- **Supported I/O and fail-closed rejections**: TCP/UDP/Unix sockets and distributed TCP actor nodes (`node-listen`/`node-connect`) park non-blockingly on the reactor and dirty I/O pool. File and metadata operations, `read-line`, `sys-exec`, and `proc-*` also use the dirty I/O pool (with forced-exit subprocess cancellation). `--acr` rejects only `xa-jit-call`, `xa-jit-sandbox*`, and `mmap-file`.
- **Next reading**: See the **[Concurrency Guide](concurrency-guide.md)** for full examples, benchmarks, and guidance on when to use (or skip) ACR, and the **[ACR Runtime Reference](ACR.md)** for internal architecture and tuning details.

### Fresh `with-arena` Budget per Task

Every concurrent task body (each `pmap`, `pmap-vec` and `pfold` element or combine call, each `par-let` binding, and each `future` body) starts with its own empty 64-level [`with-arena`](#scoped-pure-bump-arenas-with-arena) budget, however it is scheduled: on a pool worker, run by a work-stealing caller, or inline on the calling thread (small inputs, nested tasks, and forced futures). Inside 60 open arenas a task body can still open 10 (or its own full 64), and its 65th nested arena still raises `with-arena nesting depth exceeded`. This holds on x86-64 and AArch64 (AOT and JIT), in `alien-eval`, and in `alien-air-eval` (which runs forced futures but no pool constructs). Inside `xa-jit-sandbox`, where `xa-try` is unavailable to isolate the task, a body that runs inline on the calling thread shares the caller's budget.

---

## Coding Best Practices

These guidelines reflect the conventions enforced across Alien's standard library, native tools, and scripts.

- **Functional Core, Imperative Shell (Minimize Impure Code)**: Keep parsing, domain logic, transformations, formatting, and validation pure (no capability tags). Pure functions are `--caps none` testable, eligible for `-O2` CSE/DCE, parallelizable via [`par-let`](api-reference.md#zero-capability-pure-concurrency)/[`pmap-vec`](api-reference.md#zero-capability-pure-concurrency)/[`pfold`](api-reference.md#zero-capability-pure-concurrency), and directly extractable to Lean 4. Push `!io`, `!fs-ro`, `!fs`, `!net`, `!exec`, `!actors`, and `!try` to thin outer entrypoints and adapters, and prefer `!fs-ro` over `!fs` for read-only filesystem helpers.
- **Use Gradual Static Typing & Parameterized Containers**: Annotate function parameters, return types (`-> T`), `struct` and `data` fields, and typed collections (`(vec T)`, `(list T)`, `(pvec T)`, `(map K V)`, `(fn (A ...) R)`), along with `(type ...)` aliases and [`newtype`](#nominal-newtype), to catch mismatches at compile time and unlock unboxed native storage (`RAW_I64_STRUCT`, `RAW_F64_STRUCT`, unboxed `f64`). Note that `src/xa_*.aln` compiler modules must remain Stage-0 compliant, whereas `tools/`, `lib/`, `tools/scripts/`, `examples/`, and user code should adopt full gradual typing. Reserve [`--no-typecheck`](cli-and-tooling.md#--no-typecheck-reference--compatibility) only for rapid scratch iteration.
- **Mark Internal Helpers `def-` & Use Canonical 1-Token Defaults**: Mark module-private helpers `def-` rather than `def`: this unlocks closed-world guard elision and the unboxed `f64` internal calling convention with no boxed entry wrapper (a public `def` keeps one for external callers), `-O2` inter-procedural bounds-check elimination (BCE), macro-only dead-code pruning, and clean module exports. Prefer canonical 1-token forms (`def`, `def-`, `struct`, `bind`) and [polymorphic defaults](api-reference.md#1-1-token-type-directed-polymorphic-operations) (`len`, `at`, `put`, `str`, `sym`, `int`, `cat`, `sub`, `byte`, `get`, `has`, `del`) over verbose long-form aliases.
- **Follow the 3-Layer Error Handling Split & Safe Equality**: Prefer Layer 1 safe lookups ([`map-get-or`](api-reference.md#safe-container-lookups--pure-parse-embedded-stdlib-6)/`get-or`, [`vec-get-or`](api-reference.md#safe-container-lookups--pure-parse-embedded-stdlib-6), [`pvec-get-or`](api-reference.md#safe-container-lookups--pure-parse-embedded-stdlib-6), [`list-head-or`](api-reference.md#safe-container-lookups--pure-parse-embedded-stdlib-6), [`try-parse-lisp`](api-reference.md#safe-container-lookups--pure-parse-embedded-stdlib-6)) and Layer 2 pure `Option`/`Result` ([`lib/result.aln`](../lib/result.aln), [`let-result`](api-reference.md#11-standard-pure-macro-library-libmacrosaln-15-macros), [`let-some`](api-reference.md#11-standard-pure-macro-library-libmacrosaln-15-macros) from [`lib/macros.aln`](../lib/macros.aln)) for expected domain errors. Reserve Layer 3 ([`xa-try`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15) and actor [`spawn`](api-reference.md#os-thread-actors--distributed-tcp-nodes)+[`monitor`](api-reference.md#os-thread-actors--distributed-tcp-nodes)) for coarse fault boundaries. Always compare strings, BigInts, floats, and compound structures with [`equal`](api-reference.md#predicates--equality) (or `=`/`f64=`), never `eq`.
- **Performance & Memory Idioms (Zero-GC Hot Paths)**: Write loops with tail recursion (keeping in mind the [tail-call return-guard caveat](#tail-calls) for indirect `funcall`/`apply` calls returning composite types). Use affine `!T` unique containers (`!map`, `!vec`, `!i64-vec`, `!f64-vec`) for zero-branch FBIP updates, wrap short-lived intermediate allocations in [`(with-arena ...)`](#scoped-pure-bump-arenas-with-arena), use [`slice`](api-reference.md#zero-copy-slices-slice), [`bytes-*`](api-reference.md#5-byte-scanners--immutable-binary-operations), [`string-eq-at`](api-reference.md#zero-allocation-string-helpers), and [`string-find`](api-reference.md#zero-allocation-string-helpers) for zero-allocation scanning, and use pure `par-let`/`pmap-vec`/`pfold` for deterministic multicore work.
- **Inline Contracts & Verification**: Attach `requires`/`ensures`/`decreases` clauses or inline refinements `(x i64 (> x 0)) -> (i64 (>= result 0))` to core pure invariants and prove them with [`--verify-native`](verification-and-security.md#3-zero-dependency-native-certifying-verifier---verify-native--alien-verify) or [`--verify`](verification-and-security.md#2-mechanized-lean-4-extraction--alien---verify) (zero runtime overhead by default unless `--check-contracts` is enabled).
- **Documentation, Formatting & Alien-First Scripting**: Place a concise 1–2 line `;;` docblock directly above every top-level definition explaining **why** it exists and **what** it guarantees (never repeating basic parameter/return signatures, avoiding prose em dashes, and leaving no blank line before `def`/`def-` so [`alien-render`](cli-and-tooling.md#7-human-code-review-rendering--git-diffs-alien-render) preserves it). Format code with [`alien-fmt --check`](cli-and-tooling.md#8-formatting--automatic-macro-discovery-alien-fmt), and author repo scripts and tooling as executable `.aln` programs (`#!/usr/bin/env alien-run`, reusing `lib/*`; see [`lib/SCRIPTING.md`](../lib/SCRIPTING.md)) instead of shell or Python unless there is a strong reason to stay outside Alien.

### Idiomatic Example: Functional Core, Imperative Shell

Keep contract-bearing pure core logic in its own zero-capability file (`billing_core.aln`) so `--verify-native --caps none` (or `--verify`) can prove invariants statically without pulling in `!io` entrypoints:

```lisp
;; billing_core.aln -- pure, contract-verified domain rule (`--caps none`)
;; Clamp a positive debit against a non-negative balance.
(def clamp-debit ((bal i64 (>= bal 0)) (amt i64 (> amt 0))) -> (i64 (>= result 0))
  (if (<= amt bal) (- bal amt) 0))
```

```bash
build/alien --file billing_core.aln --verify-native --caps none --json
# => {"ok":true,"stage":"verify-native",...,"contracts":1,"specs":1,"vcs":6,"kernel_certs":4,...}
```

Then wire parsing (`lib/result.aln` + `lib/macros.aln`) and `!io` printing in a thin outer shell (`billing_cli.aln`):

```lisp
(import result)
(import macros)

;; Reject fields that are not exactly one bounded integer before adding them.
(def- parse-budget-field ((text str)) -> (Result i64 str)
  (let-result ((forms (parse-lisp-result text)))
    (match forms
      ((list n) :when (and (numberp n) (not (f64p n)) (<= -1000000 n) (<= n 1000000))
       (Ok n))
      (_ (Err "expected one integer between -1000000 and 1000000")))))

;; Parse two budget fields and enforce a non-negative total.
(def- total-budget ((cfg (map str str)) (k1 str) (k2 str)) -> (Result i64 str)
  (let-result ((a (parse-budget-field (map-get-or cfg k1 "0")))
               (b (parse-budget-field (map-get-or cfg k2 "0"))))
    (let ((sum (+ a b)))
      (if (< sum 0)
        (Err "budget must be non-negative")
        (Ok sum)))))

;; Clamp a positive debit against a non-negative balance.
(def- clamp-debit ((bal i64 (>= bal 0)) (amt i64 (> amt 0))) -> (i64 (>= result 0))
  (if (<= amt bal) (- bal amt) 0))

;; Thin imperative shell: isolate I/O and error reporting at the entrypoint.
(def main () !io
  (let ((cfg (map "ops" "40" "ml" "25")))
    (match (total-budget cfg "ops" "ml")
      ((Ok total) (print (clamp-debit total 15)))
      ((Err msg) (print-err msg)))
    nil))
```

```bash
build/alien --lib-dir lib --file billing_cli.aln --run main
# => 50
#    nil
```

---

## Detailed Runtime & Parity Semantics

Alien maintains strict value and error parity across AOT (`-O1`, `-O2`, GC64K), `--jit-aln`, `xa-jit-sandbox`, `--eval-fast`, and `alien-eval`.

### Embedded Stdlib Everywhere

The embedded standard library ([`src/xa_stdlib_embed.aln`](../src/xa_stdlib_embed.aln) and [`src/xa_stdlib.aln`](../src/xa_stdlib.aln), including the 12 public stdlib functions: 6 persistent 32-way vector ops [`pvec-empty`](api-reference.md#persistent-32-way-vectors-pvec-embedded-stdlib), `pvecp`, `pvec-len`, `pvec-ref`, `pvec-set`, `pvec-push`, plus 6 safe lookup/parse helpers [`map-get-or`](api-reference.md#safe-container-lookups--pure-parse-embedded-stdlib-6), `get-or`, `vec-get-or`, `pvec-get-or`, `list-head-or`, `try-parse-lisp`, alongside [`parse-lisp`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15), [`format-sexp`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15), [`format-program`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15), [`xa-std-sort-keys`](../src/xa_stdlib.aln#L1528), and [`xa-std-f64-parse`](../src/xa_stdlib.aln#L821)) is present in **AOT, `--jit-aln`, and `xa-jit-sandbox`**.

- **Immunity to user shadowing**: If a user program defines a function with the same name as a builtin (`reverse`, `get`, `cons`, `len`, `str`, `cat`, `<`, `vec`, `apply`, etc.), the compiler respells the embedded stdlib's internal call sites and value references to the real builtins so `map-keys`, `format-sexp`, `parse-lisp`, `format-program`, and `pvec-*` keep working reliably.
- The self-test verifies every builtin in the compiler's builtin tables plus all public stdlib functions across AOT, `--jit-aln`, and sandbox (excluding `xa-jit-*` inside sandboxes, which can never hold `jit`).

### Numeric & Vector Semantics

- **Dynamic `f64` arithmetic**:
  - `+`, `-`, `*` (two or more operands), binary `/`, and `<`, `>`, `=` accept boxed `f64` operands dynamically even when the compiler cannot infer `f64` statically, with the exact same semantics as `f64+`, `f64-`, `f64*`, `f64/`, `f64<`, `f64>`, `f64=` (every comparison with `NaN` is `nil`, signed zero `-0.0`, infinities).
  - Mixing an integer with an `f64` is an error (`Expected integer`) in both typed and untyped code; convert explicitly with `(f64 n)` or `(f64->int x)`. When the first two operands of `+`, `-` or `*` are both `f64` the whole call is an `f64` fold, so a later non-`f64` operand raises `expected an f64 value, got <type>` instead (`(+ 1.5 2.5 3)`), identically for direct calls, `apply`, first-class calls, the sandboxes and `alien-eval`.
  - `<=`, `>=`, and unary `-` are **not** defined on `f64` and raise `Expected integer` in both modes. Negate a float with `(* a -1.0)` or `(* a (f64 "-1.0"))`.
- **`f32-vec` reductions accumulate in `f64`**:
  - [`f32-vec-dot`](api-reference.md#packed-8-wide-avx2-f32-vec-10) and `f32-vec-sum` widen every element to `f64` (the product of two `f32` values is exact in `f64`) and accumulate in `f64` across every path (AVX2 main loop, scalar tail, and SSE2 fallback). Thus `f32-vec-dot` on 40 elements of `1e30` produces `~4.0e+61` (`4.0000001203797307e+61`), matching 3 elements giving `~3.0e+60` (`3.000000090284798e+60`) rather than overflowing to `inf`. Only the 4-wide lane summation order differs between the vector loop and scalar tail.
  - `f32-vec-add` and `f32-vec-scale` are element-wise IEEE `f32` operations on every path (producing `inf` on `f32` overflow).
- **`i32-vec` arithmetic**:
  - [`i32-vec-add`](api-reference.md#packed-8-wide-avx2-i32-vec-9) wraps 32-bit lanes modulo `2^32`; `i32-vec-dot` and `i32-vec-sum` return exact arbitrary-precision integers.
- **`f64-vec` representation, coercion & numerics**:
  - `f64-vec` is a distinct typed vector with its own header subtag (`f64-vecp`), printing as `#<f64-vec:N>` (never as a string). Every [`f64-vec-*`](api-reference.md#native-scalar-f64--256-bit-avx2fma3-f64-vec-24) operation rejects other types, and string operations reject `f64-vec`s.
  - `equal` and HAMT map keys compare elements IEEE-style (`0.0 == -0.0`, `NaN != NaN`).
  - **Coercion rule**: Element writes (`f64-vec-from-list`, `f64-vec-set`, `put`) accept integers and convert them to `f64`; scalar operands (`f64-vec-scale`, `f64-vec-axpy`) **must** be `f64`.
  - **Cross-CPU rounding**: AVX2+FMA3 kernels and the SSE2 fallback reduce `f64-vec-dot` / `f64-vec-sum` in different orders and FMA fuses multiply-add, so results can differ in the last bits across CPUs with vs. without AVX2+FMA3. On CPUs with FMA, x86-64 and AArch64 results match bit-for-bit, and reductions over `>= 128 KB` vectors use a fixed 4-chunk summation order, so results never depend on core count or the sandbox.
  - **Lean 4 model**: The predicate `f64-vecp` is accepted under `--lean`/`--verify` (mapping to `aF64VecP` over `AVal.f64vec`), while all `f64-vec-*` data/SIMD operations fail closed (`forbidden impure form` / unmodeled op).
- **Strict byte/string/slice checks**: [`bytes-concat`](api-reference.md#5-byte-scanners--immutable-binary-operations), `string-join`, and `slice-eq` strictly validate their arguments and raise `Expected pair` / `Expected string` on non-list, improper-list, or non-string/slice inputs on both targets and in `alien-eval`.

### Equality (`eq` vs `equal`)

- **[`eq`](api-reference.md#predicates--equality)** compares fixnums, symbols, `nil`, and `t` by value, but is **only a pointer/identity test on heap values** (bignums, strings, `f64`, pairs, vectors, maps, structs, etc.). For two heap objects with identical contents, the result of `eq` is **implementation-defined** (constant folding may share one literal, and backends differ).
- **[`equal`](api-reference.md#predicates--equality)** performs structural value equality across all types (IEEE-style on floats and `f64-vec`: `0.0 == -0.0`, `NaN != NaN`).
- **Nesting cap**: `equal` (and `member`/`assoc`) expands at most 512 container levels. Comparing two distinct pairs, non-empty vectors or maps, or raw structs nested 512 levels below the root raises `LispError: Maximum recursion depth exceeded`, while leaves (strings, bignums, floats, slices, packed vectors) compare at any level and `eq`-identical operands are decided by a depth-unlimited NaN scan (an object equals itself unless it holds a `NaN`). Map entries are decided independently of bucket order (a definitely unequal entry wins over a too-deep one), and map keys match with the same fresh budget as `get`; every backend and `alien-eval` agree.
- Always use `equal` (or `=` / `f64=`) to compare bignums, strings, floats, or compound structures. `alien --verify` rejects programs whose result depends on `eq` of two bignums or heap values.

### Tail Calls

Tail calls execute in constant stack space on both targets (x86-64 and AArch64), including `funcall`, `apply`, and functions with declared return types (`-> any`, `-> bool`, `-> i64`, `-> f64`, `-> str`, `-> sym`, `-> pair`, `-> list`, `-> vec`, `-> map`, `-> fn`, `-> slice`, `-> pid`, and packed SIMD vectors) via the O(1)-stack [`rt_tail_guard`](../src/xa_air_rt_link.aln#L1315) return-guard and multi-value truncation trampoline. Direct tail calls (including mutual recursion) to a known callee with the same declared return type, including `struct`, `data`/ADT, and `pvec` return types, also execute as direct O(1)-stack tail jumps. A module-private `def-` that returns a raw unboxed `f64` ([AIR §7.2](AIR.md#72-entries-and-representations)) ends in a closure, `funcall`, `apply` or `dyn` method call as an ordinary call that checks and unboxes the result, holding its frame while the callee runs; no tail-call loop passes through such a call, since a function that a closure body tail-calls never returns raw.

> **Caveat (Composite Return Guards on Indirect/Cross-Type Tail Calls)**:
> Inside a function declaring a `struct`, `data`/ADT, `pvec`, or multi-value `(values ...)` return type, an **indirect** tail call (`funcall`/`apply`) or a call to a callee that does not already enforce the same return guard runs the return check in the caller's frame rather than through `rt_tail_guard`, so unbounded indirect recursion returning a `struct`, ADT, or `pvec` can hit `LispError: Stack overflow`. Direct/mutual tail calls between functions with matching `struct`/`data`/`pvec` return types, and all tail calls in unannotated, `-> any`, `-> bool`, or built-in scalar/collection return functions, run in constant stack space.

Additional `apply` and profiling rules:
- **`apply` fast path**: Uses a fast path when the target is a fixed-arity closure called with `<= 6` arguments; all other cases (variadic builtins, `> 6` arguments, arity mismatch, improper list) fall back to the ordinary call path with exact diagnostics.
- **`apply` argument-count cap**: `(apply f xs)` accepts **arbitrarily long lists** for the six variadic builtins `+`, `*`, `list`, `vec`, `append`, and `cat`. All other callees are capped at **1,030 arguments** with named arity diagnostics.
- **`--profile`**: When profiling is active, the ordinary call path is used so call frames are recorded accurately.

### Canonical `map-keys` Order

[`(map-keys m)`](api-reference.md#persistent-32-way-hamt-maps-map) returns keys in a single **canonical, deterministic total order** independent of insertion order, the per-process `getrandom` hash seed (which stays randomized as a HashDoS defense), optimization tier (`-O1`/`-O2`), GC size, JIT, sandbox, or `alien-eval`.

Keys are compared first by **kind rank**, then ordered within the kind:

- **`0`:**
  - **Kind:** Integers (fixnum & BigInt)
  - **Within-Kind Ordering:** Numerically ascending
- **`1`:**
  - **Kind:** `f64`
  - **Within-Kind Ordering:** Numerically ascending, with every `NaN` last (`-0.0` and `0.0` are the same top-level map key; inside compound keys `-0.0` orders before `0.0`)
- **`2`:**
  - **Kind:** Strings
  - **Within-Kind Ordering:** Bytewise (UTF-8 byte order; shorter prefix first)
- **`3`:**
  - **Kind:** Symbols
  - **Within-Kind Ordering:** Bytewise by symbol name
- **`4`:**
  - **Kind:** `nil`
  - **Within-Kind Ordering:** Singleton
- **`5`:**
  - **Kind:** Pairs / lists
  - **Within-Kind Ordering:** Lexicographically (`car`, then `cdr`; e.g., `nil < (1 2) < (1 2 3) < (1 3)`, shorter list first)
- **`6`:**
  - **Kind:** Flat vectors (`vec`)
  - **Within-Kind Ordering:** By length, then element-wise
- **`7`:**
  - **Kind:** Maps (`map`)
  - **Within-Kind Ordering:** By size, then by their own sorted `map-keys`, then by values in that key order
- **`8`:**
  - **Kind:** Slices (`slice`)
  - **Within-Kind Ordering:** Bytewise
- **`9`:**
  - **Kind:** `i64-vec`
  - **Within-Kind Ordering:** By length, then element-wise numerically
- **`10`:**
  - **Kind:** Other handles (PIDs, closures, futures, etc.)
  - **Within-Kind Ordering:** Bytewise by printed form (`#<pid:0.1>`, `#<fn>`, `#<future>`)
- **`11`:**
  - **Kind:** `f64-vec`
  - **Within-Kind Ordering:** By length, then element-wise in IEEE order (`NaN` last; `0.0` and `-0.0` tie on equality)
- **`12–14`:**
  - **Kind:** Packed `f32-vec` (`12`), `i32-vec` (`13`), `u8-vec` (`14`)
  - **Within-Kind Ordering:** Classified after `f64-vec` in [`xa-std-kr`](../src/xa_stdlib.aln#L948) and compared by length, then element-wise (`f32-vec` in float order; `i32-vec`/`u8-vec` numerically)

> **Determinism tie exception**: Handles with identical printed forms, specifically two or more **closures** (`#<fn>`) or **futures** (`#<future>`), have no run-stable tie-breaker without running them, so multiple such keys in one map may appear in an unspecified relative order across runs. Likewise, because keys containing `NaN` are never `equal`, multiple distinct `NaN` keys may appear in any relative order (they print identically and are interchangeable). Every other key kind (including PIDs, `f64-vec`, `f32-vec`, `i32-vec`, and `u8-vec`) has a strict total order.

Implementation & complexity guarantees:
- **Iterative structural comparison**: Compound keys are compared iteratively on an explicit work stack with no recursion limit beyond key depth. (Only keys that collide in the depth-limited hash and invoke `equal` on insertion can hit the recursion-depth error, well before `map-keys`.)
- **Bounded key hashing**: A key's structural hash reads at most 32 slots per vector and 16 levels, and every lookup or update charges a per-call work budget of 262,144 units (1 per node plus its hashed slots, 1 per 512 bytes of string/slice payload), so a key that is a heavily shared DAG (32 references to the same vector, 8 levels deep) hashes in bounded time. Equal keys always hash alike: when the budget runs out inside a map key, that map contributes only its size.
- **O(n log n) GC-safe merge sort**: Implemented in the embedded stdlib as [`xa-std-sort-keys`](../src/xa_stdlib.aln#L1528) (reached via runtime hook [`xfn___xa_sort_keys`](../src/xa_comp_mod_xao.aln#L1809)) using bottom-up merge sort with decorate-sort-undecorate (each key is classified once; slices and `f64` values are compared bytewise/numerically without printing).
- **Sandbox metering**: Inside `xa-jit-sandbox`, `map-keys` executes the sandbox's own fuel-metered, stack-guarded `xa-std-sort-keys` copy under the sandbox memory limit, and charges **4 fuel units per key upfront** for HAMT traversal.
- **Order-independence of all other map operations**: `get`, `has`, `len`, `equal`, `map-merge` (right operand wins), `map-from-pairs` (last duplicate wins), and `str`/`format-sexp` (`#<map:N>`, size only) do not depend on internal bucket order.
