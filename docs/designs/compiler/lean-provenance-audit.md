# Lean 4 Proof Provenance Audit & Ratchet

This document defines how Alien records where each Lean 4 proof gets its definitions from, and which checks back that record. It covers the toolchain pin, the reusable `.pins` checker, the provenance tiers, the ratchet, and an inventory of the files under [`bench/verify/`](../../../bench/verify/) and [`lib/`](../../../lib/). The tag in each file is the source of truth. The lists below give the evidence behind it.

## Toolchain Pin & Enforcement Tooling

- **Repo-wide Lean 4 toolchain pin**: [`lean-toolchain`](../../../lean-toolchain) pins the default Elan toolchain to `leanprover/lean4:v4.36.0` (exact commit `611c117bfaf7b7ae1cfcf246ce6fba31e8f509e9`), unifying default `make verify-*` runs under Lean 4.36.0; `LEAN=` overrides stay optional in `Makefile`.
- **Reusable `.pins` verifier**: [`check-lean-pins.aln`](../../../bench/verify/check-lean-pins.aln) verifies
  prefix-SHA-256 manifests (`AlienWebWave7Safety.pins`, `AlienWebWave8Safety.pins`), `(ml-mobile-pin ...)`
  manifests (`MlMobile{Control,Layout,Plan,Quant}Proofs.pins` and `MlMobileVisionTypedProofs.pins`),
  `(pure-aln-gpu-sm90a-pin ...)` manifests (`PureAlnGpuSm90aProofs.pins`), `(db-mobile-pin ...)` manifests
  (`DbMobileProofs.pins`), and structured
  `(lean-pins ...)` (`AlienOSModel.pins`) or `key = value` manifests.
  - Pins live constants, struct offsets, enum tags, whole-prefix SHA-256 digests, and wired differential harnesses across `.aln`, `.h`, `.c`, `.cu`, `.cuh`, and `.lean` files.
  - Enforces repo containment, C whole-file `#ifndef` include guards, lexical comment/string/char/guillemet/raw-string masking, C octal/unsigned/width rules, Lean balanced expressions and inner/declared integer width bounds, `O(N+K)` cached per-file symbol indexing, strict clause kinds, and proof-binding `--expect-lean-file`; fails closed on any 1-value mismatch or missing symbol.
  - Check all 11 manifests, including [Control](../../../bench/verify/ml_mobile/MlMobileControlProofs.pins),
    [Vision](../../../bench/verify/ml_mobile/MlMobileVisionTypedProofs.pins), `AlienOSModel.pins` and
    `verify_touch_theorems.pins`: `build/alien-run --lib-dir lib bench/verify/check-lean-pins.aln --all --require-lean`
  - Run the 208 positive and negative self-tests:
    `build/alien-run --lib-dir lib bench/verify/check-lean-pins.aln --self-test`
  - Fail closed when no `lean` binary is installed: pass `--require-lean` (default emits an explicit `[SKIP]` line when `lean` is absent while still verifying `lean-toolchain`)
- **Provenance checker, auditor, and ratchet**: [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln) (implemented in [`bench/verify/rv_provenance.aln`](../../../bench/verify/rv_provenance.aln)) provides:
  - Single-file fail-closed check: `build/alien-run --lib-dir lib bench/verify/run_verify.aln --provenance-check <file.lean>`
  - Full repo human + JSON audit: `build/alien-run --lib-dir lib bench/verify/run_verify.aln --provenance-audit`
  - Git-diff ratchet with raw-blob `GIT_DIR/info/attributes` + `git read-tree` / `checkout-index` `--head` snapshot, global wiring invalidation (including deleted extraction scripts), and complete `O(P + F)` reverse dependency index: `build/alien-run --lib-dir lib bench/verify/run_verify.aln --provenance-ratchet origin/main [--head HEAD]`
  - Built-in positive and negative unit tests: `build/alien-run --lib-dir lib bench/verify/run_verify.aln --provenance-selftest`
  - Refresh generated debt: a generated `debt:spec-input` file may change only below its last theorem or axiom audit, inside its own namespace, and only while `check-lean-extraction.aln` and `run_verify.aln` each regenerate it from exactly one row, at the base and at the head.
  - Prune debt: a change may only remove whole theorems, definitions and queries, so everything kept stays in order with its exact text, except that a plain proof may be repaired without unproved words, options, literals or new declarations.
  - Statement links, decided by Lean: `build/alien-run --lib-dir lib bench/verify/run_verify.aln --statement-links <all|unverified|file.lean> [--update]`
  - Dedicated Make gate: `make verify-provenance` (runs `check-lean-pins --all --require-lean`, `--provenance-audit`, `--statement-links unverified`, and [`tests/tooling/lean_provenance_test.aln`](../../../tests/tooling/lean_provenance_test.aln))

## Proof Provenance Specification

Every `.lean` file under `bench/verify/` or `lib/` has one class. Only the first three are bound to code:

- **`extracted-typed`, `extracted-boxed`:** generated files. The audit reads the class from the banner that opens the file, so nobody edits generated output.
- **`proof-of-extracted`:** handwritten proofs over definitions extracted from shipped code. Old name: `extracted`.
- **`pinned-model`:** a handwritten model with checked pins or a wired harness that compares it with the live code. It covers the pinned values and the tested inputs, nothing else.
- **`proof-of-unshipped`:** handwritten proofs over definitions extracted from code that does not ship.
- **`design-model-only`:** an abstract model that nothing binds to shipped `.aln`. Old name: `design-spec`.

Old names get the same checks as the new ones, with two differences. Only the new names require the notice below. An `extracted` file whose source does not ship is counted as `proof-of-unshipped`, while `proof-of-extracted` is refused there. New files use the new names, and a file that has a new name keeps it.

A handwritten proof carries exactly one `-- @alien-proof:` header in lines 1..30, outside block comments, guillemets and literals, with no duplicate or late tag anywhere in the file.

**A `design-model-only` or `proof-of-unshipped` tag must be followed, on the next line, by one of two exact notices.** The first is for a file in which no theorem is over shipped code:

```lean
-- @alien-proof: design-model-only
-- This file does not detect regressions in shipped .aln code.
```

The second is for a file that also holds theorems over shipped code. The checker requires the one that fits:

```lean
-- Only some theorems in this file detect regressions in shipped .aln code.
```

**A file that mixes bound and unbound claims takes the weaker class** and says so in its header. It keeps its `extract:*` role in the lockfile, so its extraction links and freshness wiring stay checked. A public lemma about the prelude, `AlienSModel` or a reference spec does not make a file mixed when the file states nothing about hand-written copies of shipped behavior. When it is unclear whether a proof detects a regression in shipped code, it is not bound.

### What Counts as Shipped

A module comes from the files that its extraction reads. The checker takes them from the rows of the two gates that extract it again, [`run_verify.aln`](../../../bench/verify/run_verify.aln) and [`check-lean-extraction.aln`](../../../bench/verify/check-lean-extraction.aln). There is no second list.

- **What the extractor reads decides.** An Alien-S row reads the files in its arguments, so its source field only has to agree. A `roots` suite reads the file that its roots file names.
- **Everything that either gate reads counts, and every source has to be a file of the tree.** When a file is missing, or an entry contradicts itself, the source is not established, and no extracted tag passes.
- **Only plain text counts:** paths spelled in full, without `.` or `..` segments, and the few expressions the registries use.
- **An inline `-- BEGIN EXTRACTED` block** comes from everything that its own check names. A new one says where it comes from in an `-- @alien-source: <path>` line, and a wired `check-*-extraction.aln` must name that path and the proof file. A proof has exactly one block, and its marker lines occur nowhere else, not even in a comment, because a check finds the block by that text.
- **Sources of indirect imports count**, through handwritten modules too.
- **One source that does not ship is enough to exclude the whole file.**

Typed Alien-S files may end in `.als`. Every rule treats them like `.aln` files. When a source is renamed, its registration must name the new path in the same change. Its lockfile row and pin clauses then carry over. A copy under the other extension beside the old file does not count as a rename.

- **Shipped:** `.aln` files under `src/`, `ext/` and `tools/`, and a module under `lib/` that shipped code imports or that is public library API for users. The `*_checked` codecs, `f32_math.aln` and the `lib/db/` feature modules are public API.
- **Public API that no other shipped module imports** still ships, but say so: tests may import it, but a proof over it covers nothing that Alien itself runs. The audit counts these files, and the count is in the [verification inventory](../../verification-and-security.md#complete-lean-4-verification-inventory).
- **Not shipped:** `bench/`, `tests/`, fixtures, self-tests and spec mirrors.
- **Not shipped: `examples/`.** An example shows how to use Alien. Users copy it, but no release package contains it. That holds for deployed examples such as the playground too. A proof over an example detects regressions in that example only. The files are listed under [Proofs over Code That Does Not Ship](#proofs-over-code-that-does-not-ship-27).
- **Not shipped: reference models, mirrors and proof kernels, wherever they live.** Some modules under `lib/` restate or model other code so that `alien-lean` can extract it, and no other shipped module imports them. Changing the code they restate does not change them. The checker lists them in `mirror-manifest`. Drop a line there once shipped code imports the module.

### Ratchet

[`proof_value.lock`](../../../bench/verify/proof_value.lock) and the trusted-base comparison already reject new, renamed and swapped debt, new untagged files, and undeclared changes to the definitions and statements of a debt file. The classes add these rules:

- **No new abstract models.** No new file can start as `design-model-only` under any lockfile role. Retiring one does not buy room for another. An untagged file may be classified once.
- **Wrong tags can be corrected.** A file may move to a weaker class when nothing below its opening `--` lines changes. After that it is frozen like any other file of its class.
- **A header cannot promote.** An abstract model becomes `proof-of-extracted` only when it has an `extract:*` role and every public theorem is about extracted code. Any proof becomes `pinned-model` only with a `pinned:*` role and evidence that did not exist before.
- **A mixed file can shrink.** It may drop its unbound theorems or make them `private`, and becomes bound once none is left. Its bound theorems stay.
- **No new unbound claims.** Every public theorem of a new extracted proof must be about extracted code. So must every public theorem added to an existing one, to a mixed file or to an audit driver. A driver or benchmark proof without a tag may not gain one at all, except in a part that `check-lean-extraction.aln` generates again. Make helper lemmas `private`.
- **Everything extracted has its own check.** Each imported extracted module and each inline block needs live freshness wiring. One never vouches for another. `check-lean-extraction.aln` names every proof, so being named there is no check of a block.
- **Imports resolve in the whole tree.** An import that matches no single file is an error, and a hand-written module that is only named like an extracted one counts as hand-written. A change to any module that a proof reaches through its imports rechecks the proof.
- **New files use the new tag names.**
- **Evidence lines stay.** An `@alien-pins`, `@alien-diff-harness` or `@alien-extraction-check` line may go only with a role change, or when the file it names is gone and another line of its kind remains.
- **A debt file may be corrected in place.** Comments, proofs and private lemmas are free, except of a theorem that has an attribute, that a statement, definition or other command names, or that the checker cannot cut with certainty into statement and proof: such a theorem counts as a whole. Everything else that differs needs a record in `changed_statements.txt`: a public statement, even one that only grows, a definition, private ones included, with its attributes, modifiers, `open N in`, line breaks and blanks (empty lines and blanks at the end of a line do not count), and the outline, which is every other command in its order together with the place of each declaration. The file may not gain a public theorem, an unproved word or a tactic that can leave a hole, such as `sorry`, `axiom`, `try?` or `grind +trace`, a command that the checker does not read, or a higher limit, and it keeps its lock role; a `debt:spec-input` file keeps its stricter rule: header, pruning or the refresh by its extractor.
- **No conjunct disappears.** When a public statement changes in place, each old conjunct must still be there, or a changed one of its own must have all its names. A conjunct whose names also occur in the others counts too. A side of `<->` only stands for a side of `<->`. The same holds for the conjuncts of a local predicate behind the statement when it is a plain definition. Inductive, recursive and `Bool` predicates are left to the reviewer.
- **A support file only grows, unless a gate generates it again.** Nothing else compares it with code. A public theorem in a `support:*` file, except `support:negative`, may gain conjuncts and lose premises. In an equation, a string or a number other than 0 and 1 may take a new value, such as a new digest. The local definitions behind a statement stay as they are, apart from string constants. A file that `run_verify.aln` or `check-lean-extraction.aln` writes and compares as a whole follows the rules for bound proofs instead, whatever its role. In a file whose first part is generated, that holds for the first part.
- **A support file is deleted or moved only with a record.** Without one, nothing would remember what it said, and a weaker file could take its name in the next push. Only `support:generated` modules may go freely, because their extraction writes them.
- **Generated files fail closed.** The check fails when the banner names no known extraction mode, when it is not the first line, or when a tag contradicts it.

The trusted gate runs the checker from the base commit. A push that changes the checker and then relies on the change needs two pushes.

#### Changing a Statement on Purpose

When the ratchet refuses an honest change, the push declares it in [`changed_statements.txt`](../../../bench/verify/provenance/changed_statements.txt).

1. A record has three lines: `@ path name`, `- old text` and `+ new text`. The refusal prints the lines to add, and they are accepted as printed.
2. A record names what changed: the theorem, each local definition behind it whose text differs (in a debt file, each definition that differs), and `(context)` when an `import`, `open`, `variable` or similar command differs, which in a debt file is part of `(outline)`. The record of a debt file quotes the text without comments: each line that is not empty, as its indentation and its text without blanks at the end, with a backslash between lines. A string appears as a digest. For a deleted support file it is `@ path (file)`, `- kept`, `+ deleted`.
3. The ratchet needs a record for each of these changes. A record without its change, a repeated one and a malformed one all fail.
4. A record allows its change once. Records that are already on main allow nothing and may be removed. To make the same change again, remove the old record in an earlier push.
5. No record excuses a dropped theorem or one that became trivial. The reviewer compares the two texts.

### Lean Decides What a Statement Is About

The text scan is only a fast early screen. It has been misled by qualified theorem names, constructors, fields and bound variables, and no list of such cases is ever complete. The answer that counts comes from Lean.

`--statement-links` loads the compiled module and takes each public theorem of a file that has an extracted tag or an `extract:*` role. It asks whether the statement reaches a definition of an extracted module that the file imports, directly or not, or of the inline block, following hand-written definitions. Extracted types, instances and proofs do not count.

- **Each file needs at least one linked theorem.** Helper facts are allowed, but only the ones listed in [`unlinked_theorems.txt`](../../../bench/verify/provenance/unlinked_theorems.txt). The list must match what Lean says, line for line, and no line may be repeated.
- **The list only shrinks.** The ratchet rejects a line that the trusted base does not have, unless the theorem moved with its file. So a new public theorem is linked, or it is made `private`.
- **No file is left out.** `--verify-acr-file` runs the check on the module it has just compiled. `make verify-provenance` judges every other proof: all those for which [`rv_mk_wiring.aln`](../../../bench/verify/rv_mk_wiring.aln) finds no such call that always runs. When it is unsure, the proof is judged again. The ratchet fails when that line is missing from the Makefile.
- **Every proof over extracted code is compiled in full.** `unverified` leaves out the proofs that a command of `make verify` surely passes to `--verify-acr-file`, by name or on the list of `tests/crypto/run_verify_crypto.aln`. It compiles all others with their proofs, and Lean must find no `sorry` and no axiom beyond its three standard ones. So a forgotten Makefile line cannot hide a false theorem. Only the generated theorems of extracted modules are skipped (`debug.proofAsSorry`). Abstract and pinned models are not compiled here.
- **A forged list is caught late.** The ratchet has no Lean and trusts the list. `make verify` catches a wrong one.

To check one file, pass its path. After removing or binding a listed theorem, run `--statement-links all --update`, or the same with one path.

### What the Checker Cannot Decide

Lean can show that a statement never reaches extracted code, but not that a statement which reaches it depends on it. These cases need a mutation or a reader, and a dispute about one is settled by a reproduction, not by another text rule:

- **A gratuitous mention.** `demoVal = demoVal /\ handStep n > n` names extracted code and says nothing about it. Mutate the shipped source, extract it again and see whether Lean rejects the theorem.
- **A mixed file that was tagged before these rules.** The checker does not compare existing theorems with each other. Two files that their owner has not corrected yet are listed in `overclaimed-manifest` and counted as abstract models.
- **A changed statement of a bound proof.** Shipped code changes, and its theorems change with it. A new bound, value or premise with the same names is accepted, and a reviewer has to compare the two statements.
- **A local predicate that cannot be unfolded.** The conditions of an inductive, recursive or `Bool` predicate can change without a record, for example when a constructor loses a premise. A reviewer has to compare them.
- **A mirror under `lib/` that is not on the list.** Whether a module is a model or public API is a judgment. The audit only counts the ones that no other shipped module imports. A listed mirror stays one under either extension and in any topic folder. When it moves elsewhere, its line moves in the same push, and a line without its file fails.
- **A source that a check hides.** The checker reads the paths that an extraction script names. A script that builds a path at run time can read another file, and only running it shows that.

### Checks per Tier

- **`-- @alien-proof: proof-of-extracted`, or `extracted`**
  - Must import at least one existing `*Extracted*.lean` module (resolved strictly within the proof's subsystem root) OR carry balanced top-level `-- BEGIN EXTRACTED` / `-- END EXTRACTED` markers outside strings and block comments. All checks share one import parser, which reads several imports on one line, `import all` and imports split over lines.
  - Every extraction source must ship, and at least one public theorem must be about an extracted definition.
  - Must be covered by a live extraction freshness check (`check-*-extraction.aln`, `os_spec_extract.aln`, `run_verify.aln`, or an explicit repo-contained wired `-- @alien-extraction-check: <path>` `.aln` script referencing the module by exact repo-relative path).
- **`-- @alien-proof: proof-of-unshipped`**
  - The same checks, except that the opening comment lines must hold the notice and name every source that does not ship.
- **`-- @alien-proof: pinned-model`**
  - Used for runtime, hardware, C11, or GPU models where pure `.aln` extraction is not applicable.
  - Must pass live execution of trusted [`check-lean-pins.aln`](../../../bench/verify/check-lean-pins.aln) on every referenced (`-- @alien-pins: <path>`) or sibling `<stem>.pins` manifest (verifying `--expect-lean-file <this-proof>` with `>= 1` non-tautological proof-binding clause beyond `lean-version`), and/or:
  - reference a dedicated repo-contained `.aln`/`.lean` differential harness (`-- @alien-diff-harness: <path>`, never self, `Makefile`, or `run_verify.aln`) wired in `Makefile` / `run_verify.aln` / `verif_targets.aln` that references this proof by exact repo-relative path (for `.aln` harnesses) or resides in the same directory and executes `import <Stem>` (for `.lean` harnesses).
- **`-- @alien-proof: design-model-only`, or `design-spec`**
  - Used for abstract protocol theorems, mathematical reference specs imported by extracted proofs, or machine-model comparison benchmarks.
  - Must never carry a mechanical extraction generator header (negated prose explaining a model is not extracted is allowed), or a `-- BEGIN EXTRACTED` block outside an `extract:*` role.
  - Must match its registered lockfile row exactly. Any extracted module it imports needs live freshness wiring, and any evidence line it carries is still run.
- **Strict exemption rules (zero basename wildcards)**:
  - Generated files either belong to the static prelude/contract manifest or carry a verified mechanical generator
    header in lines 1..10 and are wired into live extraction runners. Files with inline `-- BEGIN EXTRACTED` blocks
    are not generated-file exemptions. Preludes and certificates are counted
    apart because they hold no extracted definitions.
  - Negative fixtures (`14` files): strictly enumerated by exact repo-relative path in the 14-file negative-fixture manifest inside [`bench/verify/rv_provenance.aln`](../../../bench/verify/rv_provenance.aln) (new files named `*Neg.lean` or `*_neg_*.lean` cannot bypass provenance checks).
  - Invalid, duplicate, or misplaced (`> line 30`) `-- @alien-proof:` headers fail closed even on exempt files.

## Snapshot Inventory Summary

- **Current `--provenance-audit` snapshot:** `481` files. Print it with
  `build/alien-run --lib-dir lib bench/verify/run_verify.aln --provenance-audit`, which fails when counts are stale.
  - `168` generated: `116` `extracted-typed`, `42` `extracted-boxed`, `10` preludes and certificates.
    `2` support libraries. `14` negative fixtures.
  - `297` proof files: `149` `proof-of-extracted`, `27` `proof-of-unshipped`, `10` `pinned-model`,
    `109` `design-model-only`, `2` support proofs. None is untagged or invalid.
    The counts include files that still use the older names.
  - The two support proofs are `bench/verify/os/net/AlienOsWlCert.lean` and `bench/verify/vault/AlienOsVaultCert.lean`. They check demo policies that are copied by hand, have a `support:*` role, and are not counted as bound.
- **Theorem counts by class** live in the [verification inventory](../../verification-and-security.md#complete-lean-4-verification-inventory). The same audit fails when they are stale.
- **[Proof value](../../../bench/verify/audit_proof_value.aln)** covers 483 Lean files, including the U64
  benchmark and diffusion driver outside those two trees. This structural audit records 192 quarantined
  extracts and pinned models, 189 support files and 102 debt files. No claims qualify for Tier A, Tier B-TV or Tier B-DIFF.
  It reports 8 resource overrides across 4 files.
- **[Extraction manifest](../../../bench/verify/check-lean-extraction.aln)**: `--check-manifest` reports
  173 checks covering all registered extraction targets.
- **Quantization layout:** [QuantProofs.lean](../../../bench/verify/ml/QuantProofs.lean) has an inline
  typed extraction from [lib/ml/quant.aln](../../../lib/ml/quant.aln).
  [check-quant-extraction.aln](../../../bench/verify/ml/check-quant-extraction.aln) checks the extracted block
  byte for byte and refutes 11 source faults across all eight public theorems under `make verify-ml`.
- **AlienOS `--typed` Extracted Proof Migration (Waves 1 & 2)**:
  - **Wave 1** added 3 `--typed` generated modules (`OsRefKernelTypedExtracted.lean`, `OsSpecTypedExtracted.lean`, `OsFsFlashJournalTypedExtracted.lean`; 36 generated public theorems) and 3 `-- @alien-proof: extracted` suites (`OsRefKernelTypedProofs` `RK1..RK13`, `OsSpecTypedProofs` `OSP1..OSP15`, `OsFsFlashJournalTypedProofs` `FJE1..FJE15`; 79 public / 136 total), plus fixed `OsAccessSafety.lean`'s `[AValModel]` synthesis.
  - **Wave 2** added 4 `--typed` generated modules (`OsFsWireTypedExtracted.lean`, `OsBootKeystoreTypedExtracted.lean`, `OsIpcCapTypedExtracted.lean`, `OsNetHardeningTypedExtracted.lean`; 136 auto `*_aval_bridge` theorems) and 4 `-- @alien-proof: extracted` suites (`OsFsWireTypedProofs` `FSW1..FSW14`, `OsBootKeystoreTypedProofs` `BK1..BK15`, `OsIpcCapTypedProofs` `IC1..IC15`, `OsNetHardeningTypedProofs` `NHT1..NHT14`; 194 public / 309 total, `0 sorry`, 100% `#print axioms` audited).
  - Combined `bench/verify/os/typed_extract/` totals: 14 files (7 generated + 7 proof suites), 273 public theorems (172 generated + 101 handwritten) / 445 total theorems across 14 canonical `lib/os/*.aln` production modules + `os_spec_extract.aln`.
  - Audited the 9 targeted Layer-0, SMP, Flash-Journal, and Vault modules: `AlienOSModel.lean` stays `pinned-model`; `CapProofs`/`FrameProofs`/`IpcProofs`/`MovePageProofs`/`KernelInvariants`/`OsFsFlashJournalSafety`/`ConcurrentSmpProofs`/`OsVaultLockDag` stay `design-spec` (abstract state-machine/weak-memory/DAG specs; `ConcurrentSmpProofs.lean` blocked on `alien-lean --alien-s` `fence-rw` lowering).
- **Original 318-file baseline breakdown** (kept for history): `318` `.lean` files (`94` exempt generated outputs/preludes, `14` negative fixtures, `210` audited proof files).
  - **OS/XR domain totals after Wave 2**: `64` extracted (`63` tagged `-- @alien-proof: extracted`, including all 7 `bench/verify/os/typed_extract/*TypedProofs.lean` suites, + `1` untagged `EmbeddedKitProofs.lean`), `1` tagged `pinned-model` (`AlienOSModel.lean`), `14` tagged `design-spec`, `1` untagged (`InterlockFsm.lean`); **0 untagged** in `os/`, `os/typed_extract/`, `os_net_extract/`, `vault/`, `whole_v2..4/`, and `audio_rt/`.

## Extracted Proof Files in the Baseline Breakdown (103)

The original baseline's extracted proofs plus the 7 AlienOS `--typed` suites. All of them are tagged. This list records which module each proof imports, not its class: see [mixed files](#mixed-files-12) and [proofs over code that does not ship](#proofs-over-code-that-does-not-ship-27). Entries read proof file (imported extracted module), with the extraction check per group.

- **Core/ACR & Compiler** (10 files)
  - `bench/verify/alien_proofs.lean` (`alien_extracted`); check: [`bench/verify/run_verify.aln`](../../../bench/verify/run_verify.aln) (live `alien-lean` Workload 5 extraction)
  - `bench/verify/alien_s/A64HalRefinementProofs.lean` (`ExtractedA64Hal`), `bench/verify/alien_s/AlienFsS2Proofs.lean` (`ExtractedAlienFsS2`), `bench/verify/alien_s/IsrAtomicsProofs.lean` (`ExtractedIsrAtomics`), `bench/verify/alien_s/RuntimeLeavesProofs.lean` (`ExtractedRuntimeLeaves`); check: `bench/verify/run_verify.aln` (`--alien-s-extract`)
  - `bench/verify/codec/CodecEmitProof.lean` (`CodecEmitExtracted`; check `bench/verify/check-lean-extraction.aln --suite codec`), `bench/verify/f32_math/F32MathProof.lean` (`F32MathExtracted`; check `bench/verify/check-lean-extraction.aln --suite f32-math`); `bench/verify/swiss_map/SwissMapProof.lean` (`SwissMapExtracted`; check `bench/verify/check-lean-extraction.aln --suite swiss-map`)
  - `bench/verify/zstd/ZstdFseHuffProof.lean` (`ZstdFseExtracted`), `bench/verify/zstd/ZstdSeqFrameProof.lean` (`ZstdFrameExtracted`); check: `bench/verify/check-lean-extraction.aln --suite zstd`
- **Quality/Crypto** (22 files; tagged `-- @alien-proof: extracted`: `JwtCheckedProof.lean`, `MsgpackCheckedProof.lean`)
  - Each `*_checked` proof is checked by its `bench/verify/extraction_manifest.txt` suite (`check-lean-extraction.aln --suite <name>-checked`): `bench/verify/asn1_checked/Asn1CheckedProof.lean` (`Asn1CheckedExtracted`; `bench/verify/check-lean-extraction.aln --suite asn1-checked`), `bench/verify/cbor_checked/CborCheckedProof.lean` (`CborCheckedExtracted`; `bench/verify/check-lean-extraction.aln --suite cbor-checked`)
  - `bench/verify/dns_checked/DnsCheckedProof.lean` (`DnsCheckedExtracted`; `bench/verify/check-lean-extraction.aln --suite dns-checked`), `bench/verify/http2_checked/Http2CheckedProof.lean` (`Http2CheckedExtracted`; `bench/verify/check-lean-extraction.aln --suite http2-checked`)
  - `bench/verify/jwt_checked/JwtCheckedProof.lean` (`JwtCheckedExtracted`; `bench/verify/check-lean-extraction.aln --suite jwt-checked`), `bench/verify/msgpack_checked/MsgpackCheckedProof.lean` (`MsgpackCheckedExtracted`; `bench/verify/check-lean-extraction.aln --suite msgpack-checked`)
  - `bench/verify/proto_checked/ProtoCheckedProof.lean` (`ProtoCheckedExtracted`; `bench/verify/check-lean-extraction.aln --suite proto-checked`), `bench/verify/quic_checked/QuicCheckedProof.lean` (`QuicCheckedExtracted`; `bench/verify/check-lean-extraction.aln --suite quic-checked`)
  - `bench/verify/tls13_checked/Tls13CheckedProof.lean` (`Tls13CheckedExtracted`; `bench/verify/check-lean-extraction.aln --suite tls13-checked`), `bench/verify/wire_checked/WireCheckedProof.lean` (`WireCheckedExtracted`; `bench/verify/check-lean-extraction.aln --suite wire-checked`); `bench/verify/ws_checked/WsCheckedProof.lean` (`WsCheckedExtracted`; `bench/verify/check-lean-extraction.aln --suite ws-checked`)
  - Checked by `bench/verify/crypto/check-*-extraction.aln` (8 scripts): `bench/verify/crypto/AesCtExtractedProof.lean` (`AesCtExtracted`), `bench/verify/crypto/ChaChaGhashExtractedProof.lean` (`ChaChaGhashExtracted`), `bench/verify/crypto/Field25519ExtractedProof.lean` (`Field25519Extracted`), `bench/verify/crypto/MlDsaNttExtractedProof.lean` (`MlDsaNttExtracted`)
  - `bench/verify/crypto/MlKemNttExtractedProof.lean` (`MlKemNttExtracted`), `bench/verify/crypto/NoiseExtractedProof.lean` (`NoiseExtracted`), `bench/verify/crypto/P256ExtractedProof.lean` (`P256Extracted`), `bench/verify/crypto/Poly1305ExtractedProof.lean` (`Poly1305Extracted`)
  - `bench/verify/crypto/Scalar25519ExtractedProof.lean` (`Scalar25519Extracted`), `bench/verify/crypto/TlsQuicHelpersExtractedProof.lean` (`TlsQuicKeyScheduleExtracted`), `bench/verify/crypto/TlsQuicKeyScheduleExtractedProof.lean` (`TlsQuicKeyScheduleExtracted`), `bench/verify/crypto/TlsSansIoExtractedProof.lean` (`TlsSansIoExtracted`)
- **OS/XR** (64 files, all tagged)
  - `bench/verify/audio_rt/AdspHelpers.lean`: inline `-- BEGIN EXTRACTED` / `-- END EXTRACTED` block; check: `Makefile` `verify-audio-rt` (`alien-lean --roots` byte-check)
  - `bench/verify/interlock/EmbeddedKitProofs.lean` (`DspSignalExtracted`, `InterlockExtracted`, `Crc8FrameExtracted`, `PowerBudgetExtracted`); check: `Makefile` `verify-interlock` (`tests/os/run_interlock_verify_test.aln`)
  - Checked by [`bench/verify/os/os_spec_extract.aln`](../../../bench/verify/os/os_spec_extract.aln) + `bench/verify/run_verify.aln` (38 files):
    - `bench/verify/os/ui/AlienOsDesktopEndToEnd.lean` (`OsUiAccessExtracted`, `OsUiHwSmExtracted`, `OsUiProtoSmExtracted`, `OsUiMediaSmExtracted`, `OsUiCompositorExtracted`, `OsUiSessionSmExtracted`), `bench/verify/os/net/AlienOsWlCert.lean` (`OsNetWlExtracted`)
    - `bench/verify/os/OsAccessObligations.lean`, `bench/verify/os/OsAccessSafety.lean` (`OsAccessExtracted`); `bench/verify/os/OsBootAccessObligations.lean`, `bench/verify/os/OsBootAccessSafety.lean` (`OsBootAccessExtracted`)
    - `bench/verify/os/OsBootCommitSafety.lean`, `bench/verify/os/OsBootCtlSafety.lean`, `bench/verify/os/OsInitSafety.lean`, `bench/verify/os/OsKeystoreSafety.lean` (`OsBootSmExtracted`); `bench/verify/os/OsBootM5Safety.lean` (`OsBootM5SmExtracted`)
    - `bench/verify/os/OsDevAccessObligations.lean`, `bench/verify/os/OsDevAccessSafety.lean` (`OsDevAccessExtracted`); `bench/verify/os/net/OsNetAccessBridge.lean` (`OsAccessExtracted`, `OsNetAccessExtracted`)
    - `bench/verify/os/net/OsNetAccessObligations.lean`, `bench/verify/os/net/OsNetAccessSafety.lean` (`OsNetAccessExtracted`); `bench/verify/os/net/OsNetBrowserTabSafety.lean` (`OsNetBrowserTabExtracted`)
    - `bench/verify/os/net/OsNetFreestandingBridge.lean` (`OsNetAccessExtracted`, `ExtractedOsNetFreestanding`); `bench/verify/os/net/OsNetH3Safety.lean` (`OsNetH3Extracted`); `bench/verify/os/net/OsNetIpv6Safety.lean` (`OsNetIpv6Extracted`)
    - `bench/verify/os/net/OsNetQuicSafety.lean` (`OsNetQuicExtracted`), `bench/verify/os/net/OsNetTcpSafety.lean` (`OsNetTcpExtracted`), `bench/verify/os/net/OsNetTcpSrvSafety.lean` (`OsNetTcpSrvExtracted`), `bench/verify/os/net/OsNetTlsNativeSafety.lean` (`OsNetTlsNativeExtracted`)
    - `bench/verify/os/net/OsNetWlObligations.lean`, `bench/verify/os/net/OsNetWlSafety.lean` (`OsNetWlExtracted`); `bench/verify/os/net/OsNetWlV4CompSafety.lean` (`OsNetWlV4CompExtracted`); `bench/verify/os/net/OsNetWlV4Safety.lean` (`OsNetWlExtracted`, `OsNetWlV4Extracted`)
    - `bench/verify/os/ui/OsUiAccessObligations.lean`, `bench/verify/os/ui/OsUiAccessSafety.lean` (`OsUiAccessExtracted`, `OsAccessExtracted`); `bench/verify/os/ui/OsUiCompositorSafety.lean` (`OsUiCompositorExtracted`); `bench/verify/os/ui/OsUiHwSmSafety.lean` (`OsUiHwSmExtracted`)
    - `bench/verify/os/ui/OsUiMediaSmSafety.lean` (`OsUiMediaSmExtracted`), `bench/verify/os/ui/OsUiProtoSmSafety.lean` (`OsUiProtoSmExtracted`), `bench/verify/os/ui/OsUiSessionSmSafety.lean` (`OsUiSessionSmExtracted`); `bench/verify/os/ui/OsUiV2SmSafety.lean` (`OsUiV2SmExtracted`, `OsBootAccessExtracted`, `OsUiAccessExtracted`, `OsAccessExtracted`)
    - `bench/verify/os/OsWholeSystemObligations.lean`, `bench/verify/os/OsWholeSystemSafety.lean` (`OsWholeSystemExtracted`, `OsAccessExtracted`, `OsNetAccessExtracted`, `OsUiAccessExtracted`, `OsDevAccessExtracted`, `OsBootAccessExtracted`)
  - Checked by `bench/verify/run_verify.aln` + [`bench/verify/check-lean-extraction.aln`](../../../bench/verify/check-lean-extraction.aln):
    - `bench/verify/os_net_extract/OsNetHardeningExtractionProofs.lean` (`OsNetHardeningExtracted`; `NHE1..NHE4`), `bench/verify/os_net_extract/OsNetWlSmExtractionProofs.lean` (`OsNetWlSmExtracted`; `WSME1..WSME4`); `bench/verify/os_net_extract/OsNetWlV4SmExtractionProofs.lean` (`OsNetWlV4SmExtracted`; `WSM4E1..WSM4E4`)
  - `bench/verify/os/OsCapstoneBridge.lean` (`ExtractedUnified`); check: `tests/os/run_os_capstone_verify_test.aln` (`tools/os_unified_extract.aln --check`)
  - `bench/verify/os/extract/S1RefinementProofs.lean` (`ExtractedS1`; check `tests/run_os_extract_lean_test.aln`, `Makefile` `verify-os-extract`), `bench/verify/os/extract/UnifiedRefinementProofs.lean` (`ExtractedUnified`; check `tests/os/run_os_unified_extract_test.aln`, `Makefile` `verify-os-unified-extract`)
  - `--typed` suites, checked by `bench/verify/run_verify.aln` (`Makefile` `verify-os-typed-extract`):
    - `bench/verify/os/typed_extract/OsBootKeystoreTypedProofs.lean`: `OsBootKeystoreTypedExtracted` (`--typed` from `lib/os/keystore.aln` + `lib/os/boot_mods/boot_commit.aln` + `lib/os/vault_sm.aln`; `verify-alienboot`, `BK1..BK15`)
    - `bench/verify/os/typed_extract/OsFsFlashJournalTypedProofs.lean`: `OsFsFlashJournalTypedExtracted` (`--typed` from `lib/os/hal_mods/hal_flash_ej.aln`) + `OsFsFlashJournalSafety` (`verify-alienfs`, `FJE1..FJE15`)
    - `bench/verify/os/typed_extract/OsFsWireTypedProofs.lean`: `OsFsWireTypedExtracted` (`--typed` from `lib/os/fs_mods/fs_wire.aln`; `verify-alienfs`, `FSW1..FSW14`)
    - `bench/verify/os/typed_extract/OsIpcCapTypedProofs.lean`: `OsIpcCapTypedExtracted` (`--typed` from `lib/os/access.aln` + `lib/os/ref_ipc.aln`) + `AlienOSModel` (`verify-os`, `IC1..IC15`)
    - `bench/verify/os/typed_extract/OsNetHardeningTypedProofs.lean`: `OsNetHardeningTypedExtracted` (`--typed` from `lib/os/net_proto_mods/net_quic_reasm.aln` + `lib/os/net_proto_mods/net_h2.aln` + `lib/os/net_wl_mods/net_wl_abi.aln` + `lib/os/net_radio_mods/net_wpan.aln` + `lib/os/net_wl_mods/net_wl_failover.aln`) + `OsNet{Hardening,WlSm,WlV4Sm}Safety` (`verify-aliennet`, `NHT1..NHT14`)
    - `bench/verify/os/typed_extract/OsRefKernelTypedProofs.lean`: `OsRefKernelTypedExtracted` (`--typed` from `lib/os/sys.aln` + `lib/os/vfs.aln`) + `AlienOSModel` (`verify-os`, `RK1..RK13`)
    - `bench/verify/os/typed_extract/OsSpecTypedProofs.lean`: `OsSpecTypedExtracted` (`--typed` from `bench/verify/os/os_spec_extract.aln`) + `AlienOSModel` (`verify-os`, `OSP1..OSP15`)
  - Checked by `Makefile` `verify-os-extract` / `verify-os-whole` (11 files):
    - `bench/verify/vault/AlienOsVaultCert.lean`, `bench/verify/vault/OsVaultObligations.lean`, `bench/verify/vault/OsVaultSafety.lean` (`OsVaultExtracted`); `bench/verify/vault/OsVaultExtSafety.lean` (`OsVaultExtExtracted`); `bench/verify/vault/OsVaultPqSafety.lean` (`OsVaultPqExtracted`)
    - `bench/verify/vault/OsVaultStateSafety.lean` (`OsVaultSmExtracted`), `bench/verify/vault/OsVaultV2Safety.lean` (`OsVaultV2Extracted`), `bench/verify/vault/OsVaultV2StateSafety.lean` (`OsVaultV2SmExtracted`); `bench/verify/whole_v2/OsWholeSystemSafetyV2.lean` (`OsWholeSystemExtracted`, `OsAccessExtracted`, `OsNetWlExtracted`, `OsVaultExtracted`)
    - `bench/verify/whole_v3/OsWholeSystemSafetyV3.lean` (`OsWholeSystemExtracted`, `OsAccessExtracted`, `OsNetIpv6Extracted`, `OsNetTcpSrvExtracted`, `OsVaultV2Extracted`, `OsUiV2SmExtracted`)
    - `bench/verify/whole_v4/OsWholeSystemSafetyV4.lean` (`OsWholeSystemV4Extracted`, `OsNetAccessExtracted`, `OsDevAccessExtracted`, `OsVaultPqExtracted`, `OsNetWlV4Extracted`, `OsNetTcpExtracted`, `OsNetTlsNativeExtracted`, `OsNetQuicExtracted`, `OsNetH3Extracted`, `OsBootM5SmExtracted`, `OsUiMediaSmExtracted`, `OsUiSessionSmExtracted`)
- **Mobile/Web/DB** (7 files; tagged `-- @alien-proof: extracted`: `DbMobileExtractedProof.lean`, `MediaProofs.lean`, `TouchExtractedProof.lean`, `TouchKitExtractedProof.lean`)
  - `bench/verify/db/AlienDbExtractedProof.lean` (`AlienDbExtracted`; check `run_verify.aln --check-crypto-extraction AlienDbExtracted`), `bench/verify/db_mobile/DbMobileExtractedProof.lean` (`DbMobileExtracted`; check `bench/verify/db_mobile/check-db-mobile-extraction.aln`)
  - `bench/verify/game/GameProofs.lean` (`GameExtracted`; check `bench/verify/game/check-game-extraction.aln`), `bench/verify/media/MediaProofs.lean` (`MediaExtracted`; check `bench/verify/media/check-media-extraction.aln`); `bench/verify/privacy/PrivacySafety.lean` (`PrivacyPolicyExtracted`; check `Makefile` `verify-mvc`, live privacy cert re-emission)
  - `bench/verify/touch/TouchExtractedProof.lean` (`TouchExtracted`; check `bench/verify/run_verify.aln` `--touch-extract`), `bench/verify/touch_kit/TouchKitExtractedProof.lean` (`TouchKitExtracted`; check `bench/verify/run_verify.aln` `--touch-kit-extract`)

- **ML Mobile:** All five companions import their paired `*TypedExtracted` modules and retain independent pins.
  The [132 public obligations](../../../bench/verify/ml_mobile/theorems.txt) include 33 generated specifications,
  two generated representation bridges and 97 companion theorems. The obligation registry preserves existing IDs.
  Plan keeps pinned-model evidence for its original 21 obligations and adds `scratch_alignment_agrees` over
  `MlMobilePlanTypedExtracted`. Its `verify_plan.aln` projections are model-level and have no direct production
  callers. Native scratch replay checks three META inputs against the shipped allocator, including an
  already-aligned request.
  Control replay rejects 28 native mutations and one re-extracted sampler fault. Vision replay rejects 30 native
  faults on the tested inputs. Retiring the last four `debt:*` rows leaves zero under `bench/verify/ml_mobile/`
  in [`proof_value.lock`](../../../bench/verify/proof_value.lock). That is a structural result, not per-claim
  production coverage.

## Mixed Files (12)

These files hold theorems over extracted code beside theorems about hand-written copies of shipped behavior, so they count as abstract models. To count the bound part again, bind the listed theorems to an extracted definition. All of them keep their extraction checks.

- `bench/verify/zstd/ZstdFseHuffProof.lean`, `bench/verify/typed_pilot/ZstdFseTypedPilot.lean`: the same 51 theorems, among them `canonical_ranks_disjoint` and `quad4_u32_pair_exact` over formulas in the proof file.
- `bench/verify/zstd/ZstdSeqFrameProof.lean`: match-copy models such as `copyMatchBytewise`.
- `bench/verify/privacy/PrivacySafety.lean`: `P10a` to `P10d` over `ErasureModelState`.
- `bench/verify/swiss_map/SwissMapProof.lean`: `simd16_eq_mask_exact` over a model of the SIMD mask builtin.
- `bench/verify/vault/OsVaultPqSafety.lean`: `PQ11a` and `PQ11b` over `VoteLogState`.
- `bench/verify/vault/OsVaultObligations.lean`: `Obl_LockDag` over the hand-written lock graph.
- `bench/verify/whole_v2/OsWholeSystemSafetyV2.lean`, `bench/verify/whole_v3/OsWholeSystemSafetyV3.lean`, `bench/verify/whole_v4/OsWholeSystemSafetyV4.lean`: mask theorems over constants copied from the shipped role masks.
- `bench/verify/os/net/OsNetWlV4CompSafety.lean`: 18 `VLT_BLE_*` and `BOOT_WL4_*` theorems over models of `lib/os/vault_ble_bridge.aln` and `lib/os/boot_mods/boot_wl_v4_policy.aln`. Its header still says `extracted`.
- `bench/verify/os/OsCapstoneBridge.lean`: 7 theorems over `a64FloorSelect`, `A64DomSlot` and policy tables. Its header still says `extracted`.

## Proofs over Code That Does Not Ship (27)

Files marked "old tag" still say `extracted`. The checker derives their class from the source.

- **Examples** (4 files)
  - `bench/verify/alien_s/A64HalRefinementProofs.lean`: `examples/alien_os/unified_a64/a64_hal_leaves.aln`
  - `bench/verify/interlock/EmbeddedKitProofs.lean`: `dsp_signal.aln`, `interlock_fsm.aln`, `crc8_frame.aln` and `power_budget.aln` under `examples/wasm_embedded/`
  - `bench/verify/interlock/EmbeddedKitNativeBridges.lean`: `dsp_signal.aln`, `interlock_fsm.aln` and `crc8_frame.aln` under `examples/wasm_embedded/`
  - `bench/verify/os/extract/UnifiedRefinementProofs.lean`: `examples/alien_os/unified_x64/` (old tag). `OsCapstoneBridge.lean` has the same source and is listed above.
  - `bench/verify/playground/WhGuardBudgetProofs.lean`: `examples/alienpic/playground/wh_guard.aln` (old tag)
- **Benchmarks, tests, fixtures and spec mirrors** (10 files)
  - `bench/verify/alien_proofs.lean`: `bench/verify/verif_targets.aln`
  - `bench/verify/alien_s/AlienFsS2Proofs.lean`: `bench/alien_os/alienfs_s2_leaves.aln`
  - `bench/verify/alien_s/IsrAtomicsProofs.lean`: `bench/verify/alien_s/isr_atomics_fixture.aln`
  - `bench/verify/os/extract/S1RefinementProofs.lean`: `tests/alien_s_os_selftest.aln` (old tag)
  - `bench/verify/os/typed_extract/OsSpecTypedProofs.lean`: `bench/verify/os/os_spec_extract.aln` (old tag)
  - `bench/verify/ml_mobile/MlMobileQuantProofs.lean`, `bench/verify/ml_mobile/MlMobileLayoutProofs.lean`: `bench/verify/ml_mobile/verify_quant.aln` and `bench/verify/ml_mobile/verify_layout.aln` (old tag), which restate the bounds of the shipped kernels. Their `.pins` still compare constants with the shipped code. Another 34 of their theorems are about formulas written by hand.
  - `bench/verify/ml_mobile/MlMobileControlProofs.lean`: `bench/verify/ml_mobile/verify_control.aln` (old tag), projections of the shipped sampler and guards. Its vector gate replays them on native code.
  - `bench/verify/ml_mobile/MlMobilePlanProofs.lean`, `bench/verify/ml_mobile/MlMobileVisionTypedProofs.lean`: `bench/verify/ml_mobile/verify_plan.aln` and `bench/verify/ml_mobile/verify_vision.aln` (old tag), projections with their own `.pins`. The replays compare them with the native code.
- **Reference models and mirrors in the library** (12 files)
  - `bench/verify/audio_rt/AdspHelpers.lean`: `lib/audio_rt/voice_alloc.aln`, which calls itself a reference model
  - `bench/verify/browser/BrowserRenderMath.lean`: `lib/browser/render_math.aln`
  - `bench/verify/game/GameProofs.lean`: 14 of its 21 source modules, such as `lib/game/android_jni_guard.aln`
  - `bench/verify/touch/TouchExtractedProof.lean`: `lib/touch/layout_v2.aln`
  - `bench/verify/vault/OsVaultStateSafety.lean`, `bench/verify/vault/OsVaultExtSafety.lean`, `bench/verify/vault/OsVaultV2StateSafety.lean`: `lib/os/vault_sm.aln`, `lib/os/vault_ext_access.aln`, `lib/os/vault_v2_sm.aln`
  - `bench/verify/os/ui/OsUiHwSmSafety.lean`, `bench/verify/os/ui/OsUiCompositorSafety.lean`, `bench/verify/os/ui/AlienOsDesktopEndToEnd.lean`: `lib/os/ui_hw_sm.aln`, `lib/os/ui_comp_sm.aln` (old tag)
  - `bench/verify/os/net/OsNetFreestandingBridge.lean`: `lib/os/net_freestanding.aln` (old tag)
  - `bench/verify/os/typed_extract/OsBootKeystoreTypedProofs.lean`: `lib/os/vault_sm.aln` beside two shipped modules (old tag)

## Pinned-Model Proof Files (5)

Each file pairs a handwritten model with a `.pins` manifest that the checker runs, a live comparison, or both.

- **ACR** (1 file): [`bench/verify/acr/ChaseLevDequeSafety.lean`](../../../bench/verify/acr/ChaseLevDequeSafety.lean), compared by `bench/verify/acr/check-chaselev-layout.aln`
- **ML/GPU** (1 file)
  - `bench/verify/ml/PureAlnGpuSm90aProofs.lean`: `bench/verify/ml/PureAlnGpuSm90aProofs.pins` + `tests/ml/pure_aln_gpu_sm90a_bridge_test.aln`
- **OS/XR** (1 file)
  - `bench/verify/os/AlienOSModel.lean`: `bench/verify/os/AlienOSModel.pins` (8 live `lib/os/sys.aln` `os-right-*` constants + whole-prefix SHA-256) + `tests/run_os_formal_test.aln` (40-case live `lib/os/ref.aln` `ref-cap-derive`/`ref-cap-revoke` <-> Lean 4 `AlienOSModel.lean` `#eval` differential parity + real `cap_derive` escalation source-mutant kill)
- **Mobile/Web/DB** (2 files)
  - `bench/verify/db_mobile/DbMobileProofs.lean`: `bench/verify/db_mobile/DbMobileProofs.pins` + `bench/verify/db_mobile/check-db-mobile-vectors.aln`; `lib/touch/verify_touch_theorems.lean`: `lib/touch/verify_touch_theorems.pins` + `tests/touch/test_wave1c_verify.aln`

### Files That Looked Pinned and Are Not

Earlier versions of this page listed these as pinned. Their evidence does not hold, so they carry `design-model-only`:

- `bench/verify/web/AlienWebWave7Safety.lean`, `bench/verify/web/AlienWebWave8Safety.lean`: the `.pins` files hash only the Lean file itself. The vectors are generated from `tests/web/w7_vectors.sexp` and `tests/web/w8_vectors.sexp`, but no test replays them on the shipped code. The runtime suite that the Wave 7 vector file names was never added.
- `bench/verify/dw_gpu/DwArenaProofs.lean`, `bench/verify/train/TrainArenaProofs.lean`, `bench/verify/train/TrainLoraGrpoProofs.lean`, `bench/verify/vlm/VlmArenaProofs.lean`, `bench/verify/vlm/VlmGeometryProofs.lean`: each `diff_planner_check.lean` compares against numbers typed in by hand. The `train` and `vlm` checks do not import the proofs and define their own copy of the arithmetic.

Some models are compared with live code by a gate that the provenance checker cannot confirm. They also take the weaker class, and their headers name the gate:

- `bench/verify/alien_opt_rules.lean`: `run_verify.aln` compares its law table with the rules that `alien-opt` prints, and `--core-diff` compares the laws with the optimizer on small inputs.
- `bench/verify/alien_security_invariants.lean`: `run_verify.aln` compares its seccomp filter with the runtime source and with the installed filter, and nothing else.
- `bench/verify/alien_compiler_proofs.lean`, `bench/verify/alien_macro_proofs.lean`: `run_verify.aln --core-diff` compares the IR range checks and the binder names with the compiler on a few inputs. See [bounded comparisons](../../verification-and-security.md#bounded-core-model-comparisons).
- `bench/verify/ml/PureAlnGpuProofs.lean`: `tests/ml/gpu/pure_aln_gpu_bridge_test.aln` compares some of its functions on fixed inputs. A change to `smem-optin-ok-p` in `lib/ml/gpu_verify_v2.aln` passes that test.
- `bench/verify/diffusion/DiffusionProofs.lean`: `make verify-diffusion` compares the slab planner only when a host build exists.
- `bench/verify/interlock/InterlockFsm.lean`: its test compiles a copy of the shipped example.
- `bench/verify/tv/`: tests run the definitions on compiler output.

## Design Models That Were Already Tagged (14)

These files still use the old name `design-spec`. They formalize abstract protocol, architecture, or model-level security specifications rather than extracted `.aln` implementations or runtime-pinned hardware models.

- **OS/XR** (11 files)
  - Abstract specs over pinned `AlienOSModel`, with guards extracted in `OsRefKernelTypedProofs.lean` (live `lib/os/sys.aln` + `lib/os/vfs.aln`) and `OsSpecTypedProofs.lean` (Layer-0 spec-mirror from `bench/verify/os/os_spec_extract.aln`):
    - `bench/verify/os/CapProofs.lean`: capability attenuation, revocation, confinement (T1/T2); rights/counter guards (live) + epoch/clamping guards (spec-mirror)
    - `bench/verify/os/FrameProofs.lean`: physical-frame ownership and W^X exclusivity (T4/T5); spec-mirror bitmap/conservation/W^X guards
    - `bench/verify/os/IpcProofs.lean`: IPC channel capability and message delivery (T6/T7); spec-mirror SPSC ring/slot guards
    - `bench/verify/os/MovePageProofs.lean`: zero-copy move-page atomic transfer and detachment (T8..T14); spec-mirror `access_page` 5-way dispatch
    - `bench/verify/os/KernelInvariants.lean`: whole-kernel inductive safety, partition isolation, runtime invariants (T3, T15..T38); rights/path guards (live) + generation/reclaim guards (spec-mirror)
  - `bench/verify/os/extract/ConcurrentSmpProofs.lean`: concurrent SMP spinlock, IPI TLB shootdown, page-table invariants (`examples/alien_os/smp_net_x64/net_emit.aln` uses `fence-rw`, pending `alien-lean --alien-s` fence lowering)
  - `bench/verify/os/OsFsFlashJournalSafety.lean`: AOSEJ2 v2.6 restart-closure, torn-write budget, commit-order protocol (EJ1..EJ8; companion BFS model check in `run_flash_journal_model_check.aln`; live `lib/os/hal_mods/hal_flash_ej.aln` geometry/record/fence/error-selector guards extracted and bridged to `PoolInv`/`keyBlockWriteAdmit`/terminal-RO selector in `OsFsFlashJournalTypedProofs.lean`)
  - Protocol-level state-machine specs whose extracted runtime constant/helper correspondence is proved separately:
    - `bench/verify/os/net/OsNetHardeningSafety.lean`: QUIC OOO reassembly, HPACK Huffman/header/dynamic-table, SYN-cookie (NH1..NH18; `OsNetHardeningExtractionProofs.lean`)
    - `bench/verify/os/net/OsNetWlSmSafety.lean`: wireless v3 RadioGate, BLE handle/TX-gate, WPAN counter, WWAN sequence (WSM1..WSM20; `OsNetWlSmExtractionProofs.lean`)
    - `bench/verify/os/net/OsNetWlV4SmSafety.lean`: wireless v4 multi-peripheral BLE, vault bond, failover (WSM4_1..WSM4_10; `OsNetWlV4SmExtractionProofs.lean`)
  - `bench/verify/vault/OsVaultLockDag.lean`: Vault 5-lock DAG acyclicity and deadlock-freedom theorem
- **Mobile/Web/DB** (1 file): `bench/verify/browser/verify_sec_theorems.lean`: model-level AlienBrowser security proofs (capability lattice, pixel budget, BIPC stream bounds, V12 admission invariants)
- **Translation validation** (1 file): [`TvElfObj.lean`](../../../bench/verify/tv/TvElfObj.lean).
- **Core/ACR** (1 file): `bench/verify/acr/LifecycleWave2Safety.lean`: Issue #7 Wave 2 ACR lifecycle design models with negative controls (atomic spawn-link no-orphan and exit-reason propagation, amortized dead-watcher monitor sweep bound with descriptor-keyed registration identity, node creation epoch non-aliasing, packed (epoch, id) allocation with check-and-insert publication, per-actor node overflow isolation without byte-budget reservation)

## Burn-Down Targets for Unbound Models (77)

Every file here outside `bench/verify/crypto/` is now tagged `design-model-only`. The tier listed is the target after someone binds the model to code: `extracted` for pure `.aln` logic, `pinned-model` for runtime, C11, hardware and GPU models. Files listed under `design-spec` are abstract by intent. Parentheses give the rationale.

### Core/ACR & Compiler (39 files: 7 `extracted`, 24 `pinned-model`, 8 `design-spec`)

- **`extracted`**: `bench/verify/acr/CrdtSec.lean` (pure `.aln` CRDT strong eventual consistency in `lib/store/crdt.aln`), `bench/verify/acr/QuicH2Safety.lean` (QUIC/HTTP2 state logic; wire codecs already extracted), `bench/verify/acr/RaftSafety.lean` (Raft election/log-matching in `lib/store/raft.aln`), `bench/verify/acr/RaftWalMembershipSafety.lean` (Raft WAL, joint membership)
  - `bench/verify/otel/OtelContextProofs.lean` (W3C Trace Context and Baggage in `lib/otel/core.aln`), `bench/verify/otel/OtelProtoProofs.lean` (OTLP v1.3.2 wire encoding in `lib/otel/`), `bench/verify/otel/OtelSamplerProofs.lean` (OTel sampler decisions in `lib/otel/`)
- **`pinned-model`** (runtime constants unless noted): `bench/verify/acr/A64PreemptSafe.lean` (AArch64 preemption safepoint ABI, register frame), `bench/verify/acr/AdaptiveNurseryEpollH3Safety.lean` (nursery, epoll, H3 pool)
  - `bench/verify/acr/ChaseLevDequeSafety.lean` left this list: `check-chaselev-layout.aln` now pins its layout to `src/acr/`.
  - `bench/verify/acr/DirectHandoff.lean` (ACR direct handoff scheduler invariants), `bench/verify/acr/DirtyIoOffloadSafety.lean` (dirty I/O pool queue, state tags), `bench/verify/acr/GcSemiSpaceSafety.lean` (two-generation semi-space GC layout), `bench/verify/acr/PreemptSafe.lean` (x86-64 preemption safepoint ABI, stack)
  - `bench/verify/acr/SlabDetachment.lean` (slab allocator detachment), `bench/verify/acr/TemplateDeltaLaneSafety.lean` (template/delta lane framing), `bench/verify/acr/TreeShakePoolSafety.lean` (pool tree-shaking layout), `bench/verify/acr/UringPbufSafety.lean` (Linux `io_uring` provided-buffer ring layout)
  - `bench/verify/acr/UringSendZcSafety.lean` (Linux `io_uring` zero-copy send ring lifecycle), `bench/verify/alien_actor_sandbox_proofs.lean` (Linux seccomp-bpf, FD-table isolation), `bench/verify/alien_gc_hamt_proofs.lean` (GC and HAMT bitmask/layout)
  - `bench/verify/alien_opt_rules.lean` (E-graph algebraic rewrite laws cross-checked via `opt_law_obligations.aln`), `bench/verify/alien_security_invariants.lean` (W^X, capability bitmasks, security constants), `bench/verify/otel/OtelRingModel.lean` (wait-free SPSC span ring ABI, capacity)
  - `bench/verify/tv/TvCheckAlloc.lean` (Rideau-Leroy register-allocation validator + TV differential suite), `bench/verify/tv/TvCheckReshape.lean` (origin-map CFG-reshaping validator + TV differential suite), `bench/verify/tv/TvWasmDecode.lean` (Wasm32 opcode, LEB128 decoder)
  - Pinned to `tests/tv/tv_diff_fidelity_test.aln`: `bench/verify/tv/TvStage1.lean` (Stage-1 AIR-H to AIR-L validator), `bench/verify/tv/TvStage2.lean` (Stage-2 AIR-L to MIR), `bench/verify/tv/TvStage3Wasm.lean` (Stage-3 Wasm32)
  - `bench/verify/tv/x86/X64Syntax.lean`, `X64Decode.lean`, `X64Encode.lean`, `X64Sem.lean`, and `X64Bridge.lean` left this list: they are now `pinned-model` (`pinned:tv_x86_model_test`) via `tests/tv/tv_x86_model_test.aln` wired unconditionally into `make verify-tv-x86`.
  - Remaining x86-64 TV unbound models: `bench/verify/tv/x86/X64Elf.lean` (packed ELF64 header, program-header layout), `bench/verify/tv/x86/X64Mir.lean` (concrete x86-64 MIR lowering)
- **`design-spec`** (abstract): `bench/verify/acr/AcrProtocols.lean` (ACR actor protocol safety), `bench/verify/acr/SessionSafety.lean` (session-type protocol safety), `bench/verify/alien_compiler_proofs.lean` (compiler pass translation validation)
  - `bench/verify/alien_macro_proofs.lean` (hygienic `defmacro` staging soundness), `bench/verify/alien_s/DualBodyLeafContract.lean` (dual-body verified hardware leaf refinement contract), `bench/verify/c_model_proofs.lean` (C11 machine-model Workload 5 benchmark spec)
  - `bench/verify/tv/TvCompose.lean` (end-to-end TV stage composition), `bench/verify/tv/TvSemantics.lean` (AIR/MIR/Wasm operational semantics)

### Quality/Crypto (historical baseline: 10 files; all 4 uncoupled crypto files retired in Wave B)

- **`extracted`** (pure `.aln`): `bench/verify/crypto/MlDsaProofs.lean` (historical baseline; retired in Wave B -- see [`crypto-audit-scope.md`](../crypto/crypto-audit-scope.md#4-lean-4-proof-inventory-extraction-vs-reference-model)), `bench/verify/crypto/QuicTlsStateProofs.lean` (historical baseline; retired in Wave B after extracting `sku-can-initiate-phase-ok`), `bench/verify/crypto/SlhDsaProofs.lean` (historical baseline; retired in Wave B)
  - `bench/verify/crypto/TlsAndAsn1Proofs.lean` (historical baseline; retired in Wave B after extracting `Asn1DerExtracted` from `lib/asn1.aln`), `bench/verify/playground/PlaygroundGuardProofs.lean` (playground guard, resource-cap policy)
- **`design-spec`** (mathematical reference spec imported by the named extracted proof): `bench/verify/crypto/ChaChaGhashAesProofs.lean` (`AesCtExtractedProof.lean`, `ChaChaGhashExtractedProof.lean`), `bench/verify/crypto/Ed25519Proofs.lean` (`Scalar25519ExtractedProof.lean`)
  - `bench/verify/crypto/Field25519Proofs.lean` (`Field25519ExtractedProof.lean`), `bench/verify/crypto/MlKemProofs.lean` (`MlKemNttExtractedProof.lean`), `bench/verify/crypto/Poly1305Proofs.lean` (`Poly1305ExtractedProof.lean`)

### ML/GPU (21 files: 2 `extracted`, 14 `pinned-model`, 5 `design-spec`)

- **`extracted`**: `bench/verify/fsm/AlienFSM/Bitmask.lean` (pure `.aln` hybrid sparse/dense bitmask engine in `ext/ml/fsm/`), `bench/verify/fsm/AlienFSM/RollbackSpeculative.lean` (UndoJournal, speculative tree verifier in `ext/ml/fsm/`)
- **`pinned-model`** (constants): `bench/verify/diffusion/DiffusionProofs.lean` (CUDA DiT/FLUX schedule, static VRAM slab), `bench/verify/dw_gpu/DwHashJoinProofs.lean` (partitioned hash-join bucket, layout), `bench/verify/dw_gpu/DwPqQuantProofs.lean` (IVF-PQ codebook, LUT)
  - `bench/verify/dw_gpu/DwRadixBoundsProofs.lean` (8-bit/11-bit onesweep radix sort histogram bounds), `bench/verify/ml/ArenaPlanProofs.lean` (ML static VRAM arena alignment, offsets), `bench/verify/ml/PureAlnGpuProofs.lean` (Pure-Alien GPU P2-W1 GIR v2 ISA matrix, SMEM swizzle, ptxas route)
  - `bench/verify/ml/QuantBoundProofs.lean` (INT4/INT8/FP8 scale, range), `bench/verify/ml/RecSysProofs.lean` (RecSys/HSTU/DLRM tiling, batching), `bench/verify/ml/ServingSafetyProofs.lean` (AlienServe radix cache, KV page table, admission)
  - `bench/verify/moe/MoeDispatchProofs.lean` (MoE zero-atomic dispatch buffer bounds, offsets), `bench/verify/moe/MoeRouterProofs.lean` (MoE top-K router, expert capacity), `bench/verify/moe/MoeTileProofs.lean` (Ampere/Hopper GEMM/WGMMA tile, SMEM layout)
  - `bench/verify/moe/MoeWorkspaceProofs.lean` (MoE static workspace slab layout), `bench/verify/serve_scale/TpShardArenaProofs.lean` (multi-GPU TP shard VRAM arena partitioning)
- **`design-spec`** (abstract): `bench/verify/dw_gpu/DwRelSemanticsProofs.lean` (relational operator equivalence), `bench/verify/fsm/AlienFSM/Audit.lean` (axiom-audit aggregator over `AlienFSM.{Spec,Bitmask,RollbackSpeculative}`), `bench/verify/fsm/AlienFSM/Spec.lean` (DPDA, VocabTrie)
  - `bench/verify/ml/SpecDecodeProofs.lean` (speculative decoding acceptance distribution), `bench/verify/serve_scale/TpCollectiveProtocolProofs.lean` (multi-GPU TP collective protocol safety)

### OS/XR (all files tagged)

- Every proof file under `bench/verify/os/`, `bench/verify/os_net_extract/`, `bench/verify/vault/`, `bench/verify/whole_v2..4/` and `bench/verify/audio_rt/` has a tag. The tag in the file and the audit give its class.
- `bench/verify/interlock/InterlockFsm.lean`, abstract by intent (abstract sensor-interlock FSM reference spec refined by `EmbeddedKitProofs.lean`).

### Mobile/Web/DB (6 files: 5 `extracted`, 1 `pinned-model`, 0 `design-spec`)

- `bench/verify/browser/verify_sec_theorems.lean` (tagged `design-spec`) and `lib/touch/verify_touch_theorems.lean` (tagged `pinned-model`) are listed above.
- **`extracted`** (pure `.aln`): `bench/verify/db/AlienDbSafety.lean` (AlienDB MVCC/WAL/AQL; partial extraction in `AlienDbExtractedProof.lean`), `bench/verify/dw/DwOptProofs.lean` (AlienDW query optimizer, pushdown rules)
  - `bench/verify/mvc/AlienMvcSafety.lean` (AlienMVC routing, auth, sync), `bench/verify/web/AlienWebSafety.lean` (AlienWeb HTTP, SafeHtml, RPC), `bench/verify/web/AlienWebWave6Safety.lean` (AlienWeb Wave 6 session, CSRF, stream guards)
- **`pinned-model`**: `bench/verify/web/AlienWebWave75Safety.lean` (AlienWeb Wave 7.5 protocol guards; align with Wave 7/8 `.pins` + vector harness)
