# Wave-T18 Design: Structural and Exhaustive Matching, Effect-Polymorphic Traits with `dyn` Existentials, and Zero-Cost Borrows

Status: **v1**, submitted for the three-model (Opus, Sol, Neon) review. Code checked against `main` at `5b491e922`
(168 `COMPILER_MODULES`: 148 core + 20 ACR), then rebased onto `main` at `d6ebf37b9` before commit. The 28 commits
between them add one compiler module (`src/xa_be_a64_peep.aln`, so the base count is now 169 = 149 core + 20 ACR) and
the shared `T9C_MODULES` trait-body audit used by `alien-verify` and `alien-lean` (`tools/t9c/xa_t9c_types.aln`,
`tools/t9c/xa_t9c_audit.aln`); among the files this design cites they change only line counts
(`src/xa_air_lower_mod.aln` 2,970 to 2,990, `src/xa_comp_mod_obj.aln`, `tools/verify/xa_verify_traits.aln`,
`tools/lean/xa_lean_pipeline.aln`, `tools/lean/xa_lean_traits.aln`, `tools/xa_run_tests.aln`), and every count
below uses the rebased value. No cited function changed meaning, and every trait diagnostic quoted in Section 1.4 is
unchanged. One in-review branch is a declared prerequisite of Pillar C2:
`perf/air-fbip-if-join-unique-r16` at `18db3f48c` (parent `9247f4b86`), cited as such wherever it is used.
Scope: Pillar A (record and type patterns in `match`, type-directed exhaustiveness, typed `if-some` / `if-match`),
Pillar B (effect-polymorphic traits and object-safe `(dyn Trait)` existentials), Pillar C (read-only borrows
`(&T)`, the branch-merge FBIP fix, and the heterogeneous-list negative-claim closure), plus the Stage-0 module plan,
the per-tool parity plan, the test plan and the Wave-T19 porting targets.

Every rule below was written against the code on that commit. Section 1 records the facts the design depends on,
each verified by reading the code or by a live `build/alien*` run on the base build. Code sites are named by
function; line numbers are given only where they help a reviewer find a site and may drift.

## Table of Contents

- [0. Decision Summary](#0-decision-summary)
- [1. Ground Truth: What Exists Today](#1-ground-truth-what-exists-today)
- [2. Pillar A: Structural Record Patterns, Type Patterns and Exhaustive Matching](#2-pillar-a-structural-record-patterns-type-patterns-and-exhaustive-matching)
- [3. Pillar B1: Effect-Polymorphic Traits](#3-pillar-b1-effect-polymorphic-traits)
- [4. Pillar B2: Object-Safe `dyn` Existentials](#4-pillar-b2-object-safe-dyn-existentials)
- [5. Pillar C1: Lexical Read-Only Borrows](#5-pillar-c1-lexical-read-only-borrows)
- [6. Pillar C2: Branch-Merge FBIP](#6-pillar-c2-branch-merge-fbip)
- [7. Pillar C3: Heterogeneous List Negative-Claim Closure](#7-pillar-c3-heterogeneous-list-negative-claim-closure)
- [8. Pipeline Placement](#8-pipeline-placement)
- [9. XIF1 and XAO Separate Compilation](#9-xif1-and-xao-separate-compilation)
- [10. Toolchain Parity (14 Tools and Stage-0)](#10-toolchain-parity-14-tools-and-stage-0)
- [11. Stage-0 Module Plan and Wave R0 Headroom](#11-stage-0-module-plan-and-wave-r0-headroom)
- [12. Test and Verification Matrix](#12-test-and-verification-matrix)
- [13. Wave-T19 Porting Targets](#13-wave-t19-porting-targets)
- [14. Documentation Updates](#14-documentation-updates)
- [15. Non-Goals, Risks and Rejected Alternatives](#15-non-goals-risks-and-rejected-alternatives)

## 0. Decision Summary

| # | Question | Decision |
|---|---|---|
| A1 | Record pattern | `(record fpat ... [&open])` in any pattern position. `fpat` is `(:k p)` (key present, value matches `p`), `(:k)` (pun for `(:k k)`), `(:k :opt p)` (absent or present; `p` sees the value or `nil`) or `(:k :opt p dflt)` (absent: `p` sees `dflt`, evaluated only then). Closed by default: a closed pattern matches only maps with no keys outside its list. |
| A2 | Type pattern | `(: p T)`: a runtime class test for `T` followed by `p` against the narrowed value (`p` is usually a binder or `_`). `:` cannot name a struct today; the wave also rejects `:` and `record` as ADT variant names. Builtin heads take precedence over struct and variant names, as `cons` already does. |
| A3 | `nil` arms in ADT matches | Allowed in a typed match (A4), so `(? Sh)` is matched without an `if (null v)` wrapper. |
| A4 | Which matches change | Only **typed matches**: a `match` with at least one top-level `(: ...)` or `(record ...)` arm, a `nil` arm beside variant arms, or variant arms of two data types. A typed match falls through to `(__xa_b_error "Match failure")` and gets type-directed exhaustiveness and unreachable-arm checks from the generic checker. Every other `match` expands byte-for-byte as today. |
| A5 | Overlapping runtime tags | One table of disjoint runtime classes (`FIX`, `BIG`, `F64`, `STR`, `SYM`, `T`, `NIL`, `PAIR`, per-struct, per-ADT, per-record-member, `MAP`, `VEC`, packed vectors, `FN`, ...). `i64` is `FIX` (the inline guard's fixnum range), `int` is `FIX` + `BIG`, `num` adds `F64`, `bool` is `T` + `NIL`, `sym` is `SYM` + `T`, `(list X)` is `NIL` + `PAIR`, `(? X)` adds `NIL`. Coverage and reachability are computed on classes. |
| A6 | Soundness of a class test | A type pattern is **admissible** against the scrutinee type `S` only when every value of `S` that passes its class test inhabits `T`. `(: v (vec i64))` against `(or (vec i64) (vec str))` is rejected; records, structs and ADTs are always admissible because their tests are exact. |
| A7 | Narrowing binders | Pattern binders carry their narrowed type through the existing 4-slot `__xa_uniq` marker (the ADT field marker shape), typed by the generic checker. The user's own scrutinee variable is not narrowed (today's rule: only match temporaries narrow). |
| A8 | Optional binders | `lib/macros.aln` `if-let` / `when-let` (opt-in, truthiness tests) are untouched. New compiler builtins `if-some` / `when-some` (non-`nil` test, Clojure's spelling) and `if-match` / `when-match` (one pattern) narrow statically. None of the four names occurs in any `.aln` file today. |
| B1 | Trait effect parameters | `(trait (Store s !e) ...)`: effect parameters are partitioned out of the header with the `def` header classifier. Method effect clauses may name only declared effect parameters, capabilities or `!pure`; an undeclared `!e` is now an error (today it is silently accepted when no impl uses it). |
| B2 | Concrete impl binding | `(impl (Store Mem) ...)` binds every effect parameter to `!pure`; `(impl (Store FileStore !io) ...)` and `(impl (Store Db (!io !fs)) ...)` bind positionally after the type targets. Each impl method's effect clause must equal the trait method's clause after substitution (today's order-insensitive `xa-tr-eff-same-p`). |
| B3 | Parameterized impl preserving `!e` | `(impl (s !e :where (Store s !e)) (Store (Cached s) !e) ...)`. Constraint shorthand `(s Store)` on an effect-parameterized trait is rejected (the effect argument must be explicit). |
| B4 | Coherence | Effect arguments never take part in overlap: one impl per target tuple, so the effect set is a function `Eff(Trait, Types)`. |
| B5 | Constraints | `:where (Store a E)` with concrete `E` is satisfied by an impl with `Eff` a subset of `E`. A header effect variable named in a trait constraint is **determined**: Pass B substitutes `Eff(impl)` for it in each specialization (union over several constraints on one variable), so mono keys stay type-only and every specialization has a concrete effect clause. |
| B6 | `dyn` type | `(dyn Trait)`, `(dyn (Trait E ...))`, `(dyn (Seq (= (Elem) i64)))`. `dyn` becomes a reserved builtin type name (no `struct`, `data` or `type` of that name exists anywhere). `(dyn Trait)` on an effect-parameterized trait means every effect argument `!pure`; `!dyn` is never a valid effect argument. |
| B7 | Object safety | One type parameter (`Self`); every method dispatches on `Self` in its first parameter; `Self` occurs nowhere else in any method signature (no binary `Self`, no returned `Self`); every associated type used in a method is bound in the `dyn` type; supertraits are object safe and included. Methods have no type parameters of their own today, so "no generic methods" holds by construction. |
| B8 | Representation | A 3-slot plain vector `#(tag vt self)` of a compiler-generated struct whose name starts with a space (`" dyn:<trait>"`, unnameable in user code). `vt` is a per-(trait, type) module-level vector of thunk closures built once; `self` is the receiver. Zero new runtime tags, header kinds, runtime routines or template shards. |
| B9 | Coercion | Explicit only: `(pack-dyn (Store !io) expr)`. `as-dyn` is taken (`tests/acr/t12_links_supervisor.aln` defines it). No implicit coercion at typed boundaries, and no cast from `any` into a `dyn` type. |
| B10 | Subtyping | Through the existing effect-parameter variance fixpoint: `(dyn (Store !pure))` flows into `(dyn (Store !io))` exactly when `!e` occurs only positively in the trait's method types. |
| B11 | Opacity | No accessor, `at`, `vec-ref`, `put`, `match` destructuring, `equal`, `eq` or hashing on a `dyn` value; the only operations are trait method calls, passing, storing and returning. |
| B12 | Proof tools | `alien-verify` and `alien-lean` verify `!pure` trait instances and fail closed on impure instances and on any `dyn` call (`funcall` is outside the Lean model). |
| C1 | Borrow types | `(&vec T)`, `(&map K V)`, `(&record ...)`, `&strbuf`, `&i64-vec`, `&f64-vec`, `&f32-vec`, `&i32-vec`, `&u8-vec`, `(&f64-vec N)`, only as parameter types of `def` / `def-` (top level, module and impl bodies). A static qualifier erased before lowering: zero runtime cost, zero new tags. |
| C2 | Borrow rules | Callee: a borrowed parameter may be read, re-lent to another `&` parameter or given to a read-only builtin; it may not be returned, stored, captured, set, updated or passed to a non-`&` parameter. Caller: a `!T` variable passed to a `&` parameter stays owned and live; it may not be consumed, updated or passed to a `!` slot by a sibling argument of the same call. A shared `T` also passes to `(&T)`. |
| C3 | Cross-unit borrows | XIF1 stubs already carry raw types, so importers learn `&` through `xa-parse-param-uniques`; XAO adds a `UNIQ_BORROW <name> <mask>` line, emitted only when non-zero, checked by the linker. An importer with no borrow information treats the parameter as plain, which is sound. |
| C4 | Branch-merge FBIP | Root cause at `5b491e922`: `xa-air-l-uniq-expr-base` has no arm for `if` / `cond` / `case` / `let` / `progn`, so a join falls back to the copying `rt_b_*` routine. Allocating sibling arguments play no part. Fix: land `18db3f48c` (`xa-air-l-uniq-walk`), then add `mv-let`, typed-match fallthrough, `map`-literal freshness parity and `-O2` linear-inference join awareness. |
| C5 | Heterogeneous list claims | Root cause: `xa-gtyp-het-closed-p` treats function types as open, so `(list 1 pure-g)` types as the element-less `("h" "list")`, which owes nothing. Fix: such a literal records its obligation-owing element types in a fourth slot that only the effect-claim walkers read, so every element read (`car`, `cdr`, `nth`, higher-order builtins, `apply`) of it is rejected with the existing vector message unless the value is given a precise type. |
| M | Modules | Five new Stage-0 modules (`xa_comp_mac_pat`, `xa_comp_traits_eff`, `xa_comp_traits_dyn`, `xa_comp_match_ty`, `xa_comp_borrow`), each planned at or under 1,600 LOC, every function under 150 LOC, zero `tools/size_ratchet.sexp` entries. `COMPILER_MODULES` grows from 169 to 174 (154 core + 20 ACR). |

## 1. Ground Truth: What Exists Today

### 1.1 Pipeline

- `xa-expand-macros-body` (`src/xa_comp_mac_module.aln`) is `xa-expand-macros-post-b` of `xa-expand-macros-pre-b`.
  Pre-B runs `xa-ref-desugar`, `xa-mod-chk-privs-pre`, trait Pass A (`xa-tr-pass-a`, behind `xa-tr-needs-p`),
  `xa-expand-type-aliases-lim`, `xa-mac-collect-structs` into `stbl`, then `xa-mac-expand-top-loop`, which expands
  `struct` / `data` and every body through `xa-mac-rw-eval` (`src/xa_comp_mac_expand.aln`); `match` expands here.
  Post-B runs Pass B (`xa-tr-pass-b`), the sandbox node check and `xa-mod-enforce-privs-opts`. User `defmacro`s
  (including the opt-in `lib/macros.aln`) expand earlier, in `xa-expand-user-macros-*` (`src/xa_comp_mod_macro.aln`).
- After expansion and the scan, the AOT object path (`src/xa_comp_mod_obj.aln`) and the JIT front end
  (`xa-be-x64-jit-frontend`, `src/xa_be_x64_api.aln`) run, in order: `xa-rstl-lower-cmod` (`&rest` packing),
  `xa-check-jit-export-uniq`, `xa-check-fn-caps-mod` (`src/xa_comp_caps_check.aln`), `xa-check-unique-mod` (the
  affine checker), the shake, `xa-check-caps-mod`, the `-O2` declared-type precheck and transforms (including
  `src/xa_comp_o2_fbip.aln`), then `xa-infer-types-mod-opts` (`src/xa_comp_types_chk.aln`). The generic checker
  `xa-gtyp-check-mod-lim` runs on the pre-strip, pre-`-O2` bodies (possibly deferred through
  `xa-typ-gtyp-run-or-defer` / `xa-air-run-deferred-chk`); it only validates, so its verdict never changes the module.
  `xa-strip-let-ann-mod` then removes typed-binder annotations and `__xa_uniq` markers before AIR lowering.
- Consequence for this wave: **the uniqueness checker runs before the generic checker, and both see only expanded
  code**. A pattern feature that needs static types must hand the checker a marker inside the expanded tree; the
  checker cannot rewrite the module.

### 1.2 `match` today (`src/xa_comp_mac_match.aln`, 2,265 LOC)

- `xa-mac-expand-match` splits clauses (`xa-mac-split-match-clause`: `(pat [:when guard] body ...)`), detects an
  ADT from the variant names in the arms (`xa-mac-adt-detect`, never from the scrutinee type), binds the scrutinee
  to a `__xm_` gensym, and either right-folds the arms into an `if` chain (`xa-mac-match-scls-loop`, base `nil`) or,
  for ADTs, validates (`xa-mac-adt-validate-scls`), checks exhaustiveness with a Maranget matrix
  (`xa-mac-adt-check-exhaust`, `xa-mac-mat-exhaust-loop`) and emits a jump table (`xa-mac-adt-build-arms`) or an if
  chain whose base is `(__xa_b_error "Match failure")`.
- Pattern grammar (`xa-mac-pt-eval`, `xa-mac-pt-compound-sym`; heads lowercased): `nil`, `t`, numbers, strings, `_`,
  binders, nullary variants, `quote`, `__xa_vec_lit`, `list`, `cons`, `vec`, `or`, struct names (header test
  `__xa_plain_vec_p` + length + slot-0 tag, or `__xa_raw_{f64,i64}_struct_p`), variant names. Anything else:
  `match: unknown pattern head: <h>`.
- A **non-ADT match with no matching arm returns `nil`**; there is no exhaustiveness for literal, symbol or union
  scrutinees (only `case` over a closed symbol union is checked, by `xa-sym-case-verify` in `src/xa_comp_sym.aln`).
- ADT exhaustiveness is syntactic: `(def f ((v (or Sh i64))) -> i64 (match v ((Ci q) 1) ((Sq s) 2)))` compiles
  and `(f 5)` raises `Match failure` at run time.
- `nil` arms are illegal in any ADT match (`Match error: invalid nil pattern in data match`).
- Narrowing: the checker sees the expanded `if` / `let*` tree. Only the gensym and binders bound from it narrow;
  the user's scrutinee variable never does. `(nil 0) (n ...)` on `(? T)` narrows `n` to `T`. Literal arms never
  narrow a union; boxed-struct and ADT arms do not narrow the remaining arms; unboxed all-i64 / all-f64 struct arms
  do (through `__xa_raw_*_struct_p`).
- Variant field binders go through `xa-mac-adt-fld-proj`, which emits the 4-slot marker
  `(__xa_uniq nil (__xa_b_vec-ref vs i) nil (quote (<accessor> <tname> [hint])))`. `xa-gtyp-mfld-spec` /
  `xa-gtyp-eval-uniq` (`src/xa_comp_types_apply.aln`) type the binder like the accessor call; the strip drops the
  marker. This is the precedent for every marker this design adds.
- Collision facts (live runs): struct names may not be `record`, `type`, `?`, `or`, `vec`, `list`, `tuple`
  (`xa-builtin-type-name-p` via `xa-chk-user-type-name`) or `:` (`Type error: invalid type name :`); ADT **variant**
  names are checked only against `nil`, `t`, `_` (`xa-mac-data-build-vmeta-in`), so variants named `record`, `:`,
  `?`, `is` or `vec` compile today. A repository survey of every `match` in `lib/`, `examples/`, `tests/`, `tools/`
  and `bench/` (17,794 forms) finds zero pattern heads `record`, `:`, `is`, `the`, `as`, `type`, `?`, `tuple` or
  `map`, and no struct or ADT named `is`, `the`, `as` or `type`.
- `(x i64)` already means "struct or variant `x` with a binder named `i64`", so a typed binder needs its own head.

### 1.3 Optional-binding macros

- `lib/macros.aln` (476 LOC) exports `if-let`, `when-let`, `cond-let`, `and-let*`, `let-some`, `let-result` among
  others; a program gets them only with `(import macros)` plus `--lib-dir lib`. `if-let` expands to
  `(let ((val# e)) (if val# (let ((x val#)) then) else))`: a **truthiness** test, so an empty list or a `nil` bool
  takes the else branch. `(if-let (n x) (+ n 1) 0)` on `x : (? i64)` type-checks today only through the checker's
  bare-symbol truthiness rule.
- No compiler builtin `if-let` exists and the name is not reserved: a user `(def if-let ...)` and a user
  `(defmacro if-let ...)` both compile. The reserved-name mirrors are `xa-umac-reserved-p`
  (`src/xa_comp_mod_macro.aln`), `xao-macro-reserved-p` (`tools/opt/xa_opt_core.aln`) and
  `s0_is_reserved_macro_name` (`tools/bootstrap/stage0_vm.c`); the `->>` bad-head mirrors are
  `xa-mac-thread-bad-head-p`, `xae-thread-bad-head-p`, `xaf-thread-bad-head-p`, `xao-thread-bad-head-p` and
  `is_thread_bad_head`.
- `if-some`, `when-some`, `if-match` and `when-match` occur in no `.aln` or `.md` file outside two HTTP header
  string tables (`"if-match"` in `lib/acr_h2_hpack.aln` and `lib/exp/hpack.aln`, string literals) and the renderer
  helper names `xar-render-if-match-*`, which are unrelated function names.

### 1.4 Traits and effects

- Pass A (`xa-tr-pass-a`, `src/xa_comp_traits.aln`, 2,539 LOC) and Pass B (`xa-tr-pass-b`,
  `src/xa_comp_traits_mono.aln`, 2,648 LOC); multi-parameter and associated-type logic in
  `src/xa_comp_traits_mp.aln` (2,112) and `src/xa_comp_traits_at.aln` (1,039).
- `!e` in a trait header is rejected: `xa-tr-add-trait-1` and `xa-trmp-chk-tparams` raise
  `Trait error: effect parameters are not supported in the header of trait <t>`. Stage-0
  (`s0_validate_trait_decl`, `allow_eff = true`) accepts it; `alien-opt` and `alien-fmt` pass it through;
  `alien-render` emits `pub trait Store<BangE>`.
- Method records (`xa-tr-parse-method`) are `(mlow mdisp params ret effs dispatch-index contracts [default])`; the
  effect clause (slot 4) is normalized by `xa-tr-norm-effs` with no validation. A method may carry `-> R !io` or
  `(!io !fs)`; `xa-tr-lower-method` requires the impl to declare the same set (order-insensitive
  `xa-tr-eff-same-p`), else `Impl error: method <m> of trait <t> for <ty> declares effects that differ from the
  trait`. An effectful impl body under a pure header fails in the caps checker (`requires !io`). A constrained
  generic calling an `!io` method fails in its check copy `<fn>__xat__chk` unless it declares `!io`
  (`xa-tr-stub-call` / `xa-tr-stub-caps` give the stub an exact effect-annotated `fn` type).
- Gap: an undeclared `!e` in a method effect clause is accepted when no impl uses it (`alien-eval` rejects the same
  program; an impl repeating it fails with `Unknown capability annotation: !e`).
- Parameterized impls cannot bind `!e` (`xa-tr-pimpl-tps`: `Impl error: invalid type parameter !e of impl of trait
  <t>`); `(impl (Run Router) ...)` over `(struct (Router !e) ...)` is accepted, but every call fails with
  `type (router !e) does not implement trait run`.
- Monomorphization ignores effect parameters: `xa-tr-make-spec` keeps every effect parameter of the template and
  the key uses only the constrained type arguments (one `app__xat_str` served both a pure and an `!io` callback in
  a live `--emit-air` run). Names: `__xat_impl_<trait>_<type>_<method>`, `__xat_bimpl_<trait>_<ctor>_<method>`,
  `<fn>__xat_<t...>`, `<fn>__xat__chk`, components z-encoded by `xa-tr-zenc`.
- Effect polymorphism on functions: header partition in `xa-parse-fn-tparams-loop` (`src/xa_comp_mac.aln`), token
  classifier `xa-eff-token-name`, undeclared-variable check `xa-validate-fn-type-effs`
  (`src/xa_comp_traits_prepass.aln`), call-site instantiation `xa-fncap-callee-eff-params`
  (`src/xa_comp_caps.aln`). `!dyn` is capability bit 256 and is rejected as an effect parameter.
- Struct effect parameters (`(struct (Router !e) ...)`) are covariant exactly when every occurrence is positive
  (`xa-gtyp-effvar-tbl`, `xa-gtyp-eff-cov-at-p`, `src/xa_comp_types_unify.aln`), erased before lowering.
- Negative claims (`src/xa_comp_effclaim.aln`, 236 LOC): a value that must supply a definite-effect callback may
  not escape into `any`; positive claims refuse casts from `any` into the type (`xa-gtyp-eff-claim-pol-p`).
- XIF1: `__xa_trait_meta` / `__xa_impl_meta` (T11) and `__xa_trait_meta2` (8 elements) / `__xa_impl_meta2`
  (5 elements) behind the exact marker `(__xa_xif_feat "t15")`, validated by `xa-trmp-valid-meta-p` (compiler),
  `xal-xif-valid-meta-p` (`tools/xao_linker/xa_xao_interfaces.aln`) and `xal-xif-valid-meta2-p`
  (`tools/link/xa_xao_t15.aln`); the linker self-test asserts that `"t99"` is rejected. `xal-sig-scanner-ver`
  (`tools/xao_linker/xa_xao_elf.aln`) is `"xsg8-scan-v7"`.
- Proof tools: `alien-verify` refuses every method effect (`xan-t9c-parse-contracts`: `Impure trait method:
  capability annotations are not allowed in <ctx>`); `alien-lean` refuses method effect tags
  (`xal-t9c-parse-method`), skips effectful definitions silently and forbids `funcall` in extracted code.

### 1.5 Runtime representation relevant to `dyn`

- All eight pointer tags are in use (`docs/AIR.md` section 4). Structs and ADTs are tag-5, header-kind-104 plain
  vectors with slot 0 the symbol `__struct_<name>` (ADTs: an integer tag of at least 1000); closures are tag 4,
  kind 32, built by `rt_alloc_clo` and called through `rt_b_funcall` / `rt_call_clo`.
- A hand-written closure record, `(struct (ShowObj !e) (show (fn () str !e)) (size (fn () i64 !e)))` built from
  receiver-capturing lambdas, compiles and runs under `--strict-types --caps none` and `-O2` with no `!dyn`: a
  callback read from an effect-parameterized struct field is effect-tracked.
- An `any` receiver slot in a user struct is rejected under `--strict-types` (`explicit 'any' is forbidden in
  field`). Struct tags can be forged at run time (`(vec '__struct_pt ...)` passes `pt-p`); statically
  `xa-typ-vec-struct-spec` types such a literal as the struct and checks its fields and caps; `put` / `vec-set` on a
  struct is sealed (`xa-ref-vecset-seal`). Closures have no user-level constructor.
- `equal` on structs is structural; on closures it is identity. A struct prints as `#(__struct_pt 3 "a")`, a
  closure as `#<fn>`. A pure closure `funcall` runs under `--sandbox` and `--safe-jit`.

### 1.6 Uniqueness and FBIP

- `xa-type-fbip-base-p` (`src/xa_comp_mac.aln`) admits `strbuf vec map i64-vec f64-vec f32-vec i32-vec u8-vec`;
  `!` is allowed only at top level (`xa-norm-type-validate-core` / `-app` / `-rec`), so `(values i64 !vec)` is
  rejected. `xa-gtyp-raw-eval` erases `!` statically; `xa-norm-type-in` maps `(!vec i64)` to `"vec"`.
- The affine checker (`src/xa_comp_caps_check.aln`, 2,307 LOC; section starting at `xa-uq-dead-has-p`) tracks
  values `'shared`, `'err`, `(ufresh base)`, `(uvar base uid name ld ad)`. A `!T` variable passed to any ordinary
  parameter of a user function is consumed; only builtin read-only lists (`xa-uq-ro-1arg-p`, `xa-uq-ro-2arg-p`,
  `map-get-or` / `get-or` / `vec-get-or`) borrow, with `xa-uq-collect-ro-borrows` / `xa-uq-check-borrows`
  rejecting a sibling argument that consumes a borrowed variable. Live: `(def- sum-v ((v (vec i64))) -> i64 (len
  v))` then `(len v)` after `(sum-v v)` gives `Uniqueness error: use after consume of v`. A
  `(__xa_uniq nil e 'cc-borrow)` read (contract wrappers `xa-cc-copy-bind`, `xa-cc-shared-binds`) already
  evaluates in borrow mode and returns `'shared`.
- Branch joins: `xa-uq-join-vals` yields `(ufresh base)` when both arms consume the same owner. So the checker
  already proves `(strbuf-push-str! (if c out (strbuf-push-byte! out 44)) (str i))` unique.
- The in-place label is chosen in AST to AIR-H lowering: `xa-air-l-eval-call-planned` calls
  `xa-air-l-fbip-upd-lbl`, which requires `xa-air-l-uniq-expr-base` of the target to be non-nil
  (`src/xa_air_lower_expr.aln`). At `5b491e922` that function has no arm for `if`, `cond`, `case`, `progn`, `let`,
  `let*` or `match` expansions, so every join selects the copying `rt_b_*` routine.
- Live repro (200k iterations, x86-64): no join, `rt_fbip_strbuf_push_str`, 0.01 s; through an `if` join,
  `rt_b_strbuf_push_str`, 3.55 s; the same join with a non-allocating literal sibling, `rt_b_strbuf_push_byte`,
  1.07 s, also copying; the join hoisted into a `!strbuf` `let*` binder, in place again. `!map` `put` through an
  `if` selects `rt_b_put`; `!vec` `vec-set` through `cond` or a plain `let` selects `rt_b_vec_set`; an
  `!i64-vec` update through an ADT `match` selects `rt_b_i64_vec_set`. **Allocating sibling arguments play no
  part**: the label is chosen syntactically before AIR-H optimization.
- `src/xa_comp_o2_fbip.aln` (1,824 LOC) is a separate `-O2` linear-ownership inference for unannotated parameters
  (`xa-o2-lin-*`, `xa-o2-vlin-*`, `xa-o2-mlin-*`, `xa-o2-rlin-*`); lowering consumes only its `mlin` / `rlin`
  tables (`xa-air-l-cmod-fbip-pnames-loop`), and its self-argument check (`xa-o2-mlin-self-arg-k`) does not see
  joins either.
- `18db3f48c` (in review) replaces the body of `xa-air-l-uniq-expr-base` with an explicit-stack walk
  (`xa-air-l-uniq-walk` and helpers in `src/xa_air_lower_plan.aln`) through `if` / `cond` / `case` / `progn` /
  `let` / `let*`, requiring catch-all `cond` / `case` clauses, treating `error` / `__xa_contract_fail` /
  `return-val` as diverging and refusing `cc-borrow` reads as owners; it also adds old-space `!vec` reuse
  (`rt_w1s_fbip_vec_set_old`). It does not cover non-ADT matches without a catch-all (their fallthrough is `nil`),
  variable-binding `or` patterns (`mv-let`), `!map` old-space HAMT nodes (still path-copied) or the `-O2`
  inference.
- Cross-unit: XIF1 stubs carry raw `!T` types (`xa-xif-sig-line`, re-parsed by `xa-xif-apply-sig-if` through
  `xa-parse-param-uniques`); XAO carries a 60-bit `UNIQ_EXPORT` / `UNIQ_CHECKED` parameter mask
  (`xa-xao-pu-mask`, `xa-xao-fmt-uniq-exports`), checked by `xal-check-one-uniq`. There is no borrow mask.
- `&vec` and friends are ordinary symbols; `(&vec i64)` fails with `Type error: unknown parameterized type &vec`,
  and a bare `&strbuf` annotation is read as a user struct name. No `&vec`, `&map`, `&strbuf`, `&i64-vec`,
  `&f64-vec` or `&record` occurs in `src/`, `lib/`, `tools/` or `docs/`.

### 1.7 The heterogeneous-list hole

- `xa-gtyp-mk-het-list` (`src/xa_comp_types.aln`) records distinct element types as `("h" "list" ds)` only when every
  element is closed per `xa-gtyp-het-closed-p`, which returns nil for any function type (its docblock: so `ds`
  never holds a type "the instantiation, generalization, erasure and effect-binding walkers would have to
  rewrite"). `(list 1 pure-g)` therefore types as the element-less `("h" "list")`.
- `xa-gtyp-eff-claim-pol-p` reads only slot 2 of an `"h"` term, so the element-less term owes nothing; the read check
  `xa-gtyp-read-neg-chk` (`src/xa_comp_types_bipoly.aln`) has nothing to inspect, and `car` / `cdr` / `cadr` /
  `nth` / `elt` of it return `any`.
- Live: with `(def pure-g ((cb (fn (i64) i64 !pure))) -> i64 (funcall cb 41))` and an `!io` `io-cb`,
  `(funcall (car (cdr (list 1 pure-g))) io-cb)` compiles at `-O1` and `-O2` and prints its I/O from inside
  `pure-g`. The caller needs `!dyn`; without it the effectful `io-cb` cannot escape as a first-class value.
  Homogeneous `(list pure-g)` is rejected (`function effect !io exceeds expected ()`) and `(vec 1 pure-g)` is
  rejected by `xa-gtyp-vecref-neg-chk` (`at cannot type an element of vec (heterogeneous), which holds a value owing
  an effect obligation ...`).

### 1.8 Size headroom

`tools/size_ratchet.sexp` is empty (`(max-waivers 0) (files) (funcs)`), so every file and function must meet the
caps outright. Files near the 3,000 cap that this wave must not grow: `src/xa_air_opt_airh.aln` (3,000),
`src/xa_air_lower_mod.aln` (2,990), `src/xa_air_lower_expr.aln` (2,917; 2,900 after `18db3f48c`),
`tools/render/xa_render_t15.aln` (2,993), `tools/eval/xa_eval_t15.aln` (2,978), `tools/verify/xa_verify_t15.aln`
(2,889), `tools/xao_linker/xa_xao_interfaces.aln` (2,798), `tools/fmt/xa_fmt_fold.aln` (2,796). Functions near the
150 cap that must only gain one-line delegating arms: `xa-gtyp-eval-vecref` (142), `xa-gtyp-join-eval` (137),
`xa-gtyp-narrow-env-loop` (134), `xa-gtyp-eval-vecset` (134), `xa-fncap-scan-loop` (129),
`xa-gtyp-eval-bi-poly-cxr` (127), `xa-air-l-eval-call-planned` (127), `xa-o2-rlin-loop` (125),
`xa-fe-scan-form-b` (122), `xa-mac-expand-recv-match` (120).

## 2. Pillar A: Structural Record Patterns, Type Patterns and Exhaustive Matching

### 2.1 Grammar

```text
pattern     ::= <every pattern accepted today>              ; Section 1.2, unchanged
              | (record fpat ... [&open])                   ; record pattern
              | (: pattern type)                            ; type pattern
fpat        ::= (:k)                                        ; pun: (:k k)
              | (:k pattern)                                ; key present; value matches pattern
              | (:k :opt pattern)                           ; key absent (pattern sees nil) or present
              | (:k :opt pattern default-expr)              ; key absent: pattern sees default-expr
type        ::= any type accepted in a parameter annotation, including record aliases and (record ...)
if-some     ::= (if-some (var expr) then [else])
              | (if-some (binding ...) then [else])         ; binding ::= (var expr) | ((var T) expr)
when-some   ::= (when-some (var expr) body ...) | (when-some (binding ...) body ...)
if-match    ::= (if-match pattern expr then [else])
when-match  ::= (when-match pattern expr body ...)
```

- `:k` is a keyword symbol written bare inside the pattern (a pattern is never evaluated, so the expression rule
  that keywords are written `':k` does not apply). The pun `(:host)` binds `host`.
- Record and type patterns nest anywhere a pattern is allowed: inside `cons`, `list`, `vec`, struct, variant, `or`
  and each other, so `((record (:shape (: s Circle)) (:id id)) ...)` and `((cons (: h i64) _) ...)` are valid.
- In an `if-some` binding list each entry uses `let` binding syntax (`(x e)` or `((x T) e)`), so the two
  forms are told apart by the first element alone: a symbol means the single-pair form, a list means a binding
  list. `(if-some ((x T) e) ...)` is therefore a binding list whose first entry is malformed, and it is rejected.

Example (the Section 2.4 rules applied to a closed record and a closed union):

```lisp
(type Req (record (:method str) (:path str) (:timeout :opt i64)))
(type Circle (record (:kind 'circle) (:r f64)))
(type Square (record (:kind 'square) (:side f64)))

(def route ((q Req)) -> i64
  (match q
    ((record (:method "GET") (:path p) (:timeout :opt t 5000)) (+ (len p) t))
    ((record (:method m) (:path _) (:timeout :opt _)) (len m))))

(def area ((s (or Circle Square))) -> f64
  (match s
    ((record (:kind 'circle) (:r r)) (* 3.0 (* r r)))
    ((record (:kind 'square) (:side x)) (* x x))))

(def describe ((v (or i64 str (? Req)))) -> i64
  (match v
    (nil 0)
    ((: n i64) n)
    ((: s str) (len s))
    ((record (:path p) &open) (len p))))
```

`route` is exhaustive (its last arm covers `Req`), `area` is exhaustive through the singleton `:kind` fields, and
`describe` is exhaustive over `FIX`, `STR`, `NIL` and the `Req` member; deleting any arm of `describe` is a
compile-time error naming the missing atom.

### 2.2 Name Reservation and Collision Analysis

| Spelling | Today | Wave-T18 |
|---|---|---|
| pattern head `record` | `match: unknown pattern head: record` unless an ADT variant named `record` exists (structs cannot take the name: `record` is in `xa-builtin-type-name-p`) | Builtin record pattern. `xa-mac-data-build-vmeta-in` adds `record` to its reserved set (`Data error: reserved variant name record`). Zero variants of that name exist in the repository. |
| pattern head `:` | unknown head; a variant named `:` compiles; a struct cannot (`invalid type name :`) | Builtin type pattern; `:` joins the reserved variant names. |
| `(x i64)` | struct or variant `x` with binder `i64` | Unchanged. The type pattern is `(: x i64)`, never `(x i64)`. |
| `is`, `the`, `as` | legal struct and variant names; `(def is ...)` exists in `lib/exp/sql_parse.aln` | Not used by this wave (rejected for the type pattern because they are legal names and expression-level functions). |
| `if-some`, `when-some`, `if-match`, `when-match` | unused (Section 1.3) | Compiler builtins. Added to `xa-umac-reserved-p`, `xao-macro-reserved-p`, `s0_is_reserved_macro_name` and the five `->>` bad-head mirrors. |
| `if-let`, `when-let` | opt-in `lib/macros.aln` macros | Unchanged. |

Precedence: inside a pattern, the builtin heads `quote`, `__xa_vec_lit`, `list`, `cons`, `vec`, `or`, `record` and
`:` are decided before struct and variant lookup (today `xa-mac-adt-detect-pat` consults `__data_var:` first, so
a variant named `vec` hijacks the `vec` head in an ADT match; this wave keeps that order for the existing heads,
for compatibility, and puts the two new heads first because nothing can be named after them any more).

### 2.3 Runtime Classes and Type-Pattern Tests

Coverage, reachability and admissibility are computed on **atoms**: pairs `(member, class)`, where `member` is one
member of the scrutinee's static type (after alias expansion and flattening of `or` and `?`) and `class` one of the
disjoint runtime classes below that the member's values can occupy.

| Class | Values | Runtime test (the guard AST the type already has) | Member types that occupy it |
|---|---|---|---|
| `FIX` | integers in the inline `i64` guard range (`-2^60 .. 2^60-1`) | `xa-inline-type-guard-base` for code `1` | `i64`, `int`, `num`, `fixnum` |
| `BIG` | other integers | `int` guard and not the `FIX` range test | `int`, `num` |
| `F64` | floats | `__xa_b_f64p` | `f64`, `num` |
| `STR` | strings | `__xa_b_stringp` | `str` |
| `SYM:<s>` / `SYM` | one symbol / other symbols | `xa-sym-guard-ast` / `__xa_b_symbolp` | `'s` / `sym` (keywords are symbols) |
| `T` | `t` | `(__xa_b_eq v 't)` | `bool`, `sym` (`(symbolp t)` is true) |
| `NIL` | `nil` (also the empty list) | `__xa_b_null` | `bool`, `(list X)`, `(? X)`, the literal `nil` |
| `PAIR` | non-empty lists | `__xa_b_pairp` | `(list X)`, `(pair A B)` |
| `S:<name>` | one struct | the generated `<name>-p` (or `__xa_raw_*_struct_p`) | that struct |
| `D:<name>` | one ADT, split per variant for the matrix | the generated `<name>-p` / the variant tag test | that ADT |
| `R:<canon>` | one record member | `xa-rec-guard-ast` (exact predicate) | that record type |
| `MAP` | other maps | `__xa_b_mapp` | `map`, `(map K V)` |
| `VEC` | other plain vectors | `__xa_b_vecp` | `vec`, `(vec T)`, `(tuple ...)`, `pvec` |
| packed, `STRBUF`, `SLICE`, `PID`, `FUTURE`, `FN` | one per kind | `__xa_b_<kind>p`, `__xa_b_functionp` | the matching type |
| `ANY` | anything | none | `any`, an unannotated value |

The test emitted for `(: p T)` is the parameter-guard AST of `T` (`xa-inline-type-guard-base`, which already
covers every row above, including records through `xa-rec-guard-ast` and closed unions through
`xa-inline-or-guard`), with two additions: `bool` (whose parameter guard is empty) tests
`(or (__xa_b_null v) (__xa_b_eq v 't))`, and a struct or ADT name tests its generated predicate. The test is
emitted by the expander from the raw type, so it holds under `--no-typecheck`, `-O1`, `-O2`, GC64K and AArch64.

A test is **exact** when passing it implies membership in `T`: every scalar, struct, ADT, record, `bool`, `int`,
`num`, `sym`, packed kind, `map`, `vec`, `list`, `any` and every `or` / `?` of exact types. A test is **inexact**
when `T` constrains contents the guard does not inspect: `(vec E)`, `(list E)`, `(pvec E)`, `(map K V)` with a
non-`any` argument, `(fn ...)`, `(future E)`, `(pair A B)`, `(tuple ...)`.

### 2.4 Static Rules

All rules below run in the generic checker (Section 2.5 explains how it sees them). With `--no-typecheck` none of
them runs and a typed match that falls through raises `Match failure` at run time.

1. **Typed match.** A `match` is typed when a top-level arm is a record or type pattern, when a `nil` arm sits
   beside variant arms, or when its variant arms belong to two or more data types. Every other `match` is untouched (Section 2.5.4).
2. **Admissibility.** Walking the arms in order, let `Res(i)` be the atoms not covered by the unguarded arms before
   arm `i`. A type pattern `(: p T)` at the top of arm `i` is admissible when, for every atom `(m, c)` of `Res(i)`
   whose class `T`'s test can pass, `m` is a subtype of `T`, or the test is exact. Against an `ANY` atom only exact
   tests are admissible. Otherwise:
   `Type error in <fn>: type pattern <T> cannot be decided against <S>: <m> passes the same runtime test (match <m> first or test the elements)`.
   Nested type patterns are checked against the static type of their projection, without the residual.
   A type parameter of the enclosing definition is never testable:
   `Type error in <fn>: type pattern cannot test type parameter <a>`.
3. **Binder types.** A binder under `(: x T)` gets the join of the `Res(i)` members whose atoms `T`'s test can pass,
   each clipped to `T` (`(: n num)` against `(or i64 str)` binds `n : i64`). A binder of a final irrefutable arm
   gets the join of the members that still have an uncovered atom (`(n ...)` after `(: s str)` on
   `(or i64 str)` binds `n : i64`). A record field binder gets the member's declared field type: `T` for a required
   field; `(? T)` for a `(? T)` field and for `(:k :opt p)` without a default; `T` for `(:k :opt p d)` (the
   default must have type `T`). Refined field types (Wave-T15, Section 4.7) keep their alias name; the pattern adds
   no contract check, since the value was validated at its typed boundary. Over a union, a field binder gets the
   join of the field types of the members the record pattern can match.
4. **Record patterns against record members.** For each member record `R` of `Res(i)`: a closed pattern that omits
   a required key of `R` cannot match `R`; a listed key that `R` does not declare means the pattern cannot match a
   closed `R`; a literal or quoted-symbol sub-pattern on a field whose type is a different singleton cannot match
   `R` (Wave-T12 singleton symbols, which makes `:kind` a discriminant). A pattern that can match no member is an
   error: `Type error in <fn>: match arm <i> (<pat>) can never match <S>`; when `S` is a single rigid record the more
   specific `Type error in <fn>: record pattern key <k> is not a key of <R>` is reported. `(:k :opt ...)` on a key
   `R` declares required is `Type error in <fn>: key <k> is required in <R>; drop :opt` (a default there is dead
   code). A default whose type is not the field type is
   `Type error in <fn>: record pattern default for <k> expected <T>, got <D>`.
5. **Coverage.** An unguarded arm covers an atom when every value of the atom matches it: `_` and binders cover
   everything; `nil` covers `NIL`; `t` covers `T`; a quoted symbol covers `SYM:<s>`; other literals cover nothing;
   `(: p T)` covers the atoms its test passes when `p` is irrefutable for `T`; a record pattern covers `R:<canon>`
   when it is closed and lists every key of `R` (optional ones as `:opt`), or open and lists only keys whose
   sub-patterns are irrefutable, and every sub-pattern is irrefutable for its field type or is the field's
   singleton literal. ADT atoms use the existing Maranget matrix (`xa-mac-mat-exhaust-loop` over
   `xa-mac-mat-field-domains`), fed with the variant arms of that data type plus the irrefutable arms.
6. **Exhaustiveness.** A typed match whose scrutinee type has no `ANY` atom must cover every atom:
   `Type error in <fn>: non-exhaustive match on <S>: missing <atom>` (`<atom>` prints as `i64`, `nil`, `int outside
   i64`, `variant <v> of <D>`, or the record type). A scrutinee with an `ANY` atom needs no exhaustiveness (gradual
   code keeps the run-time `Match failure`); `--strict-types` already forbids `any`.
7. **Reachability.** An arm whose matchable atoms are all covered by earlier unguarded arms is
   `Type error in <fn>: unreachable match arm <i> (<pat>): every value it matches is matched by an earlier arm`.
   The ADT-only syntactic `Match error: unreachable arm after wildcard` stays for untyped matches.
8. **Effects.** A type pattern whose type carries an effect claim (`(fn (...) R !pure)`, an effect-parameterized
   nominal) is admissible only through rule 2, so a value typed `any` can never be narrowed into a claim-carrying
   type by a pattern; this is the same rule the existing cast checks (`xa-gtyp-eff-cast-bad-at-p`) apply at typed
   boundaries.

### 2.5 Expansion and Lowering

#### 2.5.1 Markers

The expander (new `src/xa_comp_mac_pat.aln`, called from thin arms in `xa-mac-pt-eval`, `xa-mac-pb-loop` and
`xa-mac-expand-match`) emits three new specs of the existing 4-slot marker
`(__xa_uniq nil <expr> nil (quote <spec>))`, which every pass between the expander and the strip already treats
as transparent (`xa-uq-eval-form` evaluates `<expr>`; the caps walkers and `-O2` passes see a call; the strip
removes it; `18db3f48c`'s ownership walk enters it):

| Spec | Wraps | Checker action (`xa-gtyp-eval-uniq` dispatch arm to `xa-mty-*`) |
|---|---|---|
| `(__xa_mexh <g> ((<pat> . <guarded-p>) ...))` | the whole arm chain of a typed match, `<g>` its scrutinee gensym | Rules 2, 4, 5, 6 and 7 over the static type of `<g>`; then types the chain. |
| `(__xa_mty <T> (<prior-pat> ...))` | a value read under `(: p T)` | Rule 3 binder type (an empty prior list for nested patterns). |
| `(__xa_mfld <g> <k> <mode> (<prior-pat> ...))` | a record field value | Rule 3 field type; `<mode>` is `req`, `opt` or `dflt`. |
| `(__xa_nn)` | an `if-some` binder whose chain proved it non-`nil` | the non-`nil` part of the value's type |

#### 2.5.2 Record patterns: one probe per field

Tests and bindings are compiled together, through the bind-once shape `xa-mac-or-bind-once` already uses for
variable-binding `or` patterns (`mv-let` for up to 7 values, a packed `__xa_b_vec` beyond), so each field is read
once and each default is evaluated at most once per arm attempt. For `(record (:a pa) (:t :opt pt d))` against `g`:

```lisp
(mv-let (ok va vt)
  (if (__xa_b_mapp g)
    (let* ((ra (__xa_b_map-get g ':a))
           (ha (if ra t (__xa_b_map-has g ':a)))         ; second probe only for a nil value
           (rt (__xa_b_map-get g ':t))
           (ht (if rt t (__xa_b_map-has g ':t))))
      (if (and ha <test of pa over ra>
               (__xa_b_fx= (__xa_b_map-len g) (+ 1 (if ht 1 0))))   ; closed pattern only
        (values t ra (if ht rt d))                        ; d runs only when :t is absent
        (values nil nil nil)))
    (values nil nil nil))
  ;; xa-mac-or-selected-arm shape: the slot reads are re-bound for the guard and the body, nothing is re-probed
  (if (if ok (let (<binders>) <guard>) nil) (let (<binders>) body) next))
```

Here `<binders>` are the binders of `pa` over `(__xa_uniq nil va nil '(__xa_mfld g :a req <prior-pats>))` and of
`pt` over `vt` with mode `dflt`; an unguarded arm uses `ok` as its test.

- A required field costs one HAMT lookup when its value is non-`nil` (always, for a non-nullable field) and two
  when it is `nil`, the only case where presence is ambiguous (an absent key reads as `nil`, which
  `xa-rec-nonnil-code-p` relies on today). Optional and defaulted fields follow the same rule. All reads use the
  shadow-proof `__xa_b_map-get` / `__xa_b_map-has` / `__xa_b_map-len`, which lower to the inline one-level probes
  of `xa_air_lower_h2l_ops.aln` (`rt_b_map_get`, `rt_b_map_has` cold paths).
- Order: presence tests and sub-pattern tests run in written field order; defaults run after every structural test
  of the arm has passed, in written order, before the guard. A default is evaluated in the scope enclosing the
  `match`: pattern binders are not visible to it, and the probe temporaries are `__xm_` gensyms no user name can
  capture. A failing guard after a default has run does not undo the default (it is an ordinary expression; rule 3
  requires its type, not its purity).
- Without a guard, defaults and binders still bind once; with no default and no guard, an arm whose sub-patterns
  have no binders keeps the plain `(if tst body next)` shape.

#### 2.5.3 Type patterns

`(: p T)` tests the Section 2.3 guard of `T` over the scrutinee (hoisted into a gensym when it is not a symbol, as
`xa-mac-pt-compound` does today) and then `p` over `(__xa_uniq nil g nil '(__xa_mty T <prior-pats>))`. A struct,
ADT or record type pattern followed by a struct, variant or record sub-pattern shares the header test (the tag
test is not repeated).

#### 2.5.4 Typed match shape and compatibility

A typed match expands to `(let ((g scrut)) (__xa_uniq nil <chain> nil '(__xa_mexh g <arms>)))`. Its chain is the
sequential if-chain of `xa-mac-match-scls-loop`, with base `(__xa_b_error "Match failure")` instead of `nil`.
Variant arms in a typed match go through the sequential chain (a jump table is used only when every arm is a
variant or wildcard arm of one data type, i.e. never in a typed match); `nil` arms test `__xa_b_null` before any
tag read; variants of several data types are validated per data type (arity, duplicates and unknown variants keep
today's `Match error` messages; the single-type rule `variant <v> does not belong to data type <T>` is replaced by
rule 4 and 5 for typed matches). Untyped matches, which are every `match` in the repository today, expand
byte-for-byte as before: a compatibility harness check compares the expansion of every existing regress case.

#### 2.5.5 Optional binders

- `(if-some (x e) then else)` expands to `(let ((g e)) (if (__xa_b_null g) else (let ((x g)) then)))`; today's
  `null` narrowing types `x`.
- A binding list keeps one `else` with no duplication:
  `(let* ((g1 e1) (g2 (if (__xa_b_null g1) nil (let ((x1 g1)) e2))) ...) (if (__xa_b_null gn) else (let ((x1 (__xa_uniq nil g1 nil '(__xa_nn))) ... (xn gn)) then)))`.
  Each `ei` sees the binders before it; `gn` non-`nil` implies every earlier `gi` was, which is what the
  `__xa_nn` marker records. A typed binder `((x T) e)` is checked exactly like a typed `let` binder whose initializer
  has the non-`nil` type (no run-time guard, and no implicit cast from `any` into a record, Wave-T15 rule B8).
- `(if-match pat e then else)` is `(match e (pat then) (_ else))` with the binders of `pat` scoped over `then` only;
  `when-match` and `when-some` have a `nil` else.
- Alien has one false value, `nil`, which is also the empty list, so a non-`nil` test and a truthiness test are the
  same run-time test. The builtins add no new run-time behavior: they add typed binders, multi-binding forms with a
  single `else`, pattern binding and availability without `(import macros)`.

### 2.6 Diagnostics (exact text)

Expander (also produced by `alien-eval`'s static audit, `alien-verify` and `alien-lean`):

- `Match error: record pattern key must be a keyword symbol, got <k>`
- `Match error: duplicate record pattern key <k>`
- `Match error: malformed record field pattern <fp>, expected (:k), (:k p), (:k :opt p) or (:k :opt p default)`
- `Match error: &open must end a record pattern`
- `Match error: type pattern expects (: pattern type), got <form>`
- `Data error: reserved variant name <v>` (existing text, now also for `record` and `:`)
- `if-some: expected (var expr) or ((var expr) ...) with valid variable symbols` (same for `when-some`)
- `if-some: expected at most 1 else expression`
- `if-match: expected (if-match pattern expr then [else])` (`when-match`: `(when-match pattern expr body ...)`)

Checker: the rule 2, 4, 6 and 7 messages quoted in Section 2.4.

## 3. Pillar B1: Effect-Polymorphic Traits

### 3.1 Grammar

```text
trait-form   ::= (trait (Trait tp ... ep ...) [:super super-spec] trait-entry ...)   ; ep ::= !name
method-hdr   ::= (m ((x T) ...) -> R [effs] [contracts])        ; effs may name ep
impl-form    ::= (impl (Trait T1 ... Tn [E1 ... Ek]) member ...)                     ; concrete
               | (impl (iparam ... [:where constraint ...]) (Trait P1 ... Pn [E1 ... Ek]) member ...)
iparam       ::= a | (a Trait ...) | !e
constraint   ::= (Trait arg ... [E ...]) | (= (Assoc c) T)                           ; Wave-T15 plus effects
E            ::= !pure | !cap | (!cap ...) | !e
```

Example:

```lisp
(trait (Store s !e)
  (store-get ((x s) (k str)) -> (? str) !e)
  (store-put ((x s) (k str) (v str)) -> s !e))

(struct Mem (m (map str str)))
(struct Disk (dir str))
(struct (Cached s) (inner s) (hot (map str str)))

(impl (Store Mem)                                    ; !e := !pure
  (def store-get ((x Mem) (k str)) -> (? str) (get (Mem-m x) k))
  (def store-put ((x Mem) (k str) (v str)) -> Mem (make-Mem (put (Mem-m x) k v))))

(impl (Store Disk !fs)                               ; !e := !fs
  (def store-get ((x Disk) (k str)) -> (? str) !fs (read-file (cat (Disk-dir x) "/" k)))
  (def store-put ((x Disk) (k str) (v str)) -> Disk !fs (progn (write-file (cat (Disk-dir x) "/" k) v) x)))

(impl (s !e :where (Store s !e)) (Store (Cached s) !e)
  (def store-get ((x (Cached s)) (k str)) -> (? str) !e
    (let ((h (get (Cached-hot x) k))) (if h h (store-get (Cached-inner x) k))))
  (def store-put ((x (Cached s)) (k str) (v str)) -> (Cached s) !e
    (make-Cached (store-put (Cached-inner x) k v) (put (Cached-hot x) k v))))

(def (lookup a !e :where (Store a !e)) ((st a) (k str)) -> str !e
  (let ((v (store-get st k))) (if v v "")))
```

`(lookup (make-Mem (map)) "k")` specializes to a pure `lookup__xat_mem`; `(lookup (make-Disk "/tmp") "k")` to an
`!fs` `lookup__xat_disk`, which a pure caller cannot call (`requires !fs`); `(Cached Disk)` is `!fs` through the
constraint (`read-file` needs `!fs-ro` and `write-file` `!fs`, both within `!fs`).

### 3.2 Static Rules

Trait declarations (new `src/xa_comp_traits_eff.aln`, called from `xa-tr-add-trait-1` and `xa-trmp-add-trait`):

1. The header is partitioned with the `def` header classifier (`xa-eff-token-name` / the `xa-parse-fn-tparams-loop`
   rules): an effect parameter is a `!name` that is not `!pure`, `!unique`, a capability (`xa-cap-name-valid-p`) or
   an FBIP base; duplicates are rejected; at least one type parameter is required. Effect parameters carry no trait
   constraints (`Trait error: effect parameter !e of trait <t> cannot carry trait constraints`). The two existing
   rejections become `Trait error: invalid effect parameter !<x> in the header of trait <t>` for invalid names only.
2. A method effect clause may contain only capabilities, `!pure` and the trait's effect parameters; anything else is
   `Trait error: undeclared effect variable !<x> in method <m> of trait <t>`. This closes the Section 1.4 gap for
   every trait, with or without effect parameters.
3. An effect parameter may also appear in the effect slot of any `fn` type inside a method's parameter or return
   types. The `xa-tr-parse-method` uniqueness check (`uniqueness annotation ! is not supported in the signature`)
   classifies tokens with `xa-eff-token-name` first, so `(f (fn (str) i64 !e))` is no longer misread as a
   uniqueness annotation; `!vec`-style tokens keep the error.
4. An effect parameter no method mentions is `Trait error: effect parameter !e of trait <t> is not used by any
   method`.
5. Variance: the trait's effect parameters get a variance by the struct rule of Wave-T11
   (`xa-gtyp-effvar-tbl`), reading each method as a field `(fn (A2 ... An) R effs)` over its non-receiver
   parameters. A method effect clause and a returned `fn`'s effect slot are positive; a parameter `fn`'s effect slot
   is negative. The variance is recorded on the trait record for `dyn` subtyping (Section 4.4).

Impls:

6. A concrete impl takes `k` effect arguments after its `n` type targets (`k` at most the number of effect
   parameters; elements are classified by `xa-tr-cap-spec-p`, which already recognizes `!cap` and cap lists, so a
   `!vec`-style target type is never read as an effect). Missing arguments are `!pure`. A concrete impl may not use
   an effect variable: `Impl error: concrete impl of trait <t> for <ty> cannot use effect variable !<x>`.
7. With the substitution `sigma` from effect parameters to the impl's effect arguments, each impl method must
   declare `sigma(effs)` (compared by `xa-tr-eff-same-p`, as today) and use `sigma` of the trait's parameter and
   return types. The existing message stays: `Impl error: method <m> of trait <t> for <ty> declares effects that
   differ from the trait`.
8. A parameterized impl may list effect parameters among its `iparam`s and use them as effect arguments of its
   target. Every such parameter must be determined by a `:where` constraint
   (`Impl error: effect parameter !e of impl of trait <t> is not determined by a :where constraint`).
   `xa-tr-pimpl-tps` stops rejecting `!e` and delegates to the new module.
9. Constraint shorthand on an effect-parameterized trait is rejected, in impls and in generic headers alike:
   `Type error: constraint (<a> <t>) in <ctx> must give the effect arguments of trait <t>; write :where (<t> <a> !e)`.
   Shorthand on traits without effect parameters is unchanged.
10. Coherence: effect arguments are excluded from the Wave-T15 overlap test (`xa-trmp-overlap-p` and the
    manifest-wide linker check), so `(impl (Store Mem) ...)` and `(impl (Store Mem !io) ...)` overlap. Hence the
    effect set of an instance is the function `Eff(Trait, Types)`.

Constraints and specialization (Pass B):

11. `:where (Store a E)` with a concrete `E` is satisfied by an instance with `Eff` a subset of `E` (`!pure` is the
    empty set): `Type error: impl <t> for <ty> has effects <Eff> exceeding <E> required by <fn>`.
12. A header effect parameter named in the effect position of a trait constraint is **determined**. In each
    specialization Pass B binds it to the union of `Eff` over the constraints naming it, substitutes it in the
    specialized header (parameter types, return type, effect clause) and in the typed binders of the copied body,
    and drops it from the specialized header. Undetermined effect parameters (those only callbacks bind) stay as
    today. Mono keys and names are unchanged: the determined effects are a function of the constrained type
    arguments, so `lookup__xat_mem` and `lookup__xat_disk` are already distinct.
13. The abstract check copy `<fn>__xat__chk` keeps the determined parameters as declared effect parameters, and the
    method stubs of `xa-tr-stub-call` carry the constraint's effect arguments (`!e`) in their `fn` types through
    `xa-tr-stub-caps`, so the caps checker checks the template body generically: a template that calls
    `store-get` must itself declare `!e` (today's `g1` / `g2` behavior, now with a variable).
14. Default methods are copied per impl with `sigma` applied; supertrait specs pass effect arguments by position
    (`:super (Base s !e)`), extending the Wave-T15 supertrait index map (`xa-trmp-super-*`) with effect positions.

After Pass B every impl helper and specialization carries a concrete effect clause, so `xa-check-fn-caps-mod`,
`--caps` module bounds (`declared !io not allowed by module --caps`), negative claims and `--sandbox` run unchanged
on the rewritten program. No runtime representation changes: effect arguments are erased, as for effect-parameterized
structs.

### 3.3 Diagnostics (exact text)

The rule 1, 2, 4, 6, 8, 9 and 11 messages above; plus, for `alien-verify` and `alien-lean` (Section 10.1):
`Impure trait instance: <t> for <ty> binds !<e> to <Eff>; only pure instances are verified` (verify) and
`Trait error: instance <t> for <ty> is effectful (<Eff>) and cannot be extracted` (lean), both raised only when a
requested target reaches that instance.

## 4. Pillar B2: Object-Safe `dyn` Existentials

### 4.1 Grammar

```text
type      ::= ... | (dyn dyn-spec)
dyn-spec  ::= Trait | (Trait E ... assoc-bind ...)
assoc-bind::= (= (Assoc) T)
expr      ::= ... | (pack-dyn dyn-spec expr)
```

A `dyn` method call is an ordinary trait method call whose receiver Pass B types as `(dyn ...)`:

```lisp
(def total ((xs (list (dyn (Store !fs)))) (k str) (acc i64)) -> i64 !fs
  (if (null xs) acc
      (total (cdr xs) k (+ acc (len (or (store-get (car xs) k) ""))))))

(def main () (!io !fs)
  (print (total (list (pack-dyn (Store !fs) (make-Mem (map "k" "abc")))
                      (pack-dyn (Store !fs) (make-Disk "/tmp")))
                "k" 0)))
```

`(pack-dyn (Store !fs) (make-Mem ...))` is accepted because `Eff(Store, Mem)` (`!pure`) is a subset of `!fs`.

### 4.2 Object Safety

Checked once per trait, the first time Pass B meets a `dyn` type or `pack-dyn` naming it (new
`src/xa_comp_traits_dyn.aln`). Each failure is
`Trait error: trait <t> is not object safe: <reason>`, with these reasons:

| Rule | Reason text |
|---|---|
| O1: exactly one type parameter | `it has <n> type parameters (dyn needs exactly one)` |
| O2: every method dispatches on `Self` in its first parameter (`xa-tr-disp-idx` is 0) | `method <m> does not take Self as its first parameter` |
| O3: `Self` occurs nowhere else in any method signature, at any depth (no binary `Self`, no returned `Self`, no `(list s)` argument) | `method <m> mentions Self outside its receiver` |
| O4: every supertrait is object safe; its methods are included | `supertrait <s> is not object safe` |
| O5: methods have no type parameters of their own (true by construction: the method record has no such slot) | n/a |

An associated type used by a method signature must be bound in the `dyn` type:
`Type error: (dyn <t>) must bind associated type <A> used by method <m>; write (dyn (<t> (= (<A>) T)))`.
Effect arguments follow Section 3: missing ones are `!pure`; `!dyn` is
`Type error: !dyn is not an effect argument of (dyn <t>)`; effect variables are allowed when the enclosing
`def` header declares them. Contracts and default methods are allowed (the thunk calls the impl helper, which
carries the contracts). Unique (`!`) and borrow (`&`) annotations are already banned in trait signatures.

### 4.3 Representation

| Option | Per pack | Per call | Static story | Verdict |
|---|---|---|---|---|
| (a) closure record: one receiver-capturing closure per method | N closures + 1 vector | field read + `funcall` | an existing effect-parameterized struct of `fn` fields (Section 1.5) | Rejected: N + 1 allocations per pack. |
| (b) shared vtable `#(tag vt self)` | 1 vector, plus a shared `vt` | 2 reads + `funcall` | needs a module-level value holding closures | Rejected: Alien has no top-level value definitions (`defvar` is `strictly pure; defvar is not supported`), so `vt` would be rebuilt per pack. |
| (c) **inline vtable `#(tag self th1 ... thN)`** | 1 vector of N + 2 slots | 1 read + `funcall` | thunks are top-level functions, whose references are static closure objects (`xa-clo-lbl-of`, `xa-be-x64-clo-lbl`: `xclo_*` / `xclo:*`), so no closure is allocated | **Chosen.** |
| (d) pair `(self . vt)` | 1 pair | 2 reads | a pair is a list: `pairp`, `cons` patterns and list printing would see it | Rejected. |
| (e) a new tag or header kind | 1 object | 1 read | all 8 tags are in use; every GC, backend, JIT, ir-verify and air-eval kind table changes | Rejected (non-goal: zero new runtime tags). |

Layout and invariants of (c):

- Slot 0 is the struct tag symbol `__struct_ dyn:<t>` (the trait's lowercase, module-qualified name after a space).
  The space makes the type unnameable: `xa-rec-chk-decl-name`'s rule (no space-led type names) is applied to
  structs, data and aliases, and `xa-typ-vec-struct-spec` refuses a `(vec '__struct_ dyn:... ...)` literal in user
  code (`Type error: dyn values are built only by pack-dyn`).
- Slot 1 is the receiver. Slots 2 .. N+1 are the thunks in canonical order: supertrait methods first (depth first,
  in `:super` order), then the trait's own methods in declaration order. The order is a function of the trait
  declaration alone, so every unit agrees on it.
- The value is an ordinary immutable plain vector: GC rooting, write barriers (none: it is initialized at
  allocation), forwarding and constant freezing are the vector rules; it allocates through `h.vec.new` like any
  vector literal. No JIT code is generated at run time, so `--sandbox`, `--safe-jit` and W^X are unaffected, and
  AArch64 needs no backend change.
- Entry and return guards for a `(dyn ...)` parameter are the struct header test (`__xa_plain_vec_p`, length N + 2,
  slot-0 tag), so a forged value reaching a typed boundary under `--no-typecheck` is a `Runtime type error`, and a
  forged slot that is not a closure fails in `rt_call_clo` with the existing "not a function" error: memory safe.
  Effect guarantees, as for every effect-parameterized struct, rest on static typing.
- Printing (`print`, `str`, `format-sexp`) shows the underlying vector; the text is not specified beyond being
  identical in the compiler and `alien-eval`.

### 4.4 Typing

- Checker term: the effect-parameterized nominal `" dyn:<t>"` applied to the effect arguments and associated-type
  bindings, encoded as a Wave-T11 effect-parameterized struct instantiation, with the variance of Section 3.2 rule
  5. Hence `(dyn (Store !pure))` flows into `(dyn (Store !io))` exactly when `!e` is covariant; in a trait with a
  callback method `(each ((x s) (f (fn (str) i64 !e))) -> i64 !e)` it is invariant, which is what stops an `!io`
  holder from passing an `!io` callback into a pure instance's thunk.
- `(pack-dyn spec e)`: Pass B types `e` with its local inferencer; the type must be a concrete impl target `C`
  (or, inside a template, a constrained type parameter; the check copy types the pack abstractly and each
  specialization sees a concrete `C`): `Type error: pack-dyn needs a statically known receiver type for trait <t>;
  annotate the operand`. `Eff(Trait, C)` must be a subset of the spec's effects:
  `Type error: pack-dyn: impl <t> for <c> has effects <Eff> exceeding (dyn <spec>)`. The receiver is sealed, so its
  conversion is not an `any` cast and no negative claim it owes is erased (it is only ever handed back to the
  thunks, which re-assert `C`).
- No implicit coercion: a value of type `C` passed where `(dyn ...)` is expected is
  `Type error in <fn>: expected (dyn <spec>), got <c>; write (pack-dyn <spec> ...)`. A cast from `any` into a `dyn`
  type is rejected for every effect argument (`dyn` types always carry a positive claim), using the existing
  effect-claim cast rule.
- Opacity: `at`, `vec-ref`, `nth`, `elt`, `put`, `vec-set`, `equal`, `eq`, use as a map key and `vec`/`list`
  destructuring patterns on a `dyn` value are rejected:
  `Type error in <fn>: dyn values are opaque; call a trait method of <t>`. The checks are one-line delegating arms
  in `xa-gtyp-eval-vecref`, `xa-gtyp-eval-vecset`, `xa-ref-vecset-seal` and the `equal`/`eq` arm of
  `xa-gtyp-eval-bi-poly`, calling `xa-trdyn-opaque-chk`. Without static typing these operations behave as on any
  vector; nothing unsafe follows, because effects are a static property.
- `--strict-types`: `(dyn ...)` is a precise type; no `any` appears in user-visible positions (the receiver slot is
  internal and unnameable).

### 4.5 Lowering

Per `(trait t, impl type C)` packed in a unit, Pass B emits one private thunk per method (z-encoded names under
the reserved `__xat_` prefix):

```lisp
(def- __xat_dyn_<t>_<c>_<m> ((d (dyn (<t> <Eff>))) (x2 A2) ...) -> R <Eff>
  (<impl-helper-of-m-for-C> (__xa_uniq nil (__xa_b_vec-ref d 1) nil '(__xa_dynself <C>)) x2 ...))
```

- `pack-dyn` lowers to `(__xa_uniq nil (__xa_b_vec '|__struct_ dyn:<t>| e __xat_dyn_<t>_<c>_<m1> ...) nil
  '(__xa_dynpack <spec>))`; the marker gives the checker the `(dyn spec)` result type without going through the
  struct-literal path.
- A method call `(m d x ...)` with `d : (dyn (<t> E))` becomes
  `(let ((__xat_d d)) (funcall (__xa_uniq nil (__xa_b_vec-ref __xat_d <2+i>) nil '(__xa_dynm <t> <i> <E>)) __xat_d x ...))`.
  The generic checker types the marker as the method's `fn` type instantiated at `E` and checks that `E` matches
  the static type of `__xat_d` (a mismatch is an internal error: Pass B's local inference is re-checked, never
  trusted). The caps checker treats a `funcall` whose callee is a `__xa_dynm` marker as a call with declared effect
  `E` (one arm next to the stub handling of `xa-tr-stub-call`), so no `!dyn` is needed, as for the closure-record
  struct of Section 1.5.
- Impl helpers referenced by thunks are the published `__xat_impl_*` names of the impl metadata (or, for a
  parameterized impl, its specialization under the Wave-T15 template-transport rules). Thunks are module-private
  (`def-`), so two units that pack the same `(t, C)` emit separate thunks under their own object prefixes; their
  `dyn` values are interchangeable because layout and slot order depend only on the trait.
- Per call: one slot read, `funcall` of a static closure, the thunk's struct header test on `d` (an indirect call
  site gives the closed-world pass nothing to prove, so the guard stays) and the impl helper's own entry guard;
  Section 12.3 measures it against a monomorphized call.
- `-O1 == -O2 == GC64K`: no `-O2` rule inspects `dyn` values; a thunk is an ordinary `def-` (inlinable when the
  call site is a known pack, through the existing AIR-H inliner only).

## 5. Pillar C1: Lexical Read-Only Borrows

### 5.1 Grammar and Reservation

```text
param-type ::= ... | (&vec T) | (&vec T N) | (&map K V) | (&record field ...) | &vec | &map | &strbuf
             | &i64-vec | &f64-vec | &f32-vec | &i32-vec | &u8-vec | (&f64-vec N) | ... (each packed kind)
```

- The accepted spellings are exactly those `xa-type-unique-base` accepts for `!`, with `&` in place of `!`.
- Only as the top-level type of a `def` / `def-` parameter (top level, inside `(module ...)` and inside impl
  bodies). Elsewhere: `Type error: borrow annotation & is only allowed at the top level of a def parameter` (returns,
  `let`/`bind` binders, struct and ADT fields, record fields, container elements, unions, `&rest` parameters).
  Lambdas: `Type error: borrow annotation & is not supported in lambda/bind`. Trait method signatures: `Trait error:
  borrow annotation & is not supported in the signature of method <m> of trait <t>`.
- `xa-chk-user-type-name` rejects type names starting with `&`: `Struct error: type names may not begin with &`
  (a bare `&strbuf` annotation is read as a struct name today; no such name exists).
- Public `def`s may take `&` parameters: host-supplied arguments are shared values, which a borrow accepts.

### 5.2 Static Rules

Erasure: `xa-gtyp-raw-eval` evaluates `(&vec T)` as `(vec T)` (an arm beside the `!` arm), `xa-norm-type-in` maps it
to the base code (`"vec"`, `"map"`, `"strbuf"`, `rec:<canon>` ...), and entry guards are the base type's guards. So
`&` costs nothing at run time and changes no generated code apart from the rules below being checked.

Uniqueness-table encoding: `xa-parse-param-uniques` gives each parameter slot a base string (`!`), `(bor . base)`
(`&`) or nil; the module fast-skip (`xa-uq-scan-funs-uses-p`, `xa-uq-scan-exprs-p`) also triggers on `&` slots.

Callee rules (new value kind `(ubor base uid name)` in `src/xa_comp_borrow.aln`, consulted from thin arms in
`xa-uq-eval-call`, `xa-uq-sym-readable-ent`, `xa-uq-join-vals` and the return check of `xa-uq-check-funs-fast`):

1. A borrowed parameter `b` may appear only in borrow positions: the read-only builtin slots the `!T` checker already
   borrows (`xa-uq-ro-1arg-p`, `xa-uq-ro-2arg-p`, the 3- to 5-argument readers in `xa-uq-eval-call`, the first two
   arguments of `map-get-or` / `get-or` / `vec-get-or`, `xa-uq-fresh-ro-p` producers), a `cc-borrow` read, and a
   `&` parameter slot of a user function (re-lending).
2. Anywhere else it is an error, `Borrow error: borrowed parameter <b> of <fn> cannot <verb>`, with `<verb>` one of
   `be returned`, `be stored in <ctor>`, `be captured by a closure`, `be passed to non-borrowing parameter <i> of <g>`,
   `be updated by <op>`, `be assigned`.
3. `let` / `let*` binding `b` (or a join with a borrowed arm) makes the binder a borrowed alias under the same rules;
   `xa-uq-join-vals` of a `ubor` with anything is `ubor`.
4. Element reads are unrestricted: the spine of a unique container is what in-place updates mutate, and its elements
   are shared values.
5. The borrow-read set is exactly the set the `!T` checker already relies on to return values that never alias the
   argument's storage (otherwise a later in-place update of an owner would be observable today). Workstream C1 adds
   one regression per entry that updates the owner in place after the read and compares the earlier result.
   Zero-copy views not in that set (for example `slice`) are escapes under rule 2.

Caller rules:

6. An argument in a `&` slot is evaluated in borrow mode (`borrow-p = (symbolp a)`, as `xa-uq-eval-ro-args` does) and
   joins the call's borrow set, so `xa-uq-check-borrows` rejects a sibling argument that consumes, updates or passes
   the same variable to a `!` slot (existing message: `Uniqueness error: cannot consume borrowed unique variable <v>
   in sibling argument`). Two `&` slots may lend the same variable.
7. A borrowed `!T` variable stays live and owned after the call; a borrow inside a loop does not count as consuming
   an outer variable. A fresh unique argument (a non-symbol expression) in a `&` slot is a temporary consumed by the
   call. A shared value of the base type passes as is.
8. A function with `&` parameters may escape as a first-class value: an unknown caller treats the slot as an ordinary
   parameter, which consumes its argument, which is sound because the callee never stores it.

Soundness: by rules 1 to 5 no reference to a borrowed container's storage outlives the call, and by rule 6 nothing
mutates it during the call, so the caller's next in-place update is unobservable. `alien-verify` and `alien-lean`
erase `&` to the base type, which is exact for value semantics.

### 5.3 Lowering, FBIP and the `-O2` Inference

- No AIR change. A borrowed parameter is never in `xa-air-l-uniq-param-map` (it is not `!`), so it is never an FBIP
  owner; the caller's owner map is unaffected by lending.
- `xa-o2-param-mlin-p` / `xa-o2-param-rlin-p` (`src/xa_comp_o2_noalloc.aln`) return nil for a `&` parameter, so the
  `-O2` inference can never pick an in-place routine for it.

## 6. Pillar C2: Branch-Merge FBIP

### 6.1 Diagnosis

For `(strbuf-push-str! (if c out (strbuf-push-byte! out 44)) <alloc-arg>)` the uniqueness checker proves the
target unique (`xa-uq-join-vals` of two arms that consume `out`), but lowering chooses the routine from the target
expression alone: `xa-air-l-eval-call-planned` takes the `rt_fbip_*` label from `xa-air-l-fbip-upd-lbl` only when
`xa-air-l-uniq-expr-base` returns a kind, and at `5b491e922` that function recognizes a bare `!T` owner, a
`__xa_uniq` initializer, a fresh constructor, a `!T`-returning module function and an update chain, but no join. The
`if` therefore lowers to `rt_b_strbuf_push_str`, which copies the whole buffer each iteration (Section 1.6: 3.55 s vs
0.01 s for 200k pushes). The allocating sibling argument is irrelevant: the label is fixed before AIR-H
optimization, a non-allocating sibling (`strbuf-push-byte!` with `65`) is defeated the same way (1.07 s), and a GC
between the target and the call can only make a runtime writability guard fall back, never change the label. The
same cause covers `put` on `!map` (`rt_b_put`), `vec-set` on `!vec` through `cond` or `let` (`rt_b_vec_set`) and
packed updates through an ADT `match` (`rt_b_i64_vec_set`). A second, runtime cause applies to boxed `!vec` only:
`rt_fbip_vec_set` updates in place only inside the nursery window, so a promoted vector is copied on every update.

### 6.2 Prerequisite: `18db3f48c`

Commit `18db3f48c` (`perf/air-fbip-if-join-unique-r16`, in review) fixes both causes with exactly the walk this
design needs: `xa-air-l-uniq-expr-base` delegates to `xa-air-l-uniq-walk`, which accepts a join when every value arm
yields the same unique kind, requires catch-all `cond` / `case` clauses, treats `error`, `__xa_contract_fail` and
`return-val` as diverging, shadows `let` binders, never enters `lambda`, `with-arena`, `catch-return` or a
`cc-borrow` read, and adds `rt_w1s_fbip_vec_set_old` for old-space boxed vectors behind the `rt_rem_slot` barrier.
Its tests (`tests/regress/r16_fbip_if_join*`, `r16_fbip_vec_old_barrier`,
`tests/compiler/r16_fbip_if_join_airl_test.aln`) become part of this wave's gate. Pillar C2 starts only after that
branch is merged to `main` (rebased from its `9247f4b86` parent); if it is still unmerged when C2 starts, C2 rebases
it unchanged and carries its review.

### 6.3 Wave-T18 Additions

1. **`mv-let` arms.** `xa-air-l-uniq-form-step` gains an `mv-let` arm (its value is the last body form; its binders
   shadow as plain names, matching the checker, where `mv-let` binders are always shared). This is what makes
   record-pattern arms (Section 2.5.2), variable-binding `or` patterns (`xa-mac-or-bind-once`) and multi-binding
   `if-some` transparent to the walk.
2. **Typed-match fallthrough.** A typed match ends in `(__xa_b_error "Match failure")`, which the walk already treats
   as diverging, and its `__xa_mexh` marker is a 4-slot `__xa_uniq` with a nil base and a non-`cc-borrow` third
   slot, which the walk enters. So an exhaustive typed match whose arms all return the owner updated in place is a
   unique join with no further change. Untyped non-ADT matches without a catch-all keep their `nil` fallthrough and
   stay copying, consistently with the checker, which joins that `nil` as `'shared`; so do `when` / `unless`.
3. **`map`-literal freshness parity.** `xa-uq-fresh-prod-type` treats a non-empty `(map k v ...)` literal as fresh, but
   `xa-air-l-uniq-fresh-base` accepts only zero-argument `map` / `make-map`. The lowering accepts every even-arity
   `map` literal, so `(put (map ':a 1) ':b 2)` used as a unique producer selects `rt_fbip_map_put`.
4. **`-O2` linear inference through joins.** `xa-o2-mlin-self-arg-k` and the `rlin` self-argument check accept a
   self-recursive argument that is a join whose every value arm is the parameter itself or an update chain on it,
   with the same catch-all and divergence rules as the walk; anything else keeps today's answer. This lets
   unannotated `map-put` / `reverse` loops through `if` keep `rt_fbip_map_put` / `rt_fbip_reverse` at `-O2`.
5. **Out of scope, stated.** `!map` updates through a join select `rt_fbip_map_put`, but the runtime still path-copies
   HAMT nodes older than the root (`own_lo = m + 1` in `rt_fbip_map_put`), because a unique map may share subtrees
   with the persistent map it was derived from; reusing old nodes needs a per-node ownership bit (Section 15).

Every addition keeps `-O1 == -O2 == GC64K` values and errors, and the `tests/compiler` label test is extended with
the four new shapes at `-O1` and `-O2` plus `alien-ir-verify`.

## 7. Pillar C3: Heterogeneous List Negative-Claim Closure

### 7.1 Root Cause

`xa-gtyp-mk-het-list` drops all element types when any element is not closed, and `xa-gtyp-het-closed-p` reports
every function type as not closed. A literal `(list 1 pure-g)` is therefore the element-less `("h" "list")`, which
`xa-gtyp-eff-claim-pol-p` reads as owing nothing, so `xa-gtyp-read-neg-chk` lets `car` / `cdr` / `cadr` / `nth` /
`elt` return `any`, and `(funcall x io-cb)` hands `pure-g` an impure callback (Section 1.7). Vectors are not
affected because `(vec ...)` keeps per-slot types (`("h" "vec" ...)`).

### 7.2 Fix

- `xa-gtyp-mk-het-list` computes, alongside `ds`, the distinct element types that owe a negative claim
  (`xa-gtyp-eff-claim-neg-p`, at any depth). When `ds` would be dropped and that set `obl` is non-empty, the literal
  types as `("h" "list" nil obl)`. A list with no obligated element is unchanged, so `(list 1 inc)` and every
  closed-element literal keep today's types.
- `obl` is read only by the effect-claim walkers: the `"h"` arm of `xa-gtyp-eff-claim-pol-p` pushes slot 3 with
  the negative polarity, so the element-less list now owes the obligation, and `xa-gtyp-any-neg-p`,
  `xa-gtyp-erase-neg-p` and `xa-gtyp-join-keep-neg` see it. The instantiation, generalization, erasure and
  effect-binding walkers that motivated `xa-gtyp-het-closed-p` never read slot 3, so they need no change.
- Every function that rebuilds an `"h"` list term preserves slot 3: `xa-gtyp-het-list-join` (union of both sides),
  and the `reverse`, `cons`, `append` and `cdr` result types in `xa-gtyp-eval-bi-poly-cxr` /
  `xa-gtyp-eval-bi-poly-seq`. A self-test lists every constructor of `("h" "list" ...)` terms and asserts each
  copies the slot, so a new constructor cannot silently reopen the hole.
- Reads: `xa-gtyp-read-neg-chk` already wraps the `cxr` and sequence buckets, so `car`, `cdr`, `cadr`, `cddr`,
  `nth` and `elt` of an obligated list are rejected with the existing message (`<op> cannot type an element of list
  (heterogeneous), which holds a value owing an effect obligation (give it a precise type, or read a struct field
  with a literal index or its accessor)`). The higher-order builtins (`xa-gtyp-eval-ho-bi-core`: `map`, `filter`,
  `fold`, `for-each` and the rest of its bucket) and `apply` (`xa-gtyp-chk-apply-unk-callee`) route an obligated
  list argument through the same check. `match` `cons` / `list` patterns expand to `__xa_b_car` / `__xa_b_cdr`
  and are covered by the `cxr` bucket.
- Escape hatch: an expected type. A literal checked against a declared element type, such as a binder
  `((xs (list (or i64 (fn ((fn (i64) i64 !pure)) i64)))) (list 1 pure-g))`, never forms an `"h"` term, and reads
  give the declared union, which keeps the claim.
- `docs/internals.md` drops the Known Issue in the same commit (rule 3 of the doc-sync rules) and the
  `verification-and-security.md` claim table gains the closed case.

## 8. Pipeline Placement

1. Read: no reader change (`:`, `&vec`, `dyn`, `pack-dyn`, `if-some` and keywords are ordinary symbols).
2. User macros (`xa-expand-user-macros-*`): unchanged; `lib/macros.aln` keeps `if-let` / `when-let`.
3. Module flattening: `dyn` specs, `pack-dyn` specs, impl effect arguments and `:where` effect arguments are
   qualified like trait names (`xa-mod-rw-cimpl-form`, `xa-mod-rw-pimpl-form`, `xa-mod-rw-hdr-tcon`).
4. `xa-ref-desugar`: `xa-ref-param-head-p` learns the `&` heads and `dyn`, so refinement never misreads them.
5. Pass A (`xa-tr-pass-a`): trait effect parameters, method effect validation, impl effect arguments, coherence
   without effects (Section 3.2 rules 1 to 10), through `xa_comp_traits_eff.aln`.
6. `xa-expand-type-aliases-lim`: `dyn` and `&` types inside aliases expand like any type (an alias may not hide a
   `&` type: `&` is only legal at the top of a parameter, checked after expansion).
7. `xa-mac-expand-top-loop`: record and type patterns, typed matches and the four binding forms
   (`xa_comp_mac_pat.aln`), emitting the Section 2.5.1 markers.
8. Pass B (`xa-tr-pass-b`): constraint effects, determined-effect substitution, object safety, `dyn` struct
   synthesis, `pack-dyn`, thunks and `dyn` call rewriting (`xa_comp_traits_eff.aln`, `xa_comp_traits_dyn.aln`).
9. Scan, `&rest` lowering, `xa-check-fn-caps-mod` (`__xa_dynm` calls are effect-tracked), `xa-check-unique-mod`
   (borrows, `xa_comp_borrow.aln`), shake, `xa-check-caps-mod`.
10. `-O2` precheck and transforms (`xa_comp_o2_fbip.aln` join awareness).
11. Generic checker (`xa-gtyp-check-mod-lim`): typed-match analysis and binder types (`xa_comp_match_ty.aln`), `dyn`
    terms, opacity and variance, `&` erasure, heterogeneous-list obligations.
12. `xa-strip-let-ann-mod` removes every marker; AIR lowering with the `18db3f48c` walk plus the Section 6.3 arms.

Fast paths keep compile time flat for programs using none of the features: Pass A/B keep their `need` gate
(`xa-tr-needs-p` gains `pack-dyn`, `dyn` and effect-parameter tokens in trait headers); the pattern expander adds one
head comparison per compound pattern; the checker runs `xa-mty-*` only on `__xa_mexh` / `__xa_mty` / `__xa_mfld` /
`__xa_nn` markers; the borrow arms run only when `xa-parse-param-uniques` saw a `&` slot.

## 9. XIF1 and XAO Separate Compilation

- **Feature marker.** A unit that declares an effect-parameterized trait or impl, or exports a signature mentioning a
  `dyn` or `&` type, emits `(__xa_xif_feat "t18")` after `(__xa_xif_feat "t15")` (a Wave-T18 unit always carries
  both). `xa-trmp-valid-meta-p`, `xa-xao-chk-ifitems`, `xal-xif-valid-meta-p` and the new
  `tools/link/xa_xao_t18.aln` accept it; a pre-Wave-T18 linker rejects it as it rejects `"t99"`, so stale tools fail
  closed. Every other unit keeps byte-identical XIF1 and XAO text (a harness check over the regress corpus).
- **`__xa_trait_meta2`** gains an optional ninth element `(:eff ("!e" ...))`, the trait's effect parameters in
  header order, present exactly when there is at least one. `xa-trmp-trait-form-p` selects the `meta2` builder for
  any trait with effect parameters (N = 1 included). Method effect lists may contain the declared parameter
  strings; validators check each entry is a capability, `"!pure"` or a declared parameter.
- **`__xa_impl_meta2`** gains an optional sixth element `(:eff (E1 ... Ek) ((<constraint-index> E ...) ...))`: the
  target's effect arguments, each a list of capability strings or an impl effect parameter string, and the effect
  arguments of its `:where` constraints. The manifest-wide overlap check (`xal-t15-overlap-p`) ignores it.
- **Signatures.** `xa-xif-sig-line` prints `(dyn (<qualified-trait> <E> ... (= (<A>) T) ...))` canonically (effect
  arguments as sorted capability lists, `!pure` written explicitly) and `&` types verbatim;
  `xa-xif-raw-has-param-p` and `xa-xif-hdr-tpset` treat `&` like `!`. `xal-xif-valid-stub-ar-p` accepts the two new
  heads through a delegation arm into `xa_xao_t18.aln`, and `xal-sig-scanner-ver` becomes `"xsg8-scan-v8"`, which
  invalidates XSG8 and XPL2 cache entries once.
- **`dyn` across units.** Thunks are private, so no new cross-unit symbol exists. The struct tag is an interned
  symbol, equal across units. An importer synthesizes the `dyn` struct from the trait metadata it already seeds, so
  predicates, guards and slot order agree. A sibling's parameterized impl packed in this unit follows the Wave-T15
  template-transport rules for its specialization.
- **Borrows across units.** XIF1 importers learn `&` from the raw stub types through `xa-parse-param-uniques`. XAO
  adds `UNIQ_BORROW <name> <mask>` (callee side, `xa-xao-bor-mask`, bit `i` for a `&` parameter `i < 60`) and
  `UNIQ_BORROW_CHECKED <name> <mask>` (caller side, the externs whose `&` slots its callers were checked against),
  each emitted only when the mask is non-zero, plus two object slots appended after `uchk-bin` in
  `tools/xao_linker/xa_xao_objects.aln`, so older objects read as empty masks. The linker requires every checked bit
  to be exported (`Link error: cross-unit &borrow contract mismatch for <fn>`), next to `xal-check-one-uniq`. An
  importer that has no borrow information treats the slot as an ordinary parameter, which consumes the argument:
  sound, only less precise.

## 10. Toolchain Parity (14 Tools and Stage-0)

Every tool keeps its own reader-compatible implementation. New logic goes into one new Wave-T18 shard per tool
(Section 11.4); existing shards get thin delegation arms, because the Wave-T15 shards of `alien-render`,
`alien-eval` and `alien-verify` have 7, 22 and 111 lines of headroom.

### 10.1 Per-Tool Contract

| Tool | Pillar A (patterns, typed match, binding forms) | Pillar B (effect traits, `dyn`) | Pillar C (borrows, FBIP, het lists) |
|---|---|---|---|
| `alien` (compiler and CLI) | Section 2. | Sections 3 and 4. | Sections 5, 6 and 7. |
| `alien-eval` | Native semantics in `xae-match-pat` (record and type patterns, `nil` arms in ADT matches, `Match failure` fallthrough of typed matches) and the four binding forms; the static audit (`xae-smv-match`, `xae-smv-pt-chk`) repeats the Section 2.6 expander messages and, where it types the scrutinee, the Section 2.4 rules. | Header and impl parsing accept effect parameters and arguments (`xae-parse-trait-hdr` delegates); runtime dispatch is unchanged (effects are erased); `pack-dyn` builds the Section 4.3 vector with interpreter closures as thunks, so printed output matches the compiler; the static audit repeats object safety and the `pack-dyn` messages. | `&` annotations are validated like `!` (`xae-check-bang-type` sibling) and not enforced at run time (`alien-eval` enforces no affine rules for `!` either); C2 is a compiler-only performance change; C3 messages come from the compiler's checker, which `alien-eval` does not run, so its regress cases list no `eval` mode. |
| `alien-verify` | Models record and type patterns natively in `xan-vc-match-pat` (key presence and value guards as facts, class tests as kind facts, defaults evaluated only when absent) and repeats typed exhaustiveness in `xan-check-match-exhaust`; binding forms desugar to `let` / `if`. | Effect-parameterized traits monomorphize as in Wave-T15; an instance whose effect parameters all bind to `!pure` verifies; a requested target reaching an impure instance fails closed (Section 3.3 text); any `dyn` type or `pack-dyn` in a requested target fails closed: `Unmodelled dyn value: (dyn <t>) in <ctx>`. A target that reaches zero checked instances reports `ok:false` (Wave-T15 rule). | `&` erases to the base type (sibling of `xan-type-is-unique-p`); C2 and C3 need no model change. |
| `alien-lean` | Untyped path: `xal-aval-pat-conds` / `xal-aval-pat-binds` gain record (`aMapHasB` / `aMapGet` from the Wave-T15 prelude) and class-test arms; typed path: Lean `match` arms for type patterns over the extracted inductive where one exists, else the untyped if-chain; exhaustiveness via `xal-match-exhaust-step`. Live Lean 4.36.0, `0 sorry`, `0 sorryAx`. | Pure instances extract and verify; impure instances fail closed (Section 3.3 text) instead of being skipped silently when a root reaches them; `dyn` fails closed: `Unmodelled dyn type (dyn <t>) in defun <f>` (`funcall` is outside the model). Negative fixture: a forged pure instance that calls an `!io` helper must fail the extraction. | `&` stripped like `!` (`xal-unbang-type-str`). |
| `alien-opt` | `xao-collect-match-subpat-vars` learns that in `(: p T)` only `p` binds (today every symbol of a compound pattern counts, so `T` would be listed) and that record field patterns bind their sub-patterns and puns; `xao-macro-reserved-p` and `xao-thread-bad-head-p` gain the four binding forms. No new law. | Trait and impl forms already pass through verbatim; `xao-fn-hdr-valid-p` accepts effect arguments in `:where`; `pack-dyn` is an opaque form whose operand is traversed. | `&` types accepted wherever `!` types are (`xao-sym-bang-p` sibling). |
| `alien-render` (10 targets) | Section 10.2. | Section 10.2; effect parameters are erased in every view (today `!e` renders as a `BangE` type parameter, which this wave removes). | Section 10.2. |
| `alien-fmt` | `(record ...)` patterns on one line when they fit, else one field per line; `(: p T)` stays on one line; binder discovery (`xaf-disc-push-match-cls`, `xaf-disc-alpha-match-cls`, `xaf-disc-extract-match-cls`) learns the new binders; `xaf-thread-bad-head-p` gains the four forms. Idempotent, `--check` clean. | Effect arguments stay on the header line. | `xaf-bind-params-map` tags `&` binders like `'uniq` (no `->>` folding through them). |
| `alien-link` | No change. | Section 9: `t18` marker, `meta2` slots, `dyn` signature grammar, scanner version bump. | Section 9: borrow masks and the mismatch check. |
| `alien-air-eval` | No change (the expansion is ordinary AIR). | No change: `dyn` calls are `funcall` of static closures. | Executes the new `rt_fbip_*` label choices; parity test on the Section 6.3 shapes. |
| `alien-fuzz` | Family `t18a`: random closed and open records, record and type patterns over random unions, typed matches with and without defaults, differential across `-O1`, `-O2`, GC64K, AArch64 and `alien-eval`. | Family `t18b`: random effect-parameterized traits, impls and `dyn` packs with pure and `!io` instances. | Family `t18c`: random `!T` owners lent to `&` helpers and updated through random joins, comparing values against `alien-eval` and the copying build. |
| `alien-ir-verify` | No change. | No change (no new opcode, routine or code-label class: thunks are ordinary entries). | No change; the `tests/compiler` label test runs it over the new shapes. |
| `alien-test` / `alien-runner` / `xa_run_tests.aln` / self-test | Module lists (Section 11.2), regress cases (Section 12), Phase 0 `xat-phase0-t18-selfcheck` (Section 11.5). | Same. | Same. |
| `alien-run` | Compiler only. | Compiler only. | Compiler only. |
| CLI verifier (`tools/alien_cli/xa_cli_verify.aln`) | No change. | `xac-impl-constrained-p` skips effect arguments in impl headers. | No change. |

### 10.2 Render Mapping

| Alien | Python | JS | TypeScript | Rust | Go | Erlang | C++20 | Swift | Kotlin | compact |
|---|---|---|---|---|---|---|---|---|---|---|
| `(record (:k p) (:t :opt q 5))` arm | `isinstance(v, dict)` and key tests, `v.get(":t", 5)` only when absent | `v instanceof Map` and `has` tests | same as JS plus the Wave-T15 typed accessors | `if let Some(p) = v.get(&k)` on the universal value map | `p, ok := v[k]` chain | map pattern `#{':k' := P}` with `maps:get(':t', V, 5)` | `find` chain over `AlMap` | `if let p = v[k]` chain | `v[k]?.let` chain | verbatim |
| `(: n i64)` | `isinstance(v, int)` | `typeof v === "bigint"` | same | the universal value enum's integer variant | type switch `case int64` | `is_integer(V)` guard | `std::holds_alternative<int64_t>` | `if case let n as Int64 = v` | `is Long` | verbatim |
| typed-match fallthrough | `raise AlienError("Match failure")` | `throw` | `throw` | `panic!("Match failure")` | `panic` | `error(match_failure)` | `throw` | `fatalError` | `throw` | verbatim |
| `(if-some (x e) a b)` | `x = e` then `if x is not None` | `!== null` | `!== null` (narrowed) | `if let Some(x) = e` | `if x := e; x != nil` | `case E of nil -> B; X -> A end` | `if (auto x = e)` | `if let x = e` | `e?.let { x -> a } ?: b` | verbatim |
| `(trait (Store s !e) ...)` | `class Store(Protocol)` (effects in a comment) | frozen impl objects | `interface Store` | `pub trait Store` | `type Store interface` | callbacks | primary template | `protocol Store` | `interface Store` | verbatim |
| `(dyn (Store !io))` | `Store` (Protocol value) | an object with the method closures | `Store` | `Box<dyn Store>` | `Store` interface value | `{dyn, Mod, Recv}` tuple dispatched through `Mod` | `std::shared_ptr<StoreDyn>` type-erased wrapper | `any Store` | `Store` | verbatim |
| `(pack-dyn (Store !io) e)` | `e` (structural Protocol) | `{storeGet: (k) => StoreMem.storeGet(e, k), ...}` | same, typed `Store` | `Box::new(e) as Box<dyn Store>` | `Store(e)` | `{dyn, store_mem, E}` | `make_store_dyn(e)` helper emitted per impl | `e as any Store` | `e as Store` | verbatim |
| `(&vec i64)` parameter | `Sequence[int]` | as `vec` | `ReadonlyArray<bigint>` | `&Vec<i64>` (callers pass `&v`) | `[]int64` | list | `const std::vector<int64_t>&` | `[Int64]` | `List<Long>` | verbatim |

A view that cannot express a construct (a closed union scrutinee in a target without sum types, for instance)
lowers it to the universal value type the view already uses for unions; where even that is impossible,
`alien-render` reports `render: <construct> is not supported in <target>` rather than emitting wrong code. Fixtures:
every Section 2.1, 3.1 and 4.1 example compiled and run in each view whose toolchain is present (`[SKIP]` otherwise),
results compared with the Alien run; zero new `[SKIP]` on a fully provisioned host.

### 10.3 Stage-0 (`tools/bootstrap/stage0_vm.c`)

Compiler modules may not use any Wave-T18 form (enforced by Section 11.5), so Stage-0 needs validation and
reserved-name parity only:

1. `s0_validate_trait_decl` already accepts `!e` in trait headers; it additionally checks method effect clauses
   against declared effect parameters and capabilities (rule 2 of Section 3.2).
2. `s0_eval_impl_decl` reads trailing effect arguments of an impl header (classified like the compiler, by a leading
   `!` that is not an FBIP base) and ignores them; `s0_impl_emit_dispatcher` never dispatches on them; parameterized
   impl parameter lists accept `!e` and a `:where` tail.
3. `s0_is_reserved_macro_name` and `is_thread_bad_head` gain `if-some`, `when-some`, `if-match`, `when-match`.
4. Type annotations stay ignored: `(dyn ...)` and `&` parameter types are accepted wherever an annotation is read;
   `s0_type_is_unique` is unchanged (a `&` type is not unique).
5. `pack-dyn`, record patterns and type patterns are not evaluated by Stage-0; reaching one raises
   `Stage-0: <form> is not supported (compiler modules may not use Wave-T18 forms)`.

Test: `tests/stage0_t18_parse.aln` (every Section 2.1, 3.1, 4.1 and 5.1 form is accepted or rejected exactly as
above), plus cold `make bootstrap`.

## 11. Stage-0 Module Plan and Wave R0 Headroom

### 11.1 New Stage-0 Compiler Modules

All five are vanilla Stage-0 (`def`, `let` / `let*`, `->>`, `cond`, zero non-tail direct self-recursion, `xa-`
prefix, no sibling collisions: none of the five prefixes has a single definition in `src/` today), carry a banner
and a 1 to 2 line `;;` docblock on every definition, stay under 3,000 LOC (planned at most 1,600) with every
function under 150 LOC (target 80), and add zero ratchet entries.

| Module | Prefix | Responsibility | Planned functions (non-exhaustive) | Budget |
|---|---|---|---|---|
| `src/xa_comp_mac_pat.aln` | `xa-mpat-` | Record and type pattern parsing and validation, combined test and bind compilation with one probe per field and lazy defaults, typed-match detection and sequential shape, per-data-type variant validation, the four marker emitters, `if-some` / `when-some` / `if-match` / `when-match` expansion. | `xa-mpat-rec-p`, `xa-mpat-parse-rec`, `xa-mpat-chk-field`, `xa-mpat-rec-probe`, `xa-mpat-rec-exact`, `xa-mpat-rec-defaults`, `xa-mpat-rec-arm`, `xa-mpat-type-p`, `xa-mpat-type-test`, `xa-mpat-bool-test`, `xa-mpat-typed-match-p`, `xa-mpat-typed-chain`, `xa-mpat-adt-validate-typed`, `xa-mpat-mk-mexh`, `xa-mpat-mk-mty`, `xa-mpat-mk-mfld`, `xa-mpat-if-some`, `xa-mpat-if-some-list`, `xa-mpat-if-match`, `xa-mpat-forms-use-p` | 1,300 |
| `src/xa_comp_match_ty.aln` | `xa-mty-` | Checker half: class table, atoms of a type, exact and inexact tests, admissibility over residuals, coverage including the ADT matrix bridge, exhaustiveness, reachability, residual and binder types, record pattern rules against record members and unions, marker typing. | `xa-mty-classes-of`, `xa-mty-atoms`, `xa-mty-test-exact-p`, `xa-mty-admissible`, `xa-mty-arm-covers`, `xa-mty-rec-covers`, `xa-mty-adt-rows`, `xa-mty-residual`, `xa-mty-chk-exhaust`, `xa-mty-chk-reach`, `xa-mty-binder-type`, `xa-mty-field-type`, `xa-mty-rec-narrow`, `xa-mty-eval-mexh`, `xa-mty-eval-mty`, `xa-mty-eval-mfld`, `xa-mty-eval-nn`, `xa-mty-fmt-atom` | 1,600 |
| `src/xa_comp_traits_eff.aln` | `xa-tref-` | Trait effect parameters and method effect validation, impl effect arguments and substitution, parameterized-impl effect parameters and determination, shorthand rejection, constraint subset checks, specialization substitution, stub effects, variance record, `meta2` effect slots and seeding. | `xa-tref-split-hdr`, `xa-tref-chk-method-effs`, `xa-tref-chk-used`, `xa-tref-impl-effargs`, `xa-tref-sigma`, `xa-tref-subst-type`, `xa-tref-chk-impl-method`, `xa-tref-pimpl-eparams`, `xa-tref-chk-determined`, `xa-tref-chk-shorthand`, `xa-tref-eff-of`, `xa-tref-chk-subset`, `xa-tref-spec-subst`, `xa-tref-stub-effs`, `xa-tref-variance`, `xa-tref-meta2-trait-slot`, `xa-tref-meta2-impl-slot`, `xa-tref-seed` | 1,200 |
| `src/xa_comp_traits_dyn.aln` | `xa-trdyn-` | `dyn` spec parsing and canonical form, object safety, `dyn` struct synthesis through `xa-mac-expand-defstruct`, `pack-dyn` typing and lowering, thunk generation, method call rewriting, opacity check, marker typing, the caps arm. | `xa-trdyn-spec-parse`, `xa-trdyn-canon`, `xa-trdyn-chk-safe`, `xa-trdyn-slot-order`, `xa-trdyn-struct-decl`, `xa-trdyn-tag`, `xa-trdyn-pack`, `xa-trdyn-chk-pack-effs`, `xa-trdyn-thunk`, `xa-trdyn-thunks`, `xa-trdyn-rw-call`, `xa-trdyn-opaque-chk`, `xa-trdyn-eval-dynm`, `xa-trdyn-eval-pack`, `xa-trdyn-caps-callee`, `xa-trdyn-forms-use-p` | 1,500 |
| `src/xa_comp_borrow.aln` | `xa-bor-` | `&` type parsing, validation and reservation, uniqueness-table encoding, the `ubor` value kind and its callee and caller rules, borrow-set integration, XAO borrow masks. | `xa-bor-type-p`, `xa-bor-base`, `xa-bor-chk-pos`, `xa-bor-param-slots`, `xa-bor-bind-params`, `xa-bor-read`, `xa-bor-escape-err`, `xa-bor-call-arg`, `xa-bor-join`, `xa-bor-chk-ret`, `xa-bor-mask`, `xa-bor-fmt-xao` | 900 |

### 11.2 `COMPILER_MODULES` Insertion (All Six Lists, Identical Order)

```text
... comp_mac_match comp_mac_pat comp_mac_expand ...
... comp_traits_mp comp_traits_at comp_traits_eff comp_traits_dyn comp_types ...
... comp_caps_check comp_borrow comp_effclaim ...
... comp_rec comp_rec_ty comp_match_ty comp_mod ...
```

| # | List | File |
|---|---|---|
| 1 | `COMPILER_MODULES := $(addprefix src/xa_,...)` (single line) | `Makefile` |
| 2 | `xat-compiler-modules` | `tools/self_test/xa_st_core.aln` |
| 3 | `xac-compiler-modules` | `tools/xa_cli.aln` |
| 4 | `xrt-compiler-modules` | `tools/xa_run_tests.aln` |
| 5 | module list | `tests/run_air_m5b_selftest.aln` |
| 6 | module list | `tests/run_alien_s_num_selftest.aln` |

Phase 0 (`xat-phase0-modlist-sync`) checks exact ordered parity. Result: 174 entries (154 core + 20 ACR). Then
`make -B assemble`, `make templates-check` (expected clean: no runtime routine changes outside `18db3f48c`),
Stage-2 == Stage-3.

### 11.3 Every Modified Existing Compiler File (Wave R0 Headroom)

LOC and headroom to the 3,000 cap on `5b491e922`; "after" adds the planned delta. Sites are named by function. No
function listed as near the cap (Section 1.8) grows by more than a one-line delegating arm.

| File (LOC, headroom) | Functions edited | Est. delta | After |
|---|---|---|---|
| `src/xa_comp_mac_match.aln` (2,265, 735) | `xa-mac-pt-eval` / `xa-mac-pt-compound-sym` (`record`, `:` heads), `xa-mac-pb-loop` / `xa-mac-pb-compound-sym`, `xa-mac-expand-match` (typed dispatch), `xa-mac-adt-validate-scls` (delegate when typed), `xa-mac-thread-bad-head-p` | +40 | 2,305 |
| `src/xa_comp_mac_expand.aln` (2,144, 856) | `xa-mac-rw-eval` / `xa-mac-rw-cont` frames for the four binding forms, `xa-chk-binder-uniq-loop` (`&` on lambda/bind), `xa-lam-ret-has-uniq-p` | +30 | 2,174 |
| `src/xa_comp_mac_struct.aln` (1,425, 1,575) | `xa-mac-data-build-vmeta-in` (reserve `record`, `:`), `xa-chk-user-type-name` (`&` prefix, space-led names), `xa-mac-expand-defstruct` (accessor-free synthesized struct flag) | +15 | 1,440 |
| `src/xa_comp_mac.aln` (2,502, 498) | `xa-builtin-type-name-p` (+`dyn`), `xa-norm-type-in`, `xa-norm-type-validate-app` (`&` and `dyn` heads), `xa-is-type-expr-loop` (111 LOC, one arm) | +30 | 2,532 |
| `src/xa_comp_mac_module.aln` (2,438, 562) | `xa-mod-rw-cimpl-form`, `xa-mod-rw-pimpl-form`, `xa-mod-rw-hdr-tcon`, qualification of `dyn` / `pack-dyn` specs | +20 | 2,458 |
| `src/xa_comp_mod_macro.aln` (2,082, 918) | `xa-umac-reserved-p` | +2 | 2,084 |
| `src/xa_comp_traits.aln` (2,539, 461) | `xa-tr-add-trait-1`, `xa-tr-parse-method` (effect-token classification, undeclared variables), `xa-tr-lower-method` (substitution), `xa-tr-pimpl-tps`, `xa-tr-needs-p` | +40 | 2,579 |
| `src/xa_comp_traits_mono.aln` (2,648, 352) | `xa-tr-rw-method` (`dyn` and `pack-dyn` arms), `xa-tr-make-spec` (determined effects), `xa-tr-make-chk`, `xa-tr-stub-caps`, `xa-tr-hdr-cparams` (shorthand); `xa-fe-scan-form-b` (122) untouched | +45 | 2,693 |
| `src/xa_comp_traits_mp.aln` (2,112, 888) | `xa-trmp-chk-tparams`, `xa-trmp-add-trait`, `xa-trmp-trait-form-p`, `xa-trmp-overlap-p`, `xa-trmp-meta2-trait`, `xa-trmp-meta2-impl`, `xa-trmp-seed-trait2`, `xa-trmp-seed-impl2`, `xa-trmp-super-entry` | +50 | 2,162 |
| `src/xa_comp_traits_at.aln` (1,039, 1,961) | `xa-trmp-valid-meta-p`, `xa-trmp-valid-trait2-p`, `xa-trmp-valid-impl2-p` | +25 | 1,064 |
| `src/xa_comp_traits_prepass.aln` (2,269, 731) | `xa-parse-param-uniques` (`&` slots), `xa-raw-type-has-param-loop`, `xa-validate-fn-type-effs` (`dyn` effect arguments) | +20 | 2,289 |
| `src/xa_comp_types.aln` (2,594, 406) | `xa-gtyp-raw-eval` (`&`, `dyn`), `xa-gtyp-mk-het-list`, `xa-gtyp-het-list-join`, `xa-typ-vec-struct-spec` (dyn tag refusal) | +30 | 2,624 |
| `src/xa_comp_types_apply.aln` (1,218, 1,782) | `xa-gtyp-mfld-spec` / `xa-gtyp-eval-uniq` dispatch for the new marker specs, `xa-gtyp-eval-ho-bi-core` (108, one arm) | +20 | 1,238 |
| `src/xa_comp_types_bipoly.aln` (2,563, 437) | `xa-gtyp-eval-bi-poly` (opacity arm for `equal` / `eq`), `xa-gtyp-eval-bi-poly-seq` (slot-3 preservation) | +10 | 2,573 |
| `src/xa_comp_types_join.aln` (2,481, 519) | `xa-gtyp-eval-vecref` (142, one arm), `xa-gtyp-eval-vecset` (134, one arm) | +2 | 2,483 |
| `src/xa_comp_types_unify.aln` (2,422, 578) | `xa-gtyp-eff-claim-pol-p` (`"h"` slot 3), `xa-gtyp-effvar-tbl` (synthesized `dyn` declaration) | +12 | 2,434 |
| `src/xa_comp_types_chk.aln` (2,140, 860) | `xa-strip-let-ann-mod` (new marker specs, when not generic), strict-types exemption for the synthesized struct | +10 | 2,150 |
| `src/xa_comp_effclaim.aln` (236, 2,764) | `xa-gtyp-erase-neg-p`, `xa-gtyp-any-neg-p`, `xa-gtyp-chk-apply-unk-callee`, new `xa-gtyp-het-obl-*` helpers | +60 | 296 |
| `src/xa_comp_caps.aln` (2,542, 458) | `xa-fncap-eff-tracked-p` (`__xa_dynm` arm), `xa-fncap-rawt-calls-eff-p` (`dyn` with explicit effects); `xa-fncap-scan-loop` (129) and `xa-fncap-param-ind-loop` (121) untouched | +12 | 2,554 |
| `src/xa_comp_caps_check.aln` (2,307, 693) | `xa-uq-eval-call`, `xa-uq-sym-readable-ent`, `xa-uq-join-vals`, `xa-uq-check-funs-fast`, `xa-uq-scan-funs-uses-p` (thin arms into `xa-bor-*`) | +25 | 2,332 |
| `src/xa_comp_refine.aln` (1,133, 1,867) | `xa-ref-param-head-p`, `xa-ref-vecset-seal` (dyn opacity) | +6 | 1,139 |
| `src/xa_comp_mod_iface.aln` (1,931, 1,069) | marker emission, `xa-xif-sig-line`, `xa-xif-raw-has-param-p`, `xa-xif-hdr-tpset` | +25 | 1,956 |
| `src/xa_comp_mod_xao.aln` (1,685, 1,315) | `xa-xao-chk-ifitems`, `xa-xao-fmt-uniq-exports` (borrow lines), `xa-xao-seed-externs`, `xa-xao6-collect-uexp` | +35 | 1,720 |
| `src/xa_comp_modscope.aln` (868, 2,132) | `xa-mod-trait-forms` | +8 | 876 |
| `src/xa_comp_o2_noalloc.aln` (2,570, 430) | `xa-o2-param-mlin-p`, `xa-o2-param-rlin-p` | +4 | 2,574 |
| `src/xa_comp_o2_fbip.aln` (1,824, 1,176) | `xa-o2-mlin-self-arg-k`, the `rlin` self-argument check, new join helpers | +40 | 1,864 |
| `src/xa_air_lower_plan.aln` (2,763, 237; 2,878 after `18db3f48c`) | `xa-air-l-uniq-form-step` (`mv-let` arm) plus one helper | +15 | 2,893 |
| `src/xa_air_lower_expr.aln` (2,917, 83; 2,900 after `18db3f48c`) | `xa-air-l-uniq-fresh-base` (`map` literal arity) | +2 | 2,902 |
| `src/xa_air_lower_mod.aln` (2,990, 10), `src/xa_air_lower.aln` (2,803, 197), `src/xa_air_opt_airh.aln` (3,000, 0) | none: `dyn` guards come from the synthesized struct through the existing struct guard path | 0 | unchanged |
| `tools/bootstrap/stage0_vm.c` | Section 10.3 | +120 (C, not under the `.aln` caps) | n/a |
| Six module lists (Section 11.2) | entries | +5 each | `tools/xa_run_tests.aln` 2,829 |

### 11.4 Tool Shards, Build Lists and Edited Tool Files

| Tool | New shard(s) | Build list insertion | Edited files (LOC, delegation arms only) |
|---|---|---|---|
| `alien-eval` | `tools/eval/xa_eval_t18.aln`, `tools/eval/xa_eval_t18_tests.aln` | `EVAL_MODULES`: after `xa_eval_t15.aln`; tests after `xa_eval_t15_tests.aln` | `xa_eval_match.aln` (2,434), `xa_eval_control.aln` (1,522), `xa_eval_hot.aln` (1,165), `xa_eval_traits.aln` (2,681) |
| `alien-verify` | `tools/verify/xa_verify_t18.aln`, `tools/verify/xa_verify_t18_selftest.aln` | `VERIFY_MODULES`: after `t15.aln`; selftest after `t15_selftest.aln` | `xa_verify_vc.aln` (2,533), `xa_verify_audit.aln` (2,706), `xa_verify_traits.aln` (2,588) |
| `alien-lean` | `tools/lean/xa_lean_t18.aln`, `tools/lean/xa_lean_selftest_t18.aln` | `LEAN_MODULES`: after `t15.aln`; selftest after `selftest_t15.aln` | `xa_lean_values.aln` (2,515), `xa_lean_typed.aln` (2,728), `xa_lean_contracts.aln` (2,541), `xa_lean_pipeline.aln` (2,746), `xa_lean_frontend.aln` (2,489) |
| `alien-verify` and `alien-lean` (shared) | none | `T9C_MODULES` unchanged | `tools/t9c/xa_t9c_types.aln` (1,782) and `tools/t9c/xa_t9c_audit.aln` (1,626, `xat9-audit`): arms so the shared trait-body audit types `dyn`, `&` and effect-argument constraints, treats `pack-dyn` as producing its `dyn` spec, and reads record and type pattern binders |
| `alien-opt` | `tools/opt/xa_opt_t18.aln`, `tools/opt/xa_opt_selftest_t18.aln` | `OPT_MODULES`: after `selftest_t15.aln` | `xa_opt_pure.aln` (2,505), `xa_opt_core.aln` (1,199) |
| `alien-render` | `tools/render/xa_render_t18.aln`, `tools/render/xa_render_selftest_t18.aln` | `RENDER_MODULES`: after `t15.aln`; selftest after `selftest_t15.aln` | `xa_render_compact.aln` (1,689: `xar-mnorm-match-form`), one arm in each target's match emitter (`py_js_ts_rust_expr` 2,882, `go` 1,890, `go_forms` 1,639, `erl` 2,200, `cpp_forms` 2,326, `swift_forms` 1,277, `kotlin_forms` 1,283), `xa_render_core.aln` (1,607: effect-token erasure, `xar-strip-bang` for `&`), `xa_render_core_traits.aln` (1,438) |
| `alien-fmt` | `tools/fmt/xa_fmt_t18.aln` | `FMT_MODULES`: after `t15.aln` | `xa_fmt_discover.aln` (1,955), `xa_fmt_core.aln` (2,005) |
| `alien-link` | `tools/link/xa_xao_t18.aln` | `XAO_LINKER_MODULES`: after `tools/link/xa_xao_t15.aln` | `xa_xao_interfaces.aln` (2,798), `xa_xao_elf.aln` (2,634), `xa_xao_objects.aln` (2,104), `xa_xao_self_test.aln` (1,488) |
| `alien-fuzz` | `tools/fuzz/xa_fuzz_t18.aln` (`tools/xa_fuzz.aln` is 2,789 LOC) | new `FUZZ_MODULES := tools/fuzz/xa_fuzz_t18.aln tools/xa_fuzz.aln`, with `build/alien-fuzz` switched to it | `tools/xa_fuzz.aln` (registry arm, +5) |
| CLI verifier | none | n/a | `tools/alien_cli/xa_cli_verify.aln` (2,294): `xac-impl-constrained-p` |
| Self-test | none | n/a | `tools/self_test/xa_st_phase0.aln` (1,533): `xat-phase0-t18-selfcheck`; `tools/self_test/xa_st_core.aln` (1,990): module list |

### 11.5 Stage-0 Source Guard

A new Phase 0 check, `xat-phase0-t18-selfcheck`, scans the 174 compiler modules and fails on any record pattern,
type pattern, binding form, `dyn` type, `pack-dyn`, `&` type, trait effect parameter or impl effect argument, so the
cold bootstrap never needs Stage-0 evaluation support for them.

### 11.6 Swarm Workstreams (Disjoint Ownership)

| WS | Owner scope | Depends on | Gates |
|---|---|---|---|
| R0 | reservations (`record`, `:`, `dyn`, `&` names, the four forms in every mirror), empty new modules in the six lists, `xat-phase0-t18-selfcheck` | none | Phase 0, fixed point, `make check` unchanged |
| A1 | `xa_comp_mac_pat.aln`, `xa_comp_mac_match.aln`, `xa_comp_mac_expand.aln` arms | R0 | expansion byte-identity harness over the existing regress corpus, `t18a_*` value cases |
| A2 | `xa_comp_match_ty.aln`, checker arms in `xa_comp_types_apply.aln` | A1 marker format frozen | `t18a_*` rejection cases |
| B1 | `xa_comp_traits_eff.aln`, `xa_comp_traits.aln`, `xa_comp_traits_mp.aln`, `xa_comp_traits_at.aln`, `xa-tr-make-spec` / `xa-tr-make-chk` / `xa-tr-stub-caps` | R0 | `t18b_eff_*`, fixed point |
| B2 | `xa_comp_traits_dyn.aln`, `xa-tr-rw-method` arm, `xa_comp_caps.aln` arm, opacity arms, `xa_comp_mac_struct.aln` synthesized-struct flag | B1 | `t18b_dyn_*`, `-O1`/`-O2`/GC64K/AArch64 |
| B3 | interfaces: `xa_comp_mod_iface.aln`, `xa_comp_mod_xao.aln`, `xa_comp_modscope.aln`, `xa_comp_mac_module.aln`, `tools/link/*`, linker arms | B1, B2, C1 | two- and three-unit XAO cases |
| C1 | `xa_comp_borrow.aln`, `xa_comp_caps_check.aln` arms, `xa_comp_mac.aln` / `xa_comp_types.aln` erasure arms, `xa_comp_o2_noalloc.aln` | R0 | `t18c_borrow_*` |
| C2 | `xa_air_lower_plan.aln`, `xa_air_lower_expr.aln`, `xa_comp_o2_fbip.aln` (after `18db3f48c` lands) | `18db3f48c` merged | `t18c_fbip_*`, `tests/compiler` label test, `alien-ir-verify`, Before/After benchmarks |
| C3 | `xa_comp_effclaim.aln`, `xa_comp_types.aln` het-list functions, `xa_comp_types_unify.aln` `"h"` arm | R0 | `t18c_hetlist_*`, compat sweep |
| T-eval | `tools/eval/*` | A1, B1, B2 frozen | eval modes of every case |
| T-verify | `tools/verify/*` | same | verify self-tests, every fail-closed path |
| T-lean | `tools/lean/*`, `bench/verify/*` negative fixtures | same | live Lean 4.36.0, `0 sorry`, `0 sorryAx`, negative fixtures fail as intended |
| T-render-fmt | `tools/render/*`, `tools/fmt/*` | same | render self-test (10 targets, no new `[SKIP]`), `alien-fmt --check` |
| T-opt-fuzz-cli | `tools/opt/*`, `tools/fuzz/*`, `tools/xa_fuzz.aln`, `tools/alien_cli/xa_cli_verify.aln` | A1, B1 | opt self-test, fuzz smoke |
| S0 | `tools/bootstrap/stage0_vm.c`, `tests/stage0_t18_parse.aln` | B1 | cold `make bootstrap` |
| D | `docs/*.md`, `README.md`, `AGENTS.md` | all | `sync-doc-links.aln --check`, zero em dashes |

Each worker builds in a session-unique scratch directory, commits after each passing gate, pushes its topic branch
with an explicit `refs/heads/<topic>:refs/heads/<topic>` refspec (never `main`), and goes through cross-model
adversarial review before merge, per `AGENTS.md`.

## 12. Test and Verification Matrix

### 12.1 Regress Corpus (`tests/regress/`)

Naming: `t18a_*` patterns and binding forms, `t18b_*` traits and `dyn`, `t18c_*` borrows, FBIP and heterogeneous
lists. Value cases list `modes=o1,o2,gc64k,eval,notc` (AArch64 runs automatically, `[SKIP]` without
`qemu-aarch64`); rejection cases list `o1,o2,gc64k`, plus `eval` when the message is an expander message.

| Case | Kind | Checks |
|---|---|---|
| `t18a_rec_route_ok`, `t18a_rec_area_ok`, `t18a_rec_describe_ok` | value | the Section 2.1 examples |
| `t18a_rec_pun_nested_ok`, `t18a_rec_open_extra_ok`, `t18a_rec_closed_extra_nomatch_ok` | value | puns, nesting, `&open`, closed exactness |
| `t18a_rec_default_lazy_ok`, `t18a_rec_default_once_guard_ok`, `t18a_rec_default_scope_ok` | value | a default with an observable side effect runs only when absent and at most once per arm attempt, also with a failing guard; defaults see the enclosing scope, not pattern binders |
| `t18a_rec_present_nil_ok` | value | `(:k p)` on a `(? T)` field present with `nil` matches; on an absent key it does not |
| `t18a_rec_probe_count_ok` | value (harness) | `--emit-air` of a required non-nullable field shows one map probe per field |
| `t18a_rec_unknown_key_rej`, `t18a_rec_missing_req_rej`, `t18a_rec_opt_on_req_rej`, `t18a_rec_default_type_rej`, `t18a_rec_dup_key_rej`, `t18a_rec_nonkw_rej`, `t18a_rec_open_pos_rej` | reject | Section 2.4 rule 4 and Section 2.6 messages |
| `t18a_type_union_ok`, `t18a_type_num_clip_ok`, `t18a_type_residual_ok` | value | binder types and residuals (`(: n num)` binds `i64`) |
| `t18a_type_inexact_rej`, `t18a_type_inexact_after_ok`, `t18a_type_any_exact_ok`, `t18a_type_any_inexact_rej`, `t18a_type_tparam_rej` | reject / value | admissibility, including residual-based admissibility after an earlier arm |
| `t18a_exh_missing_rej`, `t18a_exh_big_rej`, `t18a_exh_nil_rej`, `t18a_exh_record_disc_ok`, `t18a_exh_adt_union_ok`, `t18a_exh_adt_union_rej`, `t18a_exh_any_runtime_notc` | value / reject | exhaustiveness on unions, `int` vs `i64`, `(? T)`, discriminants, ADT in unions; `Match failure` at run time for an `any` scrutinee |
| `t18a_unreach_rej`, `t18a_unreach_guard_ok` | reject / value | reachability; a guarded arm covers nothing |
| `t18a_adt_nil_arm_ok`, `t18a_adt_two_types_ok` | value | `nil` arms and two data types in one typed match |
| `t18a_variant_record_rej`, `t18a_variant_colon_rej` | reject | reserved variant names |
| `t18a_untyped_identical` | value (harness) | the expansion of every existing regress case is byte-identical to the base |
| `t18a_if_some_ok`, `t18a_if_some_list_ok`, `t18a_if_some_typed_ok`, `t18a_if_match_ok`, `t18a_when_forms_ok`, `t18a_if_some_shape_rej`, `t18a_iflet_lib_unchanged_ok` | value / reject | binding forms; `lib/macros.aln` `if-let` behavior unchanged |
| `t18b_eff_store_ok`, `t18b_eff_cached_ok`, `t18b_eff_spec_split_ok` | value | the Section 3.1 example; `lookup__xat_mem` pure, `lookup__xat_disk` `!fs` (`--emit-air` harness check) |
| `t18b_eff_pure_caller_rej`, `t18b_eff_undeclared_rej`, `t18b_eff_unused_rej`, `t18b_eff_concrete_var_rej`, `t18b_eff_undetermined_rej`, `t18b_eff_shorthand_rej`, `t18b_eff_subset_rej`, `t18b_eff_overlap_rej`, `t18b_eff_method_mismatch_rej` | reject | Section 3.2 messages |
| `t18b_eff_caps_none_ok`, `t18b_eff_caps_none_rej` | value / reject | `--caps none` with only pure instances; with an `!io` instance declared |
| `t18b_eff_callback_neg_rej` | reject | an `!io` callback through a determined `!e` bound to `!pure` |
| `t18b_dyn_total_ok`, `t18b_dyn_list_ok`, `t18b_dyn_super_ok`, `t18b_dyn_assoc_ok`, `t18b_dyn_default_method_ok`, `t18b_dyn_generic_pack_ok` | value | `dyn` calls, collections, supertraits, bound associated types, default methods, packing inside a template |
| `t18b_dyn_unsafe_rej` (one per rule O1 to O4), `t18b_dyn_assoc_unbound_rej`, `t18b_dyn_dyn_effect_rej` | reject | object safety |
| `t18b_dyn_pack_effect_rej`, `t18b_dyn_implicit_rej`, `t18b_dyn_any_cast_rej`, `t18b_dyn_opaque_at_rej`, `t18b_dyn_opaque_equal_rej`, `t18b_dyn_forge_literal_rej`, `t18b_dyn_forged_notc` | reject / value | coercion, opacity, static forging; a forged value under `--no-typecheck` is a `Runtime type error` at the typed boundary |
| `t18b_dyn_variance_ok`, `t18b_dyn_variance_rej` | value / reject | covariant `!e` widens; a callback method makes it invariant |
| `t18b_dyn_tail_loop` | value | 1,000,000 `dyn` calls in a self tail loop, O(1) stack, one allocation per pack |
| `t18c_borrow_sum_ok`, `t18c_borrow_shared_ok`, `t18c_borrow_relend_ok`, `t18c_borrow_two_slots_ok`, `t18c_borrow_loop_ok`, `t18c_borrow_fbip_after_ok` | value | lending a `!vec` / `!strbuf` / `!map` / `!record` / packed vector and updating it in place afterwards; shared arguments; re-lending; two `&` slots; lending inside a loop; `rt_fbip_*` after the call (harness) |
| `t18c_borrow_ret_rej`, `t18c_borrow_store_rej`, `t18c_borrow_capture_rej`, `t18c_borrow_plain_pass_rej`, `t18c_borrow_update_rej`, `t18c_borrow_setq_rej`, `t18c_borrow_alias_ret_rej`, `t18c_borrow_sibling_consume_rej`, `t18c_borrow_bang_slot_rej`, `t18c_borrow_slice_rej` | reject | Section 5.2 rules |
| `t18c_borrow_pos_rej`, `t18c_borrow_lambda_rej`, `t18c_borrow_trait_rej`, `t18c_borrow_typename_rej` | reject | Section 5.1 positions and reservation |
| `t18c_borrow_ro_alias_audit` | value | one case per borrow-read builtin: the result is unchanged after an in-place update of the owner (Section 5.2 rule 5) |
| `t18c_fbip_mvlet_ok`, `t18c_fbip_typed_match_ok`, `t18c_fbip_map_literal_ok`, `t18c_fbip_o2_join_ok` | value | Section 6.3 shapes with `rt_fbip_*` labels at `-O1` and `-O2` (harness) and identical values to the copying build |
| `t18c_fbip_strbuf_join_cost` | value | the Section 6.1 loop at 200k iterations stays within 2x of the no-join loop (it is about 350x slower today) |
| `t18c_hetlist_car_cdr_rej`, `t18c_hetlist_nth_rej`, `t18c_hetlist_cadr_rej`, `t18c_hetlist_map_rej`, `t18c_hetlist_apply_rej`, `t18c_hetlist_reverse_rej`, `t18c_hetlist_cons_rej`, `t18c_hetlist_match_rej` | reject | Section 7.2 read sites |
| `t18c_hetlist_typed_ok`, `t18c_hetlist_plain_fn_ok`, `t18c_hetlist_closed_ok` | value | the typed escape hatch; a function owing nothing; closed element types unchanged |

### 12.2 Tool Self-Tests and Gates

- `alien-eval`: every `eval`-mode case plus `xa_eval_t18_tests.aln` (record pattern semantics, `pack-dyn` printing
  parity, binding forms).
- `alien-verify`: `xa_verify_t18_selftest.aln`: record and type pattern facts, pure instances verified, impure
  instance and `dyn` fail-closed paths (each must fail; none may pass vacuously), zero-instance targets `ok:false`.
- `alien-lean`: `xa_lean_selftest_t18.aln`; negative fixtures in `bench/verify/` registered as expected-failure jobs
  in `bench/verify/run_verify.aln` (a forged pure instance calling an `!io` helper; a record pattern that skips a
  required key against a closed record); `make verify` on live Lean 4.36.0 with `0 sorry`, `0 sorryAx`.
- `alien-opt`: `xa_opt_selftest_t18.aln` (binder collection for `(: p T)`, record puns).
- `alien-render`: Section 10.2 for all 10 targets with the execution checks the host provides.
- `alien-fmt`: idempotence on every new regress file and on every example in this document.
- `alien-link`: two-unit XAO builds: (a) trait with effect parameters in one unit, impls and callers in another;
  (b) a `dyn` value packed in one unit and called in another; (c) a `&` helper exported from one unit, lent a
  `!vec` from another and updated in place afterwards; (d) a stale callee object without the borrow mask, which the
  caller treats as consuming; (e) a callee whose borrow mask was removed after its caller was checked
  (`cross-unit &borrow contract mismatch`); (f) a pre-Wave-T18 linker rejecting the `t18` marker.
- Stage-0: cold `make bootstrap`, `tests/stage0_t18_parse.aln`.
- Compiler: Stage-2 == Stage-3, `make templates-check`, Phase 0 (size lint, modlist sync, sibling collisions,
  `xat-phase0-t18-selfcheck`), `make check`.

### 12.3 Compatibility and Performance Gates

- **Compat sweep** (`tools/scripts/t18-compat-sweep.aln`): compiles every `.aln` under `lib/`, `examples/`,
  `tests/` and `bench/` on the base and the Wave-T18 compiler with identical flags; any newly failing file is a
  blocker. Expected: zero (the reserved names have no users; the closed Section 1.4 gap and the Section 7 hole have
  no users in the sweep set; any that appear are fixed in the same workstream).
- **XIF stability:** every unit using no Wave-T18 feature keeps byte-identical XIF1 and XAO text.
- **Compile time:** Stage-2 self-compile wall time and instructions within noise of the base; warm and cold
  `bench/mini_alien` compile times reported; quiet load windows only.
- **Runtime:** (1) the Section 6.1 joins Before vs After (`strbuf`, `!vec`, `!map`, packed vectors) at `-O1` and
  `-O2`; (2) a `dyn` dispatch loop against the same loop through a monomorphized trait call and through a
  hand-written closure-record struct, reporting per-call cost and allocations per pack; (3) a record-pattern
  dispatch loop against the equivalent `get` / `has` chain. Measured overheads are reported as they are.

## 13. Wave-T19 Porting Targets

Per the type-change follow-through rule, Wave-T19 ports the codebase in small verified diffs, then runs a
compile-time and runtime performance round.

| Target | Today | Port |
|---|---|---|
| `lib/acr_http.aln` (records since Wave-T16, `(record (:method str) ...)` at its request types) | route matching reads `(get req ':method)` / `(get req ':path)` field by field (15 lines of `get` / `get-or` on `req` / `opts`) | record patterns with literal `:method` sub-patterns; typed exhaustive dispatch over the request record union |
| `lib/acr_h2.aln`, `lib/acr_observer.aln`, `lib/exp/mvc/app.aln`, `lib/exp/mvc/router.aln`, `lib/exp/ml/serve_gpu.aln` | `(get req ':k)` / `(get-or opts ':k d)` chains (8, 5, 13, 6 and 4 lines) | record patterns with `:opt` defaults |
| `lib/exp/prop.aln` | `PropCand` is a hand-written closure record (`(test (fn () Verdict))`, `(show (fn () str))`, `(kids ...)`) | a `(trait (Candidate c) ...)` and `(dyn Candidate)`, one allocation per candidate instead of one per field closure |
| `lib/exp/graph.aln` `(trait (Seq c) ...)`, `lib/exp/str.aln` `(trait (Ord a) ...)` / `(Convert a b)`, `lib/exp/ml/num_cast.aln` `(trait (Cast a b) ...)` | pure traits only | effect parameters where an impl wraps an effectful source (file-backed sequences), `dyn` where heterogeneous collections are needed |
| `lib/exp/graphql_print.aln` (232 lines mentioning `!strbuf`), `lib/exp/browser/aml_bin_enc.aln` (150), `lib/exp/dns.aln` (148), `lib/exp/web/html.aln` (91) | read-only helpers take and return `!strbuf` or force a `let*` re-binding to keep in-place pushes | `&strbuf` parameters for the read-only helpers; separator pushes written through `if` joins (Section 6) |
| `lib/exp/db/pager.aln` (267 lines mentioning unique vector types), `lib/exp/crypto_mlkem_ntt.aln` (160), `lib/exp/pathfind_road.aln` (143), `lib/exp/html5_dom.aln` (139), `lib/exp/html5_body.aln` (123), `lib/exp/graph.aln` (109) | readers either consume the `!vec` (forcing a copy or a `values` thread) or duplicate logic for shared and unique inputs | `(&vec T)` / `&i64-vec` reader helpers shared by both |
| `examples/traits_demo.aln`, `examples/macros_demo.aln` | Wave-T9C / T11 / T15 showcases; `if-let` via `(import macros)` | an effect-trait and `dyn` section; a typed-match and `if-some` section, wired into `make examples` |

## 14. Documentation Updates

| Document | Change |
|---|---|
| `docs/language-guide.md` | New sections "Record and Type Patterns", "Exhaustive Typed `match`", "`if-some`, `when-some`, `if-match`, `when-match`", "Effect-Polymorphic Traits", "`dyn` Existentials", "Read-Only Borrows `(&T)`"; the trait rules list (`trait values are not first class`, around line 952) and the type table updated; the `if-join` FBIP bullet of `18db3f48c` extended with the Section 6.3 shapes. |
| `docs/api-reference.md` | The four binding forms, `pack-dyn`, the `lib/macros.aln` note that `if-let` is unchanged. |
| `docs/verification-and-security.md` | Pure and impure instance rules, `dyn` fail-closed rules, borrow erasure, the closed heterogeneous-list claim case; the "no first-class trait objects" sentence (around line 420) updated. |
| `docs/internals.md` | Module count (174 = 154 core + 20 ACR), the five new modules, the marker specs, the `dyn` layout, the borrow value kind, the removed Known Issue "Negative effect claims inside heterogeneous list literals". |
| `docs/cli-and-tooling.md` | `alien-render` mappings, `alien-fmt` layout rules, the `UNIQ_BORROW` XAO lines. |
| `docs/AIR.md` | Note that `dyn` values are plain vectors and thunks ordinary entries (no new kind). |
| `docs/WAVE-T15-DESIGN.md` | Status note: first-class trait objects (a Wave-T15 non-goal) are specified here. |
| `README.md`, `AGENTS.md` | Module count in "Stage-0 Compliance" and the layout line. |

Every doc change runs `./tools/scripts/sync-doc-links.aln --check` (zero errors, zero drift) and an em dash scan.

## 15. Non-Goals, Risks and Rejected Alternatives

**Non-goals this wave:** `dyn` for multi-parameter traits; implicit coercion into `dyn`; `dyn` equality or hashing;
a shared vtable (blocked by the absence of top-level values); old-space HAMT node reuse for `!map` (needs a
per-node ownership bit); borrows on `let` binders, returns or fields (lexical parameter borrows only); mutable
borrows; exhaustiveness for untyped matches (kept byte-identical); `alien-verify` / `alien-lean` models of `dyn`
dispatch (a closed-world bounded witness over the pack sites of a verified target is a Wave-T19 option); changing
`lib/macros.aln` `if-let` semantics.

**Risks and mitigations:**

| Risk | Mitigation |
|---|---|
| The checker cannot rewrite the module, so pattern typing depends on markers surviving every pass between the expander and the strip | The markers reuse the 4-slot `__xa_uniq` shape that ADT field reads already carry through the same passes; a harness check asserts the strip leaves none behind and that `--no-typecheck` output is unchanged by them. |
| Inexact type tests could narrow unsoundly | Admissibility (Section 2.4 rule 2) over residual atoms; `any` admits exact tests only; fuzz family `t18a` cross-checks binder types against `alien-eval`. |
| Effect substitution in specializations diverges from the check copy | The check copy keeps `!e` symbolic and the caps checker validates both; `t18b_eff_spec_split_ok` pins the specializations. |
| `dyn` forging through untyped code | Unnameable tag, static refusal of the literal, boundary guards, closure-only slots (memory safe); effect claims are static, as for every effect-parameterized struct. |
| Borrow reads that alias storage | The read set is the audited `!T` set; `t18c_borrow_ro_alias_audit` checks every entry; anything else is an escape. |
| C2 depends on an unmerged branch | Stated prerequisite (Section 6.2); C2 is the only workstream that waits for it. |
| C3 rejects existing heterogeneous-list reads | Only lists with an obligation-owing element change; the compat sweep gates it. |
| Headroom in `xa_comp_traits_mono.aln` (352) and `xa_comp_types.aln` (406) | Thin arms only; logic lives in the new modules (Section 11.3 totals stay at least 300 lines under the cap). |

**Rejected alternatives:**

- `(x i64)` or `(is x i64)` / `(the i64 x)` type patterns: the first already means a struct or variant pattern;
  `is`, `the` and `as` are legal struct and variant names and existing function names.
- Making `if-let` a compiler builtin: it would collide with `lib/macros.aln`'s own `defmacro if-let` (which a
  reserved name would reject) and with user definitions; the runtime test would not change anyway.
- Type-directed lowering of record patterns (choosing `map-get` alone when the checker proves a field present): the
  checker only validates and may be deferred or disabled, so lowering cannot depend on it; the `nil`-only second
  probe gets the same cost without it.
- `as-dyn` as the coercion name: taken by `tests/acr/t12_links_supervisor.aln`.
- A closure-record or shared-vtable `dyn` layout, a pair layout and a new runtime tag: Section 4.3.
- Requiring `!pure` for constraint shorthand on effect-parameterized traits: an implicit `!pure` would silently
  reject effectful impls at a distance; explicit effect arguments keep the contract visible.
