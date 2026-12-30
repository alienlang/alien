# Alien Agent Role Playbooks

Start with the universal rules in [`AGENTS.md`](../../AGENTS.md) and the [role briefs](../../AGENTS.md#role-playbooks) under `docs/agent-roles/`.

## Playbook Directory

Read the matching domain playbooks for compiler capabilities, verification conventions, benchmarks and gates.

- **[Performance, Benchmarks & Optimization (`perf.md`)](perf.md):** `#1` benchmark mandate, `--opt-notes --json` first-step triage, `;; @opt-hot` + `--fail-on-opt-fallback`, overlapping-lap vector tails & alias-guarded cell promotion, Proof-Safe PGO (`--pgo-profile`, `--pgo-emit-marks`, `make test-pgo`), high-throughput pure primitives, [`docs/tradeoff-framework.md`](../tradeoff-framework.md), Perf-Guard ratchets, and fair benchmarking methodology.
- **[Translation Validation for Optimizing Agents (`tv-for-optimizers.md`)](tv-for-optimizers.md):** Actionable optimizer verification playbook pairing `--opt-notes`, `--verify-ir`, `--verify-compile`, standalone `--check-alloc` / `--check-alloc-pair` and `--check-reshape` / `--check-reshape-pair` validators, and the `make test-tv-x86` real-ELF & x86-64 silicon parity gate (with failure triage and extension standards).
- **[Compiler, AIR, Runtime & Multi-Target Backends (`compiler.md`)](compiler.md):** Stage-0 self-hosting (`280` modules, Stage-2 == Stage-3 fixed point), Alien-S v2 & Typed Alien-S runtime authoring, x86-64 template shards (`make templates-check`), cross-target parity (`x86-64`/`AArch64 NEON`/`Wasm32 SIMD128`), `-O0`/`-O1`/`-O2`/`-Os` profile hygiene, and `air-m2..m6` + `alien-ir-verify` gates.
- **[Lean Proof Authoring](proof-authoring.md):** When to prefer tests, how to bind proofs to production and
  which theorems count as production guarantees.
- **[Formal Verification, Provenance & Verified Wire Codecs](verification.md):** Init-only Lean 4, provenance
  headers, checked codecs and emitters, dual-body hardware leaves and translation validation.
- **[Adversarial Review, Pre-Push Hooks, Maturity & PR Triage (`review.md`)](review.md):** Full 3-Frontier-LLM adversarial review panel, 6-point rejection checklist (including Big-O complexity enforcement), 5-round empirical short-circuit rule, Design Review Gate, private review tracking (never include review trailers in public commits) trailers & `check_pre_push.aln`, 4-gate Workstream Maturity bar, and GitHub PR/Issue triage.
- **[Machine Learning, Pure-Alien GPU & Serving (`ml-gpu.md`)](ml-gpu.md):** Native Alien-ML only (no PyTorch interop), Pure-`.aln -> PTX`/Metal/Vulkan stack & `ext/ml/` diet, zero-spill kernel & `compute-sanitizer` rules, LLM serving latency/VRAM guardrails, and Lean-verified static VRAM slabs.
- **[Mobile, Embedded, Wasm32 & Interactive Demos (`mobile-embedded.md`)](mobile-embedded.md):** Binary-size consolidation & DCE, `-Os` & 1-page MCU Wasm32 (`--wasm-minimal-abi`, `--wasm-embedded`, `--wasm-max-pages 1`), iOS/Android/Touch/`db_mobile`/`ml_mobile`/Media gates, mandatory Mobile Safari on iOS Simulator demo verification, and live-captured showcase/iteration GIF rules.
- **[OS, Bare-Metal Kernel, AlienFS, AlienNet & AlienBrowser (`os-systems.md`)](os-systems.md):** Freestanding ring-0 Typed Alien-S (`--target x86-64-none` / `aarch64-none`), AlienOS tier budgets & KVM/QEMU boot gates, AlienFS/AlienNet capability & proof bridges, AlienBrowser security/size gates, and ACR networking (`test-acr` / `test-acr-a64`) + OTel rules.
- **[Documentation, Visual Assets & Hygiene (`docs.md`)](docs.md):** 12-destination documentation routing map, `README.md` single-owner & anti-bloat discipline, responsive Light/Dark SVG & GIF specifications, and all mechanical `sync-doc-links` hygiene gates.
- **[Operations & Recurring Automations (`ops.md`)](ops.md):** Canonical 7-job maintenance catalog (docs audit, daily changelog, Perf-Guard history, CI/multi-target watch, codebase hygiene, PR/issue triage, runner supervisor), SLA thresholds, and persistent build-host resiliency rules.

## Related Guides

- **[Root Invariants (`AGENTS.md`)](../../AGENTS.md)** | **[External Coding Agent Skill (`skills/alien/SKILL.md`)](../../skills/alien/SKILL.md)** | **[Writing Style Guide](../writing-style-guide.md)** | **[How Alien Is Built](../how-alien-is-built.md)**
