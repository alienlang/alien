# Lean Proof Coupling: Design and Remediation Plan

Status: draft v4, under design review.

**Only couple an old claim if it adds value beyond existing extracted proofs.**
Start with the live function, its callers and a failure that matters. Look for an existing
proof that rules it out. Check the input domain and assumptions. Extend that
proof rather than build a second model. If an executable test is the better check, use it.
No proof is preferable to one that invites a false conclusion about shipped code.

This is a review proposal, not a certification or an instruction to delete files now.
See the [review gate](../../design-review.md), [current inventory](../../verification-and-security.md),
[provenance baseline](lean-provenance-audit.md) and [verification playbook](../../agents/verification.md).
The [proof authoring rules](../../agents/proof-authoring.md) apply now, independently of this proposal.

- [Scope and accounting](#scope-and-accounting)
- [Auditor and ratchets](#auditor-and-ratchets)
- [Mutation coverage](#mutation-coverage)
- [File decisions](#file-decisions)
- [Supplemental dispositions](#supplemental-dispositions)
- [Removal transactions](#removal-transactions)
- [Execution and rollback](#execution-and-rollback)

## Scope and Accounting

Inventory snapshot: `08246ba9f5b21f9bad25ede9cda4812d42b469c1`. Paths in the decision list
are relative to [bench/verify](../../../bench/verify/). Counts describe **files to triage**,
not a verified count of orphans or a forecast of lines saved.

- 85 decision records, one per path.
- 124,380 physical lines (`wc -l`, including comments and blank lines).
- 10 COUPLE-EXTRACT candidates (9,855 lines).
- 9 COUPLE-DIFF / PIN candidates (23,889 lines).
- 3 RETAIN-SUPPORT decisions (2,568 lines before pruning, records 45, 47 and 65).
- 63 DELETE + REPLACE-WITH-ALN-TESTS decisions (88,068 lines).

These are mutually exclusive file decisions, not evidence grades. Supplemental work is outside these sums.
Support earns no production theorem credit. If a qualifying client disappears, retire its unused dependencies.

The intake estimate was 122,855 lines, a difference of 1,525 (`124,380 - 122,855`). The snapshot contains
neither the intake path manifest nor `audit_proof_value.aln`. The auditor below is proposed, not the source of
these counts. The cause of the difference is unknown. Compare paths and blob IDs before removing any unmatched
item. Do not treat the difference as savings or adjust the inventory to match the estimate.

Reproduce the count from the repository root. Read the paths from this draft and the bytes from the pinned Git
blobs, not the working tree. Check every line count and reject duplicate IDs, paths or missing decisions.
For each extraction candidate also check the cited call expression and enclosing function at the snapshot.
This checks source locations, not reachability or proof quality.

```bash
python3 - <<'PY'
import collections, pathlib, re, subprocess
spec = pathlib.Path('docs/designs/compiler/lean-coupling-remediation-design.md').read_text()
rev = re.search(r'Inventory snapshot: `([0-9a-f]{40})`', spec)[1]
rows = re.findall(r'^#### (\d+)\. `([^`]+)`\n\n\*\*([^*]+)\*\* \(([\d,]+) lines\)', spec, re.M)
assert len(rows) == len(set(r[1] for r in rows)) == spec.count('\n#### ') == 85
assert sorted(int(r[0]) for r in rows) == list(range(1, 86))
totals = collections.defaultdict(lambda: [0, 0])
for i, path, action, loc in rows:
    blob = subprocess.check_output(['git', 'cat-file', 'blob', rev + ':bench/verify/' + path])
    n = blob.count(b'\n')
    assert n == int(loc.replace(',', '')), (i, path, n)
    totals[action][0] += 1
    totals[action][1] += n
    if action == 'COUPLE-EXTRACT':
        row = spec.split('\n#### ' + i + '. ', 1)[1].split('\n#', 1)[0]
        sites = re.findall(r'^- Production caller: `([^`]+)` at `([^`:]+):(\d+)`\s+calls `([^`]+)`\.', row, re.M)
        assert len(sites) == row.count('- Production caller:') > 0, i
        for caller, file, line, callee in sites:
            assert file.startswith(('lib/', 'ext/', 'examples/', 'src/')) and '/tests/' not in file
            src = subprocess.check_output(['git', 'cat-file', 'blob', rev + ':' + file]).decode().splitlines()
            k = int(line) - 1
            assert '(' + callee + ' ' in src[k].split(';')[0], (i, file, line)
            heads = re.findall(r'^ *\(def-? ([^ ]+) ', '\n'.join(src[:k]), re.M)
            assert heads[-1] == caller and caller != callee.split('/')[-1], (i, caller)
assert totals == {'COUPLE-EXTRACT': [10, 9855], 'COUPLE-DIFF / PIN': [9, 23889],
                  'RETAIN-SUPPORT': [3, 2568], 'DELETE': [63, 88068]}
assert sum(n for _, n in totals.values()) == 124380
print(dict(totals), 'total', len(rows), sum(n for _, n in totals.values()))
PY
```

The following sets overlap or contain non-proofs:

- The OS family has 14 design-spec cases: ten under `os/` including `extract/`, three under
  `audio_rt/` and one under `vault/`. These are not fourteen standalone files in `os/`.
  Also inspected: `AlienOSModel.lean` has rights pins and live derive/revoke comparisons in
  `tests/run_os_formal_test.aln`, not a blanket pin on every importer. The generated
  `AlienOs{Access,Boot,Desktop,Dev,Net,WholeSystem}Cert.lean` files need certificate
  regeneration, not deletion. Desktop feeds `AlienOsDesktopEndToEnd.lean`.
  `AlienOsWlCert.lean` imports `OsNetWlExtracted`; check actual use. `AdspCertificates.lean`
  is rendered by `lib/audio_rt/cert.aln`; `AdspHelpers.lean` embeds extracted voice logic.
- Of 24 flat files, set aside the prelude and support trio (`AlienPrelude.lean`,
  `AlienTypedPrelude.lean`, `AlienSimp.lean`). Of the remaining 21, `alien_extracted.lean`
  and `contracts_demo.lean` are generated; `alien_proofs.lean` imports the extracted benchmark,
  not a production module. `xaoa_checked_proof.lean` already has an extraction check.
  Verify that check rather than counting that file as a new orphan.
- Ten flat files are expected failures, not ten broken positive proofs. Preserve the exact
  `run_verify.aln` negative list and `rv_provenance.aln` fixture manifest. Test duplicate,
  extra and missing keys (`t15_record_neg_{dupkey,extra,missing}.lean`), closed-record,
  integer and trap checks (`t18a_neg_{closed_skip,fix61_bigint,trap_default}.lean`), and
  container/refinement guards (`t18_neg_{list_bad_elem,open_extra_absent,record_port_zero,vec_set_bad_elem}.lean`).
  Require the intended diagnostic and a positive control, not any compiler failure.
  That leaves the seven flat decisions below.
- The other rows include the FSM audit driver and three planner checks. Some files have
  partial links already. A file decision governs the surviving obligation, not every lemma.
  Do not count a driver, a literal preset, or an imported reference model as a production proof.
- The audit counted 404 tracked Lean files under `bench/verify` and four elsewhere. Include
  the relocated `bench/verify/browser/verify_sec_theorems.lean` (design spec), `lib/touch/verify_touch_theorems.lean`
  (pinned), `bench/u64/U64AluProofs.lean` and `ext/ml/diffusion/DiffusionEvalDriver.lean`.
  Check TV validators and new paths outside the usual proof directories too. A scope omission
  is not an exemption. Resolve extra orphans before claiming zero.

I scanned the first 60 lines (or EOF), imports, declarations and source references, then
cross-checked implementations, test bodies, gates and related extractions. This is static
coverage evidence, not a green test run. The probes below generated text only; they did
not invoke the Lean kernel. A successful extraction is not a proof of equivalence.

## Auditor and Ratchets

### Evidence Contract

A single compiled Pure Alien auditor, proposed `bench/verify/audit_proof_value.aln`, should
consume the same parsed manifests as [run_verify.aln](../../../bench/verify/run_verify.aln).
Expose it as `make audit-proof-value`. The trusted base registers each qualifying obligation under a stable
`(module, obligation_id)` independent of its statement digest. Reject duplicate, reused or missing IDs. Resolve
module moves and declaration renames through a reviewed one-to-one migration, never by minting a replacement ID.
Compare the full base registry to the candidate, including obligations in deleted files. Store separately:

- Fully qualified declaration, normalized elaborated statement and digest, transitive definition digests,
  hypotheses, conclusion and accepted domain. Freeze differential generators, seeds, required cases, coverage
  bounds, measured fields and comparator. A helper change can weaken a statement without editing the theorem.

- Ownership, risk, exact claim and preconditions, what an existing proof misses, sanctioned
  sources and exported API or reachable call site, extractor mode and resolved root set.
- Input and tool digests, generated definition and bridge names, exact proof dependencies,
  runner target, pinned toolchain, positive control, negative control and expected failure.
- For a differential claim, the pinned source closure, model entry, serializer, domain,
  vector generator, oracle, tested targets and required hardware. No successful skip.
- Deterministic output per path and claim: category, evidence chain or first broken edge,
  missing root, uncovered dependency, mutant outcome and suggested owner. Write sorted
  machine-readable records and derive human counts from the same records. No manual total.

Fail closed on differences. Require an independently checked preservation proof (old inputs still admitted,
new result implies the old guarantee, old vectors still run) or explicit owner and independent review of the
change or retirement. Bind approval to both revisions, old and new records, lost scope, reason and replacement
checks. Keep tombstones. The candidate cannot approve itself. Four separate negative fixtures must fail even
with green compilation and flat totals: delete a theorem and add another, weaken its conclusion, strengthen
its precondition, or shrink the differential domain by dropping the last boundary value.

Use the [authoring rules](../../agents/proof-authoring.md) for evidence grades, not provenance headers:

- **Tier A:** fresh production extraction, a checked property of its result, discharged bridges and semantic
  kills for that claim. Require `--typed` for new pure cores and `--alien-s` for freestanding leaves. Compare
  regenerated bytes of full modules or inline mechanically extracted blocks. For `audio_rt/AdspHelpers.lean`,
  require unique ordered `BEGIN/END EXTRACTED VOICE_ALLOC` delimiters, exact bytes from live `voice_alloc.aln`
  with the reviewed roots and a separate frozen contract outside the block. Reject copied inputs, missing roots,
  fuel exhaustion, unproved representations and overflow assumptions.
- **Tier A-QUARANTINED:** fresh production extraction awaiting per-claim semantic kills. Not headline-eligible,
  not a new-claim exemption. Stale extraction fails rather than entering quarantine.
- **Tier B-TV:** checked translation-validation certificates. Audit `bench/verify/tv/` recursively, including
  `x86/` (review estimate: 78k lines and 1,700 theorems; snapshot: 79,920 physical lines and 1,780 lines
  matching `^(private )?theorem `, not a public count). Bind each instance to the live compiler and checker builds,
  target, flags, exact stage inputs and outputs, and certificate bytes. Capture actual adjacent artifacts in
  the production compile, recompute hashes and check decoding, stage continuity and final emitted bytes for
  any end-to-end claim. Replay the kernel-checked acceptance proof using the exact checker with its soundness
  theorem and discharge all hypotheses. A native checker needs a checked correspondence or Lean replay.
  Reject swapped inputs, altered outputs, stale certificates, skipped stages and fixture-only validation.
  Report only that instance and stage. The TV owner runs `verify-tv`, `verify-tv-x86`, `verify-tv-validators`,
  `test-tv` and `test-tv-x86` in Wave A; standalone validator fixtures are not production certificates.
- **Tier B-DIFF:** where extraction cannot cover the boundary, require checked pins on the model and complete
  production closure **and** live evaluation of the proved Lean observable against production execution on
  identical serialized inputs. Compare values, errors and post-state. Require an independent specification,
  clean agreement and disagreement on the claimed field under a planted fault. Report only the tested domain.
- **Support:** shared foundations needed by qualifying claims, including used math, bridges and tactics.
  Track generators, drivers, benchmarks and negative fixtures separately as infrastructure, not claims.
- **Debt:** uncoupled shadow models, dead lemmas and other unsupported claims. Target zero.

### Resolve Dependencies in Both Directions

[rv_provenance.aln](../../../bench/verify/rv_provenance.aln) currently accepts a `design-spec`
header and filters direct imports by name. `legacy-pinned-p` has file-specific exceptions.
Replace label inference with a complete dependency check:

1. Enumerate `.lean` blobs from the base and candidate Git trees independently, including
   staged snapshots, copies, renames and mode changes. Resolve canonical imports with the
   actual per-suite search path and toolchain, not substring matches or global basenames.
   Parse multiline imports, namespaces and comments. Reject ambiguous modules, escapes,
   symlinks, cycles, missing artifacts and unsupported syntax. Check generated paths against
   the exact generator, recipe, inputs and fresh bytes. A banner is not authority.
2. Build forward and reverse edges once. From each claim follow its elaborated statement
   through definitions to the extracted result, Tier B-TV checker or Tier B-DIFF evaluator. Separately
   follow proof terms, including private helpers, to identify used foundations. Use a
   build-only Lean environment inspector outside the Init-only proof modules; compare its
   resolved imports and constants with the static graph. Reject stale or absent evidence.
   A tactic dependency, unused import, tautological occurrence or dead branch is not a link.
   Require a reviewed non-vacuity witness and a relevant mutant kill as well.
3. A foundation is live only on a path **from a qualifying claim**. For example, check
   `Scalar25519ExtractedProof -> Ed25519Proofs`, `Field25519ExtractedProof -> Field25519Proofs`,
   `MlKemNttExtractedProof -> MlKemProofs`, `Poly1305ExtractedProof -> Poly1305Proofs`,
   and the AES and ChaCha/GHASH clients of `ChaChaGhashAesProofs`. Apply the same rule to
   `EmbeddedKitProofs -> InterlockFsm`. Do not award all declarations in the imported file
   credit. An import of `AlienOSModel` by an unrelated model does not work in reverse.
4. Require evidence at declaration granularity, including mixed files. Unused shadow sections
   stay debt even if another declaration qualifies. Preserve live foundation definitions and
   their proof clients when splitting or deleting; rebuild the reverse closure before removal.
   Pin negative fixtures and proof-only tooling by role, expected behavior and owner.
5. Cache immutable results by the full transitive content digest, compiler, extractor,
   Lean version/options, policy, runners, pins and tests. Invalidate reverse dependents. Build
   the graph in expected O(input bytes + vertices + edges) using interned adjacency maps;
   propagate labels in topological order, not one tree scan per theorem. Bound parallel
   workers and stream evidence. Sorting the final records costs O(records log records).

### Fail Closed Before Publication

Wire the gate into `verify`, [check_pre_push.aln](../../../tools/scripts/check_pre_push.aln)
(staged and outgoing ranges), and a required CI job in
[multi-target.yml](../../../.github/workflows/multi-target.yml). Run the trusted base checker
against both snapshots; test checker changes separately. Pin the baseline to the reviewed
base, never accept candidate-provided exemptions or success logs. Use a protected CI job for
full fresh kernel, certificate, differential and mutation evidence before publication. Never execute untrusted
changes with write credentials.

Trigger independently on **every ref update**, not via `lean-extract-trigger-p` at `check_pre_push.aln:839-849`.
Inspect both trees, including removed paths. Test Makefile-only, CI-only, deleted-harness and production-only
changes separately, with no Lean diff. Each must invalidate affected evidence; ambiguous impact means full rerun.

Topic branches may carry an explicit pending full check, never a pass. For a merge or direct push to `main`,
require trusted proof-auditor success on the exact current base SHA and proposed candidate SHA. A protected
publisher verifies the issuing workflow identity, policy and toolchain digests, complete job set and signed
result outside candidate control. Reject missing, pending, skipped, stale, mismatched or replayed evidence.
Advance only by compare-and-swap from that base; if it moved, rebase and reverify. Enforce on the receiving
side via branch protection restricting updates to that publisher. If this cannot be enforced, disable direct
pushes. A local hook, trailer or post-push CI run cannot authorize publication.

- Bootstrap once with an enumerated legacy debt set keyed by path, declaration and content,
  owner and removal wave. A newly unsupported file **or claim** fails, even if another is
  deleted. A changed legacy file must discharge or remove the affected debt. Reclassifying an
  orphan as a fixture, moving it, or adding it to an existing file does not reset the baseline.
  Require a subset on ordinary landings and a strict subset on remediation landings, with at least one
  unsupported key discharged. Do not count scaffolding or test preparation as remediation. Remove exceptions
  at zero. Audit qualifying obligations independently so deleting good proofs cannot buy debt reduction.
- Staged checks validate structure and affected evidence. If a required full check cannot be
  run locally, report pending, not green. CI must supply fresh matching evidence before publication;
  full scheduled reconciliation is additional defense. Recheck changes to imports, manifests,
  libraries, generator, toolchain, recipes and CI even without a Lean diff.
- Negative fixtures for the auditor: equal-count swap, comment-only import, two-hop missing
  generator, same name in another domain, unused math file, fake `True` theorem, missing
  private-helper audit, stale cache, deleted harness, bypassed Make recipe, swapped pin,
  suppressed child failure, missing device, duplicate mutant and removed root. Include a
  positive two-hop bridge and a shared live foundation with an unrelated orphan.

### Proof Authoring and Honest Headlines

Require authors to show the missing guarantee, the production path and the smallest
falsifying change at design and code review. Return `REQUEST_CHANGES` for a violation. Prefer
`AlienTypedPrelude` and `AlienSimp` over inline prelude copies. Move concrete `decide` grids
to table-driven `.aln` tests. Keep proof code ASCII and within 120 columns. Do not buy a
pass with `native_decide`, custom axioms, `admit`, `sorryAx`, raised `maxHeartbeats` or
`maxRecDepth`. Require `0 sorry` (zero skipped proof steps inside Lean), warnings as errors,
Init-only proofs, and axiom checks covering private helpers. Measure proof cost with paired
cold/warm runs and `perf stat` where permitted; report unsupported counters, not invented gains.

Mechanically inspect elaborated propositions and proof terms before counting. Normalize aliases, lets and
wrappers. Exclude definitionally reflexive equalities and equivalences, constant truths and closed concrete
`decide` claims, including those hidden behind unused binders. Require a non-vacuous input-dependent property
and its own checked kill. Reject unknown cases from the headline. Test a real killed theorem alongside an
`f x = f x` rider and a ground `by decide` example using the same root: only the first may count.

The documentation maintainer publishes **only distinct public Tier A theorems** as
production theorems in [README.md](../../../README.md) and the verification guide. Key by
origin, not import count, alias or build target. Label any total including private helpers
separately in the appendix. Separate Tier B-TV instances, Tier B-DIFF comparisons, Tier A-QUARANTINED,
Support, experiments and Debt. Publish the verified input revision, toolchain,
assumptions and exclusions. Suppress stale numbers rather than carry them forward. Patch
`tools/scripts/sync_doc_checks/lean.aln` to check that partition against auditor output, including
pillar summaries and generated benchmark text. Do not claim coverage of emitted code, timing,
side channels or external audits. The cryptography is not externally audited or FIPS 140-3
validated; see [audit scope](../crypto/crypto-audit-scope.md).

## Mutation Coverage

### The Root-List Regression

[check-crypto-extraction.aln](../../../bench/verify/crypto/check-crypto-extraction.aln) selects
`montgomery-reduce,barrett-reduce,fqmul,compress-d,decompress-d`. The exported `mlkem-q`
in [crypto_mlkem_ntt.aln](../../../lib/crypto_mlkem_ntt.aln) is not in that list or its emitted
closure. The reported `3329 -> 3328` edit passed the existing check. That is a **coverage
failure**, not evidence that those arithmetic functions changed or that a cryptographic
attack works. The module uses literals too. A standalone typed probe emitted `mlkem-q`.

Add the accessor to the production roots, bind its result to the independent standard value
and prove the relevant arithmetic specifications against that same value. Keep two red tests:
remove the accessor from the roots (coverage must fail even after regeneration), then change
only its production return value (freshness must fail and the regenerated theorem must fail).
Also perturb a used arithmetic root independently. Never substitute a mutation of generated
Lean or of the expected answer. Never ship any mutant.

### Gate Protocol

Extend [check-lean-extraction.aln](../../../bench/verify/check-lean-extraction.aln) and reuse
[verify_mutants.aln](../../../bench/verify/verify_mutants.aln) with its guard. Generate a source-side
inventory from parsed exports, security-sensitive private decisions, constants, macro-expanded
callees and actual entry points. Compare it with a separately reviewed coverage contract and
resolved generated definitions, proof statements and killer IDs. Every export must be covered
or explicitly out of scope with reason and tests. No exclusions for a claimed dependency.
New reachable symbols and narrowed roots require review. A roots file must not define its
own denominator.

1. In an isolated disposable snapshot, prove the clean baseline, run its independent vectors
   and record exact hashes. Use `make-file-mutant` or an equivalent guarded source edit for
   one unique occurrence in the production definition. Check the edit survives expansion and
   affects the intended behavior. Pin the unmodified tests and statements separately.
2. For extraction, require stale-output rejection on the expected module or inline block. Regenerate in a
   fresh directory. Check the selected definition changed and the mutated implementation and dependencies
   build. Freeze the mathematical specification, statement template, domain, preconditions and oracle outside
   the mutation. Substitute only the regenerated implementation. Check that the premises still hold on the
   witness; mutating a shared reference or making a premise false does not refute the property.
3. Mark **KILLED** for a Tier A promotion only with a kernel-checked constructive refutation or a replayable
   concrete counterexample. For the latter, check the admitted input, evaluate the regenerated result, confirm
   it against mutated production and show the exact frozen postcondition is true on clean and false on mutant.
   Save inputs, premise checks, results and the failing clause. If the property is not executable, require the
   checked refutation. Broken tactics, simplification or proof scripts without refutation are **INVALID**, not
   kills. Include a behavior-preserving refactor that breaks a proof script as a negative control.
4. For Tier B-DIFF rebuild production, verify the original pins separately and compare to the unchanged proved
   evaluator. Require a mismatch on the bound field, not just a changed checksum or downstream failure. For
   Tier B-TV require the bound checker to reject the planted invalid translation for the intended reason.
5. Replay the clean control. Record attempted, KILLED, SURVIVED and INVALID by stable obligation, declaration,
   root and fault ID. A completed test with no distinguishing witness survives. Ambiguous edits, no-ops, empty
   runs, skips, timeouts and infrastructure errors are invalid. Require a nonempty reviewed fault set and zero
   unresolved cases per claim. Even a shared mutant needs separate refutation evidence for each public claim;
   no file or root credit. Replace equivalent edits without shrinking coverage. Never commit temporary mutants.

### Wave A Mutation Work Packages

The first twenty scheduling units cover eleven crypto outputs and nine other families. Six additional
[owned lanes](#supplemental-dispositions) bring the schedule to 26, not a count of manifest entries.
Expand each family to every concrete output
and root in that manifest, including typed, legacy, freestanding and composed variants. Each
line names the first live control to add or verify, not the extent of required coverage.
Existing drift checks, edited-output negatives, media codec tests and OS capability mutants
must stay. They do not establish blanket live proof sensitivity.

1. `AesCtExtracted`: `lib/crypto_aes_ct.aln` `rcon-next`; change the reduction branch and require
    `rcon_next_xt` to fail.
2. `ChaChaGhashExtracted`: `lib/crypto.aln` `chacha20-qr-word`; rotate a different amount, break
    `chacha20_qr_word_exact`. Cover GHASH separately.
3. `Field25519Extracted`: `lib/crypto_field25519.aln` `fp-add`; omit one limb contribution, break `fp_add_extracted`.
4. `MlDsaNttExtracted`: `lib/crypto_mldsa_ntt.aln` `reject-combine`; change the weight equality edge,
    break `reject_combine_typed_accept_iff`.
5. `MlKemNttExtracted`: require both accessor checks above plus a rounding edit in `compress-d` against `compress_d_eq`.
6. `NoiseExtracted`: `lib/secret_mods/noise.aln` `inc-nonce-pair`; drop carry and break `aval_inc_nonce_pair_exact_succ`.
7. `P256Extracted`: `lib/secret_mods/crypto_p256.aln` `borrow52`; shift by the wrong width and break `borrow_spec`.
8. `Poly1305Extracted`: `lib/crypto.aln` `poly1305-clamp-limb`; change a mask, break `clamp_exact`.
9. `Scalar25519Extracted`: `lib/crypto_scalar25519.aln` `cond-add-l`; reverse mask selection, break
    `extracted_cond_add_l`.
10. `TlsQuicKeyScheduleExtracted`: `lib/acr_tls_msg.aln` `tls-record-limit`; swap a limit branch against
    `tls_record_limit_spec`. Include QUIC replay roots too.
11. `TlsSansIoExtracted`: `lib/acr_tls_sansio_core.aln` `sansio-record-len-ok-p`; accept an overlong
    record against `record_len_ok_iff_exact_bounds`.
12. `db`: `lib/db/backup_enc.aln` `u32-valid-p`; admit the exclusive endpoint against
    `backup_u32_valid_iff`. Include WAL and routing roots.
13. `db_mobile`: `lib/db_mobile/scalar.aln` `dbm-u60-valid-p`; admit a negative against
    `dbm_u60_valid_p_iff`. Check admission and sync independently of `DbMobileProofs.pins`.
14. `os`: change `lib/os/sys.aln` `os-right-r` against `RK1_extracted_rights_match_model`. Enumerate
    access, boot, device, UI, network, storage, S1, unified, typed and whole-system manifests. Spec-mirror
    input alone cannot qualify.
15. `vault`: change equality in `lib/os/vault_access.aln` `os-vlt-lease-time-ok`; check exact expiry.
    Include V2, PQ, extension, and both state machines; replay a consumed receipt.
16. `alien_s`: in a disposable copy of `src/xa_air_rt_w1_data_hamt_a.aln` reverse the `rt_w1d_cmp_bytes`
    order witness. Include HAL, ISR atomics and filesystem leaves. Never commit source edits.
17. `media`: change a dimension cap in `lib/media_mods/media_geom.aln` `check-dims-code` against
    `p4_check_dims_code_exact`. Check every transformed source slice, not just its emitted AST.
18. `touch`: omit width in `lib/touch/layout_v2.aln` `layout-mirror-rtl-x`; require exact coordinates,
    not just involution (both formulas can be involutions). Include IDs and encoding.
19. `touch_kit`: `lib/touch_kit/kernel.aln` `deep-link-parse-pos-id`; admit a leading zero. Require exact
    rejection in addition to no-overflow. Include shared protocol constants.
20. `game`: `lib/game/core_step.aln` `ag-max-dt-us`; change cap and check exact clamping against the
    independent policy, not just a bound relative to the changed cap. Repeat per guard module.

The named theorems are intended targets, not measured kills. If a statement is too weak or
shares the mutated definition on both sides, strengthen it first. Run the crypto rows through
`tests/crypto/run_verify_crypto.aln` and the individual `check-*-extraction.aln` or
`run_verify.aln` drivers, then through the aggregate gate. An uncovered non-listed suite
elsewhere in the tree also blocks Tier A promotion.

## File Decisions

Each record gives an anchor in the old model, the production target (or nearest real path
if the model has none), an existing check and its limit, then the required change. An anchor
identifies the old subject, not a claim that the replacement proves the same theorem.
The FSM audit driver has no production target; its runner is listed instead.

For each extraction root I ran `git grep -n -F '<name>' -- lib/ ext/ examples/ src/` and checked the
surrounding definition, imports and use of the result. Repeat on the landing revision. Count a call in
shipped code, not an export, definition, self-call, test, oracle or comment. For a proposed split, cite
its existing parent now and require the same path to use the new helper before accepting the proof.

**DELETE** always means
**DELETE + REPLACE-WITH-ALN-TESTS**. Add the stated case to the named suite before removal,
or a sibling Pure Alien suite wired to the same runner for a different target. Adjacent
coverage is not direct coverage. No `.lean` test counts as its own replacement.

For extraction, **native** means the named root emitted a native definition, **slice** means
only its unchanged isolated definition emitted one, **AVal** means no native definition for
that root, and **split** means the scalar decision must first be factored into a pure helper
called by production. These are observations or prerequisites, not Tier A ratings.

Reproduce by expanding the source with `build/alien --expand-macros --file <source> --lib-dir lib --out <expanded>`
and running `build/alien-lean --file <expanded> --roots <name> --import-prelude --typed --out <fresh>`.
Inspect the named definition in `AlienNative` and its bridge, not just exit status. A probe
on a standalone definition establishes feasibility only. For a real slice, select exactly one
parsed definition plus its dependency closure from shipped source, verify binding and type
identity and reject unresolved imports or duplicate heads. Never maintain a hand copy.
For AVal-only recursion prove fuel sufficiency and totality and close the checked typed bridge
before promotion. Preserve all nonselected behavior with executable tests; delete unsupported
lemmas even within retained modules.

### Actor Runtime and Protocols

The runtime emits code from `src/acr/`, not the obsolete flat compiler paths in some headers.
The OS and checked-wire extractions do not establish actor scheduling, WAL or delivery laws.
The abstract interleavings below lack a faithful runtime event mapping. Test observable
outcomes instead of pinning unrelated constants. For these records, ACR means `tests/acr/`.

#### 01. `acr/A64PreemptSafe.lean`

**DELETE** (1,860 lines). Anchor: `diamond_preserves_callee_saved` at line 619.

- Target: `src/acr/xa_acr_a64_switch.aln`.
- Existing check: `tests/acr/memory/t_hunta64_guard_frame.aln`.
- Guard margin only; the register model does not see post-allocation spills. Force polls with live integer
  and FP sentinels on AArch64 and compare with a non-preempted checksum and stack alignment.
- Covered on the host by `t102_acr_preempt_verify.aln` (146 faults, 142 caught, with record 10; one is caught
  only by the compiler's self-tests), and `xa-acr-selftest-a64`; `t_hunta64_guard_frame.aln` runs the guard under QEMU.
  Ready to delete. [The list of its theorems](lean-model-theorems.md) names a test for each or says why it goes.
  - Verifier: 700 seeded machine programs with good and wrong polls, against a walk over single instructions: loops,
    tail jumps, landing pads, jump tables, unresolved and indirect branches, stubs with two definitions or a taken
    address, the limit of 100,000 instructions, and the test for a pending error that a stub may make on Windows only.
  - Inline poll: run for budgets from -2^63 to 2^63 - 1. It takes the slow path exactly at a budget of at most 1 and
    changes two scratch registers and the budget.
  - Stack switch and new frames: preserved registers, context, 16-byte stacks, refused misalignment.
  - First frames of both routines, the called poll and the trampoline: entry address, empty roots, no function, every
    preserved register, exit code. The test resolves labels, shifts and system calls, and refuses to read memory that
    nothing wrote. Nothing noticed another start address or roots of zero before.
  - Roots: a second entry of a function, and a label whose address is taken in any of six ways. Five of them were not
    tried before.
  - Jump tables: a changed base register, an empty table, a frame of every size, and a table reached from another block.
  - Not caught, because nothing changes: a label that keeps the base register of a table (the block before it ends
    there), a large frame with the entry check of a small one (the margin has room for the largest frame), and a
    refusal that the caller of the verifier ignores (the verifier stops the compiler by itself).
  - Guard margin: both expressions of `rt_acr_init`, taken from the source, for every stack size and every frame of up
    to two pages, for both architectures. Under QEMU, `t27_large_frame_stack_guard.aln` notices functions without the
    check at their entry. It measured only a difference before, and passed without the check.
  - Rewritten polls: no call of the poll is left, and each gives one stub.
  - The boundary that the model states is real: `f: ret` followed by a block `xjta_0_1` that no jump table names and
    that jumps out of the function is accepted for AArch64 and refused for x86-64.
- References: `verify-acr`; `docs/acr.md:473`; `docs/designs/compiler/lean-provenance-audit.md:153`;
  `docs/verification-and-security.md:706`.

#### 02. `acr/AcrProtocols.lean`

**DELETE** (1,208 lines). Anchor: `io_no_lost_wakeup` at line 294.

- Target: `src/acr/xa_acr_runtime_sched.aln`.
- Existing check: `tests/acr/dirty_io/t25_reactor_dio_handoff.aln`.
- Park/completion races, not the whole sequentially consistent protocol. Permute close, wake and
  cancellation; assert one terminal reply per request and no delivery to a recycled handle.
- References: `verify-acr`; `R1654,1927`; `docs/acr.md:474`; `docs/designs/compiler/lean-provenance-audit.md:161`;
  `docs/verification-and-security.md:706`.

#### 03. `acr/AdaptiveNurseryEpollH3Safety.lean`

**DELETE** (4,289 lines). Anchor: `trace_zero_lost_wakeup` at line 2065.

- Target: `src/acr/xa_acr_reactor_net.aln`.
- Existing check: `tests/acr/net/t32_acr_sharded_epoll.aln`.
- Sharded reactor and keepalive only. Combine nursery pressure with close/reopen on the same descriptor and
  H3 reconnect; reject stale epoch delivery and verify pool credits return to baseline.
- Covered by `t101_acr_rt_nursery.aln` and `t_w13d_linux_scale.aln` (14 faults, 12 caught), `t100_acr_rt_listener.aln`
  (6, 5 caught) and `t_w13h_h3_browser_echo.aln` (20, all caught). Keep until `t100` and `t101` are on main.
  - Actor nursery: every grown mapping is held once, counted, within the limit and given back, on seeded runs of the
    emitted routines. A park maps nothing and ends in the small nursery. Lost, uncounted or oversized mappings went
    unnoticed before.
  - Shared listener: every schedule of two accepters with an emitted poll loop, link and dispatch, and three behind one
    event. Faults: no epoch check, no epoch step, an epoch read after `accept4`, a spin after an error, an event without
    a waiter forgotten. No test noticed any of them before.
  - HTTP/3 responses: split frame headers, exactly the control frames refused, limits, abort and credit.
  - Not caught, because nothing changes: growth at the limit (a second check stops it), a flag that the actor's end sets
    anyway, and the epoch step at the first registration (the event itself steps it).
- References: `verify-acr`; `docs/acr.md:475,493`; `docs/designs/compiler/lean-provenance-audit.md:153`;
  `docs/verification-and-security.md:706`.

#### 04. `acr/ChaseLevDequeSafety.lean`

**DELETE** (1,897 lines). Anchor: `trace_split_steal_reclaim_exact` at line 1795.

- Target: `src/acr/xa_acr_runtime_sched.aln`.
- Existing check: `tests/acr/t72_acr_chaselev_steal_stress.aln`.
- Duplicate and overflow checks already exist. Force last-item steal versus owner pop at wrap and
  reclamation; compare the exact multiset of completed IDs to the submitted set.
- References: `verify-acr`; `docs/acr.md:473,476`; `docs/designs/compiler/lean-provenance-audit.md:153`;
  `docs/verification-and-security.md:706,710`.

#### 05. `acr/CrdtSec.lean`

**DELETE** (710 lines). Anchor: `merge_idem` at line 158.

- Target: `lib/acr_crdt.aln`.
- Existing check: `tests/acr/t40_acr_crdt_swim.aln`.
- Merge and gossip cases exercise real replicas. A pointwise join law misses encoding and tombstones.
  Generate three histories, permute duplicate merges through encode/decode, and compare canonical visible
  sets after concurrent remove/add.
- No row is open, but the file stays while its laws are proved for shipped code. [The theorem
  list](lean-model-theorems.md) goes through all 50: 36 are covered and 14 are reasons, with none open. Both shipped
  copies have exhaustive small-domain sweeps against independent oracles, including 18,963 OR-set histories each and
  register triples that decide replica before value. Every covered theorem has a probe in each copy, which holds on
  the clean code and fails with a fault that a test catches; the tagged-type theorems have only one copy. One reason
  is irreflexivity of the private ACR register comparison: equal registers merge the same either way, the bound proof
  checks the extracted comparison, and the store copy has a test. An add at the fixnum cap returns the state
  unchanged, so the model's unqualified add-contains claim isn't true of shipped code.
  - Merge laws of all five types on random histories, through the wire format and with repeated delivery: a counter
    that adds or overwrites, a missing tie-break, a union that drops one side, lost clocks, tombstones or dots.
  - Add-wins and fresh dots: a reused dot, a clock that stands still, a removal that wins or does nothing, a decoder
    that accepts a dot above its clock.
  - The later write wins in a register (proved for all inputs; no test noticed the opposite before).
  - Values of different types: equal ranks, or the first argument wins.
  - For maps of any size, `AcrCrdtProof.lean` proves a whole counter increment and the step of the counter, tombstone and
    dot merges: over any list of entries it gives the pointwise maximum or the union, in any order and with repetitions.
    Left unproved, because `alien-lean` extracts neither `map-fold` nor `eq` on maps: that `map-fold` visits each entry
    of the map once, and which map the tests around it pick.
- References: `verify-acr`; `R6828`; `docs/acr.md:474`; `docs/designs/compiler/lean-provenance-audit.md:151`;
  `docs/designs/db/alien-db-design.md:561`; `docs/verification-and-security.md:706`.

#### 06. `acr/DirectHandoff.lean`

**DELETE** (1,927 lines). Anchor: `dest_cache_refcount_conservation` at line 1128.

- Target: `src/acr/xa_acr_runtime_sched.aln`.
- Existing check: `tests/acr/dirty_io/t25_reactor_dio_handoff.aln`.
- Existing waiter handoff does not establish immediate-slot exclusivity. Race timer, kill and completion
  across worker migration; require at most one resume and no lost live waiter.
- References: `verify-acr`; `docs/acr.md:473`; `docs/changelog/2026-12-05.md:66`;
  `docs/designs/compiler/lean-provenance-audit.md:154`; `docs/verification-and-security.md:525,706`.

#### 07. `acr/DirtyIoOffloadSafety.lean`

**DELETE** (2,376 lines). Anchor: `trace_kill_cancellation` at line 2237.

- Target: `src/acr/xa_acr_dirty_io_pool.aln`.
- Existing check: `tests/acr/lifecycle/t14_kill_during_io.aln`.
- Kill during I/O is covered, not every pinned job state. Saturate the queue, cancel before and after pickup,
  then drain; require no stale reply, no stuck actor and reusable capacity.
- References: `verify-acr`; `docs/acr.md:473`; `docs/designs/compiler/lean-provenance-audit.md:154`;
  `docs/verification-and-security.md:706`.

#### 08. `acr/GcSemiSpaceSafety.lean`

**DELETE** (1,155 lines). Anchor: `recycle_split_cycle_reachable` at line 1100.

- Target: `src/acr/xa_acr_runtime_core.aln`.
- Existing check: `tests/acr/memory/t65_acr_oldgen_pool_inline_poll.aln`.
- Pool churn tests exercise recycling. Keep aliases across minor and major collections at each slab-size
  transition; compare reachable graphs and assert bounded retained bytes after reap.
- References: `verify-acr`; `docs/acr.md:473`; `docs/designs/compiler/lean-provenance-audit.md:154`;
  `docs/verification-and-security.md:706`.

#### 09. `acr/LifecycleWave2Safety.lean`

**DELETE** (805 lines). Anchor: `stale_pid_never_delivered` at line 394.

- Target: `src/acr/xa_acr_links.aln`.
- Existing check: `tests/acr/lifecycle/t76_acr_wave2_lifecycle.aln`.
- Lifecycle regressions exist; epoch allocation is not the Lean transition relation. Replay immediate exit
  during spawn-link, unlink and node restart; check exact exit reason once and reject old destinations.
- References: `verify-acr`; `docs/acr.md:117,473,484`; `docs/designs/compiler/lean-provenance-audit.md:143`;
  `docs/verification-and-security.md:706`.

#### 10. `acr/PreemptSafe.lean`

**DELETE** (1,096 lines). Anchor: `yield_after_exactly_budget_polls` at line 437.

- Target: `src/acr/xa_acr_pass.aln`.
- Existing check: `tests/acr/t03_forced_budget1_stress.aln`.
- Budget-one progress alone misses clobbers. Compare live register, stack and return-value checksums across
  every forced x86-64 poll, with a no-poll control and small-stack case.
- Covered by `t102_acr_preempt_verify.aln` (see record 01), `t103_acr_rt_preempt.aln`, `t02_cpu_hog_fairness.aln` and
  `t16_guard_headroom.aln` (10 faults, 7 caught). Keep until `t103` is on main.
  - Encodings and verifier: exact bytes of both decrements, wrong offset, amount, condition, callee, resume point and
    context register, for 700 seeded programs, and 150 whose called polls the compiler rewrites.
  - Used-up budget (`t103`, on emitted code): native main goes on with 2^50, a protected section only marks, a killed
    actor stops, any other one yields once. The scheduler gives exactly one slice.
  - Not caught: a mark left over from the last run, which nothing reads. A guard margin without room for the largest
    frame, or without any room, does not show at run time, because user frames and the recursive runtime routines check
    the limit themselves. `t102` notices both in the source (see record 01).
- References: `verify-acr`; `docs/acr.md:473`; `docs/designs/compiler/lean-provenance-audit.md:154`;
  `docs/verification-and-security.md:706`; `docs/why-alien-is-fast.md:226`.

#### 11. `acr/QuicH2Safety.lean`

**DELETE** (2,923 lines). Anchor: `hpack_reachable_witness` at line 2831.

- Target: `lib/acr_quic_cc.aln`.
- Existing check: `tests/acr/net/quic/t38_acr_quic_h3.aln`.
- H3 exchanges plus `t36_acr_h2.aln` cover protocols, not model transitions. Replay duplicate ACK/loss
  against a sent-packet ledger; drive `lib/acr_h2_hpack.aln` through evict/reinsert and compare decoded
  fields, beyond wire parsing.
- [The theorem list](lean-model-theorems.md) goes through all 51: 38 are covered, two are covered in part, 8 are
  reasons, and 3 are open. Every covered theorem has a probe on the shipped code and a caught fault that breaks it,
  and the pass added the congestion-window floor and a client PUSH_PROMISE that no test had sent. Keep for now. The
  congestion model proves NewReno rather than shipped CUBIC, its `cwnd + 100` bound doesn't survive 1,452-byte
  datagrams, and no test accounts for bytes in flight across all three packet spaces together. That accounting test is
  still missing, and so is one for the bounds of the receive windows.
  - Tree of sent packets: every operation agrees with a sorted list, and order, balance and cached numbers hold, for all
    orders and subsets of six packets and on seeded sequences.
  - Bytes in flight: not released on loss, probe or key discard (`t_r82` against a set model, `t78`).
  - Send gate: a sender without acknowledgements stops at its window (`t99`). No test noticed its removal before.
  - HTTP/2 send windows: overflow, a changed initial size, and both windows respected. The connection window was not
    checked before (`t_w9c`).
  - Server streams: even, reused, finished and future stream numbers (`t36`).
  - HPACK table: sizes, eviction order, oversized entries, updates and lowered limits against a list (`t98`).
  - Not caught, because another check has the same effect: no exemption of probes from the gate (what a probe resends
    leaves the bytes in flight first), and a field before a required table update (refused at the end of the block).
  - The model proves NewReno, which halves the window. Shipped connections use CUBIC and keep 0.7 of it.
- References: `verify-acr`; `docs/acr.md:474`; `docs/designs/compiler/lean-provenance-audit.md:151`;
  `docs/designs/crypto/crypto-audit-scope.md:205`; `docs/designs/web/alien-web-design.md:19`;
  `docs/verification-and-security.md:706`.

#### 12. `acr/RaftSafety.lean`

**DELETE** (915 lines). Anchor: `twiceMajorities` at line 55.

- Target: `lib/acr_raft.aln`.
- Existing check: `tests/acr/net/distribution/t35_acr_raft_kv.aln`.
- The one-line `raft-majority` guard is not voter identity. Extend tie and large-tally tests across odd/even
  membership sizes, repeated votes, outsiders and configuration changes. Compare decisions to a distinct-voter
  set and reject a tie-accepting implementation. Reopen only for extraction of full distinct-voter quorum
  semantics over the live membership and tally, not the arithmetic predicate.
- Covered by `t95_acr_raft_sim.aln`, which runs the shipped replica actors on 2,100 seeded schedules of 2, 3, 4 and 5
  replicas (70 faults, 63 caught). Ready to delete. [The list of its theorems](lean-model-theorems.md) names a test
  for each or says why it goes. `AcrRaftProof.lean` proves the vote, commit, merge, quorum and membership rules for
  all inputs. The schedules check that the actors hand them the right values.
  - Election safety: a second vote in a term, votes counted from an older term or after the election, half as a
    majority, a term change that keeps the old vote.
  - Log matching: no check of the previous term, a conflicting entry kept, a stale leader accepted.
  - Leader completeness: a vote without comparing logs, a matching suffix cut off by a late message.
  - State machine safety: an entry of an older term committed by counting, a refusal or an old reply counted, a
    follower that commits more than the leader said or more than it checked, a wrong compare-and-swap.
  - The test takes the place of the network and the clocks only. Elections, requests, replies and restarts are the
    shipped ones: before, a candidate that kept old votes, claimed a newer log or forgot its own vote went unnoticed.
  - Clients: a confirmed write is committed, and a read sees every write confirmed before it was asked.
  - Majorities: all counts of votes for up to 12 replicas, and counts whose double does not fit. Half of an even
    cluster passed unnoticed by this test before.
  - Durability (`committed_durable`): after every step a majority still holds each committed entry, in the log or in a
    snapshot that includes it. The model keeps the entry in the log for ever. The code compacts, so the model's own
    statement is not true of it and ends with the model.
  - Snapshots: past the applied state, with a wrong term, an old one installed, a different suffix kept, entries across
    the end of a snapshot with another term there.
  - Not caught, because nothing changes: one of two checks of the entry's term, which imply each other, and dropped
    entries left in the map behind the last index, where no step reads them. A truncation that keeps the entry which the
    next step replaces, a voter for itself that stays a candidate, which it is anyway, a vote that a replica counts
    although it is no candidate (it looks again before it leads), and a write confirmed for an entry of another term
    (the leader has refused it when it stepped down).
  - The model has no such case, but the steps handle it: a reply to an earlier term of the same leader.
- References: `verify-acr`; `docs/acr.md:474`; `docs/verification-and-security.md:706`.

#### 13. `acr/RaftWalMembershipSafety.lean`

**DELETE** (3,477 lines). Anchor: `recoverWal_chain` at line 573.

- Target: `lib/acr_raft_store.aln`.
- Existing check: `tests/acr/net/distribution/t_w11e_raft_wal_membership.aln`.
- Snapshot, torn tail and membership tests exist. Cut each byte of a joint-configuration record and restart
  with and without a snapshot; compare committed prefix and active voters to a serial replay log.
- Covered by `t96_acr_raft_wal.aln` (61 faults, 58 caught), `t_w11e_raft_wal_membership.aln`, `t_w12c_raft_perf.aln`,
  `t35_acr_raft_kv.aln`, `t77_acr_raft_callers.aln` and `AcrRaftProof.lean`. Keep for now: the proofs and tests are on
  main, but its 168 theorems have not been gone through one by one.
  - Log recovery: every cut, three bit flips in every byte, records left out, repeated or moved, and an append after
    each. Faults: no checksum, no chain, no scan behind a bad record, a torn tail left on disk, a truncation ignored.
  - Any order: 300 random logs with overlapping batches, gaps, truncations and snapshots give what a table of the last
    entry for each index gives. Recovery has one path for a single next entry, one for a batch and one for the rest.
  - Entries of every kind with texts of 0 to 2 bytes, written alone and three at a time: the store has a way of its own
    for a single one. Dropping and copying a range of the log in memory, for every range of every small table.
  - Votes: every replica's files hold the term and vote of an election after which nothing is written. A vote that was
    never saved went unnoticed in some runs before.
  - Failed writes: with a full disk or a blocked file the store refuses, and the client gets no confirmation. No test
    noticed a store that reported success.
  - Snapshots: stopped before, between and after the three files. Faults: wrong order, files written in place, lost
    entries, voters or checksum chain.
  - Conflicts: a repaired leader's files equal its log. Faults: no truncation, a wrong index, a tail not written.
  - Membership: quorums of neighbouring configurations intersect (proved). One change at a time, no voter twice, no
    stranger removed, the last voter stays, step-down of a removed leader, a removed server that is quiet only once
    its removal is committed, and the lease (`t_w11e`, `t77`, `t35`: 16 faults, 15 caught). Voters follow appended
    entries and go back with a truncated one (`t96`: 2, both caught).
  - Packed replies are exact or not packed (proved). References are unique under contention (`t_w12c`), and a late reply
    is never taken for the current one (`t35`, which now sends stale ones all the time a request waits, and `t77`).
  - Not caught: a truncation that keeps one entry which the next record replaces, a truncation past the end of the log,
    bytes behind the only entry of a record with a good checksum, which no writer makes, and a restarted replica that
    waits 150 ms before it votes. None changes a guarantee.
  - The model's documented gap is real: with both header words of a record in the middle overwritten, recovery takes
    the rest of the file for a torn tail and cuts it off.
- References: `verify-acr`; `docs/acr.md:474`; `docs/designs/compiler/lean-provenance-audit.md:151`;
  `docs/verification-and-security.md:706`.

#### 14. `acr/SessionSafety.lean`

**DELETE** (1,214 lines). Anchor: `graph_progress_or_cleanup` at line 453.

- Target: `lib/acr_session.aln`.
- Existing check: `tests/acr/lifecycle/t42_acr_sessions.aln`.
- Session exchanges do not implement the abstract dual graph verbatim. Generate bounded send/receive/cancel
  traces with peer exit and a full queue; require exactly one result or close and no subsequent successful
  send.
- [The theorem list](lean-model-theorems.md) goes through all 55: 6 are covered, 16 are covered in part, 21 are
  reasons, and 12 are open. Every covered theorem has a probe on the shipped code and a caught fault that breaks it,
  and the pass added an exhaustive sweep of all 83,521 pairs of two-state protocols. Keep for now, because nothing
  executes a descriptor: `protocol-deadlock-free-p` checks duality and capacity, the lanes know nothing about graphs,
  and preservation and progress claim the combination. The runners now give `t42` a mailbox of 4 messages, which its
  bounds are about. A call that never returns, an abort that isn't sent and a consumer that isn't watched fail within
  ten seconds now; before, only the runner's time limit reported them.
  - Protocol graphs: label, arm or continuation not compared, wrong dual, no capacity.
  - Session lanes: sends without credit, credit doubled, dropped or returned late or one by one, a wrong step skipped.
  - Channels: a slot used twice, credit lost, an end or abort without a slot, a close that does not wait, a silent
    coordinator, a lost exit reason.
  - Calls: a quiet exit that is ignored, a second notice awaited, a lost crash reason.
  - Not caught: a gate that is not retired by hand, since it also ends with its owner, and channel credit returned one
    by one. The batch size is proved, and no test makes a coordinator slow enough to collect three messages.
- References: `verify-acr`; `docs/acr.md:474`; `docs/changelog/2026-12-04.md:74`;
  `docs/changelog/2026-12-05.md:67`; `docs/designs/compiler/lean-provenance-audit.md:161`;
  `docs/verification-and-security.md:525,706`.

#### 15. `acr/SlabDetachment.lean`

**DELETE** (859 lines). Anchor: `reserve_returned_on_reap` at line 422.

- Target: `src/acr/xa_acr_runtime.aln`.
- Existing check: `tests/acr/memory/t31_acr_slab_sim.aln`.
- Detach and reap stress is real. Combine with `t44_acr_linear_send.aln`: transfer, park, force GC, kill
  either side and verify one owner, exact bytes and one credit release.
- References: `verify-acr`; `docs/acr.md:470,473`; `docs/designs/compiler/lean-provenance-audit.md:155`;
  `docs/verification-and-security.md:706`.

#### 16. `acr/TemplateDeltaLaneSafety.lean`

**DELETE** (4,173 lines). Anchor: `mut_deliver_without_spill_reorders` at line 2564.

- Target: `src/acr/xa_acr_runtime_sched.aln`.
- Existing check: `tests/acr/scheduler/t71_acr_fanout_glane_stress.aln`.
- Fan-in FIFO and kill storms exist. Alternate template hits and misses with different heap tails; compare
  restored payload hashes and live-credit counts against uncompressed message histories.
- References: `verify-acr`; `docs/acr.md:475,491`; `docs/designs/compiler/lean-provenance-audit.md:155`;
  `docs/verification-and-security.md:706`.

#### 17. `acr/TreeShakePoolSafety.lean`

**DELETE** (4,244 lines). Anchor: `feature_le_trans` at line 158.

- Target: `src/acr/xa_acr_driver.aln`.
- Existing check: `tests/acr/codegen/t_w13b_tree_shake.aln`.
- Feature-pruning cases cover several binary variants. Generate combinations of links, reactor and dirty I/O;
  compare minimal and full images for identical replies and absence of unused subsystem symbols.
- [The theorem list](lean-model-theorems.md) goes through all 192: 75 are covered, 5 are covered in part, 50 have a
  reason, and 62 are open. Every covered theorem has a probe on the shipped code and a caught fault that breaks it.
  Five are about a variant of the model without a guard and moved to the reasons. Keep for now. The pool is close,
  apart from key injectivity for all inputs, the one-shot dial's port bound and a TLS split that carries a ticket.
  Pruning isn't: the shipped compiler tracks six features where the model has three states, so its exact chains and
  two-rescan claim aren't true as written, and whole programs don't establish step-by-step bisimulation or the pruned
  runtime's internal invariants.
  - Pruning: a pruned program behaves like the full one and holds no unused subsystem. Faults: features not derived from
    each other or from links and monitors, no second pass, nothing dropped, nodes always kept.
    A library object from a program without links or monitors is still missing.
  - Pool keys: partition, authority, address, TLS trust, response limit. Another address and a second CA beside the same
    pin were not checked before.
  - Client identity: a connection is never shared between two certificates, two keys, two kinds of key, their PEM
    forms, or with a caller that has none, over HTTP/1.1 and HTTP/2. No test noticed any of these before.
  - Every option counts by name and value. A request that does not check the server shares with none that does.
  - Refused dials: port, address, authority, partition, SNI, trust, insecure mode, a fixed key-exchange seed (new).
  - Tickets: never across partitions, and none from the caller.
  - Leases (`LeaseConservationInv`, `t106`): the shipped handlers on seeded requests. Slots, connects and streams
    equal the leases after every step, a killed caller holds nothing, nobody waits while there is room, a connection
    that died or ends takes no new stream, and a second release does nothing. A caller killed during an HTTP/2 connect
    kept its slot for ever before, without any test failing.
  - Leases: released slots, a dead holder, a close that waits, a TLS failure that would have unwound the pool.
  - Not caught, because another check has the same effect: two feature rules that the reachability scan repeats, the
    `dial:` prefix beside a different hash, and either of two checks for a lease that is already gone.
  - Tickets and scope (`tlsScopeDigest_ignores_sessionTicket`, `cacheNonEmptyTicket_empty_noop`): a stored ticket and a
    time limit are no part of the TLS scope, and an empty ticket does not replace a stored one. Both were open before.
  - Not caught, because the TLS client checks it again: the age of a ticket.
  - The model accepts the authority `[1:2]`; the code refuses it, as it should.
- References: `verify-acr`; `docs/acr.md:475,492`; `docs/changelog/2026-12-07.md:52`;
  `docs/designs/compiler/lean-provenance-audit.md:155`; `docs/verification-and-security.md:706`.

#### 18. `acr/UringPbufSafety.lean`

**DELETE** (1,713 lines). Anchor: `retire_ok_preserves_exact_stream` at line 839.

- Target: `src/acr/xa_acr_uring_pbuf.aln`.
- Existing check: `tests/acr/io_uring/t60_acr_uring_pbuf.aln`.
- Provided buffers are exercised. Force ring wrap with delayed completion after close, exhaust and refill the
  pool; require exact payloads, unique outstanding IDs and full recovery.
- References: `verify-acr`; `docs/acr.md:474`; `docs/changelog/2026-12-05.md:66`;
  `docs/designs/compiler/lean-provenance-audit.md:155`; `docs/verification-and-security.md:706`.

#### 19. `acr/UringSendZcSafety.lean`

**DELETE** (2,379 lines). Anchor: `wit_result_then_notif` at line 1564.

- Target: `src/acr/xa_acr_reactor_uring.aln`.
- Existing check: `tests/acr/io_uring/t_w11c_uring_p3_udp_sendzc.aln`.
- UDP and zero-copy paths exist. Delay notification relative to the send completion, close and reuse the
  socket; compare peer bytes and ensure no early reuse or double credit. Require an actual zero-copy run.
- References: `verify-acr`; `docs/acr.md:474`; `docs/designs/compiler/lean-provenance-audit.md:156`;
  `docs/verification-and-security.md:706`.


### Core, Compiler and Hardware Leaves

TV checks selected translations, not all runtime or macro semantics. Preserve existing live
checks; Tier B-DIFF strengthens partial evidence rather than replacing it with hashes.

#### 20. `alien_actor_sandbox_proofs.lean`

**DELETE** (2,338 lines). Anchor: `actor_local_send_heap_isolation` at line 1112.

- Target: `src/air/rt/xa_air_rt_w2_par.aln`.
- Existing check: `tests/air/run_air_m4b_jit_selftest.aln`.
- Sandbox execution is covered, not all cross-heap copying. Send shared nested values across actor heaps,
  collect the sender, compare decoded values and verify sandbox escape results remain valid after unmap;
  include `tests/air/run_air_m5b_selftest.aln`.
- References: `R9432,9454`; `docs/designs/compiler/lean-provenance-audit.md:156`;
  `docs/verification-and-security.md:220`.
- Tests now in place, each shown to fail on planted runtime faults: `tests/act_wire_check.aln` (remote frames),
  `tests/regress/conc/actor_msg_heap_isolation.aln` (local sends),
  `tests/air/air_m4b_jit_escape_probe.aln` (sandbox results, closure escapes and trap cleanup) and
  `tests/regress/runtime/unix_fd_isolation.aln` (AF_UNIX handles).
- Bound: `bench/verify/bound/CapabilityMaskProofs.lean` for the capability masks of the compiler's IR verifier, which
  `tests/air/air_selftest.aln` checks at the verifier. The runtime's own check, `rt_w1s_chk_cap`, remains unbound.
- The model describes an older runtime. Shipped code uses generation-tagged AF_UNIX handles instead of raw numbers,
  accepts wire tags 11 to 18 and 21, counts a list spine as one nesting level, charges a map three levels on the way
  out of a sandbox and stores only 32 length bits beside the connection token.

#### 21. `alien_compiler_proofs.lean`

**COUPLE-DIFF / PIN** (2,027 lines). Anchor: `verifyRawIRStream_sound` at line 1733.

- Target: `src/xa_comp_mod_iface.aln`.
- Existing check: `tests/compiler/driver/jit_export_a64_storex_lean_test.aln`.
- Existing `xa-lean-inst-checks` cases reach `verifyRawIRStream`. Pin the lowering and verifier. Prove the
  Boolean verdict iff the required encoding bounds hold for the tested forms. Evaluate it on actual dumped
  checks and compare with independently decoded live operands at the legal and first illegal offsets. Drop
  an out-of-range check in the producer: require false acceptance by the Lean verdict relative to the decoded
  stream. A width swap within bounds or assembler failure alone earns nothing. Keep guarded-buffer tests.
  If the proved verdict cannot distinguish the fault, delete the shadow claim and keep the Pure `.aln` differential.

#### 22. `alien_gc_hamt_proofs.lean`

**DELETE** (2,664 lines). Anchor: `hamt_64bit_top4bits_distinguish` at line 2603.

- Target: `src/xa_air_rt_w1_data_hamt_a.aln`.
- Existing check: `tests/air/opus1_r5_air_gc_fuzz.aln`.
- Small-heap differential runs cover GC; extracted runtime leaves cover selected operations, not the shadow
  heap. Add colliding persistent maps with retained snapshots, delete/reinsert across forced GC and compare
  each snapshot with a list map.
- References: `R9431,9453`; `docs/designs/compiler/lean-provenance-audit.md:156`;
  `docs/verification-and-security.md:221`.
- Tests now in place, each shown to fail on planted runtime faults:
  `tests/regress/runtime/rt_hamt_level_model.aln` checks maps against a list with keys that split at each of the 13 trie
  levels or collide fully, and `tests/regress/runtime/gc_graph_model.aln` checks contents, sharing and old-to-new
  pointers across collections.

#### 23. `alien_macro_proofs.lean`

**COUPLE-DIFF / PIN** (6,624 lines). Anchor: `expansion_trace_alpha_hygiene` at line 1269.

- Target: `src/comp/macro/xa_comp_mac_hygiene.aln`.
- Existing check: `tests/regress/fe/module_macro_hygiene/fe_mod_macro_bform_hygiene.aln`.
- Binder collisions are tested, and the runner already checks limits. Pin expansion and resolution, feed
  nested generated binders to compiler and Lean scope evaluator, compare binding IDs after alpha
  normalization and executed free-variable values. Remove a freshening step in the test snapshot; require
  capture to be observed.

#### 24. `alien_opt_rules.lean`

**COUPLE-DIFF / PIN** (2,118 lines). Anchor: `allStepsCertified_iff` at line 1911.

- Target: `tools/opt/xa_opt_rewrite.aln`.
- Existing check: `tools/opt/xa_opt_selftest_a.aln`.
- Existing optimizer self-tests and `opt_law_obligations.aln` check laws, not every rule selection. Pin
  rewrite and guard registries; compare fired rule ID, side conditions and before/after values or errors with
  evaluated Lean obligations on tagged boundary inputs. A dropped type guard must disagree.

#### 25. `alien_s/DualBodyLeafContract.lean`

**COUPLE-DIFF / PIN** (324 lines). Anchor: `tiered_dispatch_refines_spec` at line 143.

- Target: `src/xa_air_rt_w1_data_hamt_a.aln`.
- Existing check: `tests/alien_s/alien_s_data_diff.aln`.
- `RuntimeLeavesProofs` covers the portable comparator. Conditional result parity does not prove selection.
  Pin dispatch and feature probes. Prove an executable Lean verdict for the first eligible symbol (or fallback)
  and signed result. In `tools/scripts/verify_hw_leaves.aln` compare both fields to observed live dispatch for
  high bytes, equal prefixes and tails under disabled and supported masks. Force a wrong tier with equal results:
  the Lean selection verdict must disagree. An unrelated runtime failure cannot count. Otherwise delete the
  shadow obligation and keep the Pure `.aln` differential.

#### 26. `alien_security_invariants.lean`

**COUPLE-DIFF / PIN** (4,139 lines). Anchor: `seccomp_bpf_eq_spec` at line 2594.

- Target: `src/xa_air_rt_w2_sb.aln`.
- Existing check: `tests/air/run_air_m5b_selftest.aln`.
- Structural seccomp checks and `rv-check-seccomp-bpf-parity` exist. Pin filter builder and installation
  path. Decode actual installed filter bytes in an isolated child, compare evaluated architecture/syscall
  decisions with Lean and observe allowed versus denied harmless calls. A changed branch must disagree. No
  implication for every security theorem in the file.

#### 30. `c_model_proofs.lean`

**DELETE** (524 lines). Anchor: `c_list_rev_acc_spec` at line 461.

- Target: `bench/verify/verif_targets.aln`.
- Existing check: `bench/verify/audit_verif.aln`.
- This is a C11 comparison model, not an Alien implementation. The audit measures workloads, not behavior.
  Add `tests/tooling/verification_workload_test.aln`: compare compiled workload results with direct
  mathematical answers including empty/reversed lists and arithmetic boundaries. Retire the comparison, not
  the extracted workload.
- References: `R807,5198,7922,9406,9605,9685,9687,9690,9702`;
  `docs/designs/compiler/lean-provenance-audit.md:162`; `docs/verification-and-security.md:207,519,688`.


### Audio and Cryptography

Voice allocation and generated certificates do not prove FFT index permutations, packet
duration selection or register choice. For crypto, preserve all checked codec, constant-time,
known-answer and interoperability gates. Restrict claims to implementation correctness.

Records 27 to 29 are done: the three audio models and their frozen contracts were deleted on 2026-12-26. Each record
ends with a list of its public theorems and what checks the shipped code instead. Suites are under
[`tests/audio_rt/`](../../../tests/audio_rt/) and run with `make test-audio-rt`.

- **What was lost:** the theorems held for every number, but only about a hand copy of the code. The suites run the
  shipped code on the stated inputs. They prove nothing about other inputs, or about traces of unlimited length.
- **How the list was checked:** for every theorem outside the "design only" lines, at least one planted fault in the
  shipped code makes a named suite fail, and the suite passes without it.
- **What stays open:** the [verification guide](../../verification-and-security.md) names changes to this code that no
  suite notices. The deleted models did not claim any of them either.

#### 27. `audio_rt/AdspPhase2.lean`

**DELETE** (302 lines). Anchor: `rnn_vad_fft240_stage_bounds` at line 123.

- Target: `lib/audio_rt/nodes_mods/nodes_rnn_vad_fft.aln`.
- Existing check: `tests/audio_rt/rnn_vad_test.aln`.
- Inspect the actual `fft480-const-inits` permutation produced by private `perm240-at`. Compare all 240
  indices to an independent mixed-radix digit-reversal enumeration. Check length, range and uniqueness.
  Swap two entries: exact equality fails even though bijection holds. Keep DFT error and bounds checks.
- References: `verify-audio-rt`; `docs/audio-dsp.md:122`; `docs/verified-hardware-leaves.md:152`.

Its 23 theorems:

- **Loop exchange**
  - `sfor_interchange_work_eq`: design only, dropped, because it says that multiplication commutes.
  - `sfor_interchange_slot_disjoint`, `sfor_interchange_slot_bounds`: `opt_p21_test`. A loop is exchanged only when its
    groups use separate state inside the region. For both matchers, the one for summed voices and the one for cascades,
    the suite compares that rule with a cell by cell reference: loads and stores of one or two places, over a grid of
    strides and offsets, in loops of four groups. Two places that do not meet may still be refused. The test came with
    the deletion. Before, faults in the rule for a single place passed.
- **x86-64 code**
  - `x64_alloc_xmm_range`: `compiler/regpool_test`, random histories against a register table from the calling
    convention.
  - `x64_frame_align_16`: `compiler/x64_coff_ref_test` for the limit of 4,080 bytes. The object auditor refuses a
    frame that is not aligned, and every emitted object passes through it, for example in `compiler/x64_oracle_test`.
  - `x64_isa_gate_iff`: `compiler/x64_audit_test`, the order and masks of the emitted CPU probe.
  - `x64_mxcsr_canonical`: `compiler/x64_audit_test`, wrong constant, wrong branch and missing restore.
  - `x64_rip_reloc_addends`: `compiler/x64_enc_test` for the bytes and addends, `compiler/x64_coff_test` for linked
    objects.
- **RNN voice detector**
  - `rnn_vad_fft480_factor`, `rnn_vad_fft240_stage_bounds`: `rnn_vad_test`, all bins against an exact transform.
  - `rnn_vad_tansig_lut_bounds`: `rnn_vad_test`, with infinities, NaN and both ends of the table.
  - `rnn_vad_dense_tile_bounds`, `rnn_vad_gru_tile_bounds`: `dsp/rnn_vad_ref_test`, plain matrix products on random
    features.
  - `rnn_vad_cepstral_ring_bounds`, `rnn_vad_step_sound`: `dsp/rnn_vad_ref_test`, the history of eight frames and
    silent blocks.
- **Spatial and studio nodes** (`dsp/spatial_ref_test`)
  - `hrtf_atlas_bounds`: convolution with the response of the direction asked for, with 1, 2 and 4 partitions.
  - `pv_fftshift_involution`: a click in the middle of the window has a real spectrum.
  - `pv_nom_adv_period4`: the frequency of every bin from its phase advance.
  - `pv_dry_step_bounded`, `pv_dry_trace_bounded`, `pv_dry_four_hop_exact`: the move between dry and shifted sound,
    sample by sample, over chosen sequences of hops.
  - `pv_roi_tiebreak_total_det`: the peak that wins a target, with equal distances and equal energies.
  - `mbcomp3_latency_equal`: the first sound of each band after 32 frames.

#### 28. `audio_rt/AdspPhase3.lean`

**DELETE** (1,029 lines). Anchor: `opus_toc_packet_and_duration_ceiling` at line 187.

- Target: `lib/audio_rt/opus_mods/opus_toc.aln`.
- Existing check: `tests/audio_rt/opus_test.aln`.
- Exercise private `config-dur-half-ms` via `opus-toc-parse`. Check all 32 configs against the independent
  Opus duration table across stereo and frame codes. Test packet counts below, at and above 120 ms; reject
  an altered duration and a one-frame overrun. Retain packing, plugin ABI and malformed packet tests.
- References: `verify-audio-rt`; `docs/audio-dsp.md:126`; `docs/verified-hardware-leaves.md:152`.

Its 31 theorems:

- **RNNoise**
  - `int8_pack4_unpack_exact`, `int8_scale_256_exact_dyadic`: `dsp/rnnoise_ref_test`, all 87,508 stored numbers, not
    every possible word.
  - `rnnoise_fft960_stage_bounds`: `dsp/rnnoise_test` for the round trip and the place of a tone. Its radix-2 stage is
    shared with `rnn_vad_test`.
  - `rnnoise_erb22_bin_accumulation_bounds`: `dsp/rnnoise_ref_test`, band and slope of every bin. The model said that
    bins 401 to 480 read the last band. The shipped code writes 0 there, and the suite checks that.
  - `rnnoise_all12_tensor_slices_disjoint_and_in_bounds`: `dsp/rnnoise_ref_test`, the slices and the network that
    reads them.
- **Opus**
  - `opus_toc_packet_and_duration_ceiling`: `dsp/opus_frame_test`, all 256 first bytes and both sides of every size
    limit.
  - `opus_rc_renorm_terminates_and_restores_rng`, `opus_rc_enc_write_and_done_safety`: `dsp/range_coder_test`, against
    exact interval arithmetic, with buffers sized to the last bit.
  - `opus_celt_ebands22_bounds`: `opus_test`, packets of the reference encoder and their pinned digests.
  - `opus_ogg_page_and_continuation_cap`: `dsp/opus_frame_test`, both sides of the packet, segment and granule limits.
- **Windows objects**
  - `win64_frame_layout_disjoint_and_below_guard_page`: `compiler/x64_coff_ref_test` for the size limit,
    `compiler/x64_coff_test` for the saved registers.
  - `win64_prolog_bytes_and_unwind_slots_bound`: `compiler/x64_coff_test`, which unwinds the emitted functions in
    software.
  - `coff_nonproc_slab_provenance_and_store_safety`, `coff_vucomis_eflags_provenance_sound`,
    `coff_div_idiv_dominating_guard_no_de`, `coff_pdata_addr32nb_and_prolog_non_reentry`:
    `compiler/x64_coff_ref_test`, the last sequence that each auditor rule accepts and the first that it refuses.
    `compiler/x64_coff_test` adds joined branches, indexed stores and unsigned division without a guard.
- **Plugins**
  - `clap_chunk_partition_and_pending_note_off_drain`: `plugin_shim_test`, long calls, the event scan limit and failed
    pushes.
  - `shadow_slot_mask_64_and_checked_timestamp_bounds`: `plugin_shim_test` for parameters kept through a full queue.
    For the event times, `native_plan_ref_test` and, for every 64-bit input, `event_time_exact` and
    `event_time_in_block` in [`NativePlanProofs.lean`](../../../bench/verify/audio_rt/NativePlanProofs.lean).
  - `clap_note_batch_ring_push_n_atomic`: `plugin_shim_test`, notes pushed into a queue with too little room.
- **Synthesizer and effects** (`dsp/synth_ref_test`, unless another suite is named)
  - `wt_and_granular_wrap_bounds`: neighbours inside one frame, and grains past the end of their ring.
  - `zdf_ladder_inductive_box_and_newton_denom_ge_one`: the solved loop from states at the edges of their range.
  - `tape_sat_hb31_symmetry_delay_and_dc_pole`: the 31 coefficients, the 15 frames of delay and the DC blocker.
  - `shimmer_hann_dual_tap_and_per_sample_fb_bound`: full feedback on a loud input.
  - `midi2_piecewise_norm_exact_bounds`: `studio/synth_p3_test`, at both ends, at the center and next to it. The
    values in between are not compared.
  - `mpe_stamped_release_generation_safety`: a release with an old stamp does nothing, up to the limit of 2^50.
- **Matrix-vector loops**
  - `gemv_non_aliasing_preserves_input_vec`: design only, dropped, because it is about updates of a map at another
    key. The shipped rule is one test in `match-gemv-stmt`: a sum with the name of the input is not matched. The compiler
    accepts such a program, and no suite checks the test. It is redundant: the input is declared inside the loop, so it
    has no register yet when the loop is matched, and a sum without a register is not matched either. Without the test,
    seven such loops gave the same x86-64 and AArch64 objects. An input declared outside the loop as well is refused as
    declared twice.
  - `gemv_crossfade_remap_guard_preserves_inst_b`, `gemv_paired_chunking_exact_domain_and_no_oob`:
    `compiler/gemv_ref_test`, read back from the emitted instructions.
  - `gemv_sxtw_index_widening_and_stride_bounds`: `opt_p21_test`, where the object auditor refuses an address that it
    cannot follow.
- **Worklet** (`event_mirror_ref_test`)
  - `worklet_mirror_cursor_monotonic_no_drop_no_dup`: every event once and in order, on random lists.
  - `worklet_classify_event_unit_bounded_framing`: every stretch of random lists.

#### 29. `audio_rt/AdspWave345.lean`

**DELETE** (464 lines). Anchor: `firstFreeBit_spec` at line 53.

- Target: `lib/audio_rt/regalloc_common.aln:27`. Callers start at zero. The largest pool has 25 bits
  (`lib/audio_rt/a64_mods/a64_regalloc.aln:64`). This is a tractable finite domain under proof authoring section 1.
- Existing check: `tests/audio_rt/opt_p21_test.aln:790` exercises slots, not every mask.
- In Pure `.aln`, for each limit `k = 0..25` run live `first-free-bit` on all `2^k` low masks. Require
  67,108,863 distinct `(k, mask)` cases. Expect `-1` for full pools, otherwise `ctz(mask + 1)`. Set high
  bits as canaries. Check `lp-alloc-cap` (`lib/audio_rt/a64_mods/a64_regalloc.aln:132,140`) and `lp-alloc-caps`
  (`lib/audio_rt/x64_mods/x64_regalloc.aln:120,128`) for exact register, spill, reset and untouched neighboring slots.
  Include `lp-alloc-tmp-vreg` at line 87. Force occupied-bit reuse and require failure.
- Map the other contracts too: test FFT and filter bounds with guard regions, FIFO wrap and duplex traces
  against a queue, and AEC counters at their limits. These tests do not prove unbounded traces.
- References: `verify-audio-rt`; `docs/audio-dsp.md:119`; `docs/cli-and-tooling.md:1135`;
  `docs/verification-and-security.md:953`.

Its 27 theorems:

- **Register pools** (`compiler/regpool_test`, unless another suite is named)
  - `firstFreeBit_spec`: all 67,108,863 masks of pools up to 25 bits, with and without ones above the pool.
  - `lp_alloc_v_range`, `lp_alloc_g_range`, `bitSet_setBit_self`, `bitSet_setBit_other`, `clearBit_setBit`,
    `lp_reset_to_mono_s`, `lp_reset_to_mono_v`: random histories of allocations, releases and resets on both pools
    against a list of the registers in use.
  - `vconst_pin_zero_extra_spills`: `compiler/gemv_ref_test`, no vector of a loop goes to the stack.
- **Transforms and filters**
  - `fft_radix4_idx_lt`, `fft_radix4_legs_distinct`, `fft_radix2_idx_lt`: `dsp/spectral_test`, all seven sizes from 64
    to 4,096.
  - `w4_fdl_vec_bounds`, `w4_h_vec_bounds`: `dsp/spectral_test`, partitioned against direct convolution.
  - `w4_3band_ext_align_and_bounds`, `w4_3band_stage_bounds`: `dsp/voice_ref_test`, the filter bank with the published
    coefficients, in both directions.
  - `freeverb_shared_cursor_bounds`: `dsp/voice_ref_test`, whole signals longer than the rings.
- **Queue and duplex callback**
  - `u32_wrap_push_preserves_inv`, `u32_wrap_pop_preserves_inv`, `fifo_trace_preserves_inv`, `bitmask_eq_mod_pow2`:
    `native_plan_ref_test` with indexes that wrap at 2^32, also for the copy in the header that Windows builds use,
    and `native_leaf_s_test` for a capacity that is not a power of two. No induction over all traces is left.
  - `duplex_step_conserves`, `duplex_trace_conserves`: `native_plan_ref_test`, `duplex_shim_test` and, for every block
    below 2^32 frames, `drift_plan_fills_block` in
    [`NativePlanProofs.lean`](../../../bench/verify/audio_rt/NativePlanProofs.lean).
  - `xrunDrain_bounded`: `duplex_shim_test`, a drain that never runs dry stops after 16 reads.
- **Echo canceller**
  - `aec_proj_rot_bounds`, `aec_dt_cnt_bounded`, `aec_div_cnt_bounded`: `dsp/voice_ref_test`, the counters and the
    partition after every block of a plan, also from values far outside their range.

#### 31. `crypto/MlDsaProofs.lean`

**COUPLE-EXTRACT** (267 lines). Anchor: `scan_hints_exact` at line 215.

- Target: `lib/crypto_mldsa_ntt.aln`.
- Production caller: `hint-unpack` at `lib/crypto_mldsa_ntt.aln:292` calls `hint-read`.
  `decode-signature` calls `hint-unpack` at `lib/crypto_mldsa.aln:592`.
- Existing check: `tests/crypto/pqc/pqc_mldsa_test.aln`.
- Hint and norm vectors exist. `MlDsaNttExtractedProof` covers arithmetic and rejection masks, not canonical
  hint decoding. `hint-row` failed extraction and `zero-tail` emitted AVal only. Split row-order and endpoint
  checks from `hint-read`; prove strict indices, nondecreasing bounded ends and zero padding. Kill duplicate
  acceptance. `valid-id` alone is insufficient.

#### 32. `crypto/QuicTlsStateProofs.lean`

**COUPLE-EXTRACT** (1,151 lines). Anchor: `canInitiate_spec` at line 324.

- Target: `lib/acr_quic_tx.aln`.
- Production caller: `build-packet` at `lib/acr_quic.aln:1192` calls `qtx/sku-can-initiate`.
- Production caller: `api-key-update` at `lib/acr_quic.aln:1526` calls `qtx/sku-can-initiate`.
- Existing check: `tests/acr/net/quic/t_w11d_quic_gso_qpack_ku.aln`.
- The extracted schedule covers initialization and clearing, not reinitiation. Split the phase, first-packet
  and ACK predicate from `sku-can-initiate` (float parse blocker). Keep the live secret and slot checks.
  Prove no advance before acknowledgement. Kill a removed phase comparison. Exclude `ku-can-initiate`:
  no production call to that separate function.

#### 33. `crypto/SlhDsaProofs.lean`

**COUPLE-EXTRACT** (657 lines). Anchor: `treeIdx_step_exact_and_fixnum_safe` at line 386.

- Target: `lib/secret_mods/crypto_slhdsa_hash.aln`.
- Production caller: `ht-sign-loop` at `lib/secret_mods/crypto_slhdsa_internal.aln:839` calls `h/tree-idx-step-leaf`.
- Production caller: `ht-sign-loop` at `lib/secret_mods/crypto_slhdsa_internal.aln:840` calls `h/tree-idx-step-next`.
  `ht-verify-loop` uses both at lines 853-854.
- Existing check: `tests/crypto/pqc/slhdsa_test.aln`.
- Parameter and prehash vectors do not prove split-word indexing. Native `tree-idx-step-next` needs a manual
  bridge. Prove reconstruction with `tree-idx-step-leaf` on bounded limbs and supported shifts; kill a
  missing cross-word carry. `slh-prehash-ok` emitted AVal only. No full signature claim.

#### 34. `crypto/TlsAndAsn1Proofs.lean`

**COUPLE-EXTRACT** (1,934 lines). Anchor: `derInt_canonical_unique` at line 1507.

- Target: `lib/asn1.aln`.
- Production caller: `primitive-ok-id?` at `lib/asn1.aln:442` calls `integer-ok?`.
  `view-dec-loop` checks that verdict for tag 2 at line 761.
- Existing check: `tests/asn1_test.aln`.
- DER vectors exist. TLS limits already have an extracted proof and `asn1_checked` is a different decoder.
  Slice `integer-ok?` (float blocker, manual bridge); prove exact nonempty minimal signed INTEGER acceptance
  for valid spans in the general decoder. Reject redundant zero and sign extension. Retire duplicate TLS
  claims.


### Data and Application Boundaries

#### 35. `db/AlienDbSafety.lean`

**DELETE** (10,754 lines). Anchor: `graph_refill_fence_prevents_stale_cache` at line 698.

- Target: `lib/db/graph.aln`.
- Existing check: `tests/db/fuzz_db_test.aln`.
- `graph-refill-fence-accept` is a one-line `fx>=` helper with zero production callers. Lines 721-723 already
  test equal, fresh and stale versions. Extend to boundary versions, then exercise actual snapshot isolation,
  concurrent invalidation and torn WAL replay against a serial ledger. Detect stale reads and corrupt replay.
  Keep `AlienDbExtractedProof.lean` for real backup, WAL length, pager, routing and SQL guards. Do not build
  a second proof around dead code.
- Bound: `bench/verify/db/Db{ProtocolGuard,WalFrame,PageLayout,PitrTarget,SsiGuard}Proofs.lean` for in-doubt recovery
  and quorum, WAL frame lengths, slot layout, point-in-time stopping and SSI conflict tests. The theorem list now
  accounts for all 356 theorems: 22 covered by their own caught fault, 27 with a reason and 307 open. It is not ready to
  delete, because most distributed, storage and later-wave rows still need faults in the exact decision, and several
  plausible faults survived the first suite that looked relevant.
- References: `verify-db`, `verify-domains`; `docs/db.md:128-132`; `docs/internals/db-internals.md:190`; `README.md:1080`.

#### 37. `dw/DwOptProofs.lean`

**DELETE** (2,176 lines). Anchor: `zm_skip_lt_notnull` at line 47.

- Target: `lib/dw/exec_stream.aln`.
- Existing check: `tests/dw/dw_w8b_footer_trust_test.aln`.
- Footer trust tests exist; abstract zone maps cannot validate actual pruning. Run nullable, equal-boundary
  and damaged-statistics inputs through pruned and forced full scans; compare row multisets and errors.
  Exercise `lib/dw/plan.aln` pushdowns against unoptimized plans.
- Bound: `bench/verify/dw/DwZonePruneProofs.lean` over `lib/dw/column.aln`, within its stated float and caller
  limits. The file has 150 public theorems, not 87. The theorem list covers 35 by their own caught
  fault, gives a reason for 18 and leaves 97 open, so it is not ready to delete. The new
  model-rules suite checks optimizer rewrites against unoptimized plans.
  Parallel aggregation, snapshot publication, the Raft catalog, Parquet pruning, HTAP compaction, top-k, physical
  column pruning, GPU kernels, spill and unused filters still need exact faults.
- References: `verify-dw`, `verify-domains`; `README.md:1280,1335`; `docs/changelog/2026-12-05.md:68`;
  `docs/changelog/2026-12-07.md:50`; `docs/cli-and-tooling.md:716`;
  `docs/designs/compiler/lean-provenance-audit.md:194`; `docs/designs/db/alien-dw-design.md:13,56,73,101`;
  `docs/internals/dw-internals.md:17`; `docs/reports/alien-dw-roadmap-delivery-2026-12-06.md:63`;
  `docs/verification-and-security.md:796`.

#### 58. `mvc/AlienMvcSafety.lean`

**DELETE** (1,515 lines). Anchor: `reauth_monotonic` at line 1498.

- Target: `lib/mvc/sync.aln`.
- Existing check: `tests/mvc/mvc_universal_test.aln`.
- Cursor tests and pinned web auth scenarios do not establish the broker model. Vary snapshot channel,
  generation and permissions through `sync-cursor-reauthorize`; compare emitted rows against a fresh
  authorized query after revoke/reconnect. Add namespace collisions to `mvc_w6_storage_pure_test.aln`.
- Bound: `bench/verify/mvc/MvcGuardProofs.lean` for changesets, redirects and nonces, and
  `bench/verify/mvc/SyncCursorProofs.lean` for the sync cursor, of which only tests call the snapshot and
  reauthorization steps. The theorem list covers 35 of 143 theorems and one in part, gives a reason for 41 and leaves
  66 open. It is not ready to delete until the live-subscriber and second job-fence copies, bearer trace and cookie
  use, masked-token shape, overflow state, snapshot retries and the remaining compound rows are checked.
- References: `verify-mvc`; `README.md:891`; `docs/designs/compiler/lean-provenance-audit.md:195`;
  `docs/designs/ml/alien-privacy-wh-ml-design.md:7`; `docs/designs/web/alien-mvc-design.md:115,138,144`;
  `docs/designs/web/alien-mvc-universal-design.md:12,282`; `docs/internals/mvc-internals.md:46`; `docs/mvc.md:16`;
  `docs/privacy.md:150`; `docs/verification-and-security.md:730`.

#### 73. `playground/PlaygroundGuardProofs.lean`

**COUPLE-EXTRACT** (799 lines). Anchor: `wh_guard_ast_nodes_bounded` at line 33.

- Target: `examples/alienpic/playground/wh_guard.aln`.
- Production caller: `run-wh-query-sexp` at `examples/alienpic/playground/warehouse_wasm.aln:523`
  calls `whg/guard-aql-sexp`.
- Production caller: `run-wh-query-sexp` at `examples/alienpic/playground/warehouse_wasm.aln:533`
  calls `whg/guard-dw-plan`.
- Existing check: `tests/web/alienpic_playground_e2e_test.aln`.
- Native/Wasm adversarial queries cover examples, not the budget arithmetic. `guard-aql-sexp` expansion hits
  floats. Split the 512-node and subtraction-before-addition budget guards from the traversal and
  `guard-dw-plan`; prove no success above the caps, including overflow. Kill one disabled check and exercise
  both callers with boundary queries.
- Bound: `bench/verify/playground/WhGuardBudgetProofs.lean` for the node count and byte budgets. The plan walk, row and
  join caps, and the OS, memory and cache theorems of the model remain unbound.


### GPU, Training and Serving

No direct extraction of an emitted kernel follows from host arithmetic. Retain every real
planner, ABI, device and CPU comparison, including comparisons that currently use a Lean
evaluation driver. A preset that reduces by `rfl` alone is not a live oracle. Run the new
Pure Alien reference checks on the production planner or kernel, not on source text.

#### 36. `diffusion/DiffusionProofs.lean`

**DELETE** (737 lines). Anchor: `planSlab_kernel_extent_fits` at line 704.

- Target: `ext/ml/diffusion/diff_slab.aln`.
- Existing check: `ext/ml/diffusion/test_aln_wave1.aln`.
- Scheduler checks exist; `verify-diffusion` conditionally compares a built host test with Lean. Make that
  comparison unconditional with an independent interval allocator, unaligned sizes, invalid shapes and exact
  totals. Preserve monotonic timesteps in `diff_scheduler.aln` and retire the evaluation driver only after
  parity.
- References: `verify-diffusion`; `docs/cli-and-tooling.md:674`;
  `docs/designs/compiler/lean-provenance-audit.md:175`; `docs/designs/ml/alien-diffusion-design.md:70,90`;
  `docs/ml/ml-diffusion.md:59`; `docs/verification-and-security.md:1306`.

#### 38. `dw_gpu/DwArenaProofs.lean`

**DELETE** (321 lines). Anchor: `cta_slice_in_bounds` at line 276.

- Target: `ext/ml/dw_gpu/dw_gpu_planner.aln`.
- Existing check: `ext/ml/dw_gpu/test_dw_gpu_aln.aln`.
- Planner parity exists. Check every returned slice against an independent prefix allocator, including empty
  regions, final alignment and overflow rejection. Require no overlap of simultaneously live intervals.
- References: `verify-dw-gpu`; `docs/designs/compiler/lean-provenance-audit.md:113`;
  `docs/designs/ml/alien-dw-gpu-design.md:33,130`; `docs/verification-and-security.md:3487`.

#### 39. `dw_gpu/DwHashJoinProofs.lean`

**DELETE** (128 lines). Anchor: `csr_offsets_disjoint_bounded` at line 103.

- Target: `ext/ml/dw_gpu/dw_ops_rel.aln`.
- Existing check: `ext/ml/dw_gpu/test_dw_gpu_live.aln`.
- Live join and CSR checks exist. Compare all-collision keys, duplicate matches, nulls and bucket saturation
  with a nested-loop reference, including deterministic offsets and exact multiplicity.
- References: `verify-dw-gpu`; `docs/designs/compiler/lean-provenance-audit.md:175`;
  `docs/designs/ml/alien-dw-gpu-design.md:133`; `docs/verification-and-security.md:3487`.

#### 40. `dw_gpu/DwPqQuantProofs.lean`

**DELETE** (232 lines). Anchor: `topk_dedup_take_unique` at line 217.

- Target: `ext/ml/dw_gpu/dw_ops_vec.aln`.
- Existing check: `ext/ml/dw_gpu/test_dw_gpu_live.aln`.
- IVF-PQ and exact vector cases exist. Generate partial last subspaces, tied distances and repeated IDs;
  compare decoded distances and ordered unique top-k against scalar exhaustive search on the same candidate
  set.
- References: `verify-dw-gpu`; `docs/designs/compiler/lean-provenance-audit.md:175`;
  `docs/designs/ml/alien-dw-gpu-design.md:134`; `docs/verification-and-security.md:3487`.

#### 41. `dw_gpu/DwRadixBoundsProofs.lean`

**DELETE** (182 lines). Anchor: `radix_prefix_partition_disjoint` at line 27.

- Target: `ext/ml/dw_gpu/dw_ops_rel.aln`.
- Existing check: `ext/ml/dw_gpu/test_dw_gpu_live.aln`.
- Monotonicity misses lost ties. Compare key/index pairs to a stable reference across block tails, duplicate
  keys, signed zeros and null placement; check permutation as well as order.
- References: `verify-dw-gpu`; `docs/designs/compiler/lean-provenance-audit.md:176`;
  `docs/designs/ml/alien-dw-gpu-design.md:132`; `docs/verification-and-security.md:3487`.

#### 42. `dw_gpu/DwRelSemanticsProofs.lean`

**DELETE** (172 lines). Anchor: `left_outer_null_row_invalid` at line 170.

- Target: `ext/ml/dw_gpu/dw_gpu_query.aln`.
- Existing check: `ext/ml/dw_gpu/test_dw_gpu_live.aln`.
- Live filtering and group-by exist. Enumerate true, false and null predicates across partial warps,
  comparing output validity bits and left-outer missing rows with CPU SQL evaluation.
- References: `verify-dw-gpu`; `docs/designs/compiler/lean-provenance-audit.md:180`;
  `docs/designs/ml/alien-dw-gpu-design.md:67,131`; `docs/verification-and-security.md:3487`.

#### 43. `dw_gpu/diff_planner_check.lean`

**DELETE** (41 lines). Anchor: `hybridVec_r4_covers_vec` at line 41.

- Target: `ext/ml/dw_gpu/dw_gpu_planner.aln`.
- Existing check: `ext/ml/dw_gpu/test_dw_gpu_aln.aln`.
- `presetRelOnly` and `presetHybridVec` are Lean computations. Compare production offsets for both presets
  plus one changed dimension per run against the independent allocator from 38, including disabled vector
  regions.
- References: `verify-dw-gpu`; `P844,850`; `docs/designs/compiler/lean-provenance-audit.md:113`;
  `docs/verification-and-security.md:3487`; `docs/designs/ml/alien-dw-gpu-design.md:128`.

#### 48. `ml/ArenaPlanProofs.lean`

**DELETE** (565 lines). Anchor: `held_handles_live` at line 561.

- Target: `ext/ml/kernels/rt_plan_leaves_exec.aln`.
- Existing check: `tests/ml/runtime_leaves/m18_w6_rt_plan_fs_test.aln`.
- Freestanding leaf and object gates do not prove the CPU arena rollback. Inject failure after each
  allocation via the runtime test harness; compare live handles, offsets and next-run output with a clean
  run.
- References: `verify-ml`; `docs/changelog/2026-12-05.md:69`;
  `docs/designs/compiler/lean-provenance-audit.md:176`; `docs/designs/ml/alien-ml-mobile-design.md:30`;
  `docs/internals/ml-internals.md:782`; `docs/verification-and-security.md:724`.

#### 49. `ml/PureAlnGpuProofs.lean`

**COUPLE-DIFF / PIN** (1,407 lines). Anchor: `cpAsyncV2_cg_requires_16B` at line 79.

- Target: `lib/ml/ptx_mods/ptx_verify_isa.aln`.
- Existing check: `tests/ml/gpu/pure_aln_gpu_bridge_test.aln`.
- Strengthen the existing live Lean evaluation in Makefile target `verify-ml` (Oracle 1), not a new binding.
  Keep the Alien comparison and pin the path through optimization,
  PTX emission and parsing. No extracted scalar predicate checks those stages. Generate async-copy widths and
  alignments, compare the Lean verdict, emitted operands and assembler result on the legal subset. Emit the
  wrong cache mode for an 8-byte copy; require disagreement with the proved Lean legality verdict on the
  emitted operands, not just an assembler failure. Preserve the separate SM90a gate.

#### 50. `ml/QuantBoundProofs.lean`

**DELETE** (450 lines). Anchor: `q8_guard_bounds_daemon` at line 445.

- Target: `lib/ml/quant.aln`.
- Existing check: `tests/ml/core/regressions/m9_q4_bitident_r14_test.aln`.
- Q4 parity alone misses allocation and stride safety. Preserve `lib/ml/quant.aln:49-72,119-129`:
  independently compute widened-integer row stride including scales, total packed footprint, GGML 32-row
  padding and weight/scale handle extents and dtypes. Cover Q4, Q8 and GGML, partial groups, zero dimensions,
  boundaries around `2^60 - 1` and wrapping products. Check last valid offsets and first invalid accesses.
  Trace allocator and daemon calls: reject malformed or overflowing requests before allocation or dispatch.
  Require a wrapped-stride mutant to fail. Extend `tests/ml/recsys/m9_recsys_r13_test.aln:59-61` and
  `tests/ml/cpu/m9_quant_paged_test.aln:1743`. Keep packed byte, scale and tail parity and the leaf registry.
- References: `verify-ml`; `docs/designs/compiler/lean-provenance-audit.md:177`; `docs/internals/ml-internals.md:783`;
  `docs/verification-and-security.md:724`; `docs/verified-hardware-leaves.md:192`.

#### 51. `ml/RecSysProofs.lean`

**DELETE** (2,270 lines). Anchor: `lookupWorkerHandle_some_mem` at line 1069.

- Target: `lib/ml/recsys_serve_mods/recsys_serve_pool.aln`.
- Existing check: `tests/ml/recsys_perf/serving/m13_cr19_serve_pool_test.aln`.
- Pool behavior is tested, not all jagged indexing. Permute empty and skewed batches across workers and
  compare recovered order, offsets and embeddings to serial evaluation; reject reuse of an expired handle.
- References: `verify-ml`; `docs/cli-and-tooling.md:666`; `docs/designs/compiler/lean-provenance-audit.md:177`;
  `docs/internals/ml-internals.md:786`; `docs/ml/ml-recsys.md:180`; `docs/verification-and-security.md:724`.

#### 52. `ml/ServingSafetyProofs.lean`

**DELETE** (1,536 lines). Anchor: `refCount_pos_mem` at line 741.

- Target: `lib/ml/models_mods/tp4_oai_server.aln`.
- Existing check: `tests/ml/llm/multi_gpu/m15_tp4_oai_hardening_test.aln`.
- Abort and KV ownership cases exist. Generate admit, preempt, cancel and resume histories against a page
  ledger; require no duplicate owner, restored credits and unchanged surviving tokens.
- References: `verify-ml`; `docs/cli-and-tooling.md:666`; `docs/designs/compiler/lean-provenance-audit.md:177`;
  `docs/internals/ml-internals.md:785`; `docs/verification-and-security.md:724`.

#### 53. `ml/SpecDecodeProofs.lean`

**DELETE** (566 lines). Anchor: `spec_loop_eq_seq_decode` at line 295.

- Target: `lib/ml/serve_mods/spec_decode.aln`.
- Existing check: `tests/ml/llm/serving/m9_sampling_spec_test.aln`.
- Sampling cases exist. Enumerate short finite proposal/target distributions with zero masses, ties and every
  acceptance cutoff; compare exact output frequencies to target mass and greedy output to serial decoding.
- References: `verify-ml`; `docs/designs/compiler/lean-provenance-audit.md:181`; `docs/internals/ml-internals.md:784`;
  `docs/verification-and-security.md:724`.

#### 54. `moe/MoeDispatchProofs.lean`

**DELETE** (773 lines). Anchor: `dispatch_c1_4warp_scan_eq_serial` at line 746.

- Target: `ext/ml/moe/moe_ptx_dispatch.aln`.
- Existing check: `tests/ml/llm/m39_moe_cuda_pure_aln_test.aln`.
- Emitter and ABI checks do not certify dispatch order. Compare actual offsets and token permutations with a
  stable CPU scatter for empty experts, skew and a partial final chunk.
- References: `verify-moe`; `docs/designs/compiler/lean-provenance-audit.md:178`;
  `docs/designs/ml/alien-moe-design.md:80`; `docs/verification-and-security.md:1318`.

#### 55. `moe/MoeRouterProofs.lean`

**DELETE** (710 lines). Anchor: `group_limited_valid` at line 639.

- Target: `ext/ml/moe/moe_ptx_router.aln`.
- Existing check: `tests/ml/llm/m39_moe_cuda_pure_aln_test.aln`.
- Static kernel checks are adjacent only. Compare device expert IDs and weights with a scalar total-order
  top-k under ties, masked groups and non-finite scores; verify the specified rejection path.
- References: `verify-moe`; `docs/designs/compiler/lean-provenance-audit.md:178`;
  `docs/designs/ml/alien-moe-design.md:79`; `docs/verification-and-security.md:1318`.

#### 56. `moe/MoeTileProofs.lean`

**DELETE** (1,024 lines). Anchor: `paddedCount_aligned_and_bounded` at line 73.

- Target: `ext/ml/moe/amoe_launch.aln`.
- Existing check: `tests/ml/llm/m39_moe_cuda_pure_aln_test.aln`.
- ISA checks do not establish tile coverage. Enumerate odd and empty shapes, compare tile ownership with a
  CPU partition, and verify guarded output tails on both supported GPU generations.
- References: `verify-moe`; `docs/designs/compiler/lean-provenance-audit.md:178`;
  `docs/designs/ml/alien-moe-design.md:81`; `docs/verification-and-security.md:1318`.

#### 57. `moe/MoeWorkspaceProofs.lean`

**DELETE** (628 lines). Anchor: `pairwise_distinct_disjoint` at line 197.

- Target: `ext/ml/rt_aln/engines/engine_moe_plan.als`.
- Existing check: `tests/ml/llm/m39_moe_cuda_pure_aln_test.aln`.
- ABI and launch controls exist. Enumerate aligned and overflowing region products, compare each workspace
  interval and high-water mark with widened arithmetic, and require undersized storage rejection.
- References: `verify-moe`; `docs/designs/compiler/lean-provenance-audit.md:179`;
  `docs/designs/ml/alien-moe-design.md:82`; `docs/verification-and-security.md:1318`.

#### 74. `serve_scale/TpCollectiveProtocolProofs.lean`

**DELETE** (1,198 lines). Anchor: `consecutive_epochs_disjoint_slots` at line 21.

- Target: `ext/ml/serve/as_ptx_tp.aln`.
- Existing check: `tests/ml/llm/m40_serve_cuda_pure_aln_test.aln`.
- Host validation includes unsupported TP rejection, not a collective trace. In the supported multi-rank
  runner delay one participant across two slot wraps and compare rank outputs and timeout/poison behavior
  with a serial barrier oracle. Block removal without a real multi-rank witness.
- References: `verify-ml`; `docs/designs/compiler/lean-provenance-audit.md:181`;
  `docs/designs/ml/alien-serve-scale-design.md:110`; `docs/verification-and-security.md:3472`.

#### 75. `serve_scale/TpShardArenaProofs.lean`

**DELETE** (430 lines). Anchor: `tp_staging_arena_disjoint_u64` at line 414.

- Target: `ext/ml/rt_aln/engines/engine_serve_plan.als`.
- Existing check: `tests/ml/llm/m40_serve_cuda_pure_aln_test.aln`.
- Checkpoints and memory guards are adjacent. For shipped TP partitioning in `lib/ml/models_mods/tp4_awq_engine.aln`,
  reconstruct full rows from rank slices, compare byte totals with an independent layout and reject
  indivisible shapes. Do not infer multi-rank support from single-rank validation.
- References: `verify-ml`; `docs/designs/compiler/lean-provenance-audit.md:179`;
  `docs/designs/ml/alien-serve-scale-design.md:109`; `docs/verification-and-security.md:3472`.

#### 76. `train/TrainArenaProofs.lean`

**DELETE** (454 lines). Anchor: `fp8_weight_pair_aligned` at line 441.

- Target: `ext/ml/train/train_planner.aln`.
- Existing check: `ext/ml/train/test_pure_aln.aln`.
- Byte-exact planner tests exist. Sweep checkpoint modes, shared weights and odd FP8 tails; check lifetime
  overlap and peak against an independent interval sweep, not just total bytes.
- References: `verify-train`; `P855`; `docs/cli-and-tooling.md:878`;
  `docs/designs/compiler/lean-provenance-audit.md:115`;
  `docs/designs/ml/alien-train-gpu-design.md:110,195,239,267`; `docs/verification-and-security.md:1162`.

#### 77. `train/TrainLoraGrpoProofs.lean`

**DELETE** (291 lines). Anchor: `lora_base_frozen` at line 41.

- Target: `ext/ml/train/train_lora_grpo.aln`.
- Existing check: `ext/ml/train/test_pure_aln.aln`.
- LoRA and GRPO math is tested. Compare gradients with finite differences off clip boundaries, assert frozen
  base storage is byte-identical and exercise constant rewards and clipping ties.
- References: `verify-train`; `P855`; `docs/cli-and-tooling.md:878`;
  `docs/designs/compiler/lean-provenance-audit.md:115`; `docs/designs/ml/alien-train-gpu-design.md:197,239`;
  `docs/verification-and-security.md:1162`.

#### 78. `train/diff_planner_check.lean`

**DELETE** (118 lines). Anchor: `diff_w2_full_fp8_tail` at line 109.

- Target: `ext/ml/train/train_planner.aln`.
- Existing check: `ext/ml/train/test_pure_aln.aln`.
- `calcSlab` is a second formula. Preserve all preset totals, compare individual offsets and peak for a
  generated neighboring configuration against the shipped planner and runtime manifest. Fail on any single
  changed alignment.
- References: `verify-train`; `P844,850`; `docs/designs/compiler/lean-provenance-audit.md:115`;
  `docs/verification-and-security.md:1162`; `docs/designs/ml/alien-train-gpu-design.md:239`.

#### 80. `vlm/VlmArenaProofs.lean`

**DELETE** (144 lines). Anchor: `phaseWork_disjoint_from_persist` at line 138.

- Target: `ext/ml/vlm/vlm_planner.aln`.
- Existing check: `bench/verify/vlm/check_vlm_conformance.aln`.
- Qwen and SigLIP sizes are checked. Build an independent interval trace, compare each region and peak for
  every supported mode, then reject one-byte-short arenas.
- References: `verify-vlm`; `P858`; `docs/designs/compiler/lean-provenance-audit.md:116`;
  `docs/designs/ml/alien-vlm-design.md:83`; `docs/ml/ml-vlm.md:52`; `docs/verification-and-security.md:1282`.

#### 81. `vlm/VlmGeometryProofs.lean`

**DELETE** (210 lines). Anchor: `window_patch_count_bounds` at line 56.

- Target: `ext/ml/vlm/vlm_rope_plan.aln`.
- Existing check: `bench/verify/vlm/check_vlm_conformance.aln`.
- Plan conformance does not cover the geometry proof. Compare position maps to scalar window enumeration on
  non-square grids and last partial windows. Verify inverse mapping and GEMM offsets against allocation
  sizes.
- References: `verify-vlm`; `P858`; `docs/designs/compiler/lean-provenance-audit.md:116`;
  `docs/designs/ml/alien-vlm-design.md:82`; `docs/ml/ml-vlm.md:53`; `docs/verification-and-security.md:1282`.

#### 82. `vlm/diff_planner_check.lean`

**DELETE** (138 lines). Anchor: `diff_cfg_over_batch_9` at line 107.

- Target: `ext/ml/vlm/vlm_planner.aln`.
- Existing check: `bench/verify/vlm/check_vlm_conformance.aln`.
- Preserve all current literal vectors. Generate legal and one-past-limit batches, compare live planner
  results, rejection codes and actual arena manifest values in one run. Detect a changed preset rather than
  comparing two stored totals.
- References: `verify-vlm`; `P844,850`; `docs/designs/compiler/lean-provenance-audit.md:116`;
  `docs/verification-and-security.md:1282`; `docs/designs/ml/alien-vlm-design.md:81`.


### FSM

Use exhaustive Pure `.aln` tests for the finite layout domains, not extraction. Target < 1s for both
sweeps together in a native optimized build. Time execution separately from compilation. The matcher
reads and writes foreign memory and needs a separate comparison (46).

`Audit` imports all three modules. `RollbackSpeculative` imports `Spec` and `Bitmask` at lines 9-10;
`Bitmask` imports `Spec` at line 9. In a scratch build, Lean 4.36.0 checked unchanged `RollbackSpeculative`
with definitions and types only in both dependencies. Retain just the closure needed by the qualified
comparison, not the old theorems or an import solely for `Audit`.

#### 44. `fsm/AlienFSM/Audit.lean`

**DELETE** (25 lines). Anchor: `#print axioms` at line 11.

- Target: `bench/verify/fsm/verify_lean.aln`.
- Existing check: `ext/ml/fsm/tests/test_smoke.aln`.
- This import-only audit is infrastructure, not a production target. Smoke tests exercise the matcher, not
  axioms. First add a Pure Alien completeness test rejecting a missing theorem or unauthorized private axiom.
  Transfer the entire audit to the shared runner, then remove this driver.
- References: `verify-fsm`; `docs/cli-and-tooling.md:712`; `docs/verification-and-security.md:1120`;
  `docs/designs/compiler/lean-provenance-audit.md:180`.

#### 45. `fsm/AlienFSM/Bitmask.lean`

**RETAIN-SUPPORT** (1,254 lines). Anchor: `fillBitmaskTwoTier_iff` at line 410.

- Target: `ext/ml/fsm/fsm_layout.aln:309`. `dpda-finalize-and-emit` calls `mask-words-u64` at
  `ext/ml/fsm/fsm_dpda.aln:1336`.
- Existing check: `ext/ml/fsm/tests/adv_abi.aln` supplies ABI helpers, not an exhaustive sizing check.
- Test live `mask-words-u64` for all 262,144 sizes from 1 through `MAX_VOCAB` (line 72). Require exactly
  that many cases and `(words - 1) * 64 < v <= words * 64`. Reject zero and oversize at vocabulary admission.
  Kill a missing round-up. Check the last bit, padding and canaries through `matcher-fill-bitmask`.
- Keep only `Bitmask`, `fillBitmaskTwoTier` and required definitions for `verifyNodeScratch` and
  `speculative_tree_equivalence` in 46 (lines 385-388,413). Retire shadow theorems and unused cache logic.

#### 46. `fsm/AlienFSM/RollbackSpeculative.lean`

**COUPLE-DIFF / PIN** (573 lines). Anchor: `failed_accept_zero_mutation` at line 322.

- Target: `ext/ml/fsm/fsm_matcher.aln`.
- Existing check: `ext/ml/fsm/tests/fuzz_100k.aln`.
- Pin matcher, grammar, vocabulary layout and the used definitions from 45 and 47. Compare Lean and live
  speculative verification and commit as well as accept/rollback traces. Check status,
  termination and next-token mask at each step with real FFI calls and fresh replay of the committed prefix.
  Omit a staged restore and require a mismatch after failed acceptance. `pack-step-ok` alone cannot witness
  restoration.

#### 47. `fsm/AlienFSM/Spec.lean`

**RETAIN-SUPPORT** (514 lines). Anchor: `stackEofOk_push` at line 78.

- Target: `ext/ml/fsm/fsm_layout.aln:337-344`. `step-byte-slow-nl` pushes and pops frames at
  `ext/ml/fsm/fsm_matcher.aln:317,325-326`.
- Existing check: `ext/ml/fsm/tests/test_adversarial.aln` covers matcher cases, not the encoding domain.
- Enumerate all `2^29` distinct pairs (13-bit rule, 16-bit return state). Require 536,870,912 checks of
  live `pack-frame` against `rule * 65536 + state` and of `frame-rule` and `frame-state` against the inputs.
  Kill either narrowed mask. Test bounds at admission and stack canaries at the caller.
- Keep only 46's DPDA types and semantics, including `PdaGrammar`, `Config`, `StackFrame`, `Vocab`,
  `stepByteFuel`, `stepBytes`, `stepToken` and EOF predicates (46:32,221-244,350), plus their dependencies
  used through 45. Strip shadow theorems and unrelated UTF-8 definitions.


### OS and Vault

The typed kernel checks include guards and a spec mirror. `os_spec_extract.aln` is not
production. Retain every used bridge definition, including those required by
`OsNetHardeningTypedProofs` and `OsFsFlashJournalTypedProofs`. Delete a file only after its
clients import the smaller foundation and all original live obligations still pass.

#### 59. `os/CapProofs.lean`

**DELETE** (1,027 lines). Anchor: `ref_slot_retirement_after_eviction` at line 1021.

- Target: `lib/os/ref.aln`.
- Existing check: `tests/run_os_formal_test.aln`.
- `tests/run_os_formal_test.aln:1217-1261` partially couples `AlienOSModel` through derive/revoke comparisons,
  not every table lemma. Preserve escalation rejection, `os/extract/S1RefinementProofs.lean:246` (derive
  monotonicity) and `os/extract/UnifiedRefinementProofs.lean:780` (grant attenuation). These are single steps.
  Port `derived_chain_monotonic` by induction over actual extracted successful derives, proving object and
  epoch preservation and rights inclusion at every depth. Move its clients before retiring the old statement.
  Block removal without that bridge or explicit reviewed loss of the unbounded claim. Test multi-hop revoke,
  stale remint, slot reuse and descendant checks through `ref-slot-check` against a generation ledger.
- References: `docs/designs/compiler/lean-provenance-audit.md:49,129,187`;
  `docs/os-formal.md:22,50,52,53,54,56,58,60,61,63,64,65,66,121,124,127`;
  `docs/os-formal.md:128,129,130,131,132,133,134,135,333`; `docs/verification-and-security.md:802`.

#### 60. `os/FrameProofs.lean`

**DELETE** (870 lines). Anchor: `frame_free_no_double_free` at line 283.

- Target: `lib/os/ref_ipc.aln`.
- Existing check: `tests/os/os_ref_index_diff.aln`.
- Held-frame index comparison exists. A bitmap spec is not `ipc-alloc-pages`. Randomize allocation, DMA pin,
  unmap, pressure and crash, reconstruct ownership and free counts after each step and reject writable
  executable mappings in the unified test.
- References: `docs/designs/compiler/lean-provenance-audit.md:49,130,187`;
  `docs/os-formal.md:25,101,104,105,106,108,109,291`; `docs/verification-and-security.md:802`.

#### 61. `os/IpcProofs.lean`

**DELETE** (443 lines). Anchor: `ipc_push_preserves_inv` at line 131.

- Target: `lib/os/ref_ipc.aln`.
- Existing check: `tests/os/os_ref_index_diff_core.aln`.
- Move and receive traces are adjacent, not a ring proof. Fill, overflow, drain and reuse real IPC endpoints;
  compare FIFO payloads and error codes with a bounded queue and ensure a failed enqueue changes nothing.
- References: `docs/designs/compiler/lean-provenance-audit.md:49,131,187`;
  `docs/os-formal.md:28,112,115,116,118,303`; `docs/verification-and-security.md:802`.

#### 62. `os/KernelInvariants.lean`

**DELETE** (6,341 lines). Anchor: `stagedStep_mono` at line 3116.

- Target: `lib/os/ref.aln`.
- Existing check: `tests/run_os_whole_kernel_test.aln`.
- Whole-kernel scenarios exist. A monolithic abstract invariant neither runs the reference kernel nor
  strengthens extracted access guards by itself. Generate cross-domain grants, revoke, crash, restart and
  replay; compare observable access and retained ownership against a fresh ledger.
- References: `docs/changelog/2026-12-07.md:49`; `docs/designs/compiler/lean-provenance-audit.md:49,133,187`;
  `docs/os-formal.md:34,56,61,67,69,72,75,77,78,80,81,82,86,88,89,94`;
  `docs/os-formal.md:137,139,149,151,152,154,155,158,162,166,167,168,169,170,171,175`;
  `docs/os-formal.md:176,177,179,180,181,183,192,196,200,203,207,211,214,217,221,224`;
  `docs/os-formal.md:228,232,236,240,243,247,252,258,264,268,281,301,307`;
  `docs/verification-and-security.md:802`.

#### 63. `os/MovePageProofs.lean`

**DELETE** (376 lines). Anchor: `move_page_rejects_self` at line 160.

- Target: `lib/os/ref_ipc.aln`.
- Existing check: `tests/os/os_ref_index_diff_core.aln`.
- `upt_tomb_marks_moved_and_blocks_reuse` covers a unified leaf. Test `ipc-send-move` with a full
  destination, retry and revoke. Assert failure preserves sender ownership and success makes a second move
  fail before and after receive.
- References: `docs/designs/compiler/lean-provenance-audit.md:49,132,187`;
  `docs/os-formal.md:31,92,95,97,99`; `docs/verification-and-security.md:802`.

#### 64. `os/OsFsFlashJournalSafety.lean`

**COUPLE-EXTRACT** (1,040 lines). Anchor: `EJ6_two_phase_promotion_unaffected_equiv_and_genesis_disjoint` at line 849.

- Target: `lib/os/hal_mods/hal_flash_ej.aln:728`. Exclude `ej-rev-floor-commit-update`: export and definition only.
- Production caller: `publish-match-p` at `lib/os/fs_mods/fs_flash_hal.aln:924` calls `ej/ej-map-step-ok-p`.
  `flash-publish-authority` rejects a mismatch at line 944 on the mount path (line 1076).
- Existing check: `tests/run_alienfs_hw_storage_test.aln` exercises publication. The typed geometry and fence
  proofs do not check the four map entries. The old model assumes `logMapEq`.
- Extract the pure map check alone (AVal). Bridge two four-pair maps from `ej-map-query`, start at zero and
  prove the result across all valid addresses and 32-bit erase generations. Nonpending pairs must match;
  only the pending generation must increment by one, without wrap. Its address may change. With no pending
  index all pairs must match. Skip the last comparison and require a changed nonpending entry to escape.
  Test publication rejection in Pure `.aln`. This does not prove restart closure.
- Preserve the `OsFsFlashJournalTypedProofs` bridge: FJE14 uses `PoolInv`, EJ2 and EJ3. Separate abstract
  reachability assumptions from extracted facts before pruning unrelated shadow claims.

#### 65. `os/OsNetHardeningSafety.lean`

**RETAIN-SUPPORT** (800 lines). Anchor: `NH10_h2_forbidden_headers_rejected` at line 471.

- Target: `lib/os/net_proto_mods/net_h2.aln`.
- Existing check: `tests/os/net/run_os_net_h2_doh_test.aln`.
- Retain only the minimal bridge foundation used by `OsNetHardeningTypedProofs` and
  `OsNetHardeningExtractionProofs`. No new extraction for the six string literals in `h2-forbidden-resp-hdr-p`.
  In Pure `.aln`, test all six through responses and trailers, normalized names and permitted near misses.
  Drop one denial and require failure. Preserve QUIC and SYN replay checks; prune all other shadow claims.

#### 66. `os/OsNetWlSmSafety.lean`

**COUPLE-EXTRACT** (610 lines). Anchor: `WSM16_wpan_rx_floor_blocks_replay` at line 457.

- Target: `lib/os/net_radio_mods/net_wpan.aln`.
- Production caller: `wpand-rx-process-completion` at `lib/os/net_radio_mods/net_wpand.aln:793` calls `wpan/wpan-rx-commit-floor`.
- Existing check: `tests/os/net/run_os_net_wpan_test.aln`.
- Extracted tag lengths and radio projection do not prove replay protection. AVal `wpan-rx-commit-floor`:
  split the scalar check and prove verified, durable, in-range, strictly newer commits after initialization.
  Kill equality acceptance and replay a persisted counter.

#### 67. `os/OsNetWlV4SmSafety.lean`

**COUPLE-EXTRACT** (656 lines). Anchor: `WSM4_8_caseA_switch_fences_departing_flows` at line 588.

- Target: `lib/os/net_wl_mods/net_wl_failover.aln:165`. Exclude `wl-failover-validate-tx-ticket`: only tests call it
  (`tests/os/net/run_os_net_wl_failover_test.aln:55,61,111`).
- Production caller: `apply-ctx-transition` at `lib/os/net_wl_mods/net_wl_failover.aln:237` calls `fence-flows-for-ifc`.
  `wl-failover-set-ifc-state` calls the dispatcher at line 276 from `run-scen-v4-failover`
  (`examples/alien_os/wireless_lab/wireless_lab_wasm.aln:315`).
- Existing check: `tests/os/net/run_os_net_wl_failover_test.aln` exercises a switch. The extracted lifecycle
  and active-ID checks do not prove that the production traversal fences every departing flow.
- Extract the pure list traversal (AVal). Bridge flow records and prove, for any admitted list with empty
  accumulator, that order and all fields survive except the live flag cleared on the departing interface.
  Skip the final flow and require a still-live tail witness. Test mixed interfaces and dead entries in Pure `.aln`.
- Preserve the `OsNetHardeningTypedProofs` NHT13 dependency on WSM4_8 and the `IfcLifecycle` and broker
  definitions used by `OsNetWlV4SmExtractionProofs`. Retire unrelated shadows, not live bridge obligations.

#### 68. `os/extract/ConcurrentSmpProofs.lean`

**COUPLE-DIFF / PIN** (1,815 lines). Anchor: `tlb_inv_step` at line 928.

- Target: `examples/alien_os/smp_net_x64/net_emit.aln`.
- Existing check: `tests/os/run_os_smp_net_test.aln`.
- `check-shoot` observes post-revocation faults. The `xa-sn-smp-src` probe hit unsupported `fence-rw`.
  `tlb_inv_step` is not an executable wait verdict. Prove a bounded Lean evaluator returns success exactly
  when all selected CPUs acknowledge the current epoch within budget, with exact poll count and timeout.
  Pin `net_emit.aln` and emitted leaves. Compare evaluated verdicts to actual `tlb_wait` on identical four-slot
  mailbox traces. Omit a selected CPU with stale acknowledgement: require early success versus Lean timeout.
  A later shootdown fault alone earns nothing. Otherwise delete the shadow obligation and keep the Pure `.aln`
  differential. Run real shootdown separately; no general weak-memory claim.

#### 79. `vault/OsVaultLockDag.lean`

**DELETE** (116 lines). Anchor: `kernel_never_acquires_vault_store` at line 76.

- Target: `lib/os/vault_broker.aln`.
- Existing check: `tests/os/vault/run_os_vault_broker_test.aln`.
- Stalled flush and lock-fence cases exist. The lock DAG proves its declared order, not runtime acquisition.
  Add interleaved unlock, stalled flush and fence operations; require stale lease denial before release and
  no post-fence publish. Retire `Obl_LockDag` explicitly without dropping live receipt and lease obligations.
- References: `verify-alienvault`; `R5075`; `docs/cli-and-tooling.md:899`;
  `docs/designs/compiler/lean-provenance-audit.md:49,140,187`;
  `docs/designs/os/alien-os-vault-design.md:88,318,356`; `docs/verification-and-security.md:1032`.


### OpenTelemetry and Web

The checked protobuf and HTTP decoders do not prove these callers' policies. Wave 7 and
Wave 8 pins cover selected web scenarios, not all earlier models. Require separate witnesses.

#### 69. `otel/OtelContextProofs.lean`

**DELETE** (834 lines). Anchor: `lowerHexVal_rejects_uppercase` at line 52.

- Target: `lib/otel/context.aln`.
- Existing check: `tests/otel/otel_core_test.aln`.
- Extend `test-context-traceparent` with all 256 bytes against an independent lowercase hex alphabet.
  Check exact nibble or rejection from `otel-lower-hex-val`, including uppercase, and the fast lookup path.
  Exercise malformed lengths and all-zero trace and span IDs. Require an uppercase-acceptance fault to fail.
- Covered by `tests/otel/otel_domain_test.aln` in `make test-otel` (75 faults, 74 caught). Ready to delete. [The list
  of its theorems](lean-model-theorems.md) names a test for each or says why it goes.
  - Header: every byte at each of the 55 places, all versions and flags, tails, and ids with one digit. The table-driven
    and the plain parser agree on each input, and the header comes back from the 26-byte context.
  - Context: every last byte, 25 and 27 bytes. Zero ids are refused. A local and a remote context come back as they were
    from every encoder (`ctxDecode_ctxEncode_roundtrip`). A local one that was marked remote passed before. Numbers on
    both sides of their range: flags of 256 became 0 without notice before.
  - Tracestate and baggage: every byte in a key and a value, 1 to 140 members, 512, 513, 8,192 and 8,193 bytes, and what
    is passed on when a list is too long. Keys and values on both sides of their limits, and spaces at the end.
  - Not caught, because the plain parser then gives the same answer: the fast path looking at half of the trace id only.
- References: `verify-otel`; `docs/otel.md:325`; `docs/cli-and-tooling.md:884`.

#### 70. `otel/OtelProtoProofs.lean`

**COUPLE-EXTRACT** (685 lines). Anchor: `flagsValid_rejects_remote_without_has` at line 69.

- Target: `lib/otel/proto_wire.aln`.
- Production caller: `decode-raw-loop` at `lib/otel/sdk.aln:214` calls `pw/otel-raw-v1-decode`.
- Existing check: `tests/otel/otel_core_test.aln`.
- `test-raw-v1-vectors` covers hostile spans. Split `otel-raw-v1-decode` flag and length guards (whole file
  has floats); prove reserved bits rejected, remote implies presence and exact 80-byte-header extent. Kill a
  missing length check. The successful `pb-v32-size` slice alone is not this claim.
- Bound: `bench/verify/otel/OtelRawGuardProofs.lean` over `lib/otel/raw_guard.aln`. The TLV, varint and UTF-8 theorems
  of the model remain unbound.
- Covered by `tests/otel/otel_domain_test.aln` and `otel_core_test.aln` (103 faults, 97 caught). Ready to delete. [The
  list of its theorems](lean-model-theorems.md) names a test for each or says why it goes.
  - Raw spans: every prefix is refused, every tag as in-line and dynamic record, repeated tags, both sides of the limits
    of 4, 128 and depth 8, a record behind the declared end, reserved bits and a remote mark without its presence bit.
  - Protobuf: a reader in the test finds integers around every power of two and strings of 1 to 16,400 bytes again, with
    exact lengths and shortest varints. Values of all seven kinds, also inside each other, and byte strings with every
    byte value: bytes in another order passed before.
  - Varints that the library reads: 1 to 12 bytes with every last byte, and counts of 2^63 - 1 and 2^63.
  - UTF-8 repair: all strings of one and two bytes, and three and four bytes from both sides of every boundary of RFC
    3629. A second repair changes nothing. The check reads 4, 8 or 16 bytes at a time, so a bad byte stands at every
    place of strings of up to 40 bytes. Whole words that nobody looked at passed before.
  - Nested limits: 128 and 129 attributes of an event and of a link, value trees that branch, with 256 and 257 nodes in
    all, and every field of every record compared after decoding. Changed values and a lost count passed before.
  - Not caught, because a second check has the same effect: the count of in-line attributes, the length of a
    tracestate and the number of values of a list before they are read, the depth on entry of a value (arrays check it
    before), the window of 4,096 bytes (the length is checked after), and a fifth in-line attribute (the count cannot
    say five).

#### 71. `otel/OtelRingModel.lean`

**COUPLE-DIFF / PIN** (4,862 lines). Anchor: `live_slots_distinct` at line 312.

- Target: `src/air/rt/xa_air_rt_w1_otel.aln`.
- Existing check: `tests/otel/otel_wave2_runtime_test.aln`.
- Runtime drain tests exist. Pin the compiled ring and endpoint layout. Drive one producer at a time with
  sequence-tagged spans, vary drain quotas through wrap, overflow and shutdown, and compare returned IDs,
  drop deltas and terminal status to Lean and a bounded FIFO. Shift the full boundary by one. No universal
  concurrency claim.
- Covered by `tests/otel/otel_ring_test.aln` and `otel_wave2_runtime_test.aln` in `make test-otel-runtime`, and by
  `t104_acr_rt_otel.aln` (50 faults, 47 caught). Keep until `t104` is on main.
  - Ring: seeded bursts and drains agree with a queue of exact record and byte limits, in order and byte for byte, also
    around the end of the ring, for rings of 64 to 2,048 records. All counters agree after each step.
  - Start and shutdown: records in the ring or open spans prevent a complete shutdown. A new start counts what it drops,
    and a refused one drops nothing. Outcomes, fences and unconfirmed records are checked too.
  - Capability: only the actor that claimed it can use it. No test checked this before.
  - Two threads (`t104`, every schedule of the emitted push, retire and drain code with x86-64 store buffers): a record
    that arrives while the reader goes to sleep keeps its mark, and a ring is let go only when it is empty. Each of the
    two fences is needed. The stress tests passed without them.
  - Lost records: a flush fails when a drain whose owner ended took records with it (`t104`).
  - Batches: a drain ends before 2 MiB although more records wait, with records of the largest size from several
    workers.
  - Not caught, because nothing changes: the generation check before the swap that checks it again, a second look at a
    ring that a full batch has not emptied, and a mark that the writer of a last record has set itself.
  - A thread keeps its first ring. After a start with 256 records in all, a restart with 8,192 leaves that thread at 64.

#### 72. `otel/OtelSamplerProofs.lean`

**DELETE** (506 lines). Anchor: `ratioThresholdU50_exact` at line 71.

- Target: `lib/otel/sampler.aln`.
- Existing check: `tests/otel/otel_core_test.aln`.
- Exhaustively compare `otel-ratio-threshold-u50` at all 1,000,001 ppm values from 0 through 1,000,000
  against widened integer floor of `ppm * 2^50 / 1000000` in Pure `.aln` (review run under 0.4 s, not a
  timing guarantee). Exercise `otel-sampler-eval-ratio` at threshold neighbors and both endpoints. Detect a
  changed shift. Test tail-buffer behavior separately.
- Covered by `tests/otel/otel_domain_test.aln` (39 faults, all caught). Ready to delete. [The list of its
  theorems](lean-model-theorems.md) names a test for each or says why it goes.
  - Threshold: all 1,000,001 ratios against exact division.
  - Configuration: every word from -3 to 8,300 and every combination of builder arguments, with one value too many each.
  - Decisions: all 1,620 valid words with ids at and next to the threshold, every parent situation and ten values of
    the flags. Flags from -1,024 to 1,300 for every decision.
  - Tail buffer: 100 seeded sequences against a list, with all four limits, the limits of a policy, and all eight
    combinations of what a policy keeps. Only policies that keep both errors and sampled traces were tried before.
- References: `verify-otel`; `docs/otel.md:326`; `docs/cli-and-tooling.md:884`.

#### 83. `web/AlienWebSafety.lean`

**COUPLE-EXTRACT** (2,056 lines). Anchor: `accepted_header_val_valid` at line 784.

- Target: `lib/web/types.aln`.
- Production caller: `validate-hdrs-loop` at `lib/web/types.aln:434` calls `valid-header-val-p`.
  That predicate calls `header-val-loop` at line 335 on the response path (lines 464,470).
- Existing check: `tests/web/fuzz_smuggling_test.aln`.
- Smuggling tests are adjacent. Split `header-val-loop` byte admission and length guard; prove
  `valid-header-val-p` excludes CR, LF, NUL and DEL and enforces the 8192-byte bound. Kill a broadened
  control range and test the actual response serializer. Expanded module contains floats.
- Bound: `bench/verify/web/WebHeaderGuardProofs.lean`. The HTTP/1.1 serializer does not call this predicate. It keeps
  `slice-hval-fast` in `lib/web/h1.aln`, compared only by `tests/web/pure/header_guard_boundary_test.aln`.
- Audited theorem by theorem in [the theorem list](lean-model-theorems.md): 53 covered by a probe and
  a caught fault, 37 with a reason instead, and 63 open.
  Keep it. A second TLS close, the profile verifier's 30-second JWT leeway, callerless static aliases, and many
  compound rows without premise-exact faults remain explicit in the list. New tests pin authenticated TLS closes
  after 405 and 411, chunked HTTPS, dev-reload ports, origins, pings and continuation frames, receive-cap order,
  service-worker state caching, explicit HEAD paths, DEL in a static path, and profile JWT clock, not-before,
  missing expiry and empty-secret checks.
  - HTML and URLs: `web/pure/html_perf_test.aln`, `pure_web_test.aln`. HTTP/1 framing: `web/fuzz_smuggling_test.aln`,
    `server/acr_web_test.aln`. WebSocket: `fuzz/fuzz_ws_autobahn_test.aln`. JWT: `pure/auth_test.aln`. Uploads:
    `pure/upload_test.aln`.
  - The same groups over all small cases (`pure/web_words_test.aln`, `pure/web_rules_test.aln`): escaping at every
    length and place of the word-wise loops, WebSocket masks and lengths, the claims and header fields of a JWT,
    headers and kinds of static files, and cache rules.
  - Groups that this record did not name before:
    - Routes (`routeLookup_*`): numbers, names and dot segments at every length, for GET, HEAD and other methods.
    - PKCE, CSRF tokens and the origin of a request: every byte, every bit, repeated headers, and a token that somebody
      made for no session (`web_words_test`).
    - Token bucket: seeded requests against whole numbers and a plain list, with a clock that steps back
      (`web_rules_test`).
    - Accept-Encoding: weights, a coding named twice, and tags of variants (`web_words_test`, `web_rules_test`).
    - Byte ranges: all of up to 8 bytes (`web_rules_test`). Trace context: see record 69.
    - Origin, host and frames of dev reload: `server/slice_w_dev_reload_test.aln`.
    - Duality (`dualGraph_involutive`, `builtin_protocols_dual_involutive`): `t42_acr_sessions.aln` takes the dual of
      a dual and refuses a wrong one, and `server/acr_web_test.aln` checks the protocols of `lib/web/proto.aln`.
  - Policies (`strict_dynamic_requires_nonce`): a bad nonce makes a policy without any (`web_rules_test`).
  - Header values and asset paths: every byte and both sides of 8,192 (`pure/web_domain_test.aln`). The byte
    and length rules are proved over the code in `WebHeaderGuardProofs.lean`.
  - ALNR streams: every frame in every state with small windows, and new credit (`web_domain_test`). The domain
    sweep now catches credit spent in each direction and excess grants; data after the end still needs its exact
    state. The stream keeps its number, and each
    direction has its own window: tests with equal windows did not tell them apart.
  - ALNR connections (`server/acr_web_test.aln`): after stream 5 only a higher odd one is served, whether the request
    comes alone, with the first, or with a time limit. The end names the last stream that was served.
  - Dev reload: a ninth client, and an error in place of the last image (`server/slice_w_dev_reload_test.aln`). A client
    that was killed leaves its place too (`module_copy_test.aln`, which runs the shipped hub alone).
  - Not caught, because a later check refuses the same input: `//` in a URL, an empty origin list, two WebSocket
    checks that the payload decoder or the message step repeats, SVG by name beside the `+xml` rule, two JWT checks
    before the segments are looked for, each of two checks for `crit`, dots in the path of a HEAD route, an expected
    origin of `null`, and a full bucket. A route name of one letter needs no comparison, since its first letter chose
    it. A killed TLS actor's handle is closed twice, which the runtime ignores, because a handle is not a descriptor
    number.
  - Leases (`web/server/web_life_test.aln`, `data_perf_test.aln`, `dst_chaos_test.aln`): they end with their owner and
    their time, take their readers with them, and are good at one authority only.
  - Change events (`web_life_test`, `cdc_perf_test.aln`): no event twice, a gap reported once, nothing before a resync.
  - TLS connections (`web_life_test`): closed after a normal end and a kill, limited for each acceptor, and not served
    after a stop, which with HTTP/1.1 is clean only when none was cut. No test noticed the limit or the last two before.
    HTTP/2 over TLS closes its socket after a kill, once, and not while a half of it lives. Open questions about the
    shipped code: a stop that cuts a request of HTTP/2 calls itself clean, one within 250 ms leaves the listener and the
    client open, and the socket stays open when the coordinator of HTTP/2 dies by itself. The limit is tried with the
    shipped acceptor and few connections (`module_copy_test`), so it needs no large number of descriptors.

#### 84. `web/AlienWebWave6Safety.lean`

**DELETE** (2,368 lines). Anchor: `loopback_blocked` at line 142.

- Target: `lib/web/webhook_core.aln`.
- Existing check: `tests/web/webhook_pure_test.aln`.
- Exhaust the eight combinations of the three policy booleans. Drive `webhook-ssrf-ip-allowed-p` through
  `lib/net_mods/cidr.aln` on global, private, loopback and mapped addresses, prefix boundaries and explicit denials.
  Require both test switches for loopback; drop one and detect it. Reopen only if extraction includes the
  real IP classification and normalization, not a truth table over assumed classification results.
- Gone through one by one in [the theorem list](lean-model-theorems.md): 24 covered by a probe and a caught fault, 84 reasons, and 86 open. Keep for now. A plain H1 acceptor can reach the direct-dispatch nonce slot, the dial and shutdown machines expose state shipped tests cannot see, and telemetry allows 2,312 series rather than 2,311.
  - Webhook targets: both ends of every special IPv4 range, plain and mapped, and every first group of an IPv6 address
    (`web/pure/web_domain_test.aln`), and both test switches (`web/webhook_pure_test.aln`).
  - Signatures: age, clock, repeated headers, old keys (`webhook_pure_test`) and the border of the metadata.
  - Mail and storage: every byte of a header value and of an object key, repeated headers, overwriting and the quota
    (`mvc/mvc_domain_test.aln`), addresses and numbers of recipients at their limits, parts of stored files, names of
    downloads, and text that starts with a tag. No test noticed `/` in a namespace, a stored object overwritten, or a
    full quota passed.
  - Orphans: files of an upload in progress and newer ones stay (`mvc/mvc_w6_storage_mail_acr_test.aln`). Not covered
    before.
  - Nonces of cookies: `mvc/mvc_w6_transport_acr_test.aln` and `mvc_fullstack_test.aln`. Metrics:
    `mvc_w6_telemetry_pure_test`.
  - Not caught, because nothing changes: four address classes that fall into the reserved class, which is refused too,
    the epoch check of the nonce gate, which its shards repeat, the second look for a busy upload during a sweep, four
    checks of a webhook address that the address parser makes too, and a quote in a file name, which is gone by then.
  - Shutdown listener and auxiliary outcomes stay open in the theorem list; removing either flag survives the stop program.
  - The model counts at most 2,311 metric series. The code has one family more and allows 2,312.
- References: `verify-wave6`, `verify-domains`; `docs/internals/web-internals.md:50`; `docs/cli-and-tooling.md:687`.

#### 85. `web/AlienWebWave75Safety.lean`

**DELETE** (858 lines). Anchor: `nonfinal_status_fails_closed` at line 206.

- Target: `lib/web/types.aln`.
- Existing check: `tests/web/w75_transport_rfc_test.aln`.
- Exhaust three-digit status codes plus negative, oversized and machine endpoints. Check `resp-status-final-p`
  against 200-599 and `resp-status-bodyless-p` against 1xx, 204 and 304. These tiny predicates need no Lean
  model. Omit 304 and detect it. Check HEAD, Early Hints, range responses and actual wire bytes across transports.
- Covered by `web/pure/web_rules_test.aln` and `web_domain_test.aln` (all statuses, 16 and 17 hints),
  `mvc/mvc_w75_range_head_test.aln`, `web/w75_transport_rfc_test.aln` and `web/pure/static_bundle_range_test.aln` (76
  faults, 73 caught). Ready to delete. [The list of its theorems](lean-model-theorems.md) names a test for each or
  says why it goes.
  - Not caught, because the number parser refuses the same field: the comma of a list of ranges. A last part as long
    as the file is the whole file either way. The reserved field left in the final fields of HTTP/2 is dropped by the
    next step, like every name that begins with a colon.
  - When the server itself answers HEAD with an error (a bad target, two cookies over HTTP/2, a status that is not
    final), the answer has the status and the fields of GET and no body, as RFC 9110 section 9.3.2 asks. A request
    without a readable method gets a body, and the connection ends. `web/server/head_error_test.aln` checks both.
- References: `verify-wave75`, `verify-domains`; `docs/internals/web-internals.md:52`; `docs/cli-and-tooling.md:728`.

### Web Waves 7 and 8

These two models are not in the decision list above. Nearby shipped rule tests live in `tests/web/pure` and
`tests/mvc`; that is not vector replay, and the Wave 8 record below says where its vectors still have no runner.

- **`web/AlienWebWave7Safety.lean`**. Gone through one by one in [the theorem list](lean-model-theorems.md): 78 covered by a probe and a caught fault, one covered in part, 19 reasons, and 137 open. Keep for now. Rate policies share a clock, and internal cache slots and universal domination have no shipped test that can see them. The vectors source also names a conformance runner that does not exist.
  - Conditional requests: all 1,152 combinations of method, clauses, row and table, for the answer and for the write
    plan. Cookies in 304 and 412 answers, and the policy of a route (`web/pure/web_domain_test.aln`).
  - Compression (`range_never_compressed`, `web/pure/w7_compress_pure_test.aln`): a part, a condition on a part,
    status 206, `Content-Range`, an encoded answer and other methods, each alone, and secrets behind the body.
  - Rate limits: every small state of GCRA, a clock that steps back, the places of a tenant, and keys whose parts could
    run together (`web_domain_test`), with `pure/w7_cache_ratelimit_pure_test.aln`.
  - Cache: 24,000 seeded steps against S3-FIFO on plain lists (`mvc/mvc_domain_test.aln`). No test noticed when used
    entries lost their second chance or a remembered name went to the small queue.
  - API description: a secret field that is marked visible by hand stays out of all schemas (`mvc_domain_test`).
  - Not caught, because the decoder refuses it too: an empty compressed body.
  - For a malformed If-None-Match, a write plan answers 400 before it looks at If-Match. `cond-eval` answers 412.
- **`web/AlienWebWave8Safety.lean`** is audited theorem by theorem in [the theorem list](lean-model-theorems.md): 53
  covered by a probe and a caught fault, three covered in part, 61 with a reason instead, and 177 open. Five theorems
  aren't true of the shipped code for some input: two on pushes into a finished stream, the headers of a request that
  never had a body, and the lists of tags and of wrapper tags. Keep it. Its grammar and 65,536-byte patch limit are
  stale beside the shipped grammar and 262,144-byte limit. Exact registry, browser, compound login, role, OIDC,
  sidecar digest, live client resend, Brotli ring and work-budget states survived faults, admin and sidecar
  convenience roots lack production callers, and no test replays its 44 generated vectors. New tests fix the
  channel-incarnation tamper length and pin table and select children, structural ids, issuer binding, exact sidecar
  size boundaries, admin delete order and hostile edits, all body headers, expired challenge consumption, step-up
  freshness and exact authority pins.
  - Login: assurance table, one-time codes, lockout, and what each write must find unchanged
    (`mvc/mvc_w8_auth_pure_test.aln`, `mvc_w8_auth_acr_test.aln`, `mvc_domain_test`).
  - Administration: gate, scope, If-Match, pins and status codes (`mvc/mvc_w8_admin_pure_test.aln`).
  - Client: redirects, retries and breaker (`web/pure/w8_client_pure_test.aln`), late results (`web_domain_test`).
  - Live view: attributes and addresses. Compressed streams and Brotli: `w8_compress_stream_pure_test.aln`,
    `w8_brotli_pure_test.aln`.
  - Brotli: a distance beyond the window is a dictionary word, in both decoder loops (`w8_brotli_pure_test`).
  - Live registry (`mvc/mvc_w8_live_acr_test.aln`): limits for visitors without a login, results of an older session or
    of no open call, and a logout that answers a waiting request at once.
  - Live lanes (`mvc_w8_live_acr_test`, `mvc_w8_foundations_test.aln`): credits, open fences, whole batches of at most
    64 ops, and grants that bind user, session, epoch, tenant and time and end with their record.
  - Client leases (`w8_client_pure_test`, `server/w8_client_acr_test.aln`): one lease for each worker, and bytes and
    permits given back once. Stored files (`w8_brotli_pure_test`, `w7_static_conformance_test.aln`): a compressed form
    is kept only when it decodes to the file and is smaller.
  - Not caught, because nothing changes: credentials after a redirect to
    another host (no such header is left), the first of two checks for a step down to HTTP, a subscriber that lags
    without a gap (none exists), the binding of a grant at attach (retired grants are gone; without both rules a test
    fails), and a queued call past its deadline (the worker refuses it before it connects, and the registry
    looks at the time twice).
  - Workers (`worker_waits_free_ack`, `wedged_free_retires`): `web/module_copy_test.aln` plays the gate against the
    shipped worker loop. An acknowledgement of an older call or another lease does not count, and a worker that is
    told to retire ends. The shipped code was right, but no test noticed the opposite before.
  - Events (`ev_seq_exact`, `mvc/mvc_w8_live_pure_test.aln`): only the next number runs, not one ahead of it.
  - Forwarding (`mvc_w8_live_acr_test`): the test is the bound session and compares every part of an event, a drawing
    and a grant. The stand-ins for a session in the other cases look at none of it.

## Supplemental Dispositions

The 85 records do not bound the audit. These owners must account for the following paths in the same registry,
without charging their lines to the decision totals. Apply the removal transaction below to each retirement.

### Outside the Decision List

- **Browser security owner, Wave C3:** retire `bench/verify/browser/verify_sec_theorems.lean` (9,464 lines, 777
  column-zero `theorem` or `private theorem` matches, not the structural count). First replay malformed origins,
  redirects, capability attenuation, parser bounds and cross-origin denials through the actual browser in
  `test-browser`. Plant an unauthorized cross-origin allow. Preserve the exercised extracted guard contracts.
  Replace the 760-public check and V18 symbol list in `tests/browser/verify_browser_proofs.aln:61-84,132-140`,
  the parallel audit in `run_browser_tests.aln` and the 760 public / 781 total expectations and hash manifest
  in `check_browser_extraction.aln`. Update `verify-browser`, `verify-domains`, `VERIFY_DOMAIN_FILES`,
  `check-lean-extraction.aln`, `sync_doc_checks/lean.aln`, the README's 850 public / 871 total figure and link,
  and the browser and verification guides together. Recount survivors rather than subtracting a regex count.
- **OS extraction owner, Waves B and C3:** `bench/verify/os/typed_extract/OsSpecTypedExtracted.lean` (662 lines)
  and `OsSpecTypedProofs.lean` (1,111) extract a spec, not a kernel. In B port useful obligations to actual
  kernel entries. Compare allocation, free-count, PTE rights and stale-handle behavior to an independent ledger
  in `tests/run_os_formal_test.aln`. Reject a writable mapping without permission. In C3 retire the mirror pair
  and remove `(equal base "os_spec_extract.aln")` from `rv_provenance.aln:705-708`, its discovery and invalidation
  exceptions and stale diagnostic. Test that the mirror cannot qualify as a generator. Update `os-spec-typed`
  in `check-lean-extraction.aln`, `run_verify.aln` roots, required names and imports, `OS_TYPED_EXTRACT_LEAN_FILES`,
  `run_os_typed_verify.aln`, `verify-os`, `verify-os-typed-extract` and the formal runner's native and Lean jobs.
  Keep any independently useful verifier fixture explicitly test-only, not a production extraction.
- **Mobile ML owner, Waves B and C2:** `MlMobile{Layout,Quant}TypedExtracted.lean` and
  `MlMobilePlanTypedExtracted.lean` come from `bench/verify/ml_mobile/verify_{layout,plan,quant}.aln`, with zero
  production callers. In B demonstrate actual allocator, planning and quantization callers using the extracted
  decisions, with live kills, or default to retirement in C2. No dummy calls. Test real offsets, overlap,
  scratch limits and KV and scale indices against widened arithmetic under `test-ml-mobile`; catch one-past-end
  acceptance. Update all three direct entries and generated-module lookups in `check-lean-extraction.aln`,
  `verify-ml-mobile` and the pinned recipe in `tools/scripts/check-test-hygiene.aln`. Inspect lines 1244-1255
  (audio recipe guard here) and 1261-1290 (mobile guard here). Preserve the separate three `*Proofs.lean`
  clients, pins and `check-ml-mobile-vectors.aln` only with their own Tier B-DIFF evidence; otherwise replace
  their claims and keep the production comparisons. Refresh the mobile guide and verification counts.
- **Verification benchmark owner, Wave A:** mark `bench/verify/alien_proofs.lean` and its extracted input as
  Workload 5 benchmark artifacts, not production. Preserve `run-verify-core`, the eight-report axiom check and
  result schema. Compare workload outputs to independent Pure `.aln` answers and test that benchmark declarations
  cannot enter production totals in `sync_doc_checks/lean.aln`. Keep `bench/u64/U64AluProofs.lean` as a benchmark with
  prefix freshness and arithmetic vectors in the extraction gate, also excluded. The diffusion driver follows 36.
- **Touch owner, Wave A:** require live pinned comparisons for `lib/touch/verify_touch_theorems.lean` through
  `verify-touch` and `verify-domains`. Replay layout and input events with an off-by-one hit target; retain
  only proved observables that detect the fault. Move unsupported examples to `test-touch` in Wave C1.

### Six Additional Wave A Mutation Lanes

The suite owners below register every root in `check-lean-extraction.aln`, wire the fault runs into the named
Makefile targets and `verify`, and retain clean Pure `.aln` controls. These are first witnesses, not whole-suite
credit. Track missing kills per claim and deduplicate overlap with packages 14 and 18 by obligation ID.

- **21. Embedded owner, `interlock`, `verify-interlock`:** perturb the live example's transition guard and
  require an unsafe enable trace to contradict `EmbeddedKitProofs`. Cover DSP, CRC and power roots separately.
- **22. Privacy owner, `privacy`, `verify-mvc`:** admit a guest to an owner-only object in `lib/privacy/policy.aln`.
  Compare the denial to the evaluated policy, regenerate the application certificate and preserve `test-mvc`.
- **23. Audio owner, `audio_rt/AdspHelpers`, `verify-audio-rt`:** bypass existing-note lookup in `voice_alloc.aln`.
  Regenerate the inline block. Retrigger an active note with a free slot and show the duplicate assignment
  violates `voice_alloc_unique` in `test-audio-rt`.
- **24. Networking owner, `os_net_extract`, `verify-aliennet`:** change HPACK entry overhead and compare exact
  eviction against replay in `test-aliennet`. Mutate both wireless state machines independently as well.
- **25. OS access owner, `whole_v4`, `verify-os-whole-access`:** omit a required held right in `whole_v4_access.aln`.
  Show unauthorized acceptance on a concrete subsystem request under `test-os-whole-access`.
- **26. Typed extraction owner, `typed_pilot`, `verify-typed-pilot`:** change a production rounding, FSE bound
  and DB guard separately. Require exact value or rejection witnesses for F32, Zstd and DB, retaining
  `check-typed-pilot-extraction.aln` and `check-typed-pilot-parity.aln` as independent controls. Count no pilot
  duplicate of a baseline obligation; prune unsupported model lemmas in both variants together.

## Removal Transactions

### How to Read the Change List

For every DELETE above, combine its **References** with the matching group below. Use stable Makefile
target names, not recipe line numbers. Other locations are snapshot search anchors, not instructions
to remove an entire line. `R` is `bench/verify/run_verify.aln`,
`P` is `bench/verify/rv_provenance.aln`. Other paths start at the repository root. Omitted
means no direct stem reference found there, not that the path is outside the gate. Re-run a
fixed-string search for basename, stem, import and target before each removal. Where a name
is shared, resolve its module directory first.

For every group:

1. Enumerate the old public obligations, classifications, checked fixtures, existing failures
   and all reverse dependencies. Map each live guarantee to a retained proof or stronger
   executable check. State exactly what mathematical generality disappears. Never describe
   a finite regression as retaining a universal theorem. A missing mapping blocks removal.
2. Land and run the additional `.aln` tests **first**, including a deterministic failing case
   on a production fault previously missed, then the clean implementation. Preserve old seeds,
   error paths and known kills. Record the smallest distinguishing input and a replay command.
   Enforce strict growth in detected production faults, not just more assertions. For a retired
   harness, also demonstrate an audit failure when its replacement is disconnected. Require
   device execution for device claims; no passing fallback on missing hardware.
3. Keep `make verify` and the sharded CI jobs reaching the replacement. Update the owning
   runner, `.PHONY`, suite list, import order, pin manifest, fixtures and published count
   generator together. Preserve unrelated target semantics. The deleted stems have no direct
   entries in [rv_mk_wiring.aln](../../../bench/verify/rv_mk_wiring.aln). Retain its
   `compute-verify-reachable` and `targets-credited-p` checks and strict recipe parser.
   A test command must not be credited as a Lean build. Reject empty lists, dead recipes,
   swallowed errors and omitted `verify` prerequisites in `tests/tooling/lean_provenance_test.aln`.
   Remove the matching debt keys only after the new graph and tests pass.
4. In each named live doc replace the proof link with the test or surviving proof, its scope
   and rerun command. Recompute every affected pillar and the global inventory in
   `docs/verification-and-security.md` (from 588), `README.md` and the generated summaries,
   even when the stem is absent. Keep historical changelogs and approved designs accurate
   for their revision: repair broken links using immutable historical sources or a dated
   supersession note, not rewritten history. Audit `docs/cli-and-tooling.md` lines 664-675,
   712-721, 878-899 and 2948 for command semantics. Check links after each transaction.
5. Update hardcoded `verify:` prerequisites and Lean path checks in `tools/scripts/check-test-hygiene.aln`,
   including `check-verify-prereqs`, `check-audio-rt-recipe` and `check-ml-mobile-recipe`. Replace exact recipes
   atomically, with negative tests for omitted files, conditional invocation and ignored failures. Check the
   `>= 50` verify-prerequisite floor in `.github/workflows/multi-target.yml:1122` after each change. Reconcile
   the exact expanded target set with the CI shard union. If consolidation crosses the floor, install a reviewed
   exact-set guard first, not dummy targets or an unguarded lower minimum.

### Shared Wiring by Record

- **01-19:** replace Makefile target `verify-acr` required names, presence test and parallel glob with a
  mandatory execution route to the replacement tests. As the last file goes, retire the empty glob, not the
  gate. Retire the `AcrProtocols.IO` special case only after a negative test
  rejects shadowing. Update the `CrdtSec` example without weakening instance parsing.
  Replace the 19-module claim at `docs/verification-and-security.md:705-706`, the inventory in
  `docs/acr.md`, and `README.md:227`. Keep `test-acr` and `test-acr-a64` mandatory.
- **20, 22, 30:** edit both core vector lists, strip-map inputs, jobs and result lookups
  (`R9406-9524`, `R9586-9702`), including `suite:actor_sandbox_proofs`, `suite:gc_hamt_proofs`
  and `c_proofs`. Retire only the comparison's 17-theorem check, two notation exemptions,
  timings and summary fields; version the benchmark output and retain old results as historical.
  Preserve the other `run-verify-core` routes and all ten negative fixtures. Update the
  verification guide's workload and compiler sections and `README.md:1616-1617` if the
  summary changes. Do not remove a compiled `.olean` consumer as dead documentation.
- **27-29 (done):** replace the `AdspPhase{2,3}` and `AdspWave345` entries in `verify-audio-rt`, their matching
  `Contract.txt` files and `check-lean-extraction.aln` references. Map all 27 Wave345 statements. Migrate
  presence, axiom and negative checks in `tests/audio_rt/run_audio_rt_tests.aln` (including 561-645,886-887),
  the recipe guard in `tools/scripts/check-test-hygiene.aln:1240` and the two phase entries in
  `tools/scripts/verify_hw_leaves.aln`. Keep certificates, `AdspHelpers` and `test-audio-rt`. Refresh
  audio, leaf and CLI guides.
- **35:** remove `AlienDbSafety` and `AlienDbSafetyContract.txt` references from `verify-db`, `verify-domains`,
  `VERIFY_DOMAIN_FILES` and `check-lean-extraction.aln`. Remove `run_verify.aln` dispatch, allowlists, contract
  import and all three required-name chunks plus the 356-name aggregator. Retarget safety negatives S01-S04,
  N6 and N8 in `tests/db/verify_db_neg_test.aln` to surviving contracts. Preserve the media decoy and extracted
  DB checks. Require `test-db`, and fix `sync_doc_checks/lean.aln` and the DB, CLI and verification inventories.
- **36:** replace the optional `verify-diffusion` recipe and its
  `DiffusionEvalDriver.lean` dependency with an unconditional `check-diffusion` comparison.
  Preserve host tests and any independent external ABI runner.
- **37:** replace `verify-dw` checks and remove only `DwOptProofs` from `VERIFY_DOMAIN_FILES`.
  Require `test-dw` parity under the same aggregate route. Refresh `README.md:1280,1335`.
- **38-43:** replace `verify-dw-gpu` and `bench/verify/dw_gpu/verify_lean.aln` together;
  remove generated import lists, preset comparisons and module audit names only after moving
  the live assertions to `test-ml-dw-gpu`. Retire the planner driver before its imports.
- **44-47:** freeze all 15 qualified `#print axioms` references in `bench/verify/fsm/AlienFSM/Audit.lean:11-25`
  before Wave B. Keep the exact list resolving across B through C3. Stage replacements alongside old declarations
  if necessary; migrate the audit and retire superseded names with reviewed mappings atomically in C3. Compare
  full names and axiom sets, including negative missing-name and equal-count substitution tests. Only then
  remove `AlienFSM/Audit.lean` from `FSM_LEAN_FILES` and change the final
  `AlienFSM.Audit` module of `bench/verify/fsm/verify_lean.aln` to the replacement audit. Keep `verify-fsm`
  checking 46 with the minimal definitions from 45 and 47. Require both exhaustive layout tests and
  verify the exact surviving declaration set, not a minimum count.
- **48, 50-53, 74-75:** trim both `verify-ml` loops and
  `tests/ml/core/m13_lean_ml_proofs_test.aln:24` onward. Retain 49, its live evaluation,
  the SM90a check and `--require-lean`. Add the tensor-parallel controls to the serving
  runner, including the leaf checks in `tests/ml/runtime_leaves/m18_w8d_nccl_tp_ep_fs_test.aln`.
- **54-57:** replace the four-file command in Makefile target `verify-moe`, not the underlying `test-moe`
  device and host coverage. Require both, including all unsupported-shape controls.
- **58:** remove just the MVC background proof process, wait, exit check and related log in
  `verify-mvc`. Keep privacy generation, certificate freshness and axiom checks. Add
  `test-mvc` coverage. Recompute `README.md:891`, not privacy totals by subtraction.
- **59-63:** `verify-os` calls `tests/run_os_formal_test.aln`. Edit its module list,
  allowed imports, generated audit and wave dependencies (3,30,85,385-386,437-451). Retire
  62, then 63, then 59-61. Preserve the rights pins, capability differential, escalation
  control, `AlienOSModel` and typed extraction. Update `README.md:1394-1396`.
- **64-67:** before pruning bridges, rebuild `OsFsFlashJournalTypedProofs`, `OsNetHardeningTypedProofs`
  and all three reverse importers under `bench/verify/os_net_extract/`: `OsNetHardeningExtractionProofs.lean`,
  `OsNetWlSmExtractionProofs.lean` and `OsNetWlV4SmExtractionProofs.lean`. Update imports, allowed names,
  build order, extraction manifests and required declarations in `run_verify.aln`, `verify-os-typed-extract`
  and `verify-aliennet`. Rebuild from clean outputs and repeat with one bridge deliberately missing.
- **69, 72:** narrow the parallel `verify-otel` list to 70 and 71 and require `test-otel` with both exhaustive
  controls. Preserve the runtime and compiler suites. Refresh telemetry and CLI totals.
- **76-78:** replace `verify-train` and `bench/verify/train/verify_lean.aln` including its
  generated audit and count, retaining the exact region assertions under `test-ml-train`.
- **79:** remove the DAG from `VAULT_LEAN_FILES`, R5075 and
  `bench/verify/check-lean-extraction.aln:2194`. Remove its import, open, theorem and audit
  in `OsVaultObligations.lean` (13,20,228 onward); rebuild every dependent before dropping
  the module. `tests/run_os_vault_access_test.aln:421,450,466,476,480-481` checks clean source, builds the
  module, collects names, imports it and checks exactly 184 theorems. Change all five sites together. Derive
  the new exact count and name set from retained obligations; reject a missing survivor. Run both callers,
  `test-os-vault` and `verify-alienvault`. Update `README.md:1379,1394`.
- **84-85:** replace `verify-wave6` and `verify-wave75` with mandatory `test-web` cases. Trim the two paths
  from `VERIFY_DOMAIN_FILES`, keep `verify-domains` reaching the new checks and preserve Waves 7 and 8 pins.
  Refresh web internals, CLI target descriptions and verification figures.
- **80-82:** remove the Lean loop only from `verify-vlm`. Retain `check_vlm_conformance.aln`,
  `check_vlm_ffi_drv.aln`, `run_vlm_host_gates.aln` and leaf verification. Change the
  three-way comparison description to match what actually executes.
- **43, 76-78, 80-82:** narrow `legacy-pinned-p` (P839-862) by directory on each landing.
  Remove the common `diff_planner_check.lean` special case last. Preserve unrelated pins.
  **36, 38-57, 74-78 and 80-82:** recalculate the combined GPU headline at `README.md:482`.

## Execution and Rollback

### Common Gate for Every Wave

Do not start the implementation swarm until this design passes [design review](../../design-review.md)
and lands on main. Give three independent, read-only reviewers from different model families
an identical prompt, full document, diff and exact revision. No author votes. Require 3/3
APPROVE in the same round with `0C/0H/0M` (no critical, high or medium findings). Revise,
bump the draft and repeat in full after changes. At round five resolve disagreements by
reproduction or reduce scope and escalate remaining blockers, not automatic approval. Repeat
independent adversarial code review for each implementation wave on the integrated revision.

Use a fresh topic worktree per owner from the preceding accepted revision. A coordinator
reserves paths and rejects overlapping diffs before integration. Only the integrator touches
shared Make rules, `run_verify.aln`, provenance and wiring, CI, aggregate test lists, generated
indexes and shared docs. Workers supply per-suite evidence and required edits, not competing
changes to those files. Integrate one transaction at a time and revalidate after rebasing.
Zero committed `src/` edits unless separately and explicitly approved. No new production
dependency on verification tools, no release binaries or generated logs in the repository.

Every exit requires clean controls, seeded failures for changed guarantees, complete reverse
closure, no unapproved regressions in runtime, size or complexity, and these gates:

- `make check-test-hygiene`, `make check-lean-extraction`, `make verify-provenance`, affected
  runners and full `make verify` in implementation CI. Add `make audit-proof-value` in A.
- `make check-pre-push`, `tools/scripts/sync-doc-links.aln --check` with zero drift,
  `tools/scripts/check-oss-hygiene.aln origin/main..HEAD`, `git diff --check origin/main..HEAD`
  and an independent publication scan with `STRICT_IP_HITS=0`. Check the actual outgoing range
  before merge. Reject non-ASCII additions, tables, private references and blobs.

### Cryptography Approval Before Waves A and B

In **each** wave obtain explicit cryptography domain-owner sign-off on scope and affected obligations before
modifying `bench/verify/crypto/`, `bench/verify/crypto/check-crypto-extraction.aln`,
`tests/crypto/run_verify_crypto.aln` (the 31-file `required-lean-files` inventory) or `docs/cryptography.md`.
Record approval in the public review for the exact change and renew it if scope changes. Without approval
block the lane, including shared integration edits. Require owner confirmation of the final inventory, live
clients, known-answer, interoperability and constant-time checks in addition to independent review.

### Wave A: Stop New Debt and Close Root Gaps

**Step 0: restore a green provenance baseline first.** `make verify-provenance` is red, not an existing
safety net. It stops at the first failing command. Run its three commands separately to reproduce the rest:

```bash
./build/alien-run --lib-dir lib bench/verify/check-lean-pins.aln --all --require-lean
./build/alien-run --lib-dir lib bench/verify/run_verify.aln --provenance-audit
./build/alien-run --lib-dir lib tests/tooling/lean_provenance_test.aln
```

- `rv_mk_wiring.aln` rejects 6/9 `.pins` files for lack of recognized unconditional harness invocation:
  `DbMobileProofs`, `PureAlnGpuSm90aProofs`, `MlMobile{Layout,Plan,Quant}Proofs` and `AlienOSModel`.
  The audit reports the same six invalid tags. The gate owner must reconcile the parser with actual expanded
  recipes and fix any missing direct invocation. Test the four harnesses under `verify` with positive controls
  and negatives for unreachable targets, shadowed recipes, `--self-test` without live comparison and swallowed
  exits. No blanket whitelist. Require nine valid manifests and zero invalid tags.
- The review baseline exceeded both ceilings: `128 > 127` untagged and `86 > 83` unpinned. Rechecking this
  inventory gives 127 untagged (at ceiling), 85 unpinned (still over 83), 255 proof files and six invalid tags.
  `lean_provenance_test.aln` still reports four failures: all pins, live audit, structural invariants and
  ceilings. Resolve excess by proving bindings or reviewed retirement, never raising limits or relabeling
  debt. Fix the stale eight-pin expectation at line 131. Replace the `>= 200` proof-file floor at line 238
  and count-only floors with exact tree reconciliation and obligation-preservation checks before deletions.
  Keep the partition identities, zero invalid tags, downward ceilings and exact fixture checks.
- `rv_provenance.aln:2477` accepts a valid `design-spec` and `lean_provenance_test.aln:509-514` expects
  a newly added one to pass. Retain parsing for the exact legacy inventory only. Change the policy and both
  self-tests together: reject new files and appended claims; unchanged grandfathered debt passes.
- `--provenance-ratchet` is not wired into Makefile, CI or `check_pre_push.aln`. Add the trusted
  `run_verify.aln --provenance-ratchet <base> --head <candidate>` comparison to all three and test the
  independent [publication gate](#fail-closed-before-publication). The changed-file check alone is insufficient.
- `run_verify.aln:5233` permits `maxHeartbeats` and `maxRecDepth`; its self-test at 7827 requires acceptance.
  Update gate and self-test together. The 36 files / 92 uses grandfathered at review fell to 34 files / 84 uses
  at `08246ba9`. Freeze only surviving uses by exact repository path, per-option count, scope and value against
  the trusted base. Allow zero new uses, no increases, transfers, replacement sites or reuse
  after removal. Parse local `in` forms and generated blocks too. Test a new path, extra use, same-count swap,
  increased value and restoration after a decrease. Ratchet each path down on every reduction.

Before proceeding require green pins, audit, ratchet, fixtures and `make verify-provenance`. Bootstrap the
new auditor under protected review, then require trusted matching evidence for every `main` publication.
Run separate lanes for graph/auditor, mutation runner, crypto 1-11 (after domain-owner approval), data 12-13,
system 14-16, media/UI/game 17-20 and the six supplemental lanes 21-26. The gate owner integrates controls.
Freeze new unsupported claims and suppress unsupported totals immediately. Exit when path and declaration
baselines reconcile, all negative fixtures fail as intended, all 26 packages expand to reviewed root sets,
both accessor regressions fire and every promoted claim has evidence. A survivor blocks promotion and wave exit.

### Wave B: Couple Only the Missing Guarantees

Parallel owners: compiler/runtime (21,23-26), crypto (31-34, after renewed domain-owner sign-off),
FSM (46 with support 45,47), GPU bridge (49), OS (64,66-68 with support 65), telemetry (70-71), web and
playground (73,83), plus the supplemental OS and mobile owners. Recheck the named production calls and
review a failing example before factoring any helper.
Require matching clean traces and an observed fault on the proved field for Tier B-DIFF. Require full bridges
and per-claim refutations for Tier A. Reject dead helpers, copied slices and proof-only production APIs.

**Exit by declaration, not by file.** Require evidence for all ten extraction and nine differential candidates
or reviewed transfer to replacement tests and deletion. No silent downgrade. Require live clients and Pure `.aln`
replacements for all three support files (45,47,65). Prune unsupported shadow lemmas in every retained file.
Trace proof terms in both directions, move only live dependencies and rerun all clients.
With crypto-owner sign-off, split mixed claims in
`Ed25519Proofs.lean`, `Field25519Proofs.lean`, `MlKemProofs.lean`, `Poly1305Proofs.lean` and
`ChaChaGhashAesProofs.lean`. Apply the same pruning to `InterlockFsm.lean`. Require zero unassigned remnants.
For the 15 frozen FSM audit names, retain only a time-bounded compatibility set until C3 if needed: inventory
and review their exact replacements now, exclude pending retirements from totals and block C3 on any mismatch.
The DB owner must map every `AlienDbSafety` reverse reference and stage its cleanup for the C1 transaction;
no surviving foundation may depend on it. Verify the smaller support closure and replacement fault tests.

### Wave C: Replace Before Removing

- C1: actor runtime (01-19), core (20,22,30), audio (27-29), DB (35, including reverse-reference cleanup),
  DW (37), MVC (58), telemetry (69,72), web (84-85) and supplemental touch cases.
- C2: diffusion (36), DW GPU (38-43), ML and serving (48,50-53,74-75), MoE (54-57), training (76-78),
  VLM (80-82) and supplemental mobile ML. Serialize shared planner exceptions at integration.
- C3: FSM audit (44), OS kernel (59-63), vault (79), supplemental OS mirror and browser, after new clients land.

Within each lane land test, replay and deletion in that order. Exit each batch with more
production faults caught than before, no lost live witness, no dangling imports or stale
claims and strictly fewer unsupported keys. Close the wave only after all 63 inventory removals,
supplemental retirements and any approved additions pass. Removing a file without running its tests is a failed wave.

### Wave D: Recount and Publish

From a clean checkout rerun the whole-tree auditor, kernel, mutation and target matrix.
Require zero Debt, no orphan models, no Tier A-QUARANTINED backlog, no legacy coupling
exceptions and complete accounting of Support. Compare the result to the first
manifest by key, including changes beyond this inventory. Independently recompute public
counts and reconcile the README and verification guide. Record timing and peak memory of
cold and incremental checks and distinguish measured limits from untested environments.

Publish `docs/reports/lean-proof-coupling-report.md` on GitHub and index it in
[the report catalog](../../reports/README.md). Verified against `check_pre_push.aln:968-972`: this is a
permitted flat kebab-case report path. Include exact base and tested revisions,
per-file outcomes, before/after claim counts, evidence hashes and commands, survivor and
invalid counts, added test cases and their failures, residual assumptions, review results
and links to landed changes. Report honest decreases. Until then this document is a plan,
not a result.

### Stop and Restore

On any broken consumer, different failure cause, missing device, stale evidence or lost
regression, stop the affected lane and withhold its headline. Revert the smallest dependent
transaction in reverse order, restore the prior working test path and retain new independent
tests. A restored model is quarantined debt, never a fresh exemption: a rollback must use a
reviewed exact prior snapshot and cannot bypass the ratchet. If restoring would introduce
new debt, hold the merge or fix forward with the claim removed. Re-run the complete affected
closure and renew review before resuming. Do not relax a pin, theorem statement or check to
make the dashboard green.
