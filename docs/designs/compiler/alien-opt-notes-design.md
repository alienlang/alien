# Structured Optimization-Bailout Diagnostics (`--opt-notes` & `--fail-on-opt-fallback`) Design

Status: Approved (3-LLM design review settled across 15 rounds per [`docs/design-review.md`](../../design-review.md); Gemini 4 Neon and Claude Opus 5.5 `APPROVE 0C/0H/0M/0L`, GPT-6.2 Sol findings `ON-01..ON-53` resolved).

*Design inspiration credit: Structured per-function optimization-bailout diagnostics and CI fallback gating were inspired by `anthropics/rattle` (Anthropic PBC, Apache-2.0). This design and implementation are 100% clean-room pure Alien (`.aln`).*

## 1. Goals & Non-Goals

### Goals

- Capture opt-in, structured, deterministic optimization-bailout diagnostics inline inside the single real compilation process via `--opt-notes`, `--opt-notes --json`, and `--fail-on-opt-fallback`.
- Cover 8 high-value `-O2` optimization/lowering passes directly from their live decision code:
  - `sroa` ([`src/air/opt/xa_air_opt_sroa.aln`](../../../src/air/opt/xa_air_opt_sroa.aln)): aggregate scalar replacement (rounds 1 & 2) and closure devirtualization.
  - `ipa` ([`src/air/opt/xa_air_opt_ipa.aln`](../../../src/air/opt/xa_air_opt_ipa.aln), [`src/air/opt/xa_air_opt_ipa_ret.aln`](../../../src/air/opt/xa_air_opt_ipa_ret.aln), [`src/air/opt/xa_air_opt_airh.aln`](../../../src/air/opt/xa_air_opt_airh.aln), [`src/xa_comp_mod_m4b_b.aln`](../../../src/xa_comp_mod_m4b_b.aln)): HOF/fixnum/ret-SROA clone budgets and 1% private-inline guard.
  - `licm` ([`src/air/opt/xa_air_opt_licm.aln`](../../../src/air/opt/xa_air_opt_licm.aln)): natural-loop invariant code motion and GP/FP register-pressure hoist budgeting.
  - `loop_vec` ([`src/air/opt/xa_air_opt_loop.aln`](../../../src/air/opt/xa_air_opt_loop.aln), [`src/air/opt/xa_air_opt_loop_vec.aln`](../../../src/air/opt/xa_air_opt_loop_vec.aln) , [`src/air/opt/xa_air_opt_loop_vec_u8.aln`](../../../src/air/opt/xa_air_opt_loop_vec_u8.aln) , [`src/air/opt/xa_air_opt_b.aln`](../../../src/air/opt/xa_air_opt_b.aln) , [`src/air/opt/xa_air_opt_r2.aln`](../../../src/air/opt/xa_air_opt_r2.aln) , [`src/air/opt/xa_air_opt_r3.aln`](../../../src/air/opt/xa_air_opt_r3.aln) ,
    [`src/air/opt/xa_air_opt_r7.aln`](../../../src/air/opt/xa_air_opt_r7.aln) ): loop vectorization, post-SSA checks, and phase budgets.
  - `loop_slp` ([`src/air/opt/xa_air_opt_loop_slp.aln`](../../../src/air/opt/xa_air_opt_loop_slp.aln), [`src/air/opt/xa_air_opt_r6.aln`](../../../src/air/opt/xa_air_opt_r6.aln)): single-latch SLP, wide-arm guards, and 2-latch scalar-trace fallback.
  - `bw` ([`src/air/opt/xa_air_opt_loop_bw.aln`](../../../src/air/opt/xa_air_opt_loop_bw.aln), [`src/air/opt/xa_air_opt_airl_b.aln`](../../../src/air/opt/xa_air_opt_airl_b.aln)): straight-line block/window coalescing (`xa-air-opt-bw-fn`).
  - `pwf` ([`src/air/opt/xa_air_opt_pwf.aln`](../../../src/air/opt/xa_air_opt_pwf.aln), [`src/comp/xa_comp_rec.aln`](../../../src/comp/xa_comp_rec.aln)): proven-writable-flag FBIP ownership proofs and `ro-fns` kills.
  - `wide_simd` ([`src/be/x64/xa_be_x64_api_b.aln`](../../../src/be/x64/xa_be_x64_api_b.aln), [`src/be/x64/xa_be_x64_leaf.aln`](../../../src/be/x64/xa_be_x64_leaf.aln), [`src/be/a64/xa_be_a64_api_a.aln`](../../../src/be/a64/xa_be_a64_api_a.aln), [`src/be/wasm/xa_be_wasm_vec_b.aln`](../../../src/be/wasm/xa_be_wasm_vec_b.aln), [`src/be/wasm/xa_be_wasm_isel_b.aln`](../../../src/be/wasm/xa_be_wasm_isel_b.aln)): x86-64 AVX-512/AVX2 and AArch64/Wasm32 256-bit lowering.
- Strictly separate `"fallback"` notes (witnessed optimization loss gating `--fail-on-opt-fallback`) from `"info"` notes.
- Guarantee **0-byte compiler-owned artifact delta** on identical source across all 5 hosted routes and modes (`-O0`, `-O1`, `-Os`, `-O2`, `-g`: ELF, `.o`, `.obj`, `.wasm`, `.h`, `module.modulemap`).

### Non-Goals

No heuristic/threshold/pass-order/codegen changes; no new S-expr syntax or synthetic sentinel forms injected into `.aln` streams; no support on non-compile modes (`xac-non-compile-mode-p`, `--emit-lib-rt`, `--assemble`), incremental `--xao-cache`/`--auto-xao`, bare-metal `--freestanding` (`x86-64-none`/`aarch64-none`), or Windows COFF host-linked (`--link-exe`/`--link-shared`) builds.

## 2. Single-Process Real-Pipeline Architecture

<a id="layer-1-single-implementation-parameterized-cores--framed-wire-emitter-srcxa_opt_notesaln"></a>
### Layer 1: Single-Implementation Parameterized Cores & Framed Wire Emitter (`src/comp/xa_opt_notes.aln`)

- Dedicated Stage-0 module [`src/comp/xa_opt_notes.aln`](../../../src/comp/xa_opt_notes.aln) wired into all 6 `COMPILER_MODULES` lists ([`Makefile`](../../../Makefile), [`tools/self_test/xa_st_core.aln`](../../../tools/self_test/xa_st_core.aln) , [`tools/xa_cli.aln`](../../../tools/xa_cli.aln) , [`tools/xa_run_tests.aln`](../../../tools/xa_run_tests.aln) , [`tests/air/run_air_m5b_selftest.aln`](../../../tests/air/run_air_m5b_selftest.aln) ,
  [`tests/alien_s/run_alien_s_num_selftest.aln`](../../../tests/alien_s/run_alien_s_num_selftest.aln) ).
- **Single-implementation invariant:** Relocate shared pass compositions once into `src/comp/xa_opt_notes.aln` as parameterized `-core (..., on-p)` functions (original names become 1-line `on-p = nil` wrappers), avoiding mirrored copies and keeping near-cap pass files under `3,000` LOC. When `on-p = nil`, `-core` returns bare `out` with zero extra allocations.
- **Post-`--` flag plumbing & single-write boundary:** `build/alien` appends `--opt-notes-raw`, `--opt-notes-origins`, `--opt-notes-debug-map`, `--emit-header-out`, and `--emit-modulemap-out` post-`--` (registered in `xa-ffi-cli-obj-val-flag-p` [`src/comp/xa_ffi_abi.aln`](../../../src/comp/xa_ffi_abi.aln) and `xa-obj-cli-parse` [`src/xa_comp_mod_obj.aln`](../../../src/xa_comp_mod_obj.aln) ; object-built
  [`tools/cli/xa_compiler_main.aln`](../../../tools/cli/xa_compiler_main.aln) forwards post-`--` flags untouched). All passes and `pmap-vec` workers remain 100% pure (merging `(chunk-res . diag-bundle)` in chunk order); `xa-daemon-compile` stays strictly `!fs-ro`; ELF entrypoints write `<notes-raw>` once via `xa-on-finish-elf`.
- **Commit-point speculative discipline & incarnation-exact epoch graph `(inc_id, epoch)`:**
  - Speculative attempts (thin-inline pre-budget edits, 1% private-inline losing branch, selective worker recompilation, rolled-back post-opt LICM, x64 RA/`r15b` retries) discard tentative `(N, O, I, U, A)` tuples unless committed.
  - Every concrete AIR function, clone, or `<fn>__pwf` twin gets a unique `inc_id` and `birth_epoch`. Edges are non-decreasing in `epoch` : `I` (inline splice / IPA body-copy, acyclic in `(epoch, inc_id)` ), Layer-2 synthesized per-incarnation forward carries `inc_id@e -> inc_id@(e+1)` (zero wire bloat), and epoch-stamped `U` clone-activation edges (`caller_id@e_ipa -> clone_id@e_ipa`). Candidate maps store exact snapshot
    `(inc_id, src_epoch)` (handling thin chains and stale M4b private candidates cleanly).
- **Zero-intrusion transform-threaded origin (`u`/`l`) lineage:** Never injects sentinel forms (preserving `xa-mpp-split` [`src/comp/xa_comp_modscope.aln`](../../../src/comp/xa_comp_modscope.aln) , macro caches, and `alien-opt` [`tools/opt/xa_opt_guard.aln`](../../../tools/opt/xa_opt_guard.aln) ). Modules under `--lib-dir` are `l`, user files are `u`. Tier-2 caches store origin-independent input-ordinal maps `(src_idx_0, ...)` rather than
  baking `u` /`l`; uncached handoff ([`src/xa_comp_mod_mprelude.aln`](../../../src/xa_comp_mod_mprelude.aln), [`src/xa_comp_mod_obj.aln`](../../../src/xa_comp_mod_obj.aln) ) threads origins through macro expansion and [`src/comp/xa_comp_traits_mono.aln`](../../../src/comp/xa_comp_traits_mono.aln) .
- **Framed percent-encoded wire format:** Leading `M\t<opt_level>\t<target>\t<route>` (validated against active route), typed body records `S` (pre-shake source `u|l` `fn|gen` ), `D` (post-shake live), `O` (`inc_id`, `air_fn`, `owner`, `birth_epoch` ), `I` (`callee@src -> caller@dst`), `F` (surviving post-IPA codegen), `U` (clone use), `A` (module-level note), `N` (per-pass `fallback|info` ), and terminal count-verified `E\t...` with
  zero trailing bytes.

### Layer 2: CLI Driver, Comment-Span Scanner, Formatter & Publication Gate (`tools/alien_cli/xa_cli_opt_notes.aln`)

Dedicated shard [`tools/alien_cli/xa_cli_opt_notes.aln`](../../../tools/alien_cli/xa_cli_opt_notes.aln) wired into `CLI_MODULES` (`Makefile`, [`tools/alien_cli/split_manifest.sexp`](../../../tools/alien_cli/split_manifest.sexp) , [`tests/alien_s/run_alien_s_num_selftest.aln`](../../../tests/alien_s/run_alien_s_num_selftest.aln) ,
[`tests/multi_target/lib_objects/elf_stream_and_acr_android_r16_test.aln`](../../../tests/multi_target/lib_objects/elf_stream_and_acr_android_r16_test.aln) ), keeping [`tools/alien_cli/xa_cli_core.aln`](../../../tools/alien_cli/xa_cli_core.aln) `<= 2,985` LOC and every function `<= 150` LOC ([`tools/size_ratchet.sexp`](../../../tools/size_ratchet.sexp)).

### Exhaustive Hosted Route-and-Stage Matrix

Covers all 5 hosted routes forwarding codegen flags verbatim: `m4b` (x86-64 native ELF + actor-free `--acr` `acr-fastpath` ), `a64-elf` (AArch64 native ELF), `obj` (`--out-obj`, `--link-staticlib`, GNU-`ld`/`ld64` `--link-exe` /`--link-shared`, `--lib`, Wasm32, macOS, Windows COFF `--out-obj` /`--link-staticlib`), and `acr-x64` / `acr-a64` (`--acr` ELF/`--out-obj`, `--acr-coop` ELF via
[`src/acr/xa_acr_pass.aln`](../../../src/acr/xa_acr_pass.aln) ). Rejects bare-metal `--target x86-64-none` / `aarch64-none` fail-closed (exit `1` ).

## 3. CLI Surface, Provenance, Publication Barrier & Outcome Matrix

### CLI Flags

- `--opt-notes`, `--opt-notes --json`, `--opt-notes-out <path>` (atomic `sys-rename` in destination parent, zero timestamps/PIDs).
- `--opt-notes-fn <spec>` (repeatable; One-Reader `|...|` or comma-separated list, case-folded matching [`tests/regress/opus_r5-r15/runtime/opus_r15_parseaudit_rt_sym.aln`](../../../tests/regress/opus_r5-r15/runtime/opus_r15_parseaudit_rt_sym.aln)).
- `--opt-notes-pass <pass[,pass...]>` (closed set of 8 passes).
- `--fail-on-opt-fallback` (exit `2` when `target_bailout_count > 0`; requires effective `-O2` and non-executing build).

### Consumer-Faithful Snapshot Inventory, Runtime+Program DWARF Parity & Comment-Span `;; @opt-hot` Scanner

- Snapshots `--file`, `--aln-manifest` (preserving consumer-faithful CWD vs descriptor-dir path resolution across [`src/xa_air_rt_w1_sys.aln`](../../../src/xa_air_rt_w1_sys.aln), [`tools/alien_cli/xa_cli_compile_b.aln`](../../../tools/alien_cli/xa_cli_compile_b.aln), [`tools/alien_cli/xa_cli_compile.aln`](../../../tools/alien_cli/xa_cli_compile.aln)), `--opt-laws`, and `-g` checkout runtime sources once before early guards.
- Passes delimiter-safe structured `(snapshot_path . display_path)` (`P`) and `(rt_snapshot_path . rt_orig_path)` (`R`) maps via `--opt-notes-debug-map` into [`src/dwarf/xa_dwarf.aln`](../../../src/dwarf/xa_dwarf.aln) / [`src/dwarf/xa_dwarf_obj.aln`](../../../src/dwarf/xa_dwarf_obj.aln) so `-g` DWARF line/type metadata matches unflagged builds byte-for-byte even when parent paths contain `=`.
- Extends [`tools/alien_cli/xa_cli_warn_unreach.aln`](../../../tools/alien_cli/xa_cli_warn_unreach.aln)'s spanned One-Reader lexer to attach top-level or single-level `(module ...)` `;; @opt-hot` comments strictly to the immediately following `def`/`def-`/`defun`/`defun-local` (dangling or nested-module `@opt-hot` fails closed with exit `1`).

### Target Precedence, Source-Reserved Incarnation Seeding, Sink-Split Shard Reachability & Validation

- **3-step source-reserved selector lookup:** (1) Source-owner table `owner -> [inc_ids]` in `O`; (2) Pre-shake source reservation `S` (if known in `S` with no `O` record, stop and fail closed exit `1` distinguishing dead-after-shake `D`, uninstantiated generic `gen`, or pre-opt dead-shaken `fn` -- never colliding with an unrelated clone); (3) Exact concrete `air_fn` match.
- **Reachability & `into`/`via_inlined`:** Step 1 runs linear `O(|V| + |E|)` multi-source BFS over `(I union carry union U)` for hot membership. Step 2 prunes to surviving `F` ancestors, condenses SCCs (Tarjan), contracts transit chains, splits non-sink shards `H_k`, chooses forward BFS if `|T_k| <= |S_k|` else reverse BFS, and orders endpoint lists via linear `O(S + R)` bucket passes over dense symbol IDs.
- **Rules 1-3:** Rule 1 (`--opt-notes-fn`) restricts emitted notes to hot-reached targets; Rule 2 (`@opt-hot`) marks annotated-reachable notes `hot: true` (gating exit `2`) while also emitting other surviving `u` notes with `hot: false`; Rule 3 (default) marks all surviving `u` owners and reachable callees `hot: true` (excluding unreached [`lib/`](../../../lib/) notes).

### Cache Exclusion, Verified-Backend Dependency-File Linker & Direct-Tool Publication Barrier

- Excludes daemon (`xac-fast-eligible-p`) and Layer-3 `--mod-cache` artifacts when any `--opt-notes*` flag is active.
- **Two-phase consumed-input protection (exit `1`, zero outputs published):**
  - **Phase A (pre-compile):** Verifies every build destination (`<out>`, `.dSYM`, `--emit-header`, `--emit-modulemap`, `--opt-notes-out`) is disjoint from all inputs, manifest members, `--opt-laws`, `-g` runtime sources, directly invoked tools (`alien`, `alien-compiler`, `--opt-bin`, `ar`/`llvm-ar`, `cc`, `dsymutil`), and explicit link args.
  - **Phase B (post-link, pre-publish, runs even before exit `2` ):** Requires verified dependency-file linker backend via comma-safe `-Xlinker` : GNU `ld >= 2.35` (`-Xlinker --dependency-file=<tmp>`) on Linux/ELF or Apple `ld64` (`-Xlinker -dependency_info -Xlinker <tmp>`) on macOS/iOS (Windows COFF `--link-exe` /`--link-shared` fails closed exit `1` ), expanding `!<thin>\n` thin-archive members and checking hop-by-hop symlink-safe
    ancestry (including `<out>.dSYM` replacement root, `SYMLOOP_MAX = 40` ).
- **Destination-local staging & exit codes:** Stages every output in its own parent dir (`sys-rename`, zero `EXDEV` ), preserving linker-visible names (`out.o`, `out.obj`, `out.wasm` ), and runs `dsymutil` only after gate pass and binary publish. Non-executing builds exit `0` (pass), `1` (error), or `2` (gate tripped, zero build outputs published, `--opt-notes-out` still written). Executing builds disallow `--fail-on-opt-fallback` and
  `--json` without `--opt-notes-out`.

## 4. Exact Per-Pass Decision Taxonomy (`fallback` vs `info`)

Uniform rule: `"fallback"` requires a real, witnessed optimization loss on an admitted/matched candidate; design caps and structural ineligibility emit `"info"`.

<a id="1-sroa-srcxa_air_opt_sroaaln"></a>
### 1. `sroa` ([`src/air/opt/xa_air_opt_sroa.aln`](../../../src/air/opt/xa_air_opt_sroa.aln))
- `fallback`: `sroa_fuel_exhausted` (6-round cap + real post-cap alias/escape witness), `closure_fuel_exhausted` (8-step cap + witness), `closure_rewrite_rolled_back`.
- `info`: `alloc_layout_ineligible`, `aggregate_escapes`, `closure_lambda_ineligible`, `closure_escapes`, `sroa_fuel_cap_reached`.

<a id="2-ipa-srcxa_comp_mod_m4b_baln-srcxa_air_opt_ipaaln-srcxa_air_opt_ipa_retaln-srcxa_air_opt_airhaln"></a>
### 2. `ipa` ([`src/xa_comp_mod_m4b_b.aln`](../../../src/xa_comp_mod_m4b_b.aln), [`src/air/opt/xa_air_opt_ipa.aln`](../../../src/air/opt/xa_air_opt_ipa.aln), [`src/air/opt/xa_air_opt_ipa_ret.aln`](../../../src/air/opt/xa_air_opt_ipa_ret.aln), [`src/air/opt/xa_air_opt_airh.aln`](../../../src/air/opt/xa_air_opt_airh.aln))
- `fallback`: `hof_clone_budget` (`pc >= 4` / `tc >= 24`), `fixnum_clone_budget` (`cnt >= 64`), `ret_sroa_clone_budget`.
- `info`: `inline_size_guard_1pct` (module-level with `A` edges), `hof_callee_ineligible`, `fixnum_callee_ineligible`, `ret_sroa_size_limit` (`> 600` insts), `ret_sroa_ineligible`.

<a id="3-licm-srcxa_air_opt_licmaln"></a>
### 3. `licm` ([`src/air/opt/xa_air_opt_licm.aln`](../../../src/air/opt/xa_air_opt_licm.aln))
- `fallback`: `reg_pressure_cap` (small-hot passed, GP/FP pressure measured and dropped `>= 1` hoist; retained across sweeps keyed by `(loop_stem, ssa_op)`).
- `info`: `oversized_loop_budget_skip`, `hot_call_const_dropped` (`dconst_gt2/3/6`), `has_handler`, `has_hcase`, `no_preheader`, `summary_unsafe`.

<a id="4-loop_vec-srcxa_air_opt_loopaln-srcxa_air_opt_loop_vecaln-srcxa_air_opt_baln-srcxa_air_opt_r2aln-srcxa_air_opt_r3aln-srcxa_air_opt_r7aln"></a>
### 4. `loop_vec` ([`src/air/opt/xa_air_opt_loop.aln`](../../../src/air/opt/xa_air_opt_loop.aln), [`src/air/opt/xa_air_opt_loop_vec.aln`](../../../src/air/opt/xa_air_opt_loop_vec.aln), [`src/air/opt/xa_air_opt_b.aln`](../../../src/air/opt/xa_air_opt_b.aln), [`src/air/opt/xa_air_opt_r2.aln`](../../../src/air/opt/xa_air_opt_r2.aln), [`src/air/opt/xa_air_opt_r3.aln`](../../../src/air/opt/xa_air_opt_r3.aln), [`src/air/opt/xa_air_opt_r7.aln`](../../../src/air/opt/xa_air_opt_r7.aln))
Keyed by `(base_hdr, version_kind)` separating `_lf*` BCE fast clones:
- `fallback`: `post_ssa_verify_rejected`, `phase_budget_exhausted` (4-iter cap + live next-step witness).
- `info`: `block_count_limit`, `phase_budget_cap_reached`, `opt_size_disabled`, `no_loop_vec_attr`, `acr_preempt_disabled`.

<a id="5-loop_slp-srcxa_air_opt_loop_slpaln-srcxa_air_opt_r6aln"></a>
### 5. `loop_slp` ([`src/air/opt/xa_air_opt_loop_slp.aln`](../../../src/air/opt/xa_air_opt_loop_slp.aln), [`src/air/opt/xa_air_opt_r6.aln`](../../../src/air/opt/xa_air_opt_r6.aln))
Carries `final_kind in {slp, scalar_trace, none}`:
- `fallback`: `wide_arm_guard_mismatch` / `wide_arm_build_failed` (on accepted `slp` dropping `w256`/`w512`), `reg_pressure_exceeded` (on accepted `scalar_trace` or `none` when `xa-air-opt-lv-press-ok-p` rejected), or `loop_vec:post_ssa_verify_rejected` if enclosing SSA rejected.
- `info`: `wide_arm_op_unsupported`, `non_invariant_header_param`, `slp_plan_failed`.

<a id="6-bw-srcxa_air_opt_loop_bwaln-srcxa_air_opt_airl_baln"></a>
### 6. `bw` ([`src/air/opt/xa_air_opt_loop_bw.aln`](../../../src/air/opt/xa_air_opt_loop_bw.aln), [`src/air/opt/xa_air_opt_airl_b.aln`](../../../src/air/opt/xa_air_opt_airl_b.aln))
- `fallback`: `ssa_dom_recheck_failed` (cleared only if second pass commits on same region).
- `info`: `block_count_limit` (`> 3000`), `probe_budget_exhausted` (256 attempts), `round_or_growth_limit` (24 rounds).

<a id="7-pwf-srcxa_air_opt_pwfaln-srcxa_comp_recaln"></a>
### 7. `pwf` ([`src/air/opt/xa_air_opt_pwf.aln`](../../../src/air/opt/xa_air_opt_pwf.aln), [`src/comp/xa_comp_rec.aln`](../../../src/comp/xa_comp_rec.aln))
Maintains pruned kind-aware `lost[(v, proof_kind)] in {kill, loop_barrier}` across edge transfers, loop-header barriers, and unified joins (`xa-air-pwf-join-vals` + `xa-air-pwf-join-params`):
- `fallback`: `proof_killed` (matched writable site with `lost[(v, kind)] == kill`).
- `info`: `proof_cleared_at_loop_header`, `opt_size_chain_skipped`, `no_writable_site_matched`.

<a id="8-wide_simd-srcxa_be_x64_api_baln-srcxa_be_x64_leafaln-srcxa_be_a64_api_aaln-srcxa_be_wasm_vec_baln-srcxa_be_wasm_isel_baln"></a>
### 8. `wide_simd` ([`src/be/x64/xa_be_x64_api_b.aln`](../../../src/be/x64/xa_be_x64_api_b.aln), [`src/be/x64/xa_be_x64_leaf.aln`](../../../src/be/x64/xa_be_x64_leaf.aln), [`src/be/a64/xa_be_a64_api_a.aln`](../../../src/be/a64/xa_be_a64_api_a.aln), [`src/be/wasm/xa_be_wasm_vec_b.aln`](../../../src/be/wasm/xa_be_wasm_vec_b.aln), [`src/be/wasm/xa_be_wasm_isel_b.aln`](../../../src/be/wasm/xa_be_wasm_isel_b.aln))
- `fallback`: `x64_wide_fast_ra_stripped`, `x64_wide_vec_unallocated`, `x64_wide_inst_unlowered`, `a64_w256_{unsupported_op,malformed_select,split_failed}`, `wasm_w256_{unsupported_op,malformed_select,split_failed}`. Target-mandated `lv-avx512` removal on AArch64/Wasm32 is silent.

<a id="9-fs_unbox-srcbexa_be_leaf_a64aln-srcbea64xa_be_a64_trampaln"></a>
### 9. `fs_unbox` ([`src/be/xa_be_leaf_a64.aln`](../../../src/be/xa_be_leaf_a64.aln), [`src/be/a64/xa_be_a64_tramp.aln`](../../../src/be/a64/xa_be_a64_tramp.aln))
Runs under `--lib --freestanding` at every opt level. `xa-fsc-unbox-cptr-mod-cmod` keeps `u64`, `c-ptr` and full-range `i64` values in registers unless one use needs the tagged form. The notes re-run its audit one instruction at a time, so `site` is the block and `detail` is `value=<name>,kind=<u64|i64|u64+i64>,use=<op or callee> [arg N] [from <value or constant>]`. Codegen is not affected.
- `fallback`: `raw_use_tagged` (tagged arithmetic, comparison or type test), `raw_use_loop_guard` (a bounds-check-free loop copy guards on a pointer's tag), `raw_use_rt_arg` (runtime call argument), `raw_use_boxed_target` (flows into a boxed parameter, join or return), `raw_input_boxed` (a raw target is fed a boxed or fixnum value, or a negative constant), `raw_kind_mixed` (`u64` and full-range `i64` meet), `raw_rewrite_rejected` (the rewritten module failed AIR verification).

## 5. Deterministic JSON & Human Output Schemas

### JSON Schema (`schema_version: 1`) & Stable Reversible Symbol References

Fixed key order and deterministic sorting over raw decoded byte strings. A top-level `"symbols"` table (`id: 0..S-1`, `bytes_hex` ) gives lossless byte-exact identities for non-UTF-8 symbols, referenced by ID from `targets`, `notes`, `into_ids`, and `via_inlined_ids`. Top-level keys: `schema_version`, `opt_level`, `target`, `route`, `fail_on_fallback`, `checked_functions`, `air_functions_checked`, `bailout_count`,
`info_count`, `target_bailout_count`, `by_pass`, `symbols`, `targets`, `notes`.

### Field Definitions & Complexity Bounds

- `by_pass`: non-zero `fallback` counts ordered by `pass_rank` (`sroa < ipa < licm < loop_vec < loop_slp < bw < pwf < wide_simd < fs_unbox`).
- `notes` sort key: `(function_raw, air_function_raw, pass_rank, kind_rank, reason_code, site, detail, via_inlined_ids)`.
- **Complexity bounds:** `@opt-hot` scan `O(|src|)`; wire parse `O(B_raw)`; symbol table `O(S log S * L_name)`; hot BFS `O(|V| + |E|)`; sink-split `into`/`via_inlined` `O(|V| + |E| + sum_k min(|T_k|, |S_k|)*(|V_k| + |E_k|))` + `O(S + R)` bucket order; note sort `O(K log K)`; `pmap-vec` merge `O(K)`; PWF pruned loss tracking `O((|B| + |E|) * P_live)`; render `O(B_out)`. Zero timestamps/PIDs/temp paths in `--opt-notes-out`.

### Human-Readable Output Format (stderr or `--opt-notes-out`)

```text
opt-notes: 1 fallback(s), 0 info across 4 function(s) (opt=O2, target=x86-64-linux, route=m4b)
  hot-kernel [hot] [fallback] [loop_slp] reg_pressure_exceeded (loop_hdr, mode=multi): ...
```

When zero notes exist: `opt-notes: 0 optimization fallbacks (opt=O2, target=x86-64-linux, route=m4b, functions=4)`.

## 6. Measured Baseline, Estimated Footprint & Verification Plan

### Measured Baseline vs Post-Implementation Acceptance Gates

- Baseline `size.src.loc`: `505,339` LOC; estimated net addition `~700-1,200` [`src/`](../../../src/) LOC (relocating cores into `src/comp/xa_opt_notes.aln`, keeping every `src/` and [`tools/`](../../../tools/) file `<= 3,000` LOC and every function `<= 150` LOC).
- **Acceptance gates:** `0 B` compiler-owned artifact delta (`cmp`) across all 5 hosted routes (`m4b`, `a64-elf`, `obj`, `acr-x64`, `acr-a64`) and modes (`-O0`, `-O1`, `-Os`, `-O2`, `-g` with nontrivial `--debug-prefix-map`); unflagged compile instruction parity; `make assemble`, Stage-0 bootstrap, Stage-2 == Stage-3 fixed point, and full `make check-perf-guard` (`0` FAIL).

### Verification & Test Plan

- Add `tests/tooling/opt_notes_test.aln` wired into [`tools/xa_run_tests.aln`](../../../tools/xa_run_tests.aln) covering:
  - All 8 passes (witnessed fallback, info, and clean-kernel negative).
  - Same-compile route fidelity and 0-byte artifact parity across all 5 hosted routes and `-g`/`--debug-prefix-map` (including `=` in staging parent).
  - Provenance, interleaved user/stdlib bundles, warm Tier-2 cache copy isolation, thin-chain / stale private candidate epoch edges, non-UTF-8 symbols, and manifest/snapshot isolation.
  - Fail-closed validation (unknown/dead-shaken/generic target, dangling `@opt-hot`, invalid flags/combinations) and Phase A/B publication barrier (verified linker dependency-file, thin archives, direct-tool/source aliases, symlink-safe `.dSYM` ancestry).
  - Byte-identical JSON determinism parsed by `lib/sjson`, object-host smoke, and peak RSS.
- Pre-land gates: `make assemble`, Stage-0 check, Stage-2 == Stage-3, `--verify-ir` / `alien-ir-verify`, `make test-mt`, Phase 0 size/module-list check, `make check-test-hygiene`, full `make check-perf-guard`, unanimous 3-LLM audit (`0C/0H/0M`), and doc updates in [`docs/cli-and-tooling.md`](../../cli-and-tooling.md) and [`docs/CHANGELOG.md`](../../CHANGELOG.md).
