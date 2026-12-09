# Alien API & Builtins Reference

[Docs Index](README.md) · [Language Guide](language-guide.md) · [CLI & Tooling](cli-and-tooling.md) · [Verification & Security](verification-and-security.md) · [Compiler Internals](internals.md)

Complete reference for Alien's canonical builtins, **12 embedded public stdlib functions** (6 `pvec-*` + 6 safe lookup/parse helpers), **15 standard pure macros** in [`lib/macros.aln`](../lib/macros.aln), the standard **`Option`/`Result` libraries** ([`lib/result.aln`](../lib/result.aln), [`lib/result_io.aln`](../lib/result_io.aln)), and opt-in packages in [`lib/`](../lib/SCRIPTING.md). All builtins and public embedded stdlib functions are available in AOT, `--jit-aln`, and `xa-jit-sandbox` (except `xa-jit-*` and `xa-try`, which are never permitted inside a sandbox).

## Table of Contents

- [Capability Legend](#capability-legend)
- [Declaration Forms: Traits & Constrained Generics](#declaration-forms-traits--constrained-generics)
- [Declaration Forms: Singleton Symbols, Length Variables & Refinements](#declaration-forms-singleton-symbols-length-variables--refinements)
- [Declaration Forms: Record and Type Patterns & Optional Binding Forms](#declaration-forms-record-and-type-patterns--optional-binding-forms)
- [1. 1-Token Type-Directed Polymorphic Operations](#1-1-token-type-directed-polymorphic-operations)
- [2. Core: Pairs, Lists, Exact Integers, Strings, Symbols, Predicates & I/O](#2-core-pairs-lists-exact-integers-strings-symbols-predicates--io)
- [3. Immutable Collections](#3-immutable-collections)
  - [Flat Vectors (`#(...)`, `vec`) & Fixed-Arity Tuples (`(tuple T1 T2 ...)`)](#flat-vectors--vec--fixed-arity-tuples-tuple-t1-t2-)
  - [Persistent 32-Way HAMT Maps (`map`)](#persistent-32-way-hamt-maps-map)
  - [Persistent 32-Way Vectors (`pvec*`, Embedded Stdlib)](#persistent-32-way-vectors-pvec-embedded-stdlib)
  - [Safe Container Lookups & Pure Parse (Embedded Stdlib, `6`)](#safe-container-lookups--pure-parse-embedded-stdlib-6)
  - [Zero-Copy Slices (`slice*`)](#zero-copy-slices-slice)
  - [Zero-Allocation String Helpers](#zero-allocation-string-helpers)
- [4. Packed SIMD Vectors & Native IEEE-754 `f64`](#4-packed-simd-vectors--native-ieee-754-f64)
  - [Packed `i64-vec` (`7`)](#packed-i64-vec-7)
  - [Native Scalar `f64` & 256-Bit AVX2+FMA3 `f64-vec` (`24`)](#native-scalar-f64--256-bit-avx2fma3-f64-vec-24)
  - [Zero-Copy FFI SIMD Linear Algebra (`!ffi`, `2`)](#zero-copy-ffi-simd-linear-algebra-ffi-2)
  - [IEEE-754 Bit Casts (`2`)](#ieee-754-bit-casts-2)
  - [Packed 8-Wide AVX2 `f32-vec` (`10`)](#packed-8-wide-avx2-f32-vec-10)
  - [`f32` Gather-Dot, Best-First Beam & Compact-Code Primitives (`12`)](#f32-gather-dot-best-first-beam--compact-code-primitives-12)
  - [Packed 8-Wide AVX2 `i32-vec` (`9`)](#packed-8-wide-avx2-i32-vec-9)
  - [Packed 32-Wide AVX2 `u8-vec` (`11`)](#packed-32-wide-avx2-u8-vec-11)
  - [Vectorized Analytics, Filter, Scatter & Radix Kernels (`15`)](#vectorized-analytics-filter-scatter--radix-kernels-15)
- [5. Byte Scanners & Immutable Binary Operations](#5-byte-scanners--immutable-binary-operations)
  - [CRC32C, JSON/Span Scanners & Packed-Vector Byte Casts (`12`)](#crc32c-jsonspan-scanners--packed-vector-byte-casts-12)
  - [Float Loads (`3`)](#float-loads-3)
  - [ASCII Case Maps (`2`)](#ascii-case-maps-2)
  - [Range Hashes (`3`)](#range-hashes-3)
  - [Core String Builder (`strbuf-*`, `9`)](#core-string-builder-strbuf--9)
  - [String Builder Integer Appends (`4`)](#string-builder-integer-appends-4)
  - [String Builder Float Appends (`2`)](#string-builder-float-appends-2)
- [6. Cryptography (`13`)](#6-cryptography-13)
- [7. Unchecked 61-Bit Fixnum & Bitwise Operations (`16`)](#7-unchecked-61-bit-fixnum--bitwise-operations-16)
- [8. Pure Concurrency, Actors & TCP Nodes (`15` Builtins + `3` Forms)](#8-pure-concurrency-actors--tcp-nodes-15-builtins--3-forms)
- [9. Live W^X JIT & Hardened Sandboxes (`4`)](#9-live-wx-jit--hardened-sandboxes-4)
- [10. Zero-Libc Linux Syscalls, File Descriptors, `io_uring`, `mmap-file` & IPC](#10-zero-libc-linux-syscalls-file-descriptors-io_uring-mmap-file--ipc)
- [11. Standard Pure Macro Library (`lib/macros.aln`, `15` Macros)](#11-standard-pure-macro-library-libmacrosaln-15-macros)
- [12. Standard Option & Result Libraries (`lib/result.aln`, `lib/result_io.aln`)](#12-standard-option--result-libraries-libresultaln-libresult_ioaln)
- [13. Opt-in Package Tier (`lib/`)](#13-opt-in-package-tier-lib)

---

## Capability Legend

Functions in Alien are **pure by default**. Any builtin tagged with a capability requires that capability on the enclosing function (transitively up the call graph) and in the module's `--caps` set.

- **`pure`:** No capability required; valid in pure functions, `par-let`/`pmap-vec`/`pfold`/`future`, and `--caps none` sandboxes
- **`!io`:** Standard I/O, CLI arguments, and monotonic wall clock (`--caps io`)
- **`!fs-ro`:** Read-only filesystem access (`--caps fs-ro`; also granted by `fs-rw` and `fs`)
- **`!fs`:** Filesystem write access (`--caps fs` or `--caps fs-rw`; implies `fs-ro`)
- **`!net`:** TCP actor transport (`node-*`, `make-pid`) and `AF_UNIX` sockets (`unix-*`) (`--caps net`)
- **`!exec`:** Subprocess execution (`sys-exec`, `proc-spawn`, `proc-write`, `proc-read-line`, `proc-wait`) (`--caps exec`)
- **`!actors`:** OS-thread actors, mailboxes, monitoring, and `pmap` (`--caps actors`)
- **`!jit`:** Live W^X JIT and sandboxes (`xa-jit-*`; requires embedded compiler / `--jit-aln`; never grantable inside a sandbox)
- **`!try`:** Nestable runtime error trapping (`xa-try`; independent of `!jit`; disallowed inside sandboxes with `"xa-try is not available inside a sandbox"`)
- **`!ffi`:** Foreign C-ABI calls (`extern-c`) and foreign memory builtins (`ffi-*`, `sys-fd-*-ptr`; `--caps ffi`; never grantable inside a sandbox)

---

## Declaration Forms: Traits & Constrained Generics

Compile-time trait declarations, concrete implementations, and bounded generic function headers (see [Language Guide: Lightweight Traits & Constrained Generics](language-guide.md#lightweight-traits--constrained-generics-trait-impl) for full rules and rejection cases). Dispatch is resolved statically by monomorphization with no dictionaries, no vtables, and zero runtime overhead; the only runtime trait objects are explicit `(dyn Trait)` values built by `pack-dyn` (see [Language Guide: `dyn` Existentials](language-guide.md#dyn-existentials-dyn-pack-dyn)).

- **`trait` *(decl)*:**
  - **Signature:** `(trait (Name a) [:super Super] (method ((p T) ...) -> R) ... (def m (params) -> R body...) ...)`
  - **Cap:** `pure`
  - **Description:** Declares a named set of methods over one type variable `a`. A bodyless header declares a required method; a `def` member with a body declares a **default method** that every `impl` inherits unless it defines its own.
- **`:super` *(trait header clause)*:**
  - **Signature:** `:super (Eq a)` or `:super ((Eq a) (Show a))`
  - **Cap:** `pure`
  - **Description:** Requires one or more already-declared supertraits. Cycles are rejected, an `impl` of the trait requires the supertrait impls to exist, and a constrained generic gains the supertraits' methods transitively.
- **`impl` *(decl)*:**
  - **Signature:** `(impl (Name ConcreteType) (def method ((p ConcreteType) ...) -> R body...) ...)`
  - **Cap:** `pure` *(method `def`s follow normal `!caps` rules)*
  - **Description:** Implements every method of `Name` that has no default for one concrete type `ConcreteType`. Members are ordinary `def` forms called directly by monomorphized instantiations.
- **Parameterized `impl` *(decl)*:**
  - **Signature:** `(impl ((a Trait ...) ...) (Name (TyCon a ...)) (def method ... ) ...)`
  - **Cap:** `pure`
  - **Description:** Implements `Name` for a type constructor rather than one concrete type, for example `(impl ((a Ord)) (Ord (list a)) ...)` or `(impl ((a Ord) (b Ord)) (Ord (pair a b)) ...)`. Dispatch recurses on the element's runtime type and stays O(1) in container length (directly typed positions in full, the first element of each container-valued position); overlapping impls for one `(Trait TyCon)` pair are rejected.
- **Constrained generic `def` / `def-` *(decl)*:**
  - **Signature:** `(def (name (a Trait ...) ... !e) (params...) -> Ret !e body...)`
  - **Cap:** `pure` *(or declared `!caps` / `!e`)*
  - **Description:** Constrains type variables with one or more trait bounds (`(a Ord)`, `(a Eq Ord)`), including every supertrait of a named bound. Freely mixes unconstrained variables (`a`), multiple constrained variables (`(a Ord) (b Show)`), and effect variables (`!e`).
- **Effect-polymorphic `trait` / `impl` *(decl)*:**
  - **Signature:** `(trait (Name a !e) (m ((x a)) -> R !e) ...)`, `(impl (Name T !fs) ...)`, `(impl (a !e :where (Name a !e)) (Name (C a) !e) ...)`
  - **Cap:** `pure` *(impl methods declare the trait clause under the impl's effect arguments)*
  - **Description:** Effect parameters follow the type parameters; impls bind them positionally after the type targets (missing ones are `!pure`). Clauses compare in normal form, effect arguments never affect coherence, and `:where (Name a E)` is checked by the parameter's variance. A header effect parameter named in a constraint is determined per specialization. See [Language Guide: Effect-Polymorphic Traits](language-guide.md#effect-polymorphic-traits).
- **`(dyn spec)` *(type)*:**
  - **Signature:** `(dyn Trait)`, `(dyn (Trait E ...))`, `(dyn (Trait (= (Assoc) T)))`
  - **Cap:** `pure`
  - **Description:** Runtime trait object over an object-safe trait (one type parameter, `Self` only as the first parameter of every method, bound associated types, object-safe supertraits). Opaque: only trait method calls, passing, storing and returning. `dyn` is a reserved type name.
- **`pack-dyn` *(special form)*:**
  - **Signature:** `(pack-dyn spec expr)`
  - **Cap:** `pure` *(the pack allocates one vector; each later `dyn` call is charged its method's effects)*
  - **Description:** The only way to build a `dyn` value: the receiver's impl is checked against `spec` by effect variance and associated-type equality. No implicit coercion and no cast from `any`. `pack-dyn` is a reserved name.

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

Numeric type annotations: `i64` (alias `fixnum`) admits only 61-bit fixnums, `int` admits every exact integer including arbitrary-precision BigInts, and `num` (alias `number`) admits any number including `f64`. Every `i64` is an `int`, so widening is free; narrowing is not, and an integer literal outside the signed 64-bit range only ever infers `int`. Use [`fixnump`](#predicates--equality) to narrow an `int` or `num` to `i64`. An explicit user `(type Num i64)`, `(struct Num ...)`, `(data Num ...)` or `(trait (Num a) ...)` shadows the builtin name cleanly, while `num` and `number` stay rejected as trait or generic type parameter names. See [Language Guide: Exact Numeric Types](language-guide.md#exact-numeric-types-int-num).

---

## Declaration Forms: Singleton Symbols, Length Variables & Refinements

Three type-position forms that carry a value-level obligation rather than only a shape (see [Language Guide: Singleton Symbol Types](language-guide.md#singleton-symbol-types-ok--exhaustive-case), [Polymorphic Length-Indexed Vectors](language-guide.md#polymorphic-length-parameters-f64-vec-n) and [Refinement Type Aliases & Field Invariants](language-guide.md#refinement-type-aliases-type-with-a-binder) for full rules and rejection cases).

- **Singleton symbol type:**
  - **Signature:** `'ok`, `(or 'get 'post 'put 'delete)`
  - **Cap:** `pure`
  - **Description:** A quoted symbol in type position admits that symbol and nothing else; the guard is `(and (symbolp x) (eq x 'ok))`. Legal in every type position and nestable in `(? T)`, `(list T)`, `(map K V)`, `(fn (A ...) R)` and the rest. Widens `'get <: (or 'get 'post) <: sym` and never narrows back. `'nil`, `'t` and non-symbol payloads are rejected.
- **Exhaustive `case`:**
  - **Signature:** `(case m ((get) e1) ((post) e2) ...)`
  - **Cap:** `pure`
  - **Description:** Over a scrutinee typed by a union of singletons, `case` is checked for coverage: a key outside the union, a duplicate key, and a missing member with no `t`/`else` arm are static errors. A `t`/`else` arm satisfies coverage. Keys are unevaluated datums, so they are written **bare** (`((get) e1)`, multi-key `((get post) e1)`); a quoted key is rejected.
- **Length variable:**
  - **Signature:** `(def (dot N) ((a (f64-vec N)) (b (f64-vec N))) -> f64 ...)`
  - **Cap:** `pure`
  - **Description:** A generic header parameter used in the length position of `(vec T N)` or of `(f64-vec N)` .. `(u8-vec N)` (and their `!` spellings). Parameters sharing one length variable must receive equal-length vectors, checked at entry; an undeclared length variable is rejected. Erased at run time.
- **Refinement type:**
  - **Signature:** `(i64 p (and (>= p 1) (<= p 65535)))`
  - **Cap:** `pure`
  - **Description:** A base type, a binder, and one or more predicates (implicit conjunction). Usable anonymously in a parameter, return or field type, or named by `(type Port (i64 p ...))`; refinements chain, as in `(type PrivPort (Port p (<= p 1023)))`.
- **Refined field:**
  - **Signature:** `(struct Interval (lo i64) (hi (i64 h (>= h 0))))`
  - **Cap:** `pure`
  - **Description:** A `struct` or `data` field invariant, enforced on the generated constructor and every `-with-` updater under [`--check-contracts`](cli-and-tooling.md) and proved under `--verify`. `vec-set` is statically rejected on any value whose static type is a declared `struct` or `data` type, or a union containing one, so the constructors and `<Struct>-with-<field>` updaters are the only way to build or change such a record.

```lisp
(type Method (or 'get 'post 'put 'delete))
(type Port (i64 p (and (>= p 1) (<= p 65535))))

(struct Endpoint (host str) (port Port))

(def idempotent ((m Method)) -> bool
  (case m ((get) t) ((put) t) ((delete) t) ((post) nil)))

(def (dot N) ((a (f64-vec N)) (b (f64-vec N))) -> f64
  (f64-vec-dot a b))
```

---

## Declaration Forms: Record and Type Patterns & Optional Binding Forms

Wave-T18 Pillar A pattern heads and binding builtins (see [Language Guide: Record and Type Patterns](language-guide.md#record-and-type-patterns), [Exhaustive Typed `match`](language-guide.md#exhaustive-typed-match) and [`if-some`, `when-some`, `if-match`, `when-match`](language-guide.md#if-some-when-some-if-match-when-match)).

- **Record pattern:**
  - **Signature:** `(record (:k p) (:k) (:k :opt p) (:k :opt x dflt) [&open])`
  - **Cap:** `pure`
  - **Description:** Matches a map: required keys, puns, optional keys (sub-pattern tested against `nil` when absent), defaulted keys (default evaluated only when absent, after every structural test of the arm, at most once). Closed unless it ends with `&open`.
- **Type pattern:**
  - **Signature:** `(: p T)`
  - **Cap:** `pure`
  - **Description:** Tests the runtime type of `T` (`i64` = 61-bit fixnum range, strict `bool`, field-checked records, header-checked structs and ADTs), then matches `p`.
- **`if-some`:**
  - **Signature:** `(if-some (x e) then [else])`, `(if-some ((x e) ((y T) e2) ...) then [else])`
  - **Cap:** `pure`
  - **Description:** Binds non-`nil` values (later initializers see earlier binders, one `else`); typed binders are checked at every placement.
- **`when-some`:**
  - **Signature:** `(when-some (x e) body ...)`
  - **Cap:** `pure`
  - **Description:** `if-some` with a `nil` else.
- **`if-match`:**
  - **Signature:** `(if-match pattern expr then [else])`
  - **Cap:** `pure`
  - **Description:** One-pattern `match` with binders scoped over `then`.
- **`when-match`:**
  - **Signature:** `(when-match pattern expr body ...)`
  - **Cap:** `pure`
  - **Description:** `if-match` with a `nil` else.

The opt-in [`lib/macros.aln`](#11-standard-pure-macro-library-libmacrosaln-15-macros) `if-let` / `when-let` keep their behavior; the four builtins need no import and are reserved names.

---

## 1. 1-Token Type-Directed Polymorphic Operations

These **12** 1-token defaults are statically specialized when operand types are known (eliminating dispatch overhead and enabling guarded [`rt_fbip_*`](../src/xa_air_rt_w1_data_pvec.aln#L216) reuse on `!T` unique handles) and fall back to dynamic dispatch on `any`.

- **[`len`](../src/xa_air_rt_core_str.aln#L1136):**
  - **Signature:** `(len x)`
  - **Cap:** `pure`
  - **Supported Types & Behavior:** Length / count of `str`, `vec`, `struct`, `data`, `map`, `slice`, `i64-vec`, `f64-vec`, `f32-vec`, `i32-vec`, `u8-vec`, `pair`/`list` (`nil` -> `0`).
- **[`at`](../src/xa_air_rt_core_str.aln#L1149):**
  - **Signature:** `(at coll idx)`
  - **Cap:** `pure`
  - **Supported Types & Behavior:** Indexed element read on `str` (byte code), `vec`, `(tuple T1 T2 ...)`, `struct`, `data`, `slice` (byte code), `i64-vec`, `f64-vec`, `f32-vec`, `i32-vec`, `u8-vec`, `pair`/`list`. Accepts negative indices on `vec`, `tuple`, and `str`. On `(tuple T1 ... TN)` with a constant integer index `k` (including negative `k`), types the result as `Tk` and rejects out-of-bounds indices at compile time. Statically rejected on `(pvec T)` (use `pvec-ref` or `pvec-get-or`).
- **[`put`](../src/xa_air_rt_core_str.aln#L1164):**
  - **Signature:** `(put coll k v)`
  - **Cap:** `pure`
  - **Supported Types & Behavior:** Functional update returning a new collection for `map`, `vec`, `(tuple T1 T2 ...)`, `struct`, `data`, `i64-vec`, `f64-vec`, `f32-vec`, `i32-vec`, `u8-vec`. On `(tuple T1 ... TN)` with a constant integer index `k`, checks `v` against `Tk`, rejects out-of-bounds indices statically, and preserves the tuple type. On an affine unique `!T` handle, can use guarded in-place [`rt_fbip_*`](../src/xa_air_rt_w1_data_pvec.aln#L216) reuse. Statically rejected on `(pvec T)` (use `pvec-set`).
- **[`str`](../src/xa_air_rt_core_str.aln#L834):**
  - **Signature:** `(str x)`
  - **Cap:** `pure`
  - **Supported Types & Behavior:** Convert `str` (identity), `i64`/BigInt, `f64` (shortest Ryu decimal), `sym` (raw unescaped name), `slice`, or any compound value (`format-sexp`) to string.
- **[`sym`](../src/xa_air_rt_core_str.aln#L827):**
  - **Signature:** `(sym x)`
  - **Cap:** `pure`
  - **Supported Types & Behavior:** Intern `sym` (identity), `str`, or `slice` into a symbol (ASCII-only lowercase folding).
- **[`int`](../src/xa_air_rt_core_str.aln#L896):**
  - **Signature:** `(int x)`
  - **Cap:** `pure`
  - **Supported Types & Behavior:** Convert `i64`/BigInt (identity), `f64` (`f64->int`), or `str` (lenient integer parse) to exact integer.
- **[`cat`](../src/xa_air_rt_core_str.aln#L212):**
  - **Signature:** `(cat s ...)`
  - **Cap:** `pure`
  - **Supported Types & Behavior:** Concatenate 0 or more strings (unbounded via `apply`).
- **[`sub`](../src/xa_air_rt_core_str.aln#L515):**
  - **Signature:** `(sub s start end)`
  - **Cap:** `pure`
  - **Supported Types & Behavior:** Byte substring `[start, end)` of string `s`.
- **[`byte`](../src/xa_air_rt_core_str.aln#L63):**
  - **Signature:** `(byte s idx)`
  - **Cap:** `pure`
  - **Supported Types & Behavior:** Unsigned byte value (`0..255`) at byte offset `idx` in string `s` without allocating a 1-char string.
- **[`get`](../src/xa_air_rt_w1_data_hamt_a.aln#L1827):**
  - **Signature:** `(get m key)`
  - **Cap:** `pure`
  - **Supported Types & Behavior:** HAMT map lookup returning value or `nil`.
- **[`has`](../src/xa_air_rt_w1_data_hamt_a.aln#L1912):**
  - **Signature:** `(has m key)`
  - **Cap:** `pure`
  - **Supported Types & Behavior:** HAMT map membership test returning `t` or `nil`, even when the stored value is `nil`.
- **[`del`](../src/xa_air_rt_w1_data_hamt_b.aln#L1342):**
  - **Signature:** `(del m key)`
  - **Cap:** `pure`
  - **Supported Types & Behavior:** Functional HAMT key removal (in-place FBIP on `!map`).

**Arithmetic & comparison overloading on `f64`**:
- `+`, `-`, `*` (2+ operands), binary `/`, `<`, `>`, and `=` overload directly to unboxed native `f64` arithmetic (`f64+`, `f64-`, `f64*`, `f64/`, `f64<`, `f64>`, `f64=`) when operands are statically typed `f64`, and also accept boxed `f64` operands dynamically at runtime with identical IEEE semantics.
- Mixing integers and `f64` raises `Expected integer`; `<=`, `>=`, and unary `-` are not defined on `f64` (see [Language Guide: Numeric & Vector Semantics](language-guide.md#numeric--vector-semantics)).

---

## 2. Core: Pairs, Lists, Exact Integers, Strings, Symbols, Predicates & I/O

### Pairs & Lists (`15`)

- **[`cons`](../src/xa_air_rt_core.aln#L1255):**
  - **Signature:** `(cons a d)`
  - **Cap:** `pure`
  - **Description:** Construct a pair `(a . d)`.
- **[`car`](../src/xa_air_rt_core.aln#L1269):**
  - **Signature:** `(car p)`
  - **Cap:** `pure`
  - **Description:** First element of pair (`nil` -> `nil`).
- **[`cdr`](../src/xa_air_rt_core.aln#L1276):**
  - **Signature:** `(cdr p)`
  - **Cap:** `pure`
  - **Description:** Rest of pair (`nil` -> `nil`).
- **[`caar`](../src/xa_air_rt_w1_sys.aln#L296):**
  - **Signature:** `(caar p)`
  - **Cap:** `pure`
  - **Description:** `(car (car p))`.
- **[`cadr`](../src/xa_air_rt_w1_sys.aln#L306):**
  - **Signature:** `(cadr p)`
  - **Cap:** `pure`
  - **Description:** `(car (cdr p))`.
- **[`cdar`](../src/xa_air_rt_w1_sys.aln#L316):**
  - **Signature:** `(cdar p)`
  - **Cap:** `pure`
  - **Description:** `(cdr (car p))`.
- **[`cddr`](../src/xa_air_rt_w1_sys.aln#L331):**
  - **Signature:** `(cddr p)`
  - **Cap:** `pure`
  - **Description:** `(cdr (cdr p))`.
- **[`list`](../src/xa_air_rt_core.aln#L1427):**
  - **Signature:** `(list x ...)`
  - **Cap:** `pure`
  - **Description:** Build a proper list from 0 or more elements (variadic; unbounded via `apply`).
- **[`append`](../src/xa_air_rt_core.aln#L1464):**
  - **Signature:** `(append xs ...)`
  - **Cap:** `pure`
  - **Description:** Concatenate 0 or more lists (variadic; unbounded via `apply`).
- **[`reverse`](../src/xa_air_rt_core.aln#L1398):**
  - **Signature:** `(reverse xs)`
  - **Cap:** `pure`
  - **Description:** Reverse a proper list (statically proven FBIP [`rt_fbip_reverse`](../src/xa_air_rt_w1_sys.aln#L444) in `-O2`).
- **[`length`](../src/xa_air_rt_core.aln#L1285):**
  - **Signature:** `(length xs)`
  - **Cap:** `pure`
  - **Description:** Number of elements in a proper list.
- **[`nth`](../src/xa_air_rt_core.aln#L1320):**
  - **Signature:** `(nth i xs)`
  - **Cap:** `pure`
  - **Description:** 0-based `i`-th element of list `xs` (note argument order: index first).
- **[`elt`](../src/xa_air_rt_core.aln#L1357):**
  - **Signature:** `(elt xs i)`
  - **Cap:** `pure`
  - **Description:** 0-based `i`-th element of list/sequence `xs` (sequence first).
- **[`assoc`](../src/xa_air_rt_w1_sys.aln#L381):**
  - **Signature:** `(assoc key alist)`
  - **Cap:** `pure`
  - **Description:** First pair `(k . v)` in `alist` where `(equal k key)`, or `nil`.
- **[`member`](../src/xa_air_rt_w1_sys.aln#L354):**
  - **Signature:** `(member item xs)`
  - **Cap:** `pure`
  - **Description:** First tail of `xs` whose `car` is `equal` to `item`, or `nil`.

### Exact Arbitrary-Precision Integers (`10`)

Integers use tagged 61-bit fixnums on the fast path and automatically promote to arbitrary-precision BigInts on overflow. Annotate such a value `int` to keep the promotion (the `i64` annotation guards the 61-bit range and rejects a promoted result), and `num` where an `f64` is also expected.

- **[`+`](../src/xa_air_rt_core.aln#L1068):**
  - **Signature:** `(+ x ...)`
  - **Cap:** `pure`
  - **Description:** Sum of 0+ integers (0 args -> `0`; unbounded via `apply`); also `f64` for 2+ `f64` args.
- **[`-`](../src/xa_air_rt_core.aln#L1144):**
  - **Signature:** `(- x y ...)`
  - **Cap:** `pure`
  - **Description:** Unary negation `(- x)` (integers only) or left-associative difference (2+ integers or `f64`).
- **[`*`](../src/xa_air_rt_core.aln#L1113):**
  - **Signature:** `(* x ...)`
  - **Cap:** `pure`
  - **Description:** Product of 0+ integers (0 args -> `1`; unbounded via `apply`); also `f64` for 2+ `f64` args.
- **[`/`](../src/xa_air_rt_core.aln#L873):**
  - **Signature:** `(/ a b)`
  - **Cap:** `pure`
  - **Description:** Floored integer division (traps on zero); also binary `f64` division.
- **[`mod`](../src/xa_air_rt_core.aln#L889):**
  - **Signature:** `(mod a b)`
  - **Cap:** `pure`
  - **Description:** Floored integer remainder (sign matches divisor `b`; traps on zero).
- **[`<`](../src/xa_air_rt_core.aln#L904):**
  - **Signature:** `(< a b)`
  - **Cap:** `pure`
  - **Description:** Strictly less than (`t`/`nil`); also `f64`.
- **[`>`](../src/xa_air_rt_core.aln#L912):**
  - **Signature:** `(> a b)`
  - **Cap:** `pure`
  - **Description:** Strictly greater than (`t`/`nil`); also `f64`.
- **[`<=`](../src/xa_air_rt_core.aln#L920):**
  - **Signature:** `(<= a b)`
  - **Cap:** `pure`
  - **Description:** Less than or equal (integers only; `Expected integer` on `f64`).
- **[`>=`](../src/xa_air_rt_core.aln#L928):**
  - **Signature:** `(>= a b)`
  - **Cap:** `pure`
  - **Description:** Greater than or equal (integers only; `Expected integer` on `f64`).
- **[`=`](../src/xa_air_rt_core.aln#L936):**
  - **Signature:** `(= a b)`
  - **Cap:** `pure`
  - **Description:** Numeric equality (`t`/`nil`); also `f64` (`NaN` is never equal).

### Strings & Characters

*(Prefer `len`, `cat`, `sub`, `byte`, `str`, `sym`, and `int` from [Section 1](#1-1-token-type-directed-polymorphic-operations) in new code; the explicit type-specific equivalents below remain canonical builtins. See also [Zero-Allocation String Helpers](#zero-allocation-string-helpers) for `string-eq-at`, `string-find`, `string-join`.)*

- **[`string-length`](../src/xa_air_rt_core_str.aln#L57):**
  - **Signature:** `(string-length s)`
  - **Cap:** `pure`
  - **Description:** Byte length of string `s` (explicit string equivalent of `len`).
- **[`string-ref`](../src/xa_air_rt_core_str.aln#L737):**
  - **Signature:** `(string-ref s i)`
  - **Cap:** `pure`
  - **Description:** Single-byte string at offset `i` of `s`.
- **[`string-append`](../src/xa_air_rt_core_str.aln#L212):**
  - **Signature:** `(string-append s ...)`
  - **Cap:** `pure`
  - **Description:** Concatenate 0 or more strings (explicit equivalent of `cat`; unbounded via `apply`).
- **[`substring`](../src/xa_air_rt_core_str.aln#L515):**
  - **Signature:** `(substring s start end)`
  - **Cap:** `pure`
  - **Description:** Byte substring `[start, end)` of string `s` (explicit equivalent of `sub`).
- **[`string-downcase`](../src/xa_air_rt_core_str.aln#L705):**
  - **Signature:** `(string-downcase s)`
  - **Cap:** `pure`
  - **Description:** ASCII lowercase copy of string `s`.
- **[`char-code`](../src/xa_air_rt_core_str.aln#L754):**
  - **Signature:** `(char-code s)`
  - **Cap:** `pure`
  - **Description:** Unsigned byte value (`0..255`) of the first byte of string `s`.
- **[`char-code-at`](../src/xa_air_rt_core_str.aln#L63):**
  - **Signature:** `(char-code-at s idx)`
  - **Cap:** `pure`
  - **Description:** Unsigned byte value (`0..255`) at byte offset `idx` in `s` (explicit equivalent of `byte`).
- **[`symbol-to-string`](../src/xa_air_rt_core_str.aln#L763):**
  - **Signature:** `(symbol-to-string sym)`
  - **Cap:** `pure`
  - **Description:** Raw unescaped name string of symbol `sym`.
- **[`string-to-symbol`](../src/xa_air_rt_core_str.aln#L772):**
  - **Signature:** `(string-to-symbol s)`
  - **Cap:** `pure`
  - **Description:** Intern string `s` into a symbol (ASCII-only lowercase folding).
- **[`number-to-string`](../src/xa_air_rt_core_str.aln#L845):**
  - **Signature:** `(number-to-string n)`
  - **Cap:** `pure`
  - **Description:** Decimal string representation of exact integer `n`.
- **[`string-to-number`](../src/xa_air_rt_core_str.aln#L870):**
  - **Signature:** `(string-to-number s)`
  - **Cap:** `pure`
  - **Description:** Lenient decimal integer parse of string `s`.

### Predicates & Equality

Unshadowed predicates (`null`, `not`, `pairp`, `symbolp`, `stringp`, `numberp`, `integerp`, `fixnump`, `functionp`, plus `vecp`, `pvecp`, `mapp`, `slicep`, [`pidp`](#os-thread-actors--distributed-tcp-nodes), `f64p`, `futurep`, `strbufp`, packed vector predicates, and compiler-generated `<struct>-p`/`<data>-p`) drive **flow-sensitive type narrowing** on nullable `(? T)`, closed unions `(or T1 T2 ...)`, and `any` variables across `if`, `cond`, `and`, and `or` branches (see [Language Guide: Nullable Types (`(? T)`) & Flow-Sensitive Narrowing](language-guide.md#nullable-types--t--flow-sensitive-narrowing) and [Closed Unions (`or`)](language-guide.md#closed-unions-or)). `pidp` tests actor handles (`pid` and `(pid M)`).

- **[`null`](../src/xa_air_rt_core.aln#L1021):**
  - **Signature:** `(null x)`
  - **Cap:** `pure`
  - **Description:** `t` iff `x` is `nil`; narrows `(? T)` to `nil` in the true branch and `T` in the false branch.
- **[`not`](../src/xa_air_rt_core.aln#L1022):**
  - **Signature:** `(not x)`
  - **Cap:** `pure`
  - **Description:** Logical negation (`t` iff `x` is `nil`); composes with `(null x)` and predicates for flow-sensitive narrowing.
- **[`pairp`](../src/xa_air_rt_core.aln#L1025):**
  - **Signature:** `(pairp x)`
  - **Cap:** `pure`
  - **Description:** `t` iff `x` is a cons pair (narrows `(? T)` / `any`).
- **[`symbolp`](../src/xa_air_rt_core.aln#L1029):**
  - **Signature:** `(symbolp x)`
  - **Cap:** `pure`
  - **Description:** `t` iff `x` is an interned symbol (narrows `(? T)` / `any`).
- **[`stringp`](../src/xa_air_rt_core.aln#L1033):**
  - **Signature:** `(stringp x)`
  - **Cap:** `pure`
  - **Description:** `t` iff `x` is a string (narrows `(? T)` / `any`).
- **[`numberp`](../src/xa_air_rt_core.aln#L1016):**
  - **Signature:** `(numberp x)`
  - **Cap:** `pure`
  - **Description:** `t` iff `x` is an exact integer (fixnum or BigInt; `nil` for `f64`; narrows `(? i64)` / `(? f64)`). It is also the guard behind the `int` annotation, and narrows a `num`-typed value to the exact-integer case.
- **`integerp`:**
  - **Signature:** `(integerp x)`
  - **Cap:** `pure`
  - **Description:** Alias for `numberp`: `t` iff `x` is an exact integer (fixnum or BigInt; narrows `int`/`num` identically to `numberp`).
- **`fixnump`:**
  - **Signature:** `(fixnump x)`
  - **Cap:** `pure`
  - **Description:** `t` iff `x` is an exact integer inside the 61-bit tagged-fixnum range `[-1152921504606846976, 1152921504606846975]`; `nil` for a wider BigInt, for an `f64` and for every non-number. It is the guard behind the `i64` annotation: in the true branch of a `fixnump` test an `int`- or `num`-typed value narrows to `i64`, which is what makes the [`fx` operators](#7-unchecked-61-bit-fixnum--bitwise-operations-16) available on it. The false branch, an unrelated boolean guard and a shadowed `fixnump` narrow nothing.
- **[`functionp`](../src/xa_air_rt_core.aln#L1037):**
  - **Signature:** `(functionp x)`
  - **Cap:** `pure`
  - **Description:** `t` iff `x` is a closure/function value (narrows `(? T)` / `any`).
- **[`eq`](../src/xa_air_rt_core.aln#L1048):**
  - **Signature:** `(eq a b)`
  - **Cap:** `pure`
  - **Description:** Value equality for fixnums, symbols, `nil`, `t`; pointer identity (implementation-defined) on heap objects. See [Equality](language-guide.md#equality-eq-vs-equal).
- **[`equal`](../src/xa_air_rt_core.aln#L1871):**
  - **Signature:** `(equal a b)`
  - **Cap:** `pure`
  - **Description:** Deep structural equality across all types (IEEE-style on `f64` and `f64-vec`: `0.0 == -0.0`, `NaN != NaN`).

**Multi-value returns & typed closures (`values`, `bind`/`mv-let`, `lambda`)**: Functions returning multiple values declare `-> (values T1 T2 ...)` (1-arg `(values T)` unifies with `T`), and callers destructure them with `(bind ((a T1) (b T2)) producer body...)` (`!` unique annotations are rejected in `bind` and `lambda`). Closures support `(lambda ((x T1) y) -> RetType body...)` with shadow-proof runtime guards on both compiled targets and in `alien-eval`. See [Language Guide: Data Types](language-guide.md#statically-checked-multiple-values-values--typed-bindmv-let).

### Higher-Order Call, Parsing, Formatting, Error Trapping & I/O (`15`)

- **[`funcall`](../src/xa_air_rt_w1_sys.aln#L156):**
  - **Signature:** `(funcall f arg ...)`
  - **Cap:** `pure` *(or `!dyn`)*
  - **Description:** Invoke closure/builtin `f` with arguments. Proper O(1)-stack tail call in tail position (including functions with `-> any`, `-> bool`, or built-in scalar/collection return types via [`rt_tail_guard`](../src/xa_air_rt_link.aln#L1315)); see [Tail Calls](language-guide.md#tail-calls).
- **[`apply`](../src/xa_air_rt_w1_sys.aln#L164):**
  - **Signature:** `(apply f a ... xs)`
  - **Cap:** `pure` *(or `!dyn`)*
  - **Description:** Invoke `f` with leading args plus list `xs`. Accepts arbitrarily long lists for variadic `+`, `*`, `list`, `vec`, `append`, `cat`; all other callees capped at **1,030 arguments** with named arity diagnostics.
- **[`parse-lisp`](../src/xa_air_rt_w1_sys_gc_b.aln#L2500):**
  - **Signature:** `(parse-lisp src)`
  - **Cap:** `pure`
  - **Description:** Parse string `src` into a list of S-expressions (supports `#(...)`, `|...|`, `f64` literals). Available in AOT, `--jit-aln`, and both sandbox tiers. Raises `Expected string` on non-string input, or `Unexpected ')'`, `Unclosed '(' ...`, `Dangling quote ...`, `Unterminated string literal`, or `Unterminated |symbol|` on malformed input. For pure non-trapping parsing, see [`try-parse-lisp`](#safe-container-lookups--pure-parse-embedded-stdlib-6).
- **[`format-sexp`](../src/xa_air_rt_core_str.aln#L1202):**
  - **Signature:** `(format-sexp x)`
  - **Cap:** `pure`
  - **Description:** Print `x` as a round-trippable S-expression string (Ryu shortest decimal for `f64`, `|...|` escaping for special symbols).
- **[`format-program`](../src/xa_air_rt_w1_sys_gc_b.aln#L2694):**
  - **Signature:** `(format-program forms)`
  - **Cap:** `pure`
  - **Description:** Pretty-print a list of top-level S-expression forms into formatted Alien source.
- **[`read-file`](../src/xa_air_rt_w1_sys_io.aln#L598):**
  - **Signature:** `(read-file path)`
  - **Cap:** `!fs-ro`
  - **Description:** Read file contents as a string. Reads pipes, devices, and `/proc` files until EOF (**64 MiB** cap for non-regular/unsized files, **256 MiB** cap for regular files; exceeding raises `LispError`).
- **[`write-file`](../src/xa_air_rt_w1_sys_io.aln#L661):**
  - **Signature:** `(write-file path str)`
  - **Cap:** `!fs`
  - **Description:** Write string `str` to `path` (creates/truncates file), returning `t`.
- **[`append-file`](../src/xa_air_rt_w1_sys_io.aln#L686):**
  - **Signature:** `(append-file path str)`
  - **Cap:** `!fs`
  - **Description:** Append string `str` to `path` (`O_WRONLY | O_CREAT | O_APPEND | O_NOFOLLOW | O_CLOEXEC`, mode `0644`), returning `t` or raising `LispError`.
- **[`read-line`](../src/xa_air_rt_w1_sys_io.aln#L897):**
  - **Signature:** `(read-line)`
  - **Cap:** `!io`
  - **Description:** Read one newline-delimited line from stdin (stripping optional `\r\n`, dynamic buffer growth up to 16 MiB, or `nil` on EOF).
- **[`print`](../src/xa_air_rt_core_str.aln#L1264):**
  - **Signature:** `(print x ...)`
  - **Cap:** `!io`
  - **Description:** Print formatted value(s) to stdout.
- **[`print-err`](../src/xa_air_rt_core_str.aln#L1267):**
  - **Signature:** `(print-err x ...)`
  - **Cap:** `!io`
  - **Description:** Print formatted value(s) to stderr.
- **[`write-stdout`](../src/xa_air_rt_w1_sys_io.aln#L1147):**
  - **Signature:** `(write-stdout s)`
  - **Cap:** `!io`
  - **Description:** Write raw bytes of string `s` directly to stdout without S-expression escaping or a trailing newline, returning `t` (raises `Expected string` on non-string or I/O error on failure).
- **[`cli-args`](../src/xa_air_rt_w1_sys_gc_b.aln#L2181):**
  - **Signature:** `(cli-args)`
  - **Cap:** `!io`
  - **Description:** Return program user arguments (after `--` or runtime flags) as a list of strings.
- **[`error`](../src/xa_air_rt_core_str.aln#L1273):**
  - **Signature:** `(error msg ...)`
  - **Cap:** `pure`
  - **Description:** Abort execution with a `LispError` diagnostic (trappable by `xa-try` or sandbox). The message joins every argument with single spaces (strings verbatim, other values as `format-sexp` prints them), caught or uncaught, on every backend: `(xa-try (lambda () (error "bad" 2)))` returns `#(err "bad 2")`, and an argument-free `(error)` reports `error`. Inside `xa-jit-sandbox` a message with a compound heap argument is reported as `Sandbox runtime error`.
- **[`xa-try`](../src/xa_comp_mod_tramp.aln#L1496):**
  - **Signature:** `(xa-try thunk)`
  - **Cap:** `!try`
  - **Description:** Invoke 0-arg closure `thunk`, returning `#(ok val)` on success or `#(err msg)` on `LispError`. `val` reads back as `any`, so a thunk whose result owes an obligation (a function taking a refined newtype, or one trusting a pure callback) is a static error, as it is at any `any` parameter. **Nestable** on both compiled targets (x86-64 and AArch64) and in `alien-eval`, isolating `catch-return` barriers, `with-arena` frames, and `xa-jit-call` arenas while preserving actor selective-receive stashes (`recv-match`) across unwinds. Independent of `!jit`; **disallowed** inside `xa-jit-sandbox*` (`"xa-try is not available inside a sandbox"`).

---

## 3. Immutable Collections

### Flat Vectors (`#(...)`, `vec`) & Fixed-Arity Tuples (`(tuple T1 T2 ...)`)

Use `len`, `at`, and `put` from [Section 1](#1-1-token-type-directed-polymorphic-operations) (or the explicit `vec-len`, `vec-ref`, `vec-set`, and `vec-get-or` builtins below) for flat vector and fixed-arity tuple length, indexed reads (including negative indices), and functional/FBIP updates.

- **Length-indexed vectors (`(vec T N)`)**: A flat vector annotation may record an element count, as in `(def dot ((a (vec f64 4)) (b (vec f64 4))) -> f64 ...)`, either as a literal or as a length variable declared by a generic header, as in `(def (dot N) ((a (vec f64 N)) (b (vec f64 N))) -> f64 ...)`. The length is an annotation only (the runtime value is an ordinary flat `vec`), it is checked once in the function's entry block, after which `-O2` uses the proven length to drop bounds checks on constant indices below it and on loop indices proven inside `[0, len)` (also across parameters sharing one length variable, and in `def-` loop helpers whose callers prove the relation), and parameters sharing one length variable are checked for equal length at entry (see [Language Guide: Length-Indexed Vectors](language-guide.md#length-indexed-vectors-vec-t-n) and [Polymorphic Length-Indexed Vectors](language-guide.md#polymorphic-length-parameters-f64-vec-n)).
- **Fixed-arity heterogeneous tuples (`(tuple T1 T2 ...)`)**: Erased at runtime to a flat `vec` guarded by `tup:N` (`vecp` + `vec-len == N`). `(vec ...)` and `#(...)` check positional element types and exact arity; constant-index reads/writes (`vec-ref`, `at`, `vec-get-or`, `vec-set`, `put`, including negative indices) infer the exact slot type `Tk` and reject out-of-bounds indices at compile time (see [Language Guide: Fixed-Arity Heterogeneous Tuples](language-guide.md#fixed-arity-heterogeneous-tuples-tuple)).

- **[`#(...)`](../src/xa_air_lower_expr.aln#L42):**
  - **Signature:** `#(e1 e2 ...)`
  - **Cap:** `pure`
  - **Description:** Flat immutable vector literal whose elements are unevaluated quoted data (`#(...)`, `'#(...)`, `(quote #(...))` are equivalent; supports thousands of elements; also constructs fixed-arity `(tuple T1 T2 ...)`).
- **[`vec`](../src/xa_air_rt_core_str.aln#L937):**
  - **Signature:** `(vec x ...)`
  - **Cap:** `pure`
  - **Description:** Construct a flat vector or fixed-arity `(tuple T1 T2 ...)` from 0+ elements (inlined up to 12 elements in `-O2`; unbounded via `apply`). **Uniqueness**: `(vec ...)` and `(apply vec xs)` (when `vec` is the builtin, not a local or user definition) always allocate a fresh vector, `n = 0` included, so `(let (((v (!vec T)) (apply vec xs))) ...)` binds an affine `!vec` that updates in place.
- **[`vec-make`](../src/xa_air_rt_w1_data_str.aln#L1293):**
  - **Signature:** `(vec-make n init)`
  - **Cap:** `pure`
  - **Description:** `i64 a -> (vec a)`, or `(vec a N)` for a literal count `N`. Allocates a fresh `n`-slot flat vector with every slot holding `init` (shared, not copied). `0 <= n <= 33554432`; raises `Expected integer` for a non-integer count and `Vector size out of range` past the cap. **Uniqueness**: the result is a fresh `!vec`; a `!T` `init` (a unique variable or a fresh unique value) is rejected at compile time, since every slot would alias one unique handle.
- **[`vecp`](../src/xa_air_rt_core.aln#L1041):**
  - **Signature:** `(vecp x)`
  - **Cap:** `pure`
  - **Description:** `t` iff `x` is a flat vector (narrows `(? T)` / `any`).
- **[`vec-len`](../src/xa_air_rt_core_str.aln#L978):**
  - **Signature:** `(vec-len v)`
  - **Cap:** `pure`
  - **Description:** Number of elements in flat vector or tuple `v`.
- **[`vec-ref`](../src/xa_air_rt_core_str.aln#L1011):**
  - **Signature:** `(vec-ref v i)`
  - **Cap:** `pure`
  - **Description:** Indexed read on flat vector or tuple `v` (accepts negative indices; infers exact slot type `Tk` and checks bounds statically on `(tuple ...)` with constant `i`; statically rejected on `(pvec T)`).
- **[`vec-set`](../src/xa_air_rt_core_str.aln#L1115):**
  - **Signature:** `(vec-set v i val)`
  - **Cap:** `pure`
  - **Description:** Functional update on flat vector or tuple `v` (in-place FBIP on `(!vec T)`; checks `val` against `Tk` and bounds statically on `(tuple ...)` with constant `i`; statically rejected on `(pvec T)`).


### Family-Preserving Vector Operations

These pure operations work on flat `vec`, `i64-vec`, `f64-vec`, `f32-vec`, `i32-vec`, and `u8-vec`. Each returns a fresh vector of the receiver's family, including for an empty result.

- `(vec-append a b)` concatenates vectors of the same family and compatible element type. Indexed inputs allow the result length `(+ M N)`.
- `(vec-push v x)` appends one element, with the same lane conversion as the family's setter. Only `v` is borrowed. For a boxed vector, `x` is stored in the result, so it cannot be a borrowed value and an affine owner is consumed.
- `(vec-sub v lo hi)` copies `[lo, hi)`. It requires `0 <= lo <= hi <= (len v)` and does not accept negative indices.
- `(vec-take v k)`, `(vec-drop v k)`, and `(vec-tail v)` copy `[0, k)`, `[k, (len v))`, and `[1, (len v))`, respectively. `vec-tail` rejects an empty input.

Operands are evaluated once, left to right. After evaluation, the operations check receiver kind, second vector kind or index types, lane conversion, bounds, and result size, in that order where applicable.

### Persistent 32-Way HAMT Maps (`map`)

Backed by a 32-way Hash Array Mapped Trie with hardware `popcnt` (startup CPUID-guarded), per-process `getrandom` HashDoS seed, and zero-allocation no-op `put`. Use `get`, `put`, `del`, `has`, and `len` from [Section 1](#1-1-token-type-directed-polymorphic-operations) or the explicit `map-*` builtins below.

- **[`map`](../src/xa_air_lower_plan.aln#L1230) *(form)*:**
  - **Signature:** `(map k1 v1 ...)`
  - **Cap:** `pure`
  - **Description:** Special-form constructor for a HAMT map (`(map)` for empty). Non-empty literals whose keys are all distinct quoted keywords (`':k`) infer a closed literal-mode [`record`](language-guide.md#typed-structural-records-record) type (checked bidirectionally against an expected record type); `(map)` / `make-map` never infer a record. As a first-class value (`(apply map kvs)`, `(funcall map k v)`) it is the variadic constructor, raising `map expects even number of key/value arguments` on an odd argument count.
- **[`make-map`](../src/xa_air_rt_w1_data_hamt_a.aln#L1492):**
  - **Signature:** `(make-map)`
  - **Cap:** `pure`
  - **Description:** Construct an empty HAMT map.
- **[`map-get`](../src/xa_air_rt_w1_data_hamt_a.aln#L1827):**
  - **Signature:** `(map-get m key)`
  - **Cap:** `pure`
  - **Description:** HAMT map lookup returning value or `nil` (explicit equivalent of `get`). On a typed `record` with literal key `':k`: required key yields `T`, optional key yields `(? T)` (or `T` after `(has r ':k)` narrowing), unknown key on a rigid record is a static error.
- **[`map-put`](../src/xa_air_rt_w1_data_hamt_b.aln#L809):**
  - **Signature:** `(map-put m key val)`
  - **Cap:** `pure`
  - **Description:** Functional HAMT insert/update (in-place FBIP via `rt_fbip_map_put` on `(!map K V)` and `(!record ...)`). On a rigid `record`, `val` must satisfy the declared field type (unknown keys are rejected); on a literal record, functionally extends or replaces the field.
- **[`map-has`](../src/xa_air_rt_w1_data_hamt_a.aln#L1912):**
  - **Signature:** `(map-has m key)`
  - **Cap:** `pure`
  - **Description:** HAMT membership test returning `t` or `nil`, even when the stored value is `nil` (explicit equivalent of `has`). On a local record binder `r`, `(has r ':k)` narrows an optional key `:k` to required in the true branch.
- **[`map-del`](../src/xa_air_rt_w1_data_hamt_b.aln#L1342):**
  - **Signature:** `(map-del m key)`
  - **Cap:** `pure`
  - **Description:** Functional HAMT key removal (explicit equivalent of `del`). Always lowers to persistent `rt_b_map_del` (no FBIP delete routine); on `(!record ...)` or `(!map K V)` it transfers ownership of the unique handle. On a rigid `record`, deleting a required or undeclared key is a static error while deleting an optional key preserves the record type.
- **[`map-len`](../src/xa_air_rt_w1_data_hamt_a.aln#L1503):**
  - **Signature:** `(map-len m)`
  - **Cap:** `pure`
  - **Description:** Number of entries in HAMT map `m` (`i64` on records too; explicit equivalent of `len`).
- **[`map-keys`](../src/xa_air_rt_w1_data_hamt_b.aln#L2079):**
  - **Signature:** `(map-keys m)`
  - **Cap:** `pure`
  - **Description:** Return all keys in **canonical deterministic order** (`O(n log n)` via [`xa-std-sort-keys`](../src/xa_stdlib.aln#L1528); 4 fuel/key in sandbox). On a closed rigid `record`, typed as `(list (or ':k1 ...))` (usable in exhaustive `case`); on an open record, `(list any)`. See [Canonical `map-keys` Order](language-guide.md#canonical-map-keys-order).
- **[`map-fold`](../src/xa_air_rt_w1_data_hamt_b.aln#L2257):**
  - **Signature:** `(map-fold fn init m)`
  - **Cap:** `pure` (or `fn`'s effects)
  - **Description:** Unordered zero-allocation HAMT traversal: calls `(fn acc k v)` on every entry of `m` starting from `init` without allocating or sorting a key list (1 fuel/slot in sandbox). The result joins `init` with `fn`'s result: an unknown side keeps the other side's effect obligation (a function taking a refined newtype stays one), and disagreeing sides form a two-sided union that a predicate narrows member by member. Traversal order varies per process run (and across native/`alien-eval`/`alien-air-eval`) and must not be relied on (use [`map-keys`](language-guide.md#canonical-map-keys-order) when deterministic order is needed); `alien-lean` and `alien-verify` fail closed on it.
- **[`map-from-pairs`](../src/xa_air_rt_w1_data_hamt_b.aln#L2103):**
  - **Signature:** `(map-from-pairs ps)`
  - **Cap:** `pure`
  - **Description:** Build a map from a list of `(k . v)` pairs (last duplicate key wins).
- **[`map-merge`](../src/xa_air_rt_w1_data_hamt_b.aln#L2138):**
  - **Signature:** `(map-merge m1 m2)`
  - **Cap:** `pure`
  - **Description:** Merge two maps (right operand `m2` wins on key collisions). On two closed records, computes the merged field map (required `m2` keys override; optional `m2` keys join field types and remain required if required in `m1`).
- **[`mapp`](../src/xa_air_rt_w1_data_hamt_a.aln#L1496):**
  - **Signature:** `(mapp x)`
  - **Cap:** `pure`
  - **Description:** `t` iff `x` is a HAMT map.

### Persistent 32-Way Vectors (`pvec*`, Embedded Stdlib)

Available everywhere (AOT, `--jit-aln`, and `xa-jit-sandbox`) with `O(log32 N)` structural sharing and immunity to user builtin shadowing. `pvec` / `(pvec T)` is a first-class type distinct from `vec` (runtime guards verify the 5-element `'__pvec` tag; `vec-ref`, `at`, `vec-set`, and `put` are statically rejected on `(pvec T)`).

- **[`pvec-empty`](../src/xa_stdlib_embed.aln#L1155):**
  - **Signature:** `(pvec-empty)`
  - **Cap:** `pure`
  - **Description:** Return an empty persistent 32-way vector (`(pvec a)`).
- **[`pvecp`](../src/xa_stdlib_embed.aln#L1158):**
  - **Signature:** `(pvecp x)`
  - **Cap:** `pure`
  - **Description:** `t` iff `x` is a `pvec`.
- **[`pvec-len`](../src/xa_stdlib_embed.aln#L1161):**
  - **Signature:** `(pvec-len pv)`
  - **Cap:** `pure`
  - **Description:** Number of elements in `pv` (`(pvec a) -> i64`).
- **[`pvec-ref`](../src/xa_stdlib_embed.aln#L1163):**
  - **Signature:** `(pvec-ref pv i)`
  - **Cap:** `pure`
  - **Description:** Read element at 0-based index `i` (`(pvec a) i64 -> a`).
- **[`pvec-set`](../src/xa_stdlib_embed.aln#L1165):**
  - **Signature:** `(pvec-set pv i val)`
  - **Cap:** `pure`
  - **Description:** Return new `pvec` with index `i` updated to `val` (`(pvec a) i64 a -> (pvec a)`).
- **[`pvec-push`](../src/xa_stdlib_embed.aln#L1176):**
  - **Signature:** `(pvec-push pv val)`
  - **Cap:** `pure`
  - **Description:** Return new `pvec` with `val` appended at the end (`(pvec a) a -> (pvec a)`).

### Safe Container Lookups & Pure Parse (Embedded Stdlib, `6`)

Together with the 6 `pvec-*` operations above, these **6** embedded public stdlib helpers bring the embedded public stdlib to **12 functions** available everywhere (AOT, `--jit-aln`, and `xa-jit-sandbox`) with zero imports and `--caps none`.

- **[`map-get-or`](../src/xa_stdlib_embed.aln#L1189):**
  - **Signature:** `(map-get-or m k default)`
  - **Cap:** `pure`
  - **Polymorphic Type & Semantics:** `(map k v) k v -> v`. Checks `(map-has m k)` so present `nil` values are preserved instead of returning `default`. On a typed `record` with literal key `':k`: required key yields `T`, optional key yields `T` when `default <: T` (or `(? T)` when `default` is `nil`), unknown key on a rigid record is a static error. Raises `map-get-or: expected map` on non-map input. **Uniqueness**: borrows `!map` / `!record` arg 0 without consuming ownership; arg 2 `default` is consumed.
- **[`get-or`](../src/xa_stdlib_embed.aln#L1195):**
  - **Signature:** `(get-or m k default)`
  - **Cap:** `pure`
  - **Polymorphic Type & Semantics:** `(map k v) k v -> v`. Concise alias for `map-get-or` with identical `map-has` preservation, record field typing, and arg-0 `!map`/`!record` borrow semantics.
- **[`vec-get-or`](../src/xa_stdlib_embed.aln#L1201):**
  - **Signature:** `(vec-get-or v i default)`
  - **Cap:** `pure`
  - **Polymorphic Type & Semantics:** `(vec a) i64 a -> a` (and on `(tuple T1 ... TN)` with constant `i`: `Ti` when in bounds, or `default`'s type when out of bounds). Safe flat-vector lookup supporting negative indices (`-1` = last) and arbitrary-precision BigInt indices; returns `default` when out of bounds (preserving present `nil` elements). Raises `vec-get-or: expected vec` or `vec-get-or: expected integer index` on invalid types. **Uniqueness**: borrows `!vec` arg 0 without consuming ownership; arg 2 `default` is consumed.
- **[`pvec-get-or`](../src/xa_stdlib_embed.aln#L1211):**
  - **Signature:** `(pvec-get-or pv i default)`
  - **Cap:** `pure`
  - **Polymorphic Type & Semantics:** `(pvec a) i64 a -> a`. Safe persistent-vector lookup supporting negative and arbitrary-precision BigInt indices; returns `default` when out of bounds (preserving present `nil` elements). Raises `pvec-get-or: expected pvec` or `pvec-get-or: expected integer index` on invalid types.
- **[`list-head-or`](../src/xa_stdlib_embed.aln#L1221):**
  - **Signature:** `(list-head-or xs default)`
  - **Cap:** `pure`
  - **Polymorphic Type & Semantics:** `(list a) a -> a`. Returns `(car xs)` on any pair (preserving `nil` cars and supporting dotted pairs), `default` on `nil`, and raises `list-head-or: expected list` on non-list values.
- **[`try-parse-lisp`](../src/xa_stdlib_embed.aln#L1228):**
  - **Signature:** `(try-parse-lisp src)`
  - **Cap:** `pure`
  - **Polymorphic Type & Semantics:** `str -> vec`. Pure non-trapping S-expression parser returning `#(ok forms)` or `#(err msg)` with **byte-identical error text** to `parse-lisp` (`Unexpected ')'`, `Unclosed '(' or '#(' or dangling quote`, `Dangling quote before ')'`, `Dotted pair syntax not allowed inside vector literal`, `Unterminated string literal`, `Unterminated |symbol|`). Raises `Expected string` on non-string input.

### Zero-Copy Slices (`slice*`)

Zero-copy views into immutable strings (escape-eliminated in `-O2` when non-escaping).

- **[`slice`](../src/xa_air_rt_w1_data_str.aln#L61):**
  - **Signature:** `(slice s start end)`
  - **Cap:** `pure`
  - **Description:** Zero-copy byte view `[start, end)` into string `s`.
- **[`slicep`](../src/xa_air_rt_w1_data_str.aln#L98):**
  - **Signature:** `(slicep x)`
  - **Cap:** `pure`
  - **Description:** `t` iff `x` is a slice.
- **[`slice-len`](../src/xa_air_rt_w1_data_str.aln#L105):**
  - **Signature:** `(slice-len sl)`
  - **Cap:** `pure`
  - **Description:** Byte length of slice `sl`.
- **[`slice-ref`](../src/xa_air_rt_w1_data_str.aln#L114):**
  - **Signature:** `(slice-ref sl i)`
  - **Cap:** `pure`
  - **Description:** Unsigned byte value (`0..255`) at offset `i` in `sl`.
- **[`slice-to-string`](../src/xa_air_rt_w1_data_str.aln#L206):**
  - **Signature:** `(slice-to-string sl)`
  - **Cap:** `pure`
  - **Description:** Materialize slice `sl` into a new string.
- **[`slice-to-symbol`](../src/xa_air_rt_w1_data_str.aln#L233):**
  - **Signature:** `(slice-to-symbol sl)`
  - **Cap:** `pure`
  - **Description:** Intern slice `sl` directly as a symbol without intermediate string allocation.
- **[`slice-eq`](../src/xa_air_rt_w1_data_str.aln#L142):**
  - **Signature:** `(slice-eq a b)`
  - **Cap:** `pure`
  - **Description:** Bytewise equality between slice/string `a` and `b` (strictly checks input types and raises `Expected string` on invalid arguments).

### Zero-Allocation String Helpers

- **[`string-eq-at`](../src/xa_air_rt_w1_data_str.aln#L388):**
  - **Signature:** `(string-eq-at s offset lit)`
  - **Cap:** `pure`
  - **Description:** `t` iff string `s` matches `lit` starting at byte `offset`; negative or out-of-range offsets (including BigInts) return `nil`.
- **[`string-find`](../src/xa_air_rt_w1_data_str.aln#L789):**
  - **Signature:** `(string-find s needle start)`
  - **Cap:** `pure`
  - **Description:** Byte index of first occurrence of `needle` in `s` at or after `start`, or `-1` if not found.
- **[`string-join`](../src/xa_air_rt_core_str.aln#L321):**
  - **Signature:** `(string-join xs sep)`
  - **Cap:** `pure`
  - **Description:** Join list of strings `xs` separated by `sep` (strictly requires a proper list of strings and a string separator).

---

## 4. Packed SIMD Vectors & Native IEEE-754 `f64`

Every packed vector name also takes an optional length, `(f64-vec N)`, `(i64-vec N)`, `(f32-vec N)`, `(i32-vec N)`, `(u8-vec N)`, written as a literal or as a length parameter declared in a generic header, annotating a statically known or statically shared element count without changing the representation or the available operations (see [Language Guide: Length-Indexed Vectors](language-guide.md#length-indexed-vectors-vec-t-n) and [Polymorphic Length Parameters](language-guide.md#polymorphic-length-parameters-f64-vec-n)).

All packed SIMD vectors support `len`, `at`, and `put` (with guarded [`rt_fbip_*`](../src/xa_air_rt_w1_data_pvec.aln#L216) in-place updates on affine unique `!i64-vec`, `!f64-vec`, `!f32-vec`, `!i32-vec`, `!u8-vec`). Runtime CPUID+XGETBV gates 256-bit AVX2+FMA3 kernels with SSE2 fallbacks on x86-64 (128-bit NEON on AArch64), and reductions over `>= 128 KB` vectors (`f64-vec-sum`/`-dot`, `f32-vec-sum`/`-dot`) use a fixed **4-chunk summation order**, so results are deterministic across core counts and the sandbox.

### Packed `i64-vec` (`7`)

- **[`i64-vec-make`](../src/xa_air_rt_w1_data_pvec.aln#L77):**
  - **Signature:** `(i64-vec-make n fill)`
  - **Cap:** `pure`
  - **Description:** Allocate a packed `n`-element signed 64-bit vector initialized to `fill`.
- **[`i64-vec-from-list`](../src/xa_air_rt_w1_data_pvec.aln#L117):**
  - **Signature:** `(i64-vec-from-list xs)`
  - **Cap:** `pure`
  - **Description:** Build a packed `i64-vec` from a list of integers.
- **[`i64-vecp`](../src/xa_air_rt_w1_data_pvec.aln#L48):**
  - **Signature:** `(i64-vecp x)`
  - **Cap:** `pure`
  - **Description:** `t` iff `x` is an `i64-vec`.
- **[`i64-vec-len`](../src/xa_air_rt_w1_data_pvec.aln#L54):**
  - **Signature:** `(i64-vec-len v)`
  - **Cap:** `pure`
  - **Description:** Number of elements in `v`.
- **[`i64-vec-ref`](../src/xa_air_rt_w1_data_pvec.aln#L143):**
  - **Signature:** `(i64-vec-ref v i)`
  - **Cap:** `pure`
  - **Description:** Element at index `i` as an exact integer.
- **[`i64-vec-set`](../src/xa_air_rt_w1_data_pvec.aln#L181):**
  - **Signature:** `(i64-vec-set v i val)`
  - **Cap:** `pure`
  - **Description:** Functional update at index `i` (in-place FBIP on `!i64-vec`).
- **[`i64-vec-sum`](../src/xa_air_rt_w1_data_pvec.aln#L271):**
  - **Signature:** `(i64-vec-sum v)`
  - **Cap:** `pure`
  - **Description:** Sum of all elements in `v`.

### Native Scalar `f64` & 256-Bit AVX2+FMA3 `f64-vec` (`24`)

**Scalar `f64` (`12`)**:

- **[`f64`](../src/xa_air_rt_w1_num.aln#L805):**
  - **Signature:** `(f64 x)`
  - **Cap:** `pure`
  - **Description:** Convert integer, `f64`, or decimal string (`"1.5"`, `"inf"`, `"-inf"`, `"nan"`) to `f64`. Correctly rounded nearest ties-to-even via the native fast path / Eisel-Lemire / exact BigInt fallback ([`rt_f64_parse_exact`](../src/xa_air_rt_w1_num.aln#L1306)).
- **[`f64->int`](../src/xa_air_rt_w1_num.aln#L774):**
  - **Signature:** `(f64->int x)`
  - **Cap:** `pure`
  - **Description:** Convert `f64` to exact integer (truncation toward zero).
- **[`f64->str`](../src/xa_air_rt_w1_num.aln#L1077):**
  - **Signature:** `(f64->str x)`
  - **Cap:** `pure`
  - **Description:** Shortest round-trippable decimal via native allocation-free Ryu ([`rt_ryu`](../src/xa_air_rt_w1_num.aln#L2344)).
- **[`f64p`](../src/xa_air_rt_w1_num.aln#L761):**
  - **Signature:** `(f64p x)`
  - **Cap:** `pure`
  - **Description:** `t` iff `x` is an `f64`.
- **[`f64+`](../src/xa_air_lower.aln#L1870):**
  - **Signature:** `(f64+ a b)`
  - **Cap:** `pure`
  - **Description:** IEEE-754 addition.
- **[`f64-`](../src/xa_air_lower.aln#L1871):**
  - **Signature:** `(f64- a b)`
  - **Cap:** `pure`
  - **Description:** IEEE-754 subtraction.
- **[`f64*`](../src/xa_air_lower.aln#L1872):**
  - **Signature:** `(f64* a b)`
  - **Cap:** `pure`
  - **Description:** IEEE-754 multiplication.
- **[`f64/`](../src/xa_air_lower.aln#L1873):**
  - **Signature:** `(f64/ a b)`
  - **Cap:** `pure`
  - **Description:** IEEE-754 division.
- **[`f64sqrt`](../src/xa_air_rt_w1_num.aln#L769):**
  - **Signature:** `(f64sqrt x)`
  - **Cap:** `pure`
  - **Description:** IEEE-754 square root (`sqrtsd`).

Explicit fused arithmetic and half-precision conversions are pure (`--caps none`) and can be used as first-class functions:

- `(f64-fma a b c)` computes `a*b + c` with one round-to-nearest-even step at binary64 precision.
- `(f32-fma a b c)` first rounds each input to binary32, fuses at binary32 precision, and returns the result as an Alien float.
- `(f16-bits->f32 h)` decodes the low 16 bits of a signed 64-bit integer. It preserves signed zeros, subnormals, and NaN signs and payloads, quieting signaling NaNs.
- `(f32->f16-bits x)` rounds `x` to binary32 and then to binary16, returning an integer in `0..65535`. Overflow yields infinity and all NaNs map to `0x7e00`.
| [`f64<`](../src/xa_air_lower.aln#L1875) | `(f64< a b)` | `pure` | IEEE-754 less-than (`nil` if either operand is `NaN`). |
| [`f64>`](../src/xa_air_lower.aln#L1876) | `(f64> a b)` | `pure` | IEEE-754 greater-than (`nil` if either operand is `NaN`). |
| [`f64=`](../src/xa_air_lower.aln#L1877) | `(f64= a b)` | `pure` | IEEE-754 equality (`0.0 = -0.0` is `t`; `NaN = NaN` is `nil`). |


**4-Wide 256-Bit AVX2+FMA3 `f64-vec` (`12`)**:

- **[`f64-vec-make`](../src/xa_air_rt_w1_data_pvec.aln#L2859):**
  - **Signature:** `(f64-vec-make n fill)`
  - **Cap:** `pure`
  - **Description:** Allocate an `n`-lane `f64` vector with every lane `fill` (an `f64` keeps its exact bits, `-0.0` and NaN payloads included; an integer, BigInts included, converts like `f64-vec-set`). `0 <= n <= 33554432`; a zero fill is one `memset`. Raises `Expected integer` for a non-integer count, `Vector size out of range` past the cap, and `expected an f64 value` for a non-number fill. A literal count `N` infers `(f64-vec N)`; the result is a fresh `!f64-vec`.
- **[`f64-vec-from-list`](../src/xa_air_rt_w1_data_pvec.aln#L305):**
  - **Signature:** `(f64-vec-from-list xs)`
  - **Cap:** `pure`
  - **Description:** Build an `f64-vec` from a list of `f64` or integers (integers converted to `f64`).
- **[`f64-vecp`](../src/xa_air_rt_w1_data_pvec.aln#L290):**
  - **Signature:** `(f64-vecp x)`
  - **Cap:** `pure`
  - **Description:** `t` iff `x` is an `f64-vec` (distinct header subtag; prints `#<f64-vec:N>`, never a string).
- **[`f64-vec-len`](../src/xa_air_rt_w1_data_pvec.aln#L296):**
  - **Signature:** `(f64-vec-len v)`
  - **Cap:** `pure`
  - **Description:** Number of `f64` lanes in `v`.
- **[`f64-vec-ref`](../src/xa_air_rt_w1_data_pvec.aln#L331):**
  - **Signature:** `(f64-vec-ref v i)`
  - **Cap:** `pure`
  - **Description:** Read lane `i` as `f64`.
- **[`f64-vec-set`](../src/xa_air_rt_w1_data_pvec.aln#L360):**
  - **Signature:** `(f64-vec-set v i val)`
  - **Cap:** `pure`
  - **Description:** Functional update at lane `i` (`val` may be `f64` or integer; in-place FBIP on `!f64-vec`).
- **[`f64-vec-dot`](../src/xa_air_rt_w1_data_pvec.aln#L815):**
  - **Signature:** `(f64-vec-dot a b)`
  - **Cap:** `pure`
  - **Description:** 4×-unrolled AVX2+FMA3 dot product returning `f64` (no box when the result feeds `f64` arithmetic or an `f64-vec` lane; the call never collects, so a caller keeps no GC frame for it).
- **[`f64-vec-add`](../src/xa_air_rt_w1_data_pvec.aln#L700):**
  - **Signature:** `(f64-vec-add a b)`
  - **Cap:** `pure`
  - **Description:** Element-wise `a[i] + b[i]` returning a new `f64-vec`.
- **[`f64-vec-mul`](../src/xa_air_rt_w1_data_pvec.aln#L750):**
  - **Signature:** `(f64-vec-mul a b)`
  - **Cap:** `pure`
  - **Description:** Element-wise `a[i] * b[i]` returning a new `f64-vec`.
- **[`f64-vec-scale`](../src/xa_air_rt_w1_data_pvec.aln#L804):**
  - **Signature:** `(f64-vec-scale v s)`
  - **Cap:** `pure`
  - **Description:** Scale every lane by `s` (**`s` must be `f64`**, not integer; a computed or proven `f64` `s` is passed unboxed).
- **[`f64-vec-sum`](../src/xa_air_rt_w1_data_pvec.aln#L658):**
  - **Signature:** `(f64-vec-sum v)`
  - **Cap:** `pure`
  - **Description:** Sum of all lanes returning `f64` (no box when the result feeds `f64` arithmetic or an `f64-vec` lane; the call never collects, so a caller keeps no GC frame for it).
- **[`f64-vec-axpy`](../src/xa_air_rt_w1_data_pvec.aln#L858):**
  - **Signature:** `(f64-vec-axpy a x y)`
  - **Cap:** `pure`
  - **Description:** Compute `a * x + y` via 4× AVX2+FMA3 (**`a` must be `f64`**; a computed or proven `f64` `a` is passed unboxed; FBIP in-place in `-O2`). The result is always unique: a `!f64-vec` `y` is updated in place, and a shared `y` is never written (the result is a fresh vector), so the result can bind to a `!f64-vec`.

### Zero-Copy FFI SIMD Linear Algebra (`!ffi`, `2`)

- **[`ffi-f64-dot-ptr`](../src/xa_air_lower.aln#L1929):**
  - **Signature:** `(ffi-f64-dot-ptr a-ptr b-ptr n)`
  - **Cap:** `!ffi`
  - **Description:** Zero-copy 4-accumulator AVX2+FMA3 (x86-64, SSE2 fallback) / NEON (AArch64) dot product of two raw `double*` buffers (`0 <= n <= 268435456`; `n == 0` returns `0.0` without dereferencing; traps on NULL, meaning literal `0`, when `n > 0`).
- **[`ffi-f64-dot-norm-ptr`](../src/xa_air_lower.aln#L1930):**
  - **Signature:** `(ffi-f64-dot-norm-ptr a-ptr b-ptr n)`
  - **Cap:** `!ffi`
  - **Description:** Single-pass 4-accumulator AVX2+FMA3 (x86-64, SSE2 fallback) / NEON (AArch64) fused `dot(a, b)` and `norm2(b)` over two raw `double*` buffers returning `(values dot norm2)` (`0 <= n <= 268435456`; `n == 0` returns `(values 0.0 0.0)` without dereferencing; traps on NULL, meaning literal `0`, when `n > 0`).

> **Coercion & numerical rules for `f64-vec`**:
> - Element writes (`f64-vec-from-list`, `f64-vec-set`, `put`) accept integers and convert them to `f64`; scalar operands (`f64-vec-scale`, `f64-vec-axpy`) **must** be `f64`.
> - `f64-vec` ops reject non-`f64-vec` inputs, and string ops reject `f64-vec` values.
> - `f64-vec-dot` and `f64-vec-sum` can differ in the last bits between CPUs with AVX2+FMA3 vs. the SSE2 fallback due to lane summation order and FMA fusing (on CPUs with FMA, x86-64 and AArch64 results match bit-for-bit).
> - `--lean` / `--verify` accepts `f64-vecp` (mapping to `aF64VecP` over `AVal.f64vec`), while all `f64-vec-*` operations fail closed (`forbidden impure form` / unmodeled op).

### IEEE-754 Bit Casts (`2`)

`f64->bits` and `bits->f64` convert between an `f64` and its exact 64-bit IEEE-754 bit pattern, read as an unsigned integer in `[0, 2^64 - 1]`: a fixnum below `2^60` and an exact BigInt from `2^60` up, which covers every negative double and every double of magnitude `2^-767` or more (`(f64->bits 1.0)` is the BigInt `4607182418800017408`, static type `int`). The two are inverse bijections over all `2^64` patterns: signed zeros (`(f64->bits -0.0)` is `9223372036854775808`), subnormals, infinities and quiet, signaling and negative NaN payloads round-trip bit for bit. Both are pure (`--caps none`). `f64->bits` raises `expected an f64 value, got <type>` for anything but an `f64`, integers included; `bits->f64` raises `Expected integer` for anything but an exact integer and `bits->f64 expects an integer from 0 to 18446744073709551615` below `0` or from `2^64` up. `-O1` and `-O2` lower both inline (x86-64 `movq`, AArch64 `fmov`, no call): `f64->bits` of an `f64`, boxed or computed unboxed, tags a pattern below `2^60` in place and calls the runtime only to allocate the BigInt of a larger pattern, and `bits->f64` reads a non-negative fixnum or a canonical two-limb BigInt directly and hands an `f64` consumer (`f64+`, `f64-vec-set`, ...) the double unboxed. [`bench/f64_bits_bench.aln`](../bench/f64_bits_bench.aln) times them against the `tsdb_gorilla` decomposition and the `strbuf-push-f64!` and `bytes-u64` round trips they replace. `alien-lean` and `alien-verify` reject both in call and in value position (no Lean model yet).

- **[`f64->bits`](../src/xa_air_rt_w1_num.aln#L1779):**
  - **Signature:** `(f64->bits x)`
  - **Cap:** `pure`
  - **Description:** The unsigned IEEE-754 bit pattern of the `f64` `x`, in `[0, 2^64)`.
- **[`bits->f64`](../src/xa_air_rt_w1_num.aln#L1792):**
  - **Signature:** `(bits->f64 u)`
  - **Cap:** `pure`
  - **Description:** The `f64` whose IEEE-754 bit pattern is the exact integer `u`, `0 <= u <= 2^64 - 1`.

### Packed 8-Wide AVX2 `f32-vec` (`10`)

- **[`f32-vec-make`](../src/xa_air_rt_w1_data_pvec.aln#L910):**
  - **Signature:** `(f32-vec-make n fill)`
  - **Cap:** `pure`
  - **Description:** Allocate an `n`-lane IEEE `f32` vector initialized to `fill`.
- **[`f32-vec-from-list`](../src/xa_air_rt_w1_data_pvec.aln#L957):**
  - **Signature:** `(f32-vec-from-list xs)`
  - **Cap:** `pure`
  - **Description:** Build an `f32-vec` from a list of `f64`/numeric values (narrowed to `f32`).
- **[`f32-vecp`](../src/xa_air_rt_w1_data_pvec.aln#L880):**
  - **Signature:** `(f32-vecp x)`
  - **Cap:** `pure`
  - **Description:** `t` iff `x` is an `f32-vec`.
- **[`f32-vec-len`](../src/xa_air_rt_w1_data_pvec.aln#L886):**
  - **Signature:** `(f32-vec-len v)`
  - **Cap:** `pure`
  - **Description:** Number of `f32` lanes in `v`.
- **[`f32-vec-ref`](../src/xa_air_rt_w1_data_pvec.aln#L989):**
  - **Signature:** `(f32-vec-ref v i)`
  - **Cap:** `pure`
  - **Description:** Read lane `i` widened to `f64`.
- **[`f32-vec-set`](../src/xa_air_rt_w1_data_pvec.aln#L1018):**
  - **Signature:** `(f32-vec-set v i val)`
  - **Cap:** `pure`
  - **Description:** Functional update at lane `i` (in-place FBIP on `!f32-vec`).
- **[`f32-vec-add`](../src/xa_air_rt_w1_data_pvec.aln#L1343):**
  - **Signature:** `(f32-vec-add a b)`
  - **Cap:** `pure`
  - **Description:** Element-wise IEEE `f32` addition (`inf` on `f32` overflow).
- **[`f32-vec-scale`](../src/xa_air_rt_w1_data_pvec.aln#L1392):**
  - **Signature:** `(f32-vec-scale v s)`
  - **Cap:** `pure`
  - **Description:** Element-wise IEEE `f32` scaling (`inf` on `f32` overflow).
- **[`f32-vec-dot`](../src/xa_air_rt_w1_data_pvec.aln#L1414):**
  - **Signature:** `(f32-vec-dot a b)`
  - **Cap:** `pure`
  - **Description:** Dot product returning `f64`: **widens every element to `f64` and accumulates in `f64`** on every path (AVX2, scalar tail, SSE2 fallback).
- **[`f32-vec-sum`](../src/xa_air_rt_w1_data_pvec.aln#L1291):**
  - **Signature:** `(f32-vec-sum v)`
  - **Cap:** `pure`
  - **Description:** Sum returning `f64`: **widens every element to `f64` and accumulates in `f64`** on every path.

### `f32` Gather-Dot, Best-First Beam & Compact-Code Primitives (`12`)

Pure (`--caps none`) building blocks for vector search over a row-major `f32-vec` slab (row `r` at lanes
`[r*stride, r*stride+dim)`). The gather-dots use one canonical order on every target: 16 fused `f32` lane
accumulators (`vfmadd231ps` 8-wide on AVX2+FMA, `fmla` on NEON), the `f32` lane sums `s[l] = L[l] + L[8+l]`, then the
`f64` total `((s0+s4)+(s2+s6))+((s1+s5)+(s3+s7))` plus an unfused `f64` tail; the scalar fallback (no AVX2+FMA,
portable targets) rounds each fused step to `f32` and matches except for rare double-rounding ties. Unlike
`f32-vec-dot`, products accumulate in `f32`. A beam block at lane `b` of an `f64-vec` holds `k`, the candidate count,
the candidate capacity and the result count in lanes `b..b+3`, then `k` result pairs `(key, payload)` (a max-heap,
unused entries `(1e300, -1)`) and the candidate pairs (a min-heap). Every argument (types, ranges, every listed row and
payload) is checked before use and a bad one traps; the vector a builtin returns is updated in place only when it is a
uniquely owned `!f64-vec` / `!i32-vec` in mutable memory, otherwise a copy is returned and the argument is unchanged.

- **[`f32-vec-dot-batch`](../src/xa_air_rt_w1_data_bytes.aln#L2649):**
  - **Signature:** `(f32-vec-dot-batch q fl dim stride ids off cnt out)`
  - **Cap:** `pure`
  - **Description:** `out[i]` = dot of `q[0..dim)` with row `ids[off+i]` of `fl`, for `i < cnt` (other lanes kept); returns `out`.
- **[`f32-vec-dot-rows`](../src/xa_air_rt_w1_data_bytes.aln#L2678):**
  - **Signature:** `(f32-vec-dot-rows q fl dim stride start cnt out)`
  - **Cap:** `pure`
  - **Description:** As `f32-vec-dot-batch` over the consecutive rows `start..start+cnt-1`.
- **[`f32-vec-dot-at`](../src/xa_air_rt_w1_data_bytes.aln#L2704):**
  - **Signature:** `(f32-vec-dot-at a ao b bo dim)`
  - **Cap:** `pure`
  - **Description:** Canonical-order dot of `a[ao..ao+dim)` and `b[bo..bo+dim)` as an `f64`.
- **[`f64-beam-reset`](../src/xa_air_rt_w1_data.aln#L2798):**
  - **Signature:** `(f64-beam-reset s b k ccap)`
  - **Cap:** `pure`
  - **Description:** Empty beam block at lane `b`: `k` result slots, `ccap` candidate slots.
- **[`f64-beam-merge`](../src/xa_air_rt_w1_data.aln#L2813):**
  - **Signature:** `(f64-beam-merge s ko ids io cnt b skip)`
  - **Cap:** `pure`
  - **Description:** Merge keys `s[ko..ko+cnt)` (payloads `ids[io+i]`, or `io+i` for an empty `ids`): a key below the worst result (or any key while results are missing) joins the candidates and, unless `skip[payload]` is set, the results. `ccap = 0` gives a bounded k-smallest selection.
- **[`f64-beam-pop`](../src/xa_air_rt_w1_data.aln#L2830):**
  - **Signature:** `(f64-beam-pop s b)`
  - **Cap:** `pure`
  - **Description:** Remove the best candidate.
- **[`f64-beam-sort`](../src/xa_air_rt_w1_data.aln#L2844):**
  - **Signature:** `(f64-beam-sort s b m)`
  - **Cap:** `pure`
  - **Description:** Put the `m` best results first in ascending order: key, then payload (`-0.0` before `0.0`, NaN last), then raw bits, so every `m` agrees (all when `m >= k`); ends the search.
- **[`f32-beam-step`](../src/xa_air_rt_w1_data.aln#L2949):**
  - **Signature:** `(f32-beam-step s b q fl stride ids off cnt skip sl)`
  - **Cap:** `pure`
  - **Description:** One best-first expansion: stamp the listed rows not yet visited (generation in `s[sl-1]`, `i32` stamps from lane `sl`), score them with one gather-dot over `stride` lanes, merge them, then pop the best candidate into `s[b-1]` (`-1` when the search is over).
- **[`f32-vec-rng-select`](../src/xa_air_rt_w1_data_str.aln#L2092):**
  - **Signature:** `(f32-vec-rng-select g ob mt s b qadd fl dim stride mc)`
  - **Cap:** `pure`
  - **Description:** Diversity (relative-neighborhood) pruning: walk the sorted results of beam `b` (key + `qadd` = distance to the query) and keep up to `mt` rows of the augmented slab `fl` (vector lanes then a weighted norm lane) unless a kept row is closer to the candidate than the query (`mc` 0 = L2, 1 = cosine, 2 = inner product); writes the count to `g[ob]` and the ids after it.
- **[`f32-beam-search`](../src/xa_air_rt_w1_data_str.aln#L1589):**
  - **Signature:** `(f32-beam-search s b q fl stride g gb gs skip sl)`
  - **Cap:** `pure`
  - **Description:** A whole best-first graph walk in one call: from the candidate in `s[b-1]`, repeat `f32-beam-step` over slot `u`'s adjacency block `[cnt, ids...]` at `g[gb + u*gs]` (every slot, count and id checked per hop) until the search is over. Without a skip mask and with no pending candidate the frontier is kept as one sorted pool in the result entries, and the walk ends with a descending (max-heap) result block, no candidates and `-1` in `s[b-1]`.
- **[`u8-vec-hamming-rows`](../src/xa_air_rt_w1_data_str.aln#L1725):**
  - **Signature:** `(u8-vec-hamming-rows q codes nb start cnt out)`
  - **Cap:** `pure`
  - **Description:** `out[i]` = Hamming distance (XOR + popcount) of `q[0..nb)` and code row `start+i` (bytes `[r*nb, r*nb+nb)`) as an `f64`, for `i < cnt`; returns `out`.
- **[`u8-vec-adc-rows`](../src/xa_air_rt_w1_data_str.aln#L1741):**
  - **Signature:** `(u8-vec-adc-rows codes m lut start cnt out)`
  - **Cap:** `pure`
  - **Description:** Product-quantization ADC: `out[i]` = sum over `j < m` of `lut[256*j + row[j]]` for code row `start+i` (`m` bytes), in four interleaved partial sums; an `out` that is `lut` itself is copied first.

### Packed 8-Wide AVX2 `i32-vec` (`9`)

- **[`i32-vec-make`](../src/xa_air_rt_w1_data_pvec.aln#L1469):**
  - **Signature:** `(i32-vec-make n fill)`
  - **Cap:** `pure`
  - **Description:** Allocate an `n`-lane signed 32-bit vector initialized to `fill`.
- **[`i32-vec-from-list`](../src/xa_air_rt_w1_data_pvec.aln#L1514):**
  - **Signature:** `(i32-vec-from-list xs)`
  - **Cap:** `pure`
  - **Description:** Build an `i32-vec` from a list of integers.
- **[`i32-vecp`](../src/xa_air_rt_w1_data_pvec.aln#L1439):**
  - **Signature:** `(i32-vecp x)`
  - **Cap:** `pure`
  - **Description:** `t` iff `x` is an `i32-vec`.
- **[`i32-vec-len`](../src/xa_air_rt_w1_data_pvec.aln#L1445):**
  - **Signature:** `(i32-vec-len v)`
  - **Cap:** `pure`
  - **Description:** Number of `i32` lanes in `v`.
- **[`i32-vec-ref`](../src/xa_air_rt_w1_data_pvec.aln#L1546):**
  - **Signature:** `(i32-vec-ref v i)`
  - **Cap:** `pure`
  - **Description:** Read lane `i` as a signed integer.
- **[`i32-vec-set`](../src/xa_air_rt_w1_data_pvec.aln#L1574):**
  - **Signature:** `(i32-vec-set v i val)`
  - **Cap:** `pure`
  - **Description:** Functional update at lane `i` (in-place FBIP on `!i32-vec`).
- **[`i32-vec-add`](../src/xa_air_rt_w1_data_pvec.aln#L1716):**
  - **Signature:** `(i32-vec-add a b)`
  - **Cap:** `pure`
  - **Description:** Element-wise addition **wrapping 32-bit lanes modulo `2^32`**.
- **[`i32-vec-dot`](../src/xa_air_rt_w1_data_pvec.aln#L1792):**
  - **Signature:** `(i32-vec-dot a b)`
  - **Cap:** `pure`
  - **Description:** Dot product returning an **exact arbitrary-precision integer**.
- **[`i32-vec-sum`](../src/xa_air_rt_w1_data_pvec.aln#L1684):**
  - **Signature:** `(i32-vec-sum v)`
  - **Cap:** `pure`
  - **Description:** Sum of all lanes returning an **exact arbitrary-precision integer**.

### Packed 32-Wide AVX2 `u8-vec` (`11`)

- **[`u8-vec-make`](../src/xa_air_rt_w1_data_pvec.aln#L1843):**
  - **Signature:** `(u8-vec-make n fill)`
  - **Cap:** `pure`
  - **Description:** Allocate an `n`-byte unsigned vector initialized to `fill` (`0..255`).
- **[`u8-vec-from-list`](../src/xa_air_rt_w1_data_pvec.aln#L1892):**
  - **Signature:** `(u8-vec-from-list xs)`
  - **Cap:** `pure`
  - **Description:** Build a `u8-vec` from a list of byte integers.
- **[`u8-vecp`](../src/xa_air_rt_w1_data_pvec.aln#L1814):**
  - **Signature:** `(u8-vecp x)`
  - **Cap:** `pure`
  - **Description:** `t` iff `x` is a `u8-vec`.
- **[`u8-vec-len`](../src/xa_air_rt_w1_data_pvec.aln#L1820):**
  - **Signature:** `(u8-vec-len v)`
  - **Cap:** `pure`
  - **Description:** Number of bytes in `v`.
- **[`u8-vec-ref`](../src/xa_air_rt_w1_data_pvec.aln#L1919):**
  - **Signature:** `(u8-vec-ref v i)`
  - **Cap:** `pure`
  - **Description:** Read unsigned byte (`0..255`) at index `i`.
- **[`u8-vec-set`](../src/xa_air_rt_w1_data_pvec.aln#L1952):**
  - **Signature:** `(u8-vec-set v i val)`
  - **Cap:** `pure`
  - **Description:** Functional update at index `i` (in-place FBIP on `!u8-vec`).
- **`u8-vec-copy-str`:**
  - **Signature:** `(u8-vec-copy-str v offset s)`
  - **Cap:** `pure`
  - **Description:** Replace `len(s)` bytes at a nonnegative offset. Shared vectors are unchanged; an affine destination can be reused. The entire range must fit before any byte is written.
- **[`u8-vec-copy-str-2d`](../src/xa_air_rt_w1_data_str.aln#L1907):**
  - **Signature:** `(u8-vec-copy-str-2d v offset stride rows s)`
  - **Cap:** `pure`
  - **Description:** Write `s` into `rows` rows of `v`, row `r` at `offset + r * stride`, in ascending order (an overlapping later row wins). Same checks, errors and sharing as `u8-vec-copy-str`: the whole rectangle must fit before any byte is written, and `rows = 0` or an empty `s` only checks `offset <= len(v)`.
- **[`u8-vec-blit-2d`](../src/xa_air_rt_w1_data_str.aln#L1967):**
  - **Signature:** `(u8-vec-blit-2d dst dst-off dst-stride src src-off src-stride row-bytes rows)`
  - **Cap:** `pure`
  - **Description:** Copy a `rows` by `row-bytes` rectangle of `src` (row `r` at `src-off + r * src-stride`) into `dst` (row `r` at `dst-off + r * dst-stride`) and return the updated `dst`. Both rectangles must fit before any byte is written. `src` is read as it was before the call even when it is `dst` itself, so an affine `!u8-vec` scrolls in place when named as both.
- **[`u8-vec-find`](../src/xa_air_rt_w1_data_pvec.aln#L2105):**
  - **Signature:** `(u8-vec-find v byte start)`
  - **Cap:** `pure`
  - **Description:** 32-wide AVX2 (`vpcmpeqb`/`vpmovmskb`) scan for `byte` from `start`, or `-1` if absent.
- **[`u8-vec-sum`](../src/xa_air_rt_w1_data_pvec.aln#L2092):**
  - **Signature:** `(u8-vec-sum v)`
  - **Cap:** `pure`
  - **Description:** Exact sum of all bytes in `v`.

### Vectorized Analytics, Filter, Scatter & Radix Kernels (`15`)

Pure (`--caps none`) batch columnar analytics kernels powering selection-vector filtering, bitmask reductions, dense histograms, scatter-add aggregations, and radix partitioning over packed vectors:

- **`f64-vec-dot-sel`:**
  - **Signature:** `(f64-vec-dot-sel a b sel)`
  - **Cap:** `pure`
  - **Description:** Compute `SUM(a[sel[j]] * b[sel[j]])` as `f64` over `i32-vec` SelectionVector `sel`.
- **`f64-vec-filter-sel`:**
  - **Signature:** `(f64-vec-filter-sel v sel op lo hi)`
  - **Cap:** `pure`
  - **Description:** Filter `i32-vec` SelectionVector `sel` by `f64` predicate (`op=0`: `lo <= v[r] <= hi`, `op=1`: `v[r] < hi`, `op=2`: `v[r] > lo`), returning a new `i32-vec`.
- **`f64-vec-mask-dot`:**
  - **Signature:** `(f64-vec-mask-dot a b mask lo)`
  - **Cap:** `pure`
  - **Description:** Compute `SUM(a[lo+i] * b[lo+i])` for every set bit in `u8-vec` bitmask `mask` (skips zero 64-row words in O(1)).
- **`f64-vec-mask-filter`:**
  - **Signature:** `(f64-vec-mask-filter v mask lo op mn mx)`
  - **Cap:** `pure`
  - **Description:** Refine `u8-vec` bitmask `mask` against `v[lo..]` (`op=0/1/2`, 8-lane branchless + 64-row zero skip), returning a new `u8-vec`.
- **`f64-vec-mul-add1`:**
  - **Signature:** `(f64-vec-mul-add1 a b alpha)`
  - **Cap:** `pure`
  - **Description:** Compute `a[i] * (1.0 + alpha * b[i])` in a single AVX2 FMA pass, returning a new `f64-vec`.
- **`f64-vec-scatter-add`:**
  - **Signature:** `(f64-vec-scatter-add idx vals lo hi nbins)`
  - **Cap:** `pure`
  - **Description:** Sum `vals[i]` into dense bin `idx[i]` in `[0..nbins)` for `i` in `[lo..hi)`, returning an `f64-vec`.
- **`f64-vec-scatter-add2`:**
  - **Signature:** `(f64-vec-scatter-add2 idx va vb lo hi nbins)`
  - **Cap:** `pure`
  - **Description:** Sum `va` and `vb` into `nbins` bins by `idx[i]` over `[lo..hi)` in one pass, returning `(pair f64-vec f64-vec)`.
- **`i32-vec-filter-range`:**
  - **Signature:** `(i32-vec-filter-range v lo hi min-v max-v)`
  - **Cap:** `pure`
  - **Description:** Return an `i32-vec` of matching row indices `r` in `[lo..hi)` where `min-v <= v[r] <= max-v`.
- **`i32-vec-filter-sel`:**
  - **Signature:** `(i32-vec-filter-sel v sel mn mx)`
  - **Cap:** `pure`
  - **Description:** Branchless filter keeping `r` in `i32-vec` `sel` where `mn <= v[r] <= mx`, returning a new `i32-vec`.
- **`i32-vec-hist`:**
  - **Signature:** `(i32-vec-hist idx lo hi nbins)`
  - **Cap:** `pure`
  - **Description:** Dense histogram counts per bin in `[0..nbins)` over `idx[lo..hi)` (out-of-range indices ignored), returning an `i64-vec`.
- **`i32-vec-mask-range`:**
  - **Signature:** `(i32-vec-mask-range v lo hi mn mx)`
  - **Cap:** `pure`
  - **Description:** Return a `u8-vec` packed bitmask of length `((hi - lo + 7) >> 3)` where bit `r - lo` is set iff `mn <= v[r] <= mx`.
- **`i32-vec-pack-cond`:**
  - **Signature:** `(i32-vec-pack-cond a b shift cond-v lo-b hi-b discard)`
  - **Cap:** `pure`
  - **Description:** 4x branchless conditional pack: `out[i] = (lo-b <= cond-v[i] <= hi-b) ? ((a[i] << shift) | b[i]) : discard`, returning an `i32-vec`.
- **`i64-vec-count-distinct-sel`:**
  - **Signature:** `(i64-vec-count-distinct-sel keys sel)`
  - **Cap:** `pure`
  - **Description:** Exact `COUNT(DISTINCT keys[sel[j]])` as a fixnum using a dynamic open-addressing flat hash set.
- **`i64-vec-hash-sum`:**
  - **Signature:** `(i64-vec-hash-sum keys vals lo hi)`
  - **Cap:** `pure`
  - **Description:** Compact grouped hash aggregation over `[lo..hi)`, returning `(pair i64-vec f64-vec)` = `(out-keys . out-sums)`.
- **`i64-vec-radix-part8`:**
  - **Signature:** `(i64-vec-radix-part8 keys vals lo hi)`
  - **Cap:** `pure`
  - **Description:** Partition `[lo..hi)` into 8 contiguous hash buckets using 64-bit multiplicative mix, returning `(cons offs[9] (cons pks pvs))`.

---

## 5. Byte Scanners & Immutable Binary Operations

Strings in Alien are arbitrary immutable byte sequences. The `bytes-*` operations provide word-at-a-time and SIMD scanning and little-endian binary encoding and decoding. The integer word loads and appends (`bytes-u16-at` .. `bytes-u64-at`, `bytes-u16be-at`, `bytes-u32be-at`, the `strbuf-push-u*!` appends) and `fxmulhi` are modelled byte-exactly by `alien-lean` (the native `alien-verify` still rejects them); `bytes-find-non-ascii`, `bytes-find-html-special`, `u8-vec-copy-str`, `u8-vec-copy-str-2d`, `u8-vec-blit-2d`, `strbuf-push-backref!`, the float loads and the ASCII case maps (`bytes-f64-at`, `bytes-f32-at`, `bytes-f64be-at`, `bytes-ascii-upcase`, `bytes-ascii-downcase`), and the range hashes and float appends (`bytes-xxh32`, `bytes-xxh64`, `bytes-xxh64-low`, `strbuf-push-f64!`, `strbuf-push-f32!`) are not currently modeled by the proof tools; verified code cannot rely on them (`alien-lean` and `alien-verify` reject them in call and in value position).

The fixed-width loads (`bytes-u16-at`, `bytes-u32-at`, `bytes-u56-at`, `bytes-u16be-at`, `bytes-u32be-at`) are unaligned reads that always return a non-negative fixnum. Each requires a string and a fixnum offset with the whole word inside the string: a non-string raises `Expected string`, and a non-fixnum, negative or too-large offset raises `Index out of bounds`. On a string proven by its type (a `str` parameter, for example) `-O1` and `-O2` lower them inline to two bounds compares and one load: x86-64 `movzx`/`mov` (plus `bswap` for big-endian) and AArch64 `ldrh`/`ldr` (plus `rev`). The 64-bit loads `bytes-i64-at` and `bytes-u64-at` take the same checks and errors and lower inline the same way, plus one range compare: a word inside the fixnum range (`[-2^60, 2^60 - 1]` signed, below `2^60` unsigned) is tagged in place with no call or allocation, and any other word takes a cold runtime call that returns the exact BigInt (`INT64_MIN`, `INT64_MAX` and every unsigned word from `2^60` up).

- **[`bytes-skip-ws`](../src/xa_air_rt_w1_data_bytes.aln#L509):**
  - **Signature:** `(bytes-skip-ws s idx)`
  - **Cap:** `pure`
  - **Description:** Advance `idx` past ASCII whitespace (inline fast path in `-O2`).
- **[`bytes-scan-atom`](../src/xa_air_rt_w1_data_bytes.aln#L634):**
  - **Signature:** `(bytes-scan-atom s idx)`
  - **Cap:** `pure`
  - **Description:** Scan from `idx` to the next S-expression delimiter byte using SSE2/L1-LUT.
- **[`bytes-find-byte`](../src/xa_air_rt_w1_data_bytes.aln#L465):**
  - **Signature:** `(bytes-find-byte s idx byte)`
  - **Cap:** `pure`
  - **Description:** Find next occurrence of `byte` (`0..255`) in `s` starting at `idx`, or `-1`.
- **[`bytes-find-html-special`](../src/xa_air_rt_w1_data_str.aln#L2536):**
  - **Signature:** `(bytes-find-html-special s idx)`
  - **Cap:** `pure`
  - **Description:** Index of the first HTML special byte (`"`, `&`, `'`, `<`, `>`) at or after `idx`, or `-1`; no other byte matches. Same checks as `bytes-find-byte` (a negative `idx` scans from 0). Zero-allocation SSE2/AVX2/NEON scan with a SWAR path for short ranges and `wasm32`.
- **`bytes-find-non-ascii`:**
  - **Signature:** `(bytes-find-non-ascii s idx)`
  - **Cap:** `pure`
  - **Description:** Return the first byte index at or after `idx` with the high bit set, or `len(s)` if absent. Requires `0 <= idx <= len(s)`.
- **[`bytes-byte`](../src/xa_air_rt_w1_data_bytes.aln#L29):**
  - **Signature:** `(bytes-byte n)`
  - **Cap:** `pure`
  - **Description:** Encode the low 8 bits of an exact integer as a 1-byte string.
- **[`bytes-u32`](../src/xa_air_rt_w1_data_bytes.aln#L47):**
  - **Signature:** `(bytes-u32 n)`
  - **Cap:** `pure`
  - **Description:** Encode the low 32 bits of an exact integer as a 4-byte little-endian string.
- **[`bytes-u64`](../src/xa_air_rt_w1_data_bytes.aln#L73):**
  - **Signature:** `(bytes-u64 n)`
  - **Cap:** `pure`
  - **Description:** Encode the low 64 bits of an exact integer as an 8-byte little-endian string.
- **[`bytes-u16-at`](../src/xa_air_rt_w1_data_bytes.aln#L241):**
  - **Signature:** `(bytes-u16-at s idx)`
  - **Cap:** `pure`
  - **Description:** Decode unsigned 16-bit little-endian integer at byte offset `idx` (`0 <= idx <= len - 2`).
- **[`bytes-u32-at`](../src/xa_air_rt_w1_data_bytes.aln#L129):**
  - **Signature:** `(bytes-u32-at s idx)`
  - **Cap:** `pure`
  - **Description:** Decode unsigned 32-bit little-endian integer at byte offset `idx`.
- **[`bytes-u56-at`](../src/xa_air_rt_w1_data_bytes.aln#L254):**
  - **Signature:** `(bytes-u56-at s idx)`
  - **Cap:** `pure`
  - **Description:** Decode the 7 bytes at `idx` as an unsigned little-endian integer (`0 <= idx <= len - 7`): the widest load that is always a fixnum (below `2^56`), for bit readers and 7-byte SWAR. It never reads past the last string byte.
- **[`bytes-u16be-at`](../src/xa_air_rt_w1_data_bytes.aln#L266):**
  - **Signature:** `(bytes-u16be-at s idx)`
  - **Cap:** `pure`
  - **Description:** Decode unsigned 16-bit big-endian integer at byte offset `idx`.
- **[`bytes-u32be-at`](../src/xa_air_rt_w1_data_bytes.aln#L278):**
  - **Signature:** `(bytes-u32be-at s idx)`
  - **Cap:** `pure`
  - **Description:** Decode unsigned 32-bit big-endian integer at byte offset `idx`.
- **[`bytes-u64-at`](../src/xa_air_rt_w1_data_bytes.aln#L145):**
  - **Signature:** `(bytes-u64-at s idx)`
  - **Cap:** `pure`
  - **Description:** Decode unsigned 64-bit little-endian integer at byte offset `idx` (`0 <= idx <= len - 8`): a fixnum below `2^60`, else the exact BigInt.
- **[`bytes-i64-at`](../src/xa_air_rt_w1_data_bytes.aln#L158):**
  - **Signature:** `(bytes-i64-at s idx)`
  - **Cap:** `pure`
  - **Description:** Decode signed 64-bit little-endian integer at byte offset `idx` (`0 <= idx <= len - 8`): a fixnum in `[-2^60, 2^60 - 1]`, else the exact BigInt.
- **[`bytes-concat`](../src/xa_air_rt_w1_data_bytes.aln#L89):**
  - **Signature:** `(bytes-concat xs)`
  - **Cap:** `pure`
  - **Description:** Concatenate a proper list of byte strings in one allocation (strictly raises `Expected pair` / `Expected string` on invalid input).
- **[`bytes-patch-u32`](../src/xa_air_rt_w1_data_bytes.aln#L209):**
  - **Signature:** `(bytes-patch-u32 s idx val)`
  - **Cap:** `pure`
  - **Description:** Return a new byte string with the four bytes at `idx` replaced by the low 32 bits of `val`, in little-endian order.
- **[`bytes-write-file`](../src/xa_air_rt_w1_data_bytes.aln#L1541):**
  - **Signature:** `(bytes-write-file data path mode)`
  - **Cap:** `!fs`
  - **Description:** Write raw binary string `data` to `path` with POSIX permission bits `mode` (e.g., `493` for octal `0755`).

### CRC32C, JSON/Span Scanners & Packed-Vector Byte Casts (`12`)

Pure (`--caps none`) Castagnoli CRC32C checksums, bounded JSON/span scanners, and zero-element-loop packed typed-vector byte conversions:

- **`bytes-crc32c`:**
  - **Signature:** `(bytes-crc32c src start len)`
  - **Cap:** `pure`
  - **Description:** Castagnoli CRC32C over `str` or `u8-vec` slice `[start..start+len)` via slicing-by-8 table.
- **`crc32c-str`:**
  - **Signature:** `(crc32c-str seed s off len)`
  - **Cap:** `pure`
  - **Description:** Seeded Castagnoli CRC32C over `str` slice `[off..off+len)` returning `i64`.
- **`crc32c-u8-vec`:**
  - **Signature:** `(crc32c-u8-vec seed buf off len)`
  - **Cap:** `pure`
  - **Description:** Seeded Castagnoli CRC32C over `u8-vec` slice `[off..off+len)` returning `i64`.
- **`bytes-find-byte-in`:**
  - **Signature:** `(bytes-find-byte-in s start end ch)`
  - **Cap:** `pure`
  - **Description:** Locate byte `ch` (`0..255`) inside half-open `[start..end)` (inline `< 16 B` + SSE2 peel), returning index or `-1`.
- **`bytes-find-json-special`:**
  - **Signature:** `(bytes-find-json-special s start end)`
  - **Cap:** `pure`
  - **Description:** Locate the next control byte (`< 0x20`), `"`, `\`, or non-ASCII byte inside `[start..end)`, returning index or `end`.
- **`bytes-skip-json-ws`:**
  - **Signature:** `(bytes-skip-json-ws s start end)`
  - **Cap:** `pure`
  - **Description:** Skip ASCII JSON whitespace inside `[start..end)` without reading outside the range; returns first non-whitespace offset or `end`.
- **`bytes-span-eq`:**
  - **Signature:** `(bytes-span-eq s off lit)`
  - **Cap:** `pure`
  - **Description:** Byte comparison of `s[off..off+len(lit))` against `lit` (alias of `string-eq-at`).
- **`bytes-from-tvec`:**
  - **Signature:** `(bytes-from-tvec v start cnt)`
  - **Cap:** `pure`
  - **Description:** Bulk `memcpy` from any packed typed vector slice `[start..start+cnt)` into a fresh immutable byte `str`.
- **`bytes-to-i64-vec`:**
  - **Signature:** `(bytes-to-i64-vec src boff cnt)`
  - **Cap:** `pure`
  - **Description:** Bulk `memcpy` of `cnt` little-endian `i64` lanes from `str`/`u8-vec` `src` at byte offset `boff` into a fresh `i64-vec`.
- **`bytes-to-f64-vec`:**
  - **Signature:** `(bytes-to-f64-vec src boff cnt)`
  - **Cap:** `pure`
  - **Description:** Bulk `memcpy` of `cnt` little-endian IEEE-754 `f64` lanes from `src` at byte offset `boff` into a fresh `f64-vec`.
- **`bytes-to-i32-vec`:**
  - **Signature:** `(bytes-to-i32-vec src boff cnt)`
  - **Cap:** `pure`
  - **Description:** Bulk `memcpy` of `cnt` little-endian `i32` lanes from `src` at byte offset `boff` into a fresh `i32-vec`.
- **`bytes-to-f32-vec`:**
  - **Signature:** `(bytes-to-f32-vec src boff cnt)`
  - **Cap:** `pure`
  - **Description:** Bulk `memcpy` of `cnt` little-endian IEEE-754 `f32` lanes from `src` at byte offset `boff` into a fresh `f32-vec`.

### Float Loads (`3`)

Unaligned IEEE-754 reads that return an `f64` with the exact stored bits (signed zeros, subnormals, infinities and NaN payloads; a single is widened exactly). Each requires a string and a fixnum offset with the whole value inside the string, raising `Expected string` or `Index out of bounds` like the integer loads, and never reads past the last string byte. On a string proven by its type, `-O1` and `-O2` lower them inline to two bounds compares and one load whose result stays unboxed in `f64` arithmetic and `f64-vec` stores: x86-64 `movsd`, `movss` plus `cvtss2sd`, or `mov` plus `bswap` and `movq`; AArch64 `ldr d`, `ldr s` plus `fcvt`, or `ldr x` plus `rev` and `fmov`.

- **[`bytes-f64-at`](../src/xa_air_rt_w1_data_bytes.aln#L2253):**
  - **Signature:** `(bytes-f64-at s idx)`
  - **Cap:** `pure`
  - **Description:** Read the little-endian double at `idx` (`0 <= idx <= len - 8`).
- **[`bytes-f32-at`](../src/xa_air_rt_w1_data_bytes.aln#L2265):**
  - **Signature:** `(bytes-f32-at s idx)`
  - **Cap:** `pure`
  - **Description:** Read the little-endian single at `idx` (`0 <= idx <= len - 4`), widened to `f64`.
- **[`bytes-f64be-at`](../src/xa_air_rt_w1_data_bytes.aln#L2277):**
  - **Signature:** `(bytes-f64be-at s idx)`
  - **Cap:** `pure`
  - **Description:** Read the big-endian double at `idx` (network order, as SQLite and many wire formats store it).

### ASCII Case Maps (`2`)

Word-at-a-time (8 bytes per step) ASCII case conversion. Only the 26 ASCII letters change; every other byte, including NUL and the bytes of non-ASCII UTF-8 sequences, is copied unchanged. When no byte changes (an empty string included) the argument itself is returned without allocating. A non-string raises `Expected string`.

- **[`bytes-ascii-upcase`](../src/xa_air_rt_w1_data_bytes.aln#L2333):**
  - **Signature:** `(bytes-ascii-upcase s)`
  - **Cap:** `pure`
  - **Description:** `s` with `a`..`z` mapped to `A`..`Z`.
- **[`bytes-ascii-downcase`](../src/xa_air_rt_w1_data_bytes.aln#L2339):**
  - **Signature:** `(bytes-ascii-downcase s)`
  - **Cap:** `pure`
  - **Description:** `s` with `A`..`Z` mapped to `a`..`z` (the same result as `string-downcase`).

### Range Hashes (`3`)

Upstream xxHash (v0.8) XXH32 and XXH64 of bytes `start` to `end - 1` of a string, bit for bit, without copying the range. The runtime hashes four lanes of untagged 32-bit or 64-bit words per stripe (16 or 32 bytes) with wrapping multiplies and rotates, the same portable code on x86-64 and AArch64, with no tagging or allocation inside the loop. `s` must be a string (`Expected string`), `start`, `end` and `seed` exact integers (`Expected integer`; a BigInt seed counts modulo `2^32` or `2^64`, so `-1` is the all-ones seed), and `0 <= start <= end <= (len s)` (`Index out of bounds`), checked in that order. Bytes outside the range are never read, and the sandbox charges fuel for the range length. `compress_xxh` (the LZ4 and Zstandard frame checksums) is a thin wrapper over these builtins. They are checksums, not cryptographic hashes.

- **[`bytes-xxh32`](../src/xa_air_rt_w1_data_bytes.aln#L2820):**
  - **Signature:** `(bytes-xxh32 s start end seed)`
  - **Cap:** `pure`
  - **Description:** XXH32 with `seed` modulo `2^32`: a fixnum in `[0, 2^32)`.
- **[`bytes-xxh64`](../src/xa_air_rt_w1_data_bytes.aln#L2825):**
  - **Signature:** `(bytes-xxh64 s start end seed)`
  - **Cap:** `pure`
  - **Description:** XXH64 with `seed` modulo `2^64`: the exact unsigned value in `[0, 2^64)`, a BigInt from `2^60` up.
- **[`bytes-xxh64-low`](../src/xa_air_rt_w1_data_bytes.aln#L2830):**
  - **Signature:** `(bytes-xxh64-low s start end seed)`
  - **Cap:** `pure`
  - **Description:** The low 32 bits of the XXH64 (the Zstandard content checksum): always a fixnum, never an allocation.

### Core String Builder (`strbuf-*`, `9`)

An immutable/affine byte-string builder with a `2^28`-byte cap. On a shared `strbuf`, updates preserve value semantics by allocating a fresh copy; on an affine `!strbuf`, updates append or clear in place without reallocating while capacity suffices.

- **`strbuf-new`:**
  - **Signature:** `(strbuf-new cap)`
  - **Cap:** `pure`
  - **Description:** Allocate a fresh `!strbuf` with initial byte capacity `cap` (`0 <= cap <= 268435456`).
- **`strbufp`:**
  - **Signature:** `(strbufp x)`
  - **Cap:** `pure`
  - **Description:** `t` iff `x` is a string builder.
- **`strbuf-len`:**
  - **Signature:** `(strbuf-len sb)`
  - **Cap:** `pure`
  - **Description:** Current used byte count of `sb` (not its reserved capacity).
- **`strbuf-clear!`:**
  - **Signature:** `(strbuf-clear! sb)`
  - **Cap:** `pure`
  - **Description:** Reset `sb` to length `0` (in-place on `!strbuf`, empty copy of the same capacity if shared).
- **`strbuf-push-byte!`:**
  - **Signature:** `(strbuf-push-byte! sb byte)`
  - **Cap:** `pure`
  - **Description:** Append one byte (`0..255`) to `sb` (inlined in `-O1`/`-O2` for writable `!strbuf` with spare capacity).
- **`strbuf-push-str!`:**
  - **Signature:** `(strbuf-push-str! sb s)`
  - **Cap:** `pure`
  - **Description:** Append every byte of string `s` to `sb`.
- **`strbuf-push-i64!`:**
  - **Signature:** `(strbuf-push-i64! sb x)`
  - **Cap:** `pure`
  - **Description:** Append decimal ASCII digits of fixnum `x` to `sb`.
- **`strbuf-push-slice!`:**
  - **Signature:** `(strbuf-push-slice! sb s start end)`
  - **Cap:** `pure`
  - **Description:** Append byte range `[start..end)` of string `s` to `sb` without intermediate substring allocation.
- **`strbuf-to-str`:**
  - **Signature:** `(strbuf-to-str sb)`
  - **Cap:** `pure`
  - **Description:** Materialize an immutable `str` snapshot of `sb`'s used bytes.

### String Builder Integer Appends (`4`)

A string builder (`strbuf-new`, `strbuf-to-str`) has value semantics: an append to a shared builder returns a new builder, while an affine `!strbuf` is extended in place. Each append below equals `strbuf-push-str!` of `(bytes-u64 n)` cut to its width: a BigInt contributes its low 64 bits, and a non-integer raises `Expected integer` before the builder is checked. On a writable affine builder (in the nursery or the current arena, or in old space outside arenas), `-O1` and `-O2` lower the append inline to one store and a length bump when the builder has room (8 spare bytes for `strbuf-push-u56!`, which stores a whole word; the stated width for the others). Other cases call the runtime, which still reuses a unique, writable buffer. In a loop the checks run once: a loop-carried flag skips the sandbox and ownership checks of later appends until a growth call or another safepoint ([AIR passes](AIR.md#10-passes)). The `strbuf-to-str` of a uniquely owned builder that is not read again retags the builder's storage as the string in place, with no copy and no allocation; any other builder (shared, read again later, sandboxed, frozen or foreign) is copied, and the result is the same either way.

- **`strbuf-push-u16!`:**
  - **Signature:** `(strbuf-push-u16! sb n)`
  - **Cap:** `pure`
  - **Description:** Append the low 16 bits of exact integer `n` as 2 little-endian bytes.
- **`strbuf-push-u32!`:**
  - **Signature:** `(strbuf-push-u32! sb n)`
  - **Cap:** `pure`
  - **Description:** Append the low 32 bits of `n` as 4 little-endian bytes.
- **`strbuf-push-u56!`:**
  - **Signature:** `(strbuf-push-u56! sb n)`
  - **Cap:** `pure`
  - **Description:** Append the low 56 bits of `n` as 7 little-endian bytes, the widest unsigned word a fixnum holds (Base64 and DEFLATE output words).
- **`strbuf-push-u64!`:**
  - **Signature:** `(strbuf-push-u64! sb n)`
  - **Cap:** `pure`
  - **Description:** Append the low 64 bits of `n` (two's complement) as 8 little-endian bytes.

### String Builder Float Appends (`2`)

The IEEE-754 counterparts of the integer appends, with the same value semantics and the same inline `-O1`/`-O2` store (8 or 4 bytes) into a writable affine builder with room. The value is converted first: an `f64` keeps its exact bits (signed zero, subnormals, infinities and NaN payloads), an exact integer (BigInts included) converts like `f64-vec-set` (like `f32-vec-set` for `strbuf-push-f32!`: one rounding, never through `f64`), and any other value raises `expected an f64 value, got <type>` before the builder is checked. An `f64` that is computed unboxed (from `f64` arithmetic or `bytes-f64-at`, for example) is stored without boxing it. `bytes-f64-at` and `bytes-f32-at` read the values back.

- **`strbuf-push-f64!`:**
  - **Signature:** `(strbuf-push-f64! sb x)`
  - **Cap:** `pure`
  - **Description:** Append `x` as a double: its 8 little-endian IEEE-754 bytes.
- **`strbuf-push-f32!`:**
  - **Signature:** `(strbuf-push-f32! sb x)`
  - **Cap:** `pure`
  - **Description:** Append `x` rounded to single precision (round to nearest even, like `f32-vec-set`) as 4 little-endian bytes.

The pure `strbuf-push-backref!` byte-builder operation takes `(builder distance count)`. It appends `count` bytes from `distance` bytes back, copying forward so overlap repeats the pattern. A positive distance must point into initialized data, the count must be nonnegative, and the result must fit the builder capacity limit. Shared builders retain their original value; an affine `!strbuf` can reuse its storage. The operation is not modeled by Lean extraction.

---

## 6. Cryptography (`13`)

These cryptographic primitives are implemented in Alien-S runtime IR, verified in `make test` against FIPS 180-4 and RFC 4231 test vectors, fuel-metered inside `xa-jit-sandbox`, and power Alien's authenticated TCP actor transport.

- **[`sha256`](../src/xa_air_rt_w1_data_str.aln#L970):**
  - **Signature:** `(sha256 s)`
  - **Cap:** `pure`
  - **Description:** Return the 32-byte raw SHA-256 digest of byte string `s` as an immutable string (FIPS 180-4). Available in `xa-jit-sandbox`.
- **[`hmac-sha256`](../src/xa_air_rt_w1_data_str.aln#L1205):**
  - **Signature:** `(hmac-sha256 key msg)`
  - **Cap:** `pure`
  - **Description:** Return the 32-byte raw HMAC-SHA256 digest as an immutable string; accepts keys of any length per RFC 2104 / RFC 4231. Available in `xa-jit-sandbox`.
- **[`bytes-aes128-ecb-block`](../src/xa_air_rt_w1_data_aead.aln#L597):**
  - **Signature:** `(bytes-aes128-ecb-block key block)`
  - **Cap:** `pure`
  - **Description:** Encrypt one 16-byte block under a 16-byte AES-128 key (FIPS 197), for QUIC header protection. Uses AES-NI when available, otherwise a portable arithmetic S-box without secret-indexed table lookups. Other lengths are fatal.
- **[`bytes-aes128-gcm-seal`](../src/xa_air_rt_w1_data_aead.aln#L699):**
  - **Signature:** `(bytes-aes128-gcm-seal key nonce aad pt)`
  - **Cap:** `pure`
  - **Description:** AES-128-GCM (NIST SP 800-38D) with a 16-byte key and 12-byte nonce: returns `ciphertext || tag(16)`. 8-block VAES + VPCLMULQDQ with stitched aggregated GHASH on x86-64 CPUs that have them, else 4-block pipelined AES-NI with aggregated Karatsuba PCLMULQDQ GHASH (`ALIEN_NO_HW_AEAD=2` forces the 4-block loop), 4-block AESE/AESMC with stitched `PMULL`/`PMULL2` Karatsuba GHASH on AArch64 Linux (`AT_HWCAP` AES and PMULL), bit-identical portable path elsewhere or under `ALIEN_NO_HW_AEAD=1`. Bad key/nonce lengths and `pt` over `2^36 - 32` bytes are fatal.
- **[`bytes-aes128-gcm-open`](../src/xa_air_rt_w1_data_aead.aln#L703):**
  - **Signature:** `(bytes-aes128-gcm-open key nonce aad ct-tag)`
  - **Cap:** `pure`
  - **Description:** Returns plaintext on success, or `nil` on authentication failure or short input. The x86-64 hardware leaf decrypts and hashes in one pass, compares the full tag in constant time and wipes the output before returning `nil`; the AArch64 and portable paths compare the tag before decrypting.
- **[`bytes-aes256-gcm-seal`](../src/xa_air_rt_w1_data_aead.aln#L707):**
  - **Signature:** `(bytes-aes256-gcm-seal key nonce aad pt)`
  - **Cap:** `pure`
  - **Description:** AES-256-GCM (FIPS 197 14 rounds, NIST SP 800-38D) with a 32-byte key and 12-byte nonce: returns `ciphertext || tag(16)`. Same hardware dispatch, portable fallback and limits as `bytes-aes128-gcm-seal`.
- **[`bytes-aes256-gcm-open`](../src/xa_air_rt_w1_data_aead.aln#L711):**
  - **Signature:** `(bytes-aes256-gcm-open key nonce aad ct-tag)`
  - **Cap:** `pure`
  - **Description:** AES-256-GCM open with a 32-byte key: returns the plaintext, or `nil` on authentication failure or short input, with the same one-pass hardware path and output wipe as `bytes-aes128-gcm-open`.
- **[`bytes-aes128-gcm-seal-iv`](../src/xa_air_rt_w1_data_aead.aln#L715):**
  - **Signature:** `(bytes-aes128-gcm-seal-iv key iv aad pt)`
  - **Cap:** `pure`
  - **Description:** AES-128-GCM (NIST SP 800-38D §7.1) with a 16-byte key and arbitrary-length IV (`1..2^28` bytes; 12-byte IVs take the zero-overhead fast path, other lengths derive `J0` via GHASH on the active hardware or portable path): returns `ciphertext || tag(16)`. Empty IVs, IVs over `2^28` bytes, bad key lengths, and `pt` over `2^36 - 32` bytes are fatal.
- **[`bytes-aes128-gcm-open-iv`](../src/xa_air_rt_w1_data_aead.aln#L719):**
  - **Signature:** `(bytes-aes128-gcm-open-iv key iv aad ct-tag)`
  - **Cap:** `pure`
  - **Description:** AES-128-GCM open with arbitrary-length IV (`1..2^28` bytes per NIST SP 800-38D §7.1): returns plaintext on success, or `nil` on authentication failure or short input, sharing the hardware AES-GCM leaves and constant-time tag verification / output wipe of `bytes-aes128-gcm-open`. Empty IVs, IVs over `2^28` bytes, and bad key lengths are fatal (consistent with `bytes-aes128-gcm-open`).
- **[`bytes-aes256-gcm-seal-iv`](../src/xa_air_rt_w1_data_aead.aln#L723):**
  - **Signature:** `(bytes-aes256-gcm-seal-iv key iv aad pt)`
  - **Cap:** `pure`
  - **Description:** AES-256-GCM (FIPS 197 14 rounds, NIST SP 800-38D §7.1) with a 32-byte key and arbitrary-length IV (`1..2^28` bytes): returns `ciphertext || tag(16)`. Same hardware dispatch, portable fallback, and limits as `bytes-aes128-gcm-seal-iv`.
- **[`bytes-aes256-gcm-open-iv`](../src/xa_air_rt_w1_data_aead.aln#L727):**
  - **Signature:** `(bytes-aes256-gcm-open-iv key iv aad ct-tag)`
  - **Cap:** `pure`
  - **Description:** AES-256-GCM open with a 32-byte key and arbitrary-length IV (`1..2^28` bytes per NIST SP 800-38D §7.1): returns plaintext or `nil` on authentication failure or short input; empty/oversize IVs and bad key lengths are fatal.
- **[`bytes-chacha20-poly1305-seal`](../src/xa_air_rt_w1_data_aead.aln#L760):**
  - **Signature:** `(bytes-chacha20-poly1305-seal key nonce aad pt)`
  - **Cap:** `pure`
  - **Description:** ChaCha20-Poly1305 (RFC 8439) with a 32-byte key and 12-byte nonce: returns `ciphertext || tag(16)`. On x86-64 one fused leaf runs 8-block AVX2 ChaCha20 (AVX-512VL rotates and BMI2 `mulx` when present) interleaved with radix-2^64 Poly1305; AArch64 Linux fuses 4-block NEON ChaCha20 with radix-2^64 Poly1305; `ALIEN_NO_HW_AEAD=1` selects the portable path. `pt` over `2^38 - 64` bytes (32-bit block counter exhaustion) is fatal.
- **[`bytes-chacha20-poly1305-open`](../src/xa_air_rt_w1_data_aead.aln#L793):**
  - **Signature:** `(bytes-chacha20-poly1305-open key nonce aad ct-tag)`
  - **Cap:** `pure`
  - **Description:** Returns the plaintext or `nil` on authentication failure or short input. The fused x86-64 and AArch64 Linux leaves authenticate while decrypting into a private buffer, compare the full tag before release, and wipe the buffer on mismatch. The portable path verifies before decrypting.
- **[`bytes-keccak-f1600`](../src/xa_air_rt_w1_data_aead.aln#L997):**
  - **Signature:** `(bytes-keccak-f1600 state)`
  - **Cap:** `pure`
  - **Description:** Return a Keccak-f[1600] permuted copy of a 200-byte state (25 little-endian 64-bit lanes, FIPS 202 lane order). Constant time: an x86-64 scalar leaf or AArch64 Linux SHA3 instructions (`HWCAP_SHA3`); otherwise, or with `ALIEN_NO_HW_PQC=1`, the portable permutation. Any other length is fatal.
- **[`bytes-keccak-absorb`](../src/xa_air_rt_w1_data_aead.aln#L1011):**
  - **Signature:** `(bytes-keccak-absorb msg rate ds)`
  - **Cap:** `pure`
  - **Description:** FIPS 202 sponge absorb: XOR `msg` into a zero state in `rate`-byte blocks, pad with domain byte `ds` and the closing `0x80`, permute, and return the 200-byte state, whose first `rate` bytes are the first output block (streaming SHAKE). `rate` must be a multiple of 8 in `8..192` and `ds` in `1..255`; otherwise fatal.
- **[`bytes-keccak-sponge`](../src/xa_air_rt_w1_data_aead.aln#L1030):**
  - **Signature:** `(bytes-keccak-sponge msg rate ds outlen)`
  - **Cap:** `pure`
  - **Description:** One-shot FIPS 202 sponge returning `outlen` bytes: SHA3-256 is `(bytes-keccak-sponge m 136 6 32)`, SHAKE128 is rate 168 with `ds` 31. Same parameter rules as `bytes-keccak-absorb`; `outlen` must be in `0..2^32`. Used by [`lib/crypto_sha3.aln`](../lib/crypto_sha3.aln).
- **[`bytes-keccak-f1600-4x`](../src/xa_air_rt_w1_data_aead.aln#L1180):**
  - **Signature:** `(bytes-keccak-f1600-4x states)`
  - **Cap:** `pure`
  - **Description:** Permute four independent 200-byte Keccak states at once: the 800-byte result equals four `bytes-keccak-f1600` calls on the consecutive 200-byte quarters. x86-64 with AVX2 runs a 4-lane leaf (one ymm register per lane index of all four states, frame and registers wiped); other targets, CPUs without AVX2 or `ALIEN_NO_HW_PQC=1` run four portable permutations. Any length other than 800 is fatal.
- **[`bytes-keccak-xof4x`](../src/xa_air_rt_w1_data_aead.aln#L1198):**
  - **Signature:** `(bytes-keccak-xof4x msgs rate ds outlen)`
  - **Cap:** `pure`
  - **Description:** Four FIPS 202 sponges in one pass over the four equal quarters of `msgs` (its length must be a multiple of 4): returns `4 outlen + 800` bytes, stream `j` at `[j outlen, (j + 1) outlen)` followed by the four final 200-byte sponge states, so whole-block outputs can keep squeezing. Same `rate` / `ds` rules as `bytes-keccak-absorb`, `outlen` in `0..2^30`, same 4-lane dispatch as `bytes-keccak-f1600-4x`. Used by [`crypto_sha3/shake-x4`](../lib/crypto_sha3.aln) for the ML-KEM / ML-DSA matrix, CBD, `ExpandS` and `ExpandMask` streams.
- **[`bytes-sha512`](../src/xa_air_rt_w1_data_aead.aln#L1870):**
  - **Signature:** `(bytes-sha512 s)`
  - **Cap:** `pure`
  - **Description:** Return the 64-byte FIPS 180-4 SHA-512 digest of byte string `s`. AArch64 Linux uses the ARMv8.2 `SHA512H`/`SHA512H2`/`SHA512SU0`/`SHA512SU1` leaf when `AT_HWCAP` bit 21 is set; x86-64 with BMI1/BMI2 and AVX uses a `rorx`/`andn` scalar round leaf with a 2-word AVX message schedule; elsewhere (or with `ALIEN_NO_HW_SHA=1`) a portable unrolled compressor. Data-independent control flow; used by [`lib/crypto.aln`](../lib/crypto.aln) `sha512` / `hmac-sha512` and Ed25519.
- **[`bytes-sha384`](../src/xa_air_rt_w1_data_aead.aln#L1874):**
  - **Signature:** `(bytes-sha384 s)`
  - **Cap:** `pure`
  - **Description:** Return the 48-byte FIPS 180-4 SHA-384 digest of `s` (SHA-512 compression from the SHA-384 initial value, truncated), with the same hardware dispatch as `bytes-sha512`. Used by `crypto/sha384`, `x509_crypto/sha384` and the TLS 1.3 `TLS_AES_256_GCM_SHA384` transcript hash.
- **[`bytes-blake2b`](../src/xa_air_rt_w1_data_blake2b.aln#L235):**
  - **Signature:** `(bytes-blake2b data out-len key)`
  - **Cap:** `pure`
  - **Description:** Return the `out-len`-byte RFC 7693 BLAKE2b digest (`1 <= out-len <= 64`, `0 <= len(key) <= 64`, `""` for unkeyed) via a fully unrolled constant-time 64-bit compressor with the `h` state, padded block scratch buffers, and compressor stack spill slots/registers scrubbed before return. Identical to `(bytes-blake2b-param data out-len key "" "")`. Out-of-range lengths are fatal.
- **[`bytes-blake2b-param`](../src/xa_air_rt_w1_data_blake2b.aln#L207):**
  - **Signature:** `(bytes-blake2b-param data out-len key salt personal)`
  - **Cap:** `pure`
  - **Description:** Return the `out-len`-byte RFC 7693 BLAKE2b digest with optional key (`0..64` B), salt (`0..16` B) and personalization (`0..16` B) in the Section 2.5 parameter block. Constant-time 64-bit compression with the `h` state, padded block scratch buffers, and compressor stack spill slots/registers scrubbed before return. Out-of-range lengths are fatal.
- **[`bytes-sha1`](../src/xa_air_rt_w1_data_sha1.aln#L154):**
  - **Signature:** `(bytes-sha1 data)`
  - **Cap:** `pure`
  - **Description:** Return the 20-byte FIPS 180-4 SHA-1 digest of byte string `data` via a fully unrolled constant-time 80-round 32-bit compressor with zero secret-dependent branches or loads and scratch buffers (state, message schedule, and padding blocks) zeroized before return. **Legacy/compatibility only (RFC 9155):** SHA-1 is collision-broken; use `sha256`, `bytes-sha512`, or `bytes-blake2b` for collision-resistant hashing.
- **[`bytes-hmac-sha1`](../src/xa_air_rt_w1_data_sha1.aln#L227):**
  - **Signature:** `(bytes-hmac-sha1 key msg)`
  - **Cap:** `pure`
  - **Description:** Return the 20-byte RFC 2104 / RFC 2202 HMAC-SHA1 tag over arbitrary-length `key` (hashing keys longer than 64 bytes per RFC 2104) and `msg`. Constant-time compression with ipad, opad, message-schedule, padding, and state scratch buffers zeroized before return. Provided for legacy/compatibility protocols (e.g., RFC 6238 TOTP / PBKDF2-HMAC-SHA1); prefer `hmac-sha256` or `bytes-blake2b` for new designs.
- **[`i64-vec-ntt`](../src/xa_air_rt_w1_data_aead.aln#L1540):**
  - **Signature:** `(i64-vec-ntt v mode o n)`
  - **Cap:** `pure`
  - **Description:** Transform the `n` consecutive 256-coefficient polynomials at offset `o` of i64-vec `v`: mode `0` FIPS 204 NTT, `1` FIPS 204 inverse NTT (scaled by `R`), `2` FIPS 203 NTT, `3` FIPS 203 inverse NTT (with the Montgomery factor). Bit-identical to `ntt-at` / `invntt-at` of [`crypto_mldsa_ntt`](../lib/crypto_mldsa_ntt.aln) and [`crypto_mlkem_ntt`](../lib/crypto_mlkem_ntt.aln) on in-range coefficients, constant time (public loop bounds, indices and twiddles), and every output lane is sign-extended from bit 60 so it reads back as a fixnum. Updates a uniquely owned `!i64-vec` in place and copies a shared one. A mode outside `0..3` or a range past the end is fatal. On x86-64 with AVX2 (unless `ALIEN_NO_HW_PQC=1`) each polynomial whose lanes lie in the exact-arithmetic range (`|x| < 2^30`, `2^29`, `2^15`, `2^13` for modes 0..3; every FIPS 203 / 204 operand does) runs a 4-lane leaf with the same bit-exact results; other polynomials take the scalar path. AArch64 Linux with ASIMD uses full-width two-lane Montgomery arithmetic; `ALIEN_NO_HW_PQC=1` forces portable code.
- **[`i64-vec-pqmul`](../src/xa_air_rt_w1_data_aead.aln#L1681):**
  - **Signature:** `(i64-vec-pqmul d a b spec)`
  - **Cap:** `pure`
  - **Description:** NTT-domain products of i64-vec polynomials into the polynomial `o` of `d` (copied unless `d` is uniquely owned): spec mode `0` ML-DSA `montgomery-reduce(a b)`, `1` the same added to `d` with `reduce32`, `2` ML-KEM BaseCaseMultiply summed over `k` terms (`a` term `j` at polynomial `ao + j as`, `b` term `j` at `bo + j`). `spec = mode | k << 2 | o << 5 | ao << 13 | as << 21 | bo << 29` with 8-bit polynomial indices (offsets / 256). Bit-identical to the wrapping fixnum arithmetic of [`crypto_mldsa_ntt/product-at`](../lib/crypto_mldsa_ntt.aln) and the deferred `k = 1, 3, 4` paths of [`crypto_mlkem_ntt/basemul-acc-at`](../lib/crypto_mlkem_ntt.aln), which call it; constant time with public spec and lengths. On x86-64 with AVX2 (unless `ALIEN_NO_HW_PQC=1`) operands within `|x| < 2^29` (ML-DSA) or `|x| < 2^15` (ML-KEM) run a 4-lane leaf. AArch64 Linux with ASIMD uses a two-lane full-width Montgomery leaf, unless `ALIEN_NO_HW_PQC=1`. An invalid spec or an index past a vector end is fatal.
- **[`i64-vec-ecc`](../src/xa_air_rt_w1_data_aead.aln#L2421):**
  - **Signature:** `(i64-vec-ecc st code lo hi)`
  - **Cap:** `pure`
  - **Description:** Constant-time 4x64-bit elliptic-curve field VM over `GF(2^255 - 19)` and Montgomery `GF(p256)` (`R = 2^256 mod p`). Runs instruction words `lo..(hi & 4095)-1` of the static program/table string `code` over the 4-lane 256-bit slots of `st` (updating a uniquely owned `!i64-vec` in place unless bit 12 (`4096`) is set on `hi`, which returns a fresh vector with every lane masked to `[0, 2^52)` for fixnum-safe `at` reads). On x86-64 with BMI2+ADX (unless `ALIEN_NO_HW_ECC=1`) field multiply, square, add and subtract dispatch to straight-line `mulx`/`adcx`/`adox` leaves with full GPR/flag scrub (`--ct-leaf` audited); other targets run portable 4x64-bit runtime code. Used by [`lib/crypto_field25519.aln`](../lib/crypto_field25519.aln) and [`lib/crypto_p256.aln`](../lib/crypto_p256.aln).

The eleven AEAD builtins, the five Keccak builtins, `bytes-blake2b`, `bytes-blake2b-param`, `bytes-sha1`, `bytes-hmac-sha1`, `i64-vec-ntt`, `i64-vec-pqmul` and `i64-vec-ecc` are not modeled by the proof tools (`alien-verify` and `alien-lean` reject them in verified code) and are not yet implemented by `alien-eval`, which reports them as unbound; both behaviors fail closed. The TLS 1.3 stack in `lib/acr_tls.aln` uses the AEAD builtins for record protection and `lib/acr_tls_psk.aln` for RFC 8446 session tickets.

---

## 7. Unchecked 61-Bit Fixnum & Bitwise Operations (`16`)

Fast single-instruction operations over tagged 61-bit signed fixnums (`-2^60 .. 2^60 - 1`). Arithmetic ops (`fx+`, `fx-`, `fx*`, `fxshl`) wrap modulo 61 bits without promoting to BigInt; passing a BigInt traps at runtime.

- **[`fx+`](../src/xa_air_rt_core.aln#L944):**
  - **Signature:** `(fx+ a b)`
  - **Cap:** `pure`
  - **Description:** 61-bit wrapping addition.
- **[`fx-`](../src/xa_air_rt_core.aln#L947):**
  - **Signature:** `(fx- a)` or `(fx- a b)`
  - **Cap:** `pure`
  - **Description:** 61-bit wrapping unary negation (1 arg) or subtraction (2 args).
- **[`fx*`](../src/xa_air_rt_core.aln#L950):**
  - **Signature:** `(fx* a b)`
  - **Cap:** `pure`
  - **Description:** 61-bit wrapping multiplication.
- **[`fx/`](../src/xa_air_rt_core.aln#L953):**
  - **Signature:** `(fx/ a b)`
  - **Cap:** `pure`
  - **Description:** Fixnum division (traps on zero).
- **[`fxmod`](../src/xa_air_rt_core.aln#L956):**
  - **Signature:** `(fxmod a b)`
  - **Cap:** `pure`
  - **Description:** Fixnum remainder (traps on zero).
- **[`fx<`](../src/xa_air_rt_core.aln#L959):**
  - **Signature:** `(fx< a b)`
  - **Cap:** `pure`
  - **Description:** Fixnum `<`.
- **[`fx>`](../src/xa_air_rt_core.aln#L962):**
  - **Signature:** `(fx> a b)`
  - **Cap:** `pure`
  - **Description:** Fixnum `>`.
- **[`fx<=`](../src/xa_air_rt_core.aln#L965):**
  - **Signature:** `(fx<= a b)`
  - **Cap:** `pure`
  - **Description:** Fixnum `<=`.
- **[`fx>=`](../src/xa_air_rt_core.aln#L968):**
  - **Signature:** `(fx>= a b)`
  - **Cap:** `pure`
  - **Description:** Fixnum `>=`.
- **[`fx=`](../src/xa_air_rt_core.aln#L974):**
  - **Signature:** `(fx= a b)`
  - **Cap:** `pure`
  - **Description:** Fixnum `=`.
- **[`fxand`](../src/xa_air_rt_core.aln#L977):**
  - **Signature:** `(fxand a b)`
  - **Cap:** `pure`
  - **Description:** Bitwise AND.
- **[`fxor`](../src/xa_air_rt_core.aln#L983):**
  - **Signature:** `(fxor a b)`
  - **Cap:** `pure`
  - **Description:** Bitwise OR.
- **[`fxxor`](../src/xa_air_rt_core.aln#L989):**
  - **Signature:** `(fxxor a b)`
  - **Cap:** `pure`
  - **Description:** Bitwise XOR.
- **[`fxshl`](../src/xa_air_rt_core.aln#L995):**
  - **Signature:** `(fxshl a n)`
  - **Cap:** `pure`
  - **Description:** Bitwise left shift by `n` (wraps at 61 bits).
- **[`fxshr`](../src/xa_air_rt_core.aln#L1001):**
  - **Signature:** `(fxshr a n)`
  - **Cap:** `pure`
  - **Description:** Arithmetic right shift by `n`.
- **[`fxmulhi`](../src/xa_air_rt_core.aln#L1010):**
  - **Signature:** `(fxmulhi a b)`
  - **Cap:** `pure`
  - **Description:** High half of the exact product, `floor(a * b / 2^60)` (signed; a negative product rounds toward negative infinity), so `a * b = (fxmulhi a b) * 2^60 + (fxand (fx* a b) (2^60 - 1))`. Only `(fxmulhi -2^60 -2^60)` wraps, to `-2^60`. Lowered to one `imul` (x86-64) or `smulh` (AArch64) plus two ALU ops.
- **[`i64-popcnt`](../src/xa_air_rt_core.aln#L1212):**
  - **Signature:** `(i64-popcnt x)`
  - **Cap:** `pure`
  - **Description:** 64-bit population count (`0..64`) of the two's-complement bit pattern of a fixnum or 64-bit integer in `[-2^63, 2^64 - 1]`. Lowered inline (`nogc`) to hardware `popcnt` (x86-64) or `cnt`/`addv` (AArch64).
- **[`i64-ctz`](../src/xa_air_rt_core.aln#L1220):**
  - **Signature:** `(i64-ctz x)`
  - **Cap:** `pure`
  - **Description:** 64-bit trailing zero count (`0..64`, `64` for `0`) of a fixnum or 64-bit integer in `[-2^63, 2^64 - 1]`. Lowered inline (`nogc`) to `tzcnt` (when proven nonzero) or branch-free `bsf`+`cmov` (x86-64) and `rbit`+`clz` (AArch64).
- **[`i64-clz`](../src/xa_air_rt_core.aln#L1228):**
  - **Signature:** `(i64-clz x)`
  - **Cap:** `pure`
  - **Description:** 64-bit leading zero count (`0..64`, `64` for `0`) of a fixnum or 64-bit integer in `[-2^63, 2^64 - 1]`. Lowered inline (`nogc`) to branch-free `bsr`+`cmov`+`xor 63` (x86-64) and `clz` (AArch64).

---

## 8. Pure Concurrency, Actors & TCP Nodes (`15` Builtins + `3` Forms)

See [Language Guide: Pure Concurrency & Actors](language-guide.md#pure-concurrency--actors) for task barriers, `pfold` chunk determinism, and future serialization rules, and [Verification & Security](verification-and-security.md#7-authenticated-loopback-tcp-actor-transport-node-listen--node-connect) for `ALIEN_NODE_COOKIE` TCP authentication.

### Zero-Capability Pure Concurrency

Under `--acr`, the parallel forms use the [green-actor scheduler](ACR.md#structured-parallelism-on-green-actors). Purity and the order of results do not change.

- **`par-let` ([`xa-mac-rw-par-let`](../src/xa_comp_mac_match.aln#L2200)):**
  - **Signature:** `(par-let ((x e1) (y e2) ...) body...)`
  - **Cap:** `pure`
  - **Description:** Structured fork-join with 2-level nested divide-and-conquer, `!T` unique bindings, and Lean 4 extraction.
- **[`pmap-vec`](../src/xa_air_rt_w2_par_pool.aln#L1686):**
  - **Signature:** `(pmap-vec f v)`
  - **Cap:** `pure`
  - **Description:** Chunked parallel map of pure function `f` over vector `v`.
- **[`pfold`](../src/xa_air_rt_w2_par_pool.aln#L2078):**
  - **Signature:** `(pfold f c e xs)`
  - **Cap:** `pure`
  - **Description:** Deterministic parallel map-reduce with fixed `K = clamp(n/32, 1, 4096)` chunk tree; bit-identical across cores and `alien-eval`. The result joins `e` with the combiner's result as `map-fold` joins its sides.
- **`future` ([`xa-mac-rw-future`](../src/xa_comp_mac_match.aln#L2215)):**
  - **Signature:** `(future expr)`
  - **Cap:** `pure`
  - **Description:** Start an asynchronous pure computation on the current runtime (inline fallback inside sandboxes). Statically infers `(future T)` from `expr : T`.
- **[`force`](../src/xa_air_rt_w2_par_pool.aln#L2501):**
  - **Signature:** `(force fut)`
  - **Cap:** `pure`
  - **Description:** Wait for and return the result of a `future`. Unwraps `(future T) -> T` (or gradual `future -> any`) and statically rejects non-future arguments.
- **[`futurep`](../src/xa_air_rt_w2_par_pool.aln#L2417):**
  - **Signature:** `(futurep x)`
  - **Cap:** `pure`
  - **Description:** `t` iff `x` is a `future` (tag `5`, subtag `176`; runtime guard on both targets and in `alien-eval`). Narrows `(? (future T))` to `(future T)` and `any` to `future`.

### OS-Thread Actors & Distributed TCP Nodes

Actor handles may be typed as `(pid M)` (an actor accepting messages of type `M`) or left as bare untyped `pid` (rejected as an annotation under `--strict-types`); see [Language Guide: Typed Actors (`(pid M)`)](language-guide.md#typed-actors-pid-m). A `struct`, `data`, or `type` declaration that stores callbacks can abstract over their capabilities with an effect parameter, `(struct (Router !e) (handle (fn (str) i64 !e)))`, applied as `(Router !io)` or `(Router !pure)`; see [Language Guide: Effect-Parameterized `struct`, `data` & `type`](language-guide.md#effect-parameterized-struct-data--type-e).

- **[`pmap`](../src/xa_air_rt_w2_par_pool.aln#L1580):**
  - **Signature:** `(pmap f xs)`
  - **Cap:** `!actors`
  - **Description:** Parallel map of pure function `f` over list `xs`. Stock `pmap` borrows read-only inputs (`<= 126` items, no `mmap`/`munmap`); ACR maps with green actors.
- **[`spawn`](../src/xa_air_rt_w2_par.aln#L1437):**
  - **Signature:** `(spawn fn args-list)`
  - **Cap:** `!actors`
  - **Description:** Spawn a new OS-thread (`clone`) actor with a private `2 MiB` nursery running `(apply fn args-list)`; returns its `pid`. `args-list` is checked against `fn`'s parameters as `apply` checks it, in every mode: a refined-newtype or effect-claiming parameter takes only a value of its type (an `any`, bare `list` or raw base value is a static error). Against such a parameter, every element of a mixed-type list held in a variable may fill it (the list's type records its element types, not their positions), so pass mixed-type arguments as a `(list ...)` literal. `args-list` must be a proper list (else `spawn: expected proper list, got <type>`, checked before the actor starts).
- **[`self`](../src/xa_air_rt_w2_par.aln#L1074):**
  - **Signature:** `(self)`
  - **Cap:** `!actors`
  - **Description:** Return the calling actor's own `pid`.
- **[`pidp`](../src/xa_air_rt_w2_par.aln#L1067):**
  - **Signature:** `(pidp x)`
  - **Cap:** `pure`
  - **Description:** `t` iff `x` is an actor handle (`pid` or `(pid M)`). Drives flow-sensitive narrowing on `(? (pid M))`, closed unions `(or ...)`, and `any`.
- **[`send`](../src/xa_air_rt_w2_par.aln#L1544):**
  - **Signature:** `(send p msg)`
  - **Cap:** `!actors`
  - **Description:** Non-blocking lock-free MPSC send of immutable `msg` to actor handle `p`. When `p` has type `(pid M)`, `msg` must match `M`; bare `pid` stays untyped. (Binaries `>= 4 KB` sent zero-copy via `SHARED_BIN`; closures always rejected; futures rejected for TCP pids. Under `--acr` a uniquely owned `!i64-vec` or `!f64-vec` of `>= 64 KiB` moves to a local receiver without a copy and `send` then returns an empty vector; see [ACR linear moves](ACR.md#isolation-scheduling-work-stealing-pooling-and-fault-tolerance).)
- **[`recv`](../src/xa_air_rt_w2_par.aln#L1682):**
  - **Signature:** `(recv)`
  - **Cap:** `!actors`
  - **Description:** Block (`futex`) until the next mailbox message arrives and return it.
- **[`recv-timeout`](../src/xa_air_rt_w2_par.aln#L1700):**
  - **Signature:** `(recv-timeout ms)`
  - **Cap:** `!actors`
  - **Description:** Block up to `ms` milliseconds for a message; returns `(cons 'ok msg)` on arrival or `nil` on timeout.
- **`recv-match` ([`xa-mac-expand-recv-match`](../src/xa_comp_mac_match.aln#L2039)):**
  - **Signature:** `(recv-match (pat [:when g] body...) ... ((:after ms) body...))`
  - **Cap:** `!actors`
  - **Description:** Selective Erlang-style mailbox receive with GC-rooted FIFO stash for unmatched messages, `:when` guards, and monotonic `:after` timeout.
- **[`monitor`](../src/xa_air_rt_w2_par.aln#L1785):**
  - **Signature:** `(monitor pid)`
  - **Cap:** `!actors`
  - **Description:** Monitor local actor `pid` for a `(down pid normal)` or `(down pid error)` message. A missing local PID produces `(down pid noproc)`.
- **[`make-pid`](../src/xa_air_rt_w2_par.aln#L1052):**
  - **Signature:** `(make-pid node-id actor-id)`
  - **Cap:** `!net`
  - **Description:** Construct a remote `pid` targeting `actor-id` on connected node `node-id`.
- **[`node-listen`](../src/xa_air_rt_w2_par_tcp.aln#L1862):**
  - **Signature:** `(node-listen node-id port)`
  - **Cap:** `!net`
  - **Description:** Listen for authenticated TCP actor connections on `127.0.0.1:port` (or `ALIEN_NODE_BIND`). Requires env `ALIEN_NODE_COOKIE` (16..256 bytes).
- **[`node-connect`](../src/xa_air_rt_w2_par_tcp.aln#L1944):**
  - **Signature:** `(node-connect remote-node-id host port)`
  - **Cap:** `!net`
  - **Description:** Connect to a remote actor node with mandatory mutual HMAC-SHA256 challenge-response (`ALIEN_NODE_COOKIE`).

### ACR-only networking modules

Compile with `--acr --lib-dir lib`. These are imports, not additional builtins:

- [`acr_net`](../lib/acr_net.aln): `acr-tcp-peer-addr(fd)` returns the remote IP and port of a connected ACR TCP handle as `"127.0.0.1:54321"` or `"[::1]:54321"`, or `nil` if the handle or address is unavailable. `acr-signal-arm()` opts a standalone ACR process into receiving SIGINT and SIGTERM. `acr-signal-wait(timeout-ms)` arms if needed and consumes a pending signal as `2` or `15`; zero polls, negative waits indefinitely, and a timeout or error returns `nil`. All three use `!io`; peer lookup also requires the network capability when `--caps` restricts the program.
- [`acr_ws`](../lib/acr_ws.aln): `acr-ws-serve(port, handler)` returns an optional `WsServer`; `acr-ws-port` gets the bound port (pass `0` to use an ephemeral port) and `acr-ws-stop` shuts down the server. `acr-ws-connect(host, port, path)` and `acr-ws-upgrade(fd, opts)` return an optional `WsConn`. Use `acr-ws-send-text`, `acr-ws-send-binary`, `acr-ws-send-fragment`, and `acr-ws-ping` to send. `acr-ws-recv` and `acr-ws-recv-timeout` return `nil` on EOF or timeout; otherwise inspect `wsmessage-kind`, `wsmessage-data`, and `wsmessage-code`. Call `acr-ws-close(conn, code, reason)` to close.
- [`acr_http`](../lib/acr_http.aln): `acr-https-serve` and `acr-https-serve-routes` take an Ed25519 certificate and private seed. Pass `:tls-session-tickets t` in the `acr-https-serve-opts` options to enable TLS 1.3 session tickets for HTTP/1.1. Tickets use a fresh key for each server instance and do not survive a restart. Use `acr-https-fetch-pinned` with the server's public key for one request. For keep-alive, use `acr-https-connect-pinned`, pass the updated session returned by `acr-https-session-request` to the next request, and close it with `acr-https-session-close`.
- [`acr_http_pool`](../lib/acr_http_pool.aln): `http-pool-request-pinned-ex(pool, scheme, dial, port, method, path, headers, body, opts)` is the typed variant of `http-pool-request-pinned` for `"http"` and `"https"`. It returns `(res/Result HttpPoolRespEx HttpPoolErr)` with the status, raw headers in wire order, final head byte count and body on success.
  - `HttpPoolReqOpts` sets one absolute monotonic deadline, a cumulative wire head cap (`64 B` to `1 MiB`), and a body cap (`0` means `16 MiB`, at most `1 GiB`, subject to the dial's `max-response-bytes`). Build default options with `http-pool-req-opts-default`.
  - `no-reuse` opens a fresh connection without offering or storing TLS tickets. Reuse also requires an empty HTTP remainder and no buffered TLS read-ahead. An empty local buffer cannot rule out bytes sent later by an upstream, so use `no-reuse` if the upstream cannot be trusted to sequence HTTP/1.1 responses.
  - `PoolErrReset0` reports a transport failure before any response byte. `PoolErrReset` reports a transport failure or premature EOF after the response started and is never retried. Other failures are `PoolErrInvalid`, `PoolErrTrust`, `PoolErrConnect` (plaintext dial), `PoolErrTlsOrConnect` (TLS connector, never retried), `PoolErrTimeout`, `PoolErrHeadTooLarge`, `PoolErrBodyTooLarge`, `PoolErrProtocol` (including `101 Switching Protocols`), `PoolErrBusy`, and `PoolErrClosed`.
  - The pool retains up to 256 origin keys. At capacity it evicts an origin with no in-flight requests or waiters, or returns `PoolErrBusy` if all keys are in use. Maintenance drops expired tickets and origins with no remaining state.
- [`web.client_core`](../lib/web/client_core.aln) (pure, `--caps none --strict-types` and `wasm32`) and [`web.client`](../lib/web/client.aln) (`--acr --strict-types`): resilient outbound HTTP/1.1+TLS client layered over `acr_http_pool/http-pool-request-pinned-ex`, `web.webhook_core`, `web.tls_trust` and `web.otel`. Pure exports include `CLIENT-MAX-BREAKERS`, `ClientCfg`, `client-cfg-default`, `client-cfg-validate`, `client-plan-with-loopback`, `ClientReq`, `ClientErr` (`ClientErrInvalid`, `ClientErrSsrf`, `ClientErrDns`, `ClientErrRedirect`, `ClientErrTimeout`, `ClientErrNetwork`, `ClientErrTls`, `ClientErrProtocol`, `ClientErrTooLarge`, `ClientErrCircuitOpen`, `ClientErrBusy`, `ClientErrStopped`), `ClientResult` (`ClientOk`, `ClientFail`), `client-req-validate`, `client-redirect-next`, `client-retry-next`, `client-normalize-ip`, `client-validate-ips`, `client-pick-ipv4`, `client-phys-key`, `client-traceparent-header`, `Breaker`/`Probe` (`breaker-new`, `breaker-admit`, `breaker-record`, `breaker-tick`, `breaker-outcome-of`), and the pure gate accounting transitions (`gate-state-new`, `gate-reserve`, `gate-cancel`, `gate-handoff-call`, `gate-release-dead-resv`, `gate-assign-worker`, `gate-hop-admit`, `gate-hop-done`, `gate-free`, `gate-wedge-worker`, `gate-reap-dead-wedged`, `gate-tick`). ACR shell exports: `client-start(cfg, ca)` (`!io !actors !fs-ro !try`), `client-request(c, req)` (`!io !actors !fs-ro !try`), `client-stop(c, deadline-ms)` (relative drain duration in ms, idempotent with cached first-stop outcome, `!io !actors !try`), and `client-stats(c)` (`!io !actors`), plus the env-gated test seam `client-start-with-hooks` (`ALIEN_WEB_CLIENT_ALLOW_LOOPBACK_TEST=1`).
- [`acr_cluster`](../lib/acr_cluster.aln): `cluster-start(node-id, port)` starts the local registry, `cluster-reg-pid` returns its PID for peers, and `cluster-connect(cluster, peer-node-id, host, peer-port, peer-reg-pid)` connects and synchronizes names. Use `cluster-register`, `cluster-whereis`, `cluster-unregister`, `cluster-nodes`, and `cluster-stop` to manage names and the local registry. Registry traffic uses the authenticated actor transport, not TLS. The separate `cluster-tls-listen` / `cluster-tls-connect-pinned` API uses a 32-byte Ed25519 server-key pin; pass the updated connection returned by `cluster-tls-send` to later calls, and close with `cluster-tls-close`.

Under ACR, `monitor` of a remote PID returns a reference and delivers `(:DOWN ref pid reason)`; `acr_cluster/demonitor` cancels an active remote monitor by reference. Local monitors retain the `(down pid reason)` format. See the [ACR reference](ACR.md) and the runnable [WebSocket/HTTPS](../tests/acr/t29_acr_ws_https.aln) and [distributed registry](../tests/acr/t30_acr_dist_v2.aln) fixtures.

### AlienMVC admin console modules

Compile with `--lib-dir lib` (`mvc.admin` also needs `--acr`). These are imports, not additional builtins; the user guide is [AlienMVC §12.7](ALIEN-MVC-GUIDE.md#127-wave-8-auto-generated-admin-console-mvcadmin).

- [`mvc.admin_core`](../lib/mvc/admin_core.aln) (pure, `--caps none --strict-types`, `--target wasm32`):
  - Types: `TenantScope` (`TenantOnly id`, `TenantGlobal`, `TenantNone`), `AdminTableSpec`, `AdminTable`, `AdminRegistry`, `AdminAuditEntry`, `AdminPin`, `AdminOp` (`AdmAssert`, `AdmPut`, `AdmDel`), `AdminWritePlan`, `AdminActor`, `AdminStepUp` (`StepUpNone`, `StepUpRefused`, `StepUpPins`), `AdminEdit`, `AdminMutReq`, `AdminCheck`, `AdminPlanOut`, `AdminRead` and `AdminPage`.
  - `admin-registry-validate role audit-tid specs schemas epoch-schema` returns `(res/Result AdminRegistry str)` under the §5.9 rules, and `admin-schema-mismatch want got` is `""` when a live schema matches.
  - `admin-project-row`, `admin-filter-params`, `admin-error-text`, `admin-errors-fixed`, `admin-changed-cols` and `admin-summary` cover projection, the field allowlist, fixed texts and names-only summaries.
  - `admin-plan-check`, `admin-plan-finish` and `admin-plan-write` plan the conditional write; `admin-if-match`, `admin-row-tag` and `admin-repo-err-status` give the validator rules and the exact error map.
  - `admin-list-read`, `admin-search-read`, `admin-audit-read`, `admin-page-step`, `admin-page-more-p` and `admin-page-next` compute keyset reads and bounded pages.
  - `admin-audit-schema`, `admin-audit-row` and `admin-audit-decode` define the audit table, and `mvc__admin-edit` is the typed `:edit`-only changeset step of an expansion.
- [`mvc.admin`](../lib/mvc/admin.aln) (`--acr`):
  - `defadmin` generates the console controller and its support definitions.
  - `admin-boot-check repo registry` runs the live schema check, and `admin-run-write repo plan` executes a planned batch, returning `Ok` with the new validator or `Err` with the admin status.
  - `admin-read-row`, `admin-stepup-of` (maps a `(:step-up ...)` result, refusing anything but `OpAssertNotExpired` checks), `admin-pin->precond`, `admin-op->write` and `admin-read->subop` map between the pure plan and `mvc.model`.
  - `admin-audit-migration`, `admin-audit-table-meta`, `admin-compress-routes` and `admin-epoch-schema` support boot. The route handlers behind the generated actions are `admin-index`, `admin-list`, `admin-show`, `admin-edit-form`, `admin-update`, `admin-destroy`, `admin-audit` and `admin-pre-gate`, and `admin-halt-private` makes a generated `:guard` halt `private, no-store`.

---

## 9. Live W^X JIT & Hardened Sandboxes (`4`)

All `xa-jit-*` builtins require the **`!jit`** capability and the embedded compiler (e.g., running under `--jit-aln` or a binary compiled with the JIT runtime). Inside any sandbox, `xa-jit-call`, nested `xa-jit-sandbox*`, and `xa-try` (`"xa-try is not available inside a sandbox"`) are unconditionally refused, and host-callable JIT/sandbox entry functions reject affine unique (`!T`) parameters. For Tier 1 W^X and Tier 2 `seccomp-bpf` guarantees, see [Verification & Security](verification-and-security.md#6-hardened-wx-sandboxing-tier-1--tier-2).

- **[`xa-jit-call`](../src/xa_air_rt_w2_sb_iso.aln#L1469):**
  - **Signature:** `(xa-jit-call forms fn-name args)`
  - **Cap:** `!jit`
  - **Description:** Compile S-expression `forms` in-process into strict W^X machine code and call `fn-name` with list `args`. Never pass untrusted code here; use `xa-jit-sandbox*` instead.
- **[`xa-jit-sandbox`](../src/xa_air_rt_w2_sb_iso.aln#L1954):**
  - **Signature:** `(xa-jit-sandbox forms fn-name args caps max-bytes max-steps)`
  - **Cap:** `!jit`
  - **Description:** Tier 1 in-process W^X sandbox: enforces capability list `caps` (`jit` always stripped), cumulative nursery + oldgen + `with-arena` `max-bytes`, hard `max-steps` fuel (incl. BigInt, SHA-256, `map-keys`), 16 MiB `mmap` stack, and pre/post-macro AST budgets (`<= 10,000` / `<= 20,000` nodes, `<= 64` `or`-branches).
- **[`xa-jit-sandbox-stats`](../src/xa_air_rt_w2_sb_iso.aln#L1957):**
  - **Signature:** `(xa-jit-sandbox-stats forms fn-name args caps max-bytes max-steps)`
  - **Cap:** `!jit`
  - **Description:** Same as `xa-jit-sandbox`, additionally returning execution resource telemetry (bytes allocated, steps consumed).
- **[`xa-jit-sandbox-isolated`](../src/xa_air_rt_w2_sb.aln#L918):**
  - **Signature:** `(xa-jit-sandbox-isolated forms fn-name args caps max-bytes max-steps [timeout-ms])`
  - **Cap:** `!jit`
  - **Description:** Tier 2 hardened sandbox: wraps Tier 1 inside a `fork`ed subprocess with `RLIMIT_*`, strict 35-instruction `seccomp-bpf` filter, and optional `timeout-ms` wall-clock cap.

---

## 10. Zero-Libc Linux Syscalls, File Descriptors, `io_uring`, `mmap-file` & IPC

### OS, Filesystem & Process Syscalls

- **[`sys-argv`](../src/xa_air_rt_w1_sys_gc_b.aln#L2184):**
  - **Signature:** `(sys-argv)`
  - **Cap:** `!io`
  - **Description:** Raw process `argv` vector from the Linux kernel as a list of strings.
- **[`sys-time-ns`](../src/xa_air_rt_core_str.aln#L1294):**
  - **Signature:** `(sys-time-ns)`
  - **Cap:** `!io`
  - **Description:** Current monotonic/system timestamp in nanoseconds.
- **[`sys-wall-seconds`](../src/xa_air_rt_w1_sys_gc_b.aln#L2213):**
  - **Signature:** `(sys-wall-seconds)`
  - **Cap:** `!io`
  - **Description:** Current Unix epoch wall-clock time in whole seconds (`CLOCK_REALTIME`; Linux vDSO under `--acr`, OS PAL on Darwin/Windows, WASI realtime on `wasm32-wasi`), or `-1` on error (always on hostless `wasm32-unknown-unknown`, which has no wall clock).
- **`sys-random-bytes`:**
  - **Signature:** `(sys-random-bytes n)`
  - **Cap:** `!fs-ro`
  - **Description:** Return `n` (`0 <= n <= 256`) cryptographically secure random bytes from the OS CSPRNG (`getrandom` / `arc4random_buf` / `BCryptGenRandom`), retrying short reads/`EINTR` and failing closed on errors.
- **[`sys-stat`](../src/xa_air_rt_w1_sys_io.aln#L1073):**
  - **Signature:** `(sys-stat path)`
  - **Cap:** `!fs-ro`
  - **Description:** `stat(2)` metadata for `path` (following symlinks; automatic `statx` -> `newfstatat` fallback on portable AIR), returning `(list size mtime mode is-dir)`, or `nil` if absent (`ENOENT`/`ENOTDIR`/`ENAMETOOLONG`); raises I/O error on other errnos.
- **[`sys-lstat`](../src/xa_air_rt_w1_sys_io.aln#L1104):**
  - **Signature:** `(sys-lstat path)`
  - **Cap:** `!fs-ro`
  - **Description:** `lstat(2)` metadata for `path` without following symlinks (automatic `statx` -> `newfstatat` fallback on portable AIR), returning `(list size mtime mode is-dir)`, or `nil` if absent (`ENOENT`/`ENOTDIR`/`ENAMETOOLONG`); raises I/O error on other errnos.
- **[`sys-readlink`](../src/xa_air_rt_w1_sys_io.aln#L1130):**
  - **Signature:** `(sys-readlink path)`
  - **Cap:** `!fs-ro`
  - **Description:** `readlink(2)` target string for symlink `path`, or `nil` if not a symlink or absent.
- **[`sys-getcwd`](../src/xa_air_rt_w1_sys_io.aln#L1139):**
  - **Signature:** `(sys-getcwd)`
  - **Cap:** `!fs-ro`
  - **Description:** `getcwd(2)` current working directory absolute path string.
- **[`sys-readdir`](../src/xa_air_rt_w1_sys_io.aln#L1297):**
  - **Signature:** `(sys-readdir dir)`
  - **Cap:** `!fs-ro`
  - **Description:** List of entry names in directory `dir`.
- **[`sys-mkdir`](../src/xa_air_rt_w1_sys_io.aln#L1275):**
  - **Signature:** `(sys-mkdir path)`
  - **Cap:** `!fs`
  - **Description:** Create directory `path`.
- **[`sys-rename`](../src/xa_air_rt_w1_sys_io.aln#L1285):**
  - **Signature:** `(sys-rename old new)`
  - **Cap:** `!fs`
  - **Description:** Atomically rename `old` to `new`.
- **[`sys-unlink`](../src/xa_air_rt_w1_sys_io.aln#L1292):**
  - **Signature:** `(sys-unlink path)`
  - **Cap:** `!fs`
  - **Description:** Remove file `path`.
- **[`sys-exec`](../src/xa_air_rt_w1_sys_io.aln#L268):**
  - **Signature:** `(sys-exec argv-list stdin-str)`
  - **Cap:** `!exec`
  - **Description:** Deadlock-free concurrent subprocess execution (`pipe2(O_CLOEXEC)`), where `argv-list` is a non-empty list of strings starting with the executable name/path and `stdin-str` is fed to stdin. **Path resolution**: if `argv[0]` contains `/`, it is executed verbatim; a bare name resolves **only** in `/usr/bin`, `/bin`, and `/usr/local/bin` (never CWD or `$PATH`). Failed `execve` exits `127` with a diagnostic on stderr. An `argv-list` of more than 1,048,576 entries, or whose strings total more than 16 MiB (NUL terminators included), raises before any process starts, identically in every backend; anything smaller reaches `execve`, so the kernel's own limit (`E2BIG`, exit `127`) applies.
- **[`proc-spawn`](../src/xa_air_rt_w1_sys.aln#L582):**
  - **Signature:** `(proc-spawn argv-list)`
  - **Cap:** `!exec`
  - **Description:** Spawn a child process with streaming stdin/stdout pipes (`pipe2(O_CLOEXEC)`, stderr inherited) and return a generation-pinned integer handle (64-slot table). Same bare-name resolution (`/usr/bin`, `/bin`, `/usr/local/bin`), no-embedded-NUL validation and `argv-list` limits as `sys-exec`.
- **[`proc-write`](../src/xa_air_rt_w1_sys.aln#L710):**
  - **Signature:** `(proc-write handle data)`
  - **Cap:** `!exec`
  - **Description:** Write binary-safe string `data` (all bytes, `EINTR`-safe) to the child's stdin pipe, or pass `nil` to close child stdin (sending EOF; idempotent). Returns `t`, or raises `LispError` on stale handle, closed stdin, or write error (`EPIPE`).
- **[`proc-read-line`](../src/xa_air_rt_w1_sys.aln#L759):**
  - **Signature:** `(proc-read-line handle)`
  - **Cap:** `!exec`
  - **Description:** Read one `\n`-terminated line from the child's stdout pipe (stripping `\r\n`, dynamic buffer growth up to 16 MiB, `EINTR`-safe). Returns a string, `nil` on EOF, or raises `LispError` on stale handle or >16 MiB line.
- **[`proc-wait`](../src/xa_air_rt_w1_sys.aln#L804):**
  - **Signature:** `(proc-wait handle)`
  - **Cap:** `!exec`
  - **Description:** Close the child's stdin, drain its unread stdout (with no size cap, so a child that is still writing never gets `SIGPIPE`), reap the child via `wait4(2)`, invalidate the generation-pinned handle, and return normalized exit status (`(status >> 8) & 0xFF` if exited, `128 + (status & 0x7F)` if signaled).
- **[`mmap-file`](../src/xa_air_rt_w1_sys_io.aln#L719):**
  - **Signature:** `(mmap-file path)`
  - **Cap:** `!fs-ro`
  - **Description:** GC-managed immutable snapshot of regular file `path`. Empty or `st_size == 0` files (such as `/proc/...`) fall back to reading to EOF; any other non-regular file raises `mmap-file: not a regular file`.
- **[`xa-write-elf-raw`](../src/xa_air_rt_w1_sys_io.aln#L1004):**
  - **Signature:** `(xa-write-elf-raw path bytes)`
  - **Cap:** `!fs`
  - **Description:** Write raw ELF64 binary string `bytes` to `path` with executable permissions (`0755`).

### File-Descriptor & Read-Only `mmap` I/O (`24`)

Low-level positional file-descriptor operations and generation-pinned read-only `mmap` handles for zero-copy storage engines (`db.*`, `dw.*`):

- **`fd-open`:**
  - **Signature:** `(fd-open path flags mode)`
  - **Cap:** `!fs`
  - **Description:** Open file at `path` with portable flags and mode; returns fd `>= 0` or `-errno`.
- **`fd-close`:**
  - **Signature:** `(fd-close fd)`
  - **Cap:** `!fs`
  - **Description:** Close open file descriptor `fd`; returns `0` or `-errno`.
- **`fd-size`:**
  - **Signature:** `(fd-size fd)`
  - **Cap:** `!fs-ro`
  - **Description:** Query `st_size` of open `fd` via `fstat(2)`; returns byte length or `-errno`.
- **`fd-pread`:**
  - **Signature:** `(fd-pread fd len off)`
  - **Cap:** `!fs-ro`
  - **Description:** Positional read of up to `len` bytes at `off` into an immutable `str`.
- **`fd-pread-u8`:**
  - **Signature:** `(fd-pread-u8 fd len off)`
  - **Cap:** `!fs-ro`
  - **Description:** Positional read of up to `len` bytes at `off` into a fresh `u8-vec`.
- **`fd-pwrite`:**
  - **Signature:** `(fd-pwrite fd data off)`
  - **Cap:** `!fs`
  - **Description:** Positional write of `str` `data` at offset `off`; returns bytes written or `-errno`.
- **`fd-pwrite-u8`:**
  - **Signature:** `(fd-pwrite-u8 fd buf boff blen foff)`
  - **Cap:** `!fs`
  - **Description:** Positional write of `blen` bytes from `u8-vec` `buf` at `boff` to file offset `foff`; returns bytes written or `-errno`.
- **`fd-pwrite-u8-slice`:**
  - **Signature:** `(fd-pwrite-u8-slice fd buf boff blen foff)`
  - **Cap:** `!fs`
  - **Description:** Alias of `fd-pwrite-u8` for explicit slice writes.
- **`fd-write-append`:**
  - **Signature:** `(fd-write-append fd data)`
  - **Cap:** `!fs`
  - **Description:** Append `str` `data` via `write(2)` on an `O_APPEND` fd; returns bytes written or `-errno`.
- **`fd-fdatasync`:**
  - **Signature:** `(fd-fdatasync fd)`
  - **Cap:** `!fs`
  - **Description:** Flush data via `fdatasync(2)` with `EINTR` retry; returns `0` or `-errno`.
- **`fd-fsync-dir`:**
  - **Signature:** `(fd-fsync-dir path)`
  - **Cap:** `!fs`
  - **Description:** Open directory (`O_RDONLY|O_DIRECTORY|O_CLOEXEC`), `fsync(2)`, and close; returns `0` or `-errno`.
- **`fd-ftruncate`:**
  - **Signature:** `(fd-ftruncate fd size)`
  - **Cap:** `!fs`
  - **Description:** Truncate or extend open `fd` to `size` bytes via `ftruncate(2)`; returns `0` or `-errno`.
- **`fd-fallocate`:**
  - **Signature:** `(fd-fallocate fd off len)`
  - **Cap:** `!fs`
  - **Description:** Reserve range `[off..off+len)` via `fallocate(2)` (mode `0`, extending file size); returns `0` or `-errno`.
- **`fd-fallocate-keep-size`:**
  - **Signature:** `(fd-fallocate-keep-size fd off len)`
  - **Cap:** `!fs`
  - **Description:** Reserve blocks via `fallocate(2)` with `FALLOC_FL_KEEP_SIZE` without moving EOF; returns `0` or `-errno`.
- **`fd-flock`:**
  - **Signature:** `(fd-flock fd op)`
  - **Cap:** `!fs`
  - **Description:** Advisory file lock (`1=LOCK_SH`, `2=LOCK_EX`, `4=LOCK_NB`, `8=LOCK_UN`); returns `0` or `-errno`.
- **`fd-mmap-ro`:**
  - **Signature:** `(fd-mmap-ro fd len off)`
  - **Cap:** `!fs-ro`
  - **Description:** `fstat`-guarded read-only `mmap` returning an opaque generation-tagged handle `(gen<<8|slot)` or `-errno`.
- **`fd-munmap`:**
  - **Signature:** `(fd-munmap handle)`
  - **Cap:** `!fs-ro`
  - **Description:** Validate handle (requiring 0 active readers), bump generation, and `munmap`; returns `0` or `-errno`.
- **`fd-mmap-len`:**
  - **Signature:** `(fd-mmap-len handle)`
  - **Cap:** `!fs-ro`
  - **Description:** Return mapped byte length of `handle`, or `-EINVAL`.
- **`fd-mmap-read-u8`:**
  - **Signature:** `(fd-mmap-read-u8 handle off len)`
  - **Cap:** `!fs-ro`
  - **Description:** Bounds-checked copy of `[off..off+len)` from mapped region into a fresh `u8-vec`.
- **`fd-mmap-read-i64`:**
  - **Signature:** `(fd-mmap-read-i64 handle boff)`
  - **Cap:** `!fs-ro`
  - **Description:** Bounds-checked 8-byte little-endian `i64` load at `boff` returning exact `int`.
- **`fd-mmap-read-i64-vec`:**
  - **Signature:** `(fd-mmap-read-i64-vec handle boff cnt)`
  - **Cap:** `!fs-ro`
  - **Description:** Bulk copy `cnt` little-endian `i64`s from mapped region at `boff` into a fresh `i64-vec`.
- **`fd-mmap-read-i32-vec`:**
  - **Signature:** `(fd-mmap-read-i32-vec handle boff cnt)`
  - **Cap:** `!fs-ro`
  - **Description:** Bulk copy `cnt` little-endian `i32`s from mapped region at `boff` into a fresh `i32-vec`.
- **`fd-mmap-read-f64-vec`:**
  - **Signature:** `(fd-mmap-read-f64-vec handle boff cnt)`
  - **Cap:** `!fs-ro`
  - **Description:** Bulk copy `cnt` IEEE-754 `f64`s from mapped region at `boff` into a fresh `f64-vec`.
- **`fd-mmap-read-f32-vec`:**
  - **Signature:** `(fd-mmap-read-f32-vec handle boff cnt)`
  - **Cap:** `!fs-ro`
  - **Description:** Bulk copy `cnt` IEEE-754 `f32`s from mapped region at `boff` into a fresh `f32-vec`.

### Raw `io_uring`, `sys-fd-*` & POSIX SHM Rings (`15`)

Batch Linux `io_uring` storage submission, direct raw-fd byte/pointer I/O, and cross-process POSIX shared-memory SPSC rings:

- **`uring-probe`:**
  - **Signature:** `(uring-probe)`
  - **Cap:** `!fs-ro`
  - **Description:** Test Linux `io_uring` availability via `io_uring_setup` and close.
- **`uring-open`:**
  - **Signature:** `(uring-open entries)`
  - **Cap:** `!fs-ro`
  - **Description:** Open a persistent mapped `io_uring` ring handle with `entries` submission slots.
- **`uring-close`:**
  - **Signature:** `(uring-close handle)`
  - **Cap:** `!fs-ro`
  - **Description:** Drain active operations, unmap, and close a persistent `io_uring` ring handle.
- **`uring-ring-pread-u8`:**
  - **Signature:** `(uring-ring-pread-u8 rh fd lens offs)`
  - **Cap:** `!fs-ro`
  - **Description:** Submit batch positional reads on persistent ring handle `rh`, returning a vector of `u8-vec`s.
- **`uring-ring-pwrite-sync`:**
  - **Signature:** `(uring-ring-pwrite-sync rh fd bufs offs sync)`
  - **Cap:** `!fs`
  - **Description:** Submit batch positional writes (with optional sync flag) on persistent ring handle `rh`.
- **`uring-batch-pread-u8`:**
  - **Signature:** `(uring-batch-pread-u8 fd lens offs)`
  - **Cap:** `!fs-ro`
  - **Description:** One-shot GC-safe batch `pread` via `io_uring` (with `pread64` fallback).
- **`uring-batch-pwrite-sync`:**
  - **Signature:** `(uring-batch-pwrite-sync fd bufs offs sync)`
  - **Cap:** `!fs`
  - **Description:** One-shot batch `pwrite` + optional sync via `io_uring` (with `pwrite64` fallback).
- **`sys-fd-read-bytes`:**
  - **Signature:** `(sys-fd-read-bytes fd max-n)`
  - **Cap:** `!io !fs-ro`
  - **Description:** Read up to `max-n` bytes from raw `fd` into a fresh `u8-vec` (`0`-length on EOF; Tier-1 requires `!io` for fds `0..2`, `!io !fs-ro` for inherited fds).
- **`sys-fd-write-bytes`:**
  - **Signature:** `(sys-fd-write-bytes fd buf off len)`
  - **Cap:** `!io !fs`
  - **Description:** Write `u8-vec` or `str` slice `buf[off..off+len)` to raw `fd`, looping on short writes/`EINTR`.
- **`sys-fd-read-ptr`:**
  - **Signature:** `(sys-fd-read-ptr fd ptr n)`
  - **Cap:** `!io !ffi`
  - **Description:** Single PAL `read(2)` retrying `EINTR` into foreign pointer `ptr`; returns bytes read, `0` on EOF, or `-errno`.
- **`sys-fd-read-exact-ptr`:**
  - **Signature:** `(sys-fd-read-exact-ptr fd ptr n)`
  - **Cap:** `!io !ffi`
  - **Description:** Loop PAL `read(2)` retrying `EINTR` until `n` bytes read; returns `n`, `0` on clean EOF, `-1` on truncated EOF, or `-errno`.
- **`sys-fd-write-ptr`:**
  - **Signature:** `(sys-fd-write-ptr fd ptr n)`
  - **Cap:** `!io !ffi`
  - **Description:** Loop PAL `write(2)` retrying `EINTR` until all `n` bytes written from foreign pointer `ptr`; returns `n` or `-errno`.
- **`shm-ring-attach`:**
  - **Signature:** `(shm-ring-attach path)`
  - **Cap:** `!net`
  - **Description:** Attach to a quiescent POSIX SHM SPSC ring at `path`; returns a generation-tagged handle or `nil` (Linux).
- **`shm-ring-call`:**
  - **Signature:** `(shm-ring-call handle req timeout-ms)`
  - **Cap:** `!net`
  - **Description:** Send `req` over an attached SHM ring with millisecond timeout and return the response string or `nil` (offloaded to dirty I/O under `--acr`).
- **`shm-ring-close`:**
  - **Signature:** `(shm-ring-close handle)`
  - **Cap:** `!net`
  - **Description:** Detach, unmap, and close an SHM ring handle; returns `t` or `nil`.

### Generation-Pinned `AF_UNIX` Domain Sockets (`8`)

Used by the zero-libc warm compile daemon (`--daemon-start` / `--fast` / `--eval-fast`). Socket handles carry generation tags to prevent stale-FD reuse bugs.

- **[`unix-listen`](../src/xa_air_rt_w1_sys_io.aln#L1541):**
  - **Signature:** `(unix-listen sock-path)`
  - **Cap:** `!net`
  - **Description:** Bind and listen on an `AF_UNIX` stream socket at `sock-path`.
- **[`unix-accept`](../src/xa_air_rt_w1_sys_io.aln#L1611):**
  - **Signature:** `(unix-accept listener-fd)`
  - **Cap:** `!net`
  - **Description:** Accept an incoming connection on `listener-fd`.
- **[`unix-connect`](../src/xa_air_rt_w1_sys_io.aln#L1589):**
  - **Signature:** `(unix-connect sock-path)`
  - **Cap:** `!net`
  - **Description:** Connect to an `AF_UNIX` stream socket at `sock-path`.
- **[`unix-read-line`](../src/xa_air_rt_w1_sys_io.aln#L1772):**
  - **Signature:** `(unix-read-line fd)`
  - **Cap:** `!net`
  - **Description:** Read one newline-delimited line from `fd`.
- **[`unix-read-line-bounded`](../src/xa_air_rt_w1_sys_io.aln#L1774):**
  - **Signature:** `(unix-read-line-bounded fd max-bytes timeout-ms)`
  - **Cap:** `!net`
  - **Description:** Read a line from `fd` with hard byte and millisecond timeout bounds.
- **[`unix-write`](../src/xa_air_rt_w1_sys_io.aln#L1785):**
  - **Signature:** `(unix-write fd data)`
  - **Cap:** `!net`
  - **Description:** Write string `data` to `fd`.
- **[`unix-write-bounded`](../src/xa_air_rt_w1_sys_io.aln#L1811):**
  - **Signature:** `(unix-write-bounded fd data timeout-ms)`
  - **Cap:** `!net`
  - **Description:** Write string `data` to `fd` bounded by `timeout-ms`.
- **[`unix-close`](../src/xa_air_rt_w1_sys_io.aln#L1860):**
  - **Signature:** `(unix-close fd)`
  - **Cap:** `!net`
  - **Description:** Close socket handle `fd` and invalidate its generation tag.

---

## 11. Standard Pure Macro Library ([`lib/macros.aln`](../lib/macros.aln), `15` Macros)

[`lib/macros.aln`](../lib/macros.aln) provides 15 pure, hygienic control-flow, threading, error-propagation, and monadic-composition macros (demonstrated end-to-end in [`examples/macros_demo.aln`](../examples/macros_demo.aln)).

```lisp
(import macros)          ; unqualified: when, unless, if-let, when-let, ->, doto, let-result, do-with, ...
(import macros :as m)    ; qualified:   (m/when ...), (m/-> ...), (m/do-with ...), etc.
```

Compile with `--lib-dir lib`:

```bash
build/alien --lib-dir lib --file examples/macros_demo.aln --run demo
```

- **[`when`](../lib/macros.aln#L278):**
  - **Syntax:** `(when cond body...)`
  - **Semantics:** If `cond` is non-`nil`, evaluates `body...` in a `progn` and returns the last value; otherwise returns `nil`.
- **[`unless`](../lib/macros.aln#L282):**
  - **Syntax:** `(unless cond body...)`
  - **Semantics:** If `cond` is `nil`, evaluates `body...` in a `progn`; otherwise returns `nil`.
- **[`if-let`](../lib/macros.aln#L287):**
  - **Syntax:** `(if-let (var expr) then [else])`
  - **Semantics:** Evaluates `expr` once; if non-`nil`, binds `var` and evaluates `then`, otherwise evaluates `else` (or `nil`).
- **[`when-let`](../lib/macros.aln#L298):**
  - **Syntax:** `(when-let (var expr) body...)`
  - **Semantics:** Evaluates `expr` once; if non-`nil`, binds `var` and evaluates `body...`, otherwise returns `nil`.
- **[`->`](../lib/macros.aln#L305):**
  - **Syntax:** `(-> x step1 step2 ...)`
  - **Semantics:** Thread-first pipeline: inserts the running value as the **first** argument of each step (`step` may be a symbol `f` -> `(f acc)` or a call `(f a ...)` -> `(f acc a ...)`).
- **[`doto`](../lib/macros.aln#L309):**
  - **Syntax:** `(doto expr step1 step2 ...)`
  - **Semantics:** Evaluates `expr` once, threads its value as the first argument through each step for side effects/checks, and returns the original value of `expr`.
- **[`let-ok`](../lib/macros.aln#L317):**
  - **Syntax:** `(let-ok ((v1 e1) (v2 e2) ...) body...)`
  - **Semantics:** Short-circuiting result-unwrapping `let*`: accepts `(cons 'ok val)`, `(cons t val)`, or `(vec 'ok val)` and binds `val`; immediately returns `(cons 'err ...)`, `(cons nil ...)`, or `(vec 'err ...)` on error; raises an error on any other shape.
- **[`cond-let`](../lib/macros.aln#L324):**
  - **Syntax:** `(cond-let (var expr body...) ... (else body...))`
  - **Semantics:** Tries clauses in order; the first clause whose `expr` is non-`nil` binds `var` and evaluates `body...` (or returns the value if `body...` is empty). Optional `(else ...)` must be last.
- **[`some->`](../lib/macros.aln#L328):**
  - **Syntax:** `(some-> x step1 step2 ...)`
  - **Semantics:** Nil-short-circuiting thread-first pipeline: stops and returns `nil` as soon as `x` or any step evaluates to `nil`.
- **[`as->`](../lib/macros.aln#L334):**
  - **Syntax:** `(as-> expr name form1 form2 ...)`
  - **Semantics:** Binds `name` to `expr`, then sequentially rebinds `name` to each `form` (allowing `name` in any argument position) and returns the final value.
- **[`cond->`](../lib/macros.aln#L346):**
  - **Syntax:** `(cond-> expr test1 step1 test2 step2 ...)`
  - **Semantics:** Evaluates `expr` once, then for each `test`/`step` pair threads the running value first into `step` only if `test` is non-`nil`. Requires an even number of test/step arguments.
- **[`and-let*`](../lib/macros.aln#L363):**
  - **Syntax:** `(and-let* ((v1 e1) (v2 e2) ...) body...)`
  - **Semantics:** SRFI-2 short-circuiting sequential `let*`: evaluates each binding left to right and returns `nil` immediately if any is `nil`. If all are truthy: evaluates `body...` if non-empty, returns the last bound value if `body` is empty, or returns `t` if both bindings and body are empty.
- **[`let-result`](../lib/macros.aln#L373):**
  - **Syntax:** `(let-result [(OkCtor ErrCtor)] ((v1 e1) ...) body...)`
  - **Semantics:** Hygienic short-circuiting sequential binder over `Result` ADTs. Defaults to `result/Ok` and `result/Err` (from [`lib/result.aln`](../lib/result.aln)), or accepts an explicit leading `(OkCtor ErrCtor)` pair for custom/module-local `Result` types. Short-circuits and returns the matched `Err` value directly without re-invoking `ErrCtor`; requires a non-empty `body`.
- **[`let-some`](../lib/macros.aln#L379):**
  - **Syntax:** `(let-some [(SomeCtor NoneCtor)] ((v1 e1) ...) body...)`
  - **Semantics:** Hygienic short-circuiting sequential binder over `Option` ADTs. Defaults to `result/Some` and `result/None` (from [`lib/result.aln`](../lib/result.aln)), or accepts an explicit leading `(SomeCtor NoneCtor)` pair for custom/module-local `Option` types. Short-circuits and returns the matched `None` value directly without re-invoking `NoneCtor`; requires a non-empty `body`.
- **[`do-with`](../lib/macros.aln#L385):**
  - **Syntax:** `(do-with bind-fn ((v1 e1) ...) body...)`
  - **Semantics:** Haskell-style generic `do`-notation over any binary `bind-fn` (`option-and-then`, `result-and-then`, custom monads). Right-folds bindings into `(bind-fn e (lambda (v) ...))`, maps `_` discards to fresh gensyms, calls unshadowed symbol `bind-fn` directly, and hoists non-symbol or shadowed `bind-fn` expressions into a single-evaluation temp (including on empty bindings). Requires a non-empty `body`.

`let-result` and `let-some` treat `_` as an ordinary lexical binding, just like `let`. In `do-with`, `_` instead discards the payload. For macros with a binding name (such as `if-let`), avoid names already imported unqualified: module resolution runs before macro expansion and can qualify those names. Use `(import result :as r)` or a different local name.

---

## 12. Standard Option & Result Libraries ([`lib/result.aln`](../lib/result.aln), [`lib/result_io.aln`](../lib/result_io.aln))

Standard typed error-handling modules imported with `--lib-dir lib`. Effectful wrappers are split into [`lib/result_io.aln`](../lib/result_io.aln). Pure [`result`](../lib/result.aln) imports work under `--caps none`; for `--sandbox` and `--safe-jit`, amalgamate the module source with the program first. `result` still has gradual parsing helpers, so neither it nor `result_io`, which imports it, passes `--strict-types`.

```lisp
(import result)             ; pure: Option, None, Some, Result, Ok, Err, combinators, *-get-opt, from-try, parse-lisp-result
(import result_io)          ; effectful: try-result, try-read-file, try-mmap-file, try-write-file, try-sys-exec
```

### `result` ([`lib/result.aln`](../lib/result.aln): Pure, `--caps none`)

**Algebraic Data Types & Generated Operations (`14` exports)**:

- [`(data (Option a) (None) (Some (val a)))`](../lib/result.aln#L19): exports `Option`, `None`, `Some`, `option-p`, `none-p`, `some-p`, `some-val`.
- [`(data (Result ok err) (Ok (val ok)) (Err (err err)))`](../lib/result.aln#L22): exports `Result`, `Ok`, `Err`, `result-p`, `ok-p`, `err-p`, `ok-val`, `err-err`.

**Combinators, Safe Container Lookups & Pure Wrappers (`17` exports)**:

All 15 generic combinators and container lookups declare explicit function-level type parameters. The 6 higher-order combinators (`option-map`, `option-and-then`, `result-map`, `result-map-err`, `result-and-then`, `result-or-else`) are **effect-polymorphic** over `!e`: passing a pure callback instantiates `!e` to `()` (passing `--caps none`), while passing an effectful callback (e.g., `!io`) propagates its capabilities statically to the caller without needing `!dyn`.

- **[`option-unwrap-or`](../lib/result.aln#L27):**
  - **Signature:** `(def (option-unwrap-or a) ((o (Option a)) (default a)) -> a)`
  - **Cap:** `pure`
  - **Description:** Return the `Some` payload or `default` on `None`.
- **[`option-map`](../lib/result.aln#L33):**
  - **Signature:** `(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) !e)`
  - **Cap:** `!e` *(pure when `f` is pure)*
  - **Description:** Apply unary `f` to a `Some` payload; preserve `None`.
- **[`option-and-then`](../lib/result.aln#L39):**
  - **Signature:** `(def (option-and-then a b !e) ((o (Option a)) (f (fn (a) (Option b) !e))) -> (Option b) !e)`
  - **Cap:** `!e` *(pure when `f` is pure)*
  - **Description:** Chain an `Option`-returning step over `Some`; short-circuit on `None`.
- **[`option-or`](../lib/result.aln#L45):**
  - **Signature:** `(def (option-or a) ((o (Option a)) (alt (Option a))) -> (Option a))`
  - **Cap:** `pure`
  - **Description:** Return `o` if `Some`, otherwise `alt`.
- **[`result-unwrap-or`](../lib/result.aln#L53):**
  - **Signature:** `(def (result-unwrap-or ok err) ((r (Result ok err)) (default ok)) -> ok)`
  - **Cap:** `pure`
  - **Description:** Return the `Ok` payload or `default` on `Err`.
- **[`result-map`](../lib/result.aln#L59):**
  - **Signature:** `(def (result-map ok ok2 err !e) ((r (Result ok err)) (f (fn (ok) ok2 !e))) -> (Result ok2 err) !e)`
  - **Cap:** `!e` *(pure when `f` is pure)*
  - **Description:** Apply unary `f` to an `Ok` payload; re-wrap `Err` unchanged.
- **[`result-map-err`](../lib/result.aln#L65):**
  - **Signature:** `(def (result-map-err ok err err2 !e) ((r (Result ok err)) (f (fn (err) err2 !e))) -> (Result ok err2) !e)`
  - **Cap:** `!e` *(pure when `f` is pure)*
  - **Description:** Apply unary `f` to an `Err` payload; re-wrap `Ok` unchanged.
- **[`result-and-then`](../lib/result.aln#L71):**
  - **Signature:** `(def (result-and-then ok ok2 err !e) ((r (Result ok err)) (f (fn (ok) (Result ok2 err) !e))) -> (Result ok2 err) !e)`
  - **Cap:** `!e` *(pure when `f` is pure)*
  - **Description:** Chain a `Result`-returning step over `Ok`; short-circuit and re-wrap `Err`.
- **[`result-or-else`](../lib/result.aln#L77):**
  - **Signature:** `(def (result-or-else ok err err2 !e) ((r (Result ok err)) (f (fn (err) (Result ok err2) !e))) -> (Result ok err2) !e)`
  - **Cap:** `!e` *(pure when `f` is pure)*
  - **Description:** Call `f` on `Err` and return its `Result` directly. Preserve the payload of any `Ok`, including `nil`, without calling `f`.
- **[`result-to-option`](../lib/result.aln#L83):**
  - **Signature:** `(def (result-to-option ok err) ((r (Result ok err))) -> (Option ok))`
  - **Cap:** `pure`
  - **Description:** Convert `(Ok v)` to `(Some v)` and `(Err _)` to `(None)`.
- **[`option-to-result`](../lib/result.aln#L89):**
  - **Signature:** `(def (option-to-result a err) ((o (Option a)) (e err)) -> (Result a err))`
  - **Cap:** `pure`
  - **Description:** Convert `(Some v)` to `(Ok v)` and `(None)` to `(Err e)`.
- **[`map-get-opt`](../lib/result.aln#L98):**
  - **Signature:** `(def (map-get-opt k v) ((m (map k v)) (key k)) -> (Option v))`
  - **Cap:** `pure`
  - **Description:** Safe map lookup returning `(Some val)` when `(map-has m key)` (even if `val` is `nil`), else `(None)`.
- **[`vec-get-opt`](../lib/result.aln#L105):**
  - **Signature:** `(def (vec-get-opt a index) ((v (vec a)) (i index)) -> (Option a))`
  - **Cap:** `pure`
  - **Description:** Safe flat-vector lookup supporting negative and BigInt indices; returns `(None)` out of bounds, errors on non-integer index.
- **[`pvec-get-opt`](../lib/result.aln#L117):**
  - **Signature:** `(def (pvec-get-opt a index) ((pv (pvec a)) (i index)) -> (Option a))`
  - **Cap:** `pure`
  - **Description:** Safe `pvec` lookup supporting negative and BigInt indices; returns `(None)` out of bounds, errors on non-`pvec` or non-integer index.
- **[`list-head-opt`](../lib/result.aln#L128):**
  - **Signature:** `(def (list-head-opt a) ((xs (list a))) -> (Option a))`
  - **Cap:** `pure`
  - **Description:** Returns `(Some (car xs))` on pairs (preserving `nil` car), `(None)` on `nil`, errors on non-lists.
- **[`from-try`](../lib/result.aln#L138):**
  - **Signature:** `(from-try r) -> (Result any str)`
  - **Cap:** `pure`
  - **Description:** Adapt a runtime `#(ok v)` / `#(err msg)` try-vector into `Result` (formats non-string error payloads via `format-sexp`; returns `(Err "from-try: invalid try result")` on malformed input).
- **[`parse-lisp-result`](../lib/result.aln#L151):**
  - **Signature:** `(parse-lisp-result (src str)) -> (Result any str)`
  - **Cap:** `pure`
  - **Description:** Pure S-expression parser returning `(Ok forms)` or `(Err msg)` via `(from-try (try-parse-lisp src))` without requiring `!try`.

### `result_io` ([`lib/result_io.aln`](../lib/result_io.aln): Effectful `!try` / `!fs` / `!exec` Macros)

`try-result` is a function, so importing this module requires `--caps try` (or a superset), even if you do not call it. Direct calls propagate the thunk's capabilities without `!dyn`. Binding `try-result` itself as a function value currently requires `!dyn`, even with a typed binding. The four I/O wrappers are macros: importing them does not add their filesystem or execution capabilities, which are checked where each macro expands.

- **[`try-result`](../lib/result_io.aln#L18):**
  - **Syntax / Static Types:** `((fn () a !e)) -> (Result a str)`
  - **Cap (at call site):** `!try` + `!e`
  - **Description:** Invoke a zero-argument thunk and wrap its value or error; propagate its capabilities without `!dyn`.
- **[`try-read-file`](../lib/result_io.aln#L23) *(macro)*:**
  - **Syntax / Static Types:** `(try-read-file path)` (`str -> (Result str str)`)
  - **Cap (at call site):** `!fs-ro !try`
  - **Description:** Read file contents into `(Ok text)` or `(Err msg)` on I/O failure.
- **[`try-mmap-file`](../lib/result_io.aln#L29) *(macro)*:**
  - **Syntax / Static Types:** `(try-mmap-file path)` (`str -> (Result str str)`)
  - **Cap (at call site):** `!fs-ro !try`
  - **Description:** Read a GC-managed `mmap-file` snapshot into `(Ok text)` or `(Err msg)` on failure.
- **[`try-write-file`](../lib/result_io.aln#L35) *(macro)*:**
  - **Syntax / Static Types:** `(try-write-file path data)` (`str str -> (Result bool str)`)
  - **Cap (at call site):** `!fs-rw !try`
  - **Description:** Write string `data` to `path`, returning `(Ok t)` or `(Err msg)` on I/O failure.
- **[`try-sys-exec`](../lib/result_io.aln#L43) *(macro)*:**
  - **Syntax / Static Types:** `(try-sys-exec argv stdin-str)` (`(list str) str -> (Result list str)`)
  - **Cap (at call site):** `!exec !try`
  - **Description:** Return `(Ok (exit-code stdout stderr))`, including nonzero exits and failed `execve` (127). Return `(Err msg)` only if `sys-exec` raises.

---

## 13. Opt-in Package Tier ([`lib/`](../lib/README.md))

The [`lib/`](../lib/README.md) opt-in package tier contains **390+ top-level `.aln` modules** plus 5 full-stack subdirectories (`db.*`, `dw.*`, `web.*`, `touch.*`, `ml.*`). See **[`lib/README.md`](../lib/README.md)** for the single canonical catalog of all packages and **[`lib/SCRIPTING.md`](../lib/SCRIPTING.md)** for the scripting and `build/alien-run` guide.

**Overview by domain** (all opt-in via `--lib-dir lib`):
- **Data, text, parsing & formats**: JSON (`json`, `sjson`), JSONL (`jsonl`), JSON-RPC 2.0 (`jsonrpc`), SSE (`sse`), PEG, regex, SQL, GraphQL, Markdown, YAML, TOML, XML, CSV, Unicode, BPE, Rope.
- **Wire protocols & RPC**: HTTP/2, HPACK, WebSocket, Protobuf, CBOR, MessagePack, FlatBuffers, Thrift.
- **Compression & archives**: Brotli (`brotli`, `brotli_huff`, `brotli_dict`, `brotli_xform`), resumable streaming DEFLATE (`inflate_stream`), bzip2, LZMA/XZ, Zstandard, LZ4, DEFLATE/zlib/gzip, TAR/ZIP.
- **Audio, images, documents & 2D physics**: WAV, FLAC, PNG/BMP/JPEG/SVG/TrueType rasterizer, PDF, Excel OOXML (XLSX), 2D physics & GJK, geometry & R-tree.
- **Search, time-series & sketches**: BM25, HNSW, FST/FM-index automata, TSDB/PromQL, HyperLogLog/CMS/DDSketch.
- **Scientific computing, optimization & classical ML**: Kalman filters, timeseries, FFT, statistics, dense/sparse linear algebra, ODE/interpolation/quadrature, L-BFGS/CG/Nelder-Mead/LP simplex, MILP, SAT, flow/min-cost-flow, Hungarian assignment, GBDT/trees/k-means/KD-tree.
- **Cryptography, PKI & distributed systems**: AEAD, Curve25519/Ed25519, ML-KEM/ML-DSA, PKI/X.509/OpenSSH, `SecretBuf`, CRDTs, Raft.
- **Storage, runtimes & developer tools**: Parquet, Arrow, SQLite, Git, WebAssembly, LSP, property testing (`prop`), profiling (`prof`), sanitizer probing (`san_probe`), and scripting (`{str,sjson,cli,sh,bench,testkit,suite_runner}`).

**Key Invariants**:
- **Not part of core embedded stdlib**: modules add zero bytes to compiler executables, embedded stdlib images, or runtime builtin tables.
- **Opt-in via `--lib-dir lib`**: imported explicitly via `(import <name>)` or `(import <name> :as <alias>)` (auto-detected by `build/alien-run`). Unimported packages are never compiled into user binaries.
- **Pure & static capabilities**: pure data/algorithm modules compile under `--caps none`; OS-facing modules (`fs_safe`, `sh`, `bench`, `testkit`, `san_probe`) declare minimal per-function capabilities.

Below are quick-reference tables for the foundational data/confinement/protocol and scripting modules:

```bash
# Compile and run with opt-in lib/ libraries enabled
build/alien --lib-dir lib --file app.aln --run main
```

### `json` ([`lib/json.aln`](../lib/json.aln))

Pure, bounded RFC 8259 JSON parser and serializer (`--caps none` compatible). When object keys repeat, `parse` keeps the last decoded value; use `parse-unique` (or [`sjson`](../lib/SCRIPTING.md#opt-in-scripting-modules-lib)) to reject duplicates.

- **[`parse`](../lib/json.aln#L428):**
  - **Signature:** `(parse s)`
  - **Cap:** `pure`
  - **Description:** Parse JSON string into `(cons t val)` or `(cons nil err-msg)`. Enforces strict RFC 8259 (rejects leading zeros, non-finite floats, unpaired surrogates, control characters; nesting limit 128).
- **[`parse-unique`](../lib/json.aln#L434):**
  - **Signature:** `(parse-unique s)`
  - **Cap:** `pure`
  - **Description:** Like `parse`, rejecting duplicate decoded object member names at any nesting depth.
- **[`parse-array-item`](../lib/json.aln#L431):**
  - **Signature:** `(parse-array-item s)`
  - **Cap:** `pure`
  - **Description:** Like `parse`, reserving one level of the 128-container nesting limit for an enclosing array.
- **[`parse-unique-array-item`](../lib/json.aln#L437):**
  - **Signature:** `(parse-unique-array-item s)`
  - **Cap:** `pure`
  - **Description:** Enforces unique object member names while reserving one nesting level for an enclosing array.
- **[`parse-range`](../lib/json.aln#L453):**
  - **Signature:** `(parse-range s start end)`
  - **Cap:** `pure`
  - **Description:** Exactly `(parse (sub s start end))`, error offsets included, without copying the range (one line of a larger text); a bad range raises as `sub` does.
- **[`stringify`](../lib/json.aln#L908):**
  - **Signature:** `(stringify val)`
  - **Cap:** `pure`
  - **Description:** Serialize Alien values (maps, vectors, strings, numbers, booleans, null) to RFC 8259 JSON string (non-finite floats serialize to `null`). One affine string builder holds the whole result; the rows of an array share their first row's sorted key order when their key sets match.
- **[`stringify-lines`](../lib/json.aln#L936):**
  - **Signature:** `(stringify-lines vals)`
  - **Cap:** `pure`
  - **Description:** JSON Lines text: each value as `stringify` writes it plus LF (`""` for no values), with the errors of stringifying each value in order, written into one builder.
- **[`get-str`](../lib/json.aln#L949):**
  - **Signature:** `(get-str m key fallback)`
  - **Cap:** `pure`
  - **Description:** Safe string lookup from JSON map `m` returning `fallback` if key is missing or not a string.
- **[`get-int`](../lib/json.aln#L960):**
  - **Signature:** `(get-int m key fallback)`
  - **Cap:** `pure`
  - **Description:** Safe integer lookup with 61-bit fixnum bounds protection `[-1152921504606846976, 1152921504606846975]`, avoiding runtime integer conversion overflow.
- **[`get-bool`](../lib/json.aln#L975):**
  - **Signature:** `(get-bool m key fallback)`
  - **Cap:** `pure`
  - **Description:** Safe boolean lookup returning native `t` or `nil` (recognizes `'json-true`, `'json-false`, `t`, `nil`).
- **[`quote-str`](../lib/json.aln#L502):**
  - **Signature:** `(quote-str s)`
  - **Cap:** `pure`
  - **Description:** Escape and quote raw string `s` as a JSON string literal.
- **[`json-null`](../lib/json.aln#L989):**
  - **Signature:** `(json-null)`
  - **Cap:** `pure`
  - **Description:** Returns canonical JSON null sentinel `'json-null`.
- **[`json-true`](../lib/json.aln#L991):**
  - **Signature:** `(json-true)`
  - **Cap:** `pure`
  - **Description:** Returns canonical JSON true sentinel `'json-true`.
- **[`json-false`](../lib/json.aln#L993):**
  - **Signature:** `(json-false)`
  - **Cap:** `pure`
  - **Description:** Returns canonical JSON false sentinel `'json-false`.
- **[`json-null-p`](../lib/json.aln#L996):**
  - **Signature:** `(json-null-p v)`
  - **Cap:** `pure`
  - **Description:** Predicate testing if `v` equals `'json-null`.
- **[`json-true-p`](../lib/json.aln#L998):**
  - **Signature:** `(json-true-p v)`
  - **Cap:** `pure`
  - **Description:** Predicate testing if `v` equals `'json-true`.
- **[`json-false-p`](../lib/json.aln#L1000):**
  - **Signature:** `(json-false-p v)`
  - **Cap:** `pure`
  - **Description:** Predicate testing if `v` equals `'json-false`.
- **[`json-bool-p`](../lib/json.aln#L1002):**
  - **Signature:** `(json-bool-p v)`
  - **Cap:** `pure`
  - **Description:** Predicate testing if `v` is `'json-true` or `'json-false`.

*Aliases*: [`json-parse`](../lib/json.aln#L440), [`json-stringify`](../lib/json.aln#L915), [`json-get-str`](../lib/json.aln#L956), [`json-get-int`](../lib/json.aln#L971), [`json-get-bool`](../lib/json.aln#L986), and [`json-quote-str`](../lib/json.aln#L510) are exported aliases.

### `path` ([`lib/path.aln`](../lib/path.aln))

Pure lexical path manipulation and directory confinement (`100% pure`, `--caps none`, mechanically extractable to Lean 4).

- **[`strip-trailing-slash`](../lib/path.aln#L74):**
  - **Signature:** `(strip-trailing-slash p)`
  - **Cap:** `pure`
  - **Description:** Strip trailing slashes, preserving root `"/"` or returning `""` for empty string.
- **[`split-segments`](../lib/path.aln#L93):**
  - **Signature:** `(split-segments p)`
  - **Cap:** `pure`
  - **Description:** Split path on `'/'` into a list of non-empty segment strings.
- **[`normalize-lexical`](../lib/path.aln#L121):**
  - **Signature:** `(normalize-lexical p)`
  - **Cap:** `pure`
  - **Description:** Canonicalize path lexically without filesystem access, collapsing `.` and `..` and preserving absolute/relative roots.
- **[`segs-safe-p`](../lib/path.aln#L152):**
  - **Signature:** `(segs-safe-p segs depth)`
  - **Cap:** `pure`
  - **Description:** Check whether relative path segments never traverse above starting depth.
- **[`segs-safe-root-p`](../lib/path.aln#L156):**
  - **Signature:** `(segs-safe-root-p segs)`
  - **Cap:** `pure`
  - **Description:** Check whether segments never escape root depth 0 (`(segs-safe-p segs 0)`).
- **[`resolve-lexical`](../lib/path.aln#L176):**
  - **Signature:** `(resolve-lexical workspace raw-path)`
  - **Cap:** `pure`
  - **Description:** Normalize the joined path and require the result to equal or lie beneath `workspace`, returning `(cons t clean-path)` or `(cons nil err-msg)`. Rejects empty input, embedded NUL bytes, and results outside the workspace. Does not resolve symlinks.
- **[`starts-with-p`](../lib/path.aln#L39):**
  - **Signature:** `(starts-with-p s prefix)`
  - **Cap:** `pure`
  - **Description:** Test whether string `s` starts with `prefix`.
- **[`has-nul-p`](../lib/path.aln#L35):**
  - **Signature:** `(has-nul-p s)`
  - **Cap:** `pure`
  - **Description:** Scan string `s` for embedded NUL bytes (`0x00`) to prevent path truncation attacks.

### `jsonl` ([`lib/jsonl.aln`](../lib/jsonl.aln))

Pure JSON Lines (JSONL) parser and formatter (`--caps none` compatible, depends on `json`).

- **[`parse-lines`](../lib/jsonl.aln#L46):**
  - **Signature:** `(parse-lines text)`
  - **Cap:** `pure`
  - **Description:** Parse newline-delimited JSON into `(cons t records)` or `(cons nil err-msg)`. Blank lines are skipped and errors count physical lines from 1.
- **[`parse-lines-recover`](../lib/jsonl.aln#L51):**
  - **Signature:** `(parse-lines-recover text)`
  - **Cap:** `pure`
  - **Description:** Return `(values result tail)`. Only a malformed final line without a terminating LF is returned verbatim as `tail` alongside the preceding valid records. Otherwise `tail` is `nil` and a malformed record returns a line error.
- **[`fold-lines`](../lib/jsonl.aln#L72):**
  - **Signature:** `(fold-lines text init f)`
  - **Cap:** `pure` (inherits `f`'s effects)
  - **Description:** Streaming fold: calls `(f acc record line)` for each record in order (1-based physical line), returning `(cons t acc)` or the `parse-lines` error `(cons nil err-msg)`; no record list is built.
- **[`encode-line`](../lib/jsonl.aln#L77):**
  - **Signature:** `(encode-line val)`
  - **Cap:** `pure`
  - **Description:** Serialize `val` to JSON string terminated by newline `\n`.
- **[`encode-lines`](../lib/jsonl.aln#L82):**
  - **Signature:** `(encode-lines vals)`
  - **Cap:** `pure`
  - **Description:** Serialize list of values into multi-line JSONL document string.

### `fs_safe` ([`lib/fs_safe.aln`](../lib/fs_safe.aln))

Syscall-backed canonical filesystem confinement and directory traversal (`!fs-ro !try`, live & verified; uses `xa-try` stat probes and enforces POSIX trailing-`/` `ENOTDIR` checks).

- **[`symlink-p`](../lib/fs_safe.aln#L321):**
  - **Signature:** `(symlink-p p)`
  - **Cap:** `!fs-ro !try`
  - **Description:** Query file metadata via `sys-lstat` and check `S_IFLNK` bitmask (`40960`) to test if path `p` is a symlink.
- **[`realpath-m`](../lib/fs_safe.aln#L332):**
  - **Signature:** `(realpath-m p)`
  - **Cap:** `!fs-ro !try`
  - **Description:** Canonicalize path `p` (relative or absolute), resolving all intermediate symlinks to root (bounded to 40 hops to detect cycles; rejects non-directory targets ending with `/`), returning `(cons t canonical-path)` or `(cons nil err-msg)`.
- **[`resolve-canonical`](../lib/fs_safe.aln#L341):**
  - **Signature:** `(resolve-canonical workspace raw-path)`
  - **Cap:** `!fs-ro !try`
  - **Description:** Validate path confinement against `workspace` root, resolving all symlinks to prevent escapes, returning `(cons t clean-path)` or `(cons nil err-msg)`.
- **[`walk-files-safe`](../lib/fs_safe.aln#L443):**
  - **Signature:** `(walk-files-safe dir workspace)`
  - **Cap:** `!fs-ro !try`
  - **Description:** Recursively traverse directory `dir` confined strictly within `workspace`, collecting regular files while safely skipping escaping symlinks, dangling symlinks, and directory loops.

### `sse` ([`lib/sse.aln`](../lib/sse.aln))

Pure WHATWG Server-Sent Events (SSE) parser and OpenAI Chat Completions streaming accumulator (`--caps none` compatible, depends on `json`).

- **[`parse-chunk-line`](../lib/sse.aln#L268):**
  - **Signature:** `(parse-chunk-line line)`
  - **Cap:** `pure`
  - **Description:** Decode UTF-8 with replacement and classify one SSE line as `(cons kind val)` (`'blank`, `'comment`, `'data`, `'event`, `'id`, `'retry`, or `'other`). For `'other`, `val` is `(cons field field-value)`.
- **[`sse-state-init`](../lib/sse.aln#L272):**
  - **Signature:** `(sse-state-init)`
  - **Cap:** `pure`
  - **Description:** Create an empty incremental SSE parser state map.
- **[`sse-state-retry`](../lib/sse.aln#L280):**
  - **Signature:** `(sse-state-retry st)`
  - **Cap:** `pure`
  - **Description:** Return the last valid WHATWG `retry:` interval in milliseconds from an SSE line or chunk state, or `nil`.
- **[`sse-feed-line`](../lib/sse.aln#L390):**
  - **Signature:** `(sse-feed-line st line)`
  - **Cap:** `pure`
  - **Description:** Feed one raw SSE line into `st`, returning `(cons next-st event-or-nil)` (emits an event map on blank line when data is buffered; ignores comments and NUL `id:` values).
- **[`sse-feed-lf-line`](../lib/sse.aln#L405):**
  - **Signature:** `(sse-feed-lf-line st line)`
  - **Cap:** `pure`
  - **Description:** Feed one pre-chomped line from an LF-based reader (e.g. `proc-read-line` or `read-line`), splitting any embedded CR terminators and returning `(cons next-st events-list)`.
- **[`sse-flush`](../lib/sse.aln#L302):**
  - **Signature:** `(sse-flush st)`
  - **Cap:** `pure`
  - **Description:** Explicitly dispatch buffered `data:` lines in line or chunk state, returning `(cons next-st event-or-nil)`. This does not process a partial line. `parse-events` instead discards incomplete events at EOF.
- **[`sse-chunk-state-init`](../lib/sse.aln#L513):**
  - **Signature:** `(sse-chunk-state-init)`
  - **Cap:** `pure`
  - **Description:** Create an empty byte-chunk streaming SSE parser state handling split UTF-8, split BOM, and split CRLF.
- **[`sse-feed-chunk`](../lib/sse.aln#L630):**
  - **Signature:** `(sse-feed-chunk st chunk)`
  - **Cap:** `pure`
  - **Description:** Feed one raw byte chunk, handling arbitrary UTF-8, BOM, and CRLF splits. Returns `(cons next-st events)` and does not accumulate dispatched events from earlier calls.
- **[`sse-chunk-events`](../lib/sse.aln#L522):**
  - **Signature:** `(sse-chunk-events st)`
  - **Cap:** `pure`
  - **Description:** Return the list of SSE event maps emitted by the most recent `sse-feed-chunk` or `sse-flush` call in stream order.
- **[`parse-events`](../lib/sse.aln#L499):**
  - **Signature:** `(parse-events raw-text)`
  - **Cap:** `pure`
  - **Description:** Parse full WHATWG SSE text (CRLF/LF/CR, optional UTF-8 BOM, multi-line `data:`, `event:`, persistent `id:`, comments) into a list of event maps, dispatching on blank lines and discarding incomplete events at EOF.
- **[`openai-state-init`](../lib/sse.aln#L671):**
  - **Signature:** `(openai-state-init)`
  - **Cap:** `pure`
  - **Description:** Create an empty OpenAI Chat Completions stream accumulator state map.
- **[`openai-state-content`](../lib/sse.aln#L685):**
  - **Signature:** `(openai-state-content state)`
  - **Cap:** `pure`
  - **Description:** Join all accumulated `choices[0].delta.content` chunks into the complete text string.
- **[`openai-state-tool-calls`](../lib/sse.aln#L713):**
  - **Signature:** `(openai-state-tool-calls state)`
  - **Cap:** `pure`
  - **Description:** Return merged tool-call maps sorted in ascending numeric `index` order (carrying `"index"`, `"id"`, `"type"`, `"name"`, `"arguments"`, and nested `"function"`).
- **[`openai-state-choice`](../lib/sse.aln#L727):**
  - **Signature:** `(openai-state-choice state index)`
  - **Cap:** `pure`
  - **Description:** Return the finalized choice map (`content`, `tool-calls`, `finish-reason`) for a given integer choice `index`.
- **[`openai-state-choices`](../lib/sse.aln#L743):**
  - **Signature:** `(openai-state-choices state)`
  - **Cap:** `pure`
  - **Description:** Return all observed OpenAI choices sorted by ascending integer index as `(cons idx choice-map)` pairs.
- **[`openai-done-p`](../lib/sse.aln#L689):**
  - **Signature:** `(openai-done-p state)`
  - **Cap:** `pure`
  - **Description:** Return `t` once the `[DONE]` sentinel has been processed.
- **[`openai-finish-reason`](../lib/sse.aln#L693):**
  - **Signature:** `(openai-finish-reason state)`
  - **Cap:** `pure`
  - **Description:** Return the last non-empty `choices[0].finish_reason` string, or `""`.
- **[`accumulate-openai-event`](../lib/sse.aln#L913):**
  - **Signature:** `(accumulate-openai-event state data-str)`
  - **Cap:** `pure`
  - **Description:** Pure incremental state fold over one OpenAI SSE `data:` payload, returning `(cons t (list next-state delta-str))` or `(cons nil err-msg)`. Handles `[DONE]`, in-stream `{"error": ...}`, malformed JSON, immediate content deltas, and sparse/split `tool_calls`.
- **[`parse-openai-stream`](../lib/sse.aln#L946):**
  - **Signature:** `(parse-openai-stream raw-sse)`
  - **Cap:** `pure`
  - **Description:** Full-stream helper over `parse-events` + `accumulate-openai-event`, returning `(cons t (list content tool-calls))` or `(cons nil err-msg)`, rejecting premature streams missing `[DONE]`.

### `jsonrpc` ([`lib/jsonrpc.aln`](../lib/jsonrpc.aln))

Pure, strict JSON-RPC 2.0 frame parser, validator, dispatcher, and single-line/batch encoder (`--caps none` compatible, depends on `json`).

- **[`err-parse`](../lib/jsonrpc.aln#L82):**
  - **Signature:** `(err-parse)`
  - **Cap:** `pure`
  - **Description:** Returns JSON-RPC 2.0 Parse error code `-32700`.
- **[`err-invalid-request`](../lib/jsonrpc.aln#L85):**
  - **Signature:** `(err-invalid-request)`
  - **Cap:** `pure`
  - **Description:** Returns JSON-RPC 2.0 Invalid Request error code `-32600`.
- **[`err-method-not-found`](../lib/jsonrpc.aln#L88):**
  - **Signature:** `(err-method-not-found)`
  - **Cap:** `pure`
  - **Description:** Returns JSON-RPC 2.0 Method not found error code `-32601`.
- **[`err-invalid-params`](../lib/jsonrpc.aln#L91):**
  - **Signature:** `(err-invalid-params)`
  - **Cap:** `pure`
  - **Description:** Returns JSON-RPC 2.0 Invalid params error code `-32602`.
- **[`err-internal`](../lib/jsonrpc.aln#L94):**
  - **Signature:** `(err-internal)`
  - **Cap:** `pure`
  - **Description:** Returns JSON-RPC 2.0 Internal error code `-32603`.
- **[`valid-id-p`](../lib/jsonrpc.aln#L147):**
  - **Signature:** `(valid-id-p v)`
  - **Cap:** `pure`
  - **Description:** Predicate accepting `nil`, `'json-null`, strings, exact integers within 4,300 digits, and finite `f64` (rejects >4,300-digit BigInts, non-finite floats, booleans, arrays, lists, maps, and other symbols).
- **[`valid-error-code-p`](../lib/jsonrpc.aln#L155):**
  - **Signature:** `(valid-error-code-p v)`
  - **Cap:** `pure`
  - **Description:** Predicate accepting exact integers within 4,300 digits for JSON-RPC error codes (rejects floats, huge BigInts, and non-numbers).
- **[`valid-params-p`](../lib/jsonrpc.aln#L160):**
  - **Signature:** `(valid-params-p v)`
  - **Cap:** `pure`
  - **Description:** Predicate accepting valid JSON-RPC `params` containers (maps, vectors, `nil`, `'json-null`) and rejecting scalars, booleans, lists, and other symbols.
- **[`parse-single-frame`](../lib/jsonrpc.aln#L271):**
  - **Signature:** `(parse-single-frame line)`
  - **Cap:** `pure`
  - **Description:** Parse and strictly validate one single-object JSON-RPC 2.0 frame into `(cons t frame-map)` (`'request`, `'notification`, or `'response`) or `(cons nil error-map)` (`-32700` / `-32600`).
- **[`parse-frame`](../lib/jsonrpc.aln#L279):**
  - **Signature:** `(parse-frame line)`
  - **Cap:** `pure`
  - **Description:** Parse and strictly validate one JSON-RPC 2.0 wire frame (single object or non-empty batch array) into `(cons t frame-map)` (`'request`, `'notification`, `'response`, or `'batch`) or `(cons nil (map "code" ... "message" ... "id" safe-id))` (`-32700` / `-32600`).
- **[`dispatch-frame`](../lib/jsonrpc.aln#L486):**
  - **Signature:** `(dispatch-frame line handler)`
  - **Cap:** `!e` *(pure for a pure handler)*
  - **Description:** Parse and dispatch a single or batch JSON-RPC 2.0 wire frame through an effect-polymorphic handler. Returns an encoded response or `nil` if no reply is required.
- **[`encode-request`](../lib/jsonrpc.aln#L425) / [`try-encode-request`](../lib/jsonrpc.aln#L310):**
  - **Signature:** `(encode-request id method params)`
  - **Cap:** `pure`
  - **Description:** Encode a single-line JSON-RPC 2.0 request frame (omits `"params"` when `nil` or `'json-null`; `try-encode-*` validates container depth `<= 127` and BigInt width, returning `(cons t str)` or `(cons nil err-msg)`).
- **[`encode-notification`](../lib/jsonrpc.aln#L431) / [`try-encode-notification`](../lib/jsonrpc.aln#L330):**
  - **Signature:** `(encode-notification method params)`
  - **Cap:** `pure`
  - **Description:** Encode a single-line JSON-RPC 2.0 notification frame with no `"id"` field (`try-encode-*` returns `(cons t str)` or `(cons nil err-msg)`).
- **[`encode-result`](../lib/jsonrpc.aln#L437) / [`try-encode-result`](../lib/jsonrpc.aln#L348):**
  - **Signature:** `(encode-result id result)`
  - **Cap:** `pure`
  - **Description:** Encode a single-line JSON-RPC 2.0 success response frame (`try-encode-*` returns `(cons t str)` or `(cons nil err-msg)`).
- **[`encode-error`](../lib/jsonrpc.aln#L443) / [`try-encode-error`](../lib/jsonrpc.aln#L358):**
  - **Signature:** `(encode-error id code message)`
  - **Cap:** `pure`
  - **Description:** Encode a single-line JSON-RPC 2.0 error response frame, coercing any invalid `id` to `null` (`try-encode-*` returns `(cons t str)` or `(cons nil err-msg)`).
- **[`encode-error-data`](../lib/jsonrpc.aln#L449) / [`try-encode-error-data`](../lib/jsonrpc.aln#L370):**
  - **Signature:** `(encode-error-data id code message data)`
  - **Cap:** `pure`
  - **Description:** Encode a single-line JSON-RPC 2.0 error response frame with an additional `"data"` payload (`try-encode-*` enforces `data` depth `<= 126` and returns `(cons t str)` or `(cons nil err-msg)`).
- **[`encode-batch`](../lib/jsonrpc.aln#L455) / [`try-encode-batch`](../lib/jsonrpc.aln#L409):**
  - **Signature:** `(encode-batch frames)`
  - **Cap:** `pure`
  - **Description:** Encode a list of single-line JSON-RPC 2.0 object frame strings into a JSON array (`nil` when empty per JSON-RPC 2.0 section 6; `try-encode-batch` returns `(cons t str-or-nil)` or `(cons nil err-msg)`).

### `brotli` ([`lib/brotli.aln`](../lib/brotli.aln))

Pure RFC 7932 Brotli decoder (`--caps none --strict-types`, `wasm32`-clean; depends on `result`, `brotli_huff`, `brotli_dict`, and `brotli_xform`). Enforces output (`<= 64 MiB`), window (`1 KiB..16 MiB`, `WBITS 10..24`), peak auxiliary-table + scratch (`1,048,576` entries / 8 MiB), empty/metadata block (`0..64`), and unified work (`8 * len(s) + 4 * max-out + 65536`) budgets. Large-window streams (`0x11` + reserved bit 0 + 6-bit window `10..30`) return `BrotliUnsupported "large-window"`; malformed headers (including reserved bit 1) return `BrotliCorrupt`.

- **[`BrotliDict`](../lib/brotli.aln#L19) / [`BrotliOutcome`](../lib/brotli.aln#L22):**
  - **Signature:** Types
  - **Cap:** `pure`
  - **Description:** Opaque validated RFC 7932 static dictionary and typed decode outcome (`BrotliOk`, `BrotliOutputLimit`, `BrotliWindowLimit`, `BrotliWorkBudget`, `BrotliUnsupported`, `BrotliCorrupt`, `BrotliTrailing`).
- **[`BROTLI-MAX-AUX-ENTRIES`](../lib/brotli.aln#L32):**
  - **Signature:** `(BROTLI-MAX-AUX-ENTRIES)`
  - **Cap:** `pure`
  - **Description:** Peak per-meta-block auxiliary-table + construction scratch entry ceiling (`1,048,576` entries, 8 MiB).
- **[`brotli-dict-load`](../lib/brotli.aln#L35):**
  - **Signature:** `(brotli-dict-load)`
  - **Cap:** `pure`
  - **Description:** Decode the embedded 122,784-byte static dictionary and verify both dictionary and 121-transform canonical SHA-256 digests, returning `(res/Result BrotliDict str)`.
- **[`brotli-decompress-limits`](../lib/brotli.aln#L1292):**
  - **Signature:** `(brotli-decompress-limits d s max-out max-window)`
  - **Cap:** `pure`
  - **Description:** Decompress RFC 7932 stream `s` using dictionary `d` with explicit output and window limits (`max-empty = 8`).
- **[`brotli-decompress-budget`](../lib/brotli.aln#L1287):**
  - **Signature:** `(brotli-decompress-budget d s max-out max-window max-empty)`
  - **Cap:** `pure`
  - **Description:** Decompress RFC 7932 stream `s` with explicit output, window, and empty/metadata meta-block budgets.
- **[`brotli-decompress-aux-cap`](../lib/brotli.aln#L1262):**
  - **Signature:** `(brotli-decompress-aux-cap d s max-out max-window max-empty max-aux)`
  - **Cap:** `pure`
  - **Description:** Decompress with an explicit lowered peak auxiliary-table + scratch cap (`0 <= max-aux <= BROTLI-MAX-AUX-ENTRIES`).

### `inflate_stream` ([`lib/inflate_stream.aln`](../lib/inflate_stream.aln))

Pure, resumable O(1)-memory RFC 1951 DEFLATE inflater (`--caps none --strict-types`, `wasm32`-clean; affine `!record` handle holding a 32 KiB sliding window and active block tables).

- **[`InflateStep`](../lib/inflate_stream.aln#L15) / [`InflateStream`](../lib/inflate_stream.aln#L50):**
  - **Signature:** Types
  - **Cap:** `pure`
  - **Description:** Step outcome `(InflateStep bytes consumed done)` and affine `!record` streaming inflater handle.
- **[`inflate-stream-new`](../lib/inflate_stream.aln#L269) / [`inflate-stream-init`](../lib/inflate_stream.aln#L281):**
  - **Signature:** `(inflate-stream-new max-out max-work max-empty)`
  - **Cap:** `pure`
  - **Description:** Create an affine streaming inflater enforcing cumulative output, unified work, and zero-output block limits.
- **[`inflate-stream-step!`](../lib/inflate_stream.aln#L672):**
  - **Signature:** `(inflate-stream-step! s input off max-chunk)`
  - **Cap:** `pure`
  - **Description:** Consume `s` and advance decoding from `input[off..]` up to `max-chunk` (`<= 65536`) output bytes, returning the updated handle.
- **[`inflate-stream-out`](../lib/inflate_stream.aln#L285) / [`inflate-stream-tail`](../lib/inflate_stream.aln#L290) / [`inflate-stream-done-p`](../lib/inflate_stream.aln#L294):**
  - **Signature:** Borrowed accessors
  - **Cap:** `pure`
  - **Description:** Read the last `(res/Result InflateStep DeflateErr)`, unread byte-aligned tail bytes after stream completion, or completion flag without consuming the handle.

### `web.compress_stream` & `web.compress_stream_io` ([`lib/web/compress_stream.aln`](../lib/web/compress_stream.aln), [`lib/web/compress_stream_io.aln`](../lib/web/compress_stream_io.aln))

Bounded-chunk streaming gzip/zlib compression (`web.compress_stream`, `--caps none --strict-types`, `wasm32`-clean) and O(1)-memory atomic sidecar generation and boot-time admission (`web.compress_stream_io`, `!fs-ro !fs !try`).

- **[`StreamCoding`](../lib/web/compress_stream.aln#L24) / [`CStream`](../lib/web/compress_stream.aln#L41):**
  - **Signature:** Types
  - **Cap:** `pure`
  - **Description:** Container coding (`StreamGzip`, `StreamZlib`) and affine `!record` streaming encoder handle carrying 0..7 pending bits between 0..65,535-byte pushes.
- **[`cstream-new`](../lib/web/compress_stream.aln#L74) / [`cstream-init`](../lib/web/compress_stream.aln#L80):**
  - **Signature:** `(cstream-new coding level)`
  - **Cap:** `pure`
  - **Description:** Create an affine `CStream` at compression level `0..9` (invalid levels return a closed handle with `:out Err`).
- **[`cstream-push!`](../lib/web/compress_stream.aln#L100) / [`cstream-finish!`](../lib/web/compress_stream.aln#L120):**
  - **Signature:** `(cstream-push! s chunk)`, `(cstream-finish! s)`
  - **Cap:** `pure`
  - **Description:** Consume `s` to compress a `0..65,535`-byte chunk (`""` is a no-op emitting zero blocks) or emit the final block and CRC-32/ISIZE (or Adler-32) trailer.
- **[`cstream-out`](../lib/web/compress_stream.aln#L84) / [`cstream-total-in`](../lib/web/compress_stream.aln#L88) / [`cstream-finished-p`](../lib/web/compress_stream.aln#L92):**
  - **Signature:** Borrowed accessors
  - **Cap:** `pure`
  - **Description:** Inspect the last `(res/Result str str)`, total uncompressed input byte count, or finished flag without consuming the handle.
- **[`http-chunk-frame`](../lib/web/compress_stream.aln#L150) / [`http-chunk-last`](../lib/web/compress_stream.aln#L155):**
  - **Signature:** `(http-chunk-frame bytes)`, `(http-chunk-last)`
  - **Cap:** `pure`
  - **Description:** Format RFC 9112 section 7.1 HTTP/1.1 chunked-transfer frames and terminal `0\r\n\r\n`.
- **[`compress-stream-decide`](../lib/web/compress_stream.aln#L158):**
  - **Signature:** `(compress-stream-decide plan policy req env head)`
  - **Cap:** `pure`
  - **Description:** Admit dynamic streaming compression only for `CompressPublic` routes passing the Wave 7 BREACH Tier-1 floor.
- **[`sidecar-digest-new`](../lib/web/compress_stream.aln#L176) / [`sidecar-digest-update`](../lib/web/compress_stream.aln#L199) / [`sidecar-digest-finish`](../lib/web/compress_stream.aln#L203) / [`sidecar-digest-hex`](../lib/web/compress_stream.aln#L224) / [`sidecar-digest-bytes`](../lib/web/compress_stream.aln#L228):**
  - **Signature:** Chained 64 KiB SHA-256
  - **Cap:** `pure`
  - **Description:** Compute the O(1)-memory E4 chained 64 KiB SHA-256 identity digest and helpers (`sidecar-bytes->hex`, `sidecar-gzip-header`, `sidecar-max-size`).
- **[`SidecarInfo`](../lib/web/compress_stream_io.aln#L25) / [`SidecarPolicy`](../lib/web/compress_stream_io.aln#L34) / [`sidecar-policy-default`](../lib/web/compress_stream_io.aln#L39):**
  - **Signature:** Policy & metadata
  - **Cap:** `pure`
  - **Description:** Sidecar generation metadata and admission policy (`public-prefixes`, `max-identity-bytes`, default 64 MiB).
- **[`compress-stream-file`](../lib/web/compress_stream_io.aln#L187):**
  - **Signature:** `(compress-stream-file root rel coding level max-in)`
  - **Cap:** `!fs-ro !fs !try`
  - **Description:** Atomically generate a content-addressed gzip or zlib sidecar from `root+rel` in 65,535-byte pieces (`finish` write, `fdatasync`, `rename`, `fsync-dir`) while cleaning stale `.aw8-*.tmp` files.
- **[`compress-stream-register-sidecar`](../lib/web/compress_stream_io.aln#L439) / [`compress-stream-register-sidecar-routes`](../lib/web/compress_stream_io.aln#L445) / [`compress-stream-register-sidecar-ex`](../lib/web/compress_stream_io.aln#L367):**
  - **Signature:** Boot-time admission
  - **Cap:** `!fs-ro !fs !try`
  - **Description:** Verify and admit a disk-backed gzip sidecar into `StaticBundle` only when under `SidecarPolicy.public-prefixes`, backed by a `CompressPublic` route policy, compressible without `no-transform`, and proven byte-for-byte equal to identity via bounded streaming `inflate_stream`.
- **[`sidecar-server-assets`](../lib/web/compress_stream_io.aln#L466):**
  - **Signature:** `(sidecar-server-assets bundle)`
  - **Cap:** `pure`
  - **Description:** Return the verified `StaticBundle.assets` map for `WebServerOpts.assets` after confirming every registered manifest variant key is present.

### AlienLive (`mvc.live_core`, `mvc.live_diff`, `mvc.live_registry`, `mvc.live`)

Server-driven reactive views over `defview` `SafeHtml` and the live-ns `mvc.stream` broker; usage in the [AlienMVC guide](ALIEN-MVC-GUIDE.md#alienlive-server-driven-reactive-views-deflive-mvclive) and [`examples/mvc/alienmvc_live.aln`](../examples/mvc/alienmvc_live.aln).

- **[`mvc.live_core`](../lib/mvc/live_core.aln)** (`pure`, `--caps none --strict-types`, wasm32):
  - Types: `LiveAttr` (`LAttr`, `LUrl`, `LData`, `LAria`, `LFlag`, `LOn`, `LField`), `LiveFragment`, `LiveRegion`, `LiveTree`, `LiveBinding`, `LiveSnap`, `LiveState`, `LiveOp` (`PatchReplace`, `PatchAppend`, `PatchPrepend`, `PatchRemove`, `PatchSetAttr`, `PatchRegion`; alias `LivePatchOp`), `LivePatch` (`LivePatchOps`, `LivePatchResync`), `LiveEvent`, `LiveReqCtx`, `LiveFieldTy` (`LStr`, `LInt`, `LBool`, `LEnum`), `LiveSchema`, `LiveErr`, `LiveAdmit`.
  - Grammar: `live-tag-ok-p`, `live-container-tag-p`, `live-child-ok-p`, `live-p-closing-p`, `live-attr-ok-p`, `live-raw-attr-ok-p`, `(live-body-scan wrapper bytes)` (open-element stack seeded with the slot wrapper; `Ok` app ids or `Err` reason).
  - Trees: `(live-snapshot tree schema cap)` validates and renders once; `live-tree-validate`, `live-render-root`, `live-render-slot`, `live-render-shell`.
  - Events: `(live-event-parse schema form body-len)`, `live-event-check`, `(live-event-admit state inst ev)`, `live-ev-str` / `-int` / `-bool`, `live-schema-check`, `live-state-commit`.
  - Wire: `(live-channel key mount inst uid sid)`, `live-channel-ok-p`, `live-gcra`, `live-op->stream-op`, `live-framed-bytes`, `live-render-json`, `live-wire-event-body`, `live-client-js`, `live-client-ev-js`.
- **[`mvc.live_diff`](../lib/mvc/live_diff.aln)** (`pure`, wasm32): `(live-diff-snaps old new)` (bounded keyed patch: per-op, collapsed per region, one top update, or `LivePatchResync`), `(live-diff old tree schema cap)`, `live-patch-ops`, `live-patch-op-count`, `live-html-children`, `live-element-key`.
- **[`mvc.live_registry`](../lib/mvc/live_registry.aln)** (`!io !actors !try !fs-ro`): `LiveCfg` with `live-cfg-default`, `live-cfg-validate`, `(live-cfg-check-view cfg state-cap render-cap)`; `(live-registry-start cfg broker)`, `live-registry-start-lane`, `live-registry-drain`, `live-registry-stop`, `live-registry-revoke-sid!`, `live-registry-revoke-uid!`, `live-revoke` / `live-revoke-hook` (the on-revoke body), `live-registry-stats`; the data-only protocols `LiveRegCmd`, `LsMsg`, `LiveReply`, `LaneMsg`.
- **[`mvc.live`](../lib/mvc/live.aln)** (`!io !actors !try !fs-ro !fs`): the `deflive` macro; `(live-serve-routes app-cfg routes live-cfg dispatch)` returning `LiveApp` and `live-app-stop`; `live-stream-cfg`, `live-assets`, `live-client-js`, `live-client-ev-js`; the `BootCell` helpers `boot-cell-start`, `boot-cell-get`, `boot-cell-ready!`, `boot-cell-stop` (`BootMsg`, `BootReply`); the generated-action bodies `live-mount`, `live-event`, `live-render`, `live-grant`, `live-guard-halt`, `live-fence`.
### `mvc.auth_*` Wave 8 Turnkey Auth Flows ([`lib/mvc/auth_flows.aln`](../lib/mvc/auth_flows.aln))

Opt-in WebAuthn passkeys, TOTP MFA with recovery codes and OIDC PKCE login for AlienMVC apps ([Wave 8 design](ALIEN-WEB-WAVE8-DESIGN.md), §5; usage in the [AlienMVC guide](ALIEN-MVC-GUIDE.md#126-wave-8-turnkey-saas-auth-flows-mvcauth_)). The four pure cores compile under `--caps none --strict-types` and `--target wasm32`; `mvc.auth_session` and `mvc.auth_flows` need `--acr`. Every cryptographic call goes through the public APIs of the design's §5.8 co-sign table.

- **[`mvc.auth_cbor`](../lib/mvc/auth_cbor.aln): `cbor-sub-decode`, `cbor-sub-decode-prefix`, `CborV`:**
  - **Cap:** `pure`
  - **Description:** Closed CTAP2 CBOR subset reader (exact or prefix consumption, `<= 64 KiB`, typed accessors `cbor-sub-get-int`, `cbor-sub-get-text`, `cbor-sub-int-keys-p`).
- **[`mvc.auth_core`](../lib/mvc/auth_core.aln): `auth-keys-derive`, `auth-live-key-derive`, `auth-env-seal` / `-open`, `auth-totp-seal` / `-open`, `auth-oidc-seal` / `-open`:**
  - **Cap:** `pure`
  - **Description:** Key schedule (six 32-byte HKDF subkeys, `[current, prev]` window) and the versioned `AW8E` AES-256-GCM-SIV envelope.
- **`auth-chal-pk`, `auth-chal-owner`, `auth-chal-bind`, `auth-chal-bind-ok-p`, `auth-id-hash`, `auth-cred-hash`:**
  - **Cap:** `pure`
  - **Description:** Challenge slot keys, owner and binding tags (`ct-eq`), length-prefixed identity and credential index keys.
- **`wa-parse-body`, `wa-check-client-data`, `wa-check-registration`, `wa-check-assertion`, `wa-sign-count-outcome`, `wa-creation-options-json`, `wa-request-options-json`:**
  - **Cap:** `pure`
  - **Description:** WebAuthn ceremony verification (ES256 and EdDSA) and options JSON.
- **`auth-transition`, `auth-a1`, `auth-second-p`, `auth-pair-ok-p`, `Factor`, `AuthPolicy`:**
  - **Cap:** `pure`
  - **Description:** The single executable assurance table of §5.7.
- **[`mvc.auth_mfa_core`](../lib/mvc/auth_mfa_core.aln): `totp-enroll-uri`, `totp-match-step`, `lockout-charge`, `lockout-refund`, `rc-normalize`, `rc-digest`, `rc-match`:**
  - **Cap:** `pure`
  - **Description:** TOTP (SHA-256, per-step replay rule), rolling-origin GCRA lockout and recovery codes.
- **`plan-rotation`, `plan-revocation`, `plan-consume`, `plan-insert-chal`, `plan-finish`:**
  - **Cap:** `pure`
  - **Description:** Batch planner with exact counter shards (bands 1..16, 17..32, 33..48).
- **[`mvc.auth_oidc`](../lib/mvc/auth_oidc.aln): `OidcProvider`, `oidc-provider-error`, `oidc-start-url`, `oidc-callback-check`, `oidc-token-request`, `oidc-verify-claims`, `oidc-email-claims`, `oidc-link-decision`:**
  - **Cap:** `pure`
  - **Description:** OIDC provider validation, PKCE flow, token request, ID token verification and linking decisions.
- **[`mvc.auth_session`](../lib/mvc/auth_session.aln): `st-begin`, `st-consume`, `st-consume-obs`, `st-rotate`, `st-revoke-sid`, `st-sens-pins`, `st-sens-pins-of`, `st-sens-status`, `LkRetry`, `AuthRevokeMsg`, `AuthAppMsg`:**
  - **Cap:** `!io !actors`
  - **Description:** Repository-backed challenges (pinned consume of a read incarnation), rotation and revocation batches with the lockout no-refund retry, the maintenance actor and the JWKS cache; hook actor protocols.
- **[`mvc.auth_flows`](../lib/mvc/auth_flows.aln): `defauth-tables`, `defauth`:**
  - **Cap:** macros
  - **Description:** The seven auth tables (`Name-table-metas`, `Name-migration`) and the generated controller over the single dependency struct.
- **`AuthCfg`, `auth-cfg-default`, `auth-cfg-with-policy`, `auth-cfg-with-oidc`, `auth-cfg-with-caps`, `auth-cfg-with-hooks`, `auth-cfg-add-revoke-hook`, `auth-live-key`, `auth-keys`, `auth-rt`:**
  - **Cap:** `pure`
  - **Description:** Configuration, key derivation before boot and the per-request `AuthRt`.
- **`auth-hook-start`:**
  - **Cap:** `!actors !try !e`
  - **Description:** Spawn an on-revoke hook actor around a call-site lambda (for example AlienLive's `live-revoke-hook`).
- **`auth-flows-start`, `auth-flows-stop`, `auth-jwks-probe`:**
  - **Cap:** `!io !actors !fs-ro !try`
  - **Description:** Start or stop the begin-admission actor, the maintenance actor, the OIDC client and the JWKS cache; `AuthSvc` is plain data.
- **`auth-compress-routes`, `auth-log-redact`:**
  - **Cap:** `pure`
  - **Description:** The `CompressNever` Wave 7 route for `/auth` and access-log redaction of `/auth` query strings.
- **`auth-act-*` (17 actions), `auth-begin-pending`, `auth-stepup-with-password`, `auth-account-created!`, `auth-set-role!`, `auth-revoke-sid!`, `auth-assurance-guard`, `auth-step-up-fresh-p`, `auth-step-up-class`, `auth-step-up-pins-a2`, `passkey-client-js`:**
  - **Cap:** `!io !actors !try !fs-ro`
  - **Description:** The `/auth` routes and the app helpers of §5.7 (`auth-assurance-guard` is `!io !actors !try`, so it fits a `defadmin` `:guard`; the rotated context of `auth-account-created!` and `auth-set-role!` carries an empty CSRF token, refetched through `GET /auth/session`).

### Scripting Extensions

See [`lib/SCRIPTING.md`](../lib/SCRIPTING.md) for the complete API, capability tier breakdown, and `build/alien-run` executable `#!` script guide (`str`, `sjson`, `cli`, `sh`, `bench`, `testkit`, `suite_runner`, `san_probe`, `prof`).

- **`str`:**
  - **File:** [`lib/str.aln`](../lib/str.aln)
  - **Capabilities (max):** `pure`
  - **Key Exports & Role:** String predicates/search (`starts-with`, `ends-with`, `contains`, `index-of`, `blank-p`, `digits-p`), trimming/splitting/replacing (`trim`, `split-lines`, `split-char`, `split-ws`, `replace-all`, `join-nonempty`), formatting (`fmt-commas`, `fmt-f64-1`, `fmt-f64-2`, `fmt-ms-from-ns`, `fmt-table`), strict int parsing, sorting/dedup/stats (`sort-*`, `median-*`, `min-*`, `max-*`), and hex (`bytes-to-hex`, `hex-to-bytes`).
- **`sjson`:**
  - **File:** [`lib/sjson.aln`](../lib/sjson.aln)
  - **Capabilities (max):** `pure`
  - **Key Exports & Role:** Strict RFC 8259 JSON sentinels (`SJNull`/`SJTrue`/`SJFalse`, `json-null`/`json-true`/`json-false`), encoding/decoding (`json-escape`, `encode`, `encode-pretty`, `decode`), and safe typed map accessors (`jget-str`, `jget-int`, `jget-f64`, `jget-bool`, `jget-map`, `jget-vec`).
- **`cli`:**
  - **File:** [`lib/cli.aln`](../lib/cli.aln)
  - **Capabilities (max):** `pure`
  - **Key Exports & Role:** Result helpers (`ok`, `err`, `ok-p`, `unwrap-or`), declarative typed CLI argument parsing (`parse-args` for `flag`, `str`, `int`, `pos-int`, `f64`, `multi-str`, `--`, `_pos`, `-h`/`--help`), and usage formatting (`format-usage`).
- **`sh`:**
  - **File:** [`lib/sh.aln`](../lib/sh.aln)
  - **Capabilities (max):** `pure` + `!io !fs-ro !fs !exec !actors !try`
  - **Key Exports & Role:** Pure path helpers (`dirname`, `basename`, `path-join`), zero-fork `!fs-ro` queries (`cwd`, `abs-path`, `symlink-p`, `exists-p`, `file-p`, `dir-p`, `exec-p`, `file-size`, `rand-hex`), `!fs !try` atomic writes (`write-atomic`), env/temp/copy/chmod/tool discovery (`getenv*`, `which`, `nproc`, `find-*`, `mktemp-*`, `with-temp-dir`), and process execution / parallel actor waves (`exec-*`, `run-parallel`).
- **`bench`:**
  - **File:** [`lib/bench.aln`](../lib/bench.aln)
  - **Capabilities (max):** `pure` + `!io !fs !exec`
  - **Key Exports & Role:** Pure i64/f64 statistics (`median-i64`, `min-i64`, `max-i64`, `median-f64`, `min-f64`), exact fixed-decimal formatting & ratio gates (`fmt-f64-1`, `fmt-f64-2`, `ratio-str`, `exceeds-limit-p`), command repetition timing (`time-cmd-reps`: `!io !exec`), and interleaved A/B compiler benchmarking (`run-ab-bench`: `!io !fs !exec`).
- **`testkit`:**
  - **File:** [`lib/testkit.aln`](../lib/testkit.aln)
  - **Capabilities (max):** `pure` + `!io !fs-ro !exec !try`
  - **Key Exports & Role:** Zero-fork assembly freshness checks (`check-assembled`: `!fs-ro !try`), backend entrypoint mapping & compilation (`backend-entry`: pure, `compile-aln`: `!exec`), `[SKIP]` log extraction (`skip-scan`, `skip-tools`), structured test assertions (`expect-eq`, `expect-contains`, `expect-rc`), and fail-closed exits and skips (`fail!`, `finish!`, `skip!`, `skip-suite!` with its `[SKIP-SUITE]` sentinel, `fail-lines`, `has-skip-suite`, `has-output-line`).
- **`suite_runner`:**
  - **File:** [`lib/suite_runner.aln`](../lib/suite_runner.aln)
  - **Capabilities (max):** `pure` + `!io !fs !fs-ro !exec !actors !try` (imports `sh` and `testkit`, so importers need `sh`'s capabilities and cannot use `--strict-types`)
  - **Key Exports & Role:** Parallel, fail-closed runner for a directory of `*_test.aln` suites (`run-suite-dir`): shebang script suites run with `build/alien-run`, others run `main` with the caller's allowlisted flags (capability-free only under `--caps none`), each in its own temporary directory under a 300 s limit (an explicit skip when no trusted `timeout` exists); allowlisted compiler flags (`suite-flags-ok-p`), result checks (`suite-check-output`, and `wasm-check-output` for `run-wasm-suite-dir`, which wraps and reruns the non-shebang suites as `wasm32-wasi` programs under a sanitized Node >= 20 WASI loader requiring the `__ALIEN_WASM_DONE__:0` marker and exact fixnum 0 from `main`), skip lines with repeats (`suite-skip-lines`) and `PASSED-WITH-SKIPS` summaries (`suite-summary-line`), and the shebang dispatch rule (`suite-script-p`, `dispatch-self-check-p`)
- **`san_probe`:**
  - **File:** [`lib/san_probe.aln`](../lib/san_probe.aln)
  - **Capabilities (max):** `pure` + `!io !fs-ro !exec` (imports `sh`)
  - **Key Exports & Role:** Cached sanitizer compiler probe (`probe-sanitizer-cc`, `probe-sanitizer-flags`, `san-cc-or-skip!`, `sanitizer-flags`): finds a compiler that compiles, links and runs a sanitized program; see [`SCRIPTING.md`](../lib/SCRIPTING.md#safety-notes).
- **`prof`:**
  - **File:** [`lib/prof.aln`](../lib/prof.aln)
  - **Capabilities (max):** `pure` (`--caps none --strict-types`)
  - **Key Exports & Role:** Profile parser (`parse-profile-json`, `parse-profile-text`, `parse-trace`, `parse-gc-stats`, `parse-folded`, `parse-perf`), static ELF64 `BTBL` symbolizer (`elf-symtab`), hotspot/diff reports, and self-contained SVG flamegraphs (`render-svg`, `render-diff-svg`) backing `tools/scripts/alien-flamegraph.aln`.


