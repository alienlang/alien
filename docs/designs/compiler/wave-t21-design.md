# Wave-T21 Design: Zero-Cost Nominal Newtypes, Read-Only Borrows in `par-let`, Linear Length Arithmetic, and Closed-World `dyn` Verification

Status: **Shipped / Archived** (v6 approved; Pillars A-D on `main`; live docs in Section 13).

## Table of Contents

Pillars A-D: Sections 2-5.

## 0. Decision Summary

- **Pillar A (Section 2):** `(newtype Name Base [field])` -> nominal type code `"nt:<n>:<rk>"` (`rk in {i, f, o}`), erased by `xa-nte-stage` before AIR lowering (`0` runtime overhead).
- **Pillar B (Section 3):** read-only `!T`/`&T` borrows across pure `par-let` branches; `&T` views in `alien-render`.
- **Pillar C (Section 4):** `len ::= nat | N | (+ ...) | (- ...) | (* k len)` on `(vec T N)` and packed families (`vec-{append,push,sub,take,drop,tail}`), runtime guards, H2L BCE, proof discharge.
- **Pillar D (Section 5):** closed-world `(dyn Trait)` (fail-closed), anonymous inline refinements, `let`/`lambda` in predicates.

## 1. Ground Truth: What Exists Today

Baseline `d18880a76` (182 `COMPILER_MODULES`: 162 core + 20 ACR): `xa-air-prep-cmod-head`, boxing `newtype` macro in `lib/macros.aln`, `par-let` thunk expansion, Wave-T18 borrows, length-indexed vectors (`src/comp/types/xa_comp_vecn.aln`), `tools/{verify,lean}/`.

## 2. Pillar A: Zero-Cost Nominal Newtypes

- **2.1 Grammar and Positions:** `(newtype Name Base [field])`, `(newtype (Name a ...) Base [field])`, `(newtype (Name !e ...) Base [field])`, refined `(newtype Name (Base x pred ...) [field])`; top level and inside `(module ...)`.
- **2.2 Transition from the `lib/macros.aln` Macro:** desugared by `xa-nt-desugar-forms` into marker-wrapped one-field carrier `(__xa_ntbase Base)`; legacy constructor/accessor names kept.
- **2.3 Generated Helpers:** `make-<name>`, `<name>-<field>` (or `<name>-val`), `<name>-p`; shadow-aware rewriting during erasure.
- **2.4 Static Typing:** nominal `"nt:<n>:<rk>"` identity in mono and generic typecheckers; no implicit conversion between distinct nominal types; `any` into refined newtypes rejected.
- **2.5 Runtime Predicates, Equality, Type Patterns and Unions:** `<n>-p` and `(: x N)` test the base representation only when representation-disjoint from sibling union arms (Wave-T18 admissibility); `equal`/`eq` across distinct known nominal identities is a static error.

### 2.6 Collection, Layout and Erasure

`xa-nt-collect-bases` resolves chains recursively with cycle detection, recording `?ntmeta:<n>` and `?ntrep:<n>` so structs of `f64`/`i64`-based newtypes keep `RAW_F64_STRUCT` / `RAW_I64_STRUCT` layouts (raw reads wrapped in `__xa_ntwrap` before erasure). One shared stage (`src/comp/types/xa_comp_nt_erase.aln`, called from `xa-infer-types-mod-core`) erases every newtype to its exact base representation before AIR lowering on `-O1`, `-O2`, JIT, and XAO.

- **2.7 Affine and Borrowed Newtypes:** `!N` over FBIP bases, `&N` over any borrowable base, rewritten into internal affine/borrow wrappers preserving FBIP uniqueness. **2.8 Traits, `dyn`, Effects and Claims:** newtypes implement traits distinctly from their bases and join `(dyn Trait)` and effect polymorphism.
- **2.9 Proof Tools and Views:** refined newtypes attach implicit `requires`/`ensures` in `alien-verify`/`alien-lean`; `alien-render` maps them per target language. **2.10 Diagnostics (Exact Text):** pinned errors for cyclic newtypes, invalid type parameters, inadmissible predicates, `any -> refined newtype`.

## 3. Pillar B: Read-Only Borrows Inside Pure `par-let`

- **3.1 Why `par-let` Rejects Borrows Today:** each branch becomes `(lambda () e)` inside `(__xa_par_run (__xa_par_vec ...))`, tripping outer-capture rejection on `!T`/`&T`. **3.2 Why a Read-Only Borrow Across Branches Is Race-Free and Leak-Free:** pure branches cannot mutate borrowed containers or leak references past the join; the parent waits for all.
- **3.3 Static Rules:** `xa_comp_borrow.aln` checks each branch against the shared pre-`par-let` consumption state: outer `!T`/`&T` only in borrow positions; mutation, consumption, `setq`, returned references rejected.
- **3.4 Runtime and GC Invariants:** caller heap quiescent while parallel (`rt_w2p_pool_enter_steal`/`exit_steal`), thunks by pointer, results packed, FBIP re-verifies region ownership.
- **3.5 Idiomatic `&T` Views in `alien-render`:** Rust `&[T]`, C++20 `const std::vector<T>&`, TypeScript `readonly` / `Readonly<TypedArray>`, Python `Sequence`/`Mapping`; `compact` stays byte-exact.

## 4. Pillar C: Linear Length Arithmetic

- **4.1 Grammar, Canonical Form and Encoding:** linear expressions over naturals and length variables (`+`, `-`, constant `*`) normalize to sorted `c0 + sum(ci * vi)` as unambiguous `#L:` tags.
- **4.2 Budgets and Overflow:** bounded term counts and coefficient magnitudes keep normalization exact (no fixnum wrap).
- **4.3 Non-Negativity:** negative constant lengths fail statically; symbolic signature lengths get runtime `L >= 0` guards; unentailed results widen to unindexed vectors.
- **4.4 Transactional Unification:** per call, solve all length equations by one-variable elimination to fixed point, check divisibility/non-negativity, commit or roll back atomically.
- **4.5 Guards: Kinds and Presence, Then Anchors, Then Relations:** entry guards in that order, using exact non-wrapping generic arithmetic (`h.add`/`h.sub`/`h.mul`/`h.num.eq`).
- **4.6 Builtins:** length-tracked `vec-append`, `vec-push`, `vec-sub`, `vec-take`, `vec-drop`, `vec-tail` on all six families (`vec`, `i64-vec`, `f64-vec`, `u8-vec`, `i32-vec`, `f32-vec`) in the compiler, `alien-eval`, `alien-air-eval`.

### 4.7 Guard-Derived Bounds-Check Elimination

`src/xa_air_lower_h2l_lin.aln` learns linear length relations only on taken success edges of exact non-wrapping guards inside H2L (`xa-air-lin-cmp-fact`, rejecting wrapping `h.fx.*` ops), derives `len(p) >= len(q) + C` (`C >= 0`) to transfer `i < len(q) => i < len(p)` via `xa-air-lin-ub-closure`, and propagates across loops only when every back-edge passes the same dominating SSA value.

- **4.8 Cross-Unit Signatures and Proof Tools:** `#L:` descriptors in XIF1; linear facts discharged by Lean `omega` and the native Fourier-Motzkin kernel. **4.9 Diagnostics (Exact Text):** pinned for negative lengths, unsolvable/non-divisible constraints, out-of-budget expressions.

## 5. Pillar D: Closed-World `dyn` and Richer Predicates in the Proof Tools

- **5.1 Closed-World `(dyn Trait)` Model:** pure targets reaching `(dyn T)` enumerate all pack sites and impls in the closed program; case-split dispatch models in `alien-verify` and `alien-lean`.
- **5.2 Fail-Closed Rules (Exact Text):** fail closed whenever an external precompiled unit imports `T`'s module or publishes impls, `T` is exported in a non-whole-program input, or pack targets are undetermined.
- **5.3 Kernel-Refuted Negative Tests:** Lean kernel and native verifier reject unsound open-world or missing-impl `(dyn Trait)` claims.
- **5.4 Anonymous Inline Refinement Types:** `(x (T b pred ...))` and `-> (T r pred ...)` desugar to binder forms via capture-avoiding substitution.
- **5.5 `let` and `lambda` in Predicates:** scope-aware closedness, alpha-renaming, beta-reduction of `(funcall (lambda ...) ...)` preserving typed-parameter guards.

## 6. Pipeline Placement

`xa-nt-desugar-forms`, `xa-nt-collect-bases` before macro body collection; `xa-nte-stage` in `xa-infer-types-mod-core` after nominal checks, before AIR lowering; `xa-borp-*` in `xa_comp_borrow.aln`; `xa-air-lin-*` in H2L BCE.

## 7. XIF1 and XAO Separate Compilation

Publishes `__xa_newtype_meta`, `#L:` signatures, and closed-world trait provenance flags backward-compatibly.

## 8. Toolchain Parity (15 Native Tools and Stage-0)

All 15 native tools (`alien-compiler`, `alien`, `alien-fmt`, `alien-eval`, `alien-air-eval`, `alien-render`, `alien-verify`, `alien-lean`, `alien-link`, `alien-ir-verify`, `alien-test`, etc.) and `tools/bootstrap/stage0_vm.c`.

## 9. Stage-0 Module Plan and Size Headroom

New modules `xa_comp_newtype`, `xa_comp_nt_erase`, `xa_comp_vecn_lin`, `xa_comp_vecn_unify`, `xa_air_lower_h2l_lin` plus `xa_comp_borrow.aln` updates, synced across all 6 `COMPILER_MODULES` lists, `0` ratchet waivers.

## 10. Test and Verification Matrix

`tests/regress/` (`t21a_*`, `t21b_*`, `t21c_*`, `t21d_*`), tool self-tests, `Stage-2 == Stage-3`, `-O1 == -O2 == GC64K` parity, `make verify`.

## 11. Wave-T22 Porting Targets

Newtype, `par-let` borrow, and linear-length adoption in `lib/` and `examples/`.

## 12. Wave-T23 Performance Targets

BCE/newtype speedups on stdlib and ML/codec (continued by [`air-pareto-w13-design.md`](air-pareto-w13-design.md)).

## 13. Documentation Updates

[`docs/language-guide.md`](../../language-guide.md), [`docs/api-reference.md`](../../api-reference.md), [`docs/verification-and-security.md`](../../verification-and-security.md).

## 14. Non-Goals, Risks and Rejected Alternatives

Opaque module exports, runtime-boxed newtypes, inter-procedural `lins` BCE (later W13-C), open-world dynamic trait proofs.

## 15. Protected Files and Out-of-Scope Families

Crypto, OS, and frozen wire modules untouched.

## 16. Review Findings Map

Rounds 1-5 findings (`N-*`/`S-*`/`O-*`, `v2..v6`) resolved in the shipped implementation.
