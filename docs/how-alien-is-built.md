# How Alien Is Built

Alien is architected and directed by Yariv Sadan using a coordinated multi-agent engineering workflow paired
with independent cross-model adversarial reviews, automated recurring audits, differential fuzzing,
performance ratchets, and machine-checked Lean 4 verification. This page gives a high-level overview of how
the repository is developed, reviewed, benchmarked, and maintained at high daily commit velocity without
sacrificing correctness or honesty. The full normative engineering contract enforced on every agent commit
lives in [`AGENTS.md`](../AGENTS.md), the [role briefs](../AGENTS.md#role-playbooks) and the
[domain playbooks](agents/README.md).

---

## 1. Multi-Agent Architecture & Domain Ownership

- **Human direction with specialist domain agents:** Yariv Sadan sets architectural direction, priorities, and scope boundaries. A supervising orchestrator coordinates persistent domain-owning agents across the compiler, performance optimization, cryptography, operating system, databases, data warehouse, machine learning, browser, mobile UI, documentation, and GitHub triage.
- **Strict security ownership boundaries:** Sensitive horizontal subsystems (such as cryptography, constant-time MIR verification, and OpenSSL differential fuzzing) are owned by a single specialist agent rather than edited ad hoc across unrelated workstreams.
- **Alien-first dogfooding:** New compilers, CLIs, test runners, benchmarks, servers, scripts, and apps are written in pure `.aln` by default. C, C++, Swift, Kotlin, JavaScript, and Python are restricted to razor-thin OS, hardware, mobile host shell, GPU driver, or external benchmark baseline boundaries.
- **Isolated topic-branch workflow:** Workers operate in isolated branches and worktrees, rebase onto the latest `main`, pass automated build/test/review gates, and notify sibling domain owners whenever shared interfaces, module layouts, or contracts change.
- **Type-system follow-through:** Whenever language or type-system features land, follow-up waves systematically port [`lib/`](../lib/), [`examples/`](../examples/), and [`tools/`](../tools/) to adopt them and run dedicated compile-time and runtime optimization passes over the newly typed code.

---

## 2. Design & Multi-Model Adversarial Review Gates

- **Design-doc gate before implementation ([Design Review Process](design-review.md)):** Every new subsystem
  or major redesign starts with a written `docs/ALIEN-*-DESIGN.md` specification reviewed iteratively across
  three independent frontier model families, with the seat record kept private. Unanimous `APPROVE` is required on
  core architecture, semantics, safety and proof plans, public API/ABI, and benchmark methodology before
  product implementation begins (capped at 15 rounds with explicit escalation rules).
- **Tiered cross-family adversarial code audit & 100% pre-push review
  ([`docs/agents/review.md`](agents/review.md#1-mandatory-tiered-cross-family-adversarial-review-protocol)):**
  Zero unreviewed changes are pushed to `main`. Four independent reviewer families can fill the seats,
  and the private review process enforces tiered `3 / 2 / 1` cross-family review by taking the maximum
  tier across all touched paths:
  Tier 3 (`>= 3` distinct designated panel families, unanimous `0C/0H/0M`) for [`src/`](../src/),
  crypto/TLS/QUIC/Noise/sealing/keychain/auth/security/sandbox/ACR modules,
  `tests/crypto*`, `tests/security*`, `tests/ci/`, every `ext/` path with `crypt` or `security`, the
  [Tier 1 burn-down list](../tools/scripts/pre_push/tier1_burndown_allowlist.txt), hooks/CI/`Makefile`/`GNUmakefile`, release/packaging/deployer scripts, Perf-Guard budgets/ledger/Debt-Bank
  and every file under `bench/verify/` except non-crypto `*.lean` and `*.md` (plus crypto `*.lean` proofs),
  external PRs (`--require-3-llm`) and wave consolidations; Tier 2
  (`>= 2` distinct families) for standard `lib/` (including non-auth `lib/web/`), [`ext/`](../ext/) and [`tests/`](../tests/)
  files that are not on that list, `tools/`, `examples/`, non-crypto `*.lean` proofs and non-exempt `bench/`; and
  Tier 1 (`>= 1` distinct family) for `docs/`, non-benchmark Markdown/SVGs, the exact files on that list (read from the
  trusted ref, never from the change; a new burn-down wave first lands one Tier 3 commit that adds its paths) and
  verified same-tier/same-area/same-extension byte-identical non-Tier-3 mechanical moves. A Tier 3
  [provider block](agents/review.md#5-public-commit-hygiene--mechanical-git-hooks) stays in private
  tracking too, with two distinct clean designated reviewer families and at least three families across
  the reviewed and blocked lists.
  Round 2+ uses delta-only re-review of `REQUEST_CHANGES`
  seats unless new files outside prior scope were touched. Staged commit hygiene and non-`.aln` freeze
  checks run at commit time via `.githooks/pre-commit` (`--staged`), while push invariants are enforced
  before push via `make check-pre-push` and `.githooks/pre-push`. Public commits carry no `Reviewed-By:`,
  `Author-Families:`, or `Provider-Block-Fallback:` trailers, and the gate rejects those keys fail-closed.
  It therefore can't prove that a private review happened or which family filled a seat, and the docs
  shouldn't claim it does. Regular `100644` generated benchmark result/summary/chart/README refreshes under
  [`bench/`](../bench/) outside [`bench/perf_guard/`](../bench/perf_guard/) and
  [`bench/verify/`](../bench/verify/) stay Tier 0, while all oracles/pins/budgets/proofs/source stay
  gated. Install the hooks with `make install-hooks`; a ready-to-copy base-controlled
  `pull_request_target` GitHub Actions template in
  [`tools/ci/pre-push-gate.yml`](../tools/ci/pre-push-gate.yml) is pending maintainer activation. The same
  gate stops [directories from growing past 50 files](agents/review.md). It also reads the message and the
  author, committer and encoding headers of every commit that a push adds. None may contain a blocked OSS
  string. A message fails when a paragraph made only of trailers, one of them a co-author, stands above
  the footer with nothing but blank lines or other such paragraphs between. A paragraph with any other
  line is prose, and so is a fenced example. The bot may be named in any text. Only a co-author with its
  login or user id must be the exact canonical identity. The gate also requires every checked commit
  from the maintainer's author address to
  [name the bot as co-author](agents/review.md#5-public-commit-hygiene--mechanical-git-hooks) exactly
  once, merges included, and it skips that requirement only under `--skip-review-trailer`.
- **Algorithmic Complexity (Big-O) gate:** Every adversarial code review explicitly audits diffs for avoidable asymptotic inefficiencies (`O(n^2) -> O(n)`, `O(n log n) -> O(n)`, `O(n) -> O(log n)`, and `O(n) -> O(1)`), rejecting quadratic string/buffer rebuilds, linear scans over lookup data, unnecessary full sorts, and missed `O(1)` structures unless justified for tiny fixed `n`.
- **Two-speed performance iteration:** During active optimization blitzes, intermediate commits use lightweight diff reviews plus fast oracle, sanitizer, and benchmark checks; once a wave reaches its performance target, the consolidated state goes through full 3-model adversarial certification and proof gates.
- **Workstream maturation sprints:** Maturation waves pair two coordinated tracks in parallel: a multi-provider adversarial audit hunting correctness, security, edge-case, proof, and documentation holes alongside a performance-optimization swarm that automatically winds down on diminishing returns, ending with a dedicated benchmark and documentation refresh.
- **Cross-provider resilience:** If any single model provider hits transient errors or spurious refusals during a review or task, work routes across the remaining providers rather than stalling.

---

## 3. Automated Recurring Loops (Scheduled Jobs)

- **Continuous supervision & priority GPU scheduling (every 15 minutes):** Keeps active workstreams progressing, monitors benchmark freshness whenever `perf(...)` or large commit bursts land without updated `bench/**/results*.json` and SVGs, and keeps GPU hardware focused on highest-ROI workloads by cleanly checkpointing and preempting lower-priority GPU runs when higher-value GPU work arrives.
- **Automated docs, benchmark & perf-gap audit (every 6 hours):** Audits checked-in `bench/**/results*.json`, SVGs, and Markdown documentation against `main`; re-runs stale local CPU suites in quiet host windows; delegates fixable `> 3%` non-`#1` benchmark gaps back to the owning domain agent; and verifies `sync-doc-links --check`, `update-bench-docs --check`, formatting, and hygiene gates.
- **Daily changelog generator (daily at `00:05 PT`):** Summarizes every completed calendar day's
  first-parent commits on `main` into a ~1-page daily report under [`docs/changelog/`](changelog/) covering
  Important New Features, Performance Wins, Bug Fixes & Hardening, and Formal Verification & Testing,
  credits every community GitHub PR and issue contributor with their public `@handle` and clickable PR/issue
  link (with no cap on contributor count; inline or grouped cleanly on high-volume days), and updates the
  master index at [`docs/CHANGELOG.md`](CHANGELOG.md).
- **Automated GitHub PR & issue triage
  ([`docs/agents/review.md`](agents/review.md#7-github-pull-requests--issues-triage-policy)):** Verifies
  incoming pull requests locally (`alien-fmt --check`, test suites, strict public hygiene, and 3-model
  adversarial review for correctness, security, Big-O, and zero bloat). When a sound external PR has
  straightforward, self-contained review findings (security hardening, edge-case guards, formatting, tests,
  or manifest wiring), agents fix them directly on the PR or merge commit (preserving git authorship /
  `Co-authored-by:` and [`docs/CHANGELOG.md`](CHANGELOG.md) credit), pass a fresh unanimous 3-model
  `APPROVE (0C/0H/0M)` re-audit plus local verification and CI, and merge rather than bouncing easy fixes
  back; changes are still requested from authors for major redesigns, oversized PRs that need splitting, or
  author design intent. Agents resolve clear-cut bugs and questions and escalate large feature proposals
  to Yariv before accepting core or stdlib bloat. On GitHub, the `alienlang-bot[bot]` identity discloses
  automated replies without a separate disclaimer.
  Internal agent-authored changes merge directly to `main`, without opening GitHub PRs, after passing
  required adversarial review and verification gates.

---

## 4. Performance, Binary Size & Honesty Standards

- **"Be `#1` or prove the ceiling" rule
  ([`docs/agents/perf.md`](agents/perf.md#1-the-1-performance-mandate--proven-ceiling-discipline)):**
  Whenever any benchmark shows another language or native library ahead of Alien on latency, throughput,
  CPU, or memory, it triggers profiling and general-purpose compiler or runtime optimization (never
  benchmark-specific overfitting or weakened baselines). The only accepted stopping point is a disassembly-
  or hardware-counter-proven language-design, OS, or physics ceiling.
- **Zero hidden losses (`Active WIP` policy):** Trailing benchmark rows are never hidden or labeled as permanent "tradeoffs." Unclosed optimization targets are explicitly marked `Active WIP (optimization in progress)` across [`README.md`](../README.md), [`docs/benchmarks.md`](benchmarks.md), and [`docs/why-alien-is-fast.md`](why-alien-is-fast.md) until closed to `#1` or proven a ceiling.
- **Lean binaries, compile-time Pareto ROI, Pure-`.aln` test growth & AIR budget:** Binary sizes (stripped
  raw and compressed, plus per-module breakdowns) and compile-time instruction counts (`compile.*`) are
  tracked continuously by `make check-perf-guard`, reporting code + runtime + UI chrome separately from
  bundled demo assets so comparisons against production apps remain apples-to-apples. Small `-O2`
  compile-time regressions are acceptable ONLY when explicitly justified by a big measured runtime win AND
  verified free of inefficient compiler code (no `O(N^2)` walks, redundant HAMT/CFG/dom rebuilds, un-gated
  prescans, or avoidable allocations); `-O0`/`-O1` fast-dev compile times and strict
  `-Os`/mobile/Wasm32/`*_non_aln` budgets remain strictly downward-only. Pure-`.aln` test coverage under
  `tests/` is allowed to grow freely (`size.tests.loc` is non-blocking `INFO`), while non-`.aln` sources
  under `tests/`, `tools/`, and `examples/` remain strictly frozen (`size.tests_non_aln.loc`,
  `size.tools_non_aln.loc`, and `size.examples_non_aln.loc`, `+0`). Optional capabilities (such as vector
  search, FTS, graph, encryption, or codecs) stay strictly opt-in so embedded, mobile, and WebAssembly
  bundles remain compact, and the core AIR intermediate representation carries a cumulative `+20%` growth
  budget.
- **First-class WebAssembly & real-device UI verification:** `wasm32` (Web and WASI) is treated as a first-class target alongside Linux, macOS/iOS, and Android. Interactive web demos are visually verified in real mobile browsers (including Mobile Safari on iOS Simulator), and mobile apps enforce native 60/120 Hz platform motion and transitions while keeping live hot-reload swaps under 2 ms.
- **Native-only ML execution:** [Alien-ML](ml.md) runs natively in compiled `.aln`, C11, and direct PTX/CUDA rather than building Python/PyTorch runtime bridges; PyTorch, vLLM, SGLang, and `llama.cpp` serve strictly as external benchmark baselines and numerical parity references.

---

## 5. Proof Scope, Documentation & Project Status

- **Proof-scope honesty & split CI gating:** Alien pairs compiler-extracted Lean 4 contracts over shipped `.aln` source (`alien --verify` and `alien-lean`) with hand-written Lean 4 abstract protocol and state-machine models ([Verification & Security](verification-and-security.md)). Docs explain `0 sorry` explicitly as zero skipped proof steps inside Lean, within each theorem's stated formal model and assumptions. Code-changing PRs, `v*` release tags, and `main` pushes run `lean-provenance-gate` (SHA-256-pinned in `bench/verify/rv_provenance.aln`, comparing directly against the newest green `multi-target.yml` `push` ancestor on `main` even when queue-depth-1 coalesces pending `main` runs without cancelling an in-progress `main` run) in [`.github/workflows/multi-target.yml`](../.github/workflows/multi-target.yml) (mirrored at [`tools/ci/multi-target.yml`](../tools/ci/multi-target.yml)), the full 30-shard Lean 4.36.0 verification suite (`max-parallel: 6`, packed by cost with the largest mutation suites split over several shards, + independent warm == cold Stage-0 provenance across every executable in `build/`) runs in [`.github/workflows/lean-verify.yml`](../.github/workflows/lean-verify.yml) (mirrored at [`tools/ci/lean-verify.yml`](../tools/ci/lean-verify.yml)), and [`.github/workflows/release.yml`](../.github/workflows/release.yml) fails closed unless both workflows are green on the exact release SHA.
- **Docs-only fast path:** In [`multi-target.yml`](../.github/workflows/multi-target.yml), a pull request that changes only
  the changelog, reports or agent guides runs `docs-fast` instead of the full matrix. Every push to `main` runs the full
  matrix, also because it can replace a waiting code push before that one runs. So do tags, manual runs and anything the
  check can't tell.
- **Readable visual & prose conventions:** Responsive light/dark SVG charts are designed to stay legible on a `390 px` mobile viewport without pinch-zooming; documentation favors structured bullet lists over dense tables; and [`docs/rendered/`](rendered/README.md) checks in 17 curated examples (10 showcase + 7 tutorial lessons, `1.43 MiB` across 10 syntaxes starting with Alien-H) while any `.aln` file in the repository can be rendered on demand via `build/alien-render`.
- **Experimental / rapid-development status:** The stack evolves rapidly every day. Evaluate Alien inside a sandbox or container before considering production use. Built-in cryptography is not externally audited or FIPS 140-3 validated ([Audit Scope](designs/crypto/crypto-audit-scope.md)).
- **Building from source:** A cold Stage-0 C bootstrap (`stage0_vm --bootstrap`) parallelizes eligible
  passes (such as per-module compilation) via copy-on-write `fork()` workers while serial phases remain
  single-threaded (~101s total Stage-0..Stage-3 fixed point measured on a 192-core Linux x86-64 host at the
  64-worker cap; see [`tools/bootstrap/README.md`](../tools/bootstrap/README.md)). `make -j` parallelizes
  the subsequent native tools build, and passing a prebuilt `BOOTSTRAP_BIN` skips Stage-0 altogether (see
  [Quickstart](language-intro.md#quickstart)).
