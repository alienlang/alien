# Alien Verification & Security

This page documents Alien's formal verification pipeline (contracts, Lean 4 extraction and model fidelity, the zero-dependency native certifying verifier, and proof-carrying E-graph optimization) together with its static effect/capability system, W^X + `seccomp-bpf` sandboxes, and authenticated TCP actor transport. For Alien's zero-dependency cryptography stack, primitive-by-primitive constant-time assurance matrix, and explicit security disclaimers (audit, FIPS, side-channel, and GC zeroization status), see **[Cryptography](CRYPTOGRAPHY.md)**.

> **Related docs:** [README](../README.md) · [Cryptography](CRYPTOGRAPHY.md) · [Language Guide](language-guide.md) · [API Reference](api-reference.md) · [CLI & Tooling](cli-and-tooling.md) · [Internals & Known Issues](internals.md) · [AIR Spec](AIR.md)

## Table of Contents

- [Why Formal Verification (and Why Lean 4)?](#why-formal-verification-and-why-lean-4)
  - [How Auto-Extracted Verification Catches Bugs (Example Workflows)](#how-auto-extracted-verification-catches-bugs-example-workflows)
  - [What Happens When Requirements Change?](#what-happens-when-requirements-change)
  - [Beyond Rust: What Alien Proves That a Borrow Checker Cannot](#beyond-rust-what-alien-proves-that-a-borrow-checker-cannot)
  - [Real Extracted Theorems in This Repository](#real-extracted-theorems-in-this-repository)
  - [Empirical Proof: Real Bugs Caught by Verification](#empirical-proof-real-bugs-caught-by-verification)
1. [Contracts & Inline Refinements](#1-contracts--inline-refinements)
2. [Mechanized Lean 4 Extraction & `alien --verify`](#2-mechanized-lean-4-extraction--alien---verify)
3. [Zero-Dependency Native Certifying Verifier (`--verify-native` / `alien-verify`)](#3-zero-dependency-native-certifying-verifier---verify-native--alien-verify)
4. [Proof-Carrying Parallel E-Graph Optimizer (`--opt` / `alien-opt`)](#4-proof-carrying-parallel-e-graph-optimizer---opt--alien-opt)
5. [Static Effect & Capability System (`!caps` / `!dyn`)](#5-static-effect--capability-system-caps--dyn)
6. [Hardened W^X Sandboxing (Tier 1 & Tier 2)](#6-hardened-wx-sandboxing-tier-1--tier-2)
7. [Authenticated Loopback TCP Actor Transport (`node-listen` / `node-connect`)](#7-authenticated-loopback-tcp-actor-transport-node-listen--node-connect)

---

## Why Formal Verification (and Why Lean 4)?

In plain terms, Alien's built-in verification lets you effortlessly get strong, machine-checked prevention for entire classes of bugs common in other languages (use-after-free, data races, integer overflow, SQL/HTML injection, out-of-bounds access, and broken business invariants) across **every possible input**, not just the few inputs unit tests happen to try. You do not need to know Lean or formal-methods theory to use it: write ordinary pure functions with short one-line contracts, and Alien's verifiers prove they hold automatically. When you see **"zero `sorry`"** in Alien's docs or output, it simply means every step of the proof was checked by a small mathematical kernel with zero unproven assumptions or skipped cases.

Most software engineers are used to catching bugs with **unit tests**, **fuzzing**, and **type checkers**. Formal verification solves a different problem: proving that a rule holds for **every possible input**, not just the inputs you tested.

- **Unit tests:**
  - **What It Guarantees:** Specific input/output examples pass.
  - **What It Can Still Miss:** Untested boundary values, rare combinations, or subtle bugs that tests written by the same author (or AI agent) share blind spots on.
- **Fuzzing / property tests:**
  - **What It Guarantees:** Thousands or millions of sampled inputs pass.
  - **What It Can Still Miss:** Rare edge cases (for example, a specific 64-bit boundary, deep AST shape, or rare branch condition) that random search never hits.
- **Formal verification (`--verify` / `--verify-native`):**
  - **What It Guarantees:** A mathematical proof that the property holds for **all** valid inputs, checked by a small independent proof kernel.
  - **What It Can Still Miss:** Bugs in the specification itself (if you specify the wrong requirement) or behavior outside the verified model (see [Model-Fidelity Policy](#model-fidelity-policy)).

### What Is Lean 4?

**Lean 4** is an open-source theorem prover and programming language. When Alien runs `alien --verify`, it translates your pure Alien functions and contracts into Lean 4 definitions and theorems, then asks Lean's small, independently audited type-checking kernel to verify every step of the proof. If any branch is missing, any assumption is unjustified, or any edge case can violate a postcondition, the kernel rejects it. A result with **`0 sorry`** means the proof has zero skipped steps and zero unproven holes.

### Why It Matters in Practice (Especially for AI Agents)

- **Closing the AI review gap**: AI coding agents can write thousands of lines of code and matching unit tests in minutes, but tests authored by the same agent can silently mirror the same misunderstanding. A proof kernel cannot be talked into passing a buggy branch.
- **Zero-cost safety invariants**: Proving bounds checks, non-negative quantities, exhaustive `match` handling, termination (`decreases`), and security-filter invariants eliminates whole bug classes statically while adding zero runtime overhead in release builds.
- **Trusting aggressive compiler optimizations**: With proof-carrying optimization (`alien-opt --emit-lean-proof`), the optimizer emits a machine-checkable proof that each algebraic rewrite preserves the original program's behavior.

### Why Verification Is Practical in Alien (Unlike C, Rust, Go, or Python)

Formal verification has historically been expensive in mainstream languages because you must manually model mutable memory, pointer aliasing, framing conditions (proving a write to `A` did not corrupt `B`), and signed-integer undefined behavior before you can prove anything about your actual logic.

Alien removes that overhead by construction:

- **Strictly immutable & pure by default**: A pure Alien function behaves directly like a mathematical function, with no mutable globals or hidden side effects.
- **Managed GC & exact integers**: No raw pointer arithmetic, no manual `malloc`/`free`, and no signed `int64_t` overflow undefined behavior.
- **1-to-1 mechanical extraction**: `alien-lean` translates unmodified pure Alien code straight into Lean 4 in a few milliseconds (the median `extraction_ms` is recorded in [`verif_results.json`](../bench/verify/verif_results.json)). On the Workload 5 benchmark, verifying the same 7 theorems takes **4.99x less handwritten proof code** (`103` vs `514` LOC) and **53x fewer manual preconditions** (`1` vs `53`) than C11.

### How Auto-Extracted Verification Catches Bugs (Example Workflows)

A fair question from any engineer seeing automatic Lean extraction is: *"If the Lean code and theorems are generated automatically from my Alien file, wouldn't a buggy code change just change the generated theorem too?"*

No, because Alien separates the **specification** (what must hold) from the **implementation** (how it is computed) in two complementary workflows:

#### Workflow 1: Contract-Guarded Refactoring (Zero Handwritten Lean)

Suppose an engineer or AI agent maintains a billing helper whose contract guarantees the remaining balance stays in `[0, balance]` for every non-negative input ([`debit-safe`](../bench/verify/contracts_demo.aln#L41) in [`bench/verify/contracts_demo.aln`](../bench/verify/contracts_demo.aln)):

```lisp
;; Contract (spec): balance >= 0 and spend >= 0 implies 0 <= result <= balance
(def debit-safe ((balance i64 (>= balance 0)) (spend i64 (>= spend 0)))
    -> (i64 (and (>= result 0) (<= result balance)))
  (if (> spend balance) 0 (- balance spend)))
```

`alien --verify-native` checks the postcondition with Alien's native proof kernel. `alien --verify` generates and checks a Lean 4 theorem like [`debit_safe_spec`](../bench/verify/contracts_demo.lean#L2155). Neither route requires handwritten proofs for this example.

Now suppose an agent simplifies or refactors the body and accidentally drops the overdraft guard:

```lisp
;; Same contract on the signature, buggy body:
(def debit-safe ((balance i64 (>= balance 0)) (spend i64 (>= spend 0)))
    -> (i64 (and (>= result 0) (<= result balance)))
  (- balance spend))
```

Ordinary unit tests with normal inputs like `(debit-safe 100 30) => 70` and `(debit-safe 50 50) => 0` still **pass**. Because the contract on the signature did not change, the generated theorem still demands `0 <= result <= balance` for **all** `balance >= 0` and `spend >= 0`, so both verifiers immediately catch the bug:

```bash
# Fast zero-dependency native verifier (compile + verify)
build/alien --file debit_bug.aln --verify-native --json
# => {"ok":false,"stage":"verify-native","kind":"runtime_error","fn":"debit-safe","error":"alien-verify: error: Verification failed: could not prove ensures in debit-safe","rc":1,...}

# Lean 4 kernel check
build/alien --file debit_bug.aln --verify --json
# => {"ok":false,"stage":"verify","kind":"runtime_error","fn":"","error":".../verify.lean:<line>:<column>: error: unsolved goals","rc":1,...}
```

In code review and CI, a reviewer only needs to verify that the one-line contract signature was not weakened rather than auditing every branch of a complex body refactor.

#### Workflow 2: Separate Locked Spec Files (High-Assurance Code)

For critical subsystems (parsers, compilers, authorization checks, financial ledgers), keep the theorems in a **separate `.lean` file** (protected by CODEOWNERS or CI rules) that imports the auto-extracted definitions. This is how Alien itself verifies [`bench/verify/verif_targets.aln`](../bench/verify/verif_targets.aln):

1. An agent freely rewrites or optimizes the Alien implementation ([`verif_targets.aln`](../bench/verify/verif_targets.aln)).
2. `build/alien-lean` mechanically re-extracts the body into [`bench/verify/alien_extracted.lean`](../bench/verify/alien_extracted.lean) in `~4–6 ms`.
3. Lean 4 checks the untouched spec file [`bench/verify/alien_proofs.lean`](../bench/verify/alien_proofs.lean) against the new extracted definitions.

Even if an agent completely changes an algorithm or introduces a subtle bug on one rare AST shape, the external theorem file cannot be silently weakened by editing `.aln` code, and Lean rejects the change.

### What Happens When Requirements Change?

A common concern is that formal checks will become tedious whenever product requirements change. In practice, Alien avoids proof churn through three design choices:

- **Inline contracts update in one line, with zero proof maintenance**: Changing a rule on an auto-verified function (for example, allowing `debit-safe` to overdraft down to `-100` instead of `0`) is a single-line edit on the signature (`(>= result 0)` -> `(>= result -100)`), comparable to updating a type annotation in Rust or TypeScript. Both `--verify-native` and `--verify` re-prove the updated function automatically.
- **Failed checks become a precise refactoring checklist**: When a requirement changes, the verifier immediately flags every **caller** whose own contract relied on the old guarantee (such as a downstream function assuming `debit-safe` is never negative), rather than letting stale assumptions slip into production or forcing you to rewrite brittle mock fixtures.
- **Opt-in and gradual by design**: Contracts are completely optional. Put inline contracts on invariants that should hold across refactors (bounds, non-negativity, valid state transitions, non-zero divisors), skip them on rapidly churning glue code, and reserve separate handwritten `.lean` spec files (Workflow 2) for stable, high-stakes core subsystems (parsers, ledgers, security boundaries, compiler passes). If a change temporarily moves a property beyond automatic tactics (such as nonlinear arithmetic), you can keep the auto-provable part in the contract and check the rest with `--check-contracts` or unit tests.

### Beyond Rust: What Alien Proves That a Borrow Checker Cannot

Rust is widely respected for compile-time safety, and its borrow checker genuinely prevents use-after-free and data races in safe code. However, memory safety is only the floor, not functional correctness:

- **Memory safety without `unsafe`:**
  - **Rust (Borrow Checker):** Proven in safe subset ([`mini_alien.rs`](../bench/mini_alien.rs) still needed 2 `unsafe` blocks, 9 FFI sites, 124 `mut` bindings, 10 `RefCell`s, 1 raw-pointer dereference: **146** static hazards)
  - **Alien (`--verify-native` / `--verify`):** Guaranteed by strict immutability + managed GC (**0** static hazards in [`mini_alien.aln`](../bench/mini_alien.aln))
- **Pure-by-default effect isolation:**
  - **Rust (Borrow Checker):** No (any `fn` can perform I/O, mutate statics/interior state, or call FFI)
  - **Alien (`--verify-native` / `--verify`):** Statically enforced across modules (`!io`, `!fs`, `!net`, `!exec`, `!actors`, `!jit`, `!try`, `!dyn`)
- **Array / vector bounds without runtime panics:**
  - **Rust (Borrow Checker):** Runtime bounds checks panic on out-of-bounds access
  - **Alien (`--verify-native` / `--verify`):** Provable in-bounds indexing via `requires` / refinements ([`set_len_spec`](../bench/verify/contracts_demo.lean#L2302), [`ref_set_same_spec`](../bench/verify/contracts_demo.lean#L2325)) with zero runtime panic
- **Arbitrary postconditions & business invariants:**
  - **Rust (Borrow Checker):** Runtime `assert!` / `debug_assert!` or unit tests only
  - **Alien (`--verify-native` / `--verify`):** Automatically proved for **all inputs** via `--verify-native` or Lean 4 (`0 sorry`)
- **Termination of recursive functions:**
  - **Rust (Borrow Checker):** Not checked (infinite loops compile)
  - **Alien (`--verify-native` / `--verify`):** Kernel-checked via `(decreases ...)` ([`countdown_spec`](../bench/verify/contracts_demo.lean#L2376))
- **Proof-carrying optimizer rewrites:**
  - **Rust (Borrow Checker):** Trusted LLVM backend (miscompilations are unchecked)
  - **Alien (`--verify-native` / `--verify`):** 53/53 E-graph laws kernel-checked + live Lean 4 [`AlienOptCert`](../tools/opt/xa_opt_lean.aln#L980) certificates
- **Direct 1-to-1 Lean 4 extraction:**
  - **Rust (Borrow Checker):** Requires heavy external translation pipelines (e.g. Charon/Aeneas) and ownership modeling
  - **Alien (`--verify-native` / `--verify`):** Built into the compiler (`~4–6 ms`, zero Mathlib)

### Real Extracted Theorems in This Repository

Every link below points to real Lean 4 proofs checked with `0 sorry` and `0 sorryAx`:

- ****Auto-extracted "freebie" contract proofs** *(0 lines handwritten Lean)*:**
  - **Source `.aln`:** [`bench/verify/contracts_demo.aln`](../bench/verify/contracts_demo.aln)
  - **Lean 4 File:** [`bench/verify/contracts_demo.lean`](../bench/verify/contracts_demo.lean)
  - **Auto-Proved / Checked Scope:** **13/13** auto-discharged `theorem *_spec` proofs ([`unwrap_positive_spec`](../bench/verify/contracts_demo.lean#L2083), [`score_result_spec`](../bench/verify/contracts_demo.lean#L2106), [`clamp_spec`](../bench/verify/contracts_demo.lean#L2129), [`debit_safe_spec`](../bench/verify/contracts_demo.lean#L2155), [`abs_val_spec`](../bench/verify/contracts_demo.lean#L2181), [`max2_spec`](../bench/verify/contracts_demo.lean#L2207), [`half_nonneg_spec`](../bench/verify/contracts_demo.lean#L2233), [`list_empty_len_spec`](../bench/verify/contracts_demo.lean#L2256), [`make_len_spec`](../bench/verify/contracts_demo.lean#L2279), [`set_len_spec`](../bench/verify/contracts_demo.lean#L2302), [`ref_set_same_spec`](../bench/verify/contracts_demo.lean#L2325), [`list_nonneg_spec`](../bench/verify/contracts_demo.lean#L2348), [`countdown_spec`](../bench/verify/contracts_demo.lean#L2376)); also passes `--verify-native` (`93` VCs, `67` kernel certs; `~7 ms` standalone `alien-verify`).
- **Mechanically extracted compiler/evaluator targets:**
  - **Source `.aln`:** [`bench/verify/verif_targets.aln`](../bench/verify/verif_targets.aln)
  - **Lean 4 File:** [`bench/verify/alien_extracted.lean`](../bench/verify/alien_extracted.lean) + [`bench/verify/alien_proofs.lean`](../bench/verify/alien_proofs.lean)
  - **Auto-Proved / Checked Scope:** **8** universal theorems ([`opt_factor_sound`](../bench/verify/alien_proofs.lean#L20), [`opt_cancel_sound`](../bench/verify/alien_proofs.lean#L28), [`env_get_put_same`](../bench/verify/alien_proofs.lean#L36), [`env_get_put_other`](../bench/verify/alien_proofs.lean#L40), [`pure_audit_rejects_defvar`](../bench/verify/alien_proofs.lean#L51), [`pure_audit_rejects_setq`](../bench/verify/alien_proofs.lean#L56), [`list_rev_acc_spec`](../bench/verify/alien_proofs.lean#L61), [`list_rev_involutive`](../bench/verify/alien_proofs.lean#L80)) directly over extracted Alien code (`103` LOC / `1` hypothesis vs C11's `514` LOC / `53` hypotheses in [`c_model_proofs.lean`](../bench/verify/c_model_proofs.lean)).
- **Built-in self-test auto-proofs:**
  - **Source `.aln`:** [`tools/xa_lean.aln`](../tools/xa_lean.aln) & [`tools/xa_verify.aln`](../tools/xa_verify.aln)
  - **Lean 4 File:** Live kernel checks on every `make test`
  - **Auto-Proved / Checked Scope:** **38** Lean 4 self-test blocks (`alien-lean --self-test`, incl. auto-discharged contract/`decreases` theorems, Wave-T7 through Wave-T18 + borrow-erasure checks, and byte-exact models) + **32** native verifier suites (`alien-verify --self-test`), including traits, refinements, typed ADT `match` binders, and rejection checks for invalid contracts and proof certificates.
- ****Core Security & Runtime Suites** (`make verify`):**
  - **Source `.aln`:** Compiler, runtime, optimizer & macro modules
  - **Lean 4 File:** [`alien_security_invariants.lean`](../bench/verify/alien_security_invariants.lean) (140), [`alien_opt_rules.lean`](../bench/verify/alien_opt_rules.lean) (159, 53/53 laws), [`alien_macro_proofs.lean`](../bench/verify/alien_macro_proofs.lean) (86), [`alien_compiler_proofs.lean`](../bench/verify/alien_compiler_proofs.lean) (57), [`alien_actor_sandbox_proofs.lean`](../bench/verify/alien_actor_sandbox_proofs.lean) (45), [`alien_gc_hamt_proofs.lean`](../bench/verify/alien_gc_hamt_proofs.lean) (25)
  - **Auto-Proved / Checked Scope:** **512** kernel-checked theorems covering fixnum tagging, capability isolation, FBIP uniqueness, `with-arena`, AVX2 lane equivalence, `seccomp-bpf` [Invariant 9](../bench/verify/alien_security_invariants.lean#L3221), 2-gen Cheney GC, 32-way HAMT persistence, x86-64 encoder bounds, and macro hygiene.

### Empirical Proof: Real Bugs Caught by Verification

Verification in Alien is not theoretical: the repo's verification passes have caught real compiler, GC-root, GPU kernel, and specification bugs during active development. Below are concrete, in-tree examples grouped by verification layer:

- ****GPU SMEM & Barrier Verifier** ([`lib/ml/gpu_bank_check.aln`](../lib/ml/gpu_bank_check.aln), [`lib/ml/gpu_verify.aln`](../lib/ml/gpu_verify.aln)):**
  - **Real Issue Caught:** Caught **32-way / 16-way shared-memory bank conflicts** in [`flash-attn-fwd-kernel`](../lib/ml/flash_attn.aln#L55) and `flash-attn-bwd-kernel` (`lib/ml/flash_attn.aln`), as well as PTX 7.x `f64` ISA mismatches (`rsqrt-approx` / `exp2-approx` / `log2-approx`), divergent barriers, un-awaited `cp.async`, and OOB SMEM indexing.
  - **Resolution & Locked Regression:** Added odd SMEM row-stride padding (`head-dim + 1` when even) in [`lib/ml/flash_attn.aln`](../lib/ml/flash_attn.aln), verified down to **1-way conflict-free, 0 OOB** in [`tests/ml/m8_formal_proofs_test.aln`](../tests/ml/m8_formal_proofs_test.aln).
- ****x86-64 IR & GC-Root Verification** ([`tools/xa_ir_verify.aln`](../tools/xa_ir_verify.aln), post-RA checkers):**
  - **Real Issue Caught:** During x86-64 Round-4 hot-cold codegen optimization (`1402b12`), GC-root verification surfaced an **uninitialized GC-root slot** on hot paths entering `.Lhc_` bridges, where a major GC could scan garbage as a tagged pointer.
  - **Resolution & Locked Regression:** Added forward must-def/may-def analysis ([`xa-be-x64-ccw-def-fix`](../src/xa_be_x64_opts_b.aln#L1832)) ensuring every bridge nil-initializes non-definitely-defined GC slots, locked with [`tests/regress/r4_x64_ccw_undef_root_gc.aln`](../tests/regress/r4_x64_ccw_undef_root_gc.aln).
- ****AIR-L Optimization & Dynamic GC Liveness** ([`tools/xa_ir_verify.aln`](../tools/xa_ir_verify.aln)):**
  - **Real Issue Caught:** Caught unsafe diamond-fusion edges across `ptr` / `unique` / `young` / `arena` / pinned `h.refine` prefixes (`e377d5d`), unmodeled below-window float/SIMD stack slots under dynamic `-O2` GC slot-count liveness (`8bc0ff3`, `e529c06`), and dead kind-contradicted guards rejected by ACR post-RA checks.
  - **Resolution & Locked Regression:** Forced **17 verifier-backed safety gates** in [`xa-air-opt-l-fuse-diamonds-core`](../src/xa_air_opt_airl_b.aln#L2650) (`xa-air-opt-st-w8-fd-gates-p`), exact below-window slot tracking in [`tools/xa_ir_verify.aln`](../tools/xa_ir_verify.aln), and `33,693/33,693` ELF-vs-GAS exact encoding checks whenever GNU `as`/`objdump` are installed.
- ****Lean 4 & Native Contract Proofs** ([`tools/xa_lean.aln`](../tools/xa_lean.aln), [`tools/xa_verify.aln`](../tools/xa_verify.aln)):**
  - **Real Issue Caught:** Formalizing and auditing the 35 Lean 4 theorems for the M9 PagedKV Radix manager ([`lib/ml/verify_paged_kv.aln`](../lib/ml/verify_paged_kv.aln), [`lib/ml/verify_infer.aln`](../lib/ml/verify_infer.aln)) forced explicit fixnum-overflow, refcount, reclamation, and prefix-cache isolation guards in [`lib/ml/kv_pager.aln`](../lib/ml/kv_pager.aln), and exposed weakened/vacuous theorem predicates during review.
  - **Resolution & Locked Regression:** Hardened [`lib/ml/kv_pager.aln`](../lib/ml/kv_pager.aln) and locked all 35 `0 sorry` theorems alongside the 320-step invariant fuzzer in [`tests/ml/m9_formal_infer_test.aln`](../tests/ml/m9_formal_infer_test.aln).
- ****Fail-Closed Verifier Hardening** (negative self-test suites):**
  - **Real Issue Caught:** Adversarial audits also caught real soundness holes in earlier versions of the verifiers themselves: `:when` guard extraction (`0141229`), jump-table and GC-root tracking in [`tools/xa_ir_verify.aln`](../tools/xa_ir_verify.aln), and branch `cp.async` state merging in [`lib/ml/gpu_bank_check.aln`](../lib/ml/gpu_bank_check.aln) (`9389dce`).
  - **Resolution & Locked Regression:** Every soundness bug became a permanent negative self-test (`1,055` x86-64 and `551` AArch64 rejected IR faults in `alien-ir-verify --self-test`, refuted Lean 4 cases in `alien-lean --self-test`, and negative GPU/contract checks in `m8_formal_proofs_test.aln` and `alien-verify --self-test`).

**What works best in practice:**

- **Highest immediate bug-catching ROI:** low-level automated verifiers ([`alien-ir-verify`](../tools/xa_ir_verify.aln), post-RA CFG/register-allocation checkers, and [`gpu_bank_check`](../lib/ml/gpu_bank_check.aln) / [`gpu_verify`](../lib/ml/gpu_verify.aln)) catch real GC-root, ABI, encoding, barrier, and shared-memory bugs automatically on every build without writing any manual specs.
- **Highest long-term assurance ROI:** Lean 4 extraction (`--verify`) and `--verify-native` pay off most when they force explicit invariants on high-stakes subsystems (compilers, pagers, schedulers, ledgers) and act as a permanent anti-regression lock across refactors, paired with differential fuzzing (`alien-fuzz`) and adversarial review for I/O, protocols, and runtime code.

### How Tests and Verification Work Together

Formal verification complements tests rather than replacing them:

- Use **formal verification** (`--verify-native` in fast local/CI loops, `--verify` with Lean 4 for high-assurance gates) to lock down core pure logic, invariants, parsers, bounds, security filters, and compiler/optimizer rules across all inputs.
- Use **unit and integration tests** to check real I/O, network protocols, end-to-end UX, performance, and whether your contracts actually match what users want.

---

## 1. Contracts & Inline Refinements

Alien supports both **block contract clauses** and **inline parameter/return refinements** directly on function definitions:

- **Block clauses**: `requires` (precondition), `ensures` (postcondition), and `decreases` (termination measure).
- **Inline refinements**: `(x i64 (> x 0)) -> (i64 (>= result 0))` attaches predicates directly to typed parameters and return types.
- **Refinement types and refinement aliases**: `(i64 p (and (>= p 1) (<= p 65535)))` is a type in its own right, nameable as `(type Port (i64 p ...))`, chainable as `(type PrivPort (Port p (<= p 1023)))`, and usable in a parameter, a return type, a `struct` field or a `data` variant field. Every use expands into the same precondition and postcondition obligations as a handwritten inline refinement, so one declaration carries the invariant to every site instead of being restated there (see [Language Guide: Refinement Type Aliases & Field Invariants](language-guide.md#refinement-type-aliases-type-with-a-binder)).
- **Field invariants are closed over**: a refined `struct` or `data` field is enforced on the generated constructor and on every `-with-` updater, and `vec-set` is rejected fail-closed on any value whose static type is a declared `struct` or `data` type, or a union containing one, so no path builds or mutates such a record around its invariant and a field invariant cannot be forged. Use a constructor or `<Struct>-with-<field>` instead. Chained aliases conjoin their predicates by capture-avoiding substitution, and an alias cycle fails closed.
- **`match` binders carry field invariants (Wave-T14-1)**: `alien --verify` models a refined `data` field (a refined alias, an inline refinement, or a closed symbol union, also as a generic type argument such as `(Result Port str)`) as a Lean subtype, so a `match` binder on that field proves the invariant, and every typed constructor call must prove its argument. Code the Lean model never extracts fails closed instead: a top-level expression or an effectful function that names a proof-carrying or refined constructor, struct maker or updater, a function whose signature carries such a field or that has a precondition (`(pl (Tcp (- 0 5)))` at top level, including a `recv-match` `:after` expression), or a raw `vec-set`/`put`, is rejected. So is an untyped function that builds such a value (a constructor of a generic ADT counts once any signature or field instantiates it with a refined argument) or uses `vec-set`/`put`, and a function returning such a type whose typed model cannot be extracted. A declaration's own type parameters shadow same-named refinement aliases in its fields. `alien --verify-native` applies the same field invariants to `match` binders, rejects top-level forms outright, treats a struct or ADT as invariant-carrying when any nested field is, rejects `vec-set`/`put` in effectful code of such a program, and rejects passing an unvalidated value (a container element, say) into a call, constructor, maker or updater slot that stores such a type unless it is a `match` binder of a validated scrutinee.
- **Container elements and records (Wave-T18D)**: a refined element type in `(list Port)`, `(vec Port)`, `(pvec Port)` or `(map K Port)` on a parameter or return is checked element by element under `--check-contracts`, and writes (`vec-set`, `put`, `map-put`, `pvec-set`, `pvec-push`) into a binder declared with such a type check the written element. `alien --verify-native` assumes a universal element fact (`forall x in xs. P x`) at callee entry, proves it at every call site, return, construction and write, and yields the element fact on bounds- or presence-guarded reads; it fails closed on refined map keys, nested refined containers, refined containers in `let` / `lambda` annotations, fields and aliases, and on unrefined or unknown containers passed to a refined parameter. `alien --verify` models the same quantifiers in Lean (`aAllList`, `aAllVec`, `aAllPvec`, `aAllMapVals`, with proof obligations on every write through `aVecSetChecked` / `aMapPutChecked`), including container aliases (`(type PortList (list Port))`); a refined-container `vec-set` / `put` needs a proven in-bounds index, and nested refined containers, refined map keys, inline element specs, `pvec` element indexing and `fx*` operations inside a refinement predicate (which trap at run time outside the fixnum range) fail closed. `alien-verify` models the negative-index wrap of `vec-get-or` / `pvec-get-or` exactly and requires `0 <= i < len` for every other refined-container index. A refined record field (`(record (:host str) (:port Port))`) is a record-invariant hypothesis (`aIsRecRef_<h>`) only where every call site and return proves it; a top-level, effectful, untyped, `law`, `any`-cast or generic forgery path and a refined record nested inside another type fail closed. An open record (`(record (:host str) (:port i64) &open)`) supports `get`, `get-or`, `has`, `put` and optional-key `del` on declared keys in both tools, preserving unknown extra keys (no key-count conjunct, an opaque rest in `alien-verify`), while `map-keys`, `map-vals`, `len`, dynamic keys and undeclared keys stay fail-closed. Self-tests carry positive theorems and kernel-refuted negatives for each case (bad element in `(list Port)`, `vec-set` of a bad element, `:port 0` into a refined-record callee, an extra key assumed absent on an `&open` record), and `bench/verify/t18_neg_*.lean` are expected-failure proof jobs of `make verify`.
- **Closed-world `(dyn Trait)` (Wave-T21)**: both proof tools model a pure target that reaches `(dyn T)` by closing the world. Every `(pack-dyn T e)` in the verified input (dead code, impl bodies, trait default methods, type-alias predicates, `law` bodies and top-level forms included, following the compiler's lexical shadowing) contributes the statically determined type of `e`; a pack at a type parameter bounded by `T` contributes every impl of `T`. Each `dyn` type becomes a generated variant type over exactly that closed set, implementing `T` and its supertraits with one total dispatcher per method, so every `dyn` value (two parameters `d1` and `d2` included) gets its own symbolic variant and a contract assuming two values dispatch alike is refuted. In Lean each `dyn` type is an `inductive` whose constructors are named by the module-qualified, z-encoded packed type. Shapes outside the model fail closed with fixed texts: an undetermined pack operand (D1), an unresolved type parameter or an unmatched instance (D2), a reached `dyn` with no pack site (D3), an impure packed method under the `dyn` type's effect variance (D4), a packed type containing a `dyn`, `fn` or `any` value (D5), an exported trait in an input without `main` (D6), a precompiled unit that may pack the trait (D7), recursion through a dispatcher without a `decreases` clause on every member (D8), and more than 256 case splits in one function or 64 packed types (D9). `--verify` and `--verify-native` refuse `--no-typecheck`, since the closed-world argument relies on the type checker having checked every pack site and `dyn` flow (and on `dyn` opacity). `make verify` regenerates the kernel-refuted negatives live through `alien-lean` and checks each next to a companion `decide` proof of the claim's negation on a concrete packed value and a positive twin.
- **Anonymous inline refinements and `let` / `lambda` predicates (Wave-T21)**: `(x (i64 p (> p 0)))`, `(x (? (i64 p (> p 0))))` and `-> (i64 r (>= r 0))` are accepted in parameter and return position by both proof tools (a predicate may mention its binder, every parameter, `result` in a return, and its own `let`-bound names), and refinement predicates may bind names with pure `let` / `let*` and reduce `(funcall (lambda (p ...) body) a ...)`, a typed lambda parameter keeping its kind test. Every predicate-local name is renamed to a fresh `__xa_rf<k>` before substitution, so `(type Small (i64 x (let ((y 5)) (< x y))))` used on a parameter named `y` cannot capture it; user binders spelled with the reserved `__xa_` prefix are rejected. A refinement nested inside a container or a `let` / `lambda` annotation (R1), any other `lambda` (R2) and an impure or unmodelled operation in a predicate (R3) fail closed.

### Runtime & Static Semantics

- **Refinement aliases and field invariants**: a refined type alias (`(type Port (i64 p (and (>= p 1) (<= p 65535))))`)
  and a refined `struct` / `data` field desugar into exactly these inline refinements before contract lowering, so a
  refined parameter becomes a `requires`, a refined return an `ensures`, and a refined field the `requires` of its
  constructor and updater plus the `ensures` of its accessor. Standalone `alien-lean`, `alien-verify`, and `alien-eval`
  all accept and check refined type aliases and field invariants. See
  [Refinement Type Aliases](language-guide.md#refinement-type-aliases-type-with-a-binder).

- **Zero overhead by default**: Contract predicates are erased in ordinary builds unless **`--check-contracts`** is passed, which inserts runtime precondition/postcondition assertions on both targets (`x86-64-linux` and `aarch64-linux`).
- **`ensures` sees `!T` parameters at entry**: under `--check-contracts`, an `ensures` that names a uniquely owned (`!T`) parameter reads the value the parameter had on entry. When the body may update that parameter in place (a `put`, `*-set` or `strbuf-push-*!` update, an in-place SIMD or beam builtin such as `f64-beam-reset` or `f32-vec-dot-rows`, or a `!T` callee argument), it works on a private copy (a `!strbuf` is cloned into a fresh builder). A parameter the body only reads or moves is never updated in place, even through an `if`, `cond` or `let` join.
- **Automated proof discharge**: Under `alien-lean` and one-command `alien --verify [--opt] [--json]` (or `alien --verify-native`), contracts, inline refinements, and `decreases` clauses are automatically discharged (`0 sorry` in Lean 4), including:
  - Provable bounds enforcement on packed vectors ([`i64-vec`](api-reference.md#packed-i64-vec-7), [`i32-vec`](api-reference.md#packed-8-wide-avx2-i32-vec-9), [`u8-vec`](api-reference.md#packed-32-wide-avx2-u8-vec-11), [`f32-vec`](api-reference.md#packed-8-wide-avx2-f32-vec-10)).
  - Exhaustiveness of guarded and ADT `match` expressions.
- **Macro pruning preservation**: Private helpers (`def-`) that carry contracts or refinements are never pruned after macro expansion.
- **Traits & constrained generics**: Contracts and inline refinements on `impl` methods and constrained generic functions (`trait` / `impl`, `(def (f (a Ord) ...) ...)`) are checked per monomorphized concrete instantiation, just like ordinary concrete functions. Each one is proved by its own extracted theorem, `__xat_impl_<trait>_<type>_<method>_spec` for an `impl` member and `<fn>__xat_<type>_spec` for an instance of a constrained generic, and both count as user contract proofs in the `--verify` proof-count gate, so a contract whose theorem the extractor could not emit fails the run instead of being silently dropped.
- **Supertraits, default methods & parameterized impls**: A `:super` clause adds no proof obligation of its own; it is discharged structurally by requiring the supertrait's `impl` to exist before the subtrait's is registered, so the supertrait methods a constrained generic calls resolve to already-verified concrete functions. A default trait method is verified once per instantiation that inherits it, under the same `__xat_impl_<trait>_<type>_<method>_spec` name as a written member, so inheriting a default never drops a contract. A parameterized `impl` is verified per element instantiation (`(Ord (list i64))` and `(Ord (list str))` are separate theorems), and its element-constraint resolution is part of monomorphization, so no dictionary or dispatch indirection reaches the model.
- **Module-scoped trait verification**: `(trait ...)` and `(impl ...)` written inside a `(module m ...)` body take the canonical identity `m/Name` (and methods `m/method`) and preserve whole-program coherence across modules and `.xao` units. Both `alien-verify` and `alien-lean` flatten module-scoped traits and impls under their canonical `m/Name` identity and verify their monomorphized instances and contracts just like top-level traits.
- **`fx` operands across calls**: the `fx` family (`fx+`, `fx<`, `fx=`, ...) traps on a non-fixnum operand, so an operand is accepted only where the 61-bit fixnum range is static. A declared `i64` parameter qualifies, and so does a call to a function declared `-> i64`: the runtime range-guards a typed `i64` return (`i64 overflow: value is outside the 61-bit i64 range`), so such a call either fails or yields a fixnum. This is what lets a monomorphized instance body such as `(if (fx> (cmp x y) 0) x y)` carry a contract.

Both trait cases together, as one verified program:

```lisp
(trait (Ord a) (cmp ((x a) (y a)) -> i64))
(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (ensures (= result 0)) 0))
(def (mx (a Ord)) ((x a) (y a)) -> a (ensures (equal result y)) (if (fx> (cmp x y) 0) x y))
(def main () -> i64 (mx 3 7))
```

```bash
build/alien --file traits.aln --verify
# [VERIFIED] traits.aln (SHA-256 ...): pure --caps none OK, Lean 4 kernel exit=0, contracts=2, theorems=2, sorry=0
```

Both declared contracts are proved: `__xat_impl_ord_i64_cmp_spec` for the `impl` member and `mx__xat_i64_spec` for the single monomorphized instance. Weakening either `ensures` to a false predicate (`(= result 1)` on the member, `(equal result x)` on the generic) makes the Lean 4 kernel reject the program.

---

## 2. Mechanized Lean 4 Extraction & `alien --verify`

`build/alien-lean` ([`tools/xa_lean.aln`](../tools/xa_lean.aln)) translates unmodified pure-by-default Alien programs directly into **self-contained, zero-`partial`, zero-Mathlib Lean 4** in **`~4–6 ms`** (`6.34 ms` recorded in [`bench/verify/verif_results.json`](../bench/verify/verif_results.json)).

```bash
# Extract pure Alien to Lean 4
build/alien --file bench/verify/verif_targets.aln --lean --out /tmp/out.lean --stats

# One-command pure compilation + Lean 4 extraction + Lean 4 kernel check
build/alien --verify --file app.aln --opt --json

# Standalone extractor self-test (proves kernel checks & rejects wrong values)
build/alien-lean --self-test
```

### What Gets Extracted

- `data` definitions -> native Lean 4 **`inductive`** types
- `struct` definitions -> native Lean 4 **`structure`** types
- `match` expressions -> native Lean 4 **`match`**
- [`par-let`](api-reference.md#zero-capability-pure-concurrency) -> direct pure Lean 4 extraction
- Typed scalar `def` -> native **`_typed`** Lean definitions
- `(type ...)` aliases (cycle-checked and arity-checked expansion), explicit function-level type and effect parameters `(def (name a b !e) ...)`, parameterized/unique containers `(pvec T)`, `(!vec T)`, `(!map K V)`, and 3-arg `(fn (A ...) R eff)` type validation (rejecting nested `!`, undeclared `!e`, `!e` in `struct`/`data`/`type` headers, and invalid type arguments)
- Nullable `(? T)` (collapsing `(? (? T))`, `AVal` runtime guards), closed unions `(or T1 T2 ...)` (verified as guarded `AVal` disjunctions over the alternatives), typed `&rest (xs (list T))` (extracted as a `List AVal` list-valued tail parameter), fixed-arity `(tuple T1 T2 ...)` (`AVal.vec` exact length `N` guard), statically checked `(values T1 T2 ...)` and typed `bind`/`mv-let` (enforcing single-value vs multi-value boundaries and `AVal` guards; rejecting `!` unique binders), and typed `lambda` (`AVal` parameter and return guards with distinct closure tags; rejecting `!` unique params/returns)
- Effect-parameterized `struct`/`data`/`type` headers and length-indexed vectors are both **erasable annotations**: an effect argument (`(Router !io)`) has no value representation and leaves the verified value model identical to `(Router !pure)`, while `(vec T N)` and `(i64-vec N)` .. `(u8-vec N)` keep their unindexed representation and only add an entry length check, so no proof obligation is widened or dropped by either form
- A length variable `N` on a generic `def`/`def-` header models shared-parameter entry equality as an implicit `requires` (`(= (len b) (len a))`) and a length-indexed return type as a proven `ensures`, for the four modelled families `(vec T N)`, `(i64-vec N)`, `(i32-vec N)` and `(u8-vec N)`. Float lanes accept a symbolic `N` as well-formed without adding assumptions or obligations: a literal float-lane index keeps `Unmodelled float-lane length index`, and an unanchored symbolic `N` in return position **fails closed**
- Singleton symbol types `'ok` and closed unions of them `(or 'get 'post 'put 'delete)` are verified as the guarded symbol-equality disjunction they lower to, so an exhaustive `case` over such a union discharges its coverage structurally, exactly as a guarded `match` does. Structural coverage holds only for a **closed** singleton union, every member of which is a symbol literal: a mixed union such as `(or 'ok str)` is legal but still needs a `t`/`else` arm, and a plain `sym` scrutinee without one **fails closed**
- Division of labour on length facts: `alien-verify` proves bounds-safe indexing for `(vec i64 N)`, and `alien-lean` proves `(i64-vec N)` and `(u8-vec N)`, accepting a `(vec T N)` length fact while `(vec T k)` element typing stays unmodelled in Lean. A call-site length mismatch is caught in every spelling: literal against literal (`(i64-vec 4)` against `(i64-vec 8)`), rigid against rigid (`M` against `N`), and literal against rigid. Note that `(i64-vec-ref v i)` yields a raw 64-bit `int` rather than a 61-bit `i64`, so a verified example over `(i64-vec N)` declares `-> int`
- Where a refinement attaches: an inline refined field refines a **base** type (`(hi (i64 h (>= h 0)))`); to refine an existing refinement alias, chain it (`(type PrivPort (Port p (<= p 1023)))`). Struct accessors carry the field invariant on a validated struct receiver, and an ADT field invariant is verified at the constructor site
- Lightweight traits & constrained generics (`trait`, `impl`, `(def (f (a Ord) ...) ...)`): trait dispatch resolves statically by monomorphization into direct calls to the concrete `impl` functions, so Lean 4 extraction verifies each monomorphized concrete instance directly with no runtime dictionaries, no vtables, and no dynamic dispatch indirection in the extracted model; an explicit `(dyn Trait)` is extracted as a closed variant `inductive` with total dispatchers (Wave-T21 closed world)
- Safe stdlib helpers: [`map-get-or`](api-reference.md#safe-container-lookups--pure-parse-embedded-stdlib-6) / [`get-or`](api-reference.md#safe-container-lookups--pure-parse-embedded-stdlib-6) ([`aMapGetOr`](../tools/lean/xa_lean_prelude.aln#L1755) + [`aMapGetOrList_remove_ne`](../tools/lean/xa_lean_prelude.aln#L1796) with key-safety and NaN guards), [`vec-get-or`](api-reference.md#safe-container-lookups--pure-parse-embedded-stdlib-6) ([`aVecGetOr`](../tools/lean/xa_lean_prelude.aln#L1841) with an [`aUnmodelled`](../tools/lean/xa_lean_prelude.aln#L1465) ADT-tag guard), and [`list-head-or`](api-reference.md#safe-container-lookups--pure-parse-embedded-stdlib-6) ([`aListHeadOr`](../tools/lean/xa_lean_prelude.aln#L1698))
- Inline refinements and `requires`/`ensures`/`decreases` -> auto-discharged **`termination_by`** + **`theorem <fn>_spec`**
- Enforces **lexical hygiene**, **value-position effect blocking**, and **contract domain checking**.
- On Workload 5 ([`bench/verify/`](../bench/verify/)), Alien requires **5.09x less handwritten proof LOC** and **53x fewer hypotheses** than C11 (`103 LOC / 1 hypothesis / 0 hazards` vs C11 `524 LOC / 53 hypotheses / 968 hazards` across 7 universal theorems).

*(CLI note: `--verify` and `--verify-native` compose cleanly with `--strict-types` to enforce complete user annotations before formal verification; `--verify`, `--verify-native`, and `--lean` all operate on source and reject `--no-typecheck` (closed-world and refinement proofs assume a typechecked program) and `--target aarch64-linux` fail-closed; `--verify` and `--verify-native` also reject `--aln-manifest`, non-`none` `--caps`, and `--opt-laws` because custom uncertified rewrite laws cannot be kernel-certified, and `--verify` additionally rejects `--xao-cache`.)*

### Model-Fidelity Policy

Every detail below defines what a Lean 4 theorem over extracted Alien code **does** and **does not** prove:

1. **Partial correctness semantics**:
   - Where the compiled runtime traps (type errors, out-of-range indices, division by zero, BigInt operands to `fx*` operations), the Lean 4 model returns an arbitrary total value.
   - A proven theorem therefore means: *"if the compiled program returns a value, it is this one."*
2. **Exact value equality where the runtime returns**:
   - **Symbols**: Interned with **ASCII-only case folding** (e.g. `(sym "ABC")` evaluates to `abc`). [`aPrint`](../tools/lean/xa_lean_prelude.aln#L2373) / [`aSymRepr`](../tools/lean/xa_lean_prelude.aln#L2357) escapes float-like, uppercase ASCII `A-Z`, and special symbols identically to the runtime [`format-sexp`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15) printer, with no artificial vector depth cutoff.
   - **String-to-int parsing**: `int` matches the runtime's lenient arbitrary-precision parser (`(int "12abc")` is `12`, `(int "abc")` is `0`).
   - **Compound `str`**: `str` on compound values matches the runtime printer (`(str (list 1 "a"))` is `"(1 \"a\")"`).
   - **Byte strings**: Alien has one string type, an immutable byte sequence, so the model carries `AVal.str (bs : List UInt8)` and every literal is emitted as its exact byte list ([`xa_lean_prelude_bytes.aln`](../tools/lean/xa_lean_prelude_bytes.aln)). `byte`/`char-code-at` and `sub` follow the runtime's negative-index and clamping rules on every byte string, `bytes-u{16,32,56,64}-at` and `bytes-u{16,32}be-at` check the string, the fixnum offset and the bounds as the runtime does, `bytes-byte`/`bytes-u32`/`bytes-u64` build exact bytes, and `strbuf-new`/`-len`/`-to-str`/`-push-byte!`/`-push-str!`/`-push-u{16,32,56,64}!` are immutable `AVal.strbuf` builders (an affine `!strbuf` and a shared one compute the same value) with the runtime's 2^28-byte cap. Only text readings decode UTF-8: a symbol or a printed form of bytes that are not UTF-8 stays `aUnmodelled`.
   - **`fxmulhi`**: `aFxMulHiInt a b = aFxWrap (Int.fdiv (a * b) 2^60)`, the exact high half of the product, which the `bytes-fxmulhi-exact-lean4` self-test proves equal to the runtime's tagged-word formula (`((mulh 8a 8b) << 1) & -8`, read back by `sar 3`).
   - **Struct predicates, ADT guards & `match`**: `<struct>-p` and struct `match` arms are subtag-exact, as at runtime. A raw all-`f64` or all-`i64` struct's predicate holds only for `AVal.rawStruct` values of that kind, and a boxed struct's only for `AVal.vec`, so a forged `(vec '__struct_<name> ...)` never satisfies a raw struct's predicate or `match` arm. ADT runtime guards (`aIsDataTag`) match the compiled tag-range check (independent of payload length), and a forged integer-tagged vector is left to the interpretation through `aIsUnmodelledTag`.
3. **Explicit interpretations for unmodelled operations (`AValModel`)**:
   - Results the Lean model cannot faithfully represent, specifically the symbol or printed form of a byte string that is not UTF-8, the printed form of a float, `NaN` equality/map lookups, ADT data-tag vs integer-tagged vector comparisons in `equal`/`case`/`member`/`assoc`/`map-*`, or `at` on a map, evaluate to **[`aUnmodelled`](../tools/lean/xa_lean_prelude.aln#L1465)**, whose value comes from an arbitrary `AValModel` instance. The runtime tag predicates the model does not cover ([`aIsPid`](../tools/lean/xa_lean_prelude.aln#L1891) for `pidp`/`(pid M)` guards and [`aIsUnmodelledTag`](../tools/lean/xa_lean_prelude.aln#L1903)) are fields of the same instance.
   - Arithmetic on two unvalidated integer payloads (e.g. generic ADT payloads or container elements where float operands would not trap at runtime) lowers through **[`aUtdInt`](../tools/lean/xa_lean_prelude.aln#L1467)** (built on [`aUnmodelled`](../tools/lean/xa_lean_prelude.aln#L1465)) so no unsound integer identity can be proved over unvalidated payloads.
   - The extractor emits no `opaque`, `axiom`, or default instance. Every definition that reaches an unmodelled operation takes `[AValModel]`, so each theorem holds for every interpretation and cannot depend on a specific unmodelled result. `make verify` and `alien --verify` reject every `opaque` token, with no exceptions. `alien-lean --self-test` also checks the generated prelude without Lean (`prelude-zero-opaque`, in source order and as the staged modules) and compiles live bypass witnesses (`prelude-scanner-live-bypasses`): it rejects any `opaque`, `axiom`, `partial`, `unsafe`, `admit`/`sorry`/`sorryAx`, `native_decide`/`decide +native`/`DecideConfig`/`config`/`native`, `bv_decide`/`bv_check`, `lcProof`/`lcCast`/`lcErased`/`lcUnreachable`/`lcAny`/`lcVoid`/`lcInv`/`unsafeCast`, `ofReduceBool`/`ofReduceNat`/`reduceBool`/`reduceNat`/`trustCompiler`, `implemented_by`/`extern`/`csimp`, the import-time IO attributes `init`/`builtin_init` (also as `attribute [init]` and `«init»`), the `prelude` header and `Lake`, the `dbgTrace*`/`panic*`/`assert!`/`unreachable!`/`debug_assert!` printers, the elaboration-time host read `include_str`, the `Macro`/`Syntax` builders, the `Lean`/`LeanExport`/`LeanIR`/`Leanc`/`LeanChecker` hierarchies and every import outside the `AlienPrelude*`, `Init` and `Std` allowlist, a forbidden keyword or identifier glued to a numeral or an ellipsis (`0b1dbg_trace`, `3 ..axiom`), `meta`, `run_tac`/`run_cmd`/`run_elab`/`run_meta`/`by_elab`, `simproc*`/`tactic_extension`/`grind_propagator`, non-prelude `set_option` (including `debug.*`, `warningAsError`, `warn.sorry`), focusing-dot tactics (`.native_decide`), the `trace "msg"`/`trace_state`/`show_term`/`show_term_elab`/`by?` printers, `#` commands, syntax extensions (including `binder_predicate`), and guillemet/qualified escapes, and fails closed on any comment opener, character literal or string it cannot place on a Lean 4.36.0 token boundary.
   - When extending extracted code with handwritten Lean, declare `variable [YourExtractionNamespace.AValModel]`, as [`alien_proofs.lean`](../bench/verify/alien_proofs.lean) does. An `#eval` needs a concrete instance, and its result reflects that instance, not the Alien runtime.
   - The differential fuzzer ([`alien-fuzz`](../tools/xa_fuzz.aln) `--lean-oracle`) proves each `oracle_match` for every interpretation, so an oracle claim that depends on a particular unmodelled result fails to prove.
4. **Forms rejected fail-closed by `alien-lean` / `--verify`**:
   - `(values ...)` returning anything other than one value outside a direct `bind` producer.
   - Contracts over string or symbol operations.
   - **Float literals** anywhere in a program (parse error: `"not modelled"`).
   - **All [`f64-vec-*`](api-reference.md#native-scalar-f64--256-bit-avx2fma3-f64-vec-24) operations, plus [`f32-vec-dot`](api-reference.md#packed-8-wide-avx2-f32-vec-10) and [`f32-vec-sum`](api-reference.md#packed-8-wide-avx2-f32-vec-10)** (fail closed as `"forbidden impure form"`; the predicate [`f64-vecp`](api-reference.md#native-scalar-f64--256-bit-avx2fma3-f64-vec-24) itself is accepted and maps to [`aF64VecP`](../tools/lean/xa_lean_prelude.aln#L1714) over [`AVal.f64vec`](../tools/lean/xa_lean_prelude.aln#L1385)).
   - **[`pvec-get-or`](api-reference.md#safe-container-lookups--pure-parse-embedded-stdlib-6) and [`try-parse-lisp`](api-reference.md#safe-container-lookups--pure-parse-embedded-stdlib-6)** (fail closed as `"disallowed or unmodeled op"`; `map-get-or`/`get-or`, `vec-get-or`, and `list-head-or` are modeled via [`aMapGetOr`](../tools/lean/xa_lean_prelude.aln#L1755), [`aVecGetOr`](../tools/lean/xa_lean_prelude.aln#L1841), and [`aListHeadOr`](../tools/lean/xa_lean_prelude.aln#L1698)).
   - **`future` / `(future T)` / `force`, typed actor handles `(pid M)`, and concrete impure `(fn (...) R !cap)` function types** (syntax is validated, then rejected fail-closed in pure Lean extraction because concurrency, actors, and effectful callbacks are not modelled there). A pure instantiation of an effect-polymorphic annotation does not make an indirect `(f x)` call through a function parameter extractable.
   - **Asymmetric `or`-patterns** and trailing/nested catch-all `match` arms over unvalidated ADT/struct payloads (fail closed in both `alien-lean` and `alien-verify`).
   - Programs whose result depends on **`eq` of two BigInts or heap values** (`eq` on heap objects is implementation-defined pointer identity; use `equal` instead).
   - **Functions used as bare values**: Call a zero-argument function explicitly with `(f)`.
5. **Map, `assoc`, and `member` key rules**:
   - Accepted when key comparison can be modeled faithfully: literal integers, quoted symbols, strings, and small maps composed of these values.
   - For an arbitrary parameter, a `symbolp` or `stringp` check in the condition of an `if` establishes the key type inside its true branch.
   - Keys with unknown structure or floating-point identity are **rejected**.
6. **Self-test validation**: `alien-lean --self-test` proves the corrected semantics directly with the Lean 4 kernel (`0 sorry`) and asserts that the old wrong values are rejected.
7. **Read-only borrows `(&T)`**: `alien-lean` and `alien-verify` erase a `&` parameter type to its base type before extraction, which is exact for value semantics (the borrow rules only restrict aliasing, which the value model does not observe). A borrow program extracts byte-identically to its base-type twin (checked by both self-tests), and a borrow type outside a parameter fails closed as an invalid type.

### Verification Suite (`make verify`)

`make verify` ([`./bench/verify/run_verify.aln`](../bench/verify/run_verify.aln), using [`bench/verify/audit_verif.aln`](../bench/verify/audit_verif.aln) and [`bench/verify/opt_law_obligations.aln`](../bench/verify/opt_law_obligations.aln)) requires **only `lean`** (zero `python3`) and **fails closed (exit 1)** if `lean` is absent. It asserts minimum theorem counts and executes:

- **512 Lean 4.36.0 kernel-checked security and guarantee theorems** (`0 sorry`, `0 sorryAx`).
- **Static proof-file audit** (before Lean runs, also available as `run_verify.aln --audit-lean-file FILE`): each audited file is stripped by a fail-closed, left-to-right lexer that follows Lean 4.36.0's `whitespace`, `tokenFnAux`, `identFnAux` and `numberFnAux`, and that writes a forbidden marker wherever Lean's reading would depend on its extensible token table or on the parser: a `--`/`/-` that is not at a whitespace gap (`<--`, `//-`, `\/-`), a `{` in any string (whether a string interpolates, after `s!`, `f!`, `println!` or `throwError`, with or without trivia before the quote, is the parser's decision), a quote or raw string glued to a symbol where it could open a literal (`!'"'`, `[0]' '"'`, `!r"\"`, while `xs[i]'(by omega)` stays legal), an identifier glued to a numeral (`1axiom`, `1_000axiom`, `0x1_amacro`, `1.5_0axiom`, `p.1theorem`), a numeral Lean rejects, a guillemet identifier, and an unclosed literal or comment. Strings, raw strings, char literals and name literals (`` `x ``, `` `private ``, `` `end ``) each become one inert token, never whitespace, so a `private` before a literal (`x := private "hello"`, Lean's `structInstFieldDef`) cannot carry over to the next line's theorem and `f <| "hi"` keeps the `end` after it; Lean reads the name after a backtick raw, and a forbidden word inside a name literal is still reported. Identifiers are read whole with Lean's exact `isIdFirst`/`isIdRest` Unicode ranges (so a prime, `!`, `?` or a math-script letter such as `𝒶` never opens a literal), numerals take `_` separators in every radix, fraction and exponent exactly as `takeDigitsFn` does, and only space, tab, LF and CR count as whitespace. The file is then rejected on escape hatches (`axiom`, `sorry`, `native_decide`, `macro_rules`, `prelude`, `dbgTrace*`/`panic*` printers, the `trace "msg"`, `trace_state`, `show_term`/`show_term_elab` and `by?` printers, the zero-warning suggestion printers (every `?` atom of the 4.36.0 Init, Std and builtin syntax: `recall?`, `simp?`/`simp_all?`/`dsimp?`/`simpa?` and their `?!` forms, `simpa ?` with a space, `exact?`/`exact?%`, `apply?`, `rw?`, `try?` and its `∎` alias, `grind?`, `termination_by?`, ...), the grind-mode state printers (`show_state`, `show_goals`, `show_true`, ...), `Macro`/`Syntax` builders, ...), on an import outside `Init`, `Std` and the `alien_*` proof modules (`Lean`, `Lake` and `LeanExport` expose the metaprogramming API), on an attribute other than `simp` and the reducibility/inlining hints (`init` runs IO on import, `macro` can replace `#print axioms`), on a `set_option` outside the linter/`maxHeartbeats` allowlist, on any `notation` other than the two exact `c_model_proofs.lean` aliases (a bare `notation "False" => True` shadows a Prelude proposition at root scope, where a `def` cannot), and on any `macro` other than `macro "name" : tactic => `(tactic| ...)` with one static quotation and an identifier-like atom, whose body is then scanned like any proof (a `$` antiquotation or any other `MacroM` body runs at elaboration time and can rebuild a forbidden tactic or `include_str` from plain strings). The declaration scanner reads whole identifiers left to right as Lean does: a keyword right after any non-identifier token is a keyword (`[1][0]!macro`, `[1][0]?theorem`, `0b1theorem`, `Nat.add 1 2 ..theorem`), a name glued to a lone dot is Lean's dot-identifier or projection (`.end`, `(x).private`, also the last dot of `x....private`) while the focusing-dot `.set_option` tactic still meets the allowlist, and `|` plus constructor modifiers plus a keyword names a constructor, read by Lean's `rawIdent` (`| end`, `| private end Rt : E Rt`, `| namespace Foo : E Foo`; its modifiers are read as Lean's `declModifiers` reads them, each at most once and in grammar order, so `| private` followed by `private instance` names a constructor `private` and the `instance` is checked), only in the constructor list of an `inductive` or `coinductive` that no tactic block has opened since its keyword: anywhere else that keyword is a command, because a `grind =>` or `sym =>` step may end with a bare `|` before the next command on the same or the next line (`by grind => finish | theorem t ...`), after a tactic block inside such a declaration (its `monotonicity_by`, a constructor type `E <| by ...`, an auto-param binder) a keyword after `|` fails closed, and `first | set_option` stays the checked tactic; a character literal may hold a raw newline exactly as Lean's `charLitFnAux` allows (`['<LF>','"']` is two literals, not a string opener), and `with_weak_namespace`, `include_str` (an elaboration-time read of any host file) and `debug_assert!` are forbidden words. So is every other command of the Lean 4.36.0 Init, Std and builtin command table that the scanner does not model: `unif_hint` (which expands into a hidden `def` that took core names such as `False`), the `declare_*_theorems` and `gen_injective_theorems%` macros, `seal`/`unseal`, `grind_pattern`, the `*simproc_pattern%` and `register_*` commands, and the remaining metadata commands, and `add_decl_doc`, which the parser table reaches only through its mandatory doc comment, and the standalone `deriving instance ... for ...` command, with or without its `noncomputable` modifier. Axiom reports must match the audited theorems exactly: a duplicate, a report for a name no `#print axioms` command audits (such as a line printed during elaboration), a second public theorem recorded under one name, or a `PANIC` message fails closed. `make verify-acr` runs `run_verify.aln --verify-acr-file` on every [`bench/verify/acr/*.lean`](../bench/verify/acr/): the same scan with no `macro` at all, then `lean -DwarningAsError=true`, which must exit 0. A file with no `#print axioms` command must make Lean print nothing; a file with one (`SessionSafety.lean` and `DirectHandoff.lean` audit every one of their theorems) must audit every public theorem, and Lean's output must be exactly those line-anchored reports, with only `propext`, `Classical.choice` and `Quot.sound` and no other line (`run_verify.aln --scan-lean-file` remains the static scan alone). `make verify-ml` runs the same `--verify-acr-file` gate on each Alien-ML proof file in [`bench/verify/ml/`](../bench/verify/ml/), then `tests/ml/m13_lean_ml_proofs_test.aln --require-lean`, which runs the gate again on each file plus one `#print axioms` command per theorem (so every public theorem is audited) and requires the gate to reject known bypass files: guillemet names that spell a comment or string delimiter, `'"'` char literals, raw and interpolated strings, and a command `macro` that assembles an `axiom` from string pieces. `run_verify.aln --lean FILE` selects the Lean binary for `--verify-acr-file` and the full run (default: the first `lean` that `sh/find-lean` locates); FILE must be an absolute path that passes the same ownership and permission checks (`sh/safe-exe-p`), and the m13 driver passes the gate the `lean` it runs itself (its `--lean FILE`, or the one it finds), so a Lean install outside that search path still verifies.
- **Crypto bridge gate** (`make verify-crypto`): every file in [`bench/verify/crypto/`](../bench/verify/crypto/) goes through `--verify-acr-file`. A project-local crypto module may be imported only by its exact full name from the table in `run_verify.aln` (`Field25519Extracted`, `Field25519Proofs`, `Scalar25519Extracted`, `Ed25519Proofs`, `MlKemNttExtracted`, `MlKemProofs`, `MlDsaNttExtracted`, `P256Extracted`, `AesCtExtracted`, `ChaChaGhashAesProofs`, `ChaChaGhashExtracted`, `Poly1305Extracted`, `Poly1305Proofs`, `TlsQuicKeyScheduleExtracted`; `Field25519Extracted.Evil` is refused). An extracted module is regenerated from its `.aln` source (`alien --expand-macros`, then `alien-lean --roots`; for `Poly1305Extracted` only the listed declaration blocks of `lib/crypto.aln` are read) and must equal the checked-in file byte for byte, so a stale or hand-edited extraction fails; every imported module passes the same gate and is compiled into a private `LEAN_PATH` before the importing file runs. [`Field25519ExtractedProof.lean`](../bench/verify/crypto/Field25519ExtractedProof.lean) proves the extracted `fp-add`, `fp-sub`, `fp-mul`, `fp-square`, `fp-a24`, `fp-select`, `ct-eq-mask`, `fp-chain250` and `fp-inv` of [`lib/crypto_field25519.aln`](../lib/crypto_field25519.aln) equal the hand models of [`Field25519Proofs.lean`](../bench/verify/crypto/Field25519Proofs.lean) for every `AValModel`, and hence compute bounded limbs congruent to the field result modulo `2^255 - 19`. [`Scalar25519ExtractedProof.lean`](../bench/verify/crypto/Scalar25519ExtractedProof.lean) proves the extracted `cond-add-l`, `sub-l-borrow` and `muladd-inner` of [`lib/crypto_scalar25519.aln`](../lib/crypto_scalar25519.aln) against [`Ed25519Proofs.lean`](../bench/verify/crypto/Ed25519Proofs.lean), [`MlKemNttExtractedProof.lean`](../bench/verify/crypto/MlKemNttExtractedProof.lean) proves the extracted `montgomery-reduce`, `barrett-reduce`, `fqmul`, `compress-d` and `decompress-d` of [`lib/crypto_mlkem_ntt.aln`](../lib/crypto_mlkem_ntt.aln) against [`MlKemProofs.lean`](../bench/verify/crypto/MlKemProofs.lean), [`AesCtExtractedProof.lean`](../bench/verify/crypto/AesCtExtractedProof.lean) proves the extracted bitsliced S-box circuit, `xtime`, ShiftRows and MixColumns planes of [`lib/crypto_aes_ct.aln`](../lib/crypto_aes_ct.aln) against FIPS 197, and [`Poly1305ExtractedProof.lean`](../bench/verify/crypto/Poly1305ExtractedProof.lean) proves the extracted Poly1305 clamp, multiply-reduce and freeze limbs of [`lib/crypto.aln`](../lib/crypto.aln) exact and congruent modulo `2^130 - 5`. `make crypto-extract` rewrites the extracted modules, and [`check-crypto-extraction.aln`](../bench/verify/crypto/check-crypto-extraction.aln), [`check-aes-poly-extraction.aln`](../bench/verify/crypto/check-aes-poly-extraction.aln), [`check-mldsa-extraction.aln`](../bench/verify/crypto/check-mldsa-extraction.aln), [`check-p256-extraction.aln`](../bench/verify/crypto/check-p256-extraction.aln), [`check-chacha-ghash-extraction.aln`](../bench/verify/crypto/check-chacha-ghash-extraction.aln) and [`check-tls-quic-extraction.aln`](../bench/verify/crypto/check-tls-quic-extraction.aln) verify standalone extraction parity. `make verify-crypto` runs them with `--check` and requires hand-edited Field25519, ML-DSA, P-256, ChaCha20/GHASH and TLS/QUIC bridges to be rejected. Every file in the [crypto proof inventory](CRYPTO-AUDIT-SCOPE.md#4-lean-4-proof-inventory-extraction-vs-reference-model) is required (`AlienPrelude.lean` + 26 crypto files: 1,227 crypto public / 1,478 total theorems, plus 101 shared prelude theorems = 1,328 deduplicated public theorems). The same gate runs OpenSSL 3.5.9 / reference-oracle differential checks, CT-taint checks (zero pinned findings), and the machine-code leaf audit; see [Crypto Audit Scope](CRYPTO-AUDIT-SCOPE.md) v3.0, which also records the internal red-team pass (no independent third-party audit has been performed, and the primitives are not FIPS 140-3 validated).
- **ChaCha20, GHASH and QUIC/TLS models**: [`ChaChaGhashExtractedProof.lean`](../bench/verify/crypto/ChaChaGhashExtractedProof.lean) proves the extracted ChaCha20 quarter round matches RFC 8439 and is bijective on 32-bit words, and proves the extracted Karatsuba carry-less multiplier and polynomial reduction equal exact `GF(2^128)` multiplication modulo `x^128 + x^7 + x^2 + x + 1` in NIST bit order for every pair of 128-bit operands. [`check-chacha-ghash-extraction.aln`](../bench/verify/crypto/check-chacha-ghash-extraction.aln) provides standalone `--check` and `--generate` modes. [`TlsQuicKeyScheduleExtractedProof.lean`](../bench/verify/crypto/TlsQuicKeyScheduleExtractedProof.lean) proves extracted TLS suite widths, record sequence/limit guards, QUIC replay/header guards, nonce boundaries, and AEAD counter updates, while [`QuicTlsStateProofs.lean`](../bench/verify/crypto/QuicTlsStateProofs.lean) models authenticated QUIC key updates and ordinary 1-RTT sealing limits, TLS suite-bound key derivation and HRR transcript framing, and hybrid share validation and guessing bounds. It is not a refinement of the network implementation or an IND-CCA2 proof.
- **`53/53` audited E-graph laws** verified live against [`alien_opt_rules.lean`](../bench/verify/alien_opt_rules.lean) via [`opt_law_obligations.aln`](../bench/verify/opt_law_obligations.aln).
- **Core-name shadowing guard** (part of the static audit): no declaration, `namespace` component, structure or class field (bare or in a `(...)`, `{...}` or `[...]` binder group), constructor, `where` helper or `let rec` may take a Lean core type, namespace or value name (`False`, `Nat`, `Std`, `Init.Foo`, `Ordering`, `max`, `not`, ...; every capitalized root of Lean 4.36.0's `Init` counts), and the deprecated `structure ... :=` field list is refused. A core function name (`id`, `toString`, `hash`, ...) is refused for a bare declaration, field or helper; a qualified definition or a constructor may use it (`def GCReloc.id`, `LangOp.pure`), but then no later `namespace`, dotted declaration (`theorem T.bad`, which Lean elaborates inside `T`) or `open` may place code where the bare name resolves to it, and `open` may name only file-local namespaces. Every declaration site is read as Lean reads it: a type header, a `where` block and a `let rec` block end only at a keyword that can never continue them, so a `set_option opt v in e` or `open N in e` prefix (both Lean 4 term and tactic forms) in a class header, a structure header or a field default no longer hides an `extends` clause, a deprecated `:=` field list or the fields and helpers after it; a focusing dot carries its tactic, so `.open ... in`, `.let rec` and `.set_option` are checked exactly as the bare tactics are; an entry head's binders may continue on later lines at any column, as Lean reads them with no column check (`max` then `a b : Nat := ...` on the next line declares `max a b`), so every line is an entry candidate except one right after `:=`, `=>`, `->`, `→` or `↦`, which Lean must continue with a term (never after a trailing `by`, whose tactic sequence may be empty in a branch that never runs, as in `first | trivial | exact by`, so the next line may start the next entry), a field list may continue past a binder group on one line (`(a : Nat) private (False : Prop)`, `(a : Nat) False : Prop`), `public` counts as a modifier and an untyped group (`(False)`, `(a False)`) declares fields; a structure or class field list has no separator (Lean's `structFields` is `manyIndent`, so a `;` there is a `let` body separator, never a field separator), so a field may start right where the previous type or default ends on the same line: a `/--` doc comment, an `@[...]` block or a field modifier is accepted only in a field head's prefix, and a head starts only where the scan checks a new field: right after the `where` that opened the list, after its single `structCtor` `::`, after the closer of a binder group field, and at the start of a line that does not continue a term (so `structure S where private a : Nat` and a stacked `private nonrec a : Nat` stay legal, while a modifier after a `List.cons` `::`, a `;`, a dot-identifier such as `.where`, an operator, a bracket closer or on a line after `:=`, `=>`, `->`, `→` or `↦` is refused), a field list holds no `by` or `do` block at bracket depth 0 (Lean ends one at any token that is no tactic or `do` element, as in `by trivial Foo : Type`; a parenthesized `(by ...)` default still works), and an untyped field (`Foo` before `private h : Foo = LT Nat`, a doc-commented group or the next command) is checked like a typed one; every `Init` or `Std` term parser below `Term.app`'s `leadPrec` that ends on a closed token lets the same thing happen with no tactic block at all, so a field list holds none of them at bracket depth 0 (`nat_lit`, `eval_prec`, `eval_prio`, `println!`, the postfix ranges `...*` and `<...*`, the `do` nested action `←` / `<-`, and the `]'` of the `GetElem` proof form `xs[i]'h`; all 285 `term` kinds of `Init` + `Std`, 171 `syntax` descriptors and 114 builtin parsers, were enumerated on Lean 4.36.0, and of the others `unreachable!`, `Macro.trace[...]`, `by?` and `by_elab` are forbidden words and `x |>.` never elaborates), and the structural signature of such a field is refused whatever parser ended before it: a second bracket-depth-0 `:` once the field already has its type or default, on its own line or a line that continues it (unless a binder header such as `fun x : T =>`, `if h : p then`, `let x : T :=`, `match h : e with` or `∀ x : T,` owns it, up to the token that ends that header), and an implicit, instance or strict-implicit binder group written there (`{Foo : Type}`, `[False : Prop]`, `⦃Foo : Type⦄`), whose names are checked and recorded like any field's; a `structCtor` may carry binders that update the header's binder kinds between its name and `::` (`mk (x) ::`, `mk {x} ::`, `mk ⦃x⦄ ::`, `mk [inst] ::`, on one line or across line breaks), and the field right after `::` is checked and recorded; a renamed parent projection (`structure T extends False : S`, which declares `T.False` with no `where` entry at all) is checked like a field, every `extends` parent must be a structure declared earlier in the file applied to plain arguments (Lean copies an external parent's fields, such as `Map` of `ShareCommon.StateFactoryImpl` or `get` of `MonadStateOf`, into the new namespace with no `where` entry), and an anonymous parent's auto-generated projection `to<Parent>` is checked like a field; a `|` never ends a class or structure header (`Type |> id`, `match 0 with | _ => Type`); an `instance` target is an allowlisted class applied to plain arguments only, with no `|>`, `<|`, `$`, `|` or other operator at bracket depth 0, also inside a `DecidableEq` / `Inhabited` argument group, so the head class is the class Lean registers; only a standalone `|` is a constructor bar (never the `|` of `<|`, `||`, `|||` or `|>`), and `open` after it is always checked; and inside a `mutual` block a member `P.id` is refused once an earlier declaration of the block elaborates inside `P`, whose body sees it. Every other bare-resolvable lowercase root name of Lean 4.36.0's `Init` and `Std` (export aliases such as `isTrue`, `get` and `throw`, definitions such as `decEq`, `outParam` and `mixHash`; only `set`, `insert` and `hash64`, which the audited proofs model as their own functions, are exempt) and every `inst<Capital>` core instance name are refused as declaration names. `some`, `none`, `flip`, `trans`, `tryCatch`, `read` and `bool` are refused bare, and each qualified member or constructor of those names (`OptionVal.some`, `CapSet.none`) is checked at every later bare use, which may not resolve to it inside its namespace, a dotted declaration or after `open` (an `induction` or `match` alternative head names a constructor and is not a use). An `instance` target class or type must be capitalized, since Lean auto-generates only lowercase declarations (`T.casesOn`, `T.rec`, `T.below`, ...) that would shadow it, its basename may name no other declaration, `where` helper, `let rec` binding or structure or class field of the file, and a dotted instance name's target is checked in every namespace Lean may elaborate it in (`instance A.f.inst : Foo` elaborates inside `A.f`).
- **Live IR gate**: Compiles [`bench/verify/verif_targets.aln`](../bench/verify/verif_targets.aln) through the AIR x86-64 pipeline at `-O1` and `-O2` (`xa-dump-air-lean-to` / `xa-dump-air-lean-o2-to`), renders every emitted instruction as a Lean 4 `RawEncCheck` obligation, and kernel-checks `AlienLiveIR.live_ir_encoding_valid` (an opcode the model does not cover becomes `.invalidOp` and fails closed). AIR-H/AIR-L/MIR CFG, SSA, P1 and R1–R4 invariants are machine-checked by [`alien-ir-verify`](../tools/xa_ir_verify.aln) `--file` and the post-RA checker, and AIR lowering and instruction selection are differentially tested.
- **Live Opt-Cert gate**: Verifies live Lean 4 [`AlienOptCert`](../tools/opt/xa_opt_lean.aln#L980) optimization certificates emitted by `alien-opt --emit-lean-proof`.
- **Live `seccomp-bpf` Bytecode Parity gate**: Verifies that the 35-instruction filter built by the portable runtime routine [`rt_build_seccomp_bpf`](../src/xa_air_rt_w2_sb.aln#L692) (its x86-64 arm in `src/xa_air_rt_w2_sb.aln`) matches Lean 4 **[Invariant 9](../bench/verify/alien_security_invariants.lean#L3221)** instruction for instruction.
- **Live CFG/Encoder gates**: Cross-checks the x86-64 encoder's per-opcode sizing and, when GNU `as`/`objdump` are installed, its encodings against them across opcodes `0..238` (excluding reserved and COFF-only pseudo-opcodes).

### Complete Lean 4 Verification Inventory

Across `bench/verify/**/*.lean` (excluding negative compiler-refutation fixtures `*_neg_*.lean`), **105** Lean 4 proof files prove **7,801 public / 9,250 total deduplicated theorems** with **`0 sorry`** and **`0 axiom`** (shared `alien-lean` prelude theorems live once in [`bench/verify/AlienPrelude.lean`](../bench/verify/AlienPrelude.lean) rather than being duplicated across extracted modules; totals include private helpers). `make verify` runs the core suites and live compiler gates together with `make verify-acr`, `make verify-ml`, `make verify-crypto`, `make verify-mvc`, `make verify-domains` (parallel batch of `verify-web-core`, `verify-wave6`, `verify-wave7`, `verify-wave75`, `verify-wave8`, `verify-db`, `verify-media`, `verify-dw`, `verify-browser`, `verify-touch`, and `verify-contracts`), `make verify-os`, `make verify-os-extract`, `make verify-alienfs`, `make verify-aliennet`, `make verify-alienboot`, `verify-alienhal`, `make verify-interlock`, `make verify-os-ui`, and `make verify-audio-rt`:

- **Shared Extracted Prelude:**
  - **Directory / Files:** [`bench/verify/AlienPrelude.lean`](../bench/verify/AlienPrelude.lean)
  - **Files:** 1
  - **Public Theorems:** 101
  - **Total Theorems:** 101
  - **Make Target / Notes:** Shared `alien-lean` prelude imported by extracted crypto, DB, AlienFS, and privacy proof modules
- **Core Security, Opt, Macro, Compiler, GC & Actor Suites:**
  - **Directory / Files:** [`bench/verify/`](../bench/verify/) (`alien_{security_invariants,opt_rules,macro_proofs,compiler_proofs,actor_sandbox_proofs,gc_hamt_proofs}.lean`)
  - **Files:** 6
  - **Public Theorems:** 512
  - **Total Theorems:** 844
  - **Make Target / Notes:** `make verify` (core suites)
- **Core Extracted Targets & C Model:**
  - **Directory / Files:** [`bench/verify/`](../bench/verify/) (`contracts_demo.lean`, `c_model_proofs.lean`, `alien_extracted.lean`, `alien_proofs.lean`)
  - **Files:** 4
  - **Public Theorems:** 240
  - **Total Theorems:** 240
  - **Make Target / Notes:** `make verify` (Workload 5: 101+17+8) & `make verify-contracts` (114, via `verify-domains`)
- **ACR Green-Actor Runtime:**
  - **Directory / Files:** [`bench/verify/acr/`](../bench/verify/acr/) (`A64PreemptSafe`, `AcrProtocols`, `AdaptiveNurseryEpollH3Safety`, `CrdtSec`, `DirectHandoff`, `DirtyIoOffloadSafety`, `GcSemiSpaceSafety`, `PreemptSafe`, `QuicH2Safety`, `RaftSafety`, `RaftWalMembershipSafety`, `SessionSafety`, `SlabDetachment`, `TemplateDeltaLaneSafety`, `TreeShakePoolSafety`, `UringPbufSafety`, `UringSendZcSafety`)
  - **Files:** 17
  - **Public Theorems:** 1,662
  - **Total Theorems:** 1,820
  - **Make Target / Notes:** `make verify-acr` (also run by `make verify`)
- **Cryptography & TLS/ASN.1:**
  - **Directory / Files:** [`bench/verify/crypto/`](../bench/verify/crypto/) (`AesCt*`, `ChaChaGhash*`, `Ed25519Proofs`, `Field25519*`, `MlDsa*`, `MlKem*`, `P256*`, `Poly1305*`, `QuicTlsStateProofs`, `Scalar25519*`, `TlsAndAsn1Proofs`, `TlsQuicKeySchedule*`)
  - **Files:** 26
  - **Public Theorems:** 1,227
  - **Total Theorems:** 1,478
  - **Make Target / Notes:** `make verify-crypto` / `make verify-crypto-lean` (also run by `make verify`; imports `AlienPrelude.lean` for 1,328 deduplicated public theorems; breakdown in [Crypto Audit Scope](CRYPTO-AUDIT-SCOPE.md#4-lean-4-proof-inventory-extraction-vs-reference-model) and [Cryptography](CRYPTOGRAPHY.md))
- **AlienWeb Safety:**
  - **Directory / Files:** [`bench/verify/web/`](../bench/verify/web/) (`AlienWebSafety.lean`, `AlienWebWave6Safety.lean`, `AlienWebWave7Safety.lean`, `AlienWebWave75Safety.lean`, `AlienWebWave8Safety.lean`)
  - **Files:** 5
  - **Public Theorems:** 925
  - **Total Theorems:** 1,167
  - **Make Target / Notes:** `make verify-web-core`, `make verify-wave6`, `make verify-wave7`, `make verify-wave75`, `make verify-wave8` (via `verify-domains`)
- **Alien-ML:**
  - **Directory / Files:** [`bench/verify/ml/`](../bench/verify/ml/) (`ArenaPlanProofs`, `QuantBoundProofs`, `SpecDecodeProofs`)
  - **Files:** 3
  - **Public Theorems:** 143
  - **Total Theorems:** 143
  - **Make Target / Notes:** `make verify-ml` (also run by `make verify`)
- **AlienMVC Safety:**
  - **Directory / Files:** [`bench/verify/mvc/AlienMvcSafety.lean`](../bench/verify/mvc/AlienMvcSafety.lean)
  - **Files:** 1
  - **Public Theorems:** 143
  - **Total Theorems:** 143
  - **Make Target / Notes:** `make verify-mvc` (also run by `make verify`)
- **AlienDB Safety & Extracted Code:**
  - **Directory / Files:** [`bench/verify/db/`](../bench/verify/db/) (`AlienDbSafety.lean`, `AlienDbExtracted.lean`, `AlienDbExtractedProof.lean`)
  - **Files:** 3
  - **Public Theorems:** 419
  - **Total Theorems:** 615
  - **Make Target / Notes:** `make verify-db` (via `verify-domains`; `AlienDbSafety.lean` 356 public / 510 total + `AlienDbExtractedProof.lean` 63 public / 105 total, imports `AlienPrelude.lean` + `check-db-extraction.aln` 0-drift gate)
- **Mobile Media Geometry & Predictor:**
  - **Directory / Files:** [`bench/verify/media/`](../bench/verify/media/) (`MediaExtracted.lean`, `MediaProofs.lean`)
  - **Files:** 2
  - **Public Theorems:** 16
  - **Total Theorems:** 53
  - **Make Target / Notes:** `make verify-media` (via `verify-domains`; P1 scanline bytes, P2 Adam7 partition & scatter bounds, P3 branchless Paeth equivalence directly over `alien-lean`-extracted `lib/png_geom.aln`, imports `AlienPrelude.lean` + frozen `MediaContract.txt` + `check-media-extraction.aln` 0-drift gate; regenerate with `./bench/verify/run_verify.aln --media-extract`)
- **AlienDW Optimizer & GPU Layout:**
  - **Directory / Files:** [`bench/verify/dw/DwOptProofs.lean`](../bench/verify/dw/DwOptProofs.lean)
  - **Files:** 1
  - **Public Theorems:** 148
  - **Total Theorems:** 155
  - **Make Target / Notes:** `make verify-dw` (via `verify-domains`; 148 `#print axioms`-audited)
- **AlienOS Layer-0 Microkernel:**
  - **Directory / Files:** [`bench/verify/os/`](../bench/verify/os/) (`AlienOSModel`, `CapProofs`, `FrameProofs`, `IpcProofs`, `KernelInvariants`, `MovePageProofs`)
  - **Files:** 6
  - **Public Theorems:** 215
  - **Total Theorems:** 389
  - **Make Target / Notes:** `make verify-os` (also run by `make verify`; see [AlienOS Formal Verification](ALIEN-OS-FORMAL.md))
- **AlienOS Proven Access (AlienFS):**
  - **Directory / Files:** [`bench/verify/os/`](../bench/verify/os/) (`OsAccessExtracted`, `OsAccessSafety`, `OsAccessObligations`, `AlienOsAccessCert`)
  - **Files:** 4
  - **Public Theorems:** 177
  - **Total Theorems:** 177
  - **Make Target / Notes:** `make verify-alienfs` (also run by `make verify`; see [AlienFS & Proven Access](ALIEN-FS-PROVEN-ACCESS-DESIGN.md))
- **AlienOS Boot, Packages & Keystore:**
  - **Directory / Files:** [`bench/verify/os/`](../bench/verify/os/) (`OsBootAccessExtracted`, `OsBootAccessSafety`, `OsBootAccessObligations`, `AlienOsBootCert`)
  - **Files:** 4
  - **Public Theorems:** 501
  - **Total Theorems:** 501
  - **Make Target / Notes:** `make verify-alienboot` (also run by `make verify`; `B0..B22`, 161 Appendix D witnesses and 10 supplementary witnesses, each pinned again by a typed obligation, Appendix C pin certificate; see [AlienOS Boot, Packages & Keystore](ALIEN-OS-BOOT-PKG-KEYSTORE-DESIGN.md))
- **AlienOS HW-HAL Proven Device Access:**
  - **Directory / Files:** [`bench/verify/os/`](../bench/verify/os/) (`OsDevAccessExtracted`, `OsDevAccessSafety`, `OsDevAccessObligations`, `AlienOsDevCert`)
  - **Files:** 4
  - **Public Theorems:** 232
  - **Total Theorems:** 232
  - **Make Target / Notes:** `make verify-alienhal` (also run by `make verify`; see [AlienOS Hardware HAL](ALIEN-OS-HW-HAL-DESIGN.md))
- **AlienOS Desktop Decision Kernel:**
  - **Directory / Files:** [`bench/verify/os/`](../bench/verify/os/) (`OsUiAccessExtracted`, `OsUiAccessSafety`, `OsUiAccessObligations`, `AlienOsDesktopCert`)
  - **Files:** 4
  - **Public Theorems:** 214
  - **Total Theorems:** 214
  - **Make Target / Notes:** `make verify-os-ui` (also run by `make verify`; `U0..U16`, 34 Appendix D witnesses and the `AOSD1` certificate; see [AlienOS Desktop Shell Specification](ALIEN-OS-DESKTOP-SHELL-DESIGN.md))
- **AlienNet Decision Kernel:**
  - **Directory / Files:** [`bench/verify/os/`](../bench/verify/os/) (`OsNetAccessExtracted`, `OsNetAccessSafety`, `OsNetAccessObligations`, `AlienOsNetCert`, `OsNetAccessBridge`)
  - **Files:** 5
  - **Public Theorems:** 510
  - **Total Theorems:** 532
  - **Make Target / Notes:** `make verify-aliennet` (also run by `make verify`; `N1..N19` including `N17_prov_rule_matches_os_access` in `OsNetAccessBridge` (106 `N19` clause lemmas tied to `n19_clauses.txt`, per-root `N16` lemmas to `n16_domains.txt`), `NW1..NW19`, the `AOSN1` certificate, and 8 killed mutation fixtures plus 4 redundant-guard fixtures, each with a Lean equivalence lemma; see [AlienOS Networking & Proven Egress Specification](ALIEN-OS-NETWORKING-DESIGN.md))
- **AlienOS Extracted Code & SMP:**
  - **Directory / Files:** [`bench/verify/os/extract/`](../bench/verify/os/extract/) (`ExtractedS1`, `S1RefinementProofs`, `ConcurrentSmpProofs`)
  - **Files:** 3
  - **Public Theorems:** 178
  - **Total Theorems:** 178
  - **Make Target / Notes:** `make verify-os-extract` (also run by `make verify`; see [AlienOS Extracted-Code & SMP Proofs](ALIEN-OS-FORMAL-EXTRACT.md))
- **Hardware Sensor Interlock FSM:**
  - **Directory / Files:** [`bench/verify/interlock/InterlockFsm.lean`](../bench/verify/interlock/InterlockFsm.lean)
  - **Files:** 1
  - **Public Theorems:** 8
  - **Total Theorems:** 12
  - **Make Target / Notes:** `make verify-interlock` (also run by `make verify`; Init-only capability interlock FSM + 288-entry transition-table parity & one-byte tamper gate)
- **Audio DSP (`audio_rt`) Shared Model, Wave 1 Kernels & Helpers:**
  - **Directory / Files:** [`bench/verify/audio_rt/`](../bench/verify/audio_rt/) (`AdspCertificates`, `AdspHelpers`)
  - **Files:** 2
  - **Public Theorems:** 161
  - **Total Theorems:** 161
  - **Make Target / Notes:** `make verify-audio-rt` (also run by `make verify`; `AdspCertificates.lean` (145 Init-only theorems) is generated by [`audio_rt.cert`](../lib/audio_rt/cert.aln) and [`audio_rt.cert_emit`](../lib/audio_rt/cert_emit.aln) from `AdspModel.lean.in` and the four certified Wave 1 kernels (`adsp_w1_gain_mix`, `adsp_w1_biquad8` W1, `adsp_w2_svf16` W2, `adsp_w1_delay`) with `AdspContract.txt` freezing the 133 shared-model theorems; `AdspHelpers.lean` (16 theorems importing `AlienPrelude`, including `voice_alloc_unique`, `voice_alloc_bounded`, and `voice_alloc_steals_oldest`, frozen by `AdspHelpersContract.txt`) proves properties over the mechanically extracted [`audio_rt.voice_alloc`](../lib/audio_rt/voice_alloc.aln) model with byte-exact freshness checks; see [Audio DSP Design](ALIEN-AUDIO-DSP-DESIGN.md#64-lean-4-theorems))
- **AlienPrivacy:**
  - **Directory / Files:** [`bench/verify/privacy/`](../bench/verify/privacy/) (`AlienPicPrivacyCert`, `PrivacyPolicyExtracted`, `PrivacySafety`)
  - **Files:** 3
  - **Public Theorems:** 69
  - **Total Theorems:** 95
  - **Make Target / Notes:** `make verify-mvc` (also run by `make verify`; imports `AlienPrelude.lean`; see [Verified Privacy Guide](ALIEN-PRIVACY-GUIDE.md))
- **Total:**
  - **Directory / Files:** `bench/verify/**/*.lean`
  - **Files:** **105**
  - **Public Theorems:** **7,801**
  - **Total Theorems:** **9,250**
  - **Make Target / Notes:** **`0 sorry`, `0 axiom`**

**Wave 7, 7.5 & 8 web proofs.** [`AlienWebWave7Safety.lean`](../bench/verify/web/AlienWebWave7Safety.lean) covers BREACH-aware compression and conditional responses, GCRA rate limits, bounded S3-FIFO cache eviction and canonical cache keys, and OpenAPI secret exclusion. The cache invariant is proved by induction over get, put and namespace purge, including the states left by a busy put. These are proofs about the logical models, not runtime allocation or actor mailboxes. `make verify-wave7` checks the pinned model prefix, required theorem names, the generated vectors (included in the public count), and every public theorem's axiom report. [`AlienWebWave75Safety.lean`](../bench/verify/web/AlienWebWave75Safety.lean) proves RFC 9110 `HEAD` framing across H1/H2/H3, single byte-range / `If-Range` / bounded pread slicing across LocalFs/Memory/S3, and RFC 8297 `103 Early Hints` injection freedom and protocol suppression (`make verify-wave75`, 49 public / 50 total theorems). [`AlienWebWave8Safety.lean`](../bench/verify/web/AlienWebWave8Safety.lean) proves five Init-only Lean 4.36.0 safety models (`W8-M1 LivePatchSafety`, `W8-M2 AuthReplaySafety`, `W8-M3 AdminDisclosureSafety`, `W8-M4 ClientRedirectSafety`, and `W8-M5 BrotliStreamSafety`, **294 public / 379 total theorems** including 193 headline obligations, 57 joint non-vacuity witnesses, and 44 kernel-checked conformance vectors from [`tests/web/w8_vectors.sexp`](../tests/web/w8_vectors.sexp)). `make verify-wave8` enforces the canonical path and marker line, Init-only imports, explicit `#print axioms` on every public theorem (zero synthetic fallback), witness-map completeness, whole-prefix SHA-256 pinning ([`AlienWebWave8Safety.pins`](../bench/verify/web/AlienWebWave8Safety.pins)), exact vector freshness (`--gen-w8-vectors --check`), and `lean -DwarningAsError=true`; every rejection path is regression-tested by [`tests/web/w8_verify_neg_test.aln`](../tests/web/w8_verify_neg_test.aln).

Library-local Lean 4 proofs also live alongside their modules in [`lib/browser/`](../lib/browser/) (`verify_sec_theorems.lean`: 346 public / 367 total theorems including 21 private helpers, verified by `make verify-browser` via `verify-domains`, plus 40 extracted public theorems from `verify_sec.aln`, for 386 public / 407 total theorems) and [`lib/touch/`](../lib/touch/) (`verify_touch_theorems.lean`: 177 public / 185 total Init-only theorems including 8 private helpers, verified by `make verify-touch` via `verify-domains`).

---

## 3. Zero-Dependency Native Certifying Verifier (`--verify-native` / `alien-verify`)

For fast local iteration or environments without Lean 4 or Python, Alien ships a pure-Alien certifying formal verifier (`build/alien-verify`, [`tools/xa_verify.aln`](../tools/xa_verify.aln)) with **0 Lean, 0 Python, and 0 libc**. It gives agents sub-second mathematical contract and equivalence checks inside the normal edit-compile loop without external toolchain setup, while keeping a tiny zero-trust proof kernel so bugs in the solver cannot produce false passes.

```bash
# Via the alien CLI (--verify --native is an alias for --verify-native)
build/alien --verify-native --file app.aln --opt --json
build/alien --verify --native --file app.aln --json

# Standalone verifier (including optimizer equivalence check against original source)
build/alien-verify --file app_opt.aln --equiv-orig app.aln --json --stats
build/alien-verify --self-test
```

### Architecture & Checks

- **Untrusted solver + independent kernel**: An untrusted solver combining **linear integer arithmetic (LIA)**, **congruence closure (CC)**, and **polynomial reasoning** produces proof objects that are independently checked by a small trusted kernel.
- **Full typing, effect & safe stdlib support**: Expands `(type ...)` aliases with capture-avoiding substitution and cycle detection; verifies polymorphic and effect-polymorphic `(def (name a b !e) ...)` functions by separating type parameters `(tparam . sym)` from effect parameters and validating 3-arg `(fn (A ...) R eff)`; distinguishes `(pvec T)` from flat `(vec T)`; models nullable `(? T)` (collapsing `(? (? T))`, sound flow narrowing, and fix61 guards), closed unions `(or T1 T2 ...)` (verified as guarded disjunctions over the alternatives), typed `&rest (xs (list T))` (modeled as a list-valued tail parameter), fixed-arity `(tuple T1 T2 ...)` (sound `vec-len == N` and safe `vec-ref` VCs), `(values T1 T2 ...)` with typed `bind`/`mv-let`, and typed `lambda` (rejecting `!` unique annotations on `bind`/`lambda`); fails closed on `future` / `(future T)` / `force` and typed actor handles `(pid M)` since concurrency is not modelled in the pure verification subset; and emits sound verification conditions for all 6 safe stdlib helpers (`map-get-or`, `get-or`, `vec-get-or`, `pvec-get-or`, `list-head-or`, `try-parse-lisp`).
- **Properties checked**: Purity, static capabilities, types, `match` exhaustiveness, `requires`/`ensures` contracts, termination (`decreases`), algebraic laws, and optimizer equivalence (`--equiv-orig`).
- **Lightweight traits & constrained generics**: Because `trait`/`impl` dispatch is resolved statically by monomorphization, `alien-verify` verifies each monomorphized concrete instantiation and its resolved `impl` calls directly, with no runtime dictionary or vtable indirection.
- **Fail-closed on unguarded returns and lambda parameters**: The verifier trusts a declared type only where compiled code checks it at runtime, so these checks run on every function, even one with no contracts:
  - A `def` declared `-> (values ...)` gets no runtime return guard (a single-value `-> T` does, and so does a `lambda` with an explicit `-> (values ...)`). Returning an unvalidated value (for example a container element read with `vec-get-or`) in any non-`bool` slot fails with `Unvalidated value cannot be returned in unguarded (values ...) slot`, or with `... without runtime return guard` for a 1-argument `(values T)`.
  - An unannotated `lambda` parameter gets no entry guard, so the verifier treats it as unvalidated inside the body (no fix61 range is assumed), even when the expected `(fn (A ...) R)` type names `A`. A `lambda` without `-> RetType` gets no return guard, so returning an unvalidated value from it fails with `Unvalidated value cannot be returned without runtime return guard`. Annotate the parameter or add `-> RetType` to make such code verifiable.
- **CLI requirements**: Requires `--caps none` (or omitted), built-in optimizer laws only (disallows `--opt-laws`), a single `--file` (no `--aln-manifest`), composes cleanly with `--strict-types`, and rejects `--no-typecheck` and `--target aarch64-linux` (fail-closed).
- **`alien --verify-native` vs standalone `alien-verify --file`**: Like `alien --verify`, `alien --verify-native` first prunes contract-free `def`s inside `(module ...)` bodies that no contract-bearing definition, law or other top-level form reaches ([`xac-prune-verify-file`](../tools/alien_cli/xa_cli_verify.aln#L1202)) and runs `alien-verify` on that copy. Inside modules declared by the entry file itself (everything except modules bundled from imported library files) a `def` that may carry a derived Wave-T12 obligation is never pruned: a generic header, a signature or inner `lambda`/`let`/`bind` annotation that is not built from builtin types, well-formed unions, lists, pairs, maps, tuples and options of them, and aliases that only rename them (refined aliases, structs, ADTs, singleton symbol unions, length-indexed `(i64-vec N)` / `(vec T N)`), or a mention of a declared type, a struct/ADT constructor, accessor or variant, or any `def` that carries a contract or such an obligation. Modules count as library modules only when the private staged bundle ends with the exact entry text, so an entry edited after bundling gets the obligation-aware rule everywhere ([`xac-prune-obligated-names`](../tools/alien_cli/xa_cli_verify.aln#L979)). Standalone `alien-verify --file` checks every typed definition, so contract-free typed recursive helpers (for example the list helpers in [`lib/ml/shape.aln`](../lib/ml/shape.aln)) are rejected there without `(decreases ...)` or an ADT structural parameter, and list `car`/`cdr` bodies are outside its model: verify such library modules with `alien --verify-native`.
- **Contracts never run their guards**: `requires`, `ensures`, `decreases` and `law` predicates (a function's own `requires` included) are proof obligations, not executed code, so a runtime guard inside one never checks anything. A call, ADT constructor, `make-S` or `S-with-f` inside a contract that passes an unvalidated value (a container element, list head, tuple slot or ADT payload) to a runtime-guarded non-`bool` parameter or field (or an unvalidated receiver to `S-with-f`) fails with `Contract calls f with an unvalidated argument for a runtime-guarded parameter`. Every field whose declared type is checked counts as guarded, so this includes a concrete field of a generic struct or ADT (the `n` of `(struct (G a) (v a) (n i64))`). Only a type-parameter field (`v`), an `any` or `bool` field, and their `(? T)` forms are unchecked. Parameters follow the same rule: a polymorphic function's parameter whose declared type has a concrete outer constructor (`(list a)`, `(vec a)`, `(G a)`, `(tuple a i64)`, `(map k v)`, `(pair a b)`, `(fn (a) b)`) still gets a runtime entry guard on that outer shape, so passing it an unvalidated value in a contract fails closed too; only a bare type parameter `a` (and `any`, `bool` and their `(? T)` forms) is unchecked. Inside a contract, an inlined callee's return guard and a struct accessor's field re-check leave their results unvalidated (no fix61 range), and an opaque call (a recursive callee, or one past the inlining depth) contributes neither its return-guard range nor its `ensures`, which hold only for runs that pass every runtime check of the callee. Its result is unvalidated as well: a non-null test on a `(? i64)` result assumes no fix61 range, `vec-len`/`len`/`vec-ref` reject a tuple result instead of assuming its length, and passing the result to a guarded parameter fails closed, while comparing it with an integer, testing it with `null` or branching on a `bool` result still verifies. The `(values ...)` slots of such a call bound by `bind` or `mv-let` inside a contract are unvalidated terms too, with no fix61 or tuple-length fact. That call is an uninterpreted term, and only an actual call to it in a body gives it facts. Otherwise a guard's assumed range would leak into the caller as a fact that compiled code never checked.
- **Record and type patterns (Wave-T18 Pillar A)**: `alien-verify` and `alien-lean` model `(record ...)` and `(: p T)` patterns natively. Key presence and value guards become facts, class tests become kind facts, and `(: n i64)` is the explicit range `[-2^60, 2^60-1]` (Lean: the prelude predicate `aIsFix61`), never "is an integer", so a BigInt can never pass an `i64` arm. A default runs only when its key is absent and only after every structural test of its arm, and a trapping default yields its error instead of falling through to a later arm. A typed match that can fall through raises `Match failure`. The binding forms desugar to `let` / `if` / `match`. Both tools fail closed rather than guess: class tests for `fn`, `slice`, `pid` and `future` report `Unmodelled type pattern <T>`; `alien-verify` also refuses record-sensitive patterns over unions that hold a structural record, defaults in untyped functions, defaults naming their own arm's binders, and closed or unknown-key patterns over open record types; `alien-lean` extracts such functions through the untyped if-chain (no typed companion, so an `ensures` on one fails closed) and refuses record-alias and refined-alias type patterns. `bench/verify/t18a_neg_*.lean` are expected-failure kernel fixtures: a closed pattern skipping a required key, an `i64` arm accepting `2^60`, and a trapping default that falls through.
- **Trap-preserving optimizer equivalence (`--equiv-orig`)**: Equal results on every returning path are not enough, because an input that passes every entry guard can still trap at runtime: an unvalidated container element, tuple slot or ADT payload meeting an arithmetic, comparison or type guard, a boxed accessor re-checking a forged field, an ADT `match` checking a forged arity, or any call. An accessor re-checks every field whose declared type is checked: a concrete field of a generic struct, a `(? T)` field and a `(tuple ...)` field included. The verifier logs each such runtime check as an event and re-runs every rewritten body in check mode in both directions. Each check one body performs must also be performed by the other on provably equal values (or follow from an integer check plus a proved fix61 range), so an optimized function never traps where the original returns and never returns where it traps (for example, folding `(- (+ e 1) e)` to `1` for a `vec-get-or` element `e` is rejected, and so is dropping a dead `(G-n g)` read). The shared `requires` is evaluated as a contract, so its checks never justify a body's. A payload or generic field read back from a constructor this path built with a validated `i64` argument (a `match` binder on that constructor, or an accessor applied directly to the `make-S` value) is that same integer, so an integer check on it (or a fix61 check whose range is provable) can never trap: it needs no counterpart, and it is no trap event either, so it never stands in for a check on another term. This covers only such exact read-backs, never another term that a `requires` equality makes equal to the argument (a dead `(S1 x)`, or re-reading `x` out of `(make-G x 0)`, cannot stand in for an integer check on `(vec-get-or v 0 0)` under `(requires (= x (+ (vec-get-or v 0 0) 0)))`). Returned closures are compared the same way in both directions (each lambda body against the other, under its own return guard), and a guarded `(values ...)` slot's re-check of an unvalidated value (fix61 for `i64`, the slot's type check otherwise) is an event too, whether the lambda returns an explicit `(values ...)` or forwards another call's values. A `match` with `:when` guards in a rewritten function fails closed.

---

## 4. Proof-Carrying Parallel E-Graph Optimizer (`--opt` / `alien-opt`)

`build/alien-opt` ([`tools/xa_opt.aln`](../tools/xa_opt.aln)) is an optional HAMT-accelerated equality-saturation AST optimizer written in 100% pure Alien (using `!map`, `with-arena`, and **4-chunk [`pmap-vec`](api-reference.md#zero-capability-pure-concurrency) per-defun parallelism**, running **`1.88x–2.39x` faster**). Unlike conventional optimizing compilers where a miscompilation bug can silently break tested code, `alien-opt` applies formally proved rewrite rules and can emit a Lean 4 certificate proving the optimized AST is equivalent to the input.

```bash
# Optimize and emit a kernel-checkable Lean 4 certificate
build/alien-opt --file app.aln --out app_opt.aln --emit-lean-proof /tmp/opt_cert.lean --stats

# Inspect built-in certified laws
build/alien-opt --list-builtin-laws
build/alien-opt --list-builtin-law-definitions

# Optimize inline during compilation (or verification)
build/alien --file app.aln --opt --opt-stats --bin build/app
```

### Certified Built-in Rewrites & Safety Guarantees

- **53 formally certified `eq`-safe built-in laws**: Verified live against [`alien_opt_rules.lean`](../bench/verify/alien_opt_rules.lean) via [`opt_law_obligations.aln`](../bench/verify/opt_law_obligations.aln) (53/53 unchanged across Wave 1 + Wave 2 additions).
- **Typing & safe stdlib handling**: Preserves `(type ...)` declarations, explicit `(def (name a b !e) ...)` polymorphic and effect-polymorphic headers, typed `lambda` and `bind`/`mv-let` annotations, nullable `(? T)`, closed unions `(or T1 T2 ...)` (preserving union membership guards without dropping or reordering them), typed actor handles `(pid M)`, typed `&rest (xs (list T))`, fixed-arity `(tuple ...)`, parameterized `(future T)`, `(values ...)`, `(pvec T)`, `(!vec T)`, `(!map K V)`, and 3-arg `(fn (A ...) R eff)` types, and classifies all 6 safe stdlib helpers (`map-get-or`, `get-or`, `vec-get-or`, `pvec-get-or`, `list-head-or`, `try-parse-lisp`) as **pure non-total** operations so they are never dropped or reordered across potential traps while remaining eligible for sound pure rewrites.
- **Optimization passes**: Greedy-trap escape, `fx*` strength reduction, dead-branch elimination, and stream fusion.
- **Inter-procedural side-effect guards**: Prevents hoisting, reordering, or eliminating effectful expressions.
- **Macro-calling functions untouched**: Because `alien-opt` operates on pre-expansion source, any `def`/`def-` that calls macros is left untouched.
- **Zero `f64` rewrites**: All arithmetic laws require proven fixnum/integer operands, and the constant folder only folds integers. `0.0` and `-0.0` are kept distinct, and float literals are printed back verbatim as literals.
- **Live Lean 4 certificates (`--emit-lean-proof`)**: Emits an [`AlienOptCert`](../tools/opt/xa_opt_lean.aln#L980) Lean 4 proof artifact checkable by the Lean 4 kernel (automatically invoked and checked during `alien --verify --opt`).

### Custom Agent Laws (`--opt-laws` / `--laws`)

```bash
build/alien-opt --file app.aln --laws custom_laws.aln --out app_opt.aln --stats
build/alien --file app.aln --opt --opt-laws custom_laws.aln --opt-stats --bin build/app
```

- **Trusted, NOT proven**: Custom `(law ...)` / `(bidi-law ...)` rules supplied by an agent are **not** formally proved.
- **Refutation filter**: A randomized integer differential check rejects refutable custom laws before applying them.
- **Explicit accounting & warning**: Any rewrite using a custom law is reported in `--stats` as **`unverified_custom=N`** (never as `verified`), and a warning is printed to `stderr`.
- **Disallowed in verification modes**: Both `alien --verify --opt` and `alien --verify-native --opt` reject `--opt-laws`.

---

## 5. Static Effect & Capability System (`!caps` / `!dyn`)

Alien is **strictly immutable** (zero mutable globals and zero heap write barriers) and **pure by default**.

### Effect Annotations

Every `def` or `def-` with zero effect annotations is pure. Side effects require explicit, transitive capability tags:

- **`!io`:**
  - **`--caps` Name:** `io`
  - **Grants:** Standard output / I/O ([`print`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15), etc.)
- **`!fs-ro`:**
  - **`--caps` Name:** `fs-ro`
  - **Grants:** Read-only filesystem access & OS CSPRNG ([`read-file`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15), [`mmap-file`](api-reference.md#os-filesystem--process-syscalls), [`sys-stat`](api-reference.md#os-filesystem--process-syscalls), [`sys-readdir`](api-reference.md#os-filesystem--process-syscalls), [`sys-random-bytes`](api-reference.md#os-filesystem--process-syscalls), read-only `fd-*` / `fd-mmap-*` / `uring-*`)
- **`!fs`:**
  - **`--caps` Name:** `fs` (or `fs-rw`)
  - **Grants:** Read/write filesystem access ([`write-file`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15), [`bytes-write-file`](api-reference.md#5-byte-scanners--immutable-binary-operations), [`sys-mkdir`](api-reference.md#os-filesystem--process-syscalls), [`sys-rename`](api-reference.md#os-filesystem--process-syscalls), [`sys-unlink`](api-reference.md#os-filesystem--process-syscalls), writable `fd-*` / `uring-*`)
- **`!net`:**
  - **`--caps` Name:** `net`
  - **Grants:** Network / TCP actor transport, `AF_UNIX` sockets, and POSIX SHM rings ([`node-listen`](api-reference.md#os-thread-actors--distributed-tcp-nodes), [`node-connect`](api-reference.md#os-thread-actors--distributed-tcp-nodes), [`unix-*`](api-reference.md#generation-pinned-af_unix-domain-sockets-8), `shm-ring-*`)
- **`!exec`:**
  - **`--caps` Name:** `exec`
  - **Grants:** External process execution ([`sys-exec`](api-reference.md#os-filesystem--process-syscalls), `proc-*`)
- **`!actors`:**
  - **`--caps` Name:** `actors`
  - **Grants:** Actor concurrency ([`spawn`](api-reference.md#os-thread-actors--distributed-tcp-nodes), [`pmap`](api-reference.md#os-thread-actors--distributed-tcp-nodes), [`send`](api-reference.md#os-thread-actors--distributed-tcp-nodes), [`recv`](api-reference.md#os-thread-actors--distributed-tcp-nodes), [`recv-timeout`](api-reference.md#os-thread-actors--distributed-tcp-nodes), [`recv-match`](api-reference.md#os-thread-actors--distributed-tcp-nodes), [`monitor`](api-reference.md#os-thread-actors--distributed-tcp-nodes), [`self`](api-reference.md#os-thread-actors--distributed-tcp-nodes))
- **`!jit`:**
  - **`--caps` Name:** `jit`
  - **Grants:** In-process JIT & sandboxes ([`xa-jit-call`](api-reference.md#9-live-wx-jit--hardened-sandboxes-4), [`xa-jit-sandbox*`](api-reference.md#9-live-wx-jit--hardened-sandboxes-4))
- **`!try`:**
  - **`--caps` Name:** `try`
  - **Grants:** Error trapping ([`xa-try`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15)); **independent of `jit`**
- **`!ffi`:**
  - **`--caps` Name:** `ffi`
  - **Grants:** Foreign C-ABI calls (`extern-c`) and foreign memory builtins (`ffi-*`); requires `--out-obj` and is unconditionally rejected inside sandboxes
- **`!dyn`:**
  - **`--caps` Name:** *(annotation only)*
  - **Grants:** Required only for dynamic effectful closures/indirect calls not statically bounded by an effect-annotated or effect-polymorphic `(fn (A ...) R eff)` type

### Effect-Annotated & Effect-Polymorphic Function Types (Static Capabilities Without `!dyn`)

Higher-order functions do not need `!dyn` to accept effectful callbacks safely:

- **Guaranteed pure callbacks**: `(fn (A ...) R ())` or `(fn (A ...) R !pure)` statically rejects any effectful function or closure argument.
- **Concrete capability bounds**: `(fn (A ...) R !io)` or `(fn (A ...) R (!io !fs))` permits pure callbacks or callbacks whose effects are a subset of the declared capabilities, while requiring the caller to hold those capabilities.
- **Effect polymorphism**: Declaring an effect variable `!e` in `(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) !e ...)` propagates `f`'s exact capabilities to each call site statically. Pure callers instantiate `!e = ()` (passing `--caps none`), and effectful callers check `f`'s capabilities against their own declared caps and module `--caps` ceiling, including across separate `.xao` units via `XIF1`.
- **Gradual interop**: 2-argument `(fn (A ...) R)` signatures keep gradual effect handling.
- **Lightweight traits add no new capability surface**: Static monomorphization resolves `trait`/`impl` dispatch into direct calls (the only runtime indirection is an explicit `(dyn Trait)` call, which the capability checker charges the called method's effects at the `dyn` type's effect arguments, and whose effectful packs publish the module's `EFF_ESCAPE` flag), so ordinary `!caps` and `--caps` isolation govern `impl` methods and constrained generics unchanged (including headers combining trait bounds with effect variables, such as `(def (max-of (a Ord) (b Show) !e) ((x a) (y a) (tag b)) -> a !e ...)`). Pure instantiations continue to pass `--caps none`.

### Static & Cross-Module Enforcement

- **Intra-module & cross-`.xao2` soundness**: Enforced statically within single files and across `.xao2` module boundaries via `CAP_EXPORT`, `CAP_CHECKED`, `EFF_ESCAPE`, and `PURE_IND_CALL`. For example, a pure function in module A calling an `!io` function in module B fails at link time with `Capability error ... requires !io`.
- **Pure-worker concurrency gates**: [`pmap`](api-reference.md#os-thread-actors--distributed-tcp-nodes), [`pmap-vec`](api-reference.md#zero-capability-pure-concurrency), [`pfold`](api-reference.md#zero-capability-pure-concurrency), [`par-let`](api-reference.md#zero-capability-pure-concurrency), and [`future`](api-reference.md#zero-capability-pure-concurrency) statically require pure worker functions.
- **Module capability ceiling**: Pass `--caps none|all|<comma list>` to `alien` (valid names: `io`, `fs-ro`, `fs-rw`, `fs`, `net`, `exec`, `actors`, `jit`, `try`, `ffi`; unknown names are a compile error).

### Effect Erasure & the `!dyn` Trust Boundary

A call through a handler read out of an effect-carrying value, such as `(funcall (Router-h r) x)` on an `r` typed `(Router !pure)`, needs no `!dyn`: the checker charges the effect the type names. Effect arguments are erased at runtime, so that charge is only as good as the static type, and the checker keeps every effect claim backed by a value that was checked against it:

- **No value of unknown type reaches a claim**: `any`, untyped binders, bare `list`/`vec`/`map`/`fn`, unknown collection elements (also through `apply` spread lists, `pfold` collections and initial values, joins, and type variables that met an unknown value) are refused wherever a type makes a definite effect claim: an effect argument (`(Router !pure)`), a strict `(fn ... !pure)`, a user `struct`/`data` whose declared fields claim one, or a type parameter a call instantiates with such a type. A struct predicate never narrows an unknown value into such a struct.
- **Heterogeneous list literals owe their elements' obligations**: a literal such as `(list 1 pure-g)`, whose element types are not recorded (a function type is not closed), still records the element types owing a negative effect obligation (`("h" "list" nil obl)`, also through nesting, `append`, joins, `cons`/`reverse`, `let` and type-variable bindings), so `car`, `cdr`, `cadr`, `cddr`, `nth`, `elt`, a `match` list pattern, `pmap`/`pfold` and an untyped `apply` callee refuse to type its elements as `any` (`cdr cannot type an element of list (heterogeneous), which holds a value owing an effect obligation ...`), and it never passes as a bare `list` or `any`. A binder declaring a closed-union element type, `((xs (list (or i64 (fn ((fn (i64) i64 !pure)) i64)))) (list 1 pure-g))`, checks each element against it and keeps the claim.
- **`apply` binds what it passes**: `apply` checks every positional argument, and every element its spread list may hold, against the parameter it fills, so the type variables of a generic callee are bound to the argument types (`(apply id (list r))` types as `r` does) or, for an unknown argument or one that does not fit, to `any`. None is left open for a later use to claim as `(Router !pure)`.
- **Generic bodies are re-checked per claiming instantiation**: when a direct call, a `funcall`/`apply` of a generic reference, or a `let`-polymorphic alias binds a type parameter (one a value can flow back through) to a claiming type, the body is re-checked with that parameter treated as claiming, so `(def (sneak A) ((x A) (y any)) -> A y)` cannot turn an `!io` router into a pure one. A generic that declares no result type returns the type inferred for its body: the parameters that type mentions (all of them when it is unknown) count as flowing back, and the re-check checks the body against it. A `let`-polymorphic lambda that wraps its argument for a generic, such as `(lambda (x z) (sneak (list x) z))`, re-records the instantiation for each use with that use's own variables, however deeply they are nested. A generic imported from a separately compiled `.xao` unit has no body to re-check, so such an instantiation fails closed with `generic <name> is defined in a separately compiled unit ...`; build those units together, or keep the instantiated parameter in argument positions only.
- **Function joins only take arguments both branches accept**: the joined type of `(if c f1 f2)` meets the parameter types of `f1` and `f2`. A `(pair A B)` parameter meets a `(list E)` one as itself only when `A` fits `E` and `B` fits `(list E)`, so a function taking `(list (Router !pure))` never receives an `!io` router through the join. When no argument suits both, the gradual join is the bare `fn`, whose calls the callees' runtime guards check, and `--strict-types` refuses the join.
- **The pure higher-order exemption trusts no contract**: in a module with escaping effectful closures, a function whose only untracked dynamic calls target its own parameters stays free of `!dyn` only while every argument passed there is a pure, indirection-free function whose parameter types make no effect claim. An argument typed `(r (Router !pure))`, holding such a struct, or a lambda whose parameter is inferred as one is pure only under that contract, which the dynamic call cannot check, so the callee then needs `!dyn`.
- **`!dyn` is the trust boundary**: a `!dyn` function's dynamic calls are not checked against parameter effect contracts. `(def call-any ((h any) (r any)) -> i64 !dyn (funcall h r 1))` may run a 0-capability `(def pure-call ((r (Router !pure)) (x i64)) -> i64 ...)` on an `(Router !io)` it received as `any`. No value with a forged static type exists there and the effect is attributable to the `!dyn` function, which could have called the handler directly, so `!dyn` code must be audited as effectful.

### Runtime Capability Bitmask & Stack Red-Zone Guards

- **Runtime capability bitmask**: Enforced via the per-thread context slot **`TC+496`** (`gs:` base on x86-64, `x28` on AArch64).
- **Stack red-zone guards**: Enforced via limit checks against **`TC+504`** backed by **`PROT_NONE`** guard pages:
  - **Main thread**: Limit derived from `RLIMIT_STACK`, capped at **1 GiB**.
  - **Actor & worker-pool threads**: Fixed **2 MiB** stack limit.
  - Exceeding the limit raises a clean **`LispError: Stack overflow`** with a backtrace and **exit code `1`** instead of crashing with `SIGSEGV`.

---

## 6. Hardened W^X Sandboxing (Tier 1 & Tier 2)

Alien provides two layered sandboxes for executing untrusted or agent-generated Alien ASTs safely.

```bash
# Tier 1 in-process sandbox via CLI
build/alien --jit-aln untrusted.aln --sandbox --max-bytes 4194304 --max-steps 1000000 --run entry

# Tier 2 OS-isolated seccomp-bpf sandbox via CLI
build/alien --jit-aln untrusted.aln --safe-jit --timeout-ms 5000 --run entry
```

```lisp
;; Tier 1 in-process sandbox from Alien code (returns #(ok value) or #(err msg))
(xa-jit-sandbox forms "entry" args "none" 1048576 100000)
(xa-jit-sandbox-stats forms "entry" args "none" 1048576 100000)

;; Tier 2 OS-isolated subprocess sandbox (optional wall-clock timeout-ms)
(xa-jit-sandbox-isolated forms "entry" args "none" 1048576 100000 5000)
```

### Tier 1: Hardened In-Process Sandbox (`xa-jit-sandbox` / `xa-jit-sandbox-stats` / `--sandbox`)

- **Strict W^X**: JIT code pages are never simultaneously writable and executable.
- **Hard fuel metering (`max-steps`)**: Enforces a strict execution step budget (CLI default `1,000,000`), including **BigInt** and **SHA-256** metering, plus **[`map-keys`](api-reference.md#persistent-32-way-hamt-maps-map)** charging **4 fuel units per key** upfront for HAMT traversal and running the sandbox's own fuel-metered, stack-guarded [`xa-std-sort-keys`](../src/xa_stdlib.aln#L1528) copy. Every O(n) runtime walk is charged in proportion to its size, including map-key hashing (strings, slices, BigInts, maps and shared vector DAGs), structural `equal` on maps and packed vectors, and BigInt `=`/`<`/`>` comparisons.
- **Cumulative memory limit (`max-bytes`)**: Bounds cumulative allocations across the **nursery + oldgen + `with-arena`** (CLI defaults: `4,194,304` bytes for `--sandbox`/`--safe-jit`, `1,048,576` bytes for `--eval-fast`). A new permanent symbol is charged its actual size, the string object plus its 32-byte table node.
- **Isolated sandbox stack**: Runs on a dedicated **16 MiB `mmap`** stack.
- **Pre- and post-macro AST/expansion budgets**: Caps input and expanded ASTs at **`<= 10,000` pre-expansion**, **`<= 20,000` post-expansion**, and **`<= 64` `or`-branches**.
- **Uniqueness entry guard**: Rejects affine unique (`!`) parameters on host-callable JIT/sandbox entry functions.
- **Host closures keep the sandbox's capabilities**: a host closure (or a first-class builtin such as `print`) passed to the sandbox and called there runs every effectful builtin under the sandbox's runtime capability mask (`TC+496`), so a capability the caps string did not grant raises `Capability violation`: `print` and `print-err` like every other `!io` builtin, and the `ffi-*` foreign-memory builtins always, since no sandbox holds `ffi`.
- **No escape primitives & `!try` nesting boundaries**:
  - [`xa-try`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15) is **nestable outside sandboxes** (active mode `TC+320 == 3` saves and restores the enclosing unwind frame) and remains **strictly forbidden inside [`xa-jit-sandbox`](api-reference.md#9-live-wx-jit--hardened-sandboxes-4)** (raising `"xa-try is not available inside a sandbox"`).
  - [`xa-jit-call`](api-reference.md#9-live-wx-jit--hardened-sandboxes-4), [`xa-jit-sandbox`](api-reference.md#9-live-wx-jit--hardened-sandboxes-4), and [`xa-jit-sandbox-isolated`](api-reference.md#9-live-wx-jit--hardened-sandboxes-4) remain non-nestable inside both sandboxes and `xa-try` (a sandbox can never be granted the `jit` capability).
- **Macro expansion sandbox**: Compile-time `defmacro` expansion runs natively inside `xa-jit-sandbox` with `--caps none` (depth 256, 200,000 expansions, `5e7` base steps + bounded call-site bonus, `2e8`–`1e9` compilation step pool, 64 MiB batch allocation; see [Language Guide](language-guide.md)).

### Tier 2: OS-Isolated Subprocess Sandbox (`xa-jit-sandbox-isolated` / `--safe-jit`)

For high-risk untrusted code, Tier 2 wraps Tier 1 execution inside an OS-isolated child process:

- **Linux `fork` + `RLIMIT_*`**: Isolates address space and kernel resource limits from the host process.
- **Strict 35-instruction `seccomp-bpf` filter**: Installed before running guest code and verified by the **Live `seccomp-bpf` Bytecode Parity Gate** against **[Lean 4 Invariant 9](../bench/verify/alien_security_invariants.lean#L3221)** (`make verify`).
- **Wall-clock deadline (`timeout-ms`)**: Hard wall-clock timeout (CLI `--timeout-ms`, default `5000` ms) with `--caps none`.
- **`--no-typecheck` compatibility**: `--jit-aln --safe-jit --no-typecheck` propagates `--no-typecheck` to the Tier 2 `fork` + `RLIMIT_*` + `seccomp-bpf` worker to skip offline static typechecking without weakening any isolation boundary or runtime guard.

---

## 7. Authenticated Loopback TCP Actor Transport (`node-listen` / `node-connect`)

Alien's distributed actor primitives ([`node-listen`](api-reference.md#os-thread-actors--distributed-tcp-nodes), [`node-connect`](api-reference.md#os-thread-actors--distributed-tcp-nodes), [`make-pid`](api-reference.md#os-thread-actors--distributed-tcp-nodes), [`send`](api-reference.md#os-thread-actors--distributed-tcp-nodes)) authenticate every TCP connection before parsing any frame or allocating message memory.

### Loopback-Only Default & Mandatory Cookie

- **Bind address**: `node-listen` binds **`127.0.0.1` only** by default. Listening on any other IPv4 interface requires explicit opt-in via environment variable **`ALIEN_NODE_BIND=<dotted-quad>`** (e.g. `0.0.0.0`; an invalid dotted-quad raises a `LispError`).
- **Mandatory shared secret (`ALIEN_NODE_COOKIE`)**: Both `node-listen` and `node-connect` require `ALIEN_NODE_COOKIE` (a random secret of **16..256 bytes**). If missing or outside `16..256` bytes, both raise `LispError: node-listen/node-connect require env ALIEN_NODE_COOKIE ...`.
- **The cookie never crosses the wire.**
- **Reserved node ids and node `0` on the wire**: A pid minted before `node-listen` carries node `0`; remote frames carry it with the sending node's id instead, so the receiver can route replies. A node-0 pid from a sender without a node id decodes as the unroutable node `4294967295`, never as a local actor. On the stock runtime and under `--acr` alike, node `0` stays a local alias after `node-listen` (`send` and `monitor` treat such pids as local), and `node-listen`/`node-connect` raise `LispError: node-listen/node-connect: node ids 0 ... and 4294967295 ... are reserved; use 1..4294967294`, so `4294967295` can never be this node's id (whose local actors an anonymous peer's replies would otherwise reach) or a connected peer (see [ACR](ACR.md#bounded-dirty-io-pool--dedicated-epoll-reactor)).

```bash
export ALIEN_NODE_COOKIE="$(head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \n')"
```

### Mutual HMAC-SHA256 Challenge-Response Protocol

SHA-256 and HMAC-SHA256 are implemented directly in runtime IR, verified against FIPS 180-4 and RFC 4231 test vectors (and exposed as pure builtins [`sha256`](api-reference.md#6-cryptography-13) / [`hmac-sha256`](api-reference.md#6-cryptography-13)). Every TCP connection executes:

1. **Listener -> Connector**: `"ALNODE02" | Ns`, where `Ns` is 32 random bytes from `getrandom`.
2. **Connector -> Listener**: `Nc | HMAC(cookie, "ALNODE-C" | Ns | Nc)` (`Nc` = 32 random bytes).
3. **Listener check**: Verifies the client MAC in **constant time** (`ct_eq`). Only on success does it reply with `HMAC(cookie, "ALNODE-S" | Nc | Ns)`.
4. **Connector check**: Verifies the server MAC in **constant time** **before sending anything else**.

- **Zero pre-auth parsing/allocation**: No wire frame is parsed and no message memory is allocated before the listener's MAC check succeeds.
- **Handshake timeout**: Every handshake read is bounded by a **5 s** `SO_RCVTIMEO` on both sides.

### Connection Budgets, Flood Eviction & Memory Back-Pressure

- **Pre-auth handshake slots:**
  - **Value:** **32**
  - **Enforcement & Behavior:** Under >32 concurrent unauthenticated handshakes, evicts one pre-auth slot round-robin (**never** evicts an authenticated peer). Under flood, ~7.5% of legitimate connects may be evicted; `node-connect` raises a `LispError` naming the cause and callers should retry.
- **Authenticated connections:**
  - **Value:** **128**
  - **Enforcement & Behavior:** Refuses before greeting when possible, otherwise returns a short rejection after client MAC; connector reports `listener at capacity`.
- **Per-connection pending queue cap:**
  - **Value:** **16 MiB**
  - **Enforcement & Behavior:** Counts bytes of TCP-delivered messages queued in mailboxes (each small message costs its 4 KiB node size). A connection with nothing outstanding always receives its next frame.
- **Process-wide pending queue cap:**
  - **Value:** **256 MiB**
  - **Enforcement & Behavior:** Plus a **32 MiB shared exemption pool** admitting quiet peers holding `<= 256 KiB`, giving a **288 MiB hard total bound** across both live and orphaned (already-closed) connections (measured: 2,000–6,000 connections queueing 256 KiB on a non-receiving actor plateau at `~288 MiB` RSS).
- **Flow-control polling & stall disconnect:**
  - **Value:** **`1..50 ms`** backoff / **`30 s`** stall
  - **Enforcement & Behavior:** Once capped, the connection reader stops reading its socket (applying TCP flow control) and polls with backoff `1 ms -> 50 ms` (which also detects dead peers). If target actors consume nothing for **30 s**, the peer is disconnected. Local `send` stays unbounded.
- **Wire decoding & quotas:**
  - **Value:** **61-bit fixnum** / **8 MiB** symbols / **256** depth / **16 MiB** frame
  - **Enforcement & Behavior:** Frames whose int tag does not fit a 61-bit fixnum are rejected as malformed. Bounded/recoverable decoding enforces `SO_RCVTIMEO`, cursor/depth quotas (AST nesting depth `<= 256`, frames `<= 16 MiB`), and an **8 MiB** remote-symbol interning quota. Packed `f32`/`i32`/`u8-vec` use wire tags `16..18`; futures and closures are rejected on remote TCP messages on every backend.

### Post-Handshake Security & Remote Code Shipping

Before copying the distributed JIT pattern in [`examples/remote_jit_tcp.aln`](../examples/remote_jit_tcp.aln), observe four hard security rules:

1. **No post-handshake encryption or MAC**: Frames *after* the initial challenge-response are **neither encrypted nor MACed**, so an on-path network attacker can read or hijack the stream. Keep TCP actors on **loopback (`127.0.0.1`)** or wrap cross-host traffic in **SSH or WireGuard**.
2. **No port channel binding**: On multi-user hosts, a local user who pre-squats a predictable port could relay an authenticated conversation. Random ports from `/dev/urandom` reduce pre-squatting risk; loopback/tunnel isolation is the real defense.
3. **Never feed remote code to [`xa-jit-call`](api-reference.md#9-live-wx-jit--hardened-sandboxes-4)**: Even an authenticated peer's code is untrusted. Always execute remote ASTs inside **[`(xa-jit-sandbox ...)`](api-reference.md#9-live-wx-jit--hardened-sandboxes-4)** with capabilities **`"none"`** and strict `max-bytes` / `max-steps` limits, and **never grant `"net"`** to sandboxed remote code (otherwise [`node-connect`](api-reference.md#os-thread-actors--distributed-tcp-nodes) turns the host process into an HMAC oracle for any peer it dials).
4. **Validate message shapes before execution**: Always validate incoming message structure, AST node count, nesting depth, and string lengths before dispatching (as [`valid-req-fields-p`](../examples/remote_jit_tcp.aln#L100) in [`examples/remote_jit_tcp.aln`](../examples/remote_jit_tcp.aln) does), dropping malformed messages rather than crashing the listener.
