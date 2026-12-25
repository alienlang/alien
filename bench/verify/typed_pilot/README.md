# Typed Lean extraction pilots

The three pilots use **2.51x fewer handwritten proof lines** than their baselines
(`5,611 -> 2,232` LOC). The parity gate checks **137/137** public theorem statements.
It checks the elaborated types, helper dependencies and namespace ownership, not just names.

With `--import-prelude`, `alien-lean` emits native definitions in `M.AlienNative` by default.
`--typed` makes that choice explicit. `--untyped` selects the legacy boxed extraction.
The freshness gate compares the top-level boxed declarations byte for byte with the baselines.
See the [typed extraction design](../../../docs/designs/compiler/alien-lean-typed-design.md).

## Proof size and coverage

Counts below use physical lines and file bytes. They exclude generated extracts and shared support.
Elapsed times from earlier versions are not comparable to these proof files.

- **F32 math:** `18/18` public statements, `3.08x` fewer lines.
  - [Baseline](../f32_math/F32MathProof.lean): `1,039` LOC, `59,058` bytes.
  - [Pilot](F32MathTypedPilot.lean): `337` LOC, `24,841` bytes.
  - [Extraction](F32MathTypedExtracted.lean): `10` automatic bridges.
- **Zstd FSE and Huffman:** `51/51` public statements, `2.17x` fewer lines.
  - [Baseline](../zstd/ZstdFseHuffProof.lean): `2,859` LOC, `163,210` bytes.
  - [Pilot](ZstdFseTypedPilot.lean): `1,315` LOC, `101,961` bytes.
  - [Extraction](ZstdFseTypedExtracted.lean): `21` automatic bridges.
- **AlienDB storage and routing:** `68/68` public statements, `2.95x` fewer lines.
  - [Baseline](../db/AlienDbExtractedProof.lean): `1,713` LOC, `93,297` bytes.
  - [Pilot](AlienDbTypedPilot.lean): `580` LOC, `47,594` bytes.
  - [Extraction](AlienDbTypedExtracted.lean): `39` automatic bridges. `move_ranges` remains boxed.

The proof files total `315,565 -> 174,396` bytes. The shared
[AlienTypedPrelude](../AlienTypedPrelude.lean) adds `2,120` LOC and `339` public theorems.
[AlienSimp](../AlienSimp.lean) adds `104` LOC and four proof-only macros. Charging both libraries
once to these three pilots gives `2,232 + 2,120 + 104 = 4,456` LOC including support. Other suites reuse both libraries.

An automatic `*_aval_bridge` relates a native definition to its boxed counterpart on the stated
domain. An unbridged definition needs a separate proof, for example the conditional fuel bridge
for `compress_bytes_le_tail`. Statement parity alone does not establish this equivalence.

## Verification gates

```bash
make verify-typed-support
make verify-typed-pilot VERIFY_JOBS=2
```

To run the checks separately:

```bash
# Freshness and byte equality of the boxed declarations (no Lean required).
./build/alien-run --lib-dir lib bench/verify/typed_pilot/check-typed-pilot-extraction.aln --check

# Lean 4.36.0 kernel parity, axiom checks and negative controls.
./build/alien-run --lib-dir lib bench/verify/typed_pilot/check-typed-pilot-parity.aln --verify-all --jobs 2

# Edit the shipped sources, re-extract, and refute each frozen statement in the kernel (113 statements, 70 edits)
./build/alien-run --lib-dir lib --lib-dir bench/verify bench/verify/typed_pilot/check-typed-pilot-mutants.aln --jobs 2
```
