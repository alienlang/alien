# Alien Agent Role Playbooks

Universal repository invariants live in [`AGENTS.md`](../../AGENTS.md). Before starting domain work, read the role playbook(s) matching your task so you pick up the latest compiler capabilities, verification conventions, benchmarks, and gates automatically.

## Playbook Directory

- **[Performance, Benchmarks & Optimization (`perf.md`)](perf.md):** `#1` benchmark mandate, `--opt-notes --json` first-step triage, `;; @opt-hot` + `--fail-on-opt-fallback`, overlapping-lap vector tails & alias-guarded cell promotion, Proof-Safe PGO design pointer, high-throughput pure primitives, [`docs/TRADEOFF-FRAMEWORK.md`](../TRADEOFF-FRAMEWORK.md), Perf-Guard ratchets, and fair benchmarking methodology.
- **[Compiler, AIR, Runtime & Multi-Target Backends (`compiler.md`)](compiler.md):** Stage-0 self-hosting (`245` modules, Stage-2 == Stage-3 fixed point), Alien-S v2 & Typed Alien-S runtime authoring, x86-64 template shards (`make templates-check`), cross-target parity (`x86-64`/`AArch64 NEON`/`Wasm32 SIMD128`), `-O0`/`-O1`/`-O2`/`-Os` profile hygiene, and `air-m2..m6` + `alien-ir-verify` gates.
- **[Formal Verification, Provenance & Verified Wire Codecs (`verification.md`)](verification.md):** Init-only Lean 4 (`0 sorry`, `0` custom axioms, `#print axioms`), 3-tier proof provenance (`extracted` / `pinned-model` + `.pins` / `design-spec`), all 10 checked wire codecs, the checked-emitter proof-split pattern (`lib/codec_emit.aln`), dual-body hardware leaves (`make verify-hw-leaves`), and `--verify-compile` Translation Validation.
- **[Adversarial Review, Pre-Push Hooks, Maturity & PR Triage (`review.md`)](review.md):** Full 3-Frontier-LLM adversarial review panel, 6-point rejection checklist (including Big-O complexity enforcement), 5-round empirical short-circuit rule, Design Review Gate, `Reviewed-By:` trailers & `check_pre_push.aln`, 4-gate Workstream Maturity bar, and GitHub PR/Issue triage.
- **[Machine Learning, Pure-Alien GPU & Serving (`ml-gpu.md`)](ml-gpu.md):** Native Alien-ML only (no PyTorch interop), Pure-`.aln -> PTX`/Metal/Vulkan stack & `ext/ml/` diet, zero-spill kernel & `compute-sanitizer` rules, LLM serving latency/VRAM guardrails, and Lean-verified static VRAM slabs.
- **[Mobile, Embedded, Wasm32 & Interactive Demos (`mobile-embedded.md`)](mobile-embedded.md):** Binary-size consolidation & DCE, `-Os` & 1-page MCU Wasm32 (`--wasm-minimal-abi`, `--wasm-embedded`, `--wasm-max-pages 1`), iOS/Android/Touch/`db_mobile`/`ml_mobile`/Media gates, mandatory Mobile Safari on iOS Simulator demo verification, and live-captured showcase/iteration GIF rules.
- **[OS, Bare-Metal Kernel, AlienFS, AlienNet & AlienBrowser (`os-systems.md`)](os-systems.md):** Freestanding ring-0 Typed Alien-S (`--target x86-64-none` / `aarch64-none`), AlienOS tier budgets & KVM/QEMU boot gates, AlienFS/AlienNet capability & proof bridges, AlienBrowser security/size gates, and ACR networking (`test-acr` / `test-acr-a64`) + OTel rules.
- **[Documentation, Visual Assets & Hygiene (`docs.md`)](docs.md):** 12-destination documentation routing map, `README.md` single-owner & anti-bloat discipline, responsive Light/Dark SVG & GIF specifications, and all mechanical `sync-doc-links` hygiene gates.

## Related Guides

- **[Root Invariants (`AGENTS.md`)](../../AGENTS.md)** | **[External Coding Agent Skill (`skills/alien/SKILL.md`)](../../skills/alien/SKILL.md)** | **[Writing Style Guide](../WRITING-STYLE-GUIDE.md)** | **[How Alien Is Built](../HOW-ALIEN-IS-BUILT.md)**
