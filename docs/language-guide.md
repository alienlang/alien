# Alien Language Guide

[Docs Index](README.md) · [API Reference](api-reference.md) · [CLI & Tooling](cli-and-tooling.md) · [Verification & Security](verification-and-security.md) · [Compiler Internals](internals.md)

This guide covers the complete syntax, type system, uniqueness and arena model, module system, hygienic macros, concurrency primitives, and exact runtime semantics of **Alien**. For per-function signatures and capability tags, see the [API & Builtins Reference](api-reference.md).

## Table of Contents

1. [Overview & Core Principles](#overview--core-principles)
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
   - [Immutable Records (`struct`)](#immutable-records-struct)
   - [Algebraic Data Types (`data`) & Exhaustive `match`](#algebraic-data-types-data--exhaustive-match)
5. [Affine Uniqueness (`!T`) & Scoped Arenas (`with-arena`)](#affine-uniqueness-t--scoped-arenas-with-arena)
   - [Explicit Affine Unique Types (`!T`)](#explicit-affine-unique-types-t)
   - [Scoped Pure Bump Arenas (`with-arena`)](#scoped-pure-bump-arenas-with-arena)
6. [Modules & Imports](#modules--imports)
7. [Effects & Capabilities](#effects--capabilities)
8. [Staged Hygienic Macros (`defmacro`)](#staged-hygienic-macros-defmacro)
   - [Macro Syntax & Native Sandbox Execution](#macro-syntax--native-sandbox-execution)
   - [Hygiene & `var#` Auto-Gensym Rules](#hygiene--var-auto-gensym-rules)
   - [Free Names & Module Template-Time Qualification](#free-names--module-template-time-qualification)
   - [Runtime Splicing, Name Clashes & Expansion Budgets](#runtime-splicing-name-clashes--expansion-budgets)
   - [Post-Expansion Pruning & Cross-Unit `.xao` Macros](#post-expansion-pruning--cross-unit-xao-macros)
9. [Pure Concurrency & Erlang-Style Actors](#pure-concurrency--erlang-style-actors)
   - [Zero-Capability Pure Fork-Join (`par-let`, `pmap-vec`, `pfold`, `future`)](#zero-capability-pure-fork-join-par-let-pmap-vec-pfold-future)
   - [Zero-Copy Borrowed `pmap`](#zero-copy-borrowed-pmap)
   - [`catch-return` Barrier in Concurrent Tasks](#catch-return-barrier-in-concurrent-tasks)
   - [Erlang-Style OS-Thread Actors (`!actors`)](#erlang-style-os-thread-actors-actors)
   - [Futures & Closures in Actor Messages](#futures--closures-in-actor-messages)
   - [Future BEAM-Style Runtime Extension](#future-beam-style-runtime-extension)
10. [Detailed Runtime & Parity Semantics](#detailed-runtime--parity-semantics)
    - [Embedded Stdlib Everywhere](#embedded-stdlib-everywhere)
    - [Numeric & Vector Semantics](#numeric--vector-semantics)
    - [Equality (`eq` vs `equal`)](#equality-eq-vs-equal)
    - [Tail Calls](#tail-calls)
    - [Canonical `map-keys` Order](#canonical-map-keys-order)

---

## Overview & Core Principles

Alien compiles pure S-expression ASTs directly into standalone, static, zero-libc Linux x86-64 ELF64 executables, strict W^X in-process JIT code, and kernel-checked Lean 4 proofs.

- **Pure S-expression ASTs & 1-token defaults**: Surface forms use short 1-token names (`def`, `def-`, `struct`, `data`, `module`, `import`, `with-arena`, `par-let`, `future`, `recv-match`, `bind`, `map`, `match`, `case`) paired with 12 type-directed polymorphic defaults (`len`, `at`, `put`, `str`, `sym`, `int`, `cat`, `sub`, `byte`, `get`, `has`, `del`).
- **Strictly immutable**: Alien has no mutable variables, no mutable globals, and no heap write barriers. Persistent collections (32-way HAMT maps, 32-way `pvec` vectors, flat `#(...)` vectors, packed SIMD vectors, zero-copy slices, and immutable `bytes-*`) replace mutation, while explicit affine uniqueness (`!T`) and compiler-proven FBIP recover in-place speed safely.
- **Pure by default**: Every `def` and `def-` with no capability annotations is statically pure. Side effects must be declared explicitly and transitively (`!io`, `!fs-ro`, `!fs`, `!net`, `!exec`, `!actors`, `!jit`, `!try`, `!dyn`).
- **Boolean truthiness**: Only `nil` is false; every other value (`t`, `0`, `""`, empty vectors, maps, etc.) is truthy.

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
- Dotted-pair syntax is rejected inside `#(...)` vector literals (`Dotted pair syntax not allowed inside vector literal`).

### Vector Literals

`#(...)` constructs a flat immutable vector literal.

- `#(...)`, `'#(...)`, and `(quote #(...))` are equivalent and evaluate to a flat vector in every pipeline (AOT, `--jit-aln`, `xa-jit-sandbox`, `--eval-fast`, and daemon compiles).
- Code passed as data (for example, the output of `parse-lisp`) carries vector literals as real vectors and is normalized to the same `(__xa_vec_lit ...)` form that the file reader produces.
- Large vector literals (thousands of elements) are supported.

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

| Input token | Parsed as | Notes |
|---|---|---|
| `1.5`, `-0.5`, `+1.25`, `1e5`, `2E-3`, `1.0e+22`, `-0.0` | `f64` literal | Constant built once at startup, statically typed `f64` |
| `12`, `-7`, `0` | Exact integer | Arbitrary precision |
| `+7` | Symbol `+7` | Leading `+` without `.` or `e`/`E` stays a symbol |
| `1.`, `.5`, `-.5`, `1e`, `e5`, `1e+`, `1.5e`, `1.e5`, `1.2.3`, `1/2`, `0x1f`, `a.b`, `.`, `..`, `-`, `+` | Symbol | Does not match the `f64` literal grammar |
| `\|1.5\|` | Symbol `1.5` | Use bar-escaping for a symbol whose name looks like a float |

Key rules for `f64` literals:

- **Typing & data**: In code, a float literal is built once at startup and statically typed `f64` (so `(f64+ 1.5 x)` and `(+ 1.5 x)` with `x : f64` take the unboxed SSE2 path just like a typed variable). Inside quoted data `'...` and vector literals `#(...)`, it is an `f64` element. `match` patterns compare float literals with `equal`. The older `(f64 "1.5")` form continues to work.
- **Printing float-like symbols**: `format-sexp` prints any symbol whose name matches the float literal grammar as `|name|`.
- **No `case` float keys**: Using a float literal as a `case` key (alone or inside a key list) is a **compile error** (`Float literal not allowed as a case key ...`; `alien-eval` raises the same message when it reaches the `case`). Because `eq`/`equal` on floats has edge cases (`0.0 = -0.0`, `NaN != NaN`), compare floats with `f64=` in an `if` or `cond`.
- **Tooling behavior**:
  - `alien-opt` never rewrites `f64` expressions (all arithmetic laws require a proven integer/fixnum operand and constant folding only folds integers), preserves `0.0` vs `-0.0` as distinct, and prints float literals back as literals.
  - `alien-lean` fails closed: a float literal anywhere in a program is a parse error (`not modelled`), and the Lean `aPrint` model bars float-like symbols identically to the runtime.
  - `alien-render` emits plain host float literals in Python/JS/TS/Rust and keeps them verbatim in `compact`.

### Exact `f64` Text Round-Tripping (Ryu & Eisel-Lemire)

`f64->str`, `str`, `print`, and `format-sexp` print the **shortest decimal** that parses back to the exact same IEEE-754 double (for example `0.1234567891`, `0.30000000000000004`, `5.0e-324`, `1.7976931348623157e+308`), so `(f64= x (f64 (f64->str x)))` holds for every finite `x`.

- **Formatting style**:
  - Positional with at least one fractional digit (`123.5`, `100.0`, `0.0001`) when `1e-4 <= |x| < 1e15`.
  - Scientific `d.ddde+X` / `d.ddde-X` (`1.0e+22`, `1.234e-5`) outside that range.
  - Special values: `-0.0` prints `-0.0`, NaN prints `nan`, infinities print `inf` and `-inf`.
  - `(parse-lisp (format-sexp x))` returns a bit-identical `f64` for every finite `x`. There are no reader literals for `inf`, `-inf`, or `nan` (they print as those names and read back as symbols); construct them with `(f64 "inf")`, `(f64 "-inf")`, and `(f64 "nan")`.
- **Printer implementation (`rt_ryu`)**: Native, allocation-free implementation of Ulf Adams' Ryu using 64×64→128-bit multiplications against 125-bit `5^k` tables rebuilt per use from 26-spaced base entries plus 2-bit corrections. Bounded work, zero bignums (`(f64->str 1.5)` needs ~1 KB of sandbox memory), and identical across `-O1`, `-O2`, GC64K, JIT, sandbox, and `alien-eval`.
- **Parser implementation (`(f64 "...")`)**: Correctly rounded (nearest, ties to even) across three tiers:
  1. Inline fast path for `<= 15` significant digits and `|exponent| <= 22` (one exact rounding).
  2. Native Eisel-Lemire parser (`rt_el_scan`, 19 significant digits plus sticky tail, sharing the `5^k` tables) for longer mantissas, larger exponents, and subnormals.
  3. Exact big-integer fallback `xa-std-f64-parse` (runtime hook `xfn___xa_f64_parse`) only for rare undecided cases (within 16 units of a 128-bit rounding boundary, exact halfway ties, values below ~`2^-1021` with an unclear rounding bit, or inputs with no digits).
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
- **`str` vs `format-sexp`**: `(str 'sym)` on a bare symbol returns its raw, unescaped name. Escaping applies to `format-sexp`, `print`, and symbols nested inside compound values (Lean model: `aPrint` / `aSymRepr`).

### One-Reader Parity Across the Toolchain

Every reader in the Alien ecosystem implements the exact same lexical and grammar rules (`|...|` symbols, bare-`.` dotted pairs, `#(...)` vectors, `f64` literals, and `->>` expansion):

- Native `rt_parse_lisp` (compiler source files and `--aln-file-arg`)
- Embedded stdlib `parse-lisp` (runtime `parse-lisp` builtin)
- `alien-eval` (reference interpreter)
- `alien-opt` (E-graph optimizer)
- `alien-render` (code-review & compact renderer)
- `alien-lean` (agrees on all constructs except float literals, which fail closed as unmodeled)

---

## Definitions, Bindings & Control Flow

### Functions, Local Bindings & Pipelines

| Form | Description |
|---|---|
| `(def name (params...) [-> ret] [!caps...] [contracts...] body...)` | Top-level public function (pure by default). |
| `(def- name (params...) [-> ret] [!caps...] [contracts...] body...)` | Module-private / internal helper function; enables unboxed `$f64` ABI and inter-procedural BCE in `-O2`. |
| `(let ((x e1) (y e2)) body...)` | Parallel lexical bindings; duplicate names in one `let` are a compile error. |
| `(let* ((x e1) (y e2)) body...)` | Sequential lexical bindings; rebinding an earlier name in `let*` is legal. |
| `(bind (a b ...) producer body...)` | Destructure multiple return values produced by `(values v1 v2 ...)`. |
| `(values v1 v2 ...)` | Return multiple values (zero-TLS exact passing in `-O2`). |
| `(lambda (params...) body...)` | First-class lexical closure. |
| `(progn e1 e2 ...)` | Evaluate expressions in sequence and return the last value. |
| `(->> x form1 form2 ...)` | Tail-preserving hygienic thread-last pipeline (inserts the running value as the last argument of each step). |
| `(map k1 v1 ...)` | Construct an immutable 32-way HAMT map (`(map)` for empty). |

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
- **`(cond (test1 body1...) ... (t default...))`**: Multi-branch conditional evaluated top to bottom.
- **`(and e1 e2 ...)` / `(or e1 e2 ...)`**: Short-circuiting logical connectives returning the deciding value.
- **`(case expr (key1 body1...) ((k2 k3) body2...) (else default...))`**: Multi-way dispatch compiled to **O(1) jump tables** for integers and 3-byte symbols. Keys may be integers, symbols, strings, or lists of keys. Float literals are forbidden as `case` keys (compile error), and duplicate keys or multiple `else` clauses are compile errors.
- **`(catch-return body...)` & `(return-val expr)`**: Structured early exit from an enclosing `catch-return` block.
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

---

## Data Types, Generics, `struct`, `data`, and `match`

### Optional Gradual & Generic Type Hints

Type annotations are optional on `def`/`def-` parameters and return types (`-> T`), `let`/`let*` bindings, `struct` fields, and `data` constructor fields. Unannotated positions default to `any`.

| Category | Type Names |
|---|---|
| Scalars & atoms | `i64` (alias `int`), `f64`, `bool`, `str`, `sym`, `pid`, `any` |
| Persistent / boxed collections | `vec`, `map`, `slice`, `pair`, `list` |
| Packed SIMD vectors | `i64-vec`, `f64-vec`, `f32-vec`, `i32-vec`, `u8-vec` |
| Affine unique handles | `!vec`, `!map`, `!i64-vec`, `!f64-vec`, `!f32-vec`, `!i32-vec`, `!u8-vec` |
| User-defined & generic types | Any `struct`/`data` name, including parametric types like `(Option a)`, `(Result ok err)`, `(Box a)` |

Parameters and return types may also carry **inline refinements** `(x i64 (> x 0)) -> (i64 (>= result 0))` alongside block contract clauses (`requires`, `ensures`, `decreases`). Unlike unit tests that check individual example inputs, verified contracts mathematically guarantee an invariant holds for **all valid inputs** (verified in Lean 4 via `alien --verify` or natively via `alien --verify-native`) with zero runtime overhead unless `--check-contracts` is enabled. See [Verification & Security](verification-and-security.md#why-formal-verification-and-why-lean-4) for why this matters and how it works.

### Immutable Records (`struct`)

`(struct Name (field1 Type1) ...)` defines an immutable typed record, optionally parametric as `(struct (Box a) (val a))`.

Defining `(struct Point (x f64) (y f64))` generates:

- Constructor: `(make-point x y)`
- Predicate: `(point-p v)`
- Field accessors: `(point-x p)`, `(point-y p)`
- Functional updaters: `(point-with-x p nx)`, `(point-with-y p ny)`

**Unboxed numeric structs**:
- Structs whose fields are all `f64` compile to unboxed **`RAW_F64_STRUCT`** storage.
- Structs whose fields are all `i64` compile to unboxed **`RAW_I64_STRUCT`** storage.
  - Raw all-`i64` structs accept the full signed 64-bit integer range (`-2^63 .. 2^63 - 1`).
  - Passing a non-integer raises `Type error: expected i64, got <type>`.
  - Passing an integer outside the signed 64-bit range raises `i64 overflow: value is outside the 64-bit raw i64 range (...)` from both the constructor and every `-with-` updater.

### Algebraic Data Types (`data`) & Exhaustive `match`

`(data ...)` defines concrete or parametric algebraic data types with unification type checking, extracting directly to native Lean 4 `inductive` types:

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
    ((Some (Ok n)) :when (> n 10) (* n 2))
    ((Some (Ok n)) :when (> n 0) n)
    ((Some (Ok _)) 0)
    ((Some (Err _msg)) 0)))
```

`match` supports:
- **Deep nested patterns** over ADTs, `cons` pairs, `vec` structures, wildcard `_`, variable binders, and literals (including `f64` literals compared with `equal`).
- **`:when` guards** for conditional arms (guarded arms do not satisfy exhaustiveness on their own, so a fallback arm is required).
- **Non-duplicating `or`-patterns** such as `(or (cons 'err _) (cons nil _) (vec 'err _))` (capped at `64` `or`-branches in sandboxed compilations).
- **Static exhaustiveness checking** across nested ADT patterns and **O(1) grouped ADT jump tables** in codegen.

---

## Affine Uniqueness (`!T`) & Scoped Arenas (`with-arena`)

### Explicit Affine Unique Types (`!T`)

Prefixing a supported collection type with `!` marks a value as **affinely unique** (used at most once along any control-flow path):

```text
!vec   !map   !i64-vec   !f64-vec   !f32-vec   !i32-vec   !u8-vec
```

When the compiler proves a value is unique, functional updates such as `(put v i x)` or `(del m k)` lower directly to **zero-branch `rt_fbip_*` in-place mutation** while preserving pure value semantics:

```lisp
(def- bump-i32 ((iv !i32-vec) (i i64) (n i64)) -> !i32-vec
  (if (>= i n)
    iv
    (bump-i32 (put iv i (+ (at iv i) 1)) (+ i 1) n)))
```

Enforcement rules:
- Checked statically at compile time within a module (`XIF1` interface metadata) and across `.xao2` object boundaries at link time (`UNIQ_EXPORT` / `UNIQ_CHECKED`).
- Works inside `let`/`let*`, recursive loops, and `par-let` branches.
- **JIT / Sandbox entry restriction**: Host-callable JIT and sandbox entry functions (`xa-jit-call`, `xa-jit-sandbox*`) **reject** unique (`!`) parameters, because the host caller cannot statically prove uniqueness of runtime-supplied arguments.

### Scoped Pure Bump Arenas (`with-arena`)

`(with-arena body...)` executes `body...` on a scoped, pure, thread-local bump-allocation arena and automatically evacuates the returned value out of the arena on exit:

```lisp
(with-arena
  (let* (((m0 !map) (map))
         ((m1 !map) (build-unique-index 0 100 m0)))
    (len m1)))
```

Runtime guarantees:
- **64-deep TLS bump stack**: Arenas may nest up to 64 levels deep per thread.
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
- **Search & caching**: `--lib-dir <dir>` locates imported modules on disk; `--auto-xao` compiles and links changed modules incrementally via HMAC-SHA256-authenticated `XSG7`/`XAO6`/`XIF1` caches. See [CLI & Tooling](cli-and-tooling.md) for cache directory permissions and `alien-link` flags.
- **Path & export safety**: Strict symlink, path-traversal, and export-visibility checks prevent importing unexported or out-of-tree definitions.
- **Compiler-derived cross-module interfaces**: Each module's interface (`struct`/`data` definitions, `!` uniqueness, and explicitly typed signatures) is emitted by the compiler itself, so cross-module `struct`/ADT/`match` use, uniqueness (`UNIQ_EXPORT`/`UNIQ_CHECKED`), and static type/arity checks behave identically to whole-program builds. Inferred-only (unannotated) types are not exported.
- **Cross-module capability soundness**: Capabilities are enforced across `.xao2` boundaries (`CAP_EXPORT`/`CAP_CHECKED`); for example, a pure function in module A calling an `!io` function in module B is rejected at link time with `Capability error ... requires !io`.

---

## Effects & Capabilities

Every function without capability tags is **pure**. Functions performing side effects must annotate the required capabilities in their header, and callers must transitively include any capabilities of functions they call:

| Function Tag | `--caps` Token | Covers |
|---|---|---|
| *(none)* | — | Pure computation (zero side effects; eligible for `par-let`/`pmap-vec`/`pfold`/`future`, `-O2` CSE/DCE/LICM, and Lean 4 extraction) |
| `!io` | `io` | `print`, `print-err`, `read-line`, `cli-args`, `sys-argv`, `sys-time-ns` |
| `!fs-ro` | `fs-ro` | Read-only filesystem: `read-file`, `mmap-file`, `sys-stat`, `sys-readdir` |
| `!fs` *(or `!fs-rw`)* | `fs`, `fs-rw` | Filesystem writes (`write-file`, `bytes-write-file`, `xa-write-elf-raw`, `sys-mkdir`, `sys-rename`, `sys-unlink`). Note: `!fs` grants both `fs-ro` and `fs-rw`, and `fs-rw` implies `fs-ro`. |
| `!net` | `net` | TCP actor nodes (`node-listen`, `node-connect`, `make-pid`) and `AF_UNIX` sockets (`unix-*`) |
| `!exec` | `exec` | Subprocess execution (`sys-exec`) |
| `!actors` | `actors` | OS-thread actors & mailboxes (`spawn`, `pmap`, `self`, `send`, `recv`, `recv-timeout`, `recv-match`, `monitor`) |
| `!jit` | `jit` | Live W^X JIT and sandboxes (`xa-jit-call`, `xa-jit-sandbox`, `xa-jit-sandbox-stats`, `xa-jit-sandbox-isolated`) |
| `!try` | `try` | Error trapping (`xa-try`; independent of `jit`) |
| `!dyn` | *(fn-level)* | First-class effectful closures and indirect calls (`funcall`/`apply`) whose target may perform effects |

```lisp
;; Pure core: zero capability tags
(def- fib ((n i64) (a i64) (b i64)) -> i64
  (if (<= n 0) a (fib (- n 1) b (+ a b))))

;; Effectful shell: explicitly annotated
(def main () !io
  (print (fib 30 0 1)))
```

Capabilities are checked both statically (within modules and across `.xao2` via `CAP_EXPORT`/`CAP_CHECKED`/`EFF_ESCAPE`/`PURE_IND_CALL`, plus pure-worker gates on `pmap`/`pmap-vec`/`pfold`/`par-let`/`future`) and at runtime via the capability bitmask in `gs:[496]`, integrated with module-level `--caps none|all|<comma-list>`. For full security semantics, W^X/seccomp sandboxing, and Lean 4 proofs of capability isolation, see [Verification & Security](verification-and-security.md).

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
- **Standard library**: Import the 12 pure hygienic macros in [`lib/macros.aln`](../lib/macros.aln) via `(import macros)` with `--lib-dir lib` (demonstrated in [`examples/macros_demo.aln`](../examples/macros_demo.aln) and documented in [API Reference: Standard Pure Macro Library](api-reference.md#11-standard-pure-macro-library-libmacrosaln-12-macros)).

### Hygiene & `var#` Auto-Gensym Rules

Only `var#` bindings are hygienic. Each `var#` in a macro expansion is rewritten to a unique reserved symbol of the form `__mg_<id>_<name>`.

A macro expansion is permitted to emit a `__mg_<id>_<name>` symbol **only** if it satisfies one of:
1. It carries the expansion's **own** `<id>`.
2. It is **exact-match identical** to a gensym symbol present in the call's arguments or written literally in the macro's own definition (for instance, a macro-generated `defmacro` referencing its parent macro's `helper#`).
3. It is one of those permitted names followed by a suffix whose **first character is not alphanumeric** (for example, receiving `v#` and deriving `..._v-len`).
   > **Residual caveat**: If a caller simultaneously introduces both `v#` and `v-len#` in the same expansion id, a derived `..._v-len` name can collide with `v-len#`.

Emitting any other `__mg_*` symbol (such as synthesizing a sibling binding name from a received gensym) is a **compile error**.

### Free Names & Module Template-Time Qualification

- **Non-module free names**: Free names in a template other than module-level bindings (builtins, special forms, and other call-site names) resolve at the **expansion site**. A call-site local variable such as `car` will shadow the template's `car`, so templates must not rely on names that call sites may locally rebind.
- **Module template-time qualification**: Templates of macros defined inside a `(module ...)` additionally resolve that module's own functions and macros (along with its `:as` and unqualified imports) to the defining module's bindings.
  - **Flow analysis**: A quasiquote in a module macro body is walked as code with per-scope binders and qualified **unless** it is provably consumed only as data (comparisons, predicates, arithmetic, string builders, conditions, or lookup tables probed with quoted keys).
  - **What gets qualified**: Quasiquotes returned directly or flowing through `let`/`let*`/`car`/`nth`/`list`/helper arguments are qualified, as are quoted symbol literals in such code positions (`(list 'f1 a)`, `,(quote f1)`).
  - **What stays data**: A hole directly under a quote in a template (`',x`) is data and never qualified. A lookup table computed by a call and probed with a quoted key (`(assoc 'f1 (tbl))`) is data, so neither the table's keys nor its helper are rewritten.
  - **Macro-time helper copies**: Module helper functions whose return value reaches a macro result are qualified only in a dedicated **macro-time copy** (`<module>/__xa_mh_<name>`), called exclusively by the macro program at flowing call sites (of macro bodies and other macro-time copies) and stripped from the expanded output. The helper's runtime definition is never altered, so ordinary runtime callers see the exact unqualified values.
  - **Unmodified shapes & spliced-binder hygiene**: Call arguments (`(,fn ,a)`), dynamically computed symbols (`sym`/`cat`), quoted lists, `case` keys, and shapes the walker does not recognize are never rewritten. A free module symbol sitting next to a binder spliced in through an unquote hole is **not** captured by that binder (for example, `(let ,bnds (+ f1 ,a))` still resolves `f1` to the defining module's `f1`).
  - **Private helpers**: Referencing a module's private `def-` helper from a macro template is a `Module error` at the use site.
  - **Residual limits**: Helper functions belonging to *another* module, data-derived symbols (`(sym "f1")`), and tables of quoted lists or function names probed with quoted keys (where the table's *values* are later used as code) are not tracked by the flow analysis; templates constructed that way silently resolve to the caller's function of the same name.

### Runtime Splicing, Name Clashes & Expansion Budgets

- **Proper-list check for `,@`**: `unquote-splicing` (`@`) requires a proper list at runtime in **every** pipeline, including ordinary non-macro code (`unquote-splicing: expected proper list, got X`).
- **Name clashes**: A `def`/`defmacro` collision, a `defmacro`/`defmacro` collision, or a local definition sharing the name of an imported macro is a **compile error**. (A local *variable* binding with the same name as a macro simply shadows/suppresses expansion in its scope.)
- **Reserved user names**: Defining a user `def` named `__xam_*` is rejected.
- **Expansion limits**:

  | Limit | Value | Notes |
  |---|---|---|
  | Maximum expansion depth | `256` | Enforced in native expander and `alien-eval` |
  | Maximum total expansions | `200,000` | Enforced in native expander and `alien-eval` |
  | Native step budget per sandbox batch | `5 × 10^7` base + `10^6` / macro call site | Call site = macro name in head position outside quoted data; bonus capped at `3 × 10^4` steps per code pair of the batch so it stays bounded by source size |
  | Native per-compilation step pool | Starts at `2 × 10^8`, gains same per-batch bonus, hard cap `10^9` | Runaway-expansion guard across batches |
  | Native memory per sandbox batch | `64 MiB` | `alien-eval` enforces depth and count only (no step meter) |
  | Sandbox AST node budgets (`xa-jit-sandbox`) | `<= 10,000` pre-macro, `<= 20,000` post-macro | Plus `<= 64` `or`-branches in `match` |

### Post-Expansion Pruning & Cross-Unit `.xao` Macros

- **Macro-only helper pruning**: After macro expansion finishes, compile-time-only private helpers (`def-`) pulled into a macro program and unreferenced by surviving runtime code are automatically pruned from the output.
  - Helpers carrying contracts (`requires`/`ensures`/`decreases`) or inline refinements are **never** pruned.
  - A helper whose only remaining reference is through its macro-time copy (`__xa_mh_<name>`, which is always stripped) is pruned like any other macro-only helper.
- **`.xao` multi-unit builds**:
  - Only **exported** macros are generated across compilation units.
  - Helper aliases use the exact prefix `__xam_p<digits>_` with separate private/public helper maps and a dedicated type map.
  - Every unit is parsed in isolation, and macro-cache keys are full SHA-256 digests.

---

## Pure Concurrency & Erlang-Style Actors

Alien separates **zero-capability deterministic data parallelism** from **explicit `!actors` message-passing concurrency**.

### Zero-Capability Pure Fork-Join (`par-let`, `pmap-vec`, `pfold`, `future`)

These constructs require **no capability tags**; the compiler statically verifies that their worker expressions/functions are pure:

- **`(par-let ((x e1) (y e2) ...) body...)`**: Pure structured fork-join supporting 2-level nested divide-and-conquer, affine `!T` unique bindings, and direct Lean 4 extraction (modeled as pure sequential `let` bindings).
- **`(pmap-vec f v)`**: Chunked pure parallel map over a vector `v`, returning a new vector.
- **`(pfold f c e xs)`**: Deterministic parallel map-reduce with a fixed reduction tree that depends **only** on `n = (len xs)`, never on CPU count or thread scheduling:
  - If `n = 0`, returns `e`.
  - Otherwise, splits `xs` into `K = clamp(floor(n / 32), 1, 4096)` chunks `[floor(j*n/K), floor((j+1)*n/K))` for `j = 0 .. K-1`.
  - Each chunk is folded left starting from `e` via `(c acc (f x))`.
  - The `K` chunk results are then folded left with `c`.
  - **Determinism guarantee**: The result is bit-for-bit identical across 1 core, 4+ cores, and `alien-eval` for *any* combiner `c`, and equals the plain left fold `c(...c(c(e, f(x0)), f(x1))..., f(xn-1))` whenever `n < 64` or whenever `c` is associative with identity `e`.
- **`(future expr)` / `(force fut)` / `(futurep v)`**: Lazy/async worker-pool computation (with inline fallback inside sandboxes).
  > **Known caveat**: On the default legacy backend, a `future` dropped without ever being forced (or an errored future, or one shared with another thread) retains its 4 KiB block and result message for the life of the process; forced, unshared futures are freed. The portable runtime reclaims all futures. See [Compiler Internals](internals.md).

### Zero-Copy Borrowed `pmap`

`(pmap f xs)` (`!actors`, with a statically verified pure worker `f`) provides zero-copy borrowed fork-join parallelism over a list:

- Shares read-only inputs directly across pool workers with **zero `mmap`/`munmap` for `<= 126` items**.
- Uses caller scratch-heap swap and `with-arena` frame isolation.
- Captures traps deterministically at the **lowest failing index**.

### `catch-return` Barrier in Concurrent Tasks

Every concurrent task body (`pmap`, `pmap-vec`, `pfold`, `par-let`, and `future`) establishes a `catch-return` barrier:

- Executing `(return-val ...)` inside a task body **cannot** exit an enclosing `catch-return` outside the task and raises `return-val outside catch-return` in every mode (AOT, JIT, sandbox, and `alien-eval`).
- The task barrier does **not** count toward the 1,709-level `catch-return` nesting limit.

### Erlang-Style OS-Thread Actors (`!actors`)

Functions tagged `!actors` can spawn and communicate with isolated OS-thread (`clone`) actors (`examples/multicore_actors.aln`):

- **Per-actor heaps & stacks**: Each actor runs on its own OS thread with a lean `256 KB` private `gs:` TLS nursery (zero global stop-the-world GC pauses) and a `2 MiB` stack guarded by a `PROT_NONE` red-zone page (`gs:[504]`, raising `LispError: Stack overflow` with backtrace and exit code 1 rather than SIGSEGV; the main thread's stack limit comes from `RLIMIT_STACK`, capped at `1 GiB`).
- **Lock-free MPSC mailboxes**: `send` enqueues into the target's lock-free MPSC mailbox (`lock cmpxchg`/`xchg`); `recv` and `(recv-timeout ms)` block via `futex`.
- **Selective `recv-match`**: Matches messages out of order while preserving unmatched messages in a GC-rooted FIFO stash, supporting ADT/structural patterns, `:when` guards, and monotonic `(:after ms ...)` timeouts:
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
- **Monitoring**: `(monitor pid)` notifies the calling actor when `pid` exits.
- **Zero-copy large binaries**: Immutable strings/binaries `>= 4 KB` sent between actors are promoted once to off-heap atomic ref-counted `SHARED_BIN` buffers and shared across OS threads with zero copies (`eq` preserves pointer identity across fan-out).
- **Distributed TCP nodes (`!net`)**: `node-listen` and `node-connect` route messages to remote PIDs (`make-pid`) over loopback-by-default (`127.0.0.1`) TCP with mandatory `ALIEN_NODE_COOKIE` mutual HMAC-SHA256 authentication and bounded back-pressure. See [Verification & Security](verification-and-security.md#7-authenticated-loopback-tcp-actor-transport-node-listen--node-connect) for the full transport security protocol.

### Futures & Closures in Actor Messages

- **Futures**: Sending a `future` via `send` or as a `spawn` argument (bare or nested inside a list, vector, or map) is supported **only** on the portable runtime (`--backend air-m4b` and `--target aarch64-linux`). On the default backend and `--backend air` (legacy runtime), it raises `Unserializable message value`. Sending a future to a remote (TCP) PID is rejected on **every** backend.
- **Closures**: Closures are rejected in both local and remote actor messages on every backend.

### Future BEAM-Style Runtime Extension

Alien ships with lean native OS-thread (`clone`) actors by default so CLI tools, scripts, and compute-heavy workloads avoid scheduler and preemption overhead. An opt-in BEAM-style preemptive green-actor runtime for massively concurrent server workloads is a planned/possible future extension. Because Alien programs already communicate strictly through immutable message-passing primitives (`spawn`, `send`, `recv`, `recv-timeout`, `recv-match`, `monitor`, `self`), existing actor code is designed to run on such a runtime with **no porting required** (see [Compiler Internals: Future Massive-Concurrency Server Runtime](internals.md#future-massive-concurrency-server-runtime)).

---

## Detailed Runtime & Parity Semantics

Alien maintains strict value and error parity across AOT (`-O1`, `-O2`, GC64K), `--jit-aln`, `xa-jit-sandbox`, `--eval-fast`, and `alien-eval`.

### Embedded Stdlib Everywhere

The embedded standard library (including persistent 32-way vectors `pvec-empty`/`pvecp`/`pvec-len`/`pvec-ref`/`pvec-set`/`pvec-push`, `parse-lisp`, `format-sexp`, `format-program`, `xa-std-sort-keys`, and `xa-std-f64-parse`) is present in **AOT, `--jit-aln`, and `xa-jit-sandbox`**.

- **Immunity to user shadowing**: If a user program defines a function with the same name as a builtin (`reverse`, `get`, `cons`, `len`, `str`, `cat`, `<`, `vec`, `apply`, etc.), the compiler respells the embedded stdlib's internal call sites and value references to the real builtins so `map-keys`, `format-sexp`, `parse-lisp`, `format-program`, and `pvec-*` keep working reliably.
- The self-test verifies every builtin in the compiler's builtin tables plus all public stdlib functions across AOT, `--jit-aln`, and sandbox (excluding `xa-jit-*` inside sandboxes, which can never hold `jit`).

### Numeric & Vector Semantics

- **Dynamic `f64` arithmetic**:
  - `+`, `-`, `*` (two or more operands), binary `/`, and `<`, `>`, `=` accept boxed `f64` operands dynamically even when the compiler cannot infer `f64` statically, with the exact same semantics as `f64+`, `f64-`, `f64*`, `f64/`, `f64<`, `f64>`, `f64=` (every comparison with `NaN` is `nil`, signed zero `-0.0`, infinities).
  - Mixing an integer with an `f64` is an error (`Expected integer`) in both typed and untyped code; convert explicitly with `(f64 n)` or `(f64->int x)`.
  - `<=`, `>=`, and unary `-` are **not** defined on `f64` and raise `Expected integer` in both modes. Negate a float with `(* a -1.0)` or `(* a (f64 "-1.0"))`.
- **`f32-vec` reductions accumulate in `f64`**:
  - `f32-vec-dot` and `f32-vec-sum` widen every element to `f64` (the product of two `f32` values is exact in `f64`) and accumulate in `f64` across every path (AVX2 main loop, scalar tail, and SSE2 fallback). Thus 40 elements of `1e30` produce `4.0e+61`, matching 3 elements giving `3.0e+60`. Only the 4-wide lane summation order differs between the vector loop and scalar tail.
  - `f32-vec-add` and `f32-vec-scale` are element-wise IEEE `f32` operations on every path (producing `inf` on `f32` overflow).
- **`i32-vec` arithmetic**:
  - `i32-vec-add` wraps 32-bit lanes modulo `2^32`; `i32-vec-dot` and `i32-vec-sum` return exact arbitrary-precision integers.
- **`f64-vec` representation, coercion & numerics**:
  - `f64-vec` is a distinct typed vector with its own header subtag (`f64-vecp`), printing as `#<f64-vec:N>` (never as a string). Every `f64-vec-*` operation rejects other types, and string operations reject `f64-vec`s.
  - `equal` and HAMT map keys compare elements IEEE-style (`0.0 == -0.0`, `NaN != NaN`).
  - **Coercion rule**: Element writes (`f64-vec-from-list`, `f64-vec-set`, `put`) accept integers and convert them to `f64`; scalar operands (`f64-vec-scale`, `f64-vec-axpy`) **must** be `f64`.
  - **Cross-CPU rounding**: AVX2+FMA3 kernels and the SSE2 fallback reduce `f64-vec-dot` / `f64-vec-sum` in different orders and FMA fuses multiply-add, so results can differ in the last bits across CPUs with vs. without AVX2+FMA3. On CPUs with FMA, the legacy runtime, portable `air-m4b`, and AArch64 match bit-for-bit, and automatic 4-chunk pool parallelization for `>= 128 KB` vectors (16 kernels) is deterministic and bit-for-bit identical across 1 core, 4 cores, and sandbox.
  - **Lean 4 model**: The Lean 4 model has no `f64-vec` constructor, so `f64-vecp` and all `f64-vec-*` ops fail closed (`unmodeled op`) under `--lean`/`--verify`.
- **Strict byte/string/slice checks**: `bytes-concat`, `string-join`, and `slice-eq` strictly validate their arguments and raise `Expected pair` / `Expected string` on non-list, improper-list, or non-string/slice inputs across all backends and `alien-eval`.

### Equality (`eq` vs `equal`)

- **`eq`** compares fixnums, symbols, `nil`, and `t` by value, but is **only a pointer/identity test on heap values** (bignums, strings, `f64`, pairs, vectors, maps, structs, etc.). For two heap objects with identical contents, the result of `eq` is **implementation-defined** (constant folding may share one literal, and backends differ).
- **`equal`** performs structural value equality across all types (IEEE-style on floats and `f64-vec`: `0.0 == -0.0`, `NaN != NaN`).
- Always use `equal` (or `=` / `f64=`) to compare bignums, strings, floats, or compound structures. `alien --verify` rejects programs whose result depends on `eq` of two bignums or heap values.

### Tail Calls

Tail calls execute in constant stack space, including `funcall` and `apply` in tail position, so loops written with `(apply f (list ...))` can run for millions of iterations without growing the stack.

> **Caveat (Declared Return Types `-> T`, including `-> any`)**:
> Inside a function that declares a return type (`-> T`, including `-> any`), `funcall`, `apply`, and calls to callees that may return multiple values are **not** tail calls on either the default backend or AIR. The caller must keep its stack frame to check the returned value against `T` (or truncate to a single value for `-> any`) after the call returns, so millions of tail `funcall`s inside a `-> any` function (e.g., 3,000,000 iterations) will end in `LispError: Stack overflow`.
> - A **direct** tail call to a known function with the same declared return guard (for instance, a `-> i64` function calling itself or another `-> i64` function) or to a callee that provably returns a single value remains a proper tail call.
> - Functions with **no** declared return type are unaffected.
> - On the AIR backends, a mutually recursive pair of functions returning a `struct` type is also not tail-called.

Additional `apply` and profiling rules:
- **`apply` fast path**: Uses a fast path when the target is a fixed-arity closure called with `<= 6` arguments; all other cases (variadic builtins, `> 6` arguments, arity mismatch, improper list) fall back to the ordinary call path with exact diagnostics.
- **`apply` argument-count cap**: `(apply f xs)` accepts **arbitrarily long lists** for the six variadic builtins `+`, `*`, `list`, `vec`, `append`, and `cat`. All other callees are capped at **1,030 arguments** with named arity diagnostics.
- **`--profile`**: When profiling is active, the ordinary call path is used so call frames are recorded accurately.

### Canonical `map-keys` Order

`(map-keys m)` returns keys in a single **canonical, deterministic total order** independent of insertion order, the per-process `getrandom` hash seed (which stays randomized as a HashDoS defense), optimization tier (`-O1`/`-O2`), GC size, JIT, sandbox, or `alien-eval`.

Keys are compared first by **kind rank**, then ordered within the kind:

| Rank | Kind | Within-Kind Ordering |
|---:|---|---|
| `0` | Integers (fixnum & BigInt) | Numerically ascending |
| `1` | `f64` | Numerically ascending, with every `NaN` last (`-0.0` and `0.0` are the same top-level map key; inside compound keys `-0.0` orders before `0.0`) |
| `2` | Strings | Bytewise (UTF-8 byte order; shorter prefix first) |
| `3` | Symbols | Bytewise by symbol name |
| `4` | `nil` | Singleton |
| `5` | Pairs / lists | Lexicographically (`car`, then `cdr`; e.g., `nil < (1 2) < (1 2 3) < (1 3)`, shorter list first) |
| `6` | Flat vectors (`vec`) | By length, then element-wise |
| `7` | Maps (`map`) | By size, then by their own sorted `map-keys`, then by values in that key order |
| `8` | Slices (`slice`) | Bytewise |
| `9` | `i64-vec` | By length, then element-wise numerically |
| `10` | Other handles (PIDs, closures, futures, etc.) | Bytewise by printed form (`#<pid:0.1>`, `#<fn>`, `#<future>`) |
| `11` | `f64-vec` | By length, then element-wise in IEEE order (`NaN` last; `0.0` and `-0.0` tie on equality) |
| `12–14` | Packed `f32-vec` (`12`), `i32-vec` (`13`), `u8-vec` (`14`) | Classified after `f64-vec` in `xa-std-kr` and compared by length, then element-wise (`f32-vec` in float order; `i32-vec`/`u8-vec` numerically) |

> **Determinism tie exception**: Handles with identical printed forms, specifically two or more **closures** (`#<fn>`) or **futures** (`#<future>`), have no run-stable tie-breaker without running them, so multiple such keys in one map may appear in an unspecified relative order across runs. Likewise, because keys containing `NaN` are never `equal`, multiple distinct `NaN` keys may appear in any relative order (they print identically and are interchangeable). Every other key kind (including PIDs, `f64-vec`, `f32-vec`, `i32-vec`, and `u8-vec`) has a strict total order.

Implementation & complexity guarantees:
- **Iterative structural comparison**: Compound keys are compared iteratively on an explicit work stack with no recursion limit beyond key depth. (Only keys that collide in the depth-limited hash and invoke `equal` on insertion can hit the recursion-depth error, well before `map-keys`.)
- **O(n log n) GC-safe merge sort**: Implemented in the embedded stdlib as `xa-std-sort-keys` (reached via runtime hook `xfn___xa_sort_keys`) using bottom-up merge sort with decorate-sort-undecorate (each key is classified once; slices and `f64` values are compared bytewise/numerically without printing).
- **Sandbox metering**: Inside `xa-jit-sandbox`, `map-keys` executes the sandbox's own fuel-metered, stack-guarded `xa-std-sort-keys` copy under the sandbox memory limit, and charges **4 fuel units per key upfront** for HAMT traversal.
- **Order-independence of all other map operations**: `get`, `has`, `len`, `equal`, `map-merge` (right operand wins), `map-from-pairs` (last duplicate wins), and `str`/`format-sexp` (`#<map:N>`, size only) do not depend on internal bucket order.
