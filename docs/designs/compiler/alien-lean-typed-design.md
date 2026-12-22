# Typed `alien-lean` Extraction, Well-Founded Loop Lowering, and Shared Proof Library

Status: approved (unanimous 3-LLM design review: gemini-4-neon, claude-opus-5-5, gpt-6.2-sol; 0C/0H/0M/0L).

[Docs Index](../../README.md) | [Designs Index](../README.md) | [Verification & Security](../../verification-and-security.md) | [CLI & Tooling](../../cli-and-tooling.md) | [Typed Alien-S Lean Design](alien-s-freestanding-lean-design.md) | [Wave T21 Design](wave-t21-design.md)

## 1. Problem & Motivation

Today, `alien-lean` (`tools/lean/*.aln`, `45,478` physical lines across `36` shards at commit `c249ae5756`) translates ordinary pure Alien programs into dynamically-typed `AVal` definitions with explicit `(fuel : Nat)` recursion threading and runtime guards (`aGuard`, `aGuardTy`, `aRet61`), paired with partial `_typed` companions over unbounded `Int` and `List Int`. Across our three representative verified baseline suites under `bench/verify/` at `c249ae5756` (`F32MathProof.lean` `1,037` LOC, `ZstdFseHuffProof.lean` `1,779` LOC, and `AlienDbExtractedProof.lean` `1,643` LOC, totaling `4,459` LOC with `616` `AVal.` occurrences and `261` wrapping-helper occurrences), proving properties over `AVal`, `List Int` packed-vector wrappers, and fuel-indexed recursion introduces heavy boilerplate.

A mechanical audit of `tools/lean/` and `bench/verify/` at commit `c249ae5756` identifies five root causes:

- **1. Missing native Lean 4 storage types for packed vectors and refined narrow scalars:**
  - Packed unboxed vectors (`u8-vec`, `i32-vec`, `i64-vec`) emit `List Int` in legacy `_typed`, forcing proofs to carry `BytesInRange` predicates and manual `aU8Wrap` / `aI32Wrap` elimination lemmas instead of using native Lean `Array UInt8`, `Array Int32`, and `Array Int64`.
  - Refined narrow scalar contracts (such as `(type U32 (i64 x (and (>= x 0) (< x 4294967296))))`) and `u64*` subexpressions currently erase to unbounded `Int` rather than native Lean `UInt8`, `Int32`, `UInt32`, `UInt64`, and `Int64`.
- **2. Missing typed lowering for core stdlib, wire, LUT, and bitmath primitives:**
  - All `25` native `u64*` ALU builtins (`aU64*` in `tools/lean/xa_lean_prelude_bytes.aln`), `i64-popcnt`/`i64-ctz`/`i64-clz`, `(fixnump e)`, packed byte-word loads/stores (`u8-vec-u16-at`, `u8-vec-u32-at`, `u8-vec-u56-at`, `u8-vec-set-u16`, `u8-vec-set-u32`, `u8-vec-set-u56`, `u8-vec-set-u64`, `u8-vec-copy`, `u8-vec-fill`), and constant literal lookup-table vectors `#(k0 k1 ...)` have zero `_typed` emission.
  - Consequence at `c249ae5756`: only `1/12` roots in `bench/verify/f32_math/F32MathExtracted.lean` and `11/23` roots in `bench/verify/zstd/ZstdFseExtracted.lean` emit `_typed` companions; the rest force proofs directly over `AVal`.
- **3. Opaque `(fuel : Nat)` threading on bounded and monotone loops without explicit `(decreases ...)`:**
  - `xal-try-emit-typed-defun-c` (`tools/lean/xa_lean_contracts.aln`) emits fuel-free `_typed` recursion only when a function carries an explicit `(decreases ...)` clause or structural ADT parameter; otherwise it drops back to `(fuel : Nat)` (`681` literal `(fuel : Nat)` binders across `68` `.lean` files under `bench/verify/` at `c249ae5756`).
- **4. Missing compositional `AVal` semantic bridge theorems:**
  - Proofs over `_typed` companions must hand-write unboxing, guard-elimination, and fuel-bridge boilerplate (`100` to `400` LOC per suite) to connect native definitions back to `AVal` semantics.
- **5. Duplicated proof-helper lemmas and lack of a shared `alien_simp` tactic pack:**
  - Across `bench/verify/**/*.lean`, proofs repeatedly re-define local helpers for `aFxWrap` elimination, `u8`/`i32`/`i64` vector length/read/write frame properties, `dite` peeling (`dite_peel` / `dite_false_true`), `i32`/`u32` bit conversions, and `u64`/`popcnt`/`ctz` bounds instead of importing a shared, audited Lean lemma library and static tactic pack.

## 2. Goals, Non-Goals & Resource Guardrails

### Goals

- **G1 (`alien-lean --typed`):** Add an opt-in additive native typed extraction mode for `--strict-types` pure Alien programs emitting a clean `namespace AlienNative` sub-module inside module `M` using native Lean 4 types (`_root_.Int64`, `_root_.Int`, `_root_.Bool`, `_root_.UInt64`, `_root_.Array _root_.UInt8`, `_root_.Array _root_.Int32`, `_root_.Array _root_.Int64`, boxed `_root_.Array`, `_root_.List`, Lean products for tuples/pairs, injective `_root_.Option`, native Lean `structure` and `inductive`, plus `_root_.UInt8`/`_root_.Int32`/`_root_.UInt32`/`_root_.UInt64` on `u64*` subtrees and statically contracted narrow parameters) alongside completely unchanged `AVal` and legacy `_typed` declarations in `M`, paired with compositional, kernel-checked `AVal` bridge theorems.
- **G2 (Fuel-Free Bounded/Monotone Loop Extraction):** Automatically recognize bounded and monotone pure Alien tail-recursive loops (countup, countdown including `fx-`, range/array folds, half-open and inclusive exact-midpoint interval narrowing, bitwise clear-LSB/constant-logical-shift/constant-division shrinking, and structural list recursion) and lower them in `M.AlienNative` to `Nat.fold`, `Array.foldl`, or kernel-checked well-founded recursion (`termination_by ... decreasing_by ...`) with compositional fuel-equivalence bridges across closed leaf loops and acyclic non-recursive forwarding chains.
- **G3 (Shared Proof Library & Static `alien_simp` Tactic Pack):** Provide two clean, zero-`sorry`, `Init`-only Lean `4.36.0` modules under `bench/verify/`:
  - `bench/verify/AlienTypedPrelude.lean` (100% macro-free, imports `AlienPrelude`, holds all native runtime helpers, injective `AVal` embeddings, primitive bridge theorems, and six shared lemma families; zero global `@[simp]` on existing `AlienPrelude` constants).
  - `bench/verify/AlienSimp.lean` (proof-only, ~35 lines, imports `AlienTypedPrelude`, holds only the four static tactic macros `alien_simp`, `alien_simp_all`, `alien_omega`, `alien_bounds`, governed by a narrow canonical-path policy in `bench/verify/run_verify.aln`).
- **G4 (100% Backward Compatibility & Zero Blast Radius):** `bench/verify/AlienPrelude.lean` and default `alien-lean` output (without `--typed`) remain 100% unchanged and byte-for-byte identical. Zero existing `bench/verify/` proof files (`325` `.lean` files under `bench/verify/` at `c249ae5756`, `315` excluding `_neg_` fixtures), inlined-prelude files, or contract pins are broken or weakened, verified by running full `make verify VERIFY_JOBS=16`.
- **G5 (Empirical Proof-LOC Reduction Benchmark with Independent Kernel-Checked Baseline Statement Parity):** Pilot `--typed` + `AlienTypedPrelude` + `AlienSimp` on three production OSS verified suites (`lib/f32_math.aln`, `lib/zstd_huff.aln`/`lib/zstd_fse.aln`, and `lib/db/*.aln`) under `bench/verify/typed_pilot/`, reusing the exact production extraction drivers from `bench/verify/run_verify.aln`, freezing the exact baseline public theorem obligation set and verifying every compiled pilot theorem by Lean kernel elaboration in a clean, variable-free scope against independently bound baseline model helpers (allowing pure-ASCII operator spellings in pilot `.lean` files while preserving 100% identical elaborated theorem types), and measuring before-vs-after LOC (separating native-bridged, mixed, legacy-only, abstract-model, amortized shared, and generated LOC) and matched Lean `4.36.0` CLI wall time, targeting `>= 3.0x` proof-LOC reduction on extraction-dependent proof obligations.

### Non-Goals

- **NG1 (Zero `src/` Compiler Changes):** All changes live in `tools/lean/`, `tools/xa_lean.aln`, `tools/xa_run_tests.aln`, `bench/verify/`, `tests/lean_typed/`, `Makefile`, `docs/cli-and-tooling.md`, and `docs/verification-and-security.md`. No changes to `src/` compiler, typechecker, or runtime are required.
- **NG2 (No Mathlib or Non-Pinned Lean Versions):** Everything stays 100% Lean `Init`-only against the repository's pinned Lean `4.36.0` (`check-lean-pins.aln:14`).
- **NG3 (No Unsound Guard Erasure or Detached Verification):** `--typed` never asserts that arbitrary untyped values satisfy runtime guards or range checks, never weakens pre-emission vector-law checks, never widens a partial operation into a total bridge without explicit hypotheses, and explicitly marks any unbridged `AlienNative.<fn>` definition as non-authoritative until bridged to `AVal`.
- **NG4 (No Mutation of Frozen Baseline Proofs/Contracts):** Existing baseline suites (`F32MathProof.lean`, `ZstdFseHuffProof.lean`, `AlienDbExtractedProof.lean`) and their contract files remain untouched and green.

### Mechanical Resource & Policy Guardrails

- **Pure `.aln` + `.lean` only:** Zero net growth on `size.tools_non_aln.loc` (`18,780`, `+0`) and `size.tests_non_aln.loc` (`+0`).
- **`size.tools.loc` hard ceiling (`520,009`, zero budget raises):**
  - Exact live measurement at `c249ae5756` (using `tools/scripts/perf_guard/bloat.aln` pruning rules): `518,077` LOC (`499,297` `.aln` + `18,780` non-`.aln`), leaving `1,932` LOC headroom.
  - Because `AlienTypedPrelude.lean` and `AlienSimp.lean` live as pure `.lean` modules under `bench/verify/` (`0` LOC in `tools/`), the entire `tools/` delta is strictly bounded to `<= 1,380` net LOC:
    - `tools/lean/xa_lean_typed_native.aln` (new shard): `<= 780` LOC (reuses existing `xa_lean_typed.aln` / `xa_lean_values.aln` helpers). **Scope-cut rule if Lane B nears `780` LOC:** defer optional refinement-contract parameter narrowing (`U8`/`I32`/`U32`/`U64` refinement aliases) first while keeping packed `Array UInt8`/`Int32`/`Int64`, boxed `Array`/LUTs, `Int64`/`Int`/`UInt64`/`Bool`/`f64`, structs/ADTs, all 25 `u64*` ops, `popcnt`/`ctz`/`clz`, and compositional bridges intact.
    - `tools/lean/xa_lean_loop_wf.aln` (new shard): `<= 420` LOC (reuses existing SCC / fuel-closure maps in `xa_lean_pipeline.aln`).
    - Thin hooks + order-preserving min-heap topo-sort in existing `tools/` files (`<= 180` LOC total): `tools/xa_lean.aln` (`<= 30`), `tools/lean/xa_lean_prelude.aln` (`<= 45` for source-index-keyed binary min-heap Kahn worklist replacing `xal-topo-sort-loop`), `tools/lean/xa_lean_pipeline.aln` (`<= 35`, stays well below `3,000` cap from `2,764`), `tools/lean/xa_lean_contracts.aln` (`<= 35`), `tools/lean/xa_lean_traits.aln` (`<= 20`), `tools/xa_run_tests.aln` (`<= 15`).
  - Projected `size.tools.loc <= 519,457` vs `520,009` ceiling (`>= 552` LOC spare margin). Every new `.aln` file is `<= 800` LOC (cap `3,000`) and every function `<= 150` LOC.
- **Deterministic order-preserving complexity:** Replace `xal-topo-sort-loop` (`tools/lean/xa_lean_prelude.aln:903-936`) with a two-stage order-preserving sorter: first check in a single `O(V + E)` pass whether source order is already topologically valid (every in-subset callee precedes its caller) and return it unchanged with zero `log V` overhead on already-ordered or independent inputs; only when a backward edge exists, run a source-index-keyed binary min-heap Kahn worklist (`O((V + E) log V)`) that deduplicates in-subset edges, ignores edges outside the subset, selects the smallest source index among ready nodes at every step, and when the heap empties early on a cycle (since `xa_lean_pipeline.aln:621-622` strips only self-edges, leaving plain mutual cycles in the subset), appends all remaining unemitted nodes in ascending source order to match legacy `xa_lean_prelude.aln:921-923` 100% byte-for-byte. Pinned by both a `use_dep, dep, independent` (`dep, use_dep, independent`) byte-golden test and a mutual-pair cycle golden test, and verified differentially across every registered extraction in `make check-lean-extraction`, alongside indexed map lookups for root resolution (`xal-roots-resolve-all`) and `O(N)` new `--typed` / loop-WF passes.
- **Strict public OSS hygiene:** Pure ASCII only (zero non-ASCII bytes), zero em/en dashes, zero Markdown/HTML tables, zero private/internal references.

## 3. CLI Contract, Additive `namespace AlienNative` Coexistence & Acceptance Path

### 3.1 CLI Surface (`alien-lean --typed`)

- Add `--typed` to `xal-parse-args-loop` and `xal-print-help` in `tools/xa_lean.aln`.
- Supported flags in ordinary `--typed` mode (matching `xal-check-no-alien-s-flags` without adding Alien-S-only flags): `--file`, `--out`, `--module`, `--roots`, `--import-prelude`, `--stats`.
- Fail-closed rejections (exit code `1`, explicit stderr diagnostic):
  - `--typed` without `--import-prelude` (`--typed` emits `import AlienPrelude` and `import AlienTypedPrelude` so shared lemmas and runtime helpers live in `bench/verify/` rather than duplicating hundreds of lines into `tools/lean/` string literals).
  - `--typed` combined with `--alien-s`, `--emit-prelude`, `--aval-partial-vecs`, `--check`, or `--verify-lean` (consistent with `xal-check-no-alien-s-flags`).
- **Pre-emission vector-law preservation:** `--typed` retains the exact fail-closed pre-emission vector-bounds law checker of ordinary `alien-lean` (`tools/lean/xa_lean_pipeline.aln:498-510`); functions with unguarded indexed packed-vector reads that fail ordinary extraction remain rejected fail-closed rather than silently loosening vector-law checks.
- Default mode (without `--typed`) is 100% unchanged.

### 3.2 Additive `namespace AlienNative` Coexistence, Whole-Closure Eligibility & Declaration Hygiene

Under `--typed --import-prelude`, for an extracted module `M`:

- **Header:** Emits `import AlienPrelude`, `import AlienTypedPrelude`, `namespace M`, `open AlienPrelude`, `variable [AValModel]`, plus an explicit status comment: `-- Status: generated by alien-lean --typed (unchecked until verified by lean 4.36.0 and run_verify.aln --verify-acr-file)`. Extracted modules NEVER import `AlienSimp` and remain 100% macro-free.
- **Zero legacy breakage via additive `namespace AlienNative`:**
  - Top-level `M` emits the EXACT unchanged `AVal` reference definitions (`M.<fn>`) AND unchanged legacy `M.S` / `M.<fn>_typed` / `M.<fn>_spec` companions (preserving 100% verbatim compatibility with every frozen baseline contract file such as `AlienDbExtractedContract.txt` and `ZstdFseHuffContract.txt`, and ensuring zero signature mismatch between legacy and native functions!).
  - Inside `namespace AlienNative` (qualified `M.AlienNative`), `--typed` emits native Lean 4 structures/inductives (`M.AlienNative.<Type>`), native validity predicates (`M.AlienNative.<Type>_valid`), canonical embeddings (`M.AlienNative.aOf_<Type>`), native functions (`M.AlienNative.<fn>`), and compositional bridges (`M.AlienNative.<fn>_aval_bridge` and `M.AlienNative.<fn>_fuel_bridge`).
- **Whole-closure eligibility rule (no cross-representation fallback cracks):**
  - A type or function is emitted inside `M.AlienNative` ONLY if its ENTIRE transitive callee and referenced-type closure is native-eligible (including terminating native types and fuel-free or non-recursive functions).
  - If any transitive dependency is unsupported in `M.AlienNative` (such as a dynamic checked-map contract, a nested self-recursive `Array Self` ADT without a terminating embedding, or a non-terminating/unclassified recursive loop), that entire dependent component is cleanly omitted from `M.AlienNative` with a deterministic comment `-- [alien-lean --typed] omitted M.AlienNative.<fn>: <reason>` while `M.<fn>` (the `AVal` reference) and any legacy `M.<fn>_typed` remain 100% intact.
- **Qualified carriers & declaration-level name reservation:**
  - Every generated declaration inside `M.AlienNative` references Lean core carriers using fully qualified `_root_.Int64`, `_root_.Int32`, `_root_.UInt32`, `_root_.UInt64`, `_root_.UInt8`, `_root_.Int`, `_root_.Bool`, `_root_.Array`, `_root_.List`, `_root_.Option`, `_root_.Prod`, and qualifies all helper calls as `_root_.AlienTypedPrelude.<helper>` (never bare `AlienTypedPrelude.<helper>` or `open AlienTypedPrelude` unqualified inside `M.AlienNative`), so user declarations named `(struct int64 ...)`, `(struct alien-typed-prelude (aOfI64 i64))`, or `(def aOf ...)` NEVER shadow core types or helpers. Pinned by a positive test with `(struct alien-typed-prelude ...)` in `tests/lean_typed/typed_native_test.aln`.
  - Extend `xal-check-defuns-collisions` and `xal-reg-sibling-name` (`tools/lean/xa_lean_contracts.aln`) to reserve BOTH the sub-namespace name itself (`AlienNative`, rejecting any source type/def whose mangled Lean name is `AlienNative` such as `(struct alien-native ...)`, with a dedicated negative test AND a positive test for `(struct native (lo i64) (hi i64))` in `tests/lean_typed/typed_native_test.aln`!) AND every generated sibling name inside `M.AlienNative`: `<fn>`, `<fn>_aval_bridge`, `<fn>_fuel_bridge`, `<Type>`, `<Type>_valid`, `aOf_<Type>`, plus all generated struct/ADT constructors and field projections.
  - Sync guard: a self-test in `tests/lean_typed/prelude_simp_test.aln` parses public declarations in `bench/verify/AlienTypedPrelude.lean` and verifies they stay disjoint from reserved `AlienPrelude` names and match the extractor's helper manifest.
- **Acceptance path:** Checked-in `--typed` modules are accepted ONLY after passing Lean `4.36.0` (`-DwarningAsError=true`) and `bench/verify/run_verify.aln --verify-acr-file` (zero `sorry`, zero `sorryAx`, `{propext, Classical.choice, Quot.sound}` only, every public theorem audited by `#print axioms`, `[AValModel]` strictly parametric). Any `M.AlienNative.<fn>` whose bridge theorem is omitted carries `-- [unbridged: manual AVal bridge required before trusting as AVal verification evidence]`.

## 4. Native Type Mapping, Operation Semantics & Compositional `AVal` Bridges

### 4.1 Sound Alien Type to Native Lean 4 Type Mapping

Ordinary Alien `--strict-types` (verified against `build/alien --strict-types` at `c249ae5756`) has built-in scalar types `i64`, `int`, `bool`, `f64`, `str`, `sym`, packed unboxed vectors `u8-vec`, `i32-vec`, `i64-vec` (and length-indexed `(T N)`), boxed vectors `(vec T)`, lists `(list T)`, options `(? T)`, structs `(struct S ...)`, ADTs `(data E ...)`, and static refinement aliases `(type Name (Base x Pred))`. Bare `i32`/`u32`/`u8`/`u64` are not built-in scalar types in ordinary `--strict-types`, unrefined `(type u32 i64)` / `(newtype u32 i64)` carry no range check, and refinement predicates are **static contract preconditions/postconditions** (desugared by `xal-t21-refine-desugar` at `tools/lean/xa_lean_pipeline.aln:769`, NOT enforced by runtime traps).

Accordingly, `M.AlienNative` resolves types strictly from Alien's verified runtime layout plus (optionally) static parameter contracts captured in a side map **before** `xal-t21-refine-desugar` (`xa_lean_pipeline.aln:769`):

- **Core scalars:**
  - `i64`, `fixnum` -> `_root_.Int64` (parameter/return/boxed-struct-field domain hypothesis: `alienInFix61I64 x`; raw `i64` struct fields carry full signed 64-bit `_root_.Int64` with ZERO `fix61` restriction!).
  - `int`, `integer` -> `_root_.Int` (unbounded arbitrary-precision integer; zero range hypothesis).
  - `bool` -> `_root_.Bool` (bridged over canonical `aOfBool b := aBool b`, quantifying over `b : _root_.Bool`).
  - `f64`, `float` -> `_root_.UInt64` (exact raw IEEE-754 bit pattern matching `AVal.float (bits : UInt64)` by `rfl`; pass-through/struct-field support only, float literals remain rejected fail-closed by `xal-has-f64-p`).
  - `str`, `string` -> `_root_.Array _root_.UInt8` (indexed `O(1)` byte storage embedded injectively to `AVal.str bs.toList`, avoiding `O(n^2)` head-to-index scans over `List UInt8`!).
- **Statically contracted narrow scalar parameters (explicitly contract-domain coverage, NEVER unverified runtime narrowing):**
  - Captured in a side table BEFORE `xal-t21-refine-desugar` (`xa_lean_pipeline.aln:769`), strictly ONLY for **function parameters** carrying an explicit conjunction proving **BOTH** the exact lower AND upper carrier bounds (any one-sided predicate such as `(i64 x (<= x 255))` without `(>= x 0)` retains the base carrier `_root_.Int64` / `_root_.Int`!):
    - `(i64 x (and (>= x 0) (< x 256)))` or `(i64 x (and (>= x 0) (<= x 255)))` -> `_root_.UInt8`
    - `(i64 x (and (>= x -2147483648) (< x 2147483648)))` or `(i64 x (and (>= x -2147483648) (<= x 2147483647)))` -> `_root_.Int32`
    - `(i64 x (and (>= x 0) (< x 4294967296)))` or `(i64 x (and (>= x 0) (<= x 4294967295)))` -> `_root_.UInt32`
    - `(int x (and (>= x 0) (< x 18446744073709551616)))` or `(int x (and (>= x 0) (<= x 18446744073709551615)))` -> `_root_.UInt64`
  - **Soundness contract:** Because Alien does not enforce refinement predicates at runtime, the generated bridge theorem for a function with a narrowed refined parameter explicitly documents that its coverage equals the **stated static contract domain** (the exact same contract domain that existing `alien-lean` emits as `_h_req0` on legacy `_typed`). Furthermore, **calls from native code into a function with a narrowed refined parameter are classified as partial narrowing points**: the caller's bridge MUST prove the callee's exact static range predicate on the argument expression before narrowing (e.g., `0 <= arg < 256` before `UInt8.ofNat arg.toNat`), or fail closed by omitting the caller's bridge!
  - **Return types and struct fields** carrying refinement aliases remain `_root_.Int64` / `_root_.Int` (unless a return postcondition is mechanically proved), so unverified refined returns/struct constructors NEVER silently clamp out-of-range runtime values! Unrefined `(type u32 i64)` and `(newtype u32 i64)` always stay `_root_.Int64`.
- **Unboxed packed vectors (disjoint from boxed `(vec T)`):**
  - `u8-vec`, `!u8-vec`, `(u8-vec N)` -> `_root_.Array _root_.UInt8` (embedded to `AVal.u8vec`; length-indexed `(u8-vec N)` carries `a.size = N`).
  - `i32-vec`, `!i32-vec`, `(i32-vec N)` -> `_root_.Array _root_.Int32` (embedded to `AVal.i32vec`; `(i32-vec N)` carries `a.size = N`).
  - `i64-vec`, `!i64-vec`, `(i64-vec N)` -> `_root_.Array _root_.Int64` (embedded to `AVal.i64vec`; `(i64-vec N)` carries `a.size = N`; lanes hold full signed 64-bit `Int64`, NOT restricted to `fix61`!).
- **Boxed containers & constant LUTs:**
  - `(vec T)` -> `_root_.Array <Lean(T)>` tagged internally as boxed `'bvec`, embedded via `aOfBoxedVec aOfT` to `AVal.vec (a.toList.map aOfT)` (NEVER `AVal.i64vec`!).
  - Constant literal integer tables `#(k0 k1 ...)` -> `_root_.Array _root_.Int`, embedded via `aOfBoxedVec AVal.int` to `AVal.vec [AVal.int k0, ...]`.
  - `(list T)` -> `_root_.List <Lean(T)>` (embedded via `aOfList aOfT`).
  - Fixed-arity tuples `(tuple T1 ... Tn)` for all `n >= 1` (erased to flat length-`n` `AVal.vec` in Alien runtime, `docs/language-guide.md:326`, guarded by `aIsTuple n`): singleton `(tuple T1)` lowers to `<Lean(T1)>` embedded flat via `aOfTuple1` as `AVal.vec [aOfT1 x1]`, and `n >= 2` lowers to right-nested Lean product `_root_.Prod <Lean(T1)> (... <Lean(Tn)>)` embedded **flat** via `aOfTupleN` as `AVal.vec [aOfT1 x1, ..., aOfTn xn]` (unconditionally non-nil and injective when component embeddings are injective; matches `move_ranges` at `AlienDbExtracted.lean:433-434` and singleton `(tuple i64)`!).
  - Dotted pairs (`cons`/`car`/`cdr`, such as intermediate pair values inside `move_ranges`) -> `_root_.Prod <Lean(T1)> <Lean(T2)>` embedded via `aOfPair` (`AVal.pair`), disjoint from flat `aOfTupleN`!
  - `(? T)` -> `_root_.Option <Lean(T)>` ONLY when `T` is provably non-nil-inhabited (`forall x, aOfT x != AVal.nil`, which holds for scalars, packed/boxed vectors, flat tuples, dotted pairs, structs, and ADTs) AND `aOfT` is injective; nullable carriers (`bool`, `(list _)`, `(? _)`) stay `AVal` so `aOfOpt` is strictly injective!
- **Structs & ADTs/Enums (exact layout-derived validity):**
  - `(struct S (f1 T1) ...)` -> Lean `structure S` in `M.AlienNative`, `deriving Repr` (plus `DecidableEq` ONLY when `xal-all-decidable-eq-p-with` approves every field and no recursive `Array` payload blocks Lean `4.36.0` derivation; source `equal` lowers through explicit per-type equality helpers when float/non-`DecidableEq` semantics apply).
  - Covers ALL THREE Alien runtime struct encodings from `AlienPrelude.lean:15` and `xa_lean_values.aln:1825-1895`, deriving `<Struct>_valid` STRICTLY from the resolved layout:
    - All-`i64` raw struct: `AVal.rawStruct 0 "__struct_<name>" [...]` -> constructor checks `aIn64`, which EVERY `_root_.Int64` satisfies unconditionally (`<Struct>_valid _ := True`, ZERO artificial `fix61` restriction on raw `i64` struct fields! Fix61 obligations arise ONLY if a read field is later passed to `fx*` or returned from an `i64` function with `aRet61`!).
    - All-`f64` raw struct: `AVal.rawStruct 1 "__struct_<name>" [...]` -> fields are `_root_.UInt64` raw bits (`<Struct>_valid _ := True`!).
    - Boxed struct: `AVal.vec [AVal.sym "__struct_<name>", ...]` -> `<Struct>_valid` carries the exact per-field guards emitted by `xa_lean_values.aln` (`alienInFix61I64` for boxed `i64` fields, `.size = N` for length-indexed packed vectors, exact guard for any `AVal` fallback field).
  - `(data E (C1) (C2 (f T)) ...)` (including zero-payload enums) -> Lean `inductive E` in `M.AlienNative`, embedded to `AVal.vec [AVal.err "__data_<len>:<type>:<variant>", ...]`, with `<Data>_valid` matching exact constructor guards.
  - **Recursive container ADTs fail-closed:** Any self-recursive ADT containing `(vec Self)` / `Array Self` (where naive `children.toList.map aOfTree` fails Lean `4.36.0` structural termination) is omitted from `M.AlienNative` (whole-closure fallback rule, Section 3.2) unless lowered via a verified size-decreasing recursor, so `M.AlienNative` never emits uncompilable embeddings or validity predicates!

### 4.2 Exact Arithmetic, Bitwise, Container & Cross-Width Semantics

- **1. Plain arithmetic (`+`, `-`, `*`, `/`, `mod`) & `let` bindings compute in exact `_root_.Int`:**
  - Plain `+`, `-`, `*`, `/` (`Int.fdiv`, floor division), `mod` (`Int.fmod`, floor modulo), AND all `let` / `let*` numeric bindings (even typed `(let (((x i64) e)) ...)` since Alien does NOT enforce `aIn61`/`aIn64` at `let` bindings!) evaluate in exact `_root_.Int`, matching Alien runtime BigInt promotion identically.
  - Narrowing from exact `_root_.Int` occurs ONLY at genuine runtime guard boundaries (function parameter entry `aIn61`, `i64` return `aRet61`, raw/boxed struct & data constructors, packed-vector stores `u8-vec-set`/`i32-vec-set`/`i64-vec-set`) PLUS partial static-contract calls into narrowed refined parameters (Section 4.1, which require the caller's bridge to prove the callee's exact range predicate!).
  - `/` and `mod` are always **partial** (`b != 0` required in bridges); positive-divisor rewrite `Int.fdiv a b = a / b` and `Int.fmod a b = a % b` is gated strictly on `0 < b`.
  - Comparisons: `<`, `<=`, `>`, `>=`, and `=` (`aNumEq`) are total on exact `_root_.Int` (and on `_root_.Int64` via `.toInt`); `eq` (`aEq`, which returns `AVal.err "eq-bigint"` when both operands exceed fixnum range) is total on `alienInFix61I64` operands and **partial** on arbitrary `_root_.Int` operands!
- **2. 61-bit fixnum operations (`fx*`, separating literal shifts from dynamic shifts):**
  - **Two-operand dynamic `fx*` ops** (`fx+`, `fx-`, `fx*`, `fx/`, `fxmod`, `fxand`, `fxor`, `fxxor`, dynamic `fxshl`, dynamic `fxshr`, `fxmulhi`, `fx<..=`): bridge explicitly requires BOTH `alienInFix61I64 a` AND `alienInFix61I64 b` (matching `aFxDiv (.int 1) (.int (2^61)) = .err "not-fixnum"` and `aFxLt` out-of-range error). `fx/` (`aFx61Div`) and `fxmod` (`aFx61Mod`) additionally require `b.toInt != 0` (partial!).
  - **Literal-count shifts (`fxshl x k`, `fxshr x k` where `k` is an integer literal):** matching `tools/lean/xa_lean_values.aln:1115-1121` (`aFxShlLit` / `aFxShrLit`, which accepts exact integer literals outside fix61 such as `(fxshr x 1152921504606846977)`!), the native lowering masks the exact literal count `s = (Int.emod k 64).toNat` and its bridge theorem requires `alienInFix61I64` **ONLY on the shifted operand `x`**, NOT on the literal `k`!
  - No-wrap collapse lemmas in `AlienTypedPrelude`:
    - Arithmetic (`aFx61Add`, `aFx61Sub`, `aFx61Mul`): rewrite to exact `a.toInt + b.toInt` etc. ONLY when both operands satisfy `alienInFix61I64` AND the **unwrapped** exact integer result satisfies `alienInFix61`.
    - Shifts (`aFx61Shl`, `aFx61Shr`, and literal `aFx61ShlLit`/`aFx61ShrLit`): use the normalized count `s = (Int.emod k 64).toNat` and collapse ONLY when the unwrapped shifted value satisfies `alienInFix61`.
- **3. Per-operation `u64*` ALU, bitops (`i64-popcnt`/`ctz`/`clz`), and `(fixnump e)`:**
  - Chained `u64*` subexpressions remain directly in `_root_.UInt64` (coercing `Int`/`Int64` entries once via `aU64OfInt` at the boundary):
    - `u64` -> `aU64OfInt` (`UInt64`); `u64+`, `-`, `*`, `and`, `or`, `xor`, `not` -> native `UInt64` ops; `u64-shl`/`shr` -> masked shift `k % 64`; `u64-div`/`rem` -> **partial** (`aU64OfInt b != 0` *after* normalization); `u64-mulhi`/`rotl`/`rotr`/`sar`/`bswap` -> explicit verified `AlienTypedPrelude` `UInt64` helpers (`aU64MulHiNative` widens `a.toNat * b.toNat / 2^64`); `u64-add-carry`/`sub-borrow` -> `_root_.Int` (`0` or `1`); `u64->i64` -> `_root_.Int64` (`UInt64.toInt64`); `u64{=,<,<=,>,>=}` -> `_root_.Bool`.
  - `i64-popcnt`, `i64-ctz`, `i64-clz` -> `aBitPopcntNative`, `aBitCtzNative`, `aBitClzNative`: **total** on `_root_.Int64` operands (`Int64.toInt` is unconditionally inside `aBitInRange = [-2^63, 2^64 - 1]`), and **partial** (requiring explicit `aBitInRange x` hypothesis, since out-of-range inputs return `aUnmodelled`) on arbitrary `_root_.Int` operands!
  - `(fixnump e)` lowers by source kind to match `aIsFix61` (`AlienPrelude.lean:604`): `decide (alienInFix61 e)` on `_root_.Int`/`_root_.Int64`, `true` on `_root_.UInt8`/`_root_.Int32`/`_root_.UInt32`, `decide (u.toNat < 1152921504606846976)` on `_root_.UInt64`, and `false` on non-integer types (`Bool`, `Array`, `List`, `String`, `struct`, `data`)!
- **4. Packed `Array` & boxed `Array` operations with exact `AlienPrelude` per-primitive premises:**
  - Note accurately: in `AlienPrelude.lean`, out-of-bounds/out-of-range vector operations return `aUnmodelled` (model-dependent), whereas explicit errors return `AVal.err`; every bridge theorem requires the exact premise that avoids BOTH `AVal.err` AND `aUnmodelled` (keeping `[AValModel]` strictly parametric!):
    - `u8-vec-ref` / `i32-vec-ref` / `i64-vec-ref` / `vec-ref`: partial; bridge requires in-bounds resolved index `0 <= ridx /\ ridx < a.size` (and for `aVecRef`, non-err slot, automatically guaranteed for every `aOfBoxedVec aOfT` with non-err `aOfT`).
    - `u8-vec-set` / `i32-vec-set` / `i64-vec-set` / `vec-set`: partial; bridge requires in-bounds `0 <= ridx /\ ridx < a.size` AND lane range `0 <= v < 256` (for `u8-vec-set`), `-2^31 <= v < 2^31` (for `i32-vec-set`), or `-2^63 <= v < 2^63` (for `i64-vec-set`, ensuring `(Int64.ofInt v).toInt = v` matches `aI64VecSet`'s exact `Int` store at `xa_lean_values.aln:1102`!).
    - `i32-vec-dot a b`: partial; requires `a.size = b.size` and returns exact `_root_.Int` (`i32-vec-sum` also returns exact `_root_.Int`).
    - Packed byte-word operations (`AlienPrelude.lean:1310-1356`: `u8-vec-u16/u32/u56-at`, `u8-vec-set-u16/u32/u56/u64`, `u8-vec-fill`, `u8-vec-copy`): require non-negative `alienInFix61` offsets/counts and full spans (`0 <= o /\ o + w <= a.size`; for `u8-vec-copy`, BOTH `doff + n <= dst.size` AND `soff + n <= src.size` with `alienInFix61` on `doff`, `soff`, `n`), plus `alienInFix61 val` on `set-u16`/`u32`/`u56`/`fill` (arbitrary `Int` on `set-u64`).
    - `vec-push`, `i64-vec-push`, `i32-vec-push`, `u8-vec-push`, `vec-append` (`AlienPrelude.lean:2238-2243`): require exact capacity caps (`33554432` for `vec`/`i64-vec`, `134217724` for `i32-vec`, `268435456` for `u8-vec`) PLUS exact lane value range on packed pushes!
    - Constant literal integer vector tables `#(k0 k1 ...)`: lower to `#[k0, k1, ...] : _root_.Array _root_.Int`, bridged to `AVal.vec [AVal.int k0, ...]` via `aOfBoxedVec AVal.int`.
- **5. String byte/word reads, polymorphic `len`, & tuple/pair operations (required by Zstd and DB pilots):**
  - On `str` (`_root_.Array _root_.UInt8`, giving `O(1)` indexed byte reads and `O(n)` sequential scans):
    - `char-code-at s i` (`aCharCodeAt`, `AlienPrelude.lean:1170-1172`): resolves negative indices `ridx = if i < 0 then i + s.size else i`; partial bridge requires BOTH `alienInFix61 i` (since non-fixnum `i` returns `AVal.err "not-fixnum"`) AND `0 <= ridx /\ ridx < s.size` (returning `UInt8` widened to `Int`).
    - `bytes-u16-at s o` (`aBytesU16At`, `Int` in `[0, 65535]`), `bytes-u32-at s o` (`aBytesU32At`, `Int` in `[0, 2^32 - 1]`), and `bytes-u64-at s o` (`aBytesU64At`, returning **`_root_.UInt64`** or exact `_root_.Int` since values reach `2^64 - 1`, NEVER `Int64`!; `AlienPrelude.lean:1185-1198`): partial bridges require non-negative `alienInFix61` offset `0 <= o` and full span `o + width <= s.size`.
    - `string-length s` (`aStrLen`) and generic `len x` (`aLen` on `str`, `u8-vec`, `i32-vec`, `i64-vec`, `(vec T)`, `(list T)`, covering `aLen` in `zstd_fse_bits_at`): total (`Int.ofNat s.size` / `Int.ofNat xs.length`).
  - Fixed-arity tuples `(tuple T1 ... Tn)` (`n >= 1`) constructed with `(vec e1 ... en)`: singleton `(tuple T1)` bridged via `aOfTuple1` (`AVal.vec [aOfT1 x1]`, matching `aIsTuple 1`, pinned by a singleton-tuple bridge test!) and `n >= 2` via `Prod.mk` chains bridged flat via `aOfTupleN` (`AVal.vec [aOfT1 x1, ..., aOfTn xn]`, matching `aIsTuple n`, pinned by a dedicated `move_ranges` bridge test!).
  - Dotted pairs (`cons`, `car`, `cdr` on pair carriers): total `Prod.mk`/`Prod.fst`/`Prod.snd`, bridged via `aOfPair` (`AVal.pair`).

### 4.3 Canonical Injective `AVal` Embeddings (`AlienTypedPrelude.lean`)

All embeddings live in `bench/verify/AlienTypedPrelude.lean` (with proved injectivity theorems; `aOfOpt_injective` takes BOTH `Function.Injective f` AND `forall x, f x != AVal.nil`):

- `aOfI64 (x : Int64) : AVal := AVal.int x.toInt`
- `aOfI32 (x : Int32) : AVal := AVal.int x.toInt`
- `aOfU32 (x : UInt32) : AVal := AVal.int (Int.ofNat x.toNat)`
- `aOfU64 (x : UInt64) : AVal := AVal.int (Int.ofNat x.toNat)`
- `aOfU8 (x : UInt8) : AVal := AVal.int (Int.ofNat x.toNat)`
- `aOfInt (x : Int) : AVal := AVal.int x`
- `aOfBool (b : Bool) : AVal := aBool b`
- `aOfF64 (bits : UInt64) : AVal := AVal.float bits`
- `aOfStr (bs : Array UInt8) : AVal := AVal.str bs.toList`
- `aOfU8Arr (a : Array UInt8) : AVal := AVal.u8vec (a.toList.map (fun b => Int.ofNat b.toNat))`
- `aOfI32Arr (a : Array Int32) : AVal := AVal.i32vec (a.toList.map Int32.toInt)`
- `aOfI64Arr (a : Array Int64) : AVal := AVal.i64vec (a.toList.map Int64.toInt)`
- `aOfBoxedVec (f : a -> AVal) (v : Array a) : AVal := AVal.vec (v.toList.map f)`
- `aOfList (f : a -> AVal) (xs : List a) : AVal := aList (xs.map f)`
- `aOfTuple1/2/3/4/...` (flat `AVal.vec [f1 x1, ..., fn xn]` for all `n >= 1`, including singleton `aOfTuple1 f x := AVal.vec [f x]`; unconditionally non-nil and injective when all `fi` are injective; matches `aIsTuple n`)
- `aOfPair (f : a -> AVal) (g : b -> AVal) (p : a x b) : AVal := AVal.pair (f p.1) (g p.2)` (for dotted pairs only; unconditionally non-nil and injective when `f` and `g` are injective)
- `aOfOpt (f : a -> AVal) (o : Option a) : AVal := match o with | none => AVal.nil | some x => f x` (emitted ONLY for injective, non-nil-inhabited `f`)
- Per-struct `aOf_<Struct>` (matching exact boxed `AVal.vec`, `AVal.rawStruct 0 "__struct_<name>"`, or `AVal.rawStruct 1 "__struct_<name>"`) and per-data `aOf_<Data>` (`AVal.vec [AVal.err "__data_<len>:<type>:<variant>", ...]`).

### 4.4 Compositional `AVal` Bridge Synthesis (`M.AlienNative.<fn>_aval_bridge`)

Every generated `M.AlienNative.<fn>_aval_bridge` is synthesized strictly from a closed syntactic fragment (`xal-bridgeable-p`) using fixed, deterministic per-construct `unfold` / `simp only [...]` / `rw [...]` steps (keeping `[AValModel]` strictly parametric!):

- **Input hypotheses:** Exact runtime domain per parameter (`alienInFix61I64` for `i64`, `a.size = N` for `(T N)`, `<Type>_valid` for structs/ADTs, trivially `True` for raw `i64`/`f64` structs, zero range hypotheses for `int`, `Bool`, `Array UInt8`, `Array Int32`, `Array Int64`; static contract domain for narrowed refined parameters).
- **Mandatory guard discharge at EVERY edge (zero unsound optimism):**
  - Native typing and termination alone NEVER imply that runtime guards (`aRet61`, boxed-struct `aIn61`, raw-struct `aIn64`, or callee domain/contract preconditions) hold.
  - Bridge synthesis MUST mechanically establish EVERY guard along EVERY reachable control-flow edge, including:
    1. Return `aRet61` guards on `i64`-returning functions (for example, `(def bump ((x i64)) -> i64 (+ x 1))` fails `aRet61` at `x = 2^60 - 1`, so `bump_aval_bridge` either discharges `alienInFix61` from explicit function preconditions/guards or omits the bridge cleanly rather than emitting a false theorem over all `alienInFix61I64 x`!).
    2. Struct/ADT constructor `aIn61` / `aIn64` / `.size = N` field guards.
    3. Callee domain and static-contract range premises at EVERY call site (including partial calls into narrowed refined parameters, Section 4.1).
    4. Recursive-call entry guards (`aIn61`, etc.) at EVERY recursive edge, **explicitly including the final/terminating recursive call** (for example, a stride-2 countup from `2^60 - 2` toward `2^60 - 1` computes `2^60` on its final recursive step, which traps `aIn61` in `AVal` before reaching the base case; therefore `wf-countup` fuel bridges MUST prove `alienInFix61` on the post-step index `idx + k` at every recursive call edge, or omit the bridge!).
- **Fail-closed omission (and loop/element invariant scoping):** Automatic bridge synthesis fires ONLY when every guard on every control-flow and recursive edge is discharged by the function's own syntactic domain and branch guards. Any function requiring non-trivial caller-supplied loop read-span invariants (such as `compress_bytes_le_tail` requiring `0 <= p /\ 0 <= n /\ p + n <= s.size` and `alienInFix61` across `p, n, sh, acc`) or per-element list/raw-struct field `fix61` invariants (such as `route_gid` comparing `fx=` on raw `DanRoute.gid`, where an out-of-fix61 `2^60` field triggers `aFxEq` error treated truthily by `aTruth`) cleanly omits the automatic bridge, emits `-- [unbridged: manual conditional AVal bridge required; reason: ...]`, and exposes `M.AlienNative.<fn>` plus all `AlienTypedPrelude` primitive bridge lemmas so proofs establish the exact conditional bridge in a few lines!

## 5. Structural & Well-Founded Loop Extraction (`xa_lean_loop_wf.aln`)

In `--typed` mode, pure Alien tail-recursive functions (`def`/`def-`) are analyzed using the existing call-graph / SCC / fuel-closure maps in `xa_lean_pipeline.aln`. Explicit `(decreases ...)` clauses and structural ADT recursion always take priority; otherwise, a `6`-class bounded/monotone loop recognizer runs:

### 5.1 Recognized Loop Classes & Exact Lean `4.36.0` Termination Measures

Every measure uses ONLY verified Lean `4.36.0` methods (`.toInt` on `Int64`/`Int32`, `.toNat` on `UInt64`/`UInt32`/`UInt8`/`Int`, `.toUInt64.toNat` on `Int64` bitmasks):

- **Class 1 (`fold-range` -> `Nat.fold`):**
  - Closed tail-recursive countup loop with index `i`, invariant upper bound `n`, base exit `i >= n` / `n <= i` / `not (i < n)`, single unit step (`+ i 1` in exact `Int`, or `aFx61Add i 1` strictly guarded by `aFx61Lt i n`), and no early exit.
  - Lowers to `Nat.fold steps (fun k _ acc => ...) init` where `steps = (n_int - i_int).toNat` (using `aFxWrap` for `fx+` loops!).
  - Fuel bridge uses `alien_nat_fold_left_step` (proved via `Nat.fold_add`) so iteration `0` of `Nat.fold` matches the first tail-recursive step directly.
- **Class 2 (`fold-array` -> `Array.foldl`):**
  - Special case of Class 1 scanning an unchanged `arr : Array T` to `arr.size` where `i` is used exclusively to index `arr[i]`.
  - Restricted STRICTLY to loops where `i` is `0` (specialized entry or constant `0`) OR the source loop explicitly exits on `i < 0`! Loops that only guard `i >= arr.size` with an arbitrary possibly-negative parameter `i` stay in Class 1/3 (preserving exact Alien negative indexing, NEVER returning `init` on `i < 0`!).
- **Class 3 (`wf-countup` -> `termination_by`):**
  - Arbitrary countup recursion (including early exits, multiple branches, size-preserving `Array` updates) with **invariant `bound`** (verified unchanged across EVERY self-call!) and base exit `idx >= bound` (or recursive guard `idx < bound`):
    - Exact `_root_.Int` loop index (any stride `k >= 1`): `termination_by (bound - idx).toNat`. (When an `i64` loop uses stride `k > 1`, `xa_lean_loop_wf.aln` emits the recursive helper over exact `_root_.Int` indices so there is ZERO wrapping `Int64.ofInt` on `idx + k`, bridging at the outer wrapper!)
    - `_root_.Int64` with `+ 1` (`k = 1`, guard `idx.toInt < bound.toInt`): `termination_by (bound.toInt - idx.toInt).toNat` (unconditionally overflow-free!).
    - `fx+` (`aFx61Add idx 1`) with `k = 1`: accepted ONLY when BOTH the guard is `aFx61Lt idx bound` (comparing `aFxWrap idx.toInt < aFxWrap bound.toInt`, NEVER plain `idx < bound`) AND the measure is `(aFxWrap bound.toInt - aFxWrap idx.toInt).toNat` (kernel-verified unconditionally on Lean `4.36.0` for ALL `idx bound : Int64` via `alien_wf_fx61_countup`).
    - Unsigned `UInt64`/`UInt32` (`k = 1`, `idx < bound`): `termination_by (bound.toNat - idx.toNat)`.
- **Class 4 (`wf-countdown` -> `termination_by`):**
  - Countdown recursion with step `rem - k` (`k >= 1`):
    - Stride `k = 1` on exact `Int` / `Int64` (`rem - 1`) with exit `rem <= 0`: `termination_by rem.toNat` / `rem.toInt.toNat` (`rem = 0` exit accepted on signed types ONLY with `(requires (>= rem 0))`).
    - Stride `k = 1` on `fx-` (`aFx61Sub rem 1`) with exit `aFx61Le rem 0` (such as Pilot 2's `compress_bytes_le_tail`): `termination_by (aFxWrap rem.toInt).toNat` (kernel-verified unconditionally on Lean `4.36.0` for ALL `rem : Int64` via `alien_wf_fx61_countdown`).
    - Stride `k = 1` on `UInt64`/`UInt32` with exit `rem == 0`: `termination_by rem.toNat`.
    - Stride `k >= 2` (signed or unsigned): ALWAYS requires exit `rem < k` (guard `rem >= k`, NEVER `rem > 0` or `rem = 0`!).
- **Class 5 (`wf-interval` -> `termination_by`, two disjoint sub-patterns):**
  - **5a (half-open `[lo, hi)`):** exit `lo >= hi`, exact midpoint `mid = lo + Int.fdiv (hi - lo) 2` (or unsigned `lo.toNat + (hi.toNat - lo.toNat) / 2`), branches `(mid + 1, hi)` and `(lo, mid)`, measure `(hi - lo).toNat`.
  - **5b (inclusive `[lo, hi]`):** exit `lo > hi`, exact midpoint `mid = lo + Int.fdiv (hi - lo) 2`, branches `(mid + 1, hi)` and `(lo, mid - 1)` (NEVER `(lo, mid)`, allowing terminal empty calls `lo' > hi'`), measure `(hi - lo + 1).toNat`.
- **Class 6 (`wf-shrink` & `wf-list` -> `termination_by`):**
  - Bitmask clear-LSB (`m = 0` exit, step `m & (m - 1)`): `termination_by m.toUInt64.toNat` on `Int64`, `m.toNat` on `UInt64`/`UInt32`, or `(Int.emod m aFxModVal).toNat` on fix61 `Int`, discharged by `alien_clear_lsb_lt`.
  - Logical right-shift (explicitly EXCLUDING arithmetic `u64-sar`!): literal shift width pinned per operator: `1 <= k < 64` for `u64-shr` (`x == 0` exit, `x.toNat`), `1 <= k < 32` for `UInt32` (`x == 0` exit, `x.toNat`), `1 <= k < 8` for `UInt8`, `1 <= k < 61` for `aFx61Shr` (`aFx61Le x 0` exit, `(aFxWrap x.toInt).toNat`), and `k >= 1` for exact `Int.fdiv x (2^k)` (`x <= 0` exit, `x.toNat`).
  - Positive division (`x <= 0` exit, step `Int.fdiv x d` or unsigned `x / d`): literal constant `d >= 2`.
  - Structural list recursion (`(null xs)` exit, step `(cdr xs)`): `termination_by xs.length`.
- **Clean omission on unclassified recursion (zero unsound exhaustion defaults):**
  - If a recursive function does NOT match Classes 1-6 and lacks `(decreases ...)` or structural ADT (for example, `step_to` in Zstd, which can loop forever when `step = 0`), `--typed` **omits** that function (and its dependent component) from `M.AlienNative` cleanly (whole-closure rule, Section 3.2), rather than emitting a native fuel-taking fallback with an arbitrary zero-fuel return value that disagrees with `AVal.nil`!

### 5.2 Compositional Fuel-Equivalence Bridges (`M.AlienNative.<fn>_fuel_bridge`)

- **Closed leaf loops** (self-recursive functions whose body invokes zero other fuel-consuming callees, checked directly via `xa_lean_pipeline.aln`'s fuel-closure map):
  - When in the bridgeable fragment (including establishing every guard such as `aIn61` and `aRet61` across EVERY recursive call edge, including the final terminating recursive call, per Section 4.4!), emits `theorem <fn>_fuel_bridge ... (fuel : Nat) (hfuel : <measure> < fuel) ... : M.<fn> fuel (aOf x1) ... = aOfRet (M.AlienNative.<fn> x1 ...)`, proved deterministically by induction on `fuel` (or `steps` via `alien_nat_fold_left_step` for `Nat.fold`).
- **Acyclic non-recursive wrapper chains (`k`-decrement aware):**
  - Generalizes to any acyclic chain of non-recursive wrappers calling a single already-bridged leaf loop `g` (for example, an acyclic wrapper over a self-guarded total `aFx61Sub` countdown or `Nat.fold` arithmetic loop; note that Zstd's 2-hop `zstd_fse_bits_at -> compress_bytes_le -> compress_bytes_le_tail` chain omits the automatic bridge because `compress_bytes_le_tail` requires a caller read-span invariant, and instead proves its conditional 2-hop fuel bridge manually in Pilot 2!).
  - Checks directly in the emitted `AVal` AST how many hops `k >= 0` in the chain decrement `fuel` (`fuel - 1`, which occurs when a wrapper is pulled into a `mutual` block by a recursive caller) vs forward `fuel` unchanged, emitting the exact bound `measure_g + k < fuel`!
  - Multi-loop nested chains with nontrivial composite fuel bounds omit the automatic fuel bridge cleanly with a diagnostic comment.

## 6. Shared Proof Library (`AlienTypedPrelude.lean`) & Static Tactic Pack (`AlienSimp.lean`)

### 6.1 Two-Module Split, Exact `run_verify.aln` Policy & Provenance Registration

- **`bench/verify/AlienTypedPrelude.lean`** (checked pure `.lean`, `0` LOC in `tools/`):
  - `import AlienPrelude`, `namespace AlienTypedPrelude`, `open AlienPrelude`.
  - **100% macro-free:** passes `--scan-lean-file`, `--audit-lean-file`, and `--verify-acr-file` with ZERO relaxation of any existing scanner rule.
  - **Zero global `@[simp]` on existing `AlienPrelude` constants** and **zero duplication of existing `AlienPrelude` lemmas** (reuses `aFxWrap_of_bounds`, `aTruth_aBool`, `aU8VecLenTyped_set`, `aI32VecLenTyped_set`, `aI64VecLenTyped_set`).
  - Registered in `bench/verify/run_verify.aln` under new non-generated kind `'support-lib` (so `rv-crypto-generated-p` skips `rv-crypto-regen` while `rv-crypto-build-module` compiles `.olean`, runs `rv-static-gate`, and audits `#print axioms`) and in `bench/verify/rv_provenance.aln` under a dedicated `support-lib-manifest` (so `make verify-provenance` passes cleanly from Wave 1 onward!).
- **`bench/verify/AlienSimp.lean`** (checked pure `.lean`, ~35 lines, `0` LOC in `tools/`):
  - `import AlienPrelude`, `import AlienTypedPrelude`.
  - Proof-only module (never imported by extracted files).
  - Exports ONLY four strictly static tactic macros, with sequenced tactic bodies parenthesized so they elaborate as `TSyntax \`tactic` on Lean `4.36.0`:
    - `macro "alien_simp" : tactic => `(tactic| simp only [...])`
    - `macro "alien_simp_all" : tactic => `(tactic| simp only [...] at *)`
    - `macro "alien_omega" : tactic => `(tactic| ((try alien_simp_all); omega))`
    - `macro "alien_bounds" : tactic => `(tactic| ((try simp only [...] at *); omega))`
  - Registered in `bench/verify/run_verify.aln` under new non-generated kind `'tactic-pack` and in `bench/verify/rv_provenance.aln`'s `support-lib-manifest`.
- **Exact per-mode `run_verify.aln` macro policy:**
  - Existing `--audit-lean-file` (`run_verify.aln:9641, 13451`, including pinned self-test `run_verify.aln:7900` `"plain notation/tactic macro/simp ok"` and `alien_opt_rules.lean:2055`) ALREADY runs `rv-static-gate` with `no-macro = nil` and stays 100% unchanged!
  - Existing `--scan-lean-file` (including `run_verify.aln:7902` warningAsError negative and `:7904` tactic-macro reject), `--verify-acr-file` (`:13215`), `rv-crypto-build-module` (`:13034`), and Alien-S (`:13339`) keep `no-macro = t` for EVERY file in the repository EXCEPT the single canonical registered path `bench/verify/AlienSimp.lean` (matched by canonical path, never basename!) in `rv-run-verify-acr-file` and `rv-crypto-build-module`.
  - On `bench/verify/AlienSimp.lean`, `rv-static-gate` enforces `rv-scan-macro` restricted exclusively to the four exact macro names (`alien_simp`, `alien_simp_all`, `alien_omega`, `alien_bounds`) with zero `$` antiquotations, zero `MacroM`, zero `command`/`syntax`/`elab`/`notation`, and full forbidden-token body scanning, pinned by new negative tests inside `run_verify.aln --summary-selftest` (testing both standalone and imported paths, plus rejecting any 5th macro name, `$` antiquotation, `MacroM`, or `command` inside `AlienSimp.lean` while preserving `run_verify.aln:7900`, `:7902`, and `:7904`!).
  - `bench/verify/AlienPrelude.lean` and `tools/lean/xa_lean_traits.aln`'s prelude macro ban remain 100% untouched.

### 6.2 Six Shared Lemma Families in `AlienTypedPrelude.lean`

All new helper lemmas use the `alien_*` prefix (reusing existing `AlienPrelude` theorems directly without duplication):

- **1. Vector-Bounds & Array/List Frame Lemmas:** Separated clearly by carrier (`*ListTyped*`, `*Arr*`, `*AVal*`): `alien_u8Wrap_of_range`, `alien_u8Wrap_bounds`, `alien_i32Wrap_of_range`, `alien_i32Wrap_bounds`, `alien_u8RefTyped_bounds`, `alien_u8RefTyped_set_same`, `alien_u8RefTyped_set_ne`, `alien_i32RefTyped_set_{same,ne}`, `alien_i64RefTyped_set_{same,ne}`, native `Array` helpers (`alien_arr_size_setIfInBounds`, `alien_arr_getD_set_{same,ne}`, `alien_arr_u8_set_size`, `alien_arr_{u8,i32,i64,boxed}_{ref,set}_bridge`), and packed byte-word bridges (`u8-vec-u16/u32/u56-at`, `set-u16/u32/u56/u64`, `copy`, `fill`).
- **2. `i32 -> u32` & Fixed-Width Conversions:** `alien_i32_toUInt32_nonneg`, `alien_i32_toUInt32_neg`, `alien_i32_toUInt32_toInt32`, `alien_u32_toInt32_toUInt32`, width bounds (`alien_{u8,u32,u64}_toNat_lt`, `alien_{i32,i64}_toInt_bounds`, `alien_int{64,32}_ofInt_toInt`), termination progress lemmas (`alien_i64_add_one_lt`, `alien_i64_sub_one_pos`, `alien_wf_fx61_countup`, `alien_wf_fx61_countdown`, `alien_u{64,32}_sub_ge`), and positive-divisor floor division (`alien_fdiv_eq_ediv_pos`, `alien_fmod_eq_emod_pos`, gated strictly on `0 < b`).
- **3. 61-Bit Fixnum & Guard Lemmas:** `alienInFix61`, `alienInFix61I64`, `alien_fxWrap_bounds`, `alien_fxWrap_idemp`, `alien_isFix_of_bounds`, `alien_in61_of_bounds`, `alien_ret61_of_bounds`, `alien_aGuard_true`, `alien_aGuardTy_true`, dynamic binary `aFx61*` <-> `AVal` bridges (requiring both operands `alienInFix61I64`, plus `b.toInt != 0` on `Div`/`Mod`), literal-shift `aFx61ShlLit`/`aFx61ShrLit` bridges (masking `k % 64` and requiring `alienInFix61I64` only on the shifted operand `x`), and unwrapped-result / masked-shift no-wrap collapse lemmas.
- **4. `u64`, Bitwise, `popcnt`, `ctz` & `clz` Lemmas:** `aU64OfInt` identities, per-op `aU64*Native` <-> `AVal` bridges (`mulhi`, `rotl`, `rotr`, `sar`, `bswap`, `add-carry`, `sub-borrow`, `u64->i64`, post-norm `b != 0` `div`/`rem`, `u64{=,<,<=,>,>=}`), `alien_clear_lsb_lt`, `alien_shr_lt`, `alien_div_lt`, `alien_pack_or_add`, `alien_testBit_add_pow2`, `alien_{popcnt,ctz,clz}Loop_le`, `alien_{popcnt,ctz,clz}_le_64`, `alien_{popcnt,ctz,clz}_zero`, and `aBit{Popcnt,Ctz,Clz}Native` bridges (total on `Int64`, `aBitInRange`-guarded on `Int`).
- **5. Slice-Invariant & Left-Peel Fold Induction Lemmas:** `alien_list_take_succ`, `alien_list_take_append_drop_take`, `alien_arr_extract_size`, `alien_arr_slice_eq_of_set_outside`, `alien_nat_fold_left_step` (via `Nat.fold_add`), `alien_nat_fold_inv`, `alien_arr_foldl_inv`.
- **6. Struct-Update & `dite` Lemmas:** `alien_dite_peel`, `alien_dite_false_true`, `alien_dite_true_else`, `alien_oob3_false`, `alien_oob4_false`, and boxed / `rawStruct 0` / `rawStruct 1` `AVal` frame helpers.

## 7. Empirical Proof-LOC Benchmark Plan (`bench/verify/typed_pilot/`)

All three pilot suites reuse the exact existing production extraction drivers in `bench/verify/run_verify.aln` (via an explicit `baseline-manifest-key` field on typed `rv-crypto-modules` entries so `rv-crypto-regen` resolves the exact same baseline manifest, root list, and macro-expanded input without duplicating manifests), test ALL THREE goals (`G1`, `G2`, `G3`), and enforce **independent mechanical theorem-for-theorem baseline parity**:

- **Independent kernel-checked baseline parity gate (elaborated obligation equivalence + ASCII hygiene):**
  - Because additive `namespace AlienNative` leaves top-level `M.<fn>` AND legacy `M.<fn>_typed` 100% intact inside each `*TypedExtracted` module, EVERY pilot proof file can be written in pure ASCII (using `<=`, `/\`, `<->`, `->`, passing `check-oss-hygiene.aln` cleanly with zero non-ASCII bytes!) while proving the **EXACT elaborated Lean type** of every frozen baseline public theorem!
  - **Clean-scope kernel check (eliminating both helper-mutation AND section-variable shadowing holes):** Neither source-token comparison nor definition hashing alone prevents a pilot proof from declaring a local `variable fseBaseline` or shadowing helper names to change a theorem's elaborated type. Instead, `run_verify.aln`'s parity gate (wired into `make verify-typed-pilot`) generates and compiles a clean, variable-free Lean check module (`_ParityCheck`) that:
    1. Imports the pilot proof module (`F32MathTypedPilot` / `ZstdFseTypedPilot` / `AlienDbTypedPilot`) alongside the frozen baseline's independently bound model definitions (pinned verbatim from the baseline proof file in a dedicated baseline-owned namespace, completely outside the pilot file's scope!);
    2. For every public theorem `thm` in the frozen baseline obligation set (`18` in `F32MathProof.lean`, `43` in `ZstdFseHuffContract.txt`, `68` in `AlienDbExtractedContract.txt`), asserts via Lean's kernel (`example : <exact baseline elaborated type with declared module substitution> := @<PilotMod>.<thm>`) that the compiled pilot theorem has the EXACT elaborated type against the independently bound baseline model helpers!
    3. Pins TWO negative self-tests in `run_verify.aln --summary-selftest`: (a) mutating a model helper (`fseBaseline -> 0`), AND (b) introducing a section `variable fseBaseline` that shadows the helper name to redirect the conclusion to `Fin 1`, confirming Lean's kernel rejects BOTH!
- **Pilot 1: `lib/f32_math.aln` (baseline `F32MathProof.lean`: `1,037` LOC, `12` non-recursive roots, `1/12` `_typed`, `180` `AVal.` hits, `40` total / `18` public theorems):**
  - Manifest key: `"F32MathExtracted"` (`@manifest-slice:bench/verify/f32_math/f32_math_roots.txt`) with `--typed --import-prelude` -> `bench/verify/typed_pilot/F32MathTypedExtracted.lean` (`12/12` native `M.AlienNative.*` defs over `UInt64`/`Int`/`Int64`/`Bool` + `fixnump` + automatic compositional `AVal` bridges for all self-guarded roots, asserted present by test).
  - Pilot proof: `bench/verify/typed_pilot/F32MathTypedPilot.lean` (pure ASCII) proves all `18` baseline public theorems (verified by the clean-scope `_ParityCheck` kernel gate!) using `M.AlienNative.*_aval_bridge` + `AlienTypedPrelude` + `AlienSimp`.
- **Pilot 2: `lib/zstd_huff.aln` / `lib/zstd_fse.aln` (baseline `ZstdFseHuffProof.lean`: `1,779` LOC, `23` roots, `11/23` `_typed`, `2` structs, `245` `AVal.` hits, `64` total / `43` public theorems):**
  - Manifest key: `"ZstdFseExtracted"` (`@manifest:bench/verify/zstd/zstd_roots.txt`) with `--typed --import-prelude` -> `bench/verify/typed_pilot/ZstdFseTypedExtracted.lean`.
  - Exact production loop & op inventory: `2` real recursive loops: `compress_bytes_le_tail` (Class 4 `fx-` countdown over `Array UInt8` `str` `aCharCodeAt` -> fuel-free `M.AlienNative.compress_bytes_le_tail`, with its 2-hop wrappers `compress_bytes_le` and `zstd_fse_bits_at` using `aBytesU16At`/`aBytesU32At`/`aLen`; automatic bridge cleanly omitted due to caller read-span invariant `0 <= p /\ p + n <= s.size`, bridged conditionally in the pilot proof via `AlienTypedPrelude`!) and `step_to` (can diverge on valid `step = 0` inputs -> intentionally omitted from `M.AlienNative`, exercising fail-closed omission), plus boxed constant LUT vectors `#(...)`, `u8-vec`/`i32-vec` -> `Array UInt8`/`Array Int32`, and `2` structs.
  - Pilot proof: `bench/verify/typed_pilot/ZstdFseTypedPilot.lean` (pure ASCII) proves all `43` baseline public theorems (verified by the clean-scope `_ParityCheck` kernel gate against independently bound baseline model helpers!); `step_to_returns_in_bounds` stays explicitly in the legacy-only bucket (counted honestly in the benchmark breakdown) because `step_to` is omitted from `M.AlienNative`.
- **Pilot 3: `lib/db/*.aln` (baseline `AlienDbExtractedProof.lean`: `1,643` LOC, `56` roots, `48/56` `_typed`, `2` raw `i64` structs `ShardRange` and `DanRoute`, `191` `AVal.` hits, `116` total / `68` public contract theorems in `AlienDbExtractedContract.txt`):**
  - Extraction driver: exact `rv-db-extraction` 11-module driver (`run_verify.aln:4335`) with `--typed --import-prelude` -> `bench/verify/typed_pilot/AlienDbTypedExtracted.lean`.
  - Exact production loop & op inventory: `3` real fuel-indexed recursive loops (`check_disjoint_against`, `route_for`, and `route_gid`: Class 6 structural list recursion -> fuel-free `M.AlienNative.*`; note `route_gid` omits the unconditional automatic fuel bridge because comparing `fx=` on raw `DanRoute.gid` requires per-element `alienInFix61I64 r.gid`, proved conditionally in the pilot via `AlienTypedPrelude`!), while `move_ranges` is non-recursive (returning `(? (tuple i64 i64 i64 i64))` lowered via `Option` + flat `aOfTuple4` + internal dotted pairs `aOfPair`, pinned by a dedicated `move_ranges` bridge test!).
  - Exact handling of out-of-`Int64` baseline domains (`alnr_route_gid_spec`): `AlienDbExtractedContract.txt:364` constrains only `gid` while allowing arbitrary `Int` fields such as `port = 2^63` outside `Int64`. Rather than strengthening any frozen premise, `AlienDbTypedPilot.lean` (pure ASCII) proves the EXACT `68` frozen contract theorems (verified by the clean-scope `_ParityCheck` kernel gate against independently bound baseline helpers!): using `M.AlienNative.*_aval_bridge` / conditional `M.AlienNative.*` bridges on all `Int64`-embeddable theorems, and explicitly retaining a legacy `AVal` proof (or out-of-`Int64` branch split) for `alnr_route_gid_spec` and counting that mixed/legacy-only proof LOC transparently in the benchmark!
- **Unit/differential witnesses for all 6 loop classes:** Every loop class not occurring in the 3 production pilots (`Nat.fold`, `Array.foldl`, Class 3 countup `Int`/`Int64`/`fx+`, Class 5a/5b half-open & inclusive binary search, Class 6 clear-LSB/logical-shift/division, plus negative overflow/underflow/dynamic-shift/non-terminating/mutual-decrement/final-edge-`aIn61` tests) is mechanically tested end-to-end on Lean `4.36.0` in `tests/lean_typed/loop_wf_test.aln`!

### Registration, Provenance & Transparent Measurement Protocol

- Register `AlienTypedPrelude` (`'support-lib`), `AlienSimp` (`'tactic-pack`), and all `3` pilot extracted + proof modules in `bench/verify/run_verify.aln` (`rv-crypto-modules`, `rv-import-root-allowed-p`, `rv-required-theorems`, clean-scope `_ParityCheck` elaborated obligation verification, `rv-check-extracted-shadowing`, and `rv-crypto-regen` with baseline-manifest-key + `--typed` support).
- Register `bench/verify/typed_pilot/` freshness checks in `bench/verify/check-lean-extraction.aln` and add `-- @alien-proof: extracted` provenance headers checked by `bench/verify/rv_provenance.aln`.
- Wire `verify-typed-support` (Wave 1) and `verify-typed-pilot` (Wave 3) into `Makefile` `verify:`, and update `docs/cli-and-tooling.md` and `docs/verification-and-security.md` (per `docs/agents/docs.md:36`). Note: `tools/ci/multi-target.yml` picks up new targets through `make verify`, while `.github/workflows/multi-target.yml` currently has no Lean job; local `make verify VERIFY_JOBS=16` and `make verify-typed-pilot` serve as the active release gates.
- Publish exact metrics in `bench/verify/typed_pilot/README.md` (pure ASCII, bulleted list, zero tables), reporting separately on the exact frozen baseline obligation set: baseline vs pilot total LOC, extraction-dependent theorem LOC broken down into **native-bridged, mixed, and legacy-only** proof LOC, abstract-model theorem LOC, compatibility-corollary LOC, amortized shared `AlienTypedPrelude`/`AlienSimp` LOC, generated `*TypedExtracted` LOC, fallback omission counts, and matched Lean `4.36.0` CLI wall time (`ms`, including elaboration + kernel check).

## 8. Wave Plan, File Ownership & Verification Matrix

- **Wave 1 (Shared Proof Library `AlienTypedPrelude.lean` + `AlienSimp.lean` + Scanner/Provenance Wiring):**
  - Files owned: `bench/verify/AlienTypedPrelude.lean`, `bench/verify/AlienSimp.lean`, `bench/verify/run_verify.aln` (`'support-lib`/`'tactic-pack` kinds, canonical-path `AlienSimp.lean`-only 4-macro gate in `rv-run-verify-acr-file` and `rv-crypto-build-module`, negative tests in `--summary-selftest`), `bench/verify/rv_provenance.aln` (`support-lib-manifest`), `Makefile` (`verify-typed-support` wired into `verify:`), `tests/lean_typed/prelude_simp_test.aln` (prints `[SKIP]` if `lean` is unavailable per `AGENTS.md`, plus parses `AlienTypedPrelude.lean` to sync its public-symbol manifest), `tools/xa_run_tests.aln` (`<= 15` LOC wiring `tests/lean_typed/`).
  - Gates: Lean `4.36.0` `-DwarningAsError=true` on both modules, `run_verify.aln --summary-selftest`, `make verify-typed-support`, `make verify-provenance`, `make check-lean-extraction`, `make verify VERIFY_JOBS=16`, `make check-test-hygiene`.
- **Wave 2 (Parallel Lanes with Disjoint File Ownership: `--typed` Native Emitter + Loop/WF Lowering):**
  - **Lane B (`xa_lean_typed_native.aln` + CLI/pipeline/min-heap Kahn hooks):**
    - Files owned: `tools/lean/xa_lean_typed_native.aln` (`<= 780` LOC), `tools/xa_lean.aln` (`<= 30` LOC), `tools/lean/xa_lean_prelude.aln` (`<= 45` LOC: `O(V + E)` already-ordered fast path + source-index-keyed binary min-heap Kahn worklist for `xal-topo-sort-loop` with source-order cyclic remainder fallback), `tools/lean/xa_lean_pipeline.aln` (`<= 35` LOC: refinement side-map before `xal-t21-refine-desugar`, indexed root lookup, `--typed` dispatch), `tools/lean/xa_lean_contracts.aln` (`<= 35` LOC: `M.AlienNative` namespace + declaration-level collision reservation), `tools/lean/xa_lean_traits.aln` (`<= 20` LOC: `--typed` self-tests), `tests/lean_typed/typed_native_test.aln` (`[SKIP]` when `lean` missing; includes `use_dep, dep, independent` and mutual-pair cycle byte-golden order tests, reverse-chain scaling test, `(struct native ...)` and `(struct alien-typed-prelude ...)` positive tests, `(struct alien-native ...)` negative test, singleton `(tuple i64)` and `move_ranges` flat-tuple bridge tests, and one-sided `(<= x 255)` non-narrowing test).
    - Exports a single clean hook `(xal-loop-wf-try-emit ...)` stubbed until Lane C merges.
  - **Lane C (`xa_lean_loop_wf.aln`, strictly disjoint files):**
    - Files owned: `tools/lean/xa_lean_loop_wf.aln` (`<= 420` LOC), `tests/lean_typed/loop_wf_test.aln` (`[SKIP]` when `lean` missing; covers Classes 1-6, `Nat.fold_add` left-peel, multi-hop wrapper fuel propagation, and negative overflow/underflow/dynamic-shift/non-terminating/mutual-decrement tests).
  - **Merge B + C:** Add `xa_lean_typed_native.aln` and `xa_lean_loop_wf.aln` to `Makefile` `LEAN_MODULES`, rebuild `build/alien-lean`, run `alien-fmt --check`, Phase 0 (`build/alien-test --only 0`), `build/alien-lean --self-test --lean <4.36.0>`, all `tests/lean_typed/*` on Lean `4.36.0`, and verify `size.tools.loc <= 520,009` via `make check-perf-guard-quick`.
- **Wave 3 (Parallel 3-Module Empirical Pilot, Provenance Wiring & Docs):**
  - Three parallel workers on disjoint files under `bench/verify/typed_pilot/`:
    - Worker 1: `F32MathTypedExtracted.lean` + `F32MathTypedPilot.lean` + `F32MathTypedPilotContract.txt`
    - Worker 2: `ZstdFseTypedExtracted.lean` + `ZstdFseTypedPilot.lean` + `ZstdFseTypedPilotContract.txt`
    - Worker 3: `AlienDbTypedExtracted.lean` + `AlienDbTypedPilot.lean` + `AlienDbTypedPilotContract.txt`
  - Integration: register all three in `bench/verify/run_verify.aln`, `bench/verify/check-lean-extraction.aln`, `bench/verify/rv_provenance.aln`, `Makefile` (`verify-typed-pilot` wired into `verify:`), `bench/verify/typed_pilot/README.md`, `docs/cli-and-tooling.md`, and `docs/verification-and-security.md`.
  - Gates: `make verify-typed-pilot`, `make verify-f32-math`, `make verify-zstd`, `make verify-db`, `make verify-provenance`, `make check-lean-extraction`, `./tools/scripts/sync-doc-links.aln --check`.
- **Wave 4 (Unanimous 3-LLM Code Review, Full Gates & Landing):**
  - Unanimous 3-LLM adversarial code audit (`0C/0H/0M`) over the combined diff.
  - Full `make verify VERIFY_JOBS=16`, `make check-lean-extraction`, `make check-test-hygiene`, `make check-perf-guard-quick`, `make check-pre-push`, and `tools/scripts/check-oss-hygiene.aln` (`STRICT_IP_HITS=0`, zero non-ASCII bytes).
  - Push fast-forward to `origin/main` after all gates pass.
