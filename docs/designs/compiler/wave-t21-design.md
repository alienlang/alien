# Wave-T21 Design: Zero-Cost Nominal Newtypes, Read-Only Borrows in `par-let`, Linear Length Arithmetic, and Closed-World `dyn` Verification

Status: **Shipped / Archived Historical Design Record** (v6 unanimously approved across three independent reviewers and fully implemented on `main` across all four pillars; see live language docs in [`docs/language-guide.md`](../../language-guide.md) and [`docs/verification-and-security.md`](../../verification-and-security.md)).

Scope: Pillar A (compiler-native zero-cost nominal newtypes replacing `lib/macros.aln`), Pillar B (read-only borrows of `!T`/`&T` inside pure `par-let` + idiomatic `&T` views in `alien-render`), Pillar C (linear length arithmetic on `(vec T N)` and packed vector families with runtime guards, H2L BCE, and proof-tool discharge), and Pillar D (closed-world `(dyn Trait)`, anonymous inline refinements, and `let`/`lambda` predicates in `alien-verify` and `alien-lean`).

## Table of Contents

- [0. Decision Summary](#0-decision-summary)
- [1. Ground Truth: What Exists Today](#1-ground-truth-what-exists-today)
- [2. Pillar A: Zero-Cost Nominal Newtypes](#2-pillar-a-zero-cost-nominal-newtypes)
- [3. Pillar B: Read-Only Borrows Inside Pure `par-let`](#3-pillar-b-read-only-borrows-inside-pure-par-let)
- [4. Pillar C: Linear Length Arithmetic](#4-pillar-c-linear-length-arithmetic)
- [5. Pillar D: Closed-World `dyn` and Richer Predicates in the Proof Tools](#5-pillar-d-closed-world-dyn-and-richer-predicates-in-the-proof-tools)
- [6. Pipeline Placement](#6-pipeline-placement)
- [7. XIF1 and XAO Separate Compilation](#7-xif1-and-xao-separate-compilation)
- [8. Toolchain Parity (15 Native Tools and Stage-0)](#8-toolchain-parity-15-native-tools-and-stage-0)
- [9. Stage-0 Module Plan and Size Headroom](#9-stage-0-module-plan-and-size-headroom)
- [10. Test and Verification Matrix](#10-test-and-verification-matrix)
- [11. Wave-T22 Porting Targets](#11-wave-t22-porting-targets)
- [12. Wave-T23 Performance Targets](#12-wave-t23-performance-targets)
- [13. Documentation Updates](#13-documentation-updates)
- [14. Non-Goals, Risks and Rejected Alternatives](#14-non-goals-risks-and-rejected-alternatives)
- [15. Protected Files and Out-of-Scope Families](#15-protected-files-and-out-of-scope-families)
- [16. Review Findings Map](#16-review-findings-map)

---

## 0. Decision Summary

- **Pillar A (Newtypes):** `(newtype Name Base [field])` (parameterized, effect-parameterized, and refined) desugars via `xa-nt-desugar-forms` into nominal type code `"nt:<n>:<rk>"` (`rk in {i, f, o}`) checked statically, then erased to exact base representation by `xa-nte-stage` before AIR lowering (`0` runtime overhead, raw `f64`/`i64` struct fields preserved). Supports `!N` / `&N` and rejects `any` into refined newtypes.
- **Pillar B (`par-let` borrows):** recognizes internal `(__xa_par_run (__xa_par_vec ...))` thunks in `xa_comp_borrow.aln`, permitting read-only borrows of outer `!T`/`&T` bindings across pure branches (race-free under stock runtime heap quiescence `rt_w2p_pool_enter_steal`/`exit_steal`), plus idiomatic `&T` views in `alien-render`.
- **Pillar C (Linear lengths):** `len ::= nat | N | (+ ...) | (- ...) | (* k len)` normalized to `#L:` canonical form `c0 + sum(ci * vi)`, solved transactionally per call, enforced by 3-phase guards (kinds/presence -> anchors -> relations), supporting `vec-{append,push,sub,take,drop,tail}` across all 6 vector families, H2L guard-derived BCE, and Lean `omega` / Fourier-Motzkin discharge.
- **Pillar D (Proof tools):** closed-world `(dyn Trait)` modeling (fail-closed when open or external impls exist), anonymous inline refinement types `(x (T b pred ...))`, and scope-aware `let`/`lambda` beta-reduction in predicates.

---

## 1. Ground Truth: What Exists Today

Checked against baseline `cba736c63` (182 `COMPILER_MODULES`: 162 core + 20 ACR) across `xa-air-prep-cmod-head`, the legacy boxing `newtype` macro in `lib/macros.aln`, `par-let` thunk expansion, Wave-T18 borrows, length-indexed vectors (`src/xa_comp_vecn.aln`), and `tools/{verify,lean}/`.

---

## 2. Pillar A: Zero-Cost Nominal Newtypes

### 2.1 Grammar and Positions

Admits `(newtype Name Base [field])`, `(newtype (Name a ...) Base [field])`, `(newtype (Name !e ...) Base [field])`, and refined `(newtype Name (Base x pred ...) [field])` at top level and inside `(module ...)`.

### 2.2 Transition from the `lib/macros.aln` Macro

Compiler front-end desugars `newtype` directly (`xa-nt-desugar-forms`) into a marker-wrapped one-field carrier `(__xa_ntbase Base)` preserving legacy constructor/accessor names cleanly.

### 2.3 Generated Helpers

Emits `make-<name>`, `<name>-<field>` (or `<name>-val`), and `<name>-p`, with shadow-aware rewriting during erasure.

### 2.4 Static Typing

Nominal `"nt:<n>:<rk>"` identity across mono and generic typecheckers; rejects implicit conversion between distinct nominal types and rejects flowing `any` into refined newtypes.

### 2.5 Runtime Predicates, Equality, Type Patterns and Unions

`<n>-p` and `(: x N)` test base representation strictly when representation-disjoint from sibling union arms (Wave-T18 admissibility); `equal`/`eq` across distinct known nominal identities is statically rejected.

### 2.6 Collection, Layout and Erasure

`xa-nt-collect-bases` resolves chains recursively with cycle detection, recording `?ntmeta:<n>` and `?ntrep:<n>` so structs of `f64`/`i64`-based newtypes keep `RAW_F64_STRUCT` / `RAW_I64_STRUCT` layouts (wrapping raw reads in `__xa_ntwrap` before erasure). One shared erasure stage (`src/xa_comp_nt_erase.aln`, called from `xa-infer-types-mod-core`) erases every newtype to its exact base representation before AIR lowering across `-O1`, `-O2`, JIT, and XAO.

### 2.7 Affine and Borrowed Newtypes

Supports `!N` over FBIP bases and `&N` over any borrowable base, rewriting after collection into internal affine/borrow wrappers that preserve FBIP uniqueness.

### 2.8 Traits, `dyn`, Effects and Claims

Nominal newtypes implement traits distinctly from their base types and participate cleanly in `(dyn Trait)` and effect polymorphism.

### 2.9 Proof Tools and Views

Refined newtypes attach implicit `requires`/`ensures` obligations in `alien-verify` and `alien-lean`; `alien-render` maps newtypes idiomatically per target language.

### 2.10 Diagnostics (Exact Text)

Pinned compile-error messages for cyclic newtypes, invalid type parameters, inadmissible predicates, and `any -> refined newtype` flows.

---

## 3. Pillar B: Read-Only Borrows Inside Pure `par-let`

### 3.1 Why `par-let` Rejects Borrows Today

Macro expansion wraps each branch in `(lambda () e)` inside `(__xa_par_run (__xa_par_vec ...))`, triggering the affine checker's outer-capture rejection on `!T`/`&T`.

### 3.2 Why a Read-Only Borrow Across Branches Is Race-Free and Leak-Free

Pure `par-let` branches cannot mutate borrowed containers or escape references past the join barrier; the parent remains suspended until all branches finish.

### 3.3 Static Rules

`xa_comp_borrow.aln` checks each `par-let` branch against the shared pre-`par-let` consumption state, permitting outer `!T`/`&T` reads only in borrow positions, rejecting mutation/consumption/`setq`, and rejecting returned references.

### 3.4 Runtime and GC Invariants

Caller heap stays quiescent during parallel work (`rt_w2p_pool_enter_steal`/`exit_steal`), thunks pass by pointer, results pack cleanly, and FBIP re-verifies region ownership.

### 3.5 Idiomatic `&T` Views in `alien-render`

Renders read-only borrows idiomatically (Rust `&[T]`, C++20 `const std::vector<T>&`, TypeScript `readonly` / `Readonly<TypedArray>`, Python `Sequence`/`Mapping`) while keeping `compact` byte-exact.

---

## 4. Pillar C: Linear Length Arithmetic

### 4.1 Grammar, Canonical Form and Encoding

Linear expressions over naturals and length variables (`+`, `-`, constant `*`) normalize to sorted canonical `c0 + sum(ci * vi)` encoded with unambiguous `#L:` descriptor tags.

### 4.2 Budgets and Overflow

Bounds term counts and coefficient magnitudes to keep normalization exact and free of fixnum wrap.

### 4.3 Non-Negativity

Negative constant lengths fail statically; symbolic signature lengths receive runtime `L >= 0` guards; unentailed body results widen cleanly to unindexed vector types.

### 4.4 Transactional Unification

Collects all length equations per call, solves via one-variable elimination to fixed point, checks divisibility/non-negativity, and commits or rolls back atomically.

### 4.5 Guards: Kinds and Presence, Then Anchors, Then Relations

Three-phase entry guards emitted using exact non-wrapping generic arithmetic (`h.add`/`h.sub`/`h.mul`/`h.num.eq`).

### 4.6 Builtins

Adds length-tracked `vec-append`, `vec-push`, `vec-sub`, `vec-take`, `vec-drop`, and `vec-tail` across all six vector families (`vec`, `i64-vec`, `f64-vec`, `u8-vec`, `i32-vec`, `f32-vec`) across compiler, `alien-eval`, and `alien-air-eval`.

### 4.7 Guard-Derived Bounds-Check Elimination

`src/xa_air_lower_h2l_lin.aln` learns linear length relations strictly on the taken success edges of exact non-wrapping guards inside H2L (`xa-air-lin-cmp-fact`, rejecting wrapping `h.fx.*` ops), derives `len(p) >= len(q) + C` (`C >= 0`) to transfer `i < len(q) => i < len(p)` via `xa-air-lin-ub-closure`, and propagates across loops only when every back-edge passes the same dominating SSA value.

### 4.8 Cross-Unit Signatures and Proof Tools

Encodes `#L:` length descriptors in XIF1 and discharges linear facts via Lean `omega` and the native Fourier-Motzkin kernel.

### 4.9 Diagnostics (Exact Text)

Pinned diagnostics for negative lengths, unsolvable/non-divisible constraints, and out-of-budget linear expressions.

---

## 5. Pillar D: Closed-World `dyn` and Richer Predicates in the Proof Tools

### 5.1 Closed-World `(dyn Trait)` Model

For pure targets reaching `(dyn T)`, enumerates all pack sites and impls across the closed verification program, generating case-split dispatch models inside `alien-verify` and `alien-lean`.

### 5.2 Fail-Closed Rules (Exact Text)

Fails closed whenever an external precompiled unit imports `T`'s module or publishes impls, whenever `T` is exported in a non-whole-program input, or whenever pack targets are undetermined.

### 5.3 Kernel-Refuted Negative Tests

Verifies Lean kernel and native verifier reject unsound open-world or missing-impl `(dyn Trait)` claims.

### 5.4 Anonymous Inline Refinement Types

Desugars `(x (T b pred ...))` and `-> (T r pred ...)` into binder forms via capture-avoiding substitution.

### 5.5 `let` and `lambda` in Predicates

Supports scope-aware closedness, alpha-renaming, and beta-reduction of `(funcall (lambda ...) ...)` preserving typed-parameter guards.

---

## 6. Pipeline Placement

Integrates `xa-nt-desugar-forms` and `xa-nt-collect-bases` before macro body collection, `xa-nte-stage` inside `xa-infer-types-mod-core` after nominal checks and before AIR lowering, `xa-borp-*` inside `xa_comp_borrow.aln`, and `xa-air-lin-*` inside H2L BCE.

---

## 7. XIF1 and XAO Separate Compilation

Publishes `__xa_newtype_meta`, `#L:` linear length signatures, and closed-world trait provenance flags in XIF1/XAO without breaking older interface records.

---

## 8. Toolchain Parity (15 Native Tools and Stage-0)

Maintains full parity across all 15 native tools (`alien-compiler`, `alien`, `alien-fmt`, `alien-eval`, `alien-air-eval`, `alien-render`, `alien-verify`, `alien-lean`, `alien-link`, `alien-ir-verify`, `alien-test`, etc.) and `tools/bootstrap/stage0_vm.c`.

---

## 9. Stage-0 Module Plan and Size Headroom

Added Stage-0 compliant modules (`xa_comp_newtype`, `xa_comp_nt_erase`, `xa_comp_vecn_lin`, `xa_comp_vecn_unify`, `xa_air_lower_h2l_lin`) plus `xa_comp_borrow.aln` updates synced across all 6 `COMPILER_MODULES` lists with `0` ratchet waivers.

---

## 10. Test and Verification Matrix

Verified via `tests/regress/` (`t21a_*`, `t21b_*`, `t21c_*`, `t21d_*`), tool self-tests, `Stage-2 == Stage-3`, `-O1 == -O2 == GC64K` parity, and `make verify`.

---

## 11. Wave-T22 Porting Targets

Tracked follow-on adoption of zero-cost newtypes, `par-let` borrows, and linear-length vectors across `lib/` and `examples/`.

---

## 12. Wave-T23 Performance Targets

Tracked downstream BCE and zero-overhead newtype speedups on stdlib and ML/codec workloads (built on by [`air-pareto-w13-design.md`](air-pareto-w13-design.md)).

---

## 13. Documentation Updates

Updated [`docs/language-guide.md`](../../language-guide.md), [`docs/api-reference.md`](../../api-reference.md), and [`docs/verification-and-security.md`](../../verification-and-security.md).

---

## 14. Non-Goals, Risks and Rejected Alternatives

Opaque module exports, runtime-boxed newtypes, inter-procedural `lins` BCE (addressed later by W13-C), and open-world dynamic trait proofs remained out of scope.

---

## 15. Protected Files and Out-of-Scope Families

Preserved crypto, OS, and frozen wire modules untouched.

---

## 16. Review Findings Map

Archived: Rounds 1 through 5 tripartite adversarial review findings (`N-*`/`S-*`/`O-*`, `v2..v6`) were resolved and folded into the shipped implementation on `main`.
