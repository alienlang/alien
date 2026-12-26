# Wave-T18 Design: Structural and Exhaustive Matching, Effect-Polymorphic Traits with `dyn` Existentials, and Zero-Cost Borrows

Status: **Shipped / Archived Historical Design Record** (v3 unanimously approved and fully merged on `main` across `T18A..T18F2` plus `Wave-T19` codebase porting; see live language docs in [`docs/language-guide.md`](../../language-guide.md)).

- **Landed commits:** `T18A` (`652fc2cda`, `82fb29c23`), `T18B` (`7c40b769b`), `T18C` (`3977d24ac`), `T18D` (`deaf3cb35`), `T18E` (`aba5d9f5e`), `T18F1` (`1eda3fd69`), `T18F2` (`d2c3e82e5`), and `T19` Tracks 1-3 (`c41b93f2b`, `1045fe2f7`).
- **Landed compiler modules:** `src/comp/macro/xa_comp_mpat.aln`, `src/comp/types/xa_comp_mty.aln`, `src/comp/traits/xa_comp_tref.aln`, `src/comp/traits/xa_comp_trdyn.aln`, and `src/comp/types/xa_comp_borrow.aln` (plus `_t18b` tool shards).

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
- [10. Toolchain Parity (15 Native Tools and Stage-0)](#10-toolchain-parity-15-native-tools-and-stage-0)
- [11. Stage-0 Module Plan and Wave R0 Headroom](#11-stage-0-module-plan-and-wave-r0-headroom)
- [12. Test and Verification Matrix](#12-test-and-verification-matrix)
- [13. Wave-T19 Porting Targets](#13-wave-t19-porting-targets)
- [14. Documentation Updates](#14-documentation-updates)
- [15. Non-Goals, Risks and Rejected Alternatives](#15-non-goals-risks-and-rejected-alternatives)
- [16. Review Findings Map](#16-review-findings-map)

---

## 0. Decision Summary

- **Pillar A (Matching):** structural record patterns `(record (:k p) ...)` with `:opt` defaults, runtime-admissible type patterns `(: x T)`, exhaustive typed `match` over unions/ADTs/records, and optional-binding macros `if-some`, `when-some`, `if-match`, `when-match`.
- **Pillar B1 (Effect-polymorphic traits):** trait methods and impls parameterized by effect variables `!e` (monomorphized statically at zero runtime cost).
- **Pillar B2 (`(dyn Trait)` existentials):** object-safe trait existentials packed via `(pack-dyn Trait expr)` as fat pair/vtable handles with dynamic dispatch to object-safe methods.
- **Pillar C1-C3 (Borrows, Branch-Merge FBIP, List Closure):** lexical read-only borrows `(&T)` with `XAO8` borrow masks, branch-merge FBIP across `if`/`cond`/`match` arms (building on `18db3f48c`), and closure of heterogeneous-list negative claims.

---

## 1. Ground Truth: What Exists Today

Audited against baseline `68c9a1ec6` / `c855db90d` (168 `COMPILER_MODULES`) across `src/comp/macro/xa_comp_mac_match.aln`, trait lowering, uniqueness/FBIP, and heterogeneous list typing.

---

## 2. Pillar A: Structural Record Patterns, Type Patterns and Exhaustive Matching

Supports nested record patterns (`:opt` defaults wrapped in `(__xa_mdflt m k priors)`), type patterns `(: x T)` validated for representation disjointness (`(__xa_mchk sdx)`), union/ADT exhaustiveness checking (counting nested record/type patterns as refutable), and concise `if-some`/`when-some`/`if-match`/`when-match` macros.

---

## 3. Pillar B1: Effect-Polymorphic Traits

Extends trait headers, method signatures, and impls with effect variables `!e`, enforcing effect-row subsumption and monomorphizing concrete effect instantiations statically during trait Pass A/B.

---

## 4. Pillar B2: Object-Safe `dyn` Existentials

Enforces object-safety checks (receiver `self`, no static generic method params, no `Self` in return/non-receiver positions), represents `(dyn Trait)` values via `(pack-dyn Trait val)` pairing boxed receiver and immutable method-table tuple, and dispatches method calls cleanly across modules (later modeled closed-world in proof tools by [Wave-T21](wave-t21-design.md)).

---

## 5. Pillar C1: Lexical Read-Only Borrows

Adds `(&T)` parameter annotations preventing mutation, consumption, or escape past the call frame while allowing callers to pass `!T` without losing ownership (later extended into `par-let` by [Wave-T21](wave-t21-design.md)).

---

## 6. Pillar C2: Branch-Merge FBIP

Extends `xa-air-l-uniq-walk` (`18db3f48c` / `33083b177`) so affine uniqueness joins cleanly across `if`/`cond`/`match` branches where each branch consumes or preserves uniqueness consistently.

---

## 7. Pillar C3: Heterogeneous List Negative-Claim Closure

Tightens list element inference and negative-type checking so mixed-type list literals no longer pass unsound homogeneous list claims.

---

## 8. Pipeline Placement

Places `xa_comp_mpat`/`xa_comp_mty` around match expansion and typechecking, `xa_comp_tref`/`xa_comp_trdyn` inside trait Pass A/B, and `xa_comp_borrow` inside the affine/uniqueness checker.

---

## 9. XIF1 and XAO Separate Compilation

Records effect-polymorphic traits, object-safe `dyn` vtable signatures, and `XAO8` per-parameter borrow masks in separate-compilation interface metadata.

---

## 10. Toolchain Parity (15 Native Tools and Stage-0)

Achieved full parity across all 15 native tools (`alien-fmt`, `alien-eval`, `alien-air-eval`, `alien-render`, `alien-verify`, `alien-lean`, `alien-link`, etc.) and `tools/bootstrap/stage0_vm.c`.

---

## 11. Stage-0 Module Plan and Wave R0 Headroom

Added 5 Stage-0 compliant modules (`xa_comp_mpat`, `xa_comp_mty`, `xa_comp_tref`, `xa_comp_trdyn`, `xa_comp_borrow`) synced across all 6 `COMPILER_MODULES` lists with `0` size-ratchet waivers.

---

## 12. Test and Verification Matrix

Verified by `tests/regress/` (`t18a_*`, `t18b_*`, `t18c_*`), tool self-tests (`xaf-run-wave-t18*-self-tests`), `Stage-2 == Stage-3`, and `-O1 == -O2 == GC64K` parity.

---

## 13. Wave-T19 Porting Targets

### 13.1 Porting Status

Completed across Wave-T19 Tracks 1-3 (`c41b93f2b`, `1045fe2f7`): adopted record patterns, `if-some`/`when-some`, `&T` read-only borrows, branch-merge FBIP, and effect-trait/`dyn` showcases across `lib/` and `examples/`.

---

## 14. Documentation Updates

Updated [`docs/language-guide.md`](../../language-guide.md), [`docs/api-reference.md`](../../api-reference.md), and cross-linked from [`wave-t15-design.md`](wave-t15-design.md) and [`wave-t21-design.md`](wave-t21-design.md).

---

## 15. Non-Goals, Risks and Rejected Alternatives

First-class lifetime parameters, mutable borrows `&mut T`, and open-world dynamic trait proofs remained explicit non-goals.

---

## 16. Review Findings Map

Archived: Round 1 and Round 2 tripartite adversarial review findings (`### 16.1`, `### 16.2`) were resolved in v3 and merged on `main`.
