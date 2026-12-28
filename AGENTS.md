# Alien Agent Instructions

Read the relevant role briefs and [domain playbooks](docs/agents/README.md) before work. Sync workflow and review changes in [How Alien Is Built](docs/how-alien-is-built.md). [Index](docs/README.md) new docs. Keep a daily [changelog](docs/CHANGELOG.md).

## Role Playbooks

- [Performance](docs/agent-roles/perf.md): [optimization](docs/agents/perf.md), [tradeoffs](docs/tradeoff-framework.md), [ML and GPU](docs/agents/ml-gpu.md).
- [Compiler](docs/agent-roles/compiler.md): [AIR, runtime and targets](docs/agents/compiler.md), [translation validation](docs/agents/tv-for-optimizers.md), [OS and systems](docs/agents/os-systems.md).
- [Reviewer](docs/agent-roles/reviewer.md): [audit, hooks and maturity](docs/agents/review.md), [PR and issue triage](docs/agents/review.md#7-github-pull-requests--issues-triage-policy).
- [Language migration](docs/agent-roles/burndown.md): [proof authoring](docs/agents/proof-authoring.md), [verification and codecs](docs/agents/verification.md), [Typed Alien-S](docs/alien-s.md).
- [Docs and CI](docs/agent-roles/docs-ci.md): [routing and assets](docs/agents/docs.md), [style](docs/writing-style-guide.md), [mobile and demos](docs/agents/mobile-embedded.md), [operations](docs/agents/ops.md).

## Public Scope

- Only publish general Alien improvements or work with a standard open-source equivalent. Prototype privately elsewhere. No proprietary code, schemas, names, hostnames, URLs, IDs, local paths, configs, harnesses, capacity analyses, codenames or private shorthand anywhere, including branches and commits. Discover binaries via `$HOME`, environment or `PATH`.
- Use plain ASCII English, no em or en dashes, no Markdown or HTML tables even in details. Use nested bullets. Only the existing README icon layout is exempt (two cells maximum per row, no headers or spans).
- The documentation maintainer alone edits root `README.md`, except generated `BENCH:*` refreshes. Allow one concise, timeless bullet per feature or suite. Link ranges to [benchmarks](docs/benchmarks.md) or guides, not walls of specs or results.
- Create every new Alien repository from the [canonical template](tools/repo-template/README.md), never from scratch. Every sibling repo needs a root `AGENTS.md` linking back to these rules and the role playbooks. Upstream general compiler, library, runtime and tooling improvements here; keep repo-specific changes with the sibling. Pin Alien in `ALIEN_REV`, install the immutable trusted hooks with `make install-hooks`, and keep the trusted-base CI gate active. See [new and sibling repos](docs/agent-roles/docs-ci.md#new-and-sibling-repositories).

## Toolchain and Semantics

- The compiler and compiled programs need only the Linux kernel. All 18 native tools in `Makefile` `tools:` build, run and test without gcc, as, ld, libc or Python. Developer tools assume POSIX shell and coreutils/findutils. Only cold `make bootstrap` needs C11 plus libm. `make verify` needs only Lean and fails closed without it.
- Other tools (including make) are optional. On fresh hosts run `./tools/scripts/setup-deps.sh --check` first (`--check --strict` requires every tool), then the pinned, idempotent installer or `make setup-deps`. Preflight every gate and `sys-exec`. Print `[SKIP] <check>: <tool> not found` for missing optional tools, never PASS. Cap stress, fuzz, sanitizer and parallel job RAM (`systemd-run --user --scope -p MemoryMax=...`).
- All 277 compiler modules (257 core + 20 opt-in ACR) must cold-boot via `tools/bootstrap/stage0_vm.c`. Use Stage-0 `def`, `let`/`let*`, `->>`, `cond`, unique `xa-` names and no non-tail direct self-recursion. After any `src/` edit run `make assemble` or its ordered concatenation and verify byte-identical Stage-2 == Stage-3.
- Preserve `-O1 == -O2 == GC64K` values and errors, immutable defaults and static `--caps` isolation. All readers, scanners and printers must agree with `parse-lisp` on quoted symbols, bare dot, `f64` and `->>`. Preserve semantics through every transformation. Require `0 sorry` (zero skipped proof steps inside Lean) and `0 sorryAx`. Never shadow production logic. Prefer fast pure tests.

## Write Alien First

Use pure `.aln` for all convertible code, including GPU, [scripts](lib/SCRIPTING.md) and tests. Try zero-GC Typed Alien-S before C. Only four exceptions:

1. External benchmark baselines.
2. Lean 4 proofs.
3. Minimal C-ABI `--lib` caller tests.
4. Thin bootstrap, build, SDK, OS, hardware and browser boundaries per the [migration rules](docs/agent-roles/burndown.md).

Freeze convertible non-`.aln` LOC and bytes at zero net growth. Ratchet those and `compile.*` down with `make check-perf-guard RATCHET=1`. Pure `.aln` test growth is informational.

- Follow the [coding guide](docs/language-guide.md#coding-best-practices). Keep `--caps none` cores pure and effects in thin adapters (`!fs-ro` for reads). Outside Stage-0 use gradual types, parameterized containers, private `def-` helpers and canonical short forms.
- Prefer safe lookups, then [Option or Result](lib/result.aln), [let-result](lib/macros.aln#L373) and [let-some](lib/macros.aln#L379). Reserve `!try` and supervision for coarse boundaries. Compare heap values with `equal`, `=` or `f64=`, not `eq`.
- Favor tail loops, affine `!T` updates, arenas, slices and pure parallelism. Reuse checked codecs, [emitters](lib/codec_emit.aln), [SIMD maps](lib/swiss_map.aln) and [math](lib/f32_math.aln). Add `requires`/`ensures`/`decreases` to pure invariants. Place a 1-2 line why/what `;;` docblock immediately above each definition, not a repeated signature. Run `alien-fmt --check`.
- [Physical line caps](docs/designs/compiler/refactoring-plan.md): `.aln` under `lib/` 2,000; `src/` and `tools/` 3,000; every function/macro 150 (aim for 80-100). Exempt generated shards and views. Keep at most 50 direct files per directory ([rule](docs/agents/review.md)). No grace for new code. Only tighten `tools/size_ratchet.sexp`, remove stale entries and follow [split and waiver rules](docs/agent-roles/compiler.md). Keep `COMPILER_MODULES` and every ordered mirror identical.

## Review and Landing

- Land a three-way reviewed [design](docs/design-review.md) before any new subsystem or redesign. Require independent read-only adversarial review and `Reviewed-By:` before pushes across four families (`Gemini`, `Claude`, `OpenAI`, and bare lowercase `muse` only) using tiered `3 / 2 / 1` paths: Tier 3 (at least three distinct designated panel families at `0C/0H/0M`) for `src/`, crypto/TLS/QUIC/Noise/sealing/keychain/auth/security/ACR, `tests/crypto*`, `tests/security*`, `tests/ci/`, `ext/` paths with `crypt` or `security`, the [Tier 1 burn-down list](tools/scripts/pre_push/tier1_burndown_allowlist.txt), hooks, CI, `Makefile`/`GNUmakefile`, Perf-Guard budgets/ledger/Debt-Bank, every file under `bench/verify/` except non-crypto `*.lean` and `*.md` (plus crypto `*.lean` proofs and any `100755` executable file under `bench/verify/`), release/deployer scripts, external PRs (`--require-3-llm`) and wave consolidations; Tier 2 (two distinct families) for standard `lib/` (including non-auth `lib/web/`), `tools/`, `examples/`, `ext/` and `tests/` files not on that list, non-crypto `*.lean` proofs and non-exempt `bench/`; Tier 1 (one distinct family) for `docs/`, non-benchmark Markdown/SVGs, the exact files on that list (read from the trusted ref; add the paths of a new wave in one Tier 3 commit first) and verified same-tier/same-area/same-extension mechanical moves. Enforce Big-O, delta-only Round 2+ re-review, the five-round empirical rule and all four maturity gates per the reviewer brief.
- A Tier 3 provider block can use one fail-closed `Provider-Block-Fallback:` trailer. At least two designated panel families must still complete review with `0C/0H/0M`.
- Run `make install-hooks`. Never bypass checks without maintainer authorization. Use `main` for small edits, isolated worktrees when shared, topic branches for larger work. Parallelize independent streams by default. Give each worker a separate worktree, exact paths, disjoint scope, named gates and unique test outputs under `/tmp/`.
- `git fetch origin` before final verification and immediately before commit. Before every push, topics included, recheck the base and inspect `git diff --stat origin/main...HEAD`. Unless `git merge-base --is-ancestor origin/main HEAD` succeeds, protect local work, rebase unpublished work, regenerate and retest. Fast-forward shared main only. Never disturb another checkout or rewrite published history without agreement.
- Workers push verified topics immediately after commit and before handoff or merge review (`git push -u origin HEAD:refs/heads/<topic>`), never main. Coordinators review the combined tree, rerun gates, merge and push directly to main promptly unless asked not to, then delete remote topics. Use two-parent merges and `Perf-Budget-Reconcile:` for divergent budgets.
- Run `make setup-git-merge` once. Never hand-merge generated regions or views. Regenerate and commit `make templates` or `make render-src` output before building. Verify shared derived cache hashes, never cache assembly, and measure pure macro expansion warm and cold separately. See [cache controls](docs/agent-roles/compiler.md).

For branches predating the layout move, use `git -c merge.directoryRenames=true rebase origin/main`. Stage relocated paths and continue, fix hardcoded paths, then rerun `make render-src` and the doc link check:

- `scripts/` -> `tools/scripts/`
- `bootstrap/` -> `tools/bootstrap/`
- `src_rendered/` -> `docs/rendered/`
- `verify/acr/` -> `bench/verify/acr/`

## Tests and Verification

**Lean and tests.** A proof adds to tests; it does not replace them. Keep compiled tests for callers, error text, interop, floats, constant tables and each supported target, where they apply.

- **Proved source or its dependencies, a spec, a proof, shared Lean definitions, the extractor or the Lean version changed:** run `make check-lean-extraction` and every `verify-*` target that covers it. New proofs also need `make verify-provenance` and the per-claim fault checks in the proof-authoring rules.
- **A caller listed in `bench/verify/bound/live_callers.sexp` or `bench/verify/app_bind/live_callers.sexp` changed, code that its caller check depends on changed, or a caller of a proved media function changed:** run the `verify-*` target that covers it. For example, `verify-dw` and `verify-media` include their caller checks.
- **The compiler, its build flags, or the source of a function TV covers changed:** run `make test-tv`, and recertify any artifact that relies on a TV certificate.
- **Removing a test:** name the tests that stay. Replay every fault and regression the removed test is known to catch. Then inject faults by hand into each thing it covers (callers, unproved branches, error text, constant tables, build modes, targets). The remaining tests must catch every one that it catches. Leave out faults that change nothing. If all inputs can be tested, keep an exhaustive test against an independent reference.

- Wire every test into an execution runner, not just `tools/xa_run_tests_lib.aln` (formatter list). Cover every new library module. Extend family suites, not per-round micro-files. Standalone `tests/multi_target/**/*_test.aln` must be executable or run by an executable wrapper. Wire every proof into `verify-*` and `make verify`.
- Run independent suites via `sh/run-parallel --jobs N` in isolated temp dirs (`sh/with-temp-dir`, `ALIEN_MVC_TEST_DIR`). Surface every child skip (`PASSED-WITH-SKIPS`). Check both exit status and exact printed result of `alien --run main`.
- Every `bench/<suite>/` directory needs a verified entry in the [coverage manifest](bench/perf_guard/coverage_manifest.sexp). Run `make check-perf-guard-coverage` before adding or moving a suite. See [performance rules](docs/agent-roles/perf.md#keep-evidence-current) for coverage and size checks.
- Iterate with fast suites. Run full matrices for major compiler/runtime/crypto landings. Use `make check`, Phase 0, test hygiene, performance guard, GIF, doc and benchmark freshness checks and `make check-pre-push` per the [verification checklist](docs/agent-roles/reviewer.md).
