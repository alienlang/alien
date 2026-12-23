# Wave-T21 Design: Zero-Cost Nominal Newtypes, Read-Only Borrows in `par-let`, Linear Length Arithmetic, and Closed-World `dyn` Verification

Status: **SHIPPED (v6)** : unanimously approved across three independent design reviewers and fully implemented on `main`. All four pillars have landed: Pillar A (zero-cost nominal newtypes: `src/xa_comp_newtype.aln`, `src/xa_comp_nt_erase.aln`, the `t21a` tool shards and `tests/regress/t21-t21a/t21a_*`), Pillar B (read-only `&T`/`!T` borrows inside pure `par-let` plus idiomatic 9-language `alien-render` borrow views), Pillar C (linear vector lengths and guard-derived BCE: `src/xa_comp_vecn_lin.aln`, `src/xa_comp_vecn_unify.aln`, `tests/regress/t21b-t21d/t21c_*`) and Pillar D (closed-world `(dyn Trait)` and inline/`let`/`lambda` refinements in `alien-verify` and `alien-lean`). Pillars A and C share one `(__xa_xif_feat "t21")` interface marker and one per-producer `(xif-unit <idx> <t21-p>)` grouping in `alien-link`.
v2 resolved every Round-1 finding of the three reviewers (labelled `N-*`, `S-*` and `O-*`), v3 every Round-2 finding
(`N2-*`, `S2-*`, `O2-*`), v4 every Round-3 finding (`S3-*`), v5 every Round-4 finding (`S4-*`) and v6 every Round-5
finding (`S5-*`); v4 to v6 touch Pillar C, XIF and the build gates only, leaving Pillars A, B and D as approved in v3. Section 16 maps each finding ID to the section that settles it.

Design baseline: every fact in Section 1 was verified against `main` at `cba736c63` (182 `COMPILER_MODULES`: 162 core
+ 20 ACR), either by reading the named function or by a live run of the `build/alien*` binaries built from that
commit. Line counts are `wc -l` at `cba736c63`. Code sites are named by function; line numbers appear only where they
help a reviewer find a site and may drift.

Scope: Pillar A (compiler-native, zero-cost nominal newtypes that replace the boxing `lib/macros.aln` macro), Pillar B
(read-only borrows of `!T` and `&T` values inside pure `par-let` branches, plus idiomatic `&T` views in `alien-render`),
Pillar C (linear length arithmetic in `(vec T N)` and the five packed families, with runtime guards, guard-derived
bounds-check elimination and proof-tool discharge), Pillar D (closed-world `(dyn Trait)` models, anonymous inline
refinement types and `let` / `lambda` predicates in `alien-verify` and `alien-lean`), plus the Stage-0 module plan, the
per-tool parity plan, the test plan, the Wave-T22 porting targets and the Wave-T23 performance targets.

Out of scope by decision of the wave owner: opaque module exports. No rule below depends on them. Section 15 lists every
file family this wave must not edit.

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

## 0. Decision Summary

- **A1:**
  - **Question:** Surface
  - **Decision:** `(newtype Name Base [field])`, `(newtype (Name a ...) Base [field])`, `(newtype (Name !e ...) Base [field])` and the refined `(newtype Name (Base x pred ...) [field])`, at top level **and inside `(module ...)`**, with no `(import macros)`. Generated names are exactly today's: `make-<n>`, `<n>-<field>` (default field `val`), `<n>-with-<field>`, `<n>-p`. Length parameters in a newtype header are rejected in this wave.
- **A2:**
  - **Question:** Transition
  - **Decision:** `newtype` becomes a compiler declaration. A front-end desugar (`xa-nt-desugar-forms`) rewrites it into a one-field `struct` whose field type is wrapped in the internal marker `(__xa_ntbase Base)`, so module qualification, privacy, exports and impl targets handle it unchanged; every site that reads struct field types strips the marker (Section 2.2). `lib/macros.aln` drops its `defmacro newtype`; `newtype` joins `xa-umac-reserved-p`. Every existing diagnostic is reproduced byte for byte.
- **A3:**
  - **Question:** Static identity
  - **Decision:** Nominal in both checkers: code `"nt:<n>:<rk>"` (`rk` one of `i`, `f`, `o`: the erased representation class, so layout predicates stay context-free) in the mono checker, the same string or the parameterized-nominal term headed `nt:<n>:<rk>` in the generic checker. Compatible only with itself and `any`.
- **A4:**
  - **Question:** Representation
  - **Decision:** Erased to the exact base representation by one erasure stage (`xa-nte-stage`, shared by every front end) that runs after the last nominal check and before the first representation consumer, at `-O1`, at `-O2` (before the `-O2` transforms, with the `-O2` table rebuilt) and under `--no-typecheck`; `xa-nte-assert-done` fails the build if any `nt:` code, cast or helper call survives. Struct layouts read the representation class. Acceptance gate: identical `--emit-air-l` against a hand-written twin using base types.
- **A5:**
  - **Question:** `<n>-p`
  - **Decision:** Kept, as the **base representation test only** (never the refinement), admissible only when every other member of the argument's static type is representation-disjoint from the base (Wave-T18 admissibility). `any`, the base type, overlapping newtypes and first-class use are rejected. Under `--no-typecheck` it is the plain representation test.
- **A6:**
  - **Question:** Type patterns, unions, equality
  - **Decision:** `(: x UserId)` follows the same admissibility (never against `any`, never against `(or UserId OrderId)`); unions over one representation are legal types. `equal` / `eq` between different known nominal identities involving a newtype are rejected.
- **A7:**
  - **Question:** Affine and borrowed
  - **Decision:** `!N` for newtypes over FBIP bases and `&N` for newtypes over any base with a borrowed form (FBIP or plain `vec`, `map`, `record`, `strbuf`, packed vectors), rewritten after newtype collection into internal raw forms `(__xa_ntu RawNominal BaseBang)` / `(__xa_ntb RawNominal BaseAmp)`, intercepted by the nominal readers before the uniqueness readers. Casts propagate uniqueness; field accessors on `!N` / `&N` are **borrow-projecting** in borrow position; erased affine helper calls keep their FBIP owner shape.
- **A8:**
  - **Question:** Refined newtypes
  - **Decision:** Every refined-newtype parameter, return and field carries an implicit `requires` / `ensures` obligation in both proof tools (typed Lean included); the compiler statically rejects any flow from `any` into a refined newtype, so the only way in is `make-<n>`.
- **B1:**
  - **Question:** Why `par-let` rejects borrows
  - **Decision:** Each branch becomes a `(lambda () e)` thunk inside `(__xa_par_run (__xa_par_vec ...))`, and the affine checker rejects outer `!T` / `&T` reads inside a lambda body as captures.
- **B2:**
  - **Question:** New rule
  - **Decision:** The internal shape is recognized; each branch is checked with the outer lambda floor from the same pre-`par-let` consumption state; branches may only read outer `!T` / `&T` values in borrow positions (including the borrow-projecting accessors); consuming, updating, storing, returning, assigning (local or global) or capturing them is rejected. Lexically nested `par-let`, `lambda`, `future`, `spawn`, `pmap-vec`, `pfold` keep today's rule.
- **B3:**
  - **Question:** Runtime soundness
  - **Decision:** Stock runtime: the caller's heap is quiescent during the job (`rt_w2p_pool_enter_steal` / `exit_steal`), thunks are passed by pointer, results are packed, FBIP re-checks regions. Dynamically nested `par-let` (a branch calling a function that runs `par-let`) takes the L1 path, which preserves the same invariants. Under `--acr` (enabled in Wave-T24 after the `rt_acr_copy_capture` audit) spawned branches read private deep copies taken before branch 1 runs inline (Section 3.4).
- **B4:**
  - **Question:** Render views
  - **Decision:** Idiomatic read-only views per target (Rust `&[i64]`, C++20 `const std::vector<int64_t>&`, TypeScript `readonly` / `Readonly<TypedArray>`, Python `Sequence` / `Mapping`); `compact` byte-exact.
- **C1:**
  - **Question:** Length grammar
  - **Decision:** `len ::= nat | N | (+ len len ...) | (- len len) | (* k len) | (* len k)`, `k` a non-negative literal. Canonical form `c0 + sum(ci * vi)` with an unambiguous descriptor tag `#L:` (uppercase, which no lowercased name suffix can contain). Separate parser, normalization and runtime budgets; overflow rejects declarations and widens inferred results.
- **C2:**
  - **Question:** Non-negativity
  - **Decision:** Negative constant lengths are static errors; other signature lengths get runtime `L >= 0` guards; body entailment is one-fact linear entailment; builtin results that cannot be entailed widen to unindexed.
- **C3:**
  - **Question:** Unification
  - **Decision:** Transactional per call: every length constraint of the call (arguments, tuple counts, return) is collected, solved to a fixed point by one-variable elimination, checked (zero residue, divisibility, non-negativity), and committed or rolled back as a unit; order-independent. Gradual and known-unindexed arguments are absorbed and supply no anchor; an expected return type never binds a length (dependent results widen instead); an underdetermined system among fully indexed arguments is an error.
- **C4:**
  - **Question:** Builtins
  - **Decision:** `vec-append`, `vec-push`, `vec-sub` plus `vec-take`, `vec-drop`, `vec-tail` over all six families, registered through `xa-builtin-info-v`, typed in both checkers, `alien-eval` and `alien-air-eval`, with a GC-safe runtime and a fixed error precedence. Vector operands are read-only borrows; the element of `vec-push` is a storing position. Element types unify nominally.
- **C5:**
  - **Question:** Guards and BCE
  - **Decision:** Kinds and presence are checked first, then anchors are bound, then relations are checked. Length relations are learned **only on the success edges of those guards**, inside the H2L bounds-check pass, kept across loops only for unchanged SSA values, and never published as entry facts or AIR facts. No edit to `src/xa_air_opt_{airh,airl_a,airl_b,loop,ipa}.aln`. The inter-procedural `lins` relation is deferred.
- **C6:**
  - **Question:** Proof tools
  - **Decision:** Linear facts discharged by Lean `omega` (Lean 4.36.0, `0 sorry`) and the certifying Fourier-Motzkin kernel; builtin definedness obligations; float lanes fail closed as in Wave-T12.
- **D1:**
  - **Question:** Closed-world `dyn`
  - **Decision:** For a pure, typechecked target reaching `(dyn T)`: collect every pack site of `T` in the whole verification input (lexically resolved, all bodies, impls, defaults, laws, top level), add every impl for packs at a type parameter, model `(dyn T)` as a finite tagged sum (one symbolic tag and receiver per `dyn` value), dispatch as a total `match`, with call-graph edges from each `dyn` call to every packed impl method for termination.
- **D2:**
  - **Question:** Fail closed
  - **Decision:** `T` is closed only when no precompiled unit in the transitive build imports `T`'s module or publishes an impl record for `T`, and the input is a whole program whenever `T` is exported. Undetermined pack types, empty pack sets, impure methods, recursion through `dyn` without a termination measure, `fn` / `any` / `dyn` fields in packed types, exceeded budgets and `--no-typecheck` all fail with exact messages. No axiom is ever assumed.
- **D3:**
  - **Question:** Inline refinement types
  - **Decision:** `(x (T b pred ...))` / `-> (T r pred ...)` desugar to the binder form with capture-avoiding substitution; predicates may mention the binder, every parameter and (in returns) `result`.
- **D4:**
  - **Question:** `let` / `lambda` predicates
  - **Decision:** Scope-aware closedness, alpha-renaming of predicate-local names to fresh names checked against the whole definition, and beta-reduction of `(funcall (lambda ...) ...)` that preserves typed-parameter guards; everything else impure or unmodelled fails closed.
- **M:**
  - **Question:** Modules
  - **Decision:** Four new Stage-0 modules (`xa_comp_newtype`, `xa_comp_nt_erase`, `xa_comp_vecn_lin`, `xa_air_lower_h2l_lin`), each at or under 1,400 LOC; the `par-let` rules extend `src/xa_comp_borrow.aln` (381 to about 680). `COMPILER_MODULES` grows from 182 to 186 (166 core + 20 ACR). Zero `tools/size_ratchet.sexp` edits.

## 1. Ground Truth: What Exists Today

### 1.1 Pipeline Order That Matters Here

- `xa-air-prep-cmod-head` (`src/xa_comp_mod_mprelude.aln`, 2,169 LOC) runs, in order: user macro expansion
  (`xa-expand-user-macros-pm`, `src/xa_comp_mod_macro.aln`, or the cached `pre-p` forms), prelude preparation, the scan
  (`xa-scan-top-loop-pre`, `src/xa_comp_traits_prepass.aln`), `&rest` lowering, `xa-check-fn-caps-mod`,
  `xa-check-unique-mod` (the affine checker in `src/xa_comp_caps_check.aln`), the shake and `xa-check-caps-mod`.
- `xa-air-prep-cmod-tail` then runs the `-O2` precheck (`xa-o2-precheck-mod-with`), the `-O2` transforms
  (`xa-o2-transform-mod-mres-opts`) and `xa-infer-types-mod-core` (`src/xa_comp_types_chk.aln`). Under `-O2` the
  declared-type precheck `xa-o2-precheck-types-with` (`src/xa_comp_mod.aln`) runs first, from
  `xa-air-prep-cmod-canon-tail`.
- `xa-infer-types-mod-core` runs two inference rounds, the mono checker (`xa-typ-chk-defuns-par`), the strict check and
  the generic checker (`xa-typ-gtyp-run-or-defer`, which may defer and then closes over the pre-strip bodies), and only
  then `xa-cmod-set-typtbl` (the codegen type table), `xa-strip-let-ann-mod` and `xa-o2-attach-f64abi` (the unboxed
  `f64` calling convention).
- The generic checker runs only when the module has explicit types and one of ` ?has_gen`, ` ?has_ho`,
  ` ?has_ho_strong` or strict mode is set; the mono checker runs whenever the module has explicit types. **Nominal
  rules must therefore live in the mono checker's codes, not only in the generic checker.** `xa-infer-types-mod-core`
  also has a fast exit (around line 2064) that returns the module untouched when it has no explicit types, no
  strong higher-order use and no `-O2`.
- The multi-target object front end `xa-air-prep-cmod-mt-stash` (`src/xa_comp_mod_obj.aln`, 1,364 LOC) repeats the
  tail sequence inline (`xa-o2-mres-build`, `xa-o2-precheck-types-with`, `xa-o2-precheck-mod-with`,
  `xa-o2-transform-mod-mres-opts`, `xa-infer-types-mod-opts`), so any stage inserted into that sequence must be a
  shared helper called from both places.
- `cflags` slot 10 (`acr-preempt`) is set by `xa-cmod-with-acr-preempt` **after** `xa-air-prep-cmod-opts` returns
  (`xa-acr-front-opts`, `src/xa_acr_compile.aln`), so the affine checker cannot observe `--acr` through it today.
- `xa-scan-record-fntype` stores each function's normalized `(param-codes . ret-code)` (from `xa-norm-type-in`,
  `src/xa_comp_mac.aln`) in the type table that both the mono checker and AIR lowering (`xa-air-l-scan-cmod`,
  `src/xa_air_lower_mod.aln`) read. Guards and calling conventions are derived from those codes.
- Pre-B macro expansion (`xa-expand-macros-pre-b`, `src/xa_comp_mac_module.aln`) runs `xa-ref-desugar`, privacy, Pass
  A, `xa-expand-type-aliases-lim`, `xa-mac-collect-structs` and `xa-mac-expand-top-loop`, in that order.

### 1.2 `newtype` Today

- `lib/macros.aln` (476 LOC, `(module macros ...)`) defines `(defmacro newtype (hdr base-type &rest rest) ...)` at line
  433. It validates with four helpers used by nothing else (`check-newtype-hdr`, `check-newtype-tparams`,
  `valid-type-sym-p`, `valid-type-ident-p`) and emits `(struct ,hdr ((,field ,base-type)))`. The docblock calls it
  "zero-overhead"; it is not.
- Every use in the repository (exhaustive `grep` over `.aln`):
  - `examples/macros_demo.aln:40` `(newtype Score i64)`, used once as `(score-val (make-score 42))`.
  - `tests/run_pkg_test.aln:653-660`: rejects `(newtype or i64)` (`newtype: invalid type name`) and
    `(newtype (Box tuple) (list tuple))` (`newtype: invalid type parameter`).
  - `tools/self_test/xa_st_phases16_17.aln:1587-1599`: `(newtype Bad !nil)` and `(newtype Bad !123)` are rejected
    (`newtype: invalid base type`); `(newtype Good !vec)` must `--macroexpand` to text containing `!vec`.
  - `tools/self_test/xa_st_phases18plus.aln:1768-1802`: `UserId i64`, `Price f64 amount`, `(Tagged a) a`,
    `Scores (vec i64)`; the program prints `(userid-p u)`, `(userid-val u)`, `(price-amount p)`, `(tagged-val tg)` and
    `(at (scores-val sc) 1)` (expected `(t 42 3.5 "hi" 20 ...)` at `-O1`, `-O2` and AArch64); rejections: raw `42`
    for a `U` parameter (`Type error`), field `p` (`invalid field name p`), field `_` (`invalid field name _`),
    `(Bad a a)` (`duplicate type parameter`).
  - `tools/render/xa_render_selftest_regress.aln:504`: `(newtype Score i64)` as renderer input.
  - Name lists that already treat `newtype` as a declaration or reserved word: `src/xa_dwarf.aln:152`,
    `tools/alien_cli/xa_cli_verify.aln:739`, `tools/lean/xa_lean_t15.aln:429`, `tools/verify/xa_verify_t15.aln:1272`,
    `tools/verify/xa_verify_traits.aln:402`, `tools/fmt/xa_fmt_fold.aln:556`; `tools/verify/xa_verify_vc_eval.aln`
    (`xan-norm-struct-form`) flattens the macro's parenthesized field list.
- Live facts (base build, `--lib-dir lib`):
  - Representation: `make-meters` for `(newtype Meters f64)` allocates (`l.alloc (i 24)`, a `RAW_F64_STRUCT`), and
    `meters-val` re-boxes the `f64` (`l.alloc (i 16)`). A `def-` taking `(m Meters)` gets kind `raw-f64-struct`, not
    the unboxed `f64` convention its twin `(m f64)` gets; at `-O2` the AIR-L of a one-line `step` still holds one
    24-byte allocation per call.
  - `(list u (userid-p 42) (equal u o) (vecp u))` with `u`, `o` both wrapping 42 prints
    `(#(__struct_userid 42) nil nil t)`: values print as struct vectors, `vecp` is true.
  - Inside `(module m (export UserId make-userid) (import macros) (newtype UserId i64))`:
    `Module error: exported symbol userid is not defined in module m` (modules expand before user macros).
  - `(newtype Buf !vec)` expands, but any use fails: `Uniqueness error in buf-val: return must be unique !vec`.
  - `(newtype (Cb !e) (fn (i64) i64 !e))`: `Macro expansion error: newtype: invalid type parameter !e`.
  - `(newtype Pos (i64 x (> x 0)))` compiles; `(make-pos -1)` succeeds without `--check-contracts` and raises
    `Contract violation: requires in make-pos` with it.
  - `(+ (make-userid 1) 1)`: `Type error in main: argument to + expected numeric, got struct:userid` (mono checker,
    `xa-typ-chk-bi-args`).
  - Tools: `alien-eval --eval-file` on a newtype program: `Module error: unknown module macros`. `alien-render` emits
    `newtype(userid, i64)` as a call statement in all nine non-compact views and declares no type. `alien-verify` models
    the field as a raw 64-bit slot (`could not prove make-userid i64 raw64 <= 9223372036854775807`).

### 1.3 Nominal Typing, Trait Dispatch and Type Patterns Today

- Codes (`xa-norm-type-in`, `xa-norm-sym-type`): `0` (`any`), `1` (`i64`), base strings, `"struct:<n>"`, `"opt:<m>"`,
  `"tup:<k>"`, `"vecn:..."`, record codes and the lists `(or ...)` / `(opt ...)`. `xa-typ-compat-core-p` accepts
  equal codes, numeric widening, symbol widening, record/map, length-indexed widening, and **`struct:` into `vec`**.
- Generic terms (`xa-gtyp-raw-eval`, `src/xa_comp_types.aln`): base strings, `"struct:<n>"` for a non-parameterized
  declared type (via `xa-gtyp-sym-type`), the parameterized-nominal path of the ` ?typmeta:<n>` arm (frame `0`, with
  `xa-gtyp-chk-targ-kinds`), `"tp"`, `"uv"`, `"g"`, `"h"`, `"fn"`, `"vn"`.
- Traits are fully monomorphized with zero runtime dispatch (`src/xa_comp_traits.aln` header): `xa-tr-rw-method`
  resolves a call through `xa-tr-ty-ident`, the lowercase **raw** type name, so the impl key is nominal by
  construction.
- Wave-T18 type patterns (`src/xa_comp_mty.aln`, 811 LOC): `xa-mty-classes` maps a member to runtime classes
  (`xa-mty-base-classes` for strings, `xa-mty-nom-classes` for declared types), `xa-mty-exact-p` decides exactness and
  `xa-mty-chk-admissible` applies the residual admissibility rule; `xa-mpat-type-test` (`src/xa_comp_mpat.aln`, 1,882
  LOC) builds the runtime test.

### 1.4 `par-let` Today

- Expansion (`xa-mac-rw-par-let`, `src/xa_comp_mac_match.aln`, and its frame-11 continuation in
  `src/xa_comp_mac_expand.aln`): `(par-let ((x e) ...) body)` becomes
  `(let ((__pl_k (__xa_par_run (__xa_par_vec (lambda () e) ...)))) (let ((x (__xa_par_ref __pl_k 0)) ...) body))`.
  `__xa_par_run`, `__xa_par_vec` and `__xa_par_ref` are in `xa-internal-op-name-p`, and macro output may not emit any
  `__xa_` symbol (`Macro output cannot emit internal symbol`), so the shape is compiler-generated only.
- Purity: `src/xa_comp_caps.aln` checks every thunk of `__xa_par_vec` as a parallel worker (`par-let` worker purity,
  `src/xa_comp_caps.aln` near line 735).
- Live rejections:
  - `(def- f ((v &i64-vec)) -> i64 (par-let ((a (sum-v v)) (b (i64-vec-len v))) (+ a b)))`:
    `Borrow error: borrowed parameter v of f cannot be captured by a closure`.
  - A `!i64-vec` parameter read by two branches: `Uniqueness error: cannot capture unique variable in closure: v`
    (`xa-uq-sym-readable-ent`, the `(< vuid (xa-uq-env-lamfloor env))` test).
- Runtime (`src/xa_air_rt_w2_par_pool.aln`, 2,526 LOC): `rt_b_par_run` type-checks the thunk vector, then for `n > 1`
  outside the sandbox and outside a JIT call takes the L0 pool path (`rt_w2p_pool_prep_job`, `rt_w2p_pool_run_l0`) or
  the L1 nested path, else runs the thunks sequentially on the caller's heap.
  - Thunks are passed **by pointer** (`kind 1`: `rt_pool_exec_task` loads `wclo` straight from the job's input array);
    workers read captured values in the caller's heap in place. Futures, by contrast, pack their environment.
  - `rt_w2p_pool_run_l0` and the L1 path bracket the job with `rt_w2p_pool_enter_steal` / `rt_w2p_pool_exit_steal`,
    which save the caller's GC, heap and arena state into an off-heap buffer and install a scratch heap, so the caller
    neither allocates into nor collects its own heap while workers run. The caller waits for `rt_pool_l0_done` (and on
    L1 for `rt_pool_l1_helpers` to reach zero, the Dekker handshake) before `exit_steal`.
  - Results: an immediate is stored raw; anything else is packed by the worker (`rt_w2p_pool_enc_out`,
    `rt_w2p_xfer_pack`) and unpacked into the caller's heap after the join (`rt_w2p_pool_dec_out`).
  - `rt_w2p_enter_multicore` (once per process, `src/xa_air_rt_w2_par_lock.aln`) promotes heap symbols and JIT unit
    constants to permanent memory and forces a major GC before threads spawn; it never freezes user data.
  - A branch that calls a function which itself runs `par-let` (dynamic nesting) reaches the L1 path of
    `rt_b_par_run` (or the sequential fallback when the L1 lock is taken or `n > 16`), which uses the same steal-scratch
    bracketing and join waits.
- Under `--acr`, `par-let` runs through `rt_acr_par_run` (`src/xa_acr_par.aln`): small thunk vectors spawn branches 2 to
  n as green-actor futures (`rt_acr_future`), whose spawn path `rt_acr_par_spawn_green` calls `rt_acr_copy_capture` on
  the thunk, and run branch 1 inline on the caller's heap, then force the futures; large vectors use a chunked path.
- FBIP routines self-guard: `rt_fbip_vec_set` (`src/xa_air_rt_w1_sys.aln`) updates in place only when the object lies in
  the current nursery or arena, or in non-permanent old space with no arena active (then `rt_w1s_fbip_vec_set_old`
  with a write barrier); anything else falls back to the copying `rt_b_vec_set`.

### 1.5 `&T` in `alien-render` Today

`xar-strip-bang` (`tools/render/xa_render_core.aln`) and the Wave-T18 block of `tools/render/xa_render_core_types.aln`
erase every borrow before rendering; `xar-st-t18c-borrows` asserts the nine views are byte-identical to the base-type
twin and that `compact` keeps `&vec` / `&strbuf`. Live rendering of
`(def rd ((v (&vec i64)) (s &strbuf) (m (&map str i64)) (p &i64-vec) (f &f64-vec)) -> i64 ...)`:

- Python `def rd(v: list[int], s: Strbuf, m: dict[str, int], p: list[int], f: list[float]) -> int`
- TypeScript `rd(v: readonly bigint[], s: Strbuf, m: ReadonlyMap<string, bigint>, p: bigint[], f: Float64Array)`
- Rust `pub fn rd(v: Vec<i64>, s: Strbuf, m: HashMap<String, i64>, p: Vec<i64>, f: Vec<f64>) -> i64`
- Go `func rd(v []int64, s Strbuf, m map[string]int64, p []int64, f []float64) int64`
- C++20 `int64_t rd(std::vector<int64_t> v, Strbuf s, std::unordered_map<std::string, int64_t> m, ...)` (by value)
- Swift `func rd(_ v: [Int64], _ s: Strbuf, _ m: [String: Int64], _ p: [Int64], _ f: [Double]) -> Int64`
- Kotlin `fun rd(v: List<Long>, s: Strbuf, m: Map<String, Long>, p: LongArray, f: DoubleArray): Long`
- Erlang: `-spec rd(list(integer()), strbuf(), #{string() => integer()}, ...)`; JS has no annotations.

### 1.6 Length-Indexed Vectors Today

- `src/xa_comp_vecn.aln` (776 LOC): a length slot is a literal count, a rigid parameter (descriptor suffix `"#name"`)
  or a flexible unification variable. `xa-vecn-unify-len` unifies equal counts, equal rigid parameters and binds a
  flexible variable; everything else fails ("a length is never invented"). `xa-gtyp-unify-vn` enforces one-way
  widening (`(vec T N)` flows into `(vec T)`, never back).
- Guards: `xa-vecn-param-len-guard` emits `(__xa_b_fx= (__xa_b_len p) (__xa_b_len anchor))` for parameters sharing a
  symbolic length (nil-tolerant for `(? ...)`), and `xa-vecn-ret-len-guard` / `xa-vecn-wrap-ret-len` check a symbolic
  return length; `xa-vecn-cw-drop-types` keeps both guards through closed-world elision.
- BCE facts: the `-O2` inter-procedural analysis (`xa-o2-bce-*`, `src/xa_comp_o2_noalloc.aln`, 2,618 LOC) builds
  `bcetbl` entries `(ge0s lelens eqls lenks)`; `xa-air-l-bce-apply` (`src/xa_air_lower_mod.aln`) attaches
  `(range 0 MAX)`, `(len-is K)` and `(len-class "cI")` to `def-` parameters, validated by `xa-air-fact-valid-p`
  (`src/xa_air.aln`) and consumed by `xa-air-h2l-bce-param-fact-list` (`src/xa_air_lower_h2l_flow.aln`). Live: the
  `dot-loop` helper of a `(def (dot N) ((a (f64-vec N)) (b (f64-vec N))) ...)` carries `(len-class c0)` on both
  vectors and its loop is versioned (`body_0_lvd0`), so the fast clone runs without per-iteration bounds checks.
- Gaps (live): `(def (f N) ((a (vec i64 (+ N 1)))) ...)` fails with `Type error: Type vec expects 1 type argument, got 2`.
  No vector concatenation, push or slice builtin exists (`sub`, `slice`, `cat` raise `Expected string` on vectors);
  untyped `(append (vec 1 2) (vec 3))` silently returns `#(3)`, and the typed form is rejected
  (`return expected (vec i64), got list (heterogeneous)`).
- Builtin plumbing: fixed-arity runtime builtins are registered in `xa-builtin-info-v` (`src/xa_comp_mac.aln`); the
  runtime closure table `xa-air-rt-bclo-table` (`src/xa_air_rt_link.aln`, 1,975 LOC) is already at the 150-line
  function cap, so a new builtin closure needs that table split first. The default checker types builtin results
  through `xa-typ-eval-call` (`src/xa_comp_types.aln`, 70 lines) and the generic checker through `xa-gtyp-apcv-bi`
  (`src/xa_comp_types_apply.aln`).
- Proof tools: both desugar indexed types into implicit `requires` / `ensures` on the modelled length operator
  (`xan-t12-*` in `tools/verify/xa_verify_t12.aln`, `xal-t12-*` in `tools/lean/xa_lean_t12.aln`); the two float lanes
  have no modelled length, and a length variable reaching a return type on one fails closed
  (`... on an unmodelled float lane, where no length obligation can be discharged`). `alien-verify` already contains a
  certifying Fourier-Motzkin / Farkas linear-integer kernel (`tools/verify/xa_verify_kernel.aln`).

### 1.7 Proof Tools Today: `dyn` and Refinements

- `dyn`: for
  `(def run ((d (dyn Get))) -> (i64 (>= result 0)) (get-val d))` with impls for `One` and `Two`, the program runs
  (`(4 4)`), while `alien-verify` fails with `Unmodelled dyn value: (dyn get) in defun run`
  (`tools/verify/xa_verify_t18b.aln`, 2,033 LOC) and `alien-lean` with `Unmodelled dyn type (dyn get) in defun run`
  (`xal-t18b-chk-reach-dyn`, `tools/lean/xa_lean_t18b.aln`, 2,097 LOC).
- The documented gap (`docs/internals.md`, "Refinement type aliases and the struct-write seal across the four
  readers"): both proof tools reject an anonymous inline refinement type in a parameter or return position, and a
  predicate that binds its own names. Live:
  - `(def half ((x (i64 p (and (> p 0) (< p 1000))))) -> (i64 r (>= r 0)) (/ x 2))` compiles and runs (the compiler
    checks it under `--check-contracts`); `alien-verify`: `Invalid type in half: (i64 p (and (> p 0) (< p 1000)))`
    (`tools/verify/xa_verify_audit.aln`); `alien-lean`: `Type error: inline refinement type (i64 p ...) is not allowed in
    parameter or return position; declare a (type ...) alias` (`tools/lean/xa_lean_t12_pass.aln`).
  - `(type Pos (i64 x (let ((y (- x 1))) (>= y 0))))`: `alien-verify`: `Refinement type alias 'pos' uses the free name
    'y' in its predicate ...` (`xan-t12-pred-free-bad`); `alien-lean`: `... mentions a name other than its binder x;
    a refinement predicate must be closed over its binder` (`xal-t12-pred-closed-p`). The Lean docblock states the
    reason: substituting the subject for the binder could capture a use-site name and yield a vacuous hypothesis such
    as `x < x`.
  - The binder forms `(x i64 (let ((y x)) ...))` and `-> (i64 (let ((z result)) ...))` are already modelled: a false
    postcondition through them is refuted by both tools (`could not prove ensures`, Lean `unsolved goals`).

### 1.8 Size Headroom

`tools/size_ratchet.sexp` is `(max-waivers 0) (files) (funcs)`, so every file and function must meet the caps outright
and this wave adds no entry. Files near the 3,000 cap that this wave touches or must leave alone: `src/xa_air_lower_mod.aln`
(2,998), `tools/xa_run_tests.aln` (3,000), `src/xa_air_lower_plan.aln` (2,936), `tools/xao_linker/xa_xao_interfaces.aln`
(2,944), `src/xa_comp_mac_module.aln` (2,928), `src/xa_air_lower_expr.aln` (2,913), `tools/eval/xa_eval_t12.aln`
(2,852), `tools/eval/xa_eval_modules.aln` (2,805), `src/xa_comp_types_join.aln` (2,783), `src/xa_comp_types_bipoly.aln`
(2,782), `tools/verify/xa_verify_vc_eval.aln` (2,759), `src/xa_air_lower_h2l_flow.aln` (2,737). Functions near the 150
cap that this wave must not grow: `xa-gtyp-eval-vecset` (150), `xa-gtyp-eval-vecref` (148), `xa-gtyp-join-eval` (146),
`xa-o2-pre-loop` (143), `xa-gtyp-eval-bi-poly-cxr` (139), `xa-gtyp-narrow-env-loop` (138), `xa-gtyp-cont-at` (122),
`xa-air-l-cw-ev-form` (120), `xa-gtyp-unify-loop-n` (120).

## 2. Pillar A: Zero-Cost Nominal Newtypes

### 2.1 Grammar and Positions

```text
newtype-decl ::= (newtype hdr base)
               | (newtype hdr base field)
hdr          ::= Name
               | (Name tparam tparam ...)          ; at least one parameter in the list form
tparam       ::= a                                ; a type parameter (may be phantom: unused in base)
               | !e                               ; an effect parameter, classified like `def` headers
base         ::= T                                ; any annotation type, including another newtype
               | (T x pred ...)                   ; a refinement type: binder x, one or more predicates
               | !B | (!B T ...)                  ; an FBIP base: declares an affine newtype (Section 2.7)
field        ::= any binder symbol except p and _ ; default val
```

- Legal at top level and directly inside a `(module ...)` body, like `struct`. Anywhere else it is rejected (message 9).
- A header parameter used as a vector length in the base (`(newtype (Buf N) (vec i64 N))`) is rejected in this wave
  (message 17): newtype codes carry no type arguments, so a length index could be neither checked nor guarded.
- A newtype whose base is, directly or through other newtypes, itself (`(newtype A B)` with `(newtype B A)`) is
  rejected (message 16).
- Examples, all of which compile with no import:

```lisp
(newtype UserId i64)
(newtype OrderId i64)
(newtype Meters f64)
(newtype Price f64 amount)              ; make-price / price-amount / price-with-amount / price-p
(newtype (Id a) i64)                    ; phantom parameter: (Id User) and (Id Order) are distinct, both erase to i64
(newtype (Tagged a) a)                  ; generic: erases to the boxed universal representation
(newtype (Cb !e) (fn (i64) i64 !e))     ; effect-parameterized
(newtype Port (i64 p (and (>= p 1) (<= p 65535))))
(newtype Buf (!vec i64))                ; affine
(module acct (export UserId make-userid userid-val) (newtype UserId i64))
```

### 2.2 Transition from the `lib/macros.aln` Macro

1. **Front-end desugar.** `xa-nt-desugar-forms` (new module `src/xa_comp_newtype.aln`) walks the top-level forms and
   every `(module ...)` body and rewrites `(newtype Hdr Base [field])` to `(struct Hdr (field (__xa_ntbase Base)))`.
   It runs as the first step of `xa-expand-user-macros-pm` (both its no-`defmacro` and its expansion branch, so it
   precedes module flattening), a second time on the result of user macro expansion (a macro-generated top-level
   `newtype` is accepted), and on the cached `pre-p` branch of `xa-air-prep-cmod-head`. It is idempotent and has a fast
   path that returns its input when no `newtype` head occurs. The CLI's macro-expanded bundle (`--macroexpand`, the
   proof-tool front ends) goes through the same entry, so every tool sees the desugared form (O-L7).
2. **Why a struct carrier.** The generated names are exactly those of a one-field struct, so module qualification and
   export checks (`src/xa_comp_mac_module.aln`), privacy (`src/xa_comp_modscope.aln`), Pass A impl targets and the XIF
   trigger names handle a newtype with no edit. `(__xa_ntbase Base)` is an internal head (in `xa-internal-op-name-p`),
   so no user source or macro output can write it.
3. **Every site that reads struct field types strips or intercepts the marker** (N-C5):
   - `xa-mac-collect-hdrs` / `xa-nt-collect-bases` / `xa-mac-collect-bodies` and `xa-mac-expand-defstruct`
     (`src/xa_comp_mac_struct.aln`): newtype carriers seed newtype tables, never struct tables (Section 2.6);
   - `xa-tr-add-fields` (`src/xa_comp_traits.aln`) and `xa-trmp-note-fields` (`src/xa_comp_traits_mp.aln`): read
     `Base` for the carrier's one field;
   - `xa-tr-ty-ident` and the Pass B rewriters in `src/xa_comp_traits_mono.aln`: see a newtype by its raw name only;
   - `xa-scan-pre-metas-loop` (`src/xa_comp_traits_prepass.aln`): accepts `__xa_newtype_meta` and, under
     `--strict-types`, records the helpers' ` ?genfn:` entries like struct helpers;
   - `xa-ref-param-head-p` and the constructor contract builder in `src/xa_comp_refine_ctr.aln`: treat
     `__xa_ntbase` as a field type, so a refined base or refined alias inside it is desugared exactly as a struct field;
   - the metadata pass-through lists of `src/xa_comp_mac_module.aln` (module flattening keeps `__xa_newtype_meta`),
     `src/xa_comp_mac_expand.aln` (top-loop pass-through and `xa-internal-op-name-p`) and `src/xa_comp_mod_macro.aln`
     (user-macro pass-through and the reserved list);
   - `xa-norm-type-validate-app` (`src/xa_comp_mac.aln`): validates `__xa_ntbase`, `__xa_ntu`, `__xa_ntb` by their
     arguments.
4. **`lib/macros.aln`.** The `defmacro newtype`, its four helpers and the export are deleted (476 to about 401 LOC); the
   header comment, the `|macros/newtype|` entry of `valid-fn-sym-p` and the documented export count (16 to 15) follow.
   `newtype` joins `xa-umac-reserved-p` (`Cannot define defmacro with reserved name: newtype`) and the mirrors
   `xao-macro-reserved-p` (`tools/opt/xa_opt_core.aln`) and `s0_is_reserved_macro_name`
   (`tools/bootstrap/stage0_vm.c`). The removal and the reservation land in one commit (workstream R0).
5. **Programs that import macros.** `(import macros)` followed by `(newtype ...)` keeps working. `(macros/newtype ...)`
   and `(m/newtype ...)`, with `m` bound by `(import macros :as m)` in the same scope, are rewritten like the bare form.
6. **Byte-identical diagnostics.** Messages 1 to 8 are identical to the macro's, so `tests/run_pkg_test.aln`,
   `tools/self_test/xa_st_phases16_17.aln` and `tools/self_test/xa_st_phases18plus.aln` pass unchanged; the name check
   rejects the macro's set plus `xa-chk-user-type-name`'s (a superset; the compatibility sweep finds no user of the
   difference). `--macroexpand` of `(newtype Good !vec)` prints `(struct good (val (__xa_ntbase !vec)))`.

### 2.3 Generated Helpers

`xa-nt-expand-decl` emits, for `(newtype UserId i64)`:

```lisp
(__xa_newtype_meta "userid" 0 () i64 "val" nil)
(defun make-userid ((val i64)) -> UserId (__xa_ntwrap UserId val))
(defun userid-val ((__xa_sv UserId)) -> i64 (__xa_ntunwrap i64 __xa_sv))
(defun userid-with-val ((__xa_sv UserId) (__xa_snv i64)) -> UserId (__xa_ntwrap UserId __xa_snv))
(defun userid-p (v) -> bool (__xa_fixp v))
```

- `__xa_newtype_meta` has the canonical **seven-element** shape `(__xa_newtype_meta name ntparams tparams base-raw field
  preds)`: head, a lowercased string name, a non-negative parameter count, the parameter list (its length equal to the
  count), the raw base type with the marker removed, the field name string, and the refinement predicate list (`nil`
  when unrefined). It replaces `__xa_struct_meta` for carriers and is the record published through XIF1.
- `(__xa_ntwrap RawN e)` and `(__xa_ntunwrap RawBase e)` are internal casts, legal only in generated code. Both checkers
  type them as their first argument; the erasure stage removes them.
- Parameterized headers produce generic helpers; effect parameters ride on the helper headers, and value-binding
  helpers take the capability annotation `xa-mac-gen-defun` gives effect-parameterized struct constructors.
- A refined base attaches its refinement through `xa-mac-struct-mk-params`, `xa-ref-upd-param` and `xa-ref-acc-ret`
  (`make-port` requires `(and (>= val 1) (<= val 65535))`; `port-val` ensures it on `result`).
- `<n>-p` is the **representation test of the erased base only**: the guard expression AIR lowering emits for an
  entry guard of that base code (`xa-air-l-cmod-prim-guard-expr`, `xa-air-l-cmod-struct-guard-nonopt`), `t` when the
  base erases to `any`. It never conjoins the refinement (N-H3): an exhaustive typed `match` that relies on it would
  otherwise depend on `--check-contracts`. An affine newtype gets no `-p` helper.

### 2.4 Static Typing

<details>
<summary>Static typing rules (click to expand)</summary>

- **Codes:** `xa-norm-type-in` returns `"nt:<n>:<rk>"` for a declared newtype (symbol or application), from the ` ?ntmeta:<n>` entry seeded by `xa-nt-collect-bases`, before the `struct:` fallback. `rk` is `f` when the erased base is `f64`, `i` when it is `i64`, `o` otherwise. `xa-typ-name` prints `nt:userid:i` as `userid`.
- **Mono compatibility:** No new arm in `xa-typ-compat-core-p`: an `nt:` code equals only itself or `0`; no `struct:` rule fires.
- **Generic terms:** `xa-gtyp-sym-type` returns the same string; a parameterized newtype goes through the ` ?typmeta:` arm of `xa-gtyp-raw-eval` with that head, so arity, kinds and effect variance apply and `(Id User)` never unifies with `(Id Order)`. A module declaring a parameterized newtype sets ` ?has_gen`.
- **Internal raw forms:** `xa-norm-type-in` and `xa-gtyp-raw-eval` intercept `__xa_ntu` / `__xa_ntb` **before** `xa-type-is-unique-p` / `xa-bor-type-p`, recursing on the nominal raw slot (N-C2).
- **Casts:** `__xa_ntwrap` / `__xa_ntunwrap` arms in `xa-typ-eval-call` (default inference, N-M3), `xa-typ-chk-call` (mono check) and `xa-gtyp-apcv-bi` (generic check, beside `__xa_raw_f64_ref`).
- **`<n>-p` calls:** `xa-nt-chk-pred-call` is called from `xa-typ-chk-call` and from `xa-gtyp-apcv-user` (beside `xa-gtyp-gen-pred-call-p`).
- **First-class `<n>-p`:** Refused (message 12) in the bare-symbol and `function` arms of `xa-typ-chk-loop` and of `xa-gtyp-eval`.
- **Equality:** `xa-nt-chk-eq-call` beside `xa-trdyn-eq-chk` in both `xa-gtyp-apcv-fast-bi` and `xa-gtyp-apcv-bi-slow`, and in `xa-typ-chk-call` for the mono checker.
- **`any` into a refined newtype:** Rejected in both checkers (message 18): an argument, return or binding of static type `any` (or an `any`-containing union) where a refined newtype is expected; the generic checker also refuses an unknown value at any position the flow shares with one (elements, record fields, union members, options, function results) and a function taking one widened to `any`, a bare `fn` or an `(fn (any) R)` slot (a type pattern binder such as `(: g fn)`, an `xa-try` result, a `catch-return` result and a fold result joined with an unknown side included), checks the parameters of a function `apply` or `spawn` calls in every mode, refuses a join with `any` that would read the unknown side as one (or that keeps a type also making an effect claim, `xa-gtyp-join-any-keep`), and re-checks a generic instantiated with one (whose predicate-refined parameter is then neither called, read as `any` nor widened to a bare `fn` or container). Unrefined newtypes keep gradual `any` flow.
- **Builtin predicates:** `fixnump`, `integerp`, `f64p`, `functionp`, `pairp` and the other builtin predicates read a newtype through its erased base (`xa-gtyp-narrow-nt-pred`, `xa-typ-pred-refine-nt`; a record base is a map and a tuple a vector, `xa-mty-nt-base-str`): the holding branch keeps the newtype and is dead only when no base value passes.
- **Record patterns:** A field binder reads the field type of every record, typed or inferred map and `any` member, both sides of a fold union included (`xa-mty-member-field`); a type parameter gives `any`, refused when its instance owes an effect obligation (an opaque element under `--strict-types`), and a newtype erased to a map or record is refused at the field and, at the top level, by `xa-mty-chk-nom-adm`. A key an open record (an anonymous tail or a row variable) does not declare is refused in every mode (`xa-mty-open-field`), as `get` refuses it.
- **Builtins on newtypes:** None apply implicitly; a newtype is unwrapped with its accessor or given behavior through `impl`. `print`, `str`, `format-sexp` and map keys take `any` and observe the base value.
- **Variance:** Invariant in type parameters; an effect parameter is covariant exactly when every base occurrence is positive (`xa-gtyp-effvar-tbl`).
- **Negative effect claims:** `xa-gtyp-eff-claim-pol-p` pushes a newtype's base term with the current polarity.

</details>

### 2.5 Runtime Predicates, Equality, Type Patterns and Unions

`UserId` and `OrderId` erase to the same runtime `i64`, so every construct whose answer would depend on the nominal
identity of a runtime value is decided statically or rejected:

1. **`<n>-p` calls.** With `S` the argument's static type and `B` the erased base, the call is admissible when every
   member of `S` other than `n` is representation-disjoint from `B` (Wave-T18 admissibility with the newtype's atoms
   taken from its base). Admitted: `UserId`, `(? UserId)`, `(or UserId str)`. Rejected (message 11): `any`, `i64`,
   `OrderId`, `(or UserId OrderId)`, `(or UserId i64)`. The rule runs in both checkers. A base without a runtime test
   of its own (`xa-mty-nt-test-all-p`: a record, tuple, length-indexed vector, `bool`, nullable, union or parametric
   base) makes `<n>-p` the constant `t`, so it overlaps every member and is admitted only against `n` itself; a
   `sym` class overlaps a singleton symbol (`xa-nt-cls-overlap-p`), and a nullable member code overlaps every class.
2. **`<n>-p` as a value**: rejected (message 12).
3. **`--no-typecheck`**: `<n>-p` is the plain representation test (`(userid-p 42)` is `t`).
4. **Type patterns.** `src/xa_comp_mty.aln` gains `nt:` arms in all five places that classify members (N-C2):
   `xa-mty-base-classes` and `xa-mty-classes` (for `("g" "nt:..." ...)` terms) return the base's classes (member by
   member, a record base a map and a tuple a vector, `xa-mty-nt-classes`);
   `xa-mty-exact-loop` returns nil for any `nt:` string or term, so neither `UserId` nor `(? UserId)` is ever exact and
   `(: x UserId)` is never admissible against `any`; `xa-mty-str-may-p` and `xa-mty-tm-may-p` delegate to the base's
   predicate inclusion, which passes every value for a base without a runtime test (`xa-mty-nt-test-all-p`: a record,
   tuple, `bool`, nullable, union or parametric base). `xa-mpat-type-test` emits the base representation test only.
   A struct, variant or type pattern of a nominal reads a newtype member through its erased base with every nullable
   or union member spread (`xa-mty-rt-nom-p`), so newtypes over `(? Pt)` and `(or Pt str)` pass it like `Pt`; a
   newtype member whose base is unknown (a parametric base erases to the universal representation) refuses every
   struct or variant arm (`xa-mty-nom-nt-atom`). So does a forgery of the nominal (`xa-mty-forge-p`, for a type pattern
   of an exact nominal too): a plain, tuple or heterogeneous vector member whose slot 0 may hold the header
   (`xa-mty-vec-sym-p` reads the slot's classes, an erased newtype such as `Tag0` over `i64` through its base; an ADT's
   header is an integer and a struct's its tag symbol, `xa-mty-hdr-kind`) when the nominal is inexact or the member's
   slots do not fill the declared fields of a variant of that length (`xa-mty-vec-forge-bad-p`; the header test checks
   the tag and the length, never a field, so `(tuple i64 UserId)` forges `(MkO OrderId)` while `(vec i64)` only ever
   forges a genuine `(H3 i64)`, and no plain vector passes the test of a raw unboxed struct, `xa-mty-raw-struct-p`), a
   type parameter or length-indexed vector member (`xa-mty-rigid-p`: it may hold any representation), and an unknown
   member when no unknown value may be cast to the nominal (under `--strict-types`, whenever the pattern binds a
   declared field, `xa-mty-payload-p`). An exact record type pattern checks each field type under
   the same rules against the type the member gives that key (`xa-mty-rec-fld-bad-p`; a key an open or row record does
   not declare holds an unknown value). The arm's binders would read a
   forged value's fields (a `Port` or `OrderId` field) as declared. A nested
   variant or struct pattern carries its nominal and priors in its narrowing marker and is checked by the same rule
   (`xa-mty-chk-var-at`; a struct's fields then read the narrowed value); under `--strict-types` a plain `match` over
   a non-ADT scrutinee binds variant fields opaque (`xa-gtyp-eval-mfld`). A binder the checker types by joining
   members (a final binder arm, the value `(: p vec)`, `(: p map)` or `(: p any)` narrows for `p`, a record field
   binder, a binder of `or` alternatives holding record or type patterns) keeps the gradual join only when it loses no
   member's type; when the join would be `any` (at any step of the join when no member is `any`, so a later
   negative-obligation member cannot wash `any` into itself), or would give an `any` slot or field, a bare container or
   an open record tail to a member without one, or would give a bare vector kind another member's element type and length
   (an inferred length-indexed vector, at any step of the join), the binder takes the closed union of the members
   (`xa-mty-join-lossy-p`), so `(or (tuple i64 UserId) DO)`, `(or UserId i64)` or `(or (vec OrderId 2) vec)` reaches
   the nested pattern or the call instead of `any` or a forged `(vec OrderId 2)`.
5. **Unions** over one representation are legal types; they erase to the base and guard as the base.
6. **Equality.** `equal` / `eq` (and the `__xa_b_` aliases, including those `match` and `case` literal arms expand to)
   between two known, different nominal identities with at least one newtype are rejected (message 13). Through `any`
   they compare base values. Numeric comparisons already reject nominal arguments.

### 2.6 Collection, Layout and Erasure

**Collection.** `xa-nt-collect-bases` runs between `xa-mac-collect-hdrs` and `xa-mac-collect-bodies` (N-C3). It reads
every carrier and every imported `__xa_newtype_meta` (Section 7.1), records ` ?ntmeta:<n>` (the record) and
` ?ntrep:<n>` (the erased raw base and its class), resolving chains with an explicit visited set and rejecting cycles
(message 16). Both `xa-mac-collect-bodies` and `xa-mac-expand-defstruct` decide `isf64raw` / `isi64raw` through
`xa-nt-rep-codes`, so a struct whose fields are all `f64`-based newtypes gets the raw `f64` layout in its metadata and
its constructor alike.

**Representation.** A newtype over a newtype erases recursively. A parameterized newtype whose base mentions no type
parameter (phantom) erases to that base; one whose base mentions a parameter erases to the universal boxed
representation, because codes carry no type arguments (the reason `(Box f64)` is boxed today):

- **`(newtype UserId i64)`:** fixnum; unboxed `i64` wherever `i64` is
- **`(newtype Meters f64)`:** `f64`; raw `f64` in the internal unboxed calling convention, raw structs and AIR-L loops
- **`(newtype Name str)`, `(newtype Scores (vec i64))`, `(newtype Buf (!vec i64))`:** the value itself
- **`(newtype (Id a) i64)`:** fixnum for every `a`
- **`(newtype (Tagged a) a)`:** the universal boxed value
- **`(struct Pt (x Meters) (y Meters))`:** a `RAW_F64_STRUCT`

**Raw structs with newtype fields** (N-C3, N2-C2). The raw constructors stay nominal: `make-<struct>` passes its
nominal arguments directly to `__xa_raw_f64_struct` / `__xa_raw_i64_struct`, whose generic typing
(`xa-gtyp-eval-vec`) accepts them because `xa-typ-all-f64-fields-p` / `xa-typ-all-i64-fields-p` (`src/xa_comp_mac.aln`)
gain one arm reading the `rk` class of an `nt:` code; no `__xa_ntunwrap` is ever written into a raw constructor. Every
raw slot **read** is wrapped: accessors return `(__xa_ntwrap Meters (__xa_raw_f64_ref __xa_sv 1))`, and
`<struct>-with-<field>` wraps each copied, unchanged field it reads back, `(__xa_ntwrap RawFieldType
(__xa_raw_f64_ref __xa_sv i))`, before passing it to the raw constructor. The `match` struct field binding projection,
the raw-struct arm of `xa-mac-pb-compound-sym` (`src/xa_comp_mac_match.aln`, around lines 400 to 402, where
`xa-mac-pb-push-vec` pushes the field reads), wraps its raw reads the same way. `xa-typ-struct-all-f64-p` / `-i64-p`
and every `-O2` user of the two field predicates therefore agree with the layout before and after erasure.

**The erasure stage** (`src/xa_comp_nt_erase.aln`). Erasure has one owner, `xa-infer-types-mod-core`, which every
front end reaches (the stock tail, the multi-target object path, the JIT front end and the per-unit XAO path) (N2-C1):

- After its checks succeed and before `xa-cmod-set-typtbl`, `xa-strip-let-ann-mod` and `xa-o2-attach-f64abi`, it calls
  `xa-nte-cmod` when `(and (xa-nte-needed-p st0) (null (xa-sb-has-p " ?nt_erased" st0)))`.
- Its fast exit (around line 2064) is taken only when `(null (xa-nte-needed-p st0pre))`; when a newtype is present the
  same erasure call runs on that branch too.
- It calls `xa-nte-assert-done` at every exit.

So erasure is idempotent (the flag) and cannot be skipped by any front end. On top of that, the shared helper
`xa-nte-stage`, called from both `xa-air-prep-cmod-tail` (`src/xa_comp_mod_mprelude.aln`) and
`xa-air-prep-cmod-mt-stash` (`src/xa_comp_mod_obj.aln`) in place of their inline `-O2` sequence (N-C1), moves erasure
**before** the `-O2` transforms when a newtype is present:

1. no newtype: today's sequence, byte-identical;
2. newtype, typechecking on: the `-O2` declared-type precheck (when `-O2`), `xa-infer-types-mod-core` in check-only mode
   on the unerased module (nominal checks; its erasure call sets the flag on the returned module), then, under `-O2`,
   a rebuilt `-O2` table (`xa-o2-mres-build` on the erased module; the stale `mres0` is never reused),
   `xa-o2-precheck-mod-with` and `xa-o2-transform-mod-mres-opts` on the erased module, then the final
   `xa-infer-types-mod-core` with `do-chk` nil, whose erasure call is a no-op because the flag is set;
3. newtype, `--no-typecheck`: `xa-nte-cmod` first, then the same `-O2` steps and final pass;
4. always: `xa-nte-assert-done`.

`xa-o2-pre-check-call` (`src/xa_comp_o2_noalloc.aln`, 40 lines) gains one arm accepting the two-argument casts and
checking only `(nth 1 args)`, for any unerased call reaching it; `xa-o2-pre-loop` (143) is not touched.

**What `xa-nte-cmod` does.**

- Rewrites every `nt:` code in the codegen function-type table, in `opt:` codes and inside `(or ...)` / `(opt ...)`,
  re-normalizing unions (`(or UserId OrderId)` becomes `1`).
- Erases field codes of every `__xa_struct_meta` and `__xa_data_meta` **and** the struct and data field codes kept in
  `st0` (the module's `stypes`), keeping the pre-erasure `st0` for a deferred generic check (N-C5).
- Removes `__xa_ntwrap` / `__xa_ntunwrap`.
- Rewrites helper calls (`make-<n>`, `<n>-<field>`, `<n>-with-<field>`) to guard-only identities
  `(let ((g e)) (if <guard g> g (__xa_b_error "Runtime type error\n")))`, where `<guard g>` is the AIR entry guard of
  the erased base code (plain `e` when that code is `0`). For `(n-with-<field> u e)` both `u` and `e` are evaluated in
  order and both guarded (N-M1). A known-unique operand of an affine helper is not re-guarded and the result is wrapped
  in `(__xa_uniq "<base>" ...)`, so `xa-air-l-uniq-expr-base` still picks the in-place `rt_fbip_*` routine for a later
  update (N-C4). Under `--check-contracts`, refined helpers stay calls. Admissible `<n>-p` calls become the
  representation test.
- Tracks lexical shadowing (N-M1): a call whose head is bound by `let`, `let*`, `lambda`, `mv-let`, `bind` or a
  parameter of the enclosing function is a call of that binding, never rewritten.
- Sets ` ?nt_erased`. `xa-nte-assert-done` raises `Internal error: newtype erasure did not run` when `nt` holds and the
  flag is missing, and `Internal error: newtype code nt:<n> survived erasure` when any `nt:` code, cast or helper-call
  shape the pass rewrites remains.

**Zero cost.** After the stage, a newtype program is the base program plus guard-only identities, which fold away
whenever the operand's kind is known (an `f64+` result, a literal, a guarded parameter). The gate
(`t21a_air_identity_*`): each Section 2 example and its hand-written twin (newtypes replaced by bases, helper calls by
their arguments) give identical `--emit-air-l` after renaming helpers, at `-O1` and `-O2`, on x86-64 and AArch64.

**Observable changes** (deliberate, documented): a newtype value prints as its base value; runtime class tests answer
for the base; `equal` through `any` compares base values; a struct with newtype fields may become a raw struct;
`newtype` works in modules and without an import. The only repository program that prints a newtype value
(`examples/macros_demo.aln`, `(score-val (make-score 42))`) still prints `42`.

### 2.7 Affine and Borrowed Newtypes

- **Rewrite point.** `xa-nt-rw-forms` runs after `xa-nt-collect-bases` (so local and imported newtypes are known) and
  before any checker (N-H1). It rewrites `!N` / `(!N a ...)` to `(__xa_ntu RawNominal BaseBang)` and `&N` /
  `(&N a ...)` to `(__xa_ntb RawNominal BaseAmp)`, keeping the full nominal raw type (`(Id User)` stays `(Id User)`), for
  example `(__xa_ntu (Scores) (!vec i64))`. A bare affine newtype `Buf` is rewritten to `(__xa_ntu Buf (!vec i64))`.
- **Readers.** Nominal readers intercept the forms first (Section 2.4). `xa-type-is-unique-p` / `xa-type-unique-base`
  read `__xa_ntu` as its `BaseBang`; `xa-bor-type-p`, `xa-bor-base` and `xa-bor-erase` read `__xa_ntb` (base from
  `BaseAmp`, erasure to the nominal type) (N-C4). `xa-bor-tree-has-loop` (Pass A) rejects `&<ident>` for any identifier
  that is not a borrow head, so a borrow of an unknown type name cannot slip past.
- **Casts and uniqueness** (N-C4). `xa-uq-eval-call` gains arms for the casts: a `uvar` or `ufresh` operand yields a
  consumed `ufresh` of the same base, a `ubor` operand yields `ubor`, anything else `'shared`.
- **Borrow-projecting accessors** (N-C4, O-M5). For a newtype whose base has a borrowed form, `(<n>-<field> b)` (or a
  chain of such accessors over one variable) with `b` a `&N` parameter (`ubor`) or a `!N` owner (`uvar`) in a borrow
  position reads `b` in borrow mode and yields `(ubor Base ...)`: the base value may be read, re-lent or passed to
  read-only builtins, and every Wave-T18 escape rule applies to it. Outside a borrow position the accessor keeps
  consuming semantics (`buf-val` moves the vector out), so a projection of a `&N` parameter there is a borrow error.
  This is what makes `&Buf` parameters and `par-let` over a `Buf` usable.
- **Plain-base borrows** (Wave-T24). `&N` also applies to a non-affine newtype whose erased base `B` is a plain
  container with a borrowed form (`xa-nt-amp-base`: `!B` is a well-formed unique type), for example
  `(newtype Scores f64-vec)` as `(__xa_ntb Scores &f64-vec)`; `!N` there stays message 14. The borrow slot, the
  projection rules above, `par-let`, XIF1 signature text and the proof and render views are the same as for an affine
  base. In the XAO linker, a unit whose isolated interface names a sibling newtype gains its `t21` marker only from
  its own phase-2 re-derivation, so phase-2 items (only) count such pending producers as marked
  (`xal-xif-meta-text-refine`, `xal-t21a-relax-pending`); mutually dependent units then refine in one round, and the
  strict producer check still guards the final interfaces and every object compile.
- **Affine newtypes.** `make-buf : (!vec i64) -> Buf` consumes, `buf-val : Buf -> (!vec i64)` consumes in a consuming
  position, `buf-with-val` consumes both; a `Buf` may appear only where a `!` type may.
- `__xa_ntu`, `__xa_ntb`, `__xa_ntbase`, `__xa_ntwrap`, `__xa_ntunwrap` and `__xa_newtype_meta` are internal heads.
- `!UserId` and `&UserId` (base `i64`) are rejected (messages 14 and 15); `!Scores` (plain `f64-vec` base) is message 14.

### 2.8 Traits, `dyn`, Effects and Claims

- `(impl (Show UserId) ...)`, `(impl (Show OrderId) ...)` and `(impl (Show i64) ...)` coexist (keys `userid`,
  `orderid`, `i64` from `xa-tr-ty-ident`), with zero runtime dispatch; cross-unit impls use the existing impl records
  plus the newtype record.
- `(pack-dyn Show u)` packs the `UserId` thunks with the erased receiver; `dyn` is opaque.
- Effect-parameterized newtypes follow the one-field-struct rules.

### 2.9 Proof Tools and Views

Section 8.1 has the per-tool contract. Both proof tools read the CLI's expanded bundle, where a newtype is the carrier
`(struct Name (field (__xa_ntbase Base)))`; they synthesize the `make-<n>`, `<n>-<field>`, `<n>-with-<field>` and
`<n>-p` models directly from that carrier and its refinement, without relying on the compiler's generated helper bodies
(O2-L2). `alien-verify` and the untyped `alien-lean` path model a newtype as its base value with the helpers as guarded
identities. A refined newtype contributes an implicit `requires` for every parameter,
an implicit `ensures` for every return and a field invariant for every field typed with it, so every call site carries
the obligation, including one whose argument comes from an untyped context (O-C1). The typed Lean path emits
`structure UserId where val : Int` **without** a proof field and carries the refinement as the same implicit
obligations (O-M9), so no constructor is ever unprovable at extraction. `alien-render` follows Section 8.2.

### 2.10 Diagnostics (Exact Text)

1. `newtype: invalid type name <h>`
2. `newtype: invalid type header <h>`
3. `newtype: generic type header expects at least 1 type parameter <h>`
4. `newtype: invalid type parameter <p>`
5. `newtype: duplicate type parameter <p>`
6. `newtype: invalid base type <b>`
7. `newtype: invalid field name <f>`
8. `newtype: expected (newtype Name BaseType [field-name])`
9. `newtype: a newtype declaration is only allowed at top level or directly inside a module`
10. `Cannot define defmacro with reserved name: newtype` (existing format)
11. `Type error: <n>-p cannot distinguish <n> from <T> at run time; newtypes are erased to their base representation, so test a tagged data type instead`
12. `Type error: newtype predicate <n>-p cannot be used as a value; its answer depends on the static type of its argument`
13. `Type error: <op> compares <A> with <B>; newtypes are erased to their base representation, so unwrap both sides or compare values of one type`
14. `Type error: !<n> is not a unique type: newtype <n> erases to <base>, which has no unique form`
15. `Type error: &<n> is not a borrow type: newtype <n> erases to <base>, which has no borrowed form`
16. `newtype: cyclic newtype definition <a> -> <b> -> ... -> <a>`
17. `newtype: length parameter <N> is not supported in a newtype header`
18. `Type error: a value of type <T> cannot flow into refined newtype <n>; construct it with make-<n>`

## 3. Pillar B: Read-Only Borrows Inside Pure `par-let`

### 3.1 Why `par-let` Rejects Borrows Today

`par-let` is expanded before the affine checker runs (Section 1.4), so the checker sees
`(__xa_par_run (__xa_par_vec (lambda () e1) (lambda () e2)))`. Evaluating a `lambda` raises the environment's lambda
floor (`xa-uq-env-lamfloor`) to the first uid the lambda binds; `xa-uq-sym-readable-ent` treats a read below the floor
as a capture and rejects it for a `!T` owner, and `xa-bor-read` rejects it for a `&T` parameter. The rule is right for
an arbitrary closure; it is too strict for `par-let`, whose thunks are compiler-generated, called exactly once and
joined before `par-let` returns.

### 3.2 Why a Read-Only Borrow Across Branches Is Race-Free and Leak-Free

1. **Structured fork-join.** The thunks exist only inside an internal shape no user source or macro output can write.
   `rt_b_par_run` returns only after every task finishes: the L0 path waits for `rt_pool_l0_done` to reach the worker
   count, the L1 path waits for `rt_pool_l1_done` and then for `rt_pool_l1_helpers` to drop to zero (the Dekker
   handshake), and the sequential path calls the thunks in order. Trapped tasks are reported after the wait.
2. **Purity.** Every thunk is checked as a pure parallel worker (`src/xa_comp_caps.aln`).
3. **No consumption, no mutation.** A branch uses an outer `!T` owner or `&T` parameter only in a borrow position (a
   read-only builtin slot, a `&` parameter slot, a `cc-borrow` read, or a borrow-projecting newtype accessor, Section
   2.7). Consuming, updating, storing, returning, assigning, binding to a `!` binder or capturing it in a nested
   closure is rejected, so no thread writes the borrowed spine during the job.
4. **Sibling exclusivity.** Every branch starts from the same pre-`par-let` consumption state and none may consume or
   update an outer unique variable, so no branch invalidates what a sibling reads; two branches may read the same
   variable.
5. **No leak through results.** A branch may not return the borrowed variable. Pool results are packed by the worker and
   unpacked into the caller's heap after the join; on the sequential path an element read is a shared value (Wave-T18
   rule 5).
6. **Lexically unstructured lifetimes stay rejected.** Inside a branch, `lambda`, `future`, `spawn`, `pmap-vec`, `pfold`
   and a lexically nested `par-let` keep today's capture rule. **Dynamic** nesting (a branch calls a function that runs
   its own `par-let` over values it owns or borrows) is allowed: the callee's own checking applies, and at run time the
   inner job takes the L1 path or the sequential fallback, both of which satisfy I1 to I6 (N-H2).

### 3.3 Static Rules

All logic lives in `src/xa_comp_borrow.aln` under the prefix `xa-borp-`, reached through thin arms in
`src/xa_comp_caps_check.aln`:

- `xa-uq-eval-call` gains, before its `__xa_par_run` arm,
  `((and (equal hn "__xa_par_run") (xa-borp-shape-p args)) (xa-borp-eval args env dead uid kstk state))`.
  `xa-borp-shape-p` accepts exactly one argument `(__xa_par_vec th ...)` of `(lambda () body)` thunks.
- `xa-borp-eval` falls back to today's path when `xa-borp-in-branch-p` finds a `par-branch` frame on `kstk` (lexical
  nesting). Otherwise it evaluates the first thunk **body** with the unchanged environment (same lambda floor, so an
  outer read is not a capture), `borrow-p` nil, the pre-`par-let` dead set and the current uid, under a new frame
  `(par-branch i bodies pre-dead floor env)`, `floor` being the uid counter at the branch start.
- `xa-uq-cont` gains one arm delegating `par-branch` frames to `xa-borp-cont`, which for branch `i`:
  1. rejects a result that is an outer owner (`uvar` with uid below `floor`) or a `ubor`: message B1;
  2. rejects any outer unique variable dead after the branch but not before: message B2;
  3. continues with the next body from `pre-dead`, and after the last continues the enclosing frame with `'shared` and
     `pre-dead`, so a borrowed `!T` stays owned and live after the `par-let`.
  The affine checker is pure (it may run in `pmap-vec` workers), so it records nothing in the module for `--acr`; the
  same checks govern `--acr` builds (Section 3.4).
- **Assignment** (N-C6). `xa-uq-eval-setq` (`src/xa_comp_caps_check.aln`, 25 lines) calls
  `(xa-borp-chk-setq vn hit kstk)` first: inside a `par-branch` frame, a `setq` of a global (`hit` nil) or of a local
  whose uid is below `floor` is rejected with B3, independently of the purity check.
- A `&T` read inside a branch goes through `xa-bor-read` unchanged, with every Wave-T18 escape rule.
- `-O2`: `src/xa_comp_o2_fbip.aln` keeps disqualifying lambda-captured unannotated parameters (conservative); declared
  `!T` owners keep their FBIP labels from the owner map.

Example now accepted (live-rejected at the base, Section 1.4):

```lisp
(def- sum-v ((v &i64-vec)) -> i64 (i64-vec-sum v))
(def- stats ((v !i64-vec)) -> !i64-vec
  (let ((s (par-let ((a (sum-v v)) (n (i64-vec-len v))) (+ a n))))
    (i64-vec-set v 0 s)))                ; in place after the join
```

Diagnostics (exact text; branches numbered from 1):

- B1 `Borrow error: par-let branch <i> cannot return the borrowed variable <v>`
- B2 `Borrow error: par-let branch <i> cannot consume or update the outer unique variable <v>; par-let branches may only read it`
- B3 `Borrow error: par-let branch <i> cannot assign the outer variable <v>`

Wave-T24 retired the former `--acr` rejection B4, so these three apply to every runtime. Lexically nested constructs keep the existing capture messages.

### 3.4 Runtime and GC Invariants

No runtime routine changes. The design relies on these invariants of the stock runtime, written into `docs/air.md` and
`docs/concurrency-guide.md` as a contract and each pinned by a regression:

- **I1:**
  - **Invariant:** **Caller-heap quiescence.** From `rt_w2p_pool_enter_steal` to `rt_w2p_pool_exit_steal` the caller allocates only on its steal scratch heap and runs no collection of its own heap; workers allocate on their own scratch heaps. A worker's collection copies only its own spaces and leaves pointers into the caller's heap untouched, as for every shared capture today.
  - **Where it holds:** `rt_w2p_pool_enter_steal`, `rt_w2p_pool_run_l0`, the L1 branch of `rt_b_par_run`
- **I2:**
  - **Invariant:** **Join completeness.** Every task finishes, and on L1 every helper leaves, before `exit_steal` returns.
  - **Where it holds:** `rt_pool_l0_done`, `rt_pool_l1_done`, `rt_pool_l1_helpers`
- **I3:**
  - **Invariant:** **Happens-before.** Release publication and acquire completion order every caller update before the job and every worker read before the caller's next update.
  - **Where it holds:** `store-rel` / `load-acq` on the job and done words
- **I4:**
  - **Invariant:** **No copy, freeze or pin of inputs.** Thunks are passed by pointer (`kind 1`); only outputs are packed. `rt_w2p_enter_multicore` freezes symbols and JIT constants only; its first-entry major GC may promote a young borrowed `!T`, updating roots.
  - **Where it holds:** `rt_pool_exec_task`, `rt_w2p_enter_multicore`
- **I5:**
  - **Invariant:** **FBIP after the join.** The in-place routine re-checks the region (nursery or arena: in place; non-permanent old space without an arena: in place with the barrier; otherwise copy).
  - **Where it holds:** `rt_fbip_vec_set` and the other `rt_fbip_*` routines
- **I6:**
  - **Invariant:** **Sequential path.** On the caller's heap; a collection updates the caller's binding and the closure environment, both roots.
  - **Where it holds:** the fallback loop of `rt_b_par_run`
- **I7:**
  - **Invariant:** **No reordering across the join.** `rt_b_par_run` is a `call.rt` with `read write alloc` effects.
  - **Where it holds:** AIR effect attributes

Regressions, each at `-O1`, `-O2`, GC64K and AArch64: `t21b_par_borrow_fbip_after_ok`, `t21b_par_borrow_gc64k_ok`,
`t21b_par_borrow_seq_sandbox_ok`, `t21b_par_borrow_first_multicore_ok`, `t21b_par_borrow_air_order` and
`t21b_par_borrow_dyn_nested_l1_ok` (a branch calls a helper that runs its own `par-let` over a borrowed vector, so the
inner job runs on L1; values equal to the sequential build).

**`--acr` (Wave-T24 audit).** Wave-T21 first shipped `--acr` fail-closed (N-C6, N-M4): every ACR front half ran a
pure post-preparation scan, `xa-borp-acr-reject`, that rejected accepted `par-let` borrows with B4. Wave-T24 audited
`rt_acr_par_run`, `rt_acr_future`, `rt_acr_par_spawn_green`, `rt_acr_copy_capture`, `rt_w2p_copy_capture` and
`rt_acr_force` for every borrowable family and memory region and removed the scan:

- Each spawned thunk's capture graph is deep-copied on the caller's thread before branch 1 runs. The copy covers the
  caller's nursery `[nursery-start, hp)`, where every `with-arena` frame lives, and old space `[old-start, old-bump)`,
  where `rt_w2s_alloc_old_large` blocks and a green actor's own capture block live, with the GC's pointer-field rules;
  `strbuf` (subtag 208) and packed vectors are pointer-free and copied whole. Spawned branches never read the caller's
  heap, so branch 1's collections, an arena reset and an error unwind past `with-arena` (branch 1 raising before the
  others finish) cannot reach them.
- The copy never writes the caller's objects, so the borrowed owner keeps its region and updates in place after the
  join; a nested `par-let` in a branch copies from that branch's heap.
- Soft out-of-memory during the copy (the copy space or a registration table cannot be mapped) makes the branch a lazy future evaluated on
  the caller's heap at the join instead of aborting with the mutable-cell message.

The invariants are written in `docs/air.md` (A1 to A4) and pinned by `t24_acr_par_borrows_ok`,
`t24_acr_par_borrows_acr_live` and `t21b_par_borrow_acr_scan_ok`.

### 3.5 Idiomatic `&T` Views in `alien-render`

Borrows stop being erased in the non-compact views. A new `xar-t21-bor-view` (`tools/render/xa_render_t21.aln`) is
consulted by each target's parameter emitter for a borrowed parameter. Map views follow each view's existing map
representation (Rust and Go render typed maps over their universal `Val` / `any` maps, as `tools/render/xa_render_t15.aln`
does) (N-H4):

<details>
<summary>Borrow view per target (click to expand)</summary>

- **`(&vec i64)`:**
  - **Python:** `Sequence[int]`
  - **TypeScript:** `readonly bigint[]`
  - **Rust:** `&[i64]`
  - **C++20:** `const std::vector<int64_t>&`
  - **Go:** `[]int64`
  - **Swift:** `[Int64]`
  - **Kotlin:** `List<Long>`
  - **Erlang:** `list(integer())`
  - **compact:** verbatim
- **`(&vec Pt)`:**
  - **Python:** `Sequence[Pt]`
  - **TypeScript:** `readonly Pt[]`
  - **Rust:** `&[Pt]`
  - **C++20:** `const std::vector<Pt>&`
  - **Go:** `[]Pt`
  - **Swift:** `[Pt]`
  - **Kotlin:** `List<Pt>`
  - **Erlang:** `list(pt())`
  - **compact:** verbatim
- **`(&map str i64)`:**
  - **Python:** `Mapping[str, int]`
  - **TypeScript:** `ReadonlyMap<string, bigint>`
  - **Rust:** `&HashMap<Val, Val>`
  - **C++20:** `const std::unordered_map<std::string, int64_t>&`
  - **Go:** `map[any]any`
  - **Swift:** `[String: Int64]`
  - **Kotlin:** `Map<String, Long>`
  - **Erlang:** `#{string() => integer()}`
  - **compact:** verbatim
- **`&i64-vec`:**
  - **Python:** `Sequence[int]`
  - **TypeScript:** `readonly bigint[]`
  - **Rust:** `&[i64]`
  - **C++20:** `const std::vector<int64_t>&`
  - **Go:** `[]int64`
  - **Swift:** `[Int64]`
  - **Kotlin:** `LongArray`
  - **Erlang:** `list(integer())`
  - **compact:** verbatim
- **`&u8-vec`, `&i32-vec`:**
  - **Python:** `Sequence[int]`
  - **TypeScript:** `Readonly<Uint8Array>`, `Readonly<Int32Array>`
  - **Rust:** `&[u8]`, `&[i32]`
  - **C++20:** `const std::vector<uint8_t>&`, `const std::vector<int32_t>&`
  - **Go:** `[]uint8`, `[]int32`
  - **Swift:** `[UInt8]`, `[Int32]`
  - **Kotlin:** `ByteArray`, `IntArray`
  - **Erlang:** `list(integer())`
  - **compact:** verbatim
- **`&f64-vec`, `&f32-vec`:**
  - **Python:** `Sequence[float]`
  - **TypeScript:** `Readonly<Float64Array>`, `Readonly<Float32Array>`
  - **Rust:** `&[f64]`, `&[f32]`
  - **C++20:** `const std::vector<double>&`, `const std::vector<float>&`
  - **Go:** `[]float64`, `[]float32`
  - **Swift:** `[Double]`, `[Float]`
  - **Kotlin:** `DoubleArray`, `FloatArray`
  - **Erlang:** `list(float())`
  - **compact:** verbatim
- **`&strbuf`:**
  - **Python:** `Strbuf`
  - **TypeScript:** `Readonly<Strbuf>`
  - **Rust:** `&Strbuf`
  - **C++20:** `const Strbuf&`
  - **Go:** `Strbuf`
  - **Swift:** `Strbuf`
  - **Kotlin:** `Strbuf`
  - **Erlang:** `strbuf()`
  - **compact:** verbatim
- **`(&record (:k T) ...)`:**
  - **Python:** the record's `TypedDict`
  - **TypeScript:** `Readonly<Rec>`
  - **Rust:** `&HashMap<Val, Val>` (the record comment as in `tools/render/xa_render_t15.aln`)
  - **C++20:** `const Rec&`
  - **Go:** `map[any]any`
  - **Swift:** `Rec`
  - **Kotlin:** `Rec`
  - **Erlang:** the map spec
  - **compact:** verbatim
- **`&Buf` (newtype):**
  - **Python:** `Buf`
  - **TypeScript:** `Readonly<Buf>`
  - **Rust:** `&Buf`
  - **C++20:** `const Buf&`
  - **Go:** `Buf`
  - **Swift:** `Buf`
  - **Kotlin:** `Buf`
  - **Erlang:** `buf()`
  - **compact:** verbatim

</details>

- **Call sites.** Rust renders an argument in a `&` slot as `&arg`; a borrowed parameter re-lent renders bare.
- **Bodies.** Rust uses `v.len()` and `v[i as usize]` on slices; every Rust prelude helper reachable from a borrowed
  parameter takes `&[T]` / `&HashMap<Val, Val>`. Python imports `Sequence` and `Mapping` from `collections.abc` when used.
- **Read-only targets.** Go, Swift, Kotlin `List` / `Map`, Erlang and JavaScript keep their types; Go and Erlang add one
  comment line naming the borrowed parameters.
- **`compact`** stays byte-exact.
- **Self-test.** `xar-st-t18c-borrows` changes from byte identity to: `compact` keeps every `&` spelling; each view
  contains the table's spelling; each view whose toolchain is present type-checks or compiles (`rustc`,
  `g++ -std=c++20`, `tsc --noEmit` for TypeScript, Python `ast.parse`, `gofmt -e`, `erlc`, `swiftc`, `kotlinc`), with
  `[SKIP] <check>: <tool> not found` otherwise.

## 4. Pillar C: Linear Length Arithmetic

### 4.1 Grammar, Canonical Form and Encoding

```text
len ::= n                      ; integer literal, 0 <= n <= 1048576
      | N                      ; a length parameter declared in the generic header
      | (+ len len ...)        ; two to eight operands
      | (- len len)            ; exactly two operands
      | (* k len) | (* len k)  ; k an integer literal, 0 <= k <= 1048576
```

- Legal in every length slot Wave-T12 accepts: `(vec T len)`, `(!vec T len)`, `(&vec T len)`, the packed families with
  `!` / `&`, record fields (Wave-T15) and nested positions such as `(? (vec T len))`. Not legal in newtype headers
  (message 17).
- **Canonical form.** `xa-vlin-norm` folds an expression to `c0 + sum(ci * vi)` with nonzero `ci`, variables sorted by
  lowercase name, repeated variables merged, using exact integer arithmetic and the work budget below. A form with no
  variable becomes the literal count; `0 + 1 * v` becomes the atomic slot `v`; every existing Wave-T12 path keeps
  seeing exactly its slots today.
- **Generic term.** A compound slot is `("lin" c0 ((v1 . c1) ...))`, each `vi` a rigid parameter or a flexible variable
  as `xa-vecn-len-rigid-p` / `xa-vecn-len-var-p` recognize them, identified by unifier identity (`xa-gtyp-uv-key`), never
  by display name.
- **Descriptor encoding** (S-H3). The suffix of a compound descriptor is `#L:` followed by the internal canonical text,
  for example `vecn:#L:(+ 1 n)` and `f64vn:#L:(+ -1 (* 2 n))`. Name suffixes are always lowercased, so `#L:` (uppercase)
  can never begin one, even for a symbol written `|L:(+ 1 n)|`; `xa-vecn-desc-sym-name` and `xa-typ-vecn-len` return nil
  for it. The internal text may contain negative literals; it is never shown to users or written to XIF.
- **User-facing printing.** Diagnostics and XIF print a grammar-valid form: the positive terms `P` and the negated
  negative terms `Q` as `P` when `Q` is empty, else `(- P Q)`, each side a literal, a variable, `(* k v)` or a
  `(+ ...)` of those (`(- (+ m n) 1)`, `(- 0 n)` only where a signature wrote it and its guard rejects it at run time).
- **Sum nesting** (S3-H3). A canonical form has at most eight variables plus a constant, so up to nine terms, while a
  surface `+` takes at most eight operands. The printer emits a deterministic right-associated chunking: terms in
  canonical order (constant first, then variables by name), the first seven followed by a nested `(+ ...)` of the rest
  when there are more than eight (`(+ 1 (* 2 a) b c d e f (+ g h))`), applied recursively; with at most nine terms the
  result has at most one nested level, so it stays within the 32-node and depth-8 parse budget. The same rule is used
  for each side of a printed `(- P Q)`. Test `t21c_xif_roundtrip_9term_ok` exports and imports
  `(+ 1 (+ a b c d e f g h))` and compares canonical forms.
- **Canonical bound** (S2-H3). Every **declared** length must normalize to a canonical form whose constant and every
  coefficient lie within `[-1048576, 1048576]`; otherwise the declaration is rejected (C7) even when each surface literal
  was within bound (`(* 1048576 (* 2 N))` normalizes to coefficient 2097152 and is rejected). So every literal of the
  printed form is within the surface bound and the printed text always re-parses to the same canonical form; XIF
  carries only that text. Tests: `t21c_xif_roundtrip_max_ok` exports and imports `(* 1048576 N)` and
  `(- (+ 1048576 n) 1048576)`, re-parses each and compares canonical forms; `t21c_canon_bound_rej` rejects
  `(* 1048576 (* 2 N))`.
- **Rejected forms.** Products of two non-literal operands, `/`, `mod`, any other head (message C8), a fractional or
  negative literal, more than eight distinct variables or a budget overflow (message C7).
- **Roles.** `xa-vecn-chk-sig-roles` walks compound lengths.

### 4.2 Budgets and Overflow

- **Parse:**
  - **Limit:** at most 32 nodes per length expression, depth at most 8, at most 8 distinct variables, literals and multipliers at most 1048576
  - **Exceeded at a declaration:** error C7
  - **Exceeded while inferring:** not applicable (inferred lengths are built, not parsed)
- **Normalization and substitution work:**
  - **Limit:** intermediates within `[-2^30, 2^30]`; at most 16 terms after substitution; every **final** canonical constant and coefficient within `[-1048576, 1048576]`
  - **Exceeded at a declaration:** error C7
  - **Exceeded while inferring:** the result widens to the unindexed family type
- **Static index:**
  - **Limit:** a constant length must be at most 1048576 (`xa-vecn-max-len`) to be a static index
  - **Exceeded at a declaration:** error C7
  - **Exceeded while inferring:** widens to unindexed
- **Runtime:**
  - **Limit:** guards compute with the generic integer operations, which promote to BigInt instead of wrapping; allocation sizes are bounded by each builtin's own size check (Section 4.6)
  - **Exceeded at a declaration:** runtime trap with the builtin's error
  - **Exceeded while inferring:** same

### 4.3 Non-Negativity

1. A canonical form that is a negative constant is a static error (C1).
2. Every signature length that is not syntactically non-negative (`c0 >= 0`, every `ci >= 0`) adds a runtime guard
   `L >= 0` evaluated after the anchors (Section 4.5).
3. Body facts: `v >= 0` for every length variable, plus `L >= 0` for every signature length. `xa-vlin-nonneg-p L` holds
   when `L` is syntactically non-negative or `L - f` is for one fact `f` (one-fact entailment; decidable, cheap, fail
   closed).
4. A builtin result whose non-negativity or bounds cannot be entailed is the unindexed family type with its runtime
   check: never an error, never an invented length.

### 4.4 Transactional Unification

`xa-vecn-unify-len` gains one arm: a `"lin"` slot on either side records an equation in the current **length
transaction** instead of solving immediately (S-H4).

- **Scope.** One transaction per call site (user function, `funcall` / `apply` through a known `fn` type, builtin) and
  one per alternative trial of a union or overloaded check. The hooks are named in Section 9.3: the tuple and
  vector-literal arms of `xa-gtyp-unify-vn` (`src/xa_comp_vecn.aln`, around lines 403 to 418), the union retry
  `xa-gtyp-arg-pairs-fit` (`src/xa_comp_types_join.aln`, around lines 975 to 1024), and for higher-order calls both
  `xa-gtyp-call-fn-type` (`src/xa_comp_types_bipoly.aln`, which handles `funcall`, calls through local callable
  variables and calls of expressions) and `xa-gtyp-eval-apply-like` (`src/xa_comp_types_strict.aln`, `apply`); each
  opens the call's transaction and runs the solve, absorb and widen finalization before returning the result type
  (S3-M1). A trial that fails discards its transaction; the enclosing
  substitution is untouched (the substitution is a persistent map, so rollback is dropping the trial's copy).
- **Collection.** Every length equation of the call: each argument against its parameter, and known tuple counts and
  vector-literal counts of arguments. The return type against an expected type is a **check**, never a source of
  bindings (below).
- **Solving.** Substitute bound variables; repeat until no change: pick an equation with exactly one unbound flexible
  variable `u` (coefficient `c`), require `c` to divide the remainder (else C5), bind `u`, require the binding to be
  non-negative under the caller's facts (else C6). Then every equation must reduce to `0` (else C5). Rigid variables are
  never bound.
- **Gradual absorption** (S2-H4). An argument of type `any`, and an argument of a **known unindexed** type such as
  `(vec T)`, contribute no equation and **supply no anchor**: its runtime entry guard still checks the callee's own
  relations, but the caller learns nothing about its length. A length variable is bound only from indexed arguments.
  The expected return type never binds a variable: if the return length mentions a variable that no indexed argument
  bound, the call's result type widens to the unindexed family type, and only then is it compared with the expected
  type (an indexed expected type then fails with C5, as any unindexed value would). This holds even though the callee
  has a runtime return guard, because that guard checks the callee's relation to its own parameters, not the length
  the caller expected. An equation with two or more unbound variables among **fully indexed** arguments is C4
  (`(+ M N) = 10` with neither bound).
- **Commit.** Only after the return type is resolved does the transaction commit its bindings. The result is
  independent of argument order; `t21c_arg_permutation_*` check every permutation of the Section 4.7 examples.
- **Freshening.** Each call instantiates the callee's length parameters as fresh flexible variables keyed by identity,
  so recursion and repeated calls never alias variables that share a display name.
- **Widening** stays one way, as in Wave-T12.
- **Anchoring at definitions** (S-H2): every variable of a compound parameter length must have a guaranteed anchor
  (Section 4.5) or the definition is rejected (C3).

### 4.5 Guards: Kinds and Presence, Then Anchors, Then Relations

Entry checking of a definition with compound lengths happens in three ordered phases, all emitted with internal
`__xa_b_` aliases that user definitions cannot shadow (S-H2):

1. **Kinds and presence.** Every parameter's ordinary kind guard (and, for non-nullable types, non-`nil`), exactly as
   today.
2. **Anchors.** Each variable gets the anchor expression of the leftmost **guaranteed-present** parameter whose length
   is atomically that variable: `(__xa_b_len p)`. A nullable parameter anchors only comparisons that are themselves
   nil-tolerant. When no atomic anchor exists, a non-nullable parameter whose length is `(+ c0 (* k v))` with
   `k >= 1` and `v` occurring in no other parameter is a **self-anchor**: guards
   `(__xa_b_fx>= (__xa_b_len p) c0)` and, for `k > 1`, `(__xa_b_fx= (__xa_b_fxmod (__xa_b_fx- (__xa_b_len p) c0) k) 0)`,
   then the anchor value `(__xa_b_fx/ (__xa_b_fx- (__xa_b_len p) c0) k)`. Every variable used by a required comparison,
   a non-negativity guard or the return length must be anchored by a guaranteed-present parameter (else C3).
3. **Relations.** For each parameter whose length is compound and not its own self-anchor:
   `(__xa_b_= (__xa_b_len p) L[v := anchor(v)])` with `L` built from the generic `__xa_b_+`, `__xa_b_-`, `__xa_b_*`
   (Section 4.2), plus the `L >= 0` guards of Section 4.3. Nullable parameters use the nil-tolerant structure of
   `xa-vecn-len-guard-opt`.

- **Record fields** (S2-H2). In this wave a record field length stays **atomic** (a variable or a literal, exactly as
  Wave-T15 allows); a compound length in a record field type is rejected (C9). `xa-rec-len-names`
  (`src/xa_comp_rec.aln`, around lines 329 to 343) is therefore unchanged. A record field may still **anchor** a
  variable that a compound parameter length uses, read with `__xa_b_map-get` after the record's kind guard, only from a
  direct field of a non-nullable record parameter.
- **One whole-signature hook** (S2-H2, S3-H2). The three phases need the whole parameter list and the return type at
  once, so they are built by `xa-vlin-wrap-param-guards` (`src/xa_comp_vecn_lin.aln`). It takes the arguments of
  `xa-air-l-cmod-wrap-param-guards-rev` plus the function's return type code, and returns the same shape. Without
  any compound length in the parameters or the return type it simply calls `xa-air-l-cmod-wrap-param-guards-rev`, so
  Wave-T12 output is byte-identical. Otherwise it emits the kind phase by calling that function (which keeps every
  Wave-T12 shared-length equality guard of atomic occurrences in a mixed signature), then the anchor bindings, then
  the relation guards and the non-negativity guards of **every** signature length, including a length that appears
  only in the return type: for `(def (tail N) ((a (vec i64 N))) -> (vec i64 (- N 1)) ...)` the guard
  `(__xa_b_>= (__xa_b_- (__xa_b_len a) 1) 0)` runs at entry, before the body. Both call sites in
  `src/xa_air_lower_mod.aln` pass the return type explicitly (S4-H1):
  - the initial lowering in `xa-air-l-cmod-build-def` (around line 551), where the return type code `rtype` is already a
    `let*` binding;
  - the closed-world rewrap in `xa-air-l-cw-rewrap-body` (around line 2084), which receives only the struct guard info
    `sgi`. `sgi` is built in `xa-air-l-cmod-build-def` (around lines 590 to 592) as
    `(list body3r use-params ptypes sdescs)`; it gains a fifth slot in place on the same line,
    `(list body3r use-params ptypes sdescs rtype)`, and the rewrap passes `(nth 4 sgi)`. `sgi` is nil when the
    definition has no struct guard or is traced; then no rewrap happens and the initial wrapping, which already holds
    every length guard, stands.
  The three edits (two calls and the `sgi` constructor) are in place, so the file stays line-neutral (Section 15 lists
  those three lines as the only edits to that file).
  - the dual-entry wrapper `xa-air-l-dual-wrapper` (`src/xa_air_lower_dual.aln`, around line 261) rebuilds an `sgi` for
    `xa-air-l-cw-rewrap-body` from the definition's field 12 as `(list call (nth 1 sgi) (nth 2 sgi) (nth 3 sgi))`, which
    would drop `rtype`; it is edited in place on the same line to `(list call (nth 1 sgi) (nth 2 sgi) (nth 3 sgi)
    (nth 4 sgi))` (S5-M1). Field 12 is the `sgi` built above, so its fifth slot is present. Tests (`def-` and public variants of each):
  - `t21c_ret_only_guard_trap`: `tail` on an empty vector traps with `Runtime type error` and the body's side effect (a
    `print` before the computation) never runs, under `--no-typecheck` at `-O1` and `-O2`. `--no-typecheck` turns
    closed-world elision off (`xa-air-l-cw-apply`), so this case covers the initial lowering only.
  - `t21c_ret_only_guard_cw_rewrap_trap`: the same function, **typechecked** at `-O2`, also taking a struct parameter
    that every call site passes as a statically known struct, so closed-world elision drops that struct guard and
    rewraps the body through `xa-air-l-cw-rewrap-body`. The harness asserts that the rewrap happened (the struct guard
    is absent from `--emit-air`) and that an empty vector supplied through an untyped caller (an `any`-typed value) still
    traps before the body's `print`.
  - `t21c_ret_only_guard_dual_trap`: a **public** `def` with the same signature that the closed-world pass gives a dual
    entry (a typed internal call site plus an external caller), so the boxed wrapper is built by
    `xa-air-l-dual-wrapper`; the harness asserts the dual entry exists in `--emit-air`, and an empty vector passed by
    the external caller traps before the body's `print`.
- **Return guards.** `xa-vecn-ret-len-guard` / `xa-vecn-wrap-ret-len` compare `(__xa_b_len __air_ret)` against the
  compound expression over the anchors.
- **Closed-world elision.** `xa-vecn-cw-drop-types` already keeps every type with a symbolic length occurrence, so these
  guards survive elision.
- All construction lives in `src/xa_comp_vecn_lin.aln`; `xa-vecn-occs-of` and `xa-vecn-occs-guards` delegate compound
  occurrences.

### 4.6 Builtins

**Length expressions.** `xa-vlin-len-expr` reads an `i64` expression as a length term only after resolving each head
to its **builtin identity** (not shadowed by a user definition, a module-local name or a local binding, S2-H5); it is
built only from literals, `len` / `vec-len` / `<k>-len` of a variable with an indexed type, `+`, `-`, `*` by a literal,
and
never-assigned `let`-bound variables initialized by a length expression.

- **`len`, `vec-len`, `<k>-len`:**
  - **Arguments:** `v : (fam L)`
  - **Result type:** `i64`; a length expression of term `L`
- **`vec-make n x`, `<k>-make n x`:**
  - **Arguments:** `n` a length expression of term `L`
  - **Result type:** `(fam L)`
- **`vec-append a b`:**
  - **Arguments:** `a : (fam L1)`, `b : (fam L2)`, one family, element types unified **nominally** (invariant; `(vec UserId M)` with `(vec OrderId N)` is rejected)
  - **Result type:** `(fam (+ L1 L2))`; unindexed if either is
- **`vec-push v x`:**
  - **Arguments:** `v : (fam L)`, `x` the element type
  - **Result type:** `(fam (+ L 1))`
- **`vec-sub v lo hi`:**
  - **Arguments:** `lo`, `hi` length expressions
  - **Result type:** `(fam (- hi lo))` when `0 <= lo`, `lo <= hi`, `hi <= L` are entailed, else unindexed
- **`vec-take v k`**, **`vec-drop v k`**, **`vec-tail v`**:
  - **Arguments:** as `(vec-sub v 0 k)`, `(vec-sub v k (len v))`, `(vec-sub v 1 (len v))`
  - **Result type:** `(fam k)`, `(fam (- L k))`, `(fam (- L 1))` under the same entailment

**Wiring** (S-H5).

- Registered as fixed-arity runtime builtins in `xa-builtin-info-v` (`src/xa_comp_mac.aln`).
- `xa-air-rt-bclo-table` (`src/xa_air_rt_link.aln`, at the cap) is first split mechanically into `xa-air-rt-bclo-table-a`
  and `-b` (each about 75 lines) joined by the original name, then the six closures are added to `-b`; no waiver.
- Typing: the default checker (`xa-typ-eval-call` and the builtin result table in `src/xa_comp_types.aln`), the generic
  checker (`xa-gtyp-apcv-bi` delegating to `xa-vlin-eval-bi`), `alien-eval` (`tools/eval/xa_eval_builtins.aln`) and
  `alien-air-eval` implement them; in `alien-air-eval` all six runtime labels are wired into both the direct
  `call.rt` / `tailcall.rt` dispatch of `tools/air_eval/xa_air_eval_exec.aln` and the first-class closure table of
  `tools/air_eval/xa_air_eval_builtins.aln`.
- Affine checker (S2-C1): every result is fresh (`xa-uq-fresh-ro-p` producers). The **vector operands** are read-only
  borrows: both arguments of `vec-append`, the receiver of `vec-sub`, `vec-take`, `vec-drop` and `vec-tail`, and **only
  the receiver (argument 0) of `vec-push`**. The element argument of `vec-push` is a **storing position**, exactly like
  the initializer of `vec-make`: for `vec` it is stored in the result, so passing a `&T` borrowed parameter there is
  rejected (`borrowed parameter <v> of <f> cannot be stored in vec-push`) and passing a `!T` owner consumes it (a later
  use is `use after consume`); for the packed families the element is a scalar and the position is ordinary. Results
  never alias their vector operands, which `t21c_ro_alias_audit` checks per builtin; `t21c_push_borrow_store_rej`
  (`(vec-push (vec) b)` with `b` borrowed) and `t21c_push_owner_reuse_rej` (a `!vec` owner pushed as an element and then
  updated) pin the storing rule.
- Shadowing: a user definition of any of these names shadows the builtin in checking and lowering (the existing
  user-std mechanism), at top level and in modules.

**Runtime routines** (`src/xa_air_rt_w1_data_str.aln`, Alien-S v2): `rt_b_vecx_append`, `rt_b_vecx_push`,
`rt_b_vecx_sub`, and thin `rt_b_vecx_take`, `rt_b_vecx_drop`, `rt_b_vecx_tail` tail-calling `rt_b_vecx_sub`.

- **Layout.** Per family, exactly the payload layout the existing `<k>-ref` / `<k>-set` routines read: tagged `val`
  slots for `vec`, 8-byte lanes for `i64-vec` / `f64-vec`, 4-byte for `f32-vec` / `i32-vec`, 1-byte for `u8-vec`, with
  the element count in the header word the existing `len` reads.
- **Element conversion** (`vec-push`): exactly what the family's `<k>-set` accepts and converts (fixnum range checks for
  `i32-vec` and `u8-vec`, `f32` rounding for `f32-vec`), with the same error.
- **Error precedence**, identical in every mode: (1) kind of the first argument (`rt_err_type`); (2) kind and family of
  the second argument for `vec-append`, fixnum-ness of `lo` / `hi` / `k` for the slicing forms (`rt_err_type`);
  (3) element conversion for `vec-push`; (4) bounds `0 <= lo <= hi <= len`, negative indices included
  (`rt_prim_oob`); (5) result size above the family's maximum vector size (`rt_prim_oob`).
- **Fresh results.** Every result, including an empty one, is a newly allocated object; no shared empty constant.
- **GC safety.** Operands are kept as tagged `val` values live across the allocation (register-allocator roots, rules
  R1 to R4); raw payload pointers are re-derived after the allocation. A payload is copied exactly with one bulk copy,
  except that a 256..447-byte segment (where `rep movs` start-up dominates) is tail-called into `rt_w1d_vecx_fin`, a
  32-byte-per-iteration lane loop with 16/8/4/2/1-byte tails (Wave-T23: 256-byte appends 40% faster). A `vec` result
  that the allocator places outside the nursery is a large old-space block that already carries a whole-object
  remembered-set entry (`rt_w2s_alloc_old_large`), so it needs no per-slot barrier; inside `with-arena` a result in the
  nursery above the innermost arena base needs none either (every `rt_rem_slot` would be a no-op), and any other arena
  result runs `rt_rem_slot` on each pointer slot (Wave-T23: GC64K 64 KiB pointer-vector appends 3.5x faster, arena
  appends 7x to 10x faster).
- **Single evaluation.** Ordinary call semantics: each operand is evaluated once, left to right.
- x86-64 template shards regenerated with `make templates`; AArch64 lowers the routines on each compile.

**Cross-mode parity** (S-M12): every builtin error yields the same error class and message under `-O1`, `-O2`, GC64K,
AArch64, `alien-eval` and `alien-air-eval` (`t21c_err_parity_*`, one case per precedence level and family), and every
compound-length guard failure yields the same `Runtime type error` in compiled modes and in `alien-eval`
(`t21c_guard_parity_*`). Runtime-error tests (typed with `any` or under `--no-typecheck`, so the call reaches the
runtime) are kept separate from static-rejection tests (`*_rej`), so a static error can never satisfy a runtime case.

**`append` on vectors.** Untyped `(append (vec 1 2) (vec 3))` returning `#(3)` is a pre-existing bug outside this wave;
it is filed as a Known Issue and fixed in Wave-T22, with `vec-append` as the documented replacement.

### 4.7 Guard-Derived Bounds-Check Elimination

**Rule** (S-C1): a length relation is used only where a guard that established it has succeeded. Nothing is published
as an entry fact, an AIR parameter fact or across a call boundary, and nothing is derived from declarations alone.

- **Where facts come from.** The H2L bounds-check pass already walks the dominator tree and learns facts from branch
  conditions on the taken edge (`xa-air-h2l-bce-cond-fact` / `xa-air-h2l-bce-cmp-fact`, `src/xa_air_lower_h2l_flow.aln`;
  today an equality of two length reads merges their classes). Its existing single-length arms would swallow a
  comparison of a length read against a sum (the `(not (null la))` arm treats the sum as an index), so the compound arm
  is inserted **first**: `((xa-air-lin-cmp-p a b lenof subst valtbl blocks) (xa-air-lin-cmp-fact rel truth a b subst
  valtbl blocks lenof ml))` (one added line, S2-M9).
  `xa-air-lin-cmp-fact` (`src/xa_air_lower_h2l_lin.aln`) resolves an operand defined in the same function by
  **exact, non-wrapping** arithmetic only (S3-H1): the generic `h.add`, `h.sub` and `h.mul` (multiplication by a
  constant) and their generic runtime calls `rt_b_add`, `rt_b_sub` and `rt_b_mul` (with the `rt_add2` / `rt_sub2`
  overflow slow paths), all of which promote to BigInt instead of wrapping,
  over length reads and constants, compared with the exact `h.num.eq` (or `h.eq`) equality. The wrapping fixnum forms
  `h.fx.add`, `h.fx.sub`, `h.fx.mul` and the fixnum comparison `h.fx.eq` are **never** accepted as part of a relation:
  an operand built from them is not resolved and the comparison contributes nothing, because a wrapped sum could make
  a false relation hold. The compound guards of Section 4.5 are emitted with the generic operations, so they always
  qualify. On the success edge of an equality (or the false edge of a disequality) the pass records
  `len(p) = sum(ci * len(qi)) + C` in H2L-local state
  (` lin:` keys of `ml`). From it, it derives `len(p) >= len(q) + C'` for every `q` with a positive coefficient when every
  other term is provably non-negative. The success edge of a `>=` comparison of a length against a sum records the
  inequality directly (the non-negativity guards). Test `t21c_bce_wrapping_rej`: a guard written with `fx+` produces no
  relation and the check stays.
- **Consumer.** `xa-air-h2l-bce-add-ub` gains one arm calling `xa-air-lin-ub-closure`: when `i < len(q)` is learned and
  `len(p) >= len(q) + C` holds with `C >= 0`, `i < len(p)` is recorded too. Negative offsets transfer nothing.
- **Loops.** A relation about entry values reaches a loop header's block parameters only through the existing induction
  obligations (`xa-air-h2l-bce-induct-params`, `xa-air-h2l-bce-back-arg-p`, `xa-air-h2l-bce-obl-fail`): it is assumed on
  loop entry and kept only if every back edge passes **the same dominating SSA value** for each related parameter (no
  root or alias equivalence); otherwise it is dropped (`t21c_bce_changed_backedge` passes a different vector on the back
  edge and must keep its check).
- **Files.** All Pillar C bounds-check code lives in `src/xa_air_lower_h2l_lin.aln` and the two arms in
  `src/xa_air_lower_h2l_flow.aln`; `src/xa_air_lower_h2l.aln` and `src/xa_air_lower_h2l_ops.aln` are not touched.
- **Scope.** All relational state is consumed inside H2L; AIR-L, `src/xa_air_opt_airl_b.aln` (which copies facts without
  renaming peer names) and every later pass see only the bounds checks that H2L already folded. Under `--no-typecheck`
  the facts remain sound because they come from runtime comparisons that actually executed.
- **Deferred.** The inter-procedural `lins` relation of v1 (call-site proofs for `def-` helpers) is not part of this wave
  (Section 14).

**Fixtures** (S-M9).

- Read-only, anchored, scalar return (`t21c_bce_read`):

```lisp
(def- (sum-left M N) ((v (vec i64 (+ M N))) (a (vec i64 M)) (b (vec i64 N)) (i i64) (acc i64)) -> i64
  (if (>= i (len a)) acc (sum-left v a b (+ i 1) (+ acc (vec-ref v i)))))
(def main () (let ((a (vec 1 2)) (b (vec 3))) (sum-left (vec-append a b) a b 0 0)))
```

  The entry guard `len(v) = len(a) + len(b)` gives `len(v) >= len(a)`; the loop test gives `i < len(a)`; `i >= 0` comes
  from the existing `-O2` non-negativity analysis of `i` (initial `0`, step `+ 1`); `v`, `a` and `b` pass through the
  back edge unchanged; so the check on `(vec-ref v i)` (which lowers to `h.vec.ref`; a variable-index `at` lowers to a
  `call.rt rt_b_at` with no check to fold, so it is not used here) folds and the loop reaches `src/xa_air_opt_loop.aln` with no check left
  to version. The harness asserts zero bounds checks and no versioning dispatch on x86-64 and AArch64.
- Write BCE through `vec-set` on a `!vec` (`t21c_bce_write`) and the return-length guard of a tail-returned vector
  (`t21c_ret_guard_tail`) are separate fixtures, each with its own expected counts.
- Negative fixtures: a negative offset transfers nothing (`t21c_bce_negative_offset`); a relation whose guard is on a
  non-dominating branch is not used (`t21c_bce_nondominating`); an escaped or first-class helper keeps every check
  (`t21c_bce_escaped`); gradual and nullable arguments keep every check (`t21c_bce_gradual`, `t21c_bce_nullable`);
  `--no-typecheck -O2` keeps exactly the checks the guards justify (`t21c_bce_notc_o2`).

### 4.8 Cross-Unit Signatures and Proof Tools

- **XIF1.** Stubs print compound lengths in the user-facing form (Section 4.1); `xa-xif-len-index-p` and
  `xa-xif-lenvec-head-p` (`src/xa_comp_mod_iface.aln`) accept them, and the importer re-validates through the grammar.
- **`alien-verify`.** `xan-t12-vlen-eqs` produces linear facts (implicit preconditions for parameters, postconditions for
  returns, `L >= 0` hypotheses) discharged by the certifying Fourier-Motzkin kernel. Each builtin call adds its
  **definedness obligation** (S-H6): `0 <= lo <= hi <= len(v)` for `vec-sub`, `0 <= k <= len(v)` for `vec-take` and
  `vec-drop`, `1 <= len(v)` for `vec-tail`; for `vec-append` the result-size obligation
  `len(a) + len(b) <= max-len(fam)` and for `vec-push` `len(v) + 1 <= max-len(fam)` (S2-H6), where `max-len(fam)` is the
  family's maximum vector size the runtime checks; and for `vec-push` the element conversion obligation the runtime
  enforces (the exact signed 64-bit integer range `[-2^63, 2^63 - 1]` for `i64-vec`, as `rt_w1d_val_to_i64` checks; it
  accepts BigInt values such as `9223372036854775807`, so the obligation is not the 61-bit fixnum range; and the `i32`
  and `u8` lane ranges) (S3-M2).
  A length law (`len (vec-append a b) = len a + len b`, ...) is applied only after its call's obligations are
  discharged; an obligation the tool cannot state fails closed (C10). Negative tests (`t21_neg_append_size`,
  `t21_neg_push_lane`, `t21_neg_sub_bounds`) must fail on exactly that obligation.
- **`alien-lean`.** The same facts over `aLen` as `Int` relations, discharged by the `omega` step the tactic script
  already contains; the prelude gains `aVecAppend`, `aVecPush`, `aVecSub` with proved length lemmas. Lean 4.36.0,
  `0 sorry`, `0 sorryAx`.
- **Fail closed.** An obligation that depends on a float-lane anchor or on a self-anchor's divisibility (`k > 1`) fails
  closed (message C10) in both tools; the compiler's runtime guards still check it.
- **Negative proofs** must fail **for the intended obligation**: each negative fixture asserts that the reported
  obligation names the builtin or the length relation under test, not an unrelated failure.

### 4.9 Diagnostics (Exact Text)

- C1 `Type error: length <L> is negative`
- C2 `Type error: nonlinear length <e>: a length may multiply a variable only by a non-negative integer literal`
- C3 `Type error: length parameter <v> in <type> has no guaranteed-present anchor; give some non-nullable parameter the length <v>`
- C4 `Type error: underdetermined length: cannot solve <L1> = <L2> for both <u1> and <u2>; give one argument a known length`
- C5 `Type error: length mismatch: <L1> vs <L2>` (the existing format, with user-facing forms), also for an equation
  with no integer solution
- C6 `Type error: length <S> inferred for <u> may be negative`
- C7 `Type error: length <e> exceeds the length budget`
- C8 `Type error: <op> is not a length operator; lengths use +, - and * by an integer literal`
- C9 `Type error: record field length <L> must be a length variable or a literal`
- C10 `Unmodelled length obligation in <ctx>: <reason>` (`alien-verify`, `alien-lean`)
- The Wave-T12 `undeclared length parameter` message applies to every variable of a compound length.

## 5. Pillar D: Closed-World `dyn` and Richer Predicates in the Proof Tools

All Pillar D logic is tool-side, in new shards `tools/verify/xa_verify_t21.aln` and `tools/lean/xa_lean_t21.aln`
reached from thin arms (Section 9.4). The compiler is unchanged by this pillar, except that `--verify` and
`--verify-native` refuse `--no-typecheck` (O-M8): the closed-world argument relies on the type checker having checked
every pack site and every `dyn` flow, so proofs apply to typechecked builds only
(`--verify cannot be combined with --no-typecheck: closed-world and refinement proofs assume a typechecked program`).
Proof tools always read the CLI's macro-expanded bundle, after the newtype desugar and every user macro (O-L7).

### 5.1 Closed-World `(dyn Trait)` Model

**Applicability.** A verification target (a function with contracts, a `law`, a `verify-theorem`, or a function they
reach) that is pure and reaches a `(dyn T)` type, a `pack-dyn` or a method call whose dispatch argument has a `dyn`
type.

1. **Closedness of `T`** (O-H1). `T` is closed only when (a) no precompiled unit in the transitive build (any XIF1 / XAO
   import the CLI resolves) imports `T`'s module or publishes an `__xa_impl_meta` / `__xa_impl_meta2` record for `T`, and
   (b) when `T` is exported from its module, the verification input is a whole program (it defines `main` or
   `xa-cli-main`). Otherwise D6 or D7.
2. **Collect pack sites** (O-H4). `xan-t21-dyn-sites` / `xal-t21-dyn-sites` walk the **whole verification input** after
   module qualification: every function body (reachable or not), impl method bodies, trait default method bodies, every
   instance of a parameterized impl the tool's instance demand produces, `law` / `bidi-law` / `verify-theorem` bodies
   and top-level forms. The walk follows the compiler's lexical scoping: `let`, `let*`, `mv-let`, `bind`, typed and
   untyped `lambda` parameters and function parameters shadow outer names, so the type of a variable operand is the
   type of its lexical binding. Dead code is included on purpose: a larger closed set can only make a contract harder
   to prove.
3. **Concrete type per site.** The operand's type must be statically determined: a struct maker or ADT constructor call,
   a variable with a declared type, or a call with a declared non-generic return type (D1 otherwise). A site inside a
   generic template is resolved per instance by the existing instance demand (`xal-t18b-demand-insts` and its
   `alien-verify` counterpart). A site whose resolved type has no instance in the tool's instance set fails closed (D2);
   it is never skipped (O2-L1).
4. **Packs at a type parameter** (O-H2). A `(pack-dyn T x)` with `x : a` where `a` is bounded by `T` adds **every impl of
   `T`** in the input to the closed set. A parameterized impl contributes the instances a capped call-site
   instantiation fixpoint produces (at most 64 instances per trait); exceeding the cap or a type parameter left
   unresolved is D2.
5. **Filters** (O-M2). `Pack(T)` keeps a site for a `(dyn (T assoc-bindings E ...))` type only when the impl's
   associated types are equal to the bindings after normalizing aliases and newtypes (an over-approximation: a site is
   dropped only when provably unequal), and only when the impl's effects fit the `dyn` type's effect arguments by the
   Wave-T18 variance rule.
6. **No upcasting** (O-L6). Wave-T18 has no coercion from `(dyn Sub)` to `(dyn Super)`; the model relies on that and the
   guard test `t21_dyn_no_upcast_rej` pins the compiler rejection, so a future upcast feature must revisit Section 5.
7. **Model.**
   - **Typed Lean path.** One inductive per trait, constructors named by the module-qualified, z-encoded type name
     (`xal-t21-ctor-name`, so `a/Point` and `b/Point` never collide) (O-L2), and one total dispatcher per method:

     ```lean
     inductive DynGet where
       | one (self : One)
       | two (self : Two)

     def DynGet.getVal : DynGet -> Int
       | .one s => Get_One_getVal s
       | .two s => Get_Two_getVal s
     ```

     `Dyn*` inductives are emitted in topological order of their constructor field types. A dispatcher that is not part
     of a recursive cycle is non-recursive and needs no `termination_by`.
   - **Untyped `AVal` path** (O-M7). A packed value mirrors the runtime layout `#(tag self thunk1 ... thunkN)`: the tag
     is the metadata symbol of `" dyn:<trait>"`, slot 1 the receiver, and each thunk slot carries the impl index `k` of
     the packed type. A method call is a `match` on `k` whose arms call the impl methods; the default arm is the model's
     trap value and is unreachable in the closed world.
   - **`alien-verify`** (O-M1). Every `dyn` **value** (each parameter, binder or expression of `dyn` type) gets its own
     symbolic tag `k_d` with `1 <= k_d <= |Pack(T)|` and its own receivers, so two values `d1` and `d2` are never
     assumed equal (`t21_neg_dyn_two_values` must be refuted when a contract assumes they dispatch alike). A call is a
     case split, one VC per packed type under `k_d = i`. The product of splits within one VC is capped at 256 cases
     (D9) (O-L5).
8. **Recursion through `dyn`** (O-H3). Both tools add call-graph edges from every `dyn` call site to every impl method
   of `Pack(T)` (supertrait methods included): in `xal-build-callgraph-loop` (`tools/lean/xa_lean_prelude.aln`) and in
   the Gabow SCC of `tools/verify/xa_verify_audit.aln`. A cycle through a dispatcher is emitted as one Lean `mutual`
   block containing the dispatcher and the impl methods, with `termination_by` built from the cycle members' `decreases`
   clauses; a cycle without a `decreases` clause on every member is D8. Polymorphic recursion through `dyn` (a cycle
   that grows the packed types) is capped by the instance fixpoint of step 4 (D9).
9. **Effects.** Only pure instances are modelled (D4).
10. **Caching** (O-L8). Any verification cache entry for a target that reaches `dyn` is keyed on the canonical `Pack(T)`
    set as well as the source, so adding a pack site invalidates it.

### 5.2 Fail-Closed Rules (Exact Text)

- **D1:**
  - **Condition:** the concrete type at a pack site is not statically determined
  - **Message:** `Unmodelled dyn pack site: cannot determine the concrete type packed at (pack-dyn <spec> ...) in <ctx>`
- **D2:**
  - **Condition:** a pack site's type leaves a type parameter unresolved, or the instantiation cap is exceeded
  - **Message:** `Unmodelled dyn pack site: (pack-dyn <spec> ...) in <ctx> leaves type parameter <a> unresolved within the instance budget`
- **D3:**
  - **Condition:** `Pack(T)` is empty although the target reaches `(dyn T)`
  - **Message:** `Unmodelled dyn value: (dyn <t>) has no pack site in the verified program (needed by <ctx>)`
- **D4:**
  - **Condition:** a packed type's method the target can call is impure
  - **Message:** `Unmodelled dyn value: (dyn <t>) packs <type>, whose method <m> is impure`
- **D5:**
  - **Condition:** a packed type has a field, element or nested type mentioning `dyn`, `fn` or `any` (dispatch could re-enter unmodelled code) (O-H3)
  - **Message:** `Unmodelled dyn value: (dyn <t>) packs <type>, which contains a <dyn/fn/any> value`
- **D6:**
  - **Condition:** `T` is exported and the verified input is not a whole program
  - **Message:** `Unmodelled dyn value: (dyn <t>) is exported and the verified input is not a whole program, so its pack sites are not closed`
- **D7:**
  - **Condition:** a precompiled unit in the transitive build imports `T`'s module or publishes an impl record for `T`
  - **Message:** `Unmodelled dyn value: (dyn <t>) may be packed by precompiled unit <u>`
- **D8:**
  - **Condition:** recursion through a `dyn` dispatcher without a `decreases` clause on every cycle member
  - **Message:** `Unmodelled dyn recursion: <f> reaches itself through (dyn <t>) with no termination measure`
- **D9:**
  - **Condition:** the case-split budget or the polymorphic-recursion instance cap is exceeded
  - **Message:** `Unmodelled dyn value: (dyn <t>) in <ctx> exceeds the closed-world budget (<n> cases)`

Decision D2 of Section 0 and rules D6 / D7 state the same closedness rule (O-L1). The Wave-T18 messages remain for every
shape this section does not model (for example a `law` quantifying over an unconstrained `dyn` variable). No rule ever
assumes an axiom.

### 5.3 Kernel-Refuted Negative Tests

Each negative is generated **live through `alien-lean`** from an Alien fixture (not a hand-written Lean file) and runs as
an expected-failure job under `bench/verify/run_verify.aln`; next to it a companion Lean file proves the negation of the
claim on a concrete witness with `decide`, so the failure is shown to be a genuine refutation and not an extraction
error, and a positive twin with the false part removed must verify (O-M3). The audit requires `0 sorry` and `0 sorryAx`.

1. `t21_neg_dyn_offset`: impls `One` (`v + 1`) and `Two` (`v - 1`), both packed; `run` claims `(>= result 0)`; witness
   `Two` with `v = 0`.
2. `t21_neg_dyn_const`: impls returning `1` and `2`, both packed; `run` claims `(= result 1)`.
3. `t21_neg_dyn_dead_pack`: as 2, with `Two` packed only in uncalled code: still refuted.
4. `t21_neg_dyn_shadow_let`, `t21_neg_dyn_impl_body_pack`, `t21_neg_dyn_default_method_pack`: the second pack site is
   hidden behind a shadowed binder, inside an impl method body, or inside a trait default method; all refuted (O-H4).
5. `t21_neg_dyn_two_values`: a contract that assumes two `dyn` arguments dispatch to the same impl; refuted (O-M1).
6. `t21_neg_dyn_generic_pack`: a pack at a type parameter brings in an impl whose method violates the contract (O-H2).
7. `t21_neg_nt_refine_forge_any` (O-C1): a value of static type `any` passed where a refined newtype is expected must be
   rejected by the compiler (message 18), and a proof that assumes the invariant of a refined-newtype parameter must
   discharge the obligation at every call site.
8. Positive twins (`t21_dyn_closed_ok`, ...) and one fixture per fail-closed rule D1 to D9.

### 5.4 Anonymous Inline Refinement Types

`xan-t21-refine-desugar` / `xal-t21-refine-desugar` run in each front end before the Wave-T12 checks:

- **Parameter.** `(x (T b p1 ... pk))` becomes `(x T q)`, `q` the conjunction with `b := x` substituted capture-avoidingly
  (Section 5.5).
- **Return.** `-> (T r p ...)` becomes `-> (T q)` with `r := result`.
- **Nullable.** `(x (? (T b p)))` becomes `(x (? T) (or (null x) q))`.
- **Scope** (O-M4). A predicate may mention its binder, every parameter of the definition (the binder form already
  allows `(x i64 (> x y))`), `result` in a return, and its own `let`-bound names (renamed, Section 5.5). Anything else
  is a free name and is rejected with the existing free-name message. Refinement **aliases** keep the binder-only rule.
- Other positions keep their Wave-T18D behavior: refinements nested in containers, `let` / `lambda` annotations, fields
  of aliases fail closed (R1).
- `docs/internals.md` drops the corresponding Known Issue difference.

### 5.5 `let` and `lambda` in Predicates

1. **Scope-aware closedness.** `xan-t12-pred-free-bad` and `xal-t12-pred-closed-p` delegate to `xan-t21-pred-free` /
   `xal-t21-pred-free`: names bound by `let` / `let*` in the predicate are bound in their bodies (and later `let*`
   initializers); initializers are checked outside their own binding.
2. **Alpha-renaming** (O-L3). Every predicate-local name is renamed to a fresh `__xa_rf<k>` chosen against **every**
   symbol of the enclosing definition (parameters, body, contracts) before substitution. Both tools also reject any user
   binder whose name starts with `__xa_` (`Invalid binder <b>: the __xa_ prefix is reserved`), as the compiler does, so a
   fresh name cannot collide. They likewise refuse, as the compiler does, every binder named `quote` (`Invalid binder
   quote: ...`) and any `quote` in a parameter spec or return type other than a whole `(quote T)` parameter (`Invalid
   quote in the signature of <f>: ...`), so neither tool certifies a program that never builds.
3. **`lambda`** (O-L4). Only the form `(funcall (lambda (p ...) body) a ...)` is reduced: matching arity, no `&rest`, a
   body whose free names are its parameters plus names in scope by rule 1 and Section 5.4. It becomes
   `(let ((p a) ...) body)`; a typed parameter `(p T)` keeps its guard by becoming `(and (<kind-test T> a') body')`, with
   `a'` bound once, so beta-reduction never drops a type test. A refined `lambda` parameter, a `lambda` in any other
   position, or a direct `((lambda ...) a)` application fails closed (R2).
4. **Purity.** Every operation must be pure and modelled; effectful calls, `setq`, `while`, I/O and unmodelled builtins
   fail closed (R3).
5. **Lean.** A predicate `let` extracts to a Lean `let`, discharged by the existing `simp_all +zetaDelta` / `omega`.

Negative test `t21_neg_refine_capture`: `(type Small (i64 x (let ((y 5)) (< x y))))` and
`(def f ((y Small)) -> (i64 (> result 100)) y)` must be refuted (naive substitution would produce the false hypothesis
`(let ((y 5)) (< y y))`).

Diagnostics (exact text):

- R1 `Unmodelled refinement: inline refinement type <ty> nested inside <ctx> is not supported; declare a (type ...) alias`
- R2 `Unmodelled refinement predicate in <ctx>: a lambda is supported only as (funcall (lambda ...) args)`
- R3 `Unmodelled refinement predicate in <ctx>: <op> is not a pure modelled operation`

## 6. Pipeline Placement

1. Read: no reader change.
2. `xa-expand-user-macros-pm`: `xa-nt-desugar-forms` before user macros (top level and module bodies) and on their
   result; the `pre-p` branch of `xa-air-prep-cmod-head` too.
3. Module flattening, privacy, exports: unchanged (struct carrier; `__xa_newtype_meta` passes through).
4. `xa-ref-desugar`: `__xa_ntbase` is a field type.
5. Pass A: unchanged except `xa-bor-tree-has-loop` (`&<ident>`).
6. `xa-expand-type-aliases-lim`.
7. Collection: `xa-mac-collect-hdrs`, then `xa-nt-collect-bases` (local and imported newtypes, cycles, representation
   classes), then `xa-mac-collect-bodies` (raw layouts through `xa-nt-rep-codes`).
8. `xa-nt-rw-forms` (`!N`, `&N`, bare affine `N`).
9. `xa-mac-expand-top-loop`: carriers delegate to `xa-nt-expand-decl`; raw-struct accessors and `match` projections
   wrap their reads.
10. Pass B, scan (`nt:` codes and `#L:` descriptors), `xa-check-fn-caps-mod`, `xa-check-unique-mod` (`par-let`
    branches, casts, borrow-projecting accessors), shake, `xa-check-caps-mod`.
11. `xa-nte-stage` (Section 2.6): nominal checks, erasure, rebuilt `-O2` table, `-O2` precheck and transforms, final
    type pass, `xa-nte-assert-done`; `xa-infer-types-mod-core` owns the idempotent erasure call for every front end.
    Modules without newtypes keep today's order byte for byte.
12. ACR front halves: no extra stage since Wave-T24 (the former B4 scan was removed after the runtime audit).
13. AIR lowering: guards from erased codes (three-phase length guards); H2L bounds-check pass with
    `xa-air-lin-cmp-fact` (compound arm first) / `xa-air-lin-ub-closure`; parameter guards through
    `xa-vlin-wrap-param-guards` at both guard-wrapping call sites.

Fast paths keep compile time flat for programs that use none of the features: the desugar, `xa-nt-collect-bases`,
`xa-nt-rw-forms` and the erasure stage return immediately without a newtype; the `par-let` arm fires only on the internal
shape; `xa-vlin-*` runs only on `"lin"` terms or `#L:` descriptors; `xa-air-lin-cmp-fact` returns `ml` unchanged unless an
operand resolves to a sum of length reads.

## 7. XIF1 and XAO Separate Compilation

### 7.1 Interface Records (XIF1)

- **Newtype record.** A unit publishes the canonical seven-element `__xa_newtype_meta` record (Section 2.3) for every
  newtype it exports or mentions in a published signature (visibility, S-H8), filtered by `xa-mod-filter-pub-metas`
  like struct metadata. The record's owner is the defining module's qualified name; a unit re-exporting an imported
  newtype republishes the identical record. **Duplicate policy**: identical records for one qualified name merge;
  different payloads fail with `cross-unit newtype mismatch: <n>` through `xal-xif-meta-dup-key`.
- **Discovery** (S-H7, S2-H7). A declaration-only unit (only newtypes and their helpers, no `defmacro`, no `module`)
  takes the final no-macro, no-module branch of `xa-xao-iface-core` (`src/xa_comp_mod_iface.aln`, the `(t forms0b)` arm
  of its `mforms0` dispatch). `xa-xao-iface-core` therefore runs `xa-nt-desugar-forms` on `forms0b` **before** that
  dispatch, so all three branches see carriers; its own direct collection call
  (`(xa-mac-collect-bodies sd (xa-mac-collect-hdrs sd seed alltp))`) is replaced in place by `xa-nt-collect-all`, which
  runs `xa-nt-collect-bases` between the two; and its metadata pick adds `"__xa_newtype_meta"` to the existing
  `(list "__xa_struct_meta" "__xa_data_meta")`. On the `.xme` path (`xme-p`, `xa-mod-xao-privmeta`, and the restore in
  `src/xa_comp_modscope.aln`: `xa-mod-unit-privmap` and `xa-xme-restore-aliases`), cached expansions keep `newtype`
  forms verbatim because `newtype` is no longer a macro, and the desugar runs after the restore; the `.xme` cache must
  be keyed on the compiler fingerprint, as the macro expansion cache is, so entries cached by a pre-Wave-T21 compiler
  are never reused (workstream A4 confirms the key and adds the fingerprint if it is missing). Triggers:
  `xa-xif-mod-triggers` lists newtype and helper names. In the linker, the raw interface prefilter that decides whether
  a unit may carry an interface at all, `xal-iface-hdr-atom` (`tools/xao_linker/xa_xao_interfaces.aln`), records a
  `newtype` head as interface-relevant (S3-H4), so a declaration-only unit is never skipped before the signature
  scanner runs; the trigger lookup `xal-xif-trig-idxs` strips a leading `&` as it already strips `!`, so `&Buf` finds
  `Buf`'s unit. The signature scanner (`xal-scan-sigs`, `tools/xao_linker/xa_xao_elf.aln`) treats `newtype` as an
  interface-bearing declaration, and `xal-sig-scanner-ver` moves from `"xsg8-scan-v8"` to `"xsg8-scan-v9"`. XIF cache
  keys include the newtype records.
  Test: `t21a_xif_decl_only_unit_ok` (a unit with only `(newtype UserId i64)` is found, compiled and imported, with and
  without the `.xme` cache).
- **Feature marker.** Any interface with a newtype record, a signature (`S` line) mentioning a newtype or a compound
  length, or a metadata (`M` line) record of those carries `(__xa_xif_feat "t21")`. Validators: the compiler's meta
  validator in `src/xa_comp_traits_at.aln` (accepts `"t21"`, delegates the record to `xa-nte-valid-meta-p`),
  `xa-xao-chk-ifitems` (`src/xa_comp_mod_xao.aln`) and the linker's `xal-t21-meta-p` (`tools/link/xa_xao_t21.aln`,
  reached from `xal-xif-valid-meta-p` and `xal-t18-feat-marker-p`). The linker self-test rejects `"t99"`, a
  six-element record, a record from a producer without the marker, and conflicting payloads.
- **Per-producer validation before flattening** (S-H8, S2-H8). The linker builds an importer's interface from
  per-unit lists before flattening them: `xal-xif-meta-items` walks unit indices and `xal-xif-meta-items-one` receives
  one unit's metadata (`tools/xao_linker/xa_xao_interfaces.aln`, around lines 2691 to 2712), and `xal-xif-sig-items`
  formats signatures collected per name (around lines 2926 to 2928, from `xal-xif-add-sig-names`). The per-producer
  check `xal-t21-chk-producer` (`tools/link/xa_xao_t21.aln`) runs inside `xal-xif-meta-items` for each unit index,
  before its items are appended. For signatures it runs at **selection**, in `xal-xif-add-sig` itself (S3-H4), which
  both `xal-xif-scan-cands` (candidate-token selection) and `xal-xif-add-sig-names` (module imports) call: the
  signature map record already carries the producing unit index (`(at rec 0)`), so before a name is added the producer's
  complete records (its marker and every `S` / `M` record that needs it) are validated once per producer and cached in
  the interface context; a failing producer is rejected before any of its signatures is selected.
  A unit whose `S` or `M` records need `t21` (a newtype record, a signature mentioning a newtype or a compound length)
  and whose own interface lacks `(__xa_xif_feat "t21")` is rejected with `cross-unit interface of <u> uses Wave-T21
  records without the t21 marker`, so a marker in one unit never legitimizes another unit's records.
- **Provenance for direct compiler imports** (S3-H4, S4-H2). The linker hands a unit's imports to the compiler as
  `extforms`, whose second element is today one flat list built by `xal-xif-text-of`
  (`tools/xao_linker/xa_xao_interfaces.aln`, around lines 2918 to 2929): all `(xif-meta ...)` items in producer order,
  then all `(xif-sig ...)` items sorted by name, then `(xif-ustd ...)` items. v5 makes `xal-xif-text-of` group **both**
  metadata and signatures by producer: it collects the producer indices of the selected metadata (`mods`) and of the
  selected signatures (each signature record's producer, `(at rec 0)`), sorts their union, and for each producer emits
  a boundary item `(xif-unit <index> <t21-p>)` (`<t21-p>` is `t` when that producer's interface carries the marker)
  followed by that producer's metadata and then its signatures in name order; `(xif-ustd ...)` items follow after all
  groups, outside any group, since they name standard-library overrides rather than producer records. A
  signature-only producer therefore gets its own boundary, and no signature can sit under another producer's boundary.
  The new grouping helper lives in `tools/link/xa_xao_t21.aln`; `xal-xif-text-of` changes only its item assembly.
- **Phase-2 interface imports** (S5-H1). Interface refinement (`xal-xif-refine-plan`) re-derives each unit's interface
  with its siblings' metadata, built by `xal-xif-meta-text-for` (`tools/xao_linker/xa_xao_interfaces.aln`, around line
  2904) and passed through `xal-xif-items-with-pins` to `xa-xao-iface-with` (`src/xa_comp_mod_iface.aln`) or its `.xme`
  variant `xa-xao-iface-with-xme` (`src/xa_comp_modscope.aln`). `xal-xif-meta-text-for` uses the **same** producer-group
  serializer as `xal-xif-text-of` (metadata only, so each group is a boundary followed by that producer's metadata),
  and the linker-generated ADT tag pins that `xal-xif-items-with-pins` appends stay **outside** every producer group,
  after the last one, as `(xif-ustd ...)` items do. `xa-xao-iface-with` and `xa-xao-iface-with-xme` validate their items
  with the same group-by-group `xa-xao-chk-ifitems` before picking metadata, so the boundary rule holds in phase 2
  exactly as for compiles. The checker treats `(xif-ustd ...)` items and ADT tag pin items (the items
  `xa-xif-pick-dbase-pins` selects) as group-neutral wherever they appear, so appending pins after the last group never
  places them under that group's boundary. Test `t21a_xif_phase2_newtype_ok`: a unit whose interface needs a sibling's newtype record
  in a refinement round (its signature mentions the sibling's newtype, so it is re-derived), built with and without the
  `.xme` cache; and `t21a_xif_phase2_newtype_rej`, the same with the sibling's marker removed, which must fail with the
  boundary message in both variants. `xa-xao-unpack-extforms`
  (`src/xa_comp_mod_xao.aln`) passes the list to `xa-xao-chk-ifitems`, which now validates **group by group**: every
  item before the first boundary, or a group that contains a Wave-T21 record (a newtype record, or a signature
  mentioning a newtype or a compound length) while its boundary says `nil`, is rejected with the same
  `cross-unit interface of <u> uses Wave-T21 records without the t21 marker` message, and the boundary items are
  dropped before the groups are flattened into `ifm`. A list with no boundary item and no Wave-T21 record (every
  pre-Wave-T21 producer) is accepted unchanged, so existing objects and caches keep working. Tests (linker self-test and
  regress): `t21a_xif_extforms_provenance_rej` (a T21 record in a group whose own boundary lacks the marker while another
  group has it); `t21a_xif_sig_only_producer_ok` and `t21a_xif_sig_only_producer_rej` (a producer contributing only a
  signature that mentions a newtype, with and without its marker); `t21a_xif_two_producers_ab` and
  `t21a_xif_two_producers_ba` (producer A with the marker and producer B without it, imported in both orders: B's T21
  signature is rejected and A's accepted in each order, and a variant where only A's records need `t21` is accepted in
  both orders).
- **Record validation and duplicates** (S2-H8). `xal-t21-meta-p` and the compiler's `xa-nte-valid-meta-p` validate the
  seven-element `__xa_newtype_meta` payload (Section 2.3). The duplicate walker keyed by `xal-xif-meta-dup-key` compares
  full payloads for `__xa_newtype_meta`: identical records for one qualified name merge, different payloads fail with
  `cross-unit newtype mismatch: <n>`. Visibility and ownership follow Section 2.3 and the first bullet above.
- **Ownership reconstruction before slots** (S-M10, S2-M10). The importer seeds ` ?ntmeta:` / ` ?ntrep:` from imported
  records and runs `xa-nt-rw-forms` over every imported stub's raw types **before** both generic pre-marking
  (`xa-xif-pre-mark-gen`, `src/xa_comp_mod_iface.aln`; the pre-marking step the review called `xa-xif-mark-mod-gen`)
  and `xa-xif-apply-sig-if` slot extraction, and before the Wave-T18 raw `&` trigger discovery on stubs, so an imported
  `!Buf`, `&Buf` or bare affine `Buf` parameter is a `__xa_ntu` / `__xa_ntb` form when `xa-parse-param-uniques`,
  `xa-bor-*` and generic marking read it.
- **Signature text.** `xa-xif-sig-line` prints user spellings (`!N`, `&N`, bare affine `N`; user-facing length forms).
- **Erased calling convention.** Cross-unit calls pass the erased base value; nominal checking happens in the importer.
- **Tests.** Two-unit builds (newtype and impls in one unit, callers in another; a compound-length signature) and a
  **three-unit** build: unit A declares `(newtype Buf (!vec i64))`, unit B exports `(def fill ((b !Buf)) -> Buf ...)` and
  `(def peek ((b &Buf)) -> i64 ...)`, unit C imports both, lends a `Buf` to `peek` and updates it in place with `fill`
  afterwards (`t21a_xif_three_unit_affine_ok`). The test asserts the callee masks published by unit B (`UNIQ_EXPORT`
  bit for `fill`'s bare-affine-capable `!Buf` slot, the borrow mask bit for `peek`) and the caller masks unit C checks
  against them, including a variant where `fill` takes a bare affine `Buf`.

### 7.2 XAO

No format change. Affine newtype parameters enter `UNIQ_EXPORT` and borrowed ones the Wave-T18 borrow masks through
their base slots. Units using no Wave-T21 feature keep byte-identical XIF1 and XAO output.

## 8. Toolchain Parity (15 Native Tools and Stage-0)

### 8.1 Per-Tool Contract

<details>
<summary>Per-tool contract (click to expand)</summary>

- **`alien`:**
  - **Pillar A (newtypes):** Section 2
  - **Pillar B (`par-let` borrows, `&` views):** Section 3
  - **Pillar C (linear lengths):** Section 4
  - **Pillar D (proof tools):** `--verify*` refuses `--no-typecheck`
- **`alien-eval`:**
  - **Pillar A (newtypes):** `xae-t21-desugar` in `tools/eval/xa_eval_modules.aln`; erased values; helpers as guarded identities; `<n>-p` as the representation test; declaration messages 1 to 9 and 16 to 17.
  - **Pillar B (`par-let` borrows, `&` views):** Accepts borrowed reads (no affine enforcement, as for `!`).
  - **Pillar C (linear lengths):** Compound-length grammar and the entry, return and non-negativity guards (`tools/eval/xa_eval_t12.aln`); the six builtins with the Section 4.6 error precedence (`tools/eval/xa_eval_builtins.aln`).
  - **Pillar D (proof tools):** not applicable
- **`alien-verify`:**
  - **Pillar A (newtypes):** Erased untyped model; refined newtypes as implicit obligations on every parameter, return and field (O-C1); `impl` blocks and `pack-dyn` sites on a newtype over a scalar keep its own nominal receiver key; `xan-norm-struct-form` keeps reading the old macro shape.
  - **Pillar B (`par-let` borrows, `&` views):** `&` erased; `par-let` unchanged model.
  - **Pillar C (linear lengths):** Linear facts, definedness obligations, C10 (Section 4.8).
  - **Pillar D (proof tools):** Sections 5.1 to 5.5.
- **`alien-lean`:**
  - **Pillar A (newtypes):** Untyped path erased; typed `structure <N> where val : <Base>` with obligations instead of proof fields (O-M9); the typed path compares newtype values with `=` (an `i64` base) or `equal` (an `i64`, `str` or `bool` base) through their field, reads `<n>-p` on a statically known `N` as `true`, and types `(? N)` for an unrefined newtype over `i64`, `str` or `sym` as `Option N` (Wave-T24).
  - **Pillar B (`par-let` borrows, `&` views):** As `alien-verify`.
  - **Pillar C (linear lengths):** Section 4.8, `omega`.
  - **Pillar D (proof tools):** Sections 5.1 to 5.5; live-generated negatives.
- **`alien-opt`:**
  - **Pillar A (newtypes):** `newtype` passes through; reserved and `->>` mirrors; helper calls opaque.
  - **Pillar B (`par-let` borrows, `&` views):** No change.
  - **Pillar C (linear lengths):** The builtins are pure and allocating.
  - **Pillar D (proof tools):** not applicable
- **`alien-render`:**
  - **Pillar A (newtypes):** Section 8.2.
  - **Pillar B (`par-let` borrows, `&` views):** Section 3.5.
  - **Pillar C (linear lengths):** Compound lengths as symbolic lengths; builtins per Section 8.2.
  - **Pillar D (proof tools):** not applicable
- **`alien-fmt`:**
  - **Pillar A (newtypes):** One line when it fits, else header and base, then field; `->>` mirror.
  - **Pillar B (`par-let` borrows, `&` views):** No change.
  - **Pillar C (linear lengths):** One line.
  - **Pillar D (proof tools):** not applicable
- **`alien-link`:**
  - **Pillar A (newtypes):** Section 7.1.
  - **Pillar B (`par-let` borrows, `&` views):** No change.
  - **Pillar C (linear lengths):** Signature grammar, scanner version.
  - **Pillar D (proof tools):** not applicable
- **`alien-air-eval`:**
  - **Pillar A (newtypes):** No change.
  - **Pillar B (`par-let` borrows, `&` views):** No change.
  - **Pillar C (linear lengths):** The three runtime routines (`tools/air_eval/xa_air_eval_builtins.aln`), parity cases.
  - **Pillar D (proof tools):** not applicable
- **`alien-fuzz`:**
  - **Pillar A (newtypes):** Family `t21a` against erased twins and `alien-eval`.
  - **Pillar B (`par-let` borrows, `&` views):** Family `t21b`.
  - **Pillar C (linear lengths):** Family `t21c`, including argument permutations.
  - **Pillar D (proof tools):** not applicable
- **`alien-ir-verify`:**
  - **Pillar A (newtypes):** No change.
  - **Pillar B (`par-let` borrows, `&` views):** No change.
  - **Pillar C (linear lengths):** New routines verified with privileged ops.
  - **Pillar D (proof tools):** not applicable
- **Test runners, self-test:**
  - **Pillar A (newtypes):** Module lists (Section 9.2), regress cases, Phase 0 `xat-phase0-t21-selfcheck`, Phase 21 labels for 15 exports.
  - **Pillar B (`par-let` borrows, `&` views):** Same.
  - **Pillar C (linear lengths):** Same.
  - **Pillar D (proof tools):** Same.
- **`alien-run`, `alien-mvc`, CLI verifier:**
  - **Pillar A (newtypes):** Compiler only; the CLI verifier already lists `newtype`.
  - **Pillar B (`par-let` borrows, `&` views):** Compiler only.
  - **Pillar C (linear lengths):** Compiler only.
  - **Pillar D (proof tools):** not applicable

</details>

### 8.2 Render Mapping for Newtypes and the New Builtins

Derives and helpers depend on the base (N-H4):

- **Rust.** `#[repr(transparent)] pub struct UserId(pub i64);` with derives chosen from the base: `Clone, Copy, Debug,
  PartialEq` for `i64` / `f64` / `f32` / `bool`, plus `Eq, Hash` only for integer and string-like bases (never for
  floats), `Clone, Debug` without `Copy` for heap bases (`String`, `Vec`, `HashMap`), none of `Copy` / `Clone` for an
  affine newtype. Generic newtypes put the same bounds on the derive.
- **Go.** `type UserId int64`; a generic newtype is `type Tagged[A any] struct{ Val A }` and is unwrapped as `u.Val`.
- **Kotlin.** ``@JvmInline value class UserId(val `val`: Long)``, unwrapped as ``u.`val` ``.

<details>
<summary>Newtype and builtin rendering per target (click to expand)</summary>

- **`(newtype UserId i64)`:**
  - **Python:** `UserId = NewType("UserId", int)`
  - **TypeScript:** `type UserId = bigint & { readonly __brand: "UserId" };`
  - **Rust:** see above
  - **Go:** `type UserId int64`
  - **C++20:** `struct UserId { int64_t val; bool operator==(const UserId&) const = default; };`
  - **Swift:** `struct UserId: Hashable { var val: Int64 }` (`Equatable` only for float bases)
  - **Kotlin:** see above
  - **Erlang:** `-opaque userid() :: integer().`
  - **compact:** verbatim
- **`(make-userid x)`:**
  - **Python:** `UserId(x)`
  - **TypeScript:** `(x as UserId)`
  - **Rust:** `UserId(x)`
  - **Go:** `UserId(x)`
  - **C++20:** `UserId{x}`
  - **Swift:** `UserId(val: x)`
  - **Kotlin:** `UserId(x)`
  - **Erlang:** `X`
  - **compact:** verbatim
- **`(userid-val u)`:**
  - **Python:** `u`
  - **TypeScript:** `(u as bigint)`
  - **Rust:** `u.0`
  - **Go:** `int64(u)` (generic: `u.Val`)
  - **C++20:** `u.val`
  - **Swift:** `u.val`
  - **Kotlin:** ``u.`val` ``
  - **Erlang:** `U`
  - **compact:** verbatim
- **`(vec-append a b)`:**
  - **Python:** `[*a, *b]`
  - **TypeScript:** family-preserving `alVecAppend(a, b)` (keeps `Float64Array` and the other typed arrays)
  - **Rust:** `[&*a, &*b].concat()`
  - **Go:** `alVecAppend(a, b)`
  - **C++20:** `al_vec_append(a, b)`
  - **Swift:** `a + b`
  - **Kotlin:** `a + b`
  - **Erlang:** `A ++ B`
  - **compact:** verbatim
- **`(vec-push v x)`:**
  - **Python:** `[*v, x]`
  - **TypeScript:** family-preserving `alVecPush(v, x)`
  - **Rust:** `[&*v, &[x][..]].concat()`
  - **Go:** `alVecPush(v, x)`
  - **C++20:** `al_vec_push(v, x)`
  - **Swift:** `v + [x]`
  - **Kotlin:** `v + x`
  - **Erlang:** `V ++ [X]`
  - **compact:** verbatim
- **`(vec-sub v lo hi)`:**
  - **Python:** `al_vec_sub(v, lo, hi)` (bounds-checked)
  - **TypeScript:** `alVecSub(v, lo, hi)` (typed `subarray` copy)
  - **Rust:** `al_vec_sub(&v, lo, hi)` (bounds-checked)
  - **Go:** `alVecSub(v, lo, hi)`
  - **C++20:** `al_vec_sub(v, lo, hi)`
  - **Swift:** `alVecSub(v, lo, hi)`
  - **Kotlin:** `alVecSub(v, lo, hi)`
  - **Erlang:** `al_vec_sub(V, Lo, Hi)`
  - **compact:** verbatim

</details>

Each view's prelude helper is **checked and family-preserving** (S2-M12): it validates kinds, the element conversion and
the bounds in the Section 4.6 order and raises the view's existing type or out-of-bounds error, so a rendered program
fails where the Alien program fails; a packed family preserves its typed-array or lane type in the result. For a packed
family in a target with no checked family-preserving helper, the view emits `render: <builtin> on <family> is not
supported in <target>` instead of an unchecked or family-changing expression. A construct a view cannot express reports
`render: <construct> is not supported in <target>`. Fixtures: every Section 2.1 declaration and Section 4.6 builtin, run
in each view whose toolchain is present (`[SKIP]` otherwise), results compared with the Alien run; TypeScript is checked
with `tsc --noEmit`, not `node --check`. The broken `newtype(userid, i64)` call disappears from all nine views.

### 8.3 Stage-0 (`tools/bootstrap/stage0_vm.c`)

Compiler modules may not use any Wave-T21 form (Section 9.5); Stage-0 needs parity only (S-M11, S2-M11):

1. `newtype` joins every reserved-name and `->>` bad-head mirror, all of which must stay equal:
   - `s0_is_reserved_macro_name` and `is_thread_bad_head` (`tools/bootstrap/stage0_vm.c`);
   - `xa-mac-thread-bad-head-p` (`src/xa_comp_mac_match.aln`) and `xa-umac-reserved-p` (`src/xa_comp_mod_macro.aln`);
   - `xae-thread-bad-head-p` (`tools/eval/xa_eval_hot.aln`), `xaf-thread-bad-head-p` (`tools/fmt/xa_fmt_core.aln`),
     `xao-thread-bad-head-p` and `xao-macro-reserved-p` (`tools/opt/xa_opt_core.aln`);
   - `xal-thread-bad-head-p` (`tools/lean/xa_lean_pipeline.aln`), `xan-thread-bad-head-p`
     (`tools/verify/xa_verify_parse.aln`), `xar-thread-bad-head-p` (`tools/render/xa_render_py_js_ts_rust_expr.aln`)
     and `xat-thread-bad-head-p` (`tools/self_test/xa_st_core.aln`).
2. Annotations: Stage-0 already skips parameter and return annotations it reads; this wave promises only that compound
   lengths, `!N` and `&N` **in those positions** are skipped. It makes no promise for annotations elsewhere.
3. A `newtype` form reaching Stage-0 evaluation raises
   `Stage-0: newtype is not supported (compiler modules may not use Wave-T21 forms)`.
4. Smoke tests: `tests/stage0_t21_parse.aln` (accepted annotations, run by the existing positive `stage0-smoke` loop) and
   two **separate negative invocations**, each asserting a nonzero exit status and its intended diagnostic text:
   `tests/stage0_t21_reject_newtype.aln` (a `newtype` form) and `tests/stage0_t21_reject_thread.aln` (a `->>` step
   headed by `newtype`). Without a C compiler: `[SKIP] stage0-smoke: cc not found`.
5. Gates: cold `make bootstrap` followed by the Stage-2 == Stage-3 fixed point, and `make compiler-fast` (the per-module
   XAO build) on the 186-module list in three runs (S3-M2, S4-M1). The XAO cache is keyed on source **content** hashes
   (with the compiler key and the signature scanner version), not on modification times, so the warm runs change
   content, never just timestamps:
   - **clean:** an empty XAO cache; every unit compiles; the binary passes its self-test;
   - **warm, unchanged:** delete the `make compiler-fast` output (`build/alien-compiler-fast`), keep the XAO cache, run
     again; assert **zero** recompiled units and that the relinked binary passes its self-test;
   - **warm, one body-only edit:** in a disposable scratch checkout, add a comment line inside one function body of one
     compiler module, leaving its interface identical, delete the output again and rerun; assert **exactly one**
     recompiled unit and that the relinked binary passes its self-test.

## 9. Stage-0 Module Plan and Size Headroom

### 9.1 New Stage-0 Compiler Modules

All four are vanilla Stage-0 (`def`, `let` / `let*`, `->>`, `cond`, zero non-tail direct self-recursion, `xa-` prefix,
no sibling collisions: no definition in `src/` starts with `xa-nt-`, `xa-nte-`, `xa-vlin-`, `xa-air-lin-` or `xa-borp-`
today), carry a banner and a 1 to 2 line docblock on every definition, stay at or under 1,400 LOC with every function
under 150 LOC (target 80), and add zero ratchet entries.

<details>
<summary>New modules, responsibilities and planned functions (click to expand)</summary>

- **`src/xa_comp_newtype.aln`:**
  - **Prefix:** `xa-nt-`
  - **Responsibility:** Desugar and legacy-identical validation, `macros` aliases, carrier detection, base collection with cycle detection and representation classes, helper generation (raw-struct wrapping included), codes and terms, the `!N` / `&N` / affine rewrite, `<n>-p`, equality and `any`-to-refined rules, the pattern-class arms.
  - **Planned functions (non-exhaustive):** `xa-nt-desugar-forms`, `xa-nt-desugar-form`, `xa-nt-macro-aliases`, `xa-nt-chk-hdr`, `xa-nt-chk-tparams`, `xa-nt-chk-base`, `xa-nt-chk-field`, `xa-nt-chk-no-len-param`, `xa-nt-carrier-p`, `xa-nt-carrier-base`, `xa-nt-collect-bases`, `xa-nt-collect-all`, `xa-nt-resolve-chain`, `xa-nt-meta`, `xa-nt-expand-decl`, `xa-nt-mk-fn`, `xa-nt-acc-fn`, `xa-nt-with-fn`, `xa-nt-pred-fn`, `xa-nt-rep-test`, `xa-nt-code`, `xa-nt-code-rk`, `xa-nt-gtyp-term`, `xa-nt-rep-raw`, `xa-nt-rep-codes`, `xa-nt-rw-forms`, `xa-nt-rw-type`, `xa-nt-ntu-p`, `xa-nt-ntb-p`, `xa-nt-chk-pred-call`, `xa-nt-chk-pred-value`, `xa-nt-rep-disjoint-p`, `xa-nt-chk-eq-call`, `xa-nt-chk-refined-flow`, `xa-nt-classes`, `xa-nt-fmt`
  - **Budget:** 1,400
- **`src/xa_comp_nt_erase.aln`:**
  - **Prefix:** `xa-nte-`
  - **Responsibility:** The shared erasure stage, code and metadata erasure (`st0` included), shadow-aware helper-call rewriting with FBIP-preserving affine wrappers, cast removal, the done flag and assertion, XIF records, import seeding and signature printing.
  - **Planned functions (non-exhaustive):** `xa-nte-stage`, `xa-nte-needed-p`, `xa-nte-cmod`, `xa-nte-ftab`, `xa-nte-code`, `xa-nte-or-code`, `xa-nte-metas`, `xa-nte-st0`, `xa-nte-bodies`, `xa-nte-expr`, `xa-nte-bound-p`, `xa-nte-call`, `xa-nte-guard-expr`, `xa-nte-affine-wrap`, `xa-nte-pred-expr`, `xa-nte-casts`, `xa-nte-assert-done`, `xa-nte-valid-meta-p`, `xa-nte-xif-records`, `xa-nte-xif-raw`, `xa-nte-seed-import`
  - **Budget:** 1,000
- **`src/xa_comp_vecn_lin.aln`:**
  - **Prefix:** `xa-vlin-`
  - **Responsibility:** Parsing, canonical form, `#L:` encoding, user-facing printing, budgets, non-negativity, transactions (collect, solve, absorb, commit, rollback), length expressions, builtin typing, three-phase guards, record-field paths.
  - **Planned functions (non-exhaustive):** `xa-vlin-parse`, `xa-vlin-norm`, `xa-vlin-add`, `xa-vlin-scale`, `xa-vlin-sub`, `xa-vlin-p`, `xa-vlin-desc-suffix`, `xa-vlin-desc-parse`, `xa-vlin-fmt-user`, `xa-vlin-chk-budget`, `xa-vlin-nonneg-syn-p`, `xa-vlin-nonneg-p`, `xa-vlin-sig-facts`, `xa-vlin-subst`, `xa-vlin-tx-new`, `xa-vlin-tx-add`, `xa-vlin-tx-solve`, `xa-vlin-solve-one`, `xa-vlin-tx-absorb`, `xa-vlin-tx-commit`, `xa-vlin-len-expr`, `xa-vlin-bi-p`, `xa-vlin-eval-bi`, `xa-vlin-eval-make`, `xa-vlin-elem-unify`, `xa-vlin-anchor-map`, `xa-vlin-self-anchor`, `xa-vlin-chk-anchored`, `xa-vlin-rec-path`, `xa-vlin-wrap-param-guards`, `xa-vlin-guard-expr`, `xa-vlin-param-guards`, `xa-vlin-ret-guard`, `xa-vlin-nonneg-guards`
  - **Budget:** 1,400
- **`src/xa_air_lower_h2l_lin.aln`:**
  - **Prefix:** `xa-air-lin-`
  - **Responsibility:** H2L-local relational facts from guard success edges, operand resolution to linear sums, the upper-bound closure, loop-entry relation handling with the existing induction obligations, AIR fixtures.
  - **Planned functions (non-exhaustive):** `xa-air-lin-cmp-p`, `xa-air-lin-cmp-fact`, `xa-air-lin-resolve`, `xa-air-lin-resolve-step`, `xa-air-lin-record`, `xa-air-lin-derive-ge`, `xa-air-lin-ub-closure`, `xa-air-lin-key`, `xa-air-lin-induct-keep-p`, `xa-air-lin-fixtures`
  - **Budget:** 600

</details>

`src/xa_comp_borrow.aln` grows from 381 to about **680** LOC (+299; v2 planned 647, plus the pure ACR scan) with `xa-borp-shape-p`, `xa-borp-in-branch-p`,
`xa-borp-eval`, `xa-borp-cont`, `xa-borp-outer-dead`, `xa-borp-chk-result`, `xa-borp-chk-setq`,
`xa-borp-acr-reject` and `xa-borp-acr-scan` (both removed in Wave-T24), `xa-borp-err`, plus the `__xa_ntb` arms of `xa-bor-type-p`, `xa-bor-base`, `xa-bor-erase` and the
`&<ident>` rejection in `xa-bor-tree-has-loop`.

### 9.2 `COMPILER_MODULES` Insertion (Six Compiler Lists, Identical Order)

```text
... air_lower_h2l_ops air_lower_h2l_flow air_lower_h2l_lin air_lower_tvec ...
... comp_mac comp_mac_struct comp_newtype comp_mac_match ...
... comp_types_chk comp_types_strict comp_nt_erase comp_o2 ...
... comp_sym comp_vecn comp_vecn_lin comp_refine ...
```

- **1:**
  - **List:** `COMPILER_MODULES` (single line)
  - **File:** `Makefile`
  - **Edit:** four names
- **2:**
  - **List:** `xat-compiler-modules`
  - **File:** `tools/self_test/xa_st_core.aln` (1,990)
  - **Edit:** names inserted into existing lines
- **3:**
  - **List:** `xac-compiler-modules`
  - **File:** `tools/xa_cli.aln` (840)
  - **Edit:** +4
- **4:**
  - **List:** `xrt-compiler-modules`
  - **File:** `tools/xa_run_tests.aln` (3,000)
  - **Edit:** names inserted into existing lines, zero added lines
- **5:**
  - **List:** module list
  - **File:** `tests/air/run_air_m5b_selftest.aln`
  - **Edit:** +4
- **6:**
  - **List:** module list
  - **File:** `tests/alien_s/run_alien_s_num_selftest.aln`
  - **Edit:** +4

Result: **186 entries (166 core + 20 ACR)**; then `make -B assemble`, `make templates`, `make templates-check`, the
Stage-2 == Stage-3 fixed point and `make compiler-fast`. Tool shard lists that tests mirror move together with their
`Makefile` lists: the evaluator shard list `mh-eval-shards` in `tests/multi_target/macos_host_test.aln` gains the two
`alien-eval` shards in `EVAL_MODULES` order (S-M11).

### 9.3 Every Modified Existing Compiler File

LOC at `cba736c63`, headroom, delta and result. No function listed in Section 1.8 grows; every other edited function
grows by a 1 to 3 line delegating arm (the largest touched: `xa-norm-type-validate-app` 96, `xa-gtyp-raw-eval` 96,
`xa-gtyp-eval` 93, `xa-uq-eval-call` 73, `xa-uq-cont` 73).

<details>
<summary>Edited compiler files (click to expand)</summary>

- **`src/xa_comp_mac.aln` (2,516, 484):**
  - **Functions edited:** `xa-norm-type-in`, `xa-type-is-unique-p`, `xa-type-unique-base`, `xa-norm-type-validate-app`, `xa-typ-name`, `xa-typ-all-f64-fields-p`, `xa-typ-all-i64-fields-p`, the fixed-arity table behind `xa-builtin-info-v`
  - **Delta:** +42
  - **After:** 2,558
- **`src/xa_comp_mac_struct.aln` (1,455, 1,545):**
  - **Functions edited:** `xa-mac-collect-structs` (calls `xa-nt-collect-bases` between headers and bodies), `xa-mac-collect-bodies`, `xa-mac-expand-defstruct`
  - **Delta:** +14
  - **After:** 1,469
- **`src/xa_comp_mac_match.aln` (2,275, 725):**
  - **Functions edited:** raw-struct field binding arm of `xa-mac-pb-compound-sym` (wrapped reads, around lines 400 to 402)
  - **Delta:** +4
  - **After:** 2,279
- **`src/xa_comp_mac_expand.aln` (2,191, 809):**
  - **Functions edited:** `xa-internal-op-name-p`, the metadata pass-through, `xa-mac-rw-eval` (message 9), `xa-mac-thread-bad-head-p`
  - **Delta:** +7
  - **After:** 2,198
- **`src/xa_comp_mac_module.aln` (2,928, 72):**
  - **Functions edited:** `xa-expand-macros-pre-b` (`xa-nt-rw-forms` wrapped around its existing collection call on the same line), the metadata pass-through list (one name added to an existing line)
  - **Delta:** +1
  - **After:** 2,929
- **`src/xa_comp_mod_macro.aln` (2,255, 745):**
  - **Functions edited:** `xa-umac-reserved-p`, `xa-expand-user-macros-pm`, the user-macro metadata pass-through
  - **Delta:** +9
  - **After:** 2,264
- **`src/xa_comp_mod_mprelude.aln` (2,169, 831):**
  - **Functions edited:** `xa-air-prep-cmod-head` (`pre-p` desugar), `xa-air-prep-cmod-tail` (calls `xa-nte-stage`)
  - **Delta:** +4
  - **After:** 2,173
- **`src/xa_comp_mod_obj.aln` (1,364, 1,636):**
  - **Functions edited:** `xa-air-prep-cmod-mt-stash` (calls `xa-nte-stage`)
  - **Delta:** +2
  - **After:** 1,366
- **`src/xa_comp_traits.aln` (2,625, 375):**
  - **Functions edited:** `xa-tr-add-fields` (marker), seeding of imported newtype records
  - **Delta:** +5
  - **After:** 2,630
- **`src/xa_comp_traits_mp.aln` (2,165, 835):**
  - **Functions edited:** `xa-trmp-note-fields` (marker)
  - **Delta:** +2
  - **After:** 2,167
- **`src/xa_comp_traits_mono.aln` (2,736, 264):**
  - **Functions edited:** the field-type readers of Pass B (marker)
  - **Delta:** +3
  - **After:** 2,739
- **`src/xa_comp_traits_prepass.aln` (2,283, 717):**
  - **Functions edited:** `xa-scan-pre-metas-loop` (`__xa_newtype_meta`, ` ?genfn:` under `--strict-types`)
  - **Delta:** +4
  - **After:** 2,287
- **`src/xa_comp_refine.aln` (2,658, 342):**
  - **Functions edited:** `xa-ref-param-head-p`
  - **Delta:** +2
  - **After:** 2,660
- **`src/xa_comp_refine_ctr.aln` (945, 2,055):**
  - **Functions edited:** constructor contract builder (marker)
  - **Delta:** +3
  - **After:** 948
- **`src/xa_comp_types.aln` (2,658, 342):**
  - **Functions edited:** `xa-gtyp-sym-type`, `xa-gtyp-raw-eval` (`__xa_ntu` / `__xa_ntb` first), `xa-typ-eval-call` (casts, builtin results), `xa-typ-chk-call` (casts, `<n>-p`, equality, refined flow), `xa-typ-chk-loop` (first-class `<n>-p`)
  - **Delta:** +24
  - **After:** 2,682
- **`src/xa_comp_types_chk.aln` (2,151, 849):**
  - **Functions edited:** `xa-infer-types-mod-core` (fast-exit guard, assertion at both exits), `xa-gtyp-eval` (first-class `<n>-p`)
  - **Delta:** +6
  - **After:** 2,157
- **`src/xa_comp_types_apply.aln` (1,307, 1,693):**
  - **Functions edited:** `xa-gtyp-apcv-bi` (casts, builtins), `xa-gtyp-apcv-user` (`<n>-p`), `xa-gtyp-apcv-fast-bi` and `xa-gtyp-apcv-bi-slow` (equality, beside `xa-trdyn-eq-chk`)
  - **Delta:** +12
  - **After:** 1,319
- **`src/xa_comp_types_unify.aln` (2,474, 526):**
  - **Functions edited:** `xa-gtyp-eff-claim-pol-p`, `xa-gtyp-effvar-tbl`; `xa-gtyp-unify-loop-n` untouched
  - **Delta:** +8
  - **After:** 2,482
- **`src/xa_comp_mty.aln` (811, 2,189):**
  - **Functions edited:** `xa-mty-base-classes`, `xa-mty-classes`, `xa-mty-exact-loop`, `xa-mty-str-may-p`, `xa-mty-tm-may-p`
  - **Delta:** +20
  - **After:** 831
- **`src/xa_comp_mpat.aln` (1,882, 1,118):**
  - **Functions edited:** `xa-mpat-type-test` (base test only)
  - **Delta:** +4
  - **After:** 1,886
- **`src/xa_comp_caps_check.aln` (2,336, 664):**
  - **Functions edited:** `xa-uq-eval-call` (`par-let`, casts, borrow-projecting accessors), `xa-uq-cont` (`par-branch`), `xa-uq-eval-setq` (B3), the read-only and fresh builtin lists
  - **Delta:** +14
  - **After:** 2,350
- **`src/xa_comp_borrow.aln` (381, 2,619):**
  - **Functions edited:** Section 9.1
  - **Delta:** +299
  - **After:** 680
- **`src/xa_comp_vecn.aln` (776, 2,224):**
  - **Functions edited:** `xa-vecn-parse`, `xa-vecn-len-arg-p`, `xa-vecn-norm-len`, `xa-vecn-unify-len`, `xa-vecn-desc-sym-name`, `xa-typ-vecn-len`, `xa-vecn-fmt-len`, `xa-vecn-occs-of`, `xa-vecn-occs-guards`, `xa-vecn-ret-len-guard`, `xa-vecn-roles-push`, `xa-gtyp-eval-vec-make`, the tuple and vector-literal arms of `xa-gtyp-unify-vn` (around lines 403 to 418, recording into the transaction)
  - **Delta:** +34
  - **After:** 810
- **`src/xa_comp_types_join.aln` (2,783, 217):**
  - **Functions edited:** `xa-gtyp-arg-pairs-fit` (union retry: one transaction per trial, around lines 975 to 1024); `xa-gtyp-join-eval`, `xa-gtyp-eval-vecref`, `xa-gtyp-eval-vecset`, `xa-gtyp-narrow-env-loop` untouched
  - **Delta:** +3
  - **After:** 2,786
- **`src/xa_comp_types_strict.aln` (1,021, 1,979):**
  - **Functions edited:** `xa-gtyp-eval-apply-like` (`apply` transactions)
  - **Delta:** +3
  - **After:** 1,024
- **`src/xa_comp_types_bipoly.aln` (2,782, 218):**
  - **Functions edited:** `xa-gtyp-call-fn-type` (`funcall`, local callable and expression-call transactions); `xa-gtyp-eval-bi-poly-cxr` untouched
  - **Delta:** +3
  - **After:** 2,785
- **`src/xa_comp_traits_at.aln` (1,050, 1,950):**
  - **Functions edited:** the meta validator (`"t21"`, `__xa_newtype_meta`)
  - **Delta:** +6
  - **After:** 1,056
- **`src/xa_comp_mod_iface.aln` (1,943, 1,057):**
  - **Functions edited:** `xa-xao-iface-with` (group-by-group item check before picking metadata); feature marker, record publication, triggers, `xa-xif-sig-line`, `xa-xif-len-index-p`, `xa-xif-lenvec-head-p`; `xa-xao-iface-core` (desugar before its branch dispatch, `xa-nt-collect-all`, `__xa_newtype_meta` pick); import seeding and ownership reconstruction before `xa-xif-pre-mark-gen` and `xa-xif-apply-sig-if`
  - **Delta:** +30
  - **After:** 1,973
- **`src/xa_comp_mod_xao.aln` (1,703, 1,297):**
  - **Functions edited:** `xa-xao-chk-ifitems` (group-by-group validation at `xif-unit` boundaries, boundary items dropped before flattening), `xa-xao-unpack-extforms`
  - **Delta:** +12
  - **After:** 1,715
- **`src/xa_comp_o2_noalloc.aln` (2,618, 382):**
  - **Functions edited:** `xa-o2-pre-check-call` (cast arm); `xa-o2-pre-loop` untouched
  - **Delta:** +3
  - **After:** 2,621
- **`src/xa_air_lower_h2l_flow.aln` (2,737, 263):**
  - **Functions edited:** `xa-air-h2l-bce-cmp-fact` (compound arm inserted first), `xa-air-h2l-bce-add-ub` (closure arm)
  - **Delta:** +2
  - **After:** 2,739
- **`src/xa_air_lower_dual.aln` (661, 2,339):**
  - **Functions edited:** `xa-air-l-dual-wrapper` (the rebuilt `sgi` keeps `(nth 4 sgi)`, in place on the same line)
  - **Delta:** 0
  - **After:** 661
- **`src/xa_air_lower_mod.aln` (2,998, 2):**
  - **Functions edited:** the two calls of `xa-air-l-cmod-wrap-param-guards-rev` (around lines 551 and 2084) changed in place to `xa-vlin-wrap-param-guards` with the return type (`rtype` and `(nth 4 sgi)`); the `sgi` constructor (around line 592) gains `rtype` as a fifth slot on the same line
  - **Delta:** 0
  - **After:** 2,998
- **`src/xa_air_rt_link.aln` (1,975, 1,025):**
  - **Functions edited:** `xa-air-rt-bclo-table` split into `-a` / `-b`, six closures
  - **Delta:** +16
  - **After:** 1,991
- **`src/xa_air_rt_w1_data_poly.aln` (2,555, 445):**
  - **Functions edited:** three routines and three thin entries in new part functions
  - **Delta:** +280
  - **After:** 2,835
- **`src/xa_acr_pass.aln` (1,773, 1,227):**
  - **Functions edited:** `xa-acr-front` (B4 check, removed in Wave-T24)
  - **Delta:** +1
  - **After:** 1,774
- **`src/xa_acr_compile.aln` (1,457, 1,543):**
  - **Functions edited:** `xa-acr-front-opts` (B4 check, removed in Wave-T24)
  - **Delta:** +1
  - **After:** 1,458
- **`src/xa_acr_driver.aln` (1,874, 1,126):**
  - **Functions edited:** the fused front path (B4 check, removed in Wave-T24)
  - **Delta:** +1
  - **After:** 1,875
- **`src/xa_air_rt_x64_tmpl_data.aln`:**
  - **Functions edited:** regenerated (generated, exempt)
  - **Delta:** n/a
  - **After:** n/a
- **`lib/macros.aln` (476, 1,524):**
  - **Functions edited:** macro, helpers and export removed
  - **Delta:** -75
  - **After:** about 401
- **`tools/bootstrap/stage0_vm.c`:**
  - **Functions edited:** Section 8.3
  - **Delta:** +30 (C)
  - **After:** n/a
- **`Makefile`:**
  - **Functions edited:** module lists, tool lists, `FUZZ_MODULES`, `stage0-smoke`
  - **Delta:** +10
  - **After:** n/a

</details>

v1 edits to `src/xa_air.aln` and `src/xa_air_fmt.aln` (AIR length facts), the v1 line-2908 wrapper in
`src/xa_air_lower_mod.aln` and the `lins` slot of `src/xa_comp_o2_noalloc.aln` are dropped (S-C1, S-M9); the only edits
to `src/xa_air_lower_mod.aln` are the three in-place edits above (S2-H2, S4-H1). `src/xa_comp_rec.aln` is not edited (record
field lengths stay atomic, Section 4.5).

### 9.4 Tool Shards, Build Lists and Edited Tool Files

<details>
<summary>Tool shards and edits (click to expand)</summary>

- **`alien-eval`:**
  - **New shard(s):** `tools/eval/xa_eval_t21.aln`, `tools/eval/xa_eval_t21_tests.aln`
  - **Build list insertion:** `EVAL_MODULES` after `xa_eval_t18b.aln` / `xa_eval_t18b_tests.aln`; same in `mh-eval-shards` of `tests/multi_target/macos_host_test.aln`
  - **Edited files (LOC, delegation arms only):** `xa_eval_modules.aln` (2,805), `xa_eval_t12.aln` (2,852), `xa_eval_builtins.aln` (2,088)
- **`alien-air-eval`:**
  - **New shard(s):** `tools/air_eval/xa_air_eval_t21.aln`
  - **Build list insertion:** `AIR_EVAL_MODULES` before `selftest.aln`
  - **Edited files (LOC, delegation arms only):** `xa_air_eval_exec.aln` (1,538: direct `call.rt` / `tailcall.rt` labels), `xa_air_eval_builtins.aln` (2,779: first-class closures)
- **`alien-verify`:**
  - **New shard(s):** `tools/verify/xa_verify_t21.aln`, `tools/verify/xa_verify_t21_selftest.aln`
  - **Build list insertion:** `VERIFY_MODULES` after `t18b.aln` / `t18b_selftest.aln`
  - **Edited files (LOC, delegation arms only):** `xa_verify_t12.aln` (1,658), `xa_verify_t18b.aln` (2,033), `xa_verify_audit.aln` (2,713: inline refinements, Gabow `dyn` edges), `xa_verify_vc_eval.aln` (2,759)
- **`alien-lean`:**
  - **New shard(s):** `tools/lean/xa_lean_t21.aln`, `tools/lean/xa_lean_selftest_t21.aln`
  - **Build list insertion:** `LEAN_MODULES` after `t18b.aln` / `selftest_t18b.aln`
  - **Edited files (LOC, delegation arms only):** `xa_lean_t12.aln` (962), `xa_lean_t12_pass.aln` (1,507), `xa_lean_t18b.aln` (2,097), `xa_lean_t15.aln` (2,576), `xa_lean_prelude.aln` (2,617: prelude block call, `xal-build-callgraph-loop` `dyn` edges)
- **shared:**
  - **New shard(s):** none
  - **Build list insertion:** `T9C_MODULES` unchanged
  - **Edited files (LOC, delegation arms only):** `tools/t9c/xa_t9c_types.aln` (2,024), `tools/t9c/xa_t9c_audit.aln` (1,985)
- **`alien-opt`:**
  - **New shard(s):** `tools/opt/xa_opt_t21.aln`, `tools/opt/xa_opt_selftest_t21.aln`
  - **Build list insertion:** `OPT_MODULES` after `t18b.aln` and its self-test
  - **Edited files (LOC, delegation arms only):** `xa_opt_core.aln` (1,221), `xa_opt_pure.aln` (2,518)
- **`alien-render`:**
  - **New shard(s):** `tools/render/xa_render_t21.aln`, `tools/render/xa_render_selftest_t21.aln`
  - **Build list insertion:** `RENDER_MODULES` after `t18b.aln` / `selftest_t18b.aln`
  - **Edited files (LOC, delegation arms only):** `xa_render_core_types.aln` (2,736), one arm in each target's declaration emitter, `xa_render_compact.aln` (1,696)
- **`alien-fmt`:**
  - **New shard(s):** `tools/fmt/xa_fmt_t21.aln`
  - **Build list insertion:** `FMT_MODULES` after `t18b.aln`
  - **Edited files (LOC, delegation arms only):** `xa_fmt_core.aln` (2,036)
- **`alien-link`:**
  - **New shard(s):** `tools/link/xa_xao_t21.aln`
  - **Build list insertion:** `XAO_LINKER_MODULES` after `xa_xao_t18.aln`
  - **Edited files (LOC, delegation arms only):** `xa_xao_t15.aln` (366), `xa_xao_elf.aln` (2,660), `xa_xao_interfaces.aln` (2,944, 56 lines of headroom: arms in `xal-iface-hdr-atom`, `xal-xif-trig-idxs`, `xal-xif-valid-meta-p`, `xal-xif-text-of` and `xal-xif-meta-text-for` (per-producer assembly with `xif-unit` boundaries; pins kept outside the groups), `xal-xif-add-sig` and the duplicate walker, at most 20 lines; the logic lives in `tools/link/xa_xao_t21.aln`)
- **`alien-fuzz`:**
  - **New shard(s):** `tools/fuzz/xa_fuzz_t21.aln`
  - **Build list insertion:** `FUZZ_MODULES := tools/fuzz/xa_fuzz_t18.aln tools/fuzz/xa_fuzz_t21.aln tools/xa_fuzz.aln`
  - **Edited files (LOC, delegation arms only):** `tools/xa_fuzz.aln` (2,794)
- **self-test:**
  - **New shard(s):** none
  - **Build list insertion:** n/a
  - **Edited files (LOC, delegation arms only):** `xa_st_phase0.aln` (1,633), `xa_st_phases18plus.aln` (2,779)

</details>

Every new tool shard is planned under 1,600 LOC with every function under 150 LOC.

### 9.5 Stage-0 Source Guard

`xat-phase0-t21-selfcheck` reads the 186 compiler modules and fails on any `newtype` form, any compound length
expression, any call headed by one of the six builtins, and any `!N` / `&N` over a declared newtype. `par-let` borrows
need no guard (Stage-0 enforces no affine rule; the compiler modules that use `par-let`, `src/xa_comp_mod.aln` and
`src/xa_comp_mac_module.aln`, capture no unique value).

### 9.6 Swarm Workstreams (Disjoint Ownership)

- **R0:**
  - **Owner scope:** reservations and `->>` mirrors, internal heads, the desugar skeleton landed atomically with the `lib/macros.aln` removal, empty modules in all lists, the Phase 0 check
  - **Gates:** Phase 0, fixed point, legacy newtype self-tests, `make check`
- **A1:**
  - **Owner scope:** `xa_comp_newtype.aln` and the typing arms
  - **Gates:** `t21a_*` typing cases
- **A2:**
  - **Owner scope:** `xa_comp_nt_erase.aln`, `xa-nte-stage` call sites, cast arms of the `-O2` precheck
  - **Gates:** `t21a_air_identity_*`, `t21a_o2_*`, AArch64
- **A3:**
  - **Owner scope:** rewrite forms, uniqueness arms, borrow-projecting accessors, `xa_comp_mty.aln`, `xa_comp_mpat.aln`, raw-struct wrapping
  - **Gates:** affine, borrow, pattern, layout cases
- **A4:**
  - **Owner scope:** XIF and XAO (Section 7)
  - **Gates:** two- and three-unit builds
- **B1:**
  - **Owner scope:** `xa-borp-*`, `xa-uq-*` arms, ACR front checks
  - **Gates:** `t21b_*` static cases
- **B2:**
  - **Owner scope:** runtime invariant regressions, the `--acr` audit, contract text
  - **Gates:** Section 3.4 cases
- **B3:**
  - **Owner scope:** render borrow views
  - **Gates:** render self-test
- **C1:**
  - **Owner scope:** `xa_comp_vecn_lin.aln`, `xa_comp_vecn.aln` arms
  - **Gates:** `t21c_*` typing, guard, permutation cases
- **C2:**
  - **Owner scope:** builtins (runtime, table split, templates, both checkers, eval, air-eval, render)
  - **Gates:** value, parity and alias cases, `make templates-check`, `alien-ir-verify`
- **C3:**
  - **Owner scope:** `xa_air_lower_h2l_lin.aln`, the two H2L arms
  - **Gates:** `t21c_bce_*`
- **D1:**
  - **Owner scope:** `tools/verify/*`
  - **Gates:** verify self-tests, every fail-closed path
- **D2:**
  - **Owner scope:** `tools/lean/*`, live-generated negatives
  - **Gates:** Lean 4.36.0, `0 sorry`, `0 sorryAx`
- **T:**
  - **Owner scope:** `tools/eval/*`, `tools/air_eval/*`, `tools/opt/*`, `tools/fmt/*`, `tools/fuzz/*`
  - **Gates:** tool self-tests
- **S0:**
  - **Owner scope:** Stage-0
  - **Gates:** cold bootstrap, fixed point, `stage0-smoke`, `compiler-fast`
- **Doc:**
  - **Owner scope:** `docs/*.md`, `README.md`, `AGENTS.md`
  - **Gates:** `sync-doc-links.aln --check`, zero prose em dashes

Each worker builds in a session-unique scratch directory, pushes its topic branch with an explicit
`refs/heads/<topic>:refs/heads/<topic>` refspec (never `main`) and goes through cross-model adversarial review.

## 10. Test and Verification Matrix

### 10.1 Regress Corpus (`tests/regress/`)

Value cases run `o1,o2,gc64k,eval,notc` (AArch64 automatic, `[SKIP]` without `qemu-aarch64`); rejection cases
`o1,o2,gc64k` plus `eval` for declaration messages; harness cases compare `--emit-air` / `--emit-air-l`.

<details>
<summary>Regress cases (click to expand)</summary>

- **`t21a_basic_ok`, `t21a_module_ok`, `t21a_generic_ok`, `t21a_phantom_ok`, `t21a_effparam_ok`, `t21a_chain_ok`:**
  - **Kind:** value
  - **Checks:** Section 2.1 declarations, a newtype over a newtype
- **`t21a_compat_import_ok`, `t21a_compat_qualified_ok`, `t21a_compat_msgs_rej` (messages 1 to 8), `t21a_defmacro_reserved_rej`, `t21a_cycle_rej`, `t21a_len_param_rej`:**
  - **Kind:** value / reject
  - **Checks:** Section 2.2, messages 16 and 17
- **`t21a_nominal_rej`, `t21a_phantom_rej`, `t21a_arith_rej`:**
  - **Kind:** reject
  - **Checks:** nominal identity
- **`t21a_pred_ok`, `t21a_pred_any_rej`, `t21a_pred_base_rej`, `t21a_pred_overlap_rej`, `t21a_pred_value_rej` (both checkers, `map` and `funcall`), `t21a_pred_notc`, `t21a_pred_refined_base_only`:**
  - **Kind:** value / reject
  - **Checks:** Section 2.5 rules 1 to 3; `<n>-p` ignores the refinement
- **`t21a_typepat_ok`, `t21a_typepat_overlap_rej`, `t21a_typepat_any_rej`, `t21a_typepat_opt_any_rej`, `t21a_union_ok`:**
  - **Kind:** value / reject
  - **Checks:** rules 4 and 5 (`(? UserId)` never exact)
- **`t21a_eq_rej` (fast and slow builtin paths, mono checker), `t21a_eq_any_ok`, `t21a_match_literal_rej`:**
  - **Kind:** reject / value
  - **Checks:** rule 6
- **`t21a_refined_any_rej`, `t21a_refined_ok`, `t21a_refined_contracts_trap`:**
  - **Kind:** reject / value
  - **Checks:** message 18; contracts
- **`t21a_air_identity_i64`, `_f64`, `_str`, `_vec`, `_struct_raw`, `_generic`, `_affine`:**
  - **Kind:** harness
  - **Checks:** Section 2.6 gate, `-O1` / `-O2`, x86-64 / AArch64
- **`t21a_o2_precheck_ok`, `t21a_o2_notc_ok`, `t21a_mt_object_ok`, `t21a_jit_ok`, `t21a_xao_unit_ok`, `t21a_fastexit_ok`:**
  - **Kind:** value / harness
  - **Checks:** every front end runs the stage; `xa-nte-assert-done` holds
- **`t21a_zero_alloc`, `t21a_unboxed_cc`, `t21a_struct_raw_layout`, `t21a_struct_raw_match_ok`:**
  - **Kind:** harness / value
  - **Checks:** no helper allocation; unboxed `f64`; raw layout; `match` on a raw struct with newtype fields
- **`t21a_shadow_helper_ok`, `t21a_with_guard_trap_notc`:**
  - **Kind:** value
  - **Checks:** a shadowed helper name is not rewritten; `(n-with-f u e)` guards `u`
- **`t21a_affine_ok`, `t21a_affine_fbip_label`, `t21a_affine_field_rej`, `t21a_bang_base_rej`, `t21a_borrow_ok`, `t21a_borrow_project_ok`, `t21a_borrow_project_escape_rej`, `t21a_borrow_base_rej`, `t21a_amp_unknown_rej`:**
  - **Kind:** value / harness / reject
  - **Checks:** Section 2.7
- **`t21a_traits_ok`, `t21a_dyn_ok`, `t21a_claim_rej`, `t21a_print_ok`, `t21a_nested_rej`, `t21a_erasure_assert`:**
  - **Kind:** value / reject / harness
  - **Checks:** Sections 2.6 and 2.8
- **`t21a_xif_two_unit_ok`, `t21a_xif_three_unit_affine_ok`, `t21a_xif_marker_rej`, `t21a_xif_decl_only_unit_ok`:**
  - **Kind:** value / reject
  - **Checks:** Section 7.1
- **`t21b_par_borrow_bang_ok`, `_amp_ok`, `_same_var_ok`, `_relend_ok`, `_strbuf_ok`, `_map_ok`, `_record_ok`, `_packed_ok`, `_newtype_buf_ok`:**
  - **Kind:** value
  - **Checks:** accepted shapes, each followed by an in-place update
- **`t21b_par_borrow_ret_rej`, `_consume_rej`, `_update_rej`, `_store_rej`, `_setq_local_rej`, `_setq_global_rej`, `_bang_binder_rej`, `_lambda_rej`, `_future_rej`, `_spawn_rej`, `_nested_rej`, `_pmap_rej`:**
  - **Kind:** reject
  - **Checks:** B1 to B3 and the unchanged capture messages
- **`t21b_par_borrow_fbip_after_ok`, `_gc64k_ok`, `_seq_sandbox_ok`, `_first_multicore_ok`, `_air_order`, `_dyn_nested_l1_ok`:**
  - **Kind:** value / harness
  - **Checks:** Section 3.4
- **`t21c_append_ok`, `t21c_push_ok`, `t21c_sub_ok`, `t21c_take_drop_tail_ok`, `t21c_empty_fresh_ok`:**
  - **Kind:** value
  - **Checks:** all six families, equal to `alien-eval` and `alien-air-eval`
- **`t21c_err_parity_kind`, `_family`, `_index`, `_convert`, `_bounds`, `_size`:**
  - **Kind:** value
  - **Checks:** Section 4.6 precedence in every mode
- **`t21c_gc_append_gc64k_ok`, `t21c_arena_append_ok`, `t21c_large_vec_append_ok`:**
  - **Kind:** value
  - **Checks:** GC safety, arenas, large-object results
- **`t21c_elem_nominal_rej`:**
  - **Kind:** reject
  - **Checks:** `(vec UserId M)` with `(vec OrderId N)`
- **`t21c_sig_plus_ok`, `t21c_unify_comm_ok`, `t21c_solve_ok`, `t21c_len_expr_make_ok`, `t21c_self_anchor_ok`, `t21c_rec_field_ok`, `t21c_tuple_count_ok`:**
  - **Kind:** value
  - **Checks:** Sections 4.1 to 4.5
- **`t21c_arg_permutation_*`, `t21c_union_trial_rollback_ok`, `t21c_funcall_ok`, `t21c_gradual_absorb_ok`:**
  - **Kind:** value
  - **Checks:** Section 4.4
- **`t21c_funcall_unresolved_widen_ok`, `t21c_apply_unresolved_widen_ok`, `t21c_localvar_call_ok`:**
  - **Kind:** value
  - **Checks:** unresolved lengths through `funcall`, `apply` and a local callable variable widen to unindexed (S3-M1)
- **`t21c_underdetermined_rej`, `t21c_negative_const_rej`, `t21c_nonlinear_rej`, `t21c_unanchored_rej`, `t21c_nullable_anchor_rej`, `t21c_nonint_rej`, `t21c_neg_solution_rej`, `t21c_budget_rej`, `t21c_op_rej`, `t21c_nested_field_rej`, `t21c_name_collision_ok` (a length parameter written as a bar-quoted symbol whose name begins `L:(`):**
  - **Kind:** reject / value
  - **Checks:** C1 to C9 and the encoding
- **`t21c_entry_guard_notc`, `t21c_ret_guard_tail`, `t21c_nonneg_guard_notc`, `t21c_overflow_guard_notc`:**
  - **Kind:** value
  - **Checks:** guards trap under `--no-typecheck`; huge lengths do not wrap
- **`t21c_bce_read`, `t21c_bce_write`, `t21c_bce_negative_offset`, `t21c_bce_nondominating`, `t21c_bce_escaped`, `t21c_bce_gradual`, `t21c_bce_nullable`, `t21c_bce_notc_o2`:**
  - **Kind:** harness
  - **Checks:** Section 4.7
- **`t21c_ro_alias_audit`, `t21c_shadow_ok`, `t21c_xif_two_unit_ok`:**
  - **Kind:** value
  - **Checks:** Section 4.6 and 4.8
- **`t21c_push_borrow_store_rej`, `t21c_push_owner_reuse_rej`:**
  - **Kind:** reject
  - **Checks:** the `vec-push` element is a storing position (S2-C1)
- **`t21c_ret_no_invent_unindexed`, `t21c_ret_no_invent_any`, `t21c_ret_widen_ok`:**
  - **Kind:** reject / value
  - **Checks:** an expected return never binds a length; unindexed and `any` arguments supply no anchor (S2-H4)
- **`t21c_xif_roundtrip_max_ok`, `t21c_canon_bound_rej`:**
  - **Kind:** value / reject
  - **Checks:** canonical bound and XIF round trip (S2-H3)
- **`t21c_rec_compound_field_rej`, `t21c_rec_field_anchor_ok`:**
  - **Kind:** reject / value
  - **Checks:** record field lengths stay atomic; a direct field may anchor (S2-H2)
- **`t21c_bce_changed_backedge`, `t21c_guard_parity_*`, `t21c_len_expr_shadow_ok`:**
  - **Kind:** harness / value
  - **Checks:** unchanged-SSA rule; compound guard parity with `alien-eval`; a shadowed `len` is not a length expression (S2-M9, S2-M12, S2-H5)
- **`t21a_struct_raw_with_ok`, `t21a_struct_raw_match_bind_ok`, `t21a_erase_idempotent`, `t21a_jit_xao_erase_ok`:**
  - **Kind:** value / harness
  - **Checks:** raw-struct updater and `match` binding wrapping; erasure runs once whatever the front end (N2-C1, N2-C2)
- **`t21b_par_borrow_acr_scan_ok`, `t21b_par_borrow_acr_pure_ok`:**
  - **Kind:** value / harness
  - **Checks:** `--acr` builds and runs the shapes the retired B4 scan rejected (Wave-T24); non-borrowing `par-let` alongside `!T`
- **`t21c_bce_wrapping_rej`, `t21c_ret_only_guard_trap`, `t21c_xif_roundtrip_9term_ok`, `t21a_xif_extforms_provenance_rej`, `t21a_xif_amp_trigger_ok`:**
  - **Kind:** harness / value / reject
  - **Checks:** Round-3 cases (S3-H1 to S3-H4)
- **`t21c_ret_only_guard_dual_trap`, `t21a_xif_phase2_newtype_ok`, `t21a_xif_phase2_newtype_rej`:**
  - **Kind:** harness / value / reject
  - **Checks:** Round-5 cases (S5-M1, S5-H1)
- **`t21c_ret_only_guard_cw_rewrap_trap`, `t21a_xif_sig_only_producer_ok`, `t21a_xif_sig_only_producer_rej`, `t21a_xif_two_producers_ab`, `t21a_xif_two_producers_ba`:**
  - **Kind:** harness / value / reject
  - **Checks:** Round-4 cases (S4-H1, S4-H2)

</details>

### 10.2 Tool Self-Tests and Gates

- `alien-eval`, `alien-air-eval`: every `eval`-mode case, `xa_eval_t21_tests.aln`, builtin parity.
- `alien-verify`: `xa_verify_t21_selftest.aln` (Sections 4.8, 5.1 to 5.5, Pillar A models); every fail-closed fixture
  fails, none passes vacuously; `--verify-native --no-typecheck` is refused.
- `alien-lean`: `xa_lean_selftest_t21.aln`; the Section 5.3 negatives generated live, each with its `decide` witness and
  positive twin; `make verify` on Lean 4.36.0, `0 sorry`, `0 sorryAx`.
- `alien-render`: Sections 3.5 and 8.2, all ten targets, `tsc --noEmit` for TypeScript.
- `alien-fmt` idempotence; `alien-opt` self-test; `alien-link` builds of Section 7.1.
- Stage-0 and compiler: Section 8.3 gates, `make templates-check`, Phase 0, `make check`, `-O1 == -O2 == GC64K`.

### 10.3 Compatibility and Performance Gates

- **Compat sweep** (`tools/scripts/t21-compat-sweep.aln`): every `.aln` under `lib/`, `examples/`, `tests/`, `bench/`
  on the base and the Wave-T21 compiler with identical flags; any newly failing file blocks. Expected zero.
- **XIF stability:** units without Wave-T21 features keep byte-identical XIF1 and XAO output.
- **Compile time:** Stage-2 self-compile time and instruction count within noise; synthetic newtype-heavy and
  length-heavy programs reported; quiet load windows only.
- **Runtime:** newtype programs against erased twins; borrowed `par-let` against copy-then-`par-let`; the
  `t21c_bce_read` loop against its unindexed form (checks, dispatches, time); builtins against hand-written loops.

## 11. Wave-T22 Porting Targets

Per the type-change follow-through rule, Wave-T22 ports the codebase in small verified diffs, one module family per
diff, with Before / After compile-time and runtime numbers. Porting rules (O-M10):

- **No collision with owned workstreams.** Cryptography (`lib/crypto*`, `lib/acr_tls*`) and the HTTP stack
  (`lib/acr_http*`, `lib/web/*`) are excluded. Every other target is announced to its owning workstream before the
  diff and lands on its own topic branch.
- **Signatures.** A port keeps every exported signature on base types (newtypes only in private `def-` helpers and
  internal structs) unless the same diff ports every caller in the repository, which the compat sweep confirms.
- **Order.** Newtypes, then borrows, then lengths, so each diff touches one feature and keeps `-O1 == -O2 == GC64K`.

- **`lib/acr_raft.aln`, `lib/acr_raft_store.aln`:**
  - **Today (annotations at `cba736c63`):** 27 `(term i64)`, 22 `(node-id i64)`, 11 `(idx i64)`, 5 `(last-index i64)`
  - **Port:** private `Term`, `NodeId`, `LogIndex` newtypes inside the modules; exported API unchanged
- **`lib/acr_h2.aln`, `lib/acr_quic.aln`, `lib/acr_grpc.aln`, `lib/http2.aln`:**
  - **Today (annotations at `cba736c63`):** 42, 34, 51 and 45 id parameters
  - **Port:** private `StreamId` / `ConnId` newtypes
- **`lib/db/store.aln` (`acr_shard` and `acr_dist_aql` were removed in the AlienDB Tier-1 pruning):**
  - **Today (annotations at `cba736c63`):** 38 id parameters
  - **Port:** private `PageId`, `TxnId`, `ShardId`; `(Id a)` where one helper serves several tables
- **`lib/mvc/model.aln`:**
  - **Today (annotations at `cba736c63`):** 70 id parameters
  - **Port:** `(newtype (RowId a) i64)` for internal helpers
- **`lib/os*.aln`:**
  - **Today (annotations at `cba736c63`):** 24 `(slot str)` capability-slot parameters
  - **Port:** private `CapSlot` newtypes
- **`lib/nlp_ipm.aln` (93 borrow annotations), `lib/nlp_qp.aln` (80), `lib/sdp_core.aln` (70), `lib/sdp_ipm.aln` (64), `lib/fdtd_acoustic.aln` (52), `lib/fdtd_maxwell2d.aln` (50):**
  - **Today (annotations at `cba736c63`):** independent read-only reductions run sequentially
  - **Port:** `par-let` over independent reductions reading shared vectors in place
- **`lib/robo_dyn.aln` (41 length-indexed annotations), `lib/robo_spatial.aln` (36), `lib/robo_ik.aln` (22):**
  - **Today (annotations at `cba736c63`):** stacking and splitting through unindexed copies
  - **Port:** `vec-append` / `vec-sub` with linear lengths
- **`lib/ml/*.aln` (5 `(f64-vec N)`, 5 `(f32-vec N)`):**
  - **Today (annotations at `cba736c63`):** cache concatenation through untyped vectors
  - **Port:** `vec-append` with `(+ T 1)`-style lengths; `par-let` reads of shared weights
- **`examples/macros_demo.aln`, `examples/traits_demo.aln`, `examples/traits_fs_demo.aln`, new `examples/newtype_demo.aln`, `examples/vec_len_demo.aln`:**
  - **Today (annotations at `cba736c63`):** `newtype` via `(import macros)`; unproved `dyn`
  - **Port:** newtype without import, newtype `impl` and `pack-dyn`, a linear-length section, a closed-world `dyn` section verified with `--verify`, wired into `make examples`
- **untyped `append` on vectors (Section 4.6):**
  - **Today (annotations at `cba736c63`):** returns its last argument
  - **Port:** a runtime type error, with `vec-append` as the replacement

## 12. Wave-T23 Performance Targets

1. **Zero cost at scale.** The AIR identity gate over every ported module, kept in `make check`.
2. **Raw layouts.** Allocation counts and time for structs that become raw through newtype erasure, Before / After.
3. **`par-let` small-task overhead.** Profile `rt_b_par_run` for 2 to 8 short branches reading a shared vector; report
   the crossover workload size against the sequential form.
4. **`--acr` borrows.** Done in Wave-T24: the `rt_acr_copy_capture` audit enabled borrowed reads under `--acr`
   through private capture copies; a zero-copy path for large read-only inputs remains open.
5. **Borrows for `pmap-vec` / `pfold`.** A static form for non-escaping inline worker lambdas.
6. **Bulk builtins.** SIMD or `rep movsb` copy paths and an in-place `vec-push` on a `!vec` with spare capacity,
   measured against hand-written loops and the comparison languages in `bench/`.
7. **BCE coverage.** Count checks and dispatches removed by guard-derived relations on x86-64 and AArch64; design the
   deferred inter-procedural `lins` relation if the counts justify it.
8. **Proof-tool time.** `alien-verify` / `alien-lean` time against `|Pack(T)|` and for linear obligations.
9. **Compile time.** Keep the new passes below noise for programs that do not use the features.

## 13. Documentation Updates

- **`docs/language-guide.md`:** The "Nominal `newtype` & Generic `do-with` Macros" section is split into "Nominal `newtype`" (compiler declaration, modules, zero cost, `<n>-p`, affine and borrowed newtypes, refined newtypes, observable changes) and "Generic `do-with` Macro"; its table-of-contents entry (`#nominal-newtype--generic-do-with-macros`) and every inbound link are updated in the same commit (S-L13). "Read-Only Borrows" gains `par-let`; "Length-Indexed Vectors" gains linear lengths and the builtins.
- **`docs/api-reference.md`:** `lib/macros.aln` table without `newtype` (15 exports); six builtin rows.
- **`docs/verification-and-security.md`:** Closed-world `dyn`, inline refinements, `let` / `lambda` predicates, newtype and length models, `--verify` refusing `--no-typecheck`, new negative jobs.
- **`docs/internals.md`:** 186 modules (166 core + 20 ACR), the four modules, the erasure stage, guard-derived length relations; the anonymous-refinement Known Issue removed; the vector `append` Known Issue added.
- **`docs/cli-and-tooling.md`:** Render views, `alien-fmt` layout, 15 Tier-1 macros, `stage0-smoke` scope.
- **`docs/air.md`:** The `par-let` runtime invariants I1 to I7 as a contract.
- **`docs/concurrency-guide.md`:** Borrowed reads in `par-let`, on stock and (since Wave-T24) `--acr`.
- **`docs/acr.md`:** `par-let` borrows on green actors through private capture copies (Wave-T24, S-L13).
- **`docs/designs/compiler/wave-t18-design.md`:** Status note: its Wave-T19 option of a closed-world `dyn` witness is specified here.
- **`README.md`, `AGENTS.md`, `docs/README.md`, `docs/language-intro.md`:** Module count; this document indexed in `docs/README.md`.

Every change runs `./tools/scripts/sync-doc-links.aln --check` and a prose em dash scan.

## 14. Non-Goals, Risks and Rejected Alternatives

**Non-goals:** opaque module exports; derived newtype behavior and implicit conversions; runtime nominal tests; length
parameters in newtype headers; mutable borrows and borrows shared with `future`, `spawn`, `pmap-vec`, `pfold` or lexically
nested `par-let`; nonlinear lengths; path-sensitive length entailment; the
inter-procedural `lins` relation; open-world `dyn`, impure `dyn` instances and `dyn` across precompiled interfaces in the
proof tools; upcasting between `dyn` types; recursive or higher-order refinement predicates; fixing vector `append`
(Wave-T22). Follow-up outside this wave (O2-L3): a quasiquoted pack form such as `` `(pack-dyn Get ,e) `` in a user
macro is mishandled today (a pre-existing bug, filed for the trait owners); Pillar D's pack-site walk runs on the
expanded bundle and is unaffected by how the form was produced.

**Risks and mitigations:**

- **A representation consumer sees a nominal code:** One shared erasure stage for every front end, a done flag, `xa-nte-assert-done` at the stage and at both exits of `xa-infer-types-mod-core`, and the AIR identity gate.
- **`-O2` reuses a stale table:** The `-O2` table is rebuilt from the erased module; the stale one is never passed on.
- **The struct carrier leaks struct semantics:** Distinct `nt:` codes; every field-type reader strips the marker (Section 2.2); `vecp`, equality and predicate cases.
- **Refined newtypes forged through `any`:** Message 18 in both checkers, implicit obligations in the proof tools, `t21_neg_nt_refine_forge_any`.
- **Affine newtypes lose FBIP:** Casts propagate uniqueness, erased affine calls keep `__xa_uniq` owners, `t21a_affine_fbip_label`.
- **`par-let` relies on runtime invariants:** I1 to I7 written as a contract, each pinned; `--acr` audited in Wave-T24 (A1 to A4).
- **A length relation hides a missing check:** Relations come only from executed guard success edges, stay inside H2L, and cross loop back edges only through induction obligations; negative fixtures for each way it could go wrong.
- **Length unification depends on order:** Per-call transactions solved to a fixed point and committed atomically; permutation tests and fuzz family `t21c`.
- **Builtins corrupt the heap:** Rooted operands, re-derived pointers, remembered slots for old-space results, GC64K and large-object tests.
- **Closed-world `dyn` misses a pack site:** Whole-input, lexically scoped walk over every body kind; closedness requires no precompiled importer or impl publisher; dedicated negatives.
- **Recursion through `dyn` breaks termination:** Call-graph edges to every packed impl method; `mutual` with measures or D8.
- **Predicate substitution captures a name:** Fresh names checked against the whole definition; `__xa_` binders rejected.
- **Headroom (`src/xa_comp_mac_module.aln` 72, `tools/xa_run_tests.aln` 0):** In-place, zero-line edits only.

**Rejected alternatives:**

- **Keep the macro.** It allocates per wrap, re-boxes `f64`, cannot run in modules and makes `vecp` true.
- **A transparent alias.** Zero cost but not nominal.
- **A runtime tag for newtypes.** All pointer tags are in use; tagging immediates means boxing.
- **`<n>-p` always `t`, always rejected, or conjoining the refinement.** Unsound under `any`, breaks the existing
  self-test, or makes exhaustive matches depend on `--check-contracts`.
- **A user macro expanding to an internal form.** Macro output may not emit `__xa_` symbols, and macros cannot run in
  module bodies before flattening.
- **Erasing at normalization.** The mono checker would lose every nominal error.
- **Erasing after the `-O2` transforms.** Every `-O2` consumer of type codes would have to understand nominal codes.
- **Threading `--acr` through `cflags` into the affine checker.** Slot 10 is set after preparation; a post-preparation
  check in each ACR front half is equivalent and smaller.
- **Copying, freezing or pinning borrowed values for `par-let`.** O(size) copies, FBIP degraded to copies after freezing,
  or collector changes the quiescence invariant makes unnecessary.
- **Entry-level AIR length facts (v1).** They can be attached where no guard ran (escaped helpers, elided guards,
  `--no-typecheck`) and AIR-L copies facts without renaming peer names.
- **Full Presburger arithmetic or an SMT solver in the checker.** Unnecessary for anchored linear lengths.
- **Typed library functions for the vector builtins.** One-way widening forbids serving indexed and unindexed callers
  with one signature.
- **C++ `std::span<const T>` and Swift `borrowing` views.** The C++ prelude targets `std::vector`; `borrowing` needs a
  newer Swift toolchain than the render checks assume.
- **Open-world `dyn` with an axiom.** Either vacuous or unsound.
- **Lean subtype fields for refined newtypes.** A constructor whose proof cannot be produced at extraction makes code
  unextractable; implicit obligations carry the same information.

## 15. Protected Files and Out-of-Scope Families

This wave edits none of the following (S-L13):

- `src/xa_air_opt_airh.aln`, `src/xa_air_opt_airl_a.aln`, `src/xa_air_opt_airl_b.aln`, `src/xa_air_opt_loop.aln`,
  `src/xa_air_opt_ipa.aln`, and the other AIR optimizer modules (`src/xa_air_opt*.aln`).
- `src/xa_air_lower_plan.aln`, `src/xa_air_lower_expr.aln`, `src/xa_air_lower.aln`, `src/xa_air_lower_h2l.aln`,
  `src/xa_air_lower_h2l_ops.aln` (all Pillar C bounds-check code is in `src/xa_air_lower_h2l_lin.aln` plus two arms in
  `src/xa_air_lower_h2l_flow.aln`), `src/xa_air_lower_mod.aln` except the three in-place edits of Section 9.3, and
  `src/xa_air_lower_dual.aln` except the one in-place edit of Section 9.3.
- Register allocation and both backend kits (`src/xa_air_ra*.aln`, `src/xa_be_x64*.aln`, `src/xa_be_a64*.aln`,
  `src/xa_be_wasm*.aln`) and the object writers (`src/xa_obj_*.aln`, `src/xa_ir_asm*.aln`, `src/xa_dwarf*.aln`).
- Runtime modules other than `src/xa_air_rt_w1_data_poly.aln` and `src/xa_air_rt_link.aln`; in particular
  `src/xa_air_rt_w2_par*.aln` and `src/xa_air_rt_w1_sys*.aln` (the `par-let` and FBIP runtime are relied on, not changed).
- The ACR runtime (`src/xa_acr_*.aln`) except the one-line B4 checks in `src/xa_acr_pass.aln`,
  `src/xa_acr_compile.aln` and `src/xa_acr_driver.aln`.
- Generated files (`src/xa_compiler_all.aln`, the template shards, `docs/rendered/**`), which are regenerated only.
- `lib/crypto*`, `lib/acr_tls*`, `lib/acr_http*`, `lib/web/*` (Section 11).
- `tools/size_ratchet.sexp`.

## 16. Review Findings Map

Round 1: three independent reviewers, labelled N, S and O; every finding is settled in v2.

<details>
<summary>Round-1 findings and where v2 settles them (click to expand)</summary>

- **N-C1:**
  - **Severity:** CRITICAL
  - **Settled in:** 2.6 (erasure stage shared by `xa-air-prep-cmod-tail` and `xa-air-prep-cmod-mt-stash`, rebuilt `-O2` table, `--no-typecheck`, `xa-o2-pre-check-call` arm, fast-exit guard, assertion); 6; 9.3
- **N-C2:**
  - **Severity:** CRITICAL
  - **Settled in:** 2.4 (hooks in `xa-gtyp-apcv-user`, `xa-typ-chk-call`, `xa-typ-chk-loop`, `xa-gtyp-eval`, `xa-gtyp-apcv-fast-bi`, `xa-gtyp-apcv-bi-slow`; `__xa_ntu` intercepted first); 2.5 rule 4 (five `xa-mty` arms); 9.3
- **N-C3:**
  - **Severity:** CRITICAL
  - **Settled in:** 2.6 (collection between headers and bodies, cycles, `rk` classes, raw-struct casts in makers, accessors and `match`)
- **N-C4:**
  - **Severity:** CRITICAL
  - **Settled in:** 2.7 (cast uniqueness, `xa-bor-base`, `&<ident>`, borrow-projecting accessors); 2.6 (FBIP-preserving affine calls)
- **N-C5:**
  - **Severity:** CRITICAL
  - **Settled in:** 2.2 item 3 (every field-type reader and pass-through list); 2.6 (`st0` erasure, pre-erasure copy for deferred checks); 9.3
- **N-C6:**
  - **Severity:** CRITICAL
  - **Settled in:** 3.3 (B3 in `xa-uq-eval-setq`, globals included); 3.4 (B4 from every ACR front half, retired in Wave-T24)
- **N-H1:**
  - **Severity:** HIGH
  - **Settled in:** 2.7 (rewrite after collection, imports included, full nominal raw type)
- **N-H2:**
  - **Severity:** HIGH
  - **Settled in:** 3.2 rule 6; 3.4 (`t21b_par_borrow_dyn_nested_l1_ok`)
- **N-H3:**
  - **Severity:** HIGH
  - **Settled in:** 2.3, 2.5 rule 4 (base representation test only)
- **N-H4:**
  - **Severity:** HIGH
  - **Settled in:** 3.5, 8.2 (derives, slice concat, `&HashMap<Val, Val>`, Python spreads, family-preserving TypeScript, `tsc --noEmit`, Go `u.Val`)
- **N-M1:**
  - **Severity:** MEDIUM
  - **Settled in:** 2.6 (shadow tracking; both operands of `-with-` guarded)
- **N-M2:**
  - **Severity:** MEDIUM
  - **Settled in:** 2.1, message 17
- **N-M3:**
  - **Severity:** MEDIUM
  - **Settled in:** 2.4 (`xa-typ-eval-call` arms)
- **N-M4:**
  - **Severity:** MEDIUM
  - **Settled in:** 1.4, 3.4 (`rt_acr_copy_capture`, fail-closed in Wave-T21, audited and enabled in Wave-T24)
- **N-L1:**
  - **Severity:** LOW
  - **Settled in:** 8.1, 9.1 (and the other wide tables) in `<details>`
- **S-C1:**
  - **Severity:** CRITICAL
  - **Settled in:** 4.7 (guard-success-edge relations only, H2L-local, loop induction obligations, negative fixtures); 9.3 (AIR fact edits dropped)
- **S-H2:**
  - **Severity:** HIGH
  - **Settled in:** 4.5 (kinds and presence, then anchors, then relations; guaranteed-present anchors; self-anchors with `k >= 1`, divisibility and quotient; record paths; internal ops); C3, C9
- **S-H3:**
  - **Severity:** HIGH
  - **Settled in:** 4.1 (`#L:` encoding, user-facing printing), 4.2 (separate budgets, reject versus widen, generic arithmetic)
- **S-H4:**
  - **Severity:** HIGH
  - **Settled in:** 4.4 (per-call and per-trial transactions, fixed point, rollback, identity freshening, `funcall` / `apply`, gradual absorption, permutation tests)
- **S-H5:**
  - **Severity:** HIGH
  - **Settled in:** 4.6 (`xa-builtin-info-v`, table split, both checkers, `alien-eval`, `alien-air-eval`, layout, conversion, precedence, fresh results, GC safety, single evaluation, shadowing, templates)
- **S-H6:**
  - **Severity:** HIGH
  - **Settled in:** 4.6 (nominal element unification), 4.8 (definedness obligations, C10, intended-obligation negatives)
- **S-H7:**
  - **Severity:** HIGH
  - **Settled in:** 7.1 (declaration-only discovery, scanner, no `.xme`, cache keys)
- **S-H8:**
  - **Severity:** HIGH
  - **Settled in:** 7.1 (per-producer marker on `S` and `M` records, seven-element record, visibility, owner, duplicate policy); 2.3
- **S-M9:**
  - **Severity:** MEDIUM
  - **Settled in:** 4.7 (honest read-only fixture, separate write and tail-return fixtures, `lins` deferred)
- **S-M10:**
  - **Severity:** MEDIUM
  - **Settled in:** 7.1 (seeding and wrapper reconstruction before `xa-xif-apply-sig-if`, three-unit test)
- **S-M11:**
  - **Severity:** MEDIUM
  - **Settled in:** 9.2 (`mh-eval-shards`), 8.3 (narrowed annotation promise, `->>` mirrors, reject fixture, cold fixed point, `compiler-fast`)
- **S-M12:**
  - **Severity:** MEDIUM
  - **Settled in:** 4.6 (cross-mode parity), 8.2 (family-preserving helpers with matching errors)
- **S-L13:**
  - **Severity:** LOW
  - **Settled in:** 0 (escaped table pipes), 13 (`docs/acr.md`, macro heading anchors), 9.1 and 9.3 (`xa_comp_borrow.aln` 647), 15
- **O-C1:**
  - **Severity:** CRITICAL
  - **Settled in:** 2.4 (message 18), 2.9 and 8.1 (implicit obligations), 5.3 (`t21_neg_nt_refine_forge_any`)
- **O-H1:**
  - **Severity:** HIGH
  - **Settled in:** 5.1 step 1, 5.2 D6 and D7, Section 0 D2
- **O-H2:**
  - **Severity:** HIGH
  - **Settled in:** 5.1 step 4, D2
- **O-H3:**
  - **Severity:** HIGH
  - **Settled in:** 5.1 step 8 (call-graph edges, `mutual`, D8), D5 widened to `fn` and `any`
- **O-H4:**
  - **Severity:** HIGH
  - **Settled in:** 5.1 step 2 (lexical scoping, every body kind), 5.3 item 4
- **O-M1:**
  - **Severity:** MEDIUM
  - **Settled in:** 5.1 step 7 (one tag and receiver per `dyn` value), 5.3 item 5
- **O-M2:**
  - **Severity:** MEDIUM
  - **Settled in:** 5.1 step 5
- **O-M3:**
  - **Severity:** MEDIUM
  - **Settled in:** 5.3 (live generation, `decide` witnesses, positive twins)
- **O-M4:**
  - **Severity:** MEDIUM
  - **Settled in:** 5.4 (scope: binder, parameters, `result`, renamed locals)
- **O-M5:**
  - **Severity:** MEDIUM
  - **Settled in:** 2.7 (borrow-projecting accessors)
- **O-M6:**
  - **Severity:** MEDIUM
  - **Settled in:** 4.6 (nominal element unification), `t21c_elem_nominal_rej`
- **O-M7:**
  - **Severity:** MEDIUM
  - **Settled in:** 5.1 step 7 (`AVal` encoding mirroring the runtime layout)
- **O-M8:**
  - **Severity:** MEDIUM
  - **Settled in:** 5 (introduction), 10.2
- **O-M9:**
  - **Severity:** MEDIUM
  - **Settled in:** 2.9, 8.1 (obligations instead of subtype fields)
- **O-M10:**
  - **Severity:** MEDIUM
  - **Settled in:** 11 (non-colliding targets, signature rule)
- **O-L1:**
  - **Severity:** LOW
  - **Settled in:** 5.2 (one closedness rule), Section 0 D2
- **O-L2:**
  - **Severity:** LOW
  - **Settled in:** 5.1 step 7 (module-qualified z-encoded constructors, topological order)
- **O-L3:**
  - **Severity:** LOW
  - **Settled in:** 5.5 item 2
- **O-L4:**
  - **Severity:** LOW
  - **Settled in:** 5.5 item 3
- **O-L5:**
  - **Severity:** LOW
  - **Settled in:** 5.1 steps 7 and 8, D9
- **O-L6:**
  - **Severity:** LOW
  - **Settled in:** 5.1 step 6
- **O-L7:**
  - **Severity:** LOW
  - **Settled in:** 2.2 item 1, 5 (introduction)
- **O-L8:**
  - **Severity:** LOW
  - **Settled in:** 5.1 step 10

</details>

Round 2: reviewer O approved v2 with three low-severity notes; reviewers N and S raised the findings below, each settled
in v3.

<details>
<summary>Round-2 findings and where v3 settles them (click to expand)</summary>

- **N2-C1:**
  - **Severity:** CRITICAL
  - **Settled in:** 2.6 (erasure owned by `xa-infer-types-mod-core`: idempotent call guarded by ` ?nt_erased`, on the guarded fast exit too, assertion at every exit; covers JIT and XAO); 6 step 11
- **N2-C2:**
  - **Severity:** CRITICAL
  - **Settled in:** 2.6 (raw constructors take nominal arguments directly; reads wrapped in accessors and in copied fields of `-with-`; `match` binding site is `xa-mac-pb-compound-sym`); 9.3
- **N2-H3:**
  - **Severity:** HIGH
  - **Settled in:** 3.3, 3.4 (pure `xa-borp-acr-scan` over the prepared module with the fast-skip; no uniqueness-table mutation; no change to `xa-check-unique-mod` or `xa-uq-check-funs-par`); 6 step 12
- **N2-L1:**
  - **Severity:** LOW
  - **Settled in:** 3.5 (Rust `(&record ...)` view is `&HashMap<Val, Val>`)
- **S2-C1:**
  - **Severity:** CRITICAL
  - **Settled in:** 4.6 (only vector operands borrowed; the `vec-push` element is a storing position); 10.1 (borrowed-escape and owner-reuse rejections); Section 0 C4
- **S2-H2:**
  - **Severity:** HIGH
  - **Settled in:** 4.5 (`xa-vlin-wrap-param-guards` as the one whole-signature hook at both call sites, line-neutral in `src/xa_air_lower_mod.aln`; record field lengths stay atomic, `src/xa_comp_rec.aln` unchanged); 9.3; 15
- **S2-H3:**
  - **Severity:** HIGH
  - **Settled in:** 4.1 (canonical constants and coefficients bounded by the surface bound at declarations, so printed text always re-parses; round-trip and rejection tests), 4.2
- **S2-H4:**
  - **Severity:** HIGH
  - **Settled in:** 4.4 (unindexed and `any` arguments supply no anchor; expected return types never bind; widening instead); 9.3 (tuple arms of `xa-gtyp-unify-vn`, `xa-gtyp-arg-pairs-fit`, `xa-gtyp-eval-apply-like`); Section 0 C3
- **S2-H5:**
  - **Severity:** HIGH
  - **Settled in:** 4.6 (resolved builtin identity before reading length expressions; `alien-air-eval` direct and first-class wiring); 9.4
- **S2-H6:**
  - **Severity:** HIGH
  - **Settled in:** 4.8 (result-size and element-conversion obligations before each length law; intended-obligation negatives)
- **S2-H7:**
  - **Severity:** HIGH
  - **Settled in:** 7.1 Discovery (`xa-xao-iface-core` desugar before its no-macro branch, `xa-nt-collect-all`, metadata pick; `.xme` restore path and cache key)
- **S2-H8:**
  - **Severity:** HIGH
  - **Settled in:** 7.1 (per-producer marker check inside `xal-xif-meta-items` and per signature producer, before flattening; compiler import groups in `xa-xao-chk-ifitems`; seven-element validation; payload comparison in the duplicate walker)
- **S2-M9:**
  - **Severity:** MEDIUM
  - **Settled in:** 4.7 (`vec-ref` fixture; compound arm first; unchanged dominating SSA values only, changed-back-edge negative; `src/xa_air_lower_h2l.aln` and `src/xa_air_lower_h2l_ops.aln` untouched); 15
- **S2-M10:**
  - **Severity:** MEDIUM
  - **Settled in:** 7.1 (ownership reconstruction before `xa-xif-pre-mark-gen`, slot extraction and `&` trigger discovery; caller and callee masks asserted in the three-unit test, including a bare affine `Buf`)
- **S2-M11:**
  - **Severity:** MEDIUM
  - **Settled in:** 8.3 (every `->>` and reserved-name mirror by file; separate negative `stage0-smoke` invocations asserting exit status and text; clean and warm `compiler-fast`)
- **S2-M12:**
  - **Severity:** MEDIUM
  - **Settled in:** 4.6 (separate runtime-error and static-rejection tests; compound guard parity with `alien-eval`), 8.2 (checked family-preserving helpers or the unsupported diagnostic)
- **O2-L1:**
  - **Severity:** LOW
  - **Settled in:** 5.1 step 3 (a site with no instance fails closed, D2)
- **O2-L2:**
  - **Severity:** LOW
  - **Settled in:** 2.9 (models synthesized from the expanded carrier and its refinement)
- **O2-L3:**
  - **Severity:** LOW
  - **Settled in:** 14 (the quasiquoted `pack-dyn` bug filed as a follow-up)

</details>

Round 3: reviewers N and O approved v3; reviewer S raised the Pillar C and XIF findings below, each settled in v4
without changing the approved Pillar A, B and D design.

<details>
<summary>Round-3 findings and where v4 settles them (click to expand)</summary>

- **S3-H1:**
  - **Severity:** HIGH
  - **Settled in:** 4.7 (relations only from exact `h.add` / `h.sub` / `h.mul`, `rt_b_add` / `rt_b_sub` / `rt_b_mul` and `h.num.eq`; wrapping `h.fx.*` never accepted; `t21c_bce_wrapping_rej`)
- **S3-H2:**
  - **Severity:** HIGH
  - **Settled in:** 4.5 (`xa-vlin-wrap-param-guards` takes the return type from `xa-air-l-cmod-build-def` and `xa-air-l-cw-rewrap-body`; Wave-T12 shared-length guards kept in mixed signatures; return-only non-negativity guards at entry; `t21c_ret_only_guard_trap`); 9.3
- **S3-H3:**
  - **Severity:** HIGH
  - **Settled in:** 4.1 (deterministic right-associated chunking of more than eight terms within the parse budget; `t21c_xif_roundtrip_9term_ok`)
- **S3-H4:**
  - **Severity:** HIGH
  - **Settled in:** 7.1 (`xal-iface-hdr-atom` prefilter and `&` trigger lookup; producer validation at selection in `xal-xif-add-sig` for both `xal-xif-scan-cands` and `xal-xif-add-sig-names`; `xif-unit` boundaries validated group by group in `xa-xao-unpack-extforms` / `xa-xao-chk-ifitems`); 9.3, 9.4
- **S3-M1:**
  - **Severity:** MEDIUM
  - **Settled in:** 4.4 (finalization in `xa-gtyp-call-fn-type` and `xa-gtyp-eval-apply-like`; `funcall`, `apply` and local-callable tests); 9.3
- **S3-M2:**
  - **Severity:** MEDIUM
  - **Settled in:** 4.8 (exact signed 64-bit range `[-2^63, 2^63 - 1]` for `i64-vec` elements); 8.3 (warm `compiler-fast` deletes the binary and touches one module while keeping the XAO cache)

</details>

Round 4: reviewer S confirmed three of the six Round-3 items and raised the three mechanical findings below, each
settled in v5.

<details>
<summary>Round-4 findings and where v5 settles them (click to expand)</summary>

- **S4-H1:**
  - **Severity:** HIGH
  - **Settled in:** 4.5 (`sgi` gains `rtype` as a fifth slot in place; the rewrap passes `(nth 4 sgi)`; `t21c_ret_only_guard_trap` covers the initial lowering under `--no-typecheck`, and the typed `-O2` `t21c_ret_only_guard_cw_rewrap_trap` proves the rewrap happened and still traps before the body); 9.3; 15
- **S4-H2:**
  - **Severity:** HIGH
  - **Settled in:** 7.1 (`xal-xif-text-of` groups metadata and signatures per producer behind its own `xif-unit` boundary; signature-only producer and two-producer tests in both orders); 9.4
- **S4-M1:**
  - **Severity:** MEDIUM
  - **Settled in:** 8.3 (content-hash-aware warm gates: an unchanged relink with zero recompiles, and a body-only edit in a scratch checkout with exactly one recompile)

</details>

Round 5: reviewer S raised the two remaining sites below, each settled in v6.

<details>
<summary>Round-5 findings and where v6 settles them (click to expand)</summary>

- **S5-H1:**
  - **Severity:** HIGH
  - **Settled in:** 7.1 (`xal-xif-meta-text-for` uses the producer-group serializer for phase-2 refinement imports; ADT tag pins stay outside the groups; `xa-xao-iface-with` and its `.xme` variant check groups; phase-2 tests with and without `.xme`); 9.3, 9.4
- **S5-M1:**
  - **Severity:** MEDIUM
  - **Settled in:** 4.5 (`xa-air-l-dual-wrapper` keeps `(nth 4 sgi)` in place; public dual-entry test `t21c_ret_only_guard_dual_trap`); 9.3 (`src/xa_air_lower_dual.aln`, 661 LOC, line-neutral); 15

</details>
