# Wave-T15 Design: Multi-Parameter Traits, Associated Types and Typed Structural Records

Status: **v5**, final convergence revision (Round-2: Opus and Neon APPROVE; v4 resolves Sol's final items and the
remaining LOW / non-blocking notes). Code checked against
`main` at `86b6ec7ef`; the commits after the v1 base `014190651` touch two cited files (`src/xa_comp_vecn.aln`,
`tools/bootstrap/stage0_vm.c`: Wave-T14-3 `vec-make` freshness), and no cited function changed meaning.
Scope: Feature A (multi-parameter traits and associated types) and Feature B (typed structural record maps),
the Stage-0 module plan, the per-tool parity plan, the test plan and the Wave-T16 porting targets.

Every rule below was written against the code as it is on that commit. Section 1 records the facts the design
depends on, and code sites are named by function (line numbers drift). Section 12 maps every Round-1 finding to
the section that resolves it.

## Table of Contents

- [0. Decision Summary](#0-decision-summary)
- [1. Ground Truth: What Exists Today](#1-ground-truth-what-exists-today)
- [2. Feature A1: Multi-Parameter Traits](#2-feature-a1-multi-parameter-traits)
- [3. Feature A2: Associated Types](#3-feature-a2-associated-types)
- [4. Feature B: Typed Structural Record Maps](#4-feature-b-typed-structural-record-maps)
- [5. Pipeline Placement](#5-pipeline-placement)
- [6. Toolchain Parity (14 Tools and Stage-0)](#6-toolchain-parity-14-tools-and-stage-0)
- [7. Module and Zero-Ratchet Implementation Plan](#7-module-and-zero-ratchet-implementation-plan)
- [8. Test and Verification Plan](#8-test-and-verification-plan)
- [9. Wave-T16 Porting Targets](#9-wave-t16-porting-targets)
- [10. Documentation Updates](#10-documentation-updates)
- [11. Non-Goals, Risks and Rejected Alternatives](#11-non-goals-risks-and-rejected-alternatives)
- [12. Round-1 Findings Resolution Map](#12-round-1-findings-resolution-map)

## 0. Decision Summary

- **A1:**
  - **Question:** Multi-parameter trait header
  - **Decision:** `(trait (Convert a b) ...)`: N >= 1 distinct type parameters. N = 1 is byte-for-byte today's feature, including its XIF1 records.
- **A2:**
  - **Question:** Multi-parameter constraint in a generic header
  - **Decision:** A non-empty `:where` tail inside the header: `(def (f a b :where (Convert a b)) ...)`. The existing `(a Ord Eq)` shorthand stays and means `:where (Ord a) (Eq a)`. An empty `:where` is rejected.
- **A3:**
  - **Question:** Concrete multi-parameter impl
  - **Decision:** `(impl (Convert i64 str) (def convert ...))`.
- **A4:**
  - **Question:** Parameterized impl
  - **Decision:** `(impl ((a Show) (b Show)) (Convert (pair a b) str) ...)`. Target positions are concrete named types, constructor patterns over distinct impl variables, or (only when another position anchors the impl) a bare impl variable.
- **A5:**
  - **Question:** Coherence
  - **Decision:** One rule for every arity: no two impls of one trait whose target tuples unify. Checked in Pass A against local and seeded impls, and manifest-wide by `alien-link` over every published impl (concrete vs concrete, concrete vs pattern, pattern vs pattern). Parameterized impls stay published, as they are today.
- **A6:**
  - **Question:** Return-only trait parameters (`b` in `convert ((x a)) -> b`)
  - **Decision:** Determined from the expected type, which Pass B threads through declared returns, typed bindings, typed callee parameters, constructors (`cons`, `list`, `vec`, `values`, `map`, `?`, struct/ADT constructors) and constrained generic calls; inside templates, from the unique in-scope constraint matching the known positions. Never from a unique impl candidate.
- **A7:**
  - **Question:** Associated type declaration
  - **Decision:** `(:type Elem)` or `(:type Elem Show ...)` inside the trait body; bound in the impl by `(:type Elem T)`.
- **A8:**
  - **Question:** Projection syntax
  - **Decision:** `(Elem c)`: the associated type name applied to the trait's parameters, in order. Associated type names share the program-wide trait member namespace with method names, so a collision with any type, alias, struct, ADT, builtin type or other trait member is rejected at declaration.
- **A9:**
  - **Question:** Equality constraint
  - **Decision:** `:where (Seq c) (= (Elem c) i64)`.
- **A10:**
  - **Question:** Header ambiguity
  - **Decision:** In a constrained generic, a header type variable that appears only in `:where` constraints, or only inside projection arguments, is rejected: no call could determine it. Plain generics are unchanged.
- **A11:**
  - **Question:** Runtime cost
  - **Decision:** Zero. Every trait form is resolved by Pass A and Pass B before typechecking; no tag, no dictionary, no vtable.
- **B1:**
  - **Question:** Record type syntax
  - **Decision:** `(record (:host str) (:port Port) (:timeout :opt i64))`. `record` becomes a reserved builtin type name.
- **B2:**
  - **Question:** Optional keys
  - **Decision:** `(:k :opt T)`: absent, or present with a `T`. `(:k (? T))`: present, possibly `nil`. Both supported and distinct.
- **B3:**
  - **Question:** Openness
  - **Decision:** Closed (exact key set) by default. `&open` admits extra keys of any kind. `&open r` names a row variable declared in the generic header; rows carry lacks sets, so labels never duplicate.
- **B4:**
  - **Question:** Literal inference
  - **Decision:** `(map ':k v ...)` with all-distinct quoted keyword keys infers a closed record. Annotation-checked literals are checked bidirectionally. Zero-argument `(map)` / `make-map` never infer a record.
- **B5:**
  - **Question:** Declared vs literal records
  - **Decision:** A record type from an annotation is rigid: unknown-key `put` / `get`, wrong value types and deleting a required key are errors. A record type inferred from a literal is growable: `put` extends or replaces fields functionally.
- **B6:**
  - **Question:** Encoding in the checker
  - **Decision:** `("g" " rec:<shape>" (T1 ... Tn ROW MODE))`: the existing generic-application shape with a reserved, injective, length-prefixed name (a leading space no user constructor can produce), so generic walkers traverse field types. Mode (rigid/literal) is a trailing leaf, never part of the name. Row variables are a distinct `"ruv"` term carrying their lacks set. Record arms are listed exhaustively in Section 4.3.
- **B7:**
  - **Question:** Representation
  - **Decision:** The persistent 32-way HAMT `map` (subtag 168) with interned keyword keys. Zero new runtime tags, routines or template shards.
- **B8:**
  - **Question:** Gradual boundaries
  - **Decision:** Records are cast from untyped values only where a runtime guard runs: function and lambda parameters and returns and struct/ADT fields. A typed `let`, `bind` or `match` binder, which has no guard, rejects an implicit cast into a record.
- **B9:**
  - **Question:** Runtime guards
  - **Decision:** Entry guards check `mapp`, each required key, each present optional key's value, and exactness of closed records. Function parameters and returns use a first-class `(rec "<canon>")` descriptor (the full canonical shape) backed by a pure object-local predicate, so self and same-descriptor tail calls stay direct; lambda guards inline the same check. Guards come from annotations, so they hold under `--no-typecheck`, `--sandbox`, `--safe-jit`, `-O1`, `-O2`, GC64K and AArch64.
- **B10:**
  - **Question:** FBIP
  - **Decision:** `(!record ...)` is a unique record backed by `!map`: `put` updates in place through `rt_fbip_map_put`; `del` stays the persistent `rt_b_map_del` (there is no FBIP delete); its result is a transferred unique value (not guaranteed fresh: deleting an absent key returns the input).
- **M:**
  - **Question:** Modules
  - **Decision:** Four new Stage-0 modules (`xa_comp_traits_mp`, `xa_comp_traits_at`, `xa_comp_rec`, `xa_comp_rec_ty`), each planned under 1,800 LOC, every function under 150 LOC, zero `tools/size_ratchet.sexp` entries. `COMPILER_MODULES` grows from 159 to 163 (143 core + 20 ACR).

## 1. Ground Truth: What Exists Today

### 1.1 Traits are a two-pass source-to-source lowering

- `src/xa_comp_traits.aln` (1,870 LOC) holds trait validation, supertraits, impl lowering, Pass A and XIF1
  metadata. `src/xa_comp_traits_mono.aln` (2,574 LOC) holds Pass B.
- Live order in `xa-expand-macros-body` (`src/xa_comp_mac_module.aln`): `xa-ref-desugar`, then `xa-tr-pass-a`
  (behind the `need` gate), then `xa-expand-type-aliases-lim`, then `xa-mac-expand-top-loop`, then `xa-tr-pass-b`.
  `xa-expand-macros-seeded` (`src/xa_comp_traits_mono.aln`) runs the same order for `.xao` units with seeded
  interface metadata.
- Pass A validates traits (`xa-tr-add-trait`), lowers concrete impls to `__xat_impl_<trait>_<type>_<method>` defs
  (`xa-tr-lower-impl`), lowers parameterized impls to constrained templates `__xat_bimpl_<trait>_<ctor>_<method>`
  (`xa-tr-lower-pimpl`) and drops the declarations.
- Pass B walks every definition with a small local type inferencer (`xa-tr-rw-expr`, `xa-tr-call-ty`,
  `xa-tr-unify`), resolves trait calls (`xa-tr-rw-method`, `xa-tr-rw-bmethod`), monomorphizes constrained generics
  (`xa-tr-rw-generic`, `xa-tr-enqueue`, `xa-tr-make-spec`) and replaces every template by an abstract check copy
  `<fn>__xat__chk` (`xa-tr-make-chk`). Its mode lives in the `tps` AVL map (`" ?sub"`, `" ?abs"`).
- `xa-tr-unify` binds a type parameter to the first argument type reaching it and silently ignores constructor,
  arity and repeated-binding mismatches. That is acceptable for N = 1 dispatch (the real checker re-checks the
  rewritten call) but not for selecting among multi-parameter impls, so this design replaces it there with a
  checked matcher (Section 2.6).
- Context keys: `t:<trait>`, `m:<method>`, `i:<trait>|<ident>`, `im:<trait>|<ident>|<method>`,
  `p:<trait>|<ctor>`, `g:<fn>`, `f:<fn>`, `mn:<mangled>`.
- Today a trait has exactly one parameter, a concrete impl exactly one target, one parameterized impl exists per
  `(trait, constructor)`, and a method dispatches on its first parameter typed by the trait variable
  (`xa-tr-disp-idx`). `xa-tr-pimpl-form-p` tests only the `def` / `defun` heads, so a concrete impl whose first
  member is `(def- ...)` or `(defun-local ...)` is misread as parameterized (this design fixes it).
- Generic headers are parsed by `xa-parse-fn-hdr` / `xa-parse-fn-tparams-loop` (`src/xa_comp_mac.aln`); trait
  constraints by `xa-tr-hdr-cparams` and `xa-tr-cparam-hdr-p`. Verified on the base build:
  `(def (f a :where) ((x a)) -> a x)` compiles (a keyword is accepted as a type parameter), and
  `(def (f a :where (Show a)) ...)` is read as a variable `show` constrained by a trait `a`. No keyword-named
  type parameter, struct, ADT, alias or trait exists anywhere in the repository.
- **XIF1 trait metadata.** `xa-tr-metas` emits `(__xa_trait_meta "<trait>" "<Disp>" "<tparam>" (methods...)
  [(supers)])` and `(__xa_impl_meta "<trait>" "<type>" (("<method>" "<mangled>") ...) [constraints])`.
  **Parameterized impls are published**: `xa-tr-impl-meta` gives them the constructor as `<type>`, lists the
  `__xat_bimpl_` templates and adds the fifth constraint slot. `alien-link` deduplicates impl records by
  `(trait, type)` in `xal-xif-meta-dup-key` (`tools/xao_linker/xa_xao_interfaces.aln`), which recognizes impl
  records by the prefix test `(string-eq-at m 0 "(__xa_impl_meta")`. Other XIF1 consumers of trait metadata:
  `xa-xao-chk-ifitems` (`src/xa_comp_mod_xao.aln`), `xa-tr-ifm-needs-p` (`src/xa_comp_traits.aln`),
  `xa-mod-trait-forms` (`src/xa_comp_modscope.aln`), `xa-tr-macro-hit` (`src/xa_comp_traits_mono.aln`), the
  `xa-trm-*` family and `xa-xif-hdr-tpset` / `xa-xif-sig-line` (`src/xa_comp_mod_iface.aln`), and
  `xal-xif-trait-methods-of`, `xal-xif-valid-meta-p`, `xal-xif-valid-stub-ar-p` (signature stubs) in the linker.
- Module flattening rewrites trait and impl forms in `src/xa_comp_mac_module.aln` (`xa-mod-rw-cimpl-form`,
  `xa-mod-rw-pimpl-form`, `xa-mod-rw-trait-methods`, `xa-mod-rw-impl-methods`, `xa-mod-rw-hdr-tcon`); the CLI
  verifier has its own `xac-impl-constrained-p` (`tools/alien_cli/xa_cli_verify.aln`); `alien-eval` and
  `alien-lean` flatten modules in `tools/eval/xa_eval_modules.aln` and `tools/lean/xa_lean_modules.aln`;
  `alien-fmt` folds impl headers in `tools/fmt/xa_fmt_fold.aln`; and the Phase 0 size-lint scanner parses impl
  headers in `xat-sl-impl-hdr` (`tools/self_test/xa_st_phase0.aln`), reading exactly `(Trait Type)`.
- Stage-0 (`tools/bootstrap/stage0_vm.c`, section 13b) lowers impls to `__xat_impl_*` globals and synthesizes a
  first-argument forwarder (`s0_impl_emit_dispatcher`); `s0_eval_impl_decl` reads the tail of an impl header after
  the first type as constraint parameters; `s0_validate_trait_decl` rejects any trait body entry whose second
  element is not a parameter list.
- Wave-T14 COMDAT-style symbol folding (`xal-comdat-sym-p`) is not on `main` yet; Section 3.6 states the contract
  it must meet once it lands.

### 1.2 The type system has two type languages

- The mono pass and AIR lowering use normalized codes from `xa-norm-type-in` (`src/xa_comp_mac.aln`): `0`, `1`,
  strings (`"str"`, `"map"`, `"tup:<N>"`, `"opt:<inner>"`, `"struct:<name>"`, `"sym:<name>"`, `"vecn:<N>"` ...) and
  compound `(or ...)` / `(opt . inner)` descriptors. Every `(map K V)` normalizes to `"map"`. Uniqueness is handled
  first (`xa-type-is-unique-p` / `xa-type-unique-base`), before any head dispatch; `xa-norm-type-validate-core` is
  already 149 LOC, one line under the function cap.
- The generic checker builds terms with `xa-gtyp-raw-eval` (`src/xa_comp_types.aln`): `("g" name args)`,
  `("m" ...)`, `("h" ...)`, `("uv" id)`, `("tp" name)`, `("?" T)`, `("fn" ...)`, `("values" ...)`, base strings.
  Generic walkers (`xa-gtyp-resolve-eval`, `xa-gtyp-occurs-n`, `xa-gtyp-fresh-uvs-eval`, `xa-gtyp-fmt-eval-n`,
  `xa-gtyp-eff-claim-pol-p`, `xa-gtyp-eff-claim-neg-p`, `xa-gtyp-any-claim-push`, `xa-gtyp-bot-pos-loop`,
  `xa-gtyp-tvar-walk`) all recurse into the argument list of `"g"` terms, with per-position variance from the
  table in `src/xa_comp_types_unify.aln`.
- Surface-type walkers read raw annotations directly: `xa-raw-type-has-param-loop`
  (`src/xa_comp_traits_prepass.aln`, which sets `" ?has_gen"`), `xa-xif-raw-has-param-p`
  (`src/xa_comp_mod_iface.aln`), `xa-fncap-rawt-calls-eff-p` (`src/xa_comp_caps.aln`), `xa-is-type-expr-loop`
  and `xa-norm-type-validate-core` (`src/xa_comp_mac.aln`), and the mono compatibility test
  `xa-typ-compat-core-p`.
- Verified on the base build: `(get (map ':host "127.0.0.1" ':port 8080) ':port)` is typed through
  `(map sym mixed)`, so returning it from `-> str` passes the checker and fails only at runtime. Libraries work
  around the gap: `lib/acr_http.aln` erases value types through `hrec`, and `lib/acr_h2.aln` wraps values in an
  `H2Val` ADT.
- Typed `let`, `bind` and `match` binders are checked statically but get no runtime guard.

### 1.3 Maps, refinements and guards

- `map` is a HAMT with subtag 168 (`rt_b_mapp`) and O(1) `rt_b_map_len`; nil values are stored
  (`(len (put (map ':a 1) ':b nil))` is `2`). `put` on a unique map lowers to `rt_fbip_map_put`; `del` / `map-del`
  always lower to the persistent `rt_b_map_del`. Keywords are not self-evaluating (`':host`, never `:host`).
- The refinement desugar recognizes compound type heads through `xa-ref-param-head-p` (`src/xa_comp_refine.aln`),
  whose list has no `record`; a refined field inside a record alias would therefore be misread today.
- Entry guards are source ASTs from `xa-air-l-cmod-struct-guard-expr` / `xa-air-l-cmod-wrap-param-guards-rev`
  (`src/xa_air_lower_mod.aln`), using `__xa_b_*` aliases; lambda guards come from `src/xa_comp_types_chk.aln`.
- Return guards are structured descriptors (`xa-air-l-cmod-struct-ret-guard`) lowered once in AIR
  (`xa-air-l-emit-one-retguard-nonopt`, `xa-air-l-emit-guard-test-br`, `xa-air-l-gk-head-p` in
  `src/xa_air_lower.aln`); the Wave-T12 `(symlit ...)` fix (commit `c64a313bf`) keeps self and same-descriptor tail
  calls direct. The closed-world pass reads descriptor kinds through `xa-air-l-cw-desc-kind` and
  `xa-air-l-cw-ret-desc-kind` and rebuilds bodies with `xa-air-l-cw-rewrap-body`.
- `tools/size_ratchet.sexp` is empty, so every new file and function must meet the caps outright.

## 2. Feature A1: Multi-Parameter Traits

### 2.1 Grammar

```text
trait-form    ::= (trait (Trait tp1 tp2 ...) [:super super-spec] trait-entry ...)
super-spec    ::= (Super tpi ...) | ((Super tpi ...) ...)
trait-entry   ::= method-header | default-method | assoc-decl                 ; assoc-decl: Section 3
method-header ::= (m ((x T) ...) -> R [effects] [contracts])
default-method::= (def m ((x T) ...) -> R [effects] [contracts] body ...)

impl-form     ::= (impl (Trait T1 ... Tn) impl-entry ...)                       ; concrete
                | (impl (tpdecl ...) (Trait P1 ... Pn) impl-entry ...)           ; parameterized
tpdecl        ::= a | (a Trait ...)
P             ::= ConcreteNamedType | (Ctor a ...) | a
impl-entry    ::= (def m ...) | (:type Assoc T)                                  ; :type: Section 3

generic-hdr   ::= (name hp ... [:where constraint constraint ...])                ; at least one constraint
hp            ::= a | (a Trait ...) | N | !e                                     ; unchanged
constraint    ::= (Trait T1 ... Tn) | (= (Assoc T1 ... Tn) T)
```

Examples, all valid after this wave:

```lisp
(trait (Convert a b)
  (convert ((x a)) -> b))

(impl (Convert i64 str)
  (def convert ((x i64)) -> str (number-to-string x)))

(impl (Convert str i64)
  (def convert ((x str)) -> i64 (string-to-number x)))

(trait (Show a) (shw ((v a)) -> str))
(impl (Show i64) (def shw ((v i64)) -> str (number-to-string v)))
(impl (Show str) (def shw ((v str)) -> str v))

;; Parameterized impl over a constructor in the first position and a concrete type in the second.
(impl ((a Show) (b Show)) (Convert (pair a b) str)
  (def convert ((x (pair a b))) -> str (cat (shw (car x)) (cat "," (shw (cdr x))))))

;; Multi-parameter supertraits. A default method must mention every trait parameter (Section 2.3), so a
;; method over a alone (round-trip ((x a)) -> a) is rejected; consistent-p mentions both. Each inner call is
;; resolved by Section 2.6 step 3: (convert x) with x : a matches only the in-scope (Convert a b), and
;; (convert y) with y : b matches only (Convert b a).
(trait (Bijection a b) :super ((Convert a b) (Convert b a))
  (def consistent-p ((x a) (y b)) -> bool
    (and (equal (convert x) y) (equal (convert y) x))))

;; A round trip over a alone is a constrained generic whose b is fixed by its typed binder.
(def (round-trip a b :where (Bijection a b)) ((x a) (y0 b)) -> a
  (let (((y b) (convert x))) (if (equal y y0) (convert y) x)))

;; Constrained generics: the :where tail carries multi-parameter constraints.
(def (to-pair a b :where (Convert a b)) ((x a)) -> (pair a b)
  (cons x (convert x)))                               ; b from the expected (pair a b) through cons

(def (render-all a :where (Convert a str)) ((xs (list a))) -> (list str)
  (if (null xs) nil (cons (convert (car xs)) (render-all (cdr xs)))))

(def join2 ((x str) (y str)) -> str (cat x y))

(def demo () -> str
  (let (((s str) (convert 42))                        ; b = str from the typed let
        ((p (pair i64 str)) (cons 1 "x")))
    (join2 s (convert p))))                           ; (pair a b) impl, b = str from join2's parameter
```

### 2.2 Disambiguation and Backward Compatibility

- **`(trait (Ord a) ...)`:**
  - **Reading rule:** N = 1, unchanged record and XIF1 shape.
  - **Why it cannot collide:** Identical to Wave-T11.
- **`(trait (Convert a b) ...)`:**
  - **Reading rule:** N >= 2. Each `tpi` a plain symbol, pairwise distinct, not a builtin type name, not a keyword, not `!`-prefixed, no `/`.
  - **Why it cannot collide:** Rejected today (`expects exactly 1 type parameter`).
- **`(impl (Convert i64 str) (def ...))`:**
  - **Reading rule:** Concrete impl of arity 2.
  - **Why it cannot collide:** Rejected today (header must have exactly 2 elements).
- **`(impl X Y ...)` parameterized test:**
  - **Reading rule:** Parameterized iff `Y` is a proper list whose head is a symbol whose base name is none of `def`, `defun`, `def-`, `defun-local` and is not a keyword. One shared predicate, `xa-trmp-pimpl-form-p`, replaces `xa-tr-pimpl-form-p`, the Stage-0 "first entry is a pair" test, `xat-sl-impl-hdr`, `xac-impl-constrained-p`, `xa-trm-impl-constrained-p` and the eval, lean, render and fmt copies.
  - **Why it cannot collide:** Adding `def-` / `defun-local` fixes today's misreading of `(impl (T i64) (def- ...))`; the keyword exclusion only affects the new `(:type ...)` entries.
- **`(def (f (a Ord)) ...)`:**
  - **Reading rule:** Unchanged shorthand for `:where (Ord a)`.
  - **Why it cannot collide:** Same parse, desugared into the same constraint list.
- **`(def (f a b :where (Convert a b)) ...)`:**
  - **Reading rule:** Header elements before `:where` are parsed by `xa-parse-fn-tparams-loop` as today; every element after it is a constraint.
  - **Why it cannot collide:** `:where` is the only keyword ever accepted in a header. `:where` with no constraint after it, and any other keyword in a header, trait parameter list, impl parameter list, struct/ADT/alias name or type parameter, is rejected in both `xa-parse-fn-tparams-loop` and `xa-tr-cparam-hdr-p` (hardening; zero uses in the repository).
- **`(dot N)`, `(appn a b N !e)`:**
  - **Reading rule:** Length and effect parameters keep their roles and may appear in no constraint.
  - **Why it cannot collide:** `one role per parameter` (reusing the `xa_comp_vecn.aln` role checks).

### 2.3 Static Semantics of Traits

1. **Parameters.** `t:<trait>` records become `(disp tps recs supers assocs)`, with all reads through accessors in
   `xa_comp_traits_mp.aln` (`xa-trmp-trec-tps` and friends); the 8 `(nth k trec)` sites in
   `xa_comp_traits.aln` / `xa_comp_traits_mono.aln` move to accessors in the same commit.
2. **Methods.** Each method must mention every trait parameter in its parameter types or its return type,
   outside a projection argument: `Trait error: method m of trait Convert does not mention type parameter b`.
   Slot 5 keeps the first-parameter dispatch index of `tps[0]`; new slot 8 holds the determinacy record
   `((tp . arg-index-or-nil) ...)`.
3. **Supertraits.** `(Super tpi ...)` applies a declared trait of matching arity to parameters of the declaring
   trait (any subset, order or repetition). Stored as `(super-low . index-list)`; closure composes index maps
   under `xa-tr-super-cap`; cycles are detected on names. N = 1 traits whose supers all apply `(Super a)` keep
   today's stored and published shapes.
4. **Default methods** keep Wave-T11 semantics. Every trait call inside a default body must determine all of its
   trait parameters by the rules of Section 2.6 (the `Bijection` example shows the explicit binder this needs).
5. **Effects.** Methods keep their effect clause (slot 4); effect variables in trait headers stay rejected; stubs
   in check copies keep `xa-tr-stub-caps`.

### 2.4 Impls

**Concrete impl** `(impl (Trait T1 ... Tn) ...)`: every `Ti` is a primitive impl target (`xa-tr-prim-type-p`) or a
declared struct/ADT name. Key `i:<trait>|<tuple-ident>`, where `<tuple-ident>` is `xa-tr-ty-ident` for N = 1
(unchanged) and `(format-sexp (list key1 ... keyN))` of the per-position `xa-tr-ty-key` values for N >= 2 (printing
is injective under the One Reader rule). Method key `im:<trait>|<tuple-ident>|<method>`.

**Parameterized impl** `(impl (tpdecl ...) (Trait P1 ... Pn) ...)`:

- each impl variable occurs exactly once across all positions (linear patterns);
- a constructor position is `(Ctor a ...)` with `Ctor` one of `list`, `vec`, `pvec`, `pair`, `?` or a declared
  generic struct/ADT at its own arity (`xa-tr-chk-ctor`), applied to distinct impl variables;
- a bare variable position is allowed only when another position is concrete or a constructor pattern;
  a fully blanket impl is rejected (`Impl error: impl of Convert must anchor at least one position`);
- for N = 1 the rule is unchanged (a constructor pattern).

Lowering: one template per method, `__xat_bimpl_<trait>_<pcomp>_<method>` (Section 2.7), registered under
`pp:<trait>` as `(patterns tps targ-names tydisp owner)`; the old `p:<trait>|<ctor>` key is kept for N = 1.

### 2.5 Coherence and Overlap (Local and Manifest-Wide)

Two target tuples of one trait **overlap** iff they unify position-wise: a bare impl variable unifies with
anything, two concrete names iff equal, two constructor patterns iff their heads are equal (their arguments are
distinct linear variables, so no occurs check is needed). The test is O(N) per pair.

- **Local (Pass A):** `xa-trmp-chk-overlap` compares each impl with every impl of the same trait registered so
  far, including impls seeded from sibling interfaces (`xa-tr-seed-ctx` seeds traits and members first, then
  impls). For N = 1 it reduces to the two existing rules with their messages unchanged.
- **Supertrait obligations** are proved per instance (`xa-tr-chk-conc-supers` with index maps applied) and
  structurally in Pass A for parameterized impls.
- **Manifest-wide (`alien-link`):** every unit publishes every impl it declares, concrete and parameterized, as it
  does today. The linker parses all impl records of the manifest after all trait records (traits and members
  seeded first), groups them by trait, and applies the same overlap test to every pair from different units:
  concrete vs concrete (exact tuple), concrete vs pattern, pattern vs pattern. An overlap fails the link with
  `Link error: overlapping impls of trait Convert: <tuple1> in a.xao and <tuple2> in b.xao`. For N = 1 records
  the existing `xal-xif-meta-dup-key` duplicate check is kept as is, and the overlap pass adds the concrete vs
  constructor case (a concrete `(Ord (list i64))` cannot exist, so for N = 1 this is a no-op today).

### 2.6 Resolution in Pass B

`xa-tr-rw-method` and `xa-tr-rw-generic` generalize as follows (helpers in `xa_comp_traits_mp.aln`):

1. **Checked matching.** `xa-trmp-match` matches each declared parameter type against the inferred argument
   type over the trait (or generic) parameter set. Unlike `xa-tr-unify`, it fails on a constructor mismatch, an
   arity mismatch, or a second binding of one parameter to a different type key. A failure of a matching that
   selects an impl is a type error at the call (`argument 1 of trait method convert expects (pair a b) but got
   i64`), never a silently partial binding.
2. **Expected type.** Each still-unbound parameter is matched from the rewriter's `" ?want"` entry against the
   declared return type, with the same checked matcher.
3. **Templates and default bodies.** Inside an abstract check copy, where receiver and result types are rigid
   template variables, a still-unbound trait parameter is taken from the unique constraint in scope (the
   template's own constraints with supertrait closure, or the trait's own parameters inside a default body) whose
   trait matches and whose already-known positions match the call. Zero or several such constraints: the
   determinacy error below.
4. **Undetermined.** `Type error: cannot determine type parameter b of trait Convert at call to convert;
   annotate the expected result type`. No unique-impl fallback: adding an impl must never change which impl an
   existing call resolves to.
5. **Impl selection.** Concrete tuple: `im:` lookup. Otherwise the unique matching parameterized impl (coherence
   guarantees at most one); bind its variables, check element constraints and supertrait obligations, enqueue the
   instance (Section 2.7).
6. **Constrained generics.** `xa-tr-rw-generic` applies steps 1, 2 and 4 to the generic's own type parameters,
   so a return-only constrained parameter (`(def (make a :where (Default a)) () -> a ...)`) is fixed by the
   expected type of the call.
7. **Budget and cycles.** One shared work budget (`xa-trmp-budget`, 4,096 steps per top-level form) and one
   visited set of `(trait . tuple-key)` obligations cover projection normalization (Section 3.4), bound checking
   (`xa-tr-has-impl-p`) and parameterized-impl search. Exhausting the budget or revisiting an obligation on the
   current path fails closed: `Type error: trait resolution for Convert exceeded its work budget` /
   `... is cyclic`. The existing depth cap (`xa-tr-depth-cap`, 16) still bounds monomorphization chains.

**Expected type threading (`" ?want"`)**, one reserved key in the existing rewriter mode map:

- **Tail of a `def` body with declared `-> R` (`xa-tr-rw-sig-body`):** `R`, substituted in a specialization
- **Initializer of a typed `let` / `let*` / `bind` binder `((x T) e)`:** `T`
- **Argument `i` of a call to an `f:` or `g:` function with a declared parameter type:** that type, instantiated with bindings from earlier arguments
- **Argument `i` of a trait method call whose declared type mentions only already-bound trait parameters:** the substituted declared type
- **`(cons a d)` with want `(pair A D)` / `(list E)`:** `A` / `E` for `a`, `D` / `(list E)` for `d`
- **`(list e ...)`, `(vec e ...)` with want `(list E)` / `(vec E)` / `(tuple T1 ...)`:** `E`, or `Ti` by position
- **`(values e ...)` with want `(values T1 ...)`:** `Ti` by position
- **`(map 'k v ...)` with want a record / `(map K V)`:** the declared field type / `V` for each value
- **Value of a `(? T)` want:** `T`
- **Arguments of a struct constructor or ADT variant (`make-point`, `Some`):** the declared field types, instantiated
- **Tail positions of `if`, `cond`, `case`, `match`, `let`, `let*`, `progn`:** inherited
- **Every other position:** cleared

**Header ambiguity check.** `xa-trmp-chk-hdr-determined` runs only on constrained generics (a shorthand or
`:where` constraint is present; plain generics keep today's behaviour) and rejects one whose header type variable appears
in no parameter type and no return type outside projection arguments, for example
`(def (g c :where (Seq c)) ((e (Elem c))) -> i64 ...)`: `Type error: type parameter c of g is not determined by
its parameters or result (it appears only in :where or inside projections)`. Projections are not injective, so a
variable seen only through `(Elem c)` could never be fixed at a call.

#### 2.6.1 Matching and Resolution Details

- **N = 1 parity.** For single-parameter traits and for constrained generics whose constraints are all
  single-parameter, Pass B keeps today's behaviour exactly: the receiver type selects the impl as now, and a
  mismatch Pass B cannot see is left to the real typechecker, which re-checks the rewritten call. The strict
  checked matcher decides only where today's code had no answer: N >= 2 traits, parameterized impls selected
  through an N >= 2 tuple, and return-only parameters.
- **Imprecise types are wildcards.** Pass B's local inferencer reports `nil`, `0`, `any` and bare container names
  (`map`, `vec`, `list`) when it does not know a type. The matcher treats them as wildcards that bind nothing and
  contradict nothing; a parameter left unbound by wildcards falls through to `" ?want"` and step 3, then to the
  determinacy error.
- **Records** are matched by canonical key set and requiredness, field types position-wise by key, ignoring row
  variables and the mode leaf.
- **Projection arguments are matched last.** A declared parameter type `(Elem c)` contributes nothing until the
  non-projection positions have bound `c`; it is then normalized and matched like any concrete type.
- **Active cycle detection** is keyed by `(operation, trait, tuple-key, associated-member)` where `operation` is
  one of `resolve`, `normalize`, `bound-check`, `blanket-search`, so the same tuple reached through a different
  operation is not a false cycle, and the same obligation re-entered on the active path is a real one.
- **`" ?want"` hygiene.** Before an expected type is passed into a callee's argument positions, the callee's own
  still-free type variables in it are replaced by fresh wildcard markers, so a caller variable named `a` can never
  be captured by a callee parameter also named `a`.
- **More expected-type contexts.** An annotated `lambda` return (`(lambda ((x i64)) -> str ...)`) sets
  `" ?want"` for the lambda body's tail; a typed `bind` / `mv-let` sets `(values T1 ...)` as the producer's
  expected type (`xa-tr-rw-lambda` and `xa-tr-rw-bind` in `src/xa_comp_traits_mono.aln`).
- **Step 3 everywhere it applies.** In-scope constraint resolution runs in abstract check copies, in
  specializations (`" ?sub"`, using the constraint set after substitution, so a constraint that became concrete
  resolves through the concrete impl), and in the per-impl copies of default methods (using the trait's
  constraint set substituted with the impl's target tuple).

### 2.7 Naming Contract and Monomorphization Keys

- **Impl method helper:**
  - **N = 1 (unchanged):** `__xat_impl_<trait>_<type>_<method>`
  - **N >= 2:** `__xat_impl_<trait>_<c1>__<c2>[__<ci>...]_<method>`
- **Parameterized template:**
  - **N = 1 (unchanged):** `__xat_bimpl_<trait>_<ctor>_<method>`
  - **N >= 2:** `__xat_bimpl_<trait>_<p1>__<p2>..._<method>`; a pattern component is the z-encoded constructor head, the concrete type component, or `zv` for a bare variable
- **Specialization:**
  - **N = 1 (unchanged):** `<fn>__xat_<t1>[_<t2>...]`
  - **N >= 2:** unchanged rule; constrained parameters are every header type variable named by a constraint (shorthand or `:where`), in header declaration order
- **Abstract check copy:**
  - **N = 1 (unchanged):** `<fn>__xat__chk`
  - **N >= 2:** unchanged

Components never contain `_` and are never empty, and a structured type's parts are joined by a single `_`, so
`__` separates tuple positions unambiguously; `xa-tr-chk-impl-name-uniq` and `xa-tr-enqueue` keep their owner-key
collision checks, keyed by the tuple ident. Keys contain only concrete, projection-normalized, canonicalized types
(record types inside keys are first canonicalized by `xa-rec-canon`, Section 4.6).

### 2.8 Module Flattening, Interfaces and Scanners

Every site that parses trait, impl or constrained headers outside Pass A/B is updated through the shared
predicates of `xa_comp_traits_mp.aln` (`xa-trmp-pimpl-form-p`, `xa-trmp-split-where`, `xa-trmp-impl-targets`,
`xa-trmp-trait-members`):

- **`src/xa_comp_mac_module.aln`: `xa-mod-rw-cimpl-form`, `xa-mod-rw-pimpl-form`, `xa-mod-rw-trait-methods`, `xa-mod-rw-impl-methods`, `xa-mod-rw-hdr-tcon`:** Qualify N target types and pattern positions; qualify `:where` constraint heads and associated type names (`m/Elem`); Pass 1 export checks treat associated types as exportable trait members and reject collisions with exported types.
- **`src/xa_comp_mod_iface.aln`: `xa-trm-hdr-bare`, `xa-trm-impl-constrained-p`, `xa-trm-impl-hdr-form`, `xa-trm-impl-method-forms`, `xa-trm-impl-fn-name`, `xa-trm-impl-head`, `xa-trm-trait-members`, `xa-trm-trait-super-names`, `xa-trm-form-triggers`, `xa-xif-hdr-tpset`, `xa-xif-sig-line`:** N-ary impl heads; associated type members; index-mapped supers; `:where` constraints stop the type-parameter set; signature lines print canonical record types.
- **`src/xa_comp_mod_xao.aln`: `xa-xao-chk-ifitems`:** Accept the `meta2` heads by exact head symbol.
- **`src/xa_comp_traits.aln`: `xa-tr-ifm-needs-p`:** `meta2` records also trigger the trait passes.
- **`src/xa_comp_modscope.aln`: `xa-mod-trait-forms`:** Associated type names are trait members for scoping.
- **`src/xa_comp_traits_mono.aln`: `xa-tr-macro-hit`:** Associated type names may not collide with macro names either.
- **`tools/xao_linker/xa_xao_interfaces.aln`:** Section 3.5.
- **`tools/alien_cli/xa_cli_verify.aln`: `xac-impl-constrained-p`:** Shared parameterized-impl rule.
- **`tools/eval/xa_eval_modules.aln`, `tools/lean/xa_lean_modules.aln`:** Same flattening as the compiler.
- **`tools/fmt/xa_fmt_fold.aln`:** Never fold N-ary, parameterized or `:type`-carrying impls (a 3-line arm; the file is at 2,793 LOC).
- **`tools/self_test/xa_st_phase0.aln`: `xat-sl-impl-hdr`:** Read `(Trait T1 ... Tn)` and parameterized headers, so the size lint keys an impl body as `(impl "Trait" "T1 T2")` and still finds its functions. The `size_ratchet.sexp` scope grammar is unchanged (the type slot is the space-joined tuple).

**Seeded and unseeded parity.** `xa-expand-macros-seeded` runs the same sequence as `xa-expand-macros-body`,
`xa-ref-desugar` included, so a split unit enforces exactly the same rules (including the refined-binding
rejection of Section 3.3) as a whole program. A regress pair compiles each Section 2 and 3 example both ways.

**Macro-generated declarations.** Macro-generated impls already work today (verified: a `defmacro` expanding to
`(impl (Show i64) ...)` compiles and dispatches). Traits, impls and associated types produced by macro expansion
keep taking that same path and get the same canonical identity (`m/Name` after flattening) and the same
collision checks (member namespace, overlap, macro names) as hand-written ones; a macro cannot introduce a second impl of
a tuple or a member name another trait owns.

### 2.9 Diagnostics (exact text, used by regress `COMPILE-ERROR` cases)

- **Duplicate trait parameter:** `Trait error: trait Convert declares type parameter a twice`
- **Method missing a parameter:** `Trait error: method m of trait Convert does not mention type parameter b`
- **Arity mismatch in impl or constraint:** `Type error: trait Convert expects 2 type arguments, got 1`
- **Overlap (local / link):** `Impl error: overlapping impls of trait Convert for <tuple1> and <tuple2>` / `Link error: overlapping impls of trait Convert: ...`
- **Unanchored blanket:** `Impl error: impl of Convert must anchor at least one position`
- **Non-linear pattern:** `Impl error: impl variable a occurs twice in the target of trait Convert`
- **Undetermined parameter:** `Type error: cannot determine type parameter b of trait Convert at call to convert; annotate the expected result type`
- **Undetermined header variable:** `Type error: type parameter c of g is not determined by its parameters or result (it appears only in :where or inside projections)`
- **Missing impl:** `Type error: types (i64 bool) do not implement trait Convert`
- **Empty `:where` / keyword parameter:** `Type error: :where needs at least one constraint` / `Type error: keyword :foo is not a type parameter`
- **Unentailed constraint in a template:** `Type error: constraint (Convert a b) is not entailed in to-pair`
- **Budget / cycle:** `Type error: trait resolution for Convert exceeded its work budget` / `Type error: trait resolution for Convert is cyclic`

## 3. Feature A2: Associated Types

### 3.1 Grammar and Example

```lisp
(trait (Seq c)
  (:type Elem)                                  ; or (:type Elem Show Eq): single-parameter bounds on the projection
  (seq-head ((xs c)) -> (? Elem))               ; bare Elem inside the trait means (Elem c)
  (seq-len ((xs c)) -> i64))

(impl (a) (Seq (list a))
  (:type Elem a)
  (def seq-head ((xs (list a))) -> (? a) (if (null xs) nil (car xs)))
  (def seq-len ((xs (list a))) -> i64 (len xs)))

(impl (Seq str)
  (:type Elem i64)                              ; bytes
  (def seq-head ((xs str)) -> (? i64) (if (fx= (len xs) 0) nil (byte xs 0)))
  (def seq-len ((xs str)) -> i64 (len xs)))

(def (first-or c :where (Seq c)) ((xs c) (d (Elem c))) -> (Elem c)
  (let ((h (seq-head xs))) (if (null h) d h)))

(def (sum-seq c :where (Seq c) (= (Elem c) i64)) ((xs c)) -> i64 ...)

(def demo () -> i64
  (+ (first-or (list 4 5) 0) (first-or "A" 0)))  ; Elem resolves to i64 for both receivers
```

`first-or` passes the ambiguity check of Section 2.6 because `c` appears directly in `(xs c)`. The parameterized
impl names its variables explicitly (`(impl (a) (Seq (list a)) ...)`); an implicit `a` is rejected because it
could not be told apart from a declared type named `a`.

### 3.2 Namespace Rule and Collision Analysis

- An associated type name is a **trait member** in the same program-wide member namespace as method names
  (`at:<name>` -> `(trait index)`, checked against `m:` keys and the reverse). Wave-T9C already makes method names
  unique across traits, so two traits declaring `(:type Elem)` collide exactly as two traits declaring `len` do.
- It may not equal a builtin type name (`xa-prim-type-name-p`), `record`, a declared struct, ADT, alias or
  newtype, a macro name (`xa-tr-macro-hit`), a type parameter of its own trait, or a keyword. The check runs in
  Pass A over all collected declarations (`xa-tr-collect-types`) plus seeded XIF1 types and members, so
  declaration order does not matter.
- Modules: a trait in `(module m ...)` owns `m/Elem`, exported and imported with the trait like its methods
  (Section 2.8). `m/Elem` is the canonical name of the member itself, so the module `/` path never meets a second
  meaning.
- Tools that do not resolve declarations (`alien-fmt`, `alien-render compact`) keep `(Elem c)` verbatim.
- Rejected alternatives: `(Seq/Elem c)` collides with a module `seq` exporting a generic type `elem` and needs
  two slashes for a module trait; a reserved operator head such as `(:: Seq Elem c)` adds a construct no other
  Alien type uses.

### 3.3 Declaration and Binding Rules

1. `(:type Name Bound ...)` entries come after `:super` and before or among the methods; bounds are
   single-parameter traits applied to the projection.
2. Inside the trait, bare `Name` means `(Name tp1 ... tpN)`; `(Name T1 ... TN)` is the explicit spelling.
   Supertrait members are visible the same way through the supertrait's index map.
3. Every impl binds every associated type exactly once with `(:type Name T)`; missing, duplicate and unknown
   bindings are errors; inside the impl, bare `Name` means the binding.
4. **What a binding may contain.** `T` is a closed type over the impl's own variables:
   - no uniqueness annotation anywhere (`!map`, `!vec`, `!record`, ...): `Type error: associated type Elem cannot
     be bound to a unique type`; `xa-tr-has-bang-p` gains a mode that tells a uniqueness head apart from a
     capability or effect token, so concrete effect specs such as `(fn (str) i64 !io)` and `!pure` stay legal;
   - no effect variable, length variable or row variable (an impl declares none of those):
     `Type error: associated type binding (fn (a) b !e) names undeclared variable !e`;
   - no refined alias (Wave-T15 does not re-attach a refinement after Pass B rewrites a projection):
     `Type error: associated type Elem cannot be bound to the refined alias Port; bind its base type`.
5. Bounds are checked per concrete instance through `xa-tr-has-impl-p`, under the shared budget.
6. Associated types are functions of the trait parameters (at most one impl matches a tuple), so a projection
   never needs inference.

### 3.4 Projection Normalization

A projection may appear in the signatures and local annotations of traits, impls and constrained generics, and in
`:where` constraints; anywhere else (struct/ADT fields, `type` aliases, plain `def` signatures) it is rejected:
`Type error: projection (elem c) used outside a trait-constrained scope`.

- **Concrete:** after substitution, `xa-trat-normalize` finds the matching impl, substitutes its variable
  bindings into the bound type and repeats for nested projections, under the shared budget and visited set of
  Section 2.6 step 7 (so a projection cycle through blanket impls fails closed instead of looping).
  `xa-tr-subst-env`, `xa-tr-inst-ty` and `xa-tr-subst-tp` call it, so instance signatures, the result type of a
  resolved call, local annotations and instance keys are projection-free.
- **Abstract:** in a check copy, `(Name a ...)` over rigid variables becomes a synthetic rigid parameter
  `__xat_at_<name>_<a>[_<b>...]` (z-encoded; `__xat_` is reserved), added to the copy's header. Equal projections
  share one name. Associated type bounds and `:where` constraints on the projection become its bounds in the
  abstract-mode map.
- **Entailment:** `(Elem c)` requires a constraint on `c` naming `Seq` or a trait with `Seq` among its transitive
  supertraits: `Type error: projection (elem c) requires a (Seq c) constraint on c`.
- **Equality constraints** `(= (Elem c) T)`: checked at every instantiation before the projection is erased
  (`Type error: (Elem (list str)) is str, but sum-seq requires i64`); in the check copy the synthetic parameter is
  replaced by `T`. Both sides of the equality are rewritten by the same substitution and normalization, which
  preserves record keys, requiredness and row binders inside either side, so `(= (Elem c) (record (:k a) &open r))`
  compares canonical records.

### 3.5 Separate Compilation (XIF1)

**Shapes.** `meta2` records are emitted only for traits with N >= 2 parameters, associated types, contracts on
methods in an N >= 2 trait, or non-identity supertrait maps, and for the impls of those traits. Every other trait
and impl keeps emitting today's records byte-for-byte, including the fifth constraint slot of parameterized impls.

```text
(__xa_trait_meta2 "<trait>" "<Disp>" ("<tp1>" ... "<tpN>")
                  (("<Method>" (("<p>" <type>) ...) <ret> ("<eff>" ...) (<contract> ...)) ...)
                  (("<super>" <idx> ...) ...)
                  (("<Assoc>" ("<bound>" ...)) ...)
                  ("<defaulted-method>" ...))                  ; names of methods that carry a default body
(__xa_impl_meta2  "<trait>" (<pattern1> ... <patternN>) (("<method>" "<mangled>") ...)
                  ((<tpvar> "<trait>" ...) ...)                ; impl variables with constraints, empty for concrete
                  (("<Assoc>" <type>) ...))                    ; associated type bindings
```

`<pattern>` is a concrete type key string, `(ctor var ...)` or a bare variable symbol. Method contracts
(`requires`, `ensures`, `decreases`) are preserved so a sibling verifies against the same specification.

**Consumers.**

- Compiler: `xa-tr-seed-ctx` seeds trait and member records first, then impl records (concrete tuples into
  `i:` / `im:`, patterns into `pp:`), then runs the local overlap check; `xa-xao-chk-ifitems`,
  `xa-tr-ifm-needs-p` and the `xa-trm-*` family accept the new heads (Section 2.8).
- Linker (`tools/xao_linker/xa_xao_interfaces.aln`, logic in the new `tools/link/xa_xao_t15.aln`):
  - every head test becomes an exact head-symbol match after parsing (`(__xa_impl_meta ...` and
    `(__xa_impl_meta2 ...` must never be confused by a prefix test such as the current
    `(string-eq-at m 0 "(__xa_impl_meta")` in `xal-xif-meta-dup-key`);
  - `xal-xif-valid-meta-p` delegates the two new heads to `xal-xif-valid-meta2-p`, which validates arities,
    pattern linearity and anchoring, constraint lists, binding shapes and contracts;
  - `xal-xif-trait-methods-of` returns methods and associated type names, so a method or member collision across
    units is caught;
  - signature stubs are validated by `xal-xif-valid-stub-ar-p`, which gains a `record` arm validating the actual
    grammar (keyword keys, one type or `:opt` plus one type per field, no duplicate keys, `&open [r]` last), so a
    malformed `(record (:k))` in an `S` line is rejected rather than accepted as a well-formed list;
  - the return-refinement stripper `xa-xif-strip-ret-ref` (`src/xa_comp_mod_iface.aln`) treats a `record` head as a
    type, so a one-field `-> (record (:x result))` is never mistaken for a `(Base pred)` refinement spec;
  - a unit whose interface uses records or `meta2` records emits the feature marker line
    `M (__xa_xif_feat "t15")`; current linkers validate it, older linkers reject it as unknown metadata, and the
    interface scanner version `xal-sig-scanner-ver` (`tools/xao_linker/xa_xao_elf.aln`) is bumped so cached
    interfaces from an older scanner are re-read;
  - the manifest-wide overlap pass of Section 2.5 runs after all trait records are loaded.
- **One normalized pass.** `xa-xao-iface-core` derives the `S` signature lines, the `M` metadata lines and the
  generated helper definitions from one normalized lowering of the unit (Pass A and Pass B already run), never
  from separate partial walks, so an interface can never describe a helper the object does not define. A
  single-parameter trait of the unit that must be published as `meta2` (because one of its supertraits or impls is
  N-ary or carries associated types) is found by that same pass; when partial extraction (the existing
  `partial` mode) cannot determine it, extraction retries in full mode rather than emitting the old shape.
- **Provisional then final publication.** Interface derivation runs in two steps.
  - **Discovery** is a declaration-only scan, `xa-xif-discover-traits-impls`, that reads raw `(trait ...)` and
    `(impl ...)` forms (after module flattening) and records their headers, parameter lists, supertrait specs,
    method signatures, defaulted-method names, impl tuples or patterns, constraints and associated-type bindings.
    It does **not** run Pass A: no impl is lowered and no trait or type reference is resolved, so a reference to a
    trait or type declared in a sibling stays unresolved instead of failing. It emits provisional records in the
    `meta2` shapes (old shapes for unaffected unary traits), without mangled helper lists.
  - The incremental builder merges every unit's provisional records and seeds them into every unit.
  - **Final lowering** then runs Pass A and Pass B with the seeded records and emits the `S` lines, final `M`
    lines and helper definitions from one normalized pass. The linker checks that each final record matches its
    provisional record.
- **Templates and defaults across units.** Status: implemented (Wave-T18E, `src/xa_comp_traits_xu.aln`,
  `tools/link/xa_xao_xu.aln`). A sibling instantiates an imported constrained generic through Wave-T14 template
  transport (`__xa_tgen_meta`) and an imported parameterized impl through its Wave-T18E transport record:

  ```text
  (__xa_pimpl_meta "<trait>" "<comp>" (<target> ...) (("<var>" "<trait>" ...) ...) "<owner>"
                   (<method-template> ...) (<link> ...) ("<free>" ...))
  (__xa_tdef_meta  "<trait>" "<method>" "<owner>" <default-template> (<link> ...) ("<free>" ...))
  (__xa_pimpl_none "<trait>" "<comp>" "<reason>")      (__xa_tdef_none "<trait>" "<method>" "<reason>")
  ```

  The method templates `__xat_bimpl_<trait>_<comp>_<m>` travel exactly as Pass B of the defining unit reads them
  (module-flattened, alias- and macro-expanded), with the targets, the impl variables and their constraints, the
  owning module and the Wave-T14 link and free lists, so the caller's Pass B instantiates the impl at its own types
  (unit-local structs included) and checks every instance like local code; Wave-T11 traits register the impl as a
  `p:` record and Wave-T15 traits complete the seeded `pp:` record with its mangled component. A pure impl whose unit
  does not see its trait as a Wave-T15 trait (a trait of a sibling unit) publishes the 5-slot Wave-T11
  `__xa_impl_meta` record instead, which seeds no `pp:` record, so the caller builds that record from the transport
  itself (`xa-trxu-seed-pp-old`, with no `pe:` record: every instance is pure). Every trait default
  is published as a constrained generic `__xat_tdef_<trait>_<m>` over the trait's own parameters, effect parameters
  included (`s !e :where (Store s !e)`, as Wave-T18 rule 10 requires), synthesized in Pass A, expanded with the
  unit and never compiled by the declaring unit, and an impl in unit B of a trait from unit
  A that omits a defaulted method inherits it: Pass A of B generates the impl helper as a forwarding call of that
  template, which Pass B instantiates at the impl's types. This holds for `meta2` traits and for single-parameter
  traits in the old `__xa_trait_meta` shape alike, and the interface of B (and of a unit whose impl inherits a
  default of its own trait) now lists the inherited helper in its impl record and as an `S` stub (its effect clause
  and the effects in its parameter and result types instantiated at the impl's effect arguments), so a third unit
  calls it. Privacy follows Wave-T14: private module helpers the templates call become linkable non-exported
  symbols, a caller may neither name them nor define them (or privately define a free name a template calls), and a
  template whose closure calls a private top-level helper, or a variadic or effect-polymorphic one, is published as
  a refusal record whose reason the sibling's diagnostic carries (`Impl error: default method louder of trait loud
  cannot be inherited from its separately compiled unit: it calls hid, ...`, `Type error: show2 (list i64) from a
  separately compiled unit cannot be instantiated across units: it calls hid, ...`). Both the compiler
  (`xa-trxu-valid-meta-p`) and the linker (`xal-xu-valid-p`) validate every record, including that a transport's
  targets mangle to its component and that its constraints name valid traits. The linker also ties every record to
  the unit that publishes it (`xal-xu-own-err`): a transport names only method templates of its trait, at least one
  listed by an impl record of the same unit, and an owner module that unit defines; a parameterized-impl refusal
  matches an impl record of that unit; a default-method record or refusal comes from the unit that publishes the
  trait, for a method the trait declares (and, for a `meta2` trait, lists as defaulted). Every link entry of a
  transport, default or Wave-T14 template names a function of the publishing unit: one claimed public must be one of
  that unit's `S` signatures, and a private one a function of the record's own module, which that unit must define
  (a module-qualified Wave-T14 template must belong to such a module too); a caller's compile also refuses an entry
  claiming a module function public that the module's `__xa_mod_meta` does not export. Transport targets join the
  manifest-wide overlap pass, and each key has one transport. Records of traits a module keeps private are dropped
  with the trait's own records.
- **Three-unit test.** Trait in unit A, impl in unit B, caller in unit C, linked in both manifest orders (A B C and
  C B A): with the impl's associated type binding present, both orders build and produce identical results; with
  the binding missing, both orders fail with the same `Impl error: impl of trait Seq for (list a) does not bind
  associated type Elem` diagnostic.
- **Hashes.** XSG8 is the hash of the unit's *source*; it changes whenever the source changes and needs nothing
  new. The *export interface* text is the `S` signature lines from `xa-xif-sig-line` plus the `M` metadata lines;
  that text is what dependents compare. Record types in signature lines are printed in canonical form, so
  reordering record fields in a source changes XSG8 but leaves the export interface text, and therefore
  dependents' rebuild decisions, unchanged.

### 3.6 Composition with Wave-T14 Symbol Folding

Wave-T14's COMDAT-style folding (`xal-comdat-sym-p`, on `main`) folds identically named generated symbols from
different units into one; Wave-T18E's transported impl and default instances fold through the same contract. Associated types and unit-local impls make two same-named instances potentially
different: two units can instantiate `first-or__xat_<c>` through different `Seq` bindings, or generate the same
blanket-impl helper or closure from different template bodies. The contract:

1. Every generated function symbol (`xfn:`) and every generated closure symbol (`xclo:`) carries a canonical
   **generated-body identity**: a hash of the normalized generated body, its instance signature line (parameter
   and return types after projection normalization), the identities of every trait record, impl record and
   associated type binding it used, and the identities of the generated symbols it references.
2. Two same-named generated symbols fold only when their identities are present and equal, in addition to the
   capability and uniqueness masks Wave-T14 already compares. A missing identity on either side, or a mismatch, is
   a link error (`Link error: generated symbol first-or__xat_... differs between a.xao and b.xao`), never a fold.
3. **Recursive groups.** Self- and mutually recursive generated symbols are hashed per strongly connected
   component: within an SCC, references to members are replaced by deterministic local indices (members ordered by
   their canonical signature line, then by normalized body text) before hashing, and the whole SCC shares one
   group identity that every member records. Two units' groups fold only member by member with equal group
   identities; a group with any missing or differing identity is a link error, never a partial fold. Tests:
   identical recursive groups fold; groups differing in one member's body are rejected. Status: implemented
   (`xa-trxu-gid-ctx`): every member of a self- or mutually recursive group of generated functions records an
   identity derived from the whole canonical group text (each member's name, signature and body with member
   references as local indices) and its own position in it, so a group differing in any member, or with the same
   bodies over different member symbols, differs in every member's identity; `t18e_xao_pimpl_four_live` folds the self-recursive transported list
   comparison across three units and `t18e_xao_forged_rej` rejects the instance whose template text was edited.
4. Wave-T15 records the identity as one field on each generated-symbol entry of the object metadata, so Wave-T14
   compares strings. Whichever wave lands second carries `t15c_comdat_assoc_mismatch_rej` and
   `t15c_comdat_closure_mismatch_rej`.

## 4. Feature B: Typed Structural Record Maps

### 4.1 Grammar

```text
record-type ::= (record field ... [&open [rowvar]])
              | (!record field ... [&open [rowvar]])        ; unique (FBIP) record, top level only
field       ::= (:key T)                                     ; required key
              | (:key :opt T)                                ; optional key: absent, or present with a T
rowvar      ::= a header type parameter used only after &open (one role per parameter)
```

- `:key` is a keyword symbol (name starts with `:`, at least one more byte); the runtime key is that interned
  symbol, written `':key` in expressions. Field order is irrelevant (canonical form sorts by key); duplicate keys
  are rejected; `&open` must be last except for its optional row variable.
- `(record)` is the closed empty record. `(record &open)` is any map, read through declared keys only.
- Record nesting (a record type inside a field type, directly or through aliases) deeper than 16 is rejected at
  declaration: `Type error: record type nests deeper than 16 levels`.

```lisp
(type Port (i64 p (and (>= p 1) (<= p 65535))))
(type Method (or 'get 'post))
(type Config (record (:host str) (:port Port) (:tls (? bool)) (:timeout :opt i64)))

(def endpoint ((c Config)) -> str
  (cat (get c ':host) (cat ":" (number-to-string (get c ':port)))))

(def timeout-ms ((c Config)) -> i64 (get-or c ':timeout 5000))

(def secure ((c Config)) -> Config (put c ':port 443))

(def (get-host r) ((cfg (record (:host str) &open r))) -> str (get cfg ':host))

(def (with-host r) ((cfg (record (:host str) &open r)) (h str)) -> (record (:host str) &open r)
  (put cfg ':host h))

(def demo () -> i64
  (let* (((c Config) (map ':host "127.0.0.1" ':port 8080 ':tls nil))   ; checked literal, not a cast
         (c2 (with-host (secure c) "example.org")))       ; r = (:port Port) (:tls (? bool)) (:timeout :opt i64), closed
    (+ (get c2 ':port) (+ (len (get-host c2)) (timeout-ms c2)))))
; => 5454
```

### 4.2 Collision Analysis and Compatibility

- `record` joins `xa-builtin-type-name-p`, the opt reserved list `xao-reserved-type-alias-name-p` and the opt
  type-application walker `xao-type-expr-app-step` (`tools/opt/xa_opt_pure.aln`). One declaration collides: the
  test fixture `(struct Record (hi Score) (env Env))` in `tools/eval/xa_eval_tests_b.aln`, renamed to `RecordT` in
  Phase B0. `record` stays legal as a function name (`(def- record ...)` in `lib/acr_chaos.aln`,
  `lib/web/h3_server.aln` and five tests): type and value namespaces are separate.
- `record` and `!record` join `xa-ref-param-head-p` (`src/xa_comp_refine.aln`), so the refinement desugar reads a
  record (or a record-valued alias such as `Config`) as a compound type instead of misreading `(:port Port)` as a
  refinement spec.
- Field specs occur only inside `(record ...)`, read by its own parser; keyword type names are rejected after
  this wave (Section 2.2).
- Return specs: `-> (record (:k T))` is a two-element list; the return-spec reader in
  `src/xa_comp_mac_struct.aln` (`xa-ret-pred-head-sym-p` / `xa-ret-user-type-head-p`) treats a `record` head as a
  type before the refinement vocabulary test.
- Literal inference fires only on maps whose keys are all quoted keyword literals; the plain-symbol-key and
  string-key literals in the repository keep today's inference. The compat sweep (Section 8.3) is a gate.

### 4.3 Type Semantics

**Encoding.** A record is the existing generic application shape with a reserved name:

```text
("g" " rec:<shape>" (T1 ... Tn ROW MODE))
<shape> ::= <c|o> { ":" <len> ":" <key> ":" <r|o> }      ; closed/open; per sorted key: byte length, key, required/optional
ROW     ::= " rec-nil" | ("tp" r) | ("ruv" id lacks)       ; a ruv may be bound to another " rec:" term
MODE    ::= " rec-rigid" | " rec-lit"                      ; leaf, ignored by every equality and subtyping test
```

Example: `Config` is
`("g" " rec:c:5::host:r:5::port:r:8::timeout:o:4::tls:r" ("str" "i64" "i64" ("?" "bool") " rec-nil" " rec-rigid"))`
(`Port` reduced to its base `i64` by the refinement desugar). The name is injective: each key is length-prefixed
and its requiredness flag is a separate field, so `(:k? T)`-style spellings can never alias `(:k :opt T)`. Names
and leaves starting with `" rec"` are reserved, and the reservation is enforced rather than assumed: Alien's
`|...|` symbols can begin with a space, so Pass A, `xa-norm-type-validate-core` (through its new
`xa-norm-type-validate-app` helper), module flattening, `xa-tr-seed-ctx`, `xal-xif-valid-meta-p` and every tool's
declaration reader reject a declared struct, ADT, alias, newtype, trait or associated type name that starts with
a space (`Type error: type name | rec| is reserved: names may not start with a space`). With the length-prefixed
shape on top, a user constructor can never produce a record name. Row variables are `("ruv" id lacks)`, a distinct term kind, so freshening never
loses a lacks set. Because the record is a `"g"` term, `xa-gtyp-resolve-eval`, `xa-gtyp-occurs-n`,
`xa-gtyp-eff-claim-pol-p`, `xa-gtyp-eff-claim-neg-p` and `xa-gtyp-bot-pos-loop` traverse fields and row without
change. Record-specific arms are needed exactly in:

- **`xa-gtyp-raw-eval` / `xa-gtyp-raw-cont` (`src/xa_comp_types.aln`):** build the term for `record` / `!record` (frame kind 11), before the uniqueness branch
- **`xa-gtyp-inv-mode` and `xa-gtyp-inv-mode-at` (`src/xa_comp_types_unify.aln`):** every field position and the row position of a `" rec:"` name are `'cov`; the `MODE` leaf is ignored
- **`xa-gtyp-inv-eq-loop`:** a `" rec"` arm comparing the two records after flattening rows, by canonical key set, requiredness and field types, ignoring `MODE`, so a literal record flows into an invariant position such as `(pid (record ...))` whenever it is the same record
- **`xa-gtyp-unify-loop-n`:** when either side has a `" rec:"` name, delegate to `xa-gtrec-unify` before the same-name `"g"` path
- **`xa-gtyp-join-eval`:** delegate to `xa-gtrec-join`
- **`xa-gtyp-resolve-eval` / `xa-gtyp-resolve-cont`:** dereference a bound `ruv` and flatten the row into the outer record, rejecting a duplicate label at flattening time (`row r already lacks key :k`). Lacks sets are the early check; flattening is the soundness check, so a lacks set lost anywhere cannot admit a duplicate.
- **`xa-gtyp-fresh-uvs-eval` and its renaming helpers:** rename a `ruv` to a fresh `ruv`, copying its lacks set
- **`xa-gtyp-occurs-n`, `xa-gtyp-deref`:** treat a `ruv` like a `uv` (`xa-gtyp-deref` follows a bound `ruv` exactly as it follows a bound `uv`)
- **`xa-gtyp-any-claim-push` (`src/xa_comp_effclaim.aln`):** cross-shape arm: when the two sides are records with different key sets, pair field types by key (not by position) before pushing claims
- **`xa-gtyp-tvar-walk` (raw types):** descend into `record` / `!record` field types with covariant polarity, so `!e` stays covariant in `(struct (S !e) (cfg (record (:h (fn (str) i64 !e)))))`
- **`xa-gtyp-fmt-eval-n`:** print `(record (:host str) ...)` in diagnostics
- **`xa-gtyp-eval-bi-poly` (`map-*` and literal bucket) and the `get-or` handler in `src/xa_comp_types_join.aln`:** operation typing of Section 4.4 (`get-or` is routed through its existing join-side handler)
- **`mapp` narrowing (`src/xa_comp_types_join.aln`):** a record stays a record in the true branch; `any` narrows to bare `map` only
- **`setq` checking (`src/xa_comp_types_chk.aln`):** assigning to a record-typed variable accepts only a value already typed as a compatible record (no shape strengthening from `any` or a map)

Surface-type walkers read raw annotations and get explicit arms that descend into field types:
`xa-raw-type-has-param-loop` (so a record mentioning a type variable sets `" ?has_gen"`), `xa-xif-raw-has-param-p`,
`xa-fncap-rawt-calls-eff-p` (effectful `fn` fields), `xa-is-type-expr-loop`, `xa-norm-type-validate-core` and
`xa-typ-compat-core-p` (the mono pass defers any comparison involving a `"rec:"` code to the generic checker,
treating it as `"map"`-compatible). The pre-scans that decide whether a unit needs the generic checker,
`xa-scan-pre-has-typed-p` and the higher-order scan `xa-scan-pre-ho-loop` (`src/xa_comp_traits_prepass.aln`),
both fire on a keyword-key `map` literal, so literal inference always runs.
Pass B keys only canonicalized record types (`xa-rec-canon`), so two spellings of one record never produce two
instances.

**Rows and lacks sets.** A row variable instance `("ruv" id lacks)` carries a lacks set: the explicit labels of every
record it tails (kept in the substitution beside its binding). Binding a row to a `" rec:"` term fails if any
label of the binding is in the lacks set; when one row variable tails two records (a shared `r` in two
parameters), its lacks set is the union of both label sets, so a binding can never introduce a duplicate label
with a conflicting type. Substituting a row bound to a closed record yields a closed record, rebuilt from the
declared output fields plus the disjoint row fields, so `with-host` returns the caller's exact `Config`.

**Subtyping** (actual `A` against expected `E`, all in `xa-gtrec-unify`):

- **closed record:**
  - **E:** closed record
  - **Rule:** Same key set. Each E-required key is A-required. An E-optional key may be A-required, A-optional or absent from A. Field types covariant.
- **open record:**
  - **E:** closed record
  - **Rule:** Rejected (unknown extra keys).
- **record:**
  - **E:** open record, no row
  - **Rule:** Every E-required key is A-required. An E-optional key may be A-optional or A-required, and may be absent from A **only if A is closed** (an open A might hold it at another type). A's extra keys allowed.
- **record:**
  - **E:** open record with row `rho`
  - **Rule:** As above; `rho` binds to the record of A's remaining fields, subject to the lacks set; when both sides have rows, missing labels on each side go into one fresh shared row; a rigid row (`("tp" r)` in its own body) absorbs no labels. Occurs check on rows.
- **closed record:**
  - **E:** `(map K V)`
  - **Rule:** `sym <: K` and every field type `<: V` (a `uv` value binds to the join of all field types).
- **open record:**
  - **E:** `(map K V)`
  - **Rule:** only `(map any any)` / bare `map`: an open record's extra keys are unchecked and need not be symbols.
- **record:**
  - **E:** bare `map`, `any`, `(map any any)`
  - **Rule:** accepted (widening), **except** when any field type carries a negative effect claim (`xa-gtyp-eff-claim-neg-p`, e.g. a `(fn ((fn (i64) i64 !pure)) i64)` field): erasing it would let an effectful callback be passed where a pure one was promised.
- **`(map K V)`:**
  - **E:** record
  - **Rule:** rejected statically.
- **`any`, bare `map`, untyped value:**
  - **E:** record
  - **Rule:** accepted **only at a guarded boundary** (function or lambda parameter or return, struct/ADT field), where the runtime guard checks it; rejected when any field type makes a definite effect claim (Wave-T11 "no casts into effect claims").
- **`any`, bare `map`, untyped value:**
  - **E:** record with a named row (`&open r`, quantified at a call site or rigid in its own body)
  - **Rule:** rejected, at guarded boundaries too: the guard checks only the declared keys, so letting an unchecked value bind `r` would let a second argument sharing `r` claim types for keys nobody checked. Anonymous `&open` stays accepted (it binds nothing).
- **`any`, untyped container:**
  - **E:** a type with a record **nested inside** a container (`(list (record ...))`, `(vec ...)`, `(map K (record ...))`, `(? ...)` excepted)
  - **Rule:** rejected at every position, guarded or not: container guards are shallow and never check elements.

**Typed bindings never cast.** A typed `let`, `let*`, `bind` / `mv-let` or `match` binder has no runtime guard,
and neither does `setq`, a checked literal's value slot, or a `put` / `map-merge` result, so an implicit cast from
`any` or bare `map` into a record at any of them is rejected:
`Type error: cannot cast an untyped value into (record ...) at a let binder; pass it through a typed function
parameter`. Checked literals and values already typed as records are accepted. `alien-verify` and `alien-lean`
therefore assume a record validated only at parameters, returns and struct fields, and fail closed on a record
obtained as a closure's result (`funcall` / `apply` of an unguarded lambda).

**Join** (`xa-gtrec-join`): two closed records join to the closed record over the union of keys; a key present on
one side only, or optional on either side, becomes optional; field types join (effects included). Two open
records keep common explicit keys, keep a row only if both rows are the same variable, else become anonymous
`&open`. A closed record joined with `(map K V)` widens to `(map (K join sym) (V join every field type))`; an open
one widens to bare `map`. Mode is rigid iff both sides are rigid. A join never fails.

**Literal inference and checking.** `(map 'k1 v1 ... 'kn vn)` with n >= 1, every `ki` a `(quote :kw)` literal and
all keys distinct infers a closed literal-mode record. Any other literal keeps today's inference. With an expected
record type the literal is checked bidirectionally: declared keys only (an open expected type sends extras to its
row), every required key present, no duplicates, each value checked against its field type as its own expected
type.

### 4.4 Typing of Operations

`k` is a key argument; "literal key" means `(quote :kw)`. Rules cover `get` / `map-get`, `get-or` / `map-get-or`,
`has` / `map-has`, `put` / `map-put`, `del` / `map-del`, `len` / `map-len`, `map-keys`, `map-merge`, and live in
`xa_comp_rec_ty.aln` behind one hook in `xa-gtyp-eval-bi-poly`. Builtins are recognized only when unshadowed,
as for every other typed builtin.

- **`(get r k)`, literal declared required key:**
  - **Rigid record `R`:** field type `T`
  - **Literal record `L`:** `T`
- **`(get r k)`, literal declared optional key:**
  - **Rigid record `R`:** `(? T)`, or `T` after a `has` narrowing
  - **Literal record `L`:** `(? T)`
- **`(get r k)`, literal undeclared key:**
  - **Rigid record `R`:** error `record has no key :k (declared keys: ...)`
  - **Literal record `L`:** `nil` (a closed literal record lacks it)
- **`(get r k)`, `k` typed by a closed union of keyword singletons:**
  - **Rigid record `R`:** join of the named fields (nullable if any is optional); an undeclared member is an error
  - **Literal record `L`:** same; an undeclared member contributes `nil`
- **`(get r k)`, any other key:**
  - **Rigid record `R`:** closed: `(? (join of all field types))`; open: `any`, rejected under `--strict-types`
  - **Literal record `L`:** `(? (join ...))`
- **`(get-or r k d)`, required key:**
  - **Rigid record `R`:** `T`; `d` must be `nil` or `<: T` (the Wave-T9B tuple rule)
  - **Literal record `L`:** same
- **`(get-or r k d)`, optional key:**
  - **Rigid record `R`:** `T` when `d <: T`; `(? T)` when `d` is `nil`; otherwise error `default for record key :k expects T, got D`
  - **Literal record `L`:** same
- **`(get-or r k d)`, literal undeclared key:**
  - **Rigid record `R`:** error `record has no key :k`
  - **Literal record `L`:** type of `d` (the closed literal record lacks the key)
- **`(get-or r k d)`, dynamic key:**
  - **Rigid record `R`:** closed: `(join of all field types and D)`; open: `any`, rejected under `--strict-types`
  - **Literal record `L`:** `(join ...)` with `D`
- **`(has r k)`, literal key:**
  - **Rigid record `R`:** `bool`; narrows a local `r` (Section 4.4.1)
  - **Literal record `L`:** same
- **`(put r k v)`, literal declared key:**
  - **Rigid record `R`:** `v <: T`, else error `record key :k expects T, got V`; result `R`
  - **Literal record `L`:** `L` with field `k` replaced by `V`
- **`(put r k v)`, literal undeclared key:**
  - **Rigid record `R`:** error `record has no key :k` (open records too: the row may hold `:k` at another type)
  - **Literal record `L`:** `L` extended with `(:k V)`
- **`(put r k v)`, non-literal key:**
  - **Rigid record `R`:** key typed by a union of declared keys: `v` must fit every named field; otherwise error
  - **Literal record `L`:** widens to `(map (K join sym) (join ...))` where `K` is the key's actual type, so a non-symbol key is reflected in the result type
- **`(del r k)`, literal key:**
  - **Rigid record `R`:** optional key: result `R`; required or undeclared key: error
  - **Literal record `L`:** functional removal
- **`(len r)`:**
  - **Rigid record `R`:** `i64`
  - **Literal record `L`:** `i64`
- **`(map-keys r)`:**
  - **Rigid record `R`:** closed: `(list (or ':k1 ...))`, a declared closed union usable by exhaustive `case`; open: `(list any)` (extra keys of an open record need not be symbols)
  - **Literal record `L`:** closed: `(list (or ...))` marked inferred (`'inf`), so the Wave-T12 open-dispatch rule applies under a catch-all and no unreachable-arm regression appears
- **`(map-merge r1 r2)`, both closed:**
  - **Rigid record `R`:** per key: only in `r1` keeps `r1`'s field; only in `r2` keeps `r2`'s; in both with `r2` required takes `r2`'s field (required); in both with `r2` optional joins both value types (effects included) and is required iff it is required in either input; mode rigid iff both rigid
  - **Literal record `L`:** same
- **`(map-merge r1 r2)`, otherwise:**
  - **Rigid record `R`:** closed inputs widen to `(map sym (join ...))`, open inputs to bare `map`
  - **Literal record `L`:** same

#### 4.4.1 `has` Narrowing

`(has r ':k)` on a local binder `r` narrows `:k` from optional to required in the true branch and records it as
absent (reading as `nil`) in the false branch, exactly like `(null x)` narrowing. The narrowing is dropped when `r`
is reassigned (`setq`) or, for a `!record`, when `r` is consumed by a call or `put` (ownership transfer); it is
never carried into a `lambda` body. Maps are persistent, so no other mutation can invalidate it.

### 4.5 Uniqueness and FBIP

- `(!record ...)` is recognized **before** `xa-type-is-unique-p` in `xa-norm-type-in`, `xa-gtyp-raw-eval`,
  `xa-norm-type-validate-core` and `xa-is-type-expr-loop`, so the record shape is parsed by the record parser and
  the ownership bit is recorded separately (base `"map"` for `xa-type-unique-base`). `xa-norm-type-validate-core`
  is at 149 LOC, so Phase B0 first splits it (moving the parameterized-application arms into a new
  `xa-norm-type-validate-app`) with no behaviour change, then adds the record arm to the new helper.
- Top level only, never on `lambda` or `bind` binders, exactly like `(!map K V)`.
- `put` on a `!record` lowers to `rt_fbip_map_put` (in place). `del` lowers to the persistent `rt_b_map_del` (no
  FBIP delete routine exists); its result is a **transferred** unique value, not a guaranteed fresh one (deleting
  an absent key returns the input itself), so the input binder is consumed and the result binder owns the value.
- A literal satisfies a `!record` parameter only if the freshness tests accept it. Both are extended from
  zero-argument maps to non-empty `map` literals, which allocate a fresh map just the same: the FBIP check in
  `src/xa_comp_o2_fbip.aln` and the uniqueness checker's producer test `xa-uq-fresh-prod-type`
  (`src/xa_comp_caps_check.aln`).

### 4.6 Representation, Guards and Lowering

**Mono code.** `xa-norm-type-in` maps `(record ...)` to `"rec:<canon>"`, `<canon>` being `format-sexp` of the
canonical type (alias-expanded fields, refined aliases reduced to their base by the desugar, lowercase, sorted,
`(struct X)` unwrapped, row variables erased to `&open`). `(? (record ...))` becomes `"opt:rec:<canon>"`; unions
carry `"rec:"` members. Mono-code sites that test for `"map"` call `xa-typ-map-like-p` (true for `"map"` and any
`"rec:"` code): `xa-norm-type-in` callers in `src/xa_comp_types.aln` (the base-type, `has` and container
classifiers), `src/xa_comp_types_apply.aln` (the base-type list), `src/xa_comp_types_join.aln` (the container kind
classifier and `mapp` predicate test), `src/xa_comp_types_chk.aln` (the lambda guard table), `src/xa_comp_o2.aln`
(the `map-len` kind test and the non-allocating base list) and `src/xa_air_lower_mod.aln` (the prim guard table
and the kind classifier of the closed-world call walk). The AIR kind of a record value is always `"map"`.

**Guard predicates.** Every function parameter and return guard of record type is a call to an object-local
predicate `__xa_recg_<h>` synthesized during module lowering by `xa-air-l-cmod-rec-pred-defs`, one per distinct
`"rec:"` code used by a function parameter, return or struct field of the unit. Lambda parameter and return
guards (`src/xa_comp_types_chk.aln`) instead inline `xa-rec-guard-ast` directly, like their `pvec` and ADT
guards, because they are built before `-O2` and module lowering and must not reference a definition that does
not exist yet. Every synthesized predicate is a pure definition (capability mask `0`, no effects), is excluded
from closed-world guard elision (its own parameter is `any` and must never be specialized away), and is never
exported. `<h>` is the 8-hex-digit FNV-1a-32 of
`<canon>`, computed by the pure Stage-0 helper `xa-rec-fnv32` (no runtime hash builtin, so cold bootstrap is
unaffected); a hash collision between two distinct canons in one unit gives the later canon (in sorted order) a
`_2` suffix, so names are content-derived, deterministic and unit-local (`def-`). The predicate body is
`xa-rec-guard-ast`:

```lisp
(and (__xa_b_mapp v)
     (__xa_b_map-has v ':host) (let ((__air_rv (__xa_b_map-get v ':host))) <guard str __air_rv>)
     (__xa_b_map-has v ':port) (let ((__air_rv (__xa_b_map-get v ':port))) <guard i64 __air_rv>)
     (__xa_b_map-has v ':tls)  (let ((__air_rv (__xa_b_map-get v ':tls)))  <guard (? bool) __air_rv>)
     (if (__xa_b_map-has v ':timeout)
         (let ((__air_rv (__xa_b_map-get v ':timeout))) <guard i64 __air_rv>)
         t)
     (__xa_b_fx= (__xa_b_map-len v)                                       ; closed records only
                 (__xa_b_fx+ 3 (if (__xa_b_map-has v ':timeout) 1 0))))
```

Field guards reuse `xa-air-l-cmod-struct-guard-expr` / `xa-air-l-cmod-prim-guard-expr`; a nested record field
calls its own predicate. A field whose type has no guard contributes only its presence test; container fields get
their shallow kind guard (zero O(N) scans). An open record checks only its declared keys. Cost: one predicate call
plus O(F) HAMT probes per guarded boundary, F the declared field count.

**AIR wiring.**

- **`xa-air-l-cmod-struct-guard-nonopt`:** `"rec:"` arm: `(__xa_recg_<h> var)`; composes with `opt:` / `(or ...)` and with `xa-air-l-cw-rewrap-body`
- **`xa-air-l-cmod-type-sym-name`:** returns `nil` for `"rec:"` (no separate scalar kind guard; the predicate tests `mapp` itself). Cost: the parameter no longer carries the scalar `map` kind fact into the body, so a later map operation keeps its own kind check (a small, measured perf cost; Section 8.3).
- **`xa-air-l-cmod-struct-ret-guard-nonopt`:** `"rec:<canon>"` maps to the descriptor `(rec "<canon>")`, carrying the **full canonical shape**; the predicate name is derived from it, and descriptor equality (for tail calls and closed-world proofs) compares the canonical strings, never the 32-bit hash
- **`xa-air-l-gk-head-p`, `xa-air-l-emit-one-retguard-nonopt`, `xa-air-l-emit-guard-test-br` (`src/xa_air_lower.aln`):** new `rec` head: call the predicate, branch, trap with `Runtime type error` or chain inside `(or ...)` / `(opt ...)`
- **lambda parameter and return guards (`src/xa_comp_types_chk.aln`):** inline `xa-rec-guard-ast` (no predicate reference)
- **imported external AIR signatures:** the return-guard descriptor of a function imported from another unit is treated as unknown (`'none`) unless the importer compares the full canonical guard semantics, so no cross-unit proof relies on a predicate defined elsewhere
- **`xa-air-l-cw-ret-desc-kind`:** `(rec ...)` proves kind `"map"` for a callee's result
- **`xa-air-l-cw-desc-kind`:** `(rec ...)` is `'none`: no parameter guard is ever proven redundant from a plain map kind
- **`xa-air-l-cmod-guard-ret-type`:** an **undeclared** return whose inferred type is a record (a literal record returned by an unannotated def) widens to `"map"`, exactly as inferred singleton symbols widen to `sym`, so mutual tail calls among unannotated functions keep the constant-space form
- **guard reserved names:** `__xa_b_map-has`, `__xa_b_map-get`, `__xa_b_map-len`, `__xa_b_fx+`, `__air_rv` and the `__xa_recg_` prefix

**Tail calls.** Self tail calls and tail calls to a callee with an equal `(rec "<canon>")` return descriptor stay
direct tail calls through the existing descriptor-equality path, so a record-returning accumulator loop runs in
O(1) stack. A tail call through `funcall` / `apply`, or to a callee with a different or unknown return descriptor,
keeps the post-call check and is not O(1); this is the documented struct/ADT behaviour, not a new caveat.

**Shared lengths.** A header length variable shared between parameters and record fields joins the Wave-T12
shared-length guard. A field reached through an optional key or a nullable record uses the nil-tolerant
`xa-vecn-len-pair-guard` (the check is skipped when any ancestor is absent or `nil`); return-side record fields go
through `xa-vecn-ret-len-guard`; `xa-vecn-cw-drop-types` treats a record parameter's field occurrences like the
parameter itself when closed-world elision drops guards.

**Mode independence.** All guards derive from annotations through `xa-norm-type-in`, not from the checker, so
they are emitted under `--no-typecheck` and are identical under `-O1`, `-O2`, GC64K, `--sandbox`, `--safe-jit`,
`--jit-aln`, x86-64 and AArch64. No runtime routine, template shard or tag is added; `make templates-check` stays
clean.

### 4.7 Interaction with Wave-T11 and Wave-T12 Features

- **Covariant `!e` in fields:** Effect variables in field types are bound by the enclosing header. Field positions are covariant (Section 4.3), so `!pure` callbacks flow where `!io` ones are expected while a `fn` field's own parameters stay negative for both claim walkers. Reading a callback out keeps its effect, so calling it charges the caller. Guards check only `functionp`.
- **Singleton symbol unions:** Field guard = the union guard. `(get r ':method)` on a rigid record is a declared closed union for the Wave-T12 `case` rules (like a non-generic struct field); on a literal record it is inferred (open dispatch).
- **Refined alias fields:** `xa-ref-param-head-p` recognizes `record` / `!record` (Section 4.2); record-valued aliases are expanded by the desugar before it reads fields. For a parameter `c`, a field predicate becomes `(requires <pred[p := (__xa_b_map-get c ':port)]>)`, each read guarded by `(__xa_b_map-has ...)` of every optional ancestor key (`(or (not (__xa_b_map-has c ':timeout)) <pred>)`); returns get the matching `ensures`. Refinements are binder contracts only: a record built, `put` or cast inside a body is not re-checked there; the next boundary (callee `requires`, own `ensures`, struct constructor) re-establishes the predicate. In `alien-verify` / `alien-lean`, a `put` to a refined field drops that field's refinement fact until a boundary contract re-proves it. A refined alias bound to an associated type is rejected (Section 3.3). Refinements nested inside containers keep the base type only.
- **Length-indexed fields:** Section 4.6 "Shared lengths".
- **`int` / `num`:** Field guards use `integerp` / `numberp` / `f64p` as parameters do; `alien-opt` propagates `int` / `num` taint through record field types and associated type bindings (Section 6.1).
- **`--strict-types`:** Fully annotated records are strict-clean; `any` fields are rejected; anonymous `&open` is allowed.
- **Struct seal:** `vec-set` on a record is a type error (a record is a map); `put` on a record is ordinary typed `put`.
- **Traits:** A record type, or an alias of one, is not an impl target this wave: `Impl error: a structural record type cannot be an impl target; wrap it in a struct`.

### 4.8 Diagnostics (exact text)

- **Malformed field:** `Type error: malformed record field (:host), expected (:key T) or (:key :opt T)`
- **Non-keyword key:** `Type error: record key must be a keyword symbol, got host`
- **Duplicate key:** `Type error: duplicate record key :host`
- **Unknown key:** `Type error: record has no key :prot (declared keys: :host, :port, :tls, :timeout)`
- **Wrong value type:** `Type error: record key :port expects i64, got str`
- **Missing required key:** `Type error: record is missing required key :port`
- **Extra key into a closed record:** `Type error: closed record does not accept key :x`
- **Optional where required:** `Type error: optional record key :timeout cannot satisfy required key :timeout`
- **Absent optional against an open actual:** `Type error: open record may hold key :timeout at another type`
- **Delete required key:** `Type error: cannot delete required record key :host`
- **Map into record:** `Type error: (map sym i64) does not prove the keys of (record (:host str))`
- **Unguarded cast:** `Type error: cannot cast an untyped value into (record ...) at a let binder; pass it through a typed function parameter`
- **Effect claim cast:** `Type error: cannot cast an untyped value into (record (:h (fn (str) i64 !pure))), whose fields make an effect claim`
- **Row label clash:** `Type error: row r already lacks key :host`
- **Misplaced `&open` / bad row:** `Type error: &open must end a record type` / `Type error: row variable r is not declared in the header of f` / `Type error: r cannot be both a row variable and a type`
- **Nesting depth:** `Type error: record type nests deeper than 16 levels`
- **Nested uniqueness:** `Type error: uniqueness annotation ! is only allowed at top level` (existing text)
- **Boundary failure:** `Runtime type error` (existing guard text)

## 5. Pipeline Placement

Live order of `xa-expand-macros-body` and `xa-expand-macros-seeded`, with this wave's additions:

1. Read (`parse-lisp`; no reader change: keywords, `&open`, `:where`, `:type`, `:opt` are ordinary symbols).
2. Module flattening (at its existing position; Section 2.8): N-ary impl heads, patterns, `:where` heads and
   associated type names are qualified like trait methods.
3. **`xa-ref-desugar`**: record field refinements become binder contracts (Section 4.7). It runs before Pass A,
   so refinement inside `(:type ...)` bindings is rejected by Pass A rather than re-attached.
4. **`xa-tr-pass-a`** (behind the `need` gate, which `xa-tr-ifm-needs-p` extends to `meta2` records): trait and
   impl validation through `xa_comp_traits_mp.aln` / `xa_comp_traits_at.aln`, keyword hardening, local overlap
   against own and seeded impls, associated type namespace checks.
5. **`xa-expand-type-aliases-lim`**: record types inside aliases expand like any type.
6. **`xa-mac-expand-top-loop`**: macro expansion.
7. **`xa-tr-pass-b`**: checked matching, `" ?want"`, header ambiguity check, projection normalization, synthetic
   rigid parameters, equality constraints, canonicalized instance keys.
8. Generic typechecker: `" rec:"` terms, literal inference, operation typing, row unification with lacks sets,
   `has` narrowing, the unguarded-cast rule.
9. Mono normalization: `"rec:<canon>"` codes and the `xa-typ-map-like-p` sites.
10. AIR lowering: record predicates and `(rec "<canon>")` descriptors for function parameters and returns;
    inline guards for lambdas.

Fast paths keep compile time flat for programs that use neither feature: Pass A/B keep their `need` gate;
`xa-rec-forms-use-p` (a bounded scan for `record` / `!record`) gates the record hooks the way `xa-ta-has-alias-p`
gates alias expansion; literal inference costs one key-shape test per non-empty `map` literal.

## 6. Toolchain Parity (14 Tools and Stage-0)

Every tool keeps its own reader-compatible implementation, as for Wave-T9C through Wave-T12. New logic goes into
one new shard per tool (Section 7.4); existing shards get thin dispatch arms. Every tool uses the shared
parameterized-impl predicate rule of Section 2.2.

### 6.1 Per-Tool Contract

- **`alien` (compiler):**
  - **Feature A (traits):** Sections 2 and 3.
  - **Feature B (records):** Section 4.
- **`alien-eval` (`tools/eval/`):**
  - **Feature A (traits):** The static audit pass (`xae-*`) resolves multi-parameter calls with the Section 2.6 rules (checked matching, `" ?want"` contexts including constructors, in-template constraint resolution, ambiguity check) and stamps each call with the selected `__xat_impl_*` name; runtime dispatch reads all argument-determined positions (`xae-trait-join-keys` over every trait parameter); module flattening in `xa_eval_modules.aln` follows Section 2.8.
  - **Feature B (records):** Guard code `"rec:<canon>"` in `xa_eval_types.aln`, applied at the same boundaries (parameters, returns, lambdas, struct fields) and nowhere else; literal inference, rigid/literal rules, the unguarded-cast rule and the R-list diagnostics in the static audit.
- **`alien-verify` (`tools/verify/`):**
  - **Feature A (traits):** The monomorphizing desugar (`xan-t9c-*`) uses tuple keys, the overlap rule and projection normalization, checks equality constraints before erasing projections, and verifies monomorphized instances. Every requested verification target (each named function, each trait template of a `--verify-native` unit, each proof job) is checked individually: a target that reaches zero checked instances makes `alien-verify` report `ok:false` and exit non-zero, even when other targets in the same file checked instances, so one checked template never masks another; a trait whose associated type binding uses an unmodelled type fails closed (`Unmodelled associated type binding`).
  - **Feature B (records):** Kind `(rec closed ((key req kind) ...))`, assumed validated only at parameters, returns and struct fields. `(get r ':k)` on a declared required key yields the field kind; an optional key yields `(? kind)` unless a `has` fact holds; `get-or` follows presence (`has` true: field kind; false: the default's kind); `put` checks the value kind and drops refinement facts of the written field. Fails closed (`Unmodelled record operation`) on dynamic keys, reads of undeclared keys on open records, records nested inside containers, and Wave-T12 features nested inside a record field (singleton unions, length variables, refined fields) beyond the direct-field boundary of Section 4.7.
- **`alien-lean` (`tools/lean/`):**
  - **Feature A (traits):** Monomorphized instances only (`xal-t9c-*` generalized like verify); empty instance sets and unmodelled bindings fail closed as in verify.
  - **Feature B (records):** Prelude additions in `xa_lean_prelude.aln`: `aMapHasB : AVal -> AVal -> Bool` (boolean presence over the association list with `aKeyEq`), `aMapNoDup : AVal -> Bool` (no two entries with `aKeyEq` keys), and `aMapLenN : AVal -> Nat`. Predicate per record type: `aIsRec_<h> v := aIsMap v && aMapNoDup v && <for each required key: aMapHasB v k && g (aMapGet v k)> && <for each optional key: (! aMapHasB v k || g (aMapGet v k))> && <closed: aMapLenN v == nReq + count of present optional keys>`, so an absent optional key is modelled as absent and the exactness conjunct is a `Nat` equality, never a vacuous fixed length. `get-or` evaluates all three arguments once, left to right, like Alien's call-by-value `map-get-or` (`src/xa_stdlib_embed.aln`), and propagates an error from any of them even when the key is present: `let m' := m; let k' := k; let d' := d; match m', k', d' with | AVal.err e, _, _ => AVal.err e | _, AVal.err e, _ => AVal.err e | _, _, AVal.err e => AVal.err e | _, _, _ => if aMapHasB m' k' then aMapGet m' k' else d'`, so a trapping default is never discarded. Fixture: a present key with a trapping default must model the trap. Same fail-closed set as verify. Negative fixtures (`bench/verify/` Lean files): a forged map missing a required key, a map with an extra key against a closed record, and a duplicate-key association list must each fail their predicate; they are registered in the explicit proof-job list of `bench/verify/run_verify.aln` as expected-failure jobs, so a fixture that starts passing fails `make verify`. Live Lean 4.36.0, `0 sorry`, `0 sorryAx`.
- **`alien-opt` (`tools/opt/`):**
  - **Feature A (traits):** `xao-fn-hdr-valid-p` accepts `:where` tails and N-ary constraints; trait and impl forms pass through untouched.
  - **Feature B (records):** `record` / `!record` in `xao-type-expr-app-step` and `xao-reserved-type-alias-name-p`; `int` / `num` taint propagates through record field types and associated type bindings. No existing law is assumed sound for records without a check. One new law, `(get (map 'k1 v1 ... 'kn vn) 'ki) -> vi`, fires only when every key is a distinct quoted literal, `get` and `map` are unshadowed, and every discarded value `vj` (j != i) is pure and total by `xao-pure-expr-p` plus the opt totality check; it is verified by `xa_opt_laws_verify.aln` with counterexample fixtures for duplicate keys, non-literal keys and an impure discarded value. The law matches the resolved builtins as well as the surface forms (`make-map` / `map-put` chains and `map` literals, `get` / `map-get`), requires the literal keys to be distinct as runtime symbols after case folding, and is deferred in both certifying paths, the `require-lean-cert` mode of `xao-optimize-program-guarded-*` and `alien-verify --equiv-orig` equivalence checking, until `tools/opt/xa_opt_lean.aln` models `get` and `map`; no totality helper exists today, so `xao-total-expr-p` is added beside `xao-pure-expr-p`.
- **`alien-render` (10 targets):**
  - **Feature A (traits):** Section 6.2.
  - **Feature B (records):** Section 6.3.
- **`alien-fmt` (`tools/fmt/`):**
  - **Feature A (traits):** `:where` constraints stay on the header line when they fit, else one per line under the first; `(:type ...)` entries print before methods; `xa_fmt_fold.aln` never folds or discovers macros out of N-ary, parameterized or `:type`-carrying forms.
  - **Feature B (records):** `(record ...)` on one line when it fits, else one field per line, `&open r` last. Idempotent, `--check` clean.
- **`alien-link`:**
  - **Feature A (traits):** Section 3.5: exact head matching, `meta2` validation, member collisions including associated types, manifest-wide overlap.
  - **Feature B (records):** Canonical record types in signature lines, validated by the existing `xal-xif-valid-stub-ar-p` path (no linker type-list change); record-using interfaces carry the feature marker and bumped `xal-sig-scanner-ver` (Section 3.5).
- **`alien-air-eval`:**
  - **Feature A (traits):** No change.
  - **Feature B (records):** Executes the predicate calls behind `(rec ...)` descriptors; parity test added.
- **`alien-fuzz`:**
  - **Feature A (traits):** Generator family `t15a`: random multi-parameter traits, concrete and anchored parameterized impls, differential across `-O1`, `-O2`, GC64K, AArch64 and `alien-eval`.
  - **Feature B (records):** Family `t15b`: closed/open records, literal and checked construction, every Section 4.4 operation, `--no-typecheck` guard-failure parity.
- **`alien-ir-verify`:**
  - **Feature A (traits):** No change.
  - **Feature B (records):** Verifies the AIR of predicates and guard branches (no new opcode).
- **`alien-test` / `alien-runner` / `xa_run_tests.aln` / self-test:**
  - **Feature A (traits):** Module lists (Section 7.2), Phase 0 size lint with the N-ary `xat-sl-impl-hdr`, regress cases (Section 8).
  - **Feature B (records):** Same.
- **`alien-run`:**
  - **Feature A (traits):** Compiler only.
  - **Feature B (records):** Compiler only.

Wave-T18D update: the refined-record-field and open-record (`&open`) fail-closed rows above for `alien-verify` and `alien-lean` are lifted on declared keys: refined record fields are proved at every boundary (`aIsRecRef_<h>` in Lean), and open records support `get`, `get-or`, `has`, `put` and optional-key `del` without a key-count conjunct. `map-keys`, `map-vals`, `len`, dynamic keys, undeclared keys and refined records nested inside other types remain fail-closed (see [Verification & Security](../../verification-and-security.md#1-contracts--inline-refinements)).

**R-list** (record diagnostics every tool with a static checker must produce, so regress cases can list `eval`):
malformed field, non-keyword key, duplicate key, unknown key on a rigid closed record with a literal key, wrong
literal value type on `put` or in a checked literal, missing required key in a checked literal, delete of a
required key, unguarded cast at a `let` binder.

### 6.2 Render Mapping: Traits

Each target follows its existing single-parameter trait pattern, generalized to N parameters.

- **`(trait (Convert a b) (convert ((x a)) -> b))`:**
  - **Python:** `class Convert(Protocol[A, B])`
  - **JS:** frozen impl objects with `@template A, B`
  - **TypeScript:** `interface Convert<A, B> { convert(x: A): B }`
  - **Rust:** `pub trait Convert<B> { fn convert(x: Self) -> B; }` (first parameter is `Self`)
  - **Go:** `type Convert[A any, B any] interface { Convert(x A) B }`
  - **Erlang:** `-callback convert(A) -> B.` plus `% trait Convert(A, B)`
  - **C++20:** `template <typename A, typename B> struct Convert;` (primary template, specialized per impl)
  - **Swift:** `protocol Convert { associatedtype A; associatedtype B; static func convert(_ x: A) -> B }` (implemented by witness structs)
  - **Kotlin:** `interface Convert<A, B> { fun convert(x: A): B }`
  - **compact:** verbatim
- **`(impl (Convert i64 str) ...)`:**
  - **Python:** `class Convert_i64_str(Convert[int, str])`
  - **JS:** `Convert_i64_str` frozen object
  - **TypeScript:** `export const Convert_i64_str: Convert<bigint, string>`
  - **Rust:** `impl Convert<String> for i64`
  - **Go:** `type convertI64Str struct{}` with method
  - **Erlang:** `convert_i64_str/1`
  - **C++20:** `template <> struct Convert<int64_t, std::string> { static std::string convert(int64_t x); };`
  - **Swift:** `enum Convert_i64_str: Convert { typealias A = Int64; typealias B = String; ... }` (witness namespace, since Swift cannot conform one type twice)
  - **Kotlin:** `object ConvertI64Str : Convert<Long, String>`
  - **compact:** verbatim
- **return-only call `(convert x)` resolving `b = str`:**
  - **Python:** `Convert_i64_str.convert(x)`
  - **JS:** same
  - **TypeScript:** same
  - **Rust:** `<i64 as Convert<String>>::convert(x)`
  - **Go:** `convertI64Str{}.Convert(x)`
  - **Erlang:** `convert_i64_str(X)`
  - **C++20:** `Convert<int64_t, std::string>::convert(x)` (explicit helper dispatch; no overload on return type)
  - **Swift:** `Convert_i64_str.convert(x)`
  - **Kotlin:** `ConvertI64Str.convert(x)`
  - **compact:** verbatim
- **`(impl ((a Show) (b Show)) (Convert (pair a b) str) ...)`:**
  - **Python:** `class Convert_pair_str[A: Show, B: Show]`
  - **JS:** `@template` frozen factory
  - **TypeScript:** generic factory returning `Convert<[A, B], string>`
  - **Rust:** `impl<A: Show + Clone, B: Show + Clone> Convert<String> for (A, B)`
  - **Go:** explicitly instantiated generic impl struct
  - **Erlang:** guard dispatch plus `% requires:` notes
  - **C++20:** partial specialization `template <typename A, typename B> requires Show<A> && Show<B> struct Convert<std::pair<A, B>, std::string>`
  - **Swift:** generic witness struct `ConvertPairStr<A: Show, B: Show>`
  - **Kotlin:** generic object factory
  - **compact:** verbatim
- **`:where (Convert a b)`:**
  - **Python:** dictionary parameter typed `Convert[A, B]`
  - **JS:** dictionary parameter in JSDoc
  - **TypeScript:** `<A, B>(conv: Convert<A, B>, ...)`
  - **Rust:** `where A: Convert<B>`
  - **Go:** `[A any, B any, C Convert[A, B]]`
  - **Erlang:** `% where Convert(A, B)`
  - **C++20:** `requires requires(A x) { Convert<A, B>::convert(x); }`
  - **Swift:** witness parameter `w: W` with `W: Convert, W.A == A, W.B == B`
  - **Kotlin:** dictionary parameter `conv: Convert<A, B>`
  - **compact:** verbatim
- **`(:type Elem)`:**
  - **Python:** extra trailing type parameter
  - **JS:** `@template Elem`
  - **TypeScript:** extra trailing type parameter
  - **Rust:** `type Elem;`
  - **Go:** extra type parameter
  - **Erlang:** `% type Elem`
  - **C++20:** `using Elem = ...;` member of the specialization
  - **Swift:** `associatedtype Elem`
  - **Kotlin:** extra type parameter
  - **compact:** verbatim
- **`(Elem c)`:**
  - **Python:** normalized type, or synthetic `ElemC` at generic sites
  - **JS:** same in JSDoc
  - **TypeScript:** normalized type or synthetic `ElemC`
  - **Rust:** `<C as Seq>::Elem`
  - **Go:** normalized type or synthetic `ElemC`
  - **Erlang:** `term()` plus `% (Elem C)`
  - **C++20:** `typename Seq<C>::Elem`
  - **Swift:** `W.Elem`
  - **Kotlin:** normalized type or synthetic `ElemC`
  - **compact:** verbatim

**Return-only resolution in views.** Python, JS, TypeScript, Rust, Erlang and Kotlin name the selected impl at
each call (`Convert_i64_str.convert(x)`, `<i64 as Convert<String>>::convert(x)`), using the impl Pass B chose,
which `alien-render` reads from its own Section 2.6 resolution. Go, Swift and C++20 cannot overload on the result
type, so the view selects the witness from the expected type (`convertI64Str{}`, `Convert_i64_str`,
`Convert<int64_t, std::string>::convert`). When a view cannot name the witness (the resolution needs a type the
view erased), `alien-render` reports `render: return-only call to convert needs an explicit witness in <target>`
instead of emitting code that picks the wrong impl. Fixture: one input converted by two impls to two result types
(`(convert 42)` as `str` and as `f64`), compiled and run in every view whose toolchain is present; both results
must match the Alien run.

### 6.3 Render Mapping: Records

Every view keeps today's value-level map rendering; only type spellings change, consistent with each view's
existing map type (Go and Rust maps hold the view's universal value type because keys and values are
heterogeneous). Helper aliases are emitted only where used.

- **closed `(record (:host str) (:port i64))`:**
  - **Python:** `Annotated[dict[_AlSym, Any], "record :host str, :port i64"]`
  - **JS:** `Map<symbol, *>`
  - **TypeScript:** `AlRecord<{ ":host": string; ":port": bigint }>` with `type AlRecord<T> = ReadonlyMap<symbol, T[keyof T]>`
  - **Rust:** `HashMap<Val, Val> /* record {:host: String, :port: i64} */`
  - **Go:** `map[any]any /* record {:host string; :port int64} */`
  - **Erlang:** `#{':host' := string(), ':port' := integer()}`
  - **C++20:** `AlMap /* record {:host: std::string, :port: int64_t} */`
  - **Swift:** `[AnyHashable: Any] /* record ... */`
  - **Kotlin:** `Map<Any, Any?> /* record ... */`
  - **compact:** verbatim
- **`(:timeout :opt i64)`:**
  - **Python:** `":timeout"?: int` in the annotation text
  - **JS:** omitted
  - **TypeScript:** `":timeout"?: bigint | null` (accessor returns `bigint | null`)
  - **Rust:** `/* :timeout?: i64 */`
  - **Go:** `/* :timeout?: int64 */`
  - **Erlang:** `':timeout' => integer()`
  - **C++20:** `/* :timeout?: int64_t */`
  - **Swift:** `/* :timeout?: Int64 */`
  - **Kotlin:** `/* :timeout?: Long */`
  - **compact:** verbatim
- **open `&open` / `&open r`:**
  - **Python:** `Annotated[dict[Any, Any], "record ... open"]`
  - **JS:** omitted
  - **TypeScript:** `ReadonlyMap<unknown, unknown>` with typed accessors
  - **Rust:** `HashMap<Val, Val> /* open */`
  - **Go:** `map[any]any /* open */`
  - **Erlang:** `_ => term()` association
  - **C++20:** `AlMap /* open */`
  - **Swift:** `/* open */`
  - **Kotlin:** `/* open */`
  - **compact:** verbatim
- **`(!record ...)`:**
  - **Python:** as `record` plus `@unique` note
  - **JS:** as `record`
  - **TypeScript:** as `record` plus `/** @unique */`
  - **Rust:** owned `HashMap` (move)
  - **Go:** as `record`
  - **Erlang:** as `record`
  - **C++20:** as `record`
  - **Swift:** `inout` note
  - **Kotlin:** as `record`
  - **compact:** verbatim

**Erasure collisions.** Several targets erase information a trait or record declaration relies on (Go and
Kotlin erase type arguments, TypeScript erases interface identity, Rust has one `impl Trait<B> for A` per pair).
`alien-render` checks declarations after erasure, not only call sites: two impls, witness types or helper
functions that would get the same target name or the same erased signature are reported
(`render: impls Convert (i64 str) and Convert (i64 f64) collide after erasure in go`) unless the view
disambiguates them by name, as the witness naming of Section 6.2 does.

**TypeScript record reads.** `ReadonlyMap.get` returns a union (or `unknown`) in TypeScript, so the TS view emits a
typed accessor per record type used, `function cfgGetHost(r: AlRecord<{...}>): string`, and renders
`(get c ':host)` through it. Representation rules:

- A closed record is `AlRecord<{...}>` over `ReadonlyMap<symbol, ...>`, since all its keys are keywords.
- An open record is `ReadonlyMap<unknown, unknown>` plus its typed accessors, because its extra keys may be
  numbers, strings or symbols.
- Alien `nil` is TS `null` everywhere, so the accessor of an optional key returns `T | null`: `null` when the key
  is absent (never `undefined`) and `null` when it is present with `nil`.
- `get-or` stays presence-based: `m.has(k) ? m.get(k) : def`, so a present `nil` returns `null`, not the
  default.

Where `tsc` is installed, the render self-test type-checks the TS output (`tsc --noEmit --strict`) and executes it
with `node`, reporting `[SKIP]` otherwise. The fixture covers an open record with a numeric extra key, an absent
optional key (`null`), a present `nil` (`null`), and `get-or` on both.

### 6.4 Stage-0 (`tools/bootstrap/stage0_vm.c`)

Compiler modules may not use traits or records, so Stage-0 needs reader and evaluation compatibility only:

1. `s0_validate_trait_decl`: accept N >= 1 header parameters; accept the multi-supertrait spec
   `:super ((S1 ...) (S2 ...))` and N-ary supertrait entries; validate `(:type ...)` entries (item 4).
2. `s0_eval_impl_decl`: the Section 2.2 parameterized rule; every element after the trait name is a target type;
   validate `(:type ...)` entries (item 4); mangle N = 1 exactly as today and, for N >= 2, encode **every** component (the trait name, each tuple member and
   the method name) injectively, with no lossy folding: lowercase the bytes, keep `[a-z0-9]`, write every other byte
   as `_` plus two hex digits (`-` is `_2d`, `_` is `_5f`), and prefix the escaped text with its length and `x`
   (`m-fast` is `8xm_2dfast`, `m_fast` is `8xm_5ffast`); components are joined by `__`. Before installing a helper,
   Stage-0 checks that its name is not already owned by a different `(trait, tuple, method)`, so two methods of one
   impl can never overwrite each other. Fixture: one impl defining both `m-fast` and `m_fast`, each returning a
   different value.
3. `s0_impl_emit_dispatcher`: for N >= 2, dispatch on every argument-determined position; a
   method with a return-only trait parameter gets no bare-name forwarder. A forwarder is emitted only when the
   runtime tests of all its impl targets are pairwise disjoint (`s0_impl_type_test`): impls for both `int` and
   `i64`, or `num` beside either, share a test, so no forwarder is emitted and calls go through lowered names.
   Forwarders are synthesized after every impl of the program is collected; in the REPL-style incremental mode,
   where impls can arrive later, a forwarder is withdrawn (its name unbound again) as soon as a later impl makes
   the tag tests ambiguous.
4. `(:type ...)` entries are validated, not skipped: a trait entry must be `(:type Name Bound ...)` with symbol
   name and bounds, an impl entry `(:type Name T)` with exactly one type; anything else is rejected.
5. The Stage-0 mangling contract (component folding by `s0_impl_name_part`, `__` between tuple positions) is frozen
   by a Stage-0 test that compares names for an N = 1 impl, an N = 2 impl and a parameterized impl.
6. `s0_validate_tparams`: stop at `:where` (reject it when nothing follows) and accept the constraint tail.
7. Records: annotations are ignored by Stage-0 evaluation; `(record ...)` / `(!record ...)` are accepted wherever
   an annotation is read.

Two Stage-0 tests: `tests/stage0_t15_parse.aln` (parser and validation only: every Section 2, 3 and 4 example
form is accepted, every malformed form rejected) and `tests/stage0_t15_exec.aln` (executable subset: argument-
determined calls through forwarders, return-only `convert` called through its lowered `__xat_impl_*` name, map
literals and record annotations).

## 7. Module and Zero-Ratchet Implementation Plan

### 7.1 New Stage-0 Compiler Modules

All four are pure vanilla Stage-0 (`def`, `let`/`let*`, `->>`, `cond`, zero non-tail direct self-recursion, `xa-`
prefix, no sibling collisions), carry a banner plus a 1 to 2 line `;;` docblock on every definition, stay under
3,000 LOC (planned 1,800) with every function under 150 LOC (target 80), and add zero ratchet entries.

- **`src/xa_comp_traits_mp.aln`:**
  - **Prefix:** `xa-trmp-`
  - **Responsibility:** Trait record accessors, parameter validation, keyword hardening, determinacy records, supertrait index maps and closure, tuple keys, linear anchored patterns, overlap, shared parameterized-impl predicate, `:where` parsing, header ambiguity check, checked matcher, `" ?want"` helpers (including constructor propagation), in-template constraint resolution, shared budget and visited set, tuple naming contract, `meta2` emission and seeding order.
  - **Planned functions (non-exhaustive):** `xa-trmp-trec-tps`, `xa-trmp-chk-tparams`, `xa-trmp-kw-reject`, `xa-trmp-method-dets`, `xa-trmp-super-entry`, `xa-trmp-super-close`, `xa-trmp-tuple-ident`, `xa-trmp-parse-pattern`, `xa-trmp-chk-linear`, `xa-trmp-chk-anchor`, `xa-trmp-overlap-p`, `xa-trmp-chk-overlap`, `xa-trmp-pimpl-form-p`, `xa-trmp-split-where`, `xa-trmp-impl-targets`, `xa-trmp-trait-members`, `xa-trmp-chk-hdr-determined`, `xa-trmp-match`, `xa-trmp-want-get`, `xa-trmp-want-put`, `xa-trmp-want-ctor`, `xa-trmp-want-clear`, `xa-trmp-scope-resolve`, `xa-trmp-budget`, `xa-trmp-visit`, `xa-trmp-resolve`, `xa-trmp-match-pimpl`, `xa-trmp-impl-name`, `xa-trmp-bimpl-name`, `xa-trmp-meta2-trait`, `xa-trmp-meta2-impl`, `xa-trmp-seed-meta2`
  - **Budget:** 1,800
- **`src/xa_comp_traits_at.aln`:**
  - **Prefix:** `xa-trat-`
  - **Responsibility:** Associated types: declarations and bounds, member namespace checks, binding validation (no `!`, no undeclared variables, no refined alias), projection recognition, normalization under the shared budget, synthetic rigid parameters, entailment, equality constraints.
  - **Planned functions (non-exhaustive):** `xa-trat-parse-decl`, `xa-trat-chk-namespace`, `xa-trat-parse-binding`, `xa-trat-chk-binding-shape`, `xa-trat-chk-bindings`, `xa-trat-proj-p`, `xa-trat-normalize`, `xa-trat-normalize-deep`, `xa-trat-skolem-name`, `xa-trat-skolemize`, `xa-trat-chk-entail`, `xa-trat-eq-constraint`, `xa-trat-chk-eq`
  - **Budget:** 1,100
- **`src/xa_comp_rec.aln`:**
  - **Prefix:** `xa-rec-`
  - **Responsibility:** Records, front half: surface parsing, depth limit, canonical form, `"rec:<canon>"` codes, `xa-typ-map-like-p`, FNV-1a naming, predicate synthesis and guard AST, refinement desugar of fields, shared-length occurrences, surface-walker helpers, fast-path scan.
  - **Planned functions (non-exhaustive):** `xa-rec-type-p`, `xa-rec-parse`, `xa-rec-chk-field`, `xa-rec-chk-depth`, `xa-rec-canon`, `xa-rec-code`, `xa-rec-code-fields`, `xa-typ-map-like-p`, `xa-rec-fnv32`, `xa-rec-pred-name`, `xa-rec-pred-defs`, `xa-rec-guard-ast`, `xa-rec-field-guard`, `xa-rec-exact-guard`, `xa-rec-refine-params`, `xa-rec-refine-ret`, `xa-rec-len-occurrences`, `xa-rec-raw-field-types`, `xa-rec-forms-use-p`
  - **Budget:** 1,500
- **`src/xa_comp_rec_ty.aln`:**
  - **Prefix:** `xa-gtrec-`
  - **Responsibility:** Records, checker half: term construction and shape strings, unify with rows and lacks sets, joins, map widening, literal inference and checking, operation typing including merge, `has` narrowing and invalidation, unguarded-cast and effect-claim checks, diagnostics formatting.
  - **Planned functions (non-exhaustive):** `xa-gtrec-raw`, `xa-gtrec-mk`, `xa-gtrec-shape`, `xa-gtrec-unify`, `xa-gtrec-unify-fields`, `xa-gtrec-unify-row`, `xa-gtrec-lacks`, `xa-gtrec-bind-row`, `xa-gtrec-join`, `xa-gtrec-to-map`, `xa-gtrec-lit-p`, `xa-gtrec-infer-lit`, `xa-gtrec-check-lit`, `xa-gtrec-get`, `xa-gtrec-get-or`, `xa-gtrec-put`, `xa-gtrec-del`, `xa-gtrec-keys`, `xa-gtrec-merge`, `xa-gtrec-narrow-has`, `xa-gtrec-chk-cast`, `xa-gtrec-show`
  - **Budget:** 1,800

### 7.2 `COMPILER_MODULES` Insertion (All Six Lists, Identical Order)

```text
... comp_traits comp_traits_mono comp_traits_prepass comp_traits_mp comp_traits_at comp_types ...
... comp_sym comp_vecn comp_refine comp_rec comp_rec_ty comp_mod ...
```

- **1:**
  - **List:** `COMPILER_MODULES := $(addprefix src/xa_,...)` (single line)
  - **File:** `Makefile`
- **2:**
  - **List:** `xat-compiler-modules`
  - **File:** `tools/self_test/xa_st_core.aln`
- **3:**
  - **List:** `xac-compiler-modules`
  - **File:** `tools/xa_cli.aln`
- **4:**
  - **List:** `xrt-compiler-modules`
  - **File:** `tools/xa_run_tests.aln`
- **5:**
  - **List:** module list
  - **File:** `tests/air/run_air_m5b_selftest.aln`
- **6:**
  - **List:** module list
  - **File:** `tests/alien_s/run_alien_s_num_selftest.aln`

Phase 0 (`xat-phase0-modlist-sync`) checks exact ordered parity. Result: 163 entries (143 core + 20 ACR). Then
`make -B assemble`, `make templates-check` (expected clean), Stage-2 == Stage-3.

### 7.3 Every Modified Existing File

LOC and headroom (to the 3,000 cap) on the checked commit. Sites are named by function.

- **`src/xa_comp_traits.aln` (1,870, 1,130):**
  - **Functions edited:** `xa-tr-add-trait`, `xa-tr-parse-method`, `xa-tr-super-name(s)`, `xa-tr-lower-impl`, `xa-tr-lower-pimpl`, `xa-tr-pimpl-form-p` (now delegates), `xa-tr-impl-meta`, `xa-tr-trait-meta`, `xa-tr-metas-loop`, `xa-tr-seed-loop`, `xa-tr-ifm-needs-p`, accessor migration
  - **Est. delta:** +140
- **`src/xa_comp_traits_mono.aln` (2,574, 426):**
  - **Functions edited:** `xa-tr-rw-method`, `xa-tr-rw-bmethod`, `xa-tr-rw-generic`, `xa-tr-rw-call`, `xa-tr-rw-args`, `xa-tr-rw-bnds`, `xa-tr-rw-sig-body`, `xa-tr-hdr-cparams`, `xa-tr-add-sig`, `xa-tr-make-spec`, `xa-tr-make-chk`, `xa-tr-subst-env` / `xa-tr-inst-ty` callers, `xa-tr-macro-hit`
  - **Est. delta:** +180 (any overflow moves logic into `xa_comp_traits_mp.aln`, never into the ratchet)
- **`src/xa_comp_traits_prepass.aln` (2,260, 740):**
  - **Functions edited:** `xa-raw-type-has-param-loop`, `xa-scan-pre-has-typed-p`
  - **Est. delta:** +20
- **`src/xa_comp_mac.aln` (2,403, 597):**
  - **Functions edited:** `xa-builtin-type-name-p`, `xa-norm-type-in`, `xa-type-unique-base`, `xa-parse-fn-tparams-loop`, `xa-is-type-expr-loop`, `xa-typ-compat-core-p`, split of `xa-norm-type-validate-core` into `-core` + new `xa-norm-type-validate-app`
  - **Est. delta:** +60
- **`src/xa_comp_mac_struct.aln` (1,423, 1,577):**
  - **Functions edited:** return-spec reader (`xa-ret-pred-head-sym-p` / `xa-ret-user-type-head-p` callers)
  - **Est. delta:** +5
- **`src/xa_comp_mac_module.aln` (2,388, 612):**
  - **Functions edited:** `xa-mod-rw-cimpl-form`, `xa-mod-rw-pimpl-form`, `xa-mod-rw-trait-methods`, `xa-mod-rw-impl-methods`, `xa-mod-rw-hdr-tcon`, Pass 1 export checks
  - **Est. delta:** +60
- **`src/xa_comp_mod_iface.aln` (1,899, 1,101):**
  - **Functions edited:** `xa-trm-hdr-bare`, `xa-trm-impl-constrained-p`, `xa-trm-impl-head`, `xa-trm-trait-members`, `xa-trm-super-names`, `xa-trm-form-triggers`, `xa-xif-hdr-tpset`, `xa-xif-sig-line`, `xa-xif-raw-has-param-p`
  - **Est. delta:** +60
- **`src/xa_comp_mod_xao.aln` (1,681, 1,319):**
  - **Functions edited:** `xa-xao-chk-ifitems`
  - **Est. delta:** +6
- **`src/xa_comp_modscope.aln` (868, 2,132):**
  - **Functions edited:** `xa-mod-trait-forms`
  - **Est. delta:** +10
- **`src/xa_comp_caps.aln` (2,535, 465):**
  - **Functions edited:** `xa-fncap-rawt-calls-eff-p`
  - **Est. delta:** +8
- **`src/xa_comp_effclaim.aln` (119, 2,881):**
  - **Functions edited:** `xa-gtyp-any-claim-push` key-paired record arm (WS B2)
  - **Est. delta:** +15
- **`src/xa_comp_caps_check.aln` (2,253, 747):**
  - **Functions edited:** `xa-uq-fresh-prod-type` accepts non-empty `map` literals (WS B1)
  - **Est. delta:** +4
- **`src/xa_comp_types.aln` (2,552, 448):**
  - **Functions edited:** `xa-gtyp-raw-eval`, `xa-gtyp-raw-cont`, `xa-gtyp-fmt-eval-n`, map-like sites
  - **Est. delta:** +30
- **`src/xa_comp_types_unify.aln` (2,347, 653):**
  - **Functions edited:** `xa-gtyp-unify-loop-n` dispatch arm; variance table arm
  - **Est. delta:** +10
- **`src/xa_comp_types_join.aln` (2,448, 552):**
  - **Functions edited:** `xa-gtyp-join-eval` arm; `mapp` narrowing; `has` narrowing hook; map-like sites
  - **Est. delta:** +20
- **`src/xa_comp_types_bipoly.aln` (2,526, 474):**
  - **Functions edited:** `xa-gtyp-eval-bi-poly` hook
  - **Est. delta:** +10
- **`src/xa_comp_types_apply.aln` (1,173, 1,827):**
  - **Functions edited:** map-like site
  - **Est. delta:** +2
- **`src/xa_comp_types_chk.aln` (2,131, 869):**
  - **Functions edited:** lambda parameter and return guard table; typed-binder cast hook
  - **Est. delta:** +15
- **`src/xa_comp_refine.aln` (931, 2,069):**
  - **Functions edited:** `xa-ref-param-head-p`; record field predicate desugar via `xa-rec-refine-*`
  - **Est. delta:** +25
- **`src/xa_comp_vecn.aln` (724, 2,276):**
  - **Functions edited:** `xa-vecn-len-pair-guard` callers, `xa-vecn-ret-len-guard`, `xa-vecn-cw-drop-types`
  - **Est. delta:** +25
- **`src/xa_comp_o2.aln` (2,606, 394):**
  - **Functions edited:** map-like sites
  - **Est. delta:** +2
- **`src/xa_comp_o2_fbip.aln` (1,820, 1,180):**
  - **Functions edited:** `map` literal freshness
  - **Est. delta:** +4
- **`src/xa_air_lower_mod.aln` (2,676, 324):**
  - **Functions edited:** `xa-air-l-cmod-struct-guard-nonopt`, `xa-air-l-cmod-struct-ret-guard-nonopt`, `xa-air-l-cmod-type-sym-name`, `xa-air-l-cmod-guard-ret-type`, `xa-air-l-cmod-guard-reserved-names`, `xa-air-l-cw-desc-kind`, `xa-air-l-cw-ret-desc-kind`, predicate-def hook, map-like sites
  - **Est. delta:** +30
- **`src/xa_air_lower.aln` (2,695, 305):**
  - **Functions edited:** `xa-air-l-gk-head-p`, `xa-air-l-emit-one-retguard-nonopt`, `xa-air-l-emit-guard-test-br`, new `xa-air-l-gk-rec-p` / `xa-air-l-emit-rec-retguard`
  - **Est. delta:** +40
- **`tools/bootstrap/stage0_vm.c`:**
  - **Functions edited:** `s0_validate_trait_decl`, `s0_eval_impl_decl`, `s0_impl_emit_dispatcher`, `s0_validate_tparams`
  - **Est. delta:** +150 (C, not under the `.aln` caps)
- **Six module lists (Section 7.2):**
  - **Functions edited:** list entries
  - **Est. delta:** +4 each

### 7.4 Tool Shards, Build Lists and Edited Tool Files

- **`alien-eval`:**
  - **New shard(s):** `tools/eval/xa_eval_t15.aln`, `tools/eval/xa_eval_t15_tests.aln`
  - **Build list insertion:** `EVAL_MODULES`: after `xa_eval_t12.aln`, tests after `xa_eval_t12_tests.aln`
  - **Edited files (LOC):** `xa_eval_traits.aln` (2,478), `xa_eval_types.aln` (2,108), `xa_eval_modules.aln` (1,906), `xa_eval_tests_b.aln` (2,029, `RecordT` rename)
- **`alien-verify`:**
  - **New shard(s):** `tools/verify/xa_verify_t15.aln`, `tools/verify/xa_verify_t15_selftest.aln`
  - **Build list insertion:** `VERIFY_MODULES`: after `t12.aln`, selftest after `t12_selftest.aln`
  - **Edited files (LOC):** `xa_verify_traits.aln` (2,540), `xa_verify_vc_eval.aln` (2,697: one dispatch arm only)
- **`alien-lean`:**
  - **New shard(s):** `tools/lean/xa_lean_t15.aln`, `tools/lean/xa_lean_t15_pass.aln`, `tools/lean/xa_lean_selftest_t15.aln`
  - **Build list insertion:** `LEAN_MODULES`: after `t12_pass.aln`, selftest after `selftest_t12.aln`
  - **Edited files (LOC):** `xa_lean_prelude.aln` (2,596: the three new prelude defs, about 20 lines), `xa_lean_values.aln` (2,483), `xa_lean_traits.aln` (2,433), `xa_lean_modules.aln` (2,419)
- **`alien-opt`:**
  - **New shard(s):** `tools/opt/xa_opt_selftest_t15.aln`
  - **Build list insertion:** `OPT_MODULES`: after `selftest_t12.aln`
  - **Edited files (LOC):** `xa_opt_core.aln` (1,196), `xa_opt_pure.aln` (2,369), `xa_opt_rewrite.aln` (1,755), `xa_opt_laws_verify.aln` (1,877)
- **`alien-render`:**
  - **New shard(s):** `tools/render/xa_render_t15.aln`, `tools/render/xa_render_selftest_t15.aln`
  - **Build list insertion:** `RENDER_MODULES`: after `t12.aln`; selftest after `selftest_types.aln`
  - **Edited files (LOC):** one arm per target type printer and `*_forms.aln`; `xa_render_core_traits.aln` (1,435), `xa_render_core_types.aln` (2,654: arm only)
- **`alien-fmt`:**
  - **New shard(s):** `tools/fmt/xa_fmt_t15.aln`
  - **Build list insertion:** `FMT_MODULES`: after `discover.aln`
  - **Edited files (LOC):** `xa_fmt_core.aln` (2,003), `xa_fmt_fold.aln` (2,793: 3-line arm)
- **`alien-link`:**
  - **New shard(s):** `tools/link/xa_xao_t15.aln`
  - **Build list insertion:** `XAO_LINKER_MODULES`: after `tools/link/xa_xao_scope.aln`
  - **Edited files (LOC):** `tools/xao_linker/xa_xao_interfaces.aln` (2,685: delegation arms only)
- **`alien-fuzz`:**
  - **New shard(s):** `tools/fuzz/xa_fuzz_t15.aln` (`tools/xa_fuzz.aln` is 2,789 LOC)
  - **Build list insertion:** new `FUZZ_MODULES := tools/fuzz/xa_fuzz_t15.aln tools/xa_fuzz.aln`, with `build/alien-fuzz` switched to it
  - **Edited files (LOC):** `tools/xa_fuzz.aln` (registry arm, +5)
- **CLI verifier:**
  - **New shard(s):** none
  - **Build list insertion:** n/a
  - **Edited files (LOC):** `tools/alien_cli/xa_cli_verify.aln` (2,287): `xac-impl-constrained-p`
- **Self-test:**
  - **New shard(s):** none
  - **Build list insertion:** n/a
  - **Edited files (LOC):** `tools/self_test/xa_st_phase0.aln` (1,488): `xat-sl-impl-hdr`; `tools/self_test/xa_st_core.aln` (1,990): module list

### 7.5 Swarm Workstreams (Disjoint Ownership)

- **B0:**
  - **Owner scope:** `record` reservation, keyword hardening, empty-`:where` rejection, `xa-tr-pimpl-form-p` fix, `xa-norm-type-validate-core` split, `RecordT` rename, `xa-typ-map-like-p` stub, empty new modules in the six lists
  - **Depends on:** none
  - **Gates:** Phase 0, fixed point, `make check` unchanged
- **A1:**
  - **Owner scope:** `xa_comp_traits_mp.aln`, `xa_comp_traits.aln`, `xa_comp_traits_mono.aln`
  - **Depends on:** B0
  - **Gates:** `t15a_*` regress, fixed point
- **A2:**
  - **Owner scope:** `xa_comp_traits_at.aln` plus the agreed projection hooks in `xa_comp_traits_mono.aln`
  - **Depends on:** A1 interfaces
  - **Gates:** `t15a_assoc_*` regress
- **A3:**
  - **Owner scope:** Interfaces and flattening: `xa_comp_mac_module.aln`, `xa_comp_mod_iface.aln`, `xa_comp_mod_xao.aln`, `xa_comp_modscope.aln`, `tools/link/*`, linker arms, Section 3.6 identity field
  - **Depends on:** A1
  - **Gates:** XAO two-unit cases, manifest-wide overlap cases
- **B1:**
  - **Owner scope:** `xa_comp_rec.aln`, `xa_air_lower_mod.aln`, `xa_air_lower.aln`, `xa_comp_refine.aln`, `xa_comp_vecn.aln`, `xa_comp_o2*.aln`
  - **Depends on:** B0
  - **Gates:** guard, descriptor and TCO regress; `--no-typecheck`; AArch64
- **B2:**
  - **Owner scope:** `xa_comp_rec_ty.aln`, checker arms in `xa_comp_types*.aln`, `xa_comp_mac.aln` record arms, `xa_comp_traits_prepass.aln`, `xa_comp_caps.aln`
  - **Depends on:** B0
  - **Gates:** typing regress, compat sweep
- **T-eval:**
  - **Owner scope:** `tools/eval/*`
  - **Depends on:** A1, B2 frozen
  - **Gates:** eval modes of every case
- **T-verify:**
  - **Owner scope:** `tools/verify/*`
  - **Depends on:** same
  - **Gates:** verify selftests including every fail-closed path
- **T-lean:**
  - **Owner scope:** `tools/lean/*`, `bench/verify/*` negative fixtures
  - **Depends on:** same
  - **Gates:** live Lean 4.36.0, `0 sorry`, negative fixtures fail as intended
- **T-render-fmt:**
  - **Owner scope:** `tools/render/*`, `tools/fmt/*`
  - **Depends on:** same
  - **Gates:** render self-test (10 targets, no new SKIP), `alien-fmt --check`
- **T-opt-fuzz-cli:**
  - **Owner scope:** `tools/opt/*`, `tools/fuzz/*`, `tools/xa_fuzz.aln`, `tools/alien_cli/xa_cli_verify.aln`, `tools/self_test/xa_st_phase0.aln`
  - **Depends on:** A1, B2
  - **Gates:** opt law fixtures, fuzz smoke, Phase 0
- **S0:**
  - **Owner scope:** `tools/bootstrap/stage0_vm.c`, Stage-0 tests
  - **Depends on:** A1
  - **Gates:** cold `make bootstrap`, both Stage-0 tests
- **D:**
  - **Owner scope:** `docs/*.md`, `README.md`, `AGENTS.md`
  - **Depends on:** all
  - **Gates:** `sync-doc-links.aln --check`, zero em dashes

Each worker builds in a session-unique scratch directory, commits after each passing gate, pushes its topic branch
with an explicit `refs/heads/<topic>:refs/heads/<topic>` refspec, and goes through cross-model adversarial review
before merge, per `AGENTS.md`.

## 8. Test and Verification Plan

### 8.1 Regress Corpus (`tests/regress/`)

Naming: `t15a_*` traits, `t15b_*` records, `t15c_*` combinations. Value cases list
`modes=o1,o2,gc64k,eval,notc` (AArch64 runs automatically, `[SKIP]` without `qemu-aarch64`); rejection cases list
`o1,o2,gc64k` plus `eval` when the diagnostic is in the R-list or Section 2.9.

- **`t15a_convert_concrete_ok`:**
  - **Kind:** value
  - **Checks:** 2-parameter trait, two concrete impls, argument-determined calls
- **`t15a_want_let_ok`, `t15a_want_ret_ok`, `t15a_want_arg_ok`, `t15a_want_ctor_ok`:**
  - **Kind:** value
  - **Checks:** return-only parameter from typed `let`, declared return, typed callee parameter, and through `cons` / `list` / `vec` / `values` / `map` / struct constructor
- **`t15a_want_generic_ok`:**
  - **Kind:** value
  - **Checks:** return-only constrained parameter of a generic fixed by the expected type
- **`t15a_bijection_default_ok`:**
  - **Kind:** value
  - **Checks:** the Section 2.1 `round-trip` default body, resolved through the in-scope supertrait constraints
- **`t15a_undetermined_rej`, `t15a_hdr_undetermined_rej`:**
  - **Kind:** reject
  - **Checks:** Section 2.9 determinacy and header-ambiguity messages
- **`t15a_checked_match_rej`:**
  - **Kind:** reject
  - **Checks:** an argument whose constructor contradicts the method's declared pattern
- **`t15a_pimpl_pair_ok`, `t15a_anchored_blanket_ok`:**
  - **Kind:** value
  - **Checks:** parameterized impls
- **`t15a_overlap_concrete_blanket_rej`, `t15a_overlap_ctor_rej`, `t15a_unanchored_rej`, `t15a_nonlinear_rej`:**
  - **Kind:** reject
  - **Checks:** overlap and pattern rules
- **`t15a_where_shorthand_eq_ok`, `t15a_where_empty_rej`, `t15a_where_unentailed_rej`, `t15a_keyword_tparam_rej`:**
  - **Kind:** value / reject
  - **Checks:** `:where` rules and keyword hardening
- **`t15a_pimpl_defminus_ok`:**
  - **Kind:** value
  - **Checks:** `(impl (T i64) (def- ...))` is a concrete impl (fix of `xa-tr-pimpl-form-p`)
- **`t15a_super_index_map_ok`, `t15a_super_missing_rej`:**
  - **Kind:** value / reject
  - **Checks:** index-mapped supertraits
- **`t15a_budget_cycle_rej`:**
  - **Kind:** reject
  - **Checks:** blanket impls whose bounds cycle fail closed
- **`t15a_assoc_seq_ok`, `t15a_assoc_eq_constraint_ok`, `t15a_assoc_eq_constraint_rej`:**
  - **Kind:** value / reject
  - **Checks:** associated types and equality constraints
- **`t15a_assoc_missing_binding_rej`, `t15a_assoc_namespace_collide_rej`, `t15a_assoc_unconstrained_proj_rej`, `t15a_assoc_unique_binding_rej`, `t15a_assoc_undeclared_var_rej`, `t15a_assoc_refined_binding_rej`:**
  - **Kind:** reject
  - **Checks:** Section 3 rules
- **`t15a_assoc_effect_fn_ok`:**
  - **Kind:** value
  - **Checks:** projection bound to an `!io` function type charges the caller (`--caps io`)
- **`t15a_module_assoc_export_ok`:**
  - **Kind:** value
  - **Checks:** module trait with an associated type, exported and used from another module
- **`t15a_n1_xif_identical`:**
  - **Kind:** value
  - **Checks:** an existing Wave-T11 program; its XIF1 text is byte-identical to the base (harness check)
- **`t15b_config_ok`:**
  - **Kind:** value
  - **Checks:** Section 4.1 `demo` (`5454`)
- **`t15b_unknown_key_rej`, `t15b_wrong_put_rej`, `t15b_missing_key_rej`, `t15b_dup_key_rej`, `t15b_del_required_rej`, `t15b_closed_extra_rej`, `t15b_map_to_record_rej`:**
  - **Kind:** reject
  - **Checks:** Section 4.8 messages
- **`t15b_let_cast_rej`, `t15b_param_cast_notc`:**
  - **Kind:** reject / value
  - **Checks:** implicit cast at a `let` binder rejected; the same value through a typed parameter is guarded (`Runtime type error` under `--no-typecheck`)
- **`t15b_open_absent_opt_rej`, `t15b_open_to_map_any_ok`:**
  - **Kind:** reject / value
  - **Checks:** absent optional only against closed actuals; open records widen only to `(map any any)` / `map`
- **`t15b_row_poly_ok`, `t15b_row_rigid_rej`, `t15b_row_shared_lacks_rej`:**
  - **Kind:** value / reject
  - **Checks:** `with-host` exact return; rigid rows absorb no label; shared row cannot duplicate a label
- **`t15b_merge_optional_ok`, `t15b_merge_required_wins_ok`:**
  - **Kind:** value
  - **Checks:** Section 4.4 merge rule, including joined effects of an optional right field
- **`t15b_literal_grow_ok`, `t15b_join_optional_ok`, `t15b_get_or_ok`, `t15b_has_narrow_ok`, `t15b_has_setq_invalidate_rej`:**
  - **Kind:** value / reject
  - **Checks:** literal mode, joins, presence typing, narrowing invalidation
- **`t15b_map_keys_inferred_case_ok`:**
  - **Kind:** value
  - **Checks:** `case` with a catch-all over `map-keys` of a literal record compiles (inferred union)
- **`t15b_ret_guard_tail_loop`:**
  - **Kind:** value
  - **Checks:** 1,000,000-iteration record accumulator, self tail call, O(1) stack on `-O1`/`-O2`/GC64K/AArch64
- **`t15b_param_guard_self_tail`:**
  - **Kind:** value
  - **Checks:** self tail call through a record parameter keeps the loop in constant stack
- **`t15b_unannotated_lit_ret_mutual_tail`:**
  - **Kind:** value
  - **Checks:** mutually tail-recursive unannotated functions returning literal records (widened to `map`) run in constant stack
- **`t15b_unique_record_fbip`:**
  - **Kind:** value
  - **Checks:** `(!record ...)` `put` in place; `del` result still unique
- **`t15b_sym_union_field_ok`, `t15b_sym_union_case_rej`:**
  - **Kind:** value / reject
  - **Checks:** declared union field and exhaustive `case`
- **`t15b_refined_field_contract`, `t15b_refined_optional_field_contract`:**
  - **Kind:** value
  - **Checks:** `--check-contracts` traps a bad `:port`; an absent optional refined field is not checked
- **`t15b_vecn_field_shared_len`, `t15b_vecn_optional_field_len`:**
  - **Kind:** value (`Runtime type error`) / value
  - **Checks:** shared `N` across a parameter and a field; nil-tolerant optional field
- **`t15b_effect_claim_cast_rej`, `t15b_fn_field_neg_claim_ok`:**
  - **Kind:** reject / value
  - **Checks:** effect-claim casts; a `fn` field's parameter claims stay negative
- **`t15b_depth_rej`:**
  - **Kind:** reject
  - **Checks:** nesting deeper than 16
- **`t15b_setq_strengthen_rej`, `t15b_nested_container_cast_rej`, `t15b_neg_claim_widen_rej`:**
  - **Kind:** reject
  - **Checks:** no shape strengthening by `setq`; no cast into `(list (record ...))`; no widening of a record whose field carries a negative effect claim
- **`t15b_open_map_keys_any_ok`, `t15b_dynamic_put_key_type_ok`, `t15b_get_or_dynamic_ok`:**
  - **Kind:** value
  - **Checks:** open `map-keys` is `(list any)`; dynamic `put` joins the key type; `get-or` with undeclared and dynamic keys
- **`t15b_pid_record_literal_ok`:**
  - **Kind:** value
  - **Checks:** a literal record flows into `(pid (record ...))` (invariant equality ignores mode)
- **`t15b_struct_eff_record_field_ok`:**
  - **Kind:** value
  - **Checks:** `(struct (S !e) (cfg (record (:h (fn (str) i64 !e)))))` keeps `!e` covariant
- **`t15b_row_freshen_lacks_rej`:**
  - **Kind:** reject
  - **Checks:** a duplicate label introduced across a freshened generic call is rejected at flattening
- **`t15b_lambda_record_guard_notc`:**
  - **Kind:** value
  - **Checks:** lambda parameter and return record guards (inline) catch a forged map under `--no-typecheck`
- **`t15b_del_absent_unique_ok`:**
  - **Kind:** value
  - **Checks:** `del` of an absent key on a `!record` transfers ownership
- **`t15a_n1_parity_corpus`:**
  - **Kind:** value
  - **Checks:** every existing Wave-T9C / T11 trait test compiles to byte-identical output
- **`t15a_want_lambda_bind_ok`, `t15a_default_copy_scope_ok`, `t15a_spec_scope_ok`:**
  - **Kind:** value
  - **Checks:** expected types from annotated lambda returns and typed `bind`; step 3 inside default-method copies and specializations
- **`t15a_wildcard_match_ok`:**
  - **Kind:** value
  - **Checks:** an argument Pass B types as `any` binds nothing and does not block resolution through `" ?want"`
- **`t15a_template_transport_rej`:**
  - **Kind:** reject
  - **Checks:** instantiating a sibling unit's parameterized impl without template transport
- **`t15b_any_into_row_rej_ab`, `t15b_any_into_row_rej_ba`:**
  - **Kind:** reject
  - **Checks:** an unchecked `any` into a record with a named row is rejected, with the unchecked argument first and second
- **`t15b_reserved_space_name_rej`:**
  - **Kind:** reject
  - **Checks:** `(struct | rec:c| ...)` and a space-led alias are rejected
- **`t15b_iface_record_grammar_rej`:**
  - **Kind:** reject (link)
  - **Checks:** a hand-edited `S` line with `(record (:k))` fails `xal-xif-valid-stub-ar-p`
- **`t15b_iface_result_field_ok`:**
  - **Kind:** value
  - **Checks:** an exported `-> (record (:x result))` survives the interface round trip unchanged
- **`t15a_three_unit_abc`, `t15a_three_unit_cba`:**
  - **Kind:** value
  - **Checks:** trait, impl and caller in three units, both manifest orders
- **`t15a_imported_default_rej`:**
  - **Kind:** reject
  - **Checks:** an impl in another unit omitting a defaulted method
- **`t15c_comdat_recursive_group_ok`, `t15c_comdat_recursive_group_rej`:**
  - **Kind:** value / reject (link)
  - **Checks:** identical recursive generated groups fold; a group differing in one body is rejected
- **`t15c_trait_over_record_struct_ok`:**
  - **Kind:** value
  - **Checks:** trait impl on a struct wrapping a record
- **`t15c_comdat_assoc_mismatch_rej`:**
  - **Kind:** reject (link)
  - **Checks:** Section 3.6; carried by whichever of Wave-T14 and Wave-T15 lands second

### 8.2 Tool Self-Tests and Gates

- `alien-eval`: every `eval`-mode case plus `xa_eval_t15_tests.aln`.
- `alien-verify`: `xa_verify_t15_selftest.aln`, with one case per fail-closed path, a zero-instance explicit
  target that must exit non-zero with `ok:false`, and a file with one checked and one zero-instance requested
  template that must still fail (each must fail; none may pass
  vacuously), presence-based `get-or`, refinement fact dropping on `put`, and multi-parameter instances.
- `alien-lean`: `xa_lean_selftest_t15.aln`, the negative fixtures of Section 6.1, the present-key /
  trapping-default `get-or` fixture, and `make verify` on live Lean
  4.36.0 with `0 sorry`, `0 sorryAx`.
- `alien-opt`: `xa_opt_selftest_t15.aln` with the literal-`get` counterexample fixtures.
- `alien-render`: Sections 6.2 and 6.3 for all 10 targets with the execution checks the host provides; zero new
  `[SKIP]` on a fully provisioned host.
- `alien-fmt`: idempotence on every new regress file and on the Section 2.1, 3.1 and 4.1 examples.
- `alien-link`: two-unit XAO builds for (a) an exported multi-parameter trait with impls split across units,
  (b) a concrete tuple in one unit overlapping a parameterized impl in another (rejected), (c) two parameterized
  impls overlapping across units (rejected), (d) an associated-type binding consumed from a sibling, (e) an exported
  function with a record parameter whose export interface text is unchanged by reordering fields.
- Stage-0: cold `make bootstrap`, `tests/stage0_t15_parse.aln`, `tests/stage0_t15_exec.aln` (including the frozen
  mangling names and the no-forwarder case for `int` beside `i64`).
- Phase 0: size-lint fixtures for an N = 2 impl and a parameterized impl whose method bodies are exactly 150 lines
  (accepted) and 151 lines (rejected), so the N-ary `xat-sl-impl-hdr` keys and measures impl bodies correctly.
- Compiler: Stage-2 == Stage-3, `make templates-check`, Phase 0 (size lint over N-ary impl bodies, modlist sync,
  sibling collisions), `make check`.

### 8.3 Compatibility and Performance Gates

- **Compat sweep** (`tools/scripts/t15-compat-sweep.aln`): compiles every `.aln` under `lib/`, `examples/`,
  `tests/` and `bench/` on the base and the Wave-T15 compiler with identical flags; any newly failing file is a
  blocker. Expected: zero, plus the planned `RecordT` rename.
- **XIF stability:** every unit that declares no N >= 2 trait, associated type or record keeps byte-identical
  XIF1 text.
- **Compile time:** Stage-2 self-compile wall time and instructions within noise of the base (the compiler uses
  neither feature); warm and cold `bench/mini_alien` compile times reported; quiet load windows only.
- **Runtime:** micro-benchmark of a record-typed accessor loop against the same loop over an untyped map,
  reporting the per-call predicate cost at typed boundaries and the inner-loop code with and without guards. No
  claim of identical code is made; the measured overhead is reported as is.

## 9. Wave-T16 Porting Targets

Per the type-change follow-through rule, Wave-T16 ports the codebase in small verified diffs and then runs a
compile-time and runtime performance round.

- **`lib/acr_http.aln`:**
  - **Today:** `hrec` erasure helper `(map sym u) -> (map sym v)`; response and connection-state maps built with `':status`, `':headers`, `':body`, `':fd`, `':keep-alive`, `':timeout-ms`, `':ok`, `':no-body`, `':raw`, `':streamed`, `':lfd`, `':listeners`, `':port`, `':sup`, `':reaper`, `':acceptors`
  - **Port:** `(type HttpResp (record (:status i64) (:headers (map str str)) (:body str)))`, `ConnState`, `ServerHandle` records; delete `hrec`
- **`lib/acr_h2.aln`:**
  - **Today:** `H2Val` ADT wrapper (`H2VInt`, `H2VStr`, `H2VHdrs`) so one map can hold mixed values; `h2-map-str` / `h2-map-i64` / `h2-map-hdrs`
  - **Port:** `H2Resp` / `H2Req` records; delete the wrapper ADT and its three extractors
- **`lib/acr_http_client.aln`, `lib/acr_http_parse.aln`, `lib/acr_observer.aln`, `lib/acr_tls_msg.aln`:**
  - **Today:** keyword-key option and request maps
  - **Port:** records for options and parsed messages
- **`lib/ml/serve_gpu.aln`:**
  - **Today:** `req ':path ':method ':body ':headers`, `resp ':status ':body`, options `(map ':acceptors 4 ':max-body-bytes ...)`
  - **Port:** shared `HttpReq` / `HttpResp` records from `lib/acr_http.aln`; `ServeOpts` record
- **`examples/ml/serve_llm.aln`, `examples/ml/serve_recsys.aln`, `examples/ml/loadgen_recsys.aln`:**
  - **Today:** same request/response maps, `(map ':read-timeout-ms 5000)`
  - **Port:** the same records
- **`lib/str.aln`:**
  - **Today:** module-exported `(trait (Ord a) ...)`
  - **Port:** add `Eq` / `Show` supertraits where they remove duplicated comparators; `(Convert a str)` for the number and symbol formatters
- **`lib/ml/tensor.aln`, `lib/ml/num.aln`, `lib/ml/quant.aln`:**
  - **Today:** per-dtype conversion helpers
  - **Port:** `(trait (Cast a b) ...)` over the packed vector kinds with concrete tuple impls
- **`lib/graph.aln`, `lib/ml/graph.aln`:**
  - **Today:** container-specific traversal helpers
  - **Port:** `(trait (Seq c) (:type Elem) ...)` over `list`, `vec`, `pvec`
- **`examples/traits_demo.aln`:**
  - **Today:** Wave-T9C/T11 showcase
  - **Port:** add a multi-parameter section, an associated type section and a records section, wired into `make examples`

## 10. Documentation Updates

- **`docs/language-guide.md`:** New sections "Multi-Parameter Traits and `:where` Constraints", "Associated Types and Projections", "Typed Structural Records (`record`)"; update the type table in "Optional Gradual & Generic Type Hints", the trait rules list (including the stale "all 8 targets" wording in the toolchain bullet and the renderer table introduction, now 10 targets).
- **`docs/api-reference.md`:** Record typing for `map`, `get`, `get-or`, `has`, `put`, `del`, `len`, `map-keys`, `map-merge`, including the FBIP note that `del` is persistent.
- **`docs/verification-and-security.md`:** Record kinds, the validated-boundary rule and the fail-closed set for `alien-verify` and `alien-lean`; the new Lean prelude predicates.
- **`docs/internals.md`:** Module count (163 = 143 core + 20 ACR; the text still says 151 / 131 although the Makefile already lists 159), Pass A/B extensions, naming contract, `meta2` shapes, manifest-wide overlap, record encoding and guard lowering, the "all 8 targets" wording in the trait toolchain section, Known Issues (closed-world field-guard elision deferred).
- **`docs/cli-and-tooling.md`:** `make assemble` row ("151 modules"), `alien-render` record and trait mappings, `alien-fmt` layout rules.
- **`README.md`:** "151-module" highlight, documentation map row and `src/` layout line.
- **`AGENTS.md`:** Module count in "Stage-0 Compliance".

Every doc change runs `./tools/scripts/sync-doc-links.aln --check` (zero errors, zero drift) and an em dash scan.

## 11. Non-Goals, Risks and Rejected Alternatives

**Non-goals this wave:** functional dependencies (associated types cover the use case); impl specialization or
overlap with priorities; default associated types; first-class trait objects (specified and implemented by Wave-T18 as
explicit `(dyn Trait)` existentials, see `docs/designs/compiler/wave-t18-design.md` Section 4); records as impl targets;
closed-world elision of record field guards (planned perf follow-up once the checker records, per `def-`, that no
call site passes a gradual value into a record parameter); higher-kinded projections.

**Risks and mitigations:**

- **Literal record inference changes the type of existing keyword-key literals:** Growable literal mode, record-to-map widening, joins that never fail, and the compat sweep gate.
- **Pass B local inference cannot see the expected type everywhere:** `" ?want"` covers the declared-type contexts; everything else reports the actionable "annotate the expected result type" error. No silent fallback.
- **`xa_comp_traits_mono.aln` headroom (426 LOC):** Thin arms only; logic lives in `xa_comp_traits_mp.aln` / `xa_comp_traits_at.aln`.
- **`xa_air_lower_mod.aln` / `xa_air_lower.aln` headroom (324 / 305 LOC):** Guard ASTs and predicate bodies are built in `xa_comp_rec.aln`; the lowering files gain dispatch arms only.
- **Five tools re-implement trait desugaring:** Shared parameterized-impl rule, naming contract and diagnostics tables (Sections 2.2, 2.7, 2.9, 4.8) plus `eval`-mode regress cases make divergence visible on every run.
- **Record guards cost O(F) per typed boundary:** F is the declared field count, not map size; `def-` internal helpers can drop the field guard in the perf follow-up.
- **Row unification soundness:** Standard no-duplicate-label row unification with occurs check; rigid rows absorb no labels; adversarial review targets this explicitly.
- **Record terms missed by a term walker:** Records reuse the `"g"` application shape (Section 4.3), so generic walkers need no arm; surface-type walkers are listed explicitly and covered by regress cases.
- **Unguarded casts into records:** Casts are accepted only at guarded boundaries (Section 4.3); typed binders reject them; verify and Lean assume validation only there.
- **Cross-unit incoherence or mis-folding:** Manifest-wide overlap pass (Section 2.5) and the Wave-T14 identity contract (Section 3.6).
- **Trait resolution blow-up:** Shared work budget and visited set across projections, bounds and blanket search (Section 2.6).

**Rejected alternatives:**

- Constraint lists `(Convert a b)` directly among header parameters: indistinguishable from today's
  `(a Ord Eq)` without knowing which symbols name traits, which renderers and the formatter cannot know.
- A `:where` clause after the parameter list (`(def (f a b) :where (...) ((x a)) ...)`): shifts the positional
  layout every tool reads (`nth 2` is the parameter list everywhere).
- Unique-candidate impl selection for return-only parameters: adding an impl would silently change or break
  existing calls.
- A new runtime record tag or struct-like layout: violates the zero-new-tags requirement and loses HAMT sharing.
- Exact records only (no `&open`): forces every generic accessor to name the full record. Width subtyping without
  row variables: a generic updater returns a weaker type than it received. Row variables are the smallest
  addition that makes `with-host` return the caller's own type.
- `(:timeout (? i64))` as the only optionality: conflates "absent" with "present and nil", which `has`, `len`,
  exactness checks and `map-keys` all distinguish.

## 12. Round-1 Findings Resolution Map

- **1a. Parameterized impls are already published; `meta2` must carry patterns, constraints and associated-type bindings; manifest-wide overlap; seed traits before impls (Opus C1, Sol HIGH, Neon C7):** Section 1.1 corrected; Section 2.5 (manifest-wide overlap, seeding order); Section 3.5 (`__xa_impl_meta2` shape with patterns, constraints, bindings)
- **1b. Composition with Wave-T14 folding:** Section 3.6
- **1c. All XIF1/XAO sites; exact head matching; contracts in `meta2`; associated types in `xal-xif-trait-methods-of`; `xal-xif-typ-list-p`; XSG8 vs export interface:** Sections 2.8 and 3.5
- **2a. `" ?want"` through constructors and `xa-tr-rw-generic` (Neon C1, Opus H1/H4, Sol HIGH):** Section 2.6 table and step 6
- **2b. Resolution inside templates and default bodies; `round-trip` rewrite:** Section 2.6 step 3; Section 2.1 `Bijection`
- **2c. Checked matching instead of `xa-tr-unify-params`; shared budget and cycle detection; header ambiguity check:** Section 2.6 steps 1 and 7 and the ambiguity check; Section 3.4
- **3a. Module flattening, CLI verifier, eval/lean modules, fmt fold, Phase 0 scanner (Neon C6/H3/H5, Opus H3/M1b, Sol):** Section 2.8; Section 7.3 / 7.4
- **3b. Empty `:where`; `xa-tr-pimpl-form-p` bug:** Section 2.2; regress `t15a_where_empty_rej`, `t15a_pimpl_defminus_ok`
- **3c. No `!` or undeclared `!e` / `N` / `r` in `(:type ...)` bindings; concrete effects allowed:** Section 3.3 item 4
- **4a. Live pipeline order (Neon C2/H1, Sol HIGH):** Sections 1.1 and 5
- **4b. `xa-ref-param-head-p`, record-valued aliases, guarded field reads, establishment and re-checking, refined aliases in `(:type ...)`:** Sections 4.2 and 4.7; Section 3.3 item 4
- **5a. Optional merge soundness:** Section 4.4 `map-merge` rows
- **5b. Record encoding and walkers:** Section 4.3 (encoding as a `"g"` term; explicit surface-walker list; Pass B canonicalization)
- **5c. `(!record ...)` before `xa-type-is-unique-p`; `xa-norm-type-validate-core` split; freshness of non-empty literals; FBIP `del` correction:** Section 4.5; Decision B10
- **5d. `" ?has_gen"`, legacy mono pass:** Section 4.3 surface walkers (`xa-raw-type-has-param-loop`, `xa-xif-raw-has-param-p`, `xa-scan-pre-has-typed-p`, `xa-typ-compat-core-p`)
- **5e. Typed-binder casts; open extra keys; row disjointness; absent optional only for closed actuals; `with-host` reconstruction; `has` invalidation; `map-keys` on literal records:** Section 4.3 (typed bindings, subtyping table, rows and lacks sets); Section 4.4 and 4.4.1
- **5f. AIR guards and TCO (`xa-air-l-cmod-type-sym-name` nil, closed-world kinds, emitter wiring, lambda returns, parameter predicates, unannotated literal returns, claims, depth limit, shared-length guards):** Section 4.6 AIR wiring table, tail calls, shared lengths; Section 4.1 depth limit; Section 8.3 runtime claim
- **6a. Lean and verify (`aMapNoDup`, `aMapHasB`, absent optional keys, presence-based `get-or`, empty instance sets, T12 inside records, projection equalities before erasure, negative fixtures):** Section 6.1 verify and lean rows; Section 3.4; Section 8.2
- **6b. `alien-opt` (`xao-type-expr-app-step`, `xao-reserved-type-alias-name-p`, `int` / `num` taint, no unchecked law claims, literal-`get` law conditions):** Section 6.1 opt row; Section 4.2
- **6c. Render fixes (Go, Swift, C++, Python, Rust):** Sections 6.2 and 6.3
- **6d. Stage-0 multi-supertraits; separate parse and exec smoke tests:** Section 6.4
- **6e. Complete file list with headroom; function names instead of line numbers; base SHA; stale counts; zero em dashes; links clean:** Status line; Sections 4.6, 7.3, 7.4, 10

### 12.1 Round-2 Findings Resolution Map

- **1. Injective encoding, reserved discriminator, mode outside the name, `xa-gtyp-inv-eq-loop` arm, distinct row variables, duplicate-label check at flattening, `xa-gtyp-tvar-walk` / `xa-gtyp-any-claim-push` arms, `'cov` in `xa-gtyp-inv-mode` and `xa-gtyp-inv-mode-at`:** Decision B6; Section 4.3 encoding and arms table
- **2. Checked boundaries (`setq`, checked literals and updates, nested containers, closure results), negative-claim widening, open `map-keys`, dynamic `put`, `get-or` routing and rows, `xa-scan-pre-ho-loop`:** Section 4.3 subtyping table and typed-bindings paragraph; Section 4.4 rows; Section 4.3 surface walkers
- **3. Inline lambda guards, pure predicates excluded from closed-world elision, canonical-shape descriptors, imported signatures unknown, freshness in `xa-uq-fresh-prod-type`, transferred-unique `del`, kind-fact perf note:** Section 4.6 guard predicates and AIR wiring; Section 4.5; Decision B9 / B10
- **4. `Bijection` rule conformance, step 3 in specializations and default copies, wildcard matching, records ignoring rows, deferred projection matching, operation-keyed cycles, `" ?want"` hygiene, N = 1 parity, lambda and `bind` contexts, ambiguity check scoped to constrained generics:** Section 2.1 example; Section 2.6.1; Decision A10
- **5. Seeded parity, macro-generated declarations, both sides of equalities, single-pass interface publication, template transport or rejection, `xal-xif-valid-stub-ar-p` (not `xal-xif-typ-list-p`), feature marker and `xal-sig-scanner-ver`, `xa-trm-*` names, generated-body identity for `xfn:` and `xclo:` folding:** Section 2.8 (parity, macro paragraphs and table); Sections 3.4, 3.5, 3.6
- **6. Zero-instance verify targets fail, eager Lean `get-or`, registered negative fixtures, opt law off under `require-lean-cert`, witness selection and two-result render fixture, Stage-0 forwarder subset, `:type` validation, frozen mangling, 150/151-line Phase 0 fixtures, refreshed base note:** Section 6.1 verify / lean / opt rows; Section 6.2 return-only paragraph; Section 6.4 items 3 to 5; Section 8.2; status line

### 12.2 Round-3 (Final) Findings Resolution Map

- **1. Airtight discriminator: space-led `|...|` names:** Section 4.3: declared names starting with a space rejected in Pass A, validation, flattening, seeding, linker and tools, on top of the length-prefixed shape
- **2. Gradual cast into a named row:** Section 4.3 subtyping table (rejected for quantified and rigid rows; anonymous `&open` unaffected); regress in both argument orders
- **3. Lean `get-or` error propagation; per-target zero-instance failure:** Section 6.1 lean and verify rows; Section 8.2 fixtures
- **4. Provisional then final interface publication, `S` record grammar, `result` field, exact feature marker, imported defaults, three-unit test:** Section 3.5
- **5. Recursive generated groups:** Section 3.6 item 3
- **6. Stage-0 injective tuples, owner collisions and forwarder timing; opt resolved builtins and both certifying paths; render erasure collisions and typed TS reads; `ruv` in `xa-gtyp-deref`; `xa_comp_effclaim.aln` and `xa_comp_caps_check.aln` in the file table:** Section 6.4 items 2 and 3; Section 6.1 opt row; Section 6.3 notes; Section 4.3 arms table; Section 7.3

### 12.3 Final Polish (v5)

- **Declaration-only discovery scan, three-unit success and failure in both orders, defaulted-method slot:** Section 3.5 (shape, provisional publication, defaults, three-unit test)
- **Stage-0 injective encoding of every N >= 2 component and `(trait, tuple, method)` owner check:** Section 6.4 item 2
- **TypeScript open records, `null` for absent and present-`nil` optional keys, presence-based `get-or`, `tsc --strict` plus execution fixture:** Section 6.3 table and TypeScript notes

