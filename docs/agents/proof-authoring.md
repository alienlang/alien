# Lean Proof Authoring Rules

These rules apply to every contributor, human or agent, in every directory.

**Never copy production logic or constants into a standalone Lean shadow model.** The implementation can change
while every theorem about the copy stays green. No proof is better than that false assurance.

## 1. Decide Whether a Proof Adds Value

Name the shipped function, its callers, the failure to prevent and the guarantee missing from existing checks.
Extend an existing coupled proof first. If Lean adds nothing material, write fast Pure `.aln` tests instead.

For a tractable finite domain, **exhaustively test the live implementation** against an independent oracle.
Assert the exact number of distinct inputs, results, errors and state changes. Exercise the caller and boundary
cases too. Comparing all 240 FFT permutation entries to digit reversal catches a wrong but bijective ordering.
Do not replace that test with a bijection proof, a grid of `decide` examples or a proof of a small truth table.

A proof can add value over decoder vectors by establishing that every accepted length across `2^64` inputs keeps
all reads in bounds. Other candidates include unbounded traces, information flow and termination. State the limits.

## 2. Bind Each Claim to Production

Record the entry point, live call path, assumptions, checked domain and a production fault the claim detects.
A provenance header, a pin alone or an unused import proves no such connection. Use these labels consistently:

- **Tier A:** Prove a property of the actual result of fresh mechanical extraction from shipped `.aln` or
  Typed Alien-S. Check all roots, dependencies and representation bridges. Regenerate and byte-compare the whole
  module or exact inline block (as in `audio_rt/AdspHelpers.lean`), not hand-edited excerpts. Require semantic
  kills for each claim. Prefer `alien-lean --typed --import-prelude`, `namespace AlienNative`,
  [AlienTypedPrelude](../../bench/verify/AlienTypedPrelude.lean) and [AlienSimp](../../bench/verify/AlienSimp.lean).
- **Tier A-QUARANTINED:** Fresh production extraction awaiting semantic kills. Inventory only; do not accept
  new claims in this state or count them as production theorems.
- **Tier B-TV:** For translation validation, bind the certificate to the exact live compiler build, target,
  options and input/output bytes of the claimed stage. Recompute the binding and replay the proved checker
  with its soundness theorem on those artifacts. Reject substituted artifacts and invalid certificates.
  Report only the validated translation, not the whole compiler or every lemma in `bench/verify/tv/`.
- **Tier B-DIFF:** When extraction cannot cover the boundary, require checked pins on the model and production
  closure **and** a live semantic comparison. Evaluate the proved Lean function and running production code on
  identical serialized inputs. Compare values, errors and post-state to an independent specification. Require a
  planted fault to disagree on the proved observable. Report the tested domain, not universal equivalence.
- **Support:** Keep only foundations actually used by qualifying claims. An import does not qualify a whole file.
- **Debt:** Uncoupled models, dead lemmas and unsupported claims. Target zero. No additions, even in existing
  files with a `design-model-only` (or old `design-spec`) header. Replace with tests unless a stronger coupled claim is justified.

## 3. Require Evidence Before Acceptance

1. Use pinned Lean `Init`, warnings as errors and `#print axioms` through private helpers. Only `propext`,
   `Classical.choice` and `Quot.sound` are allowed. No `sorry`, `admit`, `sorryAx`, `native_decide` or custom axioms.
   No new `maxHeartbeats` or `maxRecDepth` uses. Grandfather only the trusted base's exact paths and per-option
   counts. The review baseline of 36 files / 92 uses already fell to 34 files / 84 uses at `08246ba9`.
   Ratchet down from there. Never raise a limit, transfer a slot or restore a removed use. Split proofs instead.
   Wave A tightens `run_verify.aln:5233` and its permissive self-test at 7827 together.
2. Wire the proof into its `verify-*` target and `make verify`. Run `make check-lean-extraction`,
   `make verify-provenance` and the relevant fault suite. Freeze the property, assumptions, input domain and
   oracle. Run clean, change production behavior in isolation, regenerate or rebuild, then replay clean.
   For each Tier A claim show a checked refutation or concrete admitted counterexample to that same property.
   A broken proof script without refutation, stale pin, compile error, timeout or skip is `INVALID`, not `KILLED`.
   A kill for one theorem never qualifies other theorems about its root.
3. Compare trusted base to candidate by stable `(module, obligation_id)`, not by statement digest. Reject deletion,
   weakened conclusions, strengthened preconditions and narrower differential domains without explicit reviewed
   migration or retirement. No debt swaps. Debt cannot grow on ordinary landings and must shrink on remediation.
   A debt proof with a provenance header may move to a new path only when the same range deletes the old one,
   neither its bytes nor the rest of its lock row change, and the destination path does not claim any `.pins` or
   `Contract.txt` collateral. Any `.pins` or `Contract.txt` collateral of the moved debt proof remains frozen at its
   old path and cannot be deleted, weakened or moved with the proof.
   Apply [provenance](../../bench/verify/rv_provenance.aln) and the
   [proposed auditor](../designs/compiler/lean-coupling-remediation-design.md#auditor-and-ratchets).
   Until automation lands, reviewers must verify the evidence. Pending full verification is not approval.
4. Count distinct public Tier A theorems once. Mechanically exclude reflexive tautologies, ground `decide`
   claims, aliases and private helpers. Report all other categories separately. `0 sorry` means no skipped Lean
   proof steps, not verified machine code.

See the [verification playbook](verification.md) for suite wiring, provenance headers and domain checks.
