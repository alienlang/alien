# Alien Agent Instructions

Read relevant briefs and [playbooks](docs/agents/README.md) first. Sync workflow/review in [How Alien Is Built](docs/how-alien-is-built.md). [Index](docs/README.md) new docs; keep a daily [changelog](docs/CHANGELOG.md).

## Role Playbooks

- [Performance](docs/agent-roles/perf.md): [optimization](docs/agents/perf.md), [tradeoffs](docs/tradeoff-framework.md), [ML/GPU](docs/agents/ml-gpu.md).
- [Compiler](docs/agent-roles/compiler.md): [AIR/runtime/targets](docs/agents/compiler.md), [translation validation](docs/agents/tv-for-optimizers.md), [OS](docs/agents/os-systems.md).
- [Reviewer](docs/agent-roles/reviewer.md): [audits/hooks/maturity](docs/agents/review.md), [triage](docs/agents/review.md#7-github-pull-requests--issues-triage-policy).
- [Migration](docs/agent-roles/burndown.md): [proofs](docs/agents/proof-authoring.md), [verification/codecs](docs/agents/verification.md), [Typed Alien-S](docs/alien-s.md).
- [Docs/CI](docs/agent-roles/docs-ci.md): [routing/assets](docs/agents/docs.md), [style](docs/writing-style-guide.md), [mobile/demos](docs/agents/mobile-embedded.md), [ops](docs/agents/ops.md).

## Public Scope

- Publish only general Alien work or standard OSS equivalents; prototype privately. No proprietary code, schemas, names, hosts, URLs, IDs, local paths, configs, harnesses, capacity analyses, codenames or shorthand in public content, branches or commits. Find binaries via `$HOME`, env or `PATH`.
- ASCII English only; use nested bullets, no em/en dashes or Markdown/HTML tables (even in details). Only existing README icon layout is exempt (<=2 cells/row, no headers/spans).
- Docs maintainer alone edits root `README.md` except generated `BENCH:*` refreshes. One concise, timeless bullet per feature/suite; link ranges to [benchmarks](docs/benchmarks.md) or guides, not spec/result lists.
- Create new Alien repos from [canonical template](tools/repo-template/README.md). Siblings link these rules/playbooks from root `AGENTS.md`. Upstream general compiler/library/runtime/tooling work; keep repo-specific edits in siblings. Pin `ALIEN_REV`, run `make install-hooks` and keep trusted-base CI active ([sibling repos](docs/agent-roles/docs-ci.md#new-and-sibling-repositories)).

## Toolchain and Semantics

- Compiler/programs depend only on the Linux kernel. All 18 native tools in `Makefile` `tools:` build, run and test without gcc, as, ld, libc or Python. Dev tools assume POSIX shell and coreutils/findutils. Only cold `make bootstrap` needs C11/libm. `make verify` needs only Lean and fails closed without it.
- Other tools (incl. make) are optional. On fresh hosts run `./tools/scripts/setup-deps.sh --check` (`--check --strict`: all), then pinned idempotent installer or `make setup-deps`. Preflight every gate/`sys-exec`. Missing optional tool: `[SKIP] <check>: <tool> not found`, never PASS. Cap stress/fuzz/sanitizer/parallel RAM (`systemd-run --user --scope -p MemoryMax=...`).
- All 280 compiler modules (260 core + 20 opt-in ACR) must cold-boot via `tools/bootstrap/stage0_vm.c`. Stage-0: `def`, `let`/`let*`, `->>`, `cond`, unique `xa-` names, no non-tail direct self-recursion. After any `src/` edit, run `make assemble` or ordered concat; verify byte-identical Stage-2 == Stage-3.
- Preserve semantics across transforms: `-O1 == -O2 == GC64K` values/errors, immutable defaults, static `--caps` isolation. Readers, scanners and printers must match `parse-lisp` on quoted symbols, bare dot, `f64` and `->>`. Require `0 sorry` (no skipped Lean steps) and `0 sorryAx`. Never shadow production logic. Prefer fast pure tests.

## Zero-C Rule

From now on, write **zero new C or C++** (`.c`, `.cc`, `.cpp`, `.cxx`, `.h`, `.hpp`, generated `.c` shims, or C-API glue such as `Python.h` or `node_api.h`) and add **zero new C-compiler (`cc`/`clang`/`gcc`) production or bridge compilation pipelines** across `alienlang/alien` and every linked Alien repository, except for:

- **Language comparisons:** external benchmark baselines comparing Alien against C or C++.
- **Bootstraps:** the cold Stage-0 bootstrap (`tools/bootstrap/stage0_vm.c`).

Any other new C or C++ code, generated C shims, or new C-compiler production or bridge compilation pipelines require **explicit maintainer approval** (recorded in the commit message or pull request description) before writing or introducing them. Pre-existing C/C++ files and their existing build or code-generation targets (including legacy runtime, driver, GPU runtime, or mobile host shells) may be maintained, bug-fixed, shrunk, or deleted with zero net growth while migrating them out. Compiler, build, and verification tooling (existing or new) that emits C declaration headers (`--emit-header`, declarations only) or invokes `cc`/`clang` strictly as a linker (`--link-exe`, Darwin linking in `Makefile`) or as a C-ABI, sanitizer, or TV verification harness over pre-existing C/C++ (introducing zero new C/C++) is allowed without maintainer approval. Write all new runtime, tool, test, driver, and foreign-language bridge code in Pure Alien (`.aln`) or freestanding [Typed Alien-S](docs/alien-s.md) (`.als`, using `--allow-extern-c` / `--allow-static-mut` when interoperating with external C-ABI host symbols).

## Write Alien First

Follow the [Zero-C Rule](#zero-c-rule) everywhere. Use pure `.aln` for convertible code (incl. GPU, [scripts](lib/SCRIPTING.md), tests) and zero-GC Typed Alien-S (`.als`) for low-level, freestanding, and foreign-ABI boundaries. Only non-`.aln`/`.als` exceptions for new code without explicit maintainer approval: external language-comparison baselines, the cold bootstrap, Lean 4 proofs, and non-C ecosystem glue (`Makefile`, shell installers, native non-C mobile/browser host shells; see [migration rules](docs/agent-roles/burndown.md)).

Zero net growth in convertible non-`.aln` LOC/bytes. Ratchet both and `compile.*` down via `make check-perf-guard RATCHET=1`. Pure `.aln` test growth is informational.

- Follow the [coding guide](docs/language-guide.md#coding-best-practices): pure `--caps none` cores, thin effect adapters (`!fs-ro` for reads). Outside Stage-0 use gradual types, parameterized containers, private `def-` helpers and canonical short forms.
- Prefer safe lookups, then [Option/Result](lib/result.aln), [let-result](lib/macros.aln#L373) and [let-some](lib/macros.aln#L379). Use `!try` and supervision only at coarse boundaries. Compare heap values with `equal`, `=` or `f64=`, not `eq`.
- Favor tail loops, affine `!T` updates, arenas, slices and pure parallelism. Reuse checked codecs, [emitters](lib/algorithms_mods/codec_emit.aln), [SIMD maps](lib/algorithms_mods/swiss_map.aln) and [math](lib/algorithms_mods/f32_math.aln). Add `requires`/`ensures`/`decreases` to pure invariants. Place a 1-2 line why/what `;;` docblock immediately above each definition, not a signature repeat. Run `alien-fmt --check`.
- [Line caps](docs/designs/compiler/refactoring-plan.md): `.aln` in `lib/` 2,000; `src/`, `tools/` 3,000; fn/macro 150 (aim 80-100). Generated shards/views exempt. <=50 direct files/dir ([rule](docs/agents/review.md)). No grace for new code. Only tighten `tools/size_ratchet.sexp`, drop stale entries and follow [split/waiver rules](docs/agent-roles/compiler.md). Keep `COMPILER_MODULES` and ordered mirrors identical.

## Review and Landing

- Land a three-way reviewed [design](docs/design-review.md) before new subsystems/redesigns. Before pushes, require independent read-only adversarial review and private review tracking across independent adversarial reviewers (tracked privately; never include review trailers or model names in public commits) under the [3/2/1 path rules](docs/agent-roles/reviewer.md#choose-the-gate) (highest tier across touched paths wins; Tier 3: 3+ designated families at `0C/0H/0M`; Tier 1 includes exact paths on the trusted [burn-down list](tools/scripts/pre_push/tier1_burndown_allowlist.txt)). Enforce Big-O, Round 2+ delta-only review, five-round empirical rule and four maturity gates.
- Record a Tier 3 provider block only in private review tracking, with at least two designated panel families still finishing at `0C/0H/0M`. Public commits carry no `Reviewed-By:`, `Author-Families:`, or `Provider-Block-Fallback:` trailers, because the gate rejects those keys fail-closed.
- Run `make install-hooks`; no bypass without maintainer OK. Small edits on `main`, isolated worktrees when shared, topics for larger work. Parallelize independent streams: separate worktrees, exact paths, disjoint scope, named gates, unique `/tmp/` test outputs.
- `git fetch origin` before final verification and just before commit. Before every push recheck base and `git diff --stat origin/main...HEAD`. If `git merge-base --is-ancestor origin/main HEAD` fails, protect local work, rebase unpublished work, regenerate and retest. Push shared `main` fast-forward (two-parent merges allowed). Never disturb other checkouts or rewrite published history without agreement.
- Workers push verified topics on commit before handoff/merge review (`git push -u origin HEAD:refs/heads/<topic>`), never main. Coordinators review combined tree, rerun gates, merge/push direct to main promptly unless told otherwise, then delete remote topics. Use two-parent merges and `Perf-Budget-Reconcile:` for divergent budgets.
- Run `make setup-git-merge` once. Never hand-merge generated regions/views; regenerate and commit outputs of `make templates`/`make render-src` before builds. Check shared cache hashes, never cache assembly; time warm/cold pure macro expansion separately ([cache controls](docs/agent-roles/compiler.md)).

On pre-layout branches, run `git -c merge.directoryRenames=true rebase origin/main`, stage moved paths and continue, fix hardcoded paths, then rerun `make render-src` and doc link check:

- `scripts/` -> `tools/scripts/`
- `bootstrap/` -> `tools/bootstrap/`
- `src_rendered/` -> `docs/rendered/`
- `verify/acr/` -> `bench/verify/acr/`

## Tests and Verification

**Lean and tests.** Proofs add to tests; they do not replace them. Keep compiled tests for callers, error text, interop, floats, constant tables and each supported target where applicable.

- **Proved source/deps, spec, proof, shared Lean defs, extractor or Lean version changed:** run `make check-lean-extraction` and every covering `verify-*` target. New proofs also need `make verify-provenance` and per-claim fault checks (proof-authoring rules).
- **Caller in `bench/verify/bound/live_callers.sexp` or `bench/verify/app_bind/live_callers.sexp`, its caller-check deps, or a proved media caller changed:** run covering `verify-*` target (e.g., `verify-dw`, `verify-media`).
- **Compiler, build flags or a TV-covered function changed:** run `make test-tv` and recertify any artifact relying on a TV certificate.
- **Removing a test:** name staying tests, replay every fault/regression it catches, and hand-inject faults across its scope (callers, unproved branches, error text, constant tables, build modes, targets); remaining tests must catch every non-noop fault it caught. Keep an exhaustive test vs an independent reference when all inputs fit.
- Wire every test into an execution runner (`alien-fmt` finds test files itself: no list to extend). Test every new library module; extend family suites, not per-round micro-files. Standalone `tests/multi_target/**/*_test.aln` must be executable or run via an executable wrapper. Wire every proof into `verify-*` and `make verify`.
- Independent suites: `sh/run-parallel --jobs N` in isolated temp dirs (`sh/with-temp-dir`, `ALIEN_MVC_TEST_DIR`). Surface every child skip (`PASSED-WITH-SKIPS`). Check exit status and exact `alien --run main` output.
- Verify each `bench/<suite>/` in the [coverage manifest](bench/perf_guard/coverage_manifest.sexp). Run `make check-perf-guard-coverage` before adding/moving suites ([coverage/size rules](docs/agent-roles/perf.md#keep-evidence-current)).
- Iterate with fast suites; full matrices for major compiler/runtime/crypto landings. [Checklist](docs/agent-roles/reviewer.md): `make check`, Phase 0, test hygiene, perf guard, GIF, doc/benchmark freshness, `make check-pre-push`.
