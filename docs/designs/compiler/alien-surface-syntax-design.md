# Alien-H (for humans): Alien Human Surface Syntax (`.al`) Design Specification (v6)

Status: approved v6 (5-round 3-LLM design review complete: Neon 0C/0H/0M/0L APPROVE, Opus 5.5 0C/0H/0M/2L APPROVE, GPT-6.2 Sol R5 findings resolved below; verified empirically in Phase 2 + full 3-LLM code review).
Official Name: **Alien-H** (for humans), an optional Rust/Swift-inspired braces surface syntax (`.al`) that transpiles bidirectionally with canonical S-expression Alien (`.aln`).
Owner: Alien Core / Tooling (`alien surface-syntax`)
Scope: Pure-Alien `--caps none` Wasm32-clean opt-in library `lib/surface/*.aln` (including `surface.alien_h` string-in/string-out facade and `lib/surface/alien_h_wasm.aln` browser Wasm32 playground C-ABI bridge), standalone CLI `build/alien-surface`, integrated CLI `.al` hook in `build/alien` (Linux verified `/proc/self/exe`; zero extra syscalls/allocations on non-`.al` paths), and Pure-Alien test suite under `tests/surface/`.
Canonical IR / S-expression syntax: `.aln` remains the single canonical representation for `alien-compiler`, `alien-lean`, `alien-verify`, `alien-fmt`, and all machine/agent tooling.

## 1. Motivation & Hard Constraints

Alien's canonical S-expression syntax (`.aln`) is unambiguous, macro-friendly, and optimal for compilers, formal verification (`alien-lean`), and AI coding agents. Many human developers, however, prefer an Algol/Rust/Swift-style braces surface syntax when authoring or reading application code.

This design specifies **Alien-H** (`.al`, Alien Human Surface Syntax) and its bidirectional transpiler (`lib/surface/` + `build/alien-surface` + Wasm32 playground module):

- **Zero compiler (`src/`) edits and minimal bounded cost on `.aln` paths:** `src/` (`alien-compiler`) is strictly untouched. Inside `build/alien`, non-`.al` invocations execute zero extra argv scans, zero extra syscalls, and zero extra heap allocations: only two `opts` lookups + 3-byte `string-eq-at` suffix checks (`opts["file"]` and `opts["jit-aln"]`) after `xac-parse-args-loop` (when `--help` is absent). Paired before/after `-O0` and `-O1` `.aln` compile-time measurements are verified directly via the test suite and verification command.
- **Zero Perf-Guard budget raises (`bench/perf_guard/budgets.json` untouched):** The pure `--caps none` transpiler core lives under opt-in **`lib/surface/`** (`size.lib.loc = 1,850,000`; live `1,789,401`, leaving `60,599` LOC headroom below base and `97,599` below the 2% ceiling), mirroring `build/alien-mvc` (`Makefile:702`) and `build/alien-pkg` (`Makefile:715`). Only the thin driver `tools/xa_surface.aln` (~200 LOC), the in-process `.al` hook in `tools/xa_cli.aln` + `tools/alien_cli/xa_cli_{compile,compile_b,bundle}.aln` + `tools/tv/alien_tv_driver.aln` (~85 LOC; `tools/alien_cli/xa_cli_core.aln` is at its 3,000-line cap and stays untouched), and `tools/xa_run_tests.aln` wiring (~15 LOC) sit in `tools/` (~300 LOC total out of `1,898` LOC remaining headroom under the `520,009` ceiling). Every `lib/**/*.aln` file stays `<= 2,000` LOC (target `<= 1,400`), every `tools/**/*.aln` file stays `<= 3,000` LOC, and every function stays `<= 150` LOC (target `<= 80`).
- **100% Pure-Alien (`ZERO defvar/setq/while`):** All surface-syntax library, CLI, and test modules are Pure `.aln` using tail-recursive loops, `!strbuf`, and HAMT `map` lookups. All tests under `tests/surface/` are Pure `.aln` (generating `.al` fixtures programmatically inside isolated temp directories so `size.tests_non_aln.loc` stays `+0`).
- **Optional `build/alien-surface` build target:** In this wave, `Makefile` adds `build/alien-surface` and `test-surface` without modifying the 17-tool `tools:` list (avoiding `[TOOL-COUNT]` drift). `README.md` adds only the mechanical 1-token `lib/surface/` directory-layout link required by `sync-doc-links --check` (`[LAYOUT-DIR-DOC]`, mirroring `8421e7138f` for `lib/otel/`), while all human-written `README.md` highlights, changelog, tutorial, and `tools:` updates are handed off to `alien docs` immediately after landing. Both `make test-surface` and `tools/xa_run_tests.aln` explicitly declare/build `build/alien-surface` so tests never fail on a missing binary.

## 2. Core Architecture & End-to-End Workflows

### Workflow 1: Standalone bidirectional CLI (`build/alien-surface`)

- `alien-surface to-aln <in.al> [--out <out.aln>] [--sourcemap <out.al.map>] [--check]`
  Parses `<in.al>`, lowers `.al` authoring sugar, emits formatted `.aln` (to `--out` or stdout), and optionally writes an `ALMAP1` source map (`--sourcemap` REQUIRES `--out <out.aln>` so the map binds to a named, verifiable generated snapshot; passing `--sourcemap` without `--out` fails closed with exit code `1`). `--check` validates `.al` syntax and static lowering rules with zero output files.
- `alien-surface from-aln <in.aln> [--out <out.al>] [--verify]`
  Reads `<in.aln>` with the One-Reader-compliant span/comment/raw-lexeme S-expression reader (`lib/surface/sexpr.aln`), pretty-prints to idiomatic `.al` using an exact-shape bijection whitelist plus raw `sexp("...")` fallback, and writes to `--out` or stdout. `--verify` (and the corpus test suite) asserts bit-exact round-trip equality via `ast-exact-eq` and canonical `format-program` equality before emitting.
- `alien-surface check <in.al>`
  Shorthand for `to-aln <in.al> --check`.
- `alien-surface map-errors --map <file.al.map> [--plain] [--json-diag] [--json-warnings]`
  Reads compiler diagnostics (or warning JSON) on stdin, verifies BOTH `ALMAP1` SHA-256 digests and snapshot line-index bounds against the on-disk snapshots, remaps covered spans, synthetic loop labels, unique declaration notes, and first-use parity notes to `.al` coordinates, and writes remapped diagnostics to stdout.

### Workflow 2: Bit-exact lossless round-trip invariant

For every syntactically valid Alien `.aln` source file `S` accepted by `parse-lisp`:

```
let S' = to-aln(from-aln(S))
assert ast-exact-eq(parse-lisp(S'), parse-lisp(S))
assert equal(format-program(parse-lisp(S')), format-program(parse-lisp(S)))
```

Where `ast-exact-eq(a, b)` is a custom heap-stack (no 512-depth recursion limit) structural comparator (separate from canonical `format-program` serialization) that checks:

- Lists and vectors recursively element-by-element (preserving exact arity, dotted pairs, and list-vs-atom distinction).
- Every `f64` leaf (top-level, inside lists, inside quoted forms, and inside vectors) by **`(= (f64->bits x) (f64->bits y))`**, catching IEEE-754 signed-zero corruption (`-0.0` vs `0.0`) and `NaN` bit differences that Alien's `equal` predicate conflates.
- Exact `format-program` string equality (checked separately from structural `ast-exact-eq`, matching `xac-rc-same` at `tools/xa_cli.aln:471`), additionally distinguishing `|nil|` (symbol) from `nil` (empty list) and preserving exact canonical printed forms.
- Exact overflow float preservation: `lib/surface/sexpr.aln` captures the **verbatim raw source lexeme** of every numeric atom (e.g., `1e309`, `-1e309`, `-0.0`, `+1.25`). Because `format-sexp` prints `1e309` as `inf` (which `parse-lisp` reads back as a symbol, not a float), `from-aln` NEVER formats float values through `format-sexp`; it emits verbatim numeric tokens directly (using `sexp("...")` for reader-valid forms like `+1.25` that `.al` float literals do not accept).
- **Correct-by-construction single-fallback guarantee:** `lib/surface/print.aln` uses a deterministic single-pass exact-shape whitelist for subform fallbacks, and then runs at most ONE post-print `to-aln` + structural `ast-exact-eq` safety check per top-level form (strictly `O(output)`; stock `format-program` is run separately in `--verify` and the test suite rather than inside the mandatory per-form check, avoiding stock `format-program`'s known superlinear layout-fit cost on adversarial deep strings). If `to-aln` raises ANY error OR structural `ast-exact-eq` mismatches, that top-level form falls back immediately (in a single step, `<= 2` prints total) to `sexp("...")` raw transport, guaranteeing the round-trip invariant by construction.

### Workflow 3: Optional integrated `.al` CLI hook in `build/alien`

No new `.al`-only subcommands (`run`, `build`) are added to `build/alien`. Users invoke `build/alien`'s canonical flags:

- `build/alien --file app.al --run main`
- `build/alien --file app.al --bin app`
- `build/alien --file app.al --check-only`

When `--help` is absent and `opts["file"]` or `opts["jit-aln"]` ends with `".al"` (checked BEFORE `xac-mat-keys`), `build/alien` enforces the strict v1 `.al` Mode Allowlist fail-closed, locates the sibling `alien-surface` via verified OS `/proc/self/exe` (on Linux; disabled fail-closed with exit code `3` on hosts lacking a verified process-image primitive without `src/` edits, where standalone `build/alien-surface` remains fully supported), transpiles into a private mode-`0700` per-invocation temporary directory (`xac-mktemp-dir "xa_surface"`, unconditionally deleted via `xac-rm-temp-dir`), preserves sibling `.aln` imports and output-vs-input aliasing checks against the original `.al` path, and remaps compile-stage diagnostics while leaving user-program runtime stdio completely untouched (full contract in Section 8.2).

## 3. Lexical Structure, Trivia, Identifiers & Literals

### 3.1 Comments, Shebangs & Pragma-Safe Trivia Preservation

Because `from-aln` reads `.aln` source using our One-Reader-compliant span/comment-preserving S-expression reader `lib/surface/sexpr.aln`, trivia ownership is defined explicitly:

- **Byte-0 shebang (`#!...`):** Recognized ONLY at byte offset `0` of a complete file (matching `src/xa_stdlib.aln:654-657`; never recognized in fragment mode inside `sexp("...")`). Preserved verbatim at byte `0` in both directions.
- **Line comments and docblocks (bijective prefix table):**
  - `;;;;` banner in `.aln` <-> `//!;` banner in `.al`
  - `;;;` file/section comment in `.aln` <-> `//!` comment in `.al`
  - `;;` docblock directly above a top-level or `module`-level definition (including tool pragmas `;; @opt-hot` and `;; lint:allow-long-fn`) <-> `///` docblock in `.al`
  - Other `;;` lines (interior or detached) <-> `//;` in `.al`
  - `;` comment in `.aln` <-> `//` comment in `.al`
- **Block comments (`/* ... */`):** Supported in `.al` (nested block comments permitted) for human authoring. Lowered to `;` line comments in `.aln` (this spelling normalization is explicitly distinct from AST-lossless equality).
- **Attachment ownership & pragma safety:**
  - Leading comments and meaningful blank lines before top-level forms, `module` members, and block statements attach to that form/statement and emit directly above it. Lifted `loop` helpers emit *before* the enclosing function's attached `;;` docblock / `;; @opt-hot` / `;; lint:...` lines so pragmas stay attached to the user function.
  - Trailing end-of-line comments on top-level forms and block statements attach as trailing comments and emit at the end of the corresponding line.
  - EOF comments after the final top-level form attach to the module footer and emit verbatim at EOF.
  - **Pragma-safe interior comment rule:** In `to-aln` (`.al -> .aln`), trailing comments after `;` and `}` stay trailing on their owning form/statement, and any remaining interior comments (e.g., between keywords, generics, parameters, or call arguments) are hoisted above the enclosing declaration or statement (never silently dropped) with inline-pragma neutralization so hoisted/inline `@opt-hot` or `lint:` remarks can never activate as whole-line directives. In `from-aln` (`.aln -> .al`), any form containing an interior `;` comment is preserved verbatim via `sexp("...")` passthrough so both exact comment placement and active/inert pragma targets remain 100% invariant.

### 3.2 Identifiers, Case Folding, Backticks & Qualified Names

- **Plain identifiers:** `[A-Za-z_][A-Za-z0-9_]*` map 1:1 with **zero snake-to-kebab mangling** (preserving real Alien underscore names like `test_*`, `extern-c` C-ABI symbols, and `lib/` underscore helpers without mangling collisions). Hyphenated Alien stdlib/struct/vector names (e.g., `` `make-point` ``, `` `string-find` ``, `` `read-file` ``, `` `f64-vec` ``, `` `poly-blep` ``) are written via backtick raw identifiers with zero ambiguity.
- **ASCII case-folding & value-namespace collision diagnostic:** Alien's reader folds ASCII uppercase to lowercase on ALL symbols (including `|Point|` -> `point`). `.al` documents this prominently and performs a targeted value-namespace check:
  - Track ONLY **value-namespace declarations** visible in the current file/module (functions, `const`s, and `enum`/`data` variant constructors; NEVER `struct`, `type`, `newtype`, or `trait` names, which inhabit the type namespace, so `fn norm(point: Point)` is 100% legal). Note: value names introduced exclusively via unqualified wildcard `import <mod>;` of an external `.aln` module are outside single-file visibility and are not checked by this local lint.
  - Emit a transpile-time error ONLY when a local binder (`let`, param, `match` binding) shadows an in-scope value declaration with the same ASCII-folded name AND an expression inside that binder's scope writes that identifier with a **different ASCII case** matching the shadowed outer declaration (catching `let circle = Circle(1.0); Circle(2.0)` with zero false positives on `fn norm(point: Point)` or unused constructor names).
- **Qualified module members (`alias::member`):** Maps 1:1 to `alias/member` (e.g., `str::trim` <-> `str/trim`). On `from-aln`, a symbol `sym` splits into `alias::member` ONLY when `sym` contains exactly one `/`, both segments are non-empty plain non-keyword `.al` identifiers, and rejoining `alias + "/" + member` equals `sym` byte-for-byte.
- **Backtick raw identifiers (`` `...` ``):** Escape any Alien symbol containing hyphens, operator chars, spaces, keywords, or special characters (e.g., `` `string-find` ``, `` `f64+` ``, `` `->` ``, `` `match` ``, `` `nil` ``, `` `NIL` ``). Decoding inside `` `...` `` supports standard escapes: `` \` ``, `\\`, `\n`, `\r`, `\t`, and `\xHH` (two hex digits for arbitrary bytes); raw unescaped LF/CR inside backticks is rejected.
- **`.aln` symbol bar-escaping rules (superset of `xa-std-sym-needs-bar`):**
  1. First, **ASCII-fold uppercase `A-Z` to lowercase `a-z`** on the decoded symbol string `s` (matching Alien's reader case-folding so `` `NIL` `` normalizes to `"nil"` BEFORE deciding whether bars are required, emitting `|nil|` instead of bare `NIL`).
  2. Emit bar-escaped `|...|` (escaping `\` as `\\` and `|` as `\|`) iff folded `s` matches `src/xa_stdlib.aln:670-704` (`xa-std-sym-needs-bar`: empty `""`, `"."`, `"nil"`, leading `#`, parses as an Alien number, or contains `|`, `\`, or reader delimiter/whitespace bytes `9, 10, 13, 32, 34, 39, 40, 41, 44, 59, 96`), OR (our strict safety superset for clean text emission) contains non-printable ASCII control bytes `< 32` or `127`. Non-ASCII UTF-8 bytes and leading `:` (such as `:foo`) are NOT spuriously bar-escaped.
  - This guarantees value-preserving round-tripping through `parse-lisp` for every Alien symbol including `` `NIL` `` -> `|nil|`, `` `c\\d` `` -> `|c\\d|`, control bytes, and non-ASCII UTF-8.
- **Reserved `.al` keywords:**
  `pub`, `fn`, `let`, `let_par`, `par_let`, `const`, `struct`, `enum`, `newtype`, `type`, `trait`, `impl`, `module`, `import`, `export`, `extern`, `on_error`, `test`, `if`, `else`, `otherwise`, `match`, `cond`, `case`, `loop`, `do`, `true`, `false`, `nil`, `where`, `as`, `dyn`, `record`, `with_arena`, `catch_return`, `if_some`, `when_some`, `if_match`, `when_match`, `values`, `sexp`.

### 3.3 Literals & Maximal-Munch Lexical Rules

- **Lexer contract:** `lib/surface/lex.aln` is single-pass maximal-munch with zero parser feedback. Context-dependent token splitting (`>>`, `>=`, `||`) and adjacent-span assembly (`-42`, `!fs-ro`) happen cleanly in the parser using exact byte spans (`tok.end == next.start`).
- **Integers:** Decimal (`0`, `42`), hex (`0xFF`), binary (`0b1010`), optional `_` digit separators. Decimal integer tokens emit verbatim (stripping `_`); hex and binary literals accumulate via arbitrary-precision Alien `int` arithmetic with a maximum single-literal digit cap of **4,096 digits** (rejecting pathological multi-megabyte hex/bin literals fail-closed).
- **Negative literals (parser-level byte adjacency):** Under the maximal-munch lexer, `-42` lexes as `TOK_MINUS` + `TOK_INT("42")` (so `a-42` and `1-2` remain binary subtraction). In **prefix expression position**, when `TOK_MINUS` is immediately byte-adjacent (`minus.end == num.start`) to `TOK_INT` or `TOK_FLOAT` AND NOT followed by ANY Level 11 postfix operator (`.`, `(`, `[`, `|>`), the parser folds it into the negative numeric literal `-42` / `-0.0`. If followed by a postfix operator (e.g., `-1.abs()` or `-2 |> abs`), `-` parses uniformly as Level 10 unary prefix (`-(1.abs())`, `-(abs(2))`), matching `-x |> abs` (`(-2) |> abs` passes `-2`). Writing `-(42)` parses as unary call `(- 42)` (preserving exact AST distinction between literal `-42` and call `(- 42)`).
- **Floats (`f64`):** `[0-9]+(\.[0-9]+)?([eE][+-]?[0-9]+)?` (must contain `.` or `e`/`E`). Emitted **verbatim** from the source slice (stripping `_` only if present) so `-0.0`, `1e309`, `-1e309`, and Ryu shortest-representation literals preserve exact `f64->bits`. Leading-`+` floats from `.aln` (`+1.25`) round-trip via `sexp("...")`.
- **Strings:** `"..."` supporting standard Alien escapes (`\n`, `\r`, `\t`, `\\`, `\"`, `\xHH`), preserving raw UTF-8 bytes verbatim.
- **Booleans & `nil` (unconditionally shadow-proof `true`):**
  - `false` and `nil` lower to `nil` in expression position (`from-aln` prints `nil` canonically as `nil`).
  - **Unconditionally shadow-proof `true`:** Authored `true` in `.al` ALWAYS lowers to **`(quote t)`** (verified live: evaluates to truthy `t` and passes `--strict-types` with type `bool` even when `t` is shadowed by a local `let`, file `def`, `:only (t)` import, wildcard import, or macro).
  - In `from-aln`: `(quote t)` prints as `true` (lowering back to `(quote t)`), while bare `t` prints as plain identifier `t` (lowering back to bare `t`), guaranteeing 100% AST-exact round-tripping in EVERY scope (including binder `(def- poly-blep ((t f64)) ...)` -> `` fn `poly-blep`(t: f64) ``!) with zero shadow heuristics.
- **Keywords:** `:foo` (and `` :`raw-key` `` for hyphenated/reserved keys). In **evaluated expression position**, `:foo` lowers to `':foo`. In **record type, record literal key, record pattern key, and `case` key positions**, `:foo` lowers to bare `:foo` (or `':foo` inside `(map ':foo v)` per Alien's record literal syntax).
- **Quoted symbol / datum literals:** `'sym`, `` '`raw-sym` ``, `'#[...]` (explicitly quoted datum vector, distinct from bare `#[...]`).

## 4. Formal Type, Effect & Refinement Grammar

Every `.aln` target type/effect/refinement form below has been empirically verified with `./build/alien --lib-dir lib --check-only` (including semantic call-site tests).

### 4.1 Type Operator Precedence (Highest to Lowest)

1. **PrimaryType:**
   - Named atoms: `i64`, `u64`, `f64`, `int`, `num`, `bool`, `str`, `sym`, `any`, `list`, `vec`, `map`, `fn` (bare gradual callable type), type vars (`a`), length vars (`N`), alias-qualified types (`mod::T`).
   - Singleton symbol type: `'ok`, `` '`not-found` ``.
   - Generic / length-indexed application: `Name<TypeArg, ...>` or `Name<TypeArg; LenExpr>` (e.g., `list<i64>`, `vec<i64>`, `vec<i64; 4>`, `map<str, i64>`, `Option<Result<i64, str>>`, and packed vectors via exact backtick names `` `f64-vec`<N> ``, `` `i64-vec`<N> ``, `` `i32-vec`<N> ``, `` `f32-vec`<N> ``, `` `u8-vec`<N> `` -> `(f64-vec N)`, etc.; zero snake-to-kebab mangling).
   - **Structural record type (verified optional field syntax):**
     - Closed: `record { :k1: T1, :k2?: T2 }` <-> **`(record (:k1 T1) (:k2 :opt T2))`** (optional `:k2?: T2` emits `(:k2 :opt T2)`, NEVER `(:k2? T2)`).
     - Open: `record { :k1: T1, :k2?: T2, .. }` <-> **`(record (:k1 T1) (:k2 :opt T2) &open)`**.
     - Supports raw keys `` :`max-retries`: i64 `` and `` :`max-retries`?: i64 ``. Same optional-field syntax applies to `!record { ... }` and `&record { ... }`. Both record types and record patterns enforce stock Alien's record keyword restriction (`xa-rec-key-byte-ok-p`: printable ASCII `33..126` excluding whitespace and `` ( ) | " ' ; ` \ ``).
   - Tuple type: `(T1, T2, ...)` -> `(tuple T1 T2 ...)`; single grouped type `(T)` -> `T`.
   - Multi-value return type (valid in function return-type position): `values(T1, T2, ...)` -> `(values T1 T2 ...)`.
   - **Refinement types (matching Alien's exact 2-element vs 3-element syntax):**
     - Named-binder refinement type (for `type`, `newtype`, and general refined type slots): `(BaseType as var where pred)` <-> `(BaseType var pred)` (e.g., `(i64 as n where n > 0)` <-> `(i64 n (> n 0))`).
     - Return-position refinement type (valid ONLY after `->` in function headers): `(BaseType where pred)` <-> `(BaseType pred)` using Alien's implicit `result` binder (e.g., `-> (i64 where result >= 0)` <-> `-> (i64 (>= result 0))`).
   - Raw type escape: `sexp("...")`.
2. **PrefixType (right-associative; repeated `&&` nested borrows do NOT exist in Alien and are rejected fail-closed):**
   - Nullable: `?T` <-> `(? T)`.
   - **Unique/affine (`!`)** (strictly matching Alien's verified single-symbol and parameterized forms; arbitrary `(! T)` is invalid in Alien and rejected fail-closed):
     - Bare single-symbol: `!vec` <-> `!vec`, `!map` <-> `!map`, `!strbuf` <-> `!strbuf`, `` !`i64-vec` `` <-> `!i64-vec`, `` !`f64-vec` `` <-> `!f64-vec`, `` !`i32-vec` `` <-> `!i32-vec`, `` !`f32-vec` `` <-> `!f32-vec`, `` !`u8-vec` `` <-> `!u8-vec`.
     - Parameterized: `!vec<T>` <-> `(!vec T)`, `!vec<T; N>` <-> `(!vec T N)`, `!map<K, V>` <-> `(!map K V)`, `` !`f64-vec`<N> `` <-> `(!f64-vec N)`, `` !`i64-vec`<N> `` <-> `(!i64-vec N)`, `` !`i32-vec`<N> `` <-> `(!i32-vec N)`, `` !`f32-vec`<N> `` <-> `(!f32-vec N)`, `` !`u8-vec`<N> `` <-> `(!u8-vec N)`, `!record { :k1: T1, :k2?: T2 }` <-> `(!record (:k1 T1) (:k2 :opt T2))`.
   - **Borrowed (`&`)** (strictly matching Alien's verified single-symbol and parameterized forms; arbitrary `(& T)`, `(&open-record ...)`, and nested `&&T` do NOT exist in Alien and are rejected fail-closed):
     - Bare single-symbol: `&vec` <-> `&vec`, `&map` <-> `&map`, `&strbuf` <-> `&strbuf`, `` &`i64-vec` `` <-> `&i64-vec`, `` &`f64-vec` `` <-> `&f64-vec`, `` &`i32-vec` `` <-> `&i32-vec`, `` &`f32-vec` `` <-> `&f32-vec`, `` &`u8-vec` `` <-> `&u8-vec`, `&Name` <-> `&Name` (single-symbol borrowed struct/newtype, e.g., `&Buf`, `&Point`).
     - Parameterized: `&vec<T>` <-> `(&vec T)`, `&vec<T; N>` <-> `(&vec T N)`, `&map<K, V>` <-> `(&map K V)`, `` &`f64-vec`<N> `` <-> `(&f64-vec N)`, `` &`i64-vec`<N> `` <-> `(&i64-vec N)`, `` &`i32-vec`<N> `` <-> `(&i32-vec N)`, `` &`f32-vec`<N> `` <-> `(&f32-vec N)`, `` &`u8-vec`<N> `` <-> `(&u8-vec N)`, `&record { :k1: T1, :k2?: T2 }` <-> `(&record (:k1 T1) (:k2 :opt T2))`, `&record { :k1: T1, .. }` <-> `(&record (:k1 T1) &open)`.
   - Dynamic trait object: `dyn Trait` / `dyn Trait<Args>` <-> `(dyn Trait)` / `(dyn (Trait Args...))` (e.g., `dyn Source<!fs-ro>` <-> `(dyn (Source !fs-ro))`).
3. **CallableType:**
   - `fn(A1, A2, ...) [CallableEffects] -> RetTypeNoUnion` <-> `(fn (A1 A2 ...) RetType [CallableEffects])`
   - **Key disambiguation rule:** Effects on a callable **type** appear **BEFORE `->`** (e.g., `fn(i64) !io -> i64`, `fn(i64) (!io !fs) -> i64`, `fn(i64) !pure -> i64`, `fn(i64) () -> i64`), NEVER after `-> RetType`. Thus in `fn mk() -> fn(i64) !io -> i64 { ... }`, `!io` unambiguously belongs to the returned callable, whereas in `fn mk() -> fn(i64) -> i64 !io { ... }`, `!io` unambiguously belongs to `mk`.
   - `RetTypeNoUnion` binds tighter than `|`, so `fn(i64) -> i64 | str` parses as `(or (fn (i64) i64) str)`.
4. **UnionType (lowest):**
   - `TypeNoUnion ('|' TypeNoUnion)+` <-> `(or T1 T2 ...)`.
   - **`TypeNoUnion` slots:** Lambda parameter annotations (`|x: TypeNoUnion| ...`) and `match` type patterns (`p: TypeNoUnion`) parse `TypeNoUnion` ONLY; union types in those two slots MUST be parenthesized (`|x: (i64 | str)| body`, `x: (i64 | str) => ...`).

### 4.2 Effects & Exact Canonical Preservation

- Effect syntax accepts ANY `!name` token (assembled from adjacent `!`, identifier, and `-` spans), covering all 12 built-in Alien capabilities from `src/xa_comp_caps.aln` (`!io`, `!fs`, `!fs-ro`, `!fs-rw`, `!net`, `!exec`, `!try`, `!trace`, `!actors`, `!jit`, `!dyn`, `!ffi`) plus effect variables (`!e`, `!e1`, ...).
- **Pure functions vs pure callable types (verified live):**
  - On `def`/`def-` function headers, pure functions **omit effects** (`!pure` is removed on `def`/`def-` headers in `alien-compiler`; writing `!pure` on a `fn`/`pub fn` header is rejected).
  - On **callable types**, BOTH `fn(A) !pure -> R` <-> `(fn (A) R !pure)` AND `fn(A) () -> R` <-> `(fn (A) R ())` are valid Alien syntax and preserved 1:1.
- **Exact single vs grouped preservation:**
  - Single bare effect: `!io` <-> `!io`.
  - Grouped effect list: `(!io !fs)` <-> `(!io !fs)`, and 1-element list `(!fs)` <-> `(!fs)` (multi-effect headers always use parens because Alien rejects unparenthesized `!io !fs`).
- **Fixed unambiguous function header order:**
  `[pub] fn name<TypeLenEffParams>(params) [-> RetType] [Effects] [where TraitBounds] { body }`
  - Inline return refinements are ALWAYS parenthesized inside `RetType`: `-> (i64 where result >= 0)`.
  - Unparenthesized `where` after `[Effects]` is EXCLUSIVELY for generic `:where` trait & associated-type bounds (e.g., `where Convert<a, b>, Elem<c> == i64`).

### 4.3 Contextual Token Splitting & Length Expressions

- **Inside angle-bracket lists `<...>`:
  - `TOK_SHR` (`>>`) splits into two `>` tokens (`Option<Result<i64, str>>`, `list<dyn Source<!fs-ro>>`, `!vec<list<i64>>`).
  - `TOK_GE` (`>=`) splits into `>` followed by `=` (`let x:vec<i64>=[];`).
- **At lambda close/open boundary:** When closing a lambda parameter list and encountering `TOK_OROR` (`||`), split `||` into the outer lambda's closing `|` followed by an inner lambda's opening `|` (so `|x:i64||y| x` parses cleanly; `from-aln` always emits a space `|x: i64| |y| x`).
- **Repeated borrow `&&` in prefix type position:** Explicitly **rejected** with a clear diagnostic (`nested borrow types are not supported in Alien`); `TOK_ANDAND` is NOT split in type position.
- **In effect positions** (function header `[Effects]`, `fn(...) [CallableEffects] ->`, `dyn Trait<...>`, `loop ... [Effects]`, `(!...)` groups), the parser assembles `!` + adjacent identifier/`-` tokens (`tok.end == next.start`) into `!fs-ro`, `!fs-rw`, etc., while in expression position `!a-b` continues to parse as `(- (not a) b)`.
- **Inside vector length annotations** (`vec<T; LenExpr>`, `` `f64-vec`<LenExpr> ``), `LenExpr` parses additive/multiplicative/primary integer expressions (`N`, `N + 1`, `2 * M`, `(N + 1)`) stopping at `>`, `>>`, `>=`, or `,`.

## 5. Top-Level Forms, Modules & Authoring Sugar

Every `.aln` target form below has been empirically verified with `./build/alien --lib-dir lib --check-only` (and `--out-obj` / linked execution for FFI).

### 5.1 Core Top-Level Forms (1:1 Bijective)

1. **Private and public functions (`def-` / `def`):**
   - Private by default (matching Rust and `AGENTS.md` closed-world `def-` best practice):
     `fn add(x: i64, y: i64) -> i64 { x + y }` <-> `(def- add ((x i64) (y i64)) -> i64 (+ x y))`
   - Parameter refinement: `fn pos(x: i64 where x > 0) -> i64 { x }` <-> `(def- pos ((x i64 (> x 0))) -> i64 x)`
   - Public export:
     `pub fn main() -> i64 !io { print("hi"); 0 }` <-> `(def main () -> i64 !io (print "hi") 0)`
   - Generic / length / effect / where:
     `pub fn fetch_or<a, !e>(st: a, k: str, d: str) -> str !e where Store<a, !e> { ... }`
     <-> `(def (fetch_or a !e :where (Store a !e)) ((st a) (k str) (d str)) -> str !e ...)`
   - Legacy `defun` and `defun-local` forms fall back to `sexp("...")` in `from-aln` so their original head symbol is 100% preserved.
2. **Structs (`struct`):**
   - `struct Point { x: f64, y: f64 }` <-> `(struct Point (x f64) (y f64))`
   - Refined field invariant: `struct Range { lo: i64 where lo >= 0 }` <-> `(struct Range (lo i64 (>= lo 0)))`
   - Legacy `defstruct` falls back to `sexp("...")`.
3. **Algebraic data types (`enum` <-> `data`):**
   - `enum Option<a> { Some(v: a), None() }` <-> `(data (Option a) (Some (v a)) (None))`
   - Bare symbol variants omit `()`: `enum MyData { Nums(xs: list<i64>), EmptyData }` <-> `(data MyData (Nums (xs (list i64))) EmptyData)` (exact AST distinction between `(None)` list and `EmptyData` symbol).
4. **Newtypes & type aliases (`newtype`, `type`):**
   - `newtype UserId = i64;` <-> `(newtype UserId i64)`
   - Refined newtype: `newtype Port = (i64 as p where p >= 1 && p <= 65535);` <-> `(newtype Port (i64 p (and (>= p 1) (<= p 65535))))`
   - `type Score = i64;` <-> `(type Score i64)`
   - Refined alias: `type Pos = (i64 as n where n > 0);` <-> `(type Pos (i64 n (> n 0)))`
5. **Traits & impls (`trait`, `impl`):**
   - `trait Show<a> { fn show(self: a) -> str; }` <-> `(trait (Show a) (show ((self a)) -> str))`
   - `impl Show<Point> { fn show(self: Point) -> str { ... } }` <-> `(impl (Show Point) (def show ((self Point)) -> str ...))`
   - Generic / where impl: `impl<a> Show<list<a>> where Show<a> { fn show(self: list<a>) -> str { ... } }` <-> `(impl (a :where (Show a)) (Show (list a)) (def show ((self (list a))) -> str ...))`
   - **Visibility rule inside `trait` and `impl`:** Inside `impl`, `fn` emits `(def ...)` (trait methods in Alien `impl` blocks use `def`, never `def-`; `pub fn` inside `impl` is rejected); inside `trait`, abstract signatures use `fn name(...) -> R;` -> `(name (...) -> R)`. Multi-supertraits, associated types, and default methods matching canonical Alien shapes are supported; any unusual trait/impl shape falls back to `sexp("...")`.
6. **Modules, imports, exports, C FFI (`module`, `import`, `export`, `extern`):**
   - `module math { export { add }; pub fn add(x: i64, y: i64) -> i64 { x + y } }` <-> `(module math (export add) (def add ((x i64) (y i64)) -> i64 (+ x y)))`
   - `import str;` <-> `(import str)`
   - `import str as s;` <-> `(import str :as s)`
   - `import str { trim, `starts-with` };` <-> `(import str :only (trim starts-with))`
   - **v1 scope note:** `import` resolves `.aln` modules via `--lib-dir` and `dirname(<entry>)` (multi-file `.al`-importing-`.al` is deferred to v2 and documented explicitly).
   - `export { add, sub };` <-> `(export add sub)`
   - `extern "C" "llabs" fn `c-llabs`(x: i64) -> i64;` <-> `(extern-c c-llabs "llabs" ((x i64)) -> i64)` (C prototype `long long llabs(long long)`, whose foreign ABI width matches Alien `i64` on 64-bit LP64 Linux/macOS targets, verified in Section 10 with a preflight-gated linked call on `-5000000000`!).
   - `export "C" "api_add" `my-add`(a: i64, b: i64) -> i64;` <-> `(export-c "api_add" my-add ((a i64) (b i64)) -> i64)`
   - `export "C" "api_add2" `my-add`(a: i64, b: i64) -> i64 on_error -1;` <-> `(export-c "api_add2" my-add ((a i64) (b i64)) -> i64 :on-error -1)`
7. **Unified total raw S-expression escape hatch (`sexp("...")`):**
   - Valid in **all five syntactic positions**: top-level, block statement, expression, pattern, and type.
   - v1 provides **ONLY the byte-safe string transport `sexp("...")`** (no raw brace mode).
   - **Fragment-mode validation:** Decodes standard `.al` string escapes (`\"`, `\\`, `\n`, `\r`, `\t`, `\xHH`), then parses the decoded bytes with `lib/surface/sexpr.aln` in **fragment mode** (`#!` at byte 0 is NOT treated as a shebang; rejects empty payloads, multi-datum payloads, `#(a . b)`, and dangling `'`; must yield **exactly 1** valid Alien S-expression datum).
   - **Safe boundary emission (including lone `.` and top-level `#!`):**
     - If the decoded single datum is the bare symbol `.`, emit it as **`|.|`** so `#[a, sexp("."), b]` emits valid `#(a |.| b)` rather than rejected `#(a . b)`.
     - At byte 0 of the emitted `.aln` file (when no file-level shebang is present), if a top-level `sexp("...")` fragment begins with `#!`, prepend a leading newline so `parse-lisp` does NOT strip it as a file shebang.
     - Ensure leading/trailing whitespace separation from adjacent tokens AND append a newline (`\n`) whenever the decoded fragment ends with a `;` line comment so the comment can never swallow subsequent generated `)` syntax.

### 5.2 Deterministic Authoring Sugar (`.al -> .aln`)

1. **Constants (`const` / `pub const`):**
   - `const MAX: i64 = 100;` lowers to `(def- MAX () -> i64 100)`; `pub const MAX: i64 = 100;` lowers to `(def MAX () -> i64 100)`.
   - **Per-scope pre-pass, explicit module import/export, & evaluated-only rewriting:** A single pre-pass collects `const` names per lexical scope (file scope and each `module` block independently, supporting forward references without leaking `module a`'s constants into `module b`). Unshadowed bare references `MAX` rewrite to `(MAX)` **strictly in evaluated expression position** (NEVER in pattern binders, `case` keys, or quoted datums). To reference a `pub const MAX` defined inside a same-file `module m`, the author MUST explicitly `export { MAX };` inside `module m` AND import `m` (`import m as m;` for `m::MAX` -> `(m/MAX)`, or `import m { MAX };` for `MAX` -> `(MAX)`), matching Alien's real module visibility rules with zero synthesized hidden imports/exports. Local shadowing (`let MAX = 1;`) wins over the constant; calling `MAX()` explicitly emits a clear diagnostic instructing bare `MAX`.
2. **Test blocks (`test`):**
   - `test basic_math { assert(add(2, 3) == 5); 0 }` lowers to public `(def test_basic_math () -> i64 ...)` (or `(def test_basic_math () -> i64 !io ...)` when declared `test basic_math !io { ... }`).
3. **Checked, hygienic, tail-recursive `loop`:**
   - Syntax: `loop go(p1: A1 = e1, p2: A2 = e2) -> RetType [!caps] { body }`
     - Initializers `e1, e2, ...` evaluate **sequentially left-to-right** (matching `let*`).
     - Optional `[!caps]` defaults to the enclosing function's declared effects (or pure inside `par_let`/`future` workers).
   - **Allowed enclosing scopes & provable namespace freshness (v1):** Permitted inside top-level and `module`-level `fn`, `pub fn`, and `test` functions ONLY in self-contained files containing **NO `import` statements** and **NO top-level or `module`-level `sexp("...")` forms** (and rejected inside `impl` methods, `trait` defaults, and top-level non-function positions). Excluding `import` and opaque top-level/`module`-level `sexp("...")` guarantees complete standalone visibility of the effective expanded namespace (zero external unqualified definitions, macros, or expression-macro references can ever collide with a generated `__al_loop_*` helper).
   - **Strict hygiene:** A single bottom-up scope walk (using HAMT `map` lookups, zero rescanning of nested bodies per loop) computes free variables (ignoring quoted datums, walking quasiquote unquotes, and rejecting `sexp("...")` inside liftable loop bodies). Helper name `__al_loop_<fn>_<name>_<idx>` is checked against ALL normalized (case-folded) declarations and lexical binders in scope, incrementing `<idx>` until completely fresh. Only references resolving by lexical identity to the loop binder are rewritten (respecting inner `let go = ...` shadowing).
   - **Sound binding-verified capture ownership & generic rules (v1):**
     - Every captured variable MUST be bound by an **explicitly type-annotated** enclosing parameter (`fn f(n: i64)`) or **explicitly type-annotated** `let` (`let n: i64 = ...`) whose **binding declaration's own type** belongs to the **verified non-affine capture subset** (NO override annotations on unannotated locals).
     - **Verified non-affine capture subset:** built-in value scalars (`i64`, `u64`, `f64`, `int`, `num`, `bool`, `str`, `sym`), non-unique containers (`list<T>`, `vec<T>`, `vec<T; N>`, `map<K, V>`, `tuple`, `record`, `?T`, `(T1 | T2)` whose element types recursively belong to the subset), borrowed types (`&T`, `&vec<T>`, `&strbuf`, `&record`, etc.), callable types (`fn(...)`), same-file `struct`/`enum` whose field types recursively belong to the subset, and same-file `type` aliases whose expanded RHS recursively belongs to the subset (with cycle rejection).
     - **Explicitly rejected fail-closed in v1:** Unannotated local captures, **all generic type variables `a`** (even unconstrained `a`, since Alien allows instantiating unconstrained `a` with affine `(!vec i64)`!), `!`-prefixed unique types, `newtype` names, unexpanded/imported `type` aliases and unknown `mod::T` names, and value-dependent/refinement types in loop captures or loop return types. Effect-polymorphic `<!e>` headers remain supported when referenced by the loop's emitted effect clause.
     - **Capture cap:** Maximum 64 captures per loop.
   - **Static tail-call verification & honest allocation semantics:** Every resolved reference to `go` inside `body` MUST be a direct call `go(a1, ...)` in **syntactic tail position** (tail of `body`, `if` branches, `cond`/`case`/`match` arm tails, `let`/`bind`/`do` tail; NEVER inside arithmetic, call arguments, closures, `with_arena`/`catch_return` non-tail wrappers, or first-class value position `map(go, xs)`, and nested loops may not jump to an outer loop in v1). Lowering introduces **zero synthesized closure object and zero capture container** and emits direct self-tail calls (verified O(1) stack at `100,000` iterations under a 1 MiB stack limit at `-O0` and `-O2`); low-level ABI boxing/guards at call boundaries remain governed by `alien-compiler`.
   - **Emission order & `ALMAP1` registration:** Lifted `(def- ...)` helpers emit **BEFORE** the enclosing function's attached `;;` docblock / `;; @opt-hot` / `;; lint:...` lines, and register a `loop` header record in `ALMAP1` so compiler errors remap back to `<fn> (loop <name>)`.

## 6. Statements, Blocks, Control Flow, Patterns & Expressions

### 6.1 Blocks, Bodies, Single-Expression Slots, `do`, `let`, `let_par`, `bind`, `par_let`

Block lowering explicitly distinguishes **body-list slots** from **single-expression slots**:

- **Body-list slots** (`fn`/`pub fn`/`lambda`/`let`/`let_par`/`par_let`/`bind`/`with_arena`/`catch_return`/`when_some`/`when_match`/`match` arms/`case` arms/explicit `cond` arms without `_`): statements splice directly into the enclosing form's multi-expression body (NO synthetic `(progn ...)` wrapper): `pub fn f() { a; b }` <-> `(def f () a b)`.
- **Single-expression slots** (`if` then/else branches, `if_some`/`if_match` branches, and nested `if` branches synthesized by `cond { ..., _ => default }`):
  - Single expression `{ e }` lowers directly to `e`.
  - Leading `let` / `let (a, b)` block `{ let x = 1; s2; tail }` lowers to the single expression `(let* ((x 1)) s2 tail)` / `(bind ...)`.
  - Multi-statement block without leading `let` (`{ a; b }`) wraps cleanly in **`(progn a b)`** (preserving ordered side effects and returning the final value; never emitting malformed `(if c a b d)`!).
- **Explicit `progn` (`do { e1; e2; ... }`):** `do { a; b }` <-> `(progn a b)`, `do { e }` <-> `(progn e)`, `do {}` <-> `(progn)`.
- **Sequential bindings (`let` -> `let*`):** Consecutive `let` statements in ONE block lower to ONE `(let* ((x e1) (y e2)) body...)`. Explicit nested `let*` uses a braced block `{ let y = 2; z }`, so `(let* ((x 1)) (let* ((y 2)) z))` prints as `{ let x = 1; { let y = 2; z } }` and round-trips 100% AST-exact.
- **Parallel bindings (`let_par` -> `let`):** `let_par { x = e1, y: i64 = e2 } { body... }` <-> `(let ((x e1) ((y i64) e2)) body...)`.
- **Multiple-value destructuring (`let (a, b) = e;` -> `bind`):** `let (a: i64, b: str) = f(); body...` <-> `(bind ((a i64) (b str)) (f) body...)` (destructures Alien multiple values `values`/`bind`, NOT `(tuple T1 T2)` vectors; legacy `mv-let` falls back to `sexp("...")`).
- **Parallel fork-join (`par_let` -> `par-let`):** `par_let { a = e1, b: i64 = e2 } { body... }` <-> `(par-let ((a e1) ((b i64) e2)) body...)`.
- **Block-statement termination rule (matching Rust):** `;` is optional after `}`-terminated block-like statements (`if`, `match`, `cond`, `case`, `loop`, `do`, `let_par`, `par_let`, `with_arena`, `catch_return`, `when_some`, `when_match`), required between other statements. **In statement position, a block-like statement ends immediately at its closing `}` and is NEVER continued by an infix or postfix token** (`-`, `[`, `(`, `.`, `|>`, etc.); therefore `{ if c { a } -1 }`, `match x { ... } [1, 2]`, and `do { f } (y)` unambiguously parse as TWO statements. To apply an operator or postfix call to a block-like expression, parenthesize it: `(if c { a } else { b }) - 1`. A trailing `;` with no final expression in `.al` emits `nil`; `from-aln` prints explicit `nil` tails explicitly.

### 6.2 Control Flow, `cond`, `case`, `match`, Lambdas & Special Blocks

- **Conditionals (`if`):** 3-operand `if c { a } else { b }` <-> `(if c a b)`; 2-operand `if c { a }` <-> `(if c a)` (distinct AST from `(if c a nil)`; multi-statement branches lower via the Section 6.1 single-expression slot rule).
- **Multi-way `cond` (unconditionally shadow-proof & lossless):**
  - **Authoring `_ => default`:** `cond { c1 => b1, c2 => b2, _ => default }` lowers **unconditionally to nested `(if c1 b1' (if c2 b2' default'))`**, where each arm lowers via the Section 6.1 **single-expression slot rule** (wrapping multi-statement `{ a; b }` arms in `(progn a b)` so `(if c (progn a b) d)` is always well-formed, 100% immune to shadowing of `t`/`else`/`otherwise`, and 100% exhaustive under `--strict-types`!).
  - **Explicit canonical `cond` clauses (bijective with `.aln`):** `cond { c1 => b1, t => default }` <-> `(cond (c1 b1) (t default))`, `cond { c1 => b1, else => default }` <-> `(cond (c1 b1) (else default))`, `cond { c1 => b1, otherwise => default }` <-> `(cond (c1 b1) (otherwise default))` (using body-list arm splicing). Thus `from-aln` prints `(cond (c1 b1) (t default))` as `cond { c1 => b1, t => default }` cleanly in ALL files (even those with shadowed `t` or wildcard imports), falling back to `sexp("...")` only for test-only 1-element clauses `(cond (x) ...)`.
- **Exhaustive `case` (separate unevaluated key grammar):**
  - `case expr { KeySpec => body, ... }`
  - `KeySpec` grammar (unevaluated datums, NOT expressions):
    - Single atom datum: `int`, `str`, keyword `:ident` / `` :`raw` ``, or plain/backtick symbol datum (`1 => a`, `get => a`, `:get => a`, `` `not-found` => a ``) -> `(1 a)`, `(get a)`, `(:get a)`.
    - Explicit 1-element or multi-element datum list: `(get) => a` -> `((get) a)`, `(else) => a` -> `((else) a)`, `(t) => a` -> `((t) a)`, `(:post, :put) => a` -> `((:post :put) a)`.
    - Catch-all clause: keyword arm `else => d` and authoring sugar `_ => d` BOTH lower to `(else d)` (Alien's `case` recognizes ONLY `t` and `else` as catch-alls, NEVER `otherwise`; rare `(case ... (t d))` falls back to `sexp("...")` in `from-aln`).
    - **Explicit transpile-time rejections:** Bare **atom** keys (including backticked atoms `` `t` `` / `` `else` `` / `` `ELSE` ``) folding to `t`, `else`, `true`, `false`, `nil`, and quoted `'sym` keys are rejected with a clear diagnostic instructing `(t)` / `(else)` 1-element list syntax (while the unquoted keyword catch-all arm `else => d` is accepted as the default clause `(else d)`).
- **Exhaustive `match` & pattern grammar:**
  - `match expr { Pattern [if guard] => body, ... }`
  - Pattern precedence (highest to lowest):
    1. PrimaryPattern: `_`, literals (`int`, `float`, `str`, `nil`, `true` / `t` as boolean truthy literal matching Alien `(match x (t 1) (_ 2))`, NOT a variable binder!, `'sym`, bare keyword `:foo` lowering to `':foo`), var binder `x` (excluding `t` and `true`), constructor `Some(p1, p2)`, `None()`, vector `#[p1, p2]`, record `record { :k1, :k2: p2 }` (preserving pun `(:k1)` vs explicit `(:k2 p2)`; optional record patterns `(:k :opt p default)` fall back to `sexp("...")` in v1), grouped `(Pattern)`, raw `sexp("...")`.
    2. TypePattern: `PrimaryPattern ':' TypeNoUnion` -> `(: p T)` (nested type pattern inside record field uses parens: `record { :a: (x: i64) }`).
    3. OrPattern: `TypePattern ('|' TypePattern)+` -> `(or p1 p2 ...)` (because `TypeNoUnion` forbids unparenthesized `|`, `_: i64 | Some(_) => 0` parses unambiguously as `(or (: _ i64) (Some _))`).
    4. `else => body` arm lowers to `(else body)` (preserving exact AST distinction from `_ => body` -> `(_ body)`).
- **Lambdas:**
  - Untyped or typed parameters (each param type uses `TypeNoUnion`; no effect clause on `lambda`, matching Alien `(lambda (params) [-> Ret] body...)`):
    - `|x, y| x + y` <-> `(lambda (x y) (+ x y))`
    - `|x: i64, y: (i64 | str)| -> i64 { x * 2 }` <-> `(lambda ((x i64) (y (or i64 str))) -> i64 (* x 2))`
    - `|| 42` <-> `(lambda () 42)`
  - Whenever a lambda declares `-> RetType`, its body MUST be a `{ ... }` block.
- **Scoped special forms (exact verified Alien syntax):**
  - `with_arena { body... }` <-> `(with-arena body...)`
  - `catch_return { body... }` <-> `(catch-return body...)` (no tag; uses `` `return-val`(e) ``)
  - `if_some x = e { then } else { els }` <-> `(if-some (x e) then els)` (multi-binding `if-some` falls back to `sexp("...")`)
  - `when_some x = e { body... }` <-> `(when-some (x e) body...)`
  - `if_match p = e { then } else { els }` <-> `(if-match p e then els)` (separate `p` and `e` operands, NO outer parens)
  - `when_match p = e { body... }` <-> `(when-match p e body...)`
- **Explicit `sexp("...")` fallback table in `from-aln`:** All non-call special forms lacking first-class `.al` sugar (`pack-dyn`, `recv-match`, multi-binding `if-some`, `defun`, `defun-local`, `defstruct`, `mv-let`, `defmacro`, quasiquote/backquote macros, `asm`, `unsafe`, etc.) emit via `sexp("...")` so `from-aln` never misprints a type/binding argument as an expression.

### 6.3 Collections & Datum Vectors

- Runtime vector expression: `[e1, e2, e3]` <-> `(vec e1 e2 e3)` (empty `[]` <-> `(vec)`).
- Literal datum vector (`#(...)`): `#[D1, D2, ...]` <-> `#(D1 D2 ...)` where datum `D` follows an explicit **Datum grammar** (NOT expressions): `int`, `float`, `str`, `nil`, plain/backtick symbol (`t` emits `t`), `:kw`, `'D`, nested `#[D, ...]`, or `sexp("...")`. Explicitly quoted `'#(a)` prints as `'#[a]` <-> `(quote #(a))`.
- Record / map literal: `#{ :k1: v1, :k2: v2 }` <-> `(map ':k1 v1 ':k2 v2)` (empty `#{}` <-> `(map)`; computed keys `#{ k => v }` -> `(map k v)` and raw keyword keys `` :`max-retries`: 3 ``).

### 6.4 Expression Operator Precedence (Pratt Parser, Rust/Swift Order, Lowest to Highest)

1. Logical OR (left-assoc): `a || b` <-> `(or a b)` (binary only; n-ary `(or a b c)` prints via explicit call or `sexp("...")`).
2. Logical AND (left-assoc): `a && b` <-> `(and a b)` (binary only).
3. Equality & comparison (non-assoc):
   - `a == b` <-> `(equal a b)`, `a != b` <-> `(not (equal a b))` (Note: numeric `(= a b)` is NEVER printed as `a == b` in `from-aln`; it prints as `` `=`(a, b) `` to preserve exact AST).
   - `a < b` <-> `(< a b)`, `a <= b` <-> `(<= a b)`, `a > b` <-> `(> a b)`, `a >= b` <-> `(>= a b)` (infix ONLY when arity == 2).
4. Bitwise OR (left-assoc): `a | b` <-> `(fxor a b)`.
5. Bitwise XOR (left-assoc): `a ^ b` <-> `(fxxor a b)`.
6. Bitwise AND (left-assoc): `a & b` <-> `(fxand a b)` (binds tighter than `==`, matching Rust/Swift so `x & 1 == 0` parses as `(equal (fxand x 1) 0)`).
7. Bitwise shift (left-assoc): `a << b` <-> `(fxshl a b)`, `a >> b` <-> `(fxshr a b)`.
8. Additive (left-assoc): `a + b` <-> `(+ a b)`, `a - b` <-> `(- a b)` (infix ONLY when arity == 2).
9. Multiplicative (left-assoc): `a * b` <-> `(* a b)`, `a / b` <-> `(/ a b)`, `a % b` <-> `(mod a b)` (infix ONLY when arity == 2).
10. Unary prefix: `!e` <-> `(not e)`, `-e` <-> `(- e)` (for non-literal or parenthesized `-(42)` operand; lower precedence than Level 11 postfix so `-1.abs()` parses as `-(1.abs())` and `-2 |> abs` / `-x |> abs` parse uniformly as `-(abs(2))` / `-(abs(x))`).
11. Postfix (left-assoc, uniform Level 11):
    - Call: `f(a, b)` <-> `(f a b)` (supports direct callable expressions `mk()(41)` <-> `((mk) 41)`).
    - Index: `v[i]` <-> `(at v i)` (string slicing uses `sub(s, i, j)`, vector slicing uses `` `vec-sub`(v, i, j) ``).
    - Method / UFCS call: `obj.f(a, b)` -> `(f obj a b)` (`from-aln` prints canonical `f(obj, a, b)`).
    - Pipe: `x |> f(a, b)` -> `(f x a b)`, `x |> f` -> `(f x)`. **Intentional postfix precedence note:** Unlike F#/Elixir/OCaml (where `|>` binds looser than `+`), `.al` places `|>` uniformly at postfix Level 11 and restricts its RHS syntactically to `PipeCallee` (`[alias::]ident` or `[alias::]ident(args...)`), so `x |> f(1) + 2` parses cleanly as `(x |> f(1)) + 2`, `a + b |> f` means `a + (b |> f)` (write `(a + b) |> f` to pipe a sum), `x |> f(1) == y |> g(2)` parses symmetrically as `(x |> f(1)) == (y |> g(2))`, `a && b |> f(1)` parses as `a && (b |> f(1))`, and `x |> a.b(c)` is rejected fail-closed.

**Important Alien numeric/bitwise semantics note (vs Rust/Swift):**
- `/` and `%` (`mod`) are **floored** division/modulo (`(-7) / 2 == -4`, `(-7) % 3 == 2`).
- `<=`, `>=`, and unary `-e` are **integer-only** in Alien (applying them to `f64` raises `Expected integer`; use `0.0 - x` or `f64` helpers for floats).
- `+`, `-`, `*` promote to arbitrary-precision `int` (BigInt) on overflow, whereas `<<`, `>>`, `|`, `&`, `^` are 61-bit fixnum ops (`fxshl`/`fxshr`/`fxor`/`fxand`/`fxxor`) that wrap/trap on BigInt.

## 7. Source Maps (`ALMAP1`) & Diagnostic Remapping

### 7.1 Strict Parent-Indexed Positive-Width Wire Format (`ALMAP1`)

All path and symbol fields are double-quoted escaped strings (`\\`, `\"`, `\n`, `\r`, `\t`), eliminating spaces/colons/newline/sentinel ambiguities. Coordinates are 1-based line numbers and 1-based UTF-8 byte columns, capped at `2^30` (`1073741824`), with half-open ranges `[l0:c0, l1:c1)`.

```
ALMAP1
src "<escaped-al-path>"
gen "<escaped-aln-path>"
gen_sha256 <64-lowercase-hex-of-generated-aln-bytes>
src_sha256 <64-lowercase-hex-of-original-al-bytes>
loop "<escaped-helper-sym>" "<escaped-enclosing-fn>" "<escaped-loop-name>" <capture_count> <al_l0> <al_c0> <al_l1> <al_c1>
M <parent_idx> <aln_l0> <aln_c0> <aln_l1> <aln_c1> <al_l0> <al_c0> <al_l1> <al_c1> <kind> "<escaped-sym>"
...
```

- **Strict load-time structural & snapshot-line validation rules:**
  - Magic line MUST be `ALMAP1`.
  - Required headers `src`, `gen`, `gen_sha256`, `src_sha256` MUST each appear **exactly once** (rejecting missing or duplicate headers), before any `loop` or `M` rows; both digests MUST be exact 64-character lowercase hex strings.
  - **Mandatory dual-snapshot verification & line indexing:** `map-errors` unconditionally reads BOTH `gen` and `src` ONCE into memory (rejecting missing, unreadable, or non-regular files), verifies `sha256(gen_bytes) == gen_sha256` AND `sha256(src_bytes) == src_sha256`, and builds a 1-based line-offset / line-length index for BOTH files in one `O(src_bytes + gen_bytes)` scan:
    - Lines split on `\n` (`0x0A`); a trailing `\r` (`0x0D`) immediately before `\n` (CRLF) is excluded from line display width; a non-empty file ending in `\n` has `N` lines (`1..N`) without an extra phantom blank line at EOF (an empty 0-byte file has `0` lines and accepts `0` coordinate rows).
    - Valid column range on line `L` (`1 <= L <= line_count`) is `1 .. line_len(L) + 1` (where `line_len(L) + 1` is the valid half-open end-of-line column).
    - **EVERY endpoint** (`(l0, c0)` and `(l1, c1)`) of EVERY `loop` record (checked against `src` line index) and EVERY `M` row (`aln_*` checked against `gen` line index; `al_*` checked against `src` line index) MUST fall within those verified line/column bounds! Any out-of-file line or out-of-line column fails closed even when both SHA-256 digests match.
  - `loop` records (zero or more, before `M` rows): helper symbol names MUST be unique; `0 <= capture_count <= 64`; strictly positive lexicographic range (`al_l1 > al_l0` OR `(al_l1 == al_l0 && al_c1 > al_c0)`, rejecting reversed ranges like `2:1 .. 1:2`).
  - `M` rows (0-indexed `row_idx = 0, 1, ...`):
    - `<kind>` MUST be one of `D` (declaration), `L` (lifted loop), `C` (call-head identifier use), `U` (other expression/identifier use/stmt), `N` (unnamed).
    - **Strictly positive width** on BOTH `aln_*` and `al_*` (`l1 > l0` OR `(l1 == l0 && c1 > c0)`, forbidding empty `[l:c, l:c)` rows).
    - **Properly nested disjoint-sibling tree invariant:** `parent_idx` MUST be `-1` (root) or `0 <= parent_idx < row_idx`. Rows MUST be ordered monotonically by `(aln_l0, aln_c0)` ascending (on equal start coordinates, parent precedes child with wider end `(aln_l1, aln_c1)` descending). Consecutive siblings sharing `parent_idx` MUST satisfy `prev_sibling.aln_end <= next_sibling.aln_start`. When `parent_idx >= 0`, parent MUST contain child (`parent.start <= child.start` and `child.end <= parent.end`).
- **True `O(log M + depth)` lookup:** Binary search locates the greatest `row_idx` with `(aln_l0, aln_c0) <= (query_l, query_c)` in `O(log M)`, then walks `r -> parent[r] -> ...` (`O(depth)`) to find the unique innermost covering interval (using verified in-memory `src_bytes` + pre-built `src` line index for `O(line_len)` snippet slicing without rescanning `src_bytes`).
- On any missing file, digest mismatch, or invalid coordinate/structure, `map-errors` refuses to remap or fabricate carets, emits a warning strictly to stderr (never corrupting stdout/JSON), and passes the raw diagnostic through untouched.

### 7.2 Provenance-Preserving Diagnostic Remapping (`map-errors`)

Raw `alien-compiler` failures (`Type error in f`, `Unbound variable`, `Arity mismatch`, `Capability error in f`, `Non-exhaustive match`) emit spanless one-line messages, whereas `--warn` static warnings (and span-bearing tools) emit genuine `<gen>:<L>:<C>` spans. `map-errors` preserves strict provenance across ALL four classes (NEVER promoting a heuristic lookup into an exact `"location"`):

1. **Exact positional span (`<gen>:<L>:<C>` with `C > 0`):** Remapped ONLY when upstream emitted a genuine positional `<gen>:<L>:<C>` span AND `(L, C)` falls inside a covered `ALMAP1` interval AND both digests/line-bounds verify. Populates exact `"location": "<src>:<al_l0>:<al_c0>"` in `--json-diag` and renders the `.al` source line snippet + caret from the verified in-memory `src` line index in non-`--plain` mode. Uncovered points pass through unmapped.
2. **Columnless line span (`<gen>:<L>` with `C == 0`):** Mapped ONLY at **line granularity** (`<src>:<al_l0>` with NO fabricated column caret).
3. **Synthetic lifted-loop rewrite:** Diagnostics naming a registered `loop` helper `"__al_loop_<fn>_<name>_<idx>"` rewrite the display label to `"<fn> (loop <name>)"`, append `note: loop '<name>' at <src>:<al_l0>:<al_c0>`, and on arity diagnostics when `capture_count > 0` append `note: loop '<name>' captures <K> outer variable(s)`.
4. **Related declaration & heuristic-parity first-use notes (for spanless stock compiler errors; `"location"` stays `null`!):**
   - For `... in <fn>:` diagnostics (`Type error in foo`, `Capability error in foo`) and `Non-exhaustive match on <type>:` diagnostics: looks up `<name>` case-insensitively ONLY in kind-`D` declarations (for `Non-exhaustive match`, matching `enum`/`data` type declarations); if uniquely matched (`count == 1`), appends `note: declared at <src>:<al_l0>:<al_c0>` (in stderr and `--json-diag` `"notes"`, while keeping `"location": null`), omitting the note when unmatched or ambiguous.
   - For `Unbound variable: <s>`: looks up `<s>` case-insensitively in `ALMAP1` kind-`C`/`U` rows (restricted to the named function's `D` span when known) and appends a clearly labeled `note: first use at <src>:<al_l0>:<al_c0>` (keeping `"location": null`).
   - For `Arity mismatch: <fn>`: prefers kind-`C` (call-head) rows matching `<fn>` (falling back to `U` rows if none), appending `note: first call at <src>:<al_l0>:<al_c0>` (keeping `"location": null`).
   - Ambiguous or unrecognized spanless diagnostics pass through untouched.
5. **Imported `.aln` modules & bundled/macro-staged temp files (`xa_bundle_*.aln`):** Positional diagnostics referencing any path != `ALMAP1.gen` pass through untouched (never fabricating `.al` carets); spanless declaration notes matching a unique entry kind-`D` declaration still label themselves clearly as `note: declared at ...`.
6. **Structured JSON output (`--json-diag` and `--json-warnings`):**
   - `--json-diag` emits `{"error": "<first-line>", "location": "<src>:<L>:<C>" | null, "notes": [...], "mapped_stderr": "..."}` so `xac-emit-build-fail` under `--json` carries both exact locations (when present) and all related/first-use notes without first-line truncation.
   - `--json-warnings` remaps `(file, line, col)` tuples in `build/alien --warn --json` warning arrays from `<gen>` to `<src>` (internal remapper warnings go strictly to stderr).

## 8. Security, Filesystem Safety & `build/alien` Integration

### 8.1 Standalone `alien-surface` Filesystem Safety

- **Input reading (matching `build/alien` `.aln` policy):** Input paths must be non-empty, free of NUL/control bytes, and resolve via `sys-stat` to an existing regular file (regular files reached through symlinks are readable as inputs while directories/FIFOs/sockets/devices are rejected).
- **Pairwise input/output alias rejection:** Before writing any output, `tools/xa_surface.aln` checks ALL pairs among `(input, --out, --sourcemap)`:
  - Canonical normalized path `(realpath(parent) + "/" + basename)` rejects aliasing even when BOTH output paths do not exist yet (`--out foo --sourcemap foo`).
  - Existing-file identity check via `sys-stat` fast path + `[ "$1" -ef "$2" ]` fallback (matching `xac-output-alias-sts-p` in `tools/alien_cli/xa_cli_compile_b.aln:361`) rejects hard-link and symlink-target aliasing between any input and any output.
- **Symlink-safe output publication:** Every output path must reside in an existing non-symlink ancestor directory (`fs_safe/symlink-ancestor-p`, permitting macOS `/tmp` and `/var` per repo convention) and must not itself be a symlink or directory. Each output is published via `sh/write-atomic` (sibling temp file + re-check non-symlink + `sys-rename`, removing temp file on error); when BOTH `--out` and `--sourcemap` are requested, we stage both sibling temp files (`bytes-write-file`) and verify both destinations before issuing the two `sys-rename` calls (unlinking unrenamed temp files on error).
- **Honest POSIX primitive boundary (zero `src/` edits):** Because Alien's current stdlib `bytes-write-file` does not expose `openat2`/`O_EXCL` directory-fd primitives without `src/` edits, standalone output safety assumes trusted, non-hostile parent directories and non-transactional two-file publication across separate POSIX `rename(2)` calls.

### 8.2 Integrated CLI `.al` Hook in `build/alien` (Zero Extra Syscalls on Non-`.al` Paths)

1. **Early `--help`, TV routing & zero-allocation pre-materialization classification:**
   - **Dispatch `--help` BEFORE `xac-mat-keys` (`tools/xa_cli.aln`):** Check `(if (get opts0 "help") (xac-print-help) ...)` right after `xac-parse-args-loop` and BEFORE `xac-mat-keys` and the `.al` hook, so `build/alien --help --file <unreadable-or-FIFO.al>` exits `0` printing help without ever opening a FIFO or touching disk.
   - **Authoritative TV routing (zero edits to 3,000-line `xa_cli_core.aln`):** Inside `tools/xa_cli.aln`'s `xac-has-tv-flag-p`, also skip the value argument after `--opt-notes-out`, `--opt-notes-fn`, and `--opt-notes-pass` (keeping `tools/alien_cli/xa_cli_core.aln` untouched at its exact 3,000-line cap; we explicitly note this `.aln` TV-routing fix in the commit/changelog). Add a 4-line `.al` rejection check directly inside `tools/tv/alien_tv_driver.aln` right after `parse-tv-args` (using TV's own authoritative parser, handling `--verify-compile-fn`, `--tv-no-cache`, `--help`, and duplicate `--file` identically, failing closed with exit code `2`: `"--verify-compile requires .aln input; run alien-surface to-aln first"`).
   - **Zero-allocation suffix check BEFORE `xac-mat-keys`:** Define 4-line `xac-has-al-ext-p` using `(and (stringp p) (fx>= (len p) 3) (string-eq-at p (fx- (len p) 3) ".al"))` (ZERO `sub` allocation). Right before `xac-mat-keys`, inspect BOTH `opts["file"]` and `opts["jit-aln"]`. On `.aln` inputs: 2 map lookups + 3-byte `string-eq-at` compares, ZERO extra argv scans, ZERO syscalls, ZERO allocations. Checking BEFORE `xac-mat-keys` guarantees a FIFO/stream named `p.al` cannot bypass `.al` classification under `file.in`.
2. **Strict Allowlist v1 `.al` Mode Matrix (checked fail-closed BEFORE transpiling):**
   - This matrix is a **STRICT ALLOWLIST**: ANY flag outside the three lists below is **rejected fail-closed** before transpiling with a clear diagnostic pointing to `alien-surface to-aln` (honoring `--json`).
   - **Allowlisted entry selector:** `--file <path>` (required).
   - **Allowlisted primary modes:** `--check-only`, `--run` / `--call`, `--bin` / `--out-elf`, `--out-obj`, `--link-exe`, `--link-shared`, `--link-staticlib`.
   - **Allowlisted compile/runtime options:** `-O0`, `-O1`, `-O2`, `-Os`, `--strict-types`, `--no-typecheck`, `--warn`, `-Werror`, `--json`, `--lib-dir`, `--diag-format`, `--target`, `--caps`, `--args`, `--compiler`.
   - **Explicitly rejected (non-exhaustive examples outside the allowlist):** `--pgo-emit-marks`, `--pgo-anchor`, `--pgo-profile`, `--mod-cache`, `--emit-air`, `--emit-air-l`, `--expand-macros`, `--opt-notes*`, `--alien-s`, `--freestanding`, `--jit-aln`, `--fmt*`, `--render`, `--lean`, `--verify*`, `--debug-info`, `--auto-xao`, `--assemble`, `--compile-daemon`, `--daemon`, `--fast`, `--manifest`, `--xao-cache`, `--lib`, `--emit-symmap`, `--file-arg`, `--check-contracts`.
3. **Verified OS process-image provenance & private per-invocation staging:**
   - **Linux verified `/proc/self/exe` only (never trusting `argv0`):** Read `(sys-readlink "/proc/self/exe")` directly (NEVER falling back to caller-supplied `argv0`!). On hosts without `/proc/self/exe` (including macOS, where Alien's stdlib has no `_NSGetExecutablePath` primitive without `src/` edits), the integrated `build/alien` `.al` hook **fails closed with exit code `3`** (`"ERROR: integrated .al dispatch requires verified /proc/self/exe (Linux); use build/alien-surface to-aln directly on this host"`), while standalone `build/alien-surface` works identically on both Linux and macOS!
   - Join `(xac-path-join (xac-dirname self-exe) "alien-surface")`, verify `xac-path-symlink-hit` is `nil` (no symlinked ancestors or leaf), verify `sys-lstat` confirms a **regular file** (not symlink/dir/FIFO), AND verify `(sys-eaccess-x surface-bin)` confirms executable permission. If ANY check fails, fail closed with exit code `3`: `"ERROR: alien-surface binary not found or untrusted at <path> (run make build/alien-surface)"`.
   - Allocate a fresh private mode-`0700` temp directory via `xac-mktemp-dir "xa_surface"` (unconditionally deleted via `xac-rm-temp-dir` on every exit path).
   - Invoke `alien-surface to-aln <in.al> --out <td>/surface.aln --sourcemap <td>/surface.al.map`. On transpiler failure, report via `xac-err-opts opts "surface" msg 1 t0`.
   - On success, bind `opts["file"] = <td>/surface.aln`, `opts["surface-orig-file"] = <in.al>`, `opts["surface-map"] = <td>/surface.al.map`, `opts["surface-bin"] = <surface-bin>`, **DO NOT set `opts["orig-file"]`**, and pass `(xac-try-stat staged-aln)` as the fresh `file-st` into `xac-dispatch-st`.
4. **Preserved imports, alias guards & provenance-preserving diagnostic boundaries:**
   - **Sibling `.aln` imports (`tools/alien_cli/xa_cli_bundle.aln:1777`):** Use `(xac-dirname (or (get opts "surface-orig-file") entry-path))` as `entry-dir`.
   - **Output-vs-input alias guard (`tools/alien_cli/xa_cli_compile_b.aln:430`):** Check `(xac-output-alias-st-p output out-st (get opts "surface-orig-file"))` across all allowlisted build outputs.
   - **`--check-only` JSON `file` label & warning envelope (`xa_cli_compile.aln:2112`):** Prefer `(get opts "surface-orig-file")` so `--check-only --json` reports `<in.al>`, AND explicitly define structured `--warn --json` visibility across all allowlisted modes:
     - `--bin`/`--out-elf`/`--out-obj`/`--link-*` + `--warn --json`: emits remapped `"warnings":[...]` in the build-ok JSON envelope (`xac-emit-build-ok-sized`).
     - Any mode + `--warn -Werror --json`: emits remapped `"warnings":[...]` in the error JSON envelope (`xac-run-static-warnings`).
     - `--check-only --warn --json`: carries remapped `"warnings":[...]` in `xac-emit-check-ok` (1-line inclusion of `(get opts "warn-json")` when present; this stock `.aln` `--check-only --warn --json` improvement is noted explicitly in the commit and changelog).
     - `--run`/`--call` + `--warn --json`: preserves stock `build/alien` `xac-run-built` behavior verbatim (`stage:"run"` JSON envelope capturing program `stdout` and `stderr` with no `"warnings"` field; without `--json`, remapped text warnings emit to stderr before execution; `-Werror --json` fails closed before running with remapped `"warnings":[...]`).
   - **Compile-stage-only diagnostic remapping:**
     - `xac-emit-build-fail` (`xa_cli_compile.aln:494`): when `opts["surface-map"]` is set, skip `xac-enrich-diag-from-user` and pipe raw compiler stderr directly through `alien-surface map-errors --map <surface-map>` (forwarding `--plain` whenever `(xac-diag-plain-p opts)` is true so `--diag-format plain` / `ALIEN_DIAG_PLAIN=1` omits snippets/carets while retaining remapped locations; in `--json` mode, passing `--json-diag` so structured `"error"`, `"location"`, `"notes"`, and `"mapped_stderr"` fields serialize cleanly without first-line truncation). On remapper failure, forward raw compiler stderr untouched + warning strictly on stderr.
     - `xac-run-static-warnings` (`xa_cli_compile_b.aln:635`, which already has `!exec`): remap both text warnings (forwarding `--plain` when `(xac-diag-plain-p opts)` is true) and `--warn --json` / `-Werror --json` warning arrays through `alien-surface map-errors --json-warnings`.
     - `xac-run-built` (user program execution under `--run`/`--call`): completely untouched; user stdout, stderr, stdin, and exit status pass through unchanged without rewriting runtime streams.

## 9. Module Plan, Complexity & LOC Budget

Pure `--caps none` library modules under **`lib/surface/`** (each `<= 1,500` LOC under `lib/**/*.aln`'s `2,000`-LOC cap; `size.lib.loc` headroom `60,599` LOC):

- `lib/surface/sexpr.aln` (~550 LOC): One-Reader-compliant span/comment/raw-lexeme S-expression reader (file mode + fragment mode) matching `src/xa_stdlib.aln`, plus heap-stack structural `ast-exact-eq` (`f64->bits` leaf check) and ASCII-folded bar-escaping encoder.
- `lib/surface/lex.aln` (~450 LOC): Single-pass maximal-munch `.al` lexer with byte offsets, line/col tracking, trivia capture, backtick decoder, and 4,096-digit-bounded BigInt hex/bin parsing.
- `lib/surface/parse.aln` (~1,200 LOC): Single-pass LL(1) + 11-level Rust-precedence Pratt parser, full type/effect/refinement/pattern/datum/case-key grammars, contextual `>>`/`>=`/`||` splitting, `sexp("...")` delegation to `surface.sexpr`, per-scope `const` pre-pass, value-namespace case-folding check, unconditional shadow-proof `true`/`cond` (with single-expression slot `(progn ...)` wrapping), and checked hygienic `loop` lambda-lifter.
- `lib/surface/emit.aln` (~550 LOC): `!strbuf` `.aln` emitter preserving comment/docblock/pragma placement, safe `sexp("...")` boundaries (lone `|.|`, byte-0 `#!`, trailing `;` newline), and recording parent-indexed positive-width `ALMAP1` intervals.
- `lib/surface/smap.aln` (~500 LOC): `ALMAP1` serializer, strict load-time validator (exact-once headers, positive-width bounds checked against verified snapshot line tables, monotonic parent-nested disjoint-sibling tree), dual SHA-256 snapshot verifier, `O(log M + depth)` lookup, and single-pass `map-errors` / `--json-diag` / `--json-warnings` rewriter (including related decl & first-use parity notes).
- `lib/surface/print.aln` (~1,100 LOC): Exact-shape bijection whitelist `.aln -> .al` pretty-printer with pragma-safe trivia preservation, non-call special-form fallback table, verbatim float lexeme emission, and single-fallback top-level self-verification.

Thin CLI & hook under **`tools/`** (total `~300` LOC vs `1,898` LOC remaining headroom in `size.tools.loc`; ZERO `budgets.json` edits; `tools/alien_cli/xa_cli_core.aln` untouched at its 3,000-line cap):

- `tools/xa_surface.aln` (~200 LOC): Standalone CLI (`to-aln`, `from-aln`, `check`, `map-errors`) with pairwise alias checks, `fs_safe/symlink-ancestor-p`, and atomic output publication.
- `tools/xa_cli.aln` + `tools/alien_cli/xa_cli_{compile,compile_b,bundle}.aln` + `tools/tv/alien_tv_driver.aln` (~85 LOC): Early `--help`, TV `--opt-notes-*` fix + authoritative TV `.al` rejection, pre-materialization zero-alloc `.al` hook, strict allowlist gate, Linux `/proc/self/exe` sibling verification, `entry-dir` / alias preservation, and provenance-preserving compile-stage remapping.
- `tools/xa_run_tests.aln` (~15 LOC): Wire `test-surface` (building/requiring `build/alien-surface`).
- `Makefile`: Declare `SURFACE_SRCS` covering `tools/xa_surface.aln` plus ALL transitive `lib/` imports (`lib/surface/*.aln`, `lib/fs_safe.aln`, `lib/sh.aln`, `lib/str.aln`, `lib/result.aln`, `lib/crypto_hash.aln`, etc.), `build/alien-surface` (compiled via `build/alien --lib-dir lib --compiler "$(COMPILER)" -O2 --file tools/xa_surface.aln --bin "$$staging/tool"`), and `test-surface: build/alien-surface build/alien ...` (without modifying the 17-tool `tools:` list in this wave).

**Exact output-sensitive complexity bounds:**
- **`to-aln`:** `O(input + output)` structural time and memory, plus Alien's underlying BigInt conversion (`O(M(d) log d)` per `d`-digit decimal literal; hex/bin capped at 4,096 digits).
- **`from-aln`:** `O(input + output)` structural time and memory for reading, single-pass printing, and the mandatory per-top-level-form structural `ast-exact-eq` verification pass (at most 1 retry -> `<= 2` prints, plus BigInt decimal conversion). Running `--verify` additionally checks stock `format-program` canonical formatting as a separate oracle step (charging stock `format-program`'s layout cost separately).
- **`map-errors`:** `O(map_bytes + src_bytes + gen_bytes + diag_in_bytes + diag_out_bytes + K * (log M + depth))` total (including reading, SHA-256 hashing, and line-indexing both snapshots once, validating all `map_bytes` including variable-length symbols and `loop` records, running `K` point lookups, and emitting `diag_out_bytes`).
- **Browser Wasm32 nesting bound:** Native x86-64/ARM64 enforces the deterministic AST depth cap of `512`. Under `--target wasm32-web` (`lib/surface/alien_h_wasm.aln`), all four C-ABI exports execute inside `xa-try` (`!try`), so the smaller Wasm32 shadow stack fails closed with a structured JSON error (`rc <= -1000000`, never `rc = 0`) at practical nesting ceilings of roughly `100` nested forms in `from-aln` and `150` nested expressions in `to-aln`, leaving the Wasm instance clean for subsequent calls.

## 10. Verification & Fail-Closed Test Plan

All tests live under **`tests/surface/`** in **100% Pure `.aln`** (generating `.al` fixtures programmatically inside isolated `sh/with-temp-dir` temp directories so `size.tests_non_aln.loc` stays `+0`).

1. **One-Reader parity & bit-exact oracle tests (`tests/surface/test_sexpr_oracle.aln`):**
   - Verify `lib/surface/sexpr.aln` matches builtin `parse-lisp` on `tests/tooling/reader_corpus.aln` (`|nil|`, `|c\\d|`, `|rc h|`, `|}|`, `#(...)`, `#!`, `;`, `-0.0`, `1e309`, `-1e309`, `+1.25`, uppercase `` `NIL` `` -> `|nil|`, non-ASCII UTF-8, control bytes).
   - Planted negative test: mutating `-0.0` to `0.0` inside a list, quote, and vector MUST fail `ast-exact-eq`.
   - Deep-nesting (> 600 levels) test proving `ast-exact-eq` avoids `equal`'s 512-depth cap.
2. **Executable forward-lowering, semantic & grammar tests (`tests/surface/test_grammar.aln`):**
   - **Every single mapping row in Sections 4, 5, and 6** is compiled with `build/alien --lib-dir lib --check-only` AND verified semantically (including calling a function taking `record { :k1: i64, :k2?: str }` with `#{ :k1: 1 }` omitting `:k2`, testing `(fn (i64) i64 !pure)` / `(fn (i64) i64 ())`, testing all bare and parameterized `!`/`&` packed vector types, and preflighting C linker + libc to run a linked executable calling `extern "C" "llabs"` on `-5000000000` asserting exact `5000000000`, printing `[SKIP] surface-ffi-llabs: C linker/libc not found` when absent per `AGENTS.md`).
   - Disambiguation & precedence: `|x: (i64 | str)| x`, `|x:i64||y| x`, `|x: i64| -> i64 { x * 2 }`, `fn mk() -> fn(i64) !io -> i64 { ... }` vs `fn mk() -> fn(i64) -> i64 !io { ... }`, `-> (i64 where result >= 0) !io where Show<a>`, `_: i64 | Some(_) => 0`, `x: (i64 | str) => 0`, `Option<Result<i64, str>>`, `let x:vec<i64>=[];`, rejected `&&vec`, `!a-b` vs `!fs-rw`, `x & 1 == 0`, `x |> f(1) + 2`, `x |> f(1) == y |> g(2)`, `a && b |> f(1)`, `x |> a.b(c)` (rejected), `-2 |> abs` vs `(-2) |> abs` vs `-x |> abs` vs `-1.abs()` vs `-42` vs `-(42)` vs `1-2`, block termination (`{ if c { a } -1 }`, `match x { ... } [1, 2]`, `do { f } (y)`).
   - Semantics: unconditional shadow-proof `true` (under local `let t = nil`, `:only (t)` import, and `--strict-types`), unconditional shadow-proof `cond _` INCLUDING multi-statement arms `cond { c => { side_effect(); val }, _ => { side_effect2(); def } }` asserting ordered side effects + final value under local/imported `t`/`else`/`otherwise` shadowing, `case` `else => ...` / `(else) => ...` / `:get` / `(:post, :put)` vs rejected bare/backticked `` `t` ``/`` `else` ``/`true`/`nil`/`'sym`, `const` per-module forward refs & explicit `export`/`import` for `m::MAX`, value-only case-folding check (`fn norm(point: Point)` accepted, `let circle = Circle(1.0); Circle(2.0)` rejected), `sexp("...")` lone `.` -> `|.|` inside `#[a, sexp("."), b]`, top-level `#!` newline guard, trailing `;` comment newline guard, fragment-mode validation, BigInt hex > 61 bits + > 4096-digit cap rejection.
   - `loop` lifting: effects (`!io`, `!e` retained in generic header even when params/ret are `i64`), unconstrained generic `<a, !e>` loops, same-file `type` alias expansion & affine-alias rejection (`type MyBuf = !vec<i64>` rejected), same-file `struct` with `!vec` field rejected, docblock/`@opt-hot` placement above enclosing fn, hygiene against colliding defs/params/`:only` imports + inner `let go` shadowing, rejections (unqualified wildcard `import`, ANY top-level/`module`-level `sexp("...")` including aliased macro `sexp("(s/gen ...)")`, `impl`/`trait`, unannotated local capture even when initialized to affine `(!vec i64)`, constrained generic `<a: Ord>` / `:where`, `!`-type, `newtype`, imported/unknown `mod::T`, refinement capture/return, `sexp("...")` body, non-tail, first-class value use, > 64 captures), and `100,000`-iteration O(1)-stack execution at `-O0` and `-O2` under 1 MiB stack limit.
3. **Full-corpus AST round-trip & pragma-safe trivia tests (`tests/surface/test_corpus_roundtrip.aln`):**
   - Run `from-aln` -> `to-aln` -> `ast-exact-eq` + `format-program` across `examples/**/*.aln`, `tests/tooling/reader_corpus.aln`, `lib/surface/*.aln` (self-hosting dogfood), and broad sweeps of `lib/`, `tools/`, `src/xa_*.aln`, and `tests/` (confirming wildcard-import files with `(cond ... (t ...))` print cleanly as `t => ...` without falling back to `sexp("...")`).
   - Differential execution check on real compiled `examples/` programs comparing original `S` vs `to-aln(from-aln(S))`.
   - Trivia & pragma test: assert comment counts, byte-0 shebang, `;; @opt-hot` active targets, `;; lint:allow-long-fn` attachments, AND inert interior `; @opt-hot` non-activation survive `.aln -> .al -> .aln`.
   - Generative property test over random valid S-expressions.
4. **End-to-end execution, `ALMAP1`, CLI, security & perf tests (`tests/surface/test_e2e_cli.aln`):**
   - **Fail-closed `build/alien --run main` oracle (`AGENTS.md`):** EVERY execution test asserts BOTH process exit code `== 0` AND exact printed return value; includes a planted wrong-return-value test (exiting `0` with wrong value) proving the harness fails closed.
   - Sibling `.aln` import from `proj/app.al` AND verification that entry-with-import (`xa_bundle_*.aln`) and imported-module errors NEVER receive fabricated `.al` line/col carets.
   - `ALMAP1` & diagnostic provenance tests:
     - Real stock compiler failures (`Type error in f`, `Capability error in f`, `Unbound variable`, `Arity mismatch`, `Non-exhaustive match`) verifying `"location": null` AND exact labeled `"notes"` (`note: declared at ...` / `note: first use at ...`) with zero heuristic promotion to `"location"`.
     - Controlled positional `<gen>:<L>:<C>` input + real `--warn` diagnostics verifying exact `"location": "<src>:<al_l0>:<al_c0>"` and caret snippet rendering (including spaces/colons in paths, spaces/quotes/`-` in symbols, CRLF files, multi-line spans, col-less line-only spans, lifted-loop diagnostic rewriting, imported `.aln` passthrough).
     - Malformed & out-of-file fixtures: bad magic, duplicate headers, missing/mismatched `gen_sha256`/`src_sha256`, **valid-digest map with an out-of-file line or out-of-line column**, zero-width `[1:5, 1:5)` row, reversed same-line columns, overlapping siblings, non-nested parent, invalid loop capture count, out-of-range ints.
   - `build/alien` integration: `--check-only` (`--json` reports `<in.al>` + remapped `"warnings"`), `--bin`/`--out-obj` (`--warn --json` remapped `"warnings"`), `--run`/`--call` (`--warn` text + `-Werror --json` + runtime stderr pass-through on non-zero exit), `--help` with unreadable/FIFO `.al` (never hangs), FIFO `p.al` classified as `.al`, repeated `--file`, mismatched `argv0` (`exec -a /tmp/fake/alien ./build/alien --file app.al ...`) proving verified `/proc/self/exe` ignores spoofed `argv0`, TV-only flags (`--verify-compile --verify-compile-fn f --tv-no-cache`) working on `.aln` and failing closed on `.al`, `--opt-notes-out --verify-compile` not mis-routed, and strict allowlist fail-closed rejection of EVERY non-allowlisted flag (`--mod-cache --file app.al`, `--pgo-emit-marks`, `--emit-air`, `--expand-macros`, `--opt-notes`, `--alien-s`, `--jit-aln`, `--fmt-in-place`, `--debug-info`, `--lib`, etc.).
   - Filesystem security: symlink output/ancestor rejection, symlinked input accepted, `--out == --sourcemap` (both new), `--file app.al --bin app.al`, hard-link alias rejection, missing/untrusted `alien-surface` exit code `3`, and concurrent parallel invocations on identical filenames in different directories.
   - `.aln` overhead & repo gates: paired before/after `-O0` and `-O1` `.aln` compile-time check (fail closed on regression), `make check-perf-guard-quick`, `./tools/scripts/sync-doc-links.aln --check`, `./tools/scripts/check-test-hygiene.aln`, and `./tools/scripts/check_pre_push.aln --require-3-llm`.
