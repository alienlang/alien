# Native Unboxed 64-Bit Wrapping Arithmetic (`u64` / `i64` ALU) Design

Status: draft v3, under design review (incorporates Round 1 and Round 2 adversarial design and implementation audit fixes).

## 1. Motivation and Root Cause

Alien's tagged value representation (`val`) reserves 3 low tag bits for GC scanning, giving signed 61-bit immediate fixnums (`n << 3`, range `[-2^60, 2^60 - 1]`) and heap-allocated arbitrary-precision BigInts (`tag 6`, header kind `48`) outside that range (see [`docs/air.md`](../../air.md#4-value-model)). While 61-bit fixnums work well for indices, lengths, and counters, 64-bit hashing, PRNGs, checksums, binary wire formats, and 128-bit fixed-point or decimal arithmetic all require full 64-bit unsigned wrapping arithmetic (`mod 2^64`), 64-bit rotates, and 64x64->128 widening multiplies.

Before this design, pure Alien programs had only two options for 64-bit wrapping workloads:

- **Generic exact arithmetic (`+`, `*`, `mod`)**: promotes every intermediate value `>= 2^60` to a heap-allocated 2-limb BigInt (100x+ slower than native C++20 `-O3`, heavy nursery churn).
- **Manual split-limb fixnum emulation (`(lo32, hi32)` or `(lo60, hi4)` + `fxmulhi`)**: avoids BigInt allocation but expands every 64-bit multiply, add, shift, and rotate into 14 to 74 tagged fixnum instructions (versus 1 to 19 native 64-bit instructions in C++20 `-O3`), and forces `bytes-u64-at` and `i64-vec-ref` to branch to cold BigInt allocation on 15/16 of uniformly distributed 64-bit words.

Across five representative 64-bit workloads in [`bench/u64/u64_bench.aln`](../../../bench/u64/u64_bench.aln) (`SplitMix64`, `TwangMix64`, `MurmurHash64A`, pure-Alien 4-lane `xxHash64`, and 128-bit multiply-accumulate), this split-limb tax leaves pure Alien `3.7x` to `39.5x` slower than native unboxed 64-bit arithmetic on x86-64.

## 2. Design Principles and Option Evaluation

AIR-L already models raw, untraced 64-bit scalar registers (`i64`) and already implements all native machine integer ops (`l.add`, `l.sub`, `l.mul`, `l.umulh`, `l.add.c`, `l.sub.c`, `l.and`, `l.or`, `l.xor`, `l.not`, `l.shl`, `l.shr`, `l.sar`, `l.udiv`, `l.urem`, `l.bswap`, `l.eq`, `l.ult`..`l.uge`), 64-bit rotate idiom recognition (`xa-air-rotl-match` -> 1-insn `ror` on x86-64 and `EXTR` on AArch64), and 64x64->128 widening multiply fusion (`xa-be-x64-try-mul-mulh` -> 1-insn `mul r64` on x86-64).

We evaluated two architectures for exposing unboxed 64-bit wrapping arithmetic to Alien programs:

- **Option A (Selected): Pure `u64` Builtins Over Exact Integers (`int`) + AIR-H to AIR-L Raw `i64` SSA Unboxing**
  - **Language value model**: every `u64` operation accepts exact integers (`int`: fixnum or BigInt) reduced modulo `2^64` and returns a canonical exact integer in `[0, 2^64 - 1]` (a tag-0 fixnum when `< 2^60`, or a canonical 2-limb positive BigInt when `>= 2^60`).
  - **Zero new heap kinds, zero new AIR opcodes**: GC, `equal`, `=`, `str`, `format-sexp`, `parse-lisp`, `map`, `vec`, `alien-eval`, and `alien-lean` require no new heap tag or value tag; 64-bit integer literals (`11400714819323198485`, `13787848793156543929`, etc.) already parse and type-check as `int` (`i64 <: int` seamlessly accepts loop counters and fixnum constants without casts).
  - **Raw `i64` vreg propagation**: AIR-H to AIR-L keeps `u64` results, 64-bit integer constants, `bytes-u64-at`, `bytes-i64-at`, `i64-vec-ref`, `f64->bits`, `let`/`if` joins, and loop-carried accumulators in raw untraced `i64` SSA virtual registers, materializing a `val` only when a value truly escapes to a polymorphic `val` context (mirroring `f64` box elision in `src/xa_air_lower_h2l_flow.aln`).
  - **Cumulative AIR growth (vs baseline `aaba77f8`)**: `+0` AIR-H opcodes, `+0` AIR-L opcodes (`207 -> 207`, `+0.00%`); `+188` net LOC across `src/xa_air*.aln` excluding generated templates (`+0.11%` of `168,304` baseline LOC); `+1,239` net LOC in `src/xa_comp_word.aln` (Pass A/B unboxing and inline lowering); combined AIR plus H-to-L lowering growth is `+1,427` net LOC (`+0.84%` of `169,488` baseline LOC), well inside the `<= +20%` cumulative AIR growth budget (full mechanical breakdown in §6.3).
- **Option B (Rejected): New Boxed Heap Kind (`u64` tag-5 subtag) and Distinct Scalar Type**
  - Requires a new heap subtag in `xa-air-kind-info`, GC/equality/formatting/serialization/reader support, new typechecker and trait rules across 30+ compiler and tool modules (including 10 `alien-render` targets), explicit casts between `u64` and `i64`/`int`, and new literal suffixes.
  - Yields zero extra runtime speed inside loops compared to Option A because both lower to identical raw `i64` SSA vregs in AIR-L.

## 3. Public Surface Contract (25 Pure Builtins)

All 25 builtins are pure (`--caps none`, zero side effects), reserved in the builtin namespace (verified zero collisions across `src/`, `lib/`, `tools/`, `tests/`, and `examples/`), accept exact integers (`int`, where `i64 <: int`), and raise `Expected integer` on non-integer arguments (identical to `bytes-u64` and `bytes-xxh64`). Division and remainder trap `div0` (`Division by zero`) when `(b mod 2^64) == 0` (including `0`, `2^64`, and `-2^64`). Let `u(x) = x mod 2^64` in `[0, 2^64 - 1]`.

- **Coercion and signed bitcast (1 arg):**
  - `(u64 x)` -> `int`: returns `u(x)` in `[0, 2^64 - 1]`.
  - `(u64->i64 x)` -> `int`: reinterprets `u(x)` as signed two's-complement 64-bit integer in `[-2^63, 2^63 - 1]` (enabling zero-box stores into `i64-vec-set` for full-range 64-bit words).
- **Wrapping arithmetic and widening (2 args):**
  - `(u64+ a b)` -> `int`: `(u(a) + u(b)) mod 2^64` (`l.add`).
  - `(u64- a b)` -> `int`: `(u(a) - u(b)) mod 2^64` (`l.sub`).
  - `(u64* a b)` -> `int`: `(u(a) * u(b)) mod 2^64` (`l.mul`).
  - `(u64-mulhi a b)` -> `int`: `floor((u(a) * u(b)) / 2^64)` (`l.umulh`; fuses with adjacent `(u64* a b)` into one `mul r64` on x86-64 via `xa-be-x64-try-mul-mulh`).
  - `(u64-div a b)` -> `int`: `floor(u(a) / u(b))`, traps `div0` if `u(b) == 0` (`l.udiv`, strength-reduced to `l.umulh` magic multiply on nonzero constant divisors by `src/xa_air_opt_airl_a.aln`).
  - `(u64-rem a b)` -> `int`: `u(a) mod u(b)`, traps `div0` if `u(b) == 0` (`l.urem`).
- **Unsigned carry-out and borrow-out (2 args, always fixnum `i64` in `{0, 1}`):**
  - `(u64-add-carry a b)` -> `i64`: `1` if `u(a) + u(b) >= 2^64`, else `0` (`l.add.c` + `l.zext`).
  - `(u64-sub-borrow a b)` -> `i64`: `1` if `u(a) < u(b)`, else `0` (`l.sub.c` + `l.zext`).
- **Bitwise and byte-swap (1 or 2 args):**
  - `(u64-and a b)`, `(u64-or a b)`, `(u64-xor a b)` -> `int` (`l.and`, `l.or`, `l.xor`).
  - `(u64-not a)` -> `int`: `(~u(a)) mod 2^64` (`l.not`).
  - `(u64-bswap a)` -> `int`: reverses the 8 bytes of `u(a)` (`l.bswap`).
- **Shifts and rotates (2 args, shift count masked mod 64):**
  - `(u64-shl a k)` -> `int`: `(u(a) << (u(k) mod 64)) mod 2^64` (`l.shl`).
  - `(u64-shr a k)` -> `int`: logical right shift `floor(u(a) / 2^(u(k) mod 64))` (`l.shr`).
  - `(u64-sar a k)` -> `int`: arithmetic right shift of signed 64-bit `a`, returned as unsigned `[0, 2^64 - 1]` (`l.sar`).
  - `(u64-rotl a k)`, `(u64-rotr a k)` -> `int`: 64-bit bitwise rotate left/right by `u(k) mod 64`. Constant counts `1..63` emit the 3-instruction `l.shl`/`l.shr`/`l.or` idiom lowered to 1 instruction on all three architectures (`ror r64, imm8` on x86-64, `ror xd, xn, #imm` (`EXTR`) on AArch64, `i64.rotl` (`0x89`) on Wasm32). Dynamic counts emit `(a << (k & 63)) | (a >>> ((-k) & 63))`, which is branch-free and exact for all `k` including `k == 0` because AIR-L and Wasm mask shift counts modulo 64.
- **Unsigned comparisons (2 args, `bool`):**
  - `(u64= a b)`, `(u64< a b)`, `(u64<= a b)`, `(u64> a b)`, `(u64>= a b)` -> `bool` (`l.eq`, `l.ult`, `l.ule`, `l.ugt`, `l.uge` + `l.select`, fused with `br` into `cmp + jcc`).

### 3.1 Carry/Borrow Contract Evaluation and Multi-Limb Idioms

We explicitly evaluated a 3-argument multi-value carry-in form `(u64-adc a b cin) -> (values sum cout)` versus the 2-argument carry-out-only primitives `(u64-add-carry a b)` and `(u64-sub-borrow a b)`:

- **Why carry-out-only scalar primitives are selected for Wave 1**:
  - Alien's first-class closure ABI (`call.clo` / `apply`) returns a single `val` unless invoked via `mv-call`. A multi-value builtin would either reject first-class `apply` or require a heap-allocated 2-tuple in closure/boxed fallback, breaking uniform builtin closure symmetry.
  - Scalar `(u64+ a b)` + `(u64-add-carry a b)` mirrors `(u64* a b)` + `(u64-mulhi a b)` cleanly across direct calls, `apply`, `alien-eval`, and Lean 4, with zero multi-value ABI changes.
  - Renaming from `u64-addc`/`u64-subb` to `u64-add-carry` and `u64-sub-borrow` eliminates ambiguity with 3-argument carry-in machine mnemonics (`adc`/`sbb`).
- **Canonical 128-bit and N-limb idioms**:
  - 128-bit accumulation (`(lo, hi) += (plo, phi)`): `nlo = (u64+ lo plo)`, `c = (u64-add-carry lo plo)`, `nhi = (u64+ (u64+ hi phi) c)`.
  - N-limb addition with carry-in `cin` in `{0, 1}`: `s0 = (u64+ a b)`, `c0 = (u64-add-carry a b)`, `s1 = (u64+ s0 cin)`, `c1 = (u64-add-carry s0 cin)`, `cout = (fxor c0 c1)` (exact because `u(a) + u(b) + cin <= 2^65 - 1`, so at most one of `c0`, `c1` can be `1`).
  - N-limb subtraction with borrow-in `bin` in `{0, 1}`: `d0 = (u64- a b)`, `b0 = (u64-sub-borrow a b)`, `d1 = (u64- d0 bin)`, `b1 = (u64-sub-borrow d0 bin)`, `bout = (fxor b0 b1)`.
- **Optimizer guarantee and Wave 2 carry-in extension**:
  - Wave 1 guarantees `l.add.c` / `l.sub.c` lower branch-free (`add + setb` / `sub + setb` on x86-64; `adds + cset hs` / `subs + cset lo` on AArch64) and box directly as tag-0 fixnums (`0` or `1`) with zero call.
  - Wave 2 fuses `(l.add a b)` + `(l.add.c a b)` + `(l.add hi carry)` into single-chain `add + adc` (x86-64) / `adds + adc` (AArch64) matching the existing `l.mul` + `l.umulh` widening fusion pattern. If a 3-arg multi-value `u64-adc`/`u64-sbb` is later added for N-limb crypto/bigint code, its carry-in parameter `cin` is strictly defined as exact integer `0` or `1` (raising `Range error` otherwise, never silently reduced mod 2).

### 3.2 Zero-Box Interop Domain Soundness Invariant and Static Type Update

- **Domain soundness invariant**: *an unboxed consumer may skip only the domain checks guaranteed by its producer kind.* `u64-unbox-map` distinguishes canonical `[0, 2^64 - 1]` entries (`'canon`, stored as bare string vreg) from signed `[-2^63, 2^63 - 1]` entries (`'signed`, stored as `(vreg . 'signed)`):
  - **`'canon` producers (`[0, 2^64 - 1]`)**: all unsigned `u64` ops (`u64`, `u64-not`, `u64-bswap`, `u64+`..`u64-rotr`), selected `u64` block parameters, `bytes-u64-at` (on proven `str`), and `f64->bits` (on proven `f64`).
  - **`'signed` producers (`[-2^63, 2^63 - 1]`)**: `u64->i64`, `bytes-i64-at` (on proven `str`), and `i64-vec-ref` (on proven `i64-vec`).
  - **Mod-`2^64` and `[-2^63, 2^64 - 1]` consumers** (all 25 `u64` ops, `strbuf-push-u64!`, `i64-popcnt`, `i64-ctz`, `i64-clz`): accept both `'canon` and `'signed` via `xa-word-u64-lookup`.
  - **Unsigned range-checked consumer (`bits->f64`, requires `[0, 2^64 - 1]`)**: accepts ONLY `'canon` entries via `xa-word-u64-lookup-canon`; `xa-word-u64-scan-elide` forces any `'signed` producer (`u64->i64`, `bytes-i64-at`, `i64-vec-ref`) feeding `bits->f64` to stay boxed so negative values execute the standard checked path and raise `bits->f64 expects an integer from 0 to 18446744073709551615` identically across x86-64, AArch64, Wasm32, `alien-eval`, and Lean 4.
  - **Signed range-checked consumer (`i64-vec-set`, requires `[-2^63, 2^63 - 1]`)**: accepts ONLY `'signed` entries via `xa-word-u64-lookup-signed` (preserving exact signed range errors on uncast `u64 >= 2^63`).
- **Static type widening of `i64-vec-set` (`src/xa_comp_types.aln`)**: the value argument (argument 2) of `i64-vec-set` is widened from `i64` (61-bit fixnum) to `int` (exact integer) so `(i64-vec-set v i (u64->i64 x))` type-checks cleanly; values outside `[-2^63, 2^63 - 1]` remain rejected at runtime with `i64-vec` range errors.
- **First-class closures**: all 25 builtins have `rt_b_u64_*` Alien-S v2 runtime fallbacks in `src/xa_air_rt_w1_data.aln` and on-demand `rt_clo_u64_*` descriptors in `src/xa_air_rt_link.aln`, supporting `(apply u64+ xs)` and higher-order usage.

## 4. AIR-H to AIR-L Legalization and Unboxing Architecture

All new analysis and lowering lives in Section 5 of `src/xa_comp_word.aln` with thin hooks in `src/xa_air_lower_h2l.aln`, `src/xa_air_lower_h2l_flow.aln`, `src/xa_air_lower_h2l_ops.aln`, `src/xa_air_lower_tvec.aln`, and `src/xa_air_lower_mod.aln`. Functions without `u64` calls skip both passes in a single linear pre-scan with zero allocation.

### 4.1 Closed-World Exact-Integer Guard Elision

In `src/xa_air_lower.aln` and `src/xa_air_lower_mod.aln`, `"int"` is added to the closed-world kind lattice (`fix <: int`, `bigint <: int`, `int <: number`), and `xa-word-u64-cw-rt-kind` reports `"int"` for all `u64` arithmetic/bitwise/shift/rotate builtins plus `bytes-u64-at`, `bytes-i64-at`, `f64->bits`, `bytes-xxh64`, and `i64-vec-ref`. Private `def-` helpers typed `(h int) -> int` (including loops with pass-through `int` parameters verified by `passthru-loop` in `tests/regress/codegen/u64_alu_test.aln`) elide redundant `(h.is fix || h.is bigint)` tag checks on call sites and back-edges while preserving all entry guards on public `def` functions.

### 4.2 Compile-Time 64-Bit Constant Materialization

In `src/xa_air_lower_h2l.aln`, `xa-air-h2l-build-data-kinds` indexes every interned `"bigint"` module datum with its signed two's-complement 64-bit value under `"$i:<label>"` and canonical `[0, 2^64 - 1]` flag under `"$u:<label>"`. During `u64` operand unboxing, any 64-bit hash constant becomes a direct AIR-L `(imm-i C)` operand (zero BigInt load or tag check), and `xa-air-opt-l-hoist-imm64-fn` (`src/xa_air_opt_loop_bw.aln`, extended to cover `l.add`/`l.sub`/`l.xor` alongside `l.mul`/`l.mulh`/`l.umulh`, hoisting up to 4 constants per natural loop) lifts loop-invariant 64-bit constants once into preheader registers.

### 4.3 Pass A: Gated One-Iteration Entry Peel (`xa-word-u64-peel-entry`)

In AIR-H, a self-tail-recursive function without entry guards uses `block 0` (`entry`) directly as its `loop-header`, whose parameter types are fixed by the function's `val` calling convention. Peeling 1 iteration of small (`<= 16` blocks), handler/arena/case/`wproof`-free, `block 0` self-loops that carry at least one canonical `u64` back-edge parameter turns `block 0` into a one-time entry preheader and clones `blocks[0..nb-1]` into a non-entry `loop-header` block `nb`:

- **Transformation invariants and proof obligations**:
  - **0-iteration identity**: on 0 iterations, control returns directly from `block 0` with the original untouched `val` (preserving negative inputs, non-canonical BigInts, `eq` pointer identity, and exact error order without premature unboxing).
  - **Iteration-0 trap ordering**: iteration 0 executes the exact original instruction sequence in `block 0..nb-1`, validating and unboxing entry `val` operands at their original evaluation sites before jumping into cloned `loop-header` block `nb`, whose incoming edges are 100% canonical `u64`.
  - **Profitability gate (`xa-air-h2l-fn-core`)**: if Pass B selects zero unboxed `u64` block parameters in the peeled function (`(null up)`), H-to-L discards the peel and lowers the original unpeeled `fn-base` directly, guaranteeing zero wasted code duplication.

### 4.4 Pass B: Block-Parameter Unboxing, Exit Materialization, and `eq`-Identity Closure

Mirrors `xa-air-h2l-fp-select` over two cold H2L state slots (`12: u64-unbox-map`, `13: elide-u64-set`):

- **Greatest-fixpoint block-parameter selection**: selects non-entry, non-handler `"val"` parameters (disjoint from `fp-conv`) whose every incoming edge passes a `'canon` producer (`def-blk <= src-blk`), canonical `[0, 2^64 - 1]` constant, or another selected parameter, and whose every use is an inline unboxed consumer (`'u1`, `'u2`, `'b2f`, `'push` arg 2), an edge to another selected parameter, a single-value `ret`, or a boxed use inside an exit-region block `er[bname]` (keyed by block name, running at most once per call and never re-entering any loop).
- **One-box-per-value `eq`-identity invariant (`xa-word-u64-ev-bad` + `xa-word-u64-eq-fix`)**:
  - `xa-word-u64-ev-bad` runs the box-event ancestry and loop may-alias analysis (passing empty `mat` to `fp-rdeps` and empty `ercs` to `fp-mat-bad` because `u64` parameters carry no memo box). Any two box events reachable on one path (whether in the same exit block, e.g., one producer feeding `(list p1 p2)`, or across exit blocks `E -> F`, e.g., `(cons p nil)` in `E` and join `q` in `F`) that can share an unboxed origin disqualify the clashing parameter or producer (`bad` / `mbox`).
  - `xa-word-u64-eq-fix` iterates `must-box` (seeded with `mbox`) and `eq`-edge pruning to fixpoint: every parameter `p` in `need` (reaching `mat` or `r1`) may receive incoming edges ONLY from `'fix` constants (`< 2^60`, immediate `eq`), other kept parameters, or elided `'canon` producers (strictly absent from `must-box`, so no external boxed alias exists). Static `>= 2^60` BigInt datums (`'big`) and non-elided producers are rejected for box-reaching parameters so `(eq r k)` and `(eq r x)` always hold identically to `alien-eval`.
  - Within a single exit block `E`, `xa-word-u64-mat-blk` materializes each `p` in `umat[E]` once at block entry via `rt_w1d_u64_to_val` and binds `p -> box_p` in `subst`, so multiple uses such as `(list p p)` or boxed use plus same-block `(ret p)` share the single box.
- **Allocation and trap-ordering semantics**: eliding intermediate boxes inside loops and deferring materialization to exit-region `rt_w1d_u64_to_val` strictly reduces total heap allocations (`<= 1` box per exiting value versus `N` boxes). `rt_w1d_u64_to_val` never raises type, bounds, or `div0` traps (only OOM on heap exhaustion, which could equally occur on the original loop's allocations), so observable error ordering around intervening traps in an exit block (e.g., `(let ((y (car bad))) (list p y))`) is preserved.
- **Zero-branch fixnum boxing**: results provably `< 2^60` (`u64-add-carry`, `u64-sub-borrow`, `u64-and` with constant mask `< 2^60`, `u64-shr` with constant count `>= 4`) box directly via `l.shl 3` + `l.fix.word (attr tag0 t)` with zero branch and zero call.

### 4.5 Multi-Target Backend Support

- **x86-64 (`src/xa_be_x64*.aln`)**: uses existing `l.add`..`l.bswap`/`l.add.c`/`l.sub.c`, `xa-be-x64-try-rotate` (`ror r64, imm8`, op 183), and `xa-be-x64-try-mul-mulh` (`mul r64` widening fusion). Zero backend changes required.
- **AArch64 (`src/xa_be_a64*.aln`)**: uses existing `add`..`rev`/`adds`/`subs` and `xa-be-a64-try-rotate` (`ror-i64` = `EXTR`). Zero backend changes required.
- **WebAssembly (`src/xa_be_wasm_vec.aln`)**: adds `rt_w1d_u64_to_val` / `rt_b_u64*` to `has-big` tree-shaking discovery and adds a 25-line `xa-be-wasm-rotl-pair` peephole in `xa-be-wasm-push-alu` lowering `(l.or|l.xor|l.add (l.shl x k) (l.shr x (64-k)))` directly to single-byte Wasm `i64.rotl` (`0x89`).

## 5. Safety Argument, Cross-Target Parity, and Formal Proof Plan

### 5.1 Memory Safety, GC Soundness, and Standalone Verifier Policy (AIR Rules R1-R4, P1)

- Raw `i64` values live exclusively in untraced raw GPRs and raw stack slots; they never enter GC-scanned slots, root registers, `mv-roots`, closures, containers, or boxed `val` ABI arguments (R1, R2).
- `rt_w1d_val_to_low_u64` and `rt_b_u64_{add_carry,sub_borrow,eq,lt,le,gt,ge}` are `nogc` (never allocate or move heap objects) and registered across `xa-word-rt-nogc-p`, `tools/ir_verify/xa_irv_core.aln`, `tools/ir_verify/xa_irv_a64_csp.aln`, and `tools/ir_verify/xa_irv_a64_csp_bind.aln`.
- `rt_w1d_u64_to_val` and `rt_w1d_i64_to_val` are treated conservatively as GC-capable safepoints; RA roots all live `val`s across them per R1-R4.
- **Standalone Tier-A and Tier-B (`--strict-unpriv`) verifier wiring**:
  - `tools/ir_verify/xa_irv_mir_policy.aln`: registers `rt_w1d_u64_to_val`, `rt_w1d_i64_to_val`, and `rt_w1d_val_to_low_u64` in `xav-amir-rt-core-allow-p` (arity `1`), registers all 25 `rt_b_u64*` arities in `xav-amir-rt-arity-b-hi`, and enforces tagged-`val` input provenance on `rt_w1d_val_to_low_u64` and all 25 `rt_b_u64*` routines in `xav-amir-rt-val-arg-n`.
  - `tools/ir_verify/xa_irv_core.aln`: registers `rt_w1d_val_to_low_u64` in `xav-rt-i64-unbox-p` so its raw `i64` return is tracked as `vk == 2` (`'raw`).
  - `tools/ir_verify/xa_irv_air.aln`: registers all 25 `u64` builtins in `xav-air-builtin-clo-names` for `h.clo.new` verification.
  - **Fail-closed verifier unit tests**: `air-mir-neg-u64-unbox-raw-root` (rejects raw return of `rt_w1d_val_to_low_u64` stored in a GC-root slot across `rt_b_cons`), `air-mir-neg-u64-raw-to-val-arg` (rejects passing raw `i64` back into `rt_w1d_val_to_low_u64`), plus Tier-B `--strict-unpriv` positive fixtures (`v1-pos-strict-u64-helpers` on x86-64, `a64-pos-strict-u64-helpers` on AArch64).
  - **Named Wave 1 gate**: `build/alien-ir-verify --self-test` (`12,880` AIR fns, `6,476` MIR fns, `919,669` MIR insts, `1,057/1,057` neg rejected, `33,777/33,777` ELF-vs-GAS exact) AND standalone `build/alien-ir-verify --file tests/regress/codegen/u64_alu_test.aln` on BOTH x86-64 and `--target aarch64-linux` (plus `--strict-unpriv` on pure `u64` modules).

### 5.2 Independent Cross-Target Parity Suite (`tests/regress/codegen/u64_alu_test.aln`, Wasm32 Runner, and Python Oracle)

Three committed, reproducible verification artifacts cover every target and semantic edge case:

- **Native & evaluator regression suite ([`tests/regress/codegen/u64_alu_test.aln`](../../../tests/regress/codegen/u64_alu_test.aln) + [`.expected`](../../../tests/regress/codegen/u64_alu_test.expected), `modes=o1,o2,gc64k,eval,a64,notc`)**:
  - Covers all 25 builtins across `0`, `+/-1`, `2^60`, `2^63`, `2^64`, negative, and multi-limb boundaries; constant and dynamic shift/rotate counts (`0, 1, 4, 31, 33, 63, 64, 65, -1, -64, 2^64+1`).
  - Checks exact normalized diagnostic substrings (`err-has`) via `xa-try` across all 6 modes for non-integer errors in both operand positions (`Expected integer`), wrapped-to-zero `div0` (`0`, `2^64`, `-2^64` -> `Division by zero`), domain-check traps (`(bits->f64 (u64->i64 x))` for `x in {2^63, 2^63+1, 2^64-1}`, negative `bytes-i64-at` -> `bits->f64`, negative `i64-vec-ref` -> `bits->f64` -> `bits->f64 expects an integer from 0 to 18446744073709551615`; uncast `u64 >= 2^63` -> `i64-vec-set` -> `Expected integer`), and `exit-trap-order` (`Expected pair`).
  - Covers Pass A/B adversarial invariants: 0/1/10-iteration loops, `(list lo hi)` exit materialization, unchanged pass-through `int` parameter (`passthru-loop`), all 7 `eq`-identity shapes (`eq-same-exit`, 0-iter `eq`, `eq-one-prod-loop`, cross-block `eq-two-blks-loop`, `eq-static-big`, `eq-nonelide`, `eq-ret-and-box`), GC pointer-pattern survival (`gc-raw-ptr-loop` across 4,000 allocating iterations under `--gc-size 65536`), widening `mul+umulh` fusion (`mul128-loop`), and first-class `apply` closures.
- **Wasm32 companion value corpus, trap suite, and multi-target runner ([`bench/u64/u64_wasm_values.aln`](../../../bench/u64/u64_wasm_values.aln) + [`bench/u64/wasm32_parity.mjs`](../../../bench/u64/wasm32_parity.mjs))**:
  - Command: `node bench/u64/wasm32_parity.mjs`.
  - Compiles the pure (`--caps none`, zero `!try`) value corpus across x86-64 (`-O1`, `-O2`), AArch64 (`-O2` under `qemu-aarch64`), `alien-eval`, and `wasm32-wasi` (`-O1`, `-O2`), asserting exact byte-for-byte stdout equality across all targets.
  - Verifies native Wasm32 `i64.const 31; i64.rotl` (`0x42 0x1f 0x89`) emission (`6` sites) in the `-O2` binary and runs standalone `build/alien-ir-verify --strict-unpriv --file bench/u64/u64_wasm_values.aln` on both x86-64 and `--target aarch64-linux`.
  - Compiles and executes 7 separate exported trap fixtures (`b2f_u64_to_i64`, `b2f_bytes_i64`, `b2f_ivec_ref`, `iset_uncast_u64`, `div0_wrapped`, `rem0_wrapped`, `non_int_arg`) across x86-64 `-O2`, `alien-eval`, and `wasm32-wasi` (`-O1`, `-O2`), asserting nonzero exit status and exact normalized diagnostic text on every target.
- **Independent Python exact-integer oracle ([`bench/u64/oracle_check.py`](../../../bench/u64/oracle_check.py))**:
  - Command: `python3 bench/u64/oracle_check.py`.
  - Independently computes every `tests/regress/codegen/u64_alu_test.expected` value and all 61 op + 5 interop + loop outputs of `bench/u64/u64_wasm_values.aln` using Python arbitrary-precision integers and IEEE-754 `struct`, asserting exact equality against both `.expected` and live `build/alien-eval` output, and recomputing every `bench/u64/results.json` summary (`median_ms`, `iqr_ms`, `min_ms`, `max_ms`) directly from `samples_ms` with zero rounding drift.

### 5.3 Formal Semantics and Kernel-Checked Lean 4 Proofs (`bench/u64/U64AluProofs.lean`)

All 25 `u64` builtins are modeled in Init-only Lean 4 in `tools/lean/xa_lean_prelude_bytes.aln` using `UInt64` (`aU64OfInt (n : Int) : UInt64 := UInt64.ofNat (Int.emod n 18446744073709551616).toNat`, `aU64Val (u : UInt64) : AVal := AVal.int (Int.ofNat u.toNat)`).

Committed source [`bench/u64/u64_alu_proofs.aln`](../../../bench/u64/u64_alu_proofs.aln) and kernel-checked proof module [`bench/u64/U64AluProofs.lean`](../../../bench/u64/U64AluProofs.lean) prove 16 theorems in live Lean 4 with `0 sorry`, `0 sorryAx`, `0` warnings, and standard axioms only (`propext`, `Classical.choice`, `Quot.sound`):

- **12 universally quantified normalization & semantic theorems**: `u64_of_int_mod_period`, `u64_of_int_toNat`, `u64_mask63_period`, `u64_rot_roundtrip_all` (`forall u : UInt64, rotr(rotl(u, 31), 31) = u`), `u64_mul_mulhi_reconstruct`, `u64_add_carry_spec`, `u64_sub_borrow_spec`, `u64_div_wrapped_zero`, `u64_rem_wrapped_zero`, `u64_shl_mask64`, `u64_shr_mask64`, and `u64_sar_mask64`.
- **4 extracted concrete boundary proofs**: `u64_splitmix_step_1`, `u64_sar_sign_ext`, `u64_sar_nonneg`, and `u64_mulhi_max`.
- Full `build/alien-lean --self-test` passes cleanly.

## 6. Reproducible Benchmark Evidence and Cumulative Budget Audit

### 6.1 Benchmark Harness, Environment, and Comparative Results (x86-64 Only)

All sources, runner, and raw samples are committed under [`bench/u64/`](../../../bench/u64/README.md) (`u64_bench.aln`, `u64_bench.cpp`, `run.sh`, `results.json`). Every Alien BEFORE (`fx` split-limb), Alien AFTER (`u64` unboxed), built-in `bytes-xxh64`, GCC C++20 `-O3`, and Clang C++20 `-O3` run validates bit-identical 64-bit checksums.

- **Environment & methodology (recorded in `bench/u64/results.json`)**:
  - **Host CPU & OS**: `AMD EPYC-Genoa Processor` (`166` logical CPUs), Linux `6.16.1`, `x86_64`, pinned via `taskset -c 0` (shared host loadavg at capture start `66.66 / 73.51 / 90.46`; medians and IQRs reported honestly, and no hardware-cycle ceiling is claimed from loaded wall-clock ratios).
  - **Toolchains & flags**: Alien `-O2 --verify-ir`; `g++ (GCC) 11.5.0 20240719` (`-std=c++20 -O3`); `clang version 22.1.3` (`-std=c++20 -O3`).
  - **Protocol**: 1 warmup followed by `7` forward/reverse interleaved trials (`A,B,C` on even trials, `C,B,A` on odd trials; `A,B,C,D` / `D,C,B,A` with `bytes-xxh64`) for Alien AFTER / GCC / Clang. The slower Alien BEFORE split-limb baseline (`~2.8 s/trial`) runs separately for `3` trials by default (configurable via `U64_BENCH_BEFORE_TRIALS=7` for matched-N). Samples are stored at `0.001 ms` precision and all medians, IQRs, and min/max values in `results.json` are computed directly from the stored `samples_ms` array (verified to `0.000 ms` by `bench/u64/oracle_check.py`).
- **Measured x86-64 medians (IQR in parentheses) from `bench/u64/results.json`**:
  - **SplitMix64 (100M iters, checksum `10968872745848912399`)**:
    - Alien BEFORE (`fx` split-limb): `2,789.0 ms` (IQR `194.9 ms`)
    - Alien AFTER (`u64` unboxed): `150.6 ms` (IQR `14.0 ms`, `18.5x` vs BEFORE)
    - GCC C++20 `-O3`: `145.7 ms` (IQR `7.2 ms`, ratio `1.033x`)
    - Clang C++20 `-O3`: `146.3 ms` (IQR `7.5 ms`, ratio `1.029x`)
  - **TwangMix64 (100M iters, checksum `7448234730170948636`)**:
    - Alien BEFORE (`fx` split-limb): `1,896.7 ms` (IQR `164.0 ms`)
    - Alien AFTER (`u64` unboxed): `516.4 ms` (IQR `11.2 ms`, `3.67x` vs BEFORE)
    - GCC C++20 `-O3`: `552.6 ms` (IQR `9.5 ms`, ratio `0.935x`, Alien faster)
    - Clang C++20 `-O3`: `604.1 ms` (IQR `22.7 ms`, ratio `0.855x`, Alien faster)
  - **MurmurHash64A (64 MiB, checksum `15994865092042818308`)**:
    - Alien BEFORE (`fx` split-limb): `307.8 ms` (IQR `59.9 ms`)
    - Alien AFTER (`u64` unboxed): `13.94 ms` (IQR `3.59 ms`, `22.1x` vs BEFORE)
    - GCC C++20 `-O3`: `14.15 ms` (IQR `2.207 ms`, ratio `0.985x`)
    - Clang C++20 `-O3`: `12.95 ms` (IQR `2.37 ms`, ratio `1.076x`)
  - **Pure-Alien xxHash64 (64 MiB, 4-lane stripe + `u64-rotl`, checksum `6828803363734479548`)**:
    - Alien BEFORE (`fx` split-limb): `315.5 ms` (IQR `28.9 ms`)
    - Alien AFTER (`u64` pure Alien): `7.99 ms` (IQR `0.52 ms`, `39.5x` vs BEFORE)
    - Alien built-in `bytes-xxh64`: `7.16 ms` (IQR `1.73 ms`)
    - GCC C++20 `-O3`: `6.67 ms` (IQR `1.12 ms`, ratio `1.197x`)
    - Clang C++20 `-O3`: `7.32 ms` (IQR `2.15 ms`, ratio `1.092x`)
  - **128-Bit Multiply-Accumulate (100M iters, checksum `7139556045671833767`)**:
    - Alien BEFORE (`fx` split-limb): `2,102.7 ms` (IQR `381.4 ms`)
    - Alien AFTER (`u64` unboxed): `154.2 ms` (IQR `36.3 ms`, `13.6x` vs BEFORE)
    - GCC C++20 `-O3`: `92.5 ms` (IQR `5.3 ms`, ratio `1.667x`; Wave 2 `add+adc` fusion target)
    - Clang C++20 `-O3`: `66.5 ms` (IQR `5.4 ms`, ratio `2.318x`; Wave 2 `add+adc` fusion target)
  - **Two-Accumulator `(list lo hi)` Loop (20M iters, checksum `2478732545139392986`)**:
    - Alien AFTER (`u64` exit-region materialization): `8.04 ms` (IQR `0.38 ms`, down from `365-453 ms` when exit-region unboxing was inactive)
    - GCC C++20 `-O3`: `7.63 ms` (IQR `0.39 ms`, ratio `1.053x`)
    - Clang C++20 `-O3`: `6.67 ms` (IQR `0.47 ms`, ratio `1.204x`)

### 6.2 Verified Native Codegen (`objdump -d` and Wasm32 Bytecode)

- **SplitMix64 hot loop (`sm64-u64-loop`, 2x auto-unrolled, all 3 64-bit constants hoisted)**: 13 native x86-64 instructions per iteration (`add`, `mov`, `shr $0x1e`, `xor`, `imul`, `mov`, `shr $0x1b`, `xor`, `imul`, `mov`, `shr $0x1f`, `xor`, `xor`), zero spills, zero boxing, zero calls.
- **MurmurHash64A hot loop (`murmur-u64-loop`, 4x auto-unrolled, BCE hoisted)**: 10 native instructions per 8-byte block, zero bounds checks, zero boxing, zero calls.
- **xxHash64 4-lane stripe (`xxh64-u64-stripes`)**: 1-instruction `imul`, 1-instruction `ror $0x21` (`rol 31`), 1-instruction `imul` per lane, and 1-instruction `ror $0x3f`/`0x39`/`0x34`/`0x2e` in lane merge.
- **128-bit mul-accumulate (`mul128-u64-loop`, 4x auto-unrolled)**: `(u64* a b)` + `(u64-mulhi a b)` fuses into a single widening `mul r64` instruction (`rax` = lo, `rdx` = hi).
- **Wasm32 bytecode**: verified native `i64.const 31; i64.rotl` (`0x42 0x1f 0x89`) emission (`6` sites in the 100-iter `u64` parity module) with zero new AIR opcodes.

### 6.3 Cumulative AIR Growth and Binary Size Audit (Baseline `aaba77f8`)

Measured mechanically against baseline `aaba77f8` via `git diff --numstat aaba77f8` and `git show aaba77f8:<file> | wc -l` (percentages are `net / baseline`):

- **AIR opcodes (`src/xa_air.aln`)**: `+0 / -0` (`207 -> 207`, `+0.00%`).
- **`src/xa_air*.aln` (excl. generated templates)**: baseline `168,304` -> resulting `168,492` LOC (`+284 / -96`, net `+188` LOC, `+0.11%` of baseline).
- **`src/xa_comp_word.aln` (Pass A/B unboxing + inline `u64` lowering)**: baseline `1,184` -> resulting `2,423` LOC (`+1,327 / -88`, net `+1,239` LOC).
- **Combined AIR + H-to-L `u64` lowering (`src/xa_air*.aln` + `src/xa_comp_word.aln`)**: baseline `169,488` -> resulting `170,915` LOC (net `+1,427` LOC, `+0.84%` of baseline, well within the `<= +20%` cumulative AIR budget).
- **All hand-authored `src/` (excl. `xa_compiler_all.aln` and generated templates)**: `+1,654 / -191`, net `+1,463` LOC.
- **All hand-authored `tools/` (`ir_verify`, `eval`, `lean`)**: `+230 / -11`, net `+219` LOC.
- **Total hand-authored `src/` + `tools/`**: `+1,884 / -202`, net `+1,682` LOC.
- **Generated x86-64 template shard delta (`src/xa_air_rt_x64_tmpl_data.aln`)**: `+2,269 B` across all 25 runtime fallbacks (`1` of `7` shards changed; `1,257,667 B` total).
- **Binary size delta (minimal `(fx+ 1 2)` baseline vs active `u64` loop at `-O2`)**:
  - Non-`u64` programs: `+0 B` (tree-shaken out completely).
  - Active `u64` loop: x86-64 `90,232 B -> 106,912 B` (`+16.3 KiB`, includes BigInt boxing/formatting runtime); AArch64 `75,464 B -> 89,296 B` (`+13.5 KiB`); Wasm32 `--wasm-strip` `34,075 B -> 36,539 B` (`+2.4 KiB`).
- **Reproducing ledger command**: `git diff --numstat aaba77f8 -- src/ tools/ ':!src/xa_compiler_all.aln' ':!src/xa_air_rt_x64_tmpl_data.aln'`.

## 7. Implementation Wave Plan, Process, and Mandatory OSS IP Hygiene Gate

Per [`docs/design-review.md`](../../design-review.md#2-the-panel-and-the-gate), the spike branch `perf/unboxed-u64-alu` is a review/validation artifact and is never merged directly to `main`; after unanimous design approval, Wave 1 lands cleanly onto `origin/main` with all permanent tests, proofs, benchmarks, and API documentation.

- **Wave 1 (Core Unboxed `u64` ALU)**:
  - Land all 25 pure `u64` builtins, Alien-S v2 runtime fallbacks (`src/xa_air_rt_w1_data.aln` + `make templates`), Pass A gated entry peel + Pass B unboxing / `ev-bad` / `eq`-closure + domain-checked producer elision (`src/xa_comp_word.aln`, `src/xa_air_lower_*.aln`), `xa-air-opt-l-hoist-imm64-fn` extension (`src/xa_air_opt_loop_bw.aln`), Wasm32 `i64.rotl` peephole (`src/xa_be_wasm_vec.aln`), standalone `alien-ir-verify` Tier-A/Tier-B allowlists + fail-closed R1 negative tests (`tools/ir_verify/`), `alien-eval` (`tools/eval/xa_eval_word.aln`), Lean 4 `UInt64` prelude (`tools/lean/xa_lean_prelude_bytes.aln`), regression corpus (`tests/regress/codegen/u64_alu_test.{aln,expected}`), Lean 4 proof suite (`bench/u64/u64_alu_proofs.aln` + `U64AluProofs.lean`), reproducible benchmarks (`bench/u64/`), and `docs/api-reference.md` updates.
  - **Mandatory merge-blocking gates for every wave**:
    - Stage-2 == Stage-3 fixed point (`make -B assemble && make NO_CACHE=1 build/alien-compiler`) and `make templates-check`.
    - `./build/alien-test --only 0` (size ratchet, Stage-0 tail-rec lint, `tests/regress` headers) and `./build/alien-test --only 2` plus regression parity (`tests/regress/codegen/u64_alu_test.{aln,expected}`, `o1,o2,gc64k,eval,a64,notc`).
    - Wasm32 companion value/trap/bytecode parity and strict-unpriv IR verify: `node bench/u64/wasm32_parity.mjs`.
    - Independent Python exact-integer oracle and benchmark summary consistency check: `python3 bench/u64/oracle_check.py`.
    - `./build/alien-ir-verify --self-test` AND standalone `./build/alien-ir-verify --file tests/regress/codegen/u64_alu_test.aln` on both x86-64 and `--target aarch64-linux` (plus `--strict-unpriv` on `bench/u64/u64_wasm_values.aln`) AND `./build/alien-run tests/multi_target/irv_regress_test.aln`.
    - `./build/alien-lean --self-test` and live Lean 4 check of `bench/u64/U64AluProofs.lean` (`0 sorry`, `0 sorryAx`).
    - `./build/alien --file <f> --fmt-check` on all new/modified `.aln` files.
    - **Mandatory fail-closed OSS provenance and hygiene gate (`IP_HITS=0`)**: `./bench/u64/check_hygiene.sh origin/main`. This executable script runs `./tools/scripts/sync-doc-links.aln --check`, `./tools/scripts/check-test-hygiene.aln`, and a fail-closed scanner over commit metadata (`HEAD` author/committer/message), the full diff (`git diff origin/main..HEAD` including generated templates), untracked files under `bench/u64/` and `tests/regress/`, `bench/u64/results.json` upstream kernel format (`^[0-9]+\.[0-9]+\.[0-9]+$`), `bench/u64/README.md` algorithm provenance entries, local/absolute user paths, private hostnames/TLDs/RFC-1918 IPs, strict public URL/email domain allowlist, and optional external `OSS_HYGIENE_DENYLIST` patterns; it prints `IP_HITS=<N>` and exits nonzero whenever `N != 0`.
- **Wave 2 (Closing the Remaining `1.09x`-`2.32x` Gaps and Loop-Invariant Seeds)**:
  - **Carry-add (`adc`) fusion**: fuse `(u64+ lo plo)` + `(u64-add-carry lo plo)` + `(u64+ hi c)` into x86-64 `add + adc` / AArch64 `adds + adc` (targeting C++20 `-O3` parity on 100M `mul128`).
  - **Loop-invariant `u64` operand hoisting**: avoid re-unboxing loop-invariant `val` parameters (`z`) inside peeled loops when only consumed by mod-`2^64` ops, and skip redundant self-passed parameter guards on public `def` self-tail back-edges.
  - **Closed-world `def-` unboxed `u64` calling convention**: extend `xa-air-l-rcc` (`src/xa_air_lower_mod.aln`) so non-inlined `def-` helpers called exclusively with canonical `u64` arguments pass and return raw `i64` GPRs.
  - **Exit-box `no-heap-regs` unlock**: allow loops whose only allocating call is a cold exit-block `rt_w1d_u64_to_val` to borrow `r12`/`r13` inside the hot loop, eliminating `v4` register spills in 4-lane `xxHash64`.
  - **Stdlib adoption**: migrate pure-Alien hashers and 128-bit numeric modules to `u64` primitives.
