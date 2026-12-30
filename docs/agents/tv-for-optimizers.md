# Translation Validation & Optimizer Verification Playbook

Read [`AGENTS.md`](../../AGENTS.md) for universal invariants, [`perf.md`](perf.md) for `#1` benchmarking and Perf-Guard budgets, and [`compiler.md`](compiler.md) for Stage-0 and multi-target backend rules. Follow this playbook whenever you optimize compiler passes, register allocation, CFG transforms, instruction selection, ELF layout, or `-O2` hot `.aln` kernels so speed and binary-size wins ship without silent miscompilations.

## 1. Which Gate to Run When Optimizing What

Pick the narrowest fast loop while iterating, then run the full gate before handoff:

- **Hot `.aln` kernel or library optimization (`lib/`, `examples/`, `bench/`):**
  - Triage `-O2` bailouts first with `build/alien --lib-dir lib --file <entry.aln> -O2 --check-only --opt-notes --json --opt-notes-fn <fn>`.
  - Pin fixed hot loops with `;; @opt-hot` + `--fail-on-opt-fallback`, verify `-O1 == -O2 == -O2 --gc-size 65536` value/error parity, and compile non-ACR targets with `--verify-ir`.
  - For pure direct-call hot modules, run per-compile Lean 4.36.0 Translation Validation with `build/alien --verify-compile -O2 --file <entry.aln> --out-elf <tmp.elf>` (add `--target aarch64-linux` for AArch64 ELF, or use `--target wasm32 --out-obj <tmp.wasm>` for Wasm32).
- **AIR-H / AIR-L / MIR optimizer pass (`src/xa_air_opt*.aln`, `src/xa_be_x64_opts*.aln`, `src/xa_be_x64_peep*.aln`, `src/be/a64/xa_be_a64_peep.aln`):**
  - Run `build/alien-ir-verify --file <entry.aln>` (checks AIR-H, AIR-L, SSA/P1, and MIR at both `-O1` and `-O2`) and `build/alien-ir-verify --self-test`.
  - Run `make verify-tv` and `make test-tv` to confirm unconditional per-compile Lean 4.36.0 refinement certificates stay green across x86-64, AArch64, and Wasm32.
- **Register allocation, spilling, copy cycles, GC rooting, or frame prologue/epilogue:**
  - Run `build/alien-ir-verify --check-alloc <pair.sexp>` or `--check-alloc-pair <vreg.sexp> <phys.sexp> [--arch x86-64|aarch64] [--wit <wit.sexp>]` on transformed pairs.
  - Run `make verify-tv-validators` (re-checks the Lean 4.36.0 `checkAllocMod_sound` proof plus all 36 AM mutants and native scaling tests via `build/alien-ir-verify --validator-tests`).
- **CFG reshaping (block splitting, critical-edge splits, jump threading, polarity flips, loop rotation, tail duplication):**
  - Run `build/alien-ir-verify --check-reshape <pair.sexp>` or `--check-reshape-pair <src.sexp> <opt.sexp> [--wit <wit.sexp>]`.
  - Run `make verify-tv-validators` (re-checks the Lean 4.36.0 `checkReshapeMod_sound` / `checkReshapeMod_sound_air64` proofs plus all 24 RM mutants and 500-block scaling tests).
- **x86-64 instruction encoding, branch relaxation, jump tables, `BTBL3` backtrace tables, runtime stubs, or packed ELF64 layout:**
  - Run `make test-tv-x86` (unmodified real `-O2` ELFs + encoder parity + 44-vector CPU silicon parity + the ACR scheduler layout table) and `make verify-tv-x86` (Lean 4.36.0 `checkX64ElfStage3_sound` + `65/65` mutant + `cmpRM64` proofs + wired `tv_x86_model_test.aln`).
  - Run `make templates-check` whenever any runtime routine or x86-64 lowering changes (`make templates` first if generated shards changed).
- **AArch64 / Wasm32 lowering or constant-time crypto paths:**
  - Run `build/alien-ir-verify --arch aarch64 --file <entry.aln>`, `make test-mt`, and for crypto paths `build/alien-ir-verify --ct-check-all --file <crypto.aln>` plus `--ct-leaf <debug.elf> --leaf <sym>`.

## 2. Fast Optimization + Validation Loop

Pair every compiler or hot-kernel optimization with fail-closed validation before benchmarking final numbers:

```sh
(
set -eu
tmp_dir=$(mktemp -d)
trap 'rm -rf "$tmp_dir"' EXIT

# 1. Inspect -O2 pass bailouts (0 B binary overhead)
build/alien --lib-dir lib --file <entry.aln> -O2 --check-only \
  --opt-notes --json --opt-notes-fn <fn>

# 2. Verify AIR/MIR structural invariants at -O1 and -O2 on your target program
build/alien-ir-verify --lib-dir lib --file <entry.aln>

# 3. Verify -O1 vs -O2 vs tight-GC runtime value, stderr, and exit-code parity
build/alien --lib-dir lib --file <entry.aln> -O1 --out-elf "$tmp_dir/o1.elf"
build/alien --lib-dir lib --file <entry.aln> -O2 --out-elf "$tmp_dir/o2.elf"
build/alien --lib-dir lib --file <entry.aln> -O2 --gc-size 65536 --out-elf "$tmp_dir/gc.elf"
rc=0; "$tmp_dir/o1.elf" > "$tmp_dir/o1.out" 2> "$tmp_dir/o1.err" || rc=$?; echo "$rc" > "$tmp_dir/o1.rc"
rc=0; "$tmp_dir/o2.elf" > "$tmp_dir/o2.out" 2> "$tmp_dir/o2.err" || rc=$?; echo "$rc" > "$tmp_dir/o2.rc"
rc=0; "$tmp_dir/gc.elf" > "$tmp_dir/gc.out" 2> "$tmp_dir/gc.err" || rc=$?; echo "$rc" > "$tmp_dir/gc.rc"
fail=0
for ext in out err rc; do
  diff -u "$tmp_dir/o1.$ext" "$tmp_dir/o2.$ext" || fail=1
  diff -u "$tmp_dir/o1.$ext" "$tmp_dir/gc.$ext" || fail=1
done
test "$fail" -eq 0

# 4. Verify unconditional per-compile Lean 4.36.0 refinement (direct-only subset)
build/alien --verify-compile -O2 --lib-dir lib --file <entry.aln> --out-elf "$tmp_dir/out.elf"

# 5. Run native validator suite + x86-64 real-ELF & silicon parity gate
build/alien-ir-verify --validator-tests
make test-tv-x86

# 6. Check Lean proof soundness and Perf-Guard budgets before handoff
make verify-tv-x86 verify-tv-validators
make check-perf-guard-quick
)
```

`make check` automatically runs `verify-tv-x86` (which also runs `tests/tv/tv_x86_model_test.aln` unconditionally), `verify-tv-validators`, and `test-tv` (when binutils, `qemu-aarch64`, and `node` are installed); `make test-tv-x86` remains available as a standalone target.

## 3. Validating Register Allocation Changes (`--check-alloc`)

The standalone Rideau-Leroy register allocation validator in [`tools/ir_verify/xa_irv_validators.aln`](../../tools/ir_verify/xa_irv_validators.aln) (proved sound by [`bench/verify/tv/TvCheckAlloc.lean`](../../bench/verify/tv/TvCheckAlloc.lean)) lets you optimize or rewrite register allocation, coalescing, spilling, and rematerialization without having to prove the allocator itself. If an allocation violates liveness, ABI, or GC rooting, the validator rejects it fail-closed.

### Live CLI Examples

Use either a single combined `(tv-alloc-pair-v1 ...)` file or split virtual/physical files (omitting `--wit` runs the built-in Kildall fixpoint witness synthesizer automatically):

```sh
tmp=$(mktemp -d)
cat > "$tmp/alloc.sexp" <<'EOF'
(tv-alloc-pair-v1
  (abi x64)
  (vreg (fn f (variant rawMv) (nhr nil 0 0 0) (max-gc 0)
          (params (a val) (b val))
          (blocks (block b0 () () (ret b a)))))
  (phys (fn f (blocks (block b0
          ((mov (reg 11) (reg 7)) (mov (reg 7) (reg 6)) (mov (reg 6) (reg 11))
           (mov (reg 0) (reg 7)) (mov (reg 2) (reg 6)))
          (p.ret (reg 0) (reg 2)))))))
EOF
build/alien-ir-verify --check-alloc "$tmp/alloc.sexp"

# Split form with automatic witness synthesis (supports --arch x86-64 or --arch aarch64)
cat > "$tmp/vreg.sexp" <<'EOF'
(fn f (variant rawMv) (nhr nil 0 0 0) (max-gc 0)
  (params (a val) (b val))
  (blocks (block b0 () () (ret b a))))
EOF
cat > "$tmp/phys.sexp" <<'EOF'
(fn f (blocks (block b0
  ((mov (reg 11) (reg 7)) (mov (reg 7) (reg 6)) (mov (reg 6) (reg 11))
   (mov (reg 0) (reg 7)) (mov (reg 2) (reg 6)))
  (p.ret (reg 0) (reg 2)))))
EOF
build/alien-ir-verify --check-alloc-pair "$tmp/vreg.sexp" "$tmp/phys.sexp" --arch x86-64
rm -rf "$tmp"
```

### Invariants Enforced Fail-Closed (`x86-64` and `AArch64`)

- **Parallel copy cycles and scratch registers:** Detects clobbered swaps and enforces target scratch rules (such as x86-64 `r11` scratch swaps and AArch64 `x16`/`x17`).
- **Live value preservation:** Rejects clobbering any register or slot still live along any reachable path, including simultaneous phi-edge swaps.
- **Callee-saved ABI discipline:** Rejects clobbering callee-saved registers without restoration before returns or tailcalls, and enforces NHR leaf save/restore rules.
- **GC pointer rooting and relocation safety:** Rejects storing live `.val` pointers in untraced `.rawSlot` slots across collecting calls, rejects storing raw `i64` scalars in counted `.gcSlot` slots, enforces `set-gc-hdr` bounds and frame-lifetime slot resets, and tracks `.derived` pointer provenance across safepoints.
- **Scalar rematerialization:** Rejects rematerialized constants whose value mismatches or whose definition does not dominate the use.

Note on current scope: `--check-alloc` and `--check-alloc-pair` validate standalone `(tv-alloc-pair-v1 ...)` / split S-expression pairs directly (the compiler does not yet dump pass pairs into them automatically during normal compilation). Reference fixtures for all 36 AM mutant families live in [`tests/ir_verify/xa_irv_tests_validators.aln`](../../tests/ir_verify/xa_irv_tests_validators.aln).

## 4. Validating CFG Reshaping Changes (`--check-reshape`)

The same-IR CFG reshaping validator in [`tools/ir_verify/xa_irv_validators.aln`](../../tools/ir_verify/xa_irv_validators.aln) (proved sound by [`bench/verify/tv/TvCheckReshape.lean`](../../bench/verify/tv/TvCheckReshape.lean)) validates control-flow optimizations (critical-edge splitting, jump threading, block cloning, branch polarity flips, and dead-edge pruning) using an origin map plus strictly decreasing stuttering ranks.

### Live CLI Examples

```sh
tmp=$(mktemp -d)
cat > "$tmp/reshape.sexp" <<'EOF'
(tv-reshape-pair-v1
  (src-data) (opt-data)
  (src (fn f (params (a i64)) (rets i64)
         (blocks (block s0 () () (ret a)))))
  (opt (fn f (params (a i64)) (rets i64)
         (blocks (block t0 () () (jmp t1))
                 (block t1 () () (ret a)))))
  (wit (f (origin (t0 s0) (t1 s0))
          (rank (t0 1) (t1 0))
          (ren (t0 (a a)) (t1 (a a)))
          (inv))))
EOF
build/alien-ir-verify --check-reshape "$tmp/reshape.sexp"

# Split form: omit --wit when target preserves source block names / empty forwarding,
# or pass --wit <wit.sexp> for renamed, split, or threaded blocks
cat > "$tmp/src.sexp" <<'EOF'
(fn f (params (a i64)) (rets i64)
  (blocks (block s0 () () (ret a))))
EOF
cat > "$tmp/opt.sexp" <<'EOF'
(fn f (params (a i64)) (rets i64)
  (blocks (block t0 () () (jmp t1))
          (block t1 () () (ret a))))
EOF
cat > "$tmp/wit.sexp" <<'EOF'
(wit (f (origin (t0 s0) (t1 s0))
        (rank (t0 1) (t1 0))
        (ren (t0 (a a)) (t1 (a a)))
        (inv)))
EOF
build/alien-ir-verify --check-reshape-pair "$tmp/src.sexp" "$tmp/opt.sexp" --wit "$tmp/wit.sexp"
rm -rf "$tmp"
```

### Invariants Enforced Fail-Closed

- **Termination and divergence preservation:** Stuttering ranks must strictly decrease on `.stay` edges, forbidding introduced loops/cycles and rejecting optimizations that collapse a diverging source loop into a terminating return.
- **Exact observable and 64-bit `BitVec` semantics:** Preserves ordered stateful effects (`occProj`), mutual tailcall chains, shared `dataEnv` layout, typed callable interfaces (`params`, `rets`, `attrs`), and exact 64-bit arithmetic/branch semantics.
- **Non-vacuous entry and renaming checks:** Requires `origin(entryT) = entryS`, empty `inv(entryT)`, bijective entry parameter renaming, bounded jump-threading depth (`maxThread` in `[1, 8]`), and unique block/parameter/section names.

## 5. Validating x86-64 Codegen & Real `-O2` ELFs (`make test-tv-x86`)

Whenever an optimization touches x86-64 instruction encoding (`src/ir/xa_ir_asm_enc.aln`), Pass-1 branch relaxation, runtime stubs (`src/xa_air_rt*.aln`), jump tables, `BTBL3` backtrace tables, or ELF64 emission, run `make test-tv-x86` and `make verify-tv-x86`.

### What `make test-tv-x86` Checks

[`tests/tv/tv_x86_model_test.aln`](../../tests/tv/tv_x86_model_test.aln) runs four legs end to end:

- **Leg 1 (Lean hygiene, build & Leg 1B live compiler-vs-model differential):** Runs `bench/verify/run_verify.aln --scan-lean-file` on all 8 Lean 4.36.0 modules under [`bench/verify/tv/x86/`](../../bench/verify/tv/x86/), compiles the 7 library `.olean`s with `-DwarningAsError=true` (`X64MutantsNeg.lean` is checked in `make verify-tv-x86`), and runs Leg 1B against live `build/alien-compiler --call xa-emit-elf-packed` bytes for all 7 `cmpRM64` forms + `ret` with 3 byte-mutation controls, 1 swapped-operand control (`sSw.flags.cf == some false`), equality, and a nonzero-displacement execution vector (pinning `X64{Syntax,Decode,Encode,Sem,Bridge}.lean` as `pinned-model`).
- **Leg 2 (Encoder & REX/ModR/M/SIB parity):** Runs `build/alien-ir-verify --check-encoder` (whose x86-64 `as --64` / `objdump` capability preflight lives inside `tools/ir_verify/xa_irv_core.aln` against the exact resolved binary paths, always running binutils-independent byte checks) plus 52 positive and 8 negative boundary instruction cases across `X64Decode`, `X64Encode`, compiled `.text` bytes, and optional `objdump` (7/7 `cmpRM64`, `[SKIP]` if absent).
- **Leg 3 (Unmodified real `-O2` ELFs):** Compiles 4 real `-O2` ELF64 executables (`get42`, `add2`, tail-call `fcall`, framed-trap/aligned-loop `loopsum`) via `xa-dump-air-m4b-image-to`, runs Lean `checkX64ElfStage3` (`rtClosure=true` + `.cmpRM64` stub decode) with complete RX stub coverage, live `@LBL` relocations, `BTBL2`/`BTBL3` validation, launcher/GC/FBIP runtime checks, and 1-byte ELF mutation fail-closed tests.
- **Leg 4 (Physical x86-64 silicon parity):** Runs all 44 Lean `stepX64` boundary vectors unconditionally (including 30 EFLAGS cases, `cmpRM64` non-equal/equal/nonzero-displacement vectors, `bsf`/`tzcnt`, and `INT64_MIN / -1` `#DE` / `SIGFPE`) and compares against live physical x86-64 CPU execution across all 36 baseline vectors plus up to 8 POPCNT/BMI1/BMI2 vectors supported by the host ISA (emitting `[SKIP]` and `PASSED-WITH-SKIPS` if an optional ISA extension is absent). The test writes the machine code itself, so this leg needs no C compiler or assembler.

When all four legs pass, the target then runs [`check-chaselev-layout.aln`](../../bench/verify/acr/check-chaselev-layout.aln): the uses of the scheduler context fields in the lowered ACR runtime, for all targets, against their reviewed table. It needs no Lean. Its printer is an x86-64 Linux program, so on another host it says `[SKIP]`; in CI that is a failure.

### Diagnosing `make test-tv-x86` Failures After an Optimization

- **`checkX64ElfStage3 returned false` (`rtClosure=false` or `rxCov=false`) in Leg 3C:** Your compiler or
  runtime change either emitted a new x86-64 encoding form inside a Tier-1 stub, emitted a new SSE2/Tier-2
  opcode inside a Tier-2 stub, or added a call to a new Tier-2 runtime leaf. Never silence the check;
  either add the Tier-1 instruction semantics to
  [`X64Syntax.lean`](../../bench/verify/tv/x86/X64Syntax.lean) /
  [`X64Decode.lean`](../../bench/verify/tv/x86/X64Decode.lean) /
  [`X64Encode.lean`](../../bench/verify/tv/x86/X64Encode.lean) /
  [`X64Sem.lean`](../../bench/verify/tv/x86/X64Sem.lean), or audit and update
  [`X64Bridge.lean`](../../bench/verify/tv/x86/X64Bridge.lean) (`isKnownTier2LeafSym` for exact leaf symbols
  or `isValidSse2PrefixOp` / `decodeTier2StepFull` for validated Tier-2 opcodes) with positive and negative
  regressions in [`X64MutantsNeg.lean`](../../bench/verify/tv/x86/X64MutantsNeg.lean).
- **Branch-relaxation or `.text` offset mismatch in Leg 3C:** If you changed Pass-1 short-branch relaxation in `src/ir/xa_ir_asm_enc.aln`, sync the mirror helper in [`tests/tv/tv_x86_model_test.aln`](../../tests/tv/tv_x86_model_test.aln) (`dumpOpFixedSize` / `canShortBr`) so the non-circular compiler-MIR dump matches emitted bytes exactly.
- **`BTBL2` / `BTBL3` or inter-segment layout failure:** Keep [`X64Elf.lean`](../../bench/verify/tv/x86/X64Elf.lean) fail-closed against forged raw sentinel/offset records (for example, `checkBtbl3TableAux` keys anonymous entries strictly on raw `lo32 == 1#32` and rejects mid-table zero fields).

## 6. Standards When Extending Validators or Proofs

- **Zero escape hatches:** Keep `0 sorry`, standard Lean axioms only (`propext`, `Classical.choice`, `Quot.sound`), `0 native_decide`, and `-DwarningAsError=true` across every file under [`bench/verify/tv/`](../../bench/verify/tv/).
- **Positive + negative mutant pairing:** Every new soundness check or newly allowed stub/opcode form must ship with both a positive proof and a planted-fault negative mutant proving the verifier rejects a single-field corruption.
- **Asymptotic Big-O discipline:** Validators run on real compiled functions; keep witness synthesis, map/tree indexing, and relocation matching strictly `O(N)` or `O(N log N)` (never quadratic scans over blocks, slots, or edges) and keep the 500-block scaling checks in `--validator-tests` fast (`< 10 ms`).
- **Pure-by-default `.aln` hygiene:** Keep [`tools/ir_verify/xa_irv_validators.aln`](../../tools/ir_verify/xa_irv_validators.aln) strictly pure (`ZERO defvar, ZERO setq, ZERO while`), formatted with `build/alien-fmt --check`, `<= 3,000` LOC per file, and `<= 150` LOC per function, placing unit-test fixtures under [`tests/ir_verify/`](../../tests/ir_verify/) so `size.tools.loc` stays cleanly under budget.

## Related Docs

- [Translation Validation User Guide](../translation-validation.md) | [x86-64 Model & H2 Validators Design](../designs/compiler/alien-tv-x86-validators-design.md)
- [Performance & Optimization Playbook](perf.md) | [Compiler & Backends Playbook](compiler.md) | [Formal Verification Playbook](verification.md)
