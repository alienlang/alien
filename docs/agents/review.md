# Adversarial Review, Pre-Push Hooks, Maturity & PR Triage Playbook

Read [`AGENTS.md`](../../AGENTS.md) for universal invariants, then follow this playbook when running code reviews, design reviews, pre-push hook checks, workstream maturity certification, or GitHub PR/Issue triage.

## 1. Mandatory Tiered Cross-Family Adversarial Review Protocol

- **Zero Unreviewed Pushes:** NEVER push unreviewed changes to `main`. Self-review never satisfies any review gate.
- **Four reviewer families, tracked privately:** independent adversarial reviewers fill the panel seats, and private review tracking records each seat's family and verdict.
  - Two models from one family never fill two seats. Public commits name no models or providers and carry no review trailers, so the public gate can't verify who sat in a seat and doesn't claim to. Seat provenance is the private process's job.
- **Tiered `3 / 2 / 1` Path Classification (Maximum Tier Across Touched Paths, Fail-Closed Default Tier 2):**
  - **Tier 3 (`>= 3` distinct designated panel families, unanimous `0C/0H/0M`):** ALL changes touching `src/`, crypto/TLS/QUIC/Noise/sealing/keychain/auth/security/sandbox/ACR modules (including auth/security `lib/web/` such as `auth.aln`/`oidc.aln`/`mw.aln`/`webhook*.aln`, `lib/secret_mods/webauth*`, and `lib/browser/cors|csp`), `tests/crypto*`, `tests/security*`, `tests/ci/`, `ext/*crypt*`, `ext/*security*`, the Tier 1 burn-down list, `.githooks/`, `.github/`, `tools/ci/`, `Makefile`/`GNUmakefile`, release/packaging/deployer scripts (`install.sh`, `install.ps1`, `packaging/`, `tools/scripts/release/`, `tools/scripts/deploy_oss_playground.aln`), Perf-Guard budgets/ledger/Debt-Bank/GPU/ML guards (`bench/perf_guard/`, `bench/history/perf_guard*`, `tools/scripts/history/bench_history*`, `tools/scripts/check-pure-aln-gpu.aln`, `tools/scripts/ml_guard/`, `tools/scripts/check_pre_push.aln`, `tools/scripts/perf_guard*`, `sync-doc-links.aln`), every file under `bench/verify/` except non-crypto `*.lean` and `*.md` (plus all crypto/TLS/QUIC/keystore/JWT `*.lean` proofs and any `100755` `bench/verify/` file), external GitHub PRs (`--require-3-llm`) and wave consolidations.
  - **Tier 2 (`>= 2` distinct reviewer families):** standard `lib/` (including non-auth `lib/web/` such as `html.aln`, `cache_core.aln`, `http_cond.aln`), `ext/` and `tests/` files that the Tier 1 burn-down list does not name, `tools/`, `examples/`, non-crypto `*.lean` proofs, non-exempt `bench/` (including non-exempt `bench/` SVGs) and any unclassified path. Add a third independent family seat if the two seats disagree or either raises a CRITICAL or HIGH finding.
  - **Tier 1 (`>= 1` distinct reviewer family):** `docs/`, non-benchmark Markdown guides/SVGs, the exact files on the Tier 1 burn-down list and verified same-tier/same-area/same-extension byte-identical non-Tier-3 mechanical moves (refused whenever the pushed range modifies content at any path existing in `--base`).
  - **Tier 1 burn-down list:** [`tools/scripts/pre_push/tier1_burndown_allowlist.txt`](../../tools/scripts/pre_push/tier1_burndown_allowlist.txt) names every C-family shim, compute kernel, Alien replacement and parity test that one review can land, one exact path per line.
    - Only the exact path counts. No directory, extension or name rule applies, so other than `docs/` and non-benchmark `.md`/`.svg` documents (which are Tier 1 by their own rule), an unlisted file next to a listed one, a new file or a listed file with another mode than `100644` keeps Tier 2 or 3.
    - A shim that checks its own arguments, keeps its own handle or allocates only its own state may be listed.
    - The gate reads the list from `--trusted-ref`, never from the change it checks, so a push cannot list its own files. A missing or invalid list lists nothing.
    - The list itself is Tier 3 and cannot be deleted. To start a burn-down wave, first land one Tier 3 commit that adds its paths, including the planned `*_leaf_s.aln` names.
    - The gate refuses a list with a duplicate, a line out of byte order, a space, a wildcard, a backslash, `..`, a leading or trailing `/`, a control or non-ASCII byte, a path that needs Tier 3 (in any letter case) or a path outside `ext/` and `tests/`.
    - Keep virtual machines, garbage collectors, allocators, file and network access, model package checks, key and digest code, preloaded libraries, generators, build files and tests whose main purpose is to guard the ABI, bounds, sanitizers or the compiler off the list. A parity test that also checks the limits of its leaf may be listed.
  - **Tier 3 paths outside `lib/` and `src/` (any letter case):** `tests/crypto*`, `tests/security*`, `tests/ci/` and every `ext/` path that contains `crypt` or `security`.
- **Delta-Only Re-Reviews (Round 2+):** After fixing findings from Round 1, re-run ONLY the reviewer seat(s) that returned `REQUEST_CHANGES`, unless the fix touched new files outside the prior review scope.
- **Merge Reviews Over Combined Tree:** Whenever merging topic branch(es) into `main`, run independent read-only adversarial review over the FULL merged diff (auditing cross-branch interactions, adapted conventions, soundness, security and regressions across the combined tree, not just conflict hunks) before pushing.

## 2. Six-Point Mandatory Code-Review Enforcement Checklist

Every reviewer MUST actively audit and reject (`REQUEST_CHANGES` as HIGH or MEDIUM) any diff violating ANY of these 6 invariants:

1. **Universal `.aln`-Everywhere Dogfooding:** Reject new or growing avoidable `.cu`/`.cuh`, checked-in PTX `.h` dumps, or convertible C/C++/Python/JS/shell files outside the 4 narrow exemptions in [`AGENTS.md`](../../AGENTS.md). Before accepting any `.c`/`.h` shim, verify freestanding zero-GC Typed Alien-S ([`docs/alien-s.md`](../alien-s.md)) cannot express it cleanly.
2. **General-Purpose Compiler Optimizations:** Reject workload-specific hacks or avoidable domain-only asm leaves in `src/` when a general-purpose IR/AIR/RA/BCE/LICM/SIMD/bit-op pass solves the class of workloads.
3. **Cross-Target Backend Parity (`x86-64` / `AArch64 NEON` / `Wasm32 SIMD128`):** Reject general-purpose AIR intrinsics or backend lowerings added to only one architecture without mirroring native lowering across all three targets (or an explicit tracked immediate parity wave).
4. **Perf-vs-Size, Compile-Time Pareto ROI & Tradeoff Framework ([`docs/tradeoff-framework.md`](../tradeoff-framework.md)):**
   - Require clear `-O2` speed-vs-size Pareto ROI vs `-Os` whenever `-O2` size grows, and reject uncompensated compile-time regressions or sloppy compiler code (`O(N^2)` walks, redundant CFG/HAMT rebuilds, ungated prescans).
   - Verify non-Pareto commits clear Layers 1-5 (`bench/perf_guard/tradeoff.json`, `make score-tradeoff`) with valid `Tradeoff:` / `Perf-Exempt:` / `Perf-Policy-Change:` / `Perf-Budget-Reconcile:` / `Maintainer-Approval:` trailers checked by `check_pre_push.aln`.
   - Enforce strict downward-only (`+0`) budgets on `-Os`, mobile `*_a64`, Wasm32 `*_wasm32`, `hello_*`,
     `-Os` `app_media_full_x64`, `-O0`/`-O1` compile guards, `size.ext_ml*`, `size.tools_non_aln.loc`,
     `size.tests_non_aln.loc`, and `size.examples_non_aln.loc` (with `-O2` emitted sizes
     `deltablue_*`/`symbolic_lisp_*`/`app_*_x64` excluding `-Os` `app_media_full_x64`,
     `size.rt_templates.bytes`, and `-O2` compile/runtime rows ineligible for compiler-size re-baselining
     and strictly zero-budget-raise outside a reviewed Layer 3 Tradeoff gate).
   - Allow compiler code-size re-baselining ONLY in a **standalone re-baselining commit** raising only the
     eight compiler self-size / pure-`.aln` tools metrics (`size.src.loc`,
     `size.compiler.{text,bytes,rodata,data,bss,dirty_pages}`, and pure-`.aln` `size.tools.loc`, with
     `size.tools_non_aln.loc` and all emitted user-program sizes and `dirty_pages` strictly excluded, and
     `size.tools_non_aln.loc` frozen at `abs_limit_bytes = 0`; live policy for
     `budgets.json`) via a 3-LLM-reviewed `Perf-Budget-Raise: <m> <old>-><new> compiler-size-policy:`
     trailer (enforced by both `--score-tradeoff` and `check_pre_push.aln`) when measured against each metric's pre-growth baseline (last
     re-baseline commit, or matched per-commit before/after deltas of the commits being re-baselined since
     then when unrelated commits intervened): (1) zero `-O0`/`-O1` and `<= +0.10%` `-O2` compile regression
     introduced by those commits (pre-existing unrelated Gate 2 compile `FAIL`s stay untouched as visible
     `FAIL`s on their own budgets when their budgets are unchanged, Gate 1 passes, and they did not regress
     vs the matched baseline), (2) zero runtime regression (`runtime.*.insns` or `#1` surrenders), and (3)
     `src/*.aln` and `tools/**/*.aln <= 3,000` LOC, functions `<= 150` LOC, and `Stage-2 == Stage-3`
     verified.
5. **Algorithmic Complexity (Big-O), OSS Hygiene & Verification Gates:** Reject ANY avoidable asymptotic Big-O inefficiency across the full spectrum:
   - `O(n^2+) -> O(n)`: nested scans, quadratic `strbuf`/struct COW or repeated `list-append`/`str-concat` loops, linear membership scans inside loops, repeated collection rebuilds.
   - `O(n log n) -> O(n)`: unnecessary full sorts where single-pass scans, linear selection/top-k, or counting/radix passes apply.
   - `O(n) -> O(log n)`: linear scans over sorted/ordered data where binary search or indexed trees apply.
   - `O(n) -> O(1)`: amortized hash/LUT/direct-index lookups, ring-buffer/deque queues instead of `O(n)` shift/slice, cached length/tail/extremum/prefix-sum metadata, closed-form math, or `O(1)` `(len m)` instead of `(len (map-keys m))`/`list-nth`/`list-last`.
   - Accept a worse Big-O class ONLY with an explicit, justified comment proving `n` is strictly bounded to a tiny constant (for example `n <= 16`) where the simpler code is demonstrably faster or smaller.
   - Also reject any non-OSS internal path/identifier/acronym (`STRICT_IP_HITS=0`), committed binary blob (`*.a`/`*.o`/`*.so`/`*.dylib`), prose em/en dash (`U+2014`/`U+2013`), Markdown/HTML table, `alien-fmt --check` / `sync-doc-links --check` / `check-test-hygiene` / `make check-pre-push` failure, or direct `README.md` edit bypassing the documentation-maintainer workflow.
6. **Soundness, ABI, GC & Formal Proofs:** Actively probe register clobbers, ABI/stack alignment, REX/ModRM/VEX
   and AArch64 encodings/immediates, tagged `ldur`/`stur` offsets and `x16`/`x17` veneers, CPUID/OSXSAVE gating,
   GC rooting (AIR rules R1-R4, P1), write barriers, FBIP linear ownership, bounds/overflow/BigInt edge cases,
   `-O1 == -O2` parity, fd/memory leaks and Lean 4 semantic gaps (`sorry`/`sorryAx`, false-pass `--verify`).
   Apply the [proof authoring rules](proof-authoring.md) at design and code review. Return `REQUEST_CHANGES`
   for uncoupled shadow models or finite-domain proofs that add nothing over exhaustive Pure `.aln` tests.
   Reject text that counts `design-model-only` or `proof-of-unshipped` theorems as proofs about shipped code: they
   do not catch regressions in it.
   Check each obligation against the base, its production binding and its own falsifying witness. Reject silent
   retirements, weaker guarantees and proof-script failures presented as semantic kills.

## 3. Resolution Gate & 5-Round Empirical Short-Circuit Rule

- **Resolution Gate:** Fix every valid CRITICAL/HIGH/MEDIUM finding, add a regression test, and re-verify (`make test` + fixed point + `make check-pre-push` + Lean 4 where applicable) **before committing and pushing**. When the lead reviewer drives the workstream, it decides review outcomes (validity, disposition, approval/escalation) directly without asking the maintainer.
- **5-Round Empirical Short-Circuit Rule:** Cap multi-round design reviews, adversarial code audits, and
  agent deliberations at **5 rounds** whenever remaining open issue(s) can be resolved empirically
  (executable repro, unit/differential test, benchmark, PMU/disassembly counter check, hardware/RTL run,
  throwaway spike, or simplifying away speculative non-core harness complexity). Once the core deliverable
  is empirically verified, do NOT loop past round 5 chasing speculative edge cases in secondary scripts or
  harnesses; after round 5's reports arrive, run the concrete test or measurement and record the result:
  refuted findings close with the evidence, confirmed findings are fixed and regression-tested per the
  Resolution Gate, and speculative non-core harness complexity may be simplified away. This stops redundant
  review loops without waiving verified correctness or `0C/0H/0M` on core code (`src/`, `ext/`, security,
  crypto, or proofs). When the lead reviewer drives the workstream, it decides the wrap-up outcome directly
  without asking the maintainer; otherwise the recorded empirical result closes the disputed findings
  (escalating only remaining approvals or genuinely non-empirical architecture, policy, or safety tradeoffs
  concisely to the maintainer). A review already past round 5 applies the short-circuit after its next
  round.

## 4. Design Review Gate

- **Design Doc First ([`docs/design-review.md`](../design-review.md)):** Every new subsystem or redesign
  lands a 3-way adversarially reviewed `docs/ALIEN-*-DESIGN.md` on `main` before implementation starts (read
  `docs/design-review.md` only for design work; design reviews are distinct from implementation code
  reviews). Unanimous approval is required on core semantics, safety/proof plan, public contracts, and
  benchmark claims (or a decision after escalation); integration details close with stated invariants and
  named wave tests, remaining non-core MEDIUM items move into the wave plan, empirically resolvable disputes
  short-circuit after 5 rounds, and any review unclosed after 15 rounds escalates. When the lead
  reviewer drives the workstream, that reviewer decides the review/escalation outcome directly without
  asking the maintainer and records the decision in the doc; otherwise escalate a concise tradeoff to
  the maintainer.

## 5. Public Commit Hygiene & Mechanical Git Hooks

- **No public review trailers.** Public commits must not include `Reviewed-By:`, `Author-Families:`, or
  `Provider-Block-Fallback:` trailers, and the pre-push gate rejects those keys fail-closed wherever they
  appear in a message, in any spacing or case. Don't name review models or providers in public commits either.
  - All 3/2/1 verdicts, seat records, and provider-block fallbacks live strictly in private review
    tracking. Tier 3 needs 3 distinct designated panel families, Tier 2 needs 2 distinct families, and
    Tier 1 needs 1, each with a clean `(0C/0H/0M)` or `(0C/0H/0M/<N>L)` verdict.
  - The public gate checks only what a public commit shows it: zero forbidden review keys, plus the
    hygiene, budget, policy, and subject bindings below. Because the record stays private, the gate can't
    prove that a review happened or which family filled a seat. The private process enforces that part.
- **Bot co-author.** The root gate requires this exact line once in the last paragraph of every checked
  commit whose author address is `12111+yariv@users.noreply.github.com` (compared without case):
  `Co-authored-by: alienlang-bot[bot] <373006809+alienlang-bot[bot]@users.noreply.github.com>`.
  - Checked commits are the ones a run introduces and the trusted ref doesn't already have, merges
    included. When the head has already landed on the trusted ref, the gate instead checks the whole
    base-to-head range, because excluding the trusted ref would leave it nothing to check.
  - The address alone decides, because no trailer marks an agent commit anymore. That covers the
    maintainer's own commits from that address too, while outside contributors don't need the line.
  - The one mode exemption is `--skip-review-trailer`, which topic pushes and pull request CI use. The
    gate refuses to combine it with `--require-3-llm`, and `--staged` never sees a commit message at all.
  - The gate also checks that a co-author naming the bot's login or user id uses the exact canonical
    identity, and that trailer paragraphs aren't cut off from the footer.
- **Tier 3 provider blocks.** Record the unavailable families only in private review tracking, never in
  the commit.
  - Keep at least two distinct designated panel families with clean `0C/0H/0M` verdicts (an optional low
    count is allowed). Reviewer and blocked families must be disjoint and must total at least three.
  - Without a provider block, Tier 3 requires at least three distinct designated reviewer families.
    Count actual private reviews for separate Perf-Guard rules that explicitly require three reviewers.
- **Install & Run Mechanical Hooks (`make install-hooks`, `make check-pre-push`):** `make install-hooks` installs immutable hook copies, the full 4-binary toolchain (`alien-compiler`/`alien`/`alien-run`/`alien-fmt`), and a trusted `lib/`+`tools/scripts/` snapshot outside the working tree under the absolute path `$(cd "$(git rev-parse --git-common-dir)" && pwd)/alien-trusted-hooks.d/v-*`, smoke-tests under `PATH=/usr/bin:/bin`, and sets `--worktree`-aware `core.hooksPath` there.
  - `.githooks/pre-commit` (`--staged`): immediately blocks convertible non-`.aln` net LOC and net byte
    growth per tree/subtree bucket (`ext/<subdir>/`, `examples/<app>/`, `tests/<suite>/`, `lib/`, `tools/`,
    `src/`, non-exempt `bench/`), brand-new frozen non-`.aln` files (allowing only exact 1:1 same-bucket
    `git mv` by OID or cumulative `<= 60` LOC & `<= 4096` B `.c`/`.h` C-ABI stubs inside strictly shrinking
    `tests/` buckets), `160000` gitlinks (with `--ignore-submodules=none`), symlinks under code trees,
    non-`alien-run` `#!` shebang scripts on any regular blob (`100644`/`100755`), newly tracked
    `/node_modules/` or `/build/` paths, binary blobs, OSS leaks, Unicode dashes (`U+2013`/`U+2014`),
    Markdown/HTML tables, `alien-fmt` drift, LOC caps, unapproved `budgets.json` raises, and direct
    `README.md` edits/deletions at `git commit` time.
  - `.githooks/pre-push` (`--require-ff`): enforces fast-forward pushes, outgoing history IP/blob checks, base-pinned detached-worktree doc/budget checks, and rejection of public review, author-family, and provider trailer keys on every introduced commit. (`make check-pre-push` runs the self-test plus `PRE_PUSH_BASE..HEAD` validation locally; `.githooks/pre-push` adds `--require-ff` on push.)
- **At most 50 files per directory:** both hooks run [`check-dir-density.aln`](../../tools/scripts/pre_push/check-dir-density.aln).
  A change fails when it leaves a directory over the larger of 50 and its count of direct tracked files on the comparison commit.
  - The comparison commit is the remote's current commit for a push to `main`, and the merge base with `main` for a topic push or a commit.
    In pull request CI the merged result is compared with the base branch.
  - Growth only warns in the exact directories listed in [`dir_density.aln`](../../tools/scripts/pre_push/dir_density.aln), while they are over
    50. Folders below them are not covered. That list can only get shorter.
  - A commit fails only for directories that end with more files than its parent has. A merge fails when that holds for any of its parents.
    Other growth on the branch warns, and the push may fail. A shallow clone that lacks the comparison commit fails too: run `git fetch --unshallow`.
  - To undo a split, push one commit alone to `main`, with one parent, Tier 3 review and `Dir-Density-Revert: <full id of the split commit>`.
    - Each directory may then grow back to its count just before the split, but not further. Put files added since then in a topic folder.
    - Nothing checks which files come back. Reviewers must confirm that the commit only undoes the split.
    - For `git commit`, set `ALIEN_DIR_DENSITY_REVERT` to the same id if Git is not already in a revert.
- **OS flash D2 pins:** both hooks run [`check-os-d2.aln`](../../tools/scripts/pre_push/check-os-d2.aln) from the trusted ref.
  A change that touches a file the D2 manifest pins, the manifest itself, its runner or either design document has to keep every
  pinned row, the normative design hash and the runner's outer pin in agreement. The rows and counts must be exactly those that the
  runner's entry modules, their imports and its extra files give. The check reads the index or the head tree, never the working tree,
  and `--pr` reads the merged result. Regenerate with the runner's `--write-manifest`, copy the printed hash into the outer pin, and
  run the runner with `--require-flash`.
  - The runner's two lists and the outer pin must stay plain literals. Entry modules must resolve to themselves, the topic folder
    marker and folders must be ones the live resolver accepts, and the runner may hold only aliased imports, definitions and structs
    at the top level. To change any of those forms, land an updated `check-os-d2.aln` first.
- **Doc links:** both hooks run [`check-doc-links.aln`](../../tools/scripts/pre_push/check-doc-links.aln) and `sync-doc-links.aln` from the
  trusted ref on every change, because documentation may link to any file. They read the index or the pushed commit byte for byte, never the
  working tree, and `--pr` reads the merged result.
  - A change fails for every link problem that its base does not have, and for every problem that names a file it touches. Older problems
    elsewhere only warn. A change that touches documentation fails for any problem.
  - Repair shifted `#L` anchors with `build/alien-run --lib-dir lib tools/scripts/sync-doc-links.aln` (no flags) and commit the docs together
    with the code.
- **Test hygiene and benchmark charts:** the pre-push hook also runs `check-test-hygiene.aln` and `update-bench-docs.aln --check` on the pushed tree. A finding that the base does not have fails the
  push, also a second one like an old one. Older findings only warn. A check that ends without its complete report fails.
  - Only stale charts and tables make a complete report of the chart check. A broken generator, or data that it cannot read, fails every push
    until main is repaired. The check stops at its first stale part, so an old stale chart can hide a new one behind it, and an old one
    that comes to light when the one before it is repaired counts as new.
  - The copy of the trusted ref judges. When a push changes a file or folder of the check itself, or a named chart generator, the pushed copy
    does, in an empty environment. Files match exactly, in a topic folder or not, so a name that merely begins like one of them doesn't count,
    and wiring in a new generator means naming it in the check. A push that changes only a module of `lib/` that draws charts is judged with
    the module of the trusted ref, so only CI sees what it changes. A tree that holds a file which would shadow an import of the hygiene check
    from `tools/scripts/` fails, because imports resolve from the entry folder before any library root.
  - With `--pr` nothing of the branch is compiled or run, so the trusted copy judges in any case. A pull request that changes the check
    together with what it pins can fail for that, and has to land as a push.
- **What the hooks are for:** they catch mistakes in the public tree and message. They can't catch an unreviewed push, because the review record stays private, so that check belongs to the private process. They are not a defense against someone who controls their own machine, since
  `--no-verify` does the same.
- **Moving an unformatted file:** a `.aln` file that is byte-identical to one deleted in the same change skips the format check
  ([`pure-moves.aln`](../../tools/scripts/pre_push/pure-moves.aln)). One deleted file covers one added file. Any edit needs a formatted file.
- **3-LLM Enforcement, Narrow Exemption & CI Template:** External PRs and wave consolidations pass
  `--require-3-llm` to [`tools/scripts/check_pre_push.aln`](../../tools/scripts/check_pre_push.aln).
  The flag raises the public tier classification to Tier 3, which tightens the public checks that depend
  on the tier. It doesn't prove that any review happened, because the verdicts stay private. External
  PRs still require three actual reviews under the policy in section 7, and the private process records
  them.
  Regular `100644` text-only generated benchmark refreshes under `bench/` matching the explicit positive
  allowlist (`README.md`, `*.svg`, `results.json`, `*_results.json`, `*_summary.json`, `*_report.json`,
  `*_measurements.json`, `*_timings*.json` outside `bench/perf_guard/` and `bench/verify/`, excluding specs
  like `bench/SPEC.md`, oracle/pin/fixture/config JSONs, and SHA-256-audited `bench/ml/results_*.json`
  parity scorecards) stay Tier 0 and need no private panel, while still running all hygiene, IP, blob, symlink, and doc checks.
  [`tools/ci/pre-push-gate.yml`](../../tools/ci/pre-push-gate.yml) provides the ready-to-copy
  base-controlled `pull_request_target` GitHub Actions template pending maintainer activation under
  `.github/workflows/`. Never pass `--no-verify` unless explicitly authorized by the project owner.

## 6. Workstream Maturity & Certification Gate (All 4 Required)

Before declaring any workstream, subsystem, or pillar mature, ALL 4 gates must pass on the final landed commit without exception:

1. **`100% #1` Benchmark Win-Rate (or Proven Ceiling):** Every owned metric ranks `#1` against matched baselines or carries a disassembly-/counter-proven language-design or hardware/OS ceiling, with zero unresolved compiler, runtime, or algorithmic gaps remaining and no weakened baselines.
2. **Fresh Final-Commit Benchmarks, Visual Assets & Docs:** Re-measure all owned
   `bench/<domain>/results*.json` quietly against the final landed commit, regenerate SVGs and showcase GIFs
   (verified via `--check` and visual keyframe inspection), sync `README.md`, `docs/benchmarks.md`,
   `docs/why-alien-is-fast.md`, the owning `canonical docs/*.md guides`, `bench/<domain>/README.md`, and
   `docs/rendered/`, and pass both `./tools/scripts/update-bench-docs.aln --check` and
   `./tools/scripts/sync-doc-links.aln --check`.
3. **Universal 3-Frontier-LLM Adversarial Audit + Big-O Gate:** Independent read-only red-team approval (`0C/0H/0M`) from any 3 distinct designated families over the final diff, with the seat record kept private, sealing every valid finding with regression tests and fresh verification.
4. **Full Build, Fixed-Point, Test, Proof & Hygiene Gate:** Stage-2 == Stage-3 fixed point (if `src/`
   changed), `make check-perf-guard` green, domain/sanitizer/E2E suites green (honest `[SKIP]` only for
   missing optional tools/hardware), Mobile Safari on iOS Simulator check for web/Wasm demos where
   reachable, `make check-test-hygiene` clean, zero unwired Lean proofs (`0 sorry` / `0 sorryAx`, 100%
   `#print axioms` audited), clean `git diff --stat origin/main...HEAD`, and zero internal identifiers,
   local home paths, or Unicode dashes.

## 7. GitHub Pull Requests & Issues Triage Policy

- **Split Oversized PRs:** Warmly thank contributors whose PR spans unrelated subsystems or exceeds reliable line-by-line review size, explain the reviewability concern, and ask them to split it into focused self-contained PRs.
- **Full Verification & Tiered Multi-Family Audit on Every New or Updated PR:** Verify locally in an
  isolated worktree (build, tests, `alien-fmt --check`, ASCII, `STRICT_IP_HITS=0`) and run the required
  panel of distinct reviewer families checking correctness,
  security, edge cases, Big-O, bloat, test coverage, and Alien coding rules on every new or updated PR.
  Merge (preserving full contributor attribution) only once the required panel approves (`0C/0H/0M`), local
  verification passes, and CI is green.
- **External PR Fix-and-Merge Rule:** When an external contributor submits a PR whose direction is sound and
  the 3-LLM adversarial review identifies straightforward, self-contained issues to fix (security hardening,
  edge-case guards, formatting, tests, or manifest wiring), fix them directly on the PR or merge commit
  (preserving full contributor attribution via git authorship / `Co-authored-by:` and `docs/CHANGELOG.md`
  credit), pass a fresh unanimous 3-LLM `APPROVE (0C/0H/0M)` re-audit plus local verification and CI, and
  merge rather than bouncing easy fixes back to the author (summarizing the polish fixes warmly in the merge
  reply). External PRs require unanimous approval from three designated reviewer families even when
  the public gate passes, since a public commit can't show the private panel. Still request changes from
  the author when the PR needs major redesign, is oversized and needs splitting, or requires the author's design intent.
- **Direct Merge for Internal Agent Changes:** Internal agent-authored changes merge directly to `main`, without opening GitHub PRs, after passing required adversarial review and verification gates.
- **Small Issues Autonomous; New Features Start Author-Owned:** Triage and fix clear bugs, regressions, CI flakes, doc gaps, and usage questions autonomously, linking the fixing commit when closing. When a new feature can live as a package, offer its author an author-owned package in `alien-deps` first, following the rule in [`AGENTS.md`](../../AGENTS.md), and say plainly that `alien-deps` is young even though its hosted CI is green on `8152d7888705`. Compiler features, runtime primitives and correctness fixes stay in core. Escalate to the maintainer, with a concise tradeoff assessment, when the feature can't live in a package or its author still wants it in core.
- **Warm, Transparent Contributor Communication:** Always thank PR/issue authors, follow up on originating issues/PRs with a concise link whenever a fix, design doc, or requested feature lands on `main` (crediting contributors in `docs/CHANGELOG.md` and daily changelogs), avoid em/en dashes and Markdown tables, and stay strictly pure OSS. Disclose AI-agent authorship on public comments and reviews. The `alienlang-bot[bot]` identity supplies that disclosure, so do not add a second disclaimer.
