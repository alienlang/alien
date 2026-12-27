# Native Unboxed 64-Bit Wrapping Arithmetic (`u64` / `i64` ALU) Design

Status: draft v3, under design review.

## 1. Motivation and Root Cause

- Alien's tagged `val` reserves 3 low tag bits for GC: signed 61-bit fixnums (`n << 3`, range `[-2^60, 2^60 - 1]`) and heap BigInts (`tag 6`, header kind `48`) beyond ([`docs/air.md`](../../air.md#4-value-model)). Hashing, PRNGs, checksums, wire formats, and 128-bit fixed-point need wrapping `mod 2^64` arithmetic, 64-bit rotates, and 64x64->128 multiplies.
- Before: exact `+`/`*`/`mod` boxed every intermediate `>= 2^60` as a 2-limb BigInt (100x+ slower than C++20 `-O3`); split-limb emulation (`(lo32, hi32)` or `(lo60, hi4)` + `fxmulhi`) cost 14 to 74 tagged instructions per op (vs 1 to 19 native), leaving five [`bench/u64/u64_bench.aln`](../../../bench/u64/u64_bench.aln) workloads `3.7x` to `39.5x` slower than native on x86-64.

## 2. Design Principles and Option Evaluation

- AIR-L already has raw untraced `i64` registers, every needed integer op (Section 3), rotate idiom recognition (`xa-air-rotl-match` -> 1-insn `ror` / `EXTR`), and widening multiply fusion (`xa-be-x64-try-mul-mulh` -> 1-insn `mul r64`).
- **Option A (Selected): Pure `u64` Builtins Over Exact Integers (`int`) + AIR-H to AIR-L Raw `i64` SSA Unboxing**
  - **Zero new heap kinds, zero new AIR opcodes**: GC, `equal`, `=`, `str`, `format-sexp`, `parse-lisp`, `map`, `vec`, `alien-eval`, `alien-lean` are unchanged; 64-bit literals (`11400714819323198485`, `13787848793156543929`) already type-check as `int` (`i64 <: int`, no casts).
  - **Raw `i64` vreg propagation**: AIR-H to AIR-L keeps `u64` results, 64-bit constants, `bytes-u64-at`, `bytes-i64-at`, `i64-vec-ref`, `f64->bits`, `let`/`if` joins, and loop-carried accumulators in raw untraced `i64` SSA vregs, materializing a `val` only on escape to a polymorphic `val` context (like `f64` box elision in `src/air/xa_air_lower_h2l_flow.aln`).
  - `+0` AIR-H/AIR-L opcodes (`207 -> 207`), `+1,427` net LOC (`+0.84%`), within the `<= +20%` cumulative AIR growth budget (Section 6.3).
- **Option B (Rejected): New Boxed Heap Kind (`u64` tag-5 subtag) and Distinct Scalar Type**: a new `xa-air-kind-info` subtag, GC/equality/format/serialization/reader support, type and trait rules across 30+ modules (10 `alien-render` targets), casts, and literal suffixes, for zero extra loop speed (same raw `i64` vregs).

## 3. Public Surface Contract (25 Pure Builtins)

All 25 builtins are pure (`--caps none`), reserved in the builtin namespace (zero collisions across `src/`, `lib/`, `tools/`, `tests/`, `examples/`), accept exact integers (`int`: fixnum or BigInt, `i64 <: int`), and raise `Expected integer` on non-integers (as `bytes-u64` and `bytes-xxh64`).

- Let `u(x) = x mod 2^64` in `[0, 2^64 - 1]`. Results are canonical `int` in `[0, 2^64 - 1]` (tag-0 fixnum when `< 2^60`, else canonical 2-limb positive BigInt) unless noted. Division and remainder trap `div0` (`Division by zero`) when `(b mod 2^64) == 0` (incl. `0`, `2^64`, `-2^64`).
- **Coercion**: `(u64 x)` = `u(x)`; `(u64->i64 x)` reinterprets `u(x)` as signed two's-complement in `[-2^63, 2^63 - 1]` (zero-box `i64-vec-set` stores of full-range words).
- **Wrapping arithmetic**: `(u64+ a b)` = `(u(a) + u(b)) mod 2^64` (`l.add`), `(u64- a b)` = `(u(a) - u(b)) mod 2^64` (`l.sub`), `(u64* a b)` = `(u(a) * u(b)) mod 2^64` (`l.mul`); `(u64-mulhi a b)` = `floor((u(a) * u(b)) / 2^64)` (`l.umulh`; fuses with adjacent `(u64* a b)` into one x86-64 `mul r64` via `xa-be-x64-try-mul-mulh`).
- **Division**: `(u64-div a b)` = `floor(u(a) / u(b))` (`l.udiv`; `l.umulh` magic multiply for nonzero constant divisors, `src/air/opt/xa_air_opt_airl_a.aln`); `(u64-rem a b)` = `u(a) mod u(b)` (`l.urem`); both trap `div0` if `u(b) == 0`.
- **Carry/borrow (fixnum `i64` in `{0, 1}`)**: `(u64-add-carry a b)` = `1` iff `u(a) + u(b) >= 2^64` (`l.add.c` + `l.zext`); `(u64-sub-borrow a b)` = `1` iff `u(a) < u(b)` (`l.sub.c` + `l.zext`).
- **Bitwise**: `(u64-and a b)`, `(u64-or a b)`, `(u64-xor a b)` (`l.and`, `l.or`, `l.xor`); `(u64-not a)` = `(~u(a)) mod 2^64` (`l.not`); `(u64-bswap a)` reverses the 8 bytes of `u(a)` (`l.bswap`).
- **Shifts (count masked mod 64)**: `(u64-shl a k)` = `(u(a) << (u(k) mod 64)) mod 2^64` (`l.shl`); `(u64-shr a k)` = logical `floor(u(a) / 2^(u(k) mod 64))` (`l.shr`); `(u64-sar a k)` = arithmetic shift of signed 64-bit `a`, returned in `[0, 2^64 - 1]` (`l.sar`).
- **Rotates**: `(u64-rotl a k)`, `(u64-rotr a k)` by `u(k) mod 64`. Constant counts `1..63` lower the `l.shl`/`l.shr`/`l.or` idiom to 1 instruction (`ror r64, imm8` x86-64, `ror xd, xn, #imm` (`EXTR`) AArch64, `i64.rotl` (`0x89`) Wasm32); dynamic counts emit branch-free `(a << (k & 63)) | (a >>> ((-k) & 63))`, exact for all `k` incl. `k == 0` (AIR-L and Wasm mask shift counts mod 64).
- **Unsigned comparisons (`bool`)**: `(u64= a b)`, `(u64< a b)`, `(u64<= a b)`, `(u64> a b)`, `(u64>= a b)` (`l.eq`, `l.ult`, `l.ule`, `l.ugt`, `l.uge` + `l.select`, fused with `br` into `cmp + jcc`).

### 3.1 Carry/Borrow Contract Evaluation and Multi-Limb Idioms

- **Carry-out-only scalars, not 3-arg `(u64-adc a b cin) -> (values sum cout)`**: the closure ABI (`call.clo` / `apply`) returns one `val` unless invoked via `mv-call`, so multi-value would break first-class `apply` or need a heap 2-tuple. `(u64+ a b)` + `(u64-add-carry a b)` mirrors `(u64* a b)` + `(u64-mulhi a b)` across calls, `apply`, `alien-eval`, Lean 4; names avoid `u64-addc`/`u64-subb` confusion with carry-in `adc`/`sbb`.
- **128-bit accumulate** `(lo, hi) += (plo, phi)`: `nlo = (u64+ lo plo)`, `c = (u64-add-carry lo plo)`, `nhi = (u64+ (u64+ hi phi) c)`.
- **N-limb add** (`cin` in `{0, 1}`): `s0 = (u64+ a b)`, `c0 = (u64-add-carry a b)`, `s1 = (u64+ s0 cin)`, `c1 = (u64-add-carry s0 cin)`, `cout = (fxor c0 c1)` (exact: `u(a) + u(b) + cin <= 2^65 - 1`, so at most one of `c0`, `c1` is `1`). **N-limb sub** (`bin` in `{0, 1}`): `d0 = (u64- a b)`, `b0 = (u64-sub-borrow a b)`, `d1 = (u64- d0 bin)`, `b1 = (u64-sub-borrow d0 bin)`, `bout = (fxor b0 b1)`.
- **Wave 1 guarantee**: `l.add.c` / `l.sub.c` lower branch-free (`add + setb` / `sub + setb` x86-64; `adds + cset hs` / `subs + cset lo` AArch64) and box directly as tag-0 fixnums `0`/`1`, zero call.
- **Wave 2**: fuse `(l.add a b)` + `(l.add.c a b)` + `(l.add hi carry)` into `add + adc` (x86-64) / `adds + adc` (AArch64). A later 3-arg `u64-adc`/`u64-sbb` defines `cin` strictly as exact `0` or `1` (`Range error` otherwise, never reduced mod 2).

### 3.2 Zero-Box Interop Domain Soundness Invariant and Static Type Update

- **Domain soundness invariant**: *an unboxed consumer may skip only the domain checks guaranteed by its producer kind.* `u64-unbox-map` tags canonical `[0, 2^64 - 1]` entries `'canon` (bare string vreg) and signed `[-2^63, 2^63 - 1]` entries `'signed` (`(vreg . 'signed)`):
  - **`'canon` producers**: unsigned `u64` ops (`u64`, `u64-not`, `u64-bswap`, `u64+`..`u64-rotr`), selected `u64` block parameters, `bytes-u64-at` (proven `str`), `f64->bits` (proven `f64`). **`'signed` producers**: `u64->i64`, `bytes-i64-at` (proven `str`), `i64-vec-ref` (proven `i64-vec`).
  - **Mod-`2^64` / `[-2^63, 2^64 - 1]` consumers** (all 25 `u64` ops, `strbuf-push-u64!`, `i64-popcnt`, `i64-ctz`, `i64-clz`) accept both via `xa-word-u64-lookup`.
  - **`bits->f64` (requires `[0, 2^64 - 1]`)** accepts ONLY `'canon` (`xa-word-u64-lookup-canon`); `xa-word-u64-scan-elide` keeps `'signed` producers feeding it boxed so negatives raise `bits->f64 expects an integer from 0 to 18446744073709551615` identically on x86-64, AArch64, Wasm32, `alien-eval`, Lean 4.
  - **`i64-vec-set` (requires `[-2^63, 2^63 - 1]`)** accepts ONLY `'signed` (`xa-word-u64-lookup-signed`), keeping exact range errors on uncast `u64 >= 2^63`.
- **`src/comp/types/xa_comp_types.aln`**: `i64-vec-set` argument 2 widens from `i64` (61-bit fixnum) to `int` so `(i64-vec-set v i (u64->i64 x))` type-checks; values outside `[-2^63, 2^63 - 1]` still fail at runtime with `i64-vec` range errors.
- **First-class closures**: `rt_b_u64_*` Alien-S v2 fallbacks (`src/air/rt/xa_air_rt_w1_data.aln`) and on-demand `rt_clo_u64_*` descriptors (`src/air/rt/xa_air_rt_link.aln`) support `(apply u64+ xs)`.

## 4. AIR-H to AIR-L Legalization and Unboxing Architecture

Analysis and lowering live in Section 5 of `src/comp/xa_comp_word.aln`, hooked from `src/air/xa_air_lower_h2l.aln`, `src/air/xa_air_lower_h2l_flow.aln`, `src/air/xa_air_lower_h2l_ops.aln`, `src/air/xa_air_lower_tvec.aln`, `src/air/xa_air_lower_mod.aln`. Functions without `u64` calls skip both passes after one allocation-free linear pre-scan.

### 4.1 Closed-World Exact-Integer Guard Elision

- `src/air/xa_air_lower.aln` / `src/air/xa_air_lower_mod.aln` add `"int"` to the closed-world lattice (`fix <: int`, `bigint <: int`, `int <: number`); `xa-word-u64-cw-rt-kind` reports `"int"` for `u64` arithmetic/bitwise/shift/rotate builtins, `bytes-u64-at`, `bytes-i64-at`, `f64->bits`, `bytes-xxh64`, `i64-vec-ref`.
- Private `def-` helpers typed `(h int) -> int` (incl. pass-through `int` loop parameters, `passthru-loop` in `tests/regress/codegen/u64_alu_test.aln`) elide `(h.is fix || h.is bigint)` checks on call sites and back-edges; public `def` entry guards stay.

### 4.2 Compile-Time 64-Bit Constant Materialization

- `xa-air-h2l-build-data-kinds` (`src/air/xa_air_lower_h2l.aln`) indexes each interned `"bigint"` datum's signed 64-bit value under `"$i:<label>"` and canonical flag under `"$u:<label>"`, so unboxed 64-bit constants become direct `(imm-i C)` operands (no BigInt load or tag check).
- `xa-air-opt-l-hoist-imm64-fn` (`src/air/opt/xa_air_opt_loop_bw.aln`, extended to `l.add`/`l.sub`/`l.xor` beside `l.mul`/`l.mulh`/`l.umulh`, up to 4 constants per natural loop) hoists loop-invariant 64-bit constants to preheader registers.

### 4.3 Pass A: Gated One-Iteration Entry Peel (`xa-word-u64-peel-entry`)

A guard-free self-tail-recursive AIR-H function uses `block 0` (`entry`) as its `loop-header`, with `val`-convention parameter types. For small (`<= 16` blocks), handler/arena/case/`wproof`-free `block 0` self-loops with at least one canonical `u64` back-edge parameter, Pass A makes `block 0` a one-time preheader and clones `blocks[0..nb-1]` into non-entry `loop-header` block `nb`:

- **0-iteration identity**: control returns from `block 0` with the original untouched `val` (negative inputs, non-canonical BigInts, `eq` identity, and error order preserved; no premature unboxing).
- **Iteration-0 trap ordering**: iteration 0 runs the original `block 0..nb-1` sequence, validating and unboxing entry `val` operands at their original sites before jumping to block `nb`, whose incoming edges are 100% canonical `u64`.
- **Profitability gate (`xa-air-h2l-fn-core`)**: if Pass B selects no unboxed `u64` block parameter (`(null up)`), H-to-L discards the peel and lowers the unpeeled `fn-base`.

**Zero-clone preheader (`xa-air-u64pre-try-b0`, `src/air/opt/xa_air_opt_r3.aln`).** Self-tail loops of any block count and parameter count are tried first with a new `entry` block that converts each selected parameter once with `rt_b_u64` and jumps to the original header, which then carries only loop-variant parameters.
It clones nothing, so it also runs at `-Os`. The clone peel above stays the fallback for public exits.

- **A parameter `p` qualifies** when every back-edge passes a canonical `u64`, a constant or `p` itself, at least one passes a new `u64`, and either:
  - every caller already passes a non-negative fixnum constant `< 2^60` (`xa-air-u64pre-cu-solve`, whole-module builds only; immediate fixnums have value-based `eq`, so wrapping preserves pointer identity even at boxed uses), or
  - `p` is a proven integer, or the header consumes it with a `u64` operation before any branch, and no use observes more than its low 64 bits. Boxed uses (`ret`, `eq`, containers, signed compares, another parameter slot) disqualify it, so a caller's `-5`, `2^64`, or boxed BigInt identity is never altered.
- **`-O1` builds compile functions in separate chunks** and have no caller analysis. Reading the parameter first, as in `(let ((b0 (u64 bb))) ...)`, satisfies the header rule and costs no instruction once the parameter is raw. The Inflate kernels in `lib/compressors_mods/deflate_inf.aln` do this.

### 4.4 Pass B: Block-Parameter Unboxing, Exit Materialization, and `eq`-Identity Closure

Mirrors `xa-air-h2l-fp-select` over cold H2L state slots `12: u64-unbox-map` and `13: elide-u64-set`:

- **Greatest-fixpoint selection**: non-entry, non-handler `"val"` parameters (disjoint from `fp-conv`) whose every incoming edge is a `'canon` producer (`def-blk <= src-blk`), canonical constant, or selected parameter.
  - Every use must be an inline unboxed consumer (`'u1`, `'u2`, `'b2f`, `'push` arg 2), an edge to a selected parameter, a single-value `ret`, or a boxed use in exit-region block `er[bname]` (keyed by block name, run at most once per call, never re-entering a loop).
- **One-box-per-value `eq`-identity invariant**:
  - `xa-word-u64-ev-bad` runs box-event ancestry and loop may-alias analysis (empty `mat` to `fp-rdeps`, empty `ercs` to `fp-mat-bad`; `u64` parameters carry no memo box). Two box events on one path (same exit block, e.g. `(list p1 p2)`, or exit blocks `E -> F`, e.g. `(cons p nil)` then join `q`) that may share an unboxed origin disqualify the parameter or producer (`bad` / `mbox`).
  - `xa-word-u64-eq-fix` iterates `must-box` (seeded with `mbox`) and `eq`-edge pruning to fixpoint: each `p` in `need` (reaching `mat` or `r1`) takes edges ONLY from `'fix` constants (`< 2^60`), kept parameters, or elided `'canon` producers absent from `must-box`; `'big` (`>= 2^60`) datums and non-elided producers are rejected, so `(eq r k)` / `(eq r x)` match `alien-eval`.
  - `xa-word-u64-mat-blk` materializes each `p` in `umat[E]` once at exit-block entry via `rt_w1d_u64_to_val`, binding `p -> box_p` in `subst` (`(list p p)` or boxed use + `(ret p)` share one box).
- **Allocation and trap order**: `<= 1` box per exiting value (vs `N`); `rt_w1d_u64_to_val` never raises type, bounds, or `div0` traps (only OOM, equally possible originally), so exit-block error order (e.g. `(let ((y (car bad))) (list p y))`) is preserved.
- **Zero-branch fixnum boxing**: provably `< 2^60` results (`u64-add-carry`, `u64-sub-borrow`, `u64-and` with constant mask `< 2^60`, `u64-shr` with constant count `>= 4`) box via `l.shl 3` + `l.fix.word (attr tag0 t)`.

### 4.5 Multi-Target Backend Support

- **x86-64 (`src/xa_be_x64*.aln`)** and **AArch64 (`src/xa_be_a64*.aln`)**: zero backend changes (existing ALU/`adds`/`subs`, `xa-be-x64-try-rotate` `ror r64, imm8` op 183, `xa-be-x64-try-mul-mulh`, `xa-be-a64-try-rotate` `ror-i64` = `EXTR`).
- **WebAssembly (`src/be/wasm/xa_be_wasm_vec.aln`)**: `rt_w1d_u64_to_val` / `rt_b_u64*` join `has-big` tree-shaking discovery; a 25-line `xa-be-wasm-rotl-pair` peephole in `xa-be-wasm-push-alu` lowers `(l.or|l.xor|l.add (l.shl x k) (l.shr x (64-k)))` to `i64.rotl` (`0x89`).

## 5. Safety Argument, Cross-Target Parity, and Formal Proof Plan

### 5.1 Memory Safety, GC Soundness, and Standalone Verifier Policy (AIR Rules R1-R4, P1)

- Raw `i64` values live only in untraced GPRs and raw stack slots, never in GC-scanned slots, root registers, `mv-roots`, closures, containers, or boxed `val` ABI arguments (R1, R2).
- `rt_w1d_val_to_low_u64` and `rt_b_u64_{add_carry,sub_borrow,eq,lt,le,gt,ge}` are `nogc`, registered in `xa-word-rt-nogc-p`, `tools/ir_verify/xa_irv_core.aln`, `tools/ir_verify/xa_irv_a64_csp.aln`, `tools/ir_verify/xa_irv_a64_csp_bind.aln`. `rt_w1d_u64_to_val` and `rt_w1d_i64_to_val` are GC-capable safepoints; RA roots all live `val`s across them (R1-R4).
- **Tier-A / Tier-B (`--strict-unpriv`) verifier**: `tools/ir_verify/xa_irv_mir_policy.aln` puts `rt_w1d_u64_to_val`, `rt_w1d_i64_to_val`, `rt_w1d_val_to_low_u64` in `xav-amir-rt-core-allow-p` (arity `1`), all 25 `rt_b_u64*` arities in `xav-amir-rt-arity-b-hi`, and tagged-`val` input provenance for them in `xav-amir-rt-val-arg-n`.
  - `tools/ir_verify/xa_irv_core.aln`: `rt_w1d_val_to_low_u64` in `xav-rt-i64-unbox-p` (raw return tracked as `vk == 2`, `'raw`); `tools/ir_verify/xa_irv_air.aln`: 25 builtins in `xav-air-builtin-clo-names` (`h.clo.new`).
  - Fail-closed tests `air-mir-neg-u64-unbox-raw-root` (raw return in a GC-root slot across `rt_b_cons`) and `air-mir-neg-u64-raw-to-val-arg` (raw `i64` back into `rt_w1d_val_to_low_u64`); positive fixtures `v1-pos-strict-u64-helpers` (x86-64), `a64-pos-strict-u64-helpers` (AArch64).
  - **Named Wave 1 gate**: `build/alien-ir-verify --self-test` (`12,880` AIR fns, `6,476` MIR fns, `919,669` MIR insts, `1,057/1,057` neg rejected, `33,777/33,777` ELF-vs-GAS exact) AND `build/alien-ir-verify --file tests/regress/codegen/u64_alu_test.aln` on x86-64 and `--target aarch64-linux` (`--strict-unpriv` on pure `u64` modules).

### 5.2 Independent Cross-Target Parity Suite (`tests/regress/codegen/u64_alu_test.aln`, Wasm32 Runner, and Pure-Alien Oracle)

- **[`tests/regress/codegen/u64_alu_test.aln`](../../../tests/regress/codegen/u64_alu_test.aln) + [`.expected`](../../../tests/regress/codegen/u64_alu_test.expected) (`modes=o1,o2,gc64k,eval,a64,notc`)**: 25 builtins at `0`, `+/-1`, `2^60`, `2^63`, `2^64`, negative, multi-limb boundaries; shift/rotate counts `0, 1, 4, 31, 33, 63, 64, 65, -1, -64, 2^64+1` (constant and dynamic).
  - Exact diagnostics (`err-has`, `xa-try`, all 6 modes): `Expected integer` (both operands); wrapped `div0` (`0`, `2^64`, `-2^64` -> `Division by zero`); `bits->f64 expects an integer from 0 to 18446744073709551615` for `(bits->f64 (u64->i64 x))`, `x in {2^63, 2^63+1, 2^64-1}`, and negative `bytes-i64-at` / `i64-vec-ref` -> `bits->f64`.
  - Also uncast `u64 >= 2^63` -> `i64-vec-set` -> `Expected integer`; `exit-trap-order` (`Expected pair`).
  - Pass A/B: 0/1/10-iteration loops, `(list lo hi)` exit materialization, `passthru-loop`, 7 `eq` shapes (`eq-same-exit`, 0-iter `eq`, `eq-one-prod-loop`, `eq-two-blks-loop`, `eq-static-big`, `eq-nonelide`, `eq-ret-and-box`), `gc-raw-ptr-loop` (4,000 allocating iterations, `--gc-size 65536`), `mul128-loop`, first-class `apply`.
- **Wasm32 runner [`bench/u64/wasm32_parity.aln`](../../../bench/u64/wasm32_parity.aln)** ([`bench/u64/u64_wasm_values.aln`](../../../bench/u64/u64_wasm_values.aln), V8 bridge [`bench/u64/wasm32_parity.mjs`](../../../bench/u64/wasm32_parity.mjs)): pure (`--caps none`, zero `!try`) corpus byte-identical across x86-64 (`-O1`, `-O2`), AArch64 (`-O2`, `qemu-aarch64`), `alien-eval`, `wasm32-wasi` (`-O1`, `-O2`).
  - Checks `i64.const 31; i64.rotl` (`0x42 0x1f 0x89`, at least one site, decoded instruction by instruction) in `-O2`; runs `build/alien-ir-verify --strict-unpriv --file bench/u64/u64_wasm_values.aln` on x86-64 and `--target aarch64-linux`.
  - 7 trap fixtures (`b2f_u64_to_i64`, `b2f_bytes_i64`, `b2f_ivec_ref`, `iset_uncast_u64`, `div0_wrapped`, `rem0_wrapped`, `non_int_arg`) on x86-64 `-O2`, `alien-eval`, `wasm32-wasi` (`-O1`, `-O2`) exit with status 1 and the exact diagnostic line. Every Wasm32 module must import WASI functions and export `_start` with their exact types.
- **Oracle `./build/alien-run --lib-dir lib --lib-dir bench/u64 bench/u64/oracle_check.aln`** ([`bench/u64/oracle_check.aln`](../../../bench/u64/oracle_check.aln) + `--caps none` [`bench/u64/oracle_check_core.aln`](../../../bench/u64/oracle_check_core.aln)): recomputes every `tests/regress/codegen/u64_alu_test.expected` value and all 61 op + 5 interop + loop outputs of `bench/u64/u64_wasm_values.aln` using independent arbitrary-precision exact integers (zero `u64*` builtin calls) against `.expected` and live `build/alien-eval`.
  - Also recomputes every `bench/u64/results.json` summary (`median_ms`, `iqr_ms`, `min_ms`, `max_ms`) from `samples_ms` with zero rounding drift.

### 5.3 Formal Semantics and Kernel-Checked Lean 4 Proofs (`bench/u64/U64AluProofs.lean`)

- Builtins modeled in Init-only Lean 4 in `tools/lean/prelude/xa_lean_prelude_bytes.aln` via `UInt64` (`aU64OfInt (n : Int) : UInt64 := UInt64.ofNat (Int.emod n 18446744073709551616).toNat`, `aU64Val (u : UInt64) : AVal := AVal.int (Int.ofNat u.toNat)`).
- [`bench/u64/u64_alu_proofs.aln`](../../../bench/u64/u64_alu_proofs.aln) / [`bench/u64/U64AluProofs.lean`](../../../bench/u64/U64AluProofs.lean): 16 theorems, `0 sorry`, `0 sorryAx`, `0` warnings, axioms `propext`, `Classical.choice`, `Quot.sound` only; `build/alien-lean --self-test` passes.
  - 12 universal: `u64_of_int_mod_period`, `u64_of_int_toNat`, `u64_mask63_period`, `u64_rot_roundtrip_all` (`forall u : UInt64, rotr(rotl(u, 31), 31) = u`), `u64_mul_mulhi_reconstruct`, `u64_add_carry_spec`, `u64_sub_borrow_spec`, `u64_div_wrapped_zero`, `u64_rem_wrapped_zero`, `u64_shl_mask64`, `u64_shr_mask64`, `u64_sar_mask64`.
  - 4 concrete boundary: `u64_splitmix_step_1`, `u64_sar_sign_ext`, `u64_sar_nonneg`, `u64_mulhi_max`.

## 6. Reproducible Benchmark Evidence and Cumulative Budget Audit

### 6.1 Benchmark Harness, Environment, and Comparative Results (x86-64 Only)

- [`bench/u64/`](../../../bench/u64/README.md) (`u64_bench.aln`, `u64_bench.cpp`, `run.aln`, `results.json`): every run validates bit-identical checksums. `AMD EPYC-Genoa Processor` (`166` CPUs), Linux `6.16.1`, `taskset -c 0` on a loaded shared host; Alien `-O2 --verify-ir` vs `g++ (GCC) 11.5.0 20240719` / `clang version 22.1.3` (`-std=c++20 -O3`).
- 1 warmup + `7` interleaved forward/reverse trials (BEFORE: `3`, `~2.8 s/trial`, `U64_BENCH_BEFORE_TRIALS=7` for matched-N); summaries from `0.001 ms` `samples_ms`.
- Medians, AFTER (`u64`) vs BEFORE (`fx` split-limb), and Alien/GCC, Alien/Clang ratios:
  - SplitMix64 (100M, checksum `10968872745848912399`): `150.6 ms`, `18.5x`, `1.033x`, `1.029x`. TwangMix64 (100M, `7448234730170948636`): `516.4 ms`, `3.67x`, `0.935x`, `0.855x`.
  - MurmurHash64A (64 MiB, `15994865092042818308`): `13.94 ms`, `22.1x`, `0.985x`, `1.076x`. Pure-Alien xxHash64 (64 MiB, `6828803363734479548`): `7.99 ms`, `39.5x`, `1.197x`, `1.092x` (`bytes-xxh64` `7.16 ms`).
  - 128-bit MAC (100M, `7139556045671833767`): `154.2 ms`, `13.6x`, `1.667x`, `2.318x` (Wave 2 `add+adc` target). `(list lo hi)` loop (20M, `2478732545139392986`): `8.04 ms` (was `365-453 ms` without exit-region unboxing), `1.053x`, `1.204x`.

### 6.2 Verified Native Codegen (`objdump -d` and Wasm32 Bytecode)

- `sm64-u64-loop` (2x unrolled, 3 constants hoisted): 13 x86-64 insns/iter (`add`, `mov`, `shr $0x1e`, `xor`, `imul`, `mov`, `shr $0x1b`, `xor`, `imul`, `mov`, `shr $0x1f`, `xor`, `xor`); `murmur-u64-loop` (4x, BCE hoisted): 10 insns per 8-byte block. Zero spills, bounds checks, boxing, calls.
- `xxh64-u64-stripes`: 1-insn `imul`, `ror $0x21` (`rol 31`), `imul` per lane, `ror $0x3f`/`0x39`/`0x34`/`0x2e` in merge; `mul128-u64-loop`: one `mul r64` (`rax` = lo, `rdx` = hi); Wasm32 `0x42 0x1f 0x89` at `6` sites.

### 6.3 Cumulative AIR Growth and Binary Size Audit (Baseline `da2c22ec`)

- Via `git diff --numstat da2c22ec` / `git show da2c22ec:<file> | wc -l`: `src/air/xa_air.aln` opcodes `+0 / -0` (`207 -> 207`, `+0.00%`); `src/xa_air*.aln` `168,304` -> `168,492` (`+284 / -96`, net `+188`, `+0.11%`); `src/comp/xa_comp_word.aln` `1,184` -> `2,423` (`+1,327 / -88`, net `+1,239`).
- Combined `169,488` -> `170,915` (net `+1,427`, `+0.84%`, within `<= +20%`). Hand-authored `src/` net `+1,463` (`+1,654 / -191`), `tools/` net `+219` (`+230 / -11`), total `+1,884 / -202` (net `+1,682`); `src/air/rt/x64_tmpl/xa_air_rt_x64_tmpl_data.aln` `+2,269 B` (`1` of `7` shards, `1,257,667 B`).
- `-O2` binary delta (`(fx+ 1 2)` vs active `u64` loop): non-`u64` `+0 B`; x86-64 `90,232 B -> 106,912 B` (`+16.3 KiB`); AArch64 `75,464 B -> 89,296 B` (`+13.5 KiB`); Wasm32 `--wasm-strip` `34,075 B -> 36,539 B` (`+2.4 KiB`).
- Ledger: `git diff --numstat da2c22ec -- src/ tools/ ':!src/xa_compiler_all.aln' ':!src/air/rt/x64_tmpl/xa_air_rt_x64_tmpl_data.aln'`.

## 7. Implementation Wave Plan, Process, and Mandatory OSS IP Hygiene Gate

Per [`docs/design-review.md`](../../design-review.md#2-the-panel-and-the-gate), spike branch `perf/unboxed-u64-alu` is a review artifact, never merged directly; after unanimous approval Wave 1 lands cleanly on `origin/main` with all tests, proofs, benchmarks, and API docs.

- **Wave 1 (Core Unboxed `u64` ALU)**: the Sections 3-6 deliverables, incl. `make templates`, `src/xa_air_lower_*.aln`, `tools/ir_verify/`, `alien-eval` (`tools/eval/xa_eval_word.aln`), and `docs/api-reference.md`. **Mandatory merge-blocking gates for every wave**:
  - Stage-2 == Stage-3 (`make -B assemble && make NO_CACHE=1 build/alien-compiler`), `make templates-check`.
  - `./build/alien-test --only 0` (size ratchet, Stage-0 tail-rec lint, `tests/regress` headers), `./build/alien-test --only 2`, `tests/regress/codegen/u64_alu_test.{aln,expected}` (`o1,o2,gc64k,eval,a64,notc`).
  - `./build/alien-run --lib-dir lib --lib-dir bench/u64 bench/u64/wasm32_parity.aln`; `./build/alien-run --lib-dir lib --lib-dir bench/u64 bench/u64/oracle_check.aln`.
  - `./build/alien-ir-verify --self-test` AND `./build/alien-ir-verify --file tests/regress/codegen/u64_alu_test.aln` on x86-64 and `--target aarch64-linux` (`--strict-unpriv` on `bench/u64/u64_wasm_values.aln`) AND `./build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/toolchain/irv_regress_test.aln`.
  - `./build/alien-lean --self-test` and live Lean 4 `bench/u64/U64AluProofs.lean` (`0 sorry`, `0 sorryAx`); `./build/alien --file <f> --fmt-check` on new/modified `.aln`.
  - **Fail-closed OSS hygiene (`IP_HITS=0`)**: `./build/alien-run --lib-dir lib bench/u64/check_hygiene.aln origin/main` runs `./tools/scripts/sync-doc-links.aln --check`, `./tools/scripts/check-test-hygiene.aln`, and a scanner that prints `IP_HITS=<N>` and exits nonzero whenever `N != 0`.
  - Scanner scope: `HEAD` author/committer/message, `git diff origin/main..HEAD` (incl. generated templates), untracked `bench/u64/` and `tests/regress/` files, `bench/u64/results.json` kernel format `^[0-9]+\.[0-9]+\.[0-9]+$`, `bench/u64/README.md` provenance, local/absolute user paths, private hostnames/TLDs/RFC-1918 IPs, public URL/email domain allowlist, `OSS_HYGIENE_DENYLIST`.
- **Wave 2 (Closing the Remaining `1.09x`-`2.32x` Gaps and Loop-Invariant Seeds)**:
  - `adc` fusion (Section 3.1) for C++20 `-O3` parity on 100M `mul128`; do not re-unbox loop-invariant `val` parameters (`z`) consumed only by mod-`2^64` ops; skip redundant self-passed guards on public `def` self-tail back-edges.
  - Extend `xa-air-l-rcc` (`src/air/xa_air_lower_mod.aln`) so non-inlined `def-` helpers called only with canonical `u64` arguments pass and return raw `i64` GPRs.
  - Loops whose only allocating call is a cold exit-block `rt_w1d_u64_to_val` may borrow `r12`/`r13` (`no-heap-regs`, removes `v4` spills in 4-lane `xxHash64`); migrate pure-Alien hashers and 128-bit modules to `u64`.
