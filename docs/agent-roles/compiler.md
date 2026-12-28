# Compiler, Runtime and Backends

Apply [root rules](../../AGENTS.md), the [compiler checklist](../agents/compiler.md) and [optimizer validation](../agents/tv-for-optimizers.md). Use the live Makefile for module counts and order.

## Preserve Self-Hosting

- After every `src/` change, regenerate `build/xa_compiler_all.aln` with `make assemble` or equivalent ordered concatenation. Verify the Stage-2 == Stage-3 fixed point byte for byte. Never track or edit the assembly by hand.
- Keep handwritten `src/**/*.aln` and `tools/**/*.aln` at or below 3,000 physical lines, `lib/**/*.aln` at 2,000. Cap all top-level, module, impl and generic definitions and macros at 150. Use 1-3 line dispatch arms calling named helpers.
- Phase 0 checks size and list parity. Update single-line `Makefile` `COMPILER_MODULES`, `xat-compiler-modules`, `xac-compiler-modules`, `xrt-compiler-modules`, `tests/air/run_air_m5b_selftest.aln` and `tests/alien_s/run_alien_s_num_selftest.aln` together.
- Keep `tools/size_ratchet.sexp` sorted, one ceiling per line (path for files, path/scope/lowercase name for functions). Never loosen caps or add entries. Remove obsolete or compliant entries immediately. Only `tools/scripts/split-file.aln` with a committed manifest may re-key splits: preserve count, never increase individual ceilings or sum.
- Split first. Only irreducible declarative data, prelude or test fixtures within file caps may use `;; lint:allow-long-fn <reason>` in the adjacent unbroken docblock. Require a nonempty reason and reviewer-justified `max-waivers` increment.

## Evolve AIR Deliberately

- Require meaningful Pareto gains and cross-family design review for [AIR](../air.md) and opcode changes. Keep cumulative AIR growth at or below +20% without prior maintainer approval. Prioritize type-driven wins across Linux, Apple arm64, Android AArch64 and Wasm32.
- After type changes, port `lib/`, `examples/` and `tools/` in small verified diffs. Follow with a dedicated compile-time and runtime optimization pass. Profile before and after, then cross-review both.
- Write portable runtime code in Alien-S v2 or [Typed Alien-S](../alien-s.md), not physical registers. Audit roots R1-R4 and P1, raw pointers and `l.store.wb`. Regenerate x86-64 templates after runtime, AIR or x86 changes. Run `make templates-check`, privileged runtime verification and native or emulated target tests.
- Register new opcodes in AIR and machine verifiers. Check AIR and post-allocation MIR (`--verify-ir`), translation (`--verify-compile`), allocation (`--check-alloc`) and reshape (`--check-reshape`). Test actual instructions and results across all [three backends](perf.md).

## Remove Dependencies on C

Port callers with [shipped capabilities](../alien-s.md#current-capabilities-and-limits): static storage, `(values T0 T1)` returns, `--allow-bounded-recursion` and `--allow-fp-simd` (`f32`, `f64`, `v128`, `f16`/`bf16` conversions, x86-64 `v256` and `v512`).

- Close open gaps: `extern-fn`, `call-indirect`, `leaf-addr`, `extern-leaf` imports.
- Enforce `--allow-syscall`: require explicit Linux or Android for `linux-syscall`. Restrict `a64-svc0` and `x64-syscall0` to matching ELF64 `*-none` targets. Use CLI-only authority, identical compiler and independent verifier clobbers, no ISR or Lean extraction route.
- Enforce `--allow-priv-isa`: gate boot and interrupt intrinsics such as x86 STI, CLI, LIDT and hardware ISRs or AArch64 EL1 separately.

## Guard Compile Time

- When adding a benchmark, [register its regression coverage](perf.md#keep-evidence-current) and run `make check-perf-guard-coverage`. Track emitted code (`size`) separately from Alien source lines (`size_loc`). Neither allowance changes the non-Alien code freeze, absolute limits or the rebaseline requirements below.

- Keep heavy passes, debug data, self-tests and irrelevant targets off `-O0`/`-O1`. Permit a small `-O2` compile cost only for a material measured runtime win under the [framework](../tradeoff-framework.md). Remove quadratic walks, repeated CFG, dominator or HAMT builds, ungated scans and needless allocations first.
- Rebaseline only eligible compiler self-size and pure tool metrics in a separate three-family reviewed `Perf-Budget-Raise:` commit using `compiler-size-policy:`. Compare matched pre-growth baselines. Require zero fast-profile or runtime regression, no lost leads, at most +0.10% `-O2` compile cost, size caps and fixed point. Never hide unrelated failures. Exclude runtime templates, user outputs and non-Alien tools. Pure `.aln` test growth is allowed.

## Cache Controls

- Layer-A macro expansion keeps one verified refinement-free syntax plan within its pre-B pass. Only the exact
  immutable program with no foreign interface and no intervening trait rewrite reuses that structural scan.
  Refined syntax and other programs take the ordinary path. No user macro result, gensym or binding is cached;
  `make test-umac-batch-image` compares the ordinary pipeline's syntax and exact executable bytes.

- Templates and renders share `<git-common-dir>/alien-derived-cache`: atomic publication, verified `.sha256` sidecars, whole template sets and renderer eviction. Use `ALIEN_DERIVED_CACHE` to move it, `make clean-cache` to clear it. Bypass with `ALIEN_NO_DERIVED_CACHE=1`, `ALIEN_SCRIPT_NO_CACHE=1`, `render-src.aln --no-derived-cache` or `NO_CACHE=1` for make. `make templates-check` and `render-src.aln --force` always bypass it.
- `alien --file --run` keeps finished executables under `<derived-cache>/run`. Move it with `--cache-dir` or `ALIEN_RUN_CACHE_DIR`; bypass with `--no-cache` or `ALIEN_NO_CACHE=1`. A new CLI option must join the hashed or the neutral list in [`xa_cli_run_cache.aln`](../../tools/alien_cli/xa_cli_run_cache.aln), else it turns this cache off.
- Cache pure private module macros and whole-program expansions under `<derived-cache>/macros`. Override with `ALIEN_MACRO_CACHE`. Disable via `--no-macro-cache` or `ALIEN_NO_MACRO_CACHE=1`. Prefer compact private macros to hand unrolling.
