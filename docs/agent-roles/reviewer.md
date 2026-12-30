# Review and Verification Gates

Apply [root rules](../../AGENTS.md) and the [full review protocol](../agents/review.md). Review the actual diff, tests and resulting tree, not an author's summary. Self-review never counts.

## Choose the Gate

- Four independent reviewer families can fill panel seats, and the private review process records which family sat in each seat. Two reviewers from the same family never fill two seats. The public hook can't see that record, so it doesn't claim to verify seat provenance.
- Enforce tiered `3 / 2 / 1` cross-family review by taking the maximum tier across all touched paths (unknown paths default fail-closed to Tier 2):
  - **Tier 3 (3 distinct designated panel families):** `src/`, crypto/TLS/QUIC/Noise/sealing/keychain/auth/security/sandbox/ACR modules (including auth/security `lib/web/`, `lib/secret_mods/webauth*`, `lib/mvc/auth*`, and `lib/browser/cors|csp`), `tests/crypto*`, `tests/security*`, `tests/ci/`, `ext/*crypt*`, `ext/*security*`, the Tier 1 burn-down list, hooks, CI, `Makefile`/`GNUmakefile`, release/deployer scripts, Perf-Guard budgets/ledger/Debt-Bank (`bench/perf_guard/`, `bench/history/perf_guard*`), every file under `bench/verify/` except non-crypto `*.lean` and `*.md` (plus crypto `*.lean` proofs and any `100755` file), external PRs (`--require-3-llm`) and wave consolidations.
  - **Tier 2 (2 distinct reviewer families):** standard `lib/` (including non-auth `lib/web/` such as `html.aln`/`cache_core.aln`), `ext/` and `tests/` files that the Tier 1 burn-down list does not name, `tools/`, `examples/`, non-crypto `*.lean` proofs and non-exempt `bench/` (including non-exempt `bench/` SVGs). Escalate to a third family seat on disagreement or any critical/high finding.
  - **Tier 1 (1 distinct reviewer family):** `docs/`, non-benchmark Markdown docs/SVGs, the exact files on the Tier 1 burn-down list and verified same-tier/same-area/same-extension byte-identical non-Tier-3 mechanical moves (refused when the pushed range modifies any path existing in `--base`).
  - **Tier 1 burn-down list:** [`tools/scripts/pre_push/tier1_burndown_allowlist.txt`](../../tools/scripts/pre_push/tier1_burndown_allowlist.txt) is the only list of the leaf files that one review can land, by exact path. It is Tier 3 itself and is read from `--trusted-ref`, so a new wave first lands one Tier 3 commit that adds its paths. The [review protocol](../agents/review.md) has the rules.
  - **Review an edit of the list file by file.** Read each new path and check that it is a leaf. For a planned name, check that the listed file it replaces is one. A path that opens files, holds runtime state or guards safety stays off the list.
- Record a Tier 3 provider block only in private review tracking, naming the blocked families
  there and keeping at least two distinct designated panel families with clean verdicts. The two
  lists must be disjoint and cover at least three families together. Never put `Reviewed-By:`,
  `Author-Families:`, or `Provider-Block-Fallback:` in a public commit, because the gate rejects
  those keys fail-closed. Use the
  [commit trailer rules](../agents/review.md#5-public-commit-hygiene--mechanical-git-hooks).
- Require clean `(0C/0H/0M)` or `(0C/0H/0M/<N>L)` verdicts: no unresolved critical, high or medium findings. On Round 2+, use **delta-only re-review**: re-run only the seat(s) that returned `REQUEST_CHANGES` unless new files outside the prior review scope were touched.
- Review the full combined tree before merging, including cross-branch interactions, not just conflicts. Reject avoidable violations of standing rules as HIGH or MEDIUM. Give concrete triggers, expected results and regression tests.
- **Design first:** follow [design review](../design-review.md) for new subsystems and redesigns. Land `docs/designs/<domain>/<kebab>.md` on main before implementation. Require three-way agreement on architecture, semantics, safety, proofs, contracts and claims or a recorded escalation decision. Name integration invariants and tests. Only eligible non-core design details may move to the implementation plan. Review code separately.

## Try to Disprove the Change

- Check Big-O before constant factors. Replace nested scans or repeated copies (`O(n^2) -> O(n)`), needless sorting (`O(n log n) -> O(n)`), ordered scans (`O(n) -> O(log n)`) and repeated lookups or shifts (`O(n) -> O(1)` with indexing, hashing or queues). Accept worse complexity only with a documented tiny bound and measured benefit.
- Reject a code-bound provenance tag that the checker does not confirm, and any text that counts `design-model-only` or `proof-of-unshipped` theorems as proofs about shipped code. The checker cannot see a gratuitous mention of extracted code or an unlisted mirror under `lib/`: mutate the shipped source to settle it. Theorem counts must separate code-bound from the rest.
- Enforce [Pure Alien and reuse](burndown.md). Check for existing verified checked codecs, emitters, SwissTable SIMD and f32 math before accepting new parsers or scalar loops. Reject special cases, missing target parity and unpriced [performance costs](perf.md).
- Probe ABI alignment, clobbers, encodings, feature gates, GC roots, barriers, aliasing, overflow, bounds, leaks, capability isolation and differential results. Verify each proof against production and a falsifying witness. Reject weaker guarantees, shadow models and false passes.
- **Five-round empirical short-circuit:** after round five of review, design or deliberation, settle testable disputes with a repro, differential test, benchmark, disassembly or hardware run. Record evidence, drop refuted findings and simplify speculative harnesses. Fix every valid finding, add regressions and rerun affected tests, fixed point, Lean and hooks before commit. Escalate unresolved policy or safety decisions. Never waive core approval.

## Verification Checklist

Preflight via `command -v` or absolute paths. `sys-exec` searches only `/usr/bin`, `/bin` and `/usr/local/bin`. Probe `$HOME/.local/bin` by absolute path only if directory and file are user-owned and not other-writable. Optional tools include GNU as/ld/objdump, `qemu-aarch64`, Python, Node, GCC, Rust/Cargo, Go and Erlang for encoder, target, renderer, socket and benchmark checks.

- Iterate with `make test-lib-fast test-mvc-fast test-ml-cpu test-db`, `make test-web WEB_TEST_ARGS=--fast` and `build/alien-test --skip-bootstrap`. Before major compiler, runtime or crypto changes run `PKG_TEST_FAST=0 make test-lib`, `make test-mvc`, `make test-web WEB_TEST_ARGS=--full` and `make verify VERIFY_JOBS=16`.
- `make check` covers tests, examples, mobile DB, selected proofs, translation validation (including Linux x86-64) and Stage-0 smoke. `UPDATE_BENCH_DOCS=0` does not prevent rendering. Run `make verify` for full proof coverage. Without make use `build/alien-runner all` or `./tools/xa_run_tests.aln all` plus `build/alien-run --lib-dir lib --lib-dir tools/scripts tests/db_mobile/run_db_mobile_tests.aln`.
- Run `build/alien-test --only 0`, `make check-test-hygiene`, `make check-perf-guard-quick` (full `make check-perf-guard` for hot paths), and `--check` on `bench/touch/render_iteration_gif.aln`, `tools/scripts/sync-doc-links.aln` and `tools/scripts/update-bench-docs.aln`.
- Install hooks via `make install-hooks`. Run `make check-pre-push`. [check_pre_push.aln](../../tools/scripts/check_pre_push.aln) checks `--staged` and the outgoing range (`--require-ff`, `--require-3-llm` for PRs and consolidations). Record actual model names and verdict in private review tracking (never include review trailers in public commits). No bypass without maintainer approval.
- Land reviewed own work directly, no PR. Fix simple external PR findings in place, preserve credit and require fresh unanimous review, local verification and green CI before merge. [Contributor procedure](docs-ci.md).
- Certify maturity only on the final landed commit: 100% wins or proven ceilings, fresh measures and synced assets, three-family approval, and full build, proof, test and hygiene gates. Follow [all four gates](../agents/review.md).
