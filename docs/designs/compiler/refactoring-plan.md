# Alien Codebase Size Policy & Phased Monolith Refactoring Plan

**Status**: Completed (2026-12-06; Rev 5).
**Goal**: Eliminate giant `.aln` files and functions across `src/`, `tools/`, `lib/` via an enforceable Phase 0 ratchet and staged mechanical splits, keeping swarms, `make compiler-fast`, `make verify`, multi-target builds, and 7-language benchmarks green at every commit.

> **Completion Note (2026-12-06):** All waves are complete: [`tools/size_ratchet.sexp`](../../../tools/size_ratchet.sexp) is empty (`0` files, `0` functions over cap, `(max-waivers 0)`) across all policy-scoped `.aln` files (`963` at close; `981` currently), enforced permanently by Phase 0 `xat-phase0-size-lint` and `xat-phase0-modlist-sync` ([`AGENTS.md`](../../../AGENTS.md)).
> Shards landed as `tools/self_test/` and `tools/xao_linker/` (drafted `tools/selftest/`, `tools/link/`). Baselines and wave schedule are historical record.

## 1. Motivation & Baseline (`origin/main`, 2026-12-05)

- 241 hand-written `.aln` files (35,341 definitions; excl. generated `src/xa_compiler_all.aln`, `src/xa_air_rt_x64_tmpl_*.aln`, `docs/rendered/**`): 98.8% of functions were <= 100 LOC, but 66 files exceeded caps (`src/` > 3k: 24, `tools/` > 3k: 18, `lib/` > 2k: 24; max `src/be/a64/xa_be_a64.aln` 28,553) and 232 functions exceeded 150 LOC; giant files drive swarm merge conflicts, bloat agent context, hide dead code, and degrade `docs/rendered/`.

## 2. Permanent Size Policy & Phase 0 Ratchet Linter (Wave R0)

Enforced by `AGENTS.md` and a fast (~50 ms) pure-Alien check `xat-phase0-size-lint` in `tools/xa_self_test.aln` Phase 0 (`make test`, `alien-test --only 0`).

### 2.1 Caps & Exact Counting Semantics

- **LOC** = physical newline-delimited lines (identical to `wc -l`).
- **File caps**: `lib/**/*.aln` **`<= 2,000 LOC`**; `src/*.aln` and `tools/**/*.aln` (incl. `tools/scripts/*.aln`) **`<= 3,000 LOC`**; generated `src/xa_compiler_all.aln`, `src/xa_air_rt_x64_tmpl_*.aln`, `docs/rendered/**` excluded.
- **Function cap**: every top-level, `(module ...)` body, or `(impl ...)` body `def`, `def-`, `defun`, `defun-local`, `defmacro` (incl. generic headers like `(def (name a !e) ...)`) is **`<= 150 LOC`** hard cap (target `<= 80-100 LOC`); `case` / `cond` opcode and AST dispatchers stay thin (1-3 LOC arms calling named helpers).
- **Reader-compatible span scanner (One Reader invariant)**: single pass respecting `"..."` strings (`\"`, `\\`, multiline), `;...\n` comments, `|...|` symbols, `#(` vectors, and quote/quasiquote (`'`, `` ` ``, `,`, `,@`) nesting; forms inside `(defmacro ...)` templates or quoted datums never count as definitions.
- **Collision-free identity** `(rel-path scope lowercase-name)`, `scope` one of `top`, `(mod "<mod-name>")`, `(impl "<trait>" "<type>")` (top-level `(impl (<trait> <type>) ...)`), `(mod-impl "<mod-name>" "<trait>" "<type>")` (an `impl` inside `(module <mod-name> ...)`).
- **Waivers (unavoidable declarative tables only)**: default is decomposition (`(max-waivers 0)` at R0). A purely declarative data/prelude/test table that cannot reasonably go below 150 LOC (and fits its file cap) may carry `;; lint:allow-long-fn <non-empty reason>` in the immediately adjacent contiguous `;;` docblock (a blank line breaks attachment; empty reason rejected), plus an explicitly reviewed `(max-waivers N)` increment in `tools/size_ratchet.sexp`.

### 2.2 Strict Ratchet Table (`tools/size_ratchet.sexp`)

- Sorted one-entry-per-line s-expressions parsed via `xa-std-parse-lisp`:
  ```lisp
  (size-ratchet
    (caps (lib-file 2000) (src-file 3000) (tools-file 3000) (fn 150))
    (max-waivers 0)
    (files
      ("src/be/a64/xa_be_a64.aln" 28653)
      ...)
    (funcs
      ("src/air/rt/xa_air_rt_w1_data.aln" top "xa-air-rt-w1d-map-routines" 4006)
      ...))
  ```
- **Transition grace**: grandfathered R0 entries start at `current + 100 LOC` (files) / `current + 10 LOC` (functions). **All new files and new functions have zero grace.**
- **Checks on every Phase 0 run**: anchored to the Phase 0 `--dir` checkout (a root with a `Makefile` but no `tools/size_ratchet.sexp` fails closed; skip only when `--dir` is a scratch root without `Makefile`); scans `src/*.aln` and every `.aln` under `tools/` and `lib/` at any depth (`tools/cli/` included).
  - Rejects unknown forms, duplicate keys, non-canonical paths, non-positive limits, modified `(caps ...)`, waivers over `max-waivers`, **stale entries** (file/function gone), and **under-cap entries** (`ceiling <= cap` OR `actual_loc <= cap`; remove them immediately).
- **Monotonicity** (`AGENTS.md` + review / CI diff vs `origin/main`): no new `(files ...)` / `(funcs ...)` exemptions after R0; `(caps ...)` never loosen; ceilings only decrease or are removed; `max-waivers` increases need explicit reviewer justification for a declarative table.
  - **Split re-keying**: `tools/scripts/split-file.aln` moving a grandfathered function unchanged re-keys `(old-path scope name ceiling)` to `(new-path scope name new-ceiling)` with `new-ceiling <= old-ceiling`, same entry count, non-increasing ceiling sum, validated against the checked-in split manifest.
  - R5 removes all `src/` and `tools/` file ceilings and grace; R3b `lib/` ceilings go once R3b splits land (after the `(include ...)` / `(re-export ...)` RFC).

## 3. Splitting Architecture & Repo-Wide Invariants

### 3.1 Core Compiler (`src/xa_*.aln`)

- **Module list**: `Makefile` keeps single-line `COMPILER_MODULES := $(addprefix src/xa_,...)` (GNU Make 3.81 / macOS safe); `--assemble <dir>` and `--help` stay disk-free outside repo roots.
  - `xat-phase0-modlist-sync` asserts exact ordered parity with `xat-compiler-modules`, `tools/xa_cli.aln` `xac-compiler-modules` (now `tools/alien_cli/`), `tools/xa_run_tests.aln` `xrt-compiler-modules`, `tests/air/run_air_m5b_selftest.aln`, `tests/alien_s/run_alien_s_num_selftest.aln` (dynamic counts, no `"48-module"` literals).
- **`def-` visibility**: `COMPILER_MODULES` form one package. A `def-` helper may be called from another compiler module, in both the packed compiler and `make compiler-fast`, so a `src/` split needs no `def-` to `def` change and exports no extra symbols.
  - `compiler-fast` compiles each module as its own `.xao` unit from a copy in `build/.compiler-fast` whose column-0 `(def- ` heads read `(def `. Compiler errors name that copy; its line numbers match `src/`.
  - Never start a line of an embedded source string with `(def- `. [`compiler_fast_xao_test.aln`](../../../tests/multi_target/toolchain/compiler_fast_xao_test.aln) compares the parsed copies with `src/` and rejects it.
  - `alien-link` still keeps `def-` private to its unit for every other program.
- **`src/` split gates**: Stage-2 == Stage-3, **clean + warm `make compiler-fast`** (and running it), `make templates-check`, Darwin Mach-O check (`xa-compile-air-obj-cli --target aarch64-apple-darwin`), `alien-ir-verify`, `tests/multi_target/platforms/win64_coff_test.aln` (when touching `air_rt_pal`), `make test-acr` / Phases 0-23.
- **0-byte ELF parity** holds only for contiguous original-order slices with unchanged visibility (`make assemble` inserts `\n` between modules); otherwise behavioral + Stage-2 == Stage-3 parity. **Bundles over 3,000 LOC** (e.g. `xa-air-rt-w1d-map-routines`, 3,996 LOC) cannot fit one shard even with a waiver; R5 splits them into same-shard `def-` per-routine helpers assembled by one exported shard-aggregator `def` (e.g. `def xa-air-rt-w1d-hamt-routines`) called by the top-level runtime builder.

### 3.2 Native Tools (`tools/xa_*.aln` -> `tools/<subtool>/xa_<subtool>_*.aln`)

Generalizing `tools/render/xa_render_*.aln` -> `build/xa_render_all.aln`:

- **Explicit ordered Make variable** per tool (`OPT_MODULES`, `LEAN_MODULES`, `VERIFY_MODULES`), never `$(wildcard)` (order differs across GNU Make 3.81 / 4.2 / 4.3); concatenate with `printf '\n'` between shards (no token gluing). `build/xa_<tool>_all.aln` MUST be the **first prerequisite (`$<`)** of `build/alien-<tool>` so `compile-native-tool` hashes the assembled source.
- `tools/cli/xa_compiler_main.aln` holds the macOS entrypoint (`COMPILER_MAIN`, `xa-cli-main`); `tools/xa_cli.aln` shards MUST live under **`tools/alien_cli/`**, never `tools/cli/`.
- Shard-dir registry shared by `tools/scripts/render-src.aln` (`rs-ensure-lang-dirs-loop`, `rs-discover-sources`, `rs-prune-lang-subdirs-loop`), `tools/xa_self_test.aln` (tool-collision scanner), `tools/xa_run_tests.aln` (`xrt-fmt-check-files`, per-tool duplicate-def check), excluding `tools/cli/`; only the size lint walks all of `tools/**`.
- `tools/scripts/sync-doc-links.aln` sets `aln-template-mode` for `tools/lean/` and `tools/opt/` and takes `--move-map <sexp>` to retarget `old_path#L...` links to `new_shard#L...`. `tools/scripts/*.aln` run via `alien-run` (`xar-find-mod-file` probes the script dir first), so `tools/scripts/update-bench-docs.aln` splits into sibling `(import ...)` modules without `Makefile` changes.

### 3.3 Libraries (`lib/**/*.aln`) -- Module Semantics & Tier-1 Cache Reality

- `(module outer (export foo))` requires every exported function, `struct`, `data` constructor, `trait`, or `defmacro` to be defined in `outer` (`xa-mod-verify-exports`, `xae-mod-verify-exports`); there is no transparent `re-export`. Tier-1 macro caching (`tools/xa_cli.aln`) caches only a private-macro module whose transitive imports are **macro-free** (else whole-program Tier-2).
- **R3a (no compiler changes)**: (1) split fat (> 150 LOC) functions in place; (2) extract **macro-free internal helper sub-modules**, keeping public `struct`/`data`/ADT constructors, `trait`s, exports, and private `defmacro`s in the public module, preserving **100% public import compatibility** (plain, `:as`, `:only`), **Tier-1 `mod_*.aln` cache hits** (caller-only edit, shard-edit invalidation, `--no-macro-cache` parity), and `def-` guard-elision/unboxed-f64 paths.
  - (3) Update `RUNNER_SRCS`, `TMPL_GEN_SRCS`, `xrt-fmt-check-files`, and source-grepping tests (`m12_recsys_perf_c3_test`, `run_pkg_test`).
- **R3b (remaining > 2,000 LOC libraries, e.g. `sql.aln`, `acr_tls.aln`)**: gated on a compiler + One-Reader + XIF1 RFC for module-internal `(include "...")` / `(re-export ...)`.

### 3.4 Complete Inventory of Direct Source-Path Callers & Benchmark Corpus

Every direct file-path reader/compiler in `tests/`, `tools/`, `bench/` MUST migrate in the **same commit** as the split touching its target (never silently downgraded to `[SKIP]`):

- **R0**: `tests/tooling/tooling_harness_check.aln` (`tr-build`, `tr-derived`; `*_MODULES` incl. `RENDER_MODULES`, 13 `tools/$f.aln`), `tests/air/air_m6_features_test.aln`, `tools/xa_run_tests.aln` (Stage-0 lists, `src/acr/xa_acr_compile_a64.aln`; R2: `tools/selftest/xa_test_core.aln`), `tools/scripts/render-src.aln` (`rs-tool-shard-dirs`), `tools/scripts/sync-doc-links.aln` (`'lean`, `--move-map`).
- **Pre-R2/R4 gate**: `bench/mini_alien.{aln,c,erl,go,js,py,rs}` & `bench/SPEC.md` read 18 `src/xa_*.aln`/`tools/xa_*.aln` files: freeze `bench/corpus/` across all 7 languages (with `alien perf`) before splitting them.
- **R1b-R5**: `bench/verify/run_verify.aln` & `alien_macro_proofs.lean` (`make verify`); `tools/xa_self_test.aln` (`pgdecide`/`pgsafe` shard, non-skip; Phase 19 `xa-builtin-info-a`, `xa-builtin-arity-range` over `src/xa_comp_mac*.aln`); [`macos_host_test.aln`](../../../tests/multi_target/platforms/apple/macos_host_test.aln) (`build/xa_eval_all.aln`, `mh-eval-shards` in `EVAL_MODULES` order, `*-sh-portable-fns` prelude shards).
- **R2/R4**: `tests/air/run_air_m4b_jit_selftest.aln` (`air-m4b-jit-selftest` prereq `build/xa_cli_all.aln`, `lib/testkit.aln` Make-free fallback), `tests/alien_s/run_alien_s_num_selftest.aln`, `tests/multi_target/lib_objects/elf_stream_and_acr_android_r16_test.aln` (both CLI object builds; all `src/xa_ir_asm*.aln` shards).
- **R3a/R5**: `tests/ml/recsys/m12_recsys_perf_c3_test`, `m8_bug_swarm_r2_test`, `t2_tool_perf`, `tests/run_pkg_test.aln` (`recsys_serve.aln`, `tensor.aln`, `sql.aln` sub-modules; `!dyn`/grep checks); `tests/multi_target/platforms/win64_coff_test.aln` (`src/air/rt/xa_air_rt_pal.aln` `rt_pal_madvise`), `tests/air/run_air_m5b_selftest.aln` (`src/xa_air_rt_w2_sb.aln` seccomp constants).

## 4. Phased Execution Schedule (Pilot-First, Lowest to Highest Contention)

- **R0 Guardrails, Linter & Multi-Shard Infra** (0 file moves): `tools/size_ratchet.sexp`, `tools/xa_self_test.aln`, `tools/xa_run_tests.aln`, `tools/scripts/{render-src,sync-doc-links,split-file}.aln`. Exit: size-lint + modlist-sync + negative unit tests + `tooling_harness_check` PASS.
- **R1a Single-Tool Pilot**: `tools/xa_opt.aln` -> `tools/opt/xa_opt_*.aln` + thin driver (or `tools/xa_air_eval.aln` during Wave-T11). Exit: Make 3.81, `compile-native-tool` cache key, `alien-fmt`, `render-src`, `sync-doc-links --move-map`, 0-byte ELF diff.
- **R1b Low-Contention Tools**: `tools/air_eval/` (`xaire-exec-inst`, `xaire-run-all-self-tests`), `tools/fmt/`, `tools/run/`, `tools/render/xa_render_*.aln`, `tools/scripts/update-bench-docs.aln`, `tools/lean/`, `tools/verify/`. Exit: shards <= 3,000 LOC; `macos_host_test`, `make test`, `make verify`.
- **R2 High-Traffic Tools** (after `bench/corpus/` freeze): `tools/xa_xao_linker.aln`, `tools/xa_eval_ext.aln` (`tools/eval/`), `tools/xa_self_test.aln`, `tools/xa_ir_verify.aln` (`xav-air-negative-tests`), `tools/xa_cli.aln`. Exit: zero skipped source-extraction tests; `air-m4b-jit-selftest`, `run_alien_s_num_selftest`, `elf_stream_and_acr_android_r16_test`, `test-mt`.
- **R3a `lib/` Fat Dispatchers & Macro-Free Helper Splits** (`gpu_verify`, `exec_rt`, `autograd`, `fuse_rt`, `tensor`, `lib/acr_*`, `lib/ml/`). Exit: import compat, Tier-1 hits, `--no-macro-cache` parity, `run_pkg_test` + ACR + ML. **R3b** splits remaining >2k `lib/` modules <= 2,000 LOC after the RFC.
- **R4 Compiler Frontend & AIR Core**: `xa_comp_mod`, `xa_air_lower`, `xa_comp_types`, `xa_comp_mac`, `xa_air_opt`, `xa_air_ra`, `xa_air`, `xa_comp_o2`, `xa_comp_traits`, `xa_ir_asm` (`xa_ir_asm.aln` stays shard 1), `xa_comp_caps`. Exit: Section 3.1 gates, Phase 19.
- **R5 Backends, Runtime & ACR**: `xa_be_a64`, `xa_be_x64`, `xa_be_wasm`, `xa_air_rt`, `xa_air_rt_w1_data` (Groups A-G), `xa_air_rt_w2_par`, `xa_air_rt_w1_sys`, `xa_air_rt_pal`, `xa_air_rt_w2_sb`, `xa_air_rt_w1_num`, `xa_acr_reactor`, `xa_acr_runtime`, `xa_acr_dirty_io`. Exit: `make templates-check`, `win64_coff_test`, `run_air_m5b_selftest`, ACR 439/439.

## 5. Peer Agent Coordination & Deterministic Rebase Protocol

1. **Pre-announcement & freeze**: before a wave, the coordinator sends all active peer sessions (`alien bugs`, `alien perf`, `alien types`, `alien acr`, `alien ml`, `alien recsys`, `alien gpu`, `Alien CI failures`, `alien compiler`, `alien touch`) the exact file list; near-landing PRs finish first or rebase after.
2. **Split manifests (`tools/scripts/split-file.aln`)**: each split commit comes from a checked-in manifest mapping `(scope lowercase-name)` (Section 2.1 grammar: `top`, `(mod M)`, `(impl T Ty)`, `(mod-impl M T Ty)`) -> `<target-shard>`, with exact symbol names, zero behavioral edits, automated `tools/size_ratchet.sexp` re-keying, and the manifest path in the commit message.
   - Reads source exactly as `parse-lisp` and keys definitions exactly as the Phase 0 lint (compound impl types keep source text, e.g. `(impl "Show" "(list i64)")`); fails when a `(funcs ...)` entry matches no definition or copies in different shards.
   - Refuses to separate two top-level forms sharing a line, a manifest path outside the workspace, a shard overwriting the ratchet, move-map, or manifest, and a plan whose default shard is the source but leaves it no forms. A `#!` script keeps its shebang and header in the original file.
3. **Peer rebase**: `git fetch origin main && git rebase origin/main`; move hunks by `(scope lowercase-name)` key to the manifest's shard (`git diff` vs the pre-split base proves zero dropped hunks); regenerate `alien-derived` files (`make -B assemble`, `make templates`, `make render-src`, `make sync-doc-links`); run `./build/alien-test --only 0`.
4. **Serialized shared files**: `Makefile`, `tools/size_ratchet.sexp`, `docs/rendered/**`, and `docs/*.md` link syncs merge only via the coordinator at wave boundaries.
