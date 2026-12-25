# Alien-H (for humans): Alien Human Surface Syntax (`.alh`) Design Specification (v6)

Status: approved v6 (5-round 3-LLM design review complete, all findings resolved; verified empirically in Phase 2 + full 3-LLM code review).
Official Name: **Alien-H** (for humans), an optional Rust/Swift-inspired braces surface syntax (`.alh`) that transpiles bidirectionally with canonical S-expression Alien (`.aln`).
Owner: Alien Core / Tooling (`alien surface-syntax`)
Scope: Pure-Alien `--caps none` Wasm32-clean opt-in library `lib/surface/*.aln` (incl. the `surface.alien_h` string-in/string-out facade and `lib/surface/alien_h_wasm.aln` browser Wasm32 playground C-ABI bridge), standalone CLI `build/alien-surface`, integrated `.alh` hook in `build/alien` (Linux verified `/proc/self/exe`; zero extra syscalls/allocations on non-`.alh` paths), and Pure-Alien tests under `tests/surface/`.
Canonical IR / S-expression syntax: `.aln` remains the single canonical representation for `alien-compiler`, `alien-lean`, `alien-verify`, `alien-fmt`, and all machine/agent tooling.

## 1. Motivation & Hard Constraints

`.aln` is unambiguous and optimal for compilers, `alien-lean`, and agents, but many humans prefer braces syntax. **Alien-H** (`.alh`) and its bidirectional transpiler (`lib/surface/` + `build/alien-surface` + Wasm32 playground module) obey:

- **Zero compiler (`src/`) edits, minimal bounded cost on `.aln` paths:** `src/` (`alien-compiler`) is untouched. In `build/alien`, non-`.alh` invocations do zero extra argv scans, syscalls, and heap allocations: only two `opts` lookups + 4-byte `string-eq-at` suffix checks (`opts["file"]`, `opts["jit-aln"]`) after `xac-parse-args-loop` (when `--help` is absent); paired before/after `-O0` and `-O1` `.aln` compile times are verified by the test suite.
- **Zero Perf-Guard budget raises (`bench/perf_guard/budgets.json` untouched):** the `--caps none` core lives in opt-in **`lib/surface/`** (`size.lib.loc = 1,850,000`; live `1,789,401`, `60,599` LOC headroom below base, `97,599` below the 2% ceiling), mirroring `build/alien-mvc` (`Makefile:702`) and `build/alien-pkg` (`Makefile:715`).
  - Only `tools/xa_surface.aln` (~200 LOC), the `.alh` hook in `tools/xa_cli.aln` + `tools/alien_cli/xa_cli_{compile,compile_b,bundle}.aln` + `tools/tv/alien_tv_driver.aln` (~85 LOC; `tools/alien_cli/xa_cli_core.aln` handles the `alh` renderer alias without growing in lines), and `tools/xa_run_tests.aln` wiring (~15 LOC) sit in `tools/` (~300 LOC of `1,898` LOC headroom under the `520,009` ceiling).
  - Every `lib/**/*.aln` file `<= 2,000` LOC (target `<= 1,400`), every `tools/**/*.aln` file `<= 3,000` LOC, every function `<= 150` LOC (target `<= 80`).
- **100% Pure-Alien (`ZERO defvar/setq/while`):** library, CLI, and tests use tail-recursive loops, `!strbuf`, and HAMT `map`; `tests/surface/` generates `.alh` fixtures programmatically in temp dirs so `size.tests_non_aln.loc` stays `+0`.
- **Optional `build/alien-surface` target:** `Makefile` adds `build/alien-surface` and `test-surface` without touching the 17-tool `tools:` list (no `[TOOL-COUNT]` drift). `README.md` adds only the mechanical 1-token `lib/surface/` layout link required by `sync-doc-links --check` (`[LAYOUT-DIR-DOC]`, as `010ffc3180` did for `lib/otel/`); other docs are handed to `alien docs` after landing. `make test-surface` and `tools/xa_run_tests.aln` both build `build/alien-surface` first.

## 2. Core Architecture & End-to-End Workflows

**Workflow 1: Standalone bidirectional CLI (`build/alien-surface`)**

- `alien-surface to-aln <in.alh> [--out <out.aln>] [--sourcemap <out.alh.map>] [--check]`: parses, lowers authoring sugar, emits formatted `.aln` (to `--out` or stdout), and optionally writes an `ALMAP1` map; `--sourcemap` REQUIRES `--out <out.aln>` (else fails closed with exit code `1`); `--check` validates syntax and static lowering rules with zero output files.
- `alien-surface from-aln <in.aln> [--out <out.alh>] [--verify]`: reads with the One-Reader-compliant span/comment/raw-lexeme reader (`lib/surface/sexpr.aln`) and pretty-prints idiomatic `.alh` via an exact-shape bijection whitelist plus raw `sexp("...")` fallback; `--verify` (and the corpus suite) asserts bit-exact round-trip via `ast-exact-eq` and canonical `format-program` equality before emitting.
- `alien-surface check <in.alh>` = `to-aln <in.alh> --check`.
- `alien-surface map-errors --map <file.alh.map> [--plain] [--json-diag] [--json-warnings]`: reads compiler diagnostics (or warning JSON) on stdin, verifies BOTH `ALMAP1` SHA-256 digests and snapshot line-index bounds against on-disk snapshots, remaps covered spans, synthetic loop labels, unique declaration notes, and first-use parity notes to `.alh` coordinates, writing to stdout.

**Workflow 2: Bit-exact lossless round-trip invariant.** For every valid `.aln` source `S` accepted by `parse-lisp`:

```
let S' = to-aln(from-aln(S))
assert ast-exact-eq(parse-lisp(S'), parse-lisp(S))
assert equal(format-program(parse-lisp(S')), format-program(parse-lisp(S)))
```

- `ast-exact-eq(a, b)` is a heap-stack (no 512-depth limit) structural comparator: lists/vectors element-by-element (exact arity, dotted pairs, list-vs-atom); every `f64` leaf (top-level, in lists, quoted forms, vectors) by **`(= (f64->bits x) (f64->bits y))`**, catching `-0.0` vs `0.0` and `NaN` bit differences that `equal` conflates.
- `format-program` string equality is checked separately (as `xac-rc-same` at `tools/xa_cli.aln:471`), also distinguishing `|nil|` (symbol) from `nil` (empty list).
- Overflow floats: `lib/surface/sexpr.aln` captures the **verbatim raw lexeme** of every numeric atom (`1e309`, `-1e309`, `-0.0`, `+1.25`); since `format-sexp` prints `1e309` as `inf` (read back as a symbol), `from-aln` NEVER formats floats via `format-sexp` and emits verbatim tokens (`sexp("...")` for reader-valid forms like `+1.25` that `.alh` floats reject).
- **Correct-by-construction single fallback:** `lib/surface/print.aln` uses a single-pass exact-shape whitelist, then at most ONE post-print `to-aln` + structural `ast-exact-eq` check per top-level form (strictly `O(output)`; stock `format-program`, with its superlinear layout cost on adversarial deep strings, runs only in `--verify` and tests). If `to-aln` raises ANY error or `ast-exact-eq` mismatches, that form falls back in one step (`<= 2` prints total) to `sexp("...")`.

**Workflow 3: Optional integrated `.alh` CLI hook in `build/alien`.** No `.alh`-only subcommands (`run`, `build`); users run canonical flags: `build/alien --file app.alh --run main`, `build/alien --file app.alh --bin app`, `build/alien --file app.alh --check-only`.

- When `--help` is absent and `opts["file"]` or `opts["jit-aln"]` ends with `".alh"` (checked BEFORE `xac-mat-keys`), `build/alien` enforces the strict v1 Mode Allowlist fail-closed and locates sibling `alien-surface` via verified `/proc/self/exe` (Linux; elsewhere fails closed with exit code `3` while standalone `build/alien-surface` stays supported).
- It transpiles into a private mode-`0700` per-invocation temp dir (`xac-mktemp-dir "xa_surface"`, always deleted via `xac-rm-temp-dir`), preserves sibling `.aln` imports and output-vs-input alias checks against the original `.alh` path, and remaps compile-stage diagnostics while leaving runtime stdio untouched (Section 8.2).

## 3. Lexical Structure, Trivia, Identifiers & Literals

### 3.1 Comments, Shebangs & Pragma-Safe Trivia Preservation

- **Byte-0 shebang (`#!...`):** recognized ONLY at byte `0` of a complete file (as `src/stdlib/xa_stdlib.aln:654-657`; never in `sexp("...")` fragment mode), preserved verbatim both ways.
- **Line comments and docblocks (bijective prefix table, `.aln` <-> `.alh`):** `;;;;` banner <-> `//!;`; `;;;` file/section comment <-> `//!`; `;;` docblock directly above a top-level or `module`-level definition (incl. pragmas `;; @opt-hot`, `;; lint:allow-long-fn`) <-> `///`; other `;;` lines <-> `//;`; `;` <-> `//`.
- **Block comments (`/* ... */`):** `.alh` only (nesting allowed), lowered to `;` line comments (a spelling normalization distinct from AST-lossless equality).
- **Attachment ownership & pragma safety:**
  - Leading comments and meaningful blank lines attach to the following top-level form, `module` member, or block statement and emit above it; lifted `loop` helpers emit *before* the enclosing function's `;;` docblock / `;; @opt-hot` / `;; lint:...` lines so pragmas stay on the user function.
  - Trailing end-of-line comments attach as trailing comments on their line; EOF comments attach to the module footer and emit verbatim at EOF.
  - **Pragma-safe interior comment rule:** in `to-aln`, trailing comments after `;` and `}` stay trailing on their owner, and other interior comments (between keywords, generics, parameters, call arguments) are hoisted above the enclosing declaration or statement (never dropped) with inline-pragma neutralization, so `@opt-hot` or `lint:` remarks can never activate as whole-line directives. In `from-aln`, any form containing an interior `;` comment is preserved verbatim via `sexp("...")`.

### 3.2 Identifiers, Bijective `snake_case`, Case Folding, Backticks & Qualified Names

- **Bijective `snake_case` <-> `kebab-case` (`_` <-> `-`):**
  - Strict canonical `snake_case` unbackticked identifiers matching `[A-Za-z][A-Za-z0-9]*(_[A-Za-z0-9]+)+` (`make_state`, `debit_safe`, `i64_vec`, `v_vstack`, `MY_VAL`) parse 1-to-1 to `.aln` kebab-case (`make-state`, `debit-safe`, `i64-vec`, `v-vstack`, `MY-VAL` -> folded `my-val`), and `from-aln` prints strict kebab-case symbols `[A-Za-z][A-Za-z0-9]*(-[A-Za-z0-9]+)+` whose `_`-form is not a reserved `.alh` keyword as bare `snake_case` with **zero backticks**.
  - Standalone `_` (wildcard), pure alphanumeric identifiers (`foo`, `i64`), and identifiers with leading `_`, trailing `_`, or consecutive `__` (`_x`, `_unused`, `foo_`, `a__b`, `__al_loop_f_go_0`) do NOT match strict `snake_case` and stay literal underscores in both directions with zero backticks.
  - Backtick raw identifiers (`` `foo_bar` ``) NEVER apply `_` <-> `-` translation; any `.aln` symbol literally in strict `snake_case` (`foo_bar`, `test_foo`), mixing `_` and `-` (`foo_bar-baz`), having leading/trailing/double `-` (`-foo`, `a--b`), colliding with a reserved `.alh` keyword after `_` conversion (`let-par` -> `let_par`, `with-arena` -> `with_arena`), or containing operator/punctuation bytes (`fx+`, `int->str`, `strbuf-push-byte!`) prints with backticks so `.aln -> .alh -> .aln` stays **100% AST-exact lossless**.
  - The same bijective `snake_case` rule applies consistently across function, `const`, `struct`, `enum`, variant, field, `type`, `newtype`, `trait`, parameter, local, `:only`/`export`, and `:keyword` (`:max_retries` <-> `:max-retries`, matching `r.max_retries` -> `(get r ':max-retries)`) names.
  - **Module paths stay verbatim:** dotted `module` and `import` paths (`module surface.parse_types`, `import fs_safe as fs;`) match filesystem module filenames and do NOT apply `_` <-> `-` translation (hyphens in module paths use backticks).
- **ASCII case folding & value-namespace collision check:** the reader folds ASCII uppercase to lowercase on ALL symbols (`|Point|` -> `point`). `.alh` tracks ONLY value-namespace declarations visible in the file/module (functions, `const`s, `enum`/`data` constructors; NEVER `struct`, `type`, `newtype`, or `trait` names, so `fn norm(point: Point)` is legal; names from unqualified wildcard `import <mod>;` of external `.aln` are out of scope).
  - Transpile-time error ONLY when a local binder (`let`, param, `match` binding) shadows an in-scope value declaration with the same folded name AND an expression in that scope writes the identifier in a **different ASCII case** matching the outer declaration (`let circle = Circle(1.0); Circle(2.0)`), with zero false positives.
- **Qualified members (`alias::member`)** map 1:1 to `alias/member` with bijective `snake_case` on both segments (`nn::swiglu_fwd` <-> `nn/swiglu-fwd`, `f::t_add` <-> `f/t-add`, `ag::value_and_grad` <-> `ag/value-and-grad`); `from-aln` splits `sym` ONLY when it has exactly one `/`, both segments format as bare bijective `.alh` identifiers (non-empty, non-keyword, round-tripping 1-to-1), and otherwise keeps backticks (so literal `a/b/c`, `foo::bar`, or literal-underscore `fs_safe/read-file` round-trip 100% losslessly).
- **Backtick raw identifiers (`` `...` ``)** escape any symbol with literal underscores (`foo_bar`), operator chars, spaces, keywords, or specials (`` `foo_bar` ``, `` `f64+` ``, `` `->` ``, `` `match` ``, `` `nil` ``, `` `NIL` ``); escapes `` \` ``, `\\`, `\n`, `\r`, `\t`, `\xHH`; raw LF/CR inside backticks is rejected.
- **`.aln` symbol bar-escaping (superset of `xa-std-sym-needs-bar`):** (1) **ASCII-fold `A-Z` to `a-z`** on decoded `s` first (so `` `NIL` `` emits `|nil|`, not bare `NIL`).
  - (2) Emit `|...|` (escaping `\` as `\\`, `|` as `\|`) iff folded `s` matches `src/stdlib/xa_stdlib.aln:670-704` `xa-std-sym-needs-bar` (empty `""`, `"."`, `"nil"`, leading `#`, parses as a number, or contains `|`, `\`, or delimiter/whitespace bytes `9, 10, 13, 32, 34, 39, 40, 41, 44, 59, 96`) OR contains control bytes `< 32` or `127`.
  - Non-ASCII UTF-8 and leading `:` (`:foo`) are NOT bar-escaped; round-trips through `parse-lisp` are value-preserving (`` `NIL` `` -> `|nil|`, `` `c\\d` `` -> `|c\\d|`).
- **Reserved `.alh` keywords:** `pub`, `fn`, `let`, `let_par`, `par_let`, `const`, `struct`, `enum`, `newtype`, `type`, `trait`, `impl`, `module`, `import`, `export`, `extern`, `on_error`, `test`, `if`, `else`, `otherwise`, `match`, `cond`, `case`, `loop`, `do`, `true`, `false`, `nil`, `where`, `as`, `dyn`, `record`, `with_arena`, `catch_return`, `if_some`, `when_some`, `if_match`, `when_match`, `values`, `sexp`.

### 3.3 Literals & Maximal-Munch Lexical Rules

- **Lexer contract:** `lib/surface/lex.aln` is single-pass maximal-munch with zero parser feedback; context-dependent splitting (`>>`, `>=`, `||`) and adjacent-span assembly (`-42`, `!fs-ro`) happen in the parser via exact byte spans (`tok.end == next.start`).
- **Integers:** decimal (`0`, `42`), hex (`0xFF`), binary (`0b1010`), optional `_` separators. Decimal emits verbatim (minus `_`); hex/binary accumulate as arbitrary-precision `int` with a **4,096-digit** per-literal cap (fail-closed).
- **Negative literals:** `-42` lexes as `TOK_MINUS` + `TOK_INT("42")` (`a-42`, `1-2` stay subtraction). In **prefix position**, a `TOK_MINUS` byte-adjacent (`minus.end == num.start`) to `TOK_INT`/`TOK_FLOAT` and NOT followed by a Level 11 postfix (`.`, `(`, `[`, `|>`) folds into literal `-42` / `-0.0`.
  - Followed by a postfix, `-` is Level 10 unary prefix: `-1.abs()` = `-(1.abs())`, `-2 |> abs` = `-(abs(2))`, like `-x |> abs` (`(-2) |> abs` passes `-2`); `-(42)` is the call `(- 42)`, distinct from literal `-42`.
- **Floats (`f64`):** `[0-9]+(\.[0-9]+)?([eE][+-]?[0-9]+)?` (must contain `.` or `e`/`E`), emitted **verbatim** (minus `_`), so `-0.0`, `1e309`, `-1e309`, and Ryu shortest literals keep exact `f64->bits`; `.aln` `+1.25` round-trips via `sexp("...")`.
- **Strings:** `"..."` with Alien escapes (`\n`, `\r`, `\t`, `\\`, `\"`, `\xHH`), raw UTF-8 verbatim.
- **Booleans & `nil`:** `false` and `nil` lower to `nil` in expression position. **Unconditionally shadow-proof `true`:** authored `true` ALWAYS lowers to **`(quote t)`** (truthy `t`, type `bool` under `--strict-types`, even with `t` shadowed by `let`, file `def`, `:only (t)` import, wildcard import, or macro).
  - `from-aln` prints `(quote t)` as `true` and bare `t` as identifier `t`, so round-trips are AST-exact in every scope (incl. `(def- poly-blep ((t f64)) ...)` -> `fn poly_blep(t: f64)`).
- **Keywords:** `:foo` (and `` :`raw-key` ``) lowers to `':foo` in evaluated expression position and to bare `:foo` in record type, record literal key, record pattern key, and `case` key positions (`':foo` inside `(map ':foo v)`).
- **Quoted symbol / datum literals:** `'sym`, `` '`raw-sym` ``, `'#[...]` (quoted datum vector, distinct from bare `#[...]`).

## 4. Formal Type, Effect & Refinement Grammar

Every `.aln` target type/effect/refinement form below is verified with `./build/alien --lib-dir lib --check-only` (incl. semantic call-site tests).

### 4.1 Type Operator Precedence (Highest to Lowest)

1. **PrimaryType:**
   - Named atoms `i64`, `u64`, `f64`, `int`, `num`, `bool`, `str`, `sym`, `any`, `list`, `vec`, `map`, `fn` (bare gradual callable), type vars (`a`), length vars (`N`), alias-qualified types (`mod::T`); singleton symbol types `'ok`, `` '`not-found` ``.
   - Generic / length-indexed: `Name<TypeArg, ...>` or `Name<TypeArg; LenExpr>` (`list<i64>`, `vec<i64>`, `vec<i64; 4>`, `map<str, i64>`, `Option<Result<i64, str>>`; packed `f64_vec<N>`, `i64_vec<N>`, `i32_vec<N>`, `f32_vec<N>`, `u8_vec<N>` -> `(f64-vec N)`, etc.).
   - **Structural record type:** closed `record { :k1: T1, :k2?: T2 }` <-> **`(record (:k1 T1) (:k2 :opt T2))`** (optional `:k2?: T2` emits `(:k2 :opt T2)`, NEVER `(:k2? T2)`); open `record { :k1: T1, :k2?: T2, .. }` <-> **`(record (:k1 T1) (:k2 :opt T2) &open)`**.
     - Bijective `snake_case` keys `:max_retries: i64` / `:max_retries?: i64` (and raw `` :`has_us`: i64 ``); same syntax for `!record { ... }` and `&record { ... }`. Record types and patterns enforce Alien's key restriction (`xa-rec-key-byte-ok-p`: printable ASCII `33..126` excluding whitespace and `` ( ) | " ' ; ` \ ``).
   - Tuple `(T1, T2, ...)` -> `(tuple T1 T2 ...)`; grouped `(T)` -> `T`; return-position multi-value `values(T1, T2, ...)` -> `(values T1 T2 ...)`; raw `sexp("...")`.
   - **Refinements (Alien's 2- vs 3-element syntax):** named-binder `(BaseType as var where pred)` <-> `(BaseType var pred)` for `type`, `newtype`, and general slots (`(i64 as n where n > 0)` <-> `(i64 n (> n 0))`); return-position (ONLY after `->`) `(BaseType where pred)` <-> `(BaseType pred)` with implicit `result` (`-> (i64 where result >= 0)` <-> `-> (i64 (>= result 0))`).
2. **PrefixType** (right-associative; nested `&&` borrows do not exist in Alien and are rejected fail-closed):
   - Nullable `?T` <-> `(? T)`.
   - **Unique/affine (`!`)**, only Alien's single-symbol and parameterized forms (arbitrary `(! T)` rejected fail-closed):
     - Bare: `!vec` <-> `!vec`, `!map` <-> `!map`, `!strbuf` <-> `!strbuf`, `!i64_vec` <-> `!i64-vec`, `!f64_vec` <-> `!f64-vec`, `!i32_vec` <-> `!i32-vec`, `!f32_vec` <-> `!f32-vec`, `!u8_vec` <-> `!u8-vec`.
     - Parameterized: `!vec<T>` <-> `(!vec T)`, `!vec<T; N>` <-> `(!vec T N)`, `!map<K, V>` <-> `(!map K V)`, `!f64_vec<N>` <-> `(!f64-vec N)`, `!i64_vec<N>` <-> `(!i64-vec N)`, `!i32_vec<N>` <-> `(!i32-vec N)`, `!f32_vec<N>` <-> `(!f32-vec N)`, `!u8_vec<N>` <-> `(!u8-vec N)`, `!record { :k1: T1, :k2?: T2 }` <-> `(!record (:k1 T1) (:k2 :opt T2))`.
   - **Borrowed (`&`)**, only Alien's forms (arbitrary `(& T)`, `(&open-record ...)`, nested `&&T` rejected fail-closed):
     - Bare: `&vec` <-> `&vec`, `&map` <-> `&map`, `&strbuf` <-> `&strbuf`, `&i64_vec` <-> `&i64-vec`, `&f64_vec` <-> `&f64-vec`, `&i32_vec` <-> `&i32-vec`, `&f32_vec` <-> `&f32-vec`, `&u8_vec` <-> `&u8-vec`, `&Name` <-> `&Name` (borrowed struct/newtype, e.g. `&Buf`, `&Point`).
     - Parameterized: `&vec<T>` <-> `(&vec T)`, `&vec<T; N>` <-> `(&vec T N)`, `&map<K, V>` <-> `(&map K V)`, `&f64_vec<N>` <-> `(&f64-vec N)`, `&i64_vec<N>` <-> `(&i64-vec N)`, `&i32_vec<N>` <-> `(&i32-vec N)`, `&f32_vec<N>` <-> `(&f32-vec N)`, `&u8_vec<N>` <-> `(&u8-vec N)`.
     - Records: `&record { :k1: T1, :k2?: T2 }` <-> `(&record (:k1 T1) (:k2 :opt T2))`, `&record { :k1: T1, .. }` <-> `(&record (:k1 T1) &open)`.
   - Trait object `dyn Trait` / `dyn Trait<Args>` <-> `(dyn Trait)` / `(dyn (Trait Args...))` (`dyn Source<!fs-ro>` <-> `(dyn (Source !fs-ro))`).
3. **CallableType:** `fn(A1, A2, ...) [CallableEffects] -> RetTypeNoUnion` <-> `(fn (A1 A2 ...) RetType [CallableEffects])`.
   - **Key disambiguation rule:** callable-type effects appear **BEFORE `->`** (`fn(i64) !io -> i64`, `fn(i64) (!io !fs) -> i64`, `fn(i64) !pure -> i64`, `fn(i64) () -> i64`), never after `-> RetType`: in `fn mk() -> fn(i64) !io -> i64 { ... }` `!io` belongs to the returned callable; in `fn mk() -> fn(i64) -> i64 !io { ... }` it belongs to `mk`.
   - `RetTypeNoUnion` binds tighter than `|`: `fn(i64) -> i64 | str` is `(or (fn (i64) i64) str)`.
4. **UnionType (lowest):** `TypeNoUnion ('|' TypeNoUnion)+` <-> `(or T1 T2 ...)`. Lambda parameter annotations (`|x: TypeNoUnion| ...`) and `match` type patterns (`p: TypeNoUnion`) take `TypeNoUnion` ONLY; unions there MUST be parenthesized (`|x: (i64 | str)| body`, `x: (i64 | str) => ...`).

### 4.2 Effects & Exact Canonical Preservation

- Any `!name` token (assembled from adjacent `!`, identifier, and `-` spans) is an effect: all 12 built-in capabilities of `src/comp/types/xa_comp_caps.aln` (`!io`, `!fs`, `!fs-ro`, `!fs-rw`, `!net`, `!exec`, `!try`, `!trace`, `!actors`, `!jit`, `!dyn`, `!ffi`) plus effect variables (`!e`, `!e1`, ...).
- **Pure functions vs pure callable types:** `def`/`def-` headers of pure functions **omit effects** (`alien-compiler` removes `!pure` there; `!pure` on a `fn`/`pub fn` header is rejected); callable types keep both `fn(A) !pure -> R` <-> `(fn (A) R !pure)` and `fn(A) () -> R` <-> `(fn (A) R ())` 1:1.
- **Single vs grouped:** `!io` <-> `!io`; `(!io !fs)` <-> `(!io !fs)`; `(!fs)` <-> `(!fs)` (multi-effect headers always use parens; Alien rejects unparenthesized `!io !fs`).
- **Fixed function header order:** `[pub] fn name<TypeLenEffParams>(params) [-> RetType] [Effects] [where TraitBounds] { body }`. Inline return refinements are ALWAYS parenthesized inside `RetType` (`-> (i64 where result >= 0)`); unparenthesized `where` after `[Effects]` is EXCLUSIVELY generic `:where` trait & associated-type bounds (`where Convert<a, b>, Elem<c> == i64`).

### 4.3 Contextual Token Splitting & Length Expressions

- **Inside `<...>`:** `TOK_SHR` (`>>`) splits into two `>` (`Option<Result<i64, str>>`, `list<dyn Source<!fs-ro>>`, `!vec<list<i64>>`); `TOK_GE` (`>=`) splits into `>` + `=` (`let x:vec<i64>=[];`).
- **Lambda boundary:** closing a lambda parameter list on `TOK_OROR` (`||`) splits it into the closing `|` and an inner lambda's opening `|` (`|x:i64||y| x`; `from-aln` emits `|x: i64| |y| x`).
- **`&&` in prefix type position** is **rejected** (`nested borrow types are not supported in Alien`); `TOK_ANDAND` is NOT split in type position.
- **Effect positions** (header `[Effects]`, `fn(...) [CallableEffects] ->`, `dyn Trait<...>`, `loop ... [Effects]`, `(!...)` groups) assemble `!` + adjacent identifier/`-` tokens (`tok.end == next.start`) into `!fs-ro`, `!fs-rw`; in expression position `!a-b` stays `(- (not a) b)`.
- **Vector length annotations** (`vec<T; LenExpr>`, `f64_vec<LenExpr>`): `LenExpr` parses additive/multiplicative/primary integer expressions (`N`, `N + 1`, `2 * M`, `(N + 1)`), stopping at `>`, `>>`, `>=`, or `,`.

## 5. Top-Level Forms, Modules & Authoring Sugar

Every `.aln` target form below is verified with `./build/alien --lib-dir lib --check-only` (and `--out-obj` / linked execution for FFI).

### 5.1 Core Top-Level Forms (1:1 Bijective)

1. **Functions (`def-` / `def`):** private by default (Rust and `AGENTS.md` closed-world `def-` practice).
   - `fn add(x: i64, y: i64) -> i64 { x + y }` <-> `(def- add ((x i64) (y i64)) -> i64 (+ x y))`; `fn pos(x: i64 where x > 0) -> i64 { x }` <-> `(def- pos ((x i64 (> x 0))) -> i64 x)`; `pub fn main() -> i64 !io { print("hi"); 0 }` <-> `(def main () -> i64 !io (print "hi") 0)`.
   - `pub fn fetch_or<a, !e>(st: a, k: str, d: str) -> str !e where Store<a, !e> { ... }` <-> `(def (fetch-or a !e :where (Store a !e)) ((st a) (k str) (d str)) -> str !e ...)`. Legacy `defun` / `defun-local` fall back to `sexp("...")` in `from-aln` (head symbol preserved). (In `where` associated-type equality constraints, both `Elem<c> == T` and `Elem<c> === T` lower to `(= (Elem c) T)`.)
2. **Structs:** `struct Point { x: f64, y: f64 }` <-> `(struct Point (x f64) (y f64))`; `struct Range { lo: i64 where lo >= 0 }` <-> `(struct Range (lo i64 (>= lo 0)))`; legacy `defstruct` -> `sexp("...")`.
3. **ADTs (`enum` <-> `data`):** `enum Option<a> { Some(v: a), None() }` <-> `(data (Option a) (Some (v a)) (None))`; bare symbol variants omit `()`: `enum MyData { Nums(xs: list<i64>), EmptyData }` <-> `(data MyData (Nums (xs (list i64))) EmptyData)` (keeping the `(None)` list vs `EmptyData` symbol distinction).
4. **Newtypes & aliases:** `newtype UserId = i64;` <-> `(newtype UserId i64)`; `newtype Port = (i64 as p where p >= 1 && p <= 65535);` <-> `(newtype Port (i64 p (and (>= p 1) (<= p 65535))))`; `type Score = i64;` <-> `(type Score i64)`; `type Pos = (i64 as n where n > 0);` <-> `(type Pos (i64 n (> n 0)))`.
5. **Traits & impls:** `trait Show<a> { fn show(self: a) -> str; }` <-> `(trait (Show a) (show ((self a)) -> str))`; `impl Show<Point> { fn show(self: Point) -> str { ... } }` <-> `(impl (Show Point) (def show ((self Point)) -> str ...))`.
   - `impl<a> Show<list<a>> where Show<a> { fn show(self: list<a>) -> str { ... } }` <-> `(impl (a :where (Show a)) (Show (list a)) (def show ((self (list a))) -> str ...))`.
   - **Visibility inside `trait`/`impl`:** in `impl`, `fn` emits `(def ...)` (never `def-`; `pub fn` rejected); in `trait`, abstract `fn name(...) -> R;` -> `(name (...) -> R)`. Multi-supertraits, associated types, and default methods in canonical shapes are supported; unusual shapes fall back to `sexp("...")`.
6. **Modules, imports, exports, C FFI:**
   - `module math { export { add }; pub fn add(x: i64, y: i64) -> i64 { x + y } }` <-> `(module math (export add) (def add ((x i64) (y i64)) -> i64 (+ x y)))`; `export { add, sub };` <-> `(export add sub)`.
   - `import str;` <-> `(import str)`; `import str as s;` <-> `(import str :as s)`; `import str { trim, starts_with };` <-> `(import str :only (trim starts-with))`. Dotted module/import paths keep underscores verbatim (matching on-disk filenames like `fs_safe.aln`); for unaliased underscore modules (`import fs_safe;`), either add an alias (`import fs_safe as fs; fs::read_file(...)`) or backtick the literal qualifier (`` `fs_safe`::read_file(...) ``). **v1 scope:** `import` resolves `.aln` modules via `--lib-dir` and `dirname(<entry>)` (`.alh`-importing-`.alh` deferred to v2).
   - `extern "C" "llabs" fn c_llabs(x: i64) -> i64;` <-> `(extern-c c-llabs "llabs" ((x i64)) -> i64)` (C `long long llabs(long long)`, ABI width = Alien `i64` on 64-bit LP64 Linux/macOS; Section 10 runs a preflight-gated linked call on `-5000000000`).
   - `export "C" "api_add" my_add(a: i64, b: i64) -> i64;` <-> `(export-c "api_add" my-add ((a i64) (b i64)) -> i64)`; with `on_error -1` <-> `(export-c "api_add2" my-add ((a i64) (b i64)) -> i64 :on-error -1)`.
7. **Unified raw S-expression escape hatch (`sexp("...")`):** valid in **all five positions** (top-level, block statement, expression, pattern, type); v1 provides **ONLY the byte-safe string transport** (no raw brace mode).
   - **Fragment-mode validation:** decode `.alh` string escapes (`\"`, `\\`, `\n`, `\r`, `\t`, `\xHH`), then parse with `lib/surface/sexpr.aln` in **fragment mode** (`#!` at byte 0 is NOT a shebang; rejects empty and multi-datum payloads, `#(a . b)`, dangling `'`); must yield **exactly 1** datum.
   - **Safe boundary emission:** a bare `.` datum emits as **`|.|`** (so `#[a, sexp("."), b]` emits `#(a |.| b)`, not rejected `#(a . b)`); at byte 0 of the emitted file (no file shebang), a top-level fragment starting with `#!` gets a leading newline so `parse-lisp` does not strip it; fragments are whitespace-separated from neighbors and get a trailing `\n` when they end in a `;` comment (so it cannot swallow generated `)`).

### 5.2 Deterministic Authoring Sugar (`.alh -> .aln`)

1. **Constants (`const` / `pub const`):** `const MAX: i64 = 100;` -> `(def- MAX () -> i64 100)`; `pub const MAX: i64 = 100;` -> `(def MAX () -> i64 100)`.
   - A per-scope pre-pass (file scope and each `module` independently; forward references allowed, no leaking from `module a` into `module b`) rewrites unshadowed bare `MAX` to `(MAX)` **only in evaluated expression position** (never pattern binders, `case` keys, or quoted datums).
   - A `pub const MAX` in same-file `module m` needs explicit `export { MAX };` in `m` AND an import (`import m as m;` for `m::MAX` -> `(m/MAX)`, or `import m { MAX };` for `MAX` -> `(MAX)`); no synthesized hidden imports/exports. Local shadowing (`let MAX = 1;`) wins; explicit `MAX()` is a diagnostic instructing bare `MAX`.
2. **Tests:** `test basic_math { assert(add(2, 3) == 5); 0 }` -> public `(def test_basic_math () -> i64 ...)` (`(def test_basic_math () -> i64 !io ...)` for `test basic_math !io { ... }`). The generated `test_` prefix keeps its literal underscore for Alien test-runner discovery (call it directly from `.alh` via backtick `` `test_basic_math`() `` if ever needed).
3. **Checked, hygienic, tail-recursive `loop`:** `loop go(p1: A1 = e1, p2: A2 = e2) -> RetType [!caps] { body }`; initializers `e1, e2, ...` evaluate **sequentially left-to-right** (like `let*`); `[!caps]` defaults to the enclosing function's effects (pure inside `par_let`/`future` workers).
   - **Allowed scopes (v1):** top-level and `module`-level `fn`, `pub fn`, and `test` ONLY, in files with **NO `import` statements** and **NO top-level or `module`-level `sexp("...")`** (so no external or opaque definition can collide with a generated `__al_loop_*` helper); rejected in `impl` methods, `trait` defaults, and non-function positions.
   - **Hygiene:** one bottom-up scope walk (HAMT `map`, no nested-body rescans) computes free variables (ignoring quoted datums, walking quasiquote unquotes, rejecting `sexp("...")` in liftable bodies). Helper `__al_loop_<fn>_<name>_<idx>` is checked against all case-folded declarations and lexical binders in scope, incrementing `<idx>` until fresh; only references resolving lexically to the loop binder are rewritten (inner `let go = ...` respected).
   - **Captures (v1):** each captured variable MUST be bound by an **explicitly type-annotated** enclosing parameter (`fn f(n: i64)`) or `let` (`let n: i64 = ...`) whose own declared type is in the **verified non-affine capture subset** (no override annotations on unannotated locals); max 64 captures per loop.
     - Subset: scalars `i64`, `u64`, `f64`, `int`, `num`, `bool`, `str`, `sym`; non-unique containers `list<T>`, `vec<T>`, `vec<T; N>`, `map<K, V>`, `tuple`, `record`, `?T`, `(T1 | T2)` with recursively-in-subset elements; borrowed types (`&T`, `&vec<T>`, `&strbuf`, `&record`, etc.); callables (`fn(...)`); same-file `struct`/`enum` with in-subset fields; same-file `type` aliases with in-subset expansion (cycles rejected).
     - Rejected fail-closed: unannotated local captures, **all generic type variables `a`** (Alien may instantiate even unconstrained `a` with affine `(!vec i64)`), `!`-prefixed unique types, `newtype` names, unexpanded/imported `type` aliases and unknown `mod::T`, and refinement types in captures or loop return types. Effect-polymorphic `<!e>` headers stay supported when referenced by the loop's effect clause.
   - **Static tail-call verification:** every reference to `go` in `body` MUST be a direct `go(a1, ...)` in **syntactic tail position** (tail of `body`, `if` branches, `cond`/`case`/`match` arm tails, `let`/`bind`/`do` tail; never inside arithmetic, call arguments, closures, `with_arena`/`catch_return` non-tail wrappers, or value position `map(go, xs)`; no jumps to an outer loop in v1).
     - Lowering creates **zero closure objects and zero capture containers** and emits direct self-tail calls (O(1) stack verified at `100,000` iterations under a 1 MiB stack at `-O0` and `-O2`); call-boundary ABI boxing/guards remain `alien-compiler`'s.
   - **Emission & `ALMAP1`:** lifted `(def- ...)` helpers emit **BEFORE** the enclosing function's `;;` docblock / `;; @opt-hot` / `;; lint:...` lines and register a `loop` record in `ALMAP1` so errors remap to `<fn> (loop <name>)`.

## 6. Statements, Blocks, Control Flow, Patterns & Expressions

### 6.1 Blocks, Bodies, Single-Expression Slots, `do`, `let`, `let_par`, `bind`, `par_let`

- **Body-list slots** (`fn`/`pub fn`/`lambda`/`let`/`let_par`/`par_let`/`bind`/`with_arena`/`catch_return`/`when_some`/`when_match`/`match` arms/`case` arms/explicit `cond` arms without `_`): statements splice into the multi-expression body, NO synthetic `(progn ...)`: `pub fn f() { a; b }` <-> `(def f () a b)`.
- **Single-expression slots** (`if` then/else, `if_some`/`if_match` branches, nested `if` from `cond { ..., _ => default }`): `{ e }` -> `e`; a leading-`let` block `{ let x = 1; s2; tail }` -> `(let* ((x 1)) s2 tail)` (or `(bind ...)` for `let (a, b)`); other multi-statement blocks `{ a; b }` -> **`(progn a b)`** (never malformed `(if c a b d)`).
- **Explicit `progn` (`do { e1; e2; ... }`):** `do { a; b }` <-> `(progn a b)`, `do { e }` <-> `(progn e)`, `do {}` <-> `(progn)`.
- **`let` -> `let*`:** consecutive `let`s in ONE block lower to ONE `(let* ((x e1) (y e2)) body...)`; nested `let*` uses a braced block, so `(let* ((x 1)) (let* ((y 2)) z))` prints as `{ let x = 1; { let y = 2; z } }` (AST-exact).
- **`let_par` -> `let`:** `let_par { x = e1, y: i64 = e2 } { body... }` <-> `(let ((x e1) ((y i64) e2)) body...)`. **`let (a, b) = e;` -> `bind`:** `let (a: i64, b: str) = f(); body...` <-> `(bind ((a i64) (b str)) (f) body...)` (Alien multiple values, NOT `(tuple T1 T2)`; legacy `mv-let` -> `sexp("...")`). **`par_let` -> `par-let`:** `par_let { a = e1, b: i64 = e2 } { body... }` <-> `(par-let ((a e1) ((b i64) e2)) body...)`.
- **Block-statement termination (as Rust):** `;` is optional after `}`-terminated block-like statements (`if`, `match`, `cond`, `case`, `loop`, `do`, `let_par`, `par_let`, `with_arena`, `catch_return`, `when_some`, `when_match`), required between others.
  - **In statement position a block-like statement ends at its `}` and is NEVER continued by an infix or postfix token** (`-`, `[`, `(`, `.`, `|>`): `{ if c { a } -1 }`, `match x { ... } [1, 2]`, `do { f } (y)` are TWO statements; parenthesize to continue (`(if c { a } else { b }) - 1`). A trailing `;` with no final expression emits `nil`; `from-aln` prints explicit `nil` tails.

### 6.2 Control Flow, `cond`, `case`, `match`, Lambdas & Special Blocks

- **`if`:** `if c { a } else { b }` <-> `(if c a b)`; `if c { a }` <-> `(if c a)` (distinct from `(if c a nil)`; branches use the Section 6.1 single-expression rule).
- **`cond` (shadow-proof & lossless):** `cond { c1 => b1, c2 => b2, _ => default }` lowers **unconditionally to nested `(if c1 b1' (if c2 b2' default'))`**, arms via the Section 6.1 single-expression rule (`(if c (progn a b) d)`), immune to shadowing of `t`/`else`/`otherwise` and exhaustive under `--strict-types`.
  - Canonical clauses are bijective: `cond { c1 => b1, t => default }` <-> `(cond (c1 b1) (t default))`, `cond { c1 => b1, else => default }` <-> `(cond (c1 b1) (else default))`, `cond { c1 => b1, otherwise => default }` <-> `(cond (c1 b1) (otherwise default))` (body-list arms), so `from-aln` prints `(cond (c1 b1) (t default))` cleanly in all files (even with shadowed `t` or wildcard imports); only test-only 1-element clauses `(cond (x) ...)` fall back to `sexp("...")`.
- **Exhaustive `case expr { KeySpec => body, ... }`** with unevaluated `KeySpec` datums:
  - Single atom (`int`, `str`, keyword `:ident` / `` :`raw` ``, plain/backtick symbol): `1 => a`, `get => a`, `:get => a`, `` `not-found` => a `` -> `(1 a)`, `(get a)`, `(:get a)`.
  - Datum lists: `(get) => a` -> `((get) a)`, `(else) => a` -> `((else) a)`, `(t) => a` -> `((t) a)`, `(:post, :put) => a` -> `((:post :put) a)`.
  - Catch-all: `else => d` and sugar `_ => d` both lower to `(else d)` (Alien `case` catch-alls are ONLY `t` and `else`, never `otherwise`; rare `(case ... (t d))` -> `sexp("...")` in `from-aln`).
  - **Rejected:** bare **atom** keys (incl. backticked `` `t` `` / `` `else` `` / `` `ELSE` ``) folding to `t`, `else`, `true`, `false`, `nil`, and quoted `'sym` keys, with a diagnostic instructing `(t)` / `(else)`; the unquoted keyword arm `else => d` stays the default clause.
- **Exhaustive `match expr { Pattern [if guard] => body, ... }`**, patterns highest to lowest:
  1. PrimaryPattern: `_`; literals (`int`, `float`, `str`, `nil`, `true` / `t` as boolean truthy literal matching Alien `(match x (t 1) (_ 2))`, not a binder, `'sym`, bare `:foo` -> `':foo`); var binder `x` (not `t`/`true`); constructors `Some(p1, p2)`, `None()`; vector `#[p1, p2]`; record `record { :k1, :k2: p2 }` (pun `(:k1)` vs `(:k2 p2)` preserved; optional record patterns `(:k :opt p default)` -> `sexp("...")` in v1); grouped `(Pattern)`; `sexp("...")`.
  2. TypePattern `PrimaryPattern ':' TypeNoUnion` -> `(: p T)` (nested in a record field: `record { :a: (x: i64) }`).
  3. OrPattern `TypePattern ('|' TypePattern)+` -> `(or p1 p2 ...)` (`_: i64 | Some(_) => 0` is `(or (: _ i64) (Some _))`).
  4. `else => body` -> `(else body)` (distinct from `_ => body` -> `(_ body)`).
- **Lambdas** (param types are `TypeNoUnion`; no effect clause, as `(lambda (params) [-> Ret] body...)`): `|x, y| x + y` <-> `(lambda (x y) (+ x y))`; `|x: i64, y: (i64 | str)| -> i64 { x * 2 }` <-> `(lambda ((x i64) (y (or i64 str))) -> i64 (* x 2))`; `|| 42` <-> `(lambda () 42)`. A lambda declaring `-> RetType` MUST have a `{ ... }` body.
- **Scoped special forms:** `with_arena { body... }` <-> `(with-arena body...)`; `catch_return { body... }` <-> `(catch-return body...)` (no tag; uses `return_val(e)`).
  - `if_some x = e { then } else { els }` <-> `(if-some (x e) then els)` (multi-binding `if-some` -> `sexp("...")`); `when_some x = e { body... }` <-> `(when-some (x e) body...)`; `if_match p = e { then } else { els }` <-> `(if-match p e then els)` (no outer parens); `when_match p = e { body... }` <-> `(when-match p e body...)`.
- **`from-aln` `sexp("...")` fallback table:** non-call special forms without `.alh` sugar (`pack-dyn`, `recv-match`, multi-binding `if-some`, `defun`, `defun-local`, `defstruct`, `mv-let`, `defmacro`, quasiquote/backquote macros, `asm`, `unsafe`, etc.), so a type/binding argument is never misprinted as an expression.

### 6.3 Collections & Datum Vectors

- Runtime vector `[e1, e2, e3]` <-> `(vec e1 e2 e3)` (`[]` <-> `(vec)`).
- Datum vector `#[D1, D2, ...]` <-> `#(D1 D2 ...)` with **Datum grammar** (not expressions): `int`, `float`, `str`, `nil`, plain/backtick symbol (`t` emits `t`), `:kw`, `'D`, nested `#[D, ...]`, `sexp("...")`; quoted `'#(a)` prints as `'#[a]` <-> `(quote #(a))`.
- Record / map literal `#{ :k1: v1, :k2: v2 }` <-> `(map ':k1 v1 ':k2 v2)` (`#{}` <-> `(map)`; computed `#{ k => v }` -> `(map k v)`; kebab keys `:max_retries: 3` <-> `':max-retries`; literal-underscore keys `` :`has_us`: 3 ``).

### 6.4 Expression Operator Precedence (Pratt Parser, Rust/Swift Order, Lowest to Highest)

1. `a || b` <-> `(or a b)`; 2. `a && b` <-> `(and a b)` (both left-assoc, binary only; n-ary `(or a b c)` prints as a call or `sexp("...")`).
3. Equality & comparison (non-assoc, 100% AST-exact lossless across `equal`, `=`, and `eq`):
   - Structural/polymorphic equality: `a == b` <-> `(equal a b)`, `a != b` <-> `(not (equal a b))`.
   - Numeric equality: `a === b` <-> `(= a b)`, `a !== b` <-> `(not (= a b))` (binary only; eliminates `` `=`(a, b) `` while preserving exact AST distinction from `equal` and `eq`).
   - Identity equality: `(eq a b)` <-> `eq(a, b)` (plain call, zero backticks, distinct from both `==` and `===`).
   - Ordering: `a < b` <-> `(< a b)`, `a <= b` <-> `(<= a b)`, `a > b` <-> `(> a b)`, `a >= b` <-> `(>= a b)` (infix ONLY when arity == 2).
4. `a | b` <-> `(fxor a b)`; 5. `a ^ b` <-> `(fxxor a b)`; 6. `a & b` <-> `(fxand a b)` (tighter than `==`/`===`: `x & 1 == 0` is `(equal (fxand x 1) 0)`); 7. `a << b` <-> `(fxshl a b)`, `a >> b` <-> `(fxshr a b)` (all left-assoc).
8. `a + b` <-> `(+ a b)`, `a - b` <-> `(- a b)`; 9. `a * b` <-> `(* a b)`, `a / b` <-> `(/ a b)`, `a % b` <-> `(mod a b)` (left-assoc, infix ONLY when arity == 2).
10. Unary prefix `!e` <-> `(not e)`, `-e` <-> `(- e)` (non-literal or `-(42)` operand; below Level 11, so `-1.abs()` is `-(1.abs())` and `-2 |> abs` / `-x |> abs` are `-(abs(2))` / `-(abs(x))`).
11. Postfix (left-assoc): call `f(a, b)` <-> `(f a b)` (`mk()(41)` <-> `((mk) 41)`); index `v[i]` <-> `(at v i)` (slices via `sub(s, i, j)` / `vec_sub(v, i, j)`); method/UFCS `obj.f(a, b)` -> `(f obj a b)` (`from-aln` prints `f(obj, a, b)`); pipe `x |> f(a, b)` -> `(f x a b)`, `x |> f` -> `(f x)`.
    - **Pipe precedence:** unlike F#/Elixir/OCaml, `|>` is postfix Level 11 with RHS restricted to `PipeCallee` (`[alias::]ident` or `[alias::]ident(args...)`): `x |> f(1) + 2` = `(x |> f(1)) + 2`; `a + b |> f` = `a + (b |> f)` (write `(a + b) |> f`); `x |> f(1) == y |> g(2)` = `(x |> f(1)) == (y |> g(2))`; `a && b |> f(1)` = `a && (b |> f(1))`; `x |> a.b(c)` is rejected fail-closed.

### 6.5 Pretty-Printer Formatting & 78-Column Soft Wrapping (`lib/surface/print.aln`)

- `from-aln` targets a **78-column soft line-width budget** using rope concatenation and step-bounded rope width checks (`ph/rope-fits-p`), never double-printing expression subtrees (expression/statement printing is strict `O(output)`; flat type, pattern, and datum string printers are bounded by the parser's 512 nesting cap):
  - Function and trait-method headers (`format-fn-header`) break `where` clauses (including multi-bound `where` lists), parameters one-per-line, and/or return tails when the signature exceeds 78 cols, and force multi-line `{ ... }` bodies whenever header + inline body exceeds 78 cols.
  - Multi-binding `let_par` and `par_let` blocks always render one binding per line (`indent + 2`); long `let`, `let (a, b) =`, and `let_par` binding RHS values wrap after `=` onto `indent + 2`.
  - Long calls, nested call/UI trees, vector literals `[...]`, map literals `#{...}` (including long `:k: v` entries; key validity is pre-checked in O(k) before rendering values), `struct` fields, `enum` payload variants, `export { ... };` / `import m { ... };` lists, `if` branches, `if_some` / `when_some` / `if_match` / `when_match` headers and branches, `match`/`case` headers, guards, and multi-key lists, binary infix expressions, and `cond`/`case`/`match` arms break onto continuation lines when their single-line form exceeds the column budget while preserving 100% AST-exact round-trip fidelity (within the parser's 512 expression-nesting cap).
  - **Soft-target boundaries (intentional non-breaking cases):** individual lines can exceed 78 columns when an item approaches 78 columns with its indentation and attached punctuation (trailing `,`, `{`, `()`, or infix operator after a ~74+ char LHS), for non-breaking expression forms (such as `if <cond>` without an internal break in `<cond>` or index expressions `a[b]`), for flat single-line printers (multi-field patterns, type structure outside embedded refinement predicates, datum vectors `#[...]`, generic type-parameter lists `<...>`, lambda headers `|...| [-> Ret]`), for unbreakable long literals/comments, and for raw `sexp("...")` fallbacks.

**Alien numeric/bitwise semantics (vs Rust/Swift):** `/` and `%` (`mod`) are **floored** (`(-7) / 2 == -4`, `(-7) % 3 == 2`); `<=`, `>=`, and unary `-e` are **integer-only** (on `f64` they raise `Expected integer`; use `0.0 - x` or `f64` helpers); `+`, `-`, `*` promote to BigInt `int` on overflow, while `<<`, `>>`, `|`, `&`, `^` are 61-bit fixnum ops (`fxshl`/`fxshr`/`fxor`/`fxand`/`fxxor`) that wrap/trap on BigInt.

## 7. Source Maps (`ALMAP1`) & Diagnostic Remapping

### 7.1 Strict Parent-Indexed Positive-Width Wire Format (`ALMAP1`)

Path and symbol fields are double-quoted escaped strings (`\\`, `\"`, `\n`, `\r`, `\t`). Coordinates are 1-based lines and 1-based UTF-8 byte columns, capped at `2^30` (`1073741824`), half-open `[l0:c0, l1:c1)`.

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

- **Load-time validation:** magic line MUST be `ALMAP1`; headers `src`, `gen`, `gen_sha256`, `src_sha256` MUST each appear **exactly once** before any `loop` or `M` row; both digests MUST be 64-character lowercase hex.
- **Dual-snapshot verification & line index:** `map-errors` reads BOTH `gen` and `src` once (rejecting missing, unreadable, or non-regular files), verifies `sha256(gen_bytes) == gen_sha256` AND `sha256(src_bytes) == src_sha256`, and builds 1-based line-offset/length indexes for both in one `O(src_bytes + gen_bytes)` scan.
  - Lines split on `\n` (`0x0A`); a `\r` (`0x0D`) right before `\n` is excluded from line width; a non-empty file ending in `\n` has `N` lines (`1..N`, no phantom EOF line); a 0-byte file has `0` lines and accepts `0` coordinate rows.
  - Valid columns on line `L` (`1 <= L <= line_count`) are `1 .. line_len(L) + 1` (`line_len(L) + 1` is the half-open end-of-line column). **Every endpoint** (`(l0, c0)`, `(l1, c1)`) of every `loop` record (vs `src`) and `M` row (`aln_*` vs `gen`, `al_*` vs `src`) MUST be in bounds; violations fail closed even when both digests match.
- **`loop` records** (zero or more, before `M` rows): unique helper symbols; `0 <= capture_count <= 64`; strictly positive lexicographic range (`al_l1 > al_l0` OR `(al_l1 == al_l0 && al_c1 > al_c0)`; reversed `2:1 .. 1:2` rejected).
- **`M` rows** (0-indexed `row_idx = 0, 1, ...`): `<kind>` is one of `D` (declaration), `L` (lifted loop), `C` (call-head identifier use), `U` (other expression/identifier use/stmt), `N` (unnamed); **strictly positive width** on BOTH `aln_*` and `al_*` (`l1 > l0` OR `(l1 == l0 && c1 > c0)`; no empty `[l:c, l:c)`).
  - **Nested disjoint-sibling tree:** `parent_idx` is `-1` (root) or `0 <= parent_idx < row_idx`; rows ordered by `(aln_l0, aln_c0)` ascending (equal starts: parent first, wider end `(aln_l1, aln_c1)` descending); consecutive siblings satisfy `prev_sibling.aln_end <= next_sibling.aln_start`; when `parent_idx >= 0`, the parent contains the child (`parent.start <= child.start`, `child.end <= parent.end`).
- **`O(log M + depth)` lookup:** binary search (`O(log M)`) for the greatest `row_idx` with `(aln_l0, aln_c0) <= (query_l, query_c)`, then walk `r -> parent[r] -> ...` (`O(depth)`) to the innermost covering interval (snippets sliced from in-memory `src_bytes` via the `src` line index in `O(line_len)`).
- On any missing file, digest mismatch, or invalid coordinate/structure, `map-errors` refuses to remap or fabricate carets, warns strictly on stderr (never corrupting stdout/JSON), and passes the raw diagnostic through.

### 7.2 Provenance-Preserving Diagnostic Remapping (`map-errors`)

Raw `alien-compiler` failures (`Type error in f`, `Unbound variable`, `Arity mismatch`, `Capability error in f`, `Non-exhaustive match`) are spanless one-liners; `--warn` warnings (and span-bearing tools) emit real `<gen>:<L>:<C>` spans. Provenance is kept strictly (a heuristic lookup is NEVER promoted to an exact `"location"`):

1. **Exact positional span (`<gen>:<L>:<C>`, `C > 0`):** remapped ONLY for a genuine upstream span inside a covered `ALMAP1` interval with verified digests/line bounds: `"location": "<src>:<al_l0>:<al_c0>"` in `--json-diag`, plus `.alh` snippet + caret in non-`--plain` mode; uncovered points pass through.
2. **Columnless line span (`<gen>:<L>`, `C == 0`):** mapped at **line granularity** only (`<src>:<al_l0>`, no caret).
3. **Lifted-loop rewrite:** diagnostics naming a registered helper `"__al_loop_<fn>_<name>_<idx>"` display as `"<fn> (loop <name>)"`, append `note: loop '<name>' at <src>:<al_l0>:<al_c0>`, and, on arity diagnostics with `capture_count > 0`, `note: loop '<name>' captures <K> outer variable(s)`.
4. **Declaration & first-use notes for spanless errors (`"location"` stays `null`):**
   - `... in <fn>:` (`Type error in foo`, `Capability error in foo`) and `Non-exhaustive match on <type>:` look up `<name>` case-insensitively ONLY among kind-`D` rows (`enum`/`data` declarations for `Non-exhaustive match`); a unique match (`count == 1`) appends `note: declared at <src>:<al_l0>:<al_c0>` (stderr and `--json-diag` `"notes"`), none when unmatched or ambiguous.
   - `Unbound variable: <s>` searches kind-`C`/`U` rows (within the named function's `D` span when known): `note: first use at <src>:<al_l0>:<al_c0>`. `Arity mismatch: <fn>` prefers kind-`C` rows, else `U`: `note: first call at <src>:<al_l0>:<al_c0>`. Ambiguous or unrecognized spanless diagnostics pass through.
5. **Imported `.aln` modules & bundled/macro-staged temp files (`xa_bundle_*.aln`):** positional diagnostics for any path != `ALMAP1.gen` pass through (no fabricated `.alh` carets); unique kind-`D` declaration notes still appear, labeled `note: declared at ...`.
6. **Structured JSON:** `--json-diag` emits `{"error": "<first-line>", "location": "<src>:<L>:<C>" | null, "notes": [...], "mapped_stderr": "..."}` so `xac-emit-build-fail` under `--json` carries exact locations and notes without first-line truncation; `--json-warnings` remaps `(file, line, col)` in `build/alien --warn --json` warning arrays from `<gen>` to `<src>` (remapper warnings go to stderr).

## 8. Security, Filesystem Safety & `build/alien` Integration

### 8.1 Standalone `alien-surface` Filesystem Safety

- **Inputs (as `build/alien` `.aln` policy):** non-empty, no NUL/control bytes, resolving via `sys-stat` to an existing regular file (symlinked regular files allowed; directories/FIFOs/sockets/devices rejected).
- **Pairwise alias rejection** across `(input, --out, --sourcemap)` in `tools/xa_surface.aln` before any write: canonical `(realpath(parent) + "/" + basename)` catches aliasing even when both outputs are new (`--out foo --sourcemap foo`); `sys-stat` identity plus `[ "$1" -ef "$2" ]` fallback (as `xac-output-alias-sts-p`, `tools/alien_cli/xa_cli_compile_b.aln:361`) catches hard-link and symlink-target aliasing.
- **Symlink-safe publication:** each output lives in an existing non-symlink ancestor directory (`fs_safe/symlink-ancestor-p`, permitting macOS `/tmp` and `/var`) and is not itself a symlink or directory; publication uses `sh/write-atomic` (sibling temp + non-symlink re-check + `sys-rename`, temp removed on error). With both `--out` and `--sourcemap`, both temps are staged (`bytes-write-file`) and both destinations verified before the two `sys-rename` calls (unrenamed temps unlinked on error).
- **Honest POSIX boundary (zero `src/` edits):** stdlib `bytes-write-file` lacks `openat2`/`O_EXCL` dir-fd primitives, so standalone output safety assumes trusted, non-hostile parent directories and non-transactional two-file publication via separate `rename(2)` calls.

### 8.2 Integrated CLI `.alh` Hook in `build/alien` (Zero Extra Syscalls on Non-`.alh` Paths)

1. **Early `--help`, TV routing & zero-allocation classification:**
   - `tools/xa_cli.aln` checks `(if (get opts0 "help") (xac-print-help) ...)` right after `xac-parse-args-loop`, BEFORE `xac-mat-keys` and the hook, so `build/alien --help --file <unreadable-or-FIFO.alh>` exits `0` without opening the FIFO or touching disk.
   - TV routing without touching the 3,000-line `xa_cli_core.aln`: `xac-has-tv-flag-p` in `tools/xa_cli.aln` also skips the value after `--opt-notes-out`, `--opt-notes-fn`, `--opt-notes-pass` (a stock `.aln` TV-routing fix noted in commit/changelog);
     - `tools/tv/alien_tv_driver.aln` adds a 4-line `.alh` rejection right after `parse-tv-args` (handling `--verify-compile-fn`, `--tv-no-cache`, `--help`, duplicate `--file`), failing closed with exit code `2`: `"--verify-compile requires .aln input; run alien-surface to-aln first"`.
   - `xac-has-alh-ext-p`: `(and (stringp p) (fx>= (len p) 4) (string-eq-at p (fx- (len p) 4) ".alh"))` (no `sub` allocation), applied to BOTH `opts["file"]` and `opts["jit-aln"]` right before `xac-mat-keys`: `.aln` inputs cost 2 map lookups + 4-byte compares, zero argv scans, syscalls, or allocations; a FIFO named `p.alh` cannot bypass classification under `file.in`.
2. **Strict Allowlist v1 `.alh` Mode Matrix (fail-closed BEFORE transpiling):** ANY flag outside these lists is rejected with a diagnostic pointing to `alien-surface to-aln` (honoring `--json`).
   - Entry selector: `--file <path>` (required). Primary modes: `--check-only`, `--run` / `--call`, `--bin` / `--out-elf`, `--out-obj`, `--link-exe`, `--link-shared`, `--link-staticlib`.
   - Options: `-O0`, `-O1`, `-O2`, `-Os`, `--strict-types`, `--no-typecheck`, `--warn`, `-Werror`, `--json`, `--lib-dir`, `--diag-format`, `--target`, `--caps`, `--args`, `--compiler`.
   - Rejected examples: `--pgo-emit-marks`, `--pgo-anchor`, `--pgo-profile`, `--mod-cache`, `--emit-air`, `--emit-air-l`, `--expand-macros`, `--opt-notes*`, `--alien-s`, `--freestanding`, `--jit-aln`, `--fmt*`, `--render`, `--lean`, `--verify*`, `--debug-info`, `--auto-xao`, `--assemble`, `--compile-daemon`, `--daemon`, `--fast`, `--manifest`, `--xao-cache`, `--lib`, `--emit-symmap`, `--file-arg`, `--check-contracts`.
3. **Verified process-image provenance & private staging:**
   - Read `(sys-readlink "/proc/self/exe")` only (NEVER caller-supplied `argv0`). Without `/proc/self/exe` (incl. macOS, whose `_NSGetExecutablePath` needs `src/` edits) the hook **fails closed with exit code `3`**: `"ERROR: integrated .alh dispatch requires verified /proc/self/exe (Linux); use build/alien-surface to-aln directly on this host"`; standalone `build/alien-surface` works on Linux and macOS.
   - `(xac-path-join (xac-dirname self-exe) "alien-surface")` must have `xac-path-symlink-hit` = `nil`, be a **regular file** per `sys-lstat`, and pass `(sys-eaccess-x surface-bin)`; else exit code `3`: `"ERROR: alien-surface binary not found or untrusted at <path> (run make build/alien-surface)"`.
   - Fresh mode-`0700` temp dir via `xac-mktemp-dir "xa_surface"` (deleted via `xac-rm-temp-dir` on every exit path); run `alien-surface to-aln <in.alh> --out <tmp>/surface.aln --sourcemap <tmp>/surface.alh.map` (`<tmp>` = that dir); on failure report via `xac-err-opts opts "surface" msg 1 t0`.
   - On success bind `opts["file"] = <tmp>/surface.aln`, `opts["surface-orig-file"] = <in.alh>`, `opts["surface-map"] = <tmp>/surface.alh.map`, `opts["surface-bin"] = <surface-bin>`, **do NOT set `opts["orig-file"]`**, and pass `(xac-try-stat staged-aln)` as `file-st` into `xac-dispatch-st`.
4. **Imports, alias guards & diagnostic boundaries:**
   - Sibling imports (`tools/alien_cli/xa_cli_bundle.aln:1777`): `entry-dir` = `(xac-dirname (or (get opts "surface-orig-file") entry-path))`. Alias guard (`tools/alien_cli/xa_cli_compile_b.aln:430`): `(xac-output-alias-st-p output out-st (get opts "surface-orig-file"))` for all allowlisted outputs.
   - `--check-only` JSON `file` label (`xa_cli_compile.aln:2112`) prefers `(get opts "surface-orig-file")`, so `--check-only --json` reports `<in.alh>`. `--warn --json` visibility: `--bin`/`--out-elf`/`--out-obj`/`--link-*` emit remapped `"warnings":[...]` in the build-ok envelope (`xac-emit-build-ok-sized`); any mode + `--warn -Werror --json` in the error envelope (`xac-run-static-warnings`).
     - `--check-only --warn --json` carries remapped `"warnings":[...]` in `xac-emit-check-ok` (1-line inclusion of `(get opts "warn-json")`; a stock `.aln` improvement noted in commit and changelog).
     - `--run`/`--call` + `--warn --json` keep stock `xac-run-built` behavior (`stage:"run"` envelope with program `stdout`/`stderr`, no `"warnings"` field); without `--json`, remapped text warnings go to stderr before execution; `-Werror --json` fails closed before running with remapped `"warnings":[...]`.
   - **Compile-stage-only remapping:** `xac-emit-build-fail` (`xa_cli_compile.aln:494`) with `opts["surface-map"]` skips `xac-enrich-diag-from-user` and pipes raw compiler stderr through `alien-surface map-errors --map <surface-map>`, adding `--plain` when `(xac-diag-plain-p opts)` (`--diag-format plain` / `ALIEN_DIAG_PLAIN=1`) and `--json-diag` in `--json` mode; on remapper failure, raw stderr passes through plus a stderr warning.
     - `xac-run-static-warnings` (`xa_cli_compile_b.aln:635`, already `!exec`) remaps text warnings (with `--plain` when `(xac-diag-plain-p opts)`) and `--warn --json` / `-Werror --json` arrays via `alien-surface map-errors --json-warnings`.
     - `xac-run-built` (`--run`/`--call` execution) is untouched: user stdout, stderr, stdin, and exit status pass through unchanged.

## 9. Module Plan, Complexity & LOC Budget

Pure `--caps none` modules in **`lib/surface/`** (each `<= 1,500` LOC under the `2,000`-LOC `lib/**/*.aln` cap; `size.lib.loc` headroom `60,599`):

- `lib/surface/sexpr.aln` (~550 LOC): One-Reader span/comment/raw-lexeme reader (file + fragment mode) matching `src/stdlib/xa_stdlib.aln`, heap-stack `ast-exact-eq` (`f64->bits` leaves), ASCII-folded bar-escaping encoder.
- `lib/surface/lex.aln` (~450 LOC): maximal-munch lexer with byte offsets, line/col, trivia capture, backtick decoder, 4,096-digit-bounded BigInt hex/bin parsing.
- `lib/surface/parse.aln` (~1,200 LOC): LL(1) + 11-level Pratt parser, type/effect/refinement/pattern/datum/case-key grammars, `>>`/`>=`/`||` splitting, `sexp("...")` via `surface.sexpr`, `const` pre-pass, case-folding check, shadow-proof `true`/`cond` (`(progn ...)` slot wrapping), checked hygienic `loop` lambda-lifter.
- `lib/surface/emit.aln` (~550 LOC): `!strbuf` `.aln` emitter (comment/docblock/pragma placement, safe `sexp("...")` boundaries: lone `|.|`, byte-0 `#!`, trailing `;` newline) recording parent-indexed positive-width `ALMAP1` intervals.
- `lib/surface/smap.aln` (~500 LOC): `ALMAP1` serializer, strict validator, dual SHA-256 snapshot verifier, `O(log M + depth)` lookup, single-pass `map-errors` / `--json-diag` / `--json-warnings` rewriter (decl & first-use notes).
- `lib/surface/print.aln` (~1,100 LOC): exact-shape whitelist `.aln -> .alh` printer (pragma-safe trivia, special-form fallback table, verbatim float lexemes, single-fallback self-verification).

Thin CLI & hook in **`tools/`** (`~300` LOC vs `1,898` LOC `size.tools.loc` headroom; ZERO `budgets.json` edits; no new lines in `tools/alien_cli/xa_cli_core.aln`):

- `tools/xa_surface.aln` (~200 LOC): standalone CLI (`to-aln`, `from-aln`, `check`, `map-errors`), pairwise alias checks, `fs_safe/symlink-ancestor-p`, atomic publication.
- `tools/xa_cli.aln` + `tools/alien_cli/xa_cli_{compile,compile_b,bundle}.aln` + `tools/tv/alien_tv_driver.aln` (~85 LOC): Section 8.2 hook. `tools/xa_run_tests.aln` (~15 LOC): `test-surface` (building/requiring `build/alien-surface`).
- `Makefile`: `SURFACE_SRCS` = `tools/xa_surface.aln` + ALL transitive `lib/` imports (`lib/surface/*.aln`, `lib/fs_safe.aln`, `lib/sh.aln`, `lib/str.aln`, `lib/result.aln`, `lib/crypto_hash.aln`, etc.); `build/alien-surface` via `build/alien --lib-dir lib --compiler "$(COMPILER)" -O2 --file tools/xa_surface.aln --bin "$$staging/tool"`; `test-surface: build/alien-surface build/alien ...` (17-tool `tools:` list unchanged).

**Exact output-sensitive complexity bounds:**

- **`to-aln`:** `O(input + output)` time and memory plus BigInt conversion (`O(M(d) log d)` per `d`-digit decimal literal; hex/bin capped at 4,096 digits).
- **`from-aln`:** `O(input + output)` for reading, single-pass printing, and the per-top-level-form `ast-exact-eq` check (at most 1 retry -> `<= 2` prints, plus BigInt decimal conversion); `--verify` charges stock `format-program` layout cost separately.
- **`map-errors`:** `O(map_bytes + src_bytes + gen_bytes + diag_in_bytes + diag_out_bytes + K * (log M + depth))` total (reading, hashing, and line-indexing both snapshots once, validating all `map_bytes`, `K` lookups, output).
- **Browser Wasm32 nesting bound:** native x86-64/ARM64 enforces AST depth cap `512`. Under `--target wasm32-web` (`lib/surface/alien_h_wasm.aln`) all four C-ABI exports run inside `xa-try` (`!try`), so the smaller shadow stack fails closed with structured JSON (`rc <= -1000000`, never `rc = 0`) at roughly `100` nested forms (`from-aln`) and `150` nested expressions (`to-aln`), leaving the instance clean.

## 10. Verification & Fail-Closed Test Plan

All tests live in **`tests/surface/`**, **100% Pure `.aln`** (fixtures generated in `sh/with-temp-dir` temp dirs; `size.tests_non_aln.loc` stays `+0`).

1. **One-Reader parity & bit-exact oracle (`tests/surface/test_sexpr_oracle.aln`):** `lib/surface/sexpr.aln` matches `parse-lisp` on `tests/tooling/reader_corpus.aln` (`|nil|`, `|c\\d|`, `|rc h|`, `|}|`, `#(...)`, `#!`, `;`, `-0.0`, `1e309`, `-1e309`, `+1.25`, `` `NIL` `` -> `|nil|`, non-ASCII UTF-8, control bytes); planted `-0.0` -> `0.0` mutation in a list, quote, and vector MUST fail `ast-exact-eq`; > 600-level nesting proves no 512-depth cap.
2. **Forward-lowering, semantic & grammar tests (`tests/surface/test_grammar.aln`):** **every mapping row in Sections 4, 5, and 6** compiles with `build/alien --lib-dir lib --check-only` and is checked semantically.
   - Includes calling a `record { :k1: i64, :k2?: str }` function with `#{ :k1: 1 }` (omitting `:k2`), `(fn (i64) i64 !pure)` / `(fn (i64) i64 ())`, all bare and parameterized `!`/`&` packed vector types, and a preflighted linked `extern "C" "llabs"` call on `-5000000000` asserting `5000000000` (`[SKIP] surface-ffi-llabs: C linker/libc not found` when absent, per `AGENTS.md`).
   - Disambiguation & precedence: `|x: (i64 | str)| x`, `|x:i64||y| x`, `|x: i64| -> i64 { x * 2 }`, `fn mk() -> fn(i64) !io -> i64 { ... }` vs `fn mk() -> fn(i64) -> i64 !io { ... }`, `-> (i64 where result >= 0) !io where Show<a>`, `_: i64 | Some(_) => 0`, `x: (i64 | str) => 0`, `Option<Result<i64, str>>`, `let x:vec<i64>=[];`, rejected `&&vec`, `!a-b` vs `!fs-rw`, `x & 1 == 0`.
     - Pipes and minus: `x |> f(1) + 2`, `x |> f(1) == y |> g(2)`, `a && b |> f(1)`, `x |> a.b(c)` (rejected), `-2 |> abs` vs `(-2) |> abs` vs `-x |> abs` vs `-1.abs()` vs `-42` vs `-(42)` vs `1-2`; block termination (`{ if c { a } -1 }`, `match x { ... } [1, 2]`, `do { f } (y)`).
   - Semantics: shadow-proof `true` (under `let t = nil`, `:only (t)` import, `--strict-types`); shadow-proof `cond _` incl. multi-statement arms `cond { c => { side_effect(); val }, _ => { side_effect2(); def } }` (ordered side effects + final value under local/imported `t`/`else`/`otherwise` shadowing); `case` `else => ...` / `(else) => ...` / `:get` / `(:post, :put)` vs rejected bare/backticked `` `t` ``/`` `else` ``/`true`/`nil`/`'sym`.
     - Also `const` per-module forward refs and explicit `export`/`import` for `m::MAX`; value-only case-folding (`fn norm(point: Point)` accepted, `let circle = Circle(1.0); Circle(2.0)` rejected); `#[a, sexp("."), b]` -> `|.|`; top-level `#!` and trailing `;` newline guards; fragment-mode validation; BigInt hex > 61 bits and > 4096-digit rejection.
   - `loop` lifting: effects (`!io`, `!e` kept in generic headers even with `i64` params/ret), unconstrained `<a, !e>` loops, same-file `type` alias expansion and affine-alias rejection (`type MyBuf = !vec<i64>`), same-file `struct` with `!vec` field rejected, docblock/`@opt-hot` placement, hygiene vs colliding defs/params/`:only` imports and inner `let go`.
     - Rejections: unqualified wildcard `import`, ANY top-level/`module`-level `sexp("...")` (incl. aliased macro `sexp("(s/gen ...)")`), `impl`/`trait`, unannotated local capture even if initialized to affine `(!vec i64)`, constrained `<a: Ord>` / `:where`, `!`-type, `newtype`, imported/unknown `mod::T`, refinement capture/return, `sexp("...")` body, non-tail, first-class use, > 64 captures; plus `100,000`-iteration O(1)-stack runs at `-O0` and `-O2` under a 1 MiB stack.
3. **Corpus round-trip & trivia (`tests/surface/test_corpus_roundtrip.aln`):** `from-aln` -> `to-aln` -> `ast-exact-eq` + `format-program` over `examples/**/*.aln`, `tests/tooling/reader_corpus.aln`, `lib/surface/*.aln` (self-hosting), and broad `lib/`, `tools/`, `src/xa_*.aln`, `tests/` sweeps (wildcard-import files print `(cond ... (t ...))` as `t => ...` without `sexp("...")`).
   - Differential execution of compiled `examples/` (original `S` vs `to-aln(from-aln(S))`); comment counts, byte-0 shebang, `;; @opt-hot` targets, `;; lint:allow-long-fn` attachments, and inert interior `; @opt-hot` survive `.aln -> .alh -> .aln`; generative property test over random S-expressions.
4. **E2E, `ALMAP1`, CLI, security & perf (`tests/surface/test_e2e_cli.aln`):**
   - **Fail-closed `build/alien --run main` oracle (`AGENTS.md`):** every execution test asserts exit code `== 0` AND the exact printed return value, with a planted wrong-value (exit `0`) test proving fail-closed. Sibling `.aln` import from `proj/app.alh`; bundled (`xa_bundle_*.aln`) and imported-module errors never get fabricated `.alh` carets.
   - Provenance: real stock failures (`Type error in f`, `Capability error in f`, `Unbound variable`, `Arity mismatch`, `Non-exhaustive match`) give `"location": null` with exact labeled `"notes"` (`note: declared at ...` / `note: first use at ...`); controlled `<gen>:<L>:<C>` input and real `--warn` give exact `"location": "<src>:<al_l0>:<al_c0>"` and carets.
     - Covers spaces/colons in paths, spaces/quotes/`-` in symbols, CRLF, multi-line spans, col-less spans, lifted-loop rewriting, imported `.aln` passthrough.
   - Malformed fixtures: bad magic, duplicate headers, missing/mismatched `gen_sha256`/`src_sha256`, **valid-digest map with an out-of-file line or out-of-line column**, zero-width `[1:5, 1:5)` row, reversed same-line columns, overlapping siblings, non-nested parent, bad loop capture count, out-of-range ints.
   - `build/alien` integration: `--check-only` (`--json` reports `<in.alh>` + remapped `"warnings"`), `--bin`/`--out-obj` (`--warn --json`), `--run`/`--call` (`--warn` text, `-Werror --json`, runtime stderr pass-through on non-zero exit), `--help` with unreadable/FIFO `.alh`, FIFO `p.alh` classification, repeated `--file`, spoofed `argv0` (`exec -a /tmp/fake/alien ./build/alien --file app.alh ...`).
     - TV flags (`--verify-compile --verify-compile-fn f --tv-no-cache`) work on `.aln` and fail closed on `.alh`; `--opt-notes-out --verify-compile` is not mis-routed; EVERY non-allowlisted flag is rejected (`--mod-cache --file app.alh`, `--pgo-emit-marks`, `--emit-air`, `--expand-macros`, `--opt-notes`, `--alien-s`, `--jit-aln`, `--fmt-in-place`, `--debug-info`, `--lib`, etc.).
   - Filesystem: symlink output/ancestor rejection, symlinked input accepted, `--out == --sourcemap` (both new), `--file app.alh --bin app.alh`, hard-link alias rejection, missing/untrusted `alien-surface` exit code `3`, concurrent same-name invocations in different directories.
   - Overhead & repo gates: paired before/after `-O0` and `-O1` `.aln` compile-time check (fail closed on regression), `make check-perf-guard-quick`, `./tools/scripts/sync-doc-links.aln --check`, `./tools/scripts/check-test-hygiene.aln`, `./tools/scripts/check_pre_push.aln --require-3-llm`.
