# Alien Agent Instructions

Read briefs/[playbooks](docs/agents/README.md) first. Sync workflow/review in [How Alien Is Built](docs/how-alien-is-built.md). [Index](docs/README.md) new docs; keep daily [changelog](docs/CHANGELOG.md).

## Role Playbooks

- [Performance](docs/agent-roles/perf.md): [optimization](docs/agents/perf.md), [tradeoffs](docs/tradeoff-framework.md), [ML/GPU](docs/agents/ml-gpu.md).
- [Compiler](docs/agent-roles/compiler.md): [AIR/runtime/targets](docs/agents/compiler.md), [TV](docs/agents/tv-for-optimizers.md), [OS](docs/agents/os-systems.md).
- [Reviewer](docs/agent-roles/reviewer.md): [audits/hooks/maturity](docs/agents/review.md), [triage](docs/agents/review.md#7-github-pull-requests--issues-triage-policy).
- [Migration](docs/agent-roles/burndown.md): [proofs](docs/agents/proof-authoring.md), [verification/codecs](docs/agents/verification.md), [Typed Alien-S](docs/alien-s.md).
- [Docs/CI](docs/agent-roles/docs-ci.md): [routing/assets](docs/agents/docs.md), [style](docs/writing-style-guide.md), [mobile/demos](docs/agents/mobile-embedded.md), [ops](docs/agents/ops.md).

## Public Scope

- Publish only general Alien work or OSS equivalents; prototype privately. No proprietary code, schemas, names, hosts, URLs, IDs, local paths, configs, harnesses, capacity analyses, codenames or shorthand in public content, branches or commits. Find binaries via `$HOME`, env or `PATH`.
- ASCII English; nested bullets, no em/en dashes or Markdown/HTML tables (even in details). Only existing README icon layout exempt (<=2 cells/row, no headers/spans).
- Docs maintainer alone edits root `README.md` except generated `BENCH:*` refreshes. One timeless bullet/feature; link ranges to [benchmarks](docs/benchmarks.md) or guides, not spec/result lists.
- New repos: [canonical template](tools/repo-template/README.md); siblings link these rules from root `AGENTS.md`, upstream general work, keep repo-specific edits in siblings, pin `ALIEN_REV`, `make install-hooks`, trusted-base CI ([sibling repos](docs/agent-roles/docs-ci.md#new-and-sibling-repositories)).

## Toolchain and Semantics

- Compiler/programs need only Linux kernel. All 18 native tools in `Makefile` `tools:` build/run/test without gcc, as, ld, libc or Python. Dev tools assume POSIX shell + coreutils/findutils. Cold `make bootstrap`: C11/libm only; `make verify`: Lean only (fails closed).
- Optional tools (incl. make): on fresh hosts run `./tools/scripts/setup-deps.sh --check` (`--strict`: all), then pinned installer or `make setup-deps`. Preflight gates/`sys-exec`. Missing tool: `[SKIP] <check>: <tool> not found`, never PASS. Cap stress/fuzz/sanitizer/parallel RAM (`systemd-run --user --scope -p MemoryMax=...`).
- All 280 compiler modules (260 core + 20 opt-in ACR) cold-boot via `tools/bootstrap/stage0_vm.c`. Stage-0: `def`, `let`/`let*`, `->>`, `cond`, unique `xa-` names, no non-tail direct self-recursion. After `src/` edits: `make assemble` (or ordered concat); verify byte-identical Stage-2 == Stage-3.
- Preserve semantics: `-O1 == -O2 == GC64K` values/errors, immutable defaults, static `--caps` isolation. Readers/scanners/printers match `parse-lisp` on quoted symbols, bare dot, `f64`, `->>`. Require `0 sorry` (no skipped Lean steps) + `0 sorryAx`. Never shadow prod logic; prefer fast pure tests.

## Zero-C Rule

Write **zero new C/C++** (`.c`/`.cc`/`.cpp`/`.cxx`/`.h`/`.hpp`, generated `.c` shims, `Python.h`/`node_api.h` glue) and **zero new C-compiler (`cc`/`clang`/`gcc`) production/bridge pipelines** across `alienlang/alien` and linked repos, except:

- **Language comparisons:** external benchmark baselines comparing Alien against C/C++.
- **Bootstraps:** cold Stage-0 (`tools/bootstrap/stage0_vm.c`).

Other new C/C++, shims or C-compiler pipelines need **explicit maintainer approval** (commit/PR) first. Existing C/C++ may be maintained, fixed, shrunk or deleted (zero net growth) while migrating. Tooling emitting declaration-only headers (`--emit-header`) or invoking `cc`/`clang` strictly as linker (`--link-exe`, Darwin) or C-ABI/sanitizer/TV harness over existing C/C++ (zero new C/C++) is OK. Write new runtime, tool, test, driver, bridge code in `.aln` or freestanding [Typed Alien-S](docs/alien-s.md) (`.als`, `--allow-extern-c`/`--allow-static-mut`).

## Write Alien First

- Follow [Zero-C Rule](#zero-c-rule): `.aln` for convertible code (GPU, [scripts](lib/SCRIPTING.md), tests), zero-GC `.als` for freestanding/ABI boundaries. Other non-`.aln`/`.als` exceptions without approval: Lean 4 proofs, non-C glue (`Makefile`, shell installers, non-C mobile/browser shells; [migration rules](docs/agent-roles/burndown.md)). Zero net growth in convertible non-`.aln` LOC/bytes; ratchet both + `compile.*` via `make check-perf-guard RATCHET=1` (`.aln` test growth: info).

- [coding guide](docs/language-guide.md#coding-best-practices): pure `--caps none` cores, thin effect adapters (`!fs-ro` reads); outside Stage-0: gradual types, parameterized containers, private `def-` helpers, canonical short forms.
- Safe lookups, [Option/Result](lib/result.aln), [let-result](lib/macros.aln#L373), [let-some](lib/macros.aln#L379); `!try`/supervision at coarse boundaries only. Compare heap values: `equal`, `=` or `f64=`, not `eq`.
- Tail loops, affine `!T`, arenas, slices, pure parallelism. Reuse checked codecs, [emitters](lib/algorithms_mods/codec_emit.aln), [SIMD maps](lib/algorithms_mods/swiss_map.aln), [math](lib/algorithms_mods/f32_math.aln). `requires`/`ensures`/`decreases` on pure invariants; 1-2 line why/what `;;` docblock immediately above each def (not signature repeat); `alien-fmt --check`.
- [Line caps](docs/designs/compiler/refactoring-plan.md): `lib/` 2,000; `src/`, `tools/` 3,000; fn/macro 150 (aim 80-100); generated shards/views exempt; <=50 direct files/dir ([rule](docs/agents/review.md)). No grace for new code. Only tighten `tools/size_ratchet.sexp`, drop stale entries, follow [split/waiver rules](docs/agent-roles/compiler.md), keep `COMPILER_MODULES` + ordered mirrors identical.

## Review and Landing

- **New features get offered `alien-deps` first:** when a feature can live as a package, triage offers the author an author-owned package in `alien-deps` before it considers core, so the person who wants the feature also sets its scope and pace. Compiler features, runtime primitives and correctness fixes stay in core, because nothing downstream can supply them; when a package needs one of those, split that piece into core and leave the feature itself with its author. Say plainly that `alien-deps` is young when you offer it. Its hosted CI is green on `8152d7888705`, which shows that it runs, but that isn't a mature ecosystem yet and triage shouldn't present it as one.
- 3-way reviewed [design](docs/design-review.md) before new subsystems/redesigns. Before pushes: independent read-only adversarial review tracked privately (no review trailers/model names in public commits) under [3/2/1 path rules](docs/agent-roles/reviewer.md#choose-the-gate) (highest tier wins; Tier 3: 3+ designated families at `0C/0H/0M`; Tier 1: exact paths on trusted [burn-down list](tools/scripts/pre_push/tier1_burndown_allowlist.txt)). Enforce Big-O, Round 2+ delta-only re-review, 5-round rule, 4 maturity gates.
- Track Tier 3 provider blocks privately (>=2 designated families at `0C/0H/0M`). Public commits carry no `Reviewed-By:`, `Author-Families:` or `Provider-Block-Fallback:` trailers (fail-closed).
- `make install-hooks`; no bypass without maintainer OK. Small edits on `main`, isolated worktrees when shared, topics for larger work. Parallelize: separate worktrees, exact paths, disjoint scope, named gates, unique `/tmp/` outputs.
- `git fetch origin` before final checks + just before commit. Recheck base + `git diff --stat origin/main...HEAD` before push; if `git merge-base --is-ancestor origin/main HEAD` fails, protect work, rebase, regenerate, retest. Push `main` FF (2-parent merges OK). Never disturb other checkouts or rewrite published history without agreement.
- Workers push verified topics on commit before handoff/merge review (`git push -u origin HEAD:refs/heads/<topic>`), never main. Coordinators review combined tree, rerun gates, merge/push to main promptly, delete remote topics. 2-parent merges + `Perf-Budget-Reconcile:` for divergent budgets.
- `make setup-git-merge` once. Never hand-merge generated regions/views; regenerate/commit `make templates`/`make render-src` before builds. Check shared cache hashes, never cache asm, time warm/cold pure macro expansion ([cache controls](docs/agent-roles/compiler.md)).

Pre-layout branches: `git -c merge.directoryRenames=true rebase origin/main`, stage moved paths and continue, fix hardcoded paths, rerun `make render-src` and doc link check:

- `scripts/` -> `tools/scripts/`
- `bootstrap/` -> `tools/bootstrap/`
- `src_rendered/` -> `docs/rendered/`
- `verify/acr/` -> `bench/verify/acr/`

## Tests and Verification

**Lean and tests.** Proofs add to tests; never replace them. Keep compiled tests for callers, error text, interop, floats, constant tables and each supported target where applicable.

- **Proved source/deps, spec, proof, shared Lean defs, extractor or Lean version changed:** `make check-lean-extraction` + every covering `verify-*`. New proofs need `make verify-provenance` + per-claim fault checks (proof-authoring rules).
- **Caller in `bench/verify/bound/live_callers.sexp` or `bench/verify/app_bind/live_callers.sexp`, its deps, or proved media caller changed:** covering `verify-*` (`verify-dw`, `verify-media`).
- **Compiler, build flags or TV-covered fn changed:** `make test-tv` + recertify dependent TV artifacts.
- **Removing a test:** name staying tests, replay every fault/regression it catches, hand-inject faults across scope (callers, unproved branches, error text, constant tables, build modes, targets); remaining tests must catch every non-noop fault it caught. Keep exhaustive test vs independent reference when all inputs fit.
- Wire every test into execution runner (`alien-fmt` finds tests). Test every new lib module; extend family suites, not micro-files. Standalone `tests/multi_target/**/*_test.aln`: executable or wrapped. Wire every proof into `verify-*` + `make verify`.
- Independent suites: `sh/run-parallel --jobs N`, isolated temp dirs (`sh/with-temp-dir`, `ALIEN_MVC_TEST_DIR`); surface skips (`PASSED-WITH-SKIPS`); check exit + exact `alien --run main` output.
- Verify each `bench/<suite>/` in [coverage manifest](bench/perf_guard/coverage_manifest.sexp); `make check-perf-guard-coverage` before adding/moving suites ([coverage/size rules](docs/agent-roles/perf.md#keep-evidence-current)).
- Fast suites to iterate; full matrices for major compiler/runtime/crypto landings. [Checklist](docs/agent-roles/reviewer.md): `make check`, Phase 0, test hygiene, perf guard, GIF, doc/bench freshness, `make check-pre-push`.
