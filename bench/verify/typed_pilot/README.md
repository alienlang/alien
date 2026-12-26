# Typed `alien-lean --typed` Pilot Benchmark Suite

This directory holds the empirical Wave 3 pilot benchmark for additive native typed extraction (`alien-lean --typed`), the shared macro-free lemma library (`bench/verify/AlienTypedPrelude.lean`), and the static proof-only tactic pack (`bench/verify/AlienSimp.lean`).

See [`docs/designs/compiler/alien-lean-typed-design.md`](../../../docs/designs/compiler/alien-lean-typed-design.md) for the design specification.

## Scope Shipped vs Deferred

- **Shipped in `M.AlienNative`:** native Lean 4 carriers (`Int64`, `Int`, `Bool`, `UInt64`, `Array UInt8`/`Int32`/`Int64`, boxed `Array` with exact-`Int` `#(...)` literals, `List`, flat 1..4-tuples, dotted pairs, injective `Option`, Lean `structure`, module-qualified two-sided refinement narrowing with named alias resolution), signed-index normalization (`aArrGetI`, `a*ArrRefI`/`SetI`, `aStrByteAtI`) and non-negative fixed-width byte loads (`aStrU*AtI`), parallel-`let` capture-free lowering, structural/WF loop lowering (`Nat.fold`, structural `List` recursion, WF `Int`/`fx61` count-up/down, half-open/inclusive bisection, `u64-shr`/`fxshr`), and automatic fail-closed `*_aval_bridge` synthesis on the total scalar/fx/u64/tuple fragment.
- **Deferred (documented fail-closed omissions / manual bridges):** `inductive` ADTs in `M.AlienNative`, `Array.foldl` loop lowering, automatic compositional fuel-equivalence bridges for recursive loops (loops emit explicit `-- [unbridged: manual conditional fuel bridge required; ...]` comments and are proved via manual conditional fuel bridges such as `compress_bytes_le_tail_fuel_bridge`), and native `move_ranges` / DB list loops (omitted with explicit `-- [alien-lean --typed] omitted ...` comments).

## Empirical Proof-LOC, Byte, Category, and Matched Wall-Time Breakdown

All measurements below were recorded on Lean `4.36.0` (`--tstack=8192 -DwarningAsError=true`), Init-only, `0 sorry`, standard axioms only (`propext`, `Classical.choice`, `Quot.sound`), and verified against the frozen baseline proof files via clean-scope nonce-isolated Lean kernel statement parity (`check-typed-pilot-parity.aln --verify-all`) plus top-level `M` byte-equality against the baseline `*Extracted.lean` files.

- **One-time shared support libraries (reusable across all verified suites):**
  - `bench/verify/AlienPrelude.lean`: unchanged (`0` bytes diff), `17.40 s` `.olean` build
  - `bench/verify/AlienTypedPrelude.lean`: `1,332` LOC (`228` public axiom-verified theorems, macro-free), `5.45 s` `.olean` build
  - `bench/verify/AlienSimp.lean`: `104` LOC (exact 4 static proof-only tactic macros), `1.12 s` `.olean` build
  - Combined one-time shared support: `1,436` LOC
- **Pilot 1: IEEE-754 f32 Math (`lib/f32_math.aln`):**
  - Baseline (`bench/verify/f32_math/F32MathProof.lean`): `1,037` LOC (`58,997` B), `18` public theorems, `4.65 s` proof check (`0.55 s` extracted `.olean`)
  - Pilot (`bench/verify/typed_pilot/F32MathTypedPilot.lean`): `337` LOC (`24,841` B), `18/18` theorems kernel-parity-verified, `4.08 s` proof check (`4.97 s` typed extracted `.olean`)
  - Extracted `AlienNative`: `12` native defs, `10` automatic `*_aval_bridge` theorems, `2` unbridged, `0` omitted
  - Pilot theorem breakdown: `11` native-bridged/mixed, `7` legacy-extracted, `0` abstract-model
  - Reduction: **`3.08x`** handwritten proof LOC (`-700` LOC), **`2.37x`** bytes, `1.14x` faster proof check
- **Pilot 2: Zstd FSE and Huffman (`lib/compressors_mods/zstd_fse.aln`, `lib/compressors_mods/zstd_huff.aln`):**
  - Baseline (`bench/verify/zstd/ZstdFseHuffProof.lean`): `1,779` LOC (`102,035` B), `43` public theorems, `35.03 s` proof check (`1.76 s` extracted `.olean`)
  - Pilot (`bench/verify/typed_pilot/ZstdFseTypedPilot.lean`): `590` LOC (`48,752` B), `43/43` theorems kernel-parity-verified (all `35` pure/typed theorems proved unconditionally without `[AValModel]`), `34.92 s` proof check (`3.08 s` typed extracted `.olean`)
  - Extracted `AlienNative`: `20` native defs (incl. WF `compress_bytes_le_tail`), `10` automatic `*_aval_bridge` theorems, `8` unbridged, `5` omitted
  - Pilot theorem breakdown: `5` native-bridged/mixed (using `AlienNative` bridges + 2-hop WF fuel bridge), `15` legacy-extracted, `23` abstract-model
  - Reduction: **`3.02x`** handwritten proof LOC (`-1,189` LOC), **`2.09x`** bytes, matched proof check wall time
- **Pilot 3: AlienDB Storage and Routing (`11` shipped `lib/db/*.aln` modules):**
  - Baseline (`bench/verify/db/AlienDbExtractedProof.lean`): `1,643` LOC (`89,135` B), `68` public theorems, `6.66 s` proof check (`1.25 s` extracted `.olean`)
  - Pilot (`bench/verify/typed_pilot/AlienDbTypedPilot.lean`): `541` LOC (`44,556` B), `68/68` theorems kernel-parity-verified, `7.76 s` proof check (`3.19 s` typed extracted `.olean`)
  - Extracted `AlienNative`: `55` native defs, `39` automatic `*_aval_bridge` theorems, `12` unbridged, `5` omitted
  - Pilot theorem breakdown: `4` native-bridged/mixed, `63` legacy-extracted (shortened primarily by shared `AlienTypedPrelude` fix61/guard/bitfield/option-pair lemmas + `AlienSimp`), `1` abstract-model
  - Reduction: **`3.04x`** handwritten proof LOC (`-1,102` LOC), **`2.00x`** bytes, `+1.10 s` proof check wall time
- **Combined Aggregate Across All 3 Suites:**
  - Handwritten proof-file LOC: **`4,459` -> `1,468` LOC (`3.04x` handwritten proof LOC reduction, `-2,991` LOC)**
  - Handwritten proof-file bytes: **`250,167` B -> `118,149` B (`2.12x` byte reduction)**
  - Net LOC amortizing all `1,436` LOC of one-time shared support across only these 3 suites: **`4,459` -> `2,904` LOC (`1.54x`)**; every additional verified suite reuses `AlienTypedPrelude` + `AlienSimp` at `0` additional support LOC
  - Public theorems kernel-verified for exact statement parity: **`129/129`** (`18 + 43 + 68`)
  - Separate wall times: proof-file checks `46.34 s` -> `46.76 s` (`+0.42 s`); extracted `.olean` builds `3.56 s` -> `11.24 s`; full end-to-end `make verify-typed-pilot VERIFY_JOBS=4` `~3m04s` (closed 0700 regular-file open-fd snapshots via `pilot_snap.aln` rejecting symlinks, trusted baselines loaded from `troot`, freshness, full-envelope raw byte-offset top-level `M` equality, single resolved Lean `4.36.0` compiler binary past Elan shims passed via `--lean` to all 14 `--verify-acr-file` checks and one private `.olean` cache, Lean 4 kernel `Environment` elaborated-type + transitive helper + ownership parity across all 3 suites, and positive + 28-case diagnostic-verified negative/infra selftest)

## Verification Gates

```bash
make verify-typed-support
make verify-typed-pilot VERIFY_JOBS=4
```

Individual commands:

```bash
# Re-verify zero-drift alien-lean --typed extraction + raw top-level M byte-equality (zero Lean required)
./build/alien-run --lib-dir lib bench/verify/typed_pilot/check-typed-pilot-extraction.aln --check

# Re-verify full --verify-acr-file (14 modules) + Lean 4.36.0 kernel Environment parity + 28-case negative/infra selftest
./build/alien-run --lib-dir lib bench/verify/typed_pilot/check-typed-pilot-parity.aln --verify-all --jobs 4
```
