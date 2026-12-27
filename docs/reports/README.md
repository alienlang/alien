# Alien Engineering Reports & Benchmarks (`docs/reports/`)

Canonical in-repo archive of substantive engineering reports, codebase audits, and historical milestone benchmark studies for `alienlang/alien`. All new engineering audits, censuses, and standalone benchmark reports live here in lowercase kebab-case (`docs/reports/<kebab>.md`, using an optional `-YYYY-MM-DD` date suffix for point-in-time snapshots) and are indexed from [`docs/README.md`](../README.md).

## Reports

- **[AlienOS Web Glue Audit (2026-12-26)](alien-os-web-glue-audit-2026-12-26.md)**: Inventory of all 28 AlienOS `.mjs` files at a pinned commit, with Node measurements showing why none of the candidates it prototyped or screened avoids a bigger or slower page through the current Wasm bridges.
- **[Repo-Wide Big-O Complexity Audit (2026-12-23)](repo-big-o-audit.md)**: Full AST and recursion complexity sweep across 3,282 `.aln` files (`src/`, `lib/`, `tools/`, `ext/`) and `ext/` C/C++ code at commit `a6e83fc9e`, cataloging 34 verified quadratic/super-linear issues by subsystem with complexity bounds and fix sketches.
- **[Non-Bootstrap C-Floor & Typed Alien-S Blocker Audit (2026-12-23)](non-bootstrap-c-floor-audit.md)**: File-by-file breakdown of all 296 Typed Alien-S C-logic files, 44 exempt C files, and 205 non-C host/SDK files, plus a blocker rollup and top-40 listing of the 166 root ML headers at commit `a6e83fc9e`, toward the bootstrap-only C goal (`tools/bootstrap/stage0_vm.c`).
- **[Codebase Size & Signal-Density Audit (2026-12-23)](codebase-size-signal-audit.md)**: Repository-wide LOC weight distribution separating hand-written source code from generated/fixture artifacts, organic growth velocity analysis, ranked compression opportunities, and strictly non-blocking soft guardrails (baseline snapshot at commit `1164f8835f`).
- **[AlienOS / AlienWeb-on-AlienOS Wave 4 Delivery Report (2026-12-22)](alien-os-web-wave4-delivery-2026-12-22.md)**: Landed delivery summary for the `x86-64-alienos`/`aarch64-alienos` targets and `/dev/kvm` HTTP server stack.
- **[AlienDW Complete Roadmap Delivery & Benchmark Report (2026-12-06)](alien-dw-roadmap-delivery-2026-12-06.md)**: Historical M1a-M3 columnar engine delivery and benchmark report.
- **[AlienOS K1: Bare-Metal `/dev/kvm` Ring-0/Ring-3 SYSCALL Benchmark Report (2026-12-06)](alien-os-k1-kvm-syscall-benchmark-2026-12-06.md)**: Bare-metal KVM syscall/sysret microkernel latency measurements.
- **[AlienOS K4: Density, RPC, and Fault Recovery Follow-Up Report (2026-12-06)](alien-os-k4-density-rpc-benchmark-2026-12-06.md)**: Density, capability-scoped RPC, and fault-recovery measurements on `/dev/kvm`.
